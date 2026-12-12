#!/usr/bin/env python3
"""Local Oculum Main diagnostics. Python stdlib only; no installation or telemetry.

Inventories do not certify gameplay. Only explicitly requested adapters execute
Flutter tests, local browser QA, or the read-only GitHub release gate. All output
contains metadata, never captured process output, profile data, or credentials.
"""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
from urllib.parse import urlsplit
import zlib

CANONICAL_ROOT = Path(r"C:\Oculum App\oculum")
REPOSITORY = "Mich369/Oculum"
PLUGIN_REL = Path("plugins/oculum-development-studio")
SOURCE_BASELINE = "1c7a8683"  # provenance, never treated as the current HEAD
RL = re.compile(r"oculum[\s_.-]*rl", re.IGNORECASE)
HEX_SHA = re.compile(r"[0-9a-f]{64}")
FULL_COMMIT = re.compile(r"[0-9a-f]{40}")
DOCS = (
    "AGENTS.md", "docs/rinascita/CAPITOLATO-RINASCITA.md",
    "docs/rinascita/STATO-RINASCITA.md", "docs/rinascita/STATO-RINASCITA.json",
    "docs/rinascita/CHECKLIST-CATALOGO-CONDIVISO.md", "docs/OCULUM_REGOLE_CONFERMATE.md",
    "docs/manuale-consultazione.md", "docs/DA_FARE_PATCH_E_SUCCESSIVI.md",
    "docs/VERIFICA_ARRETRATI_APP_2026-11-23.md",
    "docs/ARRETRATO_VISIVO_APP_2026-11-23.md",
    "docs/REGISTRO_AGGIORNAMENTI.md", "docs/ULTIMO_AGGIORNAMENTO.md",
)
BALANCE_TESTS = (
    "test/oculum_catalogue_balance_audit_test.dart",
    "test/oculum_monster_balance_consistency_test.dart",
    "test/oculum_monster_open_balance_test.dart",
    "test/oculum_hp_level_grade_progression_test.dart",
)
ONLINE_TESTS = (
    "test/oculum_online_fight_restart_test.dart",
    "test/oculum_online_fight_restart_pawn_test.dart",
    "test/oculum_online_stale_support_test.dart",
    "test/oculum_online_attack_delivery_test.dart",
    "test/oculum_online_permissions_threshold_test.dart",
    "test/oculum_online_damage_layers_test.dart",
    "test/oculum_realtime_delivery_test.dart",
)
ALLOWED_READ_ROOTS = ("lib", "test", "docs", "design", "assets", "supabase/migrations", str(PLUGIN_REL))
TEXT_SUFFIXES = {".dart", ".md", ".sql", ".json", ".yaml"}
MAX_TEXT_BYTES = 16 * 1024 * 1024
MAX_IMAGE_BYTES = 128 * 1024 * 1024
VIEWPORTS = {"desktop": (1440, 900), "tablet": (768, 1024), "phone": (390, 844)}


class StudioError(ValueError):
    """An unsafe or incompatible request, with a non-sensitive message."""


def require(condition, message):
    if not condition:
        raise StudioError(message)


def reject_rl(value):
    require(not RL.search(str(value)), "Oculum RL is outside this plugin's scope")


def digest_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def git_read(root, arguments):
    try:
        result = subprocess.run(["git", "-C", str(root), *arguments], capture_output=True,
                                timeout=15, check=False)
    except (OSError, subprocess.TimeoutExpired) as error:
        raise StudioError("Git identity could not be checked") from error
    require(result.returncode == 0, "Git identity could not be checked")
    return result.stdout.decode("utf-8", errors="replace").strip()


def validate_project(project, *, canonical=CANONICAL_ROOT, git=git_read):
    """The injectable arguments support isolated tests, not CLI overrides."""
    reject_rl(project)
    root = Path(project).resolve(strict=True)
    require(root == canonical.resolve(strict=True), "Only the canonical Oculum Main checkout is allowed")
    require(not Path(project).is_symlink(), "Project symlinks are not allowed")
    require(Path(git(root, ["rev-parse", "--show-toplevel"])).resolve() == root,
            "Project root is not the Git checkout root")
    remote = git(root, ["remote", "get-url", "origin"])
    allowed = {"https://github.com/Mich369/Oculum.git", "https://github.com/Mich369/Oculum",
               "git@github.com:Mich369/Oculum.git", "ssh://git@github.com/Mich369/Oculum.git"}
    require(remote in allowed, "Git origin is not the expected Oculum repository")
    pubspec = root / "pubspec.yaml"
    require(pubspec.is_file() and not pubspec.is_symlink(), "Oculum pubspec is missing or aliased")
    require(re.search(r"(?m)^name:\s*oculum\s*$", pubspec.read_text(encoding="utf-8")),
            "pubspec is not Oculum Main")
    head = git(root, ["rev-parse", "HEAD"])
    require(FULL_COMMIT.fullmatch(head), "Source HEAD is not a full Git commit")
    return root, head


