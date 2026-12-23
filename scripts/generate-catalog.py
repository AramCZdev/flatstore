#!/usr/bin/env python3
"""Generate the static Flatstore website catalog from the OSTree AppStream branch.

This script is part of the trusted publish process. It READS the signed AppStream
branch and reviewed manifests. It does not build apps and does not execute build
commands.

Outputs (under site/):
  catalog.json                  searchable app catalog for the static website
  metadata/<app-id>.appdata.xml AppStream XML shown by the website
  icons/<size>/<app-id>.png     cached app icons copied from OSTree

Usage:
  python3 scripts/generate-catalog.py
"""

from __future__ import annotations

import copy
import gzip
import html
import json
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path

# load_manifest uses PyYAML when available and otherwise asks flatpak-builder to
# parse the manifest to JSON. Either way it only reads data.
from validate_manifests import load_manifest

REPO_DIR = Path("repo")
SITE_DIR = Path("site")
APPSTREAM_REF = "appstream/x86_64"
APPSTREAM_PATH = "/appstream.xml.gz"

# Only these HTML tags are allowed in generated description fragments.
# AppStream descriptions are trusted reviewed data, but a small allowlist keeps
# a malformed submission from injecting scripts into the static website.
ALLOWED_TAGS = {"p", "ul", "ol", "li", "em", "strong", "code"}

# Flatstore applies a conservative default age estimate when an app's AppStream
# metadata has no OARS content descriptors. This guarantees every app listed on
# the website has age guidance; the UI labels it as a Flatstore default rather
# than pretending the publisher supplied OARS data.
DEFAULT_AGE_ESTIMATE = "12+"

PERMISSION_DESCRIPTIONS = {
    "--share=ipc": "Access to inter-process communication (IPC).",
    "--socket=x11": "Access to the X11 display server.",
    "--socket=fallback-x11": "Access to X11 when Wayland is not available.",
    "--socket=wayland": "Access to the Wayland display server.",
    "--socket=pulseaudio": "Access to audio through PulseAudio.",
    "--device=dri": "Direct access to graphics/DRI devices.",
    "--network": "Network access.",
}


def describe_permission(flag: str) -> str:
    """Turn a Flatpak finish-args flag into plain language."""
    if flag in PERMISSION_DESCRIPTIONS:
        return PERMISSION_DESCRIPTIONS[flag]

    if flag.startswith("--socket="):
        name = flag.split("=", 1)[1]
        return f"Access to the {name} session socket."
    if flag.startswith("--share="):
        name = flag.split("=", 1)[1]
        return f"Shares the host {name} namespace with the sandbox."
    if flag.startswith("--device="):
        name = flag.split("=", 1)[1]
        return f"Access to the host {name} device subsystem."
    if flag.startswith("--filesystem="):
        path = flag.split("=", 1)[1]
        return f"Access to the filesystem path: {path}."
    if flag.startswith("--persistent="):
        name = flag.split("=", 1)[1]
        return f"Persistent private storage named {name}."
    if flag.startswith("--env="):
        name = flag.split("=", 1)[1]
        return f"Reads or overrides the environment variable {name}."

    return f"Requests an additional Flatpak permission: {flag}"


def read_appstream_xml(repo_dir: Path) -> bytes:
    """Read and decompress appstream.xml.gz from the OSTree AppStream branch."""
    result = subprocess.run(
        ["ostree", f"--repo={repo_dir}", "cat", APPSTREAM_REF, APPSTREAM_PATH],
        check=False,
        capture_output=True,
    )
    if result.returncode != 0:
        message = (result.stderr or result.stdout).decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"could not read AppStream metadata from OSTree: {message}")
    return gzip.decompress(result.stdout)


def render_children(element: ET.Element | None) -> str:
    """Render safe HTML from an AppStream XML element's children."""
    if element is None:
        return ""

    parts: list[str] = []
    if element.text:
        parts.append(html.escape(element.text))

    for child in element:
        parts.append(render_node(child))
        if child.tail:
            parts.append(html.escape(child.tail))

    return "".join(parts)


def render_node(element: ET.Element) -> str:
    """Render one XML node using a small allowlist of safe HTML tags."""
    inner = render_children(element)
    tag = element.tag

    if tag == "br":
        return "<br>"

    if tag in ALLOWED_TAGS:
        return f"<{tag}>{inner}</{tag}>"

    if tag == "a":
        href = element.attrib.get("href", "")
        if not (href.startswith("https://") or href.startswith("http://")):
            return inner
        safe_href = html.escape(href, quote=True)
        return f'<a href="{safe_href}" rel="noopener noreferrer">{inner}</a>'

    # Unknown tags are flattened to their text, never emitted as HTML.
    return inner


