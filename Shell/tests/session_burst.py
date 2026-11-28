"""Validate bounded session-save bursts, final flush, and private-mode isolation."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser()
parser.add_argument('core', type=Path)
args = parser.parse_args()
core = str(args.core.resolve())
with tempfile.TemporaryDirectory(prefix='kyo-session-burst-') as directory:
    path = Path(directory) / 'session.json'
    commands = (json.dumps({'type': 'toggle_sidebar'}) + '\n') * 301
    started = time.monotonic()
    result = subprocess.run([core, '--session', str(path)], input=commands, capture_output=True, text=True, timeout=20)
    elapsed = time.monotonic() - started
    assert result.returncode == 0, result.stderr
    assert not result.stderr, result.stderr
    responses = [json.loads(line) for line in result.stdout.splitlines()]
    assert len(responses) == 302
    assert all(not response.get('error') for response in responses)
    assert json.loads(path.read_text()) == responses[-1]['state'], 'Shutdown did not flush the exact final state'
    private_path = Path(directory) / 'private.json'
    private = subprocess.run([core, '--private', '--session', str(private_path)], input=commands, capture_output=True, text=True, timeout=20)
    assert private.returncode == 0, private.stderr
    assert not private_path.exists(), 'Private mode wrote a session'
    assert not list(Path(directory).glob('*.tmp')), 'Temporary save file was left behind'
    print(json.dumps({'commands': 301, 'seconds': round(elapsed, 3), 'final_snapshot_matches': True, 'private_mode_did_not_persist': True}))
