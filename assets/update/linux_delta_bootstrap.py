"""Preview or install a verified Oculum Linux update from an older launcher."""

import argparse
import json
import os
from pathlib import Path
from shutil import copyfile
import sys
from tempfile import mkdtemp

sys.path.insert(0, str(Path(__file__).resolve().parent))
import linux_delta_driver as driver
import linux_delta as core


def cache_directory():
    override = Path(os.environ.get("XDG_CACHE_HOME", ""))
    base = override if override.is_absolute() else Path.home() / ".cache"
    primary = base / "com.mich.oculum"
    legacy = base / "oculum"
    if not primary.is_dir() and legacy.is_dir():
        return legacy.resolve(strict=True)
    primary.mkdir(parents=True, exist_ok=True)
    return primary.resolve(strict=True)


def index_config(path, commit, run, digest):
    if not 0 < path.stat().st_size <= 12 * core.BLOCK:
        raise ValueError("Unexpected Linux manifest size")
    raw = path.read_bytes()
    manifest = core.load_manifest(raw, digest, commit=commit, run=run, arch="x64")
    return {"commit": commit, "runId": run, "bytes": len(raw), "sha256": digest,
            "packageBytes": manifest.package_bytes, "packageSha256": manifest.package_sha256}


def command():
    if len(sys.argv) > 1 and sys.argv[1] in {"recover", "check-recovery"}:
        recovery(sys.argv[2:], check_only=sys.argv[1] == "check-recovery")
        return
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--executable", type=Path, required=True)
    parser.add_argument("--cache-root", type=Path)
    for prefix in ("target", "source"):
        parser.add_argument(f"--{prefix}-manifest", type=Path, required=True)
        parser.add_argument(f"--{prefix}-sha256", required=True)
        parser.add_argument(f"--{prefix}-commit", required=True)
        parser.add_argument(f"--{prefix}-run", type=int, required=True)
    parser.add_argument("--apply", action="store_true", help="Default: show the plan and download nothing")
    lifecycle = parser.add_mutually_exclusive_group()
    lifecycle.add_argument("--pid", type=int, help="Wait for this Oculum PID after downloading")
    lifecycle.add_argument("--closed", action="store_true", help="Confirm that Oculum is already closed")
    args = parser.parse_args()
    if args.apply and not (args.pid or args.closed):
        parser.error("--apply requires --pid or --closed")
    if args.source_run >= args.target_run:
        parser.error("The target must be a newer verified build")
    # Input digests come from the release metadata verified by the operator.
    target = index_config(args.target_manifest, args.target_commit, args.target_run, args.target_sha256)
    source = index_config(args.source_manifest, args.source_commit, args.source_run, args.source_sha256)
    cache = args.cache_root.resolve(strict=True) if args.cache_root else cache_directory()
    work = Path(mkdtemp(prefix=f"oculum-update-{args.target_run}-", dir=cache))
    config = {
        "executable": str(args.executable.resolve(strict=True)),
        "target": target, "source": source, "edition": "normal", "pid": args.pid,
    }
    copyfile(args.target_manifest, work / "linux-target.json")
    copyfile(args.source_manifest, work / "linux-source.json")
    driver.write_json(work, "linux-config.json", config)
    driver.run(work, "preview")
    preview = driver.read_json(work / "linux-preview.json", 12 * core.BLOCK)
    print(json.dumps(preview, ensure_ascii=False), flush=True)
    if not args.apply or not (preview["changed"] or preview["removed"]):
        return
    driver.run(work, "stage")
    if args.closed:
        driver.apply_after_exit(work, config)
    else:
        driver.run(work, "apply")


def recovery(arguments, check_only=False):
    parser = argparse.ArgumentParser(
        description="Restore an interrupted Oculum Linux update with the app closed",
    )
    parser.add_argument("--executable", type=Path, required=True)
    if not check_only:
        parser.add_argument("--closed", action="store_true", required=True)
    args = parser.parse_args(arguments)
    if not sys.platform.startswith("linux") or args.executable.name != "oculum":
        raise ValueError("Expected the Linux Oculum executable")
    root = args.executable.parent.resolve(strict=True)
    pending = core.pending_journals(root)
    if check_only:
        return sys.exit(3 if pending else 0)
    if len(pending) > 1:
        raise ValueError("Multiple unfinished Linux transactions require manual recovery")
    recovered = bool(pending and core.recover(root, pending[0]))
    print(json.dumps({"recovered": recovered}))


if __name__ == "__main__":
    command()
