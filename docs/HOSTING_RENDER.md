# Hosting

Flatstore's website, `.flatpakrepo` file, signed OSTree repository, and app files are all served from one URL:

**`https://flatstore.purplecontroller.com/`**

Everything is static and hosted on **Cloudflare R2** (bucket `flatstore`) using the custom domain `flatstore.purplecontroller.com` attached to that bucket. No servers, Workers, or Render deployment are required — your PC only needs to be online when you publish.

- `site/` contains the website source (HTML, CSS, JS, generated catalog/metadata/icons) and `flatstore.flatpakrepo`.
- `repo/` is generated locally: it contains staged website files plus the signed OSTree repository (`summary`, `summary.idx`, `objects/`, etc.). Signing is done locally with GPG before upload.
- `./scripts/upload-r2.sh` uploads the contents of `repo/` to the R2 bucket, publishing the website and the Flatpak repo together.

The `.flatpakrepo` file (`https://flatstore.purplecontroller.com/flatstore.flatpakrepo`) has `Url=https://flatstore.purplecontroller.com` and embeds only the public GPG key.

Keep signing local: never put the GPG private key or `.r2.env` in Git, R2, or GitHub Actions. See [MAINTENANCE.md](MAINTENANCE.md) for publishing steps.
