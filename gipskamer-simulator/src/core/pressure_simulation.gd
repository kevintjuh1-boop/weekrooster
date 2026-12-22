class_name PressureSimulation
extends RefCounted
## Vertaalt de feitelijk aangebrachte lagen naar druk, pasvorm en steun. Dimensieloos en FICTIEF geparametriseerd.

## Samenvatting van het gips; wordt alleen opnieuw berekend als het gips verandert.
class Summary extends RefCounted:
	var present: bool = false
	var rigid_present: bool = false
	var circular: bool = false
	var hard: bool = false            ## gips of spalk; een brace kan de patient zelf afdoen
	var split: bool = false
	var base: PackedFloat32Array = PackedFloat32Array()        ## statische druk per zone (gemiddeld)
	var peak: PackedFloat32Array = PackedFloat32Array()        ## statische piekdruk per zone
	var ring: PackedFloat32Array = PackedFloat32Array()        ## ringstijfheid per zone
	var compliance: PackedFloat32Array = PackedFloat32Array()  ## mm speling per zone
	var swell_mm: PackedFloat32Array = PackedFloat32Array()    ## mm uitzetting per zone bij oedeem 1
	var pad_mm: PackedFloat32Array = PackedFloat32Array()
	var rigid_mm: PackedFloat32Array = PackedFloat32Array()
	var coverage: PackedFloat32Array = PackedFloat32Array()
	var tension_mean: float = 0.0
	var pad_mean: float = 0.0
	var pad_min_prominence: float = 0.0
	var rigid_mean: float = 0.0
	var rigid_cv: float = 0.0
	var mold_index: float = 0.0
	var dents: float = 0.0
	var distal_limit: float = 0.0     ## m voorbij (+) of voor (-) de knokkels
	var proximal_limit: float = 0.0   ## m vanaf de elleboogplooi
	var length_score: float = 0.0
	var wrist_support: float = 0.0
	var joint_fixed: bool = false     ## elleboog of knie zit mee vast
	var joint_hold: float = -1.0       ## >= 0: breuk bij elleboog of knie, hoe goed dat gewricht vastzit
	var thumb_factor: float = 1.0
	var need_joint: bool = false      ## breuk in de schacht: zonder dat gewricht erbij houdt een gips hem niet stil

