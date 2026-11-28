import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tarfile
from tempfile import TemporaryDirectory
import time
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile


REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "assets/update"))
sys.path.insert(0, str(REPO / "scripts"))
import linux_delta as core
import linux_delta_driver as driver
import oculum_linux_incremental_publish as publish


class PublisherTests(unittest.TestCase):
    def test_release_metadata_binds_both_assets(self):
        manifest = SimpleNamespace(run=8, commit="a" * 40, package_bytes=301, package_sha256="b" * 64)
        expected_package = core.package_url(manifest.run, "x64")
        release = {
            "tag_name": "oculum-build-8", "target_commitish": manifest.commit,
            "draft": False, "prerelease": False, "assets": [
                {"name": "Oculum-Linux-x64-Runtime.zip", "state": "uploaded",
                 "size": manifest.package_bytes, "digest": "sha256:" + manifest.package_sha256,
                 "browser_download_url": expected_package},
                {"name": "Oculum-Linux-x64-Incrementale.json", "state": "uploaded",
                 "size": 123, "digest": "sha256:" + "c" * 64,
                 "browser_download_url": expected_package.rsplit("/", 1)[0] + "/Oculum-Linux-x64-Incrementale.json"},
            ],
        }

        def open_response(request, timeout):
            response = io.BytesIO(json.dumps(release).encode())
            response.geturl = lambda: request.full_url
            response.status = 200
            return response

        opener = SimpleNamespace(open=open_response)
        publish.attest_release(opener, manifest, 123, "c" * 64)
        release["assets"][0]["digest"] = "sha256:" + "d" * 64
        with self.assertRaisesRegex(ValueError, "does not match the built"):
            publish.attest_release(opener, manifest, 123, "c" * 64)

    def test_streams_only_the_portable_runtime(self):
        with TemporaryDirectory() as temp:
            root = Path(temp)
            member = {
                "app/oculum": b"linux executable fixture",
                "app/lib/libflutter_linux_gtk.so": b"linux engine fixture",
                "app/data/icudtl.dat": b"unchanged ICU data",
                "Avvia-Oculum.sh": b"irrelevant launcher fixture",
            }
            inner = io.BytesIO()
            with tarfile.open(fileobj=inner, mode="w:gz") as archive:
                for name, content in member.items():
                    info = tarfile.TarInfo(f"Oculum-Linux/{name}")
                    info.size = len(content)
                    info.mode = 0o755 if name.endswith("oculum") else 0o644
                    archive.addfile(info, io.BytesIO(content))
            artifact = root / "Oculum-Linux.zip"
            with zipfile.ZipFile(artifact, "w") as archive:
                archive.writestr("Oculum-Linux-x64.tar.gz", inner.getvalue())
            stage = root / "isolated"
            stage.mkdir()
            publish.expand_verified_runtime(artifact, stage)
            content = {item.relative_to(stage).as_posix(): item.read_bytes()
                       for item in stage.rglob("*") if item.is_file()}
            self.assertEqual(content, {name[4:]: value for name, value in member.items() if name.startswith("app/")})
            if os.name == "posix":
                self.assertEqual((stage / "oculum").stat().st_mode & 0o777, 0o755)


