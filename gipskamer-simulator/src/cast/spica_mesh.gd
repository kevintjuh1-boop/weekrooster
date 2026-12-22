class_name SpicaMesh
extends RefCounted
## Duimdeel van een laag kous, watten of gips. Het begint vlak op de laag om de hand, buigt vloeiend omhoog en loopt door
## tot vlak onder het bovenste kootje. Per laag een eigen vel, zodat arm en duim een geheel vormen.

const COLS: int = 37
const BLEND: int = 13                  ## rijen van de hand naar de duim
const TUBE: int = 12                   ## rijen langs de duim
const TAPE: float = 0.026              ## breedte van een slag om de duim
const PITCH: float = 0.0105            ## opschuiven per omwenteling
const TURNS: float = 4.5               ## omwentelingen om de hele duim te bedekken

var pos: PackedVector3Array
var nor: PackedVector3Array
var uv: PackedVector2Array
var rows: int = BLEND + TUBE
var length: float = 0.04
var end_center: Vector3
var end_axis: Vector3
var end_ring: PackedVector3Array       ## rand van deze laag, voor de omgeslagen kous

## outer = buitenkant van deze laag om de arm; lift = dikte op de duim t/m deze laag; back = hoeveel korter dan de meting.
static func build(p: LimbProfile, outer: PackedFloat32Array, lift: float, back: float, edge: float) -> SpicaMesh:
	var m: SpicaMesh = SpicaMesh.new(); var o: Vector4 = p.thumb_oval; var d: Dictionary = p.thumb; var nr: int = int(d["rows"]); var n: int = COLS - 1
	var base_r: float = 0.0; _mid = PackedVector3Array(); _dir = PackedVector3Array()
	for i: int in nr: _mid.append(LimbProfile._v(d["center"][i])); _dir.append(LimbProfile._v(d["e1"][i]).cross(LimbProfile._v(d["e2"][i])))
	for k: int in 12: var q: Vector2 = ThumbRim._at(o, TAU * k / 12.0, 1.2); base_r = maxf(base_r, p.sample(outer, q.x, q.y))
	var f0: float = nr - 3.0
	for i: int in nr:   # eerste ring die ruim buiten de hand ligt
		if p.to_limb(LimbProfile._v(d["center"][i])).z > base_r + 0.006: f0 = minf(i, nr - 3.0); break
	var f1: float = nr - 1.0; var step: float = LimbProfile._v(d["center"][nr - 1]).distance_to(LimbProfile._v(d["center"][nr - 2])); f1 -= back / maxf(step, 0.0005)
	f1 = maxf(f1, f0 + 1.5); var up: Vector3 = p.dir(o.y, o.x); var along: Vector3 = p.axis_at(o.x); along = (along - up * along.dot(up)).normalized(); var side: Vector3 = p.dir(o.y + PI * 0.5, o.x); side = (side - up * side.dot(up) - along * side.dot(along)).normalized()
	m.pos.resize(m.rows * COLS); var r0: Array[Vector3] = _ring(d, f0); var ax0: Vector3 = r0[1].cross(r0[2]).normalized()
	for j: int in n:
		var a: float = TAU * j / n; var dir: Vector3 = along * cos(a) + side * sin(a)
		var foot: Array[Vector3] = []
		for e: float in [1.55, 1.38]: var q: Vector2 = ThumbRim._at(o, a, e); q.x = minf(q.x, edge - (0.002 if e > 1.5 else 0.004)); foot.append(p.axis_point(q.x) + p.dir(q.y, q.x) * (p.sample(outer, q.x, q.y) - (0.0006 if e > 1.5 else 0.0)))
		var top: Vector3 = _on_thumb(d, f0, dir, lift); var s: float = top.distance_to(foot[0]); var t0: Vector3 = (foot[1] - foot[0]).normalized() * s * 1.05; var t1: Vector3 = ax0 * s * 1.05
		for i: int in m.rows:
			var v: Vector3
			if i < BLEND: var u: float = float(i) / BLEND; v = _hermite(foot[0], t0, top, t1, u); v = _clear(p, d, outer, v, lift, u)
			else: v = _on_thumb(d, lerpf(f0, f1, float(i - BLEND) / (TUBE - 1)), dir, lift)
			m.pos[i * COLS + j] = v
	for k: int in 3: m._soften()
	for i: int in m.rows: m.pos[i * COLS + n] = m.pos[i * COLS]
	var run: PackedFloat32Array = PackedFloat32Array([0.0]); var c0: float = 0.0
	for i: int in range(1, m.rows):
		var w: float = 0.0
		for j: int in range(0, n, 6): w += m.pos[i * COLS + j].distance_to(m.pos[(i - 1) * COLS + j])
		c0 += w / 6.0; run.append(c0)
	m.length = c0; m.nor.resize(m.pos.size()); m.uv.resize(m.pos.size())
	for i: int in m.rows:
		for j: int in COLS:
			var ja: int = (j + 1) % n; var jb: int = posmod(j - 1, n); var i1: int = mini(i + 1, m.rows - 1); var i0: int = maxi(i - 1, 0)
			m.nor[i * COLS + j] = (m.pos[i * COLS + ja] - m.pos[i * COLS + jb]).cross(m.pos[i1 * COLS + j] - m.pos[i0 * COLS + j]).normalized(); m.uv[i * COLS + j] = Vector2(float(j) / n, run[i])
	var r1: Array[Vector3] = _ring(d, f1); m.end_center = r1[0]; m.end_axis = r1[1].cross(r1[2]).normalized(); m.end_ring = m.pos.slice((m.rows - 1) * COLS, m.rows * COLS)
	if m.nor[BLEND * COLS + COLS * (TUBE / 2)].dot(m.pos[BLEND * COLS + COLS * (TUBE / 2)] - r1[0]) < 0.0:
		for i: int in m.nor.size(): m.nor[i] = -m.nor[i]
	return m

