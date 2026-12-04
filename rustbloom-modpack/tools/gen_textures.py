"""Tekent de 16x16 pixel-art textures van Rustbloom.

Gebruik: python3 tools/gen_textures.py   (vanuit de map rustbloom-modpack)
"""
import random
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent / "pack/kubejs/assets/rustbloom/textures"

RUST = [(92, 38, 20), (150, 66, 30), (196, 102, 45), (232, 150, 80)]
BLOOM = [(120, 30, 80), (190, 60, 130), (235, 120, 185), (255, 190, 225)]
VERDANT = [(24, 70, 40), (40, 120, 60), (80, 175, 90), (160, 230, 150)]
RIFT = [(30, 10, 60), (80, 30, 140), (140, 70, 220), (210, 160, 255)]
GOLD = [(110, 70, 10), (190, 130, 20), (245, 200, 60), (255, 245, 170)]
STONE = [(95, 95, 95), (115, 115, 115), (130, 130, 130), (145, 145, 145)]
DEEP = [(45, 45, 52), (60, 60, 68), (75, 75, 82), (88, 88, 96)]
IRON = [(150, 150, 150), (190, 190, 190), (215, 215, 215), (235, 235, 235)]


def canvas():
    return Image.new("RGBA", (16, 16), (0, 0, 0, 0))


def draw(img, rows, pal):
    """rows: strings met '.', of 0-3 (paletindex)."""
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".":
                img.putpixel((x, y), pal[int(c)] + (255,))
    return img


SHARD = [
    "................",
    "..........3.....",
    ".........32.....",
    "........321.....",
    ".......3221.....",
    "......32211.....",
    ".....322110.....",
    "....3221100.....",
    "....221100......",
    "...22110 0......".replace(" ", "."),
    "...2110.........",
    "..2110..........",
    "..110...........",
    "..10............",
    "................",
    "................",
]
PETAL = [
    "................",
    "......33........",
    ".....3322.......",
    "....332221......",
    "....3222211.....",
    "...32222211.....",
    "...32222111.....",
    "...2222111......",
    "...222111.......",
    "....2111........",
    ".....11.........",
    "......0.........",
    ".......0........",
    "........0.......",
    "................",
    "................",
]
INGOT = [
    "................",
    "................",
    "................",
    "................",
    ".......33333....",
    ".....332222221..",
    "...3322222221 1.".replace(" ", "1"),
    "..33222222221 1.".replace(" ", "1"),
    "..222222222110..",
    "..2222222211 0..".replace(" ", "1"),
    "..111111111 00..".replace(" ", "1"),
    "...00000000000..",
    "................",
    "................",
    "................",
    "................",
]
DUST = [
    "................",
    "................",
    "................",
    "................",
    "................",
    "........3.......",
    ".......32.2.....",
    "......3222.3....",
    ".....322221.....",
    "....32222211....",
    "...3222222211...",
    "..322222221111..",
    "..111111111100..",
    "................",
    "................",
    "................",
]
SHEET = [
    "................",
    "................",
    "..333333333332..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..322222222221..",
    "..211111111110..",
    "................",
    "................",
    "................",
]
ORB = [
    "................",
    "................",
    "......1111......",
    "....11222211....",
    "...1223322221...",
    "...1233222221...",
    "..122322222221..",
    "..122222222221..",
    "..122222222211..",
    "..112222222111..",
    "...1122222111...",
    "...1111111110...",
    "....00111100....",
    "......0000......",
    "................",
    "................",
]
CORE = [
    "................",
    ".......33.......",
    "......3223......",
    ".....322221.....",
    "....32233221....",
    "...3223  3221...".replace(" ", "3"),
    "..322333332221..",
    "..122333332221..",
    "...1223332221...",
    "....12233221....",
    ".....122221.....",
    "......1221......",
    ".......11.......",
    "................",
    "................",
    "................",
]
HEART = [
    "................",
    "................",
    "...111....111...",
    "..12231..12231..",
    ".1233321123332 1".replace(" ", "1"),
    ".123333333333321"[:16],
    ".122333333333221",
    ".122233333332221",
    "..1222333332221.",
    "...12223332221..",
    "....122232221...",
    ".....1222221....",
    "......12221.....",
    ".......121......",
    "........1.......",
    "................",
]
CATALYST = [
    "................",
    ".......33.......",
    "......3223......",
    ".......22.......",
    "......1221......",
    ".....122221.....",
    "....12222221....",
    "....12222221....",
    "....12222221....",
    "....11222211....",
    ".....111111.....",
    "................",
    "................",
    "................",
    "................",
    "................",
]


