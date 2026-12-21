class_name CastLayerSystem
extends RefCounted
## Alle handelingen aan het verband. Zuivere logica (geen nodes), zodat 3D-gameplay en tests dezelfde code gebruiken.

var profile: LimbProfile
var state: CastState
var revision: int = 0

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
	var dirty_min: int = 9999
	var dirty_max: int = -1

func begin_stroke(material_id: StringName, width_cm: float, t: float, theta: float, hour: float) -> Stroke:
	var s: Stroke = Stroke.new()
	s.mat = GameDatabase.material(material_id); s.width = width_cm * 0.01; s.t = t; s.theta = theta
	if not state.layers.is_empty() and state.layers[-1].material == material_id:
		s.layer = state.layers[-1]
	else:
		s.layer = state.add_layer(material_id, hour)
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
		if p.thumb_hole[c]:
			continue
		var cov: float = clampf((half - absf(p.row_t(i) - s.t)) / row_h + 0.5, 0.0, 1.0)
		if cov <= 0.0:
			continue
		var add: float = s.mat.ply_mm * cov
		var th: float = s.layer.thickness[c]
		s.layer.tension[c] = (s.layer.tension[c] * th + tension * add) / maxf(th + add, 1e-5)
		s.layer.thickness[c] = th + add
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
				if not profile.thumb_hole[c]:
					l.thickness[c] = m.ply_mm; l.tension[c] = 0.12
	revision += 1

## Randen afwerken: tricot (met polstering) over de harde rand terugslaan.
func fold_edges(hour: float) -> bool:
	var p: LimbProfile = profile; var lo: int = p.nt; var hi: int = -1
	for i: int in p.nt:
		var n: int = 0
		for j: int in p.na:
			n += 1 if rigid_at(i * p.na + j) > 0.0 else 0
		if n > p.na / 2:
			lo = mini(lo, i); hi = maxi(hi, i)
	if hi < 0 or state.layers.is_empty() or state.layers[0].material != &"tricot":
		return false
	var l: CastState.Layer = state.add_layer(&"tricot", hour); var w: int = 6; var o: int = 3
	for i: int in range(maxi(0, lo - o), mini(p.nt, hi + o + 1)):
		if i <= lo + w or i >= hi - w:
			for j: int in p.na:
				var c: int = i * p.na + j
				if not p.thumb_hole[c]:
					var e: float = minf(absf(i - (lo - o)), absf(i - (hi + o)))
					l.thickness[c] = 0.7 + 1.5 * exp(-pow((e - 2.0) / 1.6, 2.0)); l.tension[c] = 0.1
	revision += 1
	return true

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
			if d <= arc_m * 0.5 and not profile.thumb_hole[c]:
				l.thickness[c] = m.ply_mm * clampf((arc_m * 0.5 - d) / 0.004 + 0.35, 0.0, 1.0); l.tension[c] = 0.1; state.cut[c] = 0
	state.cure = 0.0
	revision += 1

## Modelleren. depth_mm per aanroep; vlakke hand = brede druk, vingertoppen = smalle, scherpe deuk.
func mold(t: float, theta: float, depth_mm: float, fingertip: bool) -> bool:
	if state.cure > 0.7 or rigid_mean() <= 0.0:
		return false
	var rad: float = 0.009 if fingertip else 0.026
	var soft: float = 1.0 - state.cure / 0.7
	var i_mid: int = int(roundf(profile.t_row(t)))
	var span: int = int(ceilf(rad * 2.2 / ((profile.t1 - profile.t0) / profile.nt)))
	for i: int in range(maxi(0, i_mid - span), mini(profile.nt, i_mid + span + 1)):
		for j: int in profile.na:
			var c: int = i * profile.na + j
			if rigid_at(c) <= 0.0:
				continue
			var arc: float = angle_difference(TAU * j / profile.na, theta) * maxf(profile.radius[c], 0.012)
			var d2: float = (pow(profile.row_t(i) - t, 2.0) + arc * arc) / (rad * rad)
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
	for i: int in profile.nt:
		var rt: float = profile.row_t(i)
		if (distal and rt > t) or (not distal and rt < t):
			for l: CastState.Layer in state.layers:
				for j: int in profile.na:
					l.thickness[i * profile.na + j] = 0.0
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
