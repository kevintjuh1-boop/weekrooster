class_name Sfx
extends Node3D
## Geluid. Opnames en eigen synthese, gemaakt met art/make_audio.py; herkomst in CREDITS.md.
## Doorlopende geluiden houden een vaste speler en faden in en uit; losse geluiden komen uit een kleine, begrensde pool.

const BUSES: PackedStringArray = ["Effecten", "Stemmen", "Omgeving"]
const POOL: int = 10
const MIN_GAP_MS: int = 70          ## hetzelfde geluid nooit dichter op elkaar
const FADE: float = 14.0            ## snelheid van in- en uitfaden (1/s)

class Loop extends RefCounted:
	var player: AudioStreamPlayer
	var goal: float = 0.0           ## lineair volume 0..1
	var level: float = 0.0
	var db: float = 0.0
	var pitch: float = 1.0
	var hold: float = 0.0           ## s blijven klinken na het laatste 'aan'

var _streams: Dictionary = {}
var _loops: Dictionary = {}
var _flat: Array[AudioStreamPlayer] = []
var _space: Array[AudioStreamPlayer3D] = []
var _last: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

static func ensure_buses() -> void:
	for b: String in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); var i: int = AudioServer.bus_count - 1; AudioServer.set_bus_name(i, b); AudioServer.set_bus_send(i, "Master")

static func bus_of(n: String) -> StringName:
	return &"Stemmen" if n.begins_with("pijn") else &"Omgeving" if n == "ruimte" else &"Effecten"

func _init() -> void:
	ensure_buses()

func _ready() -> void:
	for i: int in POOL:
		var a: AudioStreamPlayer = AudioStreamPlayer.new(); add_child(a); _flat.append(a)
		var b: AudioStreamPlayer3D = AudioStreamPlayer3D.new(); b.max_distance = 16.0; b.unit_size = 4.0; add_child(b); _space.append(b)

func _stream(n: String) -> AudioStream:
	if not _streams.has(n):
		var f: String = "res://assets/audio/%s.wav" % n
		_streams[n] = load(f) if ResourceLoader.exists(f) else null
	return _streams[n]

func play(n: String, at: Vector3 = Vector3.INF, db: float = 0.0, pitch_var: float = 0.05) -> void:
	var s: AudioStream = _stream(n); var now: int = Time.get_ticks_msec()
	if s == null or now - int(_last.get(n, -1000)) < MIN_GAP_MS:
		return
	_last[n] = now; var pitch: float = 1.0 + _rng.randf_range(-pitch_var, pitch_var)
	if at == Vector3.INF:
		for a: AudioStreamPlayer in _flat:
			if not a.playing:
				a.stream = s; a.volume_db = db; a.pitch_scale = pitch; a.bus = bus_of(n); a.play(); return
	else:
		for b: AudioStreamPlayer3D in _space:
			if not b.playing:
				b.stream = s; b.volume_db = db; b.pitch_scale = pitch; b.bus = bus_of(n); b.global_position = at; b.play(); return

## Zachte veeg van verband of kous. Nooit twee keer achter elkaar dezelfde opname.
const SWISHES: int = 5
var _swish_last: int = -1

func swish(kind: String, db: float = 0.0) -> void:
	if Time.get_ticks_msec() - int(_last.get("veeg", -1000)) < 170: return
	_last["veeg"] = Time.get_ticks_msec(); _swish_last = (_swish_last + 1 + _rng.randi() % (SWISHES - 1)) % SWISHES if _swish_last >= 0 else 0
	play("veeg_%s%d" % [kind, _swish_last], Vector3.INF, db, 0.06)

static func swish_kind(material: StringName) -> String:
	return "nat" if material == &"kalkgips" else "zacht" if material in [&"watten", &"zwachtel", &"tricot"] else "stroef"

## Zet een doorlopend geluid aan of uit. Mag ieder frame worden aangeroepen; het geluid wordt nooit herstart.
func loop(n: String, on: bool, db: float = 0.0, pitch: float = 1.0) -> void:
	var l: Loop = _loops.get(n)
	if l == null:
		if not on or _stream(n) == null: return
		l = Loop.new(); l.player = AudioStreamPlayer.new(); var w: AudioStreamWAV = (_stream(n) as AudioStreamWAV).duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = int(round(w.get_length() * w.mix_rate))
		l.player.stream = w; l.player.volume_db = -80.0; l.player.bus = bus_of(n); add_child(l.player); l.player.play(); l.pitch = pitch; _loops[n] = l
	if on: l.goal = 1.0; l.db = db; l.pitch = pitch; l.hold = 0.12
	elif l.hold <= 0.0: l.goal = 0.0

func stop_loops() -> void:
	for n: String in ["zaag", "zaag_gips"]: loop(n, false)

func loop_level(n: String) -> float:
	return (_loops[n] as Loop).level if _loops.has(n) else 0.0

func _process(delta: float) -> void:
	var k: float = 1.0 - exp(-delta * FADE)
	for n: String in _loops:
		var l: Loop = _loops[n]; l.hold -= delta; l.level = lerpf(l.level, l.goal, k); l.player.stream_paused = l.level < 0.002 and l.goal == 0.0
		l.player.volume_db = l.db + linear_to_db(maxf(l.level, 0.0001)); l.player.pitch_scale = lerpf(l.player.pitch_scale, l.pitch, k)
