# Gipskamer Simulator 3D

First-person 3D-simulatie van een Nederlandse gipskamer, gemaakt in Godot 4.7 (Windows, Forward+). Educatief; geen hulpmiddel voor echte patiëntenzorg.

**Starten:** open `project.godot` in Godot 4.7 en druk op F5, of gebruik de Windows-build.

| Actie | Toets |
|---|---|
| Lopen / rennen | WASD / Shift |
| Kijken, gebruiken | muis, E |
| Menu, terug | Esc |
| Aan de arm werken | linkermuisknop (slepen) |
| Rond de arm draaien | rechtermuisknop slepen |
| Zoomen | muiswiel (tijdens wikkelen: Ctrl + wiel) |
| Verbandspanning | muiswiel tijdens wikkelen |
| Wikkelen met hulp | linkerknop vasthouden, muis langs de arm bewegen |
| Laatste handeling ongedaan maken | Ctrl + Z |
| Vingertopdruk bij modelleren | Shift |

**Eerste patiënt:** kies *Opleiding*. Praat met Ria, onderzoek de arm, maak foto's aan het PACS-werkstation, overleg met dokter Yilmaz, leg tricot, watten en gips aan, modelleer, doe eventueel een mitella om, geef instructies en plan een controle of gipswissel in het dossier.

**Behandeling kiezen:** aan de arm staat linksboven *Behandeling kiezen*: kunststofgips, kalkgips, softcast, gipsspalk, polsbrace, steunverband of geen verband. De stappenbalk onderaan toont de opbouw.

**Instellingen:** via het menu (Esc): beeld, geluid en besturing, waaronder wikkelhulp en wikkeltempo.

**Raytracing:** kies beeldkwaliteit *Ultra*. Dat werkt alleen op een videokaart met Vulkan-raytracing (bijvoorbeeld GeForce RTX); op andere kaarten vallen SDFGI en schermreflecties in. Zie `ARCHITECTURE.md`.

Ontwerp: `GAME_DESIGN.md` · Techniek: `ARCHITECTURE.md` · Medisch: `MEDICAL_VALIDATION.md` · Planning: `ROADMAP.md` · Bronvermelding: `CREDITS.md`
