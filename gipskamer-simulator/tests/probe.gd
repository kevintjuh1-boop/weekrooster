extends SceneTree
## Kalibratiehulp: print het verloop van elk traject.
func _init() -> void:
	var c: PatientCase = GameDatabase.patient_case(&"ria_van_dijk")
	for k: String in ["A", "B", "C", "D"]:
		var t: int = Time.get_ticks_msec()
		var s: PatientState = Trajectories.start(k, c, 1001)
		print("== ", k, " kwaliteit ", s.timeline.back()["data"], " ms ", Time.get_ticks_msec() - t)
		t = Time.get_ticks_msec()
		for h: float in [12.0, 12.0, 24.0, 24.0, 96.0, 168.0, 504.0]:
			var r: TimeSimulation.Result = TimeSimulation.advance(s, h)
			print(" ", "CONTACT " if r.reason == TimeSimulation.Stop.CONTACT else "", Trajectories.report(s))
			if r.reason == TimeSimulation.Stop.CONTACT and k == "B":
				break
		print("  ms ", Time.get_ticks_msec() - t)
	quit()
