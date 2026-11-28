"""Linux portable runtime delta draft. No live installer entry point."""

from contextlib import contextmanager
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import stat
import struct
import sys
from types import MappingProxyType
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
import zipfile
import zlib


BLOCK = 1024 * 1024
MAX_PACKAGE = 2 * 1024 ** 3
SHA = re.compile(r"[0-9a-f]{64}")
COMMIT = re.compile(r"[0-9a-f]{40}")
PATH_SEGMENT = re.compile(r"[^/\\:\x00-\x1f\x7f]+")
LOCAL_HEADER = struct.Struct("<4s5H3I2H")
REQUIRED = frozenset({"oculum", "lib/libflutter_linux_gtk.so", "data/icudtl.dat"})
DOWNLOAD_HOSTS = {"github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"}
TRANSACTION = "transaction.json"
LOCK_NAME = ".oculum-linux-update.lock"
PORTABLE_MARKER = ".oculum-linux-portable-v2"
PORTABLE_MARKER_BYTES = b"oculum-linux-portable-v2\n"


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def file_sha256(path):
    digest = hashlib.sha256()
    fd = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_BINARY", 0))
    with os.fdopen(fd, "rb") as handle:
        if not stat.S_ISREG(os.fstat(handle.fileno()).st_mode):
            raise ValueError(f"Not a regular file: {path}")
        for block in iter(lambda: handle.read(BLOCK), b""):
            digest.update(block)
    return digest.hexdigest()


def package_url(run, arch):
    return f"https://github.com/Mich369/Oculum/releases/download/oculum-build-{run}/Oculum-Linux-{arch}-Runtime.zip"


def parts_for(path):
    if not isinstance(path, str) or len(path) > 1024:
        raise ValueError("Invalid Linux runtime path")
    parts = path.split("/")
    if path != "oculum" and (len(parts) < 2 or parts[0] not in {"lib", "data"}):
        raise ValueError(f"Path outside the managed Linux runtime: {path!r}")
    if any(part in {".", ".."} or not PATH_SEGMENT.fullmatch(part) for part in parts):
        raise ValueError(f"Invalid Linux runtime path: {path!r}")
    return parts


def path_info(root, relative):
    """Inspect each component without following a symlink."""
    cursor = root
    parts = parts_for(relative)
    for index, component in enumerate(parts):
        cursor /= component
        try:
            info = cursor.lstat()
        except FileNotFoundError:
            return root.joinpath(*parts), None
        is_leaf = index == len(parts) - 1
        expected = stat.S_ISREG if is_leaf else stat.S_ISDIR
        if not expected(info.st_mode) or getattr(info, "st_file_attributes", 0) & 0x400:
            raise ValueError(f"Unexpected file type in managed runtime: {relative!r}")
    return cursor, info


@dataclass(frozen=True)
class Snapshot:
    bytes: int
    sha256: str
    mode: int


@dataclass(frozen=True)
class Member:
    snapshot: Snapshot
    offset: int
    packed_bytes: int
    method: int


@dataclass(frozen=True)
class Manifest:
    commit: str
    run: int
    arch: str
    package_bytes: int
    package_sha256: str
    files: object


@dataclass(frozen=True)
class Plan:
    root: Path
    target: Manifest
    expected: object
    changed: tuple
    removed: tuple
    preserved_modified: tuple

    @property
    def download_bytes(self):
        return sum(self.target.files[name].packed_bytes for name in self.changed)

    @property
    def no_op(self):
        return not self.changed and not self.removed


