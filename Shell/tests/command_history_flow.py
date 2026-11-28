"""Exercise live QML in a disposable X server; no web engine or desktop access."""
import argparse
import os
from pathlib import Path
import select
import shutil
import subprocess
import time
import json
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--dark', action='store_true')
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
profile = tempfile.TemporaryDirectory(prefix='kyo-command-history-')
core = 'Build/kyo-native/cargo/release/kyo-core'
initial = json.loads(subprocess.run([core], input='', capture_output=True, text=True, check=True).stdout.splitlines()[0])['state']
commands = [{'type': 'engine_update', 'id': initial['active_tab'], 'url': 'https://' + name + '.example/', 'title': name.title() + ' fixture', 'loading': False} for name in ['one', 'two', 'three']]
commands.append({'type': 'bookmark'})
seed = subprocess.run([core], input=''.join(json.dumps(command)+'\n' for command in commands), capture_output=True, text=True, check=True)
state = json.loads(seed.stdout.splitlines()[-1])['state']
if args.dark:
    for space in state['spaces']: space['look']['mode'] = 'dark'
session = Path(profile.name) / 'session.json'
session.write_text(json.dumps(state))
session.chmod(0o600)
process = None
try:
    with (args.output / 'preview.log').open('w') as log:
        process = subprocess.Popen(['Build/kyo-native/native/kyo-shell-preview', '--live-qml', '--session-file', str(session)], env=env, stdout=log, stderr=subprocess.STDOUT)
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
            time.sleep(0.4)
            assert process.poll() is None, 'Preview crashed'
            subprocess.run(['import', '-display', ':' + number, '-window', 'root', str(args.output / (name + '.png'))], env=env, check=True, timeout=10)
        time.sleep(0.5)
        xdo('key', '--clearmodifiers', 'ctrl+k')
        xdo('type', '--clearmodifiers', '--delay', '1', 'settings')
        capture('01-command-results')
        xdo('key', 'Return')
        capture('02-command-opened-settings')
        xdo('mousemove', '--window', window, '320', '343', 'click', '1')
        capture('02a-settings-privacy')
        xdo('mousemove', '--window', window, '386', '92', 'click', '1')
        capture('02b-settings-back')
        xdo('key', '--clearmodifiers', 'alt+Right')
        capture('02c-settings-forward')
        xdo('key', 'Escape')
        xdo('key', '--clearmodifiers', 'ctrl+k')
        xdo('type', '--clearmodifiers', '--delay', '1', 'toggle sidebar')
        xdo('key', 'Return')
        capture('02b-command-toggled-sidebar')
        assert json.loads(session.read_text())['preferences']['sidebar_visible'] is False, 'Palette did not execute the selected action'
        xdo('key', '--clearmodifiers', 'ctrl+s')
        time.sleep(0.2)
        xdo('key', '--clearmodifiers', 'ctrl+h')
        capture('03-history')
        xdo('mousemove', '--window', window, '340', '226', 'click', '1')
        xdo('mousemove', '--window', window, '429', '226', 'click', '1')
        capture('04-selected-history')
        xdo('mousemove', '--window', window, '360', '274', 'click', '1')
        capture('05-background-tabs')
        saved = json.loads(session.read_text())
        assert len(saved['tabs']) == 4 and saved['active_tab'] == initial['active_tab'], 'Background opening changed the active tab or count'
        xdo('mousemove', '--window', window, '500', '355', 'click', '3')
        capture('06-selection-menu')
        xdo('key', 'Escape')
        xdo('mousemove', '--window', window, '857', '274', 'click', '1')
        capture('07-confirm-removal')
        xdo('mousemove', '--window', window, '662', '441', 'click', '1')
        capture('08-cancel-preserves-history')
        assert len(json.loads(session.read_text())['history']) == 3
        xdo('mousemove', '--window', window, '857', '274', 'click', '1')
        time.sleep(0.2)
        xdo('mousemove', '--window', window, '750', '441', 'click', '1')
        capture('09-confirmed-removal')
        saved = json.loads(session.read_text())
        assert not saved['history'] and len(saved['bookmarks']) == 1 and len(saved['tabs']) == 4, 'Removal affected the wrong collections'
        xdo('key', '--clearmodifiers', 'ctrl+k')
        xdo('type', '--clearmodifiers', '--delay', '1', 'no-such-command')
        xdo('key', 'Return')
        capture('10-unknown-command')
        assert len(json.loads(session.read_text())['tabs']) == 4
    diagnostics = (args.output / 'preview.log').read_text()
    assert not any(term in diagnostics for term in ('QML:', 'ReferenceError', 'TypeError', 'Cannot open:')), diagnostics
    (args.output / 'result.json').write_text(json.dumps({'scope': 'OpenGL live QML plus Rust state; no web engine', 'background_open_preserves_active': True, 'cancel_preserves_history': True, 'confirmed_removal_keeps_tabs_and_bookmarks': True, 'unknown_command_does_not_navigate': True}, indent=2))
    print('Command palette and bulk-history live flow passed')
finally:
    if process and process.poll() is None:
        process.terminate()
        process.wait(timeout=10)
    display.terminate()
    display.wait(timeout=10)
    profile.cleanup()
