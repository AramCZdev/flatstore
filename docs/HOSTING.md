# Hosting

Flatstore's website, `.flatpakrepo` file, signed OSTree repository, and app files are all served from one URL:

**`https://flatstore.purplecontroller.com/`**

Everything is static and hosted on **Cloudflare R2** (bucket `flatstore`) using the custom domain `flatstore.purplecontroller.com` attached to that bucket. No servers, Workers, or Render deployment are required — your PC only needs to be online when you publish.

- `site/` contains the website source (HTML, CSS, JS, generated catalog/metadata/icons) and `flatstore.flatpakrepo`.
- `repo/` is generated locally: it contains staged website files plus the signed OSTree repository (`summary`, `summary.idx`, `objects/`, etc.). Signing is done locally with GPG before upload.
- `./scripts/upload-r2.sh` uploads the contents of `repo/` to the R2 bucket, publishing the website and the Flatpak repo together.

The `.flatpakrepo` file (`https://flatstore.purplecontroller.com/flatstore.flatpakrepo`) has `Url=https://flatstore.purplecontroller.com` and embeds only the public GPG key.

Cloudflare configuration (one-time):
- **Redirect Rule** on `purplecontroller.com`: `https://flatstore.purplecontroller.com/` (exact) → `https://flatstore.purplecontroller.com/index.html` (301), because R2 has no default index document.
- **Cache Rule** on `purplecontroller.com`: match `URI Full` **wildcard** `https://flatstore.purplecontroller.com/*` (or Custom filter expression `(http.host eq "flatstore.purplecontroller.com")`), **Cache eligibility: Eligible for cache**, **Edge TTL: Use Cache-Control from origin**, **Browser TTL: Respect origin**. Required because OSTree files (`.filez`, `.dirtree`, etc.) aren't in Cloudflare's default cached extensions — without it every object hits R2 origin and downloads are slow. Keep **Development Mode off** (Caching → Configuration).
- `./scripts/upload-r2.sh` sets `Cache-Control` headers: immutable 1-year caching for `objects/*` (content-addressed OSTree objects) and 60-second caching for website/metadata files. If you ever need to re-apply headers to older objects, run `R2_REFRESH_HEADERS=1 ./scripts/upload-r2.sh` once.

Signing and uploading are automated on `main` by `.github/workflows/publish.yml` using encrypted repository secrets. Never put the GPG private key or `.r2.env` in Git or R2. See [MAINTENANCE.md](MAINTENANCE.md) for the required secrets/variables and the local fallback.
