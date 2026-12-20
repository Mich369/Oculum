import importlib.util
from pathlib import Path
import unittest
import hashlib
import base64
import json
from tempfile import TemporaryDirectory
from unittest.mock import patch
from io import BytesIO
from urllib.error import HTTPError
from zipfile import ZipFile

spec = importlib.util.spec_from_file_location("publisher", Path(__file__).parents[1] / "publish_github_downloads.py")
publisher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(publisher)
PUBLIC_COUNT = len(publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS)
CHANNEL_WRITE = PUBLIC_COUNT + 2  # create the version tag, upload each file, then promote


def mirror_asset(entry):
    return dict(name=entry["name"] + ".zip", state="uploaded", size=entry["bytes"],
                digest=entry["sha256"], browser_download_url=entry["url"])


class DownloadPublicationTests(unittest.TestCase):
    def test_direct_publish_checks_exact_release_gate_before_any_mutation(self):
        run = dict(id=42, workflow_id=7, status="completed", conclusion="success",
                   head_sha="a" * 40, head_branch="main", repository={"full_name": publisher.REPO},
                   head_repository={"full_name": publisher.REPO})
        workflow = dict(name="Build distribution", path=".github/workflows/build_distribution.yml")
        artifacts = [dict(name=name, id=index, expired=False, size_in_bytes=10, digest="sha256:" + "b" * 64)
                     for index, name in enumerate(publisher.PUBLIC_ARTIFACTS, start=1)]
        gate = publisher.oculum_release_gate
        with patch.object(publisher, "api", side_effect=[run, workflow, {"artifacts": artifacts}] * 2), \
                patch.object(publisher, "gh") as gh, patch.object(publisher, "release") as release, \
                patch.object(gate, "GitHub") as github, \
                patch.object(gate, "select_source", return_value=(run, run["head_sha"])) as select, \
                patch.object(gate, "verify_publication", side_effect=gate.GateError("active hold")) as verify:
            with self.assertRaisesRegex(gate.GateError, "active hold"):
                publisher.main(["42", "--incremental-windows"])
            evidence = select.call_args.args[0]
            self.assertIs(evidence.github, github.return_value)
            select.assert_called_once_with(evidence, 42)
            verify.assert_called_once_with(evidence, run, run["head_sha"], selected=artifacts)
            publisher.main(["--dry-run", "42"])
            verify.assert_called_once()
            gh.assert_not_called()
            release.assert_not_called()

    def test_rechecks_reuse_only_immutable_qa_bytes_until_the_artifact_changes(self):
        with patch.object(publisher.oculum_release_gate, "GitHub") as github:
            api = github.return_value
            evidence = publisher._PublicationEvidence(api)
            endpoint = f"repos/{publisher.REPO}/actions/artifacts/100/zip"
            api.request.side_effect = [b"sealed", b"new", {"fresh": 1}, {"fresh": 2}]
            self.assertEqual(evidence.request(endpoint, raw=True), b"sealed")
            self.assertEqual(evidence.request(endpoint, raw=True), b"sealed")
            self.assertEqual(evidence.request(endpoint.replace("/100/", "/101/"), raw=True), b"new")
            for value in (1, 2):
                self.assertEqual(evidence.request("graphql", graphql="query"), {"fresh": value})
            self.assertEqual(api.request.call_count, 4)
            api.pages.side_effect = [["passed"], ["failed"]]
            self.assertEqual(evidence.pages("qa"), ["passed"])
            self.assertEqual(evidence.pages("qa"), ["failed"])

    def test_windows_bootstrap_contains_only_compiled_scripts(self):
        scripts = {name: (name + "\n").encode() for name in publisher.WINDOWS_BOOTSTRAP_SCRIPTS}
        with TemporaryDirectory() as directory:
            file = Path(directory) / publisher.WINDOWS_BOOTSTRAP_ASSET
            entry = publisher.build_windows_bootstrap_zip(file, scripts, "oculum-build-42")
            self.assertEqual(entry["sha256"], "sha256:" + hashlib.sha256(file.read_bytes()).hexdigest())
            with ZipFile(file) as archive:
                self.assertEqual({name: archive.read(name) for name in archive.namelist()}, scripts)
                self.assertEqual({entry.create_system for entry in archive.infolist()}, {3})
            self.assertEqual(entry, publisher.build_windows_bootstrap_zip(file, scripts, "oculum-build-42"))

    def test_incremental_catalog_rejects_a_manifest_for_another_edition(self):
        filename = "Oculum-Windows-Incrementale.json"
        commit, tag = "a" * 40, "oculum-build-42"
        url = f"https://github.com/{publisher.REPO}/releases/download/{tag}/{filename}"
        package = {"url": f"https://github.com/{publisher.REPO}/releases/download/{tag}/Oculum-Windows-Folder.zip",
                   "bytes": 100, "sha256": "b" * 64}
        manifest = {"schemaVersion": 1, "platform": "windows", "edition": "normal",
                    "commit": commit, "runId": 42, "package": package, "files": [{"path": "oculum.exe"}]}
        expected = {"Oculum-Windows-Folder.zip": {**package, "sha256": "sha256:" + package["sha256"]}}
        for edition in ("normal", "test"):
            body = json.dumps({**manifest, "edition": edition}).encode()
            digest = "sha256:" + hashlib.sha256(body).hexdigest()
            asset = {"name": filename, "state": "uploaded", "size": len(body),
                     "digest": digest, "browser_download_url": url}
            with patch.object(publisher, "urlopen", return_value=BytesIO(body)) as fetch:
                if edition == "normal":
                    rows = publisher.read_incremental_release_assets({"assets": [asset]}, tag, commit, 42, expected)
                    self.assertEqual(rows, [{"artifact": "Oculum-Windows", "edition": "normal",
                                             "bytes": len(body), "sha256": digest, "url": url}])
                    self.assertFalse(fetch.call_args.args[0].has_header("Authorization"))
                else:
                    with self.assertRaisesRegex(ValueError, "does not match the build"):
                        publisher.read_incremental_release_assets({"assets": [asset]}, tag, commit, 42, expected)

    def test_android_builds_finish_before_packaging_and_keep_signature_checks(self):
        workflow = (Path(__file__).parents[2] / ".github/workflows/build_distribution.yml").read_text(encoding="utf-8")
        apk = workflow.index("flutter build apk --release")
        bundle = workflow.index("flutter build appbundle --release")
        verify_bundle = workflow.index("jarsigner -verify build/app/outputs/bundle/release/app-release.aab")
        package = workflow.index("name: Package Android release")
        upload = workflow.index("name: Upload Android APK artifact")
        self.assertLess(apk, bundle)
        self.assertLess(bundle, verify_bundle)
        self.assertLess(verify_bundle, package)
        self.assertLess(package, upload)
        self.assertNotIn("cp build/app/outputs/flutter-apk", workflow[apk:verify_bundle])
        self.assertIn("scripts/verify_android_signing.py", workflow[package:upload])
        self.assertIn('--min-version-code "$OCULUM_ANDROID_BUILD_NUMBER"', workflow[package:upload])
        # A diagnostic Gradle retry must never turn the original failure green.
        self.assertIn('exit "$bundle_status"', workflow[bundle:verify_bundle])

    def test_android_aab_and_apk_are_public_in_separate_archives(self):
        # This real growth boundary broke publication when the two packages
        # were combined. Keep APK identity stable for older app updaters.
        apk = dict(name="Oculum-Android", id=1, expired=False, size_in_bytes=1_140_000_000)
        aab = dict(name="Oculum-Android-AAB", id=2, expired=False, size_in_bytes=1_020_000_000)
        with self.assertRaisesRegex(ValueError, "size limit"):
            publisher.asset_name({**apk, "size_in_bytes": apk["size_in_bytes"] + aab["size_in_bytes"]})
        self.assertEqual(publisher.asset_name(apk), "Oculum-Android.zip")
        self.assertEqual(publisher.asset_name(aab), "Oculum-Android-AAB.zip")
        required = [dict(name=name, id=index+10, expired=False, size_in_bytes=4)
                    for index,name in enumerate(publisher.PUBLIC_ARTIFACTS) if name != "Oculum-Android"]
        selected = publisher.select_release_archives([aab, *required, apk])
        self.assertIn(aab, selected)
        self.assertIn(apk, selected)
        self.assertEqual(len(selected), 8)
        workflow = (Path(__file__).parents[2] / ".github/workflows/build_distribution.yml").read_text(encoding="utf-8")
        apk_upload = workflow.split("name: Upload Android APK artifact",1)[1].split("name: Upload Android App Bundle artifact",1)[0]
        self.assertIn("name: Oculum-Android\n", apk_upload)
        self.assertIn("Oculum-Android-release.apk", apk_upload)
        self.assertNotIn("Oculum-Android-release.aab", apk_upload)
        self.assertIn("name: Oculum-Android-AAB\n", workflow)

    def test_update_log_uses_the_exact_built_commit(self):
        content = base64.b64encode("# Log\n\n- Bug fix\n- Nuovi mostri\n".encode()).decode()
        with patch.object(publisher, "api", return_value={"content": content}) as fetch:
            self.assertEqual(publisher.read_update_notes("a" * 40), ["Bug fix", "Nuovi mostri"])
            self.assertIn("ref=" + "a" * 40, fetch.call_args.args[0])

    def test_cumulative_log_links_to_built_commit_and_fixed_player_baseline(self):
        commit = "b" * 40
        text = publisher.notes({"one": dict(workflow="Build distribution", commit=commit,
            runUrl="https://github.com/Mich369/Oculum/actions/runs/42", artifacts=[],
            changelogPath="docs/REGISTRO_AGGIORNAMENTI.md")})
        self.assertIn("/blob/" + commit + "/docs/REGISTRO_AGGIORNAMENTI.md", text)
        self.assertIn("/actions/runs/40242640717", text)

    def test_update_log_is_short_and_ignores_non_list_content(self):
        result = publisher.parse_update_notes("# Title\nprivate prose\n" + "\n".join("- Item " + str(i) for i in range(12)))
        self.assertEqual(len(result), 8)
        self.assertNotIn("private prose", result)

    def test_published_catalog_preserves_updater_identity_with_dynamic_run_name(self):
        self.assert_publish_with_listed_runs([42], promotes=True)

    def test_verified_run_is_published_when_the_success_list_lags(self):
        for listed_ids in ([], [41]):
            with self.subTest(listed_ids=listed_ids):
                self.assert_publish_with_listed_runs(listed_ids, promotes=True)

    def test_older_verified_run_is_archived_without_changing_the_channel(self):
        self.assert_publish_with_listed_runs([100], promotes=False)
        self.assert_publish_with_listed_runs([], promotes=False, channel_id=100)

    def test_working_branch_is_rejected_by_real_gate_before_creating_an_archive(self):
        gate = publisher.oculum_release_gate
        workflow = dict(name="Build distribution", path=gate.BUILD_PATH)
        run = dict(id=42, workflow_id=7, status="completed", conclusion="success", event="push",
                   path=gate.BUILD_PATH, head_sha="a" * 40, head_branch="codex/oculum-preflight-qa",
                   repository={"full_name": publisher.REPO}, head_repository={"full_name": publisher.REPO})
        with patch.dict(publisher.os.environ, {"GITHUB_EVENT_PATH": ""}), \
                patch.object(publisher, "api", side_effect=[run, workflow]) as api, \
                patch.object(gate.GitHub, "get", return_value=run), \
                patch.object(publisher, "gh") as gh, patch.object(publisher, "release") as release:
            with self.assertRaisesRegex(gate.GateError, "requires a main build"):
                publisher.publish("42")
        self.assertEqual(api.call_count, 2)
        gh.assert_not_called()
        release.assert_not_called()

    def test_unordered_runs_cannot_promote_an_older_build(self):
        run = dict(status="completed", conclusion="success", head_branch="main", event="push",
                   head_repository={"full_name": publisher.REPO})
        runs = [dict(run, id=41), dict(run, id=43, event="pull_request"), dict(run, id=42)]
        with patch.object(publisher, "api", return_value={"workflow_runs": runs}):
            self.assertEqual(publisher.resolve_run_id(""), "42")

    def test_artifact_ids_are_positive_unique_integers(self):
        rows = [dict(name=name, id=index, expired=False, size_in_bytes=10)
                for index, name in enumerate(publisher.PUBLIC_ARTIFACTS, start=1)]
        for identifier in (True, 0, -1, rows[1]["id"]):
            with self.subTest(identifier=identifier), self.assertRaises(ValueError):
                publisher.select_release_archives([dict(rows[0], id=identifier), *rows[1:]])

    def test_blank_cli_selects_latest_success_but_cannot_promote_over_a_newer_pending_run(self):
        self.assert_publish_with_listed_runs([43, 42], promotes=False, pending=True)

    def test_hold_applied_during_transfer_blocks_archive_writes_and_both_channel_writes(self):
        for stop_at, channel_id in ((1, None), (2, None), (CHANNEL_WRITE, None), (CHANNEL_WRITE, 41)):
            with self.subTest(stop_at=stop_at, existing=bool(channel_id)):
                self.assert_publish_with_listed_runs([42], promotes=False, stop_at=stop_at, channel_id=channel_id)

    def test_new_failed_qa_stops_version_creation_each_upload_and_channel_promotion(self):
        # All cases first pass preflight. A red rerun then precedes the
        # specified public write, including both ends of a long transfer.
        for stop_at in (1, 2, 7, CHANNEL_WRITE - 1, CHANNEL_WRITE):
            with self.subTest(stop_at=stop_at):
                self.assert_publish_with_listed_runs([42], promotes=False, stop_at=stop_at, qa_failure=True)

    def test_final_promotion_guard_rejects_concurrent_main_build_or_channel_edit(self):
        run = dict(id=42, workflow_id=7, head_sha="a" * 40, event="workflow_dispatch",
                   head_branch="main", head_repository={"full_name": publisher.REPO})
        gate = publisher.oculum_release_gate
        previous = {"id": 5, "body": "before"}
        pending = dict(run, id=43, status="in_progress")
        for latest, runs in ((previous, [pending]), (None, [run]), (dict(previous, body="after"), [run])):
            with self.subTest(channel=latest, candidate=runs[0]["id"]), \
                    patch.object(gate, "GitHub"), \
                    patch.object(gate, "select_source", return_value=(run, run["head_sha"])), \
                    patch.object(gate, "verify_publication"), \
                    patch.object(publisher, "api", return_value={"workflow_runs": runs}), \
                    patch.object(publisher, "release", return_value=latest):
                guard = publisher.require_release_gate(run, [])
                with self.assertRaisesRegex(ValueError, "changed during publication"):
                    guard(publisher.CHANNEL, previous)

    def assert_publish_with_listed_runs(self, listed_ids, *, promotes, channel_id=None, pending=False,
                                        stop_at=None, qa_failure=False):
        run = dict(id=42, workflow_id=7, name="Build distribution main @ " + "a" * 40,
                   conclusion="success", status="completed", head_branch="main", event="push",
                   head_sha="a" * 40, html_url="https://github.com/Mich369/Oculum/actions/runs/42",
                   repository={"full_name": publisher.REPO},
                   head_repository={"full_name": publisher.REPO})
        workflow = dict(name="Build distribution", path=".github/workflows/build_distribution.yml")
        payload = b"PK\x03\x04"
        names = publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS + tuple(sorted(publisher.LEGACY_ARCHIVES))
        artifacts = [dict(name=name, id=index, expired=False, size_in_bytes=len(payload),
                          digest="sha256:" + hashlib.sha256(payload).hexdigest())
                     for index, name in enumerate(names, start=1)]
        published = []
        assets = []
        downloads = []
        created_tags = []
        tag = "oculum-build-42"
        gate = publisher.oculum_release_gate
        holds = []

        def recheck(github, commit):
            self.assertEqual(commit, run["head_sha"])
            holds.append(commit)
            if not qa_failure and len(holds) == stop_at:
                raise gate.GateError("live release hold")

        def api(path):
            if pending and path.startswith("actions/workflows/build_distribution.yml/runs?"):
                self.assertIn("status=success", path)
                return {"workflow_runs": [dict(run, id=43, status="in_progress", conclusion=None), run]}
            if path == "actions/runs/42":
                return run
            if path == "actions/workflows/7":
                return workflow
            if path.startswith("actions/workflows/7/runs?"):
                self.assertNotIn("status=success", path)
                return {"workflow_runs": [dict(run, id=i, status="queued", conclusion=None)
                                          if pending and i == 43 else dict(run, id=i) for i in listed_ids]}
            if path.startswith("actions/runs/42/artifacts?"):
                return {"artifacts": artifacts}
            self.fail("Unexpected API request: " + path)

        def gh(*args, **kwargs):
            if args[0] == "api":
                downloads.append(int(args[1].split("/")[-2]))
                kwargs["stdout"].write(payload)
            if args[:2] == ("release", "create"):
                created_tags.append(args[2])
            if args[:2] == ("release", "upload"):
                self.assertNotIn("--clobber", args)
                filename = Path(args[3]).name
                artifact = next(a for a in artifacts if a["name"] + ".zip" == filename)
                assets.append(mirror_asset(publisher.archive_entry(artifact, tag)))
            if "--notes-file" in args:
                published.append(Path(args[args.index("--notes-file") + 1]).read_text(encoding="utf-8"))

        def release(name):
            if name == tag and assets:
                return dict(tag_name=tag, draft=False, target_commitish=run["head_sha"], assets=assets)
            if name == publisher.CHANNEL and channel_id is not None:
                return {"body": publisher.notes({"7": dict(workflow=workflow["name"],
                    commit="b" * 40, runId=channel_id, artifacts=[],
                    runUrl=f"https://github.com/{publisher.REPO}/actions/runs/{channel_id}")})}
            return None

        with patch.object(publisher, "api", side_effect=api), \
                patch.object(gate, "GitHub"), \
                patch.object(gate, "select_source", return_value=(run, run["head_sha"])) as select, \
                patch.object(gate, "verify_publication") as eligibility, \
                patch.object(gate, "load_release_policy", side_effect=recheck), \
                patch.object(publisher, "gh", side_effect=gh), \
                patch.object(publisher, "release", side_effect=release), \
                patch.object(publisher, "read_update_notes", return_value=["Bug fix", "Nuovi mostri"]), \
                patch.object(publisher, "verify_anonymous_download") as check_anonymous:
            if stop_at:
                if qa_failure:
                    eligibility.side_effect = [101] * stop_at + [gate.GateError("new QA failed")]
                with self.assertRaisesRegex(gate.GateError, "new QA failed" if qa_failure else "live release hold"):
                    publisher.publish("42")
                self.assertEqual(created_tags, [tag] if stop_at > 1 else [])
                self.assertEqual(len(assets), max(0, stop_at - 2))
                self.assertEqual(published, [])
                return
            publisher.main(["" if pending else "42"])
        self.assertEqual(select.call_args.args[1], 42)
        self.assertEqual(eligibility.call_count, 1 + len(holds))
        self.assertEqual(select.call_count, eligibility.call_count)
        self.assertEqual(len(holds), CHANNEL_WRITE if promotes else CHANNEL_WRITE - 1)
        self.assertEqual(downloads, list(range(1, PUBLIC_COUNT + 1)))
        self.assertEqual(len(assets), PUBLIC_COUNT)
        self.assertEqual(check_anonymous.call_count, PUBLIC_COUNT)
        self.assertIn(tag, created_tags)
        if not promotes:
            self.assertEqual(created_tags, [tag])
            self.assertEqual(published, [])
            return
        self.assertEqual(len(published), 1)
        entry = publisher.read_catalog(published[0])["7"]
        self.assertEqual(entry["workflow"], "Build distribution")
        self.assertEqual(entry["runName"], run["name"])
        visible = published[0].split(publisher.MARKER)[0]
        self.assertNotIn(run["name"], visible)
        self.assertIn("Download gratuiti, senza account GitHub", visible)
        self.assertIn("## Novità", visible)
        self.assertIn(f"[Build verificata]({run['html_url']})", visible)
        self.assertEqual(entry["changes"],["Bug fix","Nuovi mostri"])
        self.assertEqual([a["name"] for a in entry["artifacts"]],
                         list(publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS))
        self.assertNotIn("â€", published[0])
        self.assertNotIn("Â", published[0])

    def test_only_successful_trusted_repository_builds(self):
        run = dict(conclusion="success", status="completed", head_branch="main",
                   name="Build distribution main @ abc123", head_sha="a" * 40,
                   repository={"full_name": publisher.REPO},
                   head_repository={"full_name": publisher.REPO})
        workflow = dict(name="Build distribution",
                        path=".github/workflows/build_distribution.yml")
        publisher.validate_run(run, workflow)
        publisher.validate_run({**run, "head_branch": "codex/new-version", "event": "push"}, workflow)
        for key, value in [("conclusion", "failure"), ("head_branch", ""), ("event", "pull_request"),
                           ("head_repository", {"full_name": "outsider/fork"})]:
            with self.assertRaises(ValueError):
                publisher.validate_run({**run, key: value}, workflow)
        for key, value in [("name", "Untrusted job"),
                           ("path", ".github/workflows/other.yml")]:
            with self.assertRaises(ValueError):
                publisher.validate_run(run, {**workflow, key: value})

    def test_artifacts_cannot_escape_download_folder(self):
        artifact = dict(id=1, name="Oculum-Windows", expired=False, size_in_bytes=4)
        self.assertEqual(publisher.asset_name(artifact), "Oculum-Windows.zip")
        for patch in [dict(name="../secret"), dict(expired=True), dict(size_in_bytes=2 * 1024**3)]:
            with self.assertRaises(ValueError):
                publisher.asset_name({**artifact, **patch})

    def test_only_publishes_the_complete_platform_set(self):
        artifacts = [
            {"name": name, "id": index, "expired": False, "size_in_bytes": 4}
            for index, name in enumerate(publisher.PUBLIC_ARTIFACTS, start=1)
        ]
        artifacts += [{"name": "Oculum-UI-Catture", "id": 99}]
        self.assertEqual(
            [item["name"] for item in publisher.select_public_artifacts(artifacts)],
            list(publisher.PUBLIC_ARTIFACTS),
        )
        with self.assertRaisesRegex(ValueError, "Waiting for the complete"):
            publisher.select_public_artifacts(artifacts[:-2])

    def test_only_normal_windows_can_enter_a_new_release(self):
        self.assertEqual(set(publisher.PUBLIC_ARTIFACTS), {
            "Oculum-macOS", "Oculum-Windows", "Oculum-Windows-Folder", "Oculum-Linux",
            "Oculum-Android", "Oculum-Web", "Oculum-iOS-unsigned",
        })
        self.assertEqual(publisher.WINDOWS_RUNTIMES, {
            "Oculum-Windows-Folder.zip": ("normal", "Oculum-Windows"),
        })
        self.assertEqual(publisher.WINDOWS_MANIFEST_NAMES, {"Oculum-Windows-Incrementale.json"})
        artifacts = [dict(name=name, id=index, expired=False, size_in_bytes=4)
                     for index, name in enumerate(publisher.PUBLIC_ARTIFACTS, start=1)]
        for name in ("Oculum-Test-Windows", "Oculum-Test-Windows-Folder"):
            with self.assertRaisesRegex(ValueError, "Historical Test"):
                publisher.select_release_archives([*artifacts, dict(name=name)])
        for name in ("Oculum-Windows", "Oculum-Windows-Folder"):
            with self.assertRaisesRegex(ValueError, "missing: " + name):
                publisher.select_release_archives([a for a in artifacts if a["name"] != name])

    def test_catalog_round_trip_keeps_other_platforms(self):
        catalog = {"one": dict(workflow="Build distribution", commit="a" * 40,
                               runUrl="https://github.com/Mich369/Oculum/actions/runs/1",
                               artifacts=[])}
        self.assertEqual(publisher.read_catalog(publisher.notes(catalog)), catalog)
        with self.assertRaises(ValueError):
            publisher.read_catalog("An unrelated release must never be overwritten")

    def test_full_ci_build_mirrors_reviewed_outputs_and_rejects_private_archives(self):
        names = publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS + tuple(sorted(publisher.LEGACY_ARCHIVES))
        artifacts = [dict(name=name, id=index, expired=False, size_in_bytes=4)
                     for index, name in enumerate(names, start=1)]
        self.assertEqual([a["name"] for a in publisher.select_release_archives(artifacts)],
                         list(publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS))
        with self.assertRaisesRegex(ValueError, "Unreviewed"):
            publisher.select_release_archives(artifacts + [dict(name="private-saves")])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            publisher.select_release_archives(artifacts + [artifacts[-1]])
        catalog = {"one": dict(workflow="Build distribution", commit="a" * 40,
                               runId=42, runUrl="https://github.com/Mich369/Oculum/actions/runs/42",
                               artifacts=[])}
        notes = publisher.notes(catalog)
        self.assertNotIn("releases/tag/oculum-build-42", notes)
        self.assertEqual(publisher.read_catalog(notes), catalog)

    def test_reindexing_existing_release_preserves_its_historical_archives(self):
        commit = "a" * 40
        tag = "oculum-build-42"
        run = dict(id=42, workflow_id=7, name="Build distribution", conclusion="success",
                   status="completed", head_branch="main", head_sha=commit,
                   html_url=f"https://github.com/{publisher.REPO}/actions/runs/42",
                   repository={"full_name": publisher.REPO}, head_repository={"full_name": publisher.REPO})
        workflow = dict(name="Build distribution", path=".github/workflows/build_distribution.yml")
        extras = ("Oculum-UI-Catture", "Oculum-Verifica-Mostri", "Oculum-Android-AAB")
        artifacts = [dict(name=name, id=index, expired=False, size_in_bytes=4,
                          digest="sha256:" + "a" * 64)
                     for index, name in enumerate(publisher.PUBLIC_ARTIFACTS + extras, start=1)]
        old_entries = [publisher.archive_entry(a, tag) for a in artifacts]
        assets = [mirror_asset(entry) for entry in old_entries]
        released = dict(tag_name=tag, draft=False, target_commitish=commit, assets=assets)
        old_item = dict(workflow=workflow["name"], commit=commit, runId=42,
                        runUrl=run["html_url"], artifacts=old_entries)
        # Simulate the inconsistent historical group without asking the new
        # renderer to produce a link labelled as a different build.
        prior = {"7": old_item, "6": {**old_item, "runId": 41}}
        channel = dict(body=publisher.MARKER + json.dumps(prior) + " -->")
        updated = []

        def api(path):
            if path == "actions/runs/42":
                return run
            if path == "actions/workflows/7":
                return workflow
            if path.startswith("actions/workflows/7/runs?"):
                return {"workflow_runs": [run]}
            if path.startswith("actions/runs/42/artifacts?"):
                return {"artifacts": artifacts}
            self.fail("Unexpected API request: " + path)

        def gh(*args, **kwargs):
            self.assertEqual(args[:3], ("release", "edit", publisher.CHANNEL))
            updated.append(Path(args[args.index("--notes-file") + 1]).read_text(encoding="utf-8"))

        with patch.object(publisher, "api", side_effect=api), \
                patch.object(publisher, "require_release_gate") as eligibility, \
                patch.object(publisher, "gh", side_effect=gh), \
                patch.object(publisher, "release", side_effect=lambda name: released if name == tag else channel), \
                patch.object(publisher, "read_update_notes", return_value=[]), \
                patch.object(publisher, "verify_anonymous_download") as check_anonymous:
            publisher.publish("42")
        eligibility.assert_called_once()
        self.assertEqual(len(assets), PUBLIC_COUNT)
        self.assertEqual(check_anonymous.call_count, PUBLIC_COUNT)
        self.assertEqual(len(updated), 1)
        catalog = publisher.read_catalog(updated[0])
        self.assertEqual(list(catalog), ["7"])
        self.assertEqual([a["name"] for a in catalog["7"]["artifacts"]],
                         list(publisher.PUBLIC_ARTIFACTS + publisher.EXTRA_PUBLIC_ARTIFACTS))
        for name in extras:
            self.assertIn(name, updated[0])

    def test_release_asset_digest_and_exact_allowed_names_are_checked(self):
        tag = "oculum-build-42"
        commit = "a" * 40
        entry = publisher.archive_entry(dict(name="Oculum-Windows", id=1,
            expired=False, size_in_bytes=4, digest="sha256:" + "b" * 64), tag)
        asset = mirror_asset(entry)
        release = dict(tag_name=tag, draft=False, target_commitish=commit, assets=[asset])
        expected = {asset["name"]: entry}
        self.assertEqual(publisher.verified_release_assets(release, tag, commit, expected), set(expected))
        for change in ({"digest": "sha256:" + "a" * 64}, {"name": "Oculum-UI-Catture.zip"},
                       {"size": 5}, {"state": "starter"}):
            with self.assertRaisesRegex(ValueError, "Release asset"):
                publisher.verified_release_assets({**release, "assets": [{**asset, **change}]},
                                                  tag, commit, expected)


