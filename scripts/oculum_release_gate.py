#!/usr/bin/env python3
"""Read-only, fail-closed release eligibility for the exact Oculum build.

No input can mark a check as passed. Evidence is obtained from GitHub Actions
jobs/artifacts and the CodeRabbit GitHub App, never from a local approval JSON.
Only ``seal-qa`` writes a manifest, after validating real QA output. The QA
workflow is the producer; successful CI is not a claim of manual visual review,
installed-device verification, or three independent online UI sessions.
"""

import argparse
import base64
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlsplit
import zipfile
import zlib


REPOSITORY = "Mich369/Oculum"
BUILD_PATH = ".github/workflows/build_distribution.yml"
QA_PATH = ".github/workflows/release_qa.yml"
QA_ARTIFACT = "Oculum-Release-QA"
RELEASE_STATE_PATH = "docs/rinascita/STATO-RINASCITA.json"
MANDATORY_ADDITIONAL_EVIDENCE = frozenset(("native-windows-normal", "android-signature"))
ONLINE = "online-three-clients"
LIVE_STEP = "Verify authenticated online transport and combat on staging"
STAGING_HOST = re.compile(r"https://[a-z0-9]{20}\.supabase\.co")
PRODUCTION = "https://jgpxdlkbuxhriltxezdc.supabase.co"
SHA = re.compile(r"[0-9a-f]{40}")
DIGEST = re.compile(r"sha256:[0-9a-f]{64}")
MAX_ARCHIVE_BYTES = 50 * 1024 * 1024
MAX_FILE_BYTES = 12 * 1024 * 1024
PIXEL_SUITE = "test/oculum_vtt_switch_contrast_test.dart"
PIXEL_TEST = "VTT token permission keeps a contrasting thumb when enabled"
FLUTTER_SUITES = {
    "functional": (
        "test/oculum_save_load_role_regression_test.dart",
        "test/oculum_combat_action_panels_test.dart",
        "test/oculum_theme_asset_packs_test.dart",
        "test/oculum_campaign_party_knowledge_persistence_test.dart",
        "test/oculum_tutorial_monster_identity_reset_test.dart",
        PIXEL_SUITE,
    ),
    "security": (
        "test/oculum_save_profile_test.dart",
        "test/oculum_realtime_patch_test.dart",
        "test/oculum_authenticated_identity_test.dart",
        "test/oculum_secure_auth_storage_test.dart",
        "test/oculum_online_fight_restart_test.dart",
        "test/oculum_online_fight_restart_pawn_test.dart",
        "test/oculum_online_stale_support_test.dart",
    ),
    "online": (
        "test/oculum_supabase_live_connection_test.dart",
        "test/oculum_cloud_live_isolation_test.dart",
        "test/oculum_realtime_live_delivery_test.dart",
        "test/oculum_combat_live_application_test.dart",
    ),
}
REQUIRED_JOBS = (
    "Analyze and test",
    *(f"Flutter full suite (shard {i})" for i in range(4)),
    "Build Windows normal", "Package Windows folders",
    "Build macOS", "Build iOS unsigned", "Build Linux", "Build Android",
    "Build Web archive",
)
PUBLIC_ARTIFACTS = (
    "Oculum-Windows", "Oculum-Windows-Folder", "Oculum-macOS", "Oculum-iOS-unsigned",
    "Oculum-Linux", "Oculum-Android", "Oculum-Android-AAB", "Oculum-Web",
    "Oculum-UI-Catture", "Oculum-Verifica-Mostri",
)
QA_JOBS = ("Functional and security QA", "Desktop tablet phone browser QA",
           "Seal release QA evidence", "Select exact candidate")
VIEWPORTS = {"desktop": (1440, 900), "tablet": (768, 1024), "phone": (390, 844)}
REQUIRED_BROWSER_CHECKS = {"role-picker", "tutorial-forward", "tutorial-back", "tutorial-exit", "runtime-clean"}
DESKTOP_CHECKS = {"market-no-funds", "fight-training", "vtt-token"}
ALL_CAPTURES = ("log", "sheet")
DESKTOP_CAPTURES = ("market", "fight", "fight-started", "vtt", "vtt-board")
# Require explicit workflow display names only. Anonymous actions and shell
# commands have runner-dependent labels. Optional scaffolding is excluded.
REQUIRED_STEPS = {
    "Analyze and test": (
        "Verify unzip before Flutter setup", "Test the Windows Flutter unzip preflight",
        "Test fail-closed release eligibility", "Test Oculum Development Studio commands",
        "Verify shared monster catalogue source paths", "Verify public downloads and isolated Windows updater",
        "Analyze Oculum", "Verify manual build and publication command",
        "Generate the reviewed monster and UI capture artifacts", "Verify diary link suggestions",
        "Verify diary typing latency regression", "Publish added monster equipment and skill verification",
        "Publish fresh desktop and phone captures"),
    "Independent release review": ("Require actual CodeRabbit review of this exact commit",),
    "Build Windows normal": (
        "Checkout repository", "Verify unzip before Flutter setup", "Setup Flutter",
        "Enable Windows desktop", "Install dependencies", "Build Windows release",
        "Package Windows release", "Compile and test offline installer",
        "Upload Windows artifact"),
    "Package Windows folders": ("Download normal Windows package",
                                "Restore unpacked Windows folders",
                                "Bootstrap normal Windows in an isolated profile",
                                "Upload unpacked normal Windows folder"),
    "Build macOS": ("Checkout repository", "Setup Flutter", "Enable macOS desktop", "Install dependencies",
                    "Build macOS release", "Package macOS release", "Upload macOS artifact"),
    "Build iOS unsigned": ("Checkout repository", "Setup Flutter", "Install dependencies",
                           "Build iOS release without codesign", "Package iOS unsigned IPA", "Upload iOS artifact"),
    "Build Linux": ("Checkout repository", "Install Linux desktop build dependencies",
                    "Setup Java for native package hooks", "Setup Flutter", "Enable Linux desktop",
                    "Install dependencies", "Analyze code", "Build Linux release", "Smoke-test Linux startup",
                    "Package Linux release", "Upload Linux artifact"),
    "Build Android": ("Checkout repository", "Setup Java", "Setup Flutter", "Install dependencies",
                      "Restore stable Android signing identity", "Configure bounded Android build resources",
                      "Build Android APK and App Bundle", "Package Android release", "Package Android App Bundle",
                      "Upload Android APK artifact", "Upload Android App Bundle artifact"),
    "Build Web archive": ("Verify browser save storage", "Build Web release", "Package Web release"),
    **{f"Flutter full suite (shard {i})": ("Verify unzip before Flutter setup", "Run full Flutter suite shard")
       for i in range(4)},
    "Select exact candidate": ("Require actual successful test and package jobs",),
    "Functional and security QA": ("Run functional regression tests", "Run security and save isolation tests"),
    "Desktop tablet phone browser QA": ("Install an isolated pinned browser toolchain",
                                       "Test browser isolation and reporting",
                                       "Build exact isolated browser candidate",
                                       "Run desktop tablet phone browser checks"),
    "Seal release QA evidence": ("Check QA evidence producer attempts", "Seal actual QA output",
                                 "Publish sealed exact-candidate evidence"),
}


