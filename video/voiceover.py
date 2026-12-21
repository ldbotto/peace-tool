"""Add the voice-over to the introduction video (needs ffmpeg and numpy).

    python3 video/voiceover.py RECORDING            # video/peace_intro_vo.mp4 and video/peace_intro.srt (re-timed)
    python3 video/voiceover.py RECORDING --publish  # also media/peace_intro_1080.mp4, _720.mp4 and the poster

RECORDING is the single-take narration (blocks of video/peace_intro_narration.md, read in order with pauses).
Each sentence below is cut from the recording and starts just after the moment in the video it describes
(seconds from the start of the silent cut). Where a sentence would start late, the frame before that moment
is held until it starts, so the picture waits for the voice and never the other way round. The frames and
timings come from record.js (video/frames, frames.json, caps.json, end.json).
"""
import json, os, re, html, subprocess, sys, tempfile
import numpy as np

D = os.path.dirname(os.path.abspath(__file__))
SR = 48000
# (start, end) in the recording, the video moment it belongs to (None: follows the previous sentence), lead after it
PIECES = [
    (3.65, 12.95, 0.00, 0.6),     # 1 title card
    (16.45, 25.95, 5.98, 0.9),    # 2 start page (held on the title card if needed)
    (28.10, 35.15, 18.42, 0.3),   # 3 inputs: region and births
    (36.85, 44.70, 26.86, 0.3),   # 4 risk-factor table
    (45.90, 53.62, 34.38, 0.3),   # 5 outcome table ... paste
    (54.45, 56.40, 39.99, 0.2),   #   inputs saved in the browser
    (58.65, 63.16, 46.35, 0.3),   # 6 results for one risk factor
    (64.32, 73.30, 51.47, 0.2),   #   for each outcome: the attributable fraction
    (76.15, 80.08, 58.40, 0.3),   # 7 number of cases
    (80.96, 84.58, 64.63, 0.1),   #   choose another risk factor: pre-gestational diabetes
    (84.89, 86.45, 68.77, 0.1),   #   or obesity before pregnancy
    (89.50, 94.73, 73.80, 0.3),   # 8 what if ... move the slider
    (95.87, 101.55, 81.85, 0.2),  #   the orange figures
    (102.52, 108.60, 87.25, 0.2), #   this is a best case
    (111.60, 117.35, 94.08, 0.3), # 9 compare
    (120.55, 122.97, 102.93, 0.3),# 10 explore the formulas is a sandbox
    (124.45, 130.47, 109.12, 0.2),#    move the sliders
    (131.28, 137.50, 115.55, 0.2),#    worked examples
    (140.55, 146.51, 123.28, 0.3),# 11 every odds ratio shows its source
    (147.60, 152.60, 131.02, 0.2),#    values corrected or added
    (155.45, 161.25, 137.85, 0.3),# 12 interpreting
    (163.85, 168.55, 148.51, 0.3),# 13 share link
    (169.16, 175.05, 154.33, 0.2),#    one-page report
    (177.30, 178.80, 162.70, 0.6),# 14 closing card: PEACE is free to use at
    (180.30, 184.50, None, 0.45), #    the address
]
PAD, MIN_GAP, BLOCK_GAP, TAIL = 0.10, 0.35, 0.9, 1.8   # silence kept around each cut; least gap between sentences
# and between blocks; hold after the last
BLOCK_STARTS = {0, 1, 2, 3, 4, 6, 8, 11, 14, 15, 18, 20, 21, 23}   # indices in PIECES where a new block begins

