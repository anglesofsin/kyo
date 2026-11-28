"""Exercise sidebar/panel/navigation regressions on a disposable X server and profile."""
import argparse
import http.server
import json
import os
from pathlib import Path
import runpy
import select
import shutil
import subprocess
import tempfile
import threading
import time

parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=False)
helpers = runpy.run_path('Tests/LibWebView/test-webdriver-delete-session.py')
fixture = runpy.run_path('Shell/tests/browser_smoke.py')['Fixture']
server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), fixture)
threading.Thread(target=server.serve_forever, daemon=True).start()
r, w = os.pipe()
with (args.output / 'display.log').open('wb') as log:
    display = subprocess.Popen(['Xvfb', '-displayfd', str(w), '-screen', '0', '1440x1000x24', '-nolisten', 'tcp'], pass_fds=(w,), stdout=log, stderr=log)
os.close(w)
assert select.select([r], [], [], 15)[0], 'Display timeout'
number = os.read(r, 32).decode().strip()
os.close(r)
xdotool = shutil.which('xdotool')
assert xdotool, 'xdotool is required'
env = {**os.environ, 'DISPLAY': ':' + number, 'QT_QPA_PLATFORM': 'xcb', 'QT_QUICK_BACKEND': 'software', 'FONTCONFIG_FILE': str(Path('Shell/fonts.conf').resolve()), 'LD_LIBRARY_PATH': Path('Build/release/kyo-runtime-library-path').read_text().strip()}
process = None
session = None
try:
    with tempfile.TemporaryDirectory(prefix='kyo-overlay-qa-') as profile, (args.output / 'browser.log').open('w+b') as log:
        process, port = helpers['launch_webdriver'](str(Path('Build/release/bin/ladybird-driver').resolve()), '--force-cpu-painting', '--profile-path', profile, env=env, output=log, stderr=subprocess.STDOUT)
        status, payload, raw = helpers['request'](port, 'POST', '/session', {'capabilities': {'alwaysMatch': {'ladybird:headless': False}}})
        assert status == 200, raw
        session = payload['value']['sessionId']
        def command(method, endpoint, body=None):
            status, payload, raw = helpers['request'](port, method, f'/session/{session}/{endpoint}', body)
            assert status == 200, raw
            return payload['value']
        def keys(value):
            subprocess.run([xdotool, 'key', '--clearmodifiers', value], env=env, check=True)
        def capture(name):
            subprocess.run(['import', '-display', ':' + number, '-window', 'root', str(args.output / (name + '.png'))], env=env, check=True, timeout=15)
        base = f'http://127.0.0.1:{server.server_port}'
        command('POST', 'url', {'url': base + '/first'})
        deadline = time.monotonic() + 8
        while time.monotonic() < deadline:
            windows = subprocess.run([xdotool, 'search', '--onlyvisible', '--name', 'Kyo navigation fixture'], env=env, capture_output=True, text=True)
            if windows.returncode == 0 and windows.stdout.splitlines():
                window = windows.stdout.splitlines()[0]
                break
            time.sleep(0.05)
        else:
            raise AssertionError('Window title did not synchronize with the loaded page')
        subprocess.run([xdotool, 'windowfocus', '--sync', window], env=env, check=True)
        time.sleep(0.4)  # Allow coalesced native metadata to reach the shell.
        handles = command('GET', 'window/handles')
        capture('01-page-and-footer')
        keys('ctrl+comma')
        time.sleep(0.4)
        assert command('GET', 'title') == 'Kyo navigation fixture'
        capture('02-settings-over-page')
        keys('Escape')
        keys('ctrl+l')
        time.sleep(0.2)
        capture('03-command-over-page')
        subprocess.run([xdotool, 'type', '--clearmodifiers', '--delay', '1', base + '/second'], env=env, check=True)
        keys('Return')
        seen = []
        deadline = time.monotonic() + 12
        while time.monotonic() < deadline:
            url = command('GET', 'url')
            seen.append(url)
            assert url not in ('about:blank', 'about:welcome', 'about:newtab'), seen
            if command('GET', 'title') == 'Second fixture':
                break
            time.sleep(0.05)
        else:
            raise AssertionError('Address-field navigation did not reach target')
        assert command('GET', 'window/handles') == handles, 'Navigation created an extra browsing window'
        capture('04-direct-navigation')
        keys('ctrl+t')
        time.sleep(0.2)
        assert command('GET', 'window/handles') == handles, 'Ctrl+T created an empty native tab'
        assert command('GET', 'url') == base + '/second'
        subprocess.run([xdotool, 'type', '--clearmodifiers', '--delay', '1', base + '/first?new-tab'], env=env, check=True)
        capture('05-new-tab-command-focused')
        keys('Return')
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            new_handles = command('GET', 'window/handles')
            if len(new_handles) == len(handles) + 1:
                break
            time.sleep(0.05)
        else:
            raise AssertionError('Typed new-tab command did not create exactly one page')
        added = next(handle for handle in new_handles if handle not in handles)
        command('POST', 'window', {'handle': added})
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            if command('GET', 'url') == base + '/first?new-tab' and command('GET', 'title') == 'Kyo navigation fixture':
                break
            time.sleep(0.05)
        else:
            raise AssertionError('New tab did not reach the typed address')
        time.sleep(0.7)  # Allow native frame presentation after WebDriver's load event.
        capture('06-new-page-from-command')
        keys('ctrl+s')
        time.sleep(0.3)
        subprocess.run([xdotool, 'mousemove', '--window', window, '18', '220'], env=env, check=True)
        time.sleep(0.5)
        capture('07-hidden-sidebar-native-edge')
        subprocess.run([xdotool, 'mousemove', '--window', window, '650', '220'], env=env, check=True)
        time.sleep(0.3)
        capture('08-sidebar-dismiss-grace')
        time.sleep(1.3)
        capture('09-sidebar-dismissed')

        (args.output / 'result.json').write_text(json.dumps({'checks': ['settings preserves original page', 'address command overlay', 'same-window navigation', 'Ctrl+T focuses input without creating an empty tab', 'submission creates exactly one target tab', 'no blank/home URL observed during address navigation'], 'observed_urls': seen, 'limitations': 'CPU/software Xvfb; screenshots require visual review, not GPU proof'}, indent=2))
        print('Sidebar/panel/navigation flow passed')
finally:
    if session:
        try:
            helpers['request'](port, 'DELETE', f'/session/{session}')
        except Exception:
            pass
    if process:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    display.terminate()
    display.wait(timeout=5)
    server.shutdown()
    server.server_close()
