"""Mirror platform packages from successful builds to immutable GitHub Releases.

Only metadata is merged into the central download page; old releases survive.
The optional Android index reads only the signed, expected APK member of a
verified archive. The publisher never runs artifact content. Tokens stay in GH_TOKEN.
"""
import argparse
import hashlib
import base64
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
from time import sleep, time_ns
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, build_opener, urlopen
from zipfile import BadZipFile, ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

try:
    from scripts import oculum_incremental_publish, oculum_release_gate
except ModuleNotFoundError:
    import oculum_incremental_publish
    import oculum_release_gate
try:
    from scripts import oculum_android_incremental_publish, verify_android_signing
except ImportError:
    import oculum_android_incremental_publish
    import verify_android_signing

REPO = os.environ.get("GH_REPO", "Mich369/Oculum")
CHANNEL = "oculum-downloads"
PUBLIC_BRANCH = "main"
MARKER = "<!-- OCULUM_DOWNLOADS:"
WORKFLOWS = {"Build distribution"}
WORKFLOW_PATHS = {".github/workflows/build_distribution.yml"}
PUBLIC_ARTIFACTS = (
    "Oculum-macOS", "Oculum-Windows",
    "Oculum-Linux", "Oculum-Android", "Oculum-Web", "Oculum-iOS-unsigned",
    "Oculum-Windows-Folder",
)
EXTRA_PUBLIC_ARTIFACTS = ("Oculum-Android-AAB", "Oculum-UI-Catture",
                          "Oculum-Verifica-Mostri")
LEGACY_ARCHIVES = {"Oculum-Windows-Folders"}
WINDOWS_RUNTIMES = {
    "Oculum-Windows-Folder.zip": ("normal", "Oculum-Windows"),
}
# Old immutable releases can still be checked with their own Test identity.
# Neither the uploader nor the new Windows bootstrap consumes these names.
LEGACY_TEST_ARCHIVES = {"Oculum-Test-Windows.zip", "Oculum-Test-Windows-Folder.zip"}
LEGACY_TEST_MANIFEST = oculum_incremental_publish.windows_manifest_asset_name("test")
WINDOWS_MANIFEST_NAMES = {oculum_incremental_publish.windows_manifest_asset_name(edition)
                          for edition, _ in WINDOWS_RUNTIMES.values()}
MAX_INCREMENTAL_MANIFEST_BYTES = 12 * 1024 ** 2
WINDOWS_INSTALLER_ASSET = "Oculum-Aggiorna.exe"
MAX_WINDOWS_INSTALLER_BYTES = 1024 ** 2
WINDOWS_BOOTSTRAP_ASSET = "Oculum-Aggiornamento-Incrementale-Windows.zip"
WINDOWS_BOOTSTRAP_SCRIPTS = (
    "Oculum-Aggiornamento-Incrementale.ps1", "incremental_driver.ps1",
    "oculum_incremental_windows.ps1", "update.ps1",
)
ANDROID_APK_ASSET = oculum_android_incremental_publish.ANDROID_APK_ASSET
ANDROID_MANIFEST_ASSET = oculum_android_incremental_publish.ANDROID_MANIFEST_ASSET
ANDROID_INCREMENTAL_ASSETS = {ANDROID_APK_ASSET, ANDROID_MANIFEST_ASSET}
ANDROID_ARTIFACT_MEMBERS = {"Oculum-Android-release.apk", "distribution/Oculum-Android-release.apk"}


def gh(*args, **kwargs):
    return subprocess.run(["gh", *args], check=True, **kwargs)


def api(path):
    return json.loads(gh("api", f"repos/{REPO}/{path}", capture_output=True).stdout)


def release(tag):
    result = subprocess.run(
        ["gh", "api", f"repos/{REPO}/releases/tags/{tag}"], capture_output=True,
    )
    if result.returncode == 0:
        return json.loads(result.stdout)
    if b"404" in result.stderr:
        return None
    result.check_returncode()


def validate_run(run, workflow):
    if (run.get("conclusion") != "success" or run.get("status") != "completed"
            or not isinstance(run.get("head_branch"), str) or not run["head_branch"]
            or run.get("event") in {"pull_request", "pull_request_target"}
            or workflow.get("name") not in WORKFLOWS
            or workflow.get("path") not in WORKFLOW_PATHS
            or run.get("repository", {}).get("full_name") != REPO
            or run.get("head_repository", {}).get("full_name") != REPO
            or not re.fullmatch(r"[0-9a-f]{40}", run.get("head_sha", ""))):
        raise ValueError("Only successful trusted repository builds may be published")


def asset_name(artifact):
    if not re.fullmatch(r"[A-Za-z0-9_-]+", artifact.get("name", "")):
        raise ValueError("Unsafe artifact name")
    if artifact.get("expired") is not False or type(artifact.get("id")) is not int or artifact["id"] <= 0:
        raise ValueError("Missing or expired artifact")
    size = artifact.get("size_in_bytes")
    if type(size) is not int or size <= 0:
        raise ValueError("Missing artifact size")
    if size >= 2 * 1024 ** 3:
        raise ValueError("Artifact exceeds GitHub Release asset size limit")
    return artifact["name"] + ".zip"


def select_public_artifacts(artifacts):
    """Return the complete supported release set, excluding all other files."""
    selected = {}
    for artifact in artifacts:
        name = artifact.get("name")
        if name not in PUBLIC_ARTIFACTS:
            continue
        if name in selected:
            raise ValueError(f"Duplicate public artifact: {name}")
        selected[name] = artifact
    missing = [name for name in PUBLIC_ARTIFACTS if name not in selected]
    if missing:
        raise ValueError("Waiting for the complete platform set; missing: " + ", ".join(missing))
    return [selected[name] for name in PUBLIC_ARTIFACTS]


def select_release_archives(artifacts):
    """Mirror reviewed build outputs, preserving the complete platform set."""
    selected = select_public_artifacts(artifacts)
    seen = set(PUBLIC_ARTIFACTS)
    for artifact in artifacts:
        name = artifact.get("name")
        if name in PUBLIC_ARTIFACTS:
            continue
        if f"{name}.zip" in LEGACY_TEST_ARCHIVES:
            raise ValueError(f"Historical Test artifact cannot be published in a new build: {name}")
        if name not in (*EXTRA_PUBLIC_ARTIFACTS, *LEGACY_ARCHIVES) or name in seen:
            raise ValueError("Unreviewed or duplicate archive: " + str(name))
        seen.add(name)
    for name in EXTRA_PUBLIC_ARTIFACTS:
        selected.extend(artifact for artifact in artifacts if artifact.get("name") == name)
    for artifact in selected:
        asset_name(artifact)
    if len({item["id"] for item in selected}) != len(selected):
        raise ValueError("Duplicate public artifact ID")
    return selected


