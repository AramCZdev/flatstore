# Flatstore

**Flatstore** is an independent Flatpak repository. Add it with the standard `flatpak` CLI and install apps from it — no custom client or package manager required.

> [!NOTE]
> Flatstore is in pre-release. Expect bugs

- **Website:** `https://flatstore.purplecontroller.com/`
- **Remote config:** `https://flatstore.purplecontroller.com/flatstore.flatpakrepo`
- **Flatpak repository:** `https://flatstore.purplecontroller.com` (hosted on Cloudflare R2)

## Install

```bash
flatpak remote-add --if-not-exists flatstore https://flatstore.purplecontroller.com/flatstore.flatpakrepo
flatpak install flatstore com.purplecontroller.helljump
flatpak install flatstore ai.isan.aramgpt
```

The `.flatpakrepo` file includes the public GPG key, so Flatpak verifies repository signatures automatically. Do not use `--no-gpg-verify`.

To update installed apps later:

```bash
flatpak update
```

See [docs/INSTALL.md](docs/INSTALL.md) for details.

## What Flatstore is (and is not)

Flatstore is:
- an OSTree-backed Flatpak repository you can add with the standard `flatpak` CLI
- a source for developer-maintained apps and reviewed community packages
- transparent about permissions

Flatstore is **not**:
- a desktop app store client
- a custom package manager or custom package format
- a place that automatically publishes unreviewed submissions

## Permission transparency

Flatstore prioritizes clear permission information.

Example wording we use:

> "This application has access to parts of your system beyond the standard Flatpak sandbox."

Requesting extra permissions does **not** mean an app is malicious. But permissions must never be hidden or downplayed. Flatstore cannot change how external software centers display warnings; we control the information we publish.

## Privacy

The website uses no accounts, advertising trackers, or analytics cookies. Read the [privacy policy](https://flatstore.purplecontroller.com/privacy.html) for details on download counts and hosting logs.

## Documentation

- [Install guide](docs/INSTALL.md)
- [Submitting an app](docs/SUBMITTING_APPS.md)
- [Contributing & AI policy](CONTRIBUTING.md)
- [Code of conduct](CODE_OF_CONDUCT.md)
- [Security policy](SECURITY.md)
- [App update policy](docs/UPDATE_POLICY.md)
- [Maintenance guide](docs/MAINTENANCE.md)
- [Hosting](docs/HOSTING_RENDER.md)

## License

MIT (see `LICENSE`).




boo
