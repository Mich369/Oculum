"""Prepare and verify optional Linux artifacts. No upload or channel mutation."""

import argparse
import json
from pathlib import Path
import shutil
import sys
import tarfile
from tempfile import TemporaryDirectory
from urllib.request import Request, build_opener
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "assets/update"))
import linux_delta as core


NAME = "Oculum-Linux-x64"


def expand_verified_runtime(outer, root):
    """Read only app/ members from one official, digest-attested archive."""
    with zipfile.ZipFile(outer) as wrapper:
        records = wrapper.infolist()
        tar_members = [item for item in records if item.filename == f"{NAME}.tar.gz"]
        if len(tar_members) != 1:
            raise ValueError("Expected the official single Linux x64 runtime tarball")
        with wrapper.open(tar_members[0]) as compressed, tarfile.open(fileobj=compressed, mode="r|gz") as runtime:
            seen = set()
            size = 0
            for item in runtime:
                parts = item.name.rstrip("/").split("/")
                if (not parts or parts[0] != "Oculum-Linux"
                        or any(p in {"", ".", ".."} or "\\" in p or ":" in p for p in parts)):
                    raise ValueError(f"Invalid Linux package path: {item.name!r}")
                if item.isdir():
                    continue
                if not item.isfile() or item.name in seen:
                    raise ValueError("Invalid or repeated Linux package member")
                seen.add(item.name)
                if len(parts) == 2 and parts[1] in {"Avvia-Oculum.sh", "LEGGIMI-LINUX.txt", core.PORTABLE_MARKER}:
                    continue
                if len(parts) == 3 and parts[1] == "update" and parts[2] in {
                        "linux_delta.py", "linux_delta_driver.py", "linux_delta_bootstrap.py"}:
                    continue
                if len(parts) < 3 or parts[1] != "app":
                    raise ValueError("Unrecognized Linux package file")
                name = "/".join(parts[2:])
                core.parts_for(name)
                size += item.size
                if item.size < 0 or size > 8 * 1024 ** 3:
                    raise ValueError("Oversized Linux runtime")
                destination = root / name
                destination.parent.mkdir(parents=True, exist_ok=True)
                with runtime.extractfile(item) as source, destination.open("xb") as out:
                    shutil.copyfileobj(source, out, length=core.BLOCK)
                destination.chmod(item.mode)


def prepare(args):
    if args.artifact.stat().st_size != args.artifact_bytes or core.file_sha256(args.artifact) != args.artifact_sha256:
        raise ValueError("Linux release archive does not match its verified release digest")
    args.output.mkdir(parents=True, exist_ok=True)
    manifest = args.output / f"{NAME}-Incrementale.json"
    payload = args.output / f"{NAME}-Runtime.zip"
    with TemporaryDirectory(prefix="verified-linux-bundle-", dir=args.output) as temp:
        root = Path(temp) / "app"
        root.mkdir()
        expand_verified_runtime(args.artifact, root)
        raw = core.build_payload(root, payload, commit=args.commit, run=args.run, arch="x64")
    with manifest.open("xb") as out:
        out.write(raw)
    print(json.dumps({"manifest": str(manifest), "bytes": len(raw), "sha256": core.sha256(raw)}))


