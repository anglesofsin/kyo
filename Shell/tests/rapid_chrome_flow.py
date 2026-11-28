"""Exercise live QML in a disposable X server; no web engine or desktop access."""
import argparse
import os
from pathlib import Path
import select
import shutil
import subprocess
import time
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--native', action='store_true', help='Exercise the rebuilt full browser with a disposable profile')
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=False)
xdotool = shutil.which('xdotool')
if not xdotool:
    raise SystemExit('xdotool is required')
r, w = os.pipe()
display = subprocess.Popen(['Xvfb', '-displayfd', str(w), '-screen', '0', '1440x1000x24', '-nolisten', 'tcp'], pass_fds=(w,), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
os.close(w)
assert select.select([r], [], [], 10)[0]
number = os.read(r, 32).decode().strip()
os.close(r)
env = {**os.environ, 'DISPLAY': ':' + number, 'QT_QPA_PLATFORM': 'xcb', 'QSG_RHI_BACKEND': 'opengl', 'LIBGL_ALWAYS_SOFTWARE': '1', 'FONTCONFIG_FILE': str(Path('Shell/fonts.conf').resolve())}
import http.server
import threading
class Fixture(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/favicon.ico':
            self.send_error(404)
            return
        page = b'<!doctype html><title>Kyo rapid fixture</title><body style="background:#e6eeea;font:20px sans-serif;padding:70px"><h1>Local rapid-navigation fixture</h1><button onclick="this.textContent=String(Number(this.textContent)+1);document.title=String(1000+Number(this.textContent))">0</button>'
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(page)))
        self.end_headers()
        self.wfile.write(page)
    def log_message(self, *args): pass
fixture = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Fixture)
threading.Thread(target=fixture.serve_forever, daemon=True).start()
origin = f'http://127.0.0.1:{fixture.server_port}'
process = None
profile = tempfile.TemporaryDirectory(prefix="kyo-rapid-profile-")
try:
    with (args.output / 'preview.log').open('w') as log:
        command = ['Build/kyo-native/native/kyo-shell-preview', '--live-qml', '--media-preview', '--session-file', str(Path(profile.name) / 'session.json')]
        if args.native:
            env['KYO_ENABLE_GPU'] = '0'  # CPU web painting, OpenGL chrome on the isolated X server.
            env['XDG_CONFIG_HOME'] = profile.name + '/config'
            env['XDG_DATA_HOME'] = profile.name + '/data'
            command = ['Shell/run-kyo', '--profile-path', profile.name + '/browser', origin + '/']
        process = subprocess.Popen(command, env=env, stdout=log, stderr=subprocess.STDOUT)
        def xdo(*arguments):
            return subprocess.check_output([xdotool, *arguments], env=env, text=True).strip()
        deadline = time.monotonic() + (40 if args.native else 10)
        while time.monotonic() < deadline:
            found = subprocess.run([xdotool, 'search', '--onlyvisible', '--name', 'Kyo' if args.native else 'Kyo — Shell Preview'], env=env, capture_output=True, text=True)
            if found.returncode == 0:
                window = found.stdout.splitlines()[0]
                break
            time.sleep(0.1)
        else:
            raise AssertionError('Preview window did not open')
        xdo('windowsize', window, '1200', '800')
        xdo('windowfocus', '--sync', window)
        def capture(name):
            time.sleep(0.8 if args.native else 0.25)
            assert process.poll() is None, 'Preview crashed'
            subprocess.run(['import', '-display', ':' + number, '-window', 'root', str(args.output / (name + '.png'))], env=env, check=True, timeout=10)
        time.sleep(0.5)
        import json
        rounds = []
        for label, keys, count in [("sidebar", "ctrl+s", 150), ("command", "ctrl+t Escape", 100), ("settings", "ctrl+comma Escape", 70), ("history", "ctrl+h Escape", 60), ("bookmarks", "ctrl+shift+o Escape", 60), ("downloads", "ctrl+j Escape", 60)]:
            begin = time.monotonic()
            xdo('key', '--clearmodifiers', '--repeat', str(count), '--delay', '3', *keys.split())
            xdo('key', 'Escape')
            capture(label)
            rounds.append({"flow": label, "events": count, "elapsed_seconds": round(time.monotonic()-begin, 3)})
        # Repeated concrete submissions exercise tab creation/closure rather than only the command popup.
        for i in range(30):
            xdo('key', '--clearmodifiers', 'ctrl+t')
            xdo('type', '--clearmodifiers', '--delay', '0', f'{origin}/stress/{i}')
            xdo('key', 'Return', 'ctrl+w')
        capture('tab-cycles')
        xdo('windowfocus', '--sync', window)
        time.sleep(0.3)
        xdo('key', '--clearmodifiers', 'ctrl+comma')
        time.sleep(1.0 if args.native else 0.2)
        capture('responsive-after-stress')
        state_files = list(Path(profile.name).rglob('session.json'))
        assert len(state_files) == 1, 'Expected a single isolated shell session'
        saved = json.loads(state_files[0].read_text())
        assert len(saved['tabs']) == 1, f"Rapid creation/closure left {len(saved['tabs'])} tabs"
        if args.native:
            assert saved['tabs'][0]['url'] == origin + '/', 'Original native tab was not restored'
            xdo('key', 'Escape')
            time.sleep(0.4)
            xdo('mousemove', '--window', window, '285', '253')
            xdo('click', '1')
            deadline = time.monotonic() + 4
            while time.monotonic() < deadline:
                if '1001' in xdo('getwindowname', window): break
                time.sleep(0.1)
            else: raise AssertionError('Page input did not reach the local fixture after rapid panel cycles')
            capture('page-input-after-stress')
        (args.output / 'timings.json').write_text(json.dumps(rounds, indent=2))
    diagnostics = (args.output / 'preview.log').read_text()
    assert not any(term in diagnostics for term in ('QML:', 'ReferenceError', 'TypeError', 'Cannot open:')), diagnostics
    report = {'native_browser': args.native, 'burst_cycles': sum(r['events'] for r in rounds), 'concrete_tab_cycles': 30, 'final_tab_count': len(saved['tabs']), 'qml_errors': False, 'page_input_verified': args.native, 'scope': 'Disposable X server; CPU web painting and Mesa OpenGL chrome; not a hardware GPU frame-time benchmark'}
    (args.output / 'result.json').write_text(json.dumps(report, indent=2))
    print(json.dumps(report))
finally:
    if process and process.poll() is None:
        process.terminate()
        process.wait(timeout=10)
    display.terminate()
    display.wait(timeout=10)
    profile.cleanup()
    fixture.shutdown()
