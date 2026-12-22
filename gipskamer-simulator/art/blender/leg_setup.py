# Uitgevoerd vanuit build_characters.py: hartlijn van knie via enkel naar tenen, broekspijp korter, schoen uit.  Coordinaten: MakeHuman Y-omhoog, meters.
sg = 1 if side == "L" else -1
jm = lambda k: np.array(J[k], float)
LK, LA = jm(f"lowerleg01.{side}____head"), jm(f"foot.{side}____head"); LM = np.mean([jm(f"toe{i}-1.{side}____head") for i in (1, 2, 3, 4)], 0)
a_ax = (LA - LK) / np.linalg.norm(LA - LK); a_fw = (LM - LA) * np.array([1, 0, 1.]); a_fw /= np.linalg.norm(a_fw)
a_d = a_fw - a_ax * (a_fw @ a_ax); a_d /= np.linalg.norm(a_d); a_lat = np.cross(a_ax, a_d); a_lat = a_lat if a_lat[0] * sg > 0 else -a_lat
BR = .066; BA = math.acos(float(np.clip(a_ax @ a_fw, -1, 1))); n_end = a_d * math.cos(BA) - a_ax * math.sin(BA)
FH = .034; F0 = LA + a_ax * ((FH - LA[1]) / a_ax[1])                       # punt op de voethartlijn, recht onder de enkel
# draaipunt: BR voor de onderbeenlijn en BR boven de voetlijn
uu = np.linalg.solve(np.array([[a_ax @ a_ax, -(a_fw @ a_ax)], [a_ax @ a_d, -(a_fw @ a_d)]]), np.array([(F0 + n_end * BR - LK - a_d * BR) @ a_ax, (F0 + n_end * BR - LK - a_d * BR) @ a_d]))
LP = LK + a_d * BR + a_ax * uu[0]; TB = float((LP - LK) @ a_ax)
def leg_t(V):
    q = np.atleast_2d(V) - LP; a, b, d = q @ a_ax, q @ a_fw, q @ a_d; t = TB + BR * np.clip(np.arctan2(a, -d), 0, BA)
    foot = b >= 0; shank = (a <= 0) & ((b <= 0) | (np.abs(d + BR) < np.abs(-(q @ n_end) - BR)))
    return np.where(shank, TB + a, np.where(foot, TB + BR * BA + b, t))
def leg_frame(t):   # hartlijnpunt, as, voorkant
    p_ = min(max((t - TB) / BR, 0.), BA); x_ = a_ax * math.cos(p_) + a_d * math.sin(p_); d_ = a_d * math.cos(p_) - a_ax * math.sin(p_)
    return LP - d_ * BR + (a_ax * (t - TB) if t < TB else x_ * max(0., t - TB - BR * BA)), x_, d_
TMTP = float(leg_t(LM)[0]) - .016; TW = TB + BR * BA * .5
def leg_swell(t): return .0085 * np.exp(-((t - TW + .015) / .065) ** 2) + .0030 * np.exp(-((t - TW - .10) / .05) ** 2)
def cut(ob, f):
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table(); Vb = np.array([v.co for v in bm.verts]); Vm = np.stack([Vb[:, 0], Vb[:, 2], -Vb[:, 1]], 1)
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(f(Vm))[0]], context="VERTS"); bm.to_mesh(ob.data); bm.free()
below = lambda V, d: ((V - LK) @ a_ax > d) & (V[:, 0] * sg > 0)
deleted[below(P * S, -.075)] = False
cut(outfit, lambda V: below(V, -.045)); cut(shoes, lambda V: V[:, 0] * sg > 0)
print("PROFIEL been hoek", math.degrees(BA), "TB", TB, "MTP", TMTP, "enkel", TW, "draaipunt", LP)
