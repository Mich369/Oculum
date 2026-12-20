"""Synthetic archives and fake clients only. No executable is run."""
import hashlib
from io import BytesIO
import json
from pathlib import Path
import stat
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
import warnings
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from scripts import publish_github_downloads as publisher


NAME = "Oculum-Aggiorna.exe"
DATA = b"fixture, not a program"
TAG = "oculum-build-42"
COMMIT = "a" * 40
BASE = f"https://github.com/{publisher.REPO}/releases/download/{TAG}/"
INDEX = "Oculum-Windows-Incrementale.json"


def digest(data):
    return "sha256:" + hashlib.sha256(data).hexdigest()


def package(*members):
    result = BytesIO()
    with warnings.catch_warnings(), ZipFile(result, "w", ZIP_DEFLATED) as archive:
        warnings.simplefilter("ignore", UserWarning)
        archive.writestr("Oculum-Setup.exe", b"legacy setup")
        archive.writestr("Oculum-Windows.zip", b"original install package")
        for name, data in members:
            archive.writestr(name, data)
    return result.getvalue()


def asset(name, data):
    return dict(name=name, state="uploaded", size=len(data),
                digest=digest(data), browser_download_url=BASE + name)


class WindowsInstallerTests(unittest.TestCase):
    def setUp(self):
        self.run_info = dict(id=42, workflow_id=7, head_sha=COMMIT, head_branch="main",
                             status="completed", conclusion="success", name="Build distribution",
                             repository={"full_name": publisher.REPO}, head_repository={"full_name": publisher.REPO},
                             html_url=f"https://github.com/{publisher.REPO}/actions/runs/42")
        self.source = package((NAME, DATA))
        self.artifacts = []
        self.assets = []
        for number, name in enumerate(publisher.PUBLIC_ARTIFACTS, 1):
            raw = self.source if name == "Oculum-Windows" else b"archive"
            self.artifacts.append(dict(name=name, id=number, expired=False,
                                       size_in_bytes=len(raw), digest=digest(raw)))
            self.assets.append(asset(name + ".zip", raw))
        self.index = json.dumps(dict(
            schemaVersion=1, platform="windows", edition="normal", commit=COMMIT, runId=42,
            package=dict(url=BASE+"Oculum-Windows-Folder.zip", bytes=7, sha256=digest(b"archive")[7:]),
            files=[{"path": "oculum.exe"}],
        )).encode()
        self.assets.append(asset(INDEX, self.index))
        self.channel = None
        self.writes = []
        self.public_bytes = DATA
        self.corrupt_metadata = False
        self.drop_index = False
        for method, effect in (("api", self.api), ("release", self.release), ("gh", self.gh)):
            self.enterContext(patch.object(publisher, method, side_effect=effect))
        self.gate = self.enterContext(patch.object(publisher, "require_release_gate"))
        self.enterContext(patch.object(publisher, "read_update_notes", return_value=[]))
        self.enterContext(patch.object(publisher, "read_compiled_windows_bootstrap", return_value={}))
        self.enterContext(patch.object(publisher, "verify_anonymous_download"))
        self.enterContext(patch.object(publisher, "urlopen", side_effect=lambda *a, **k: BytesIO(self.index)))
        self.opener = self.enterContext(patch.object(publisher, "build_opener")).return_value
        self.opener.open.side_effect = self.read_public

    def api(self, path):
        if path == "actions/runs/42":
            return self.run_info
        if path == "actions/workflows/7":
            return dict(name="Build distribution", path=".github/workflows/build_distribution.yml")
        if path.startswith("actions/runs/42/artifacts?"):
            return {"artifacts": self.artifacts}
        if path.startswith("actions/workflows/7/runs?"):
            return {"workflow_runs": [self.run_info]}
        self.fail(path)

    def release(self, tag):
        if tag == TAG:
            return dict(tag_name=TAG, draft=False, target_commitish=COMMIT, assets=self.assets)
        self.assertEqual(tag, publisher.CHANNEL)
        return self.channel

    def gh(self, command, *args, **kwargs):
        self.assertTrue(self.gate.called)
        if command == "api":
            self.assertEqual(args, (f"repos/{publisher.REPO}/actions/artifacts/2/zip",))
            kwargs["stdout"].write(self.source)
            return
        self.assertEqual(command, "release")
        self.assertNotIn("--clobber", args)
        self.assertEqual(self.gate.return_value.call_count, len(self.writes) + 1)
        if args[:2] == ("upload", TAG):
            path = Path(args[2])
            self.writes.append(path.name)
            self.assertIn(path.name, (NAME, "Oculum-Windows.zip"))
            self.assertEqual(path.read_bytes(), DATA if path.name == NAME else self.source)
            self.assets.append(asset(path.name, b"wrong" if self.corrupt_metadata else path.read_bytes()))
            if self.drop_index:
                self.assets[:] = [a for a in self.assets if a["name"] != INDEX]
        else:
            self.assertEqual(args[:2], ("create", publisher.CHANNEL))
            self.writes.append(publisher.CHANNEL)
            self.channel = {"body": Path(args[args.index("--notes-file") + 1]).read_text(encoding="utf-8")}

    def read_public(self, request, *, timeout):
        self.assertFalse(request.has_header("Authorization"))
        self.assertEqual(request.full_url, BASE + NAME)
        response = BytesIO(self.public_bytes)
        response.headers = {}
        response.status = 200
        return response

    def publish(self):
        publisher.main(["42", "--incremental-windows", "--windows-installer"])

    def test_exact_member_must_be_unique_regular_and_bounded(self):
        link = ZipInfo(NAME)
        link.external_attr = (stat.S_IFLNK | 0o777) << 16
        directory = ZipInfo(NAME)
        directory.external_attr = 0x10
        with TemporaryDirectory() as work:
            output = Path(work) / NAME
            archive = Path(work) / "Oculum-Windows.zip"
            for members in ((), ((NAME, b""),), ((NAME, b"x" * (2**20 + 1)),),
                            ((NAME, DATA), (NAME, DATA)), ((NAME, DATA), (NAME.lower(), DATA)),
                            (("subdir/" + NAME, DATA),), (("..\\" + NAME, DATA),),
                            ((link, DATA),), ((directory, DATA),)):
                with self.subTest(names=[m[0] for m in members]):
                    archive.write_bytes(package(*members))
                    with self.assertRaises(ValueError):
                        publisher.prepare_windows_installer(archive, output, TAG)
                    self.assertFalse(output.exists())
            archive.write_bytes(package((NAME, b"x" * 2**20)))
            self.assertEqual(publisher.prepare_windows_installer(archive, output, TAG)["bytes"], 2**20)

    def test_resume_rechecks_source_metadata_public_bytes_and_never_replaces(self):
        self.assets[:] = [a for a in self.assets if a["name"] != "Oculum-Windows.zip"]
        self.publish()
        self.assertEqual(self.writes, ["Oculum-Windows.zip", NAME, publisher.CHANNEL])
        note = self.channel["body"]
        entry = publisher.read_catalog(note)["7"]["windowsInstaller"]
        self.assertEqual(entry, dict(name=NAME, url=BASE+NAME, bytes=len(DATA), sha256=digest(DATA)))
        self.assertIn(f"]({BASE}{NAME})", note.split(publisher.MARKER)[0])
        self.assertIn(digest(DATA)[7:], note.split(publisher.MARKER)[0])
        self.publish()
        self.assertEqual(self.opener.open.call_count, 2)
        self.assertEqual(len(self.writes), 3)
        self.assets[-1]["digest"] = digest(b"tampered")
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(len(self.writes), 3)

    def test_source_transfer_and_both_gate_checks_fail_closed(self):
        self.gate.side_effect = ValueError("unapproved")
        with self.assertRaisesRegex(ValueError, "unapproved"):
            self.publish()
        self.gate.side_effect = None
        self.gate.return_value.side_effect = ValueError("review changed")
        with self.assertRaisesRegex(ValueError, "review changed"):
            self.publish()
        self.source += b"modified"
        with self.assertRaisesRegex(ValueError, "integrity"):
            self.publish()
        self.assertEqual(self.writes, [])

    def test_old_archive_needs_no_new_files_and_is_never_replaced(self):
        self.source = package()
        self.artifacts[1].update(size_in_bytes=len(self.source), digest=digest(self.source))
        self.assets[1] = asset("Oculum-Windows.zip", self.source)
        with self.assertRaisesRegex(ValueError, "exactly one"):
            self.publish()
        self.assertEqual(self.writes, [])
        publisher.main(["42", "--incremental-windows"])
        self.assertEqual(self.writes, [publisher.CHANNEL])
        self.assertNotIn(NAME, self.channel["body"])

    def test_duplicate_or_disappearing_index_cannot_advertise_the_installer(self):
        self.assets.append(self.assets[-1])
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(self.writes, [])
        self.assets.pop()
        self.drop_index = True
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(self.writes, [NAME])

    def test_changed_staging_file_is_not_uploaded(self):
        prepare = publisher.prepare_windows_installer

        def tampered(archive, output, tag):
            entry = prepare(archive, output, tag)
            output.write_bytes(b"x" * entry["bytes"])
            return entry

        with patch.object(publisher, "prepare_windows_installer", side_effect=tampered):
            with self.assertRaisesRegex(ValueError, "before upload"):
                self.publish()
        self.assertEqual(self.writes, [])

    def test_dry_run_and_invalid_options_do_not_fetch_the_executable(self):
        with patch.object(publisher, "download_verified_archive") as download:
            publisher.main(["42", "--incremental-windows", "--windows-installer", "--dry-run"])
            with self.assertRaisesRegex(ValueError, "requires"):
                publisher.main(["42", "--windows-installer"])
            download.assert_not_called()
            self.gate.assert_not_called()
        self.assertEqual(self.writes, [])

    def test_bad_release_digest_blocks_promotion(self):
        self.corrupt_metadata = True
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(self.writes, [NAME])

    def test_replaced_anonymous_bytes_block_promotion(self):
        self.public_bytes = b"y" * len(DATA)
        with self.assertRaises(ValueError):
            self.publish()
        self.assertEqual(self.writes, [NAME])

    def test_missing_index_keeps_full_packages_only(self):
        self.assets.pop()
        self.publish()
        self.assertEqual(self.writes, [publisher.CHANNEL])
        self.assertNotIn(NAME, self.channel["body"])
        self.assertNotIn("windowsInstaller", self.channel["body"])
        self.opener.open.assert_not_called()

    def test_notes_refuse_an_untrusted_executable_or_index(self):
        self.publish()
        catalog = publisher.read_catalog(self.channel["body"])
        item = catalog["7"]
        installer = item["windowsInstaller"]
        index, = item["incremental"]
        for invalid in ({"url": BASE + NAME + "?x"}, {"sha256": digest(DATA) + "\n"},
                        {"name": NAME.lower()}, {"bytes": True}, {"bytes": 2**20+1}):
            with self.assertRaises(ValueError):
                publisher.notes({"7": {**item, "windowsInstaller": {**installer, **invalid}}})
        for invalid in ([], [index, index], [{**index, "edition": "test"}],
                        [{**index, "url": BASE + "Oculum-Test-Windows-Incrementale.json"}]):
            with self.assertRaises(ValueError):
                publisher.notes({"7": {**item, "incremental": invalid}})