class GateError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise GateError(message)


def run_id(value):
    require(re.fullmatch(r"[1-9][0-9]*", str(value)) is not None, "Invalid run ID")
    return int(value)


def sha(value):
    require(isinstance(value, str) and SHA.fullmatch(value), "Full source SHA required")
    return value


class GitHub:
    """Use gh's credential handling and redirect handling; never print tokens."""

    def __init__(self, repository):
        require(repository == REPOSITORY, "Unexpected repository; release gate is Oculum-only")
        self.repository = repository

    def request(self, endpoint, *, raw=False, graphql=None):
        command = ["gh", "api", "--hostname", "github.com", endpoint]
        if graphql is not None:
            command += ["-f", "query=" + graphql]
        result = subprocess.run(command, capture_output=True, check=False)
        require(result.returncode == 0, "GitHub evidence API unavailable: " + endpoint.split("?")[0])
        if raw:
            return result.stdout
        try:
            return json.loads(result.stdout)
        except (ValueError, UnicodeError) as error:
            raise GateError("GitHub returned invalid evidence JSON") from error

    def get(self, suffix):
        return self.request(f"repos/{self.repository}/{suffix}")

    def pages(self, suffix, key=None):
        rows = []
        for page in range(1, 21):
            separator = "&" if "?" in suffix else "?"
            result = self.get(f"{suffix}{separator}per_page=100&page={page}")
            batch = result[key] if key else result
            require(isinstance(batch, list), "Invalid GitHub evidence page")
            rows.extend(batch)
            if len(batch) < 100:
                return rows
        raise GateError("Too many evidence pages; refusing a partial verification")

    def jobs(self, identifier):
        # A selective retry can leave packages and tests on earlier attempts.
        # Keep the newest execution of each job, even when it failed or was
        # skipped. Preserve duplicates in that attempt so verify_jobs rejects them.
        identifier = run_id(identifier)
        history = self.pages(f"actions/runs/{identifier}/jobs?filter=all", "jobs")
        latest = {}
        for job in history:
            require(job.get("run_id") == identifier, "Job belongs to a different workflow run")
            attempt = run_id(job.get("run_attempt"))
            name = job["name"]
            latest[name] = max(latest.get(name, 0), attempt)
        return [job for job in history if job["run_attempt"] == latest[job["name"]]]

    def artifacts(self, identifier):
        return self.pages(f"actions/runs/{run_id(identifier)}/artifacts", "artifacts")


def verify_jobs(jobs, required):
    for name in required:
        matches = [job for job in jobs if job.get("name") == name]
        require(len(matches) == 1, f"Required job missing or ambiguous: {name}")
        job = matches[0]
        require(job.get("status") == "completed" and job.get("conclusion") == "success",
                f"Required job did not pass: {name} ({job.get('conclusion') or job.get('status')})")
        steps = job.get("steps", [])
        require(steps and all(step.get("conclusion") not in
                {"failure", "cancelled", "timed_out", "action_required"} for step in steps),
                f"Failed or missing steps in {name}")
        require(name in REQUIRED_STEPS and REQUIRED_STEPS[name], f"No mandatory steps defined for {name}")
        for expected in REQUIRED_STEPS[name]:
            matches = [step for step in steps if step.get("name") == expected]
            require(len(matches) == 1 and matches[0].get("conclusion") == "success",
                    "Required check did not actually run successfully: " + expected)


def verify_run(run, path, source_sha=None, *, completed=True):
    require(run.get("path", "").split("@")[0] == path, "Unexpected workflow origin")
    require(run.get("head_repository", {}).get("full_name") == REPOSITORY,
            "Foreign workflow repository")
    require(run.get("head_branch") == "main", "Publication requires a main build")
    require(run.get("event") in {"push", "workflow_dispatch", "workflow_run"},
            "Untrusted workflow event")
    value = sha(run.get("head_sha"))
    if source_sha is not None:
        require(value == source_sha, "Evidence belongs to another source SHA")
    if completed:
        require(run.get("status") == "completed" and run.get("conclusion") == "success",
                "Source workflow is not successfully completed")
    return value


