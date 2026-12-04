# Rustbloom

*Een kitchen-sink-modpack met questlijn voor Minecraft 1.21.1 (NeoForge), in de stijl van FTB.*

> Lang geleden smolt de natuur samen met de machines van een vergeten beschaving.
> Nu vechten **Roest** en **Bloei** om de wereld. Jij gaat ze verzoenen.

## Het idee

De meeste kitchen-sink-packs laten je vrij rondlopen. Rustbloom heeft **één rode draad**: alles draait om
twee nieuwe grondstoffen, **Roest** (uit een nieuw erts) en **Bloei** (uit bloemen). Elke grote mod
gaat pas open met materiaal uit de vorige tier. Zo speel je alle mods, in een logische volgorde, met een duidelijk einddoel.

| Tier | Hoofdstuk | Mod | Wat je ontgrendelt | Sleutel-item |
|---|---|---|---|---|
| 0 | I. Ontwaken | vanilla | Rustbloom-erts, het Bloei-ritueel | Bloeikatalysator |
| 1 | II. Tandwerk | Create | Groenstof, groenlegering, groenplaat | Groenplaat |
| 2 | III. Wortelmagie | Ars Nouveau | Bloei-essentie, eerste spreukenboek | Bloei-essentie |
| 3 | IV. Fusie | Mekanism + AE2 | Riftscherven, steel casing, ME Controller | Riftkern |
| 4 | V. De Rift | alles | Hart van de Bloei | **Rustbloom-motor** (einde) |

### Wat Rustbloom uniek maakt

- **Nieuw erts in de wereld**: Rustbloom-erts (gewoon en diepsteen) tussen Y -48 en 48, met fortune-ondersteuning.
- **Het Bloei-ritueel**: rechtsklik een ijzerblok met een Bloeikatalysator, dan overwoekert het met deeltjes en geluid.
  Dat overwoekerde ijzer vermaal je in Create tot groenstof.
- **Bloemen plukken loont**: 30% kans op een bloeiblad bij het breken van een bloem.
- **Progressie-gates**: het Ars Nouveau-spreukenboek, de Mekanism steel casing en de AE2 ME Controller hebben nieuwe recepten
  die Rustbloom-materialen vragen.
- **Een echt einde**: wie de Rustbloom-motor plaatst, krijgt een melding voor de hele server.
- **Nederlandstalige questlijn**: 5 hoofdstukken, 27 quests. Items hebben Engelse en Nederlandse namen.

## Wat er in deze map staat

```
rustbloom-modpack/
├── mods.txt                  modlijst (Modrinth + CurseForge)
├── scripts/build-pack.sh     haalt de mods op en maakt een .mrpack
├── tools/
│   ├── gen_textures.py       tekent de pixel-art (16x16)
│   └── gen_quests.py         genereert de FTB Quests-hoofdstukken
└── pack/                     het packwiz-pakket
    ├── pack.toml
    ├── kubejs/
    │   ├── startup_scripts/  eigen items en blocks
    │   ├── server_scripts/   recepten, gates, ritueel, startpakket
    │   ├── client_scripts/   tooltips
    │   ├── assets/rustbloom/ textures en vertalingen (en_us, nl_nl)
    │   └── data/rustbloom/   worldgen (erts) en loot tables
    └── config/ftbquests/     de questlijn
```

### Mods

**Kern:** KubeJS, Rhino, Architectury, FTB Library, FTB Teams, FTB Quests, FTB XMod Compat
**Tech/magie:** Create, Ars Nouveau, Mekanism, Applied Energistics 2
**Wereld:** Terralith, Waystones, FTB Chunks
**Gemak:** JEI, Jade, AppleSkin, Sophisticated Backpacks, Farmer's Delight, FTB Ultimine
**Prestaties:** FerriteCore, ModernFix, Sodium

## Het pack bouwen en spelen

1. Installeer [Go](https://go.dev/dl/) en daarna packwiz:
   ```bash
   go install github.com/packwiz/packwiz@latest
   ```
2. Zet in `pack/pack.toml` de nieuwste NeoForge-versie voor 1.21.1 (zie neoforged.net).
3. Bouw het pack:
   ```bash
   ./scripts/build-pack.sh
   ```
   Dit maakt `Rustbloom-0.1.0.mrpack`.
4. Importeer dat bestand in **Prism Launcher**, **Modrinth App** of **ATLauncher** en start het spel.

Voor een server: gebruik [packwiz-installer](https://packwiz.infra.link/tutorials/installing/packwiz-installer/)
of zet de mods uit de client-instance in de servermap.

## Zelf aanpassen

- **Quests**: pas de lijst `CHAPTERS` aan in `tools/gen_quests.py` en draai `python3 tools/gen_quests.py`.
  Je kunt ze ook in-game bewerken (FTB Quests-editmodus in creative, of `/ftbquests editing_mode`).
- **Textures**: pas de vormen en kleuren aan in `tools/gen_textures.py`, of vervang de PNG's door eigen pixel-art.
- **Recepten**: in `pack/kubejs/server_scripts/rustbloom_recipes.js`. Na een wijziging in-game `/reload`.
- **Nieuwe items**: registreer ze in `startup_scripts/rustbloom_registry.js`, voeg een naam toe aan de lang-bestanden
  en een PNG in `assets/rustbloom/textures/item/` (startup-scripts vragen een herstart van het spel).

## Status

Versie 0.1.0, nog niet in-game getest. Recepten met mod-items gebruiken de item-ID's van de 1.21.1-versies.
Kijk na de eerste start in `logs/kubejs/` of er een recept faalt; dat komt meestal door een gewijzigde
item-ID of een mod die nog geen 1.21.1-build heeft.