def archive_entry(artifact, tag):
    filename = asset_name(artifact)
    digest = artifact.get("digest") or ""
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
        raise ValueError(f"Missing or invalid artifact digest: {filename}")
    return {"name": artifact["name"], "bytes": artifact["size_in_bytes"],
            "sha256": digest,
            "url": f"https://github.com/{REPO}/releases/download/{tag}/{filename}"}


def verified_release_assets(released, tag, commit, expected):
    if (not released or released.get("tag_name") != tag or released.get("draft") is not False
            or released.get("target_commitish") != commit):
        raise ValueError("Versioned release does not match the verified build")
    verified = set()
    for asset in released.get("assets", []):
        name = asset.get("name")
        if name == LEGACY_TEST_MANIFEST and LEGACY_TEST_ARCHIVES.issubset(expected):
            continue
        if name not in expected and (name in WINDOWS_MANIFEST_NAMES or name in ANDROID_INCREMENTAL_ASSETS
                                     or name == WINDOWS_BOOTSTRAP_ASSET):
            continue  # verified separately before any incremental option is advertised
        entry = expected.get(name)
        if (entry is None or name in verified or asset.get("state") != "uploaded"
                or type(asset.get("size")) is not int
                or (asset.get("size"), asset.get("digest"), asset.get("browser_download_url"))
                != (entry["bytes"], entry["sha256"], entry["url"])):
            raise ValueError(f"Release asset does not match the verified artifact: {name}")
        verified.add(name)
    return verified


def download_verified_archive(artifact, entry, path):
    with path.open("wb") as stream:
        gh("api", f"repos/{REPO}/actions/artifacts/{artifact['id']}/zip", stdout=stream)
    with path.open("rb") as stream:
        digest = "sha256:" + hashlib.file_digest(stream, "sha256").hexdigest()
    if path.stat().st_size != entry["bytes"] or entry["sha256"] != digest:
        raise ValueError(f"Artifact integrity check failed: {path.name}")


def prepare_windows_installer(archive_path, destination, tag):
    """Read only one exact root member of the verified normal Windows artifact."""
    with ZipFile(archive_path) as archive:
        # Count Windows case aliases and alternate paths as conflicts, never as sources.
        candidates = [m for m in archive.infolist()
                      if m.filename.replace("\\", "/").rstrip("/").rsplit("/", 1)[-1].rstrip(" .").casefold()
                      == WINDOWS_INSTALLER_ASSET.casefold()]
        if len(candidates) != 1 or candidates[0].orig_filename != WINDOWS_INSTALLER_ASSET:
            raise ValueError("Expected exactly one root Oculum-Aggiorna.exe")
        member, = candidates
        if (stat.S_IFMT(member.external_attr >> 16) not in (0, stat.S_IFREG)
                or member.external_attr & 0x418 or member.flag_bits & 1  # volume, directory, reparse point, encrypted
                or member.compress_type not in (ZIP_STORED, ZIP_DEFLATED)
                or not 0 < member.compress_size <= 2 * MAX_WINDOWS_INSTALLER_BYTES
                or not 0 < member.file_size <= MAX_WINDOWS_INSTALLER_BYTES):
            raise ValueError("Windows installer must be a regular file of at most 1 MiB")
        with archive.open(member) as stream:
            raw = stream.read(member.file_size + 1)
        if len(raw) != member.file_size:
            raise ValueError("Truncated Windows installer")
    with destination.open("xb") as output:
        output.write(raw)
    return {"name": WINDOWS_INSTALLER_ASSET, "bytes": len(raw), "sha256": "sha256:" + hashlib.sha256(raw).hexdigest(),
            "url": f"https://github.com/{REPO}/releases/download/{tag}/{WINDOWS_INSTALLER_ASSET}"}


def prepare_android_incremental(archive_path, output, run):
    """Extract the single expected APK, then verify its pinned, compiled identity."""
    version = 100000 + run["run_number"]
    apk_path = output / ANDROID_APK_ASSET
    with ZipFile(archive_path) as archive:
        members = [item for item in archive.infolist() if item.orig_filename in ANDROID_ARTIFACT_MEMBERS]
        if len(members) != 1:
            raise ValueError("Official Android artifact must contain exactly one release APK")
        member, = members
        if (stat.S_IFMT(member.external_attr >> 16) not in (0, stat.S_IFREG)
                or not 0 < member.file_size < 2 ** 31):
            raise ValueError("Official Android artifact APK is not a supported regular file")
        with archive.open(member) as source, apk_path.open("xb") as destination:
            shutil.copyfileobj(source, destination, length=1024 ** 2)
    sdk = os.environ.get("ANDROID_SDK_ROOT") or os.environ.get("ANDROID_HOME")
    java = shutil.which("java")
    if not sdk or not java:
        raise ValueError("Android incremental publishing requires Android SDK build-tools and Java")
    identity = api(f"contents/android/signing-certificate.sha256?ref={run['head_sha']}")
    certificate = base64.b64decode(identity["content"]).decode("ascii").strip().lower()
    proof = verify_android_signing.verify_apk(apk_path, Path(sdk), java, certificate, version)
    if not proof["signatureVerified"] or proof["versionCode"] != version:
        raise ValueError("Signed Android APK version does not match the verified build run number")
    base_url = f"https://github.com/{REPO}/releases/download/oculum-build-{run['id']}"
    manifest = oculum_android_incremental_publish.build_android_range_manifest(
        apk_path, commit=run["head_sha"], run_id=run["id"], android_version_code=version,
        package={"url": f"{base_url}/{ANDROID_APK_ASSET}", "bytes": proof["apkBytes"],
                 "sha256": proof["apkSha256"]}, repository=REPO,
    )
    raw = oculum_android_incremental_publish.serialize_android_range_manifest(manifest)
    if not 0 < len(raw) <= MAX_INCREMENTAL_MANIFEST_BYTES:
        raise ValueError("Android range manifest exceeds the distribution limit")
    manifest_path = output / ANDROID_MANIFEST_ASSET
    manifest_path.write_bytes(raw)
    catalog = {"artifact": "Oculum-Android", "edition": "android",
               "url": f"{base_url}/{ANDROID_MANIFEST_ASSET}", "bytes": len(raw),
               "sha256": "sha256:" + hashlib.sha256(raw).hexdigest(),
               "package": {**manifest["apk"], "sha256": "sha256:" + proof["apkSha256"]}}
    return manifest, raw, catalog


def matching_android_assets(released, catalog):
    """Check existing assets without replacing any published bytes."""
    expected = {ANDROID_MANIFEST_ASSET: catalog, ANDROID_APK_ASSET: catalog["package"]}
    matched = set()
    for asset in (released or {}).get("assets", []):
        name = asset.get("name")
        if name not in expected:
            continue
        entry = expected[name]
        if (name in matched or asset.get("state") != "uploaded"
                or (asset.get("browser_download_url"), asset.get("size"), asset.get("digest"))
                != (entry["url"], entry["bytes"], entry["sha256"])):
            raise ValueError(f"Existing Android incremental asset differs: {name}")
        matched.add(name)
    return matched


