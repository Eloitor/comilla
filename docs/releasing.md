# Make a source release

1. Set the version and build number in [Info.plist](../Resources/Info.plist). Update the changelog and both READMEs. Check the minimum OS against the bundled MLX libraries.
2. Follow the [contributor checks](../CONTRIBUTING.md). Build both languages. Test a new installation and an upgrade. Check the app icon, menu bar, permissions, shortcuts, direct typing and practice.
3. Review the diff and the files Git tracks. Check the whole history for secrets or restricted files before making a repository public. Commit the release changes.
4. Run `Scripts/release.sh` from a clean checkout. It writes the ZIP and SHA-256 file under `dist`. It creates no tag and publishes nothing.
5. Inspect the archive. Check the license files and executable scripts. Exclude models, videos, local apps, signing keys and personal data.
6. Verify the checksum from the output directory. Extract to a new folder. Run the [installation steps](../README.md#install) from that copy.

```sh
cd dist
shasum -a 256 -c Comilla-0.3.0-source.zip.sha256
unzip -l Comilla-0.3.0-source.zip
```

For publication, use the reviewed commit and matching version tag. Include the two release files and [model restrictions](models.md) in the release notes. Enable private security reports before accepting reports.

## Binary distribution

The installer uses a local ad hoc signature. It gives the app no verified publisher identity. Keep the release source-only until you have checked rights to ship each bundled file. Public Mac binaries need a separate distribution process. See Apple’s [Developer ID](https://developer.apple.com/developer-id/) and [notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

Before offering a packaged app, sign the helper, libraries and app with a stable Developer ID Application identity. Use the hardened runtime with the necessary camera entitlement. Submit the distribution artifact for notarization. Staple and validate the ticket. Verify Gatekeeper, camera access and typing on a clean Mac and after an update. Keep signing keys outside this repository.
