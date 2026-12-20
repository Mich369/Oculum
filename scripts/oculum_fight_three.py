#!/usr/bin/env python3
"""Verify the Flutter Fight with three synthetic clients, using only local JSON."""
import argparse
import collections
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ROLES = ("master", "alpha", "beta")
TESTS = Path("test/support/fight_three")
OUTPUT = ROOT / "build" / "fight_three"
FILES = [
    "lib/src/main/oculum_eiva.dart",
    "lib/src/main/oculum_quick_turn.dart",
    "lib/src/main/oculum_online_attacks.dart",
    "lib/src/main/oculum_online_permissions.dart",
    "lib/src/main/oculum_fight_teams.dart",
    "lib/src/main/oculum_realtime_integration.dart",
    "lib/fight/stage.dart",
    "lib/fight/field_editor.dart",
    "lib/fight/settings.dart",
    "lib/services/oculum_realtime_service.dart",
    "lib/src/main/oculum_eiva_escape.dart",
    "lib/src/main/oculum_escape.dart",
    "scripts/oculum_fight_three.py",
    *(str(TESTS / f"{who}.dart") for who in ROLES),
    str(TESTS / "scenario.dart"),
]


def verify(folder, case):
    """Cross-check the three UI traces against the immutable outbound packets."""
    def read(name):
        return json.loads((folder / name).read_text(encoding="utf-8"))

    traces = {}
    for who in ROLES:
        rows = (folder / f"{who}.jsonl").read_text(encoding="utf-8").splitlines()
        traces[who] = {row["step"]: row for row in map(json.loads, rows)}
    processes = {who: traces[who]["ready"]["pid"] for who in ROLES}
    if len(set(processes.values())) != 3:
        raise ValueError("Expected three different Flutter processes")
    inks = [read(f"paint-{who}.json") for who in ROLES]
    packets = [read(p.name) for p in sorted(folder.glob("wire-*.json"))]
    body = json.dumps(packets)
    for name in ("scope", "key", "value"):
        if len({ink[name] for ink in inks}) != 3:
            raise ValueError("Personal preferences collided")
        if any(str(ink[name]) in body for ink in inks):
            raise ValueError("A personal palette entry entered an outbound packet")

    end = {"timer": "expiry", "attack": "afterAttack", "escape": "afterEscape"}[case]
    for role, log in traces.items():
        color = log["paint"]["argb"]
        if not log["startup"]["complete"] or log["paint"]["outbound"] != 0:
            raise ValueError(f"{role} was not ready or shared the palette")
        if color != log["rename"]["color"] or color != log[end]["color"]:
            raise ValueError(f"{role} lost the personal palette")
        if log["rename"]["team"] != "Figli della Marea":
            raise ValueError(f"{role} missed a global name change")
        if log["newTurn"]["guard"] != int(role == "alpha"):
            raise ValueError("Unexpected parry indicator")
        if log["newTurn"]["turn"] != traces["beta"]["ready"]["tag"]:
            raise ValueError("Wrong incoming turn owner")
    sends = [p["payload"] for p in packets if p["event"] == "combat_help"]
    intents = collections.Counter(p.get("intent") for p in sends)
    if intents["pass"] != 1 or traces["master"]["replay"]["revision"] != 1:
        raise ValueError("Duplicate pass")
    if case == "attack":
        marks = [p["guard"] for p in sends if p.get("intent") == "guard"]
        if not 1 <= len(marks) <= 6 or set(marks) != {"synthetic-01:1:0"}:
            raise ValueError("Guard retries must refer to one marker")
        if traces["master"]["receipts"]["retried"] != len(marks) - 1:
            raise ValueError("A retry was not delivered to the Master")
        if traces["alpha"]["parryDraft"]["spentBeforeHit"] != 0:
            raise ValueError("The draft already spent a parry")
    if case == "escape":
        events = [p["payload"] for p in packets
                  if p["event"] == "combat_scout" and p["payload"].get("escapeEvent")]
        stages = {e["stage"]: e for e in events}
        counts = collections.Counter(e["stage"] for e in events)
        offers = [e for e in events if e["stage"] == "offer"]
        if len(offers) < 3 or any(e.get(k) != v for e in offers for k, v in offers[0].items()):
            raise ValueError("A retried offer changed its roll, targets or receipt")
        if counts != {"offer": len(offers), "notice": 2, "answer": 1, "result": 1}:
            raise ValueError("Missing or repeated escape event")
        if any(p["event"] in ("combat_attack", "combat_defense") for p in packets):
            raise ValueError("Flight replayed as an attack or defense")
        offer, notice, answer, result = (stages[k] for k in ("offer", "notice", "answer", "result"))
        host = traces["master"]["ready"]["tag"]
        if (notice["id"] != offer["id"] or answer["escapeId"] != offer["id"]
                or result["escapeId"] != offer["id"] or result["success"] is not True
                or notice["senderTag"] != host or result["senderTag"] != host
                or result["passengerTag"] != offer["passengerTag"]):
            raise ValueError("Unrelated flight, passenger or ruling")
        for payload, who, resource in ((offer, "beta", "azione"), (answer, "alpha", "reazione")):
            tag = traces[who]["ready"]["tag"]
            spend, = payload["turnResourceSpends"]
            if (payload["senderTag"] != tag or spend["sheetTag"] != tag
                    or spend["resource"] != resource):
                raise ValueError(f"{who} charged the wrong resource")
        for role, log in traces.items():
            state = log[end]
            if (state["turn"] != host or state["rev"] != 2 or state["sheet"] != (role == "beta")):
                raise ValueError(f"{role} has stale turn or navigation")
    report = {
        "scenario": end,
        "processes": processes,
        "outbound": collections.Counter(p["event"] for p in packets),
        "intents": intents,
        "colors": {who: traces[who]["paint"]["pair"] for who in ROLES},
        "team": traces["master"]["rename"]["team"],
        "final": {who: traces[who][end] for who in ROLES},
    }
    text = json.dumps(report, indent=2, ensure_ascii=False)
    (folder / "check.json").write_text(text + "\n", encoding="utf-8")
    print(text, flush=True)


