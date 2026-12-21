class_name MaterialDefinition
extends Resource
## Verbandmateriaal. Alle getallen zijn FICTIEVE gameplayparameters (zie MEDICAL_VALIDATION.md).

enum Kind { STOCKINETTE, PADDING, RIGID, SPLINT, ELASTIC, BRACE }

@export var id: StringName
@export var display_name: String
@export var kind: Kind = Kind.PADDING
@export var widths_cm: PackedFloat32Array = PackedFloat32Array([7.5])
@export var ply_mm: float = 0.6            ## dikte per laag
@export var cushioning: float = 0.0        ## 0..1 dempend vermogen per mm (genormaliseerd)
@export var stiffness: float = 0.0         ## 0..1 na volledige uitharding
@export var cure_minutes: float = 0.0      ## 0 = hardt niet uit
@export var elasticity: float = 0.5        ## 0..1; hoog = spanning vertaalt sterker naar druk
@export var moldable: bool = false
@export var color: Color = Color.WHITE
@export var weave_scale: float = 1.0
@export var tool_mesh: StringName
@export var stock_start: int = 20
@export_multiline var info: String
