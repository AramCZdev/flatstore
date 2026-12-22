# Flatstore

**Flatstore** is an independent Flatpak repository (not a full app store). It is meant to be a reliable alternative source for Flatpak applications.

- **Project domain (planned):** `flatstore.aramcz.is-a.dev`
- **First official app:** Hell Jump (`com.purplecontroller.helljump`) by Purple Controller
- **Status:** v0.1 in development (localhost-first)

## What Flatstore is (and is not)

Flatstore is:
- an OSTree-backed Flatpak repository you can add with the standard `flatpak` CLI
- a place for official developer-maintained apps and (later) reviewed community packages
- transparent about permissions

Flatstore is **not**:
- a desktop app store client
- a custom package manager or custom package format
- a place that automatically publishes unreviewed submissions

## Repository layout

```text
.
├── apps/                        # Flatpak manifests (one folder per app ID)
│   └── com.purplecontroller.helljump/
│       └── com.purplecontroller.helljump.yml
├── scripts/
│   ├── validate_manifests.py    # Safe manifest validator (no builds)
│   ├── build-app.sh             # Build/export reviewed app to local OSTree repo
│   ├── sign-repo.sh             # Sign commits + summary (separate trust step)
│   ├── generate-catalog.py      # Generate static site catalog from AppStream
│   └── stage-site.sh            # Copy site into repo/ for local serving
├── docs/                        # Install, maintenance, hosting, policy guides
├── site/                        # Static app browser (HTML/CSS/JS/JSON)
├── workers/                     # Cloudflare R2 Worker example
├── .github/workflows/           # CI validation
├── CONTRIBUTING.md
├── SECURITY.md
└── LICENSE
```

## Quick start (localhost testing)

These steps let you test the project pieces that exist right now.

### 1) Validate manifests (safe, no builds)

```bash
python3 scripts/validate_manifests.py apps
```

What this does: parses manifest files and checks required metadata. It **does not** run `flatpak-builder` builds and does not execute commands from manifests.

Note: YAML parsing uses PyYAML if installed, or falls back to `flatpak-builder --show-manifest` (which is installed on this system). For CI we install PyYAML explicitly.

### 2) Inspect the Hell Jump manifest (no build)

```bash
flatpak-builder --show-manifest apps/com.purplecontroller.helljump/com.purplecontroller.helljump.yml | head
```

This confirms Flatpak can read the manifest. It still does not build the app.

### 3) Local repo build/publish (localhost test flow)

```bash
# build app (isolated) and export it to ./repo
./scripts/build-app.sh apps/com.purplecontroller.helljump/com.purplecontroller.helljump.yml

# sign commit tips + summary/summary index with GPG
./scripts/sign-repo.sh <YOUR_GPG_KEY_ID>
./scripts/verify-repo.sh <YOUR_GPG_KEY_ID>

# create the .flatpakrepo file and serve it locally
./scripts/generate-flatpakrepo.sh <YOUR_GPG_KEY_ID> http://localhost:8000
./scripts/serve-local.sh 8000
```

Then, in another terminal:

```bash
flatpak remote-add --user --if-not-exists flatstore-local http://localhost:8000/flatstore.flatpakrepo
flatpak install --user flatstore-local com.purplecontroller.helljump
flatpak run com.purplecontroller.helljump//stable
```

See `docs/INSTALL.md` and `docs/MAINTENANCE.md` for full details.

## Website / app browser

See also `docs/UPDATE_POLICY.md` for the no-PR-per-update policy plan.

The `site/` directory is a static app browser (no framework, no server-side app).

```bash
python3 scripts/generate-catalog.py
./scripts/stage-site.sh
./scripts/serve-local.sh 8000
# open http://localhost:8000/
```

It reads `site/catalog.json` generated from the signed AppStream branch and shows:
- Featured apps (curated in `site/apps-meta.json`)
- Most Downloaded (optional aggregated counts from `site/stats.json`)
- New & Recently Updated
- app details, permissions, and AppStream/appdata XML

Privacy policy: `site/privacy.html`.

## Permission transparency

Flatstore prioritizes clear permission information.

Example wording we use:

> "This application has access to parts of your system beyond the standard Flatpak sandbox."

Requesting extra permissions does **not** mean an app is malicious. But permissions must never be hidden or downplayed. Flatstore cannot change how external software centers display warnings; we control the information we publish.

## Security

See [`SECURITY.md`](SECURITY.md). Key rules:
- never commit private GPG keys or GitHub App keys
- never execute untrusted manifests in privileged workflows
- no secrets for untrusted pull requests
- signing is separate from building
- no automatic publishing of unreviewed apps

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md) for the submission process and the **AI usage policy** (disclosure required; fully AI-generated apps are not accepted).

## License

MIT (see `LICENSE`).
