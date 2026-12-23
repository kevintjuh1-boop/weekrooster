extends "res://tests/play.gd"
## Fotoscherm met schouderfoto.   -- <map> pacs
func part_pacs() -> void:
	RenderingServer.render_loop_enabled = false; g.new_game(Session.Mode.TRAINING); await frames(3); g._drop_actor(); g.session = Session.create(Session.Mode.TRAINING, 4); g.session.add_patient(&"ria_van_dijk", 7, 0.0); g.session.patients[0] = PatientState.create(CaseGenerator.generate(GameDatabase.patient_case(&"ria_van_dijk"), 7, "schouder"), 7); g.session.start_visit(g.session.next_appointment()); g._spawn_patient(); g.seat_now(); await frames(4)
	g.open_view("pacs_rontgen"); await frames(3); var v: PacsView = g.view.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is PacsView)[0] if not g.view is PacsView else g.view; var t: Dictionary = {"PA": Button.new()}
	v._pick_area("pols", t); print("LABEL pols ", t["PA"].text); v._pick_area("schouder", t); print("LABEL schouder ", t["PA"].text); t["PA"].free()
	await shot("pacs", 2); quit()