def verify_distribution(api, identifier, *, qa_source=False):
    identifier = run_id(identifier)
    run = api.get(f"actions/runs/{identifier}")
    require(run.get("id") == identifier, "Unexpected source run ID")
    source_sha = verify_run(run, BUILD_PATH, completed=False)
    require(run.get("status") == "completed", "Build has not finished producing packages")
    require(run.get("event") in {"push", "workflow_dispatch"}, "PR builds cannot be released")
    jobs = api.jobs(identifier)
    verify_jobs(jobs, REQUIRED_JOBS)
    if qa_source:
        # QA can run when only the independent-review gate is still red. It
        # cannot convert any failed test, package, or cancelled job to success.
        review = [job for job in jobs if job.get("name") == "Independent release review"]
        require(run.get("conclusion") == "success" or (
            run.get("conclusion") == "failure" and len(review) == 1
            and review[0].get("status") == "completed" and review[0].get("conclusion") == "failure"
        ), "QA requires a successful build or an isolated review failure")
        require(all(job.get("name") == "Independent release review" or
                    job.get("conclusion") == "success" for job in jobs),
                "Build contains an unresolved failure outside the review gate")
    else:
        require(run.get("conclusion") == "success", "Source workflow is not successfully completed")
        verify_jobs(jobs, ("Independent release review",))
    return run, source_sha


def load_release_policy(api, source_sha, *, enforce_hold=True):
    """Honor both the built policy and a newer global hold; old builds cannot bypass it."""
    current_sha = sha(api.get("git/ref/heads/main")["object"]["sha"])
    obligations = set(MANDATORY_ADDITIONAL_EVIDENCE)
    for revision in dict.fromkeys((sha(source_sha), current_sha)):
        response = api.get(f"contents/{RELEASE_STATE_PATH}?ref={revision}")
        require(response.get("encoding") == "base64", "Release hold has no trusted source document")
        policy = json.loads(base64.b64decode(response.get("content", "")))
        require(policy.get("schemaVersion") == 1 and policy.get("scope") == "oculum-normal",
                "Missing or invalid Oculum release policy")
        require(not enforce_hold or policy.get("releaseHold") is False,
                "Persistent Rinascita release hold is active or unspecified")
        required = policy.get("requiredEvidence")
        require(isinstance(required, list) and all(isinstance(item, str) for item in required) and
                MANDATORY_ADDITIONAL_EVIDENCE.issubset(required),
                "Release policy cannot remove mandatory native and signature verification")
        require(set(required) <= MANDATORY_ADDITIONAL_EVIDENCE | {ONLINE}, "Unrecognized release evidence")
        obligations.update(required)
        if ONLINE not in required:
            # Only a fully enumerated diff from the last published candidate
            # can exempt a change from the live checks. No baseline => online.
            baseline = policy.get("previousPublishedRunId")
            if not baseline:
                obligations.add(ONLINE)
                continue
            identifier = run_id(baseline)
            release = api.get(f"releases/tags/oculum-build-{identifier}")
            require(release.get("draft") is False and release.get("published_at") and
                    release.get("tag_name") == f"oculum-build-{identifier}", "Missing published baseline")
            previous = verify_run(api.get(f"actions/runs/{identifier}"), BUILD_PATH)
            comparison = api.get(f"compare/{previous}...{revision}")
            files = comparison.get("files", [])
            if (comparison.get("status") != "ahead" or not 0 < len(files) < 300 or
                any(not path.startswith(("assets/", "docs/", "design/", "test/")) for item in files
                    for path in (item["filename"], item.get("previous_filename", item["filename"])))):
                obligations.add(ONLINE)
    return obligations


def staging_config(*, needs_key=True):
    url = os.environ.get("OCULUM_QA_STAGING_URL", "")
    require(STAGING_HOST.fullmatch(url) and url != PRODUCTION,
            "An explicit non-production Supabase staging URL is required")
    key = os.environ.get("OCULUM_QA_STAGING_PUBLISHABLE_KEY", "")
    if needs_key:
        require(re.fullmatch(r"sb_publishable_[a-zA-Z0-9_-]{20,}", key),
                "A staging publishable key is required; secret keys are forbidden")
    return url, key


def station_digest():
    """Pin the station selected by the GitHub QA job, even for a local publisher."""
    url, _ = staging_config(needs_key=False)
    key = os.environ.get("OCULUM_QA_VERIFY_KEY", "")
    require(key, "Missing staging verification key")
    return hashlib.sha256((url + "\n" + key).encode()).hexdigest()


def online_binding(api, run, source_sha):
    url, _ = staging_config(needs_key=False)
    artifacts = json.dumps(source_artifacts(api, run["id"]), sort_keys=True, separators=(",", ":")).encode()
    return {"schemaVersion": 1, "sourceCommit": sha(source_sha), "sourceRunId": run_id(run["id"]),
            "sourceAttempt": run_id(run["run_attempt"]), "repository": REPOSITORY,
            "artifactDigest": hashlib.sha256(artifacts).hexdigest(),
            "stagingDigest": hashlib.sha256(url.encode()).hexdigest()}


