# Security Policy

Flatstore distributes software to users, so we treat security as a core requirement.

## Reporting a vulnerability

If you find a security issue in Flatstore's infrastructure, scripts, workflows, or published metadata:

- **Do not** open a public issue with exploit details.
- Contact the maintainer privately first (repository owner: AramCZ / Purple Controller). If a private channel is not yet listed, open a minimal issue asking for a private contact channel without disclosing details.

Please include: what is affected, impact, reproduction steps, and any suggested fix.

## Security model (v0.1)

### What we protect
- The integrity of the OSTree repository metadata and published artifacts.
- The signing keys used to trust the repository.
- The CI pipeline (so untrusted code cannot steal secrets or publish artifacts).

### Key rules

1. **Never commit private keys.**
   - GPG private keys and GitHub App private keys must never be in the repo.
   - `.gitignore` excludes common key/build artifacts (`gpg/`, `*.key`, `repo/`, build dirs).

2. **Separate building from signing.**
   - Building an app can involve third-party sources. Signing is a trust operation.
   - Only trusted maintainers/build environments hold signing keys.
   - The publish step should use already-built artifacts; signing happens after review.

3. **Never execute untrusted manifests in privileged workflows.**
   - PR validation parses manifest *data* only (`scripts/validate_manifests.py`).
   - CI validation does **not** run `flatpak-builder` build commands and does **not** run scripts referenced by manifests.

4. **No secrets for untrusted pull requests.**
   - Validation workflow uses `contents: read` only and requires no secrets.
   - Workflows that may handle secrets must not run on untrusted fork PR code.

5. **Validate all uploaded metadata.**
   - Manifest syntax/structure/IDs/duplicates/filename consistency are checked.
   - Sources should be pinned with checksums (reviewed manually).

6. **Isolated build environments.**
   - Builds run in isolated Flatpak builder environments (and should run on trusted machines/CI jobs).

7. **No automatic publishing of unreviewed applications.**
   - A passing validation check is not approval.
   - A human maintainer reviews and publishes.

## Permission transparency

Flatstore documents permissions clearly and does not hide or downplay them. Extra permissions do not automatically mean malware, but they must be disclosed. Flatstore cannot change permission warnings shown by external software centers.

## Known v0.1 limitations

- No automated malware scanning.
- No sandbox for executing arbitrary app behavior during review.
- Community submission process is manual.
- Hosting/signing infrastructure is still being hardened (localhost-first development).

We will document changes to the security model as the project evolves.
