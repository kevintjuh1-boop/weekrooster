// Rustbloom: recepten en progressie-gates
// Elke grote mod wordt pas ontgrendeld met materiaal uit de vorige tier.

ServerEvents.recipes(event => {
  // ---------- Tier 0: Ontwaken ----------
  event.shaped('rustbloom:bloom_catalyst', [
    'PBP',
    'BRB',
    'PBP'
  ], {
    P: 'rustbloom:bloom_petal',
    B: 'minecraft:bone_meal',
    R: 'rustbloom:rust_shard'
  })

  // Bloemblaadjes ook te maken voor wie geen bloemen vindt
  event.shapeless('2x rustbloom:bloom_petal', ['#minecraft:small_flowers', 'minecraft:bone_meal'])

  // ---------- Tier 1: Tandwerk (Create) ----------
  // Overwoekerd ijzer vermalen tot verdant dust
  event.custom({
    type: 'create:crushing',
    ingredients: [{ item: 'rustbloom:overgrown_iron_block' }],
    results: [
      { id: 'rustbloom:verdant_dust', count: 9 },
      { id: 'rustbloom:verdant_dust', count: 3, chance: 0.5 },
      { id: 'rustbloom:rust_shard', chance: 0.25 }
    ],
    processing_time: 300
  })

  // Verdant dust + andesite alloy, verhit, wordt verdant alloy
  event.custom({
    type: 'create:mixing',
    ingredients: [
      { item: 'rustbloom:verdant_dust' },
      { item: 'rustbloom:verdant_dust' },
      { item: 'create:andesite_alloy' },
      { item: 'rustbloom:rust_shard' }
    ],
    results: [{ id: 'rustbloom:verdant_alloy', count: 2 }],
    heat_requirement: 'heated'
  })

  event.custom({
    type: 'create:pressing',
    ingredients: [{ item: 'rustbloom:verdant_alloy' }],
    results: [{ id: 'rustbloom:verdant_sheet' }]
  })

  // ---------- Tier 2: Wortelmagie (Ars Nouveau) ----------
  event.custom({
    type: 'create:mixing',
    ingredients: [
      { item: 'rustbloom:bloom_petal' },
      { item: 'rustbloom:bloom_petal' },
      { item: 'rustbloom:bloom_petal' },
      { item: 'rustbloom:bloom_petal' },
      { item: 'ars_nouveau:source_gem' }
    ],
    results: [{ id: 'rustbloom:bloom_essence', count: 2 }]
  })

  // Gate: het eerste spreukenboek vraagt bloei-essentie
  event.remove({ output: 'ars_nouveau:novice_spell_book' })
  event.shapeless('ars_nouveau:novice_spell_book', [
    'minecraft:book',
    'rustbloom:bloom_essence',
    'ars_nouveau:source_gem',
    'minecraft:iron_shovel',
    'minecraft:iron_pickaxe',
    'minecraft:iron_axe',
    'minecraft:iron_sword'
  ])

  // ---------- Tier 3: Fusie (Mekanism + AE2) ----------
  // Rift-scherven uit vermalen crying obsidian
  event.custom({
    type: 'create:crushing',
    ingredients: [{ item: 'minecraft:crying_obsidian' }],
    results: [
      { id: 'rustbloom:rift_shard' },
      { id: 'rustbloom:rift_shard', chance: 0.25 },
      { id: 'minecraft:obsidian', chance: 0.5 }
    ],
    processing_time: 500
  })

  // Gate: Mekanism steel casing vraagt verdant sheets
  event.remove({ output: 'mekanism:steel_casing' })
  event.shaped('mekanism:steel_casing', [
    'SVS',
    'VGV',
    'SVS'
  ], {
    S: '#c:ingots/steel',
    V: 'rustbloom:verdant_sheet',
    G: '#c:glass_blocks'
  })

  event.shaped('rustbloom:rift_core', [
    'RVR',
    'EPE',
    'RVR'
  ], {
    R: 'rustbloom:rift_shard',
    V: 'rustbloom:verdant_sheet',
    E: 'rustbloom:bloom_essence',
    P: 'create:precision_mechanism'
  })

  // Gate: de ME Controller vraagt een rift core
  event.remove({ output: 'ae2:controller' })
  event.shaped('ae2:controller', [
    'SFS',
    'FCF',
    'SFS'
  ], {
    S: 'ae2:smooth_sky_stone_block',
    F: 'ae2:fluix_crystal',
    C: 'rustbloom:rift_core'
  })

  // ---------- Tier 4: De Rift (eindspel) ----------
  event.shaped('rustbloom:heart_of_the_bloom', [
    'CUC',
    'ENE',
    'CXC'
  ], {
    C: 'rustbloom:rift_core',
    U: 'mekanism:ultimate_control_circuit',
    E: 'rustbloom:bloom_essence',
    N: 'minecraft:nether_star',
    X: 'ae2:singularity'
  })

  event.shaped('rustbloom:rustbloom_engine', [
    'VMV',
    'MHM',
    'VMV'
  ], {
    V: 'rustbloom:verdant_sheet',
    M: 'mekanism:steel_casing',
    H: 'rustbloom:heart_of_the_bloom'
  })
})
