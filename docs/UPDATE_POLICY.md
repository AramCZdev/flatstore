# App Update Policy

This document describes how updates to apps published in Flatstore are handled.

## Current rule: manifest updates require a pull request

All app manifest updates — including routine version bumps, checksum changes, and metadata fixes — must go through a pull request and manual review, just like the initial submission.

**Exception (source pointer only):** app packaging kept in git submodules under `apps/` has its submodule pointer checked daily by `.github/workflows/update-submodules.yml` and pushed directly to `main` when upstream gains new commits. This only moves the recorded upstream commit; it does not build, sign, or publish anything. A maintainer still reviews the new upstream commits before building and signing an update to the repository.

Publishing to R2 is automated **only after a reviewed PR is merged to `main`** (`.github/workflows/publish.yml`): it builds newly added apps, re-signs the repository, regenerates the website catalog, and uploads. There is still **no PR-free publishing channel** for any app, including apps maintained by their original developers.

## How to submit an update

1. Update the manifest under `apps/<app-id>/<app-id>.yml` (new release URL, sha256, or metadata).
2. Run `python3 scripts/validate_manifests.py apps` locally.
3. Open a pull request describing what changed and fill in the pull request template, including AI usage disclosure.
4. A maintainer reviews the diff, source origin, permissions, and metadata, then merges the PR.
5. The `Publish Flatstore` workflow builds, signs, and publishes the updated app to R2 automatically. A maintainer can also publish locally (see [MAINTENANCE.md](MAINTENANCE.md)).

You can also track an app's packaging in a **git submodule** under `apps/`, but this is **not recommended** and can make the review process stricter (pinned commit review, provenance, and update diff review). Submodule pointer bumps still follow review before any build/sign/publish.

A passing CI check is validation, not approval — only a maintainer's merge into `main` triggers publishing.

## What reviewers check on updates

- Source URLs and sha256 checksums are pinned and match the official upstream release.
- `finish-args` permissions are unchanged, or any change is explained in plain language.
- AppStream metadata (version, release date, description) is accurate.
- No unrelated or unreviewed changes are mixed into the update.

## Security rationale

- Building executes commands from manifests, so unreviewed updates must not be built in privileged workflows.
- Signing keys are never exposed to pull requests.
- Requiring review for every change keeps the signed repository trustworthy and makes each published change auditable.

## Future changes

If Flatstore later introduces an authorized-maintainer update channel that does not require a PR for routine releases, this policy will be updated first and the trust controls will be documented here. Until then, the PR requirement applies to all manifest and publishing changes; the daily submodule pointer push is the only automated change on `main`.
