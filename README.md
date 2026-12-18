# Silent Prompt

Use a Mac camera to type with lip movements. Choose **English** or **Español**. Recognition runs on the Mac. The app does not open the microphone.

This is an experimental tool for private study. Lip reading can miss words or produce a different sentence. Always check the text. See [test results](#test-results) and [model terms](#models-and-terms).

## Dictate

1. Open **Silent Prompt**. Click the mouth icon in the menu bar to reopen the window.
2. Select a language. The app remembers your choice.
3. For automatic insertion, click **Enable**. Allow **Silent Prompt** in **System Settings → Privacy & Security → Accessibility**. You can also leave access off to review and copy the result.
4. Click in a text field. Select any text you want to replace.
5. Press **⌘P**. Allow camera access the first time.
6. Face the camera in good light. Wait for the mouth preview. Mouth one short sentence at a natural pace.
7. Press **⌘P** again. The camera stops. The app then reads the clip and shows the result.

The shortcut replaces Print while the app runs. Turn off **Use ⌘P to start and stop** to restore Print. To quit, open the window and choose **… → Quit Silent Prompt**.

- Use **Start dictation** in the window to try a phrase without an external text field.
- Click **×** to discard a recording. The app stops automatically at two minutes. It cancels if the camera disconnects or it loses the face for 12 seconds.
- Turn off **Insert at the cursor** to review text first. The app also keeps text for review if the original field or selection changes, or the field blocks insertion.
- Click **Open** on the floating indicator to edit or copy the last result. Edits here do not change text the app already inserted.
- The app never presses Return. It changes the clipboard only when you click **Copy**.

## Use saved phrases

For repeated prompts, click **Phrases**. Enter one phrase per line. Use distinct phrases that take less than ten seconds to say. Spell out numbers. Click **Save** with **Match only these phrases** on.

The app now compares your mouth movements with the saved lines for the selected language. It returns the original spelling, capitalization and punctuation. It rejects weak or close matches. It can still select the wrong phrase, especially if you mouth something outside the list.

Each language has its own list of up to 50 phrases. Turn off **Match only these phrases** to return to free dictation. Click **Clear** and **Save** to remove a list.

## Privacy and permissions

The app requests Camera when you start dictation. Accessibility is optional. The **…** menu opens the relevant system settings.

The camera sends video frames to Apple Vision. The app looks for exactly one face. It keeps 88 × 88 grayscale mouth images in memory and samples them at 25 frames per second. It sends these images to the bundled MLX helper through a local pipe. The helper exits after each dictation. No server, account or network connection is needed at runtime.

The app does not save clips or a transcript history. The last result stays in the window until you clear it, start again or quit. It stores your settings and any phrases you explicitly save in local preferences. With automatic insertion on, it reads the focused field to check the selection and the edit. It skips secure fields and secure keyboard input.

## Build and run

Use an Apple silicon Mac with macOS 26.2 or later, the Swift 6.3 toolchain, Apple command line tools and [uv](https://docs.astral.sh/uv/). The bundled MLX runtime sets the minimum OS version.

```sh
Scripts/build.sh
open ".build/Silent Prompt.app"
```

The first build downloads the model files and Python build tools. It checks SHA-256 digests, converts the weights to half precision, builds the Swift app and C++ helper, then signs the bundle locally. Python is only needed for the build. The complete app is about 920 MiB. Move it to `~/Applications` before granting permissions. A new local signature may require you to grant access again.

## Run the checks

Quit the running app first to release ⌘P. Build the bundle before running the video checks. Install FFmpeg for the test clips.

```sh
swift test
Scripts/test.sh
SILENT_PROMPT_AX_TESTS=1 Scripts/test.sh
```

The first command runs local tests. The script also checks CTC decoding and downloads public test videos with pinned checksums. It strips audio before it runs both recognizers. The last command adds a separate Mac text field and a secure field if the test runner has Accessibility access. The tests do not activate the camera or change system permissions.

## Test results

The following checks used this Mac. These small samples do not predict accuracy for a new speaker.

| Check | Result |
| --- | --- |
| Free dictation on a muted English clip | All words matched the reference, ignoring case. |
| Free dictation on a muted Spanish clip | The opening words were wrong. The rest included “yo soy de Honduras”. |
| Free dictation on 20 English LRS3 mouth clips | 40 word edits across 132 reference words. |
| Free dictation on 8 fast Spanish clips from one speaker | 81 word edits across 96 reference words. |
| Free dictation on 20 silently mouthed English clips from one speaker | Even the best of three crop sizes needed 118 word edits across 154 reference words. |
| Saved phrases on 68 new silent English clips from four speakers | 43 correct matches, 20 rejected and 5 over the length limit. |
| Saved phrases on 20 new muted Spanish clips | 17 correct matches and 3 rejected. |

The saved phrase checks included the answer in each list. The English list had 44 entries. The Spanish list had 20. A separate test with each answer removed produced four false matches in 88 trials. The silent English videos show only the lips. Those checks used rescaled and padded crops directly in the recognizer. The full-face video tests used Vision. Neither test measures the user's live camera.

## Models and terms

- English uses [Auto-AVSR](https://github.com/mpc001/auto_avsr) and these [visual weights](https://huggingface.co/nguyenvulebinh/auto_avsr_visual_trlrwlrs2lrs3vox2avsp_base). The authors distinguish the code license from the training data terms for the weights.
- Spanish uses the [Ma, Petridis and Pantic model](https://github.com/mpc001/Visual_Speech_Recognition_for_Multiple_Languages) and its Spanish language model. The [license](Resources/Licenses/Spanish.txt) limits use to research and private study. Review the terms before any distribution or commercial use.
- The app bundles [MLX](https://github.com/ml-explore/mlx). Third-party notices are in [Resources/Licenses](Resources/Licenses). Model URLs and hashes are in [Scripts/models.py](Scripts/models.py).

## Evaluation material

The build contains no test footage. The test script uses a [TorchAudio face clip](https://download.pytorch.org/torchaudio/doc-assets/avsr/original.gif), the [MultiVSR English example](https://github.com/Sindhu-Hegde/multivsr) and [Wikitongues, Azariah speaking Spanish](https://commons.wikimedia.org/wiki/File:WIKITONGUES-_Azariah_speaking_Spanish.webm). The Spanish test excerpt runs from 6.689 to 11.769 seconds. The script resizes it and samples it at 25 fps.

Additional checks used [Wikitongues, Regina speaking Spanish](https://commons.wikimedia.org/wiki/File:WIKITONGUES-_Regina_speaking_Spanish.webm), [LRS3 test clips](https://huggingface.co/datasets/mattymchen/lrs3-test) and the [TaL corpus](https://ultrasuite.github.io/data/tal_corpus/). Both Wikitongues videos are by Wikitongues via Wikimedia Commons under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The checks used cropped excerpts. See Ribeiro et al. (2021), *TaL: a synchronised multi-speaker corpus of ultrasound tongue imaging, audio, and lip videos*, IEEE SLT.
