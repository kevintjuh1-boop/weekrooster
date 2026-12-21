# Architectuur

Godot 4.7, typed GDScript. De simulatie weet niets van beeld; beeld leest de simulatie.

| Systeem | Bestand (`src/`) | Taak |
|---|---|---|
| PatientState | `core/patient_state.gd` | Volledige verborgen toestand, tijdlijn, opslag |
| AnatomySystem (`LimbProfile`) | `core/limb_profile.gd`, `patient/character.gd` | Armvorm als raster 112 × 72, 20 zones, botuitsteeksels |
| FractureSystem | `core/fracture_system.gd` | Fragmentstand, stabiliteit, callus, dislocatie |
| PhysiologyEngine | `core/physiology_engine.gd` | Pijn, zwelling, slaap, vertrouwen, gedrag |
| CastLayerSystem | `core/cast_layer_system.gd` | Lagen, dikte, spanning, uitharding, zaagsnede |
| PressureSimulation | `core/pressure_simulation.gd` | Druk per zone uit pasvorm, zwelling en spanning |
| ComplicationEngine | `core/complication_engine.gd` | Klachten uit opgebouwde belasting |
| ImmobilizationSystem | `core/immobilization_system.gd` | Effect van mitella, sling enz. |
| TimeSimulation | `core/time_simulation.gd` | Vaste stap van 0,25 uur, los van de framerate |
| ClinicalAssessment | `core/clinical_assessment.gd` | Wat onderzoek zichtbaar maakt |
| PatientDialogue | `core/patient_dialogue.gd` | Gesprekken, begrip, vergeten |
| CaseGenerator, SaveSystem, MedicalReferenceDatabase (`GameDatabase`) | `core/case_generator.gd`, `save_system.gd`, `database.gd` | Variatie met seed, JSON-opslag, bronnen |
| CastMeshGenerator / CastView / SlingView | `cast/` | Procedurele gips- en doekmeshes |
| RadiologySystem | `radiology/` | Röntgenprojectie uit dezelfde botten |
| Game, Session, Workbench | `game/` | Regie, afspraken, handelingen |

**Gipsengine.** Een muisstraal wordt omgerekend naar armcoördinaten (lengte, hoek). `Stroke` legt materiaal op het raster, met breedte, spanning en overlap. `CastMeshGenerator` maakt per laag een mesh die holtes overspant. Skinning volgt de onderarm.

**Röntgen.** De botten worden gerenderd met een dichtheidsshader die weglengte optelt, daarna Beer-Lambert-achtig naar filmzwarting omgezet. Een verschoven fragment of nat gips is dus vanzelf zichtbaar.

**Raytracing.** `world/raytracing.gd` is een `CompositorEffect` op de raytracing-pijplijn van `RenderingDevice`: 4 stralen per pixel voor omgevingsschaduw met kleurkaatsing, plus reflecties met een schaduwstraal, daarna een ruisfilter. Alleen vaste ziekenhuisgeometrie zit erin; mensen, deuren en gips krijgen gewone schaduwen. `SUPPORTS_RAY_QUERY` is in Godot 4.7.1 altijd onwaar, daarom de pijplijnvariant. Geen DLSS.

**Modellen vervangen.** Alles in `assets/models` komt uit `art/build_all.sh` (Blender, MakeHuman-data, BodyParts3D). Een ander model werkt zolang botnamen, morphs en het bijbehorende JSON-profiel gelijk blijven.

**Texturen.** `MaterialLibrary` zoekt `assets/textures/<set>/{color,normal,roughness,ao}`; ontbreekt een set, dan een effen PBR-materiaal.

**Testen.** `tests/run.sh` (parser + simulatie), `tests/shots.sh play <map> <deel>` (speelt de game met muisinvoer), `tests/shot_rt.gd` (raytracing), `tests/perf.gd` (rekentijd).
