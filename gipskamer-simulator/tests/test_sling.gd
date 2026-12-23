extends "res://tests/test_val.gd"
## Beide uiteinden van mitella en draagband met de muis vastmaken, op de stoel en op het bed, links en rechts.
func _run() -> void:
	var g: Game = Game.new(); root.add_child(g); var shot: String = ""; var pick: String = ""; var place: String = ""; var long_: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("uit="): shot = a.substr(4)
		if a.begins_with("waar="): place = a.substr(5)
		if a == "lang": long_ = true
		if a.begins_with("wie="): pick = a.substr(4)
	root.size = Vector2i(1920, 1080)
	while not g.ready_done: await process_frame
	var n: int = 0
	for where: String in ["stoel", "bed"]:
		if place != "" and where != place: continue
		for id: StringName in HeavyFall.PEOPLE:
			if pick != "" and not String(id).begins_with(pick): continue
			for side: String in ["L", "R"]:
				g.new_game(Session.Mode.TRAINING, true); await idle(g); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4)
				var ls: PackedStringArray = PackedStringArray(["arm_" + side] + ([] if where == "stoel" else ["been_L"])); var sd: int = 1
				while HeavyFall.limbs(sd) != ls and sd < 4000: sd += 1
				g.session.add_fall(id, sd, 0.0); g.call_next(true); await idle(g, 200.0); g.seat_now(); await create_timer(0.3).timeout; g.open_bench(); var b: Workbench = g.bench; bench = b
				if not shot.is_empty() and n % 2 == 1: n += 1; g.close_bench(); continue
				if long_: b.set_shape(true)
				Trajectories.apply_cast(b.state, "A"); g.actor.sync_state()
				for aid: StringName in [&"draagband", &"mitella"] as Array[StringName]:
					b.start_aid(aid); await create_timer(3.2).timeout
					var log_: String = ""; if shot != "": await snap("%s/%s_%s_%s_%s_a.png" % [shot, where, id, side, aid])
					for i: int in 2:
						var x: Transform3D = g.actor.skeleton.global_transform; var q: Vector2 = b.cam.unproject_position(x * b.sling.corner[i]); var z: Vector2 = b.cam.unproject_position(x * b.sling.target_point(i)); var vis: Rect2 = Rect2(Vector2(20, 20), b.get_viewport().get_visible_rect().size - Vector2(40, 40)); log_ += " %d van %s naar %s" % [i, Vector2i(q), Vector2i(z)]
						var over: Array = []
						for c: Control in g.find_children("*", "Control", true, false):
							if c.is_visible_in_tree() and c.mouse_filter == Control.MOUSE_FILTER_STOP and (c.get_global_rect().has_point(q) or c.get_global_rect().has_point(z)): over.append(c.get_class())
						if not over.is_empty(): log_ += " ONDER KNOP %s" % [over]
						if not vis.has_point(q) or not vis.has_point(z): log_ += " BUITEN BEELD"
						mouse(q, 0); await process_frame; mouse(q, 1)
						for k: int in 16: mouse(q.lerp(z, k / 15.0), 1, true); await process_frame
						await create_timer(0.4).timeout
						mouse(z, 0); await create_timer(0.8).timeout
						log_ += " vast" if b.sling != null and b.sling.attached[i] else " LOS"
					for k: int in 30: await process_frame
					ok(b.state.aid == aid and not log_.contains("BUITEN") and not log_.contains("ONDER"), "%s %s %s %s:%s" % [where, id, side, aid, log_]); if shot != "": await snap("%s/%s_%s_%s_%s_b.png" % [shot, where, id, side, aid])
				g.close_bench(); n += 1

func snap(f: String) -> void: await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(f)

var bench: Workbench
func mouse(p: Vector2, press: int = -1, _move: bool = false) -> void:
	if press >= 0 and not _move: var b: InputEventMouseButton = InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = press == 1; b.position = p; b.global_position = p; root.push_input(b, true)
	else: var m: InputEventMouseMotion = InputEventMouseMotion.new(); m.position = p; m.global_position = p; m.relative = p - bench._mouse; root.push_input(m, true)
