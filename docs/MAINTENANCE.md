# Flatstore Maintenance Guide

This guide is for the repository maintainer. It explains how the pieces fit together and how to operate them safely.

## Components

- **Flatpak manifest** (`apps/<app-id>/<app-id>.yml`): declarative recipe for building an app.
- **flatpak-builder**: builds the app in an isolated environment from the manifest.
- **OSTree repo** (`repo/` locally, published remotely): the actual Flatpak repository format. It stores commits/objects for apps and metadata.
- **GPG**: signs OSTree summary/metadata so clients can verify the repo was published by the trusted key.
- **`.flatpakrepo`**: a small config file users pass to `flatpak remote-add`.

## Trust boundaries (important)

- **Manifest source code / build commands**: untrusted until reviewed. Building can execute commands from the manifest, so only build reviewed manifests.
- **CI validation**: safe for PRs because it only parses data.
- **Signing key**: highest trust. Keep it offline/private; never in git; never in PR workflows.
- **Published repo**: only updated from trusted, reviewed builds.

## Maintainer publishing flow

### A. Validate (safe)

```bash
python3 scripts/validate_manifests.py apps
```

### B. Build (executes manifest commands - reviewed manifests only)

```bash
flatpak-builder --force-clean --install-deps-from=flathub --repo=repo --default-branch=stable build-dir apps/com.purplecontroller.helljump/com.purplecontroller.helljump.yml
```

What this does:
- reads the manifest
- downloads sources (verifies sha256)
- runs the manifest's `build-commands` inside a build sandbox
- exports the result as an OSTree commit into `./repo`

### C. Sign the repository

Use the helper script, not only `ostree summary --gpg-sign`:

```bash
./scripts/sign-repo.sh <YOUR_GPG_KEY_ID>
./scripts/verify-repo.sh <YOUR_GPG_KEY_ID>
```

This does three things:

1. Signs every OSTree ref tip (the app ref and `appstream`/`appstream2`). This creates `.commitmeta` files. Flatpak checks these with `gpg-verify=true`.
2. Signs `summary.sig` and `summary.idx.sig`. Flatpak checks these with `gpg-verify-summary=true`.
3. Writes repo title/homepage metadata.

Why this matters: `ostree summary -u --gpg-sign` alone signs the summary, but modern Flatpak also expects signed commit objects and `summary.idx.sig`. Missing either produces errors like “GPG verification enabled, but no summary signatures found” or “no signatures found”.

**Every rebuild invalidates previous signatures.** `flatpak-builder --repo=...` writes a new app commit and a new unsigned summary. After any successful build, run `sign-repo.sh` again before serving or installing.

### D. Generate `.flatpakrepo`

Create/update `repo/flatstore.flatpakrepo` with the production URL and base64 GPG public key:

```bash
./scripts/generate-flatpakrepo.sh <YOUR_GPG_KEY_ID> https://flatstore.aramcz.is-a.dev
```

### E. Stage the website and serve locally for verification

```bash
python3 -m http.server --directory repo 8000
```

### F. Verify with Flatpak

```bash
flatpak --user remote-ls flatstore-local
```

## Publishing updates

1. Update the manifest (new release URL + sha256).
2. Validate and review.
3. Build + export to the repo (creates a new OSTree commit).
4. Re-sign commits + summary (`./scripts/sign-repo.sh <KEY_ID>`).
5. Regenerate website catalog and stage site (`python3 scripts/generate-catalog.py && ./scripts/stage-site.sh`).
6. Upload the `repo/` contents to hosting (R2/static host).

Users then run `flatpak update`.

## Remote build with GitHub Actions

After a reviewed app PR has merged to `main`, open **Actions → Build Flatpak artifact → Run workflow**, enter the app ID, and start the workflow. It only runs from `main`, builds the selected manifest, and uploads an unsigned `repo/` artifact for seven days. Download and inspect that artifact before signing or publishing it; the workflow never receives a signing key and never deploys anything.

The workflow uses GitHub's standard Ubuntu runner (4 CPUs, 16 GB RAM, 14 GB SSD) and builds with four jobs. Large builds such as Chromium may exceed the runner's storage or resource limits. If you have a larger GitHub runner configured, change `runs-on` in `.github/workflows/build-flatpak.yml` to that runner's label.

See `docs/UPDATE_POLICY.md`: every update, including routine version bumps, currently requires a pull request and manual review before publishing.

## Hosting

Render hosts the public website from `site/`. It does not host the signed OSTree repository under `repo/`; that needs a separate static host. Keep signing local and upload only signed repository contents. See [HOSTING_RENDER.md](HOSTING_RENDER.md).

## What not to do

- Do not publish directly from unreviewed PRs.
- Do not put signing keys in GitHub secrets used by PR workflows.
- Do not run `flatpak-builder` on untrusted manifests in a privileged environment.
- Do not claim a build/publish worked unless you tested it.
