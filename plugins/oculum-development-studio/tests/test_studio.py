"""Behavioral safety and failure-propagation tests. No Flutter or network needed."""

import argparse
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
import zlib

sys.dont_write_bytecode = True
SCRIPT = Path(__file__).resolve().parents[1] / "scripts/oculum_studio.py"
SPEC = importlib.util.spec_from_file_location("oculum_studio", SCRIPT)
studio = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(studio)
CONFIGURE = SCRIPT.parents[3] / "scripts/configure_oculum_studio.py"
SETUP_SPEC = importlib.util.spec_from_file_location("configure_oculum_studio", CONFIGURE)
setup = importlib.util.module_from_spec(SETUP_SPEC)
SETUP_SPEC.loader.exec_module(setup)
SHA = "a" * 40


def png(width=1, height=1):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) +
            chunk(b"IDAT", zlib.compress((b"\0" + b"\x80\x70\x60\xff" * width) * height)) + chunk(b"IEND", b""))


class StudioTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="oculum-studio-tests-")
        self.addCleanup(self.temporary.cleanup)
        # Windows runners may expose TEMP through a short (8.3) user path.
        # Match validate_project's canonical root before checking descendants.
        self.root = Path(self.temporary.name).resolve(strict=True)
        (self.root / "pubspec.yaml").write_text("name: oculum\n", encoding="utf-8")

    def create(self, relative, content):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            path.write_bytes(content)
        else:
            path.write_text(content, encoding="utf-8")
        return path

    def fake_git(self, remote="https://github.com/Mich369/Oculum.git"):
        values = {("rev-parse", "--show-toplevel"): str(self.root),
                  ("remote", "get-url", "origin"): remote, ("rev-parse", "HEAD"): SHA}
        return lambda root, args: values[tuple(args)]

    def test_identity_accepts_verified_main_and_rejects_other_checkout(self):
        root, head = studio.validate_project(self.root, canonical=self.root, git=self.fake_git())
        self.assertEqual((root, head), (self.root.resolve(), SHA))
        (self.root / "other").mkdir()
        with self.assertRaises(studio.StudioError):
            studio.validate_project(self.root, canonical=self.root / "other", git=self.fake_git())

    def test_identity_rejects_wrong_repository_without_printing_remote(self):
        secret_remote = "https://secret-user:secret-token@github.com/Other/Project.git"
        with self.assertRaises(studio.StudioError) as caught:
            studio.validate_project(self.root, canonical=self.root, git=self.fake_git(secret_remote))
        self.assertNotIn("secret-token", str(caught.exception))

    def test_identity_rejects_wrong_pubspec(self):
        (self.root / "pubspec.yaml").write_text("name: different_app\n", encoding="utf-8")
        with self.assertRaises(studio.StudioError):
            studio.validate_project(self.root, canonical=self.root, git=self.fake_git())

    def test_rl_request_is_rejected_before_any_git_or_write(self):
        with mock.patch.object(studio, "git_read", side_effect=AssertionError("Git should not run")):
            with contextlib.redirect_stdout(io.StringIO()) as output:
                code = studio.main(["status", "--project", str(self.root / "Oculum RL")])
        self.assertEqual(code, 2)
        self.assertEqual(json.loads(output.getvalue())["status"], "blocked")
        self.assertEqual(list(self.root.iterdir()), [self.root / "pubspec.yaml"])

    def test_project_configuration_is_append_only_and_repeatable(self):
        self.create(f"plugins/{setup.NAME}/plugin.json", json.dumps({"name": setup.NAME}))
        initial = b'# Personal\r\n[mcp_servers.playwright]\r\ncommand = "existing"\r\n'
        config = self.create(".codex/config.toml", initial)
        self.assertFalse(setup.configure(self.root)["registered"])
        self.assertEqual(config.read_bytes(), initial)
        setup.configure(self.root, apply=True)
        configured = config.read_bytes()
        self.assertTrue(configured.startswith(initial))
        self.assertTrue(setup.configure(self.root)["registered"])
        self.assertFalse(setup.configure(self.root, apply=True)["configurationAddition"])
        self.assertEqual(config.read_bytes(), configured)

    def test_existing_disabled_plugin_is_preserved(self):
        self.create(f"plugins/{setup.NAME}/plugin.json", json.dumps({"name": setup.NAME}))
        initial = f'[plugins."{setup.SELECTOR}"]\nenabled = false\n'
        config = self.create(".codex/config.toml", initial)
        with self.assertRaises(ValueError):
            setup.configure(self.root, apply=True)
        self.assertEqual(config.read_text(encoding="utf-8"), initial)
        self.assertFalse((self.root / ".agents/plugins/marketplace.json").exists())

    def test_read_paths_cannot_escape_or_read_profiles(self):
        outside = self.root.parent / "outside.json"
        for candidate in (outside, "../outside.json", ".env", "docs/profile.json", "docs/secret.json"):
            with self.subTest(candidate=str(candidate)):
                with self.assertRaises((studio.StudioError, FileNotFoundError)):
                    studio.safe_path(self.root, candidate, exists=False)

    def test_scan_outputs_line_evidence_not_document_or_secret(self):
        self.create("docs/rules.md", "Schivate secret-value-never-emit\nAltro\nSchivate\n")
        self.create("docs/profile.json", '{"token":"private-profile-value"}')
        found = studio.scan(self.root, ["docs"], "Schivate")
        serialized = json.dumps(found)
        self.assertEqual(found["matches"][0]["lines"], [1, 3])
        self.assertEqual(found["inputsSkipped"], 1)
        self.assertNotIn("secret-value-never-emit", serialized)
        self.assertNotIn("private-profile-value", serialized)

    def test_phrase_search_reaches_profile_source_without_reading_profiles(self):
        test = "test/oculum_save_profile_test.dart"
        self.create(test, "Fight\nCreator\nFight Creator\n")
        self.create("test/profile.json", '{"title":"Fight Creator"}')
        found = studio.scan(self.root, ["test"], "Fight Creator")
        self.assertEqual(found["inputsSkipped"], 1)
        self.assertEqual(found["matches"][0]["lines"], [3])
        self.assertEqual(studio.flutter_tests(self.root, [test], False)["tests"], [test])

    def test_report_is_new_only_and_confined_to_dated_build(self):
        relative = "build/development-studio-20261212/check.json"
        studio.write_report(self.root, relative, {"status": "blocked"})
        with self.assertRaises(FileExistsError):
            studio.write_report(self.root, relative, {"status": "completed"})
        self.assertEqual(json.loads((self.root / relative).read_text())["status"], "blocked")
        for invalid in ("lib/report.json", "build/distribution/report.json", "build/development-studio-20261212/../../outside.json"):
            with self.subTest(invalid=invalid):
                with self.assertRaises(studio.StudioError):
                    studio.write_report(self.root, invalid, {})

    def test_real_nonzero_process_cannot_pass_or_expose_output(self):
        observed = studio.run_process(self.root, [sys.executable, "-c", "import sys; print('credential-must-not-escape'); sys.exit(7)"], timeout=10)
        self.assertEqual(observed["status"], "failed")
        self.assertEqual(observed["exitCode"], 7)
        self.assertNotIn("credential-must-not-escape", json.dumps(observed))

    def test_timeout_and_missing_executable_remain_blocked(self):
        for failure in (FileNotFoundError(), subprocess.TimeoutExpired("test", 1)):
            with self.subTest(failure=type(failure).__name__):
                observed = studio.run_process(self.root, ["unavailable"], runner=mock.Mock(side_effect=failure))
                self.assertEqual(observed["status"], "blocked")

    def test_flutter_reporting_does_not_promote_skips_or_empty_success(self):
        success = {"type": "testDone", "result": "success", "skipped": False}
        done = {"type": "done", "success": True}
        for events, expected in (([success, done], "passed"), ([done], "blocked"),
                                 ([success], "blocked"), ([success, dict(success, skipped=True), done], "blocked"),
                                 ([dict(success, result="failure"), done], "failed")):
            data = b"\n".join(json.dumps(item).encode() for item in events)
            runner = mock.Mock(return_value=subprocess.CompletedProcess(["flutter"], 0, data, b""))
            observed = studio.run_process(self.root, ["flutter"], runner=runner, flutter_report=True)
            self.assertEqual(observed["status"], expected)

    def test_three_matching_browser_captures_are_required_for_a_success(self):
        base = "build/development-studio-20261212/browser"
        report = {"schemaVersion": 1, "sourceCommit": SHA, "result": "passed",
                  "errors": [], "limitations": [], "viewports": []}
        for name, (width, height) in studio.VIEWPORTS.items():
            self.create(f"{base}/{name}.png", png(width, height))
            report["viewports"].append({"name": name, "width": width, "height": height,
                                        "screenshot": f"browser/{name}.png",
                                        "checks": [{"name": "tutorial navigation", "result": "passed"}]})
        self.create(f"{base}/report.json", json.dumps(report))
        self.assertEqual(studio.browser_evidence(self.root, self.root / base, SHA)["result"], "passed")
        self.create(f"{base}/phone.png", png(1440, 900))
        with self.assertRaises(studio.StudioError):
            studio.browser_evidence(self.root, self.root / base, SHA)

    def test_png_metadata_is_not_claimed_as_decoding_and_crc_failure_is_detected(self):
        image = self.create("assets/a.png", png(3, 2))
        found = studio.image_header(image)
        self.assertEqual((found["width"], found["height"], found["alphaDeclared"]), (3, 2, True))
        self.assertIn("pixels_not_decoded", found["verification"])
        data = bytearray(image.read_bytes())
        data[29] ^= 1
        image.write_bytes(data)
        with self.assertRaises(studio.StudioError):
            studio.image_header(image)

    def test_truncated_webp_fails(self):
        image = self.create("assets/a.webp", b"RIFF" + struct.pack("<I", 100) + b"WEBPVP8X" + b"\0" * 8)
        with self.assertRaises(studio.StudioError):
            studio.image_header(image)

    def test_baseline_detects_swapped_id_assignments_despite_same_hash_set(self):
        expected = [{"surface": "phone", "stableId": "one", "path": "assets/one.webp", "sha256": "1" * 64},
                    {"surface": "phone", "stableId": "two", "path": "assets/two.webp", "sha256": "2" * 64}]
        actual = [{**expected[0], "sha256": "2" * 64}, {**expected[1], "sha256": "1" * 64}]
        outcome = studio.compare_baseline(actual, {"artifacts": expected})
        self.assertEqual(outcome["status"], "failed")
        self.assertEqual({row["stableId"] for row in outcome["differences"]}, {"one", "two"})
        self.assertEqual(studio.compare_baseline(expected, {"artifacts": expected})["status"], "passed")

    def test_square_bundled_grid_is_not_accepted_as_hex(self):
        self.create("lib/src/main/oculum_vtt.dart", """OculumVttScene createScene() {
    return OculumVttScene(gridType: 'square', distancePerCell: 2, gridSizePx: 28);
  }
const oculumVttBundledMaps = <OculumVttBundledMap>[
  OculumVttBundledMap('one', 'One', 'One'),
];
""")
        outcome = studio.map_command(self.root, argparse.Namespace())
        self.assertEqual(outcome["checks"][0]["status"], "failed")
        camera = next(item for item in outcome["checks"] if item["check"] == "camera_top_down_and_walkable_paths")
        self.assertEqual(camera["status"], "skipped")

    def test_remote_browser_url_or_missing_isolation_is_rejected(self):
        for url in ("https://example.com", "http://127.0.0.1:8765?token=hidden", "http://user:pass@localhost:8765", "http://localhost"):
            with self.subTest(url=url):
                with self.assertRaises(studio.StudioError):
                    studio.local_url(url)
        self.assertEqual(studio.local_url("http://127.0.0.1:8765"), "http://127.0.0.1:8765")
        args = argparse.Namespace(url="http://127.0.0.1:8765", isolated=False, source_commit=SHA, execute=True, output="build/development-studio-20261212/browser")
        with self.assertRaises(studio.StudioError):
            studio.browser_command(self.root, args)

    def test_browser_process_success_without_exact_report_is_blocked(self):
        self.create("scripts/qa_oculum_browser.cjs", "// fixture; not executed")
        args = argparse.Namespace(url="http://127.0.0.1:8765", isolated=True, source_commit=SHA, execute=True, output="build/development-studio-20261212/browser")
        with mock.patch.object(studio.shutil, "which", return_value="node"), mock.patch.object(studio, "run_process", return_value=studio.check("process", "passed")) as process:
            outcome = studio.browser_command(self.root, args)
        self.assertEqual(studio.result_status(outcome["checks"]), "blocked")
        self.assertIn("--isolated", process.call_args.args[1])
        self.assertIn(SHA, process.call_args.args[1])

    def test_browser_report_mismatched_sha_or_assertions_cannot_pass(self):
        output = self.root / "build/development-studio-20261212/browser"
        report = {"schemaVersion": 1, "sourceCommit": "b" * 40, "result": "passed", "viewports": [], "errors": [], "limitations": []}
        self.create("build/development-studio-20261212/browser/report.json", json.dumps(report))
        with self.assertRaises(studio.StudioError):
            studio.browser_evidence(self.root, output, SHA)
        report["sourceCommit"] = SHA
        self.create("build/development-studio-20261212/browser/report.json", json.dumps(report))
        with self.assertRaises(studio.StudioError):
            studio.browser_evidence(self.root, output, SHA)

    def test_failed_release_gate_stays_failed_and_only_read_command_is_called(self):
        self.create("scripts/oculum_release_gate.py", "# fixture; not executed")
        args = argparse.Namespace(sha=SHA, source_run_id="123", gate_command="publication", execute=True)
        with mock.patch.object(studio, "run_process", return_value=studio.check("process", "failed", exitCode=1)) as process:
            outcome = studio.release_command(self.root, args)
        self.assertEqual(studio.result_status(outcome["checks"]), "failed")
        self.assertIn("publication", process.call_args.args[1])
        self.assertNotIn("seal-qa", process.call_args.args[1])

    def test_test_adapter_does_not_run_without_execute_and_propagates_failures(self):
        self.create("test/regression_test.dart", "void main() {}")
        self.assertEqual(studio.flutter_tests(self.root, ["test/regression_test.dart"], False)["checks"][0]["status"], "skipped")
        with mock.patch.object(studio.shutil, "which", return_value="flutter"), mock.patch.object(studio, "run_process", return_value=studio.check("process", "failed", exitCode=1)) as process:
            outcome = studio.flutter_tests(self.root, ["test/regression_test.dart"], True)
        self.assertEqual(outcome["checks"][0]["status"], "failed")
        self.assertIn("--no-pub", process.call_args.args[1])
        self.create("lib/arbitrary.dart", "void main() {}")
        with self.assertRaises(studio.StudioError):
            studio.flutter_tests(self.root, ["lib/arbitrary.dart"], True)


if __name__ == "__main__":
    unittest.main()