def _public_incremental_asset(opener, url, size, digest, *, position=None, apk_size=None):
    """Bound anonymous installer, manifest and APK-range reads to their exact expected size."""
    headers = {"Accept-Encoding": "identity", "Cache-Control": "no-cache",
               "User-Agent": "Oculum-public-range-check"}
    if position is not None:
        end = position + size - 1
        headers["Range"] = f"bytes={position}-{end}"
    for delay in (2, 5, None):
        try:
            with opener.open(Request(url, headers=headers), timeout=60) as response:
                if response.headers.get("Content-Encoding", "identity").lower() != "identity":
                    raise ValueError("Public incremental asset uses unexpected content encoding")
                if position is None and response.status != 200:
                    raise ValueError("Public incremental asset is unavailable")
                if position is not None and (response.status != 206
                        or response.headers.get("Content-Range") != f"bytes {position}-{end}/{apk_size}"):
                    raise ValueError("Public Android APK did not return the exact partial range")
                raw = response.read(size + 1)
            if len(raw) != size or hashlib.sha256(raw).hexdigest() != digest:
                raise ValueError("Public incremental bytes differ from the verified artifact")
            return raw
        except (URLError, TimeoutError) as error:
            if delay is None or (isinstance(error, HTTPError) and error.code not in {408, 429, 500, 502, 503, 504}):
                raise RuntimeError("Anonymous incremental asset request failed") from error
            sleep(delay)


def verify_public_android_incremental(manifest, raw, catalog):
    """Verify the exact manifest and multiple signed-APK ranges anonymously."""
    opener = build_opener(oculum_incremental_publish._GithubRedirect())
    downloaded = _public_incremental_asset(
        opener, catalog["url"], catalog["bytes"], catalog["sha256"].removeprefix("sha256:"),
    )
    if downloaded != raw or json.loads(downloaded) != manifest:
        raise ValueError("Public Android range manifest does not match the verified build")
    verify_android_ranges(opener, manifest)


def verify_android_ranges(opener, manifest):
    segments = manifest["segments"]
    first_member = next((segment for segment in segments if "member" in segment), None)
    if first_member is None or len(segments) < 3 or "member" in segments[-1]:
        raise ValueError("Too few APK regions to verify published Range support")
    package = manifest["apk"]
    for segment in (segments[0], first_member, segments[-1]):
        _public_incremental_asset(opener, package["url"], segment["bytes"], segment["sha256"],
                              position=segment["offset"], apk_size=package["bytes"])


def verify_android_resume_manifest(raw, run, apk):
    """Check that a previously published manifest still describes this exact signed APK."""
    manifest = json.loads(raw)
    package = {**apk, "sha256": apk["sha256"].removeprefix("sha256:")}
    identity = {
        "schemaVersion": 1, "platform": "android", "commit": run["head_sha"], "runId": run["id"],
        "androidVersionCode": 100000 + run["run_number"],
        "packageId": oculum_android_incremental_publish.ANDROID_PACKAGE_ID, "apk": package,
    }
    if (type(manifest.get("schemaVersion")) is not int
            or manifest != {**identity, "segments": manifest.get("segments")}
            or raw != oculum_android_incremental_publish.serialize_android_range_manifest(manifest)):
        raise ValueError("Android manifest identity differs from the published build")
    segments = manifest["segments"]
    if not isinstance(segments, list) or len(segments) < 3:
        raise ValueError("Published Android manifest is missing segments")
    cursor = inline_size = 0
    fields = {"offset", "bytes", "sha256"}
    for segment in segments:
        length = segment["bytes"]
        digest = segment["sha256"]
        if (type(segment["offset"]) is not int or segment["offset"] != cursor
                or type(length) is not int or not 0 < length <= oculum_android_incremental_publish.ANDROID_SEGMENT_BYTES
                or not re.fullmatch(r"[0-9a-f]{64}", digest)):
            raise ValueError("Published Android manifest contains an invalid segment")
        if set(segment) == fields | {"member", "relativeOffset"}:
            member, relative = segment["member"], segment["relativeOffset"]
            if not isinstance(member, str) or not member or type(relative) is not int or not 0 <= relative <= cursor:
                raise ValueError("Published Android manifest contains an invalid ZIP member")
        elif set(segment) == fields | {"inline"}:
            inline = base64.b64decode(segment["inline"], validate=True)
            inline_size += len(inline)
            if (len(inline) != length or length > oculum_android_incremental_publish.ANDROID_INLINE_SEGMENT_BYTES
                    or inline_size > oculum_android_incremental_publish.ANDROID_INLINE_TOTAL_BYTES
                    or base64.b64encode(inline).decode("ascii") != segment["inline"]
                    or hashlib.sha256(inline).hexdigest() != digest):
                raise ValueError("Published Android manifest contains invalid inline bytes")
        elif set(segment) != fields:
            raise ValueError("Published Android manifest contains unexpected segment fields")
        cursor += length
    if cursor != package["bytes"] or "member" in segments[0]:
        raise ValueError("Published Android manifest does not cover the entire APK")
    return manifest


def read_verified_published_android(released, channel, run, entries, tag):
    """Reuse an indexed and promoted APK only after checking the immutable public pair."""
    if not channel:
        return None
    try:
        catalog = read_catalog(channel.get("body") or "")
        saved = catalog.get(str(run["workflow_id"])) or {}
        if (saved.get("workflow") != "Build distribution" or saved.get("commit") != run["head_sha"]
                or type(saved.get("runId")) is not int or saved["runId"] != run["id"]
                or saved.get("artifacts") != entries):
            return None
        android = [item for item in saved.get("incremental", []) if item.get("edition") == "android"]
        if len(android) != 1:
            return None
        entry, = android
        apk = entry["package"]
        prefix = f"https://github.com/{REPO}/releases/download/{tag}/"
        if (entry.get("artifact") != "Oculum-Android"
                or set(entry) != {"artifact", "edition", "url", "bytes", "sha256", "package"}
                or set(apk) != {"url", "bytes", "sha256"}):
            return None
        for item, name, limit in ((entry, ANDROID_MANIFEST_ASSET, MAX_INCREMENTAL_MANIFEST_BYTES),
                                  (apk, ANDROID_APK_ASSET, 2 ** 31 - 1)):
            if (item["url"] != prefix + name or type(item["bytes"]) is not int or not 0 < item["bytes"] <= limit
                    or not re.fullmatch(r"sha256:[0-9a-f]{64}", item["sha256"])):
                return None
        if matching_android_assets(released, entry) != ANDROID_INCREMENTAL_ASSETS:
            return None
        opener = build_opener(oculum_incremental_publish._GithubRedirect())
        raw = _public_incremental_asset(opener, entry["url"], entry["bytes"], entry["sha256"].removeprefix("sha256:"))
        manifest = verify_android_resume_manifest(raw, run, apk)
        verify_android_ranges(opener, manifest)
        return entry
    except (AttributeError, HTTPException, KeyError, OSError, RuntimeError, TypeError, ValueError):
        # Reconcile against the signed Actions source if a stored proof is incomplete or stale.
        return None


