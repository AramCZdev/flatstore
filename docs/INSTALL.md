# Installing Flatstore (v0.1)

This guide explains how a user will add Flatstore and install apps from it. v0.1 is being developed **localhost-first**, so the examples show a local test setup.

## Prerequisites

- Linux with Flatpak installed
- `flatpak-builder` and `ostree` (for maintainers/building locally)
- Network access to download app sources and runtimes

Check:

```bash
flatpak --version
flatpak-builder --version
ostree --version
```

## For users (planned/public)

> The public endpoint is planned as `https://flatstore.aramcz.is-a.dev/flatstore.flatpakrepo`.
> This will work once the repository is published to that domain.

```bash
flatpak remote-add --if-not-exists flatstore https://flatstore.aramcz.is-a.dev/flatstore.flatpakrepo
flatpak install flatstore com.purplecontroller.helljump
flatpak run com.purplecontroller.helljump
```

## For local testing

### 1) Build and sign locally (maintainer)

From the repo root:

```bash
./scripts/build-app.sh apps/com.purplecontroller.helljump/com.purplecontroller.helljump.yml
./scripts/sign-repo.sh <YOUR_GPG_KEY_ID>
./scripts/verify-repo.sh <YOUR_GPG_KEY_ID>
./scripts/generate-flatpakrepo.sh <YOUR_GPG_KEY_ID> http://localhost:8000
```

This creates/updates a signed OSTree repo in `./repo/` and writes `flatstore.flatpakrepo`.

If you only used `ostree summary --gpg-sign`, Flatpak can still reject the repo because commit signatures and `summary.idx.sig` are missing. Use `sign-repo.sh` for the complete signing step.

### 2) Serve the repo over localhost

```bash
./scripts/serve-local.sh 8000
```

### 3) Add the local remote and install

```bash
flatpak remote-add --user --if-not-exists flatstore-local http://localhost:8000/flatstore.flatpakrepo
flatpak install --user flatstore-local com.purplecontroller.helljump
flatpak run com.purplecontroller.helljump//stable
```

Why `//stable`? The app is exported on the `stable` branch. Some Flatpak setups default to `master` when you run only the app ID, so specifying the branch avoids “app/.../master not installed”.

The `.flatpakrepo` file contains the public GPG key, so do **not** use `--no-gpg-verify` in the normal flow.

### Expected 404s in the local server log

Some 404 responses are harmless during a normal install:

- `/delta-indexes/...index` — Flatpak checks for optional static delta indexes. Flatstore v0.1 does not publish those files, so Flatpak falls back to normal objects.
- old `/summaries/<hash>.idx.sig` paths — after a rebuild/re-sign, the summary index changes. A client that cached the old index can request an old signature that no longer exists, then refetch the current one.
- `/health` — Flatpak does not request this. It is some other local monitor/probe checking whether the HTTP server is alive.

The important successful requests are `summary.idx`, the current `summaries/...idx.sig`, `.commitmeta`, `.commit`, `.dirtree`, and `.filez` files. If those return `200`, the signed repository is being served correctly.

### 4) Updates

After a new version is published to the same repo:

```bash
flatpak update --user
```

## Understanding the `.flatpakrepo` file

A `.flatpakrepo` file is a small INI-style config that tells Flatpak:
- the remote name/title
- the repo `Url`
- optional `Homepage`/`DefaultBranch`
- `GPGKey=` (base64-encoded public key) so Flatpak can verify signatures

It lets users add the repo with one URL instead of typing all options manually.

## Permissions

When installing, Flatpak/software centers may show permissions. Flatstore will describe them plainly, for example:

> "This application has access to parts of your system beyond the standard Flatpak sandbox."

This does not mean the app is malicious. Read permissions and decide based on trust.


## Browse the local website

```bash
python3 scripts/generate-catalog.py
./scripts/stage-site.sh
./scripts/serve-local.sh 8000
```

Open `http://localhost:8000/`. The same server hosts both the Flatpak repo and the static app browser.

Note: "Most Downloaded" uses `site/stats.json`. In v0.1 localhost testing this is usually empty/zero because there is no automatic counting yet.
