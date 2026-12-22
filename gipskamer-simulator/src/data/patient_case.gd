class_name PatientCase
extends Resource
## Een casus = persoon + letsel + context. Nieuwe casussen vereisen geen code.

@export var id: StringName
@export var patient_name: String
@export var birth_date: String
@export var age: int
@export var sex: String
@export var parent: String = ""                    ## "Moeder"/"Vader" bij een kind
@export var parent_model: StringName = &""
@export var occupation: String
@export var social: String
@export var handedness: String
@export var lines: Dictionary = {}               ## eigen antwoorden per gespreksonderwerp (Identity)
@export_multiline var mechanism: String
@export_multiline var story: String           ## eigen antwoord op "Wat is er gebeurd?"
@export var history: PackedStringArray
@export var medication: PackedStringArray
@export var allergies: String = "geen bekend"
@export var model: StringName = &"patient_ria"
@export var fracture: FractureDefinition
@export var dialogue_file: String
@export var default_seed: int = 1001
@export var planned_visits_days: PackedInt32Array = PackedInt32Array([7, 14, 35])
@export_group("Kenmerken (0..1, fictief)")
@export var skin_fragility: float = 0.45
@export var bone_quality: float = 0.5
@export var anxiety: float = 0.4
@export var pain_sensitivity: float = 0.5
@export var conscientiousness: float = 0.65
@export var health_literacy: float = 0.6
@export var activity_drive: float = 0.6
@export var reduction_quality: float = 0.88