def read_incremental_release_assets(released, tag, revision, run_id, expected):
    """Bind each public index to its exact verified runtime archive and edition."""
    by_name = {asset["name"]: asset for asset in released.get("assets", [])}
    found = []
    runtimes = dict(WINDOWS_RUNTIMES)
    if LEGACY_TEST_MANIFEST in by_name:
        if not LEGACY_TEST_ARCHIVES.issubset(expected):
            raise ValueError("Historical Test manifest has no matching Test packages")
        runtimes["Oculum-Test-Windows-Folder.zip"] = ("test", "Oculum-Test-Windows")
    for archive, (edition, artifact) in runtimes.items():
        filename = oculum_incremental_publish.windows_manifest_asset_name(edition)
        asset = by_name.get(filename)
        if asset is None:
            continue
        url = f"https://github.com/{REPO}/releases/download/{tag}/{filename}"
        length, checksum = asset.get("size"), asset.get("digest")
        if (asset.get("state") != "uploaded" or asset.get("browser_download_url") != url
                or type(length) is not int or not 0 < length <= MAX_INCREMENTAL_MANIFEST_BYTES
                or not re.fullmatch(r"sha256:[0-9a-f]{64}", checksum or "")):
            raise ValueError(f"Invalid incremental asset metadata: {filename}")
        request = Request(url, headers={"User-Agent": "Oculum-public-download-check"})
        with urlopen(request, timeout=30) as response:
            raw = response.read(length + 1)
        if len(raw) != length or "sha256:" + hashlib.sha256(raw).hexdigest() != checksum:
            raise ValueError(f"Incremental manifest integrity check failed: {filename}")
        manifest = json.loads(raw)
        package = expected[archive]
        if (manifest.get("schemaVersion") != 1 or manifest.get("platform") != "windows"
                or manifest.get("edition") != edition or manifest.get("commit") != revision
                or manifest.get("runId") != int(run_id)
                or manifest.get("package") != {"url": package["url"], "bytes": package["bytes"],
                                                "sha256": package["sha256"].removeprefix("sha256:")}
                or not manifest.get("files")):
            raise ValueError(f"Incremental manifest does not match the build: {filename}")
        found.append({"artifact": artifact, "edition": edition, "url": url,
                      "bytes": length, "sha256": checksum})
    return found


def read_compiled_windows_bootstrap(revision):
    scripts = {}
    for name in WINDOWS_BOOTSTRAP_SCRIPTS:
        query = urlencode({"ref": revision})
        try:
            file = api(f"contents/assets/update/{name}?{query}")
        except subprocess.CalledProcessError as error:
            if b"404" in (error.stderr or b""):
                return {}  # a historical build can still publish complete packages
            raise
        if file.get("encoding") != "base64" or type(file.get("size")) is not int:
            raise ValueError(f"Unverified bundled updater source: {name}")
        blob = base64.b64decode(file["content"])
        if not 0 < len(blob) == file["size"] <= 128 * 1024:
            raise ValueError(f"Unexpected bundled updater source size: {name}")
        scripts[name] = blob
    return scripts


def build_windows_bootstrap_zip(path, scripts, tag):
    with ZipFile(path, "w", compression=ZIP_DEFLATED, compresslevel=9) as bundle:
        for name in WINDOWS_BOOTSTRAP_SCRIPTS:
            info = ZipInfo(name)
            info.create_system = 3  # Preserve the existing canonical Unix ZIP metadata on every host.
            bundle.writestr(info, scripts[name], compress_type=ZIP_DEFLATED, compresslevel=9)
    with path.open("rb") as stream:
        digest = "sha256:" + hashlib.file_digest(stream, "sha256").hexdigest()
    return {"name": WINDOWS_BOOTSTRAP_ASSET.removesuffix(".zip"), "bytes": path.stat().st_size,
            "sha256": digest, "url": f"https://github.com/{REPO}/releases/download/{tag}/{path.name}"}


def read_catalog(body):
    if MARKER not in body:
        if body.strip():
            raise ValueError("Existing download catalog has an unknown format")
        return {}
    raw = body.split(MARKER, 1)[1].split(" -->", 1)[0]
    result = json.loads(raw)
    if not isinstance(result, dict):
        raise ValueError("Invalid download catalog")
    return result


def parse_update_notes(text):
    """Keep the human-written summary short; never render arbitrary HTML."""
    return [re.sub(r"[<>]", "", line.strip()[2:]).strip()[:160]
            for line in text.splitlines() if line.strip().startswith("- ")][:8]


def read_update_notes(commit):
    try:
        data = api("contents/docs/ULTIMO_AGGIORNAMENTO.md?" + urlencode({"ref": commit}))
    except subprocess.CalledProcessError as error:
        if b"404" in (error.stderr or b""):
            return []  # Earlier commits predate the concise update log.
        raise
    return parse_update_notes(base64.b64decode(data["content"]).decode("utf-8"))


def checked_windows_installer(item):
    """Only pair the exact installer and normal index of this versioned release."""
    run_id = item.get("runId")
    installer = item.get("windowsInstaller")
    indices = item.get("incremental")
    if (item.get("workflow") != "Build distribution" or type(run_id) is not int or run_id < 1
            or not isinstance(installer, dict) or not isinstance(indices, list)):
        raise ValueError("Invalid Windows installer catalog")
    normal = [i for i in indices if isinstance(i, dict)
              and (i.get("artifact") == "Oculum-Windows" or i.get("edition") == "normal")]
    if (len(normal) != 1 or normal[0].get("edition") != "normal" or normal[0].get("artifact") != "Oculum-Windows"
            or installer.get("name") != WINDOWS_INSTALLER_ASSET
            or set(installer) != {"name", "url", "bytes", "sha256"}):
        raise ValueError("Windows installer requires the normal Windows index")
    prefix = f"https://github.com/{REPO}/releases/download/oculum-build-{run_id}/"
    index_name = oculum_incremental_publish.windows_manifest_asset_name("normal")
    checks = [(installer, WINDOWS_INSTALLER_ASSET, MAX_WINDOWS_INSTALLER_BYTES),
              (normal[0], index_name, MAX_INCREMENTAL_MANIFEST_BYTES)]
    for package in ("Oculum-Windows", "Oculum-Windows-Folder"):
        sources = [a for a in item["artifacts"] if a.get("name") == package]
        if len(sources) != 1:
            raise ValueError("Windows installer requires both unique normal packages")
        checks.append((sources[0], package + ".zip", 2 ** 31 - 1))
    for entry, name, limit in checks:
        if (entry.get("url") != prefix + name or type(entry.get("bytes")) is not int
                or not 0 < entry["bytes"] <= limit or not isinstance(entry.get("sha256"), str)
                or not re.fullmatch(r"sha256:[0-9a-f]{64}", entry["sha256"])):
            raise ValueError("Invalid Windows installer or index metadata")
    return installer


