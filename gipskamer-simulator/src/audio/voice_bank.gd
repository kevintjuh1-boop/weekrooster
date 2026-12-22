class_name VoiceBank
extends Node3D
## Ingesproken stemmen. Iedere zin is vooraf gemaakt (art/make_voices.py) en staat in een bestand per stem; hier worden de zinnen
## achter elkaar afgespeeld bij het hoofd van de patient, met een eigen toonhoogte en mondbeweging per persoon.

const DIR: String = "res://assets/voice/"
const GAP: float = 0.16                ## stilte tussen zinnen (s)
const ENV_RATE: float = 25.0           ## mondstanden per seconde

static var _index: Dictionary = {}     ## stem -> {zin: [plek, lengte, seconden, mondstanden]}
static var missed: Dictionary = {}     ## zinnen zonder opname, voor de tests

var _player: AudioStreamPlayer3D
var _queue: Array[Dictionary] = []
var _who: Character
var _wait: float = 0.0
var _env: String = ""
var _text: String = ""
var _pitch: float = 1.0

func _ready() -> void:
	Sfx.ensure_buses(); _player = AudioStreamPlayer3D.new(); _player.bus = &"Stemmen"; _player.unit_size = 3.0; _player.max_distance = 14.0; _player.attenuation_filter_cutoff_hz = 20500.0; add_child(_player)

static func voice_of(id: StringName) -> String:
	var p: Dictionary = Identity.data()["personen"].get(String(HeavyFall.base_model(id)), {}); return "v" if p.get("sekse", "v") == "v" or p.get("groep", "") == "kind" else "m"

## Kinderen klinken hoger; ieder mens klinkt net iets anders.
static func pitch_of(s: PatientState) -> float:
	var seed_v: int = s.group_seed if s.limb_key != "" else s.seed_value; var r: float = InjuryLibrary.roll(seed_v, "persoon/stem")
	if s.fracture.child(): return lerpf(1.17, 1.24, r)
	return lerpf(0.94, 1.06, r) - (0.03 if s.case_def.age >= 60 else 0.0)

static func split(t: String) -> PackedStringArray:
	var r: PackedStringArray = PackedStringArray(); var cur: String = ""; t = t.replace("“", "").replace("”", "").replace("\u2063", "").strip_edges()
	for i: int in t.length():
		cur += t[i]
		if t[i] in [".", "!", "?"] and (i + 1 >= t.length() or t[i + 1] == " ") and key(cur) != "": r.append(cur.strip_edges()); cur = ""
	if key(cur) != "": r.append(cur.strip_edges())
	return r

static func key(t: String) -> String:
	var r: String = ""
	for c: String in t.to_lower():
		if c == "?" or c == " " or c in "abcdefghijklmnopqrstuvwxyz0123456789" or c.unicode_at(0) > 191 and c.unicode_at(0) < 0x2000: r += c
	return " ".join(r.split(" ", false))

static func index(v: String) -> Dictionary:
	if not _index.has(v):
		var f: String = DIR + v + ".json"; _index[v] = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else {}
	return _index[v]

## Spreekt de tekst uit. Geeft terug hoe lang dat duurt; zinnen zonder opname krijgen alleen mondbeweging.
func speak(text: String, who: Character, s: PatientState) -> float:
	if text == _text and _who == who: return _left()   # zegt dit al
	hush(); _text = text; _who = who; _pitch = pitch_of(s); var v: String = voice_of(s.case_def.id); var ix: Dictionary = index(v); var sum: float = 0.0
	for z: String in split(text):
		var k: String = key(z); var e: Dictionary = {"t": clampf(z.length() * 0.06, 0.6, 7.0)}
		if ix.has(k): var a: Array = ix[k]; e = {"t": float(a[2]) / _pitch, "v": v, "at": int(a[0]), "n": int(a[1]), "env": a[3]}
		else: missed[v + " " + k] = true
		_queue.append(e); sum += float(e["t"]) + GAP
	return sum

func _left() -> float:
	var r: float = maxf(0.0, _wait)
	for e: Dictionary in _queue: r += float(e["t"]) + GAP
	return r

func hush() -> void:
	_queue.clear(); _wait = 0.0; _env = ""
	if _player != null: _player.stop()
	if _who != null and is_instance_valid(_who): _who.mouth = -1.0; _who.say(0.0)
	_who = null; _text = ""

func talking() -> bool: return _who != null

func _process(delta: float) -> void:
	if _who == null: return
	if not is_instance_valid(_who): _who = null; hush(); return
	_player.global_position = _who.head_point(); _wait -= delta
	if _env != "":
		var i: int = int(_player.get_playback_position() * ENV_RATE); _who.mouth = float(_env[mini(i, _env.length() - 1)].hex_to_int()) / 15.0 if _player.playing else 0.0
	if _wait > 0.0: return
	if _queue.is_empty(): hush(); return
	var e: Dictionary = _queue.pop_front(); _wait = float(e["t"]) + GAP; _env = ""; _who.mouth = -1.0
	if not e.has("v"): _who.say(e["t"]); return
	var f: FileAccess = FileAccess.open(DIR + String(e["v"]) + ".bin", FileAccess.READ)
	if f == null: _who.say(e["t"]); return
	f.seek(e["at"]); _player.stream = AudioStreamOggVorbis.load_from_buffer(f.get_buffer(e["n"])); _player.pitch_scale = _pitch; _player.play(); _env = e["env"]; _who.say(e["t"])
