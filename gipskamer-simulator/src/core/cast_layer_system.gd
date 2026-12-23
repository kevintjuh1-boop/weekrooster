class_name CastLayerSystem
extends RefCounted
## Alle handelingen aan het verband. Zuivere logica (geen nodes), zodat 3D-gameplay en tests dezelfde code gebruiken.

var profile: LimbProfile
var state: CastState
var revision: int = 0
const HOLE_MARGIN: float = 0.006   ## cellen net binnen de duimopening krijgen ook materiaal; de weergave snijdt ze op de vloeiende rand af

func _init(p: LimbProfile, s: CastState) -> void:
	profile = p; state = s

class Stroke extends RefCounted:
	## Een doorlopende wikkeling met een rol.
	var layer: CastState.Layer
	var mat: MaterialDefinition
	var width: float
	var theta: float
	var t: float
	var turns: float = 0.0
	var order: float = 0.0          ## omwentelingen van deze laag tot nu toe
	var dirty_min: int = 9999
	var dirty_max: int = -1

func begin_stroke(material_id: StringName, width_cm: float, t: float, theta: float, hour: float, color: int = 0) -> Stroke:
	var s: Stroke = Stroke.new()
	s.mat = GameDatabase.material(material_id); s.width = width_cm * 0.01; s.t = t; s.theta = theta
	if not state.layers.is_empty() and state.layers[-1].material == material_id and state.layers[-1].color == color and is_equal_approx(state.layers[-1].lap_w, s.width):
		s.layer = state.layers[-1]
		for o: float in s.layer.lap_o:
			s.order = maxf(s.order, o)
		s.order = floorf(s.order) + 1.0
	else:
		s.layer = state.add_layer(material_id, hour); s.layer.wrapped = true; s.layer.color = color; s.layer.lap_w = s.width
	if s.mat.kind == MaterialDefinition.Kind.RIGID:
		_wet_on_wet()
	return s

func _wet_on_wet() -> void:
	# Nieuwe natte laag op (deels) uitgehard gips: het geheel moet opnieuw uitharden.
	state.cure = minf(state.cure, 0.35) if rigid_mean() > 0.0 else 0.0

## Rol verder: dtheta in radialen, dt_axis in meters, tension 0..1.
func advance(s: Stroke, dtheta: float, dt_axis: float, tension: float) -> void:
	var na: int = profile.na
	var steps: int = maxi(1, int(ceilf(absf(dtheta) / (TAU / na))))
	for k: int in steps:
		var before: int = int(floorf(s.theta / TAU * na))
		s.theta += dtheta / steps
		s.t = clampf(s.t + dt_axis / steps, profile.t0, profile.t1)
		var after: int = int(floorf(s.theta / TAU * na))
		if before != after:
			s.order += 1.0 / na; s.layer.lap_dir = signf(dtheta)
			_deposit_column(s, posmod(after, na), tension)
	s.turns += absf(dtheta) / TAU
	revision += 1

func _deposit_column(s: Stroke, j: int, tension: float) -> void:
	var p: LimbProfile = profile
	var half: float = s.width * 0.5
	var i0: int = maxi(0, int(floorf(p.t_row(s.t - half))))
	var i1: int = mini(p.nt - 1, int(ceilf(p.t_row(s.t + half))))
	var row_h: float = (p.t1 - p.t0) / (p.nt - 1)
	for i: int in range(i0, i1 + 1):
		var c: int = i * p.na + j
		if p.thumb_sd[c] < -HOLE_MARGIN or p.row_t(i) > s.layer.trim_b + 0.003 or p.row_t(i) < s.layer.trim_a - 0.003:
			continue
		var cov: float = clampf((half - absf(p.row_t(i) - s.t)) / row_h + 0.5, 0.0, 1.0)
		if cov <= 0.0:
			continue
		var add: float = s.mat.ply_mm * cov
		var th: float = s.layer.thickness[c]
		s.layer.tension[c] = (s.layer.tension[c] * th + tension * add) / maxf(th + add, 1e-5)
		s.layer.thickness[c] = th + add
		if cov > 0.5:
			s.layer.lap_t[c] = s.t; s.layer.lap_o[c] = s.order
		if s.mat.kind == MaterialDefinition.Kind.RIGID:
			state.cut[c] = 0
	s.dirty_min = mini(s.dirty_min, i0); s.dirty_max = maxi(s.dirty_max, i1)