# Set only after verifying the artwork at this exact, public Mich369/Oculum
# commit. Do not infer it from the workflow's source, a branch or the catalog.
DOWNLOAD_BANNER_COMMIT = "cf88ee1d2203bdee6d306c414270440e7b562784"


def notes(catalog):
    """Render a mobile-friendly release. Only the publisher supplies links."""
    import unicodedata

    def size(entry):
        value = entry["bytes"]
        if type(value) is not int or not 0 < value < 2 ** 31:
            raise ValueError("Invalid download size")
        for unit, power in (("GiB", 3), ("MiB", 2), ("KiB", 1)):
            if value >= 1024 ** power:
                number = f"{value / 1024 ** power:.2f}".rstrip("0").rstrip(".")
                return number.replace(".", ",") + " " + unit
        return f"{value} B"

    def changes(item):
        # Only plain prose and simple emphasis. Do not offer external links,
        # @mentions, HTML, new headings or bidi overrides as release actions.
        for change in (item.get("changes") or [])[:8]:
            if not isinstance(change, str):
                continue
            text = change.strip()
            if not text or len(text) > 160 or any(unicodedata.category(c)[0] == "C" for c in text):
                continue
            # The updater may keep only the first 160 characters of a paragraph.
            # Finish at a sentence or word boundary without changing that payload.
            if len(text) == 160 and text[-1] not in ".!?":
                stop = max(text.rfind(mark) for mark in (". ", "! ", "? "))
                text = text[:stop + 1] if stop >= 20 else text.rsplit(" ", 1)[0].rstrip(",;:") + "…"
            text = unicodedata.normalize("NFKC", text)
            plain = re.sub(r"\*\*([^*]+)\*\*", r"\1", text)
            if (not re.fullmatch(r"""[\w .,;:!?%()/'"«»“”‘’°·+×−–—-]+""", plain)
                    or re.search(r"(?i)://|//|\w\.[a-z]{2,}\b|^(?:\d+[.)]|[+-])\s", plain)
                    or re.search(r"(?i)\b(?:GH-[0-9]+|[0-9a-f]{7,40})\b", plain)):
                continue
            yield "- " + text.replace("_", r"\_")

    if not re.fullmatch(r"[A-Za-z0-9_-][A-Za-z0-9._-]*/[A-Za-z0-9_-][A-Za-z0-9._-]*", REPO):
        raise ValueError("Invalid public repository")
    github = f"https://github.com/{REPO}"
    archives = {*PUBLIC_ARTIFACTS, *EXTRA_PUBLIC_ARTIFACTS, *LEGACY_ARCHIVES,
                *(name.removesuffix(".zip") for name in LEGACY_TEST_ARCHIVES)}
    lines = []
    if DOWNLOAD_BANNER_COMMIT:
        if REPO != "Mich369/Oculum" or not re.fullmatch(r"[a-f0-9]{40}", DOWNLOAD_BANNER_COMMIT):
            raise ValueError("Invalid public artwork revision")
        lines += ["![Oculum, gioco di ruolo da tavolo per Master e giocatori]"
                  f"(https://raw.githubusercontent.com/Mich369/Oculum/{DOWNLOAD_BANNER_COMMIT}"
                  "/docs/assets/oculum-soglia.png)", ""]
    lines += ["**Oculum** · Download gratuiti, senza account GitHub.", ""]
    for item in sorted(catalog.values(), key=lambda item: item["workflow"]):
        installer = checked_windows_installer(item) if "windowsInstaller" in item else None
        commit = item["commit"]
        run = re.fullmatch(re.escape(github) + r"/actions/runs/([1-9][0-9]*)", item["runUrl"])
        if (not run or not re.fullmatch(r"[0-9a-f]{40}", commit)
                or str(item.get("runId", run[1])) != run[1]):
            raise ValueError("Invalid build identity")
        prefix = f"{github}/releases/download/oculum-build-{run[1]}/"
        packages = {}
        for entry in item["artifacts"]:
            name = entry["name"]
            if (name not in archives or name in packages
                    or entry.get("url") != prefix + name + ".zip"):
                raise ValueError("Invalid or duplicate release download")
            packages[name] = entry

        def link(name, label):
            entry = packages.pop(name)
            return f"[{label}]({entry['url']}) · {size(entry)}"

        windows = "Oculum-Windows" in packages
        android = "Oculum-Android" in packages
        if installer:
            lines += [f"## [Installa o aggiorna su Windows]({installer['url']})", "",
                      f"`Oculum-Aggiorna.exe` · {size(installer)} · Scarica il gioco via Internet.", ""]
        elif windows:
            lines += ["## " + link("Oculum-Windows", "Scarica per Windows"), "",
                      "Pacchetto completo in ZIP con installer offline.", ""]
        if android:
            lines += ["**" + link("Oculum-Android", "Android · ZIP con APK") + "**", ""]
        if "Oculum-Web" in packages and REPO == "Mich369/Oculum":
            lines += ["**[Apri Oculum nel browser](https://mich369.github.io/Oculum/)** · Senza installazione.", ""]

        others = [("Oculum-macOS", "macOS · ZIP"), ("Oculum-Linux", "Linux · ZIP"),
                  ("Oculum-iOS-unsigned", "iOS · ZIP non firmato")]
        if any(name in packages for name, _ in others):
            lines += ["### Altri sistemi", ""]
            for name, label in others:
                if name in packages:
                    suffix = " · Richiede la firma prima dell’installazione." if name == "Oculum-iOS-unsigned" else ""
                    lines.append("- " + link(name, label) + suffix)
            lines.append("")

        if windows:
            lines += ["### Guida rapida per Windows", ""]
            if installer:
                lines += ["- **Aggiornamento** · Seleziona `oculum.exe` dell’edizione normale per riutilizzare i file identici.",
                          "- **Prima installazione** · Scegli la destinazione e premi **Verifica versione**.",
                          "", "Controlla il peso del download prima di premere **Installa Oculum**. "
                          "Serve spazio per la nuova cartella completa e la cache. La vecchia copia rimane al suo posto.", "",
                          link("Oculum-Windows", "Installer offline · ZIP completo"), ""]
            else:
                lines += ["- **Aggiornamento** · Salva la sessione e scegli **Aggiorna Oculum** nell’app.",
                          "- **Prima installazione** · Estrai tutto lo ZIP in una nuova cartella. "
                          "Apri `Oculum-Setup.exe` lasciando accanto lo ZIP incluso.", ""]
            if "Oculum-Windows-Folder" in packages:
                lines += [link("Oculum-Windows-Folder", "Cartella portatile · ZIP"), "",
                          "Estrai l’intera cartella e avvia `oculum.exe`. Tieni insieme `data`, le DLL e il gioco.", ""]
        if android:
            lines += ["### Guida rapida per Android", "", "Estrai lo ZIP e apri l’APK. Se Android rifiuta l’aggiornamento, "
                      "conserva l’app precedente finché non hai verificato il backup delle campagne.", ""]
        log = item.get("changelogPath") == "docs/REGISTRO_AGGIORNAMENTI.md"
        if log:
            lines += [f"[Come installare e aggiornare]({github}/blob/main/docs/AGGIORNARE_OCULUM.md)", ""]
        if news := list(changes(item)):
            lines += ["## Novità", "", *news, ""]
        if log:
            lines += [f"[Registro completo]({github}/blob/{commit}/docs/REGISTRO_AGGIORNAMENTI.md)", ""]

        lines += ["<details>", "<summary>Altri pacchetti e verifica della versione</summary>", ""]
        if bootstrap := item.get("windowsIncrementalBootstrap"):
            if bootstrap.get("url") != prefix + WINDOWS_BOOTSTRAP_ASSET:
                raise ValueError("Invalid Windows incremental bootstrap")
            lines += [f"- [Aggiornamento incrementale per installazioni Windows esistenti]({bootstrap['url']})"
                      f" · PowerShell · {size(bootstrap)}"]
        labels = {"Oculum-Web": "Web · Archivio per il server", "Oculum-Android-AAB": "Android · AAB per lo store",
                  "Oculum-UI-Catture": "Schermate dell’interfaccia", "Oculum-Verifica-Mostri": "Verifica dei mostri",
                  "Oculum-Test-Windows": "Archivio storico · Windows Test",
                  "Oculum-Test-Windows-Folder": "Archivio storico · Cartella Windows Test"}
        for name in sorted(packages):
            lines.append("- " + link(name, labels.get(name, name)))
        lines += ["", f"[Commit `{commit[:7]}`]({github}/commit/{commit}) · [Build verificata]({item['runUrl']})", ""]
        if log:
            lines += [f"[Versione di partenza · b917217]({github}/actions/runs/40242640717)", ""]
        if installer:
            lines += ["**SHA-256 di `Oculum-Aggiorna.exe`**", "", f"`{installer['sha256'][7:]}`", ""]
        lines += ["</details>", ""]
    # JSON escapes preserve the updater's decoded catalog while preventing
    # a changelog, run name or other value from closing or nesting the marker.
    payload = json.dumps(catalog, ensure_ascii=True, separators=(",", ":"))
    lines.append(MARKER + payload.replace("<", r"\u003c").replace(">", r"\u003e") + " -->")
    return "\n".join(lines)


