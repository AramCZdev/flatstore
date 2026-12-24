# Maintenance

Quick reference for publishing to Flatstore.

## Rules

- Build and sign **only reviewed manifests**. `validate_manifests.py` parses data only; `flatpak-builder` runs build commands.
- Never put the private GPG key or `.r2.env` in Git or GitHub Actions.
- Build and sign are separate steps. Every build invalidates signatures.
- Submodule app pointers update daily on `main`; building and publishing still require a manual check.

## After a PR is merged (run on your local PC)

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

# 4. Regenerate the website catalog and generate the R2 repository config
python3 scripts/generate-catalog.py
./scripts/generate-flatpakrepo.sh <GPG_KEY_ID> https://pub-ffff5c82c42b404b83336be0e132db76.r2.dev

# 5. Upload the signed repo to R2 (reads credentials from .r2.env)
./scripts/upload-r2.sh
```

Commit and push the updated `site/` catalog files so Render deploys the website. The R2 upload in step 5 publishes the signed Flatpak repository and app files:

```bash
git add site/
git commit -m "Publish <app-id> update"
git push
```

Users get the update with `flatpak update`.

**Notes:**
- Rebuilding rewrites refs/summary, so signatures are invalidated — always run `sign-repo.sh` after every build.
- To publish multiple apps (or after a fresh `rm -rf repo`), run step 2 once per app before signing, then sign once.
- `repo/` is local build output (gitignored). The upload script refuses unsigned repos; never upload an unsigned `repo/`.

## One-time R2 setup

```bash
# install rclone, then create local credentials (gitignored)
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

- `Validate manifests`: PR/push checks, parse-only.
- `Build Flatpak artifact`: manual `workflow_dispatch` on `main`; uploads an unsigned `repo/` artifact. Download, review, then build/sign locally.
- `Update app submodules`: daily; pushes new submodule pointers to `main`.
- `Update prebuilt Chromium URL` (in the Chromium repo): daily; updates pinned download URLs and checksums.

## Hosting

- **Website and `.flatpakrepo`** (`site/`): served by Render from Git (`rootDir: site`) at `https://flatstore.onrender.com/`. Push `site/` changes to deploy.
- **Flatpak repo and app files** (`repo/`): signed locally and uploaded to Cloudflare R2 via `./scripts/upload-r2.sh`, served at `https://pub-ffff5c82c42b404b83336be0e132db76.r2.dev`. Never commit or upload an unsigned repo.
