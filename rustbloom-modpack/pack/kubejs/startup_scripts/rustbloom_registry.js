// Rustbloom: eigen items en blocks
// KubeJS 7 (Minecraft 1.21.1 / NeoForge). Namen staan in assets/rustbloom/lang.

StartupEvents.registry('item', event => {
  // Tier 0: Ontwaken
  event.create('rustbloom:rust_shard')
  event.create('rustbloom:bloom_petal')
  event.create('rustbloom:bloom_catalyst').maxStackSize(16).rarity('uncommon')

  // Tier 1: Tandwerk (Create)
  event.create('rustbloom:verdant_dust')
  event.create('rustbloom:verdant_alloy').tag('c:ingots').tag('c:ingots/verdant_alloy')
  event.create('rustbloom:verdant_sheet').tag('c:plates').tag('c:plates/verdant_alloy')

  // Tier 2: Wortelmagie (Ars Nouveau)
  event.create('rustbloom:bloom_essence').rarity('uncommon').glow(true)

  // Tier 3: Fusie (Mekanism + AE2)
  event.create('rustbloom:rift_shard').rarity('rare')
  event.create('rustbloom:rift_core').maxStackSize(16).rarity('rare').glow(true)

  // Tier 4: De Rift (eindspel)
  event.create('rustbloom:heart_of_the_bloom').maxStackSize(1).rarity('epic').glow(true)
})

StartupEvents.registry('block', event => {
  event.create('rustbloom:rustbloom_ore')
    .stoneSoundType()
    .hardness(3.0)
    .resistance(3.0)
    .requiresTool(true)
    .tagBlock('minecraft:mineable/pickaxe')
    .tagBlock('minecraft:needs_iron_tool')
    .tagBoth('c:ores')

  event.create('rustbloom:deepslate_rustbloom_ore')
    .stoneSoundType()
    .hardness(4.5)
    .resistance(3.0)
    .requiresTool(true)
    .tagBlock('minecraft:mineable/pickaxe')
    .tagBlock('minecraft:needs_iron_tool')
    .tagBoth('c:ores')

  // Ontstaat via het Bloei-ritueel (zie server_scripts/rustbloom_mechanics.js)
  event.create('rustbloom:overgrown_iron_block')
    .metalSoundType()
    .hardness(5.0)
    .resistance(6.0)
    .requiresTool(true)
    .tagBlock('minecraft:mineable/pickaxe')
    .tagBlock('minecraft:needs_stone_tool')

  // Het eindblok van het pack
  event.create('rustbloom:rustbloom_engine')
    .metalSoundType()
    .hardness(8.0)
    .resistance(1200.0)
    .requiresTool(true)
    .tagBlock('minecraft:mineable/pickaxe')
    .tagBlock('minecraft:needs_diamond_tool')
})