def copy_ostree_asset(repo_dir: Path, source_path: str, destination: Path) -> bool:
    """Copy one file from the AppStream branch into site/ if it exists."""
    result = subprocess.run(
        ["ostree", f"--repo={repo_dir}", "cat", APPSTREAM_REF, source_path],
        check=False,
        capture_output=True,
    )
    if result.returncode != 0:
        return False
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(result.stdout)
    return True


def write_component_xml(component: ET.Element, destination: Path) -> None:
    """Write one component as a standalone AppStream/appdata XML file."""
    root = ET.Element("components", {"version": "0.8", "origin": "flatpak"})
    root.append(copy.deepcopy(component))
    tree = ET.ElementTree(root)
    try:
        ET.indent(tree, space="  ")
    except AttributeError:
        # ET.indent was added in Python 3.9. Older Python still writes valid XML.
        pass
    destination.parent.mkdir(parents=True, exist_ok=True)
    tree.write(destination, encoding="utf-8", xml_declaration=True)


def load_permissions(app_id: str) -> list[dict[str, str]]:
    """Read finish-args from the reviewed manifest for an app."""
    apps_dir = Path("apps") / app_id
    if not apps_dir.is_dir():
        return []

    manifest_path = None
    for suffix in (".yml", ".yaml", ".json"):
        candidate = apps_dir / f"{app_id}{suffix}"
        if candidate.exists():
            manifest_path = candidate
            break

    if manifest_path is None:
        return []

    try:
        manifest = load_manifest(manifest_path)
    except Exception:
        return []

    flags = manifest.get("finish-args", [])
    if not isinstance(flags, list):
        return []

    PERMISSION_PREFIXES = (
        "--filesystem=", "--device=", "--socket=", "--share=", "--system-talk-name=",
        "--talk-name=", "--own-name=", "--name=", "--persist=", "--allow=", "--filesystem",
        "--device", "--socket", "--share",
    )
    permission_flags = [
        flag for flag in flags
        if any(str(flag).startswith(prefix) for prefix in PERMISSION_PREFIXES)
    ]

    return [
        {"flag": str(flag), "description": describe_permission(str(flag))}
        for flag in permission_flags
    ]


def parse_component(component: ET.Element, repo_dir: Path, site_dir: Path) -> dict:
    """Convert one AppStream component into a catalog entry."""
    app_id = (component.findtext("id") or "").strip()
    if not app_id:
        raise ValueError("AppStream component has no id")

    name = (component.findtext("name") or app_id).strip()
    summary = (component.findtext("summary") or "").strip()
    developer = (component.findtext("developer/name") or "").strip()
    license_name = (component.findtext("project_license") or "").strip()

    categories = [
        (node.text or "").strip()
        for node in component.findall("categories/category")
        if (node.text or "").strip()
    ]

    urls = {}
    for node in component.findall("url"):
        url_type = node.attrib.get("type", "other")
        value = (node.text or "").strip()
        if value:
            urls[url_type] = value

    screenshots = []
    for shot in component.findall("screenshots/screenshot"):
        image = shot.find("image")
        if image is None or not (image.text or "").strip():
            continue
        screenshots.append(
            {
                "url": image.text.strip(),
                "width": int(image.attrib.get("width", "0") or "0"),
                "height": int(image.attrib.get("height", "0") or "0"),
                "type": shot.attrib.get("type", ""),
            }
        )

    releases = []
    for release in component.findall("releases/release"):
        timestamp = release.attrib.get("timestamp", "")
        date = ""
        if timestamp.isdigit():
            date = datetime.fromtimestamp(int(timestamp), timezone.utc).date().isoformat()
        releases.append(
            {
                "version": (release.attrib.get("version") or "").strip(),
                "date": date,
                "type": (release.attrib.get("type") or "").strip(),
                "description_html": render_children(release.find("description")),
            }
        )

    content_rating = {}
    for attribute in component.findall("content_rating/content_attribute"):
        key = attribute.attrib.get("id", "")
        value = (attribute.text or "").strip()
        if key and value:
            content_rating[key] = value

    has_oars = any(isinstance(value, str) and value.strip() for value in content_rating.values())

    bundle_node = None
    for node in component.findall("bundle"):
        if node.attrib.get("type") == "flatpak":
            bundle_node = node
            break

    bundle = {}
    if bundle_node is not None:
        bundle = {
            "ref": (bundle_node.text or "").strip(),
            "runtime": bundle_node.attrib.get("runtime", ""),
            "sdk": bundle_node.attrib.get("sdk", ""),
        }

    icon_path = None
    for size in (128, 64):
        relative = f"icons/{size}x{size}/{app_id}.png"
        if copy_ostree_asset(
            repo_dir,
            f"/icons/{size}x{size}/{app_id}.png",
            site_dir / relative,
        ):
            icon_path = relative
            break

    metadata_path = f"metadata/{app_id}.appdata.xml"
    write_component_xml(component, site_dir / metadata_path)

    return {
        "id": app_id,
        "name": name,
        "summary": summary,
        "description_html": render_children(component.find("description")),
        "developer": developer,
        "license": license_name,
        "categories": categories,
        "urls": urls,
        "icon": icon_path,
        "metadata": metadata_path,
        "screenshots": screenshots,
        "releases": releases,
        "content_rating": content_rating,
        "rating_source": "publisher" if has_oars else "flatstore-default",
        "default_age": "" if has_oars else DEFAULT_AGE_ESTIMATE,
        "bundle": bundle,
        "permissions": load_permissions(app_id),
        "featured": False,
        "community": False,
        "featured_rank": None,
    }


