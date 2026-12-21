# Security and privacy reports

[Report a vulnerability privately](https://github.com/IgnacioNavarro/comilla/security/advisories/new). Keep exploit details out of public issues.

Include the app version, macOS version, installation method, expected result and the smallest steps that reproduce the problem. Use a test field with invented text. Omit real transcripts, camera images, credentials, personal file paths and app backups.

If Comilla types in the wrong field, press the shortcut to stop. Quit it from the menu bar. Revoke its Accessibility access in **System Settings → Privacy & Security** while you investigate.

## Verify the download

Download the [disk image](https://github.com/IgnacioNavarro/comilla/releases/download/v0.4.0/Comilla-0.4.0.dmg) and [SHA-256 file](https://github.com/IgnacioNavarro/comilla/releases/download/v0.4.0/Comilla-0.4.0.dmg.sha256) into Downloads. Run these checks in Terminal.

```sh
cd ~/Downloads
shasum -a 256 -c Comilla-0.4.0.dmg.sha256
spctl --assess --type open --context context:primary-signature -vv Comilla-0.4.0.dmg
```

Look for `OK` and `source=Notarized Developer ID`. The app and disk image both carry Apple notarization tickets. If either check fails, stop. Download a fresh copy from the [release page](https://github.com/IgnacioNavarro/comilla/releases/tag/v0.4.0). Leave macOS security checks on.

Review the build scripts before building from source. Source builds sign the app locally. Both installation paths check the model files before use. Source builds also check the pinned Python packages.