def main():
    rec = sys.argv[1]; tmp = tempfile.mkdtemp()   # working files
    t = json.load(open(os.path.join(D, 'frames.json'))); end = json.load(open(os.path.join(D, 'end.json')))
    t0 = t[0]; V = [x - t0 for x in t]; E = end - t0
    # 1. timeline: where each sentence starts in the output, and the holds that make room for it
    holds = []; prev_end = 0.0; place = []
    shift = lambda v: v + sum(h for at, h in holds if at <= v)
    for k, (a, b, anchor, lead) in enumerate(PIECES):
        if anchor is None:
            s = prev_end + lead
        else:
            want = shift(anchor) + lead; need = prev_end + (0 if k == 0 else BLOCK_GAP if k in BLOCK_STARTS else MIN_GAP)
            if need > want: holds.append((anchor, need - want)); want = need
            s = want
        place.append((a, b, s)); prev_end = s + (b - a)
    total = max(shift(E), prev_end + TAIL)
    # 2. frames: the frame showing just before each hold point is shown longer; the last frame until the end
    dur = [V[i + 1] - V[i] for i in range(len(V) - 1)] + [max(1.0, E - V[-1])]
    for at, h in holds:
        i = max(j for j in range(len(V)) if V[j] < at); dur[i] += h
    dur[-1] += total - (sum(dur))
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as f:
        for i, d in enumerate(dur): f.write(f"file '{D}/frames/f{i:05d}.jpg'\nduration {max(d, 0.001):.4f}\n")
        f.write(f"file '{D}/frames/f{len(V) - 1:05d}.jpg'\n")
    # 3. narration: clean the recording, cut each sentence (with short fades), place it, normalise loudness
    clean = os.path.join(tmp, 'clean.wav')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', rec, '-ac', '1', '-ar', str(SR),
                    '-af', 'highpass=f=80,afftdn=nr=10:nf=-60', '-c:a', 'pcm_f32le', clean], check=True)
    x = read_wav(clean)
    out = np.zeros(int(total * SR) + SR, dtype=np.float32); fade = int(0.012 * SR)
    for a, b, s in place:
        seg = x[int((a - PAD) * SR):int((b + PAD) * SR)].copy()
        ramp = np.linspace(0, 1, fade, dtype=np.float32); seg[:fade] *= ramp; seg[-fade:] *= ramp[::-1]
        i = int((s - PAD) * SR); out[i:i + len(seg)] += seg
    out = out[:int(total * SR)]
    raw = os.path.join(tmp, 'placed.wav'); write_wav(raw, out)
    vo = os.path.join(D, 'peace_intro_vo.mp4')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', lst, '-i', raw,
                    '-vf', 'fps=30,format=yuv420p', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18',
                    '-af', 'loudnorm=I=-16:TP=-1.5:LRA=11', '-c:a', 'aac', '-b:a', '128k', '-ac', '1', '-ar', str(SR),
                    '-shortest', '-movflags', '+faststart', vo], check=True)
    # 4. subtitles: the on-screen captions, re-timed with the holds
    ev = [(shift(max(0, ts - t0)), fn, html.unescape(re.sub('<[^>]+>', '', re.sub(r'<br\s*/?>', ' ', c))).strip())
          for ts, fn, c in json.load(open(os.path.join(D, 'caps.json')))]
    cues = [(a, ev[i + 1][0] if i + 1 < len(ev) else total, c) for i, (a, fn, c) in enumerate(ev) if fn == 'cap' and c]
    ts = lambda s: f"{int(s // 3600):02d}:{int(s % 3600 // 60):02d}:{int(s % 60):02d},{int(round((s % 1) * 1000)) % 1000:03d}"
    open(os.path.join(D, 'peace_intro.srt'), 'w').write(''.join(f"{i}\n{ts(a)} --> {ts(b)}\n{c}\n\n" for i, (a, b, c) in enumerate(cues, 1)))
    print(f'peace_intro_vo.mp4: {total:.1f} s (silent cut {E:.1f} s); {len(holds)} holds, {sum(h for _, h in holds):.1f} s in all')
    for at, h in holds: print(f'  hold {h:4.1f} s at {at:6.2f} s')
    if '--publish' in sys.argv:
        M = os.path.join(os.path.dirname(D), 'media'); os.makedirs(M, exist_ok=True)
        enc = ['-c:v', 'libx264', '-preset', 'slow', '-tune', 'stillimage', '-c:a', 'aac', '-b:a', '96k', '-movflags', '+faststart']
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', vo, '-vf', 'format=yuv420p', '-crf', '22', *enc, os.path.join(M, 'peace_intro_1080.mp4')], check=True)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', vo, '-vf', 'scale=1280:720:flags=lanczos,format=yuv420p', '-crf', '23', *enc, os.path.join(M, 'peace_intro_720.mp4')], check=True)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-ss', '3', '-i', vo, '-frames:v', '1', '-vf', 'scale=1280:-1', '-q:v', '4', os.path.join(M, 'peace_intro_poster.jpg')], check=True)
        print('media/ files written')

def read_wav(p):
    r = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', p, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).copy()

def write_wav(p, a):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-i', '-', '-c:a', 'pcm_s16le', p],
                   input=a.astype(np.float32).tobytes(), check=True)

if __name__ == '__main__':
    main()
