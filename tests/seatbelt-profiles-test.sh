#!/bin/sh
# platform: macOS-only -- exercises the release binary's composed Seatbelt profiles through the real sandbox-exec
# spec: patches/0006-seatbelt-policies.patch -- network, read restriction and write mode must compose on 10.9
# usage: CODEX_SANDBOX_TEST_BINARY=/absolute/path/to/codex sh tests/seatbelt-profiles-test.sh
# The acceptance job supplies the candidate binary; no installed Codex is silently substituted.
set -eu
[ -n "${CODEX_SANDBOX_TEST_BINARY:-}" ] || { echo 'SKIP: no candidate sandbox binary'; exit 77; }
[ "$(uname -m)" = x86_64 ] || { echo 'SKIP: candidate is x86_64; no Rosetta'; exit 77; }
[ -x "$CODEX_SANDBOX_TEST_BINARY" ] || { echo 'candidate sandbox binary is not executable' >&2; exit 1; }
python=$(command -v python3 || command -v python || true)
[ -n "$python" ] || { echo 'sandbox acceptance needs Python for a local socket probe' >&2; exit 1; }
exec "$python" - "$CODEX_SANDBOX_TEST_BINARY" <<'PY'
from __future__ import print_function
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading

binary = os.path.realpath(sys.argv[1])
# Process sandboxes deliberately grant /tmp scratch access; put the canary elsewhere.
root = os.path.realpath(tempfile.mkdtemp(prefix='codex-seatbelt-', dir=os.path.expanduser('~')))
workspace = os.path.join(root, 'workspace')
home = os.path.join(root, 'codex-home')
os.mkdir(workspace)
os.mkdir(home)
secret = os.path.join(root, 'outside')
with open(secret, 'w') as f:
    f.write('outside workspace\n')
listener = socket.socket()
listener.bind(('127.0.0.1', 0))
listener.listen(16)
port = listener.getsockname()[1]
failures = []

def run(profile, args):
    env = os.environ.copy()
    env['CODEX_HOME'] = home
    child = subprocess.Popen([binary, 'sandbox', '-C', workspace,
        '--permission-profile', profile, '--'] + args, env=env,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, preexec_fn=os.setsid)
    timed_out = [False]
    def expire():
        timed_out[0] = True
        try:
            os.killpg(child.pid, signal.SIGKILL)
        except OSError:
            pass  # The process group may have exited as the timer fired.
    timer = threading.Timer(20, expire)
    timer.start()
    try:
        out, err = child.communicate()
    finally:
        timer.cancel()
    return child.returncode, out.decode('utf-8', 'replace'), err.decode('utf-8', 'replace'), timed_out[0]

def check(profile, label, args, allowed):
    rc, out, err, timed_out = run(profile, args)
    # A parser, launch, signal or timeout failure must never pass as a denial.
    passed = not timed_out and (rc == 0 if allowed else rc > 0 and
        ('Operation not permitted' in err or 'Permission denied' in err))
    if not passed:
        failures.append('%s %s: exit %s, timeout=%s, stdout=%s stderr=%s' % (profile, label, rc, timed_out, out, err))
    print('%s %s %s' % ('PASS' if passed else 'FAIL', profile, label))

try:
    profiles = []
    config = ['default_permissions = "p0"']
    for restricted in (False, True):
        for writable in (False, True):
            for network in (False, True):
                name = 'p%d' % len(profiles)
                profiles.append((name, restricted, writable, network))
                config += ['[permissions.%s.filesystem]' % name]
                if restricted:
                    config += ['":minimal" = "read"']
                else:
                    config += ['"/" = "read"']
                config += ['%s = "%s"' % (json.dumps(workspace), 'write' if writable else 'read'),
                    '[permissions.%s.network]' % name, 'enabled = %s' % str(network).lower()]
    with open(os.path.join(home, 'config.toml'), 'w') as f:
        f.write('\n'.join(config) + '\n')
    for name, restricted, writable, network in profiles:
        check(name, 'process startup', ['/usr/bin/true'], True)
        check(name, 'workspace write', ['/usr/bin/touch', os.path.join(workspace, name)], writable)
        check(name, 'outside write denied', ['/usr/bin/touch', os.path.join(root, name)], False)
        check(name, 'outside read', ['/bin/cat', secret], not restricted)
        # Probe only the local listener; no external network or DNS is involved.
        check(name, 'loopback network', ['/usr/bin/nc', '-v', '-z', '-w', '2', '127.0.0.1', str(port)], network)
        check(name, 'workspace rename denied', ['/bin/mv', workspace, os.path.join(root, 'relocated-' + name)], False)
finally:
    listener.close()
    shutil.rmtree(root)
if failures:
    print('\n'.join(failures), file=sys.stderr)
    sys.exit(1)
print('seatbelt-profiles: all eight composed profiles preserve startup and confinement')
PY
