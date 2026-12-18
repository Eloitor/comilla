# Security and privacy reports

If the repository offers **Security → Report a vulnerability**, use that [private channel](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately). If no private channel is available, ask the maintainer to enable one. Keep exploit details out of public issues.

Include the app version, macOS version, installation method, expected result and the smallest steps that reproduce the problem. Use a test field with invented text. Omit real transcripts, camera images, credentials, personal file paths and app backups.

If Comilla types in the wrong field, press the shortcut to stop. Quit it from the menu bar. Revoke its Accessibility access in **System Settings → Privacy & Security** while you investigate.

The current release ships as source. Install from a trusted copy. Compare the release checksum with a value from a trusted channel. Review the build scripts before running them. The installer checks hashes for its model downloads and pinned Python packages. A local app signature does not establish a publisher’s identity.