static var _mid: PackedVector3Array    ## duimringen van de laatste bouw: midden en as
static var _dir: PackedVector3Array

static func _hermite(a: Vector3, ta: Vector3, b: Vector3, tb: Vector3, u: float) -> Vector3:
	var u2: float = u * u; var u3: float = u2 * u; return a * (2.0 * u3 - 3.0 * u2 + 1.0) + ta * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + tb * (u3 - u2)

static func _ring(d: Dictionary, f: float) -> Array[Vector3]:
	var i: int = clampi(int(f), 0, int(d["rows"]) - 2); var u: float = clampf(f - i, 0.0, 1.0); var r: Array[Vector3] = []
	for k: String in ["center", "e1", "e2"]: r.append(LimbProfile._v(d[k][i]).lerp(LimbProfile._v(d[k][i + 1]), u))
	return r

static func _radius(d: Dictionary, f: float, a: float) -> float:
	var n: int = int(d["cols"]); var i: int = clampi(int(f), 0, int(d["rows"]) - 2); var u: float = clampf(f - i, 0.0, 1.0); var x: float = fposmod(a / TAU, 1.0) * n; var j: int = int(x) % n; var w: float = x - floorf(x); var r: Array = d["radius"]
	return lerpf(lerpf(float(r[i * n + j]), float(r[i * n + (j + 1) % n]), w), lerpf(float(r[(i + 1) * n + j]), float(r[(i + 1) * n + (j + 1) % n]), w), u)

## Punt op de duim in de richting dir (gezien vanaf de duimas).
static func _on_thumb(d: Dictionary, f: float, dir: Vector3, lift: float) -> Vector3:
	var r: Array[Vector3] = _ring(d, f); var a: float = atan2(dir.dot(r[2]), dir.dot(r[1])); return r[0] + (r[1] * cos(a) + r[2] * sin(a)) * (_radius(d, f, a) + lift)

## Nooit door de hand of de duimmuis heen.
static func _clear(p: LimbProfile, d: Dictionary, outer: PackedFloat32Array, v: Vector3, lift: float, u: float) -> Vector3:
	var l: Vector3 = p.to_limb(v)
	if p.sample(p.thumb_sd, l.x, l.y) > 0.0:
		var low: float = p.sample(outer, l.x, l.y) + 0.0006 * u - 0.0006 * (1.0 - u)
		if l.z < low: v = p.axis_point(l.x) + p.dir(l.y, l.x) * low
	var best: int = 0; var near: float = 9.0
	for i: int in _mid.size():
		var h: float = absf((v - _mid[i]).dot(_dir[i]))
		if h < near: near = h; best = i
	if near < 0.003:
		var r: Array[Vector3] = _ring(d, best); var q: Vector3 = v - r[0]; var x: float = q.dot(r[1]); var y: float = q.dot(r[2]); var len: float = sqrt(x * x + y * y); var need: float = _radius(d, best, atan2(y, x)) + lift
		if len < need and len > 1e-4: v += (r[1] * x + r[2] * y) * (need / len - 1.0)
	return v