def is_within(path, parent):
    return path == parent or parent in path.parents


def safe_path(root, value, *, roots=ALLOWED_READ_ROOTS, exists=True):
    reject_rl(value)
    candidate = Path(value)
    if not candidate.is_absolute():
        candidate = root / candidate
    resolved = candidate.resolve(strict=exists)
    require(is_within(resolved, root), "Input resolves outside the canonical checkout")
    allowed = [root / item for item in roots]
    require(any(is_within(resolved, item.resolve()) for item in allowed),
            "Path is outside the permitted project inputs")
    # Refuse aliases, even ones that happen to point back into the project.
    relative = candidate.absolute().relative_to(root)
    ancestor = root
    for part in relative.parts:
        ancestor /= part
        require(not ancestor.is_symlink(), "Input symlinks are not allowed")
    require(not any(part.startswith(".") for part in relative.parts), "Hidden inputs are not permitted")
    # A test named oculum_save_profile_test.dart is code, not a save profile.
    # Keep sensitive input filtering on all non-source documents and directories.
    dart_source = relative.parts[0] in ("lib", "test") and candidate.suffix == ".dart"
    parts = relative.parts[:-1] if dart_source else relative.parts
    require(not any(re.search(r"(?i)(?:^|[_.-])(secret|credential|token|keychain|profile)(?:[_.-]|$)", part)
                    for part in parts), "Credential and profile inputs are not permitted")
    return resolved


def read_text(path):
    require(path.stat().st_size <= MAX_TEXT_BYTES, "Text input exceeds the diagnostic size limit")
    return path.read_text(encoding="utf-8", errors="replace")


def metadata(root, path):
    return {"path": path.relative_to(root).as_posix(), "bytes": path.stat().st_size,
            "sha256": digest_file(path)}


def check(name, status, **fields):
    return {"check": name, "status": status, **fields}


def result_status(checks):
    if any(row["status"] == "failed" for row in checks):
        return "failed"
    if any(row["status"] == "blocked" for row in checks):
        return "blocked"
    return "completed"


def inventory(root):
    rows = []
    for relative in DOCS:
        path = root / relative
        try:
            if relative != "AGENTS.md":
                path = safe_path(root, relative, roots=("docs",))
            require(path.is_file() and not path.is_symlink(), "Document is absent or aliased")
            rows.append({**metadata(root, path), "status": "present"})
        except (StudioError, OSError):
            rows.append({"path": relative, "status": "missing"})
    return rows


def scan(root, paths, query, *, limit=300):
    require(query.strip() and len(query) <= 200, "Provide a search query of 1 to 200 characters")
    needle = query.strip().casefold()
    matches, seen, skipped, truncated = [], 0, 0, False
    for relative in paths:
        base = safe_path(root, relative)
        files = [base] if base.is_file() else sorted(base.rglob("*"))
        for path in files:
            if not path.is_file() or path.suffix not in TEXT_SUFFIXES:
                continue
            try:
                path = safe_path(root, path)
            except StudioError:
                skipped += 1
                continue
            seen += 1
            # Only line numbers leave this function: no document text or SQL data.
            lines = [number for number, line in enumerate(read_text(path).splitlines(), 1)
                     if needle in line.casefold()]
            if lines:
                matches.append({**metadata(root, path), "lines": lines[:100],
                                "lineCount": len(lines)})
            if len(matches) >= limit:
                truncated = True
                break
        if truncated:
            break
    return {"querySha256": hashlib.sha256(query.encode()).hexdigest(), "filesScanned": seen, "inputsSkipped": skipped,
            "matches": matches, "truncated": truncated,
            "interpretation": "Search evidence only; neither a reproduced bug nor a rule decision"}


def status_command(root, args):
    return {"scope": "Repository continuity and executable presence; no health or installation attestation",
            "documents": inventory(root),
            "executables": {name: "available" if shutil.which(name) else "missing"
                            for name in ("python", "git", "flutter", "dart", "node", "gh", "coderabbit")},
            "mcpHealth": "not_probed; use the live tool inventory and a scoped read-only call",
            "checks": [check("repository_identity", "passed"),
                       check("installed_UI_CI_public_downloads", "skipped", reason="Separate evidence required")]}


def memory_command(root, args):
    body = {"scope": "Repository continuity only; does not read or modify personal Codex memory",
            "documents": inventory(root), "checks": [check("repository_inventory", "passed")]}
    if args.query:
        existing = [relative for relative in DOCS if relative != "AGENTS.md" and (root / relative).is_file()]
        body["trace"] = scan(root, existing, args.query)
    return body


