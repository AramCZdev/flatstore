# Hosting

Flatstore uses two hosts:

1. **Website** (`site/`): HTML, CSS, JavaScript, catalog JSON, and metadata are served by Render from Git using [`render.yaml`](../render.yaml). The public website is `https://flatstore.onrender.com/`.
2. **Flatpak repository and app storage** (`repo/`): built and signed locally, then uploaded to Cloudflare R2. The public repository URL is `https://pub-ffff5c82c42b404b83336be0e132db76.r2.dev`.

The `.flatpakrepo` file is available from the website and points Flatpak clients to the R2 repository. See [MAINTENANCE.md](MAINTENANCE.md) for publishing steps.

Keep signing local: never put the GPG private key or `.r2.env` in Git, R2, or GitHub Actions.
