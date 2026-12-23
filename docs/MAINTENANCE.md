# Maintenance

Quick reference for publishing to Flatstore.

## Rules

- Build and sign **only reviewed manifests**. `validate_manifests.py` parses data only; `flatpak-builder` runs build commands.
- Never put the private GPG key in Git or GitHub Actions.
- Build and sign are separate steps. Every build invalidates signatures.
- Submodule app pointers update daily on `main`; building and publishing still require a manual check.

## After a PR is merged (run on your local PC)

Merging only changes the manifest in Git — it does **not** publish the app. Run these from a trusted local checkout (with your GPG key available). Replace `<app-id>` and `<GPG_KEY_ID>` (this repo uses `DFF38A9A74FD3A8F`).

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
./scripts/generate-flatpakrepo.sh <GPG_KEY_ID> https://pub-ffff5c82c42b404b83336be0e132db76.r2.dev
```

Then upload the contents of `repo/` to your static host. Users get the update with `flatpak update`.

**Notes:**
- Rebuilding rewrites refs/summary, so signatures are invalidated — always run `sign-repo.sh` after every build.
- To publish multiple apps (or after a fresh `rm -rf repo`), run step 2 once per app before signing, then sign once.
- `repo/` is local build output (gitignored). Never upload an unsigned `repo/`.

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

The website (`site/`) and the signed OSTree repo (`repo/`) are separate static uploads. See [HOSTING_RENDER.md](HOSTING_RENDER.md). Never upload an unsigned `repo/`.
