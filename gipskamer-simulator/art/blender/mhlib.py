"""Lezer voor MakeHuman-data (CC0, ara3d-data packs) + hulpfuncties. Alleen numpy."""
import gzip, json, os, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(HERE, "..", "_cache")
SRC = os.path.join(CACHE, "npm", "ara3d-data", "package", "assets")
DT = {"Uint32Array": "<u4", "Uint16Array": "<u2", "Uint8Array": "u1", "Float32Array": "<f4"}


def load_pack(rel):
    raw = gzip.decompress(open(os.path.join(SRC, rel), "rb").read())
    n = struct.unpack("<I", raw[4:8])[0]
    head = json.loads(raw[8:8 + n])
    start = 8 + n
    start += (-start) % 4
    out = {}
    for a in head["arrays"]:
        out[a["name"]] = np.frombuffer(raw, DT[a["type"]], a["length"], start + a["offset"]).copy()
    return head["meta"], out


class MH:
    def __init__(self):
        self.meta, a = load_pack("base.pack")
        self.base = a["positions"].reshape(-1, 3).astype(np.float64)
        self.faces = a["faceVerts"].reshape(-1, 4)
        self.fuv = a["faceUVs"].reshape(-1, 4)
        self.uv = a["uvs"].reshape(-1, 2)
        self.wOff, self.wBone, self.wVal = a["wOff"], a["wBone"], a["wVal"]
        self.tmeta, self.t = load_pack("targets.pack")
        self.catalog = json.load(open(os.path.join(SRC, "catalog.json")))
        self.bones = self.meta["bones"]

    def target(self, name):
        """(vertexindex, delta) voor een morph target, in decimeters."""
        off, n, q = self.tmeta["targets"][name]
        s = slice(off, off + n)
        idx = np.cumsum(self.t["idx"][s].astype(np.int64)) & 0xFFFF
        def ch(c):
            v = self.t[c + "lo"][s].astype(np.int64) | (self.t[c + "hi"][s].astype(np.int64) << 8)
            return (np.cumsum(v) & 0xFFFF).astype(np.uint16).view(np.int16)   # delta-gecodeerd
        return idx, np.stack([ch(c) for c in "xyz"], 1) * q

    def apply(self, P, name, w):
        if abs(w) > 1e-6:
            i, d = self.target(name)
            P[i] += d * w

    def joints(self, P):
        return {k: P[np.array(v)].mean(0) for k, v in self.meta["joints"].items()}
