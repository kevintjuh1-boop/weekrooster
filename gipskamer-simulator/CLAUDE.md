# Werkafspraken

- Godot 4.7.x, typed GDScript, Nederlandstalige speltekst. De map boven dit project bevat een andere app: niet aanraken.
- Na elke wijziging: `tests/run.sh`. Nieuwe `class_name` of asset: eerst `godot --headless --import`.
- Beeld controleren: `tests/shots.sh play <map> <deel>`; delen: wereld, gips, gips2, zagen, mitella, schermen. Kijk echt naar de beelden.
- Simulatie (`src/core`) mag geen nodes, frametijd of globale toevalsgetallen gebruiken; variatie via `SimUtil.noise(seed, …)`.
- Medische regels: altijd in `data/medical_references.json` met status bron, vereenvoudigd of fictief. Verzin geen bronnen, percentages of grenswaarden. Drempels in `sim_parameters.tres` zijn fictief en worden nooit als klinisch feit getoond.
- De drukkaart is alleen zichtbaar in Opleiding/Sandbox en de nabespreking.
- Modellen niet met de hand bewerken: pas `art/blender/*.py` aan en bouw opnieuw. BodyParts3D vereist naamsvermelding (`CREDITS.md`).
- Geen commerciële scans (zoals Renderpeople) in de repository.
- Speltekst in gewone taal, zonder vaktermen; schrijf voor een arm en laat `Words.fit` er een been van maken. Beencontrole: `tests/shots.sh shot_leg <map> bloot gips walker krukken loop foto`.
