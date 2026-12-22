# Hosting Flatstore on Cloudflare (R2 + Workers) - v0.1 plan

This document explains how Flatstore can be hosted as static files. It is written for the localhost-first v0.1 stage: **the design is here, but you should only publish after you have a signed, tested local repo.**

## Why this fits

A Flatpak/OSTree repository is mostly static files (objects, deltas, summary, `.flatpakrepo`). That means:
- **Cloudflare R2** can store the files cheaply/object-style.
- A **Cloudflare Worker** (or Cloudflare Pages) can serve them over HTTPS at `flatstore.aramcz.is-a.dev`.

No custom package server is needed.

## What gets uploaded

Upload the contents of the local `repo/` directory (the OSTree repo) *after* building and signing:

- `summary`, `summary.idx`, `summary.sig`, and `summary.idx.sig` (signed metadata)
- `objects/` (OSTree objects and `.commitmeta` signature files)
- `refs/` (if present)
- `config`
- `flatstore.flatpakrepo` (the remote config file users add)

Do **not** upload private keys (`gpg/`), build dirs (`.flatpak-builder/`, `build-dir/`), or manifests as executable content.

## Security rules

- Build and sign on a trusted machine. Only upload the signed result.
- Never store GPG private keys in R2, Workers secrets for PRs, or the git repo.
- The Worker should serve files read-only. No eval, no dynamic execution, no user uploads.
- Keep `summary.sig` with `summary`, and `summary.idx.sig` with `summary.idx`; clients verify signatures using the public key in `.flatpakrepo`.
- Upload only after all refs have `.commitmeta` signature files (check with `./scripts/verify-repo.sh <KEY_ID>`).

## Simple R2 + Worker approach

1. Create an R2 bucket (e.g. `flatstore-repo`).
2. Upload the signed `repo/` contents to the bucket.
3. Bind the bucket to a Worker (binding name `REPO_BUCKET`).
4. Use a Worker that maps the URL path to an object key and returns it.

Example Worker (minimal static file server) is in `workers/r2-repo-worker.js`.

### Notes for the Worker

- Serve `GET`/`HEAD` only.
- Set `Content-Type` sensibly (`.flatpakrepo` as `text/plain` or `application/octet-stream` is fine; Flatpak just downloads it).
- `objects/` files are content-addressed and can be cached aggressively.
- `summary`, `summary.sig`, and `refs/` should have short cache TTLs so updates appear quickly.
- Return 404 for missing files.

## DNS / domain

Point `flatstore.aramcz.is-a.dev` to the Worker route (Cloudflare DNS). Then the repo URL becomes:

```text
https://flatstore.aramcz.is-a.dev/flatstore.flatpakrepo
```

## Local-first workflow (recommended)

1. Test everything on localhost (`python3 -m http.server --directory repo 8000`).
2. Confirm `flatpak remote-add`, `install`, `run`, and `update` work.
3. Only then upload the signed repo to R2.
4. Verify the public URL with the same Flatpak commands.

This keeps publishing deliberate and reviewable.
