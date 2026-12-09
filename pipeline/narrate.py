"""Make narration mix, word captions and sentence timings for a story module.
usage: python3 narrate.py story_module outdir"""
import importlib, sys, os, subprocess, wave, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
S = importlib.import_module(sys.argv[1]); OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
SR = 22050; VW, VH = 1080, 1920
MODEL = "/tmp/voices/lt/en-us-libritts-high.onnx"


def tts(text, path):
    subprocess.run(["python3", "-m", "piper", "-m", MODEL, "-s", str(S.SPEAKER), "--length-scale", str(getattr(S, "LENGTH", 1.0)), "--noise-w-scale", "0.5", "--sentence-silence", "0", "-f", path],
                   input=text.encode(), check=True, stderr=subprocess.DEVNULL)
    w = wave.open(path); a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    idx = np.where(np.abs(a) > 0.006)[0]; a = a[max(0, idx[0] - int(SR * 0.06)): idx[-1] + int(SR * 0.18)].copy()
    f = int(SR * 0.015); a[:f] *= np.linspace(0, 1, f); a[-f * 4:] *= np.linspace(1, 0, f * 4)
    return a


def knock(n):
    gap = 0.3; out = np.zeros(int(SR * (gap * n + 0.6)), np.float32); t = np.arange(int(SR * 0.12)) / SR
    for i in range(n):
        s = (np.sin(2 * np.pi * 95 * t) * 0.9 + np.sin(2 * np.pi * 180 * t) * 0.3) * np.exp(-t * 45)
        st = int(i * gap * SR); out[st:st + len(t)] += s * 0.8
    return out


segs, audio, t = [], [np.zeros(int(SR * 0.1), np.float32)], 0.1
for i, (text, _, kn) in enumerate(S.STORY):
    a = tts(text, f"{OUT}/s{i}.wav"); s0 = t
    audio.append(a); t += len(a) / SR; s1 = t
    if kn:
        k = knock(kn); audio.append(k); t += len(k) / SR
    g = 0.38 if text.rstrip()[-1] in '.!?' else 0.25; audio.append(np.zeros(int(SR * g), np.float32)); t += g
    segs.append({"i": i, "text": text, "s0": s0, "s1": s1, "end": t})
audio.append(np.zeros(int(SR * 0.8), np.float32)); t += 0.8; segs[-1]["end"] = t
voice = np.concatenate(audio); voice /= np.abs(voice).max(); DUR = len(voice) / SR
from music import music
mus = music(DUR + 1, SR)[:len(voice)]
venv = np.convolve(np.abs(voice), np.ones(int(SR * 0.25)) / (SR * 0.25), "same")
duck = 0.1  # steady bed: no pumping between words
mix = voice * 0.9 + mus * duck; mix /= np.abs(mix).max() / 0.95
with wave.open(f"{OUT}/mix.wav", "w") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype(np.int16).tobytes())
# two-pass linear loudness to -14 LUFS (no dynamic pumping)
r = subprocess.run(["ffmpeg", "-hide_banner", "-i", f"{OUT}/mix.wav", "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json", "-f", "null", "-"], capture_output=True, text=True).stderr
m = json.loads(r[r.rindex("{"):r.rindex("}") + 1])
af = (f"loudnorm=I=-14:TP=-1.5:LRA=11:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}"
      f":measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true,aresample=44100")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{OUT}/mix.wav", "-af", af, f"{OUT}/mix_ln.wav"], check=True)
os.replace(f"{OUT}/mix_ln.wav", f"{OUT}/mix.wav")


def ts(x): return f"{int(x // 3600)}:{int(x % 3600 // 60):02d}:{x % 60:05.2f}"
ass = ["[Script Info]", "ScriptType: v4.00+", f"PlayResX: {VW}", f"PlayResY: {VH}", "", "[V4+ Styles]",
       "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding",
       "Style: W,Inter ExtraBold,124,&H00FFFFFF,&H00FFFFFF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,10,4,5,40,40,0,1",
       "", "[Events]", "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text"]
HL = {h.strip(".,?!").lower() for h in S.HIGHLIGHT}
for sg in segs:
    words = sg["text"].split(); total = sum(len(w) + 2 for w in words); t0 = sg["s0"]
    for w in words:
        d = (sg["s1"] - sg["s0"]) * (len(w) + 2) / total
        col = "{\\c&H2A2AE8&}" if w.lower().strip(".,?!") in HL else ""
        ass.append(f"Dialogue: 0,{ts(t0)},{ts(t0 + d)},W,,0,0,0,,{{\\pos(540,1180)\\fscx70\\fscy70\\t(0,70,\\fscx100\\fscy100)}}{col}{w.lower()}")
        t0 += d
open(f"{OUT}/caps.ass", "w").write("\n".join(ass))
json.dump({"dur": DUR, "segs": segs}, open(f"{OUT}/timing.json", "w"), indent=1)
print("dur", round(DUR, 1))
