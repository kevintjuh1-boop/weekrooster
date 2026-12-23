extends "res://tests/play.gd"
## Draagband en mitella aanleggen op het behandelbed, met de schermknoppen erbij.  -- <map> <kort|lang>
func part_kort() -> void: await _bed(&"daan_visser", false)
func part_lang() -> void: await _bed(&"sanne_de_wit", true)
func _bed(id: StringName, long_: bool) -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_fall(id, 31, 0.0, PackedStringArray(["arm_L", "been_L"])); g.session.start_visit(g.session.next_appointment()); g._spawn_patient(); g.seat_now(); await frames(8)
	g.open_bench(); var b: Workbench = g.bench; if long_: b.set_shape(true)
	Trajectories.apply_cast(b.state, "A"); g.actor.sync_state()
	for aid: StringName in [&"draagband", &"mitella"] as Array[StringName]:
		b.start_aid(aid); await frames(30)
		if aid == &"mitella": await shot("%s_%s_1" % [part_name(long_), aid], 0)
		for i: int in 2:
			var q: Vector2 = b._screen(b.sling.corner[i]); var z: Vector2 = b._screen(b.sling.target_point(i)); mouse(q); mouse(q, 1)
			for k: int in 14: mouse(q.lerp(z, k / 13.0)); step()
			mouse(z, 0); await frames(3)
		for k: int in 90: b.sling._process(1.0 / 60.0)
		print("MELD ", aid, " vast ", b.sling.attached, " aid ", b.state.aid); await shot("%s_%s_2" % [part_name(long_), aid], 0)
	quit()
func part_name(l: bool) -> String: return "lang" if l else "kort"
