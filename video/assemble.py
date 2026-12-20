"""Turn the frames recorded by record.js into peace_intro.mp4 and peace_intro.srt (needs ffmpeg)."""
import json, os, re, html, subprocess
D = os.path.dirname(os.path.abspath(__file__))
t = json.load(open(os.path.join(D, 'frames.json'))); end = json.load(open(os.path.join(D, 'end.json')))
# each frame is held until the next one; the last until the recording stopped
with open(os.path.join(D, 'list.txt'), 'w') as f:
    for i in range(len(t)):
        d = (t[i + 1] - t[i]) if i + 1 < len(t) else max(1.0, end - t[i])
        f.write(f"file 'frames/f{i:05d}.jpg'\nduration {max(d, 0.001):.4f}\n")
    f.write(f"file 'frames/f{len(t) - 1:05d}.jpg'\n")
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', os.path.join(D, 'list.txt'),
                '-vf', 'fps=30,format=yuv420p', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-movflags', '+faststart',
                os.path.join(D, 'peace_intro.mp4')], check=True)
# subtitles: each caption until the next caption change
t0 = t[0]; E = end - t0
ev = [(max(0, ts - t0), fn, html.unescape(re.sub('<[^>]+>', '', re.sub(r'<br\s*/?>', ' ', x))).strip())
      for ts, fn, x in json.load(open(os.path.join(D, 'caps.json')))]
cues = [(a, ev[i + 1][0] if i + 1 < len(ev) else E, x) for i, (a, fn, x) in enumerate(ev) if fn == 'cap' and x]
ts = lambda s: f"{int(s // 3600):02d}:{int(s % 3600 // 60):02d}:{int(s % 60):02d},{int(round((s % 1) * 1000)) % 1000:03d}"
open(os.path.join(D, 'peace_intro.srt'), 'w').write(''.join(f"{i}\n{ts(a)} --> {ts(b)}\n{x}\n\n" for i, (a, b, x) in enumerate(cues, 1)))
print(f'peace_intro.mp4 and peace_intro.srt written ({E:.1f} s, {len(cues)} captions)')
