class_name Implants
extends RefCounted
## Plaat, schroeven en pennen na een operatie, in rusthouding. Schematisch: genoeg om op de foto te herkennen, geen operatietechniek.

## Geeft [mesh, transform] per onderdeel. at = midden, ax = botrichting, side = kant waar de plaat ligt, r = straal van het bot.
static func parts(site: StringName, at: Vector3, ax: Vector3, side: Vector3, r: float, leg: bool) -> Array[Array]:
	var out: Array[Array] = []; side = (side - ax * side.dot(ax)).normalized(); var w: Vector3 = ax.cross(side).normalized()
	match site:
		&"scafoid": out.append(_rod(at - ax * 0.0095, at + ax * 0.0095, 0.0014))
		&"duim":
			out.append(_rod(at - ax * 0.012 + side * 0.004, at + ax * 0.022 - side * 0.003, 0.0007)); out.append(_rod(at - ax * 0.010 - w * 0.005, at + ax * 0.020 + w * 0.004, 0.0007))
		&"olecranon", &"knieschijf":   # twee pennen met een draadlus
			var l: float = 0.022 if site == &"knieschijf" else 0.045; var d: float = 0.008 if site == &"knieschijf" else 0.004
			for k: float in [-1.0, 1.0]: out.append(_rod(at + ax * (0.022 if site == &"knieschijf" else 0.017) + w * d * k, at - ax * l + w * d * k, 0.0009))
			var a: Array[Vector3] = [at + ax * l * 0.6 + w * d, at + ax * l * 0.6 - w * d, at - ax * l * 0.6 + w * d, at - ax * l * 0.6 - w * d]
			for q: Array in [[0, 1], [1, 2], [2, 3], [3, 0]]: out.append(_rod(a[q[0]] + side * r, a[q[1]] + side * r, 0.0006))
		_:
			var n: int = 7 if leg else 6; var gap: float = 0.014 if leg else 0.0105; var b: BoxMesh = BoxMesh.new(); b.size = Vector3(0.011 if leg else 0.0085, n * gap, 0.0028)
			out.append([b, Transform3D(Basis(w, ax, w.cross(ax)), at + side * (r + 0.0014))])
			for i: int in n:
				if absf(i - (n - 1) * 0.5) < 0.6: continue
				var p: Vector3 = at + ax * (i - (n - 1) * 0.5) * gap; out.append(_rod(p + side * (r + 0.003), p - side * (r + 0.001), 0.0015 if leg else 0.0012))
	return out

static func _rod(a: Vector3, b: Vector3, r: float) -> Array:
	var c: CylinderMesh = CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = 10; c.rings = 1
	return [c, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)]
