# Submitting an app to Flatstore

This guide walks through everything needed to propose an app for Flatstore. Flatstore is a Flatpak repository: you submit a Flatpak manifest and its supporting metadata, a maintainer reviews it, and the maintainer builds and signs the repository.

**No submission is published automatically.** Every new app and every update requires a pull request and manual review.

## 1. Before you start

Flatstore accepts:
- **Official apps** maintained by their original developers.
- **Community-maintained Flatpak packages**, accepted only after manual review.

### Maintainer/author verification

If you select **"I am the owner/maintainer of this app"** in the PR template, verify ownership by publishing a plain-text file on your app's official website:

- `https://<your-site>/.well-known/flatstore-verification`
- Contents: your app ID only (reverse-DNS), for example `com.example.MyApp`

If the file is missing, unreachable, or does not contain the matching app ID, the app will be listed as **community-maintained**.

You should have:
- a working Flatpak app or a clear, verifiable upstream source
- the app's license and permission requirements documented
- a valid reverse-DNS application ID (see below)
- familiarity with `flatpak-builder` manifests

Useful tools:
- `flatpak-builder` (to build and test your app locally)
- `appstreamcli` (to validate AppStream metadata)
- Python 3 (for the local validation script)

## 2. Choose an application ID

The app ID must follow Flatpak/D-Bus naming rules:
- reverse-DNS form, e.g. `com.example.MyApp` or `org.project.Tool`
- at least three dot-separated segments
- each segment starts with a letter or underscore and contains only letters, digits, and underscores
- **hyphens are only allowed in the last segment**, so `ai.is-an.aramgpt` is invalid while `ai.isan.aramgpt` is valid

Use a domain or project namespace you control.

## 3. Create the app folder

Add your files under `apps/<app-id>/`:

```text
apps/
└── com.example.MyApp/
    ├── com.example.MyApp.yml
    ├── com.example.MyApp.desktop
    ├── com.example.MyApp.metainfo.xml
    └── com.example.MyApp.png
```

The manifest filename and containing folder must match the app ID. Supported manifest extensions are `.yml`, `.yaml`, and `.json`.

## 4. Write the manifest

A minimal manifest looks like this:

```yaml
app-id: com.example.MyApp
runtime: org.freedesktop.Platform
runtime-version: '26.08'
sdk: org.freedesktop.Sdk
command: myapp

finish-args:
  - --share=ipc
  - --socket=fallback-x11
  - --socket=wayland
  - --socket=pulseaudio
  - --device=dri

modules:
  - name: myapp
    buildsystem: simple
    build-commands:
      - install -Dm755 myapp /app/bin/myapp
      - install -Dm644 com.example.MyApp.desktop /app/share/applications/com.example.MyApp.desktop
      - install -Dm644 com.example.MyApp.metainfo.xml /app/share/metainfo/com.example.MyApp.metainfo.xml
      - install -Dm644 com.example.MyApp.png /app/share/icons/hicolor/128x128/apps/com.example.MyApp.png
    sources:
      - type: file
        path: myapp
      - type: file
        url: https://example.com/releases/myapp-1.0.tar.gz
        sha256: <64-character-sha256>
      - type: file
        path: com.example.MyApp.desktop
      - type: file
        path: com.example.MyApp.metainfo.xml
      - type: file
        path: com.example.MyApp.png
```

Requirements:
- Required top-level fields: `app-id` (or legacy `id`), `runtime`, `runtime-version`, `sdk`, `command`, `modules`.
- **Pin sources with `sha256` checksums.** Prefer stable release URLs over moving branch tips.
- **Precompiled binaries are recommended** when they come from a trusted, verifiable upstream release.
- Building/compiling from source in the manifest is allowed, but the app **must compile/build in at most 30 minutes on GitHub Actions**. If it takes longer, provide a faster or verified prebuilt release path.
- Use standard hicolor icon sizes (`128x128`, `256x256`, or `scalable`) — AppStream will reject icons in nonstandard directories such as `192x192`.
- Only request the `finish-args` permissions the app actually needs.

### Build verification

Test locally before opening a PR:

```bash
cd apps/com.example.MyApp
flatpak-builder --force-clean --user build-dir com.example.MyApp.yml

# Optional: run the built app without installing it
flatpak-builder --run build-dir com.example.MyApp.yml myapp
```

Add `build-dir/` and `.flatpak-builder/` to your own `.gitignore` so build artifacts are not committed.

## 5. Desktop entry and AppStream metadata

### Desktop file (`<app-id>.desktop`)

```ini
[Desktop Entry]
Name=MyApp
Comment=Short description of MyApp
Exec=myapp %U
Icon=com.example.MyApp
Terminal=false
Type=Application
Categories=Utility;
StartupNotify=true
```

### Metainfo (`<app-id>.metainfo.xml`)

