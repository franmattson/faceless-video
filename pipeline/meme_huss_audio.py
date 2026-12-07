"""Audio + captions for the huss meme. usage: python3 meme_huss_audio.py outdir speaker"""
import sys, subprocess, wave, json, os
import numpy as np
OUT = sys.argv[1]; SPK = sys.argv[2]; os.makedirs(OUT, exist_ok=True); SR = 22050
M = "/tmp/voices/lt/en-us-libritts-high.onnx"
def tts(t, ls=0.9):
    subprocess.run(["python3", "-m", "piper", "-m", M, "-s", SPK, "--length-scale", str(ls), "-f", "/tmp/m.wav"], input=t.encode(), stderr=subprocess.DEVNULL, check=True)
    w = wave.open("/tmp/m.wav"); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
    i = np.where(np.abs(a) > 0.02)[0]; return a[max(0, i[0] - 200): i[-1] + 400]
rng = np.random.default_rng(1)
def breath():
    n = int(0.28 * SR); t = np.arange(n) / SR
    noise = rng.normal(0, 1, n)
    # crude band-pass: difference of moving averages
    lo = np.convolve(noise, np.ones(4) / 4, "same") - np.convolve(noise, np.ones(30) / 30, "same")
    env = np.minimum(1, t / 0.02) * np.exp(-t * 9)
    return (lo * env * 0.5).astype(np.float32)
a1 = tts("In this town, everybody goes out partying."); a2 = tts("Except me.", 1.0)
hs = tts("Huss.", 0.75)
parts = [np.zeros(int(SR * 0.3), np.float32), a1, np.zeros(int(SR * 0.5), np.float32), a2, np.zeros(int(SR * 0.5), np.float32)]
t = sum(len(p) for p in parts) / SR
caps = [(0.3, 0.3 + len(a1) / SR, "In this town, everybody goes out partying."), (0.3 + len(a1) / SR + 0.5, t - 0.5, "Except me.")]
hstart = t
for k in range(7):
    seg = (hs * 0.8 if k % 2 == 0 else breath()) if k < 6 else hs
    parts.append(seg); parts.append(np.zeros(int(SR * 0.12), np.float32))
    caps.append((t, t + len(seg) / SR + 0.12, "huss")); t += len(seg) / SR + 0.12
parts.append(np.zeros(int(SR * 0.6), np.float32)); t += 0.6
v = np.concatenate(parts); v /= np.abs(v).max()
tt = np.arange(len(v)) / SR
beat = np.zeros_like(v)  # muffled party bass from the house
for b in np.arange(0, tt[-1], 0.5):
    s = int(b * SR); n = int(0.18 * SR); e = np.exp(-np.arange(n) / SR * 20)
    beat[s:s + n] += (np.sin(2 * np.pi * 55 * np.arange(n) / SR) * e)[: len(beat) - s]
mix = v * 0.9 + beat * 0.18; mix /= np.abs(mix).max() / 0.95
with wave.open(f"{OUT}/mix.wav", "w") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((mix * 32767).astype(np.int16).tobytes())
def ts(x): return f"0:{int(x // 60):02d}:{x % 60:05.2f}"
ass = ["[Script Info]", "ScriptType: v4.00+", "PlayResX: 1080", "PlayResY: 1920", "", "[V4+ Styles]",
       "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding",
       "Style: W,Inter ExtraBold,110,&H00FFFFFF,&H00FFFFFF,&H00000000,&H96000000,0,0,0,0,100,100,0,0,1,10,4,5,60,60,0,1", "", "[Events]",
       "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text"]
for a, b, txt in caps:
    col = "{\\c&H2A2AE8&}" if txt == "huss" else ""
    ass.append(f"Dialogue: 0,{ts(a)},{ts(b)},W,,0,0,0,,{{\\pos(540,1180)\\fscx70\\fscy70\\t(0,70,\\fscx100\\fscy100)}}{col}{txt.lower()}")
open(f"{OUT}/caps.ass", "w").write("\n".join(ass))
json.dump({"dur": t, "hstart": hstart}, open(f"{OUT}/timing.json", "w"))
print("dur", round(t, 2), "huss at", round(hstart, 2))