def run(case, args, font):
    OUTPUT.mkdir(exist_ok=True, parents=True)
    folder = Path(tempfile.mkdtemp(dir=OUTPUT, prefix=f"{case}-"))
    temporary = folder / "tmp"
    temporary.mkdir()
    print(folder, flush=True)
    checksums = []
    for path in FILES:
        digest = hashlib.sha256((ROOT / path).read_bytes()).hexdigest()
        checksums.append(f"{digest}  {path}")
    (folder / "sources.txt").write_text("\n".join(checksums) + "\n", encoding="utf-8")
    env = dict(os.environ, OCULUM_MATRIX=str(folder),
               OCULUM_MATRIX_ATTACK=str(int(case == "attack")),
               OCULUM_MATRIX_ESCAPE=str(int(case == "escape")),
               OCULUM_MATRIX_FONT=str(font),
               TMPDIR=str(temporary), TMP=str(temporary), TEMP=str(temporary),
               FLUTTER_SUPPRESS_ANALYTICS="true", DART_SUPPRESS_ANALYTICS="true")
    cmd = [shutil.which("flutter") or "flutter", "test", "--no-pub",
           "--reporter", "expanded", "--concurrency=3"]
    if args.no_test_assets:
        cmd.append("--no-test-assets")
    cmd.extend(str(TESTS / f"{who}.dart") for who in ROLES)
    log = folder / "run.log"
    with log.open("wb") as out:
        result = subprocess.run(cmd, cwd=ROOT, env=env, stdout=out,
                                stderr=subprocess.STDOUT, check=False)
    if result.returncode:
        print(log.read_text(encoding="utf-8", errors="replace")[-6000:])
        raise SystemExit(result.returncode)
    verify(folder, case)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--case", choices=("timer", "attack", "escape", "both", "all"),
                        default="both", help="both = timer and attack, all also runs escape")
    parser.add_argument("--font", type=Path,
                        default=ROOT / "assets/fonts/Poppins-Regular.ttf",
                        help="Existing local TrueType font used by the synthetic sheet")
    parser.add_argument("--no-test-assets", action="store_true",
                        help="Reuse a previously built Flutter asset manifest and shaders")
    args = parser.parse_args()
    font = args.font.resolve()
    if not font.is_file():
        parser.error("Choose an existing local TrueType font with --font")
    if args.no_test_assets:
        for path in ("AssetManifest.bin", "shaders/ink_sparkle.frag"):
            if not (ROOT / "build/unit_test_assets" / path).is_file():
                parser.error(f"Missing test asset {path}. Run without --no-test-assets first.")
    for case in ("timer", "attack", "escape"):
        if args.case in (case, "all") or (args.case == "both" and case != "escape"):
            run(case, args, font)


if __name__ == "__main__":
    main()