def verify_additional_evidence(api, obligations, run, source_sha, evidence_run):
    # Native bootstrap and certificate validation run on the actual source
    # artifacts in Build distribution. verify_qa pins those immutable bytes.
    verify_jobs(api.jobs(run["id"]), ("Package Windows folders", "Build Android"))
    if ONLINE not in obligations:
        return
    jobs = api.jobs(evidence_run)
    verify_jobs(jobs, ("Functional and security QA",))
    steps = next(job["steps"] for job in jobs if job["name"] == "Functional and security QA")
    require([step["conclusion"] for step in steps if step["name"] == LIVE_STEP] == ["success"],
            "Authenticated staging regression is missing, failed or skipped")
    receipt = os.environ.get("OCULUM_QA_ONLINE_RECEIPT", "")
    require(receipt and os.environ.get("OCULUM_QA_VERIFY_KEY"),
            "No signed staging receipt for three independent UI clients")
    verifier = Path(__file__).with_name("qa_oculum_online.cjs")
    result = subprocess.run(["node", str(verifier), "verify"],
                            input=json.dumps(online_binding(api, run, source_sha)).encode(),
                            capture_output=True, timeout=30, check=False)
    require(result.returncode == 0, "Invalid or stale signed staging receipt for three independent UI clients")


def collect_online(api, run, source_sha, directory):
    """Build the exact revision locally and observe a human-operated staging test."""
    project = Path(__file__).resolve().parents[1]
    url, key = staging_config()
    require(directory is not None, "Select a new private evidence directory under build/")
    output = directory.resolve()
    require(output.is_relative_to(project / "build") and not output.exists(),
            "Online test output must be new and inside build/")
    collector = Path(__file__).with_name("qa_oculum_online.cjs")
    require(shutil.which("flutter") and shutil.which("node"), "Flutter and Node are required on the QA station")
    require(subprocess.run(["node", str(collector), "preflight"], check=False).returncode == 0,
            "Staging client or signing configuration unavailable")

    def check_checkout():
        head = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=project, text=True).strip()
        dirty = subprocess.check_output(["git", "status", "--porcelain", "--untracked-files=all", "--",
                                         "lib", "web", "assets", "pubspec.yaml", "pubspec.lock",
                                         "scripts/qa_oculum_online.cjs", "scripts/oculum_release_gate.py"], cwd=project)
        require(head == source_sha and not dirty and not (project / "pubspec_overrides.yaml").exists(),
                "A clean checkout of the exact source SHA without dependency overrides is required")

    check_checkout()
    output.mkdir(parents=True)
    web = output / "web"
    # Keep the publishable key out of the CLI, logs, receipts and Git.
    with tempfile.TemporaryDirectory(prefix="oculum-staging-") as temp:
        settings = Path(temp) / "staging.json"
        settings.write_text(json.dumps({"OculumSupabaseUrl": url, "OculumSupabasePublishableKey": key,
                                        "OculumSourceCommit": source_sha, "OculumSaveProfile": "studio-staging"}))
        built = subprocess.run([shutil.which("flutter"), "--suppress-analytics", "build", "web", "--release",
                                "--no-web-resources-cdn", "--base-href", "/", "--output", str(web),
                                "--dart-define-from-file=" + str(settings)], cwd=project, check=False)
        require(built.returncode == 0 and (web / "main.dart.js").is_file(), "Cannot build the staging version")
    check_checkout()

    class LocalFiles(SimpleHTTPRequestHandler):
        def end_headers(self):
            self.send_header("Content-Security-Policy",
                             f"connect-src 'self' blob: data: {url} {url.replace('https:', 'wss:')}")
            super().end_headers()

        def log_message(self, *args):
            pass  # Keep local paths and queries out of shared output.

    with ThreadingHTTPServer(("127.0.0.1", 0), partial(LocalFiles, directory=web)) as server:
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            data = {"binding": online_binding(api, run, source_sha),
                    "origin": f"http://127.0.0.1:{server.server_port}"}
            receipt = output / "online-receipt.json"
            measured = subprocess.run(["node", str(collector), "collect", str(receipt)],
                                      input=json.dumps(data).encode(), cwd=project, check=False)
            require(measured.returncode == 0 and receipt.is_file(), "Three-session staging QA did not complete")
            print("Signed staging measurements: " + str(receipt))
        finally:
            server.shutdown()
            worker.join()


def review_signal(api, source_sha):
    checks = api.pages(f"commits/{sha(source_sha)}/check-runs?filter=latest", "check_runs")
    checks = [check for check in checks if check.get("name") == "CodeRabbit" and
              check.get("app", {}).get("slug") == "coderabbitai"]
    if checks:
        check = max(checks, key=lambda row: row.get("id", 0))
        require(check.get("head_sha") == source_sha and check.get("status") == "completed" and
                check.get("conclusion") == "success", "CodeRabbit review did not complete successfully")
        output = check.get("output") or {}
        text = " ".join(str(output.get(key) or "") for key in ("title", "summary", "text")).lower()
    else:
        # Some App installations use commit statuses instead of check runs.
        # Never trust a user-created context that merely has the right name.
        statuses = [row for row in api.pages(f"commits/{source_sha}/statuses")
                    if row.get("context") == "CodeRabbit" and
                    (row.get("creator") or {}).get("login") == "coderabbitai[bot]" and
                    row["creator"].get("type") == "Bot"]
        if not statuses:
            return None
        check = max(statuses, key=lambda row: row.get("id", 0))
        require(check.get("state") == "success", "CodeRabbit commit status did not pass")
        text = str(check.get("description") or "").lower()
    require(not re.search(r"\bskip(?:ped|ping)?\b|rate[- ]?limit|not reviewed|review (?:was )?not|review failed", text),
            "CodeRabbit did not actually complete a review")
    require(re.search(r"review completed|completed (?:the )?review|reviewed", text),
            "CodeRabbit review outcome is not recognizable; refusing to assume approval")
    return run_id(check["id"])


