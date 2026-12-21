class_name Sfx
extends Node3D
## Geluid. Alle bestanden zijn zelf gegenereerd (art/make_audio.py).

var _streams: Dictionary = {}
var _loops: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _stream(n: String) -> AudioStream:
	if not _streams.has(n):
		var f: String = "res://assets/audio/%s.wav" % n
		_streams[n] = load(f) if ResourceLoader.exists(f) else null
	return _streams[n]

func play(n: String, at: Vector3 = Vector3.INF, db: float = 0.0, pitch_var: float = 0.05) -> void:
	var s: AudioStream = _stream(n)
	if s == null:
		return
	var p: Node
	if at == Vector3.INF:
		var a: AudioStreamPlayer = AudioStreamPlayer.new(); a.stream = s; a.volume_db = db; a.pitch_scale = 1.0 + _rng.randf_range(-pitch_var, pitch_var); add_child(a); a.finished.connect(a.queue_free); a.play(); p = a
	else:
		var b: AudioStreamPlayer3D = AudioStreamPlayer3D.new(); b.stream = s; b.volume_db = db; b.pitch_scale = 1.0 + _rng.randf_range(-pitch_var, pitch_var); add_child(b); b.global_position = at; b.finished.connect(b.queue_free); b.play(); p = b

func loop(n: String, on: bool, db: float = 0.0, pitch: float = 1.0) -> void:
	if on and not _loops.has(n) and _stream(n) != null:
		var a: AudioStreamPlayer = AudioStreamPlayer.new(); var s: AudioStream = _stream(n)
		if s is AudioStreamWAV:
			var w: AudioStreamWAV = s; w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = int(w.get_length() * w.mix_rate)
		a.stream = s; a.volume_db = db; add_child(a); a.play(); _loops[n] = a
	elif not on and _loops.has(n):
		(_loops[n] as Node).queue_free(); _loops.erase(n)
	if on and _loops.has(n):
		(_loops[n] as AudioStreamPlayer).pitch_scale = pitch; (_loops[n] as AudioStreamPlayer).volume_db = db