static func summarize(p: LimbProfile, cs: CastLayerSystem) -> Summary:
	var s: Summary = Summary.new()
	var st: CastState = cs.state
	var Z: int = LimbProfile.ZONE_COUNT
	for a: PackedFloat32Array in [s.base, s.peak, s.ring, s.compliance, s.swell_mm, s.pad_mm, s.rigid_mm, s.coverage]:
		a.resize(Z)
	s.base.resize(Z); s.peak.resize(Z); s.ring.resize(Z); s.compliance.resize(Z); s.swell_mm.resize(Z); s.pad_mm.resize(Z); s.rigid_mm.resize(Z); s.coverage.resize(Z)
	if st.is_empty():
		return s
	s.present = true
	var prm: SimParameters = GameDatabase.params()
	s.split = cs.is_split()
	var defs: Array[MaterialDefinition] = []
	for l: CastState.Layer in st.layers:
		defs.append(GameDatabase.material(l.material))
	# Een gesloten ring is zo star als zijn stijfste laag: gips volledig, softcast rekt iets mee, een brace heeft klittenband.
	var hardest: float = 0.0
	for d: MaterialDefinition in defs: hardest = maxf(hardest, d.stiffness)
	var closed: float = lerpf(0.16, 1.0, SimUtil.sat((hardest - 0.3) / 0.4)) if hardest < 0.7 else 1.0
	var ten_sum: float = 0.0; var ten_w: float = 0.0
	var rig_rows: int = 0; var ring_rows: int = 0
	var rig_sum: float = 0.0; var rig_sq: float = 0.0; var rig_n: int = 0
	var first_row: int = -1; var last_row: int = -1
	var pad_sum: float = 0.0; var pad_n: int = 0
	var prom_pad: float = 99.0
	var m_d: float = 0.0; var m_v: float = 0.0; var m_p: float = 0.0
	var wrist_cells: int = 0; var wrist_rig: int = 0
	for i: int in p.nt:
		var t: float = p.row_t(i)
		var row_rig: int = 0; var row_wrap: int = 0; var valid: int = 0
		for j: int in p.na:
			var c: int = i * p.na + j
			if p.thumb_hole[c]:
				continue
			valid += 1
			var z: int = p.zone_of[c]
			var pad: float = 0.0; var rig: float = 0.0; var comp: float = 0.0; var any: float = 0.0
			for k: int in defs.size():
				var th: float = st.layers[k].thickness[c]
				if th <= 0.0:
					continue
				var d: MaterialDefinition = defs[k]
				any += th
				if d.stiffness > 0.0:
					if not st.cut[c]:
						rig += th
				elif d.cushioning > 0.0:
					pad += th * d.cushioning
				if d.kind != MaterialDefinition.Kind.STOCKINETTE:
					var te: float = st.layers[k].tension[c]
					ten_sum += te * th; ten_w += th
					comp = maxf(comp, te * d.elasticity)
			if any > 0.0:
				row_wrap += 1
			var cushion: float = 1.0 - exp(-pad / 2.6)
			var prom: float = p.prominence(c)
			var press: float = 0.0
			if any > 0.0:
				press = comp * 0.62 * (1.0 - 0.5 * cushion)
				if rig > 0.0:
					press += prom * 0.34 * (1.0 - cushion) + maxf(0.0, -st.mold[c]) * 0.055 * (1.0 - 0.55 * cushion) + st.finger_dents[c] * 0.42 * (1.0 - 0.35 * cushion)
			s.base[z] += press; s.peak[z] = maxf(s.peak[z], press)
			s.pad_mm[z] += pad; s.rigid_mm[z] += rig
			s.swell_mm[z] += p.swell[i] * 1000.0
			s.compliance[z] += pad * prm.pad_compliance * (1.0 - comp * 0.75) + 0.25
			if rig > 0.25:
				row_rig += 1; s.coverage[z] += 1.0
				rig_sum += rig; rig_sq += rig * rig; rig_n += 1
				pad_sum += pad; pad_n += 1
				if prom > 0.62:
					prom_pad = minf(prom_pad, pad)
			s.dents = maxf(s.dents, st.finger_dents[c])
			if absf(t - p.t_wrist) < 0.03:
				wrist_cells += 1
				if rig > 0.25:
					wrist_rig += 1
			# driepuntsmodellering: dorsaal over distaal fragment, volair proximaal van de breuk, dorsaal proximaal
			var ang: float = TAU * j / p.na
			var mm: float = maxf(0.0, -st.mold[c])
			if mm > 0.0:
				if absf(t - (p.t_fracture + 0.018)) < 0.022 and absf(angle_difference(ang, p.theta0)) < 0.8:
					m_d = maxf(m_d, mm)
				elif absf(t - (p.t_fracture - 0.028)) < 0.03 and absf(angle_difference(ang, p.theta0 + PI)) < 0.8:
					m_v = maxf(m_v, mm)
				elif t < p.t_fracture - 0.05 and absf(angle_difference(ang, p.theta0)) < 0.9:
					m_p = maxf(m_p, mm)
		var frac: float = float(row_rig) / maxi(1, valid)
		if row_rig > 6:
			rig_rows += 1
			if first_row < 0:
				first_row = i
			last_row = i
			if frac > 0.94:
				ring_rows += 1
		var wrap: float = float(row_wrap) / maxi(1, valid)
		var ring: float = (closed if frac > 0.94 else 0.24 if wrap > 0.94 and row_rig > 6 else 0.16 if wrap > 0.94 else 0.0)
		for q: int in 4:
			s.ring[p.zone_of[i * p.na + q * p.na / 4]] += ring * p.na / 4.0
	for z: int in Z:
		var n: float = maxi(1, p.zone_cells[z])
		for a: PackedFloat32Array in [s.base]:
			pass
		s.base[z] /= n; s.pad_mm[z] /= n; s.rigid_mm[z] /= n; s.swell_mm[z] /= n; s.compliance[z] /= n; s.coverage[z] /= n; s.ring[z] = SimUtil.sat(s.ring[z] / n)
	s.tension_mean = ten_sum / maxf(ten_w, 1e-4)
	s.rigid_present = rig_n > 60; s.hard = s.rigid_present and hardest > 0.4
	s.circular = rig_rows > 0 and float(ring_rows) / rig_rows > 0.6
	s.rigid_mean = rig_sum / maxi(1, rig_n)
	s.rigid_cv = sqrt(maxf(0.0, rig_sq / maxi(1, rig_n) - s.rigid_mean * s.rigid_mean)) / maxf(0.01, s.rigid_mean)
	s.pad_mean = pad_sum / maxi(1, pad_n)
	s.pad_min_prominence = 0.0 if prom_pad > 90.0 else prom_pad
	s.mold_index = 0.4 * SimUtil.sat(m_d / 1.4) + 0.4 * SimUtil.sat(m_v / 1.4) + 0.2 * SimUtil.sat(m_p / 1.2)
	if first_row >= 0:
		s.proximal_limit = p.row_t(first_row); s.distal_limit = p.row_t(last_row) - p.t_mcp
		var forearm: float = SimUtil.sat((p.t_fracture - s.proximal_limit) / (p.t_fracture * 0.72))
		var hand: float = SimUtil.sat((p.row_t(last_row) - p.t_wrist) / ((p.t_mcp - p.t_wrist) * 0.62))
		s.length_score = 0.5 * forearm + 0.5 * hand
	s.joint_fixed = p.long and s.coverage[20] + s.coverage[22] > 0.9 and s.coverage[24] + s.coverage[26] > 0.3
	s.need_joint = p.need_joint; s.thumb_factor = 1.0 if &"duim" not in [p.site, p.extra_site] or st.thumb_fixed() else 0.4
	if InjurySites.near_joint(p.site) and p.site != &"radiuskop":   # hier telt alleen of elleboog of knie stil zit, niet de pols of enkel
		s.joint_hold = SimUtil.sat(((s.coverage[20] + s.coverage[21] + s.coverage[22] + s.coverage[23]) * 0.125 + (s.coverage[24] + s.coverage[25] + s.coverage[26] + s.coverage[27]) * 0.0625 + (s.coverage[0] + s.coverage[1] + s.coverage[2] + s.coverage[3]) * 0.0625) / 0.6) if p.long else 0.0
	s.wrist_support = float(wrist_rig) / maxi(1, wrist_cells)
	return s

