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
@export var age_group: String = "volwassen"   ## volwassen of kind; kinderbot buigt mee, heeft groeischijven en geneest sneller
