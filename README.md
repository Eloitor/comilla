<p align="center">
  <img src="docs/images/comilla.png" width="104" alt="Comilla’s smiling quotation marks">
</p>

<h1 align="center">Comilla</h1>
<p align="center">
  <strong>Type with your lips on a Mac.</strong><br>
  English and Spanish · Apple silicon · macOS 26.2+ · <a href="CHANGELOG.md">v0.3.0</a><br>
  <a href="README.es.md">Español</a> · <a href="#install">Install</a> · <a href="docs/guide.md">User guide</a> · <a href="docs/evaluation.md">Test results</a> · <a href="CONTRIBUTING.md">Contribute</a>
</p>

Click a text field. Press <kbd>Ctrl</kbd> + <kbd>P</kbd> and mouth a sentence. Comilla reads your lips with the camera. It types words at your cursor as the model settles on them. Press the same keys to stop. No microphone, clipboard or account required.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/ready-dark.png">
    <img src="docs/images/ready.png" width="364" alt="Comilla with the camera off, English and Spanish options and both shortcuts enabled">
  </picture>
</p>

**Experimental.** Different words can look the same on your lips. Silent speech is especially difficult. Comilla can miss words or get a whole sentence wrong. Start with [saved phrases](docs/guide.md#saved-phrases). Check the text before you send it or run a command. See the [measurements and limitations](docs/evaluation.md).

## Install

This is a **source release** for research and private study. Read the [model terms](docs/models.md) first. You build the app on your Mac. The source archive contains no model weights.

| You need | Details |
| --- | --- |
| Mac | Apple silicon, macOS 26.2 or later, and a camera |
| Tools | [Xcode](https://developer.apple.com/xcode/) 26.4 or later with Swift 6.3+ and [uv](https://docs.astral.sh/uv/getting-started/installation/) |
| First build | Internet access and about 6 GB free after Xcode. Both models download about 1.4 GB in total. The complete app takes about 922 MiB. |

1. Open Xcode once. Complete its setup. Select Xcode under **Settings → Locations → Command Line Tools**.
2. Install uv. If you have Homebrew, run `brew install uv` in Terminal.
3. Unzip `Comilla-0.3.0-source.zip` in Downloads. If you cloned the repository, open Terminal in its root and skip the first command below.
4. Quit any running copy of Comilla or Silent Prompt. Keep any unsent text first.

```sh
cd ~/Downloads/Comilla-0.3.0
Scripts/install.sh
open ~/Applications/Comilla.app
```

The installer checks downloaded files, builds the app and signs it locally. It backs up the old app during an update. It needs no administrator privileges. [Update, restore or remove Comilla](docs/guide.md#update-or-remove-comilla).

The installer tries both languages. If a host is unavailable, it can install just one. **Google Drive can limit Spanish downloads.** See [how to add Spanish](docs/models.md#add-spanish). Run `Scripts/install.sh both` to require both languages.

## First use

1. Choose **English** or **Español**. Allow **Camera** when prompted.
2. For direct typing, click **Open Accessibility Settings**. Turn on **Comilla** in **Privacy & Security → Accessibility**. You can also practice inside Comilla with just the camera.
3. Click **Done**. Click a field in another app or an Orca prompt. The first update can replace selected text.
4. Press **Ctrl P** or **⌘P**. Wait for the lip preview. Face the camera in good light. Mouth a short sentence such as “See you tomorrow.”
5. Keep the cursor in place. Pause between sentences. Press the shortcut again and wait for the last words. Comilla never presses Return.

Open the smiling quotes in the menu bar for settings. Choose **… → Setup…** to repeat the guide. Choose **… → About Comilla** to check the version.

| If this happens | Try this |
| --- | --- |
| No words appear in the field | Check Accessibility. If it is on, [reconnect this copy](docs/guide.md#the-switch-is-on-but-typing-is-off). |
| You switched fields | Stop dictation. Click the intended field. Click **Insert** in the floating bar for the remaining words. |
| A shortcut conflicts | Turn off **Ctrl P** for terminal history or **⌘P** for Print. Use the other shortcut or **Start dictation**. |
| A sentence comes out wrong | Use **Saved phrases**. Save one short sentence per line. Enable **Match only these phrases**. Pause after each phrase. |

## Privacy

Comilla works offline after installation. Camera frames and the last result stay in memory on your Mac. The app saves no clips or transcript history. It stores settings and saved phrases in local preferences. Clear sensitive phrases before you remove the app.

Accessibility lets Comilla read the active field and its selection. Comilla checks focus before writing. It refuses secure fields and secure keyboard input. Some editors do not support direct typing. The destination app controls what happens to text after insertion.

## Project

Read the [contributor guide](CONTRIBUTING.md) to build and test the app. See [how it works](CONTRIBUTING.md#how-it-works), the [release checklist](docs/releasing.md) and [security reporting instructions](SECURITY.md).

Comilla’s original source code is available under the [MIT License](LICENSE). The models, MLX and other third-party material have [separate terms](docs/models.md).
