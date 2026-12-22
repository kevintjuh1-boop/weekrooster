extends "res://tests/play.gd"
## Beenpatiënt op het behandelbed in het echte spel.  -- <map> <leg|rand|bank|val|arm>
func part_leg() -> void: await _look(&"daan_visser")
func part_els() -> void: await _look(&"els_vermeer")
func _look(id: StringName) -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(id, 7, 0.0); g.session.start_visit(g.session.next_appointment()); var s: PatientState = g.state(); g._spawn_patient(); g.seat_now(); await frames(20)
	print("MELD bed=", g._bed, " pijn ", s.pain); g.player.position = Vector3(3.9, 0.05, -3.6); g.player.face(0.75, -0.30); await shot("bed_%s1" % id, 10); g.player.position = Vector3(3.3, 0.05, -6.2); g.player.face(1.9, -0.35); await shot("bed_%s2" % id, 10)
	if id == &"daan_visser":
		g.open_bench(); await frames(20); await shot("bed_bank", 6); g.close_bench(); await frames(3)
		g._from_bed(); await frames(18); g.player.position = Vector3(3.9, 0.05, -3.6); g.player.face(0.75, -0.30); await shot("bed_rand", 0)
	quit()
