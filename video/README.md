# PEACE introduction video

A narrated, captioned walkthrough of the live app (1920×1080, 3 min 2 s), recorded with a scripted browser. The published copies are in `media/` and play on the app's Start tab. The rest of the build output is not kept in the repository.

| File | What it is |
|---|---|
| `record.js` | Drives the live app in Chromium (Playwright). It adds the captions, pointer, highlights and title cards, and saves timestamped frames. |
| `assemble.py` | Turns the frames into `peace_intro.mp4` and the subtitles `peace_intro.srt` (ffmpeg). |
| `voiceover.py` | Cuts the narration recording into sentences, places each where the video shows it (holding frames where the voice needs more time), cleans and levels the audio, and writes the narrated `peace_intro_vo.mp4` and re-timed `peace_intro.srt`. |
| `peace_intro_narration.md` | Voice-over script timed to the silent cut, with pronunciation notes. |
| `peace_intro_script_print.html` | The same script as 14 numbered blocks in large type, for reading aloud. |
| `peace_intro.srt` | Subtitles matching the on-screen captions, timed to the narrated video. |

## Rebuild

Needs Node with Playwright and Chromium, Python 3, and ffmpeg.

```bash
node video/record.js
```

```bash
python3 video/assemble.py
```

```bash
python3 video/voiceover.py RECORDING --publish
```

RECORDING is the narration read in one take (the 14 blocks of the script in order, about 2 s apart). The recording is not kept in the repository. The sentence cut points in `voiceover.py` (`PIECES`) belong to the current recording: a new recording needs new cut points, and changed scenes need new video moments.

`voiceover.py --publish` also writes the files the Start tab plays: `media/peace_intro_1080.mp4` (desktop), `media/peace_intro_720.mp4` (screens up to 900 px wide) and `media/peace_intro_poster.jpg`. The player downloads nothing until someone presses play. If the scenes change, update the transcript under the player in `src/template.html`, which is written by hand from `peace_intro.srt`. Then rebuild the app.

`record.js` records https://ldbotto.github.io/peace-tool/ by default. To record another copy, set `PEACE_URL`, for example a local `index.html` as a `file://` address. Recording takes about 3 minutes. The frames, timing files and MP4 are written to `video/` and ignored by git.

After a change to the app or to the scenes, check the narration timings in `peace_intro_narration.md` against the silent cut's captions, and the video moments in `voiceover.py`.
