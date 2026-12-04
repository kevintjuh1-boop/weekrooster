// Rustbloom: tooltips die de speler op weg helpen

ItemEvents.modifyTooltips(event => {
  event.add('rustbloom:rust_shard', Text.gray('Te vinden in Rustbloom-erts (Y -48 tot 48)'))
  event.add('rustbloom:bloom_petal', Text.gray('Kans bij het plukken van bloemen'))
  event.add('rustbloom:bloom_catalyst', Text.aqua('Rechtsklik op een ijzerblok om het te laten overwoekeren'))
  event.add('rustbloom:overgrown_iron_block', Text.gray('Vermaal met Create crushing wheels'))
  event.add('rustbloom:rift_shard', Text.gray('Vermaal crying obsidian met crushing wheels'))
  event.add('rustbloom:rift_core', Text.lightPurple('Nodig voor de ME Controller'))
  event.add('rustbloom:heart_of_the_bloom', Text.gold('Het kloppende hart van de nieuwe wereld'))
  event.add('rustbloom:rustbloom_engine', Text.gold('Het laatste doel van Rustbloom'))
})
