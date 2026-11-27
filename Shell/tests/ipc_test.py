"""Integration checks against the real Rust process, with isolated temporary data."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

BINARY = str(Path(sys.argv.pop(1)).resolve()) if len(sys.argv) > 1 else "kyo-core"

class CoreIPC(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="kyo-test-")
        self.path = Path(self.directory.name) / "profile" / "session.json"
        self.processes = []

    def tearDown(self):
        for process in self.processes:
            if process.poll() is None:
                process.communicate(timeout=5)
        self.directory.cleanup()

    def start(self, private=False, compact=False):
        args = [BINARY, "--session", str(self.path)]
        if private:
            args.append("--private")
        if compact:
            args.append("--compact-queries")
        process = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        self.processes.append(process)
        return process

    def read(self, process):
        return json.loads(process.stdout.readline())

    def send(self, process, command):
        process.stdin.write(json.dumps(command) + "\n")
        process.stdin.flush()
        return self.read(process)

    def test_compact_queries_preserve_state_and_legacy_protocol(self):
        process = self.start(compact=True)
        initial = self.read(process)
        query = self.send(process, {"type": "query", "text": "New"})
        self.assertTrue(query["query"])
        self.assertNotIn("state", query)
        self.assertNotIn("shortcut_catalog", query)
        self.assertTrue(query["suggestions"])
        response = self.send(process, {"type": "select_tab", "id": initial["state"]["active_tab"]})
        self.assertEqual([(t["id"], t["url"]) for t in response["state"]["tabs"]], [(t["id"], t["url"]) for t in initial["state"]["tabs"]])
        process.communicate(timeout=5)
        legacy = self.start()
        self.read(legacy)
        self.assertIn("state", self.send(legacy, {"type": "query", "text": "New"}))

    def test_restart_restores_spaces_tabs_and_appearance(self):
        first = self.start()
        self.read(first)
        self.send(first, {"type":"new_space", "name":"Work"})
        state = self.send(first, {"type":"new_tab", "input":"example.com"})["state"]
        first.communicate(timeout=5)
        second = self.start()
        restored = self.read(second)["state"]
        self.assertEqual(restored["active_tab"], state["active_tab"])
        self.assertEqual(restored["spaces"], state["spaces"])
        self.assertEqual(restored["tabs"][-1]["url"], "https://example.com/")
        self.assertTrue(restored["tabs"][-1]["sleeping"])

    def test_disabled_session_restore_starts_fresh_and_keeps_spaces(self):
        first=self.start()
        self.read(first)
        response=self.send(first,{"type":"new_space","name":"Work"})
        self.send(first,{"type":"navigate","input":"example.com"})
        preferences=response["state"]["preferences"]
        preferences["restore_session"]=False
        self.send(first,{"type":"preferences","preferences":preferences})
        first.communicate(timeout=5)
        second=self.start()
        state=self.read(second)["state"]
        self.assertEqual(len(state["tabs"]),1)
        self.assertEqual(state["tabs"][0]["url"],"about:newtab")
        self.assertEqual(len(state["spaces"]),2)

    def test_private_process_never_creates_session(self):
        process = self.start(private=True)
        self.read(process)
        self.send(process, {"type":"navigate", "input":"secret.example"})
        state = self.send(process, {"type":"engine_update", "id":2, "url":"https://secret.example/", "title":"Secret", "loading":False})["state"]
        process.communicate(timeout=5)
        self.assertEqual(state["history"], [])
        self.assertFalse(self.path.parent.exists())

    def test_private_process_never_reads_existing_session(self):
        first = self.start()
        self.read(first)
        self.send(first, {"type":"new_space", "name":"Sensitive work"})
        first.communicate(timeout=5)
        original = self.path.read_bytes()
        private = self.start(private=True)
        self.assertEqual(len(self.read(private)["state"]["spaces"]), 1)
        private.communicate(timeout=5)
        self.assertEqual(self.path.read_bytes(), original)

    def test_corrupt_session_is_preserved(self):
        self.path.parent.mkdir(mode=0o700)
        self.path.write_bytes(b"broken session")
        process = self.start()
        stdout, stderr = process.communicate(timeout=5)
        self.assertNotEqual(process.returncode, 0)
        self.assertEqual(stdout, "")
        self.assertIn("Kyo core", stderr)
        self.assertEqual(self.path.read_bytes(), b"broken session")

    def test_atomic_write_and_private_permissions(self):
        process = self.start()
        self.read(process)
        self.send(process, {"type":"new_folder", "name":"Research"})
        self.assertEqual(self.path.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.path.parent.stat().st_mode & 0o777, 0o700)
        self.assertFalse(list(self.path.parent.glob("*.tmp")))
        self.assertEqual(json.loads(self.path.read_text())["folders"][0]["name"], "Research")

    def test_two_writers_cannot_overwrite_one_session(self):
        first = self.start()
        self.read(first)
        second = self.start()
        stdout, _ = second.communicate(timeout=5)
        self.assertNotEqual(second.returncode, 0)
        self.assertEqual(stdout, "")

    def test_invalid_command_does_not_crash_worker(self):
        process = self.start()
        state = self.read(process)["state"]
        invalid = self.send(process, {"type":"native", "action":"run_shell"})
        self.assertIsNotNone(invalid["error"])
        self.assertEqual(invalid["effects"], [])
        self.assertEqual(invalid["state"], state)
        self.assertIsNone(self.send(process, {"type":"new_tab"})["error"])

    def test_shared_directory_is_rejected_without_chmod(self):
        self.path.parent.mkdir(mode=0o755)
        before = self.path.parent.stat().st_mode & 0o777
        process = self.start()
        process.communicate(timeout=5)
        self.assertNotEqual(process.returncode, 0)
        self.assertEqual(self.path.parent.stat().st_mode & 0o777, before)

    def test_close_request_preserves_page_until_native_confirmation(self):
        process = self.start()
        self.read(process)
        self.send(process, {"type":"navigate", "input":"https://close.example/"})
        requested = self.send(process, {"type":"request_close", "id":2})
        self.assertEqual(requested["state"]["active_tab"], 2)
        self.assertEqual(requested["effects"][0]["type"], "request_close")
        confirmed = self.send(process, {"type":"close_tab", "id":2})
        self.assertNotEqual(confirmed["state"]["active_tab"], 2)

if __name__ == "__main__":
    unittest.main(verbosity=2)
