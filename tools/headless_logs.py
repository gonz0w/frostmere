"""Private cross-platform retention for Frostmere's sanitized headless logs."""
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import secrets
import shutil
import stat
import subprocess
import tomllib


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def encode(data):
    return json.dumps(data, sort_keys=True, separators=(',', ':')).encode()


def identity(path, directory=False):
    info = path.lstat()
    require(not getattr(info, 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT,
            'unexpected reparse point')
    require(info.st_ino and (stat.S_ISDIR(info.st_mode) if directory else
                            stat.S_ISREG(info.st_mode) and info.st_nlink == 1),
            'unexpected store entry')
    if os.name == 'posix':
        require(info.st_uid == os.geteuid() and (not directory or info.st_mode & 0o077 == 0),
                'store must be private')
    return [info.st_dev, info.st_ino]


def save(store, state):
    pending = store / 'pending'
    with pending.open('xb') as out:
        out.write(encode(dict(state=state, checksum=digest(encode(state)))))
        out.flush()
        os.fsync(out.fileno())
    os.replace(pending, store / 'cycles.json')


def load(store, policy, *, migrate=False):
    ledger = store / 'cycles.json'
    identity(ledger)
    packet = json.loads(ledger.read_bytes())
    state = packet['state']
    require(state['schema'] == 1 and packet['checksum'] == digest(encode(state))
            and state['directory'] == identity(store, True) and (state['policy'] == policy or
                (migrate and state['policy'] == dict(policy, keep=3))),
            'ledger, store or policy changed')
    expected = {'cycles.json', 'active'}
    for report in state['reports']:
        if report['retired']:
            continue
        key = report['id']
        require(re.fullmatch('[0-9a-f]{32}', key) and key+'.log' not in expected, 'invalid log id')
        path = store / (key+'.log')
        require(identity(path) == report['file'] and path.stat().st_size == report['size'],
                'changed log')
        expected.add(path.name)
    require(set(os.listdir(store)) == expected, 'unknown or missing output')
    return state


@contextmanager
def history(root, *, migrate=False):
    policy = tomllib.loads((root / 'retention.toml').read_text(encoding='utf-8'))
    require(policy.pop('runner', None) == 'tools/run_headless.py'
            and set(policy) == {'keep', 'budget_bytes', 'peak_bytes', 'reserve_bytes'}
            and all(type(n) is int and n > 0 for n in policy.values())
            and policy['keep'] == 2 and 4096 <= policy['peak_bytes'] <= policy['budget_bytes'],
            'invalid headless retention policy')
    store = Path.home() / '.frostmere-headless-v1'
    require(store.is_absolute() and store == store.resolve() and '.git' not in store.parts
            and not any(os.path.lexists(p / '.git') for p in (store, *store.parents)),
            'use a physical home outside a checkout')
    if not migrate and not store.exists():
        store.mkdir(mode=0o700)
        save(store, dict(schema=1, directory=identity(store, True), policy=policy, reports=[]))
    identity(store, True)
    # A crash leaves the lock for explicit recovery. Never steal a lock.
    lock = store / 'active'
    lock.mkdir(mode=0o700)
    held = identity(lock, True)
    try:
        state = load(store, policy, migrate=migrate)
        book = History(store, state['policy'], state)
        if migrate:
            book.preflight(store.parent)
            groups = set()
            for row in state['reports']:
                group = tuple(row[k] for k in ('suite', 'platform', 'arch'))
                require(all(isinstance(v, str) and v for v in group), 'invalid group')
                groups.add(group)
                if not row['retired']:
                    path = store / (row['id']+'.log')
                    require(digest(path.read_bytes()) == row['sha256'], 'changed log content')
            book.check_state()
            if state['policy'] != policy:
                state['policy'] = book.policy = policy
                save(store, state)
            for suite, system, arch in sorted(groups):
                book.retire(dict(suite=suite, platform=system, arch=arch))
        yield book
    finally:
        require(identity(lock, True) == held, 'lock changed')
        lock.rmdir()


def revision(root):
    if (root / '.git').exists():
        return subprocess.check_output(['git', '-C', str(root), 'rev-parse', '--verify', 'HEAD'],
                                       timeout=10, stderr=subprocess.DEVNULL).decode().strip()
    return 'export-runner:' + digest((root / 'tools/run_headless.py').read_bytes())


class History:
    def __init__(self, store, policy, state):
        self.store, self.policy, self.state = store, policy, state

    def preflight(self, logs):
        require(not logs.resolve().is_relative_to(self.store), 'diagnostics must be separate')
        used = sum(p.stat().st_size for p in self.store.iterdir())
        used += (self.store / 'cycles.json').stat().st_size  # Atomic ledger replacement.
        peak = self.policy['peak_bytes']
        require(used + peak <= self.policy['budget_bytes'], 'retention budget exceeded')
        for folder in (self.store, logs):
            require(shutil.disk_usage(folder).free >= peak + self.policy['reserve_bytes'],
                    'free-space reserve exceeded')

    def check_state(self):
        require(self.store.resolve() == self.store and not any(
            os.path.lexists(p / '.git') for p in (self.store, *self.store.parents)),
            'store boundary changed')
        require(load(self.store, self.policy) == self.state, 'stale ledger or retirement plan')

    def set_hold(self, key, hold, reason):
        require(type(hold) is bool and reason.strip() and len(reason) <= 256,
                'supply an authorized decision and reason')
        self.check_state()
        for row in self.state['reports']:
            if row['id'] == key and not row['retired']:
                row.setdefault('decisions', []).append(dict(hold=hold, reason=reason))
                row['hold'] = hold
                save(self.store, self.state)
                return
        raise ValueError('no retained log with this ID')

    def record(self, result, path, source, command):
        self.check_state()
        group = dict(suite=result['name'], platform=platform.system(), arch=platform.machine())
        data = path.read_bytes()
        key = secrets.token_hex(16)
        target = self.store / (key+'.log')
        with target.open('xb') as out:
            out.write(data)
            out.flush()
            os.fsync(out.fileno())
        outcome = 'interrupted' if result['interrupted'] else 'passed' if result['passed'] else 'failed'
        row = dict(group, source=source, command=command,
                   exit_code=result['exit_code'], timed_out=result['timed_out'],
                   result=outcome, hold=not result['passed'], id=key, file=identity(target),
                   size=len(data), sha256=digest(data), retired=False)
        self.state['reports'].append(row)
        save(self.store, self.state)
        self.retire(group)

    def retire(self, group):
        completed = 0
        eligible = []
        for row in reversed(self.state['reports']):
            if any(row[k] != v for k, v in group.items()):
                continue
            if completed >= self.policy['keep'] and not row['hold'] and not row['retired']:
                eligible.append(row)
            if row['result'] != 'interrupted':
                completed += 1
        if not eligible:
            return
        # Recheck the full preview under the lock before the first removal.
        plan = digest(encode(self.state))
        print('Headless retirement preview', plan, [row['id'] for row in eligible], flush=True)
        self.check_state()
        for row in eligible:
            path = self.store / (row['id']+'.log')
            require(digest(path.read_bytes()) == row['sha256'], 'changed log content')
        for row in eligible:
            path = self.store / (row['id']+'.log')
            require(identity(path) == row['file'], 'changed log identity')
            path.unlink()
            row['retired'] = True
            row['plan'] = plan
        save(self.store, self.state)
        print('Retired headless logs', ', '.join(row['id'] for row in eligible))
