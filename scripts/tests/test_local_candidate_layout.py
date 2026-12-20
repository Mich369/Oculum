from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from scripts.audit_local_app_candidate import audit


class LocalCandidateLayoutTest(unittest.TestCase):
    def candidate(self, root, separated, *, normal_only=False, omit=None):
        log = b"player log\n"
        (root / "REGISTRO_AGGIORNAMENTI.md").write_bytes(log)
        desktop = root / "pc" if separated else root
        phone = root / "telefono" if separated else root
        desktop.mkdir(exist_ok=True)
        phone.mkdir(exist_ok=True)

        for folder, executable, archive in (
            ("windows", "oculum.exe", "Oculum-Windows.zip"),
            ("windows-test", "Oculum-Test.exe", "Oculum-Test-Windows.zip"),
        ):
            if normal_only and folder == "windows-test":
                continue
            runtime = root / folder
            files = {
                executable: b"launch",
                "flutter_windows.dll": b"runtime",
                "data/app.so": folder.encode("ascii"),
                "data/icudtl.dat": b"data",
                "data/flutter_assets/assets/update/oculum_cumulative_log.md": log,
            }
            if normal_only:
                files.update({
                    "WebView2Loader.dll": b"webview",
                    "vcruntime140.dll": b"vcruntime",
                    "msvcp140.dll": b"msvcp",
                })
            if omit:
                files.pop(omit)
            with ZipFile(desktop / archive, "w") as zipped:
                for name, data in files.items():
                    target = runtime / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(data)
                    zipped.writestr(name, data)

        with ZipFile(phone / "Oculum-Android-release.apk", "w") as zipped:
            zipped.writestr("AndroidManifest.xml", b"manifest")
            zipped.writestr("classes.dex", b"classes")
            zipped.writestr(
                "assets/flutter_assets/assets/update/oculum_cumulative_log.md", log
            )

        files = []
        for path in root.rglob("*"):
            if path.is_file():
                data = path.read_bytes()
                files.append({
                    "path": path.relative_to(root).as_posix(),
                    "bytes": len(data),
                    "sha256": sha256(data).hexdigest(),
                })
        manifest = {"commit": "source", "files": files}
        if normal_only:
            manifest["normalOnly"] = True
        (root / "BUILD-VERIFICATE.json").write_text(json.dumps(manifest), encoding="utf-8")

    def test_checks_new_platform_directories_without_breaking_old_candidates(self):
        for separated in (False, True):
            with self.subTest(separated=separated), TemporaryDirectory() as folder:
                root = Path(folder)
                self.candidate(root, separated)
                report = audit(root, "source")
                self.assertEqual(report["pcAndPhonePackagesSeparated"], separated)
                self.assertTrue(report["windowsAndTestSeparated"])
                self.assertTrue(report["cumulativeLogMatchesEveryPackage"])

    def test_normal_only_requires_explicit_audit_and_verifies_zip_and_apk(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            self.candidate(root, True, normal_only=True)
            report = audit(root, "source", normal_only=True)
            self.assertTrue(report["normalOnly"])
            self.assertEqual(report["verifiedWindowsEditions"], ["windows"])
            self.assertIsNone(report["windowsAndTestSeparated"])
            self.assertEqual(report["archives"], [
                {"path": "pc/Oculum-Windows.zip", "verifiedMembers": 8},
            ])
            self.assertEqual(report["androidApks"], ["telefono/Oculum-Android-release.apk"])
            self.assertTrue(report["cumulativeLogMatchesEveryPackage"])
            with self.assertRaisesRegex(ValueError, "editions"):
                audit(root, "source")
            (root / "windows/data/app.so").write_bytes(b"damaged")
            with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                audit(root, "source", normal_only=True)

    def test_normal_only_fails_on_missing_runtime_even_when_archive_matches(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            self.candidate(root, True, normal_only=True, omit="WebView2Loader.dll")
            with self.assertRaisesRegex(ValueError, "Missing runtime component"):
                audit(root, "source", normal_only=True)

    def test_normal_only_never_silently_skips_a_test_distribution(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            self.candidate(root, True)
            with self.assertRaisesRegex(ValueError, "editions"):
                audit(root, "source", normal_only=True)
            path = root / "BUILD-VERIFICATE.json"
            manifest = json.loads(path.read_text(encoding="utf-8"))
            manifest["normalOnly"] = True
            path.write_text(json.dumps(manifest), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Unexpected Test"):
                audit(root, "source", normal_only=True)
