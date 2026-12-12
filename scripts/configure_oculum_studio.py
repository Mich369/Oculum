"""Verify or enable the Oculum Studio plugin in the current repository only."""

import argparse
import json
import os
from pathlib import Path
import tomllib


ROOT = Path(__file__).resolve().parents[1]
NAME = "oculum-development-studio"
MARKETPLACE = "oculum-local"
SELECTOR = f"{NAME}@{MARKETPLACE}"
CATALOG = {
    "name": MARKETPLACE,
    "interface": {"displayName": "Oculum normale"},
    "plugins": [{
        "name": NAME,
        "source": {"source": "local", "path": f"./plugins/{NAME}"},
        "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"},
        "category": "Productivity",
    }],
}


def check_path(path: Path):
    if path.resolve() != path or path.is_symlink() or (path.exists() and path.stat().st_nlink != 1):
        raise ValueError("An installation path is aliased. Existing files are preserved.")


def configure(root: Path, *, apply: bool = False) -> dict:
    """Create missing files and append missing settings. Preserve every existing entry."""
    if not apply:
        return _configure(root, apply=False)
    # Keep one stable project-local lock file. Removing it after use could
    # split waiting writers across two different files. Closing releases the
    # OS lock, including if setup fails before the append.
    lock = root / ".codex/.oculum-development-studio.lock"
    check_path(lock)
    lock.parent.mkdir(parents=True, exist_ok=True)
    with lock.open("a+b") as guard:
        if os.name == "nt":
            import msvcrt
            guard.seek(0)
            msvcrt.locking(guard.fileno(), msvcrt.LK_LOCK, 1)
        else:
            import fcntl
            fcntl.flock(guard, fcntl.LOCK_EX)
        return _configure(root, apply=True)


def _configure(root: Path, *, apply: bool) -> dict:
    manifest = root / "plugins" / NAME / "plugin.json"
    marketplace = root / ".agents/plugins/marketplace.json"
    config = root / ".codex/config.toml"
    for path in (manifest, marketplace, config):
        check_path(path)
    if json.loads(manifest.read_text(encoding="utf-8"))["name"] != NAME:
        raise ValueError("Unexpected plugin identity")
    if marketplace.exists():
        existing = json.loads(marketplace.read_text(encoding="utf-8-sig"))
        entries = [item for item in existing.get("plugins", []) if item.get("name") == NAME]
        if existing.get("name") != MARKETPLACE or entries != CATALOG["plugins"]:
            raise ValueError("Existing marketplace differs. Preserve and inspect it before integration.")
    before = config.read_bytes() if config.exists() else b""
    settings = tomllib.loads(before.decode("utf-8-sig"))
    plugin = settings.get("plugins", {}).get(SELECTOR)
    if plugin is not None and plugin.get("enabled") is not True:
        raise ValueError("Existing project plugin policy is preserved.")
    source = settings.get("marketplaces", {}).get(MARKETPLACE)
    if source is not None and (source.get("source_type") != "local" or
                               Path(source.get("source", "")) != root):
        raise ValueError("Existing project marketplace points elsewhere. Preserve it for review.")
    needs_catalog = not marketplace.exists()
    addition = b""
    if source is None:
        # Explicit source lets the CLI discover the same marketplace as the desktop client.
        addition += (f'\n[marketplaces."{MARKETPLACE}"]\nsource_type = "local"\n'
                     f'source = {json.dumps(root.as_posix())}\n').encode()
    if plugin is None:
        addition += f'\n[plugins."{SELECTOR}"]\nenabled = true\n'.encode()
    if addition:
        try:
            tomllib.loads((before + addition).decode("utf-8-sig"))
        except tomllib.TOMLDecodeError:
            raise ValueError(
                'Project preferences preserved. Convert inline plugins or marketplaces to '
                'regular TOML tables such as [plugins."other@local"] or [marketplaces."other"], '
                'keeping their settings, then retry.'
            ) from None
    if apply and needs_catalog:
        marketplace.parent.mkdir(parents=True, exist_ok=True)
        with marketplace.open("x", encoding="utf-8", newline="\n") as out:
            out.write(json.dumps(CATALOG, ensure_ascii=False, indent=2) + "\n")
    if apply and addition:
        config.parent.mkdir(parents=True, exist_ok=True)
        with config.open("a+b") as out:
            out.seek(0)
            if out.read() != before:
                raise ValueError("Project configuration changed during setup. Rerun verification.")
            out.write(addition)
    return {"plugin": SELECTOR, "projectOnly": True, "applied": apply,
            "catalogAddition": needs_catalog, "configurationAddition": bool(addition),
            "registered": apply or not (needs_catalog or addition)}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="Enable only this repo's plugin")
    options = parser.parse_args()
    if ROOT != Path(r"C:\Oculum App\oculum") or not (ROOT / ".git").exists():
        parser.error("Use the Oculum normale checkout")
    print(json.dumps(configure(ROOT, apply=options.apply)))
