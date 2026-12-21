class_name SimUtil
extends RefCounted
## Kleine, pure hulpfuncties.

static func sat(x: float) -> float:
	return clampf(x, 0.0, 1.0)

static func over(x: float, tol: float) -> float:
	return maxf(0.0, x - tol)

## Deterministische ruis in [-1,1] op basis van seed en sleutel; onafhankelijk van aanroepvolgorde.
static func noise(seed_value: int, key: String) -> float:
	var h: int = hash("%d|%s" % [seed_value, key])
	return float(h & 0xFFFF) / 32767.5 - 1.0

static func pack_f32(a: PackedFloat32Array) -> String:
	return Marshalls.raw_to_base64(a.to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE)) + ":" + str(a.size())

static func unpack_f32(s: String) -> PackedFloat32Array:
	var p: PackedStringArray = s.split(":")
	return Marshalls.base64_to_raw(p[0]).decompress(int(p[1]) * 4, FileAccess.COMPRESSION_DEFLATE).to_float32_array()

static func pack_u8(a: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(a.compress(FileAccess.COMPRESSION_DEFLATE)) + ":" + str(a.size())

static func unpack_u8(s: String) -> PackedByteArray:
	var p: PackedStringArray = s.split(":")
	return Marshalls.base64_to_raw(p[0]).decompress(int(p[1]), FileAccess.COMPRESSION_DEFLATE)

static func to_f32(v: Variant) -> PackedFloat32Array:
	var r: PackedFloat32Array = PackedFloat32Array()
	for x: Variant in (v as Array):
		r.append(float(x))
	return r
