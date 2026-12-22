class_name InjurySites
extends RefCounted
## Breukplekken buiten pols, enkel en schacht: welk bot, hoe het gezaagd wordt, wat er vast moet zitten en hoe de plek in gewone taal heet.
## "joint": elleboog of knie moet mee in het gips. "thumb": de duim moet mee.

const ALL: Dictionary = {
	&"scafoid": {"bot": "scaphoid", "joint": false, "thumb": false, "waar": "aan de duimkant van mijn pols", "plek": "het kuiltje bij de duim", "zwel": 0.0022, "zwel_t": 0.022, "foto": 0.17},
	&"duim": {"bot": "metacarpaal1", "joint": false, "thumb": true, "waar": "onder aan mijn duim", "plek": "de onderkant van de duim", "zwel": 0.0030, "zwel_t": 0.022, "foto": 0.17},
	&"olecranon": {"bot": "ulna", "joint": true, "thumb": false, "waar": "op de punt van mijn elleboog", "plek": "de elleboog", "zwel": 0.0055, "zwel_t": 0.045, "foto": 0.20},
	&"radiuskop": {"bot": "radius_gaaf", "joint": false, "thumb": false, "waar": "aan de buitenkant van mijn elleboog", "plek": "de elleboog", "zwel": 0.0035, "zwel_t": 0.040, "foto": 0.20},
	&"bovenarm": {"bot": "humerus", "joint": true, "thumb": false, "waar": "vlak boven mijn elleboog", "plek": "de elleboog", "zwel": 0.0050, "zwel_t": 0.045, "foto": 0.20},
	&"knieschijf": {"bot": "patella", "joint": true, "thumb": false, "waar": "voor op mijn knie", "plek": "de knie", "zwel": 0.0085, "zwel_t": 0.070, "foto": 0.26}}

## Richting en midden van een breukplek in rusthouding.
class Frame extends RefCounted:
	var axes: Dictionary                ## axis wijst naar het losse stuk
	var center: Vector3
	var t: float                        ## plaats en hoek op het ledemaat, voor drukpijn en zwelling
	var theta: float

static func has(site: StringName) -> bool: return ALL.has(site)

static func near_joint(site: StringName) -> bool: return site in [&"olecranon", &"radiuskop", &"bovenarm", &"knieschijf"]

static func frame(p: LimbProfile, site: StringName) -> Frame:
	var f: Frame = Frame.new(); var ax: Vector3 = p.axis; var c: Vector3 = p.fracture_center; var u: Vector3 = p.dorsal
	match site:
		&"scafoid": c = p.points["scaphoid"]; ax = p.points["scaphoid_as"]
		&"duim": ax = p.points["duim_as"]; c = (p.points["duim"] as Vector3) - ax.normalized() * 0.011
		&"olecranon": c = (p.points["olecranon"] as Vector3) + p.axis * 0.013; ax = -p.axis
		&"radiuskop": c = (p.points["radiuskop"] as Vector3) + p.axis * 0.007; ax = -p.axis
		&"bovenarm": ax = p.upper_axis; c = p.joint - ax * 0.022; u = p.dorsal
		&"knieschijf": c = p.points["knieschijf"]; ax = -p.axis; u = p.radial
	ax = ax.normalized(); u = (u - ax * u.dot(ax)).normalized(); f.axes = {"axis": ax, "dorsal": u, "radial": ax.cross(u).normalized()}; f.center = c
	var q: Vector3 = c - p.origin; f.t = q.dot(p.axis); f.theta = atan2(q.dot(p.radial), q.dot(p.dorsal))
	if site == &"olecranon": f.theta = float(p.landmarks["olecranon"]["t_theta"][1])
	return f