def child_environment():
    environment = os.environ.copy()
    # Never enumerate this mapping in output. Avoid inherited GitHub workflow writes.
    for key in ("GITHUB_OUTPUT", "GITHUB_ENV", "GITHUB_STEP_SUMMARY"):
        environment.pop(key, None)
    environment.update({"FLUTTER_SUPPRESS_ANALYTICS": "true", "DART_SUPPRESS_ANALYTICS": "true",
                        "CI": "true", "GH_NO_UPDATE_NOTIFIER": "1", "GH_PROMPT_DISABLED": "1"})
    return environment


def flutter_summary(stdout):
    """Keep local test counts separate from the process exit status."""
    outcomes = {}
    complete = False
    for line_number, line in enumerate(stdout.splitlines()):
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if not isinstance(event, dict):
            continue
        if event.get("type") in ("error", "testDone"):
            # A late asynchronous error can follow the sole successful
            # testDone. Keep failures even when subsequent events repeat it.
            key = event.get("testID")
            if not isinstance(key, int):
                key = ("anonymous", line_number)
            if outcomes.get(key) == "failed":
                continue
            if event["type"] == "error":
                outcomes[key] = "failed"
            elif event.get("skipped") is True:
                outcomes[key] = "skipped"
            elif event.get("result") != "success":
                outcomes[key] = "failed"
            elif not event.get("hidden", False):
                outcomes[key] = "passed"
        if event.get("type") == "done":
            complete = event.get("success") is True
    counts = {"passed": 0, "skipped": 0, "failed": 0}
    for outcome in outcomes.values():
        counts[outcome] += 1
    return {"complete": complete, **counts}


def run_process(root, argv, *, timeout=900, runner=subprocess.run, flutter_report=False):
    """Preserve failure and timeout; never print/store arbitrary subprocess output."""
    try:
        process = runner(argv, cwd=root, env=child_environment(), capture_output=True,
                         timeout=timeout, check=False)
    except FileNotFoundError:
        return check("process", "blocked", reason="Executable is unavailable")
    except subprocess.TimeoutExpired:
        return check("process", "blocked", reason="Diagnostic timed out; no pass inferred")
    except OSError:
        return check("process", "blocked", reason="Process could not start")
    stdout = process.stdout if isinstance(process.stdout, bytes) else str(process.stdout).encode()
    stderr = process.stderr if isinstance(process.stderr, bytes) else str(process.stderr).encode()
    payload = stdout + b"\n" + stderr
    observed = check("process", "passed" if process.returncode == 0 else "failed",
                     exitCode=process.returncode, outputBytes=len(payload),
                     outputSha256=hashlib.sha256(payload).hexdigest(),
                     outputRetained=False)
    if flutter_report:
        counts = flutter_summary(stdout)
        observed["tests"] = counts
        if counts["failed"]:
            observed["status"] = "failed"
        elif not process.returncode and (not counts["complete"] or not counts["passed"] or counts["skipped"]):
            observed.update(status="blocked", reason="No complete local execution without skipped tests")
    return observed


def flutter_tests(root, selected, execute, no_test_assets=False):
    tests = []
    for relative in selected:
        path = safe_path(root, relative, roots=("test",))
        require(path.is_file() and path.name.endswith("_test.dart"), "Only existing Dart test files may run")
        tests.append(path.relative_to(root).as_posix())
    require(tests, "At least one test must be selected")
    if not execute:
        return {"tests": tests, "checks": [check("flutter_tests", "skipped", reason="Add --execute to run local tests")]}
    flutter = shutil.which("flutter")
    if not flutter:
        return {"tests": tests, "checks": [check("flutter_tests", "blocked", reason="Flutter executable unavailable")]}
    arguments = ["--no-version-check", "--suppress-analytics", "test", "--no-pub", "--reporter", "json"]
    if no_test_assets:
        arguments.append("--no-test-assets")
    arguments.extend(tests)
    # Use the same cached Windows Flutter tools as the candidate builder. This
    # avoids batch quoting issues and never updates the SDK on this code path.
    sdk = Path(flutter).parent.parent
    dart = sdk / "bin/cache/dart-sdk/bin/dart.exe"
    snapshot = sdk / "bin/cache/flutter_tools.snapshot"
    packages = sdk / "packages/flutter_tools/.dart_tool/package_config.json"
    if os.name == "nt" and all(path.is_file() for path in (dart, snapshot, packages)):
        command = [str(dart), f"--packages={packages}", str(snapshot), *arguments]
    else:
        command = [flutter, *arguments]
    observed = run_process(root, command, flutter_report=True)
    observed["check"] = "flutter_tests"
    return {"tests": tests, "arguments": arguments, "checks": [observed]}