def load_manifest(raw, digest, *, commit, run, arch):
    if len(raw) > 12 * BLOCK or sha256(raw) != digest:
        raise ValueError("Linux manifest failed SHA-256 verification")
    package = json.loads(raw)
    if (type(run) is not int or run <= 0 or not COMMIT.fullmatch(commit)
            or arch not in {"x64", "arm64"}
            or type(package["schemaVersion"]) is not int or package["schemaVersion"] != 1
            or package["platform"] != "linux"
            or (package["commit"], package["runId"], package["arch"]) != (commit, run, arch)):
        raise ValueError("Linux manifest does not describe the trusted build")
    zip_info = package["package"]
    size = zip_info["bytes"]
    if (type(size) is not int or not 0 < size < MAX_PACKAGE
            or zip_info["url"] != package_url(run, arch)
            or not SHA.fullmatch(zip_info["sha256"])):
        raise ValueError("Untrusted Linux ZIP identity")
    files = {}
    spans = []
    for record in package["files"]:
        name = record["path"]
        parts_for(name)
        length, packed, offset = record["bytes"], record["packedBytes"], record["offset"]
        mode, method, digest = record["mode"], record["method"], record["sha256"]
        if (name in files or any(type(number) is not int for number in (length, packed, offset, method, mode))
                or not (0 <= length < MAX_PACKAGE and 0 < packed <= size and 0 <= offset <= size - packed)
                or mode not in {0o644, 0o755} or (name == "oculum" and mode != 0o755)
                or method != zipfile.ZIP_DEFLATED or not SHA.fullmatch(digest)):
            raise ValueError(f"Invalid Linux ZIP member: {name!r}")
        files[name] = Member(Snapshot(length, digest, mode), offset, packed, method)
        spans.append((offset, offset + packed))
    if not REQUIRED <= files.keys():
        raise ValueError("Incomplete Linux runtime")
    for name in files:
        parts = parts_for(name)
        if any("/".join(parts[:index]) in files for index in range(1, len(parts))):
            raise ValueError("Linux path is both a file and a directory")
    spans.sort()
    if any(right[0] < left[1] for left, right in zip(spans, spans[1:])):
        raise ValueError("Overlapping Linux payload ranges")
    return Manifest(commit, run, arch, size, zip_info["sha256"], MappingProxyType(files))