class DownloadNotesTests(unittest.TestCase):
    def setUp(self):
        # Keep the no-artwork path covered when an asset is pinned for real.
        banner = patch.object(publisher, "DOWNLOAD_BANNER_COMMIT", "")
        banner.start()
        self.addCleanup(banner.stop)
        self.base = f"https://github.com/{publisher.REPO}"
        self.prefix = self.base + "/releases/download/oculum-build-42/"
        self.item = dict(workflow="Build distribution", runId=42, runUrl=self.base + "/actions/runs/42",
                         commit="a" * 40, changelogPath="docs/REGISTRO_AGGIORNAMENTI.md",
                         changes=["Migliora la **Difesa**."], artifacts=[
                             self.asset(name + ".zip") for name in
                             (*publisher.PUBLIC_ARTIFACTS, *publisher.EXTRA_PUBLIC_ARTIFACTS)])
        self.item["windowsIncrementalBootstrap"] = self.asset(publisher.WINDOWS_BOOTSTRAP_ASSET, 21451)

    def asset(self, filename, size=1730 * 1024 ** 2):
        return dict(name=filename.removesuffix(".zip"), bytes=size,
                    sha256="sha256:" + "d" * 64, url=self.prefix + filename)

    def render(self):
        catalog = {"7": self.item}
        before = json.dumps(catalog)
        body = publisher.notes(catalog)
        self.assertEqual(publisher.read_catalog(body), catalog)
        self.assertEqual(body.count(publisher.MARKER), 1)
        self.assertEqual(body.count(" -->"), 1)
        self.assertEqual(json.dumps(catalog), before)
        self.assertEqual(body, publisher.notes(catalog))
        return body.split(publisher.MARKER)[0]

    def test_mobile_links_and_every_original_download_including_archives(self):
        for name in publisher.LEGACY_TEST_ARCHIVES:
            self.item["artifacts"].append(self.asset(name))
        text = self.render()
        top, tech = text.split("<details>")
        self.assertIn("Windows.zip)", top.split("](", 1)[1].splitlines()[0])
        self.assertNotIn(publisher.WINDOWS_INSTALLER_ASSET, text)
        self.assertNotIn("raw.githubusercontent.com", text)
        self.assertNotIn("Test", top)
        self.assertNotIn("AAB", top)
        self.assertIn("Windows Test", tech)
        self.assertIn("PowerShell", tech)
        self.assertIn("20,95 KiB", tech)
        self.assertIn("1,69 GiB", top)
        self.assertIn("**Difesa**", top)
        self.assertIn("iOS · ZIP non firmato", top)
        for link in ("Oculum-Android.zip)", "https://mich369.github.io/Oculum/"):
            self.assertLess(top.index(link), top.index("### Guida rapida"))
        for asset in [*self.item["artifacts"], self.item["windowsIncrementalBootstrap"]]:
            self.assertEqual(text.count("](" + asset["url"] + ")"), 1)
        self.assertIn(f"/commit/{self.item['commit']}", tech)
        self.assertIn(self.item["runUrl"], tech)

    def test_verified_installer_first_and_no_retired_edition_on_current_builds(self):
        self.item["windowsInstaller"] = self.asset(publisher.WINDOWS_INSTALLER_ASSET, 65536)
        self.item["incremental"] = [{**self.asset("Oculum-Windows-Incrementale.json", 250),
                                     "artifact": "Oculum-Windows", "edition": "normal"}]
        text = self.render()
        top, tech = text.split("<details>")
        self.assertEqual(top.split("](", 1)[1].split(")", 1)[0], self.item["windowsInstaller"]["url"])
        self.assertIn("64 KiB", top)
        self.assertIn("Verifica versione", top)
        self.assertIn("Prima installazione", top)
        self.assertIn("oculum.exe", top)
        self.assertIn("Installer offline", top)
        self.assertIn("d" * 64, tech)
        self.assertNotIn("Windows Test", text)

    def test_catalogue_prose_cannot_supply_links_headings_or_markers(self):
        self.item["runName"] = "Build\n## [Scarica](https://bad.invalid)"
        self.item["changes"] = [
            "Migliora la **Difesa**.", "![falso](https://bad.invalid)", "https://bad.invalid",
            "x -->\n" + publisher.MARKER + "{} -->", "nome\u202eexe", "@alias #42",
            "<details><summary>Inganno</summary>", "testo\n### Scarica",
        ]
        text = self.render()
        self.assertIn("Migliora la **Difesa**.", text)
        self.assertEqual(text.count("<details>"), 1)
        for fake in ("bad.invalid", "Inganno", "@alias", "\u202e", "### Scarica"):
            self.assertNotIn(fake, text)

    def test_no_github_autolinks_or_noncanonical_repository(self):
        self.item["changes"] = ["GH-124", "Rif. " + "c" * 40, "www.example.invalid",
                                "Ripristino dei dati ricevuti."]
        text = self.render()
        self.assertIn("Ripristino dei dati ricevuti.", text)
        for fake in ("GH-124", "c" * 40, "www.example.invalid"):
            self.assertNotIn(fake, text)
        with patch.object(publisher, "REPO", "../Oculum"), self.assertRaises(ValueError):
            self.render()

    def test_rejects_mixed_builds_spoofed_links_and_unknown_packages(self):
        entry = self.item["artifacts"][0]
        for edit in (dict(name="Oculum-private"), dict(url=entry["url"] + "#spoof"),
                     dict(url=entry["url"].replace("-42/", "-99/")),
                     dict(url=entry["url"] + ")\n[altro](https://bad.invalid"), dict(bytes=True)):
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                publisher.notes({"7": {**self.item, "artifacts": [{**entry, **edit}]}})
        for edit in (dict(runId=99), dict(commit="bad\n"), dict(runUrl="https://bad.invalid"),
                     dict(windowsIncrementalBootstrap=dict(url="https://bad.invalid"))):
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                publisher.notes({"7": {**self.item, **edit}})

    def test_verified_artwork_is_pinned_independently_of_the_build(self):
        with patch.object(publisher, "DOWNLOAD_BANNER_COMMIT", "b" * 40):
            text = self.render()
            self.assertIn("![Oculum", text)
            self.assertIn("https://raw.githubusercontent.com/Mich369/Oculum/" + "b" * 40 +
                          "/docs/assets/oculum-soglia.png", text)
        with patch.object(publisher, "DOWNLOAD_BANNER_COMMIT", "main"), self.assertRaises(ValueError):
            self.render()

    def test_truncated_prose_ends_on_a_sentence_and_web_requires_an_archive(self):
        self.item["artifacts"] = []
        self.item.pop("windowsIncrementalBootstrap")
        complete = "Il Master può cambiare squadra durante il Fight."
        self.item["changes"] = [(complete + " Tagliato a metà " + "x" * 160)[:160]]
        text = self.render()
        self.assertIn("- " + complete + "\n", text)
        self.assertNotIn("Tagliato", text)
        self.assertNotIn("github.io", text)
        self.assertNotIn("Setup.exe", text)