func _soften() -> void:
	var q: PackedVector3Array = pos.duplicate(); var n: int = COLS - 1
	for i: int in range(1, rows - 1):
		for j: int in n: pos[i * COLS + j] = 0.4 * q[i * COLS + j] + 0.15 * (q[i * COLS + (j + 1) % n] + q[i * COLS + posmod(j - 1, n)] + q[(i - 1) * COLS + j] + q[(i + 1) * COLS + j])

## Tekent tot voortgang k (0..1). half = alleen de rugzijde, voor een spalk. lip = rand naar binnen omgezet.
func draw(m: MeshInstance3D, k: float, thick: float, half: bool) -> void:
	var end: int = clampi(int(ceilf(k * (rows - 1))), 1, rows - 1); var v: PackedVector3Array = pos.slice(0, (end + 1) * COLS); var nn: PackedVector3Array = nor.slice(0, (end + 1) * COLS); var u: PackedVector2Array = uv.slice(0, (end + 1) * COLS); var ax: Vector3 = Vector3.ZERO
	for j: int in range(0, COLS - 1, 6): ax += pos[end * COLS + j] - pos[(end - 1) * COLS + j]
	ax = ax.normalized()
	for h: int in 3:   # dikte van de rand
		for j: int in COLS:
			var i: int = end * COLS + j; var w: float = [0.35, 0.8, 1.0][h]; v.append(pos[i] - nor[i] * thick * w + ax * [0.0006, 0.0005, 0.0][h]); nn.append((nor[i] * (1.0 - w) + ax * [0.6, 1.0, 0.8][h]).normalized()); u.append(uv[i] + Vector2(0, thick * w))
	RollView._fill(m, v, nn, u, COLS, end + 4, 0.3)
	if not half: return
	var ar: Array = (m.mesh as ArrayMesh).surface_get_arrays(0); var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]; var keep: PackedInt32Array = PackedInt32Array(); var side: int = (COLS - 1) / 4   # kolommen aan de rugzijde
	for q: int in range(0, ix.size(), 3):
		var j: int = ix[q] % COLS
		if absi(posmod(j - side * 3 + (COLS - 1) / 2, COLS - 1) - (COLS - 1) / 2) < side + 2: keep.append_array(ix.slice(q, q + 3))
	ar[Mesh.ARRAY_INDEX] = keep; (m.mesh as ArrayMesh).clear_surfaces(); (m.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)

## Slagen van de rol, op dezelfde manier als om de arm: elke slag ligt half over de vorige.
func laps() -> ImageTexture:
	var h: int = 48; var w: int = 36; var f: PackedFloat32Array = PackedFloat32Array(); f.resize(w * h * 4)
	for i: int in h:
		var t: float = length * i / (h - 1)
		for j: int in w:
			var u: float = float(j) / w; var top: float = floorf((t + TAPE * 0.5) / PITCH - u); var k: int = (i * w + j) * 4; f[k] = maxf(0.0, (top + u) * PITCH); f[k + 1] = top + u + 3.0; f[k + 3] = 1.0
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, f.to_byte_array()))

## Plek van de rol bij voortgang k en hoek a: punt, duimas en richting naar buiten (Limb-ruimte).
func spot(k: float, a: float) -> Array[Vector3]:
	var i: int = clampi(int(k * (rows - 1)), 0, rows - 2); var j: int = posmod(int(a / TAU * (COLS - 1)), COLS - 1); var w: float = fposmod(a / TAU * (COLS - 1), 1.0); var q: int = i * COLS + j; var ax: Vector3 = (pos[q + COLS] - pos[q]).normalized()
	return [pos[q].lerp(pos[q + 1], w), ax, nor[q].lerp(nor[q + 1], w).normalized()]