func pull_stockinette(material_id: StringName, t_from: float, t_to: float, hour: float) -> void:
	var l: CastState.Layer = state.add_layer(material_id, hour)
	var m: MaterialDefinition = GameDatabase.material(material_id)
	for i: int in profile.nt:
		if profile.row_t(i) >= t_from and profile.row_t(i) <= t_to:
			for j: int in profile.na:
				var c: int = i * profile.na + j
				if profile.thumb_sd[c] > -HOLE_MARGIN:
					l.thickness[c] = m.ply_mm; l.tension[c] = 0.12
	revision += 1

## Randen afwerken: kous en watten worden teruggeslagen en verdwijnen onder de rand van het gips, ook rond de duim.
## Er steekt een zachte, ronde rol van ruim een centimeter onder het gips uit. tension = hoe ver de rol onder het gips ligt.
const ROLL_MM: float = 13.0
func fold_edges(hour: float) -> bool:
	var p: LimbProfile = profile
	if state.layers.is_empty() or not state.layers.any(func(x: CastState.Layer) -> bool: return x.material == &"tricot") or state.layers.any(func(x: CastState.Layer) -> bool: return x.fold):
		return false
	var hard: PackedByteArray = PackedByteArray(); hard.resize(state.cells); var n: int = 0; var rim: float = 9.0
	if state.thumb_fixed():   # de zoom bij de knokkels loopt dan recht langs de gipsrand
		rim = 0.0
		for c: int in state.cells:
			if rigid_at(c) > 0.3: rim = maxf(rim, p.row_t(c / p.na))
	for c: int in state.cells:   # de duimopening telt als dicht: die krijgt een eigen rol (ThumbRim)
		if rigid_at(c) > 0.3 or state.cut[c] or (n > 0 and p.thumb_sd[c] < 0.004 and p.row_t(c / p.na) <= rim):
			hard[c] = 1; n += 1
	if n < p.na * 6:
		return false
	var d: PackedFloat32Array = edge_distance(hard, 0.024); var l: CastState.Layer = state.add_layer(&"tricot", hour); l.fold = true
	for c: int in state.cells:
		if not hard[c]: d[c] = -d[c]
	for k: int in 3:   # celtrapjes gladstrijken
		var q: PackedFloat32Array = d.duplicate()
		for i: int in p.nt:
			for j: int in p.na:
				d[i * p.na + j] = 0.34 * q[i * p.na + j] + 0.165 * (q[i * p.na + (j + 1) % p.na] + q[i * p.na + posmod(j - 1, p.na)] + q[mini(i + 1, p.nt - 1) * p.na + j] + q[maxi(i - 1, 0) * p.na + j])
	for c: int in state.cells:
		if p.thumb_sd[c] < 0.0:
			for q: CastState.Layer in state.layers:
				if q != l and q.material in [&"tricot", &"watten"]: q.thickness[c] = 0.0
			continue
		var x: float = d[c] * 1000.0      # mm: + = op het gips, - = erbuiten
		var out: float = ROLL_MM   # voorbij de rand loopt de dikte naar nul, zodat de zoom vloeiend is
		if x > -out - 5.0 and x < 5.0:   # half ovaal: bol tegen het gips aan, rond af naar de huid
			l.thickness[c] = maxf(0.02, 3.4 * sqrt(maxf(0.0, 1.0 - pow(minf(0.0, x + 2.0) / (out - 2.0), 2.0)))); l.tension[c] = smoothstep(-2.5, 0.5, x)
		if x <= -3.0:
			for q: CastState.Layer in state.layers:   # wat eerst uitstak zit nu in de rol
				if q != l and q.material in [&"tricot", &"watten"]: q.thickness[c] = 0.0
	revision += 1
	return true