def verify_review(api, source_sha):
    review_id = review_signal(api, source_sha)
    pulls = api.pages(f"commits/{source_sha}/pulls")
    pulls = [pull for pull in pulls if pull.get("base", {}).get("ref") == "main" and
             pull.get("base", {}).get("repo", {}).get("full_name") == REPOSITORY and
             (pull.get("head", {}).get("sha") == source_sha or pull.get("merge_commit_sha") == source_sha)]
    require(pulls, "No matching main pull request for independent review")
    if review_id is None:
        # GitHub may create a new merge or squash SHA after CodeRabbit reviewed
        # the PR head. Accept only the exact same immutable Git tree. Never
        # substitute an earlier review when the source has a failing check.
        merged = [pull for pull in pulls if pull.get("merged_at") and pull.get("merge_commit_sha") == source_sha]
        require(len(merged) == 1, "CodeRabbit review of the source SHA is missing")
        head = sha(merged[0]["head"]["sha"])
        require(head != source_sha and sha(api.get(f"git/commits/{source_sha}")["tree"]["sha"]) ==
                sha(api.get(f"git/commits/{head}")["tree"]["sha"]),
                "The merge changed the reviewed source tree")
        review_id = review_signal(api, head)
        require(review_id is not None, "CodeRabbit review of the merged tree is missing")
    owner, repository = REPOSITORY.split("/")
    for pull in pulls:
        reviews = api.pages(f"pulls/{run_id(pull['number'])}/reviews")
        bot_reviews = [row for row in reviews if row.get("user", {}).get("login", "").lower()
                       in {"coderabbitai", "coderabbitai[bot]"} and row.get("state") != "PENDING"]
        if bot_reviews:
            # A follow-up comment cannot withdraw a request for changes.
            decisions = [row for row in bot_reviews if row.get("state") != "COMMENTED"]
            require(not decisions or max(decisions, key=lambda row: row.get("id", 0)).get("state") == "APPROVED",
                    "CodeRabbit still requests changes or its review was dismissed")
        cursor = None
        for _ in range(20):
            after = ", after: " + json.dumps(cursor) if cursor else ""
            query = ("query { repository(owner: " + json.dumps(owner) + ", name: " +
                     json.dumps(repository) + ") { pullRequest(number: " + str(run_id(pull["number"])) +
                     ") { reviewThreads(first: 100" + after + ") { pageInfo { hasNextPage endCursor } "
                     "nodes { isResolved comments(first: 100) { nodes { author { login } } "
                     "pageInfo { hasNextPage } } } } } } }")
            response = api.request("graphql", graphql=query)
            require(not response.get("errors"), "Cannot verify CodeRabbit review threads")
            threads = response["data"]["repository"]["pullRequest"]["reviewThreads"]
            for thread in threads["nodes"]:
                if thread.get("isResolved") is True:
                    continue
                comments = thread["comments"]
                # Do not silently miss a bot finding after the first page.
                require(not comments["pageInfo"]["hasNextPage"], "Unresolved review thread is too long to verify")
                require(not any((comment.get("author") or {}).get("login", "").lower()
                                in {"coderabbitai", "coderabbitai[bot]"} for comment in comments["nodes"]),
                        "Unresolved CodeRabbit finding blocks publication")
            if not threads["pageInfo"]["hasNextPage"]:
                break
            cursor = threads["pageInfo"]["endCursor"]
        else:
            raise GateError("Review thread pagination limit exceeded")
    return review_id


def source_artifacts(api, identifier):
    artifacts = api.artifacts(identifier)
    require(not any(row.get("name") in {"Oculum-Test-Windows", "Oculum-Test-Windows-Folder"}
                    for row in artifacts), "Unexpected Windows Test output in normal-only release")
    result = []
    identifiers = set()
    for name in PUBLIC_ARTIFACTS:
        matches = [row for row in artifacts if row.get("name") == name]
        require(len(matches) == 1, "Missing or ambiguous source artifact: " + name)
        row = matches[0]
        require(row.get("expired") is False, "Expired or unavailable source artifact: " + name)
        origin = row.get("workflow_run")
        require(isinstance(origin, dict) and origin.get("id") == int(identifier),
                "Source artifact belongs to another workflow run")
        artifact_id, size = row.get("id"), row.get("size_in_bytes")
        require(type(artifact_id) is int and artifact_id > 0 and artifact_id not in identifiers,
                "Invalid or duplicate source artifact ID: " + name)
        identifiers.add(artifact_id)
        require(type(size) is int and 0 < size < 2 * 1024**3,
                "Invalid GitHub Release asset size: " + name)
        require(DIGEST.fullmatch(str(row.get("digest", ""))),
                "Source artifact has no GitHub SHA-256 digest: " + name)
        result.append({"name": name, "id": artifact_id, "digest": row["digest"]})
    return result


def safe_path(value):
    require(isinstance(value, str) and value and "\\" not in value and ":" not in value and
            not value.startswith("/") and all(part not in {".", "..", ""} for part in value.split("/")),
            "Unsafe QA evidence path")
    require(str(PurePosixPath(value)) == value, "Noncanonical QA evidence path")
    return value