def verify_anonymous_download(entry, asset_id=None):
    """Verify public redirects, size and ZIP header without sending credentials."""
    url = entry["url"]
    for delay in (2, 5, None):
        try:
            _check_public_zip(entry, url)
            return
        except (URLError, TimeoutError) as error:
            retryable = not isinstance(error, HTTPError) or error.code in {
                408, 429, 500, 502, 503, 504,
            }
            if delay is None or not retryable:
                raise RuntimeError(f"Public download failed for {entry['name']}: {error}") from error
            print(f"Retrying anonymous download check for {entry['name']}: {error}", flush=True)
            sleep(delay)
            base_url = entry["url"]
            if delay == 5 and type(asset_id) is int and asset_id > 0:
                base_url = f"https://api.github.com/repos/{REPO}/releases/assets/{asset_id}"
            url = f"{base_url}?oculum_check={time_ns()}"


def _check_public_zip(entry, url):
    headers = {"Range": "bytes=0-3", "Cache-Control": "no-cache",
               "User-Agent": "Oculum-public-download-check"}
    if url.startswith("https://api.github.com/"):
        headers.update({"Accept": "application/octet-stream", "X-GitHub-Api-Version": "2022-11-28"})
    request = Request(url, headers=headers)
    with urlopen(request, timeout=60) as response:
        if response.status not in (200, 206) or response.read(4) != b"PK\x03\x04":
            raise ValueError("Public download is unavailable or not an archive: " + entry["name"])
        valid_size = (response.headers.get("Content-Range") == f"bytes 0-3/{entry['bytes']}"
                      if response.status == 206
                      else response.headers.get("Content-Length") == str(entry["bytes"]))
        if not valid_size:
            raise ValueError("Public download size mismatch: " + entry["name"])


def can_promote_channel(catalog, run_id):
    """A slow build from another branch cannot roll the public channel back."""
    return all(int(item.get("runId", 0)) <= int(run_id) for item in catalog.values()
               if item.get("workflow") == "Build distribution")


def resolve_run_id(run_id):
    candidate = (run_id or "").strip()
    if candidate:
        if not re.fullmatch(r"[1-9][0-9]*", candidate):
            raise ValueError("Invalid run id: enter a positive number or leave blank")
        return candidate
    query = urlencode({"branch": PUBLIC_BRANCH, "status": "success", "per_page": 20})
    runs = api(f"actions/workflows/build_distribution.yml/runs?{query}").get("workflow_runs", [])
    eligible = []
    for run in runs:
        if (run.get("status") == "completed" and run.get("conclusion") == "success"
                and run.get("head_branch") == PUBLIC_BRANCH
                and run.get("event") not in {"pull_request", "pull_request_target"}
                and run.get("head_repository", {}).get("full_name") == REPO
                and type(run.get("id")) is int and run["id"] > 0):
            eligible.append(run["id"])
    if eligible:
        return str(max(eligible))
    raise ValueError("No successful trusted Build distribution available to publish")


def newer_main_candidate(run):
    # Pending and failed runs also suspend promotion. An immutable mirror of
    # a successful older run remains useful to clients recovering that version.
    query = urlencode({"branch": PUBLIC_BRANCH, "per_page": 100})
    latest = api(f"actions/workflows/{run['workflow_id']}/runs?{query}")
    return any(
        type(candidate.get("id")) is int and candidate["id"] > run["id"]
        and candidate.get("head_branch") == PUBLIC_BRANCH
        and candidate.get("event") in {"push", "workflow_dispatch"}
        and candidate.get("head_repository", {}).get("full_name") == REPO
        for candidate in latest["workflow_runs"]
    )


