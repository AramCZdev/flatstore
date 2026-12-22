# Hosting Flatstore on Render

Flatstore's website is plain HTML, CSS, JavaScript, and JSON. Render serves it directly from `site/` without a build step. The Render Blueprint is in [`render.yaml`](../render.yaml).

## Deploy

1. Connect the GitHub repository to a new Render Static Site.
2. Select `main` as the branch and `Production` as the environment.
3. Use these settings (also defined in `render.yaml`):

   - **Name:** `flatstore`
   - **Root Directory:** `site`
   - **Build Command:** `echo "No build step"`
   - **Publish Directory:** `.`

4. Create the site and use its `onrender.com` URL. The README and install guide currently use `https://flatstore.onrender.com/`; update them if Render assigns a different URL or when you add a custom domain later.

The site URL is public by default. Render's Hobby workspace includes 5 GB of monthly outbound bandwidth. If the quota is exceeded without a payment method, Render suspends the workspace's services until the next month.

## Flatpak repository

This service publishes the website and catalog from `site/` only. It does not publish the signed OSTree repository under `repo/`; that directory is generated locally and ignored by Git. App install/update URLs still need a separate host that serves the OSTree files.

Do not put the GPG private key in Render or Git. Build and sign on a trusted machine, then publish signed repository files separately. The manual GitHub Actions workflow can build an unsigned repository artifact, as described in [MAINTENANCE.md](MAINTENANCE.md).
