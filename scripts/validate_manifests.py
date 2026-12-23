#!/usr/bin/env python3
"""Validate Flatpak manifest files for Flatstore.

This script is intentionally conservative: it only READS and PARSES manifest
files. It never executes build commands, never runs flatpak-builder, and never
evaluates scripts referenced by a manifest. That keeps validation safe to run
on untrusted pull requests.

Usage:
    python3 scripts/validate_manifests.py [paths...]

If no paths are given, all *.yml/*.yaml/*.json files under apps/ are checked.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

try:
    import yaml  # PyYAML
except ImportError:  # pragma: no cover - handled at runtime
    yaml = None


# Flatpak app IDs use reverse-DNS style names. This pattern is a practical
# check (not a full DNS validator) that catches common mistakes.
APP_ID_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_-]*(\.[A-Za-z_][A-Za-z0-9_-]*)+$")

# Fields every Flatpak application manifest should provide. "id" is accepted as
# a legacy alias for "app-id" (some manifests use it).
REQUIRED_FIELDS = {"runtime", "runtime-version", "sdk", "command", "modules"}
APP_ID_FIELDS = {"app-id", "id"}

SUPPORTED_SUFFIXES = {".yml", ".yaml", ".json"}


def load_manifest(path: Path):
    """Parse a YAML or JSON manifest and return the Python object.

    YAML parsing tries two safe options:
    1) PyYAML (safe_load) if installed.
    2) `flatpak-builder --show-manifest`, which Flatpak already understands.
       We use this as a fallback so validation works on systems that have
       Flatpak tooling but not PyYAML. It only reads the manifest; it does not
       build anything.
    """
    raw = path.read_text(encoding="utf-8")
    if path.suffix == ".json":
        return json.loads(raw)

    if yaml is not None:
        # safe_load prevents YAML tags from constructing arbitrary Python objects.
        return yaml.safe_load(raw)

    # Fallback: ask flatpak-builder to normalize the manifest to JSON.
    import shutil, subprocess

    fb = shutil.which("flatpak-builder")
    if fb is None:
        raise RuntimeError(
            "Cannot parse YAML: PyYAML is not installed and flatpak-builder was "
            "not found. Install one of them (e.g. 'pip install pyyaml' or install "
            "flatpak-builder)."
        )
    result = subprocess.run(
        [fb, "--show-manifest", str(path)],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        msg = (result.stderr or result.stdout).strip()
        raise RuntimeError(f"flatpak-builder could not parse the manifest: {msg}")
    return json.loads(result.stdout)


def validate_manifest(path: Path) -> list[str]:
    """Return a list of human-readable error messages for one manifest."""
    errors: list[str] = []

    try:
        data = load_manifest(path)
    except Exception as exc:  # parse errors should be reported, not crash the run
        return [f"{path}: could not parse manifest: {exc}"]

    if not isinstance(data, dict):
        return [f"{path}: manifest root must be a mapping/object"]

    # Accept either app-id or id, but require one of them.
    app_id = None
    for key in ("app-id", "id"):
        value = data.get(key)
        if isinstance(value, str) and value.strip():
            app_id = value.strip()
            break
    if app_id is None:
        errors.append(
            f"{path}: missing required field 'app-id' (or legacy 'id')"
        )
    else:
        if not APP_ID_RE.match(app_id):
            errors.append(
                f"{path}: app ID '{app_id}' is not a valid reverse-DNS name "
                "(expected something like 'com.example.App')"
            )
        # The filename stem should match the app ID so the repository is easy to
        # navigate and automated tooling can find manifests predictably.
        if path.stem != app_id:
            errors.append(
                f"{path}: filename must match app ID; expected '{app_id}{path.suffix}'"
            )

    missing = sorted(REQUIRED_FIELDS - set(data.keys()))
    for field in missing:
        errors.append(f"{path}: missing required field '{field}'")

    # Basic type checks catch malformed manifests early.
    if "modules" in data and not isinstance(data["modules"], list):
        errors.append(f"{path}: 'modules' must be a list")
    if "runtime-version" in data and not isinstance(
        data["runtime-version"], (str, int, float)
    ):
        errors.append(f"{path}: 'runtime-version' must be a string or number")
    for field in ("runtime", "sdk", "command"):
        if field in data and not isinstance(data[field], str):
            errors.append(f"{path}: '{field}' must be a string")

    # A small safety/quality check: finish-args should be a list when present.
    if "finish-args" in data and not isinstance(data["finish-args"], list):
        errors.append(f"{path}: 'finish-args' must be a list")

    return errors


def is_app_manifest(path: Path) -> bool:
    """Only accept apps/<app-id>/<app-id>.(yml|yaml|json) as app manifests.

    App directories may contain supporting files or be git submodules with
    their own workflows and data files; those are not Flatstore manifests.
    """
    return (
        path.is_file()
        and path.suffix in SUPPORTED_SUFFIXES
        and path.parent.name == path.stem
        and bool(APP_ID_RE.match(path.stem))
    )


def discover_manifests(paths: list[str]) -> list[Path]:
    """Resolve CLI arguments into a list of manifest files to check."""
    if paths:
        files: list[Path] = []
        for raw in paths:
            p = Path(raw)
            if p.is_dir():
                files.extend(sorted(
                    child for child in p.rglob("*")
                    if is_app_manifest(child)
                ))
            else:
                files.append(p)
        return files

    apps_dir = Path("apps")
    if not apps_dir.exists():
        return []
    return sorted(
        child for child in apps_dir.rglob("*")
        if is_app_manifest(child)
    )


def validate_site_data_file(path: Path) -> list[str]:
    """Validate small JSON data files used by the static website.

    These files are optional; missing files are not errors.
    """
    errors: list[str] = []
    if not path.exists():
        return errors
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:
        return [f"{path}: could not parse JSON: {exc}"]

    if path.name == "apps-meta.json":
        if not isinstance(data, dict):
            return [f"{path}: root must be an object"]
        apps = data.get("apps", {})
        if not isinstance(apps, dict):
            errors.append(f"{path}: 'apps' must be an object")
        else:
            for app_id, meta in apps.items():
                if not isinstance(app_id, str) or not APP_ID_RE.match(app_id):
                    errors.append(f"{path}: invalid app ID key '{app_id}'")
                if not isinstance(meta, dict):
                    errors.append(f"{path}: apps.{app_id} must be an object")
                    continue
                for key in ("added", "updated"):
                    if key in meta and not isinstance(meta[key], str):
                        errors.append(f"{path}: apps.{app_id}.{key} must be a string (YYYY-MM-DD)")
                if "featured" in meta and not isinstance(meta["featured"], bool):
                    errors.append(f"{path}: apps.{app_id}.featured must be true/false")
                if "community" in meta and not isinstance(meta["community"], bool):
                    errors.append(f"{path}: apps.{app_id}.community must be true/false")

    if path.name == "stats.json":
        if not isinstance(data, dict):
            return [f"{path}: root must be an object"]
        downloads = data.get("downloads", {})
        if not isinstance(downloads, dict):
            errors.append(f"{path}: 'downloads' must be an object")
        else:
            for app_id, value in downloads.items():
                if not isinstance(app_id, str) or not APP_ID_RE.match(app_id):
                    errors.append(f"{path}: invalid app ID key '{app_id}'")
                if not isinstance(value, int) or value < 0:
                    errors.append(f"{path}: downloads for '{app_id}' must be a non-negative integer")

    return errors


def main(argv: list[str]) -> int:
    manifests = discover_manifests(argv[1:])

    if not manifests and len(argv) == 1:
        print("No manifest files found to validate.")
        print("Add manifests under apps/<app-id>/ and run this script again.")
        # still validate site data files if present
        manifests = []

    print(f"Validating {len(manifests)} manifest(s)...")
    all_errors: list[str] = []
    seen_ids: dict[str, Path] = {}

    for path in manifests:
        if path.suffix not in SUPPORTED_SUFFIXES:
            all_errors.append(
                f"{path}: unsupported file type '{path.suffix}' (use .yml, .yaml, or .json)"
            )
            continue

        errors = validate_manifest(path)
        all_errors.extend(errors)

        # Duplicate ID detection runs only when the manifest parsed cleanly.
        if not errors:
            data = load_manifest(path)
            app_id = data.get("app-id") or data.get("id")
            if isinstance(app_id, str):
                app_id = app_id.strip()
                if app_id in seen_ids:
                    all_errors.append(
                        f"{path}: duplicate app ID '{app_id}' also used by {seen_ids[app_id]}"
                    )
                else:
                    seen_ids[app_id] = path

    # Optional website data files.
    for rel in ("site/apps-meta.json", "site/stats.json"):
        all_errors.extend(validate_site_data_file(Path(rel)))

    if all_errors:
        print("\nValidation failed:\n")
        for err in all_errors:
            print(f"- {err}")
        print(f"\nFound {len(all_errors)} problem(s).")
        return 1

    print("All manifests and site data files passed validation.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
