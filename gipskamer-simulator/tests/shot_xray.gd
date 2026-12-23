extends SceneTree
func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args(); root.size = Vector2i(1600, 1000)
	var s: PatientState = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(&"noor_bakker" if a[1].begins_with("kind_") else &"daan_visser" if a[1] in ["middenvoet", "jones"] else &"ria_van_dijk"), 7, a[1]) if InjuryLibrary.by_id(StringName(a[1])).size() > 0 else GameDatabase.patient_case(StringName(a[1])), 7)
	var r: RadiologySystem = RadiologySystem.new(); root.add_child(r)
	var k: int = 0
	for cfg: Array in [["PA", false], ["LAT", false], ["LAT", true]]:
		if cfg[1]:
			s.fracture.reduce(0.9, 2.0); Trajectories.apply_cast(s, "A"); s.fracture.callus = 0.5
		var d: Dictionary = await r.acquire(s, cfg[0]); var t: Texture2D = RadiologySystem.load_texture(d)
		var im: Image = t.get_image(); print("MELD ", cfg, " fractuurpunt ", im.get_pixel(512, 760), " leeg ", im.get_pixel(20, 640))
		var c: ColorRect = ColorRect.new(); c.material = RadiologySystem.film_material(t); c.size = Vector2(530, 662); c.position = Vector2(k * 534, 0); root.add_child(c); k += 1
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0] + "/x_" + a[1] + ".png"); quit()