def rules_command(root, args):
    return {"scope": "Rule provenance trace; no gameplay rule is changed",
            "trace": scan(root, ("docs/OCULUM_REGOLE_CONFERMATE.md", "docs/manuale-consultazione.md", "lib", "test"), args.query),
            "checks": [check("rule_trace", "passed"),
                       check("contradiction_resolution", "skipped", reason="Read the located passages and latest user confirmations")]}


def bug_command(root, args):
    body = {"scope": "Static bug search plus optional selected local regression tests",
            "trace": scan(root, ("lib", "test"), args.query), "checks": []}
    if args.test:
        body.update(flutter_tests(root, args.test, args.execute, args.no_test_assets))
    else:
        body["checks"].append(check("bug_reproduction", "skipped", reason="Static search does not reproduce a bug; select --test"))
    return body


def balance_command(root, args):
    return {"scope": "Existing authored balance invariants; no new formula or live data",
            **flutter_tests(root, BALANCE_TESTS, args.execute, args.no_test_assets),
            "ruleSources": ["docs/OCULUM_REGOLE_CONFERMATE.md", "docs/manuale-consultazione.md"],
            "limitations": ["Local tests are not player playtesting or automatic balance approval"]}


def image_header(path):
    require(0 < path.stat().st_size <= MAX_IMAGE_BYTES, "Image exceeds the diagnostic size limit or is empty")
    data = path.read_bytes()
    alpha = None
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        cursor, width, height, transparency = 8, None, None, False
        saw_end = False
        while cursor + 12 <= len(data):
            size = struct.unpack_from(">I", data, cursor)[0]
            kind = data[cursor + 4:cursor + 8]
            end = cursor + 12 + size
            require(end <= len(data), "Truncated PNG chunk")
            chunk = data[cursor + 8:cursor + 8 + size]
            expected_crc = struct.unpack_from(">I", data, cursor + 8 + size)[0]
            require(zlib.crc32(kind + chunk) & 0xFFFFFFFF == expected_crc, "PNG CRC mismatch")
            if kind == b"IHDR":
                require(cursor == 8 and size == 13, "Invalid PNG header")
                width, height = struct.unpack_from(">II", chunk)
                alpha = chunk[9] in (4, 6)
            if kind == b"tRNS":
                transparency = True
            cursor = end
            if kind == b"IEND":
                saw_end = True
                break
        require(width and height and saw_end and cursor == len(data), "Incomplete PNG structure")
        kind, alpha = "png", alpha or transparency
    elif data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        require(len(data) >= 20 and struct.unpack_from("<I", data, 4)[0] + 8 == len(data), "Truncated WebP RIFF")
        cursor, width, height, alpha = 12, None, None, False
        while cursor + 8 <= len(data):
            tag = data[cursor:cursor + 4]
            size = struct.unpack_from("<I", data, cursor + 4)[0]
            chunk = data[cursor + 8:cursor + 8 + size]
            require(len(chunk) == size, "Truncated WebP chunk")
            if tag == b"VP8X":
                require(size == 10, "Invalid WebP extended header")
                alpha = bool(chunk[0] & 0x10)
                width, height = int.from_bytes(chunk[4:7], "little") + 1, int.from_bytes(chunk[7:10], "little") + 1
            elif tag == b"VP8L" and width is None:
                require(size >= 5 and chunk[0] == 0x2F, "Invalid lossless WebP header")
                packed = int.from_bytes(chunk[1:5], "little")
                width, height = (packed & 0x3FFF) + 1, ((packed >> 14) & 0x3FFF) + 1
                alpha = bool(packed & (1 << 28))
            elif tag == b"VP8 " and width is None:
                require(size >= 10 and chunk[3:6] == b"\x9d\x01\x2a", "Invalid lossy WebP header")
                width, height = struct.unpack_from("<HH", chunk, 6)
                width, height = width & 0x3FFF, height & 0x3FFF
            if tag == b"ALPH":
                alpha = True
            cursor += 8 + size + size % 2
        require(width and height and cursor == len(data), "Incomplete WebP structure")
        kind = "webp"
    elif data.startswith(b"\xff\xd8"):
        cursor, width, height = 2, None, None
        while cursor + 4 <= len(data):
            require(data[cursor] == 0xFF, "Invalid JPEG marker")
            while cursor < len(data) and data[cursor] == 0xFF:
                cursor += 1
            require(cursor < len(data), "Truncated JPEG marker")
            tag = data[cursor]
            cursor += 1
            if tag in (0xDA, 0xD9):
                break
            size = struct.unpack_from(">H", data, cursor)[0]
            require(size >= 2 and cursor + size <= len(data), "Truncated JPEG segment")
            if tag in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                require(size >= 7, "Invalid JPEG frame")
                height, width = struct.unpack_from(">HH", data, cursor + 3)
                break
            cursor += size
        require(width and height, "JPEG dimensions unavailable")
        kind, alpha = "jpeg", False
    else:
        raise StudioError("Unsupported or invalid image header")
    return {"format": kind, "width": width, "height": height,
            "alphaDeclared": alpha, "verification": "container_header_only; pixels_not_decoded"}


