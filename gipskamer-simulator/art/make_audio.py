"""Maakt alle geluiden: echte opnames (zie CREDITS.md) geknipt, gefilterd en gemengd, aangevuld met eigen synthese.
Gebruik: python3 make_audio.py <uitvoermap>   Bronnen: ./fetch_sources.sh (map _cache/geluid)"""
import numpy as np, wave, sys, os, subprocess
R = 44100; rng = np.random.default_rng(7); out = sys.argv[1]; os.makedirs(out, exist_ok=True)
H = os.path.dirname(os.path.abspath(__file__)) + "/_cache/geluid/"
def rec(n, pitch=1.0):   # opname lezen; pitch < 1 = lager en langer
    p = {"m": "minetest/", "k": "sfxkit/"}[n[0]] + n[2:]
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", H + p, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "<f4").astype(float)
    if pitch != 1.0: x = np.interp(np.arange(0, len(x) - 1, pitch), np.arange(len(x)), x)
    return x / (abs(x).max() + 1e-9)
def band(x, lo, hi, order=4):
    q = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(np.fft.rfft(x) / (1 + (lo / np.maximum(q, 1)) ** order) / (1 + (q / hi) ** order), len(x))
def t(s): return np.arange(int(R * s)) / R
def noise(s): return rng.normal(size=int(R * s))
def env(n, a, b):   # in- en uitfaden in seconden
    e = np.ones(n); i = min(n, int(a * R)); j = min(n, int(b * R)); e[:i] *= np.sin(np.linspace(0, np.pi / 2, i)) ** 2; e[n - j:] *= np.cos(np.linspace(0, np.pi / 2, j)) ** 2; return e
def mix(s, *parts):
    y = np.zeros(int(R * s))
    for at, g, x in parts: i = int(at * R); n = min(len(x), len(y) - i); y[i:i + n] += g * x[:n]
    return y
def slow(n, hz):   # langzame grillige variatie rond 1, sluit naadloos aan
    k = max(4, int(n / R * hz)); p = rng.uniform(.6, 1.25, k); return np.interp(np.arange(n) * k / n, np.arange(k + 1), np.append(p, p[0]))
def grains(srcs, s, size, step, lo, hi):   # doorlopend geluid uit korte stukjes opname, rondom doorlopend dus zonder naad
    n = int(R * s); y = np.zeros(n); w = np.hanning(int(size * R))
    for i in np.arange(0, s, step):
        x = srcs[rng.integers(len(srcs))]; m = min(len(w), len(x)); a = rng.integers(0, len(x) - m + 1); y[(int((i + rng.uniform(0, step)) * R) + np.arange(m)) % n] += x[a:a + m] * np.hanning(m) * rng.uniform(.6, 1.)
    return band(y, lo, hi)
