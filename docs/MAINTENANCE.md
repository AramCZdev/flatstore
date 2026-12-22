# Flatstore Maintenance Guide (v0.1)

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

## Local maintainer flow (localhost-first)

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

Create/update `repo/flatstore.flatpakrepo` with the repo URL and base64 GPG public key:

```bash
gpg --export <YOUR_GPG_KEY_ID> | base64 -w0
```

Put that value in `GPGKey=`.

### E. Serve locally for testing

```bash
python3 -m http.server --directory repo 8000
```

### F. Test as a user

```bash
flatpak remote-add --user --if-not-exists flatstore-local http://localhost:8000/flatstore.flatpakrepo
flatpak install --user flatstore-local com.purplecontroller.helljump
flatpak run com.purplecontroller.helljump
```

## Publishing updates

For v0.1, maintainers publish updates manually:

1. Update the manifest (new release URL + sha256).
2. Validate and review.
3. Build + export to the repo (creates a new OSTree commit).
4. Re-sign commits + summary (`./scripts/sign-repo.sh <KEY_ID>`).
5. Regenerate website catalog and stage site (`python3 scripts/generate-catalog.py && ./scripts/stage-site.sh`).
6. Upload the `repo/` contents to hosting (R2/static host).

Users then run `flatpak update`.

Long-term policy (see `docs/UPDATE_POLICY.md`): after an app is initially reviewed and trusted, routine updates from the authorized maintainer should not require a new PR every time. Permission/trust changes still require review.

## Cloudflare hosting (planned)

Because Flatstore is a static OSTree repo, it fits static hosting well:
- **Cloudflare R2** can store the `repo/` objects and static files.
- **Cloudflare Workers** (or Pages) can serve them at `flatstore.aramcz.is-a.dev` with correct headers/caching.

Important: the Worker must serve files as static bytes (no execution). Keep signing local/trusted; only upload signed repo contents.

## What not to do

- Do not publish directly from unreviewed PRs.
- Do not put signing keys in GitHub secrets used by PR workflows.
- Do not run `flatpak-builder` on untrusted manifests in a privileged environment.
- Do not claim a build/publish worked unless you tested it.
