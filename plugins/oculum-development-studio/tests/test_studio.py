"""Behavioral safety and failure-propagation tests. No Flutter or network needed."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import threading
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

    def test_inline_settings_explain_conversion_without_rewriting(self):
        self.create(f"plugins/{setup.NAME}/plugin.json", json.dumps({"name": setup.NAME}))
        for key in ("plugins", "marketplaces"):
            initial = f'{key} = {{ "other@local" = {{ enabled = true }} }}\n'.encode()
            config = self.create(".codex/config.toml", initial)
            for apply in (False, True):
                with self.subTest(key=key, apply=apply), self.assertRaisesRegex(ValueError, "inline"):
                    setup.configure(self.root, apply=apply)
                self.assertEqual(config.read_bytes(), initial)
                self.assertFalse((self.root / ".agents/plugins/marketplace.json").exists())

    def test_concurrent_project_setup_reads_after_lock_and_appends_once(self):
        self.create(f"plugins/{setup.NAME}/plugin.json", json.dumps({"name": setup.NAME}))
        self.create(".agents/plugins/marketplace.json", json.dumps(setup.CATALOG))
        initial = b'# Original\r\n[plugins."other@local"]\r\nenabled = false\r\n'
        config = self.create(".codex/config.toml", initial)
        together = threading.Barrier(2)
        # If both writers read the same initial state they will both plan an
        # append. Delay the first read to make that race reproducible.
        original_read = Path.read_bytes
        def delayed_read(path):
            data = original_read(path)
            if path == config and data == initial:
                try:
                    together.wait(timeout=0.25)
                except threading.BrokenBarrierError:
                    pass
            return data
        with mock.patch.object(Path, "read_bytes", delayed_read), ThreadPoolExecutor(2) as pool:
            results = list(pool.map(lambda _: setup.configure(self.root, apply=True), range(2)))
        self.assertEqual(sum(r["configurationAddition"] for r in results), 1)
        self.assertTrue(config.read_bytes().startswith(initial))
        self.assertTrue(setup.configure(self.root)["registered"])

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

    def run_diagnostic(self, *args, git_values=("", SHA, "")):
        result = {"checks": [studio.check("fixture", "passed")]}
        adapter = mock.Mock(return_value=result)
        output, error = io.StringIO(), io.StringIO()
        with mock.patch.object(studio, "validate_project", return_value=(self.root, SHA)), \
                mock.patch.object(studio, "git_read", side_effect=git_values), \
                mock.patch.dict(studio.COMMANDS, {"bug-hunter": adapter}), \
                contextlib.redirect_stdout(output), contextlib.redirect_stderr(error):
            code = studio.main(["bug-hunter", "--execute", *args])
        return code, json.loads(output.getvalue()), error.getvalue(), adapter

    def test_invalid_or_taken_report_is_rejected_before_dispatch(self):
        occupied = "build/development-studio-20261212/existing.json"
        path = self.create(occupied, "preserved")
        for value in (occupied, occupied + "/child/report.json", "lib/report.json", "build/development-studio-20261212/report.txt"):
            with self.subTest(value=value):
                code, _, _, adapter = self.run_diagnostic("--report", value)
                self.assertEqual(code, 2)
                adapter.assert_not_called()
        self.assertEqual(path.read_text(), "preserved")

    def test_late_write_failure_preserves_diagnostics_and_hides_error_details(self):
        with mock.patch.object(studio, "write_report", side_effect=OSError("private-value")):
            code, result, error, adapter = self.run_diagnostic("--report", "build/development-studio-20261212/out.json")
        self.assertEqual(code, 2)
        adapter.assert_called_once()
        self.assertEqual(result["checks"], [studio.check("fixture", "passed")])
        self.assertIn("report", error.lower())
        self.assertNotIn("private-value", error)

    def test_mutable_checkout_evidence_is_never_an_exact_commit_attestation(self):
        for before, after_head, after in (("", SHA, ""), (" M test/sample.dart", SHA, ""),
                                         ("", SHA, "?? local.dart"), ("", "b" * 40, "")):
            with self.subTest(before=before, after=after, after_head=after_head):
                code, result, _, _ = self.run_diagnostic(git_values=(before, after_head, after))
                self.assertEqual(code, 0)
                self.assertEqual(result["checkoutCommit"], SHA)
                self.assertIsNone(result["sourceCommit"])
                self.assertTrue(result["localEvidenceOnly"])
                self.assertEqual(result["worktree"]["before"], "dirty" if before else "clean")
                self.assertEqual(result["worktree"]["after"], "dirty" if after else "clean")
                self.assertEqual(result["worktree"]["headChanged"], after_head != SHA)
                self.assertNotIn("local.dart", json.dumps(result))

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

    def test_flutter_late_error_overrides_success_exactly_once(self):
        events = [{"type": "testDone", "testID": 3, "result": "success"},
                  {"type": "testDone", "testID": 4, "result": "success"},
                  {"type": "error", "testID": 3}, {"type": "error", "testID": 3},
                  {"type": "error", "testID": 5},
                  {"type": "testDone", "testID": 5, "result": "failure"},
                  {"type": "done", "success": False}]
        data = b"\n".join(json.dumps(item).encode() for item in events)
        self.assertEqual(studio.flutter_summary(data),
                         {"passed": 1, "failed": 2, "skipped": 0, "complete": False})

    def test_failed_browser_report_retains_assertions_before_first_screenshot(self):
        base = "build/development-studio-20261212/browser"
        failed = {"name": "role-picker", "result": "failed"}
        report = {"schemaVersion": 1, "sourceCommit": SHA, "result": "failed",
                  "errors": ["redacted in the receipt"], "limitations": [],
                  "viewports": [{"name": "phone", "width": 390, "height": 844,
                                 "screenshot": "browser/phone.png", "checks": [failed]}]}
        self.create(f"{base}/report.json", json.dumps(report))
        evidence = studio.browser_evidence(self.root, self.root / base, SHA)
        self.assertEqual(evidence["viewports"][0]["checks"], [failed])
        self.assertIsNone(evidence["viewports"][0]["screenshot"])
        self.assertNotIn("redacted in the receipt", json.dumps(evidence))
        self.create(f"{base}/phone-failed.png", png(390, 844))
        evidence = studio.browser_evidence(self.root, self.root / base, SHA)
        self.assertEqual(evidence["viewports"][0]["screenshot"]["path"], f"{base}/phone-failed.png")

    def create_browser_evidence(self, base):
        report = {"schemaVersion": 1, "sourceCommit": SHA, "result": "passed",
                  "errors": [], "limitations": [], "viewports": []}
        for name, (width, height) in studio.VIEWPORTS.items():
            self.create(f"{base}/{name}.png", png(width, height))
            report["viewports"].append({"name": name, "width": width, "height": height,
                                        "screenshot": f"browser/{name}.png",
                                        "checks": [{"name": "tutorial navigation", "result": "passed"}]})
        self.create(f"{base}/report.json", json.dumps(report))

    def test_browser_can_create_output_before_receipt_is_written_inside_it(self):
        base = "build/development-studio-20261212/browser-01"
        receipt = f"{base}/receipt.json"
        self.create("scripts/qa_oculum_browser.cjs", "// fixture; not executed")

        def capture(root, command):
            output = Path(command[command.index("--output") + 1])
            self.assertEqual(output, root / base)
            self.assertFalse(output.exists())
            self.create_browser_evidence(base)
            return studio.check("process", "passed")

        with mock.patch.object(studio, "validate_project", return_value=(self.root, SHA)), \
                mock.patch.object(studio, "git_read", side_effect=("", SHA, "")), \
                mock.patch.object(studio.shutil, "which", return_value="node"), \
                mock.patch.object(studio, "run_process", side_effect=capture) as adapter, \
                contextlib.redirect_stdout(io.StringIO()):
            code = studio.main(["playtester", "--execute", "--isolated", "--url", "http://127.0.0.1:8765",
                                "--source-commit", SHA, "--output", base, "--report", receipt])
        adapter.assert_called_once()
        self.assertEqual(code, 0)
        self.assertEqual(json.loads((self.root / base / "report.json").read_text())["sourceCommit"], SHA)
        self.assertEqual(json.loads((self.root / receipt).read_text())["browserEvidence"]["result"], "passed")

    def test_three_matching_browser_captures_are_required_for_a_success(self):
        base = "build/development-studio-20261212/browser"
        self.create_browser_evidence(base)
        self.assertEqual(studio.browser_evidence(self.root, self.root / base, SHA)["result"], "passed")
        (self.root / base / "phone.png").rename(self.root / base / "phone-failed.png")
        with self.assertRaises(studio.StudioError):
            studio.browser_evidence(self.root, self.root / base, SHA)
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

    def test_grid_size_and_distance_require_complete_literals(self):
        template = """OculumVttScene createScene() {
    return OculumVttScene(gridType: 'hex', distancePerCell: 2, gridSizePx: 28.5);
  }
const oculumVttBundledMaps = <OculumVttBundledMap>[
  OculumVttBundledMap('one', 'One', 'One'),
];
"""
        source = "lib/src/main/oculum_vtt.dart"
        self.create(source, template)
        self.assertEqual(studio.map_metadata(self.root)[1:4], ("hex", 2, 28.5))
        for old, new in ((": 2,", ": 2 - 2,"), (": 28.5)", ": 28.5 * 0)")):
            self.create(source, template.replace(old, new))
            with self.subTest(expression=new), self.assertRaises(studio.StudioError):
                studio.map_metadata(self.root)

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
