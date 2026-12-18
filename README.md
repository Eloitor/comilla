# Silent Prompt

Type with your lips in **English** or **Español**. Silent Prompt uses the Mac camera. It reads lip movements on this Mac and types directly into the selected field. It does not use a microphone or the clipboard.

Lip reading is experimental. The model can miss words or predict a different sentence. Check the text before you send it. Use this build for private study. See [test results](#test-results) and [model terms](#models-and-terms).

## Start dictation

1. Open **Silent Prompt** and choose a language.
2. Click **Enable direct typing**. In **System Settings → Privacy & Security → Accessibility**, turn on **Silent Prompt**. If it is missing, add the app from `~/Applications`.
3. Click the field or terminal prompt where you want the words.
4. Press **Ctrl P** or **⌘P**. Allow camera access the first time.
5. Face the camera in good light. Wait for the lip preview. Mouth a short sentence at a natural pace.
6. Watch the words appear in the field. Pause between sentences. Press the shortcut again to stop the camera and finish the last words.

In a text field, the first update replaces selected text. Later updates continue at the new cursor position. In an Orca terminal, the shell or prompt controls the cursor. Put the cursor where you want the text. Leave it there until dictation stops. Silent Prompt never presses Return.

- **Typing needs Accessibility.** You can start recording before you grant access. Silent Prompt keeps the result in memory. Stop dictation and click **Enable** in the floating bar. Turn on **Silent Prompt** in Accessibility. Return to the field and click **Insert**.
- **Change of focus.** If the field changes, Silent Prompt stops typing. It also checks the cursor in normal text fields. Press the shortcut to finish. Click the field you want, then click **Insert** in the floating bar. Only the remaining words go into that field. If the bar closes, open the window from the menu bar and choose **Insert in a field…**.
- **Start from the window.** Click **Start dictation**. Click a field, then click **Start** in the floating bar.
- **Try the camera.** Click **Preview** to try dictation inside the app. Preview needs only camera access. To send the result to another app, enable direct typing and use **Insert in a field…**.
- **Cancel.** Click **×** to discard the remaining words. Words already in the field stay there. The app stops at two minutes. It cancels if the camera disconnects or it loses sight of the face for 12 seconds.
- **Shortcuts.** Turn off **Ctrl P** to restore terminal history. Turn off **⌘P** to restore Print. You can use either shortcut on its own. To quit, open the menu bar icon and choose **… → Quit Silent Prompt**.

## Use saved phrases

For repeated prompts, click **Saved phrases**. Enter one phrase per line. Use distinct phrases that take less than ten seconds to say. Spell out numbers. Click **Save** with **Match only these phrases** on.

Mouth one saved phrase. Pause for about a second before the next one. Silent Prompt waits for the pause or the stop command to match a complete phrase. It types the saved spelling, capitalization and punctuation. It skips weak or close matches. It can still select the wrong phrase.

Each language has its own list of up to 50 phrases. Turn off **Match only these phrases** to return to free dictation. Click **Clear** and **Save** to remove a list.

## How it works

When the app opens, it starts the bundled MLX helper with empty input. This lets macOS check the helper before the first session. The helper exits. The camera stays off.

During dictation, the camera sends video frames to Apple Vision. The app looks for exactly one face. It keeps 88 × 88 grayscale mouth images in memory and samples them at 25 frames per second. It sends these images to the helper through a local pipe. The helper loads the selected model once per session.

Free dictation starts checking after about 0.8 seconds of movement. It checks again about every 0.4 seconds. The app waits for successive readings to agree before it types. If the model changes a word, the app waits for more context. A pause or stop sends the last words. If the model falls behind, the app skips older drafts and keeps each complete phrase. It splits long stretches of speech near closed lips. Actual delays depend on the Mac and the speaker.

The app needs no server, account or network connection at runtime. It does not save clips or a transcript history. The last result stays in memory until you clear it, start again or quit. It stores settings and saved phrases in local preferences. With Accessibility enabled, it checks the focused field, selection and resulting text. It skips secure fields and secure keyboard input. Some editors do not support direct insertion.

## Build and run

Use an Apple silicon Mac with macOS 26.2 or later, Swift 6.3 or later, Xcode with Icon Composer support and [uv](https://docs.astral.sh/uv/). The bundled MLX runtime sets the minimum OS version.

```sh
Scripts/build.sh
open ".build/Silent Prompt.app"
```

The first build downloads the model files and Python build tools. It checks the SHA-256 digests, converts the weights to half precision, builds the Swift app and C++ helper, compiles the layered icon and signs the bundle locally. Python is only needed for the build. The complete app is about 920 MiB. Move it to `~/Applications` before granting permissions. A new local signature may require you to grant access again.

If Accessibility is on but the updated app still shows **Enable direct typing**, the permission can belong to the [previous local build](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements). In **System Settings → Privacy & Security → Accessibility**, select only **Silent Prompt**. Click **−**. Click **+** and choose `~/Applications/Silent Prompt.app`. Turn its switch on. Reopen the app window. Check for **Start dictation** or **Insert in a field…**.

## Run the checks

Quit the running app first to release both shortcuts. Build the bundle before running the video checks. Install FFmpeg for the test clips.

```sh
swift test
Scripts/test.sh
SILENT_PROMPT_AX_TESTS=1 Scripts/test.sh
```

The first command runs local tests. The script also checks CTC decoding and downloads public test videos with pinned checksums. It strips audio and uses the original frame timestamps. It waits for each draft so a slow model cannot skip a test case. Both languages must produce multiple updates before stop. The last command adds an isolated Mac text field and a secure field. It needs an unlocked desktop and Accessibility access for the test runner. The tests do not activate the camera or change system permissions.

## Test results

The following checks used one Mac. These small samples do not predict accuracy for a new speaker. A muted video shows someone who spoke aloud. A silent clip shows someone who mouthed the words without sound.

| Real-time replay | First words | Updates before stop | Last words after stop |
| --- | ---: | ---: | ---: |
| English, 4.0 s clip | 1.22 s | 4 | 0.15 s |
| Spanish, 5.0 s clip | 3.81 s | 2 | 0.46 s |

These checks used a muted video in place of the camera. The test sent the shortcut events to the app and used a local Mac text view in place of another app. It started the clip three seconds after launch. Times start at the first frame. The English example matched the reference. The Spanish example missed the opening “Y”.

In an isolated Orca terminal, **Ctrl P** started and stopped a replay of the muted English clip. The prompt received three updates before stop. The last words arrived 0.15 seconds after stop. The text received by the terminal and the line on screen both matched the sentence. A separate check sent six groups of English and Spanish text with accents and punctuation.

Other checks used **⌘P** with focused fields in a native Mac app and a Chromium rich-text editor. WebKit text areas and rich-text editors also accepted successive updates.

| Additional recognition checks | Result |
| --- | --- |
| 20 English LRS3 clips | 40 word edits across 132 reference words with complete clips. A simulation of live updates needed 39. |
| 20 muted Spanish clips | 89 edits across 143 reference words with complete clips. A simulation of live updates needed 87. |
| 63 silently mouthed English clips | 579 edits across 648 reference words with complete clips. A simulation of live updates needed 590. |
| Saved phrases on 68 silent English clips from four speakers | 43 correct matches, 20 rejected and 5 over the length limit. |
| Saved phrases on 20 muted Spanish clips | 17 correct matches and 3 rejected. |

The free dictation checks used prepared mouth crops. The simulation compared predictions every ten frames. It left earlier words in place and skipped previews that would arrive after the clip ended. The results show why free dictation needs review, especially for silent speech.

The saved phrase checks included the answer in each list. The English list had 44 entries. The Spanish list had 20. A separate test with each answer removed produced four false matches in 88 trials. The silent English videos show only the lips. Those checks used rescaled and padded crops directly in the recognizer. The full-face video tests used Vision. Neither test measures the user's live camera.

## Models and terms

- English uses [Auto-AVSR](https://github.com/mpc001/auto_avsr) and these [visual weights](https://huggingface.co/nguyenvulebinh/auto_avsr_visual_trlrwlrs2lrs3vox2avsp_base). The authors distinguish the code license from the training data terms for the weights.
- Spanish uses the [Ma, Petridis and Pantic model](https://github.com/mpc001/Visual_Speech_Recognition_for_Multiple_Languages) and its Spanish language model. The [license](Resources/Licenses/Spanish.txt) limits use to research and private study. Review the terms before any distribution or commercial use.
- The app bundles [MLX](https://github.com/ml-explore/mlx). Third-party notices are in [Resources/Licenses](Resources/Licenses). Model URLs and hashes are in [Scripts/models.py](Scripts/models.py).

## Evaluation material

The build contains no test footage. The test script uses a [TorchAudio face clip](https://download.pytorch.org/torchaudio/doc-assets/avsr/original.gif), the [MultiVSR English example](https://github.com/Sindhu-Hegde/multivsr) and [Wikitongues, Azariah speaking Spanish](https://commons.wikimedia.org/wiki/File:WIKITONGUES-_Azariah_speaking_Spanish.webm). The Spanish test excerpt runs from 6.689 to 11.769 seconds. The script resizes it and samples it at 25 fps.

Additional checks used [Wikitongues, Regina speaking Spanish](https://commons.wikimedia.org/wiki/File:WIKITONGUES-_Regina_speaking_Spanish.webm), [LRS3 test clips](https://huggingface.co/datasets/mattymchen/lrs3-test) and the [TaL corpus](https://ultrasuite.github.io/data/tal_corpus/). Both Wikitongues videos are by Wikitongues via Wikimedia Commons under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The checks used cropped excerpts. See Ribeiro et al. (2021), *TaL: a synchronised multi-speaker corpus of ultrasound tongue imaging, audio, and lip videos*, IEEE SLT.
