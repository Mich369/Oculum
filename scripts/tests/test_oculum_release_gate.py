import copy
import base64
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import struct
import subprocess
import unittest
from unittest.mock import patch
import zipfile
import zlib


spec = importlib.util.spec_from_file_location("release_gate", Path(__file__).parents[1] / "oculum_release_gate.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
COMMIT = "a" * 40
STAGING = "https://aaaaaaaaaaaaaaaaaaaa.supabase.co"


def run(identifier=42, path=gate.BUILD_PATH):
    return {"id": identifier, "path": path, "head_sha": COMMIT, "head_branch": "main",
            "head_repository": {"full_name": gate.REPOSITORY}, "event": "push",
            "status": "completed", "conclusion": "success", "run_attempt": 1}


def jobs(names):
    return [{"name": name, "status": "completed", "conclusion": "success",
             "steps": [{"name": step, "conclusion": "success"}
                       for step in gate.REQUIRED_STEPS[name]]} for name in names]


def named_steps(path):
    """Read the explicit display names from these workflows, independently of the gate."""
    rows = {}
    for line in (Path(__file__).parents[2] / path).read_text(encoding="utf-8").splitlines():
        if line.startswith("    name: "):
            name = line.strip().removeprefix("name: ")
            names = [name]
            if "${{ matrix.shard }}" in name:
                names = [name.replace("${{ matrix.shard }}", str(i)) for i in range(4)]
            elif "${{ matrix.edition }}" in name:
                names = [name.replace("${{ matrix.edition }}", edition) for edition in ("normal", "test")]
            for key in names:
                rows[key] = []
        elif line.startswith("      - name: "):
            step = line.strip().removeprefix("- name: ")
            if step == gate.LIVE_STEP or step.endswith(" platform if missing"):
                continue  # Conditional staging is checked separately. Platform scaffolding is optional.
            for key in names:
                rows[key].append(step)
    return rows


def png(width, height):
    def chunk(name, body):
        return struct.pack(">I", len(body)) + name + body + struct.pack(">I", zlib.crc32(name + body))
    pixels = b"".join(b"\0" + b"\x7f\x90\xa0" * width for _ in range(height))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")


def bundle():
    log = machine_log()
    files = {"functional.log": log, "security.log": log}
    report = {"schemaVersion": 1, "sourceCommit": COMMIT, "result": "passed", "errors": [],
              "limitations": ["Browser viewports; no physical phone or independent online sessions certified."],
              "viewports": []}
    for name, (width, height) in gate.VIEWPORTS.items():
        filename = f"browser/{name}.png"
        files[filename] = png(width, height)
        for suffix in ("sheet", "log"):
            files[f"browser/{name}-{suffix}.png"] = files[filename]
        if name == "desktop":
            for suffix in ("market", "fight", "fight-started", "vtt", "vtt-board"):
                files[f"browser/desktop-{suffix}.png"] = files[filename]
        checks = gate.REQUIRED_BROWSER_CHECKS | (gate.DESKTOP_CHECKS if name == "desktop" else set())
        report["viewports"].append({"name": name, "width": width, "height": height, "screenshot": filename,
                                    "checks": [{"name": check, "result": "passed"} for check in sorted(checks)]})
    files["browser/report.json"] = json.dumps(report).encode()
    artifacts = [{"name": name, "id": i + 100, "digest": "sha256:" + "b" * 64}
                 for i, name in enumerate(gate.PUBLIC_ARTIFACTS)]
    manifest = {"schemaVersion": 1, "repository": gate.REPOSITORY, "sourceCommit": COMMIT,
                "sourceRunId": 42, "qaRunId": 50, "qaRunAttempt": 1, "sourceArtifacts": artifacts,
                "files": [{"path": name, "bytes": len(payload), "sha256": hashlib.sha256(payload).hexdigest()}
                          for name, payload in files.items()]}
    return manifest, files, artifacts


def machine_log():
    return b'\n'.join(json.dumps(event).encode() for event in (
        {"type": "testStart", "test": {"id": 1, "name": "Actual regression test"}},
        {"type": "testDone", "testID": 1, "result": "success", "skipped": False, "hidden": False},
        {"type": "done", "success": True},
    ))


class FakeGitHub:
    def __init__(self):
        self.build = run()
        self.build_jobs = jobs((*gate.REQUIRED_JOBS, "Independent release review"))
        self.checks = [{"id": 80, "name": "CodeRabbit", "app": {"slug": "coderabbitai"},
                        "head_sha": COMMIT, "status": "completed", "conclusion": "success",
                        "output": {"title": "Review completed", "summary": "All changes reviewed."}}]
        self.pulls = [{"number": 5, "base": {"ref": "main", "repo": {"full_name": gate.REPOSITORY}},
                       "head": {"sha": COMMIT}}]
        self.threads = []
        self.reviews = []
        self.statuses = []
        self.trees = {}
        self.qa_runs = [run(50, gate.QA_PATH)]
        self.qa_jobs = jobs(gate.QA_JOBS)
        self.qa_jobs[0]["steps"].append({"name": gate.LIVE_STEP, "conclusion": "success"})
        self.manifest, self.files, self.package_rows = bundle()
        self.package_artifacts = [{**row, "size_in_bytes": 100, "expired": False} for row in self.package_rows]
        for row in self.package_artifacts:
            row["workflow_run"] = {"id": 42}
        self.policy = {"schemaVersion": 1, "scope": "oculum-normal", "releaseHold": False,
                       "requiredEvidence": sorted(gate.MANDATORY_ADDITIONAL_EVIDENCE | {gate.ONLINE})}
        self.current_commit = COMMIT
        self.current_policy = None
        self.refresh_archive()

    def refresh_archive(self):
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("manifest.json", json.dumps(self.manifest))
            archive.writestr("browser/", b"")
            for name, payload in self.files.items():
                archive.writestr(name, payload)
        self.archive = buffer.getvalue()
        self.qa_artifact = {"id": 999, "name": gate.QA_ARTIFACT + "-1", "expired": False,
                            "size_in_bytes": len(self.archive), "digest": "sha256:" + hashlib.sha256(self.archive).hexdigest(),
                            "workflow_run": {"id": 50}}

    def get(self, suffix):
        if suffix == "actions/runs/42":
            return self.build
        if suffix == "git/ref/heads/main":
            return {"object": {"sha": self.current_commit}}
        if suffix.startswith("git/commits/"):
            return {"tree": {"sha": self.trees[suffix.split("/")[-1]]}}
        if suffix == "releases/tags/oculum-build-41":
            return {"draft": False, "tag_name": "oculum-build-41", "published_at": "2026-09-10"}
        if suffix == "actions/runs/41":
            return {**run(41), "head_sha": "c" * 40}
        if suffix.startswith("compare/"):
            return {"status": "ahead", "files": self.changed}
        if suffix.startswith("contents/" + gate.RELEASE_STATE_PATH):
            policy = self.current_policy if self.current_policy and suffix.endswith(self.current_commit) else self.policy
            return {"encoding": "base64", "content": base64.b64encode(json.dumps(policy).encode()).decode()}
        raise AssertionError(suffix)

    def jobs(self, identifier):
        return self.build_jobs if identifier == 42 else self.qa_jobs

    def artifacts(self, identifier):
        return self.package_artifacts if identifier == 42 else [self.qa_artifact]

    def pages(self, suffix, key=None):
        if "/check-runs?" in suffix:
            return self.checks
        if suffix.endswith("/statuses"):
            return self.statuses
        if suffix.endswith("/pulls"):
            return self.pulls
        if suffix.endswith("/reviews"):
            return self.reviews
        if suffix.startswith("actions/workflows/release_qa.yml/runs?"):
            return self.qa_runs
        if suffix.startswith("actions/workflows/build_distribution.yml/runs?"):
            return [self.build]
        raise AssertionError(suffix)

    def request(self, endpoint, *, raw=False, graphql=None):
        if raw:
            return self.archive
        if endpoint == "graphql":
            return {"data": {"repository": {"pullRequest": {"reviewThreads": {
                "nodes": self.threads, "pageInfo": {"hasNextPage": False, "endCursor": None}}}}}}
        raise AssertionError(endpoint)


class ReleaseGateTests(unittest.TestCase):
    def setUp(self):
        self.api = FakeGitHub()

    def test_exact_successful_build_review_and_real_qa_bundle_pass(self):
        candidate, commit = gate.verify_distribution(self.api, 42)
        self.assertEqual((candidate["id"], commit), (42, COMMIT))
        self.assertEqual(gate.verify_review(self.api, COMMIT), 80)
        self.assertEqual(gate.verify_qa(self.api, COMMIT, 42), 50)

    def test_build_failure_skipped_shard_foreign_origin_and_pr_are_blocked(self):
        for field, value in (("head_branch", "codex/work"), ("path", gate.QA_PATH),
                             ("conclusion", "failure"), ("event", "pull_request"),
                             ("head_repository", {"full_name": "attacker/fork"})):
            with self.subTest(field=field):
                api = FakeGitHub()
                api.build[field] = value
                with self.assertRaises(gate.GateError):
                    gate.verify_distribution(api, 42)
        for conclusion in ("skipped", "failure", "cancelled", "neutral"):
            self.api.build_jobs[2]["conclusion"] = conclusion
            with self.subTest(conclusion=conclusion), self.assertRaises(gate.GateError):
                gate.verify_distribution(self.api, 42)

    def test_no_missing_or_duplicate_required_job_can_turn_green(self):
        for mutation in (lambda rows: rows.pop(), lambda rows: rows.append(copy.deepcopy(rows[0]))):
            rows = jobs(gate.REQUIRED_JOBS)
            mutation(rows)
            with self.assertRaises(gate.GateError):
                gate.verify_jobs(rows, gate.REQUIRED_JOBS)

    def test_gate_requires_real_named_distribution_and_qa_steps(self):
        for path, names in ((gate.BUILD_PATH, (*gate.REQUIRED_JOBS, "Independent release review")),
                            (gate.QA_PATH, gate.QA_JOBS)):
            actual = named_steps(path)
            self.assertEqual(set(actual), set(names))
            for job, steps in actual.items():
                with self.subTest(job=job):
                    self.assertCountEqual(steps, gate.REQUIRED_STEPS[job])

    def test_even_green_platform_jobs_cannot_skip_a_mandatory_step(self):
        for path in (gate.BUILD_PATH, gate.QA_PATH):
            for name, steps in named_steps(path).items():
                for step in steps:
                    job = {"name": name, "status": "completed", "conclusion": "success", "steps": [
                        {"name": item, "conclusion": "skipped" if item == step else "success"}
                        for item in steps]}
                    with self.subTest(job=name, skipped=step), self.assertRaises(gate.GateError):
                        gate.verify_jobs([job], [name])

    def test_persistent_hold_blocks_and_clearing_it_cannot_fake_native_or_online_proof(self):
        self.api.policy["releaseHold"] = True
        with self.assertRaisesRegex(gate.GateError, "hold is active"):
            gate.load_release_policy(self.api, COMMIT)
        self.api.policy["releaseHold"] = False
        obligations = gate.load_release_policy(self.api, COMMIT)
        with patch.dict(os.environ, {"OCULUM_QA_ONLINE_RECEIPT": ""}):
            with self.assertRaisesRegex(gate.GateError, "No signed staging receipt"):
                gate.verify_additional_evidence(self.api, obligations, self.api.build, COMMIT, 50)
        self.api.policy["requiredEvidence"] = []
        with self.assertRaisesRegex(gate.GateError, "cannot remove mandatory"):
            gate.load_release_policy(self.api, COMMIT)

    def test_native_bootstrap_and_actual_signing_step_cannot_be_skipped(self):
        for job_name, step_name in (("Package Windows folders", "Bootstrap both extracted Windows editions in isolated profiles"),
                                    ("Build Android", "Package Android release")):
            api = FakeGitHub()
            job = next(row for row in api.build_jobs if row["name"] == job_name)
            next(step for step in job["steps"] if step["name"] == step_name)["conclusion"] = "skipped"
            with self.subTest(job=job_name), self.assertRaisesRegex(gate.GateError, "did not actually run"):
                gate.verify_distribution(api, 42)

    def test_non_production_staging_is_mandatory_even_if_a_key_was_provided(self):
        for url in ("", gate.PRODUCTION, STAGING + "/path", "https://example.test", "http://localhost"):
            with patch.dict(os.environ, {"OCULUM_QA_STAGING_URL": url,
                                         "OCULUM_QA_STAGING_PUBLISHABLE_KEY": "sb_publishable_" + "X" * 45}):
                with self.subTest(url=url), self.assertRaises(gate.GateError):
                    gate.staging_config()
        with patch.dict(os.environ, {"OCULUM_QA_STAGING_URL": STAGING,
                                     "OCULUM_QA_STAGING_PUBLISHABLE_KEY": "sb_secret_" + "X" * 45}):
            with self.assertRaises(gate.GateError):
                gate.staging_config()

    def test_online_opt_out_only_for_a_complete_published_baseline_diff(self):
        self.api.policy["requiredEvidence"].remove(gate.ONLINE)
        self.assertIn(gate.ONLINE, gate.load_release_policy(self.api, COMMIT))
        self.api.policy["previousPublishedRunId"] = 41
        self.api.changed = [{"filename": "assets/oculum/sky.webp"}]
        self.assertNotIn(gate.ONLINE, gate.load_release_policy(self.api, COMMIT))
        for changes in ([{"filename": "lib/src/main/oculum_online_attacks.dart"}],
                        [{"filename": "docs/user.md", "previous_filename": "lib/main.dart"}],
                        [{"filename": "docs/change.md"}] * 300):
            self.api.changed = changes
            with self.subTest(count=len(changes)):
                self.assertIn(gate.ONLINE, gate.load_release_policy(self.api, COMMIT))

    def test_only_confirmed_help_bonus_reaching_the_intended_client_counts(self):
        script = """
          const {observe, matchedHelp} = require(process.argv[1]);
          const assert = require('node:assert/strict');
          const project = 'https://staging.invalid';
          async function check({request={}, reply={}, skipAck, noDelivery, spectatorOnly}={}) {
            const clients = ['sender','peer','other'].map(session => ({
              room:'r', rawSession:session, session, sent:new Map(), received:new Map()
            }));
            const send = async (index, type, id, payload) => {
              const client = clients[index];
              const packet = {p_session:client.session, p_room:'r', p_event:type, p_payload:payload};
              await observe(client, project, x => x)({
                url: () => project + '/rest/v1/rpc/oculum_emit_room_event', ok: () => true,
                request: () => ({method: () => 'POST', postDataJSON: () => packet}), json: async () => id
              });
            };
            const read = async (index, event, id, payload) => {
              await observe(clients[index], project, x => x)({
                url: () => project + '/rest/v1/oculum_room_events?room_id=eq.r&id=eq.' + id, ok: () => true,
                request: () => ({method: () => 'GET'}), json: async () => [{event, payload}]
              });
            };
            const common = {id:'help:1', encounterId:'fight', sourceTag:'A', targetTag:'B'};
            const help = {...common, kind:'help', helpBonus:2, ...request};
            const ack = {...common, phase:'help', senderTag:'B', ...reply};
            await send(0, 'combat_help', 'h', help);
            await read(2, 'combat_help', 'h', help);
            if (!spectatorOnly) await read(1, 'combat_help', 'h', help);
            if (!skipAck) await send(1, 'combat_ack', 'a', ack);
            if (!noDelivery) await read(0, 'combat_ack', 'a', ack);
            return matchedHelp(clients, 0);
          }
          (async () => {
            assert.equal((await check()).ack.to, 'sender');
            for (const bad of [{skipAck:true}, {noDelivery:true}, {spectatorOnly:true},
              ...[{helpMode:'reward_receipt'}, {helpMode:'turn_resource'}, {helpMode:'effects'},
                  {kind:'attack'}, {helpBonus:null}, {sourceTag:'B'}].map(request => ({request})),
              ...[{id:'help:2'}, {phase:'reward_support'}, {senderTag:'C'}, {encounterId:'old'},
                  {targetTag:'C',senderTag:'C'}, {sourceTag:'C'}].map(reply => ({reply}))]) {
              assert.equal(await check(bad), undefined, JSON.stringify(bad));
            }
          })().catch(e => {console.error(e); process.exitCode = 1;});
        """
        subprocess.check_call(["node", "-e", script, str(Path(gate.__file__).with_name("qa_oculum_online.cjs"))])

    def sign_fixture(self, *, shared_user=False, skip_ack=False):
        # A throwaway in-memory key signs synthetic test vectors only. No
        # verifier ever sees a private key, and no secret is written to Git.
        with patch.dict(os.environ, {"OCULUM_QA_STAGING_URL": STAGING}):
            binding = gate.online_binding(self.api, self.api.build, COMMIT)
        data = {"binding": binding, "room": "d" * 64,
                "clients": [{"role": "master", "account": "1" * 64, "session": "4" * 64, "interactions": 1},
                            {"role": "coMaster", "account": "2" * 64, "session": "5" * 64, "interactions": 2},
                            {"role": "player", "account": ("2" if shared_user else "3") * 64,
                             "session": "6" * 64, "previousSession": "7" * 64, "interactions": 3}],
                "before": {"eventId": "8" * 64, "from": "4" * 64, "to": ["5" * 64, "7" * 64]},
                "after": {"eventId": "9" * 64, "from": "4" * 64, "to": ["5" * 64, "6" * 64]},
                "help": {"eventId": "a" * 64, "from": "6" * 64, "to": "4" * 64, "match": "b" * 64,
                         "ack": {"eventId": "c" * 64, "from": "4" * 64, "to": "6" * 64, "match": "b" * 64}}}
        if skip_ack:
            del data["help"]["ack"]
        script = """
          const c = require('node:crypto'), body = require('node:fs').readFileSync(0);
          const {publicKey, privateKey} = c.generateKeyPairSync('ed25519');
          console.log(JSON.stringify({key:publicKey.export({format:'der', type:'spki'}).toString('base64'),
            receipt:{body:body.toString('base64'),signature:c.sign(null,body,privateKey).toString('base64')}}));
        """
        result = json.loads(subprocess.check_output(["node", "-e", script], input=json.dumps(data).encode()))
        return {"OCULUM_QA_STAGING_URL": STAGING, "OCULUM_QA_VERIFY_KEY": result["key"],
                "OCULUM_QA_ONLINE_RECEIPT": json.dumps(result["receipt"]), "GITHUB_EVENT_PATH": "",
                "GITHUB_OUTPUT": "", "GITHUB_REPOSITORY": gate.REPOSITORY}

    def test_full_publication_gate_has_a_positive_path_and_rejects_reuse_after_rebuild(self):
        with patch.dict(os.environ, self.sign_fixture()), patch.object(gate, "GitHub", return_value=self.api):
            self.api.manifest["stationDigest"] = gate.station_digest()
            self.api.refresh_archive()
            gate.main(["publication", "--sha", COMMIT, "--source-run-id", "42", "--require-latest"])
            self.api.build["run_attempt"] += 1
            with self.assertRaisesRegex(gate.GateError, "Invalid or stale"):
                gate.main(["publication", "--source-run-id", "42"])

    def test_local_key_and_freshly_signed_receipt_cannot_replace_the_station_selected_in_qa(self):
        with patch.dict(os.environ, self.sign_fixture()):
            self.api.manifest["stationDigest"] = gate.station_digest()
            self.api.refresh_archive()
        with patch.dict(os.environ, self.sign_fixture()), patch.object(gate, "GitHub", return_value=self.api):
            with self.assertRaisesRegex(gate.GateError, "differs from the trusted QA run"):
                gate.main(["publication", "--source-run-id", "42"])

    def test_direct_publish_compares_the_actual_selected_artifacts_with_qa(self):
        selected = list(reversed(self.api.package_rows))
        gate.verify_qa(self.api, COMMIT, 42, selected=selected)
        for mutation in (selected[:-1], [*selected, selected[0]], [{**selected[0], "id": 1234}, *selected[1:]],
                         [{**selected[0], "digest": "sha256:" + "d" * 64}, *selected[1:]]):
            with self.assertRaisesRegex(gate.GateError, "Publication artifacts differ"):
                gate.verify_qa(self.api, COMMIT, 42, selected=mutation)

    def test_signed_duplicate_accounts_tampering_and_missing_live_execution_are_blocked(self):
        malformed = self.sign_fixture()
        receipt = json.loads(malformed["OCULUM_QA_ONLINE_RECEIPT"])
        receipt["signature"] = base64.b64encode(b"0" * 64).decode()
        malformed["OCULUM_QA_ONLINE_RECEIPT"] = json.dumps(receipt)
        for values in (malformed, self.sign_fixture(shared_user=True), self.sign_fixture(skip_ack=True)):
            with patch.dict(os.environ, values), self.assertRaisesRegex(gate.GateError, "Invalid or stale"):
                gate.verify_additional_evidence(self.api, {gate.ONLINE}, self.api.build, COMMIT, 50)
        self.api.qa_jobs[0]["steps"][-1]["conclusion"] = "skipped"
        with self.assertRaisesRegex(gate.GateError, "regression is missing"):
            gate.verify_additional_evidence(self.api, {gate.ONLINE}, self.api.build, COMMIT, 50)

    def test_old_build_cannot_bypass_a_new_hold_on_main(self):
        self.api.current_commit = "b" * 40
        self.api.current_policy = {**self.api.policy, "releaseHold": True}
        with self.assertRaisesRegex(gate.GateError, "hold is active"):
            gate.load_release_policy(self.api, COMMIT)

    def test_qa_can_run_while_review_is_red_but_not_while_any_test_or_package_fails(self):
        self.api.build["conclusion"] = "failure"
        self.api.build_jobs[-1]["conclusion"] = "failure"
        gate.verify_distribution(self.api, 42, qa_source=True)
        self.api.build_jobs[0]["conclusion"] = "failure"
        with self.assertRaises(gate.GateError):
            gate.verify_distribution(self.api, 42, qa_source=True)

    def test_missing_spoofed_stale_skipped_or_rate_limited_coderabbit_never_passes(self):
        mutations = (
            lambda api: api.checks.clear(),
            lambda api: api.checks[0]["app"].update(slug="github-actions"),
            lambda api: api.checks[0].update(head_sha="b" * 40),
            lambda api: api.checks[0].update(conclusion="neutral"),
            lambda api: api.checks[0].update(output={"title": "Review skipped"}),
            lambda api: api.checks[0].update(output={"title": "Rate limit reached; review completed"}),
            lambda api: api.checks[0].update(output={"title": "Unknown outcome"}),
        )
        for mutation in mutations:
            api = FakeGitHub()
            mutation(api)
            with self.subTest(mutation=mutation), self.assertRaises(gate.GateError):
                gate.verify_review(api, COMMIT)

    def test_a_new_failed_review_cannot_fall_back_to_the_previous_green_review(self):
        self.api.checks.append({**self.api.checks[0], "id": 81, "conclusion": "failure"})
        with self.assertRaises(gate.GateError):
            gate.verify_review(self.api, COMMIT)

    def test_merge_requires_identical_tree_and_real_bot_status_on_reviewed_head(self):
        reviewed = "b" * 40
        self.api.pulls[0].update(merged_at="2026-12-01", merge_commit_sha=COMMIT, head={"sha": reviewed})
        self.api.trees = {COMMIT: "1" * 40, reviewed: "1" * 40}
        self.api.checks.clear()
        original = self.api.pages
        status = {"id": 13, "context": "CodeRabbit", "state": "success", "description": "Review completed",
                  "creator": {"login": "coderabbitai[bot]", "type": "Bot"}}
        self.api.pages = lambda suffix, key=None: [status] if suffix == f"commits/{reviewed}/statuses" else original(suffix, key)
        self.assertEqual(gate.verify_review(self.api, COMMIT), 13)
        self.api.trees[COMMIT] = "2" * 40
        with self.assertRaisesRegex(gate.GateError, "changed the reviewed source"):
            gate.verify_review(self.api, COMMIT)
        self.api.trees[COMMIT] = self.api.trees[reviewed]
        status["creator"]["type"] = "User"
        with self.assertRaisesRegex(gate.GateError, "review of the merged tree is missing"):
            gate.verify_review(self.api, COMMIT)

    def test_unresolved_coderabbit_findings_block_and_resolved_findings_allow(self):
        self.api.threads = [{"isResolved": False, "comments": {"nodes": [{"author": {"login": "coderabbitai"}}],
                            "pageInfo": {"hasNextPage": False}}}]
        with self.assertRaisesRegex(gate.GateError, "Unresolved CodeRabbit"):
            gate.verify_review(self.api, COMMIT)
        self.api.threads[0]["isResolved"] = True
        self.assertEqual(gate.verify_review(self.api, COMMIT), 80)

    def test_requested_changes_block_even_when_no_inline_thread_remains(self):
        self.api.reviews = [{"id": 90, "user": {"login": "coderabbitai[bot]"}, "state": "CHANGES_REQUESTED"}]
        with self.assertRaisesRegex(gate.GateError, "requests changes"):
            gate.verify_review(self.api, COMMIT)

    def test_new_comments_do_not_resolve_outstanding_change_requests(self):
        bot = {"login": "coderabbitai[bot]"}
        self.api.reviews = [{"id": 91, "user": bot, "state": "COMMENTED"},
                            {"id": 90, "user": bot, "state": "CHANGES_REQUESTED"}]
        with self.assertRaisesRegex(gate.GateError, "requests changes"):
            gate.verify_review(self.api, COMMIT)
        self.api.reviews.append({"id": 92, "user": bot, "state": "APPROVED"})
        self.assertEqual(gate.verify_review(self.api, COMMIT), 80)

    def test_green_job_with_skipped_mandatory_test_step_is_not_evidence(self):
        self.api.qa_jobs[0]["steps"][0]["conclusion"] = "skipped"
        with self.assertRaisesRegex(gate.GateError, "did not actually run"):
            gate.verify_qa(self.api, COMMIT, 42)

    def test_no_qa_missing_job_or_failed_newer_qa_are_blocked(self):
        self.api.qa_runs.clear()
        with self.assertRaises(gate.GateError):
            gate.verify_qa(self.api, COMMIT, 42)
        self.api.qa_runs = [run(50, gate.QA_PATH), {**run(51, gate.QA_PATH), "conclusion": "failure"}]
        with self.assertRaises(gate.GateError):
            gate.verify_qa(self.api, COMMIT, 42)
        self.api.qa_runs.pop()
        self.api.qa_jobs[0]["conclusion"] = "skipped"
        with self.assertRaises(gate.GateError):
            gate.verify_qa(self.api, COMMIT, 42)

    def test_digest_mismatch_and_wrong_sha_or_run_are_blocked_even_with_passed_json(self):
        for field, value in (("sourceCommit", "b" * 40), ("sourceRunId", 43), ("qaRunId", 51), ("qaRunAttempt", 2)):
            api = FakeGitHub()
            api.manifest[field] = value
            api.refresh_archive()
            with self.subTest(field=field), self.assertRaises(gate.GateError):
                gate.verify_qa(api, COMMIT, 42)
        self.api.qa_artifact["digest"] = "sha256:" + "c" * 64
        with self.assertRaisesRegex(gate.GateError, "digest mismatch"):
            gate.verify_qa(self.api, COMMIT, 42)

    def test_changed_binary_artifact_for_same_commit_requires_new_qa(self):
        self.api.package_artifacts[0]["id"] += 1000
        with self.assertRaisesRegex(gate.GateError, "exact immutable package"):
            gate.verify_qa(self.api, COMMIT, 42)

    def test_modified_capture_missing_tablet_and_fake_png_are_blocked(self):
        for mutation in (
            lambda report, files: report["viewports"].pop(1),
            lambda report, files: report.update(errors=["pageerror"]),
            lambda report, files: report["viewports"][0]["checks"][0].update(result="failed"),
            lambda report, files: report["viewports"][0]["checks"].pop(),
            lambda report, files: files.update({"browser/phone.png": b"placeholder"}),
            lambda report, files: files.pop("browser/desktop-vtt-board.png"),
            lambda report, files: files.pop("browser/desktop-fight-started.png"),
            lambda report, files: files.update({"browser/tablet-sheet.png": files["browser/phone.png"]}),
            lambda report, files: report["viewports"][2].update(width=1440),
        ):
            _, files, _ = bundle()
            report = json.loads(files["browser/report.json"])
            mutation(report, files)
            with self.subTest(mutation=mutation), self.assertRaises(gate.GateError):
                gate.validate_browser(report, files, COMMIT)

    def test_zip_path_traversal_duplicate_and_bombs_are_rejected_without_extracting(self):
        for name in ("../manifest.json", "/manifest.json", "C:/manifest.json", "a\\manifest.json"):
            buffer = io.BytesIO()
            with zipfile.ZipFile(buffer, "w") as archive:
                archive.writestr(name, b"{}")
            with self.subTest(name=name), self.assertRaises(gate.GateError):
                gate.read_bundle(buffer.getvalue())
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
            info = zipfile.ZipInfo("symlink")
            info.create_system = 3
            info.external_attr = 0o120777 << 16
            archive.writestr(info, b"../../target")
        with self.assertRaises(gate.GateError):
            gate.read_bundle(buffer.getvalue())
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr("oversize.log", b"x" * (gate.MAX_FILE_BYTES + 1))
        with self.assertRaises(gate.GateError):
            gate.read_bundle(buffer.getvalue())

    def test_test_logs_cannot_be_empty_skipped_failed_or_truncated(self):
        self.assertEqual(gate.verify_flutter_log(machine_log()), 1)
        for log in (b"Everything passed", b'{"type":"done","success":true}',
                    machine_log().replace(b'"skipped": false', b'"skipped": true'),
                    machine_log().replace(b'"result": "success"', b'"result": "failure"'),
                    machine_log().splitlines()[0]):
            with self.subTest(log=log), self.assertRaises(gate.GateError):
                gate.verify_flutter_log(log)

    def test_fake_png_header_with_no_real_pixel_data_is_rejected(self):
        with self.assertRaises(gate.GateError):
            gate.verify_png(png(390, 844)[:33] + bytes(200), 390, 844)
        damaged = bytearray(png(390, 844))
        damaged[-20] ^= 1
        with self.assertRaises(gate.GateError):
            gate.verify_png(bytes(damaged), 390, 844)

    def test_manually_requested_run_cannot_override_a_workflow_run_trigger(self):
        from tempfile import TemporaryDirectory
        with TemporaryDirectory() as directory:
            event_path = Path(directory) / "event.json"
            event_path.write_text(json.dumps({"workflow_run": self.api.build}), encoding="utf-8")
            with patch.dict(os.environ, {"GITHUB_EVENT_PATH": str(event_path)}):
                with self.assertRaisesRegex(gate.GateError, "override"):
                    gate.select_source(self.api, 43)
                self.assertEqual(gate.select_source(self.api)[1], COMMIT)
                qa = dict(self.api.qa_runs[0], event="workflow_run", display_title=f"Release QA {COMMIT} build 42")
                event_path.write_text(json.dumps({"workflow_run": qa}), encoding="utf-8")
                self.assertEqual(gate.select_source(self.api)[0]["id"], 42)
                with self.assertRaisesRegex(gate.GateError, "override"):
                    gate.select_source(self.api, 43)
                qa["display_title"] = f"Release QA {COMMIT}"
                event_path.write_text(json.dumps({"workflow_run": qa}), encoding="utf-8")
                with self.assertRaisesRegex(gate.GateError, "Missing QA source build ID"):
                    gate.select_source(self.api)


if __name__ == "__main__":
    unittest.main()