@unittest.skipUnless(sys.platform.startswith("linux") and os.uname().machine == "x86_64", "native Linux x64 fixture")
class DriverTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name).resolve()
        self.app = self.base / "app"
        (self.base / core.PORTABLE_MARKER).write_bytes(core.PORTABLE_MARKER_BYTES)
        self.target = self.base / "target"
        self.work = self.base / "oculum-update-2-abcdefgh"
        self.work.mkdir(mode=0o700)
        self.old, self.new = "1" * 40, "2" * 40

    def build(self, root, run, commit, executable):
        files = {"oculum": executable, "data/icudtl.dat": b"icu", "lib/libflutter_linux_gtk.so": b"engine"}
        for name, content in files.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
            path.chmod(0o755 if name == "oculum" else 0o644)
        archive = self.base / f"payload-{run}.zip"
        raw = core.build_payload(root, archive, commit=commit, run=run, arch="x64")
        metadata = {"commit": commit, "runId": run, "bytes": len(raw), "sha256": core.sha256(raw)}
        return archive, raw, metadata

    def stage(self, body):
        old = b'#!/usr/bin/env python3\nfrom pathlib import Path\nPath("old-restarted").touch()\n'
        _, source_raw, source = self.build(self.app, 1, self.old, old)
        candidate = b"#!/usr/bin/env python3\n" + body.encode()
        archive, target_raw, target = self.build(self.target, 2, self.new, candidate)
        (self.work / "linux-source.json").write_bytes(source_raw)
        (self.work / "linux-target.json").write_bytes(target_raw)
        config = {"executable": str(self.app / "oculum"), "edition": "normal", "source": source, "target": target}
        driver.write_json(self.work, "linux-config.json", config)
        driver.run(self.work, "preview")
        preview = driver.read_json(self.work / "linux-preview.json")
        self.assertEqual(preview["changed"], ["oculum"])
        reads = []

        def ranges(_manifest):
            def read(first, length):
                reads.append((first, length))
                with archive.open("rb") as data:
                    data.seek(first)
                    yield data.read(length)
            return read

        with patch.object(core, "github_ranges", side_effect=ranges):
            driver.run(self.work, "stage")
        self.assertEqual(len(reads), 1)
        self.assertEqual(reads[0][1], preview["downloadBytes"])
        return config, old, candidate

    def test_real_process_validates_offline_and_restarts_normal_profile(self):
        body = (
            "import json, os, sys\nfrom pathlib import Path\n"
            "if '--oculum-linux-update-probe' not in sys.argv:\n"
            " assert 'OCULUM_UPDATE_ACK_PATH' not in os.environ\n"
            " Path('normal-restarted').touch()\n"
            " sys.exit(0)\n"
            "home = Path.home()\n"
            "assert home.name == 'home' and home.parent.name.startswith('probe-')\n"
            "assert 'unavailable-dbus' in os.environ['DBUS_SESSION_BUS_ADDRESS']\n"
            "cache = Path(os.environ['XDG_CACHE_HOME'])\n"
            "assert cache.parent == home.parent\n"
            "ack = Path(os.environ['OCULUM_UPDATE_ACK_PATH'])\n"
            "assert cache in ack.parents\n"
            "(home / 'synthetic-save').write_text('probe data')\n"
            f"ack.write_text(json.dumps({{'token': os.environ['OCULUM_UPDATE_ACK_TOKEN'], 'commit':'{self.new}',"
            "'edition':'normal'}))\n"
        )
        config, _, candidate = self.stage(body)
        real_profile = self.base / "original-profile"
        real_profile.mkdir()
        sentinel = real_profile / "synthetic-save"
        sentinel.write_text("original data")
        processes = []
        popen = subprocess.Popen

        def launch(*args, **kwargs):
            process = popen(*args, **kwargs)
            processes.append(process)
            return process

        with patch.dict(os.environ, {"HOME": str(real_profile), "DBUS_SESSION_BUS_ADDRESS": "live"}):
            with patch.object(driver.subprocess, "Popen", side_effect=launch):
                try:
                    driver.apply_after_exit(self.work, config)
                    self.assertEqual((self.app / "oculum").read_bytes(), candidate)
                    self.assertEqual(driver.read_json(self.work / "update-status.json")["state"], "success")
                finally:
                    for process in processes:
                        process.wait(timeout=4)
        self.assertEqual([p.returncode for p in processes], [0, 0])
        self.assertEqual(sentinel.read_text(), "original data")
        self.assertEqual(list(self.work.glob("probe-*")), [])
        self.assertTrue((self.app / "normal-restarted").is_file())

    def test_failed_boot_rolls_back_and_reopens_only_old_app(self):
        config, old, _ = self.stage("raise SystemExit(2)\n")
        with self.assertRaisesRegex(ValueError, "boot confirmation"):
            driver.apply_after_exit(self.work, config)
        self.assertEqual((self.app / "oculum").read_bytes(), old)
        self.assertEqual(driver.read_json(self.work / "update-status.json")["state"], "error")
        for _ in range(80):
            if (self.app / "old-restarted").exists():
                break
            time.sleep(.025)
        self.assertTrue((self.app / "old-restarted").is_file())


if __name__ == "__main__":
    unittest.main(verbosity=2)
