"""Genereert de FTB Quests-hoofdstukken van Rustbloom (SNBT-formaat, FTB Quests 2101 / MC 1.21.1).

Gebruik: python3 tools/gen_quests.py   (vanuit de map rustbloom-modpack)
Pas de questlijst hieronder aan en draai het script opnieuw.
"""
import hashlib
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "pack/config/ftbquests/quests"


def qid(*parts):
    return hashlib.sha1("/".join(parts).encode()).hexdigest()[:16].upper()


def s(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def stack(item_id, count=1):
    return f"{{ count: {count}, id: {s(item_id)} }}"


# Elke quest: (sleutel, titel, beschrijving, taak, beloning, afhankelijk-van, x, y, vorm)
# taak: ("item", id, aantal) | ("check",) | ("dim", dimensie)
# beloning: ("xp", n) | ("item", id, aantal)
CHAPTERS = [
    {
        "key": "awakening",
        "title": "I. Ontwaken",
        "subtitle": "De wereld roest. De wereld bloeit.",
        "icon": "rustbloom:rust_shard",
        "quests": [
            ("welcome", "Welkom in Rustbloom",
             ["Lang geleden smolt de natuur samen met de machines van een vergeten beschaving.",
              "Roest en bloei vechten om de wereld. Jij gaat ze verzoenen.",
              "", "Elke tier ontgrendelt de volgende grote mod. Volg de lijnen!"],
             ("check",), ("item", "minecraft:bread", 8), [], 0, 0, "gear"),
            ("iron_pick", "IJzer in de hand", ["Rustbloom-erts vraagt minstens een ijzeren houweel."],
             ("item", "minecraft:iron_pickaxe", 1), ("xp", 50), ["welcome"], 1.5, 0, None),
            ("rust", "Roestscherven", ["Rustbloom-erts zit tussen Y -48 en 48.",
                                       "Het glinstert oranje en roze tussen de steen."],
             ("item", "rustbloom:rust_shard", 8), ("item", "minecraft:torch", 16), ["iron_pick"], 3, 0, None),
            ("petals", "Bloeibladeren", ["Pluk bloemen: soms vallen er bloeibladeren uit.",
                                         "Of combineer een bloem met beendermeel."],
             ("item", "rustbloom:bloom_petal", 8), ("item", "minecraft:bone_meal", 16), ["welcome"], 1.5, 1.5, None),
            ("catalyst", "De Bloeikatalysator", ["Roest en bloei, samengebracht in een flesje."],
             ("item", "rustbloom:bloom_catalyst", 1), ("xp", 100), ["rust", "petals"], 4.5, 0.75, None),
            ("ritual", "Het Bloei-ritueel", ["Rechtsklik een ijzerblok met de katalysator.",
                                             "Kijk hoe het ijzer tot leven komt."],
             ("item", "rustbloom:overgrown_iron_block", 1), ("item", "rustbloom:bloom_catalyst", 1),
             ["catalyst"], 6, 0.75, "hexagon"),
        ],
    },
    {
        "key": "cogwork",
        "title": "II. Tandwerk",
        "subtitle": "Create: tandwielen die groeien",
        "icon": "rustbloom:verdant_alloy",
        "quests": [
            ("andesite", "Andesietlegering", ["De basis van elke Create-machine."],
             ("item", "create:andesite_alloy", 16), ("xp", 50), [], 0, 0, None),
            ("crushers", "Malen maar", ["Bouw een paar crushing wheels."],
             ("item", "create:crushing_wheel", 2), ("item", "create:andesite_alloy", 8), ["andesite"], 1.5, 0, None),
            ("dust", "Groenstof", ["Vermaal een overwoekerd ijzerblok."],
             ("item", "rustbloom:verdant_dust", 9), ("xp", 100), ["crushers"], 3, 0, None),
            ("burner", "Vuur in een kooi", ["Verhit mengen vraagt een Blaze Burner."],
             ("item", "create:blaze_burner", 1), ("item", "minecraft:coal", 16), ["andesite"], 1.5, 1.5, None),
            ("alloy", "Groenlegering", ["Meng groenstof, andesietlegering en een roestscherf in een verhit bekken."],
             ("item", "rustbloom:verdant_alloy", 4), ("xp", 150), ["dust", "burner"], 4.5, 0.75, None),
            ("sheet", "Groenplaten", ["Pers de legering plat met een Mechanical Press."],
             ("item", "rustbloom:verdant_sheet", 8), ("xp", 200), ["alloy"], 6, 0.75, "hexagon"),
        ],
    },
    {
        "key": "rootcraft",
        "title": "III. Wortelmagie",
        "subtitle": "Ars Nouveau: magie uit de wortels",
        "icon": "rustbloom:bloom_essence",
        "quests": [
            ("source", "Bronedelstenen", ["Maak source gems van amethist en lapis."],
             ("item", "ars_nouveau:source_gem", 4), ("xp", 50), [], 0, 0, None),
            ("essence", "Bloei-essentie", ["Meng vier bloeibladeren met een source gem in een Create-mixer."],
             ("item", "rustbloom:bloom_essence", 2), ("xp", 150), ["source"], 1.5, 0, None),
            ("book", "Het eerste spreukenboek",
             ["In Rustbloom vraagt het novice spell book bloei-essentie."],
             ("item", "ars_nouveau:novice_spell_book", 1), ("item", "ars_nouveau:source_gem", 8),
             ["essence"], 3, 0, "hexagon"),
        ],
    },
    {
        "key": "fusion",
        "title": "IV. Fusie",
        "subtitle": "Mekanism en AE2: de rift opent",
        "icon": "rustbloom:rift_core",
        "quests": [
            ("rift_shard", "Riftscherven", ["Vermaal crying obsidian met crushing wheels."],
             ("item", "rustbloom:rift_shard", 8), ("xp", 150), [], 0, 0, None),
            ("steel", "Staal", ["Mekanism-staal, uit de Metallurgic Infuser of de Enrichment Chamber."],
             ("item", "mekanism:ingot_steel", 8), ("xp", 100), [], 0, 1.5, None),
            ("casing", "Stalen behuizing", ["In Rustbloom zit er groenplaat in een steel casing."],
             ("item", "mekanism:steel_casing", 1), ("xp", 200), ["steel"], 1.5, 1.5, None),
            ("precision", "Precisiemechanisme", ["Een sequenced assembly uit Create."],
             ("item", "create:precision_mechanism", 1), ("xp", 200), [], 0, -1.5, None),
            ("core", "Riftkern", ["Riftscherven, groenplaat, bloei-essentie en een precisiemechanisme."],
             ("item", "rustbloom:rift_core", 1), ("xp", 300), ["rift_shard", "precision"], 1.5, -0.75, None),
            ("controller", "ME Controller", ["Het hart van je opslagnetwerk vraagt een riftkern."],
             ("item", "ae2:controller", 1), ("item", "ae2:fluix_crystal", 16), ["core"], 3, 0, "hexagon"),
        ],
    },
    {
        "key": "the_rift",
        "title": "V. De Rift",
        "subtitle": "Het eindspel",
        "icon": "rustbloom:heart_of_the_bloom",
        "quests": [
            ("nether", "Door de poort", ["Betreed de Nether."],
             ("dim", "minecraft:the_nether"), ("xp", 100), [], 0, 0, None),
            ("star", "Een gevallen ster", ["Versla de Wither."],
             ("item", "minecraft:nether_star", 1), ("xp", 500), ["nether"], 1.5, 0, None),
            ("circuit", "Ultieme schakeling", ["Het beste circuit dat Mekanism kent."],
             ("item", "mekanism:ultimate_control_circuit", 1), ("xp", 300), [], 0, 1.5, None),
            ("singularity", "Singulariteit", ["Maak een singularity met de AE2 Matter Condenser."],
             ("item", "ae2:singularity", 1), ("xp", 300), [], 0, -1.5, None),
            ("heart", "Hart van de Bloei", ["Alles wat je hebt geleerd, in een kloppend hart."],
             ("item", "rustbloom:heart_of_the_bloom", 1), ("xp", 1000),
             ["star", "circuit", "singularity"], 3, 0, "hexagon"),
            ("engine", "De Rustbloom-motor", ["Bouw en plaats de motor. Roest en bloei zijn eindelijk in balans.",
                                             "", "Gefeliciteerd: je hebt Rustbloom uitgespeeld!"],
             ("item", "rustbloom:rustbloom_engine", 1), ("item", "minecraft:elytra", 1), ["heart"], 4.5, 0, "gear"),
        ],
    },
]


def task_snbt(ch, key, task):
    tid = qid(ch, key, "task")
    if task[0] == "item":
        return f'{{ count: {task[2]}L, id: "{tid}", item: {stack(task[1])}, type: "item" }}'
    if task[0] == "dim":
        return f'{{ dimension: {s(task[1])}, id: "{tid}", type: "dimension" }}'
    return f'{{ id: "{tid}", type: "checkmark" }}'


def reward_snbt(ch, key, reward):
    rid = qid(ch, key, "reward")
    if reward[0] == "xp":
        return f'{{ id: "{rid}", type: "xp", xp: {reward[1]} }}'
    return f'{{ count: {reward[2]}, id: "{rid}", item: {stack(reward[1])}, type: "item" }}'


def chapter_snbt(index, ch, prev_last):
    lines = ["{", "\tdefault_hide_dependency_lines: false", '\tdefault_quest_shape: ""',
             f'\tfilename: {s(ch["key"])}', '\tgroup: ""',
             f"\ticon: {stack(ch['icon'])}", f'\tid: "{qid(ch["key"])}"',
             f"\torder_index: {index}", "\tquest_links: [ ]", "\tquests: ["]
    for i, (key, title, desc, task, reward, deps, x, y, shape) in enumerate(ch["quests"]):
        dep_ids = [qid(ch["key"], d) for d in deps]
        # eerste quest van een hoofdstuk hangt af van de eindquest van het vorige hoofdstuk
        if i == 0 and prev_last:
            dep_ids.append(prev_last)
        lines.append("\t\t{")
        if dep_ids:
            lines.append("\t\t\tdependencies: [" + " ".join(f'"{d}"' for d in dep_ids) + "]")
        lines.append("\t\t\tdescription: [" + " ".join(s(d) for d in desc) + "]")
        lines.append(f"\t\t\ticon: {stack(task[1])}" if task[0] == "item" else "")
        lines.append(f'\t\t\tid: "{qid(ch["key"], key)}"')
        lines.append(f"\t\t\trewards: [{reward_snbt(ch['key'], key, reward)}]")
        if shape:
            lines.append(f"\t\t\tshape: {s(shape)}")
            lines.append("\t\t\tsize: 1.5d")
        lines.append(f"\t\t\ttasks: [{task_snbt(ch['key'], key, task)}]")
        lines.append(f"\t\t\ttitle: {s(title)}")
        lines.append(f"\t\t\tx: {x}d")
        lines.append(f"\t\t\ty: {y}d")
        lines.append("\t\t}")
    lines += ["\t]", f"\tsubtitle: [{s(ch['subtitle'])}]", f"\ttitle: {s(ch['title'])}", "}", ""]
    return "\n".join(l for l in lines if l != "")


def main():
    (OUT / "chapters").mkdir(parents=True, exist_ok=True)
    (OUT / "reward_tables").mkdir(exist_ok=True)
    prev_last = None
    for i, ch in enumerate(CHAPTERS):
        (OUT / "chapters" / f"{ch['key']}.snbt").write_text(chapter_snbt(i, ch, prev_last))
        prev_last = qid(ch["key"], ch["quests"][-1][0])

    (OUT / "data.snbt").write_text("\n".join([
        "{",
        "\tdefault_autoclaim_rewards: \"disabled\"",
        "\tdefault_consume_items: false",
        "\tdefault_quest_disable_jei: false",
        "\tdefault_quest_shape: \"circle\"",
        "\tdefault_reward_team: false",
        "\tdisable_gui: false",
        "\tdrop_loot_crates: false",
        "\temergency_items_cooldown: 300",
        f"\ticon: {stack('rustbloom:rustbloom_engine')}",
        "\tgrid_scale: 0.5d",
        "\tlock_message: \"\"",
        "\tpause_game: false",
        "\tprogression_mode: \"linear\"",
        "\ttitle: \"Rustbloom\"",
        "\tversion: 13",
        "}",
        "",
    ]))
    (OUT / "chapter_groups.snbt").write_text("{\n\tchapter_groups: [ ]\n}\n")
    total = sum(len(c["quests"]) for c in CHAPTERS)
    print(f"{len(CHAPTERS)} hoofdstukken, {total} quests geschreven naar {OUT}")


if __name__ == "__main__":
    main()