def validate_browser(report, files, source_sha):
    require(report.get("schemaVersion") == 1 and report.get("sourceCommit") == source_sha and
            report.get("result") == "passed" and report.get("errors") == [],
            "Browser QA is absent, failed, or belongs to another candidate")
    rows = report.get("viewports", [])
    require(len(rows) == 3 and {row.get("name") for row in rows} == set(VIEWPORTS),
            "Desktop, tablet, and phone viewport QA are all required")
    for row in rows:
        width, height = VIEWPORTS[row["name"]]
        require((row.get("width"), row.get("height")) == (width, height), "Unexpected QA viewport")
        checks = row.get("checks", [])
        required = REQUIRED_BROWSER_CHECKS | (DESKTOP_CHECKS if row["name"] == "desktop" else set())
        require(checks and all(item.get("name") and item.get("result") == "passed" for item in checks)
                and required.issubset({item["name"] for item in checks}),
                "Browser measurements did not pass")
        filename = safe_path(row.get("screenshot"))
        require(filename == "browser/" + row["name"] + ".png", "Mismatched viewport capture")
        payload = files.get(filename, b"")
        verify_png(payload, width, height)
        captures = ALL_CAPTURES + (DESKTOP_CAPTURES if row["name"] == "desktop" else ())
        for suffix in captures:
            path = f"browser/{row['name']}-{suffix}.png"
            require(path in files, f"Missing browser capture: {path}")
            verify_png(files[path], width, height)
    require(isinstance(report.get("limitations"), list) and report["limitations"],
            "Viewport QA must explicitly record its verification limits")


def verify_png(payload, width, height):
    require(len(payload) > 100 and payload[:8] == b"\x89PNG\r\n\x1a\n", "Missing real viewport PNG")
    offset, channels, compressed, ended = 8, None, bytearray(), False
    while offset < len(payload):
        require(offset + 12 <= len(payload), "Truncated QA PNG")
        length = struct.unpack(">I", payload[offset:offset + 4])[0]
        kind = payload[offset + 4:offset + 8]
        require(offset + length + 12 <= len(payload), "Truncated QA PNG chunk")
        body = payload[offset + 8:offset + 8 + length]
        crc = struct.unpack(">I", payload[offset + 8 + length:offset + 12 + length])[0]
        require(zlib.crc32(kind + body) == crc, "QA PNG integrity mismatch")
        if offset == 8:
            require(kind == b"IHDR" and length == 13, "QA PNG has no image header")
            w, h, depth, color, compression, filtering, interlace = struct.unpack(">IIBBBBB", body)
            require((w, h) == (width, height) and depth == 8 and color in {2, 6} and
                    compression == filtering == interlace == 0, "Unexpected QA PNG image format")
            channels = {2: 3, 6: 4}[color]
        if kind == b"IDAT":
            compressed.extend(body)
        if kind == b"IEND":
            require(length == 0 and offset + 12 == len(payload), "Invalid QA PNG terminator")
            ended = True
        offset += length + 12
    require(ended and channels and compressed, "QA PNG contains no complete image")
    expected = height * (width * channels + 1)
    decoder = zlib.decompressobj()
    pixels = decoder.decompress(compressed, expected + 1)
    require(decoder.eof and len(pixels) == expected and not decoder.unused_data and
            all(pixels[i] <= 4 for i in range(0, expected, width * channels + 1)), "Invalid QA PNG image data")


def validate_bundle(manifest, files, source_sha, identifier, artifacts, qa_identifier):
    require(manifest.get("schemaVersion") == 1 and manifest.get("repository") == REPOSITORY and
            manifest.get("sourceCommit") == source_sha and manifest.get("sourceRunId") == int(identifier) and
            manifest.get("qaRunId") == int(qa_identifier), "QA manifest provenance mismatch")
    require(manifest.get("sourceArtifacts") == artifacts,
            "QA evidence was not produced for these exact immutable package artifacts")
    entries = manifest.get("files", [])
    require(entries and len({row.get("path") for row in entries}) == len(entries),
            "Missing or duplicate QA evidence files")
    require({row.get("path") for row in entries} == set(files), "QA evidence inventory mismatch")
    for row in entries:
        name = safe_path(row.get("path"))
        payload = files[name]
        require(0 < len(payload) <= MAX_FILE_BYTES and row.get("bytes") == len(payload) and
                row.get("sha256") == hashlib.sha256(payload).hexdigest(), "QA evidence integrity mismatch: " + name)
    require(all(files.get(name) for name in ("functional.log", "security.log", "browser/report.json")),
            "Functional, security, and browser evidence are required")
    verify_flutter_log(files["functional.log"], "functional")
    verify_flutter_log(files["security.log"], "security")
    validate_browser(json.loads(files["browser/report.json"]), files, source_sha)


def flutter_suite_path(raw):
    """Compare runner paths by exact test/filename, independent of the checkout root."""
    require(isinstance(raw, str) and raw, "Missing Flutter suite path")
    if raw.startswith("file:"):
        uri = urlsplit(raw)
        require(not uri.query and not uri.fragment and not uri.netloc, "Unexpected Flutter suite URI")
        raw = unquote(uri.path)
    path = PurePosixPath(raw.replace("\\", "/"))
    require(".." not in path.parts and len(path.parts) >= 2 and path.parts[-2] == "test",
            "Unexpected Flutter suite path")
    return "/".join(path.parts[-2:])


