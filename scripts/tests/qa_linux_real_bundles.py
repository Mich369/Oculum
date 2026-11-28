"""Offline qualification of two Linux x64 Oculum Flutter runtime bundles."""

import argparse
from base64 import urlsafe_b64encode
from contextlib import ExitStack
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets/update"))
import linux_delta as core
import linux_delta_driver as driver

SAVE_KEY = "oculum_save_v9_manual_rgb_opacity_clean"
SAVE_FILE = urlsafe_b64encode(SAVE_KEY.encode()).decode().rstrip("=") + ".json"
APP_ID = "com.mich.oculum"
PROBE = "--oculum-linux-update-probe"
APP_NOTE = "Synthetic Oculum campaign for offline update QA"
SENTINEL = "oculumLinuxOfflineSentinel"


def checked(condition, message):
    if not condition:
        raise AssertionError(message)


def fixture_save(data_home, *, corrupt=False):
    support = data_home / APP_ID
    blobs = support / "oculum_save_blobs"
    blobs.mkdir(parents=True, exist_ok=True)
    primary = blobs / SAVE_FILE
    contents = {
        "saveRevision": 17,
        "schedaCorrente": 0,
        "schedePersonaggio": [{
            "id": "qa-linux-sheet",
            "sheetTag": "QA-LINUX-SHEET",
            "nome": "Verifica Linux",
            "livello": 3,
            "notePersonaggio": APP_NOTE,
        }],
        SENTINEL: "saved-before-update",
    }
    primary.write_text("{ invalid save" if corrupt else json.dumps(contents), encoding="utf-8")
    return primary


def inspect_save(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    checked(data.get(SENTINEL) == "saved-before-update", "Synthetic save metadata lost")
    checked(any(sheet.get("notePersonaggio") == APP_NOTE for sheet in data["schedePersonaggio"]),
            "Synthetic sheet content lost")


def signed_locally(runtime, out, commit, run):
    raw = core.build_payload(runtime, out, commit=commit, run=run, arch="x64")
    manifest = core.load_manifest(raw, core.sha256(raw), commit=commit, run=run, arch="x64")
    for name in ("oculum", "lib/libapp.so", "data/flutter_assets/AssetManifest.bin"):
        checked(name in manifest.files, f"Incomplete Flutter release bundle: {name}")
    receipt = {"commit": commit, "runId": run, "bytes": len(raw), "sha256": core.sha256(raw),
               "packageBytes": manifest.package_bytes, "packageSha256": manifest.package_sha256}
    return raw, manifest, receipt


def local_ranges(archive, manifest, requests):
    def read(offset, size):
        checked(0 <= offset < offset + size <= manifest.package_bytes, "Range outside local ZIP")
        requests.append((offset, size))
        with archive.open("rb") as source:
            source.seek(offset)
            remainder = size
            while remainder:
                chunk = source.read(min(core.BLOCK, remainder))
                checked(bool(chunk), "Local Range truncated")
                yield chunk
                remainder -= len(chunk)
    return read


def profile_environment(folder):
    env = {key: os.environ[key] for key in ("DISPLAY", "XAUTHORITY", "LANG", "LC_ALL")
           if key in os.environ}
    paths = {"HOME": "home", "XDG_CACHE_HOME": "cache", "XDG_CONFIG_HOME": "config",
             "XDG_DATA_HOME": "data", "XDG_STATE_HOME": "state", "XDG_RUNTIME_DIR": "runtime",
             "TMPDIR": "tmp"}
    for key, leaf in paths.items():
        path = folder / leaf
        path.mkdir(parents=True, mode=0o700)
        env[key] = str(path)
    unavailable_bus = f"unix:path={folder / 'unavailable-dbus'}"
    env.update({
        "PATH": os.defpath, "GDK_BACKEND": "x11", "NO_AT_BRIDGE": "1",
        "GIO_USE_VFS": "local", "DBUS_SESSION_BUS_ADDRESS": unavailable_bus,
        "DBUS_SYSTEM_BUS_ADDRESS": unavailable_bus,
    })
    return env


class FixtureProcesses:
    def __init__(self, folder, runtime, original_profile):
        self.folder = folder
        self.runtime = runtime
        self.original_profile = original_profile
        self.popen = subprocess.Popen
        self.items = []
        self.corrupt_probe = False

    def launch(self, args, **kwargs):
        is_probe = PROBE in args
        env = kwargs["env"]
        data = Path(env["XDG_DATA_HOME"])
        if is_probe:
            checked(data != self.original_profile and data.parent.name.startswith("probe-"),
                    "Probe unexpectedly reused a player profile")
            fixture_save(data, corrupt=self.corrupt_probe)
        else:
            checked(data == self.original_profile, "Normal process started in wrong QA profile")
            checked(not any(name.startswith("OCULUM_UPDATE_ACK_") for name in env),
                    "Normal process inherited a probe receipt")
        log = self.folder / f"process-{len(self.items)}.log"
        with log.open("wb") as output:
            process = self.popen(args, stdout=output, stderr=subprocess.STDOUT, **kwargs)
        self.items.append((process, is_probe, log))
        return process

    @staticmethod
    def stop(process):
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)

    def close(self):
        for process, _, _ in reversed(self.items):
            self.stop(process)

    def check_started(self, process):
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            checked(process.poll() is None, "Flutter process exited before its native lock")
            try:
                with core.update_lock(self.runtime):
                    pass
            except BlockingIOError:
                break
            time.sleep(.1)
        else:
            raise AssertionError("Flutter did not take the shared lock")
        time.sleep(1)
        checked(process.poll() is None, "Flutter startup did not stay alive")