def verify_public(args):
    raw = args.manifest.read_bytes()
    manifest = core.load_manifest(raw, core.sha256(raw), commit=args.commit, run=args.run, arch="x64")
    base = core.package_url(args.run, "x64").rsplit("/", 1)[0]
    url = f"{base}/{NAME}-Incrementale.json"
    opener = build_opener(core.GithubRedirect())
    attest_release(opener, manifest, len(raw), core.sha256(raw))
    request = Request(url, headers={"Accept-Encoding": "identity", "User-Agent": "Oculum-Linux-Public-QA"})
    with opener.open(request, timeout=30) as response:
        if (response.status != 200 or not core.trusted_download(response.geturl())
                or response.headers.get("Content-Length") != str(len(raw))
                or response.read(len(raw) + 1) != raw):
            raise ValueError("Public Linux index bytes differ from the verified fixture")
    # Anonymous ranges attest that the CDN serves the exact compressed members.
    read = core.github_ranges(manifest, opener)
    probed = [manifest.files[name] for name in sorted(core.REQUIRED)]
    class Sink:
        def write(self, chunk):
            return len(chunk)
    for item in probed:
        core.decode_member(read(item.offset, item.packed_bytes), item, Sink())
    entry = {"artifact": "Oculum-Linux", "edition": "linux-x64", "bytes": len(raw),
             "sha256": "sha256:" + core.sha256(raw), "url": url, "package": {
                 "url": core.package_url(args.run, "x64"), "bytes": manifest.package_bytes,
                 "sha256": "sha256:" + manifest.package_sha256,
             }}
    print(json.dumps({"incrementalCandidate": entry, "anonymousProbes": len(probed)}, separators=(",", ":")))


def attest_release(opener, manifest, manifest_size, manifest_sha256):
    api = f"https://api.github.com/repos/Mich369/Oculum/releases/tags/oculum-build-{manifest.run}"
    request = Request(api, headers={"Accept": "application/vnd.github+json", "User-Agent": "Oculum-Linux-Public-QA"})
    with opener.open(request, timeout=20) as response:
        if response.status != 200 or response.geturl() != api:
            raise ValueError("Linux GitHub release metadata unavailable")
        raw = response.read(2 * core.BLOCK + 1)
    if len(raw) > 2 * core.BLOCK:
        raise ValueError("Linux GitHub release metadata is too large")
    release = json.loads(raw)
    if (release["target_commitish"] != manifest.commit or release["draft"] is not False
            or release["prerelease"] is not False or release["tag_name"] != f"oculum-build-{manifest.run}"):
        raise ValueError("Linux release commit identity is not verified")
    package = core.package_url(manifest.run, "x64")
    base = package.rsplit("/", 1)[0]
    expected = {
        f"{NAME}-Incrementale.json": (f"{base}/{NAME}-Incrementale.json", manifest_size, manifest_sha256),
        f"{NAME}-Runtime.zip": (package, manifest.package_bytes, manifest.package_sha256),
    }
    for name, details in expected.items():
        matches = [item for item in release["assets"] if item["name"] == name and item["state"] == "uploaded"]
        if len(matches) != 1 or (matches[0]["browser_download_url"], matches[0]["size"], matches[0]["digest"]) != (
                details[0], details[1], "sha256:" + details[2]):
            raise ValueError(f"Published Linux asset does not match the built bytes: {name}")


def bootstrap(args):
    files = ROOT / "assets/update"
    with zipfile.ZipFile(args.output, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for name in ("linux_delta.py", "linux_delta_driver.py", "linux_delta_bootstrap.py"):
            archive.write(files / name, name)
    print(json.dumps({"bootstrap": str(args.output), "sha256": core.file_sha256(args.output)}))


def command():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True)
    make = commands.add_parser("prepare")
    make.add_argument("--artifact", type=Path, required=True)
    make.add_argument("--artifact-bytes", type=int, required=True)
    make.add_argument("--artifact-sha256", required=True)
    make.add_argument("--output", type=Path, required=True)
    make.add_argument("--commit", required=True)
    make.add_argument("--run", type=int, required=True)
    make.set_defaults(action=prepare)
    check = commands.add_parser("verify-public")
    check.add_argument("--manifest", type=Path, required=True)
    check.add_argument("--commit", required=True)
    check.add_argument("--run", type=int, required=True)
    check.set_defaults(action=verify_public)
    boot = commands.add_parser("bootstrap")
    boot.add_argument("--output", type=Path, required=True)
    boot.set_defaults(action=bootstrap)
    args = parser.parse_args()
    args.action(args)


if __name__ == "__main__":
    command()