def verify_flutter_log(payload, group):
    """Count only successful, visible tests linked to the required suite IDs."""
    require(group in FLUTTER_SUITES, "A known Flutter QA group is required")
    suites, starts, finishes, completed = {}, {}, set(), False
    executed = set()
    visible = 0
    for line in payload.decode("utf-8").splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue  # Flutter can emit compilation progress before JSON events.
        require(isinstance(event, dict), "Invalid Flutter test event")
        if event.get("type") == "suite":
            suite = event.get("suite")
            require(isinstance(suite, dict) and type(suite.get("id")) is int and
                    suite["id"] not in suites and not completed, "Missing or duplicate Flutter suite")
            suites[suite["id"]] = suite.get("path")
        elif event.get("type") == "testStart":
            test = event.get("test")
            require(isinstance(test, dict) and type(test.get("id")) is int and
                    type(test.get("suiteID")) is int and test["suiteID"] in suites and
                    test["id"] not in starts and not completed, "Invalid or unbound Flutter test")
            starts[test["id"]] = (suites[test["suiteID"]], test.get("name"))
        elif event.get("type") == "testDone":
            require(event.get("result") == "success" and event.get("skipped") is False,
                    "Failed or skipped tests cannot certify release QA")
            require(not completed and type(event.get("testID")) is int and
                    event["testID"] in starts and event["testID"] not in finishes,
                    "Flutter test result has no unique executed test")
            finishes.add(event["testID"])
            # Loading a file and hidden setup/teardown events are not assertions.
            if event.get("hidden") is False:
                raw, name = starts[event["testID"]]
                path = flutter_suite_path(raw)
                require(path in FLUTTER_SUITES[group] and isinstance(name, str) and name.strip(),
                        "Unexpected Flutter test for QA group " + group)
                executed.add((path, name))
                visible += 1
        elif event.get("type") == "error":
            raise GateError("Flutter test error in release QA")
        elif event.get("type") == "done":
            require(not completed and event.get("success") is True and starts.keys() == finishes,
                    "Flutter QA suite did not pass or completed before all tests")
            completed = True
    require(completed and visible > 0 and starts.keys() == finishes,
            "Incomplete or empty Flutter QA execution log")
    missing = set(FLUTTER_SUITES[group]) - {path for path, _ in executed}
    require(not missing, "Missing executed Flutter suites: " + ", ".join(sorted(missing)))
    if group == "functional":
        require((PIXEL_SUITE, PIXEL_TEST) in executed, "Missing VTT permission contrast pixel test")
    return visible


def read_bundle(payload):
    require(len(payload) <= MAX_ARCHIVE_BYTES, "QA evidence archive is too large")
    files = {}
    with zipfile.ZipFile(io.BytesIO(payload)) as archive:
        infos = archive.infolist()
        require(len(infos) <= 100 and sum(info.file_size for info in infos) <= MAX_ARCHIVE_BYTES,
                "QA archive exceeds safe evidence limits")
        for info in infos:
            require(info.file_size <= MAX_FILE_BYTES and
                    (info.external_attr >> 16) & 0o170000 != 0o120000, "Unsupported QA archive entry")
            if info.is_dir():
                safe_path(info.filename[:-1])
                require(info.file_size == 0, "Invalid QA directory entry")
                continue
            name = safe_path(info.filename)
            require(name not in files, "Duplicate QA archive entry")
            files[name] = archive.read(info)
    require("manifest.json" in files, "QA artifact has no manifest")
    manifest = json.loads(files.pop("manifest.json"))
    return manifest, files


def verify_qa(api, source_sha, identifier, *, station=None, selected=None):
    artifacts = source_artifacts(api, identifier)
    if selected is not None:
        expected = {item["name"]: (item["id"], item["digest"]) for item in artifacts}
        require(len(selected) == len(expected) and
                {row["name"]: (row["id"], row["digest"]) for row in selected} == expected,
                "Publication artifacts differ from the verified release set")
    runs = api.pages("actions/workflows/release_qa.yml/runs?head_sha=" + sha(source_sha), "workflow_runs")
    # Distinct builds of the same revision have independent QA histories.
    # Scope the search before choosing the newest run, without filtering out
    # failures. The title is only a lookup key; verify the sealed manifest too.
    title = f"Release QA {source_sha} build {run_id(identifier)}"
    runs = [row for row in runs if row.get("display_title") == title]
    require(runs, "No automatic release QA workflow exists for this exact source SHA and build")
    run = max(runs, key=lambda row: run_id(row.get("id")))
    verify_run(run, QA_PATH, source_sha)
    verify_jobs(api.jobs(run["id"]), QA_JOBS)
    expected_artifact = QA_ARTIFACT + "-" + str(run_id(run.get("run_attempt")))
    matches = [row for row in api.artifacts(run["id"]) if row.get("name") == expected_artifact and not row.get("expired")]
    require(len(matches) == 1, "Successful QA has no unique sealed evidence artifact")
    artifact = matches[0]
    require(artifact.get("workflow_run", {}).get("id") == run["id"],
            "QA artifact belongs to another workflow run")
    require(0 < artifact.get("size_in_bytes", 0) <= MAX_ARCHIVE_BYTES and
            DIGEST.fullmatch(str(artifact.get("digest", ""))), "QA artifact lacks a trusted GitHub digest")
    payload = api.request(f"repos/{REPOSITORY}/actions/artifacts/{run_id(artifact['id'])}/zip", raw=True)
    require("sha256:" + hashlib.sha256(payload).hexdigest() == artifact["digest"], "QA artifact digest mismatch")
    manifest, files = read_bundle(payload)
    require(manifest.get("qaRunAttempt") == run.get("run_attempt"), "Stale QA run attempt")
    if station is not None:
        require(manifest.get("stationDigest") == station,
                "Staging verification key or project differs from the trusted QA run")
    validate_bundle(manifest, files, source_sha, identifier, artifacts, run["id"])
    return run["id"]