class _PublicationEvidence:
    """Keep only the last immutable QA archive in memory for this publication."""

    def __init__(self, github):
        self.github = github
        self._archive_url = self._archive = None

    def __getattr__(self, name):
        return getattr(self.github, name)

    def request(self, endpoint, *, raw=False, graphql=None):
        # verify_qa re-reads the live run, attempt, artifact ID, expiry and
        # digest, then hashes these bytes again. Never cache eligibility,
        # review threads, policy or metadata. A new artifact ID forces a GET.
        if raw and graphql is None and re.fullmatch(
                rf"repos/{re.escape(REPO)}/actions/artifacts/[1-9][0-9]*/zip", endpoint):
            if self._archive_url != endpoint:
                self._archive = self.github.request(endpoint, raw=True)
                self._archive_url = endpoint
            return self._archive
        return self.github.request(endpoint, raw=raw, graphql=graphql)


def require_release_gate(run, selected):
    """Recheck the same source, policy, review and sealed QA even outside Actions."""
    github = _PublicationEvidence(oculum_release_gate.GitHub(REPO))

    def verify():
        candidate, commit = oculum_release_gate.select_source(github, run["id"])
        if commit != run["head_sha"]:
            raise ValueError("Source commit changed before publication")
        oculum_release_gate.verify_publication(github, candidate, commit, selected=selected)

    def before_write(tag, previous):
        # Version tags and each upload are public immediately. Recheck all
        # evidence after lengthy transfers even if the channel never changes.
        verify()
        if tag == CHANNEL:
            # Do not overwrite another publisher's work during Android uploads
            # or range verification. Compare only the mutable catalogue state.
            latest = release(CHANNEL)
            if (newer_main_candidate(run) or (latest is None) != (previous is None) or
                    any((latest or {}).get(k) != (previous or {}).get(k) for k in ("id", "body", "updated_at"))):
                raise ValueError("Public channel or main candidate changed during publication")
        oculum_release_gate.load_release_policy(github, run["head_sha"])

    verify()
    return before_write