def load_apps_meta(site_dir: Path) -> dict:
    """Read curated per-app metadata (featured/community flags and notes).

    This is small, human-edited data. Keeping it separate from AppStream lets
    maintainers set presentation flags without pretending those flags came
    from the upstream app. Release dates come from AppStream metadata, not
    this curated file.
    """
    path = site_dir / "apps-meta.json"
    if not path.exists():
        return {"apps": {}}
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        return {"apps": {}}
    apps = data.get("apps", {})
    if not isinstance(apps, dict):
        data["apps"] = {}
    return data


def load_stats(site_dir: Path) -> dict[str, int]:
    """Read download counts.

    Counts are OPTIONAL. For localhost/static hosting there is no automatic
    tracking. A maintainer may publish counts derived from privacy-respecting
    server logs, or leave them empty/zero. The website and privacy policy must
    be honest about this.
    """
    path = site_dir / "stats.json"
    if not path.exists():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    raw = data.get("downloads", {})
    if not isinstance(raw, dict):
        return {}
    counts: dict[str, int] = {}
    for app_id, value in raw.items():
        if isinstance(value, int) and value >= 0:
            counts[str(app_id)] = value
        elif isinstance(value, str) and value.isdigit():
            counts[str(app_id)] = int(value)
    return counts


def main() -> int:
    if not REPO_DIR.is_dir():
        print(f"Repo not found: {REPO_DIR}. Build and sign an app first.", file=sys.stderr)
        return 2

    xml_bytes = read_appstream_xml(REPO_DIR)
    root = ET.fromstring(xml_bytes)
    components = root.findall("component")
    if not components:
        print("No components found in AppStream metadata.", file=sys.stderr)
        return 1

    meta = load_apps_meta(SITE_DIR)
    meta_apps = meta.get("apps", {})
    download_counts = load_stats(SITE_DIR)

    # Remove stale generated assets so deleted apps do not remain on the site.
    for directory in (SITE_DIR / "icons", SITE_DIR / "metadata"):
        if directory.exists():
            shutil.rmtree(directory)

    apps = []
    for component in components:
        app = parse_component(component, REPO_DIR, SITE_DIR)
        app_meta = meta_apps.get(app["id"], {}) if isinstance(meta_apps, dict) else {}

        app["featured"] = bool(app_meta.get("featured", False))
        app["community"] = bool(app_meta.get("community", False))
        app["added"] = str(app_meta.get("added", ""))
        app["updated"] = str(app_meta.get("updated", ""))

        # "New" / "Recently updated" fall back to the latest AppStream release date.
        latest_release_date = ""
        if app["releases"]:
            latest_release_date = str(app["releases"][0].get("date", ""))
        if not app["updated"]:
            app["updated"] = latest_release_date
        if not app["added"]:
            app["added"] = latest_release_date

        app["downloads"] = int(download_counts.get(app["id"], 0))
        if app["rating_source"] == "flatstore-default":
            print(
                f"Warning: no OARS content descriptors for {app['id']}; "
                f"using Flatstore default age estimate ({DEFAULT_AGE_ESTIMATE}).",
                file=sys.stderr,
            )
        apps.append(app)

    missing_featured = sorted(
        app_id for app_id, m in meta_apps.items()
        if isinstance(m, dict) and m.get("featured") and app_id not in {a["id"] for a in apps}
    )
    for app_id in missing_featured:
        print(f"Warning: featured app not found in AppStream data: {app_id}", file=sys.stderr)

    apps.sort(key=lambda app: app["name"].lower())

    catalog = {
        "generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "source": {
            "ostree_repo": str(REPO_DIR),
            "appstream_ref": APPSTREAM_REF,
        },
        "stats_note": "Download counts are optional aggregated counts. Flatstore does not use tracking cookies or user accounts.",
        "apps": apps,
    }

    output = SITE_DIR / "catalog.json"
    output.write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Wrote {output} with {len(apps)} app(s).")
    print("Generated metadata and icons under site/metadata and site/icons.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
