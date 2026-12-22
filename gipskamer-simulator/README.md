# Gipskamer Simulator 3D

First-person 3D-simulatie van een Nederlandse gipskamer, gemaakt in Godot 4.7 (Windows, Forward+). Educatief; geen hulpmiddel voor echte patiëntenzorg.

**Starten:** open `project.godot` in Godot 4.7 en druk op F5, of gebruik de Windows-build.

| Actie | Toets |
|---|---|
| Lopen / rennen | WASD / Shift |
| Kijken, gebruiken | muis, E |
| Menu, terug | Esc |
| Aan arm of been werken | linkermuisknop (slepen) |
| Rond de arm draaien | rechtermuisknop slepen |
| Zoomen | muiswiel (tijdens wikkelen: Ctrl + wiel) |
| Verbandspanning | muiswiel tijdens wikkelen |
| Wikkelen met hulp | linkerknop vasthouden, muis langs de arm bewegen |
| Laatste handeling ongedaan maken | Ctrl + Z |
| Puntig drukken bij aandrukken | Shift |
| Krukken korter of langer | slepen of muiswiel |

**Eerste patiënt:** kies *Opleiding*. Je weet niet wat er aan de hand is: het kan een breuk zijn, een lichte of forse kneuzing of een verstuiking. Praat, onderzoek arm of been, maak foto's aan de computer en leg je conclusie voor aan dokter Yilmaz. Kies daarna zelf de behandeling, geef instructies en plan een vervolg in het dossier. Zonder vervolgafspraak gaan de weken gewoon door en zie je in de nabespreking wat je keuze heeft gedaan.

**Behandeling kiezen:** aan de arm staat linksboven *Behandeling kiezen*: kunststofgips, kalkgips, softcast, gipsspalk, brace, walker (alleen been), steunverband of geen verband. De stappenbalk onderaan toont de opbouw.

**Vorm kiezen:** in hetzelfde scherm kies je onderarm of bovenarm, met of zonder duim, en bij een been onderbeen of bovenbeen. Dat kan zolang er nog niets om zit.

**Beenpatiënten:** Daan, Els en Amir hebben een enkelletsel. Hun been ligt op een steun. Je wikkelt van de tenen over de hiel naar de knie. Krukken stel je af terwijl de patiënt staat: de greep hoort op polshoogte.

**Gewone taal:** het spel gebruikt geen vaktermen. Bij de röntgenfoto's staat wat je ziet, en *Laat zien waar ik moet kijken* zet een cirkel op de plek waar het om gaat (niet in het examen).

**Instellingen:** via het menu (Esc): beeld, geluid en besturing, waaronder wikkelhulp en wikkeltempo.

**Raytracing:** kies beeldkwaliteit *Ultra*. Dat werkt alleen op een videokaart met Vulkan-raytracing (bijvoorbeeld GeForce RTX); op andere kaarten vallen SDFGI en schermreflecties in. Zie `ARCHITECTURE.md`.

Ontwerp: `GAME_DESIGN.md` · Techniek: `ARCHITECTURE.md` · Medisch: `MEDICAL_VALIDATION.md` · Planning: `ROADMAP.md` · Bronvermelding: `CREDITS.md`
