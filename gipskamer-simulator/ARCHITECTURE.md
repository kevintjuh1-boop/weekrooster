# Architectuur

Godot 4.7, typed GDScript. De simulatie weet niets van beeld; beeld leest de simulatie.

| Systeem | Bestand (`src/`) | Taak |
|---|---|---|
| PatientState | `core/patient_state.gd` | Volledige verborgen toestand, tijdlijn, opslag |
| AnatomySystem (`LimbProfile`) | `core/limb_profile.gd`, `patient/character.gd` | Armvorm als raster 112 × 72, 20 zones (28 bij een lang gips), botuitsteeksels |
| FractureSystem | `core/fracture_system.gd` | Fragmentstand, stabiliteit, callus, dislocatie |
| PhysiologyEngine | `core/physiology_engine.gd` | Pijn, zwelling, slaap, vertrouwen, gedrag |
| CastLayerSystem | `core/cast_layer_system.gd` | Lagen, dikte, spanning, uitharding, zaagsnede |
| PressureSimulation | `core/pressure_simulation.gd` | Druk per zone uit pasvorm, zwelling en spanning |
| ComplicationEngine | `core/complication_engine.gd` | Klachten uit opgebouwde belasting |
| InjuryLibrary | `core/injury_library.gd` | Loot per seed letsel en verhaal; beoordeelt de behandelkeuze achteraf |
| FoamSlingView, BodyHull | `cast/` | Blauwe draagband die het oppervlak van romp en gips volgt |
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

**Gipsvormen.** Een lang gips gebruikt hetzelfde raster met extra rijen op negatieve t, gebogen om elleboog (90°) of knie (20°). De gegevens komen uit `art/blender/long.py`. `PatientState.set_long` wisselt alleen zolang er niets om zit. De duim is een eigen koker (`CastState.thumb`, `cast/thumb_view.gd`). Zones 20–27 liggen boven het gewricht.

**Gesprek.** `data/dialogue/gesprek.json` bevat vervolgkeuzes, eigen vragen van de patiënt en dingen waarop die later terugkomt. `PatientDialogue.respond` past vertrouwen, angst en begrip aan.

## Verbandweergave, bediening en instellingen

- `art/make_cast_textures.py` maakt de weefsels (kunststof, kalk, softcast, tricot, watten, zwachtel, schuim). RG = normaal, B = hoogte, A = garenmasker.
- `CastState.Layer.lap_t` en `lap_o` bewaren per cel de hartlijn en volgorde van de bovenste slag. `bandage.gdshader` zoekt daarmee per beeldpunt de zichtbare slag, zodat bandranden scherp zijn los van het celraster.
- `LimbProfile.thumb_sd` is de vloeiende afstand tot de duimopening. `fold_edges` bouwt daaruit de kousboord.
- Duimgips: `CastState.Layer.thumb` (0..1) zegt hoe ver een laag over de duim loopt. `SpicaMesh` maakt per laag het duimdeel, dat vlak op de armlaag begint; `CastView` hangt het onder die laag. De huid in de plooi verdwijnt in de huidshader (`spica_*`).
- Richten gebruikt lagen 2 (aanwijsbaar) en 8 (muren, deuren); botsblokken van meubels op laag 1 tellen niet mee.
- `Workbench._guided` (wikkelhulp) draait gelijkmatig en schuift per omwenteling hooguit een halve bandbreedte op. `_free` is volledig handmatig.
- `Sfx.loop` mag ieder frame worden aangeroepen: het geluid fadet en wordt nooit herstart.
- `GameSettings` is de enige plek voor instellingen; `SettingsView` toont ze. `TreatmentPlan` beschrijft de behandelopties en stappen.

## Been

- `LimbProfile` met `leg = true` heeft een gebogen hartlijn: onderbeen recht, enkelbocht als cirkelboog rond een draaipunt voor de wreef, voet recht. `axis_at(t)`, `dorsal_at(t)` en `dir(theta, t)` geven het lokale assenstelsel; bij een arm zijn die constant. `to_limb` is analytisch, `ray_t` zoekt de plaats onder de muis.
- Bij een been betekent `theta = 0` voorkant/wreef en `theta = π/2` de buitenkant. `theta0` is de richting waarin de breuk wegzakt, `tilt_scale` rekent de modelhoek om naar de getoonde hoek.
- `UV2.x` in de gipsmesh is de rek in de lengte: bij de hiel waaieren de slagen uit en blijft het weefsel gelijk van maat.
- `art/blender/anatomy.py` past de botten in; daarna volgt `arm.py` of `leg.py` (+ `leg_setup.py` voor broekspijp, schoen en hartlijn).
- `WalkerView` bouwt de walker op maat uit het profiel. `Crutches` toont de krukken; `PatientActor._gait` bevat het looppatroon. `PatientState.crutch_cm` is de afwijking van polshoogte.
- `Words.fit(tekst, been)` maakt van armteksten beenteksten. Schrijf speltekst dus voor een arm, in gewone taal.