def approved_assets(root):
    source = safe_path(root, "lib/widgets/oculum_approved_theme_art.dart")
    text = read_text(source)
    rows = []
    for table, content in re.findall(r"const\s+(\w+)\s*=\s*<String,\s*String>\s*\{(.*?)\};", text, re.S):
        for stable_id, asset in re.findall(r"'([^']+)'\s*:\s*'([^']+)'", content):
            require(asset.startswith("assets/"), "Approved asset map contains an unexpected path")
            rows.append({"surface": table, "stableId": stable_id, "path": asset})
    require(rows, "No approved assets parsed; inspect the runtime map format")
    return rows


def compare_baseline(rows, baseline):
    require(isinstance(baseline, dict) and isinstance(baseline.get("artifacts"), list), "Invalid art baseline schema")
    def keyed(artifacts):
        result = {}
        for row in artifacts:
            require(isinstance(row, dict), "Invalid art baseline row")
            require(all(isinstance(row.get(key), str) for key in ("surface", "stableId", "path", "sha256")), "Incomplete art baseline row")
            require(HEX_SHA.fullmatch(row["sha256"]), "Invalid baseline SHA-256")
            key = row["surface"], row["stableId"]
            require(key not in result, "Duplicate surface/ID in art inventory")
            reject_rl(row["path"])
            result[key] = (row["path"], row["sha256"])
        return result
    actual, expected = keyed(rows), keyed(baseline["artifacts"])
    differences = [{"surface": key[0], "stableId": key[1], "kind": "missing" if key not in actual else "added" if key not in expected else "changed"}
                   for key in sorted(actual.keys() | expected.keys()) if actual.get(key) != expected.get(key)]
    return check("approved_asset_baseline", "failed" if differences else "passed", differences=differences,
                 limitation="A baseline detects changes; it is not user approval")


def art_command(root, args):
    artifacts, checks = [], []
    for row in approved_assets(root):
        try:
            path = safe_path(root, row["path"], roots=("assets",))
            artifacts.append({**row, **metadata(root, path), **image_header(path)})
        except (StudioError, OSError):
            checks.append(check("approved_asset", "failed", surface=row["surface"], stableId=row["stableId"], reason="Asset missing or invalid; inspect locally"))
    if args.baseline:
        raw_path = Path(args.baseline)
        if raw_path.is_absolute():
            raw_path = raw_path.relative_to(root)
        if raw_path.parts[:1] == ("build",):
            baseline_path = evidence_path(root, raw_path)
        else:
            baseline_path = safe_path(root, raw_path, roots=(str(PLUGIN_REL), "docs/theme-art"))
        require(baseline_path.is_file() and baseline_path.suffix == ".json", "Expected an art baseline JSON file")
        baseline = json.loads(read_text(baseline_path))
        checks.append(compare_baseline(artifacts, baseline))
    checks += [check("pixel_decode_and_visual_canon", "skipped", reason="Header and SHA inspection do not decode pixels or approve artwork")]
    return {"scope": "Read-only approved theme asset inventory; no generation, replacement, or customization writes",
            "artifacts": artifacts, "checks": checks}


def map_metadata(root):
    source = safe_path(root, "lib/src/main/oculum_vtt.dart")
    text = read_text(source)
    catalog = re.search(r"const oculumVttBundledMaps\s*=\s*<OculumVttBundledMap>\[(.*?)\];", text, re.S)
    require(catalog, "Bundled map declaration could not be parsed")
    ids = re.findall(r"OculumVttBundledMap\(\s*'([^']+)'", catalog[1])
    require(ids and len(ids) == len(set(ids)), "Bundled map IDs are missing or duplicated")
    factory = re.search(r"OculumVttScene createScene\(.*?\n  \}\n", text, re.S)
    require(factory, "Bundled map scene factory could not be parsed")
    grid = re.search(r"\bgridType:\s*'([^']+)'\s*(?=[,)])", factory[0])
    numeric = r":\s*([0-9]+(?:\.[0-9]+)?)\s*(?=[,)])"
    scale = re.search(r"\bdistancePerCell" + numeric, factory[0])
    size = re.search(r"\bgridSizePx" + numeric, factory[0])
    require(grid and scale and size, "Bundled grid metadata could not be parsed")
    return ids, grid[1], float(scale[1]), float(size[1]), metadata(root, source)


