extends "res://tests/play.gd"
## De walker en brace zoals de speler ze omdoet: via het echte spel, op het bed.  -- <map> <walker|brace>
func part_walker() -> void: await _do(&"walker")
func part_brace() -> void: await _do(&"brace")
func _do(id: StringName) -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(&"daan_visser", 7, 0.0); g.session.start_visit(g.session.next_appointment()); g._spawn_patient(); g.seat_now(); await frames(8)
	g.open_bench(); var b: Workbench = g.bench; await frames(10); b.choose_plan(id); await frames(4)
	b.brace_id = id; b.set_tool(Workbench.Tool.BRACE); await frames(3); var q: Vector2 = at(g.state().profile.t_wrist); mouse(q); mouse(q, 1); mouse(q, 0); await frames(12)
	print("MELD lagen ", b.state.cast.state.layers.size(), " walker ", g.actor._walker); await shot("%s_bank" % id, 4)
	g.close_bench(); await frames(4); g.player.position = Vector3(3.9, 0.05, -3.6); g.player.face(0.75, -0.30); await shot("%s_kamer" % id, 6); quit()
