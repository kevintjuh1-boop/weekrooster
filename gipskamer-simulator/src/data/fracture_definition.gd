class_name FractureDefinition
extends Resource
## Data-driven fractuurbeschrijving. Hoeken in graden, afstanden in millimeters.

@export var id: StringName
@export var display_name: String
@export var kind: String = "breuk"            ## breuk, kneuzing of verstuiking
@export var injury: StringName = &"breuk_verplaatst"   ## zie InjuryLibrary
@export var bone: StringName = &"radius"
@export var side: String = "L"
@export var pattern: String = "dwars, metafysair"
@export var ao_class: String = "2R3A"
@export var intra_articular: bool = false
@export var dorsal_angulation: float = 22.0   ## standsafwijking t.o.v. normale stand (+ = dorsaal)
@export var radial_deviation: float = 6.0
@export var dorsal_shift: float = 3.0
@export var shortening: float = 3.0
@export var rotation: float = 2.0
@export_range(0, 1) var instability: float = 0.55
@export_range(0, 1) var soft_tissue: float = 0.35
@export_group("Vorm van de breuk")
@export var site: StringName = &""            ## leeg = bij pols of enkel, "schacht" = midden in onderarm of onderbeen, of een plek uit InjurySites
@export var extra: StringName = &""           ## tweede breuk in hetzelfde ledemaat, op een plek uit InjurySites
@export var shape: String = ""                ## leeg = kant-en-klare breuk uit het model; anders dwars, schuin, spiraal, wig of twijg (zie BoneCutter)
@export var level: float = 0.0                ## pols/enkel: mm hoger (-) of lager (+); schacht: deel van elleboog/knie (0) naar pols/enkel (1)
@export var slope: float = 0.0                ## helling van het breukvlak in graden
@export var slope_dir: float = 0.0            ## draairichting daarvan (rad)
@export var both: bool = false                ## schacht: ook het tweede bot is gebroken
@export var tip: bool = false                 ## puntje van ellepijp of binnenenkel mee afgescheurd
@export var forward: bool = false             ## het uiteinde is naar de handpalm gezakt in plaats van naar de handrug
@export var cut_seed: int = 0
@export var age_group: String = "volwassen"   ## volwassen of kind; kinderbot buigt mee, heeft groeischijven en geneest sneller
