# App Update Policy (v0.1 plan)

This document describes the intended Flatstore update model.

## Goal

An app that has already been reviewed and accepted into Flatstore should be able to publish routine updates **without a new manual pull request for every release**.

This is important for developer experience, but it must not weaken Flatstore's trust model.

## What "no PR for every update" means

No PR required for:
- version bumps
- new release URLs/checksums for the same app
- routine metadata updates (description/screenshots/release notes)
- normal bugfix/security releases

Still requires review/approval:
- first-time app submission
- ownership/maintainer changes
- major permission changes (`finish-args`)
- switching to a different upstream source/repository
- changes that affect trust, signing, or publishing policy

## Recommended trust model

### 1. Initial review (manual)
- Developer/maintainer submits the app manifest.
- Maintainer reviews source, license, permissions, and metadata.
- App is added to Flatstore.

### 2. Authorized updates (no PR)
After approval, the app's official maintainer can publish updates through a controlled channel, for example:

- a GitHub App installation on the app's source repo
- a signed release webhook
- a maintainer-triggered workflow with stored app ownership mapping

The update job should:
- fetch the new release/manifest from the trusted source
- validate manifest/schema/checksums
- diff permissions and metadata
- auto-publish only if policy checks pass
- require manual review if permissions changed or validation fails

## Security constraints

- No untrusted PR may trigger publishing.
- No signing key is exposed to unreviewed code.
- Updates must be built in isolated environments.
- Validation must run before publish.
- The repository summary/commits are signed only by Flatstore's trusted signing step.

## Why not auto-publish everything

Automatic publishing without checks is dangerous. A compromised upstream release or a permission escalation should not silently become trusted in Flatstore.

The safe compromise is:
- **trusted maintainer + validated routine update = no PR**
- **permission/trust change = review required**

## v0.1 status

This is a policy/design note for v0.1. The automatic update channel (GitHub App/webhook) is not implemented yet. For now, maintainers publish reviewed updates manually using the local build/sign scripts.
