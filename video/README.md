# PEACE introduction video

A narrated, captioned walkthrough of the live app (1920×1080). The published copies are in `media/` and play on the app's Start tab. The recorded frames and audio are not kept in the repository.

| File | What it is |
|---|---|
| `narration.json` | The script, one entry per sentence: name, on-screen caption and, where it differs, the text to be read aloud. |
| `voice.ps1` | Reads the script with a voice built into Windows: one WAV per sentence in `video/voice/`. |
| `scenario.js` | The walkthrough: captions, pointer, highlights, title cards and what is clicked. |
| `record.R` | Runs the walkthrough on the live app in Chrome, paced by the narration, and saves the frames, `timeline.json` and the subtitles `peace_intro.srt`. |
| `encode.R`, `encode.html` | Join frames and narration into the MP4 files and the poster in `media/`, with Chrome's own encoders. |
| `peace_intro_script_print.html` | The script in large type, for reading aloud. |
| `record.js`, `assemble.py`, `voiceover.py` | The earlier version (Node, Python and ffmpeg), which made the first video. Not used now. |

## Rebuild

Needs Windows, Chrome, and R with `chromote`, `httpuv` and `jsonlite`. Nothing else is installed.

```powershell
powershell -ExecutionPolicy Bypass -File video/voice.ps1
```

```powershell
Rscript video/record.R
```

```powershell
Rscript video/encode.R
```

Recording takes as long as the video (about 7 minutes); encoding takes a few minutes. `record.R` records https://ldbotto.github.io/peace-tool/; set `PEACE_URL` to record another copy. Paths assume the repository is in `C:/Users/u0453687/peace_tool`; set `PEACE_VIDEO` to the `video` folder elsewhere.

**A person's voice.** Record each sentence as a WAV (16-bit) and save it in `video/voice/` under the name in `narration.json`, replacing the computer voice. Then run `record.R` and `encode.R`: the scenes adjust to the length of each sentence.

After a change to the script or scenes, update the transcript under the player, the topic times (`CH`, from `peace_intro.srt`) and the video length in `src/template.html`, then rebuild the app. The sentence with the main result (`main`) quotes a number from the app: check it when the data change.