def qualify(args, scratch):
    installation = scratch / "portable"
    runtime = installation / "app"
    shutil.copytree(args.source, runtime, symlinks=True)
    (installation / core.PORTABLE_MARKER).write_bytes(core.PORTABLE_MARKER_BYTES)
    old_zip = scratch / "source.zip"
    old_raw, old, old_receipt = signed_locally(runtime, old_zip, args.source_commit, 1)
    old_zip.unlink()
    new_zip = scratch / "target.zip"
    new_raw, new, new_receipt = signed_locally(args.target, new_zip, args.target_commit, 2)
    pristine = core.prepare(runtime, new, old)
    checked("oculum" in pristine.changed or "lib/libapp.so" in pristine.changed,
            "Different build identifiers produced no runtime change")
    checked(pristine.download_bytes < new.package_bytes,
            "Sparse transfer should consume fewer bytes than the whole ZIP")
    untouched = sorted(set(new.files) - set(pristine.changed))
    checked(bool(untouched), "The manifests have no common runtime files")
    old_inodes = {name: (runtime / name).stat().st_ino for name in old.files}

    env = profile_environment(scratch / "fake-player")
    data = Path(env["XDG_DATA_HOME"])
    player_save = fixture_save(data)
    player_attachment = data / APP_ID / "synthetic-attachment.txt"
    player_attachment.write_bytes(b"attachment preserved")
    local_runtime_file = runtime / "data" / "synthetic-custom.json"
    local_runtime_file.write_bytes(b'{"live":false}')
    local_inode = local_runtime_file.stat().st_ino
    cache = Path(env["XDG_CACHE_HOME"]) / APP_ID
    cache.mkdir()
    processes = FixtureProcesses(scratch, runtime, data)

    def stage():
        work = Path(driver.mkdtemp(prefix="oculum-update-2-", dir=cache))
        (work / "linux-source.json").write_bytes(old_raw)
        (work / "linux-target.json").write_bytes(new_raw)
        config = {"edition": "normal", "executable": str(runtime / "oculum"),
                  "source": old_receipt, "target": new_receipt}
        driver.write_json(work, "linux-config.json", config)
        driver.run(work, "preview")
        previews = driver.read_json(work / "linux-preview.json", 12 * core.BLOCK)
        checked(previews == driver.view(pristine), "Preview differs from the initial inspection")
        requests = []
        with patch.object(core, "github_ranges",
                          side_effect=lambda manifest: local_ranges(new_zip, manifest, requests)):
            driver.run(work, "stage")
        checked(len(requests) == len(pristine.changed)
                and sum(length for _, length in requests) == pristine.download_bytes,
                "Observed Range bytes differ from the confirmed plan")
        return work, config

    def assert_profile():
        inspect_save(player_save)
        checked(player_attachment.read_bytes() == b"attachment preserved", "Player attachment lost")
        checked(local_runtime_file.read_bytes() == b'{"live":false}'
                and local_runtime_file.stat().st_ino == local_inode, "Unmanaged runtime file changed")

    def assert_runtime(manifest, names):
        checked(all(core.matches(core.state(runtime, name), member.snapshot)
                    for name, member in manifest.files.items()), "Installed runtime does not match manifest")
        checked(all((runtime / name).stat().st_ino == old_inodes[name] for name in names),
                "An unchanged or restored runtime file lost its inode")
        checked(not core.pending_journals(runtime), "Unexpected pending transaction")
        assert_profile()

    with ExitStack() as cleanup:
        cleanup.callback(processes.close)
        cleanup.enter_context(patch.dict(os.environ, env, clear=True))
        cleanup.enter_context(patch.object(driver.subprocess, "Popen", side_effect=processes.launch))
        try:
            work, config = stage()
            active = processes.launch([str(runtime / "oculum")], env=env, cwd=runtime,
                                      start_new_session=True)
            processes.check_started(active)
            try:
                driver.apply_after_exit(work, config)
            except BlockingIOError:
                checked(len(processes.items) == 1, "Blocked handoff opened an extra process")
            else:
                raise AssertionError("Update wrote while the old Flutter process was open")
            assert_runtime(old, old.files)
            processes.stop(active)
            print("Old real Flutter runtime protected by its live lock", flush=True)

            processes.corrupt_probe = True
            try:
                driver.apply_after_exit(work, config)
            except ValueError as failure:
                checked("boot confirmation" in str(failure), "Unexpected rollback reason")
            else:
                raise AssertionError("Corrupt isolated save incorrectly confirmed startup")
            probe, is_probe, _ = processes.items[-2]
            checked(is_probe and probe.poll() == 65, "Expected rejection by real Dart save-load gate")
            old_restart, is_probe, _ = processes.items[-1]
            checked(not is_probe, "Rollback did not launch the old Flutter executable")
            processes.check_started(old_restart)
            assert_runtime(old, old.files)
            processes.stop(old_restart)
            print("Corrupt isolated save rejected by real app; source restored with original inodes", flush=True)

            processes.corrupt_probe = False
            work, config = stage()
            driver.apply_after_exit(work, config)
            probe, is_probe, _ = processes.items[-2]
            checked(is_probe and probe.poll() == 0, "Confirmed real Flutter probe did not exit normally")
            new_restart, is_probe, _ = processes.items[-1]
            checked(not is_probe, "Installed runtime did not relaunch normally")
            processes.check_started(new_restart)
            checked(driver.read_json(work / "update-status.json")["state"] == "success",
                    "Final status absent")
            assert_runtime(new, untouched)
            print(json.dumps({"sourceCommit": old.commit, "targetCommit": new.commit,
                              "filesChanged": len(pristine.changed),
                              "downloadBytes": pristine.download_bytes, "wholeZipBytes": new.package_bytes,
                              "unchangedInodes": len(untouched), "profileSentinel": "preserved"}),
                  flush=True)
        except Exception:
            for _, probe, log in processes.items:
                print(f"{log.name} ({'probe' if probe else 'normal'})", file=sys.stderr)
                print("\n".join(log.read_text(errors="replace").splitlines()[-18:]), file=sys.stderr)
            raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--target", type=Path, required=True)
    parser.add_argument("--source-commit", required=True)
    parser.add_argument("--target-commit", required=True)
    parser.add_argument("--scratch", type=Path, required=True)
    parser.add_argument("--host-net", required=True)
    args = parser.parse_args()
    checked(sys.platform.startswith("linux") and os.uname().machine == "x86_64"
            and os.getuid() != 0, "Use an unprivileged Linux x64 fixture runner")
    checked(os.environ.get("DISPLAY"), "Xvfb display missing")
    checked(os.readlink("/proc/self/ns/net") != args.host_net, "QA must run in a private network namespace")
    interfaces = {line.split(":", 1)[0].strip()
                  for line in Path("/proc/net/dev").read_text().splitlines() if ":" in line}
    checked(interfaces == {"lo"}, "Network namespace exposes a non-loopback interface")
    checked(core.COMMIT.fullmatch(args.source_commit) and core.COMMIT.fullmatch(args.target_commit)
            and args.source_commit != args.target_commit, "Distinct full Git commits required")
    with TemporaryDirectory(prefix="real-oculum-linux-", dir=args.scratch) as directory:
        qualify(args, Path(directory).resolve())


if __name__ == "__main__":
    main()
