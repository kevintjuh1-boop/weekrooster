class_name CastState
extends RefCounted
## Serialiseerbare toestand van alle aangebrachte lagen op het ledemaat.

class Layer extends RefCounted:
	var material: StringName
	var thickness: PackedFloat32Array      ## mm per cel
	var tension: PackedFloat32Array        ## gewogen gemiddelde wikkelspanning 0..1 per cel
	var applied_hour: float = 0.0
	var lap_t: PackedFloat32Array          ## hartlijn (m langs het ledemaat) van de bovenste slag per cel; <0 = niet gewikkeld
	var lap_o: PackedFloat32Array          ## volgorde van die slag in omwentelingen (loopt door binnen de laag)
	var lap_dir: float = 1.0
	var wrapped: bool = false              ## gewikkeld (met slagen) of als plaat/kous aangebracht
	var lap_w: float = 0.075               ## bandbreedte (m)
	var trim_a: float = -1.0               ## ingekort tot hier (proximaal / distaal), vloeiende snijrand
	var trim_b: float = 9.0
	var fold: bool = false                 ## teruggeslagen kousrand
	var color: int = 0
	var thumb: float = 0.0                 ## 0..1 hoe ver deze laag om de duim zit

	func copy() -> Layer:
		var l: Layer = Layer.new(); l.material = material; l.thickness = thickness.duplicate(); l.tension = tension.duplicate(); l.applied_hour = applied_hour; l.lap_t = lap_t.duplicate(); l.lap_o = lap_o.duplicate(); l.lap_dir = lap_dir; l.wrapped = wrapped; l.lap_w = lap_w; l.trim_a = trim_a; l.trim_b = trim_b; l.fold = fold; l.color = color; l.thumb = thumb; return l

	func to_dict() -> Dictionary:
		return {"m": String(material), "th": SimUtil.pack_f32(thickness), "te": SimUtil.pack_f32(tension), "h": applied_hour, "lt": SimUtil.pack_f32(lap_t), "lo": SimUtil.pack_f32(lap_o), "ld": lap_dir, "wr": wrapped, "lw": lap_w, "f": fold, "c": color, "ta": trim_a, "tb": trim_b, "du": thumb}

	static func from_dict(d: Dictionary) -> Layer:
		var l: Layer = Layer.new()
		l.material = StringName(d["m"]); l.thickness = SimUtil.unpack_f32(d["th"]); l.tension = SimUtil.unpack_f32(d["te"]); l.applied_hour = d["h"]; l.thumb = d.get("du", 0.0)
		if d.has("lt"):
			l.lap_t = SimUtil.unpack_f32(d["lt"]); l.lap_o = SimUtil.unpack_f32(d["lo"]); l.lap_dir = d["ld"]; l.wrapped = d.get("wr", false); l.lap_w = d["lw"]; l.fold = d["f"]; l.color = int(d["c"]); l.trim_a = d.get("ta", -1.0); l.trim_b = d.get("tb", 9.0)
		else:
			l.lap_t.resize(l.thickness.size()); l.lap_t.fill(-1.0); l.lap_o.resize(l.thickness.size())
		return l

var cells: int
var layers: Array[Layer] = []
var mold: PackedFloat32Array           ## mm, negatief = ingedrukt
var finger_dents: PackedFloat32Array   ## 0..1 scherpe vingerafdrukken
var cut: PackedByteArray               ## 1 = harde laag verwijderd/doorgezaagd
var cure: float = 0.0
var split_gap_mm: float = 0.0
var edema_at_application: float = 0.0
var applied_hour: float = -1.0
var waterproof: bool = false           ## waterdichte vulling in plaats van kous en watten: douchen mag
var sole: bool = false                 ## loopzool onder een beengips
var rom: Vector2 = Vector2.ZERO        ## ingestelde grenzen van een scharnierbrace in graden (RomBrace)
var thumb: Dictionary = {}             ## hard materiaal om de duim: {m materiaal, c kleur, k 0..1 hoe ver}; volgt uit de lagen

func _init(n: int = 0) -> void:
	cells = n
	mold.resize(n); finger_dents.resize(n); cut.resize(n)

func add_layer(m: StringName, hour: float) -> Layer:
	var l: Layer = Layer.new()
	l.material = m; l.thickness.resize(cells); l.tension.resize(cells); l.applied_hour = hour; l.lap_t.resize(cells); l.lap_t.fill(-1.0); l.lap_o.resize(cells)
	layers.append(l)
	return l

## Laag i loopt tot k (0..1) door over de duim.
func wrap_thumb(l: Layer, k: float) -> void:
	l.thumb = clampf(k, 0.0, 1.0)
	if GameDatabase.material(l.material).stiffness > 0.0 and l.thumb >= float(thumb.get("k", 0.0)): thumb = {"m": String(l.material), "c": l.color, "k": l.thumb}

## Alle lagen lopen helemaal door over de duim.
func take_thumb() -> void:
	for l: Layer in layers:
		if not l.fold: wrap_thumb(l, 1.0)

## Duim zit (grotendeels) vast in het gips.
func thumb_fixed() -> bool:
	return float(thumb.get("k", 0.0)) > 0.6

func is_empty() -> bool:
	return layers.is_empty()

## Snelle kopie voor ongedaan maken en rekenwerk op een andere kern.
func copy() -> CastState:
	var c: CastState = CastState.new(cells)
	for l: Layer in layers: c.layers.append(l.copy())
	c.mold = mold.duplicate(); c.finger_dents = finger_dents.duplicate(); c.cut = cut.duplicate(); c.waterproof = waterproof; c.sole = sole; c.rom = rom; c.cure = cure; c.split_gap_mm = split_gap_mm; c.edema_at_application = edema_at_application; c.applied_hour = applied_hour; c.thumb = thumb.duplicate(); return c

func to_dict() -> Dictionary:
	var ls: Array = []
	for l: Layer in layers:
		ls.append(l.to_dict())
	return {"cells": cells, "layers": ls, "mold": SimUtil.pack_f32(mold), "dents": SimUtil.pack_f32(finger_dents), "cut": SimUtil.pack_u8(cut),
		"cure": cure, "gap": split_gap_mm, "edema0": edema_at_application, "hour": applied_hour, "thumb": thumb, "water": waterproof, "sole": sole, "rom": [rom.x, rom.y]}

static func from_dict(d: Dictionary) -> CastState:
	var c: CastState = CastState.new(int(d["cells"]))
	for l: Dictionary in (d["layers"] as Array):
		c.layers.append(Layer.from_dict(l))
	c.mold = SimUtil.unpack_f32(d["mold"]); c.finger_dents = SimUtil.unpack_f32(d["dents"]); c.cut = SimUtil.unpack_u8(d["cut"])
	c.cure = d["cure"]; c.split_gap_mm = d["gap"]; c.edema_at_application = d["edema0"]; c.applied_hour = d["hour"]; c.thumb = d.get("thumb", {}); c.waterproof = d.get("water", false); c.sole = d.get("sole", false); c.rom = Vector2(d["rom"][0], d["rom"][1]) if d.has("rom") else Vector2.ZERO
	if c.thumb_fixed() and not c.layers.any(func(l: Layer) -> bool: return l.thumb > 0.0): c.take_thumb()   # spel van voor de doorlopende duim
	return c
