extends SceneTree
func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(1600, 1000)
	var s: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(&"noor_bakker" if a[1].begins_with("kind_") else &"daan_visser" if a[1] in ["middenvoet", "jones"] else StringName(a[3]) if a.size() > 3 else &"ria_van_dijk"), 7, a[1]) if InjuryLibrary.by_id(StringName(a[1])).size() > 0 else GameDatabase.patient_case(StringName(a[1])), 7)
	var r: RadiologySystem = RadiologySystem.new(); root.add_child(r)
	var k: int = 0
	for cfg: Array in ([["PA", false], ["LAT", false], ["OBL", false]] if a.has("drie") else [["PA", false], ["LAT", false], ["LAT", true]]):
		if cfg[1]:
			s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A"); s.fracture.callus = 0.5
		var d: Dictionary = await r.acquire(s, cfg[0]); var t: Texture2D = RadiologySystem.load_texture(d)
		var im: Image = t.get_image(); print("MELD ", cfg, " fractuurpunt ", im.get_pixel(512, 760), " leeg ", im.get_pixel(20, 640))
		var c: ColorRect = ColorRect.new(); c.material = RadiologySystem.film_material(t); c.size = Vector2(530, 662); c.position = Vector2(k * 534, 0); root.add_child(c); k += 1
		var u: Vector2 = RadiologySystem.focus_uv(s.profile, "", cfg[0]); var o: ColorRect = ColorRect.new(); o.color = Color(1, 0.7, 0, 0.8); o.size = Vector2(6, 6); o.position = u * c.size - Vector2(3, 3); c.add_child(o)
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0] + "/x_" + a[1] + (a[3] if a.size() > 3 else "") + ".png"); quit()
