"""Run the Qt interaction suite on a disposable display, without Ladybird."""
import argparse
import os
from pathlib import Path
import select
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("--binary", type=Path, default=Path("Build/kyo-native/native/kyo-shell-test"))
parser.add_argument("--log", type=Path, default=Path("Build/ui-isolated.log"))
parser.add_argument("tests", nargs="*")
args = parser.parse_args()
args.log.parent.mkdir(parents=True, exist_ok=True)
r, w = os.pipe()
server = subprocess.Popen(["Xvfb", "-displayfd", str(w), "-screen", "0", "1440x1000x24", "-nolisten", "tcp"], pass_fds=(w,), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
os.close(w)
try:
    if not select.select([r], [], [], 10)[0]:
        raise RuntimeError("Isolated display did not start")
    number = os.read(r, 32).decode().strip()
    if not number.isdigit():
        raise RuntimeError("Invalid isolated display number")
    env = {**os.environ, "DISPLAY": ":" + number, "KYO_TEST_LIVE_QML": "1", "QT_QPA_PLATFORM": "xcb", "QT_QUICK_BACKEND": "software", "FONTCONFIG_FILE": str(Path("Shell/fonts.conf").resolve())}
    env.pop("WAYLAND_DISPLAY", None)
    with args.log.open("w") as log:
        result = subprocess.run([str(args.binary.resolve()), *args.tests], env=env, stdout=log, stderr=subprocess.STDOUT, timeout=240)
    print(f"Qt interaction suite exit: {result.returncode}; log: {args.log}")
    raise SystemExit(result.returncode)
finally:
    os.close(r)
    server.terminate()
    server.wait(timeout=10)
