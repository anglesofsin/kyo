"""Final-build reader integration check on disposable Xvfb/profile, never the desktop.

Requires built Kyo/WebDriver, Xvfb and xdotool. Run after the final compilation.
"""
import argparse
import http.server
import json
import os
from pathlib import Path
import runpy
import select
import subprocess
import tempfile
import threading
import time

parser = argparse.ArgumentParser()
parser.add_argument("--output", type=Path, required=True)
args = parser.parse_args()
args.output.mkdir(parents=True, exist_ok=False)
helpers = runpy.run_path("Tests/LibWebView/test-webdriver-delete-session.py")
request = helpers["request"]

class Fixture(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        paragraphs = "".join("<p>" + ("This is an original local article for testing reader extraction, readability and preserving the original document. " * 6) + "</p>" for _ in range(12))
        body = ("<!doctype html><meta charset=utf-8><title>Kyo Reader QA</title><main><article><h1>Kyo Reader QA</h1>" + paragraphs + '<a href="javascript:window.qaUnsafe=true" onclick="window.qaUnsafe=true">Unsafe fixture link</a><a href="https://example.org/">Safe fixture link</a></article></main><input id=qaInput value="Keep my text">').encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *_):
        pass

server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Fixture)
threading.Thread(target=server.serve_forever, daemon=True).start()
read_fd, write_fd = os.pipe()
with (args.output / "display.log").open("wb") as log:
    display = subprocess.Popen(["Xvfb", "-displayfd", str(write_fd), "-screen", "0", "1440x1000x24", "-nolisten", "tcp"], pass_fds=(write_fd,), stdout=log, stderr=log)
os.close(write_fd)
assert select.select([read_fd], [], [], 15)[0], "Display timeout"
number = os.read(read_fd, 32).decode().strip()
os.close(read_fd)
env = {**os.environ, "DISPLAY": ":" + number, "QT_QPA_PLATFORM": "xcb", "QT_QUICK_BACKEND": "software", "FONTCONFIG_FILE": str(Path("Shell/fonts.conf").resolve()), "LD_LIBRARY_PATH": Path("Build/release/kyo-runtime-library-path").read_text().strip()}
process = None
session = None
try:
    with tempfile.TemporaryDirectory(prefix="kyo-reader-qa-") as profile:
        process, port = helpers["launch_webdriver"](str(Path("Build/release/bin/ladybird-driver").resolve()), "--force-cpu-painting", "--profile-path", profile, env=env)
        status, payload, raw = request(port, "POST", "/session", {"capabilities": {"alwaysMatch": {"ladybird:headless": False}}})
        assert status == 200, raw
        session = payload["value"]["sessionId"]
        def command(method, endpoint, body=None):
            status, payload, raw = request(port, method, f"/session/{session}/{endpoint}", body)
            assert status == 200, raw
            return payload["value"]
        def script(code):
            return command("POST", "execute/sync", {"script": code, "args": []})
        command("POST", "url", {"url": f"http://127.0.0.1:{server.server_port}/"})
        script("const attach=Element.prototype.attachShadow;Element.prototype.attachShadow=function(options){const root=attach.call(this,options);if(this.localName==='kyo-reader-view')window.qaReaderRoot=root;return root;};qaInput.value='Unsaved original text';")
        window = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--name", "Kyo Reader QA"], env=env, text=True).splitlines()[0]
        subprocess.run(["xdotool", "windowfocus", "--sync", window, "key", "ctrl+alt+r"], env=env, check=True)
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if script("return !!window.qaReaderRoot && document.body.inert;"):
                break
            time.sleep(0.1)
        else:
            raise AssertionError("Reader did not open")
        assert script("return qaReaderRoot.querySelectorAll('script,iframe,object,embed,[onclick]').length===0;")
        assert script("return Array.from(qaReaderRoot.querySelectorAll('a[href]')).every(a=>/^https?:/.test(a.href));")
        assert script("return qaReaderRoot.querySelector('article').textContent.length>500;")
        assert script("return qaReaderRoot.querySelector('[role=dialog][aria-modal=true]')!==null;")
        assert script("return Array.from(qaReaderRoot.querySelectorAll('button')).every(button=>button.getAttribute('aria-label'));")
        assert script("const buttons=qaReaderRoot.querySelectorAll('button');buttons[buttons.length-1].focus();return qaReaderRoot.activeElement===buttons[buttons.length-1];")
        subprocess.run(["xdotool", "key", "Tab"], env=env, check=True)
        assert script("return qaReaderRoot.activeElement===qaReaderRoot.querySelector('button');")
        subprocess.run(["import", "-display", ":" + number, "-window", "root", str(args.output / "reader.png")], env=env, check=True)
        subprocess.run(["xdotool", "key", "Escape"], env=env, check=True)
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline and script("return document.body.inert;"):
            time.sleep(0.1)
        assert script("return !document.body.inert && !document.querySelector('kyo-reader-view') && qaInput.value==='Unsaved original text';")
        (args.output / "result.json").write_text(json.dumps({"checks": ["native reader shortcut", "article extraction", "unsafe elements removed", "web-only reader links", "Escape restores original document and unsaved input", "reader focus wraps within dialog", "reader controls have accessible names"], "rendering": "software on isolated Xvfb"}, indent=2))
finally:
    if session:
        try:
            request(port, "DELETE", f"/session/{session}")
        except Exception:
            pass
    if process:
        process.terminate()
        try:
            process.wait(timeout=10)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    display.terminate()
    display.wait(timeout=5)
    server.shutdown()
    server.server_close()
