"""Spreekt alle patientzinnen in met Piper (alleen gereedschap) en twee CC0-stemmen, en pakt ze per stem in een bestand.
python3 -I art/make_voices.py <lines.json> <piper_map> <vrouw.onnx> <man.onnx> <uitmap>
lines.json komt uit tests/make_voice_lines.gd. Index: zin -> [plek, lengte, seconden, mondstanden (25/s, 0-f)]."""
import sys, json, subprocess, os, re
from concurrent.futures import ProcessPoolExecutor
LINES, PIPER, VF, VM, OUT = sys.argv[1:6]; sys.path.insert(0, PIPER)
V = {}
def key(t):
    r = "".join(c for c in t.lower() if c in "? abcdefghijklmnopqrstuvwxyz0123456789" or 191 < ord(c) < 0x2000); return " ".join(r.split())
def work(a):
    import numpy as np
    v, t = a
    if v not in V:
        import onnxruntime as ort; from piper_tts import PiperVoice
        o = ort.SessionOptions(); o.intra_op_num_threads = 1; o.inter_op_num_threads = 1
        p = PiperVoice.load(VF if v == "v" else VM); p.session = ort.InferenceSession(VF if v == "v" else VM, o, providers=["CPUExecutionProvider"]); V[v] = p
    from piper_tts import SynthesisConfig
    p = V[v]; say = re.sub(r"\.\.\.", ",", t.strip()); say = say.rstrip(",") + ("" if say.rstrip(",")[-1:] in ".!?" else ".")
    c = SynthesisConfig(length_scale=1.06, noise_scale=.6, noise_w_scale=.75); x = np.concatenate([k.audio_float_array for k in p.synthesize(say, c)]).astype(np.float32); sr = p.config.sample_rate
    n = sr // 100; e = np.array([np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, len(x) - n, n)]); on = np.where(e > max(e.max() * .03, 1e-4))[0]
    x = x[max(0, on[0] - 3) * n:(on[-1] + 9) * n]; f = min(len(x) // 4, sr // 50); x[:f] *= np.linspace(0, 1, f); x[-f:] *= np.linspace(1, 0, f)
    loud = np.sqrt((x[np.abs(x) > .02 * np.abs(x).max()] ** 2).mean()); x = x * (.11 / loud); x = np.tanh(x * 1.1) / 1.1
    w = sr // 25; m = np.array([np.sqrt((x[i:i + w] ** 2).mean()) for i in range(0, len(x), w)]); env = "".join("%x" % int(min(15, q / .20 * 15)) for q in m)
    r = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-af", "highpass=f=70", "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", "-f", "ogg", "-"], input=x.tobytes(), capture_output=True, check=True)
    return v, key(t), r.stdout, round(len(x) / sr, 3), env
if __name__ == "__main__":
    d = json.load(open(LINES)); jobs = [(v, t) for v in d for t in d[v]]; ix = {"v": {}, "m": {}}; b = {"v": bytearray(), "m": bytearray()}; os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        for v, k, o, s, e in ex.map(work, jobs, chunksize=8): N = globals().get("N", 0) + 1; print("n", N, flush=True) if N % 100 == 0 else None; ix[v][k] = [len(b[v]), len(o), s, e]; b[v] += o
    for v in ix:
        open(f"{OUT}/{v}.bin", "wb").write(b[v]); json.dump(ix[v], open(f"{OUT}/{v}.json", "w"), ensure_ascii=False, separators=(",", ":"))
        print("STEM", v, len(ix[v]), "zinnen", round(len(b[v]) / 1e6, 2), "MB", round(sum(a[2] for a in ix[v].values()) / 60, 1), "min")
