# Release Comilla

The release recognizes English only. Keep the Spanish beta separate. The DMG contains no model weights or Python runtime. The app asks before downloading the English model. The source ZIP is for contributors.

## Check the changes

1. Set the version and build in [Info.plist](../Resources/Info.plist). Update the changelog and both READMEs. Check the minimum OS against the bundled MLX libraries.
2. Run the [contributor checks](../CONTRIBUTING.md). Test English in a clean source build. Test the separate beta before changing Spanish. Check that the release still shows English only after a beta install.
3. Verify model and library terms. Check the current files and full history for credentials, model weights, test clips and private data before making a repository public. Commit the reviewed changes.
4. Run `Scripts/release.sh` from a clean checkout. It writes the source ZIP and SHA-256 file under `dist`. Extract to a fresh folder and test the [source instructions](../README.md#build-from-source).

## Make a local disk image

Run `Scripts/dmg.sh` on an Apple silicon Mac with the [build tools](../README.md#build-from-source). It builds a separate app under `.build/dmg`. It creates the background, the Finder window and the Applications shortcut. It checks the disk image, mounts it read-only and verifies the app signature and shortcut. The script creates no tag and publishes nothing.

```sh
cd dist
shasum -a 256 -c Comilla-0.3.0.dmg.sha256
shasum -a 256 -c Comilla-0.3.0-source.zip.sha256
hdiutil verify Comilla-0.3.0.dmg
unzip -l Comilla-0.3.0-source.zip
```

The local disk image uses ad hoc app signing. It gives the app no verified publisher identity. Keep this copy for testing.

## Sign for distribution

Use a [Developer ID Application](https://developer.apple.com/developer-id/) certificate and a saved `notarytool` keychain profile. Review Apple’s [signing guidance](https://developer.apple.com/forums/thread/128166), [camera entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.device.camera) and [notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). Store secrets outside the repository.

1. Set `COMILLA_SIGNING_IDENTITY` to the full Developer ID Application identity. Set `COMILLA_NOTARY_PROFILE` to the profile name.
2. Run **`Scripts/dmg.sh --notarize`** only when ready to submit the disk image to Apple. This signs the libraries, helper, app and image. It uses the hardened runtime for executable code. It waits for the notarization result and staples the ticket to the DMG.
3. Check `xcrun stapler validate dist/Comilla-0.3.0.dmg`. Verify the checksum again after stapling.
4. Test a downloaded copy on a clean Mac. Check Gatekeeper, the Finder layout, the Applications shortcut, model progress, cancellation, retry, camera access, direct typing and an upgrade. Test dictation offline after model setup.
5. Update preview notices only after verification. Publish the matching tag, disk image, source archive and both checksums together. Include the [model terms](models.md) and [known limits](evaluation.md). Enable private security reports.
