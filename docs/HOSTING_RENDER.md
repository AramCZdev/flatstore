# Hosting

Flatstore has two separate static uploads:

1. **Website** (`site/`): plain HTML/CSS/JS/JSON, served by Render from `site/` using [`render.yaml`](../render.yaml) (`echo "No build step"`). Current site URL: `https://flatstore.onrender.com/`.
2. **Signed Flatpak repo** (`repo/`): generated locally, signed with GPG, and uploaded to your static repo host. Gitignored and never committed.

Keep signing local: never put the GPG private key in Render, Git, or GitHub Actions. See [MAINTENANCE.md](MAINTENANCE.md) for the build/sign steps.