def build_payload(bundle, output, *, commit, run, arch, modes=None):
    """CI-side direct member ZIP. Keep the historic tar.gz as the manual download."""
    members = []
    with zipfile.ZipFile(output, "x", compression=zipfile.ZIP_DEFLATED) as archive:
        for child in sorted(bundle.rglob("*")):
            info = child.lstat()
            if stat.S_ISDIR(info.st_mode) and not getattr(info, "st_file_attributes", 0) & 0x400:
                continue
            name = child.relative_to(bundle).as_posix()
            path_info(bundle, name)
            mode = (modes or {}).get(name, stat.S_IMODE(info.st_mode))
            if mode not in {0o644, 0o755}:
                raise ValueError(f"Unexpected Linux permissions: {name!r}")
            item = zipfile.ZipInfo(name)
            item.create_system = 3
            item.external_attr = (stat.S_IFREG | mode) << 16
            item.compress_type = zipfile.ZIP_DEFLATED
            digest = hashlib.sha256()
            with archive.open(item, "w") as dest, child.open("rb") as source:
                for chunk in iter(lambda: source.read(BLOCK), b""):
                    dest.write(chunk)
                    digest.update(chunk)
            members.append((item, digest.hexdigest(), mode))
    files = []
    with output.open("rb") as payload:
        for item, digest, mode in members:
            payload.seek(item.header_offset)
            header = LOCAL_HEADER.unpack(payload.read(LOCAL_HEADER.size))
            if header[0] != b"PK\x03\x04":
                raise ValueError("Generated ZIP local header missing")
            offset = item.header_offset + LOCAL_HEADER.size + header[-2] + header[-1]
            files.append({
                "path": item.filename, "bytes": item.file_size, "sha256": digest,
                "mode": mode, "offset": offset, "packedBytes": item.compress_size,
                "method": item.compress_type,
            })
    record = {
        "schemaVersion": 1, "platform": "linux", "commit": commit, "runId": run, "arch": arch,
        "package": {"url": package_url(run, arch), "bytes": output.stat().st_size, "sha256": file_sha256(output)},
        "files": files,
    }
    raw = json.dumps(record, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode()
    load_manifest(raw, sha256(raw), commit=commit, run=run, arch=arch)
    return raw


def state(root, name):
    path, info = path_info(root, name)
    if info is None:
        return None
    return Snapshot(info.st_size, file_sha256(path), stat.S_IMODE(info.st_mode))


def matches(actual, official):
    if official is None:
        return actual is None
    return (actual is not None and actual.bytes == official.bytes and actual.sha256 == official.sha256
            and (os.name != "posix" or actual.mode == official.mode))


def prepare(root, target, previous):
    if not root.is_dir() or root.is_symlink() or root.resolve() != root.absolute():
        raise ValueError("The Linux installation must be a real directory")
    if pending_journals(root):
        raise ValueError("Recover the unfinished Linux update before retrying")
    if previous is not None and (previous.arch != target.arch or previous.run > target.run):
        raise ValueError("Linux source and target releases do not match")
    old_files = {} if previous is None else previous.files
    known = set(target.files) | set(old_files)
    expected = {name: state(root, name) for name in sorted(known)}
    changed, removed, preserved = [], [], []
    for name, current in expected.items():
        old = old_files.get(name)
        member = target.files.get(name)
        if member is None:
            if current is not None:
                (removed if matches(current, old.snapshot) else preserved).append(name)
        elif not matches(current, member.snapshot):
            if current is not None and (old is None or not matches(current, old.snapshot)):
                raise ValueError(f"Local file needs a manual decision: {name}")
            changed.append(name)
    return Plan(root, target, MappingProxyType(expected), tuple(changed), tuple(removed), tuple(preserved))


def decode_member(chunks, record, output):
    """Bound compressed and inflated streams and attest output before use."""
    decoder = zlib.decompressobj(-15)
    digest = hashlib.sha256()
    encoded, decoded = 0, 0

    def write(data):
        nonlocal decoded
        decoded += len(data)
        if decoded > record.snapshot.bytes:
            raise ValueError("Linux member exceeds its declared size")
        digest.update(data)
        output.write(data)

    for chunk in chunks:
        encoded += len(chunk)
        if encoded > record.packed_bytes:
            raise ValueError("Linux member exceeded its Range")
        while chunk:
            write(decoder.decompress(chunk, BLOCK))
            if decoder.unused_data:
                raise ValueError("Unexpected trailing data in Linux member")
            chunk = decoder.unconsumed_tail
    while True:
        remaining = decoder.decompress(b"", BLOCK)
        if not remaining:
            break
        write(remaining)
    if (encoded != record.packed_bytes or not decoder.eof or decoded != record.snapshot.bytes
            or digest.hexdigest() != record.snapshot.sha256):
        raise ValueError("Linux member SHA-256 or size mismatch")


def trusted_download(url):
    parsed = urlsplit(url)
    return (parsed.scheme == "https" and parsed.hostname in DOWNLOAD_HOSTS
            and parsed.port in {None, 443} and parsed.username is None and parsed.password is None
            and not parsed.fragment)


class GithubRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not trusted_download(newurl):
            raise ValueError("Unexpected Linux update redirect")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def github_ranges(manifest, opener=None):
    if opener is None:
        opener = build_opener(GithubRedirect())
    url = package_url(manifest.run, manifest.arch)

    def read(offset, count):
        end = offset + count - 1
        request = Request(url, headers={
            "Range": f"bytes={offset}-{end}", "Accept-Encoding": "identity",
            "User-Agent": "Oculum-Linux-Update",
        })
        with opener.open(request, timeout=30) as response:
            if (not trusted_download(response.geturl()) or response.status != 206
                    or response.headers.get("Content-Range") != f"bytes {offset}-{end}/{manifest.package_bytes}"
                    or response.headers.get("Content-Length") != str(count)
                    or response.headers.get("Content-Encoding") not in {None, "identity"}):
                raise ValueError("Linux update server returned an invalid Range")
            yield from iter(lambda: response.read(BLOCK), b"")
    return read


def stage(plan, work, read_range):
    """read_range(offset, length) must stream precisely that compressed range."""
    if plan.no_op:
        return None
    work = work.resolve(strict=True)
    if work.is_relative_to(plan.root) or plan.root.is_relative_to(work):
        raise ValueError("Work and Linux installation must be separate")
    if work.stat().st_dev != plan.root.stat().st_dev:
        raise ValueError("Linux stage and installation are on different volumes")
    staged = work / "changed"
    staged.mkdir()
    for name in plan.changed:
        record = plan.target.files[name]
        path = staged / name
        path.parent.mkdir(parents=True, exist_ok=True)
        try:
            with path.open("xb") as output:
                decode_member(read_range(record.offset, record.packed_bytes), record, output)
                output.flush()
                path.chmod(record.snapshot.mode)
                os.fsync(output.fileno())
        except Exception:
            path.unlink(missing_ok=True)
            raise
    return staged


@contextmanager
def update_lock(root):
    if os.name != "posix":
        # Windows exercises transaction fixtures only. Linux uses flock.
        yield None
        return
    import fcntl
    lock = os.open(root.parent / LOCK_NAME, os.O_CREAT | os.O_NOFOLLOW | os.O_RDWR, 0o600)
    try:
        info = os.fstat(lock)
        if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
                or stat.S_IMODE(info.st_mode) != 0o600 or info.st_nlink != 1):
            raise ValueError("Invalid Linux installation lock")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as exc:
            raise BlockingIOError("Close every Oculum instance before updating Linux") from exc
        yield lock
    finally:
        os.close(lock)