def publish(run_id, *, incremental_updates=False, windows_installer=False,
            android_incremental_updates=False, dry_run=False):
    if windows_installer and not incremental_updates:
        raise ValueError("--windows-installer requires --incremental-windows")
    run_id = resolve_run_id(run_id)
    run = api(f"actions/runs/{run_id}")
    workflow = api(f"actions/workflows/{run['workflow_id']}")
    validate_run(run, workflow)
    if type(run.get("id")) is not int or str(run["id"]) != run_id:
        raise ValueError("Unexpected source run ID")
    if not dry_run and run["head_branch"] != PUBLIC_BRANCH:
        raise oculum_release_gate.GateError("Publication requires a main build")
    if android_incremental_updates:
        if run["head_branch"] != PUBLIC_BRANCH or resolve_run_id(None) != run_id:
            raise ValueError("Android incremental publishing requires the latest verified main build")
        if type(run.get("run_number")) is not int or not 0 < run["run_number"] < (2 ** 31) - 100000:
            raise ValueError("Latest main build lacks a valid Android run number")
    workflow_id = run["workflow_id"]
    artifacts = []
    page = 1
    while True:
        batch = api(f"actions/runs/{run_id}/artifacts?per_page=100&page={page}")["artifacts"]
        artifacts.extend(batch)
        if len(batch) < 100:
            break
        page += 1
    if not artifacts:
        raise ValueError("Successful distribution has no downloadable artifacts")
    selected = select_release_archives(artifacts)
    tag = f"oculum-build-{run_id}"
    entries = [archive_entry(artifact, tag) for artifact in selected]
    expected = {entry["name"] + ".zip": entry for entry in entries}
    if dry_run:
        print(f"Preview only for {tag} at {run['head_sha']} (eligibility not checked): " +
              ", ".join(sorted(expected)))
        return
    before_write = require_release_gate(run, selected)

    def write_release(action, target, *arguments, previous=None):
        before_write(target, previous)
        gh("release", action, target, *arguments)

    bootstrap_scripts = read_compiled_windows_bootstrap(run["head_sha"]) if incremental_updates else {}
    existing = release(tag)
    present = set()
    existing_indices = set()
    existing_names = {asset.get("name") for asset in (existing or {}).get("assets", [])}
    if existing:
        # A previously published full mirror can be re-indexed in place. Do
        # not add, remove or replace its internal artifacts.
        existing_indices = existing_names & WINDOWS_MANIFEST_NAMES
        for artifact in artifacts:
            name = artifact.get("name")
            if name in LEGACY_ARCHIVES and name + ".zip" in existing_names:
                expected[name + ".zip"] = archive_entry(artifact, tag)
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        installer = None
        installer_path = root / WINDOWS_INSTALLER_ASSET
        windows_archive = root / "Oculum-Windows.zip"
        if windows_installer or WINDOWS_INSTALLER_ASSET in existing_names:
            # Even a resumed upload must match the gated Actions source, not a catalog claim.
            windows = next(a for a in selected if a["name"] == "Oculum-Windows")
            download_verified_archive(windows, expected[windows_archive.name], windows_archive)
            installer = prepare_windows_installer(windows_archive, installer_path, tag)
            if WINDOWS_INSTALLER_ASSET in existing_names:
                expected[WINDOWS_INSTALLER_ASSET] = installer
            if windows_archive.name in existing_names:
                windows_archive.unlink()
        if existing:
            present = verified_release_assets(existing, tag, run["head_sha"], expected)
        verified_android = None
        if android_incremental_updates and existing and present == set(expected):
            verified_android = read_verified_published_android(existing, release(CHANNEL), run, entries, tag)
        android = None
        android_archive_path = root / "Oculum-Android.zip"
        if android_incremental_updates and verified_android is None:
            android_artifact = next(artifact for artifact in selected if artifact["name"] == "Oculum-Android")
            download_verified_archive(android_artifact, expected[android_archive_path.name], android_archive_path)
            android = prepare_android_incremental(android_archive_path, root, run)
            matching_android_assets(existing, android[2])
            if android_archive_path.name in present:
                android_archive_path.unlink()
        if not existing:
            write_release("create", tag, "--repo", REPO, "--target", run["head_sha"],
               "--title", f"{run['name']} — {run['head_sha'][:7]}", "--prerelease",
               "--latest=false", "--notes", f"Verified build: {run['html_url']}")
        for artifact, entry in zip(selected, entries, strict=True):
            filename = entry["name"] + ".zip"
            incremental = WINDOWS_RUNTIMES.get(filename)
            make_index = (
                bootstrap_scripts and incremental
                and oculum_incremental_publish.windows_manifest_asset_name(incremental[0]) not in existing_indices
            )
            if filename in present and not make_index:
                continue
            path = root / filename
            if (path != android_archive_path or android is None) and (path != windows_archive or installer is None):
                download_verified_archive(artifact, entry, path)
            if filename not in present:
                write_release("upload", tag, str(path), "--repo", REPO)
            if make_index:
                edition, _ = incremental
                try:
                    manifest = oculum_incremental_publish.build_windows_range_manifest(
                        path, edition=edition, commit=run["head_sha"],
                        run_id=int(run_id), package=entry, repository=REPO,
                    )
                    oculum_incremental_publish.verify_public_archive_ranges(manifest, path)
                except (BadZipFile, URLError, TimeoutError, ValueError, RuntimeError) as error:
                    print(f"Incremental option unavailable for {edition}; full package retained: {error}")
                else:
                    manifest_path = root / oculum_incremental_publish.windows_manifest_asset_name(edition)
                    manifest_path.write_bytes(oculum_incremental_publish.serialize_windows_range_manifest(manifest))
                    write_release("upload", tag, str(manifest_path), "--repo", REPO)
            path.unlink()
        published = release(tag)
        if verified_release_assets(published, tag, run["head_sha"], expected) != set(expected):
            raise ValueError("Versioned release is missing verified assets")
        try:
            incremental_entries = read_incremental_release_assets(published, tag, run["head_sha"], run_id, expected)
        except (URLError, TimeoutError, ValueError, TypeError) as error:
            print(f"Incremental index could not be verified; complete packages retained: {error}")
            incremental_entries = []
        bootstrap = None
        normal_index = [item["edition"] for item in incremental_entries] == ["normal"]
        if bootstrap_scripts and normal_index:
            bootstrap_path = root / WINDOWS_BOOTSTRAP_ASSET
            bootstrap = build_windows_bootstrap_zip(bootstrap_path, bootstrap_scripts, tag)
            if not any(asset["name"] == WINDOWS_BOOTSTRAP_ASSET for asset in published["assets"]):
                write_release("upload", tag, str(bootstrap_path), "--repo", REPO)
                published = release(tag)
            item, = [asset for asset in published["assets"] if asset["name"] == WINDOWS_BOOTSTRAP_ASSET]
            if (item["state"], item["size"], item["digest"], item["browser_download_url"]) != (
                    "uploaded", bootstrap["bytes"], bootstrap["sha256"], bootstrap["url"]):
                raise ValueError("Existing Windows incremental updater does not match the compiled source")
            verify_anonymous_download(bootstrap, item.get("id"))
        if installer and normal_index:
            # From now on both the installer and its exact verified index are
            # mandatory, including after any subsequent Android uploads.
            index_name = oculum_incremental_publish.windows_manifest_asset_name("normal")
            expected[index_name] = incremental_entries[0]
            if verified_release_assets(published, tag, run["head_sha"], expected) != set(expected):
                raise ValueError("Versioned release lost the verified Windows index")
            if WINDOWS_INSTALLER_ASSET not in expected:
                with installer_path.open("rb") as stream:
                    digest = "sha256:" + hashlib.file_digest(stream, "sha256").hexdigest()
                if installer_path.stat().st_size != installer["bytes"] or digest != installer["sha256"]:
                    raise ValueError("Staged Windows installer changed before upload")
                write_release("upload", tag, str(installer_path), "--repo", REPO)
                expected[WINDOWS_INSTALLER_ASSET] = installer
                published = release(tag)
                if verified_release_assets(published, tag, run["head_sha"], expected) != set(expected):
                    raise ValueError("Versioned release is missing the Windows installer or index")
            _public_incremental_asset(build_opener(oculum_incremental_publish._GithubRedirect()),
                                      installer["url"], installer["bytes"], installer["sha256"][7:])
        asset_ids = {asset["name"]: asset.get("id") for asset in published["assets"]}
        for entry in entries:
            verify_anonymous_download(entry, asset_ids[entry["name"] + ".zip"])
        current = release(CHANNEL)
        catalog = read_catalog(current.get("body") or "") if current else {}
        if newer_main_candidate(run) or not can_promote_channel(catalog, run_id):
            print("Archived verified build without rolling back the public channel")
            return
        if verified_android is not None:
            if matching_android_assets(published, verified_android) != ANDROID_INCREMENTAL_ASSETS:
                raise ValueError("Previously verified Android incremental assets changed")
            incremental_entries.append(verified_android)
        elif android is not None:
            android_manifest, android_raw, android_entry = android
            already_present = matching_android_assets(published, android_entry)
            for filename in (ANDROID_APK_ASSET, ANDROID_MANIFEST_ASSET):
                if filename not in already_present:
                    write_release("upload", tag, str(root / filename), "--repo", REPO)
            published = release(tag)
            if (verified_release_assets(published, tag, run["head_sha"], expected) != set(expected)
                    or matching_android_assets(published, android_entry) != ANDROID_INCREMENTAL_ASSETS):
                raise ValueError("Versioned release is missing verified Android incremental assets")
            verify_public_android_incremental(android_manifest, android_raw, android_entry)
            incremental_entries.append(android_entry)
        elif any(item.get("runId") == run["id"] and item.get("commit") == run["head_sha"]
                 and any(entry.get("edition") == "android" for entry in item.get("incremental", []))
                 for item in catalog.values()):
            # A repeated automatic job must preserve an explicitly verified opt-in on this exact build.
            return
        # The channel points to one latest platform build. Versioned releases
        # and their historical archives remain available at their own tags.
        catalog = {str(workflow_id): {
            "workflow": workflow["name"], "runName": run["name"],
            "runId": run["id"], "commit": run["head_sha"],
            "runUrl": run["html_url"],
            "changes": read_update_notes(run["head_sha"]),
            "changelogPath": "docs/REGISTRO_AGGIORNAMENTI.md",
            "changelogBaseline": "b917217d98d16861a5bbaf1706d78825d883c970",
            "artifacts": entries,
            "incremental": incremental_entries,
        }}
        if installer and normal_index:
            catalog[str(workflow_id)]["windowsInstaller"] = installer
        if bootstrap:
            catalog[str(workflow_id)]["windowsIncrementalBootstrap"] = bootstrap
        published_notes = notes(catalog)
        if current and (current.get("body") or "").rstrip() == published_notes.rstrip():
            print(f"Public downloads already verified for run {run_id}")
            return
        note_file = root / "downloads.md"
        note_file.write_text(published_notes, encoding="utf-8")
        if current:
            write_release("edit", CHANNEL, "--repo", REPO, "--notes-file", str(note_file), previous=current)
        else:
            write_release("create", CHANNEL, "--repo", REPO, "--target", run["head_sha"],
               "--title", "Oculum — download pubblici", "--notes-file", str(note_file),
               "--latest=false")
    print(f"Published {len(entries)} verified public artifacts for run {run_id}")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("run_id", help="Build distribution run ID; pass an empty string for latest main")
    parser.add_argument("--incremental-windows", action="store_true")
    parser.add_argument("--windows-installer", action="store_true",
                        help="Require the normal Windows installer in the verified artifact (--incremental-windows)")
    parser.add_argument("--incremental-android", action="store_true")
    parser.add_argument("--dry-run", action="store_true", help="Preview artifact names only, without publishing")
    args = parser.parse_args(argv)
    publish(args.run_id, incremental_updates=args.incremental_windows, windows_installer=args.windows_installer,
            android_incremental_updates=args.incremental_android, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
