"""Synthetiseert alle geluidseffecten (eigen werk, CC0). Gebruik: python3 make_audio.py <uitvoermap>"""
import numpy as np, wave, sys, os
R = 44100; rng = np.random.default_rng(3); out = sys.argv[1]; os.makedirs(out, exist_ok=True)
def bp(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / R); f *= 1 / (1 + (lo / np.maximum(q, 1)) ** 4) * 1 / (1 + (q / hi) ** 4); return np.fft.irfft(f, len(x))
def save(n, x, pk=.7):
    x = np.asarray(x); x = x / (abs(x).max() + 1e-9) * pk
    with wave.open(os.path.join(out, n + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())
def t(s): return np.arange(int(R * s)) / R
def loop(x, f=.25):
    n = int(R * f); k = np.linspace(0, 1, n); y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k); return y
for i in range(4): T = t(.16); save(f"stap{i}", bp(rng.normal(size=len(T)), 90, 900 + i * 150) * np.exp(-T * 42) + .5 * np.sin(2 * np.pi * (85 + i * 6) * T) * np.exp(-T * 60), .45)
T = t(4.25); h = bp(rng.normal(size=len(T)), 60, 420) * .8 + .03 * np.sin(2 * np.pi * 100 * T) + .015 * np.sin(2 * np.pi * 200 * T); save("ruimte", loop(h), .25)
T = t(1.25); saw = np.sign(np.sin(2 * np.pi * 118 * T)) * .4 + np.sin(2 * np.pi * 236 * T) * .3 + bp(rng.normal(size=len(T)), 1500, 7000) * .9; save("zaag", loop(saw), .6)
T = t(1.25); save("wikkel", loop(bp(rng.normal(size=len(T)), 700, 4200) * (.6 + .4 * np.sin(2 * np.pi * 7 * T + np.sin(9 * T)))), .4)
T = t(.7); save("deur", bp(rng.normal(size=len(T)), 120, 1400) * np.sin(np.pi * T / .7) ** .6, .4)
T = t(.05); save("klik", np.sin(2 * np.pi * 1900 * T) * np.exp(-T * 160), .35)
T = t(.35); save("pakken", bp(rng.normal(size=len(T)), 300, 2600) * np.exp(-T * 14), .4)
T = t(.55); save("melding", (np.sin(2 * np.pi * 880 * T) * (T < .2) + np.sin(2 * np.pi * 1174 * T) * (T >= .2)) * np.exp(-((T % .2) * 7)), .4)
T = t(.9); save("telefoon", np.sign(np.sin(2 * np.pi * 22 * T)) * .5 * (np.sin(2 * np.pi * 440 * T) + np.sin(2 * np.pi * 554 * T)) * (T < .8), .35)
T = t(1.4); save("rontgen", np.sin(2 * np.pi * (300 + 900 * np.clip(T, 0, .7) / .7) * T) * .25 * (T < .7) + np.sin(2 * np.pi * 1000 * T) * ((T > .8) & (T < 1.15)), .4)
T = t(.5); save("water", bp(rng.normal(size=len(T)), 500, 3500) * np.sin(np.pi * T / .5) * (.5 + .5 * np.sin(2 * np.pi * 14 * T)), .4)
def voice(f0, forms, d, bend):
    T = t(d); ph = 2 * np.pi * np.cumsum(f0 * (1 + bend * T / d) + 3 * np.sin(2 * np.pi * 5 * T)) / R; x = sum(np.sin(k * ph) / k for k in range(1, 26)); y = sum(bp(x, a * .85, a * 1.15) * g for a, g in forms); return (y + .15 * bp(rng.normal(size=len(T)), 800, 3000)) * np.sin(np.pi * np.clip(T / d, 0, 1)) ** .5
save("pijn0", voice(235, ((750, 1), (1250, .6), (2600, .2)), .38, -.25), .4); save("pijn1", voice(260, ((560, 1), (1000, .7), (2500, .2)), .55, -.35), .4); save("hmm", voice(205, ((300, 1), (900, .15)), .45, .12), .3)