def select_source(api, requested=None, *, qa_source=False):
    event_path = os.environ.get("GITHUB_EVENT_PATH")
    event = json.loads(Path(event_path).read_text(encoding="utf-8")) if event_path else {}
    trigger = event.get("workflow_run")
    if trigger and trigger.get("path", "").split("@")[0] == BUILD_PATH:
        require(not requested or int(requested) == trigger["id"], "Cannot override the triggering source run")
        requested = trigger["id"]
    elif trigger:
        verify_run(trigger, QA_PATH)
        prefix = f"Release QA {trigger['head_sha']} build "
        title = trigger.get("display_title", "")
        require(title.startswith(prefix), "Missing QA source build ID")
        identifier = run_id(title[len(prefix):])
        require(not requested or run_id(requested) == identifier, "Cannot override the QA source build")
        requested = identifier
    if not requested:
        suffix = "actions/workflows/build_distribution.yml/runs?branch=main"
        runs = api.pages(suffix, "workflow_runs")
        # A blank archive request targets the latest successful distribution.
        # Pages still compares this selection to every candidate in --require-latest.
        runs = [row for row in runs if row.get("event") in {"push", "workflow_dispatch"}
                and row.get("status") == "completed" and row.get("conclusion") == "success"]
        require(runs, "No successful main distribution candidate")
        requested = max(run_id(row.get("id")) for row in runs)
    run, source_sha = verify_distribution(api, requested, qa_source=qa_source)
    if trigger:
        require(source_sha == trigger.get("head_sha"), "Workflow trigger/source SHA mismatch")
    return run, source_sha


def verify_publication(api, run, source_sha, *, selected=None):
    obligations = load_release_policy(api, source_sha)
    verify_review(api, source_sha)
    evidence_run = verify_qa(api, source_sha, run["id"], selected=selected,
                             station=station_digest() if ONLINE in obligations else None)
    verify_additional_evidence(api, obligations, run, source_sha, evidence_run)
    return evidence_run


def outputs(**values):
    filename = os.environ.get("GITHUB_OUTPUT")
    if filename:
        with open(filename, "a", encoding="utf-8") as handle:
            for key, value in values.items():
                handle.write(f"{key}={value}\n")
    print("Release gate verified: " + ", ".join(f"{key}={value}" for key, value in values.items()))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("review", "publication", "qa-source", "seal-qa", "test-log",
                                            "staging-config", "record-online"))
    parser.add_argument("--repository", default=os.environ.get("GITHUB_REPOSITORY", REPOSITORY))
    parser.add_argument("--source-run-id")
    parser.add_argument("--sha")
    parser.add_argument("--evidence-dir", type=Path)
    parser.add_argument("--log", type=Path)
    parser.add_argument("--group", choices=tuple(FLUTTER_SUITES))
    parser.add_argument("--require-latest", action="store_true", help="Prevent Pages/latest-channel rollback")
    args = parser.parse_args(argv)
    if args.command == "staging-config":
        staging_config()
        print("Isolated staging configuration accepted")
        return
    if args.command == "test-log":
        require(args.log and args.log.is_file(), "Missing actual machine test log")
        print("Executed QA tests: " + str(verify_flutter_log(args.log.read_bytes(), args.group)))
        return
    api = GitHub(args.repository)
    if args.command == "review":
        outputs(review_check_id=verify_review(api, sha(args.sha)))
        return
    run, source_sha = select_source(api, args.source_run_id, qa_source=args.command in {"qa-source", "seal-qa"})
    if args.sha:
        require(source_sha == sha(args.sha), "Requested/source SHA mismatch")
    if args.require_latest:
        runs = api.pages("actions/workflows/build_distribution.yml/runs?branch=main", "workflow_runs")
        runs = [row for row in runs if row.get("event") in {"push", "workflow_dispatch"}]
        require(runs and max(runs, key=lambda row: row.get("id", 0))["id"] == run["id"],
                "A newer main candidate exists; publication of the latest channel is suspended")
    if args.command == "publication":
        evidence_run = verify_publication(api, run, source_sha)
        outputs(sha=source_sha, run_id=run["id"], qa_run_id=evidence_run)
    elif args.command == "record-online":
        require(args.sha and args.source_run_id, "Staging collection requires an explicit candidate and SHA")
        collect_online(api, run, source_sha, args.evidence_dir)
    elif args.command == "qa-source":
        # workflow_run uses the default branch revision. A newer push must
        # not allow a report from that revision to attest an older candidate.
        require(os.environ.get("GITHUB_SHA") == source_sha, "QA workflow revision is not the candidate SHA")
        policy = load_release_policy(api, source_sha, enforce_hold=False)
        outputs(sha=source_sha, run_id=run["id"], online=str(ONLINE in policy).lower())
    else:
        require(os.environ.get("GITHUB_SHA") == source_sha, "QA sealing revision mismatch")
        root = args.evidence_dir
        require(root and root.is_dir(), "Missing actual QA evidence directory")
        files = {}
        for path in root.rglob("*"):
            require(not path.is_symlink(), "Symlink in QA evidence")
            if path.is_file() and path.name != "manifest.json":
                require(path.stat().st_size <= MAX_FILE_BYTES, "QA evidence file is too large")
                files[path.relative_to(root).as_posix()] = path.read_bytes()
        manifest = {"schemaVersion": 1, "repository": REPOSITORY, "sourceCommit": source_sha,
                    "sourceRunId": run["id"], "qaRunId": run_id(os.environ.get("GITHUB_RUN_ID")),
                    "qaRunAttempt": run_id(os.environ.get("GITHUB_RUN_ATTEMPT")),
                    "sourceArtifacts": source_artifacts(api, run["id"]),
                    "files": [{"path": name, "bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest()}
                              for name, payload in sorted(files.items())]}
        if ONLINE in load_release_policy(api, source_sha, enforce_hold=False):
            manifest["stationDigest"] = station_digest()
        validate_bundle(manifest, files, source_sha, run["id"], manifest["sourceArtifacts"], manifest["qaRunId"])
        (root / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        outputs(sha=source_sha, run_id=run["id"])


if __name__ == "__main__":
    try:
        main()
    except (GateError, KeyError, TypeError, ValueError, OSError, subprocess.SubprocessError,
            zipfile.BadZipFile, zlib.error, struct.error) as error:
        print("Release blocked: " + str(error), file=sys.stderr)
        sys.exit(1)