def portable_installation(root):
    marker = root.parent / PORTABLE_MARKER
    if (root.name != "app" or marker.is_symlink() or not marker.is_file()
            or marker.stat().st_size != len(PORTABLE_MARKER_BYTES)
            or marker.read_bytes() != PORTABLE_MARKER_BYTES):
        raise ValueError("Extract the current Linux portable package into a separate directory first")


def assert_runtime_closed(root):
    """Called under the install lock before applying or restoring managed files."""
    if not sys.platform.startswith("linux"):
        return
    expected = str(root / "oculum")
    for process in Path("/proc").iterdir():
        if not process.name.isdecimal():
            continue
        try:
            if process.stat().st_uid != os.getuid():
                continue
            executable = os.readlink(process / "exe")
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue
        if executable in {expected, expected + " (deleted)"}:
            raise BlockingIOError("Close the running Oculum executable before updating Linux")


def sync_dir(path):
    if os.name == "posix":
        fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)


def snapshot_dict(snapshot):
    if snapshot is None:
        return None
    return {"bytes": snapshot.bytes, "sha256": snapshot.sha256, "mode": snapshot.mode}


def parse_snapshot(raw):
    if raw is None:
        return None
    size, digest, mode = raw["bytes"], raw["sha256"], raw["mode"]
    if (type(size) is not int or not 0 <= size < MAX_PACKAGE or not SHA.fullmatch(digest)
            or type(mode) is not int or not 0 <= mode <= 0o777):
        raise ValueError("Invalid Linux transaction snapshot")
    return Snapshot(size, digest, mode)


def write_transaction(work, journal):
    temporary = work / (TRANSACTION + "." + secrets.token_hex(8))
    with temporary.open("x", encoding="utf-8") as out:
        json.dump(journal, out, separators=(",", ":"), ensure_ascii=False)
        out.flush()
        os.fsync(out.fileno())
    os.replace(temporary, work / TRANSACTION)
    sync_dir(work)


