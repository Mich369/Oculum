"""Linux updater worker for a private work directory prepared by Oculum."""

from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
from tempfile import TemporaryDirectory, mkdtemp
import time

# Trusted bundled files share an owner-only directory. Python is run with -I.
sys.path.insert(0, str(Path(__file__).resolve().parent))
import linux_delta as core


WORK = re.compile(r"oculum-update-[0-9]+-[A-Za-z0-9_-]+")
STAGE = re.compile(r"\.oculum-linux-stage-[A-Za-z0-9_-]+")


def read_json(path, cap=65536):
    if path.is_symlink() or not path.is_file() or path.stat().st_size > cap:
        raise ValueError("Invalid Linux update receipt")
    return json.loads(path.read_bytes())


def write_json(work, name, value):
    temporary = work / (name + "." + secrets.token_hex(8))
    with temporary.open("x", encoding="utf-8") as out:
        json.dump(value, out, separators=(",", ":"))
        out.flush()
        os.fsync(out.fileno())
    os.replace(temporary, work / name)


def status(work, config, value):
    write_json(work, "update-status.json", {
        "state": value, "edition": config["edition"], "commit": config["target"]["commit"],
        "updatedAtUtc": datetime.now(timezone.utc).isoformat(),
    })


def private_directory(path):
    info = path.lstat()
    return path.is_dir() and not path.is_symlink() and info.st_uid == os.getuid() and not info.st_mode & 0o077


def load_index(work, expected, name):
    index = work / name
    if index.is_symlink() or index.stat().st_size != expected["bytes"] or not 0 < expected["bytes"] <= 12 * core.BLOCK:
        raise ValueError("Invalid Linux manifest dimensions")
    manifest = core.load_manifest(
        index.read_bytes(), expected["sha256"], commit=expected["commit"],
        run=expected["runId"], arch="x64",
    )
    if "packageBytes" in expected and (manifest.package_bytes, manifest.package_sha256) != (
            expected["packageBytes"], expected["packageSha256"]):
        raise ValueError("Linux manifest package does not match the public catalog")
    return manifest


def installation(config):
    if os.uname().sysname != "Linux" or os.uname().machine != "x86_64" or config["edition"] != "normal":
        raise ValueError("Unsupported Linux update architecture or edition")
    executable = Path(config["executable"])
    if executable.name != "oculum" or executable.resolve() != executable or not executable.is_file():
        raise ValueError("Unsupported Linux portable installation")
    # Stage and backup are created alongside the app, even when the profile
    # cache and portable runtime are on different volumes.
    if not os.access(executable.parent.parent, os.W_OK) or not os.access(executable.parent, os.W_OK):
        raise ValueError("The Linux portable installation is read-only")
    for directory in (executable.parent, executable.parent.parent):
        scope = directory.stat()
        if scope.st_uid != os.getuid() or scope.st_mode & 0o022:
            raise ValueError("Linux portable installation must belong to the current user")
    core.portable_installation(executable.parent)
    return executable.parent


def load_plan(work, config):
    root = installation(config)
    target = load_index(work, config["target"], "linux-target.json")
    current = config["source"]
    previous = load_index(work, current, "linux-source.json") if current else None
    return core.prepare(root, target, previous)


def view(plan):
    snapshots = [[name, state.bytes, state.sha256, state.mode] if state is not None else [name]
                 for name, state in plan.expected.items()]
    return {
        "commit": plan.target.commit, "arch": plan.target.arch, "runId": plan.target.run,
        "downloadBytes": plan.download_bytes, "changed": list(plan.changed), "removed": list(plan.removed),
        "preservedModified": list(plan.preserved_modified),
        "snapshotSha256": hashlib.sha256(json.dumps(snapshots, ensure_ascii=False).encode()).hexdigest(),
    }


def require_preview(work, plan):
    current = view(plan)
    if read_json(work / "linux-preview.json", 12 * core.BLOCK) != current:
        raise ValueError("Linux update changed after preview. Reopen the plan.")
    return current


def wait_for_exit(pid, timeout=90):
    if type(pid) is not int or pid <= 1 or pid == os.getpid():
        raise ValueError("Invalid process to wait for")
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return
        time.sleep(.15)
    raise TimeoutError("Oculum has not closed")


