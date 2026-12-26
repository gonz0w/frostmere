"""Run an earned-resource campaign from committed source with a separate QA save."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

from package_game import RUNTIME
from play import checked_engine, configure_console
from run_headless import ROOT, run_check

ROUTES = ('warrior', 'ranger', 'mage')


def configure(config, revision, route):
    if route not in ROUTES or not re.fullmatch('[0-9a-f]{40}', revision):
        raise ValueError('Invalid revision or playtest route')
    if config.count('[application]') != 1 or 'custom_user_dir' in config:
        raise ValueError('Cannot safely isolate this project configuration')
    profile = f'Frostmere-QA-{revision[:12]}-{route}'
    settings = f'[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="{profile}"'
    return profile, config.replace('[application]', settings)


def stage(project, route):
    # Read one immutable tree, excluding local overrides, cached imports and saves.
    revision = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True, timeout=15).strip()
    archive = project.parent / 'source.zip'
    subprocess.run(['git', 'archive', '--format=zip', '-0', '-o', str(archive), revision,
                    '--', 'project.godot', *sorted(RUNTIME)], check=True, cwd=ROOT, timeout=60)
    with zipfile.ZipFile(archive) as source:
        source.extractall(project)
    config = project / 'project.godot'
    profile, staged = configure(config.read_text(encoding='utf-8'), revision, route)
    config.write_text(staged, encoding='utf-8')
    shutil.copyfile(ROOT / 'tools/playtest_probe.gd', project / 'playtest_probe.gd')
    return revision, profile


def run(engine, route, check_only=False):
    output = ROOT / 'build/playtest'
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as temp:
        project = Path(temp) / 'project'
        revision, profile = stage(project, route)
        print(f'Source {revision}\nQA directory {profile}', flush=True)
        args = [engine, '--headless', '--path', str(project)]
        for name, flags, marker in [
            ('import', ['--editor', '--import', '--quit'], None),
            ('profile', ['--script', 'res://playtest_probe.gd', '--', profile], 'QA_PROFILE_OK '+profile),
        ]:
            log = output / (Path(temp).name + '-' + name + '.log')
            if not run_check(name, args + flags, log, 180, marker)['passed']:
                raise ValueError(f'Playtest {name} failed. Inspect {log}')
        if check_only:
            return 0
        return subprocess.call([engine, '--path', str(project)], cwd=project)


def main():
    configure_console()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('route', choices=ROUTES, help='QA save label. Select your playstyle in C.')
    parser.add_argument('--godot', help='Pinned Godot executable')
    parser.add_argument('--check', action='store_true', help='Check import and QA directory without playing')
    args = parser.parse_args()
    try:
        return run(checked_engine(args.godot), args.route, args.check)
    except (OSError, ValueError, subprocess.SubprocessError, zipfile.BadZipFile) as exc:
        print(f'Cannot start playtest. {exc}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
