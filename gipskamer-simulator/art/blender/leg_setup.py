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
KNEE_UP = .62 * float(np.linalg.norm(LK - jm(f"upperleg01.{side}____head")))   # broekspijp tot halverwege het bovenbeen: er moet ook bovenbeengips onder passen
deleted[below(P * S, -KNEE_UP - .03)] = False
def hem(ob, h):   # broekspijp recht afknippen met een zoom, zodat er geen rafelrand ontstaat
    y2b = lambda v: Vector((v[0], -v[2], v[1])); co, no = y2b(LK + a_ax * h), y2b(a_ax); bm = bmesh.new(); bm.from_mesh(ob.data)
    fs = [f for f in bm.faces if all(v.co.x * sg > 0 for v in f.verts) and min(v.co.z for v in f.verts) < co.z + .12]
    g = list({e for f in fs for e in f.edges} | {v for f in fs for v in f.verts}) + fs
    r = bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=no, clear_outer=True); ed_ = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    c_ = sum((v.co for e in ed_ for v in e.verts), Vector()) / max(1, 2 * len(ed_))
    for d_, up_ in ((.004, 0), (.002, .022)):
        x = bmesh.ops.extrude_edge_only(bm, edges=ed_)["geom"]; ed_ = [e for e in x if isinstance(e, bmesh.types.BMEdge)]
        for v in [v for v in x if isinstance(v, bmesh.types.BMVert)]: q_ = v.co - c_; q_ -= no * q_.dot(no); v.co -= q_.normalized() * d_ + no * up_
    bm.to_mesh(ob.data); bm.free()
hem(outfit, -KNEE_UP); cut(shoes, lambda V: V[:, 0] * sg > 0)
print("PROFIEL been hoek", math.degrees(BA), "TB", TB, "MTP", TMTP, "enkel", TW, "draaipunt", LP)
