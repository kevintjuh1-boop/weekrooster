class_name SimParameters
extends Resource
## ALLE parameters hieronder zijn FICTIEF en configureerbaar; ze zijn niet klinisch gevalideerd.
## Snelheden per uur tenzij anders vermeld. Toestanden zijn genormaliseerd (0..1).

@export_group("Oedeem")
@export var edema_peak_hours: float = 40.0
@export var edema_decay_hours: float = 150.0
@export var elevation_effect: float = 0.38
@export var exercise_effect: float = 0.14
@export_group("Druk")
@export var swell_mm_full: float = 7.0
@export var ring_stiffness: float = 0.19        ## druk per mm te weinig ruimte in gesloten ring
@export var pad_compliance: float = 0.55        ## mm ruimte per mm polstering
@export var split_compliance: float = 0.65
@export var pad_settle_per_day: float = 0.022
@export_group("Weefsel")
@export var skin_tolerance: float = 0.42
@export var skin_dose_rate: float = 0.030
@export var skin_recovery: float = 0.010
@export var nerve_tolerance: float = 0.40
@export var nerve_dose_rate: float = 0.11
@export var nerve_recovery: float = 0.022
@export var perfusion_tolerance: float = 0.50
@export var compartment_tolerance: float = 0.80
@export var compartment_rate: float = 0.085
@export_group("Botgenezing")
@export var callus_midpoint_days: float = 19.0
@export var child_healing: float = 0.62          ## fictief: kinderbot geneest sneller
@export var shaft_healing: float = 1.4          ## onderarmschacht: zoveel keer langzamer dan de pols
@export var shin_healing: float = 1.9           ## scheenbeen
@export var shin_compartment: float = 0.88       ## bij een scheenbeenbreuk loopt de druk in de spieren eerder op
@export var child_remodel_days: float = 240.0    ## fictief: hoe snel een scheef kinderbot rechtgroeit
@export var fracture_kink: float = 0.36          ## fictief: hoeveel een sterk scheef bot de doorbloeding hindert
@export var callus_slope_days: float = 5.0
@export var drift_deg_per_day: float = 3.4
@export var drift_mm_per_day: float = 0.42
@export_group("Functie")
@export var stiffness_per_day: float = 0.016
@export var atrophy_per_day: float = 0.011
@export_group("Gedrag")
@export var alarm_contact_threshold: float = 0.52