## Afstand (m) tot de rand van een gebied, aan beide zijden; begrensd op maxd.
func edge_distance(mask: PackedByteArray, maxd: float) -> PackedFloat32Array:
	var p: LimbProfile = profile; var na: int = p.na; var d: PackedFloat32Array = PackedFloat32Array(); d.resize(state.cells); d.fill(maxd); var q: PackedInt32Array = PackedInt32Array()
	var dt: float = (p.t1 - p.t0) / (p.nt - 1)
	for i: int in p.nt:
		for j: int in na:
			var c: int = i * na + j; var m: int = mask[c]; var da: float = p.radius[c] * TAU / na
			if mask[i * na + (j + 1) % na] != m or mask[i * na + posmod(j - 1, na)] != m: d[c] = da * 0.5
			if (i > 0 and mask[c - na] != m) or (i < p.nt - 1 and mask[c + na] != m): d[c] = minf(d[c], dt * 0.5)
			if m and (i == 0 or i == p.nt - 1): d[c] = minf(d[c], dt * 0.5)
			if d[c] < maxd: q.append(c)
	var k: int = 0
	while k < q.size():
		var c: int = q[k]; k += 1; var i: int = c / na; var j: int = c % na; var da: float = p.radius[c] * TAU / na
		for s: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var i2: int = i + s.x
			if i2 < 0 or i2 >= p.nt: continue
			var c2: int = i2 * na + posmod(j + s.y, na); var v: float = d[c] + sqrt(pow(s.x * dt, 2.0) + pow(s.y * da, 2.0))
			if v < d[c2] - 1e-5: d[c2] = v; q.append(c2)
	return d

func place_splint(material_id: StringName, theta: float, arc_m: float, t_from: float, t_to: float, hour: float) -> void:
	var l: CastState.Layer = state.add_layer(material_id, hour)
	var m: MaterialDefinition = GameDatabase.material(material_id)
	for i: int in profile.nt:
		var t: float = profile.row_t(i)
		if t < t_from or t > t_to:
			continue
		for j: int in profile.na:
			var c: int = i * profile.na + j
			var d: float = absf(angle_difference(TAU * j / profile.na, theta)) * maxf(profile.radius[c], 0.012)
			if d <= arc_m * 0.5 and profile.thumb_sd[c] > -HOLE_MARGIN:
				l.thickness[c] = m.ply_mm * clampf((arc_m * 0.5 - d) / 0.004 + 0.35, 0.0, 1.0); l.tension[c] = 0.1; state.cut[c] = 0
	state.cure = 0.0
	revision += 1

## Brace rondom, in een of meer stukken (van, tot): bij een scharnierbrace blijft het gewricht zelf vrij.
func place_brace(material_id: StringName, bands: Array[Vector2], hour: float) -> void:
	var l: CastState.Layer = state.add_layer(material_id, hour); var ply: float = GameDatabase.material(material_id).ply_mm
	for i: int in profile.nt:
		var t: float = profile.row_t(i)
		if not bands.any(func(b: Vector2) -> bool: return t >= b.x and t <= b.y): continue
		for j: int in profile.na:
			var c: int = i * profile.na + j
			if profile.thumb_sd[c] > -HOLE_MARGIN: l.thickness[c] = ply; l.tension[c] = 0.1; state.cut[c] = 0
	state.cure = 1.0; revision += 1

## Modelleren. depth_mm per aanroep; vlakke hand = brede druk, vingertoppen = smalle, scherpe deuk.
func mold(t: float, theta: float, depth_mm: float, fingertip: bool) -> bool:
	if state.cure > 0.7 or not has_rigid():
		return false
	var rad: float = 0.009 if fingertip else 0.026
	var soft: float = 1.0 - state.cure / 0.7
	var i_mid: int = int(roundf(profile.t_row(t)))
	var span: int = int(ceilf(rad * 2.2 / ((profile.t1 - profile.t0) / profile.nt)))
	for i: int in range(maxi(0, i_mid - span), mini(profile.nt, i_mid + span + 1)):
		var di: float = pow(profile.row_t(i) - t, 2.0)
		for j: int in profile.na:
			var c: int = i * profile.na + j; var arc: float = angle_difference(TAU * j / profile.na, theta) * maxf(profile.radius[c], 0.012)
			if (di + arc * arc) > 5.0 * rad * rad or rigid_at(c) <= 0.0:
				continue
			var d2: float = (di + arc * arc) / (rad * rad)
			if d2 > 5.0:
				continue
			var w: float = exp(-d2)
			state.mold[c] = maxf(state.mold[c] - depth_mm * w * soft, -4.0)
			if fingertip:
				state.finger_dents[c] = minf(1.0, state.finger_dents[c] + depth_mm * w * soft * 0.5)
	revision += 1
	return true

