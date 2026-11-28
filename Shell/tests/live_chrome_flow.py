"""Exercise live QML in a disposable X server; no web engine or desktop access."""
import argparse
import os
from pathlib import Path
import select
import shutil
import subprocess
import time

parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, required=True)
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
env = {**os.environ, 'DISPLAY': ':' + number, 'QT_QPA_PLATFORM': 'xcb', 'QT_QUICK_BACKEND': 'software', 'FONTCONFIG_FILE': str(Path('Shell/fonts.conf').resolve())}
process = None
try:
    with (args.output / 'preview.log').open('w') as log:
        process = subprocess.Popen(['Build/kyo-native/native/kyo-shell-preview', '--live-qml', '--media-preview'], env=env, stdout=log, stderr=subprocess.STDOUT)
        def xdo(*arguments):
            return subprocess.check_output([xdotool, *arguments], env=env, text=True).strip()
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            found = subprocess.run([xdotool, 'search', '--onlyvisible', '--name', 'Kyo — Shell Preview'], env=env, capture_output=True, text=True)
            if found.returncode == 0:
                window = found.stdout.splitlines()[0]
                break
            time.sleep(0.1)
        else:
            raise AssertionError('Preview window did not open')
        xdo('windowfocus', '--sync', window)
        def capture(name):
            time.sleep(0.25)
            assert process.poll() is None, 'Preview crashed'
            subprocess.run(['import', '-display', ':' + number, '-window', 'root', str(args.output / (name + '.png'))], env=env, check=True, timeout=10)
        time.sleep(0.5)
        capture('01-initial')
        xdo('mousemove', '--window', window, '1170', '27')
        time.sleep(0.15)
        xdo('click', '1')
        capture('01c-application-menu')
        xdo('mousemove', '--window', window, '1050', '330')
        time.sleep(0.4)
        capture('01d-layout-submenu')
        xdo('key', 'Escape')
        xdo('mousemove', '--window', window, '166', '125')
        xdo('click', '1')
        capture('01b-overflow-menu')
        xdo('key', 'Escape')
        # New-tab action opens the command input; typing requires no extra click.
        xdo('mousemove', '--window', window, '80', '135')
        xdo('click', '1')
        xdo('type', '--clearmodifiers', '--delay', '1', 'https://example.org/')
        capture('02-command-typed')
        xdo('key', 'Return')
        capture('03-navigation-reducer')
        # Native macOS-style controls expose only their own hovered glyph.
        xdo('mousemove', '--window', window, '21', '27')
        capture('04-close-hover')
        # Exercise compact layout, settings overlay and escape recovery.
        xdo('windowsize', window, '720', '520')
        xdo('key', '--clearmodifiers', 'ctrl+comma')
        capture('05-compact-settings')
        xdo('key', 'Escape')
        capture('06-compact-recovered')
        xdo('mousemove', '--window', window, '690', '27')
        time.sleep(0.15)
        xdo('click', '1')
        capture('07-compact-application-menu')
        xdo('key', 'Escape')
    diagnostics = (args.output / 'preview.log').read_text()
    assert not any(term in diagnostics for term in ('QML:', 'ReferenceError', 'TypeError', 'Cannot open:')), diagnostics
    (args.output / 'scope.txt').write_text('Live QML interaction and captures only; navigation is Rust reducer state, without Ladybird rendering. Review screenshots for exact appearance.\n')
    print('Live chrome interaction completed without QML errors or crashes')
finally:
    if process and process.poll() is None:
        process.terminate()
        process.wait(timeout=10)
    display.terminate()
    display.wait(timeout=10)
