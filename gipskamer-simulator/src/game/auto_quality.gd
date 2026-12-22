class_name AutoQuality
extends RefCounted
## Zet het beeld een stap lichter als het spel een tijd te traag loopt. Nooit vanzelf zwaarder: dan gaat het heen en weer.

const LOW_FPS: float = 32.0
const WINDOW: float = 4.0          ## s te traag voordat er iets verandert
const REST: float = 3.0            ## s wachten na een wijziging of een zwaar moment
var slow: float = 0.0
var rest: float = REST

## Geeft de instelling die lager moet, of "" als het goed gaat. Losse schokken tellen niet mee.
func tick(delta: float, tier: int, scale: float) -> String:
	if delta > 0.5: rest = maxf(rest, 1.0); return ""
	if rest > 0.0: rest -= delta; return ""
	slow = slow + delta if delta > 1.0 / LOW_FPS else maxf(0.0, slow - delta * 2.0)
	if slow < WINDOW: return ""
	slow = 0.0; rest = REST
	return "niveau" if tier > 1 else "schaal" if scale > 0.7 else "niveau" if tier > 0 else ""