def map_command(root, args):
    ids, grid, scale, size, source = map_metadata(root)
    checks = [check("bundled_hex_metadata", "passed" if grid == "hex" and scale > 0 and size > 0 else "failed",
                    gridType=grid, distancePerCell=scale, gridSizePx=size)]
    artifacts = []
    for stable_id in ids:
        try:
            path = safe_path(root, f"assets/oculum/vtt_maps/{stable_id}.webp", roots=("assets/oculum/vtt_maps",))
            artifacts.append({"stableId": stable_id, **metadata(root, path), **image_header(path)})
        except (StudioError, OSError):
            checks.append(check("bundled_map_asset", "failed", stableId=stable_id, reason="Map asset missing or invalid"))
    checks.extend([check("camera_top_down_and_walkable_paths", "skipped", reason="Requires visual inspection of these exact SHA-256 images; metadata cannot prove camera angle"),
                   check("hex_snap_distance_runtime", "skipped", reason="Run test/oculum_vtt_core_test.dart and exercise the UI at each viewport")])
    return {"scope": "Bundled map metadata, image header and integrity inventory", "source": source,
            "artifacts": artifacts, "checks": checks}


def local_url(value):
    reject_rl(value)
    parsed = urlsplit(value)
    require(parsed.scheme == "http" and parsed.hostname in {"127.0.0.1", "localhost", "::1"}, "Browser QA accepts only an explicit HTTP loopback URL")
    require(not parsed.username and not parsed.password and not parsed.query and not parsed.fragment, "Browser URL must not contain credentials, query, or fragment")
    require(parsed.port is not None, "Browser QA requires an explicit local port")
    return value


def browser_command(root, args):
    url = local_url(args.url)
    require(args.isolated, "Confirm an isolated QA fixture with --isolated; never use a real profile")
    require(FULL_COMMIT.fullmatch(args.source_commit or ""), "Browser QA requires the exact full candidate SHA")
    script = root / "scripts/qa_oculum_browser.cjs"
    node = shutil.which("node")
    checks, evidence = [], None
    if not args.execute:
        checks.append(check("browser_QA", "skipped", reason="Add --execute to run the local QA adapter"))
    elif not node or not script.is_file() or script.is_symlink():
        checks.append(check("browser_QA", "blocked", reason="Node or the project browser QA script is unavailable"))
    else:
        # The project script owns its isolated browser context and viewport assertions.
        output = browser_output(root, args.output)
        observed = run_process(root, [node, str(script), "--url", url, "--output", str(output),
                                      "--source-commit", args.source_commit, "--isolated"])
        observed["check"] = "browser_QA"
        checks.append(observed)
        try:
            evidence = browser_evidence(root, output, args.source_commit)
            checks.append(check("browser_report", evidence["result"], viewports=len(evidence["viewports"])))
        except (StudioError, OSError, ValueError):
            checks.append(check("browser_report", "blocked", reason="Exact-source browser report or screenshot evidence is missing or malformed"))
    checks.append(check("installed_mobile_and_real_phone", "skipped", reason="Browser viewports do not certify an installed app or a physical phone"))
    return {"scope": "Isolated loopback browser QA adapter", "candidateSha": args.source_commit,
            "browserEvidence": evidence, "checks": checks}


