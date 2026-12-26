"""Run the bounded core headless checks with retained logs; Python 3.11+."""
import argparse
import json
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile

from headless_logs import history, revision

ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r'SCRIPT ERROR:|ERROR:|\bFAIL(?:\s|:)|failures=[1-9]')
SUITES = [('ci_isolation', 'ISOLATION_COMPLETE failures=0'),
          ('smoke', 'SMOKE_COMPLETE failures=0'),
          ('characters', 'CHARACTERS_COMPLETE checks=36 failures=0'),
          ('session_save', 'SESSION_COMPLETE checks=73 failures=0'),
          ('save_recovery', 'failures=0')]


def diagnostic(path, text):
    if path.is_symlink() or (path.exists() and (not path.is_file() or path.stat().st_nlink != 1)):
        raise ValueError('invalid diagnostic output')
    path.write_text(text, encoding='utf-8', newline='')


def run_check(name, command, log, timeout, marker=None, *, capture_limit=None):
    log = Path(log)
    log.parent.mkdir(parents=True, exist_ok=True)
    timed_out = False
    code = None
    # Close raw scratch before publishing a sanitized diagnostic.
    with tempfile.TemporaryFile(dir=log.parent) as output:
        try:
            result = subprocess.run(command, stdout=output, stderr=subprocess.STDOUT,
                                    timeout=timeout, cwd=ROOT)
            code = result.returncode
        except subprocess.TimeoutExpired:
            timed_out = True
            output.write(b'\nRUNNER TIMEOUT\n')
        except KeyboardInterrupt:
            if capture_limit is None:
                raise
            output.write(b'\nRUNNER INTERRUPTED\n')
        except OSError as exc:
            output.write(f'RUNNER START FAILURE: {exc}\n'.encode('utf-8', errors='replace'))
        output.seek(0)
        data = output.read(capture_limit + 1 if capture_limit else -1)
        overflow = capture_limit and len(data) > capture_limit
        text = data.decode('utf-8', errors='replace')
        if overflow:
            text += '\nERROR: diagnostic limit exceeded\n'
    # Public logs need diagnostic content, not local account or checkout paths.
    text = text.replace(str(ROOT), '<project>').replace(str(Path.home()), '<home>')
    diagnostic(log, text)
    passed = code == 0 and not timed_out and not ERROR.search(text)
    if name == 'version':
        passed = passed and bool(re.fullmatch(r'4\.7\.2\.stable(?:\.[A-Za-z0-9_-]+)*', text.strip()))
    if marker is not None:
        passed = passed and marker in text
    return {'name': name, 'exit_code': code, 'timed_out': timed_out,
            'passed': bool(passed), 'log': log.name,
            'interrupted': code is None or code < 0 or code in (130, 137, 143)}


GROUPS = {
    'combat': ['combat', 'power_timing', 'finisher_moves', 'monster_effects', 'crafting', 'wilderness', 'field_executions'],
    'chapters': ['threshold', 'realms', 'winter', 'seal', 'ending', 'campaign_guide',
                 'bridge_collision', 'level_collision', 'regional_routes', 'expeditions', 'overlooks'],
}


def check_commands(group='core', smoke=False):
    commands = [('import', ['--editor', '--import', '--quit'], None)]
    commands += [(name, ['--script', f'tests/{name}.gd'], marker) for name, marker in SUITES]
    commands += [('recovery_prepare', ['--script', 'tests/recovery_restart.gd', '--', '--prepare'], 'RECOVERY_RESTART_PREPARED'),
                 ('recovery_restart', ['--script', 'tests/recovery_restart.gd'], 'RECOVERY_RESTART_COMPLETE failures=0')]
    if smoke:
        commands = commands[:3]
    commands += [('migration_prepare', ['--script', 'tests/save_migration.gd', '--', '--prepare'], 'MIGRATION_PREPARED'),
                 ('migration_restart', ['--script', 'tests/save_migration.gd'], 'MIGRATION_COMPLETE failures=0')]
    commands += [('control_settings', ['--script', 'tests/control_settings.gd'], 'CONTROL_SETTINGS_COMPLETE failures=0'),
                 ('control_input', ['--script', 'tests/control_input.gd'], 'CONTROL_INPUT_COMPLETE failures=0')]
    commands += [('accessibility', ['--script', 'tests/accessibility.gd'], 'ACCESSIBILITY_COMPLETE failures=0')]
    commands += [('ui_scaling', ['--script', 'tests/ui_scaling.gd'], 'UI_SCALING_COMPLETE failures=0')]
    if group not in ('core', 'all'):
        commands = commands[:2]  # Import and save isolation precede every group.
    for name, suites in GROUPS.items():
        if group in (name, 'all'):
            commands += [(suite, ['--script', f'tests/{suite}.gd'], suite.upper()+'_COMPLETE') for suite in suites]
    return commands


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--smoke', action='store_true', help='Only import, isolation and movement smoke')
    parser.add_argument('--group', choices=['core', 'combat', 'chapters', 'all'], default='core', help='Bounded regression group; all includes core and both gameplay groups')
    parser.add_argument('--godot', required=True, help='Godot 4.7.2 executable or PATH command')
    parser.add_argument('--logs', type=Path, default=ROOT / 'build/ci')
    parser.add_argument('--timeout', type=int, default=180, help='Seconds per import/suite (1–600)')
    args = parser.parse_args()
    if not 1 <= args.timeout <= 600:
        parser.error('--timeout must be between 1 and 600 seconds')
    if args.smoke and args.group != 'core':
        parser.error('--smoke cannot be combined with a non-core group')
    try:
        with history(ROOT) as book:
            return run_group(args, book)
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print('Headless checks stopped. Inspect storage and diagnostics:', type(error).__name__,
              file=sys.stderr)
        return 1


def run_group(args, book):
    source = revision(ROOT)
    if args.logs.resolve().is_relative_to(book.store):
        raise ValueError('diagnostics must be separate')
    args.logs.mkdir(parents=True, exist_ok=True)
    checks = []

    def report(success):
        contents = dict(passed=success, group=args.group, smoke=args.smoke, checks=checks)
        diagnostic(args.logs/'results.json', json.dumps(contents, indent=2)+'\n')

    # Never let a previous pass stand as this run's result on a storage failure.
    report(False)
    commands = check_commands(args.group, args.smoke)
    for name, flags, marker in [('version', ['--version'], None), *commands]:
        book.preflight(args.logs)
        log = args.logs / (name+'.log')
        prefix = [] if name == 'version' else ['--headless', '--path', str(ROOT)]
        result = run_check(name, [args.godot, *prefix, *flags], log,
                           15 if name == 'version' else args.timeout, marker,
                           capture_limit=book.policy['peak_bytes'] // 4)
        checks.append(result)
        print(f"{name}: {'PASS' if result['passed'] else 'FAIL'}", flush=True)
        shape = ['<godot>'] if not prefix else ['<godot>', '--headless', '--path', '<project>']
        book.record(result, log, source, [*shape, *flags])
        if not result['passed']:
            break
    success = len(checks) == len(commands) + 1 and all(check['passed'] for check in checks)
    report(success)
    print('HEADLESS_CHECKS_PASSED' if success else 'HEADLESS_CHECKS_FAILED (see logs)')
    return 0 if success else 1


def interrupt(signum, frame):
    raise KeyboardInterrupt


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, interrupt)
    raise SystemExit(main())
