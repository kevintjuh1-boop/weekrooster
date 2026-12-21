class_name CastState
extends RefCounted
## Serialiseerbare toestand van alle aangebrachte lagen op het ledemaat.

class Layer extends RefCounted:
	var material: StringName
	var thickness: PackedFloat32Array      ## mm per cel
	var tension: PackedFloat32Array        ## gewogen gemiddelde wikkelspanning 0..1 per cel
	var applied_hour: float = 0.0

	func to_dict() -> Dictionary:
		return {"m": String(material), "th": SimUtil.pack_f32(thickness), "te": SimUtil.pack_f32(tension), "h": applied_hour}

	static func from_dict(d: Dictionary) -> Layer:
		var l: Layer = Layer.new()
		l.material = StringName(d["m"]); l.thickness = SimUtil.unpack_f32(d["th"]); l.tension = SimUtil.unpack_f32(d["te"]); l.applied_hour = d["h"]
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

func _init(n: int = 0) -> void:
	cells = n
	mold.resize(n); finger_dents.resize(n); cut.resize(n)

func add_layer(m: StringName, hour: float) -> Layer:
	var l: Layer = Layer.new()
	l.material = m; l.thickness.resize(cells); l.tension.resize(cells); l.applied_hour = hour
	layers.append(l)
	return l

func is_empty() -> bool:
	return layers.is_empty()

func to_dict() -> Dictionary:
	var ls: Array = []
	for l: Layer in layers:
		ls.append(l.to_dict())
	return {"cells": cells, "layers": ls, "mold": SimUtil.pack_f32(mold), "dents": SimUtil.pack_f32(finger_dents), "cut": SimUtil.pack_u8(cut),
		"cure": cure, "gap": split_gap_mm, "edema0": edema_at_application, "hour": applied_hour}

static func from_dict(d: Dictionary) -> CastState:
	var c: CastState = CastState.new(int(d["cells"]))
	for l: Dictionary in (d["layers"] as Array):
		c.layers.append(Layer.from_dict(l))
	c.mold = SimUtil.unpack_f32(d["mold"]); c.finger_dents = SimUtil.unpack_f32(d["dents"]); c.cut = SimUtil.unpack_u8(d["cut"])
	c.cure = d["cure"]; c.split_gap_mm = d["gap"]; c.edema_at_application = d["edema0"]; c.applied_hour = d["hour"]
	return c