def browser_evidence(root, output, source_commit):
    report_file = safe_path(root, output / "report.json", roots=("build",))
    require(report_file.stat().st_size <= 1024 * 1024, "Browser report exceeds size limit")
    report = json.loads(read_text(report_file))
    require(isinstance(report, dict) and report.get("schemaVersion") == 1, "Invalid browser report schema")
    require(report.get("sourceCommit") == source_commit, "Browser report belongs to another source commit")
    allowed = {"passed", "failed", "blocked"}
    require(isinstance(report.get("result"), str) and report["result"] in allowed
            and isinstance(report.get("viewports"), list)
            and isinstance(report.get("errors"), list) and isinstance(report.get("limitations"), list),
            "Invalid browser outcome")
    viewports, seen = [], set()
    for row in report["viewports"]:
        require(isinstance(row, dict) and isinstance(row.get("name"), str)
                and row["name"] in VIEWPORTS, "Unexpected browser viewport")
        name = row["name"]
        require(name not in seen and (row.get("width"), row.get("height")) == VIEWPORTS[name], "Browser viewport dimensions or identity differ")
        seen.add(name)
        require(row.get("screenshot") == f"browser/{name}.png", "Unexpected screenshot reference")
        # A failed assertion can precede the first capture. Only a failure
        # report may use the runner's optional diagnostic image or none.
        screenshot = safe_path(root, output / f"{name}.png", roots=("build",), exists=False)
        if report["result"] != "passed" and not screenshot.exists():
            screenshot = safe_path(root, output / f"{name}-failed.png", roots=("build",), exists=False)
        capture = None
        if screenshot.is_file():
            dimensions = image_header(screenshot)
            require((dimensions["width"], dimensions["height"]) == VIEWPORTS[name], "Screenshot dimensions differ from viewport")
            capture = metadata(root, screenshot)
        else:
            require(report["result"] != "passed", "Browser pass lacks a required screenshot")
        require(isinstance(row.get("checks"), list) and row["checks"], "Browser viewport has no checks")
        observed = []
        for item in row["checks"]:
            require(isinstance(item, dict) and isinstance(item.get("name"), str) and
                    re.fullmatch(r"[a-zA-Z0-9 _./:-]{1,80}", item["name"]) and
                    isinstance(item.get("result"), str) and item["result"] in allowed,
                    "Invalid browser assertion")
            observed.append({"name": item["name"], "result": item["result"]})
        if report["result"] == "passed":
            require(all(item["result"] == "passed" for item in observed), "Browser pass contradicts an assertion")
        viewports.append({"name": name, "width": row["width"], "height": row["height"],
                          "screenshot": capture, "checks": observed})
    if report["result"] == "passed":
        require(seen == set(VIEWPORTS), "Browser pass lacks a required viewport")
        require(report.get("errors") == [], "Browser pass contains errors")
    return {"sourceCommit": source_commit, "result": report["result"], "report": metadata(root, report_file),
            "viewports": viewports, "errorCount": len(report.get("errors", [])),
            "limitationCount": len(report.get("limitations", []))}


def browser_output(root, value):
    require(value, "Provide --output for new isolated browser evidence")
    path = evidence_path(root, value)
    require(not path.exists(), "Browser evidence output already exists; choose a fresh path")
    return path


def multiplayer_command(root, args):
    migrations = root / "supabase/migrations"
    rows = []
    if migrations.is_dir():
        for candidate in sorted(migrations.glob("*.sql")):
            path = safe_path(root, candidate, roots=("supabase/migrations",))
            text = read_text(path)
            counts = {name: len(re.findall(pattern, text, re.I)) for name, pattern in (
                ("rlsDeclarations", r"\b(?:enable|force)\s+row\s+level\s+security\b"),
                ("policyDeclarations", r"\bcreate\s+policy\b"),
                ("securityDefinerDeclarations", r"\bsecurity\s+definer\b"))}
            if any(counts.values()):
                rows.append({**metadata(root, path), **counts})
    tests = flutter_tests(root, ONLINE_TESTS, args.execute, args.no_test_assets)
    return {"scope": "Static SQL inventory and optional local online regression tests; no database connection or write",
            "migrations": rows, **tests,
            "notVerified": ["Effective production RLS", "Three independent real sessions and connections", "Real reconnect, defense helpers, EXP and Drop"]}


def release_command(root, args):
    require(FULL_COMMIT.fullmatch(args.sha or ""), "Release checks require the exact full candidate SHA")
    if args.gate_command == "publication":
        require(re.fullmatch(r"[1-9][0-9]*", args.source_run_id or ""), "Publication eligibility requires the exact source run ID")
    script = root / "scripts/oculum_release_gate.py"
    require(script.is_file() and not script.is_symlink(), "Project release gate is unavailable")
    argv = [sys.executable, str(script), args.gate_command, "--repository", REPOSITORY, "--sha", args.sha]
    if args.source_run_id:
        require(re.fullmatch(r"[1-9][0-9]*", args.source_run_id), "Invalid source run ID")
        argv += ["--source-run-id", args.source_run_id]
    if args.execute:
        observed = run_process(root, argv, timeout=300)
        observed["check"] = "project_release_gate"
    else:
        observed = check("project_release_gate", "skipped", reason="Add --execute for read-only GitHub evidence lookup")
    return {"scope": "Read-only exact-candidate gate adapter; never builds, seals evidence, pushes, or publishes",
            "candidateSha": args.sha, "sourceRunId": args.source_run_id, "gateCommand": args.gate_command,
            "gateScript": metadata(root, script), "checks": [observed],
            "limitations": ["A gate result does not create packages, certify manual QA, or verify installed devices"]}


def evidence_path(root, value):
    reject_rl(value)
    path = Path(value)
    if path.is_absolute():
        try:
            path = path.relative_to(root)
        except ValueError as error:
            raise StudioError("Evidence must remain inside this checkout") from error
    require(len(path.parts) >= 3 and path.parts[0] == "build" and
            re.fullmatch(r"development-studio-[0-9]{8}(?:-[a-z0-9-]+)?", path.parts[1]),
            "Evidence must be under a dated build/development-studio directory")
    return safe_path(root, path, roots=(str(Path(*path.parts[:2])),), exists=False)


