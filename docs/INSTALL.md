# Installing Flatstore

This guide explains how to add the Flatstore Flatpak repository and install apps from it.

## Prerequisites

- Linux with Flatpak installed

Check your Flatpak installation:

```bash
flatpak --version
```

## Add the repository

```bash
flatpak remote-add --if-not-exists flatstore https://flatstore.purplecontroller.com/flatstore.flatpakrepo
```

If you already added Flatstore before it moved to `flatstore.purplecontroller.com`, update the existing system remote (the `--if-not-exists` command above does not change an existing remote's URL):

```bash
sudo flatpak remote-modify --system --url=https://flatstore.purplecontroller.com flatstore
```

The `.flatpakrepo` file and the signed repository are served from Cloudflare R2 at `https://flatstore.purplecontroller.com`. It is a small INI-style config that tells Flatpak:
- the remote name/title
- the repository `Url` (`https://flatstore.purplecontroller.com`)
- optional `Homepage`/`DefaultBranch`
- `GPGKey=` (base64-encoded public key) so Flatpak can verify signatures

Because the public key is included, do **not** use `--no-gpg-verify` in the normal flow.

## Install an app

```bash
flatpak install flatstore com.purplecontroller.helljump
flatpak install flatstore ai.isan.aramgpt
```

Or browse the catalog at `https://flatstore.purplecontroller.com/` and copy the install command from an app's details.

Run an installed app:

```bash
flatpak run com.purplecontroller.helljump//stable
flatpak run ai.isan.aramgpt//stable
```

Specifying `//stable` avoids "app/.../master not installed" on setups that default to the `master` branch.

## Update apps

```bash
flatpak update
```

## Permissions

When installing, Flatpak/software centers may show permissions. Flatstore describes them plainly, for example:

> "This application has access to parts of your system beyond the standard Flatpak sandbox."

This does not mean the app is malicious. Read the permissions and decide based on trust.
