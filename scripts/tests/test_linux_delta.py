from collections import Counter
import io
import json
import os
from pathlib import Path
import signal
import subprocess
from tempfile import TemporaryDirectory
import unittest
import sys
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "assets/update"))
import linux_delta as delta


ARCH = "x64"
OLD = "a" * 40
NEW = "b" * 40


class FakeRanges:
    def __init__(self, payload, *, status=206):
        self.payload = payload.read_bytes()
        self.status = status
        self.calls = []

    def open(self, request, timeout):
        first, last = map(int, request.get_header("Range").removeprefix("bytes=").split("-"))
        data = self.payload[first:last + 1]
        self.calls.append((first, last))
        response = io.BytesIO(data)
        response.geturl = lambda: request.full_url
        response.status = self.status
        response.headers = {
            "Content-Range": f"bytes {first}-{last}/{len(self.payload)}",
            "Content-Length": str(len(data)),
        }
        return response


class LinuxDeltaTests(unittest.TestCase):
    def setUp(self):
        fixture = TemporaryDirectory(dir=Path(__file__).resolve().parent, prefix="qa-linux-")
        self.addCleanup(fixture.cleanup)
        self.folder = Path(fixture.name).resolve()
        self.base = self.folder / "installed"
        self.future = self.folder / "target"
        self.work = self.folder / "work"
        self.work.mkdir()
        self.records_before = {
            "oculum": b"EXE v1",
            "lib/libflutter_linux_gtk.so": os.urandom(256 * 1024),
            "data/icudtl.dat": b"ICU unchanged 1",
            "data/flutter_assets/obsolete.webp": b"old canonical asset",
            "data/flutter_assets/preserve.webp": b"old shipped image",
        }
        self.records_after = {
            "oculum": b"EXE v2",
            "lib/libflutter_linux_gtk.so": self.records_before["lib/libflutter_linux_gtk.so"],
            "data/icudtl.dat": self.records_before["data/icudtl.dat"],
            "data/flutter_assets/subdir/new.webp": os.urandom(4096),
        }
        self.before_raw, _ = self.make_bundle(self.base, self.records_before, OLD, 7)
        self.after_raw, self.payload = self.make_bundle(self.future, self.records_after, NEW, 8)
        self.previous = self.manifest(self.before_raw, OLD, 7)
        self.target = self.manifest(self.after_raw, NEW, 8)
        self.private = self.base / "data/flutter_assets/local.json"
        self.private.write_bytes(b"local user data")
        self.modified = self.base / "data/flutter_assets/preserve.webp"
        self.modified.write_bytes(b"custom replacement of retired shipped image")

    @staticmethod
    def manifest(raw, commit, run):
        return delta.load_manifest(raw, delta.sha256(raw), commit=commit, run=run, arch=ARCH)

    def make_bundle(self, directory, files, commit, run):
        modes = {name: 0o755 if name == "oculum" else 0o644 for name in files}
        for name, content in files.items():
            path = directory / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
            path.chmod(modes[name])
        archive = self.folder / f"{run}.zip"
        return delta.build_payload(directory, archive, commit=commit, run=run, arch=ARCH, modes=modes), archive

    def prepare(self):
        return delta.prepare(self.base, self.target, self.previous)

    def stage(self, plan):
        ranges = FakeRanges(self.payload)
        return delta.stage(plan, self.work, delta.github_ranges(self.target, ranges)), ranges

    def stable_files(self):
        names = ("lib/libflutter_linux_gtk.so", "data/icudtl.dat",
                 "data/flutter_assets/local.json", "data/flutter_assets/preserve.webp")
        return {name: ((self.base / name).stat().st_ino, (self.base / name).stat().st_mtime_ns,
                       (self.base / name).read_bytes()) for name in names}

    def test_only_changed_ranges_and_inodes(self):
        stable = self.stable_files()
        plan = self.prepare()
        self.assertEqual(set(plan.changed), {"oculum", "data/flutter_assets/subdir/new.webp"})
        self.assertEqual(plan.removed, ("data/flutter_assets/obsolete.webp",))
        self.assertEqual(plan.preserved_modified, ("data/flutter_assets/preserve.webp",))
        staged, ranges = self.stage(plan)
        self.assertEqual(len(ranges.calls), 2)
        self.assertEqual(sum(last - first + 1 for first, last in ranges.calls), plan.download_bytes)
        self.assertLess(plan.download_bytes * 30, self.target.package_bytes)
        paths = {path.relative_to(staged).as_posix() for path in staged.rglob("*") if path.is_file()}
        self.assertEqual(paths, set(plan.changed))
        ack = []
        delta.apply(plan, staged, startup_check=lambda _lock: ack.append(True))
        self.assertEqual(ack, [True])
        self.assertEqual(stable, self.stable_files())
        self.assertEqual((self.base / "oculum").read_bytes(), self.records_after["oculum"])
        self.assertFalse((self.base / plan.removed[0]).exists())
        self.assertEqual((self.base / "data/flutter_assets/subdir/new.webp").read_bytes(),
                         self.records_after["data/flutter_assets/subdir/new.webp"])
        if os.name == "posix":
            self.assertEqual((self.base / "oculum").stat().st_mode & 0o777, 0o755)

    def test_noop_does_no_io(self):
        candidate = delta.prepare(self.future, self.target, self.target)
        self.assertTrue(candidate.no_op)
        self.assertEqual(candidate.download_bytes, 0)
        self.assertIsNone(delta.stage(candidate, self.work, self.fail))
        delta.apply(candidate, None, self.fail)
        self.assertEqual(list(self.work.iterdir()), [])

    def test_private_collision_requires_consent(self):
        with self.assertRaisesRegex(ValueError, "manual decision"):
            delta.prepare(self.base, self.target, None)
        self.assertFalse((self.work / "changed").exists())

    def test_modified_after_plan_rejects_without_mutation(self):
        plan = self.prepare()
        staged, _ = self.stage(plan)
        (self.base / "data/icudtl.dat").write_bytes(b"subsequent user modification")
        with self.assertRaisesRegex(ValueError, "changed after planning"):
            delta.apply(plan, staged)
        self.assertEqual((self.base / "oculum").read_bytes(), self.records_before["oculum"])
        self.assertTrue((self.base / plan.removed[0]).exists())

    def test_staging_rejects_full_http_fallback_and_corruption(self):
        plan = self.prepare()
        ranges = FakeRanges(self.payload, status=200)
        with self.assertRaisesRegex(ValueError, "invalid Range"):
            delta.stage(plan, self.work, delta.github_ranges(self.target, ranges))
        self.assertEqual(len(ranges.calls), 1)
        self.assertTrue((self.base / plan.removed[0]).exists())
        second = self.folder / "second-try"
        second.mkdir()
        ranges = FakeRanges(self.payload)
        first = self.target.files[plan.changed[0]].offset
        bad = bytearray(ranges.payload)
        bad[first] ^= 0xff
        ranges.payload = bytes(bad)
        with self.assertRaises((ValueError, delta.zlib.error)):
            delta.stage(plan, second, delta.github_ranges(self.target, ranges))
        self.assertTrue((self.base / plan.removed[0]).exists())

    def test_rollback_when_startup_fails(self):
        plan = self.prepare()
        staged, _ = self.stage(plan)
        stable = self.stable_files()
        old_inodes = {p: (self.base / p).stat().st_ino for p in ("oculum", *plan.removed)}
        with self.assertRaisesRegex(RuntimeError, "timeout"):
            delta.apply(plan, staged, startup_check=self.raise_timeout)
        self.assertEqual(stable, self.stable_files())
        for name, inode in old_inodes.items():
            self.assertEqual((self.base / name).stat().st_ino, inode)
            self.assertEqual((self.base / name).read_bytes(), self.records_before[name])
        self.assertFalse((self.base / "data/flutter_assets/subdir").exists())

    @staticmethod
    def raise_timeout(_lock):
        raise RuntimeError("startup timeout")

    def test_rollback_if_committing_after_probe_fails(self):
        plan = self.prepare()
        staged, _ = self.stage(plan)
        committed = []
        write = delta.write_transaction
        phases_during_rollback = []
        rollback = delta.rollback

        def receipt(work, journal):
            write(work, journal)
            if journal["phase"] == "committed":
                raise OSError("fixture could not persist successful commit")

        def checked_rollback(root, work, journal):
            phases_during_rollback.append(delta.read_transaction(work)["phase"])
            rollback(root, work, journal)

        with patch.object(delta, "write_transaction", side_effect=receipt), patch.object(
            delta, "rollback", side_effect=checked_rollback
        ):
            with self.assertRaisesRegex(OSError, "persist successful commit"):
                delta.apply(plan, staged, startup_check=lambda _lock: committed.append(True))
        self.assertEqual(committed, [True])
        self.assertEqual(phases_during_rollback, ["pending"])
        self.assertEqual(delta.read_transaction(self.work)["phase"], "rolledBack")
        self.assertEqual((self.base / "oculum").read_bytes(), self.records_before["oculum"])

    def test_rollback_on_partial_replace(self):
        plan = self.prepare()
        staged, _ = self.stage(plan)
        original = delta.os.replace
        ops = Counter()

        def fail_second_runtime_file(src, dst):
            if Path(dst).is_relative_to(self.base):
                ops["replace"] += 1
                if ops["replace"] == 2:
                    raise OSError("fixture replacement failed")
            return original(src, dst)

        with patch.object(delta.os, "replace", side_effect=fail_second_runtime_file):
            with self.assertRaisesRegex(OSError, "fixture replacement failed"):
                delta.apply(plan, staged)
        self.assertEqual(ops["replace"], 2)
        self.assertEqual(delta.read_transaction(self.work)["phase"], "rolledBack")
        self.assertEqual((self.base / "oculum").read_bytes(), self.records_before["oculum"])
        self.assertTrue((self.base / plan.removed[0]).exists())
        self.assertFalse((self.base / "data/flutter_assets/subdir").exists())

    def test_manifest_binds_arch_commit_run_and_ranges(self):
        with self.assertRaises(ValueError):
            delta.load_manifest(self.after_raw, "0" * 64, commit=NEW, run=8, arch=ARCH)
        with self.assertRaises(ValueError):
            delta.load_manifest(self.after_raw, delta.sha256(self.after_raw), commit=NEW, run=7, arch=ARCH)
        changed = json.loads(self.after_raw)
        changed["files"][1]["offset"] = changed["files"][0]["offset"]
        altered = json.dumps(changed).encode()
        with self.assertRaisesRegex(ValueError, "Overlapping"):
            self.manifest(altered, NEW, 8)

    def test_stage_link_or_non_sparse_contents_rejected(self):
        plan = self.prepare()
        staged, _ = self.stage(plan)
        extra = staged / "more.bin"
        extra.write_bytes(b"unplanned")
        with self.assertRaisesRegex(ValueError, "is not sparse"):
            delta.apply(plan, staged)
        extra.unlink()
        try:
            extra.symlink_to(self.private)
        except OSError as error:
            self.skipTest(f"Windows symlink fixture unavailable: {type(error).__name__}")
        with self.assertRaisesRegex(ValueError, "Invalid Linux stage entry"):
            delta.apply(plan, staged)
        self.assertEqual(self.private.read_bytes(), b"local user data")

    def crash_update_and_recover(self, use_sigkill):
        fix = self.folder / ".oculum-linux-stage-fixture"
        fix.mkdir(mode=0o700)
        (fix / "old-manifest.json").write_bytes(self.before_raw)
        (fix / "new-manifest.json").write_bytes(self.after_raw)
        plan = self.prepare()
        ranges = FakeRanges(self.payload)
        delta.stage(plan, fix, delta.github_ranges(self.target, ranges))
        stable = self.stable_files()
        old = self.base / "oculum"
        old_inode = old.stat().st_ino
        child = """
from pathlib import Path
import os, signal, sys
sys.path.insert(0,sys.argv[1])
import linux_delta as core
root, work = Path(sys.argv[2]), Path(sys.argv[3])
mode, hard = sys.argv[4:]
replace = os.replace
def crash_after_executable_rename(source, destination):
    result = replace(source, destination)
    if Path(destination) == root / "oculum":
        if hard == "kill":
            os.kill(os.getpid(), signal.SIGKILL)
        os._exit(91)
    return result
os.replace = crash_after_executable_rename
if mode == "recover":
    core.recover(root, work)
else:
    def manifest(name, commit, run):
        raw = (work / name).read_bytes()
        return core.load_manifest(raw, core.sha256(raw), commit=commit, run=run, arch="x64")
    old = manifest("old-manifest.json", "a"*40, 7)
    new = manifest("new-manifest.json", "b"*40, 8)
    core.apply(core.prepare(root, new, old), work / "changed")
"""
        start = [sys.executable, "-I", "-B", "-c", child, str(Path(delta.__file__).parent), str(self.base), str(fix)]
        kill = "kill" if use_sigkill else "exit"
        expected_exit = -signal.SIGKILL if use_sigkill else 91
        result = subprocess.run([*start, "apply", kill], capture_output=True, timeout=10)
        self.assertEqual(result.returncode, expected_exit, result.stderr.decode(errors="replace"))
        self.assertEqual(old.read_bytes(), self.records_after["oculum"])
        self.assertEqual(delta.read_transaction(fix)["phase"], "pending")
        self.assertEqual(delta.pending_journals(self.base), [fix])
        if use_sigkill:
            helper = Path(delta.__file__).with_name("linux_delta_bootstrap.py")
            check = [sys.executable, "-I", "-B", str(helper), "check-recovery", "--executable", str(old)]
            self.assertEqual(subprocess.run(check, capture_output=True, timeout=5).returncode, 3)
        with self.assertRaisesRegex(ValueError, "Recover"):
            self.prepare()
        result = subprocess.run([*start, "recover", kill], capture_output=True, timeout=10)
        self.assertEqual(result.returncode, expected_exit, result.stderr.decode(errors="replace"))
        self.assertEqual(old.stat().st_ino, old_inode)
        self.assertEqual(delta.read_transaction(fix)["phase"], "pending")
        self.assertTrue(delta.recover(self.base, fix))
        self.assertFalse(delta.recover(self.base, fix))
        self.assertEqual(self.stable_files(), stable)
        self.assertEqual(old.read_bytes(), self.records_before["oculum"])
        self.assertEqual(old.stat().st_ino, old_inode)
        self.assertFalse((self.base / "data/flutter_assets/subdir").exists())
        self.assertTrue((self.base / "data/flutter_assets/obsolete.webp").is_file())
        self.assertFalse(delta.pending_journals(self.base))
        if use_sigkill:
            self.assertEqual(subprocess.run(check, capture_output=True, timeout=5).returncode, 0)

    def test_abrupt_exit_during_apply_and_recovery(self):
        self.crash_update_and_recover(use_sigkill=False)

    @unittest.skipUnless(os.name == "posix", "real SIGKILL requires POSIX")
    def test_sigkill_during_apply_and_recovery(self):
        self.crash_update_and_recover(use_sigkill=True)


if __name__ == "__main__":
    unittest.main(verbosity=2)
