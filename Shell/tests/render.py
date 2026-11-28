"""Capture the real Qt shell on a disposable X server, without a desktop session.

This exercises Qt's OpenGL scene graph (Mesa software rasterization by default),
including shaders. It does not load Ladybird or validate web rendering.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("preview", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--session", type=Path)
parser.add_argument("--live-qml", action="store_true")
parser.add_argument("--media-preview", action="store_true")
parser.add_argument("--all-settings", action="store_true")
args = parser.parse_args()
source = Path(__file__).resolve().parents[1] / "native" / "qml"
def source_hash():
    files = sorted((p for p in source.rglob("*") if p.is_file() and p.suffix in (".qml", ".svg", ".png", ".ttf")), key=str)
    return hashlib.sha256("".join(hashlib.sha256(p.read_bytes()).hexdigest() for p in files).encode()).hexdigest()[:16]
starting_hash = source_hash()

xvfb = shutil.which("Xvfb")
if not xvfb:
    parser.error("Xvfb is required for isolated OpenGL rendering")
if args.output.exists() and any(args.output.glob("[0-9][0-9]-*.png")):
    parser.error("Choose an output directory without existing captures")
args.output.mkdir(parents=True, exist_ok=True)
read_fd, write_fd = os.pipe()
with (args.output / "xvfb.log").open("wb") as log:
    server = subprocess.Popen(
        [xvfb, "-displayfd", str(write_fd), "-screen", "0", "1440x1000x24", "-nolisten", "tcp"],
        pass_fds=(write_fd,), stdout=log, stderr=log,
    )
    os.close(write_fd)
    try:
        import select
        if not select.select([read_fd], [], [], 15)[0]:
            raise RuntimeError("Isolated display did not start within 15 seconds")
        display = os.read(read_fd, 64).decode().strip()
        if not display.isdigit():
            raise RuntimeError("Isolated display failed; inspect xvfb.log")
        env = os.environ.copy()
        env.pop("QT_QUICK_BACKEND", None)
        env.update(DISPLAY=":" + display, QT_QPA_PLATFORM="xcb", QSG_RHI_BACKEND="opengl",
                   LIBGL_ALWAYS_SOFTWARE="1", QSG_INFO="1")
        with (args.output / "render.log").open("wb") as render_log:
            command = [str(args.preview.resolve()), "--require-opengl", "--capture", str(args.output.resolve())]
            if args.live_qml:
                command.append("--live-qml")
            if args.media_preview:
                command.append("--media-preview")
            if args.all_settings:
                command.append("--audit-all-settings")
            if args.session:
                command += ["--session-file", str(args.session.resolve())]
            result = subprocess.run(command,
                                    env=env, stdout=render_log, stderr=subprocess.STDOUT, timeout=60)
        if result.returncode:
            raise RuntimeError(f"Qt capture failed ({result.returncode}); inspect render.log")
        diagnostics = (args.output / "render.log").read_text(errors="replace")
        if "Kyo:" in diagnostics or "QML:" in diagnostics:
            raise RuntimeError("Qt reported an application error; inspect render.log")
        images = sorted(args.output.glob("[0-9][0-9]-*.png"))
        expected_scenes = 43 if args.all_settings else 17
        if len(images) != expected_scenes or any(image.stat().st_size < 1024 for image in images):
            raise RuntimeError(f"Expected {expected_scenes} nonempty Qt captures; got {len(images)}")
        digest = source_hash()
        if digest != starting_hash:
            raise RuntimeError("QML changed during capture; repeat against a stable source snapshot")
        startup = json.loads((args.output / "startup.json").read_text())
        if args.live_qml:
            expected = (source / "Shell.qml").resolve().as_uri()
            if startup["resource"] != expected:
                raise RuntimeError("Live preview did not load QML from the checkout")
        elif f"/kyo/{digest}/" not in startup["resource"]:
            raise RuntimeError("The captures use older QML sources. Rebuild the preview before validating this checkout.")
        (args.output / "validation.json").write_text(json.dumps({"qml_source_hash": digest, "resource": startup["resource"], "scenes": len(images), "graphics_api": startup["graphics_api"]}, indent=2) + "\n")
        print(f"Captured {len(images)} scenes through the OpenGL renderer in {args.output}")
    finally:
        os.close(read_fd)
        server.terminate()
        try:
            server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            server.kill()
            server.wait()
