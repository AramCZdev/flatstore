# Contributing to Flatstore

Thank you for helping build Flatstore. Flatstore is an independent Flatpak repository focused on reliability, transparency, and safe review.

## What kinds of submissions are welcome

- **Official apps** maintained by their original developers.
- **Community-maintained Flatpak packages** (accepted only after manual review; never auto-published).

## Maintainer/author verification

If you select **"I am the owner/maintainer of this app"** in the PR template, you must verify ownership by publishing a plain-text file on your app's official website:

- Path: `https://<your-site>/.well-known/flatstore-verification`
- Contents: your app's Flatpak app ID only (reverse-DNS), for example:

  ```text
  com.example.MyApp
  ```

If the file is missing, unreachable, or does not contain the matching app ID, the app will be listed as **community-maintained**.

## How to propose an app

For a complete walkthrough — app ID rules, manifest example, desktop/AppStream metadata, OARS age suitability, and validation — see [`docs/SUBMITTING_APPS.md`](docs/SUBMITTING_APPS.md).

1. Fork the repository and create a branch.
2. Add your manifest under `apps/<app-id>/<app-id>.yml` (or `.yaml`/`.json`).
   - The folder name and filename must match the Flatpak app ID (reverse-DNS, e.g. `com.example.App`).
3. Run validation locally:

   ```bash
   python3 scripts/validate_manifests.py apps
   ```

4. Open a pull request and fill in the template (include permission notes and AI disclosure).

A maintainer will review the manifest. **No application is published automatically.**

## Manifest requirements

- Valid YAML/JSON syntax.
- Required fields: `app-id` (or legacy `id`), `runtime`, `runtime-version`, `sdk`, `command`, `modules`.
- Valid reverse-DNS app ID.
- Filename matches the app ID.
- No duplicate app IDs.
- Sources must be pinned and verifiable (use stable URLs and checksums where applicable).
- AppStream metadata must include OARS 1.1 `<content_rating>` descriptors so new apps have accurate age guidance on the website. Apps without OARS descriptors receive a clearly labeled Flatstore default age estimate (12+).

## Build / packaging rules

- **Precompiled binaries are recommended** when they come from a trusted, verifiable upstream release and are pinned with checksums.
- You may also build from source in the manifest (`build-commands` / build modules), but the app **must compile/build in at most 30 minutes on GitHub Actions**. If it takes longer, the submission may be rejected or asked to provide a faster/verified prebuilt release path.
- Keep manifests reviewable: avoid unnecessary complexity, opaque build steps, or unpinned dependencies.

## Permission transparency (required)

In your PR description, list the app's `finish-args` permissions in plain language. Be honest and specific.

Use clear wording such as:

> "This application has access to parts of your system beyond the standard Flatpak sandbox."

Do **not** hide or downplay permissions. Requesting extra permissions does not automatically mean an app is malicious, but users must be informed.

## AI usage policy (required)

We allow AI-assisted work, but we require transparency and human responsibility.

**You must disclose AI usage in your pull request.** Include:
- whether AI was used (yes/no)
- which model/tool was used (e.g. "ChatGPT GPT-4o", "Claude 3.5 Sonnet", "Big Pickle (opencode)") 
- what it was used for (e.g. "drafted manifest", "helped debug YAML", "wrote description text")
- what you personally reviewed and verified

**Rules:**
- **Fully AI-generated apps are not allowed.** You may not submit an app/manifest/package you did not understand, review, and test yourself.
- The submitter is responsible for the correctness, licensing, and security of the submission.
- Do not paste AI output you cannot explain.
- Maintainers may ask you to explain any part of your submission; inability to explain it is grounds for rejection.

A submission that hides AI usage or appears fully AI-generated will be rejected.

## Review and publishing

- CI runs **validation only** (no builds, no secrets). It checks manifest structure.
- Maintainers review source origin, permissions, licensing/metadata, and safety.
- Building and signing are done by maintainers in a controlled environment.
- Repository signing keys are never exposed to PRs.

## Code of conduct

See [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md). Be respectful, be clear, and prefer evidence over assumptions. When reporting a security issue, follow `SECURITY.md` (do not open a public issue for sensitive vulnerabilities).