def report_destination(root, value):
    path = evidence_path(root, value)
    require(path.suffix == ".json", "Evidence report must be JSON")
    # The browser adapter requires a fresh output directory. Validate its
    # existing ancestors without creating a nested receipt's parent yet.
    for parent in path.parents:
        if parent.exists():
            require(parent.is_dir(), "Evidence parent must be a directory")
            break
    if path.exists():
        raise FileExistsError("Evidence destination already exists")
    return path


def write_report(root, value, report):
    path = report_destination(root, value)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="\n") as handle:
        json.dump(report, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def parser():
    cli = argparse.ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(dest="command", required=True)
    for name in ("status", "memory", "rule-guardian", "bug-hunter", "playtester", "balance", "art-director", "map-validator", "multiplayer-inspector", "release-guardian"):
        sub = commands.add_parser(name)
        sub.add_argument("--project", default=str(CANONICAL_ROOT))
        sub.add_argument("--report", help="New JSON under build/development-studio-20261212")
        if name in {"memory", "rule-guardian", "bug-hunter"}:
            sub.add_argument("--query", required=name == "rule-guardian", default="fightInstanceId" if name == "bug-hunter" else None)
        if name in {"bug-hunter", "playtester", "balance", "multiplayer-inspector", "release-guardian"}:
            sub.add_argument("--execute", action="store_true", help="Actually run the documented adapter")
        if name in {"bug-hunter", "balance", "multiplayer-inspector"}:
            sub.add_argument("--no-test-assets", action="store_true", help="Only for tests that do not need the Flutter asset bundle")
        if name == "bug-hunter":
            sub.add_argument("--test", action="append", default=[])
        if name == "playtester":
            sub.add_argument("--url", required=True)
            sub.add_argument("--isolated", action="store_true")
            sub.add_argument("--output")
            sub.add_argument("--source-commit", required=True)
        if name == "art-director":
            sub.add_argument("--baseline")
        if name == "release-guardian":
            sub.add_argument("--gate-command", choices=("review", "publication"), default="publication")
            sub.add_argument("--sha", required=True)
            sub.add_argument("--source-run-id")
    return cli


COMMANDS = {"status": status_command, "memory": memory_command, "rule-guardian": rules_command,
            "bug-hunter": bug_command, "playtester": browser_command, "balance": balance_command,
            "art-director": art_command, "map-validator": map_command,
            "multiplayer-inspector": multiplayer_command, "release-guardian": release_command}


def worktree_state(root):
    # Do not expose paths or update the user's index during a diagnostic.
    try:
        changes = git_read(root, ["--no-optional-locks", "status", "--porcelain=v1", "--untracked-files=normal"])
        return "dirty" if changes else "clean"
    except StudioError:
        return "unknown"


def main(argv=None):
    args = parser().parse_args(argv)
    try:
        # Reject RL references before invoking Git, processing paths, or running adapters.
        for value in vars(args).values():
            if isinstance(value, str):
                reject_rl(value)
            elif isinstance(value, list):
                for item in value:
                    reject_rl(item)
        root, head = validate_project(args.project)
        if args.report is not None:
            report_destination(root, args.report)
        before = worktree_state(root)
        body = COMMANDS[args.command](root, args)
        try:
            head_changed = git_read(root, ["rev-parse", "HEAD"]) != head
        except StudioError:
            head_changed = None
        # A mutable checkout can change and return to a clean state during
        # execution. Only independent immutable builds can attest a commit.
        report = {"schemaVersion": 1, "plugin": "oculum-development-studio", "command": args.command,
                  "repository": REPOSITORY, "checkoutCommit": head, "sourceCommit": None,
                  "worktree": {"before": before, "after": worktree_state(root), "headChanged": head_changed},
                  "localEvidenceOnly": True, "initialBaseline": SOURCE_BASELINE,
                  "createdUtc": datetime.now(timezone.utc).isoformat(), **body}
        report["status"] = result_status(report["checks"])
        if args.report is not None:
            try:
                write_report(root, args.report, report)
            except (OSError, ValueError):
                print(json.dumps(report, ensure_ascii=False, indent=2))
                print("Evidence report could not be written. The diagnostic is on stdout.", file=sys.stderr)
                return 2
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return {"failed": 1, "blocked": 2}.get(report["status"], 0)
    except (StudioError, OSError, ValueError, struct.error) as error:
        # Never echo arbitrary JSON, credentials, subprocess stderr, or input paths.
        message = str(error) if isinstance(error, StudioError) else "Diagnostic input is unavailable or malformed"
        print(json.dumps({"schemaVersion": 1, "plugin": "oculum-development-studio", "status": "blocked", "reason": message}))
        return 2


if __name__ == "__main__":
    sys.exit(main())