def read_transaction(work):
    path = work / TRANSACTION
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or getattr(info, "st_file_attributes", 0) & 0x400 or info.st_size > 48 * BLOCK:
        raise ValueError("Invalid Linux transaction receipt")
    journal = json.loads(path.read_bytes())
    if journal["version"] != 1 or journal["phase"] not in {"pending", "committed", "rolledBack"}:
        raise ValueError("Unknown Linux transaction receipt")
    return journal


def pending_journals(root):
    unfinished = []
    for work in root.parent.glob(".oculum-linux-stage-*"):
        receipt = work / TRANSACTION
        if not work.is_dir() or work.is_symlink() or not (receipt.exists() or receipt.is_symlink()):
            continue
        if os.name == "posix":
            scope = work.lstat()
            if scope.st_uid != os.getuid() or scope.st_mode & 0o077:
                raise ValueError("Linux update stage is not private")
        journal = read_transaction(work)
        if journal["phase"] == "pending" and journal["runtime"] == str(root):
            unfinished.append(work)
    return unfinished


def transaction_directories(root, changes):
    created = set()
    for name in changes:
        for parent in (root / name).parents:
            if parent == root:
                break
            if not parent.exists():
                created.add(parent.relative_to(root).as_posix())
    return sorted(created, key=lambda name: (name.count("/"), name))


def begin_transaction(plan, work):
    backup = work / "previous"
    backup.mkdir()
    entries = []
    for name in (*plan.changed, *plan.removed):
        installed = plan.expected[name]
        updated = plan.target.files.get(name)
        if installed is not None:
            original = backup / name
            original.parent.mkdir(parents=True, exist_ok=True)
            os.link(plan.root / name, original)
            if state(backup, name) != installed:
                raise ValueError("Linux backup changed while preparing the transaction")
        entries.append({"path": name, "before": snapshot_dict(installed),
                        "after": snapshot_dict(updated.snapshot if updated else None)})
    for directory, _, _ in os.walk(backup, topdown=False):
        sync_dir(Path(directory))
    data = {"version": 1, "phase": "pending", "runtime": str(plan.root),
            "entries": entries, "newDirectories": transaction_directories(plan.root, plan.changed)}
    write_transaction(work, data)
    sync_dir(work.parent)
    return data


def rollback(root, work, journal):
    # Certify the entire recovery before touching any installed file.
    backup = work / "previous"
    if not backup.is_dir() or backup.is_symlink():
        raise ValueError("Linux recovery backup is unavailable")
    restoration = []
    expected = []
    seen = set()
    for entry in journal["entries"]:
        name = entry["path"]
        parts_for(name)
        if name in seen:
            raise ValueError("Repeated Linux recovery path")
        seen.add(name)
        old, new = parse_snapshot(entry["before"]), parse_snapshot(entry["after"])
        expected.append((name, old))
        actual = state(root, name)
        if old is not None and state(backup, name) != old:
            raise ValueError(f"Linux recovery backup changed: {name}")
        if matches(actual, old):
            continue
        if not matches(actual, new):
            raise ValueError(f"Local file changed after Linux update stopped: {name}")
        restoration.append((name, old))
    for path in journal["newDirectories"]:
        path_info(root, path + "/placeholder")
        if not any(name.startswith(path + "/") for name in seen):
            raise ValueError("Invalid Linux recovery directory")
    scratch = work / "restore"
    scratch.mkdir(exist_ok=True)
    if scratch.is_symlink():
        raise ValueError("Invalid Linux recovery stage")
    for name, old in reversed(restoration):
        path, _ = path_info(root, name)
        if old is None:
            path.unlink()
        else:
            # Keep the backup link until the receipt is final so recovery can
            # itself be interrupted after a successful rename.
            temp = scratch / secrets.token_hex(16)
            os.link(backup / name, temp)
            os.replace(temp, path)
        sync_dir(path.parent)
    for relative in reversed(journal["newDirectories"]):
        directory = root / relative
        if directory.is_dir() and not directory.is_symlink() and not any(directory.iterdir()):
            directory.rmdir()
            sync_dir(directory.parent)
    for name, old in expected:
        actual = state(root, name)
        if not matches(actual, old):
            raise ValueError(f"Linux recovery did not restore {name}")
    write_transaction(work, {**journal, "phase": "rolledBack"})


