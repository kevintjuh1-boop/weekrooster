"""python3 -I art/bone_axes.py : lengteas en midden van losse botjes (scafoid, duim, knieschijf) uit de modellen naar de json. Draaien na build_characters."""
import os, json, glob, numpy as np
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here)
exec(open(os.path.join(here, "gltf_read.py")).read())
for f in sorted(glob.glob(root + "/assets/models/patient_*.glb")):
    j = f[:-4] + ".json"; d = json.load(open(j))
    for bone, key in (("scaphoid", "scaphoid"), ("metacarpaal1", "duim")):
        if key not in d["points"]: continue
        P = np.asarray(read_mesh(f, bone)[0], float); c = (P.max(0) + P.min(0)) / 2; q = P - P.mean(0); w, v = np.linalg.eigh(q.T @ q); a = v[:, 2]
        if a @ np.array(d["profile"]["axis"]) < 0: a = -a
        d["points"][key + "_as"] = a.tolist(); d["points"][key] = P.mean(0).tolist(); print(os.path.basename(j), bone, a.round(2), "lengte mm", round(float(np.ptp(q @ a)) * 1000, 1), "dikte", round(float(np.ptp(q @ v[:, 0])) * 1000, 1))
    json.dump(d, open(j, "w"))
