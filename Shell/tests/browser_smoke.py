"""Exercise the actual graphical Kyo executable through its WebDriver server.

Runs with a temporary profile and a loopback-only fixture server. Requires the
complete browser/helper build. A passing shell preview cannot satisfy this test.
"""
import argparse
import base64
import http.server
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile
import threading

ROOT = Path(__file__).resolve().parents[2]
helpers = runpy.run_path(str(ROOT / 'Tests/LibWebView/test-webdriver-delete-session.py'))
request = helpers['request']


class Fixture(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == '/redirect':
            self.send_response(302)
            self.send_header('Location', '/second')
            self.end_headers()
            return
        if self.path == '/favicon.ico':
            self.send_error(404)
            return
        title = 'Second fixture' if self.path == '/second' else 'Kyo navigation fixture'
        page = f'''<!doctype html><meta charset="utf-8"><title>{title}</title>
<style>body{{font:20px sans-serif;max-width:760px;margin:70px auto;color:#243c34;background:#f3f6f4}}button{{padding:14px}}</style>
<h1>{title}</h1><p>This page is served locally for Kyo integration checks.</p>
<button id="counter" onclick="this.textContent='Clicked';document.title='Button worked'">Check page input</button>
<a href="/second">Next page</a>'''.encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(page)))
        self.end_headers()
        self.wfile.write(page)

    def log_message(self, *args):
        pass


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('webdriver', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if (args.output / 'result.json').exists():
        parser.error('Choose an output directory without a previous result')
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Fixture)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f'http://127.0.0.1:{server.server_port}'
    env = os.environ.copy()
    env.setdefault('QT_QPA_PLATFORM', 'offscreen')
    with tempfile.TemporaryDirectory(prefix='kyo-browser-test-') as profile:
        process, port = helpers['launch_webdriver'](
            str(args.webdriver.resolve()), '--force-cpu-painting', '--profile-path', profile, env=env)
        session = None
        checks = []
        try:
            status, payload, raw = request(port, 'POST', '/session', {
                'capabilities': {'alwaysMatch': {'ladybird:headless': False}}})
            assert status == 200, raw
            session = payload['value']['sessionId']

            def command(method, endpoint, body=None):
                status, payload, raw = request(port, method, f'/session/{session}/{endpoint}', body)
                assert status == 200, raw
                return payload['value']

            def script(code):
                return command('POST', 'execute/sync', {'script': code, 'args': []})

            command('POST', 'url', {'url': base + '/first'})
            assert command('GET', 'title') == 'Kyo navigation fixture'
            script("localStorage.setItem('kyo-fixture','retained');document.cookie='kyo_fixture=yes; SameSite=Strict'")
            command('POST', 'url', {'url': base + '/redirect'})
            assert command('GET', 'url') == base + '/second'
            assert command('GET', 'title') == 'Second fixture'
            checks.append('navigation and HTTP redirect')
            command('POST', 'back', {})
            assert command('GET', 'title') == 'Kyo navigation fixture'
            command('POST', 'forward', {})
            assert command('GET', 'title') == 'Second fixture'
            checks.append('back and forward')
            command('POST', 'refresh', {})
            assert script("return localStorage.getItem('kyo-fixture')") == 'retained'
            cookies = command('GET', 'cookie')
            assert any(cookie['name'] == 'kyo_fixture' and cookie['value'] == 'yes' for cookie in cookies)
            checks.append('reload, local storage and cookie')
            element = command('POST', 'element', {'using': 'css selector', 'value': '#counter'})
            element_id = element['element-6066-11e4-a52e-4f735466cecf']
            command('POST', f'element/{element_id}/click', {})
            assert command('GET', 'title') == 'Button worked'
            checks.append('graphical page input and title update')
            screenshot = base64.b64decode(command('GET', 'screenshot'), validate=True)
            assert screenshot.startswith(b'\x89PNG\r\n\x1a\n')
            (args.output / 'page.png').write_bytes(screenshot)
            checks.append('actual web viewport screenshot')
            report = {'passed': checks, 'scope': 'graphical Kyo and real web engine',
                      'limitations': 'Does not verify shell mouse controls, split panes, private storage or downloads.'}
            (args.output / 'result.json').write_text(json.dumps(report, indent=2) + '\n')
            print(json.dumps(report, indent=2))
        finally:
            if session:
                try:
                    request(port, 'DELETE', f'/session/{session}')
                except (OSError, ValueError):
                    pass
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
            server.shutdown()
            server.server_close()


if __name__ == '__main__':
    main()
