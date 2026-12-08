"""Original generated background music: soft eerie pad + music-box arpeggio. music(duration, sr) -> np.array"""
import numpy as np
def note(m): return 440 * 2 ** ((m - 69) / 12)
def music(dur, sr=22050, bpm=70, seed=1):
    rng = np.random.default_rng(seed)
    n = int(dur * sr); out = np.zeros(n + sr * 12, np.float32)
    beat = 60 / bpm; bar = beat * 4
    # Am, F, Dm, E  (eerie minor loop)
    chords = [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]]
    t_bar = np.arange(int(bar * sr)) / sr
    k = 0; t0 = 0.0
    while t0 < dur:
        ch = chords[k % 4]; st = int(t0 * sr)
        # pad: detuned sines with slow attack/release
        env = np.minimum(1, t_bar / 1.2) * np.minimum(1, (bar - t_bar) / 1.0)
        pad = sum(np.sin(2*np.pi*note(m)*d*t_bar) for m in ch for d in (0.997, 1.003)) / 6
        pad += 0.5 * np.sin(2*np.pi*note(ch[0]-12)*t_bar)
        out[st:st+len(t_bar)] += (pad * env * 0.35).astype(np.float32)
        # music box arpeggio, 8th notes, up two octaves
        arp = [ch[0], ch[1], ch[2], ch[1] + 12, ch[2], ch[1], ch[0] + 12, ch[2]]
        for j, m in enumerate(arp):
            if rng.random() < 0.15: continue
            ts = int((t0 + j * beat / 2) * sr); L = int(1.4 * sr)
            tt = np.arange(L) / sr; f = note(m + 12)
            tone = (np.sin(2*np.pi*f*tt) + 0.3*np.sin(2*np.pi*2*f*tt) + 0.1*np.sin(2*np.pi*3.01*f*tt)) * np.exp(-tt * 3.2)
            out[ts:ts+L] += (tone * 0.22).astype(np.float32)
        t0 += bar; k += 1
    # simple reverb: a few delays
    rev = out.copy()
    for d, g in [(0.083, .35), (0.127, .3), (0.191, .25), (0.277, .2), (0.41, .15)]:
        s = int(d * sr); rev[s:] += out[:-s] * g
    rev = rev[:n]
    rev[:sr] *= np.linspace(0, 1, sr)
    rev[-2*sr:] *= np.linspace(1, 0, 2*sr)
    return rev / np.abs(rev).max()
