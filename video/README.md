# PEACE introduction video

A captioned walkthrough of the live app (1920×1080, about 2 min 50 s, no audio), recorded with a scripted browser. The MP4 is not kept in the repository; rebuild it with the steps below.

| File | What it is |
|---|---|
| `record.js` | Drives the live app in Chromium (Playwright). It adds the captions, pointer, highlights and title cards, and saves timestamped frames. |
| `assemble.py` | Turns the frames into `peace_intro.mp4` and the subtitles `peace_intro.srt` (ffmpeg). |
| `peace_intro_narration.md` | Voice-over script timed to the current cut, with pronunciation notes. |
| `peace_intro.srt` | Subtitles matching the on-screen captions. |

## Rebuild

Needs Node with Playwright and Chromium, Python 3, and ffmpeg.

```bash
node video/record.js
```

```bash
python3 video/assemble.py
```

`record.js` records https://ldbotto.github.io/peace-tool/ by default. To record another copy, set `PEACE_URL`, for example a local `index.html` as a `file://` address. Recording takes about 3 minutes. The frames, timing files and MP4 are written to `video/` and ignored by git.

After a change to the app or to the scenes, check the narration timings in `peace_intro_narration.md` against the new `peace_intro.srt`.