static func gap_compliance(s: Summary, gap_mm: float) -> float:
	return (GameDatabase.params().split_compliance if s.split else 0.0) + gap_mm / TAU * 1.6

## Druk in zone z bij een gegeven oedeem. delta = oedeem nu - oedeem bij aanleg.
static func zone_pressure(s: Summary, z: int, edema: float, edema0: float, settle: float, gap_mm: float) -> float:
	if not s.present:
		return 0.0
	var prm: SimParameters = GameDatabase.params()
	var need: float = (edema - edema0) * s.swell_mm[z]
	var room: float = s.compliance[z] * (1.0 + settle * 0.3) + gap_compliance(s, gap_mm)
	var ringp: float = maxf(0.0, need - room) * prm.ring_stiffness * s.ring[z] * (0.45 if s.split else 1.0)
	var relief: float = SimUtil.sat((edema0 - edema) * s.swell_mm[z] / 3.0) * 0.6 + (0.35 if s.split else 0.0) + SimUtil.sat(gap_mm / 10.0) * 0.4
	return s.base[z] * (1.0 - SimUtil.sat(relief) * 0.8) + ringp

## Piekdruk (voor huid): als zone_pressure maar met lokale piek.
static func zone_peak(s: Summary, z: int, mean_p: float) -> float:
	return mean_p + (s.peak[z] - s.base[z]) * 0.6 if s.present else 0.0

static func looseness(s: Summary, edema: float, edema0: float, settle: float, gap_mm: float) -> float:
	if not s.rigid_present:
		return 1.0
	var wr: int = 3 * 4
	var gap: float = maxf(0.0, edema0 - edema) * s.swell_mm[wr] + settle * s.pad_mean * 0.55 + maxf(0.0, s.pad_mean - 3.2) * 0.55 + gap_mm * 0.12 - s.tension_mean * 0.9
	return SimUtil.sat(gap / 5.0)

static func support(s: Summary, loose: float, cure: float, wet: float, callus: float = 0.0) -> float:
	if not s.rigid_present:
		return 0.0
	var strength: float = SimUtil.sat(s.rigid_mean / 2.1) * cure * (1.0 - wet * 0.45)
	if s.joint_hold >= 0.0: return SimUtil.sat(s.joint_hold * strength * (1.0 - 0.75 * loose))
	return SimUtil.sat(s.thumb_factor * (0.42 * s.wrist_support + 0.30 * s.mold_index + 0.28 * s.length_score) * strength * (1.0 - 0.75 * loose) * 1.06 * (1.0 if s.joint_fixed or not s.need_joint else lerpf(0.42, 1.0, SimUtil.sat(callus / 0.5))))

## Celkaart voor de opleidings-heatmap.
static func cell_map(p: LimbProfile, cs: CastLayerSystem, s: Summary, edema: float, settle: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array(); out.resize(p.nt * p.na)
	if not s.present:
		return out
	var zp: PackedFloat32Array = PackedFloat32Array(); zp.resize(LimbProfile.ZONE_COUNT)
	for z: int in LimbProfile.ZONE_COUNT:
		zp[z] = zone_pressure(s, z, edema, cs.state.edema_at_application, settle, cs.state.split_gap_mm) - s.base[z]
	for c: int in out.size():
		var pad: float = 0.0; var rig: float = 0.0; var comp: float = 0.0
		for l: CastState.Layer in cs.state.layers:
			var th: float = l.thickness[c]
			if th <= 0.0:
				continue
			var d: MaterialDefinition = GameDatabase.material(l.material)
			if d.stiffness > 0.0:
				rig += 0.0 if cs.state.cut[c] else th
			elif d.cushioning > 0.0:
				pad += th * d.cushioning
			if d.kind != MaterialDefinition.Kind.STOCKINETTE:
				comp = maxf(comp, l.tension[c] * d.elasticity)
		if rig + pad <= 0.0:
			continue
		var cu: float = 1.0 - exp(-pad / 2.6)
		out[c] = maxf(0.0, comp * 0.62 * (1.0 - 0.5 * cu) + (p.prominence(c) * 0.34 * (1.0 - cu) + maxf(0.0, -cs.state.mold[c]) * 0.055 * (1.0 - 0.55 * cu) + cs.state.finger_dents[c] * 0.42 * (1.0 - 0.35 * cu) if rig > 0.0 else 0.0) + zp[p.zone_of[c]])
	return out
