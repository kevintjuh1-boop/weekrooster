# Medische validatie

Educatieve simulator, geen hulpmiddel voor echte patiëntenzorg. **Nog geen enkele regel is door een medisch expert gevalideerd.** status: 'bron' = de regel volgt een genoemde bron; 'vereenvoudigd' = kwalitatief bekend principe, sterk versimpeld gemodelleerd; 'fictief' = gameplayparameter zonder klinische waarde. Bronnen zijn geraadpleegd via samenvattingen (dec 2026) en moeten door een medisch expert worden geverifieerd.

| Status | Regel | Basis |
|---|---|---|
| bron | Eerste poliklinische controle ongeveer 7 tot 10 dagen na start van de behandeling; na repositie met röntgenfoto. | [FMS-richtlijn Distale radiusfracturen, module Nabehandeling en poliklinische follow-up](https://richtlijnendatabase.nl/richtlijn/distale_radiusfracturen/organisatie_van_zorg_bij_distale_radiusfracturen/nabehandeling_en_poliklinische_follow-up_bij_distale_radiusfracturen.html) |
| bron | Overweeg een tweede controle twee tot drie weken na trauma bij twijfel over behoud van de stand. | [FMS-richtlijn Distale radiusfracturen, module Nabehandeling](https://richtlijnendatabase.nl/richtlijn/distale_radiusfracturen/organisatie_van_zorg_bij_distale_radiusfracturen/nabehandeling_en_poliklinische_follow-up_bij_distale_radiusfracturen.html) |
| bron | Overweeg 4 tot 5 weken immobilisatie na repositie zonder operatie (3 weken indien niet verplaatst). De bewijskracht is laag. | [FMS-richtlijn Distale radiusfracturen, module Duur immobilisatie](https://richtlijnendatabase.nl/richtlijn/distale_radiusfracturen/duur_immobilisatie_bij_distale_radiusfracturen.html) |
| bron | Onderarmgips; geen duidelijke voorkeur tussen circulair en niet-circulair. | [FMS-richtlijn Distale radiusfracturen, module Vorm van immobilisatie](https://richtlijnendatabase.nl/richtlijn/distale_radiusfracturen/vorm_van_immobilisatie_bij_distale_radiusfracturen.html) |
| bron | Na repositie: radiale verkorting > 3 mm, dorsale kanteling > 10° of intra-articulaire verplaatsing > 2 mm zijn in deze (Amerikaanse) richtlijn redenen om operatie te overwegen bij niet-geriatrische patiënten. | [AAOS Clinical Practice Guideline: Management of Distal Radius Fractures (2020)](https://www.aaos.org/globalassets/quality-and-practice-resources/distal-radius/distal-radius-fractures-clinical-practice-guideline.pdf) |
| bron | Stijfheid, drukplekken en compartimentsyndroom zijn bekende complicaties van gipsimmobilisatie. | [Halanski M, Noonan KJ. Cast and splint immobilization: complications. J Am Acad Orthop Surg 2008](https://pubmed.ncbi.nlm.nih.gov/18180390/) |
| bron | Splijten en spreiden van een circulair gips verlaagt de druk onder het gips. | [Halanski/Noonan 2008; OTA 2015 paper 24 (laboratoriummodel)](https://ota.org/sites/files/legacy_abstracts/ota15/OTA%20AM15%20Paper%20024.pdf) |
| bron | Neem contact op bij aanhoudend knellen of pijn, niet kunnen bewegen of verkleuren van vingers, of nat/kapot gips. | [Patiëntinformatie gipsverband, o.a. St. Antonius Ziekenhuis en Jeroen Bosch Ziekenhuis](https://www.antoniusziekenhuis.nl/gipsverband/pdf_download) |
| bron | Bij verdenking: knellend verband direct openen/verwijderen en met spoed de arts inschakelen; niet wachten op late tekenen. | [Queen's University, Cast application: complications](https://elentra.healthsci.queensu.ca/assets/modules/cast-application/complications.html) |
| vereenvoudigd | Modelleren met steunpunten rond de breuk verbetert behoud van de stand. | Algemeen gipstechnisch principe; nog te onderbouwen door expert |
| vereenvoudigd | Zwelling neemt de eerste dagen toe en daarna af; hooghouden remt. | Kwalitatief principe; curve is fictief |
| fictief | Alle druk-, dosis- en tolerantiewaarden. | SimParameters |
| fictief | Genezingssnelheid en het effect van botkwaliteit. | SimParameters |
| fictief | Therapietrouw, vertrouwen, begrip en contactdrempel. | SimParameters |
| vereenvoudigd | Diagnose, behandelkeuze en repositie liggen in het spel bij de arts; de gipsverbandmeester onderzoekt, voert uit, signaleert en overlegt. Lokale protocollen bepalen de werkelijke verdeling. | Nog te toetsen aan beroepsprofiel en Wet BIG |

| vereenvoudigd | Bij een kneuzing of verstuiking is vroeg bewegen met steun het uitgangspunt; kort hard verband kan bij fors letsel pijn verlichten, lang maakt stijf. | Afgeleid van enkelonderzoek (CAST-trial, Lancet 2009, via samenvatting); voor de pols geen directe richtlijn gevonden |
| fictief | Kans op breuk, kneuzing of verstuiking, herstelsnelheid van weke delen en de scores voor de behandelkeuze. | InjuryLibrary |

## Fictieve parameters
Alle waarden in `data/sim_parameters.tres` (druk, dosis, tolerantie, genezingssnelheid, gedrag) zijn verzonnen om het spel te laten werken. De drukkaart gebruikt een schaal zonder eenheid.

## Te toetsen door een expert
- Welke behandeling past bij een lichte of forse polskneuzing en bij een verstuiking, en hoe lang.
- Volgorde en laagdikte bij aanleggen, lengte van het onderarmgips en knokkelgrens.
- Ernst en snelheid van klachten bij een knellend gips.
- Moment van controle en gipswissel per type breuk.
- Taakverdeling tussen gipsverbandmeester en arts volgens lokaal protocol.
- Röntgenbeelden: projectie, zichtbaarheid van de breuklijn en gips.

## Kinderen en volgorde (te valideren)
- Deukbreuk: zwachtel gelijkwaardig aan hard verband voor pijn op dag 3 (FORCE, Lancet 2022). Bron.
- Sterk geknikte of verplaatste polsbreuk: zetten en vier weken onderarmgips (FMS-richtlijn 2019; actualiteit nagaan). Bron.
- Snelheid van genezing en rechtgroeien, verminderde doorbloeding bij een sterk scheve breuk en de volgorde in de wachtkamer: vereenvoudigd of fictief, zonder klinische waarde.

## Gipsvormen en gesprek (te valideren)
- Kind met een breuk bij de pols: onderarmgips niet slechter dan bovenarmgips (meta-analyse 2023, PMC10242373; via samenvatting gelezen). Bron.
- Breuk midden in de onderarm bij een kind: eerst bovenarmgips, daarna onderarmgips (FMS-richtlijn 2019). Bron; deze breuk zit nog niet in het spel.
- Gips met of zonder duim bij een scheepvormig botje: duim meestal niet nodig (Buijze 2014). Bron.
- Bovenbeengips bij enkelletsel: geen vergelijkend onderzoek gevonden. Vereenvoudigd.
- Snelheid van stijf worden van elleboog, knie en duim, en het effect van woorden op vertrouwen en angst: fictief.

## Zware val (te valideren)
- Welke ledematen samen gewond raken en hoe vaak: bedacht (`HeavyFall.COUNT`).
- Extra last door een tweede letsel en de rolstoelregel bij twee gewonde benen: bedacht (`Session._burdens`).
- Het spel slaat de opvang van een ernstig gewonde patient over. Dat staat ook in de toelichting in het spel.