class DownloadRecoveryTests(unittest.TestCase):
    def test_resolve_latest_successful_trusted_main_distribution(self):
        builds = {"workflow_runs": [
            {"id": 25, "status": "completed", "conclusion": "success",
             "head_branch": "main", "head_repository": {"full_name": "other/fork"}},
            {"id": 24, "status": "completed", "conclusion": "success",
             "head_branch": "codex/new-version", "head_repository": {"full_name": publisher.REPO}},
            {"id": 23, "status": "completed", "conclusion": "success",
             "head_branch": "main", "head_repository": {"full_name": publisher.REPO}},
        ]}
        with patch.object(publisher, "api", return_value=builds) as mocked:
            self.assertEqual(publisher.resolve_run_id(""), "23")
            self.assertIn("branch=main", mocked.call_args.args[0])
        with patch.object(publisher, "api") as mocked:
            self.assertEqual(publisher.resolve_run_id("123"), "123")
            mocked.assert_not_called()
        with self.assertRaisesRegex(ValueError, "Invalid run id"):
            publisher.resolve_run_id("invalid")
        with patch.object(publisher, "api", return_value={"workflow_runs": []}):
            with self.assertRaisesRegex(ValueError, "No successful"):
                publisher.resolve_run_id("")

    def test_channel_does_not_regress_across_branches(self):
        catalog = {"one": dict(workflow="Build distribution", runId=200)}
        self.assertFalse(publisher.can_promote_channel(catalog, "100"))
        self.assertTrue(publisher.can_promote_channel(catalog, "201"))

    def test_anonymous_archive_check_has_no_authorization(self):
        class Response(BytesIO):
            status = 206
            headers = {"Content-Range": "bytes 0-3/100"}
        with patch.object(publisher, "urlopen", return_value=Response(b"PK\x03\x04")) as opening:
            publisher.verify_anonymous_download(dict(name="Oculum-Windows",url="https://github.com/package.zip",bytes=100))
            self.assertFalse(opening.call_args.args[0].has_header("Authorization"))
        with patch.object(publisher, "urlopen", return_value=Response(b"HTML")):
            with self.assertRaises(ValueError):
                publisher.verify_anonymous_download(dict(name="Oculum-Windows",url="https://github.com/package.zip",bytes=100))
        wrong_range = Response(b"PK\x03\x04")
        wrong_range.headers = {"Content-Range": "bytes 1-4/100"}
        with patch.object(publisher, "urlopen", return_value=wrong_range):
            with self.assertRaisesRegex(ValueError, "size mismatch"):
                publisher.verify_anonymous_download(dict(name="Oculum-Windows",url="https://github.com/package.zip",bytes=100))

    def test_anonymous_archive_check_retries_gateway_error_with_fresh_redirect(self):
        class Response(BytesIO):
            status = 206
            headers = {"Content-Range": "bytes 0-3/100"}

        url = "https://github.com/package.zip"
        entry = dict(name="Oculum-Windows", url=url, bytes=100)
        failure = HTTPError(url, 504, "Gateway Timeout", {}, None)
        with patch.object(publisher, "urlopen", side_effect=[failure, Response(b"PK\x03\x04")]) as opening, \
                patch.object(publisher, "time_ns", return_value=123), patch.object(publisher, "sleep") as waiting:
            publisher.verify_anonymous_download(entry)

        first, second = [call.args[0] for call in opening.call_args_list]
        self.assertEqual(first.full_url, url)
        self.assertEqual(second.full_url, url + "?oculum_check=123")
        self.assertEqual(second.get_header("Range"), "bytes=0-3")
        self.assertFalse(second.has_header("Authorization"))
        self.assertEqual(entry["url"], url)
        waiting.assert_called_once_with(2)

    def test_anonymous_archive_check_does_not_retry_a_missing_file(self):
        url = "https://github.com/package.zip"
        failure = HTTPError(url, 404, "Not Found", {}, None)
        with patch.object(publisher, "urlopen", side_effect=failure) as opening:
            with self.assertRaisesRegex(RuntimeError, "Oculum-Windows.*404"):
                publisher.verify_anonymous_download(dict(name="Oculum-Windows", url=url, bytes=100))
        opening.assert_called_once()

    def test_anonymous_archive_check_uses_release_asset_after_gateway_errors(self):
        class Response(BytesIO):
            status = 206
            headers = {"Content-Range": "bytes 0-3/100"}

        url = "https://github.com/package.zip"
        entry = dict(name="Oculum-Windows", url=url, bytes=100)
        failure = HTTPError(url, 504, "Gateway Timeout", {}, None)
        with patch.object(publisher, "urlopen", side_effect=[failure, failure, Response(b"PK\x03\x04")]) as opening, \
                patch.object(publisher, "time_ns", return_value=123), patch.object(publisher, "sleep"):
            publisher.verify_anonymous_download(entry, asset_id=42)

        request = opening.call_args.args[0]
        self.assertEqual(request.full_url,
                         f"https://api.github.com/repos/{publisher.REPO}/releases/assets/42?oculum_check=123")
        self.assertEqual(request.get_header("Accept"), "application/octet-stream")
        self.assertFalse(request.has_header("Authorization"))
        self.assertEqual(entry["url"], url)
