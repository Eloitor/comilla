# Changelog

## 0.3.0 · Build 4 · 2026-12-18

- Renamed Silent Prompt to Comilla. Added the smiling quotation marks to the app and menu bar. Kept the bundle identifier so upgrades can reuse preferences.
- Added a first-run guide for the camera, direct typing and practice. Added recovery steps for stale Accessibility permissions.
- Added a local installer that verifies downloads, builds the app and backs up the old copy.
- Added support for installations with one language when a model host is unavailable. The language picker shows the installed languages.
- Added English and Spanish setup instructions, a test guide and source release checks.

**Upgrade note.** Quit Silent Prompt first. Run `Scripts/install.sh`. After the update, macOS may ask for permissions again. [Reconnect the current copy](docs/guide.md#the-switch-is-on-but-typing-is-off).

**Known limits.** Free dictation can produce incorrect words. Some editors do not support direct insertion. The Spanish model host can limit downloads. See [recognition results](docs/evaluation.md) and [model terms](docs/models.md).
