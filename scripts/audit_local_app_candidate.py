"""Read-only verification of an existing, possibly unpublished app candidate."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path, PurePosixPath
import zipfile


def digest(stream):
    value = hashlib.sha256()
    while chunk := stream.read(1024 * 1024):
        value.update(chunk)
    return value.hexdigest().upper()


def audit(root, expected_commit, *, normal_only=False):
    root = root.resolve(strict=True)
    manifest = json.loads((root / "BUILD-VERIFICATE.json").read_text("utf-8-sig"))
    if manifest["commit"] != expected_commit:
        raise ValueError("Candidate source commit does not match")
    if manifest.get("normalOnly", False) is not normal_only:
        raise ValueError("Candidate Windows editions do not match the requested audit")
    if normal_only and (root / "windows-test").exists():
        raise ValueError("Unexpected Test runtime in normal-only package")
    records = {}
    for record in manifest["files"]:
        relative = record["path"].replace("\\", "/")
        parts = PurePosixPath(relative)
        if parts.is_absolute() or ".." in parts.parts or ":" in relative:
            raise ValueError(f"Unsafe manifest path: {relative}")
        if normal_only and any(
            part.casefold() == "windows-test" or part.casefold().startswith("oculum-test")
            for part in parts.parts
        ):
            raise ValueError(f"Unexpected Test item in normal-only package: {relative}")
        if relative.casefold() in records:
            raise ValueError(f"Duplicate manifest path: {relative}")
        records[relative.casefold()] = (relative, record)

    def verify_file(item):
        relative, record = item
        target = root / relative
        if not target.resolve(strict=True).is_relative_to(root):
            raise ValueError(f"File outside candidate: {relative}")
        if target.stat().st_size != record["bytes"]:
            raise ValueError(f"Wrong size: {relative}")
        with target.open("rb") as stream:
            if digest(stream) != record["sha256"].upper():
                raise ValueError(f"SHA-256 mismatch: {relative}")

    with ThreadPoolExecutor(max_workers=4) as executor:
        list(executor.map(verify_file, records.values()))
    actual = {
        str(path.relative_to(root)).replace("\\", "/").casefold()
        for path in root.rglob("*")
        if path.is_file()
    }
    if actual != set(records) | {"build-verificate.json"}:
        raise ValueError("Manifest and actual file lists do not match")
    print(f"Verified {len(records)} file sizes and SHA-256 hashes", flush=True)

    archives = []
    editions = [("windows", "Oculum-Windows.zip", "oculum.exe")]
    if not normal_only:
        editions.append(("windows-test", "Oculum-Test-Windows.zip", "Oculum-Test.exe"))
    for folder, archive, executable in editions:
        prefix = folder + "/"
        expected = {
            key[len(prefix):]: record
            for key, (_, record) in records.items()
            if key.startswith(prefix)
        }
        required_files = [executable, "flutter_windows.dll", "data/app.so", "data/icudtl.dat"]
        if normal_only:
            required_files.extend(["WebView2Loader.dll", "vcruntime140.dll", "msvcp140.dll"])
        for required in required_files:
            if required.casefold() not in expected:
                raise ValueError(f"Missing runtime component: {folder}/{required}")
        # Earlier candidates kept these archives at the root.
        archive_paths = [
            records[key][0]
            for name in (f"pc/{archive}", archive)
            if (key := name.casefold()) in records
        ]
        if len(archive_paths) != 1:
            raise ValueError(f"Missing or ambiguous Windows archive: {archive}")
        archive = archive_paths[0]
        with zipfile.ZipFile(root / archive) as zipped:
            names = set()
            for member in zipped.infolist():
                if member.is_dir():
                    continue
                key = member.filename.replace("\\", "/").casefold()
                if key in names or key not in expected:
                    raise ValueError(f"Unexpected or duplicate archive member: {archive}/{key}")
                names.add(key)
                record = expected[key]
                if member.file_size != record["bytes"]:
                    raise ValueError(f"Archive member size mismatch: {archive}/{key}")
                with zipped.open(member) as stream:
                    if digest(stream) != record["sha256"].upper():
                        raise ValueError(f"Archive content mismatch: {archive}/{key}")
            if names != set(expected):
                raise ValueError(f"Archive does not contain the complete runtime: {archive}")
            if folder == "windows" and any("oculum-test" in key or "windows-test/" in key for key in names):
                raise ValueError("Test edition included in normal Windows archive")
        archives.append({"path": archive, "verifiedMembers": len(expected)})
        print(f"Verified {archive}: {len(expected)} members match the runtime", flush=True)

    if not normal_only:
        normal = records["windows/data/app.so"][1]["sha256"]
        test = records["windows-test/data/app.so"][1]["sha256"]
        if normal.casefold() == test.casefold():
            raise ValueError("Normal and Test editions have identical AOT save profiles")

    apks = [relative for relative, _ in records.values() if relative.lower().endswith(".apk")]
    if not apks:
        raise ValueError("Candidate contains no Android APK")
    if normal_only and (
        apks != ["telefono/Oculum-Android-release.apk"]
        or archives[0]["path"] != "pc/Oculum-Windows.zip"
    ):
        raise ValueError("Expected one normal Windows ZIP in pc/ and one release APK in telefono/")
    for apk in apks:
        with zipfile.ZipFile(root / apk) as zipped:
            if not {"AndroidManifest.xml", "classes.dex"}.issubset(zipped.namelist()):
                raise ValueError(f"Incomplete APK: {apk}")
            if zipped.testzip() is not None:
                raise ValueError(f"APK CRC failure: {apk}")
            log = "assets/flutter_assets/assets/update/oculum_cumulative_log.md"
            if zipped.read(log) != (root / "REGISTRO_AGGIORNAMENTI.md").read_bytes():
                raise ValueError("APK cumulative log differs from the packaged register")
        print(f"Verified APK integrity and bundled cumulative log: {apk}", flush=True)
    for folder, _, _ in editions:
        log = root / folder / "data/flutter_assets/assets/update/oculum_cumulative_log.md"
        if log.read_bytes() != (root / "REGISTRO_AGGIORNAMENTI.md").read_bytes():
            raise ValueError(f"Cumulative log mismatch: {folder}")
    return {
        "sourceCommit": manifest["commit"],
        "sourceDirtyAtBuild": manifest.get("sourceDirty"),
        "buildId": manifest.get("buildId"),
        "verifiedFiles": len(records),
        "archives": archives,
        "androidApks": apks,
        "androidArtifact": manifest.get("androidArtifact"),
        "normalOnly": normal_only,
        "verifiedWindowsEditions": [folder for folder, _, _ in editions],
        "windowsAndTestSeparated": None if normal_only else True,
        "pcAndPhonePackagesSeparated": all(
            item["path"].casefold().startswith("pc/") for item in archives
        ) and all(apk.casefold().startswith("telefono/") for apk in apks),
        "cumulativeLogMatchesEveryPackage": True,
        "publicDistributionComplete": False,
        "verificationScope": "Local package integrity; no native launch, signing validation or live online test",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--normal-only", action="store_true", help="Require a normal-only local build")
    args = parser.parse_args()
    result = audit(args.candidate, args.commit, normal_only=args.normal_only)
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))