def verified_start(work, plan, edition, lock, timeout=45):
    if type(lock) is not int:
        raise ValueError("Linux probe requires the exclusive install lock")
    with TemporaryDirectory(prefix="probe-", dir=work) as temp:
        profile = Path(temp)
        paths = {
            "HOME": profile / "home",
            "XDG_CACHE_HOME": profile / "cache",
            "XDG_CONFIG_HOME": profile / "config",
            "XDG_DATA_HOME": profile / "data",
            "XDG_STATE_HOME": profile / "state",
            "XDG_RUNTIME_DIR": profile / "runtime",
            "TMPDIR": profile / "tmp",
        }
        for entry in paths.values():
            entry.mkdir(mode=0o700)
        cache = paths["XDG_CACHE_HOME"] / "com.mich.oculum"
        attempt = cache / work.name
        attempt.mkdir(parents=True, mode=0o700)
        ack = attempt / "startup-ack.json"
        token = secrets.token_hex(16)
        env = {key: os.environ[key] for key in ("DISPLAY", "XAUTHORITY", "LANG", "LC_ALL")
               if key in os.environ}
        # A known-unavailable bus prevents auto-discovery of the current desktop
        # keyring. X11 is the qualified graphical path for this gated probe.
        offline_bus = f"unix:path={profile / 'unavailable-dbus'}"
        env.update({key: str(folder) for key, folder in paths.items()})
        env.update({
            "PATH": os.defpath, "GDK_BACKEND": "x11", "NO_AT_BRIDGE": "1",
            "XDG_SESSION_TYPE": "x11", "GIO_USE_VFS": "local",
            "DBUS_SESSION_BUS_ADDRESS": offline_bus, "DBUS_SYSTEM_BUS_ADDRESS": offline_bus,
            "OCULUM_LINUX_PROBE_LOCK_FD": str(lock),
            "OCULUM_UPDATE_ACK_PATH": str(ack), "OCULUM_UPDATE_ACK_TOKEN": token,
        })
        app = subprocess.Popen([str(plan.root / "oculum"), "--oculum-linux-update-probe"],
                               cwd=profile, env=env, start_new_session=True, pass_fds=(lock,))
        try:
            wanted = {"token": token, "commit": plan.target.commit, "edition": edition}
            if app.wait(timeout=timeout) != 0 or read_json(ack, 1024) != wanted:
                raise ValueError("Linux boot confirmation not received")
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise ValueError("Linux boot confirmation not received") from exc
        finally:
            if app.poll() is None:
                app.terminate()
                try:
                    app.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    app.kill()
                    app.wait()


def run(work, operation):
    if not private_directory(work) or not WORK.fullmatch(work.name):
        raise ValueError("Invalid private Linux update directory")
    config = read_json(work / "linux-config.json")
    if operation == "apply":
        wait_for_exit(config["pid"])
        apply_after_exit(work, config)
    else:
        plan = load_plan(work, config)
        if operation == "preview":
            write_json(work, "linux-preview.json", view(plan))
            return
        if operation != "stage":
            raise ValueError("Unknown Linux update operation")
        preview = require_preview(work, plan)
        if plan.no_op:
            raise ValueError("The Linux update already matches")
        stage_work = Path(mkdtemp(prefix=".oculum-linux-stage-", dir=plan.root.parent))
        core.stage(plan, stage_work, core.github_ranges(plan.target))
        write_json(work, "linux-stage.json", {"name": stage_work.name, "preview": preview})


def apply_after_exit(work, config):
    root = installation(config)
    previous = core.state(root, "oculum")
    try:
        status(work, config, "handoff")
        plan = load_plan(work, config)
        preview = require_preview(work, plan)
        stage = read_json(work / "linux-stage.json", 12 * core.BLOCK)
        if not STAGE.fullmatch(stage["name"]) or stage["preview"] != preview:
            raise ValueError("Linux staged plan changed")
        stage_work = plan.root.parent / stage["name"]
        if not private_directory(stage_work):
            raise ValueError("Linux staging is no longer private")
        core.apply(plan, stage_work / "changed",
                   lambda lock: verified_start(work, plan, config["edition"], lock))
    except Exception:
        status(work, config, "error")
        # A failed rollback is escalated to manual recovery. Never relaunch a
        # modified executable following a failed transaction.
        if (previous is not None and not core.pending_journals(root)
                and core.state(root, "oculum") == previous):
            # If another old instance already holds the installation, leave it
            # running. Starting another process could reopen the same profile.
            try:
                with core.update_lock(root):
                    core.assert_runtime_closed(root)
            except BlockingIOError:
                pass
            else:
                relaunch(root)
        raise
    status(work, config, "success")
    relaunch(root)


def relaunch(root):
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("OCULUM_UPDATE_ACK_", "OCULUM_LINUX_PROBE_"))}
    subprocess.Popen([str(root / "oculum")], cwd=root, env=env, start_new_session=True)


if __name__ == "__main__":
    mode, directory = sys.argv[1:]
    work = Path(directory)
    if work.resolve(strict=True) != work:
        raise ValueError("Linux update work path is not canonical")
    run(work, mode)