def recover(root, work):
    """Run with Oculum closed. Reapplying after an interrupted recovery is safe."""
    if (root.resolve(strict=True) != root or work.resolve(strict=True) != work
            or root.is_relative_to(work) or work.is_relative_to(root)
            or root.stat().st_dev != work.stat().st_dev):
        raise ValueError("Invalid Linux recovery location")
    if os.name == "posix":
        scope = work.lstat()
        if scope.st_uid != os.getuid() or scope.st_mode & 0o077:
            raise ValueError("Linux recovery stage must be private")
    with update_lock(root):
        assert_runtime_closed(root)
        journal = read_transaction(work)
        if journal["runtime"] != str(root):
            raise ValueError("Linux recovery is for a different installation")
        if journal["phase"] == "pending":
            rollback(root, work, journal)
            return True
        return False


def apply(plan, staged, startup_check=lambda _lock: None):
    """Apply verified changed files on the same volume, restoring on a failed start."""
    if plan.no_op:
        return
    if staged is None or not staged.is_dir() or staged.is_symlink() or staged.resolve() != staged.absolute():
        raise ValueError("Linux stage unavailable")
    if staged.is_relative_to(plan.root) or plan.root.stat().st_dev != staged.stat().st_dev:
        raise ValueError("Unsafe Linux stage location")
    expected_files = set(plan.changed)
    seen = set()
    for path in staged.rglob("*"):
        name = path.relative_to(staged).as_posix()
        description = path.lstat()
        if (getattr(description, "st_file_attributes", 0) & 0x400
                or not (stat.S_ISREG(description.st_mode) or stat.S_ISDIR(description.st_mode))):
            raise ValueError(f"Invalid Linux stage entry: {name}")
        if stat.S_ISREG(description.st_mode):
            seen.add(name)
    if seen != expected_files:
        raise ValueError("Linux stage is not sparse or is incomplete")
    with update_lock(plan.root) as lock:
        assert_runtime_closed(plan.root)
        work = staged.parent
        if pending_journals(plan.root):
            raise ValueError("An unfinished Linux update must be recovered first")
        if any(state(plan.root, name) != old for name, old in plan.expected.items()):
            raise ValueError("Linux installation changed after planning")
        for name in plan.changed:
            if not matches(state(staged, name), plan.target.files[name].snapshot):
                raise ValueError(f"Linux stage changed after download: {name}")
        journal = begin_transaction(plan, work)
        try:
            for name in journal["newDirectories"]:
                parent = plan.root / name
                parent.mkdir()
                sync_dir(parent.parent)
            for name in plan.changed:
                if state(plan.root, name) != plan.expected[name]:
                    raise ValueError(f"Linux file changed before install: {name}")
                path, _ = path_info(plan.root, name)
                os.replace(staged / name, path)
                sync_dir(path.parent)
            for name in plan.removed:
                if state(plan.root, name) != plan.expected[name]:
                    raise ValueError(f"Linux file changed before removal: {name}")
                path, _ = path_info(plan.root, name)
                path.unlink()
                sync_dir(path.parent)
            if any(not matches(state(plan.root, name), member.snapshot) for name, member in plan.target.files.items()):
                raise ValueError("Installed Linux runtime does not match the target")
            startup_check(lock)
            write_transaction(work, {**journal, "phase": "committed"})
        except Exception:
            if read_transaction(work)["phase"] == "committed":
                # The rename can have succeeded before the directory fsync
                # failed. Publish a durable pending receipt before undoing it.
                write_transaction(work, journal)
            rollback(plan.root, work, journal)
            raise
