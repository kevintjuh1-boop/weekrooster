class_name BodyHull
extends RefCounted
## De kleding is in beeld iets ruimer dan het model (grow); dat is hier meegerekend, met wat speling voor de ademhaling.
## Romp, hals en kleding als botsvorm, in skeletruimte bij de huidige houding. Armen, benen en haar tellen niet mee.

var tri: TriangleMesh = TriangleMesh.new()
var center: Vector3
var faces: PackedVector3Array
var bone: int
var at: Transform3D            ## stand van de borst toen de vorm werd gemaakt

var round_: bool = false      ## band rond flank en rug: daar telt het oppervlak recht opzij vanuit de ruggengraat, zonder armen

## lean = hoe ver de romp achterover ligt.  arm = "L" of "R": alleen boven- en onderarm van die kant.
static func build(a: PatientActor, no_arms: bool = false, arm: String = "", lean: Basis = Basis.IDENTITY) -> BodyHull:
	var h: BodyHull = BodyHull.new(); h.round_ = no_arms; var sk: Skeleton3D = a.skeleton; var faces: PackedVector3Array = PackedVector3Array()
	h.bone = a.pose.b("spine02"); h.at = sk.get_bone_global_pose(h.bone); h.center = a.pose.pos("neck01") + Vector3(0, -0.07, 0.015)
	for n: String in ["lichaam", "kleding"]:
		var mi: MeshInstance3D = a.meshes.get(n)
		if mi == null or mi.skin == null: continue
		var m: Array[Transform3D] = []; var use: PackedByteArray = PackedByteArray()
		for k: int in mi.skin.get_bind_count():
			var nm: String = mi.skin.get_bind_name(k); var bi: int = sk.find_bone(nm) if nm != "" else mi.skin.get_bind_bone(k)
			nm = sk.get_bone_name(bi); m.append(sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(k))
			use.append(1 if (nm.begins_with("spine") or nm.begins_with("clavicle") or nm.begins_with("shoulder") or (not no_arms and nm.begins_with("upperarm01")) or nm.begins_with("neck01") or nm.begins_with("breast") or nm.begins_with("pelvis") or nm == "root" if arm == "" else nm.ends_with(arm) and (nm.begins_with("upperarm") or nm.begins_with("lowerarm"))) else 0)
		for s: int in mi.mesh.get_surface_count():
			var ar: Array = mi.mesh.surface_get_arrays(s); var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]; var grow: float = 0.0068 if n == "kleding" else 0.0; var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]; var we: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]; var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var w: int = bo.size() / v.size(); var o: PackedVector3Array = PackedVector3Array(); o.resize(v.size()); var ok: PackedByteArray = PackedByteArray(); ok.resize(v.size())
			for i: int in v.size():
				var good: float = 0.0
				for q: int in w: good += we[i * w + q] * use[bo[i * w + q]]
				if good < 0.5: continue
				ok[i] = 1; var p: Vector3 = Vector3.ZERO
				for q: int in w:
					if we[i * w + q] > 0.0: p += (m[bo[i * w + q]] * (v[i] + no[i] * grow)) * we[i * w + q]
				o[i] = p
			for f: int in range(0, ix.size(), 3):
				if ok[ix[f]] and ok[ix[f + 1]] and ok[ix[f + 2]]: faces.append(o[ix[f]]); faces.append(o[ix[f + 1]]); faces.append(o[ix[f + 2]])
	if lean != Basis.IDENTITY:   # achterover: de vorm rechtop zetten, want voor, achter en hoogte tellen vanuit de romp
		var up: Transform3D = Transform3D(lean.inverse(), Vector3.ZERO); faces = up * faces; h.center = up * a.pose.pos("neck01") + Vector3(0, -0.07, 0.015); h.at = up * h.at
	h.faces = faces; h.tri.create_from_faces(faces); return h

## Op borst en buik telt het oppervlak recht van voren (een band valt eroverheen en glijdt niet zijwaarts weg);
## rond hals en schouders telt het oppervlak vanuit het midden van de borst.
func _front(p: Vector3) -> bool:
	return p.y < center.y + 0.015 and p.z > center.z

func _axis(p: Vector3) -> Vector3: return Vector3(center.x, p.y, center.z - 0.03) if round_ and p.y < center.y - 0.02 and not (_front(p) and absf(p.x - center.x) < 0.10) else center

func outer(p: Vector3) -> Dictionary:
	var o: Vector3 = _axis(p)
	if o != center: var e: Vector3 = (p - o).normalized(); return tri.intersect_ray(o + e * 0.8, -e)
	if _front(p): return tri.intersect_ray(p + Vector3(0, 0, 0.8), Vector3(0, 0, -1))
	var d: Vector3 = (p - center).normalized(); return tri.intersect_ray(center + d * 0.8, -d)

## Schuift p naar buiten tot hij minstens gap boven het lichaam ligt.
func push(p: Vector3, gap: float) -> Vector3:
	var r: Dictionary = outer(p)
	if r.is_empty(): return p
	var q: Vector3 = r["position"]
	var o: Vector3 = _axis(p)
	if o != center: return o + (p - o).normalized() * maxf(p.distance_to(o), q.distance_to(o) + gap)
	if _front(p): return Vector3(p.x, p.y, maxf(p.z, q.z + gap))
	var d: float = q.distance_to(center) + gap
	return center + (p - center).normalized() * d if p.distance_to(center) < d else p
