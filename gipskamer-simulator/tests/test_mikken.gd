extends "res://tests/test_val.gd"
## Kun je de patiënt op bed en stoel aanwijzen, ook na een foto, gesprek met de arts of ingreep?  X2="foto" maakt echt een foto (niet headless).
const STANDS: Array[Vector3] = [Vector3(1.15, 0, 0.0), Vector3(1.25, 0, 0.55), Vector3(1.0, 0, 0.9), Vector3(1.3, 0, -0.4)]
func _run() -> void:
	var g: Game = Game.new(); root.add_child(g); var real: bool = OS.get_cmdline_user_args().has("foto")
	while not g.ready_done: await process_frame
	for id: StringName in [&"daan_visser", &"els_vermeer", &"ria_van_dijk"] as Array[StringName]:
		g.new_game(Session.Mode.TRAINING, true); await idle(g); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(id, 7, 0.0); g.call_next(true); await idle(g); g.seat_now(); await create_timer(0.3).timeout
		_aim(g, id, "voor de foto")
		g.open_view("pacs"); 
		if real: g.take_image("PA"); await create_timer(1.0).timeout; g.take_image("LAT"); await create_timer(1.0).timeout; ok(not g.busy, "niet meer bezig na de foto")
		g.close_view(); await create_timer(0.3).timeout; _aim(g, id, "na de foto")
		await g.reduce_fracture(); await create_timer(0.3).timeout; _aim(g, id, "na het zetten")
		await g.operate_fracture(); await create_timer(0.3).timeout; _aim(g, id, "na de operatie")

func _aim(g: Game, id: StringName, when: String) -> void:
	for w: Array in [["arm", g._arm.global_position], ["praten", g.actor.head_point()]]:
		var seen: int = 0; var n: int = 0; var what: Array = []
		for o: Vector3 in STANDS:
			for sx: float in [1.0, -1.0]:
				g.player.position = g._spot() + Vector3(o.x * sx, 0, o.z); g.player.velocity = Vector3.ZERO; var eye: Vector3 = g.player.global_position + g.player.cam.position; var d: Vector3 = (w[1] as Vector3) - eye
				g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length())); g.player.cam.force_update_transform(); g.player.force_update_transform(); n += 1
				var c: Node = g.player._aim(Vector2.ZERO, 2.4); var hit: String = String(c.get_meta("interact")) if c != null else "-"; what.append(hit); seen += 1 if hit == w[0] else 0
		ok(seen >= n - 2 and g.player.active and not g.busy, "%s %s %s: %d/%d %s" % [id, when, w[0], seen, n, what])
