"""Exercise local configuration/IPC with dummy input backends, never real input."""
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import time
import tomllib

binary = str(Path(sys.argv[1]).resolve())
with tempfile.TemporaryDirectory(prefix='hopscot-smoke-') as temporary:
    root = Path(temporary)
    runtime = root / 'runtime'
    runtime.mkdir(mode=0o700)
    env = dict(os.environ, XDG_RUNTIME_DIR=str(runtime),
               XDG_CONFIG_HOME=str(root / 'config'), XDG_CACHE_HOME=str(root / 'cache'))
    config = root / 'config' / 'hopscot' / 'config.toml'
    daemon_args = [binary, '--capture-backend', 'dummy', '--emulation-backend', 'dummy',
                   '--port', '0', 'daemon']

    def cli(*arguments):
        result = subprocess.run([binary, 'cli', *arguments], env=env, text=True,
                                capture_output=True, timeout=5)
        assert result.returncode == 0, (arguments, result.stderr)
        return result.stdout.strip()

    def start(log):
        (runtime / 'lan-mouse-socket.sock').unlink(missing_ok=True)
        process = subprocess.Popen(daemon_args, env=env, stdout=log, stderr=log)
        deadline = time.monotonic() + 15
        while not (runtime / 'lan-mouse-socket.sock').exists():
            if process.poll() is not None:
                details = (root / 'daemon.log').read_text()[-3000:]
                raise AssertionError('Dummy daemon exited before creating IPC socket:\n' + details)
            if time.monotonic() >= deadline:
                process.terminate()
                process.wait(timeout=5)
                raise AssertionError('Dummy daemon did not create IPC socket')
            time.sleep(0.05)
        return process

    def stop(process):
        process.send_signal(signal.SIGINT)
        try:
            code = process.wait(timeout=10)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            raise AssertionError('Dummy daemon did not stop after SIGINT')
        assert code == 0, f'Dummy daemon exit code: {code}'

    with (root / 'daemon.log').open('w') as log:
        process = start(log)
        try:
            fingerprint = cli('fingerprint')
            assert re.fullmatch(r'[0-9a-f]{2}(?::[0-9a-f]{2}){31}', fingerprint)
            cli('authorize-key', 'smoke-peer', fingerprint)
            cli('add-client', '--ips', '127.0.0.2')
            listing = cli('list')
            match = re.search(r'id (\d+):', listing)
            assert match, listing
            handle = match.group(1)
            cli('set-position', handle, 'right')
            cli('save-config')
            deadline = time.monotonic() + 5
            while True:
                data = tomllib.loads(config.read_text())
                if data.get('authorized_fingerprints', {}).get(fingerprint) == 'smoke-peer' and data.get('clients', [{}])[0].get('position') == 'right':
                    break
                assert time.monotonic() < deadline, 'Configuration was not persisted'
                time.sleep(0.05)
        finally:
            stop(process)
        process = start(log)
        try:
            assert cli('fingerprint') == fingerprint, 'Identity changed after restart'
            assert '(right)' in cli('list'), 'Client did not survive restart'
        finally:
            stop(process)
    result = subprocess.run([binary, 'cli', 'fingerprint'], env=env,
                            capture_output=True, timeout=5)
    assert result.returncode != 0, 'Fingerprint command hid an unavailable daemon'
print('PASS: dummy daemon, fingerprint, peer authorization, client configuration, persistence, restart and unavailable-daemon error.')
