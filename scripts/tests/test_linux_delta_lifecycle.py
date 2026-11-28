from pathlib import Path
import os
import select
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets/update"))
import linux_delta as core


@unittest.skipUnless(sys.platform.startswith("linux"), "native Linux lifecycle fixture")
class NativeLifecycleTests(unittest.TestCase):
    def setUp(self):
        self.scratch = TemporaryDirectory(prefix="oculum-linux-qa-")
        self.addCleanup(self.scratch.cleanup)
        self.parent = Path(self.scratch.name)
        self.runtime = self.parent / "app"
        self.runtime.mkdir()
        (self.parent / core.PORTABLE_MARKER).write_bytes(core.PORTABLE_MARKER_BYTES)
        self.executable = self.runtime / "oculum"
        cpp = self.parent / "fixture.cc"
        cpp.write_text("""#include "oculum_update_lock.h"
#include <cstdio>
#include <cstring>
int main(int argc, char** argv) {
  const bool probe = argc > 1 && std::strcmp(argv[1], "probe") == 0;
  if (!oculum::AcquirePortableLaunchLock(probe)) return 75;
  if (argc > 1 && std::strcmp(argv[1], "hold") == 0) {
    std::puts("locked");
    std::fflush(stdout);
    std::getchar();
  }
  return 0;
}
""")
        subprocess.run(["c++", "-Wall", "-Werror", "-std=c++14", "-I",
                        str(ROOT / "linux/runner"), str(cpp),
                        "-o", str(self.executable)], check=True, timeout=20)

    def start(self, mode="normal", **kwargs):
        return subprocess.run([self.executable, mode], timeout=5, **kwargs).returncode

    def test_shared_lock_held_until_native_process_exits(self):
        process = subprocess.Popen([self.executable, "hold"], stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, text=True)
        try:
            readable, _, _ = select.select([process.stdout], [], [], 5)
            self.assertTrue(readable, "native process did not acquire the shared lock")
            self.assertEqual(process.stdout.readline(), "locked\n")
            self.assertEqual(self.start(), 0)
            with self.assertRaisesRegex(BlockingIOError, "Close every"):
                with core.update_lock(self.runtime):
                    self.fail("an update cannot run when Oculum is open")
        finally:
            process.communicate(input="\n", timeout=5)
        with core.update_lock(self.runtime) as lock:
            self.assertEqual(self.start(), 75)
            self.assertEqual(self.start("probe"), 75)
            env = {**os.environ, "OCULUM_LINUX_PROBE_LOCK_FD": str(lock)}
            self.assertEqual(self.start("probe", env=env, pass_fds=(lock,)), 0)

    def test_direct_native_launch_respects_pending_and_final_journal(self):
        work = self.parent / ".oculum-linux-stage-fixture"
        work.mkdir(mode=0o700)
        data = {"version": 1, "phase": "pending", "runtime": str(self.runtime)}
        core.write_transaction(work, data)
        self.assertEqual(self.start(), 75)
        core.write_transaction(work, {**data, "phase": "rolledBack"})
        self.assertEqual(self.start(), 0)

    def test_unmarked_legacy_runtime_declines_incremental_admission(self):
        (self.parent / core.PORTABLE_MARKER).unlink()
        with self.assertRaisesRegex(ValueError, "separate directory"):
            core.portable_installation(self.runtime)
        self.assertEqual(self.start(), 0)



class BootstrapAdmissionTests(unittest.TestCase):
    def test_apply_is_disabled_before_a_manifest_or_existing_install_is_opened(self):
        helper = ROOT / "assets/update/linux_delta_bootstrap.py"
        command = [sys.executable, "-I", "-B", str(helper), "--apply", "--closed",
                   "--executable", "unused-oculum"]
        for prefix, run in (("source", 1), ("target", 2)):
            command.extend([f"--{prefix}-manifest", f"missing-{prefix}.json",
                            f"--{prefix}-sha256", "1" * 64,
                            f"--{prefix}-commit", "1" * 40,
                            f"--{prefix}-run", str(run)])
        result = subprocess.run(command, capture_output=True, text=True, timeout=5)
        self.assertEqual(result.returncode, 2)
        self.assertIn("awaits native qualification", result.stderr)


if __name__ == "__main__":
    unittest.main()