AppStream metadata produces the listing on the Flatstore website: name, summary, description, developer, links, screenshots, releases, and age suitability.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<component type="desktop-application">
  <id>com.example.MyApp</id>
  <name>MyApp</name>
  <summary>Short one-line summary</summary>
  <metadata_license>CC0-1.0</metadata_license>
  <project_license>MIT</project_license>
  <developer id="com.example">
    <name>Example Project</name>
  </developer>
  <description>
    <p>A clear description of what the app does.</p>
  </description>
  <launchable type="desktop-id">com.example.MyApp.desktop</launchable>
  <url type="homepage">https://example.com</url>
  <url type="vcs-browser">https://github.com/example/myapp</url>
  <categories>
    <category>Utility</category>
  </categories>
  <content_rating type="oars-1.1">
    <content_attribute id="violence-cartoon">none</content_attribute>
    <content_attribute id="language-profanity">none</content_attribute>
  </content_rating>
  <releases>
    <release version="1.0.0" date="2026-12-22"/>
  </releases>
</component>
```

**Age suitability (required for new apps):** Flatstore estimates an age guidance label from the app's OARS 1.1 `<content_rating>` descriptors. Include the relevant `<content_attribute>` entries honestly (levels: `none`, `mild`, `moderate`, `intense`). The mapping is:

| Highest OARS level | Shown age |
| --- | --- |
| All `none` | All ages |
| `mild` | 7+ |
| `moderate` | 12+ |
| `intense` | 16+ (18+ for adult-oriented descriptors such as explicit sexual content, realistic violence, self-harm, or drugs) |
| No descriptors | Age 12+ (Flatstore default, clearly labeled) |

Every app listed on the website gets an age rating. If a publisher does not provide OARS descriptors, Flatstore automatically applies a conservative **12+ default** and labels it as a Flatstore default (not publisher-provided metadata). To replace the default with accurate guidance, add OARS 1.1 descriptors to your AppStream metadata. The rating is an estimate, not an official publisher age rating.

Validate your metadata:

```bash
appstreamcli validate com.example.MyApp.metainfo.xml
```

## 6. Validate your manifest

From the repository root:

```bash
python3 scripts/validate_manifests.py apps
```

This checks manifest structure, required fields, app ID validity, duplicate IDs, filename consistency, and the optional website data files. It **does not build or execute** manifest commands.

CI runs the same validation on every pull request. Passing validation is not approval — a maintainer still reviews and builds the app.

## 7. Open a pull request

Use the pull request template and include:

- **Source and license:** where the upstream code comes from and how it is licensed.
- **Permissions:** list every `finish-args` permission in plain language. Use wording such as:

  > "This application has access to parts of your system beyond the standard Flatpak sandbox."

  Do not hide or downplay permissions. Extra permissions do not automatically mean an app is malicious, but users must be informed.
- **Age suitability / OARS:** note any content descriptors you declared.
- **AI usage disclosure (required):**
  - whether AI was used (yes/no)
  - which model/tool was used
  - what AI did (e.g. drafted manifest, debugged YAML, wrote description text)
  - what you personally reviewed and verified
- **Local test results:** what you ran and what passed.

Fully AI-generated apps are not allowed: you must understand, review, and test what you submit. See [`CONTRIBUTING.md`](../CONTRIBUTING.md) for the full AI policy.

## 8. Review, build, and publishing

1. CI runs safe validation (no builds, no secrets).
2. A maintainer reviews the source origin, license, permissions, OARS metadata, and PR disclosure.
3. Only after approval does a maintainer build the app in an isolated environment, sign the OSTree repository, regenerate the website catalog, and upload the signed repository.
4. Users install it with the standard Flatpak CLI from `https://flatstore.purplecontroller.com/flatstore.flatpakrepo`. The website, `.flatpakrepo`, signed Flatpak repository, and app files are all served from `https://flatstore.purplecontroller.com` (Cloudflare R2).

**Important:** merging a PR only adds/changes the manifest in this Git repo. It does **not** publish the app to users. A maintainer must still build, sign, regenerate the catalog, and upload the signed `repo/` (see [Maintenance](MAINTENANCE.md)). Until that is done, the app will not appear in `flatpak remote-ls` or on the website.

## 9. Updating an app

Updates follow the **same PR and review process** as new submissions. Bump the version, update release URLs/checksums and AppStream `<releases>`, run the validator, and open a PR explaining what changed. See [`UPDATE_POLICY.md`](UPDATE_POLICY.md).

You can also use a **git submodule** under `apps/` to track an upstream packaging repo, but this is **not recommended** and can make the review process stricter (maintainers will review the exact upstream diff, provenance, and pinning). It does not bypass PR/review or publishing.

After the PR is merged, a maintainer still has to rebuild, re-sign, and upload the Flatpak repo before users get the update (see [Maintenance](MAINTENANCE.md)).

## Common reasons for rejection

- Invalid or mismatched app ID / folder / filename
- Unpinned sources or unverifiable upstream origin
- Unnecessary or unexplained permissions
- Missing or inaccurate license / AppStream metadata / OARS content rating (new apps must include OARS descriptors)
- Build takes longer than 30 minutes on GitHub Actions without an acceptable prebuilt alternative
- Undisclosed or fully AI-generated submissions
- Build artifacts committed to the repository
