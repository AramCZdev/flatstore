# Maintenance

Quick reference for publishing to Flatstore.

## Rules

- Build and sign **only reviewed manifests**. `validate_manifests.py` parses data only; `flatpak-builder` runs build commands.
- Never put the private GPG key or `.r2.env` in Git. In GitHub Actions they live only as encrypted repository secrets.
- Build and sign are separate steps. Every build invalidates signatures.
- Submodule app pointers update daily on `main`; publishing is automatic after every commit on `main`.

## Automatic publishing (GitHub Actions)

`.github/workflows/publish.yml` runs on **every commit pushed to `main`** (including merged PRs and daily submodule updates). It:

1. Restores the existing signed `repo/` from R2 (`scripts/sync-repo-from-r2.sh`).
2. Detects newly added `apps/<app-id>/<app-id>.(yml|yaml|json)` manifests (`scripts/detect-added-apps.py`) and builds only those apps with `flatpak-builder`.
3. If no app was added, skips the build and goes straight to signing/publishing the site changes.
4. Signs all refs + summary (`sign-repo.sh`) and verifies (`verify-repo.sh`).
5. Regenerates the website catalog (`generate-catalog.py`), stages the site (`stage-site.sh`), regenerates `flatstore.flatpakrepo` (`generate-flatpakrepo.sh`), and uploads to R2 (`upload-r2.sh`).
6. When `AUTO_COMMIT_SITE=true`, commits regenerated `site/` files with `[skip ci]` so Git stays in sync without triggering another run.

You can also trigger it manually (`workflow_dispatch`) with an `app_id` to force a rebuild of an existing app.

### Required repository secrets and variables

Settings → Secrets and variables → Actions:

| Secrets | Variables |
| --- | --- |
| `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET` | `GPG_KEY_ID` (e.g. `DFF38A9A74FD3A8F`) |
| `GPG_PRIVATE_KEY` — `gpg --armor --export-secret-keys <GPG_KEY_ID>` | `R2_PUBLIC_URL` (e.g. `https://flatstore.purplecontroller.com`) |
| `GPG_PASSPHRASE` — only if `GPG_PRIVATE_KEY` is passphrase-protected | `AUTO_COMMIT_SITE` — `true` or `false` (optional) |

`GPG_PASSPHRASE` is cached in `gpg-agent` with loopback pinentry during the job so signing stays non-interactive. Alternatively, store a passphrase-free export of the key and omit `GPG_PASSPHRASE`.

> [!IMPORTANT]
> Because the workflow builds manifests with the signing key and R2 credentials present, keep `main` protected and only merge manifests you have reviewed. Never expose these secrets to pull request workflows.

## Manual publishing (local fallback)

You can still publish from a trusted local checkout (with your GPG key and `.r2.env` available) instead of GitHub Actions. Replace `<app-id>` and `<GPG_KEY_ID>` (this repo uses `DFF38A9A74FD3A8F`):

Merging only changes the manifest in Git — it does **not** publish the app. Run these from a trusted local checkout (with your GPG key and `.r2.env` available). Replace `<app-id>` and `<GPG_KEY_ID>` (this repo uses `DFF38A9A74FD3A8F`).

```bash
# 0. Get the merged changes (and submodules, if any)
git pull --recurse-submodules

# 1. Validate (safe, no build commands run)
python3 scripts/validate_manifests.py apps

# 2. Build the changed app into ./repo (runs manifest build commands)
./scripts/build-app.sh apps/<app-id>/<app-id>.yml

# 3. Sign all ref tips + summary, then verify
./scripts/sign-repo.sh <GPG_KEY_ID>
./scripts/verify-repo.sh <GPG_KEY_ID>

# 4. Regenerate the website catalog and stage files into repo/
python3 scripts/generate-catalog.py
./scripts/stage-site.sh
./scripts/generate-flatpakrepo.sh <GPG_KEY_ID> https://flatstore.purplecontroller.com

# 5. Upload the signed repo (website + Flatpak repo) to R2 (reads .r2.env)
./scripts/upload-r2.sh
```

Step 5 publishes the website, `.flatpakrepo`, and signed OSTree repo at `https://flatstore.purplecontroller.com`. Users get the update with `flatpak update`.

Commit and push the updated `site/` files so Git stays in sync with what is published:

```bash
git add site/
git commit -m "Publish <app-id> update"
git push
```

**Notes:**
- Rebuilding rewrites refs/summary, so signatures are invalidated — always run `sign-repo.sh` after every build.
- To publish multiple apps (or after a fresh `rm -rf repo`), run step 2 once per app before signing, then sign once.
- `repo/` is local build output (gitignored). The upload script refuses unsigned repos; never upload an unsigned `repo/`.

## One-time R2 setup

1. In Cloudflare: **R2 → bucket `flatstore` → Settings → Custom domains → Connect domain** → `flatstore.purplecontroller.com`. Cloudflare sets up DNS and HTTPS automatically.
2. Create an R2 API token with **Object Read & Write** scoped to the bucket (R2 → Overview → Manage R2 API Tokens), and note your Account ID and bucket name.
3. Install `rclone` and create local credentials (gitignored):

```bash
cp .r2.env.example .r2.env
# fill in R2_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY, R2_BUCKET
```

## Test locally

```bash
./scripts/serve-local.sh
flatpak remote-add --user --if-not-exists flatstore-local http://localhost:8000/flatstore.flatpakrepo
flatpak --user remote-ls flatstore-local
```

## GitHub Actions

- `Publish Flatstore`: push to `main` / manual; builds newly added apps, signs, regenerates catalog, uploads to R2.
- `Validate manifests`: PR/push checks, parse-only.
- `Build Flatpak artifact`: manual `workflow_dispatch` on `main`; uploads an unsigned `repo/` artifact. Download, review, then build/sign locally.
- `Update app submodules`: daily; pushes new submodule pointers to `main`.
- `Update prebuilt Chromium URL` (in the Chromium repo): daily; updates pinned download URLs and checksums.

## Hosting

- Everything (website, `.flatpakrepo`, signed Flatpak repo, app files) is served from Cloudflare R2 at `https://flatstore.purplecontroller.com/`. See [HOSTING_RENDER.md](HOSTING_RENDER.md).
- `./scripts/upload-r2.sh` uploads the signed `repo/` contents; no Render or VPS is required.