def item(name, shape, pal, overlay=None):
    img = draw(canvas(), shape, pal)
    if overlay:
        overlay(img)
    img.save(ROOT / "item" / f"{name}.png")


def noise_block(base, seed):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            img.putpixel((x, y), rnd.choice(base) + (255,))
    return img


def speckle(img, pal, seed, count=7):
    rnd = random.Random(seed)
    for _ in range(count):
        x, y = rnd.randrange(1, 14), rnd.randrange(1, 14)
        img.putpixel((x, y), pal[2] + (255,))
        img.putpixel((x + 1, y), pal[1] + (255,))
        img.putpixel((x, y + 1), pal[1] + (255,))
        img.putpixel((x + 1, y + 1), pal[3] + (255,))


def ore(name, base, seed):
    img = noise_block(base, seed)
    speckle(img, RUST, seed + 1, 5)
    speckle(img, BLOOM, seed + 2, 2)
    img.save(ROOT / "block" / f"{name}.png")


def overgrown_iron():
    img = noise_block(IRON[1:], 7)
    for i in range(16):
        img.putpixel((i, 0), IRON[3] + (255,))
        img.putpixel((0, i), IRON[3] + (255,))
        img.putpixel((i, 15), IRON[0] + (255,))
        img.putpixel((15, i), IRON[0] + (255,))
    rnd = random.Random(11)
    # klimop/mos dat over het ijzer kruipt
    for x in range(16):
        depth = rnd.randint(2, 7)
        for y in range(depth):
            img.putpixel((x, y), rnd.choice(VERDANT[:3]) + (255,))
    for _ in range(6):
        img.putpixel((rnd.randrange(16), rnd.randrange(8, 16)), RUST[2] + (255,))
    for _ in range(3):
        x, y = rnd.randrange(1, 15), rnd.randrange(1, 6)
        img.putpixel((x, y), BLOOM[3] + (255,))
    img.save(ROOT / "block" / "overgrown_iron_block.png")


def engine():
    img = Image.new("RGBA", (16, 16), DEEP[1] + (255,))
    for i in range(16):
        for t in (0, 1, 14, 15):
            img.putpixel((i, t), VERDANT[1] + (255,))
            img.putpixel((t, i), VERDANT[1] + (255,))
    for i in range(16):
        img.putpixel((i, 0), VERDANT[3] + (255,))
        img.putpixel((0, i), VERDANT[3] + (255,))
    # gloeiend hart in het midden
    for y in range(4, 12):
        for x in range(4, 12):
            d = abs(x - 7.5) + abs(y - 7.5)
            if d < 2:
                c = GOLD[3]
            elif d < 3.5:
                c = BLOOM[2]
            elif d < 5:
                c = RIFT[2]
            else:
                c = RIFT[0]
            img.putpixel((x, y), c + (255,))
    for p in [(2, 2), (13, 2), (2, 13), (13, 13)]:
        img.putpixel(p, RUST[3] + (255,))
    img.save(ROOT / "block" / "rustbloom_engine.png")


def main():
    (ROOT / "item").mkdir(parents=True, exist_ok=True)
    (ROOT / "block").mkdir(parents=True, exist_ok=True)

    item("rust_shard", SHARD, RUST)
    item("bloom_petal", PETAL, BLOOM)
    item("bloom_catalyst", CATALYST, VERDANT,
         lambda im: [im.putpixel(p, BLOOM[3] + (255,)) for p in [(7, 1), (8, 1), (6, 2), (9, 2)]])
    item("verdant_dust", DUST, VERDANT)
    item("verdant_alloy", INGOT, VERDANT)
    item("verdant_sheet", SHEET, VERDANT)
    item("bloom_essence", ORB, BLOOM)
    item("rift_shard", SHARD, RIFT)
    item("rift_core", CORE, RIFT,
         lambda im: [im.putpixel(p, GOLD[3] + (255,)) for p in [(7, 6), (8, 6), (7, 7), (8, 7)]])
    item("heart_of_the_bloom", HEART, BLOOM,
         lambda im: [im.putpixel(p, GOLD[3] + (255,)) for p in [(4, 4), (11, 4)]])

    ore("rustbloom_ore", STONE, 1)
    ore("deepslate_rustbloom_ore", DEEP, 2)
    overgrown_iron()
    engine()
    print("Textures geschreven naar", ROOT)


if __name__ == "__main__":
    main()
