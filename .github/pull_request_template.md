## Summary

Describe what this PR changes (new app or update — updates also require a PR and review; see [Submitting an app](https://github.com/AramCZdev/flatstore/blob/main/docs/SUBMITTING_APPS.md)).


<!-- Check [ ] with [X] -->


## App/manifest checklist (if applicable)

- [ ] Manifest path: `apps/<app-id>/<app-id>.yml`
- [ ] App ID is reverse-DNS and filename matches
- [ ] Sources are pinned (URLs + checksums) where applicable
- [ ] AppStream metadata includes license and OARS age suitability descriptors (required for new apps; otherwise a Flatstore default rating applies)
- [ ] I ran `python3 scripts/validate_manifests.py apps` locally

## Permission transparency

List `finish-args` / permissions in plain language:

> "This application has access to parts of your system beyond the standard Flatpak sandbox." (use when applicable)

- 

## AI usage disclosure (required)

- **AI used:**
<!-- Please only select one -->
    - [ ] Yes
    - [ ] No

<!-- Please do not answer the questions if you selected no -->
- **Model/tool:** (e.g. Big Pickle (opencode), GPT-4o, Claude, etc.)
- **What AI was used for:** 
- **What I personally reviewed/verified:** 

I confirm this submission is **not fully AI-generated** and I understand and take responsibility for the changes.

## Developer Identity

<!-- Please only select one here -->
- [ ] I am the owner/maintainer of this app
- [ ] I am a contributor that got permission/the licence allowed me to redistribute

If you selected **owner/maintainer**, verify ownership by creating this file on your app's official website:

- `https://<your-site>/.well-known/flatstore-verification`
- Contents: your app ID only (reverse-DNS), e.g. `com.example.MyApp`

If you do not comply, the app will be marked as **community-maintained**.

