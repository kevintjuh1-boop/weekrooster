"""python3 -I art/bone_axes.py : lengteas en midden van losse botjes (scafoid, duim, knieschijf) uit de modellen naar de json. Draaien na build_characters."""
import os, json, glob, struct, numpy as np
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here)
exec(open(os.path.join(here, "gltf_read.py")).read())
def by_node(f, node):   # voetbotten heten in het bestand anders dan in het spel
    b = open(f, "rb").read(); j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]]); return read_mesh(f, next(j["meshes"][x["mesh"]]["name"] for x in j["nodes"] if x["name"] == node and "mesh" in x))
for f in sorted(glob.glob(root + "/assets/models/patient_*.glb")):
    j = f[:-4] + ".json"; d = json.load(open(j))
    for bone, key in (("scaphoid", "scaphoid"), ("metacarpaal1", "duim")):
        if key not in d["points"]: continue
        P = np.asarray(read_mesh(f, bone)[0], float); c = (P.max(0) + P.min(0)) / 2; q = P - P.mean(0); w, v = np.linalg.eigh(q.T @ q); a = v[:, 2]
        if a @ np.array(d["profile"]["axis"]) < 0: a = -a
        d["points"][key + "_as"] = a.tolist(); d["points"][key] = P.mean(0).tolist(); print(os.path.basename(j), bone, a.round(2), "lengte mm", round(float(np.ptp(q @ a)) * 1000, 1), "dikte", round(float(np.ptp(q @ v[:, 0])) * 1000, 1))
    # breukplekken van vingers, schouder en voet: midden van de breuk en richting naar het losse stuk
    ends = lambda P, a, k: (P @ a).min() + k * np.ptp(P @ a)
    def spot(P, a, k):
        x = ends(P, a, k); m = P[np.abs(P @ a - x) < .004 + .02 * np.ptp(P @ a)]; m = (m.max(0) + m.min(0)) / 2; return (m + a * (x - m @ a)).tolist()
    def axis(P):
        q = P - P.mean(0); return np.linalg.eigh(q.T @ q)[1][:, 2]
    todo = []; far = np.array(d["profile"]["axis"], float)
    if "metacarpaal5" in d["bones"]: todo = [("pink", "metacarpaal5", .76, far), ("kootje", "falanx5_1", .40, far), ("schouder", "humerus", .84, -far)]
    elif "metatars1" in d["bones"]:
        ms = sorted(b for b in d["bones"] if b.startswith("metatars")); out = max(ms, key=lambda b: abs(np.asarray(by_node(f, b)[0], float)[:, 0].mean())); d["foot_bone"] = out
        todo = [("middenvoet", out, .86, None), ("jones", out, .70, None)]
    for key, bone, k, to in todo:
        P = np.asarray(by_node(f, bone)[0], float); a = axis(P)
        if to is None: to = np.array([0, 0, -1.])   # naar de hiel
        if a @ to < 0: a = -a
        d["points"][key] = spot(P, a, k); d["points"][key + "_as"] = a.tolist(); print(os.path.basename(j), key, bone, np.round(d["points"][key], 3), a.round(2), "mm", round(float(np.ptp(P @ a)) * 1000))
    json.dump(d, open(j, "w"))
