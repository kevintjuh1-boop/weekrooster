extends "res://tests/play.gd"
## Alle schermen op ware grootte.  -- <uitvoermap> ui1|ui2 niveau=0 vlug
func part_ui1() -> void:
	await shot("menu", 3); await begin(); await shot("rondlopen", 3); var s: PatientState = g.state(); g.open_view("praten"); await shot("praten", 4); g.close_view(); await g.take_image("PA"); await g.take_image("LAT"); g.open_view("pacs"); await shot("pacs", 4); g.open_view("arts"); await shot("arts", 2); g.open_view("epd"); await shot("dossier", 2); g.open_view("balie"); await shot("planning", 2); g.open_view("voorraad"); await shot("voorraad", 2)
	Trajectories.apply_cast(s, "B"); TimeSimulation.advance(s, 48.0, false); g.open_view("debrief", g.session.close_patient(0)); await shot("nabespreking", 2); quit()
func part_ui2() -> void:
	g.open_view("instellingen"); await shot("instellingen", 2); await begin(); g.open_bench(); await frames(10); g.bench.exam = "Palpatie"; g.bench.set_tool(Workbench.Tool.EXAM); var s: PatientState = g.state()
	mouse(at(s.profile.t_fracture)); await frames(2); mouse(at(s.profile.t_fracture), 1); await frames(3); mouse(at(s.profile.t_fracture), 0); await shot("onderzoek", 2)
	g.open_view("behandeling"); await shot("behandeling", 2); g.close_view(); g.bench.choose_plan(&"kunststof"); await frames(4); g.bench.go_step("kous"); await shot("kous", 2); g.bench.material = &"kunststof"; g.bench.set_tool(Workbench.Tool.WRAP); g.hud.notify_text("Eerst de watten, dan pas het gips."); await shot("wikkelen", 2)
	g.bench.set_tool(Workbench.Tool.AID); await shot("hulp", 2); quit()
