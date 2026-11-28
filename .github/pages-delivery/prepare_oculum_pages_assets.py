"""Keep Pages under its site limit with public, byte-identical Git WebPs."""

import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys


PREFIXES = ("assets/oculum/home_art_webp", "assets/oculum/home_art_authored")
IMAGE = re.compile(r"[a-zA-Z0-9_-][a-zA-Z0-9_.-]*\.webp")
SITE_LIMIT = 1_000_000_000
BOOTSTRAP_FLAG = "__OCULUM_WEB_REMOTE_IMAGES__"


def git_visual_blobs(repository, commit):
    output = subprocess.check_output(
        ["git", "-C", str(repository), "ls-tree", "-rz", commit, "--", *PREFIXES],
    )
    result = {}
    for row in output.split(b"\0"):
        if row:
            metadata, raw_path = row.split(b"\t", 1)
            mode, kind, digest = metadata.split(b" ")
            path = raw_path.decode("utf-8")
            if (mode in {b"100644", b"100755"} and kind == b"blob"
                    and path.rsplit("/", 1)[0] in PREFIXES and IMAGE.fullmatch(path.rsplit("/", 1)[1])):
                result[path] = digest.decode("ascii")
    return result


def matching_web_images(build, repository, commit, manifest):
    blobs = git_visual_blobs(repository, commit)
    for name, blob in blobs.items():
        relative = "assets/" + name
        row = manifest.get(relative)
        target = build / relative
        if (not isinstance(row, list) or len(row) != 2 or target.is_symlink()
                or not target.is_file() or not target.resolve().is_relative_to(build)):
            continue
        size = target.stat().st_size
        if row[1] != size or size <= 0:
            continue
        git_digest = hashlib.sha1(usedforsecurity=False)
        git_digest.update(f"blob {size}\0".encode("ascii"))
        sha256 = hashlib.sha256()
        with target.open("rb") as data:
            for chunk in iter(lambda: data.read(128 * 1024), b""):
                git_digest.update(chunk)
                sha256.update(chunk)
        if (git_digest.hexdigest() == blob and sha256.hexdigest() == row[0]):
            yield relative, target, size


def prepare_pages_assets(build, repository, commit, delivery_revision):
    if any(re.fullmatch(r"[0-9a-f]{40}", value) is None for value in (commit, delivery_revision)):
        raise ValueError("Full source and delivery commits are required")
    build = build.resolve(strict=True)
    marker_path = build / "oculum-resources.json"
    bootstrap_path = build / "flutter_bootstrap.js"
    marker = json.loads(marker_path.read_text(encoding="utf-8"))
    compiled = json.loads((build / "oculum-build.json").read_text(encoding="utf-8"))
    bootstrap = bootstrap_path.read_text(encoding="utf-8")
    worker = (build / "oculum_resource_worker.js").read_text(encoding="utf-8")
    if (compiled.get("commit") != commit or marker["commit"] != commit or bootstrap.count(BOOTSTRAP_FLAG) != 1
            or "oculum-github-raw-v1" not in worker):
        raise ValueError("Build is not ready to load verified public WebPs")

    candidates = list(matching_web_images(build, repository, commit, marker["files"]))
    total = sum(path.stat().st_size for path in build.rglob("*") if path.is_file())
    offloaded_bytes = sum(size for _, _, size in candidates)
    for relative, _, _ in candidates:
        marker["files"][relative].append("github-raw")
    new_manifest = json.dumps(marker, separators=(",", ":")) + "\n"
    manifest_growth = len(new_manifest.encode("utf-8")) - marker_path.stat().st_size
    delivery_marker = json.dumps({"compiledCommit": commit, "deliveryRevision": delivery_revision}) + "\n"
    retained_bytes = total - offloaded_bytes + manifest_growth + len(delivery_marker.encode("utf-8"))
    if not candidates or retained_bytes > SITE_LIMIT:
        raise ValueError("Pages site would exceed its size budget after verified offload")

    marker_path.write_text(new_manifest, encoding="utf-8")
    bootstrap_path.write_text(bootstrap.replace(BOOTSTRAP_FLAG, "enabled"), encoding="utf-8")
    (build / "oculum-pages-delivery.json").write_text(delivery_marker, encoding="utf-8")
    for _, target, _ in candidates:
        target.unlink()
    print(f"Pages keeps {retained_bytes} bytes and serves "
          f"{len(candidates)} verified WebPs ({offloaded_bytes} bytes) from the source commit.")


if __name__ == "__main__":
    prepare_pages_assets(Path("build/web"), Path.cwd(), sys.argv[1], sys.argv[2])