## Gips aanleggen: wat er per beeld gebeurt
`CastView` bouwt lagen op uit een wachtrij, hooguit 3,5 ms per beeld; `rebuild_all()` is alleen voor röntgen en laden. Uitharden verandert alleen een shaderwaarde. Omslaan van de rand, de kwaliteitsmeting en het wegknippen van huid onder verband draaien op een werkthread. Meet na elke wijziging met `tests/perf_gips.gd -- niveau=0 achtergrond`: geen beeld hoort boven 16 ms scriptwerk te komen.
Zolang er verband omzit houdt `PatientActor._bend_k` hand of voet recht; anders wijken huid en gips uiteen bij een scheve breuk.

## Kinderen en wachtkamer
Een kindercasus heeft `fracture.age_group = "kind"`, `parent` en `parent_model`. `InjuryLibrary.TYPES_CHILD` levert de letsels. Het kindermodel heeft twee breukvlakken: `radius_*` en `radius_*_groei` (groeischijf). `Triage` leidt urgentie en zichtbare tekenen af uit `PatientState`; `Session.start_visit` noteert volgorde en wachttijd in de tijdlijn, `Debrief` beoordeelt die.

## Vastlopen voorkomen en herkennen
- `StartGuard` schrijft de huidige stap naar `user://bezig.txt` en naar het logbestand; blijft het bestand staan, dan start het spel de volgende keer in veilige stand en noemt het menu de stap.
- `Game._warm_up()` tekent patiënten, verband en ruimtes achter het laadscherm, zodat de videokaart dat niet midden in het spel hoeft voor te bereiden.
- `AutoQuality` verlaagt het beeld als het langdurig onder 32 beelden per seconde zit.
- Plaatjes van personen moeten VRAM-gecomprimeerd zijn (`compress/mode=2`); `test_bediening` bewaakt dat. Nieuwe modellen: pas de `.import` aan en importeer opnieuw.
- Een object dat een WorkerThreadPool-taak start, wacht daarop in `_exit_tree`.
- `tests/duurtest.gd -- niveau=0 achtergrond zaad=1 duur=40` speelt willekeurig en kapt handelingen midden in het werk af.

## Bewegingen van de patiënt
`Movement` (`src/patient/movement.gd`) hangt aan `PatientActor` en draait vóór (`pre`: romp, planning) en na (`post`: gewrichten) het bepalen van de houding. Uitslag en tempo volgen uit `wrist_mobility`, `finger_mobility`, `joint_mobility` en `thumb_mobility`; de klasse verandert de toestand niet. `PhysiologyEngine.practise` rekent het effect van samen oefenen uit. Test: `tests/test_beweging.gd`.

## Schermen
`UiKit` bevat kleuren, lettertypen, pictogrammen en bouwstenen (kaart, kop, hoofdknop, ring). `Hud.GROUPS` deelt de handelingen in vijf groepen in. Schermbeelden zonder ziekenhuis (30 s): `X2="niveau=0 vlug alleen_ui" tests/shots.sh shot_ui <map> ui1 ui2`.

## Draagdoeken
`sling.gdshader` legt weefsel, zoom, stiksel en kreukels over de doek; UV is in meters, UV2 loopt van rand tot rand. `SlingView._stack` houdt de voorste laag boven de laag op de borst.

## Zware val
Een gewond ledemaat is een gewone `PatientState`. `HeavyFall` kiest uit het startgetal de ledematen en de letsels; `Session.group` koppelt de toestanden van een persoon. `Session.sync` deelt stemming, vertrouwen, gesprekken en hulpmiddel, `_burdens` rekent uit hoeveel last de letsels elkaar geven. De agenda, het wachten en de tijd werken per persoon.
Per ledemaat is er een eigen model (`patient_<naam>_<arm|been>_<L|R>.glb`) met de texturen van het hoofdmodel. `PatientActor.set_mates` toont het verband van de andere ledematen op het actieve model. Zwelling, bloeduitstorting en botten zie je alleen op het actieve ledemaat.

## Gipszaag
`SawView` (model: `art/blender/build_saw.py`) zet het blad in de lengterichting van het gips. Het blad draait niet rond maar trilt; twee doorschijnende kopieen geven de bewegingsonscherpte.

## Toegevoegd in versie 13
- `src/core/rom_brace.gd`: soorten scharnierbrace, grenzen, schema (bedacht) en steun. Stand staat in `CastState.rom`. `src/cast/rom_brace_view.gd` tekent en draait de brace; `PatientActor` buigt het gewricht mee.
- `src/patient/stair_practice.gd`: oefentrap met eigen houding per tree. `PatientState.stairs` onthoudt of er geoefend is.
- `src/radiology/radiology_system.gd`: `aim()` bepaalt per gebied waar de straal vandaan komt; `assets/models/borstkas.glb` (uit `art/blender/build_chest.py`) is de gesloten borstkas voor de schouderfoto.
- `src/audio/voice_bank.gd`: opnames per zin uit `assets/voice`, gemaakt met `tests/make_voice_lines.gd` en `art/make_voices.py`.
