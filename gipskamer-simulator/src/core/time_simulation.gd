class_name TimeSimulation
extends RefCounted
## Laat de patient "leven" buiten het ziekenhuis en bepaalt wanneer die terugkomt.

enum Stop { REACHED, CONTACT }

class Result extends RefCounted:
	var reason: Stop = Stop.REACHED
	var hours: float = 0.0
	var fresh: Array[String] = []

static func advance(s: PatientState, hours: float, stop_on_contact: bool = true) -> Result:
	var r: Result = Result.new()
	var n: int = int(roundf(hours / PhysiologyEngine.DT))
	var hold: float = 0.0
	for i: int in n:
		PhysiologyEngine.step(s)
		r.hours += PhysiologyEngine.DT
		if i % 4 == 3:
			r.fresh.append_array(ComplicationEngine.evaluate(s))
		if stop_on_contact:
			hold = hold + PhysiologyEngine.DT if s.contact_drive > GameDatabase.params().alarm_contact_threshold else 0.0
			var c: float = s.clock()
			# 's nachts belt men pas bij ernstige klachten; anders wordt de ochtend afgewacht
			if hold >= 1.0 and (c >= 7.5 and c < 22.5 or s.contact_drive > 0.85):
				r.reason = Stop.CONTACT
				s.log_event("contact", "De patiënt belt met klachten en komt met spoed terug.")
				return r
	return r
