class_name AidDefinition
extends Resource
## Hulpmiddel (mitella, sling, ...). Effecten zijn richtingen met fictieve sterkte, geen goed/fout-oordeel.

@export var id: StringName
@export var display_name: String
@export var limb: String = "arm"            ## arm of leg
@export var elevation: float = 0.0          ## draagt bij aan hooghouden bij lopen/staan (0..1)
@export var arm_support: float = 0.0        ## ontlast schouder/pijn bij bewegen (0..1)
@export var neck_load: float = 0.0          ## belasting nek/bandendruk per draaguur
@export var shoulder_restriction: float = 0.0
@export var sleep_discomfort: float = 0.0
@export var adl_penalty: float = 0.0
@export var pros: PackedStringArray
@export var cons: PackedStringArray
