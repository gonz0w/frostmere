"""Exercise failure detection with real subprocesses, without Godot."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('runner', Path(__file__).resolve().parents[1] / 'tools/run_headless.py')
runner = importlib.util.module_from_spec(spec)
sys.path.insert(0, str(Path(spec.origin).parent))
try:
    spec.loader.exec_module(runner)
finally:
    sys.path.pop(0)


class RunnerTests(unittest.TestCase):
    def run_probe(self, source, marker='PROBE_COMPLETE failures=0', timeout=3):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'probe.log'
            # Match the UTF-8 logs emitted by Godot even on legacy Windows consoles.
            source = "import sys; sys.stdout.reconfigure(encoding='utf-8'); " + source
            result = runner.run_check('probe', [sys.executable, '-c', source], path, timeout, marker)
            return result, path.read_text(encoding='utf-8')

    def test_success(self):
        result, log = self.run_probe("print('PROBE_COMPLETE failures=0')")
        self.assertTrue(result['passed'])
        self.assertIn('PROBE_COMPLETE', log)

    def test_zero_exit_error_is_failure(self):
        for message in ['SCRIPT ERROR: broken', 'ERROR: invalid resource', 'FAIL assertion', 'PROBE_COMPLETE failures=2']:
            with self.subTest(message=message):
                result, _ = self.run_probe(f"print({message!r}); print('PROBE_COMPLETE failures=0')")
                self.assertFalse(result['passed'])

    def test_missing_completion_is_failure(self):
        result, _ = self.run_probe("print('started')")
        self.assertFalse(result['passed'])

    def test_nonzero_exit_is_failure(self):
        result, _ = self.run_probe("print('PROBE_COMPLETE failures=0'); raise SystemExit(1)")
        self.assertFalse(result['passed'])

    def test_timeout_retains_output(self):
        result, log = self.run_probe("import time; print('started', flush=True); time.sleep(10)", timeout=1)
        self.assertFalse(result['passed'])
        self.assertTrue(result['timed_out'])
        self.assertIn('started', log)

    def test_group_plans_keep_isolation_and_full_union(self):
        core = runner.check_commands('core')
        combat = runner.check_commands('combat')
        chapters = runner.check_commands('chapters')
        all_checks = runner.check_commands('all')
        for plan in [core, combat, chapters, all_checks]:
            self.assertEqual([entry[0] for entry in plan[:2]], ['import', 'ci_isolation'])
        expected = {entry[0] for plan in [core, combat, chapters] for entry in plan}
        self.assertEqual(expected, {entry[0] for entry in all_checks})
        self.assertEqual(len(all_checks), len(expected))
        self.assertIn('crafting', {entry[0] for entry in combat})
        self.assertIn('ending', {entry[0] for entry in chapters})

    def test_logs_redact_local_roots(self):
        result, log = self.run_probe(f"print('diagnostic 雪'); print({str(runner.ROOT)!r}); print({str(Path.home())!r}); print('PROBE_COMPLETE failures=0')")
        self.assertTrue(result['passed'], log)
        self.assertNotIn(str(runner.ROOT), log)
        self.assertNotIn(str(Path.home()), log)
        self.assertIn('<project>', log)
        self.assertIn('diagnostic 雪', log)

    def test_unmanaged_import_still_propagates_user_interrupt(self):
        with patch('subprocess.run', side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt):
                self.run_probe('')

    def test_oversized_output_with_success_marker_still_fails(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'probe.log'
            command = [sys.executable, '-c', "print('COMPLETE'); print('x'*1000)"]
            result = runner.run_check('demo', command, path, 5, 'COMPLETE', capture_limit=128)
            self.assertFalse(result['passed'])
            self.assertIn('diagnostic limit exceeded', path.read_text())

    def test_missing_executable_is_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            result = runner.run_check('missing', [str(Path(directory)/'absent')], Path(directory)/'log', 1)
            self.assertFalse(result['passed'])


class RetentionTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name).resolve()
        self.logs = self.home / 'ci'
        self.store = self.home / '.frostmere-headless-v1'
        fake = patch.object(Path, 'home', return_value=self.home)
        fake.start()
        self.addCleanup(fake.stop)

    def read(self):
        return json.loads((self.store / 'cycles.json').read_bytes())['state']['reports']

    def run_suite(self, code="print('COMPLETE')", version='4.7.2.stable', limit=5):
        real = runner.run_check

        def command(name, argv, path, timeout, marker=None, **options):
            program = f"print({version!r})" if name == 'version' else code
            program = "import sys; sys.stdout.reconfigure(encoding='utf-8'); " + program
            return real(name, [sys.executable, '-c', program], path,
                        timeout if name == 'version' else limit, marker, **options)

        args = ['test', '--godot', 'synthetic', '--logs', str(self.logs)]
        with patch.object(sys, 'argv', args), patch.object(runner, 'run_check', command), \
                patch.object(runner, 'check_commands', return_value=[('demo', ['--script', 'tests/demo.gd'], 'COMPLETE')]):
            return runner.main()

    def old_store(self):
        # Exercise the real writer with synthetic v1 limits in the fixture home.
        from headless_logs import History, identity, save
        self.store.mkdir(mode=0o700)
        policy = dict(keep=3, budget_bytes=536870912, peak_bytes=33554432, reserve_bytes=1073741824)
        state = dict(schema=1, directory=identity(self.store, True), policy=policy, reports=[])
        save(self.store, state)
        lock = self.store / 'active'
        lock.mkdir(mode=0o700)
        book = History(self.store, policy, state)
        log = self.home / 'sample'
        log.write_bytes(b'sample')
        for name in ['alpha', 'beta']:
            for code in (1, 0, 0, 0, 0, -15):
                book.record(dict(name=name, passed=code == 0, interrupted=code < 0,
                                 exit_code=code, timed_out=False), log, 'fixture', ['example'])
        lock.rmdir()

    def test_migrate_two_groups_once(self):
        self.old_store()
        before = self.read()
        self.assertEqual(self.run_suite(), 1)
        with runner.history(runner.ROOT, migrate=True) as book:
            self.assertEqual(book.policy['keep'], 2)
        after = self.read()
        self.assertEqual([i for i, r in enumerate(after) if r['retired']], [1, 2, 7, 8])
        for i in (0, 3, 4, 5, 6, 9, 10, 11):
            self.assertEqual(after[i], before[i])
            self.assertEqual((self.store / (after[i]['id']+'.log')).read_bytes(), b'sample')
        with runner.history(runner.ROOT, migrate=True):
            self.assertEqual(self.read(), after)
        self.assertEqual(self.run_suite(), 0)

    def test_migration_refuses_absence_lock_and_drift(self):
        def migrate():
            with runner.history(runner.ROOT, migrate=True):
                self.fail('unexpected migration')
        self.assertRaises((ValueError, FileNotFoundError), migrate)
        self.assertFalse(self.store.exists())
        self.old_store()
        before = (self.store/'cycles.json').read_bytes()
        lock = self.store / 'active'
        lock.mkdir(mode=0o700)
        self.assertRaises(FileExistsError, migrate)
        lock.rmdir()
        (self.store / (self.read()[-1]['id']+'.log')).write_bytes(b'edited')
        self.assertRaises(ValueError, migrate)
        self.assertEqual((self.store/'cycles.json').read_bytes(), before)

    def test_cli_rejects_wrong_version_and_holds_evidence(self):
        command = [sys.executable, '-B', spec.origin, '--godot', sys.executable,
                   '--logs', str(self.logs)]
        result = subprocess.run(command, cwd=self.home, timeout=20, capture_output=True,
                                env=dict(os.environ, HOME=str(self.home), USERPROFILE=str(self.home)))
        self.assertEqual(result.returncode, 1)
        self.assertIn(b'HEADLESS_CHECKS_FAILED', result.stdout)
        row, = self.read()
        self.assertEqual((row['suite'], row['exit_code'], row['hold']), ('version', 0, True))
        self.assertEqual(row['command'], ['<godot>', '--version'])
        self.assertFalse(json.loads((self.logs/'results.json').read_text())['passed'])

    def test_groups_hold_marker_failure_and_bad_version(self):
        self.assertEqual(self.run_suite(version='4.6.stable'), 1)
        self.assertEqual(self.run_suite("print('wrong marker')"), 1)
        for _ in range(4):
            self.assertEqual(self.run_suite(), 0)
        rows = self.read()
        self.assertEqual(len(rows), 11)
        self.assertEqual(rows[-1]['command'],
                         ['<godot>', '--headless', '--path', '<project>', '--script', 'tests/demo.gd'])
        for name in ['demo', 'version']:
            group = [r for r in rows if r['suite'] == name]
            self.assertTrue(group[0]['hold'])
            self.assertEqual(group[0]['exit_code'], 0)
            self.assertEqual([r for r in group if not r['retired']], [group[0], *group[-2:]])
            self.assertTrue(all(r['platform'] and r['arch'] for r in group))
        self.assertEqual(len(list(self.store.glob('*.log'))), 6)
        self.assertTrue(json.loads((self.logs/'results.json').read_text())['passed'])

    def test_timeout_holds_diagnostics_and_releases_storage(self):
        self.assertEqual(self.run_suite("import time; print('kept', flush=True); time.sleep(5)", limit=1), 1)
        row = self.read()[-1]
        self.assertTrue(row['hold'] and row['timed_out'])
        self.assertEqual(row['result'], 'interrupted')
        self.assertIn('kept', (self.store / (row['id']+'.log')).read_text())
        self.assertEqual(len(list(self.store.iterdir())), 3)
        self.assertEqual(self.run_suite(), 0)

    def test_budget_refusal_before_engine(self):
        with patch('shutil.disk_usage', return_value=type('Disk', (), {'free': 0})), \
                patch.object(runner, 'run_check') as command, \
                patch.object(sys, 'argv', ['test', '--godot', 'synthetic', '--logs', str(self.logs)]):
            self.assertEqual(runner.main(), 1)
            command.assert_not_called()

    def test_held_success_and_concurrent_owner(self):
        self.assertEqual(self.run_suite(), 0)
        first = self.read()[0]
        with runner.history(runner.ROOT) as book:
            book.set_hold(first['id'], True, 'review pending')
            self.assertEqual(self.run_suite(), 1)
            self.assertTrue((self.store/'active').is_dir())
        for _ in range(4):
            self.assertEqual(self.run_suite(), 0)
        self.assertTrue((self.store/(first['id']+'.log')).exists())

    def test_interrupt_and_redacted_retained_copy(self):
        code = f"print({str(self.home)!r}); print('COMPLETE'); raise SystemExit(130)"
        self.assertEqual(self.run_suite(code), 1)
        row = self.read()[-1]
        self.assertTrue(row['hold'])
        self.assertEqual(row['result'], 'interrupted')
        text = (self.store / (row['id']+'.log')).read_text()
        self.assertIn('<home>', text)
        self.assertNotIn(str(self.home), text)

    def test_content_drift_and_unknown_files_block_removal(self):
        for _ in range(2):
            self.assertEqual(self.run_suite(), 0)
        first = self.read()[0]
        path = self.store / (first['id']+'.log')
        changed = b'x' * path.stat().st_size
        path.write_bytes(changed)
        self.assertEqual(self.run_suite(), 1)
        self.assertEqual(path.read_bytes(), changed)
        self.assertFalse(json.loads((self.logs/'results.json').read_text())['passed'])
        extra = self.store / 'unowned.log'
        extra.write_bytes(b'preserve')
        self.assertEqual(self.run_suite(), 1)
        self.assertEqual(extra.read_bytes(), b'preserve')


if __name__ == '__main__':
    unittest.main()