## Inkorten: alles voorbij t (distaal) of voor t (proximaal) verwijderen.
func trim(t: float, distal: bool) -> void:
	for l: CastState.Layer in state.layers:
		if distal: l.trim_b = minf(l.trim_b, t)
		else: l.trim_a = maxf(l.trim_a, t)
	for i: int in profile.nt:
		var rt: float = profile.row_t(i)
		if (distal and rt > t + 0.003) or (not distal and rt < t - 0.003):
			for l: CastState.Layer in state.layers:
				for j: int in profile.na:
					l.thickness[i * profile.na + j] = 0.0; l.lap_t[i * profile.na + j] = -1.0
	revision += 1

## Zagen: verwijdert harde laag in een smalle strook tussen twee punten (ook over rafelige randen).
func saw(t_a: float, t_b: float, theta: float) -> void:
	var a: int = int(floorf(profile.t_row(minf(t_a, t_b)))); var b: int = int(ceilf(profile.t_row(maxf(t_a, t_b))))
	var j: int = int(roundf(fposmod(theta, TAU) / TAU * profile.na)) % profile.na
	for i: int in range(maxi(0, a), mini(profile.nt, b + 1)):
		state.cut[i * profile.na + j] = 1
	revision += 1

func spread(gap_mm: float) -> bool:
	if not is_split():
		return false
	state.split_gap_mm = clampf(gap_mm, 0.0, 14.0)
	revision += 1
	return true

func remove_all() -> CastState:
	state = CastState.new(profile.nt * profile.na)
	revision += 1
	return state

func rigid_at(c: int) -> float:
	if state.cut[c]:
		return 0.0
	var r: float = 0.0
	for l: CastState.Layer in state.layers:
		if GameDatabase.material(l.material).stiffness > 0.0:
			r += l.thickness[c]
	return r

func rigid_mean() -> float:
	var s: float = 0.0
	for l: CastState.Layer in state.layers:
		if GameDatabase.material(l.material).stiffness > 0.0:
			for x: float in l.thickness:
				s += x
	return s / maxi(1, state.cells)

func has_rigid() -> bool:
	return state.layers.any(func(l: CastState.Layer) -> bool: return GameDatabase.material(l.material).stiffness > 0.0)

func has_kind(k: MaterialDefinition.Kind) -> bool:
	return state.layers.any(func(l: CastState.Layer) -> bool: return GameDatabase.material(l.material).kind == k)

## Doorgezaagd over de hele lengte? Iedere rij met harde laag moet minstens een zaagcel bevatten.
func is_split() -> bool:
	return cut_progress() >= 0.93   # het laatste randje breekt bij het spreiden

func cut_progress() -> float:
	var rows: int = 0
	var done: int = 0
	for i: int in profile.nt:
		var rigid: bool = false
		var cutrow: bool = false
		for j: int in profile.na:
			var c: int = i * profile.na + j
			if state.cut[c]:
				cutrow = true
			elif not rigid and rigid_at(c) > 0.3:
				rigid = true
		if rigid or cutrow:
			rows += 1
			if cutrow:
				done += 1
	return float(done) / rows if rows > 0 else 0.0

## Aantal afzonderlijke zaaglijnen (hoekgroepen); 2 = gips kan eraf.
func cut_lines() -> int:
	var cols: PackedInt32Array = PackedInt32Array(); cols.resize(profile.na)
	for c: int in state.cells:
		if state.cut[c]:
			cols[c % profile.na] += 1
	var n: int = 0
	var inside: bool = false
	var need: int = profile.nt / 3
	for j: int in profile.na:
		var on: bool = cols[j] > need
		if on and not inside:
			n += 1
		inside = on
	if cols[0] > need and cols[profile.na - 1] > need and n > 1:
		n -= 1
	return n

## Uitharding in minuten simulatietijd.
func cure_step(minutes: float) -> void:
	var m: float = 0.0
	for l: CastState.Layer in state.layers:
		m = maxf(m, GameDatabase.material(l.material).cure_minutes)
	if m > 0.0:
		state.cure = minf(1.0, state.cure + minutes / m)