def save(n, x, rms, peak=.8, fade=True):   # luidheid gelijk trekken; pieken begrenzen
    x = np.asarray(x, float); x = x - x.mean()
    if fade: x = x * env(len(x), .002, min(.03, len(x) / R / 4))
    act = x[abs(x) > abs(x).max() * .05]; x = x * rms / (np.sqrt((act ** 2).mean()) + 1e-9); x = peak * np.tanh(x / peak)
    with wave.open(os.path.join(out, n + ".wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())

# Schuifdeur: zacht rollen over de rail, met een gedempte opname van een glazen deur bij begin en eind
def glide(s): x = noise(s); return band(x, 70, 420) * env(len(x), .12, .22) * (1 + .15 * np.sin(2 * np.pi * 11 * t(s)))
def norm(x): return x / abs(x).max()
slam = band(rec("m:doors_glass_door_close.ogg", .72), 60, 1300); slam *= np.minimum(1, np.arange(len(slam)) / (.012 * R))
save("deur_open", mix(.95, (0, .30, norm(band(rec("m:doors_glass_door_open.ogg", .82), 90, 1500))), (.05, .55, norm(glide(.62))), (.62, .16, norm(band(rec("k:impact-light-soft.flac", .8), 50, 700)))), .10)
save("deur_dicht", mix(1.15, (0, .55, norm(glide(.60))), (.52, .55, norm(slam))), .10)
for i in range(6): save("stap%d" % i, band(rec("m:default_hard_footstep.%d.ogg" % (i % 3 + 1), (.92, 1.05)[i // 3]), 60, 2300) * env(len(rec("m:default_hard_footstep.%d.ogg" % (i % 3 + 1), (.92, 1.05)[i // 3])), .001, .12), .12)
N = 12.; r = band(noise(N + 1), 45, 260, 3) + .12 * band(noise(N + 1), 300, 1100, 3); k = np.linspace(0, 1, R); y = r[:int(N * R)].copy(); y[:R] = r[:R] * np.sqrt(k) + r[int(N * R):int(N * R) + R] * np.sqrt(1 - k); save("ruimte", y * (.85 + .15 * slow(len(y), .5)), .05, fade=False)
# Wikkelen: losse, zachte vegen (een per halve slag) die in elkaar overvloeien; geen lus en dus geen naad of gebrom.
# Basis is zachte ruis die tijdens de veeg open- en dichtgaat, met daaroverheen de korrel van een opname per materiaal.
def swish(s, top, grain, amount, seed):
    global rng; rng = np.random.default_rng(seed); n = int(R * s); u = np.arange(n) / n; e = np.sin(np.pi * u ** .8) ** 2
    q = np.fft.rfftfreq(n, 1 / R); base = np.fft.irfft(np.fft.rfft(rng.normal(size=n)) / np.sqrt(np.maximum(q, 40)), n); lo, hi = norm(band(base, 180, top * .55, 3)), norm(band(base, 260, top, 3)); k = np.sin(np.pi * u) ** 1.5
    y = lo * (1 - k) + hi * k; a = rng.integers(0, max(1, len(grain) - n)); g = np.resize(grain[a:a + n], n)
    return (norm(y) + amount * norm(band(g, 300, top * 1.4, 3))) * e
soft = np.concatenate([rec("m:default_grass_footstep.%d.ogg" % k, .55) for k in (1, 2, 3)]); snow = np.concatenate([rec("m:default_snow_footstep.%d.ogg" % k, .8) for k in (1, 2, 3)]); wet = np.concatenate([rec("m:default_water_footstep.%d.ogg" % k, .6) for k in (1, 2, 3)])
for i in range(5):
    save("veeg_zacht%d" % i, swish(.62 + .04 * i, 1100 + 60 * i, soft, .18, 40 + i), .045, .3); save("veeg_stroef%d" % i, swish(.58 + .04 * i, 1900 + 90 * i, snow, .22, 50 + i), .045, .3); save("veeg_nat%d" % i, swish(.60 + .04 * i, 1300 + 70 * i, wet, .30, 60 + i), .050, .3)
rng = np.random.default_rng(7)
# Gipszaag: trillend blad (motorbrom met lichte onregelmaat) en, als hij snijdt, korrelig schuren uit een opname
S = 4.; T = t(S); wob = np.cumsum(1 + .006 * (slow(len(T), 6) - 1)) / R; wob *= S / (wob[-1] + 1 / R); mot = sum(np.sin(2 * np.pi * 110 * h * wob + h * h) / h ** 1.25 for h in range(1, 22)); air = band(noise(S), 900, 3600); air = norm(air)
save("zaag", norm(band(mot, 80, 2600)) + .22 * air, .10, fade=False)
grit = norm(grains([rec("m:default_gravel_dig.1.ogg", .8), rec("m:default_gravel_dig.2.ogg", .9)], S, .09, .012, 500, 4200)); save("zaag_gips", .8 * norm(band(mot, 80, 2200)) + .2 * air + .75 * grit * slow(len(grit), 9), .13, fade=False)
save("klik", rec("k:click-mouse-soft.flac"), .07); save("knop", rec("k:click-tap-soft.flac"), .06)
save("pakken", band(rec("k:foley-fabric-touch.flac", .85), 90, 3000), .10); save("stof", band(rec("k:foley-fabric-slide.flac", .8), 90, 2600), .09)
save("schaar", mix(.62, (0, .9, rec("k:props-scissors.flac", .85)), (.30, 1., rec("k:props-scissors.flac", .92))), .10)
save("klittenband", band(rec("k:props-tape.flac", 1.05), 200, 5200), .09)
save("kraak", mix(.75, (0, .9, rec("m:default_dig_choppy.1.ogg", .8)), (.26, .6, rec("m:default_dig_choppy.2.ogg", .7)), (.02, .25, rec("k:foley-plastic-slide.flac"))), .12)
save("spalk", mix(.5, (0, .7, rec("k:foley-plastic-touch.flac", .8)), (.04, .6, band(rec("k:foley-fabric-touch.flac"), 90, 2500))), .10)
W = rec("m:env_sounds_water.1.ogg"); a = W[R:int(R * 2.1)]; save("water", mix(1.25, (0, .8, norm(band(a, 180, 3800)) * env(len(a), .15, .5)), (.05, .5, band(rec("k:props-splash.flac", .85), 80, 3000))), .10)
save("melding", rec("k:notification-message-in-soft.flac"), .08); save("telefoon", rec("k:phone-ring-modern.flac"), .10)
def tone(f, s): x = np.sin(2 * np.pi * f * t(s)) + .15 * np.sin(4 * np.pi * f * t(s)); return x * env(len(x), .012, .05)
T = t(.75); hum = (np.sin(2 * np.pi * 100 * T) + .5 * np.sin(2 * np.pi * 200 * T) + .25 * np.sin(2 * np.pi * 300 * T)) * env(len(T), .2, .12)
save("rontgen", mix(1.6, (0, .8, rec("k:mechanical-switch-heavy.flac", .9)), (.12, .16, hum), (.86, .5, rec("k:mechanical-switch-light.flac", .8)), (1.0, .16, tone(880, .28))), .08)
# Pijn: scherp inademen door de tanden (geen nagemaakte stem)
def gasp(s, lo, hi): x = noise(s); e = np.sin(np.pi * np.linspace(0, 1, len(x)) ** .55) ** 1.6; return (band(x, lo, hi) + .5 * band(x, 900, 1700)) * e
save("pijn0", gasp(.42, 2300, 4600), .07); save("pijn1", gasp(.60, 1900, 4100), .07)
print("KLAAR geluiden")
