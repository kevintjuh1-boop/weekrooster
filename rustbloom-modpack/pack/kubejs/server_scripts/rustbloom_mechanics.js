// Rustbloom: unieke spelmechanieken

// Startpakket bij de eerste keer inloggen
PlayerEvents.loggedIn(event => {
  const player = event.player
  if (player.stages.has('rustbloom_started')) return
  player.stages.add('rustbloom_started')
  player.give('ftbquests:book')
  player.give('4x minecraft:bread')
  player.tell(Text.green('De wereld roest... en bloeit. Open je questboek om te beginnen.'))
})

// Bloemen breken geeft soms bloemblaadjes
BlockEvents.broken(event => {
  if (!event.block.hasTag('minecraft:small_flowers')) return
  if (Math.random() < 0.3) {
    event.block.popItem('rustbloom:bloom_petal')
  }
})

// Het Bloei-ritueel: rechtsklik een ijzerblok met een Bloom Catalyst
BlockEvents.rightClicked('minecraft:iron_block', event => {
  const player = event.player
  const item = event.item
  const block = event.block
  const server = event.server
  if (item.id !== 'rustbloom:bloom_catalyst') return

  const pos = `${block.x + 0.5} ${block.y + 0.5} ${block.z + 0.5}`
  const dim = block.level.dimension

  block.set('rustbloom:overgrown_iron_block')
  if (!player.isCreative()) item.count--

  server.runCommandSilent(`execute in ${dim} run particle minecraft:happy_villager ${pos} 0.6 0.6 0.6 0 40`)
  server.runCommandSilent(`execute in ${dim} run particle minecraft:spore_blossom_air ${pos} 0.8 0.8 0.8 0 30`)
  server.runCommandSilent(`execute in ${dim} run playsound minecraft:block.azalea_leaves.place block @a ${pos} 1 0.6`)

  player.swing()
  event.cancel()
})

// Het eindblok plaatsen is een overwinning voor de hele server
BlockEvents.placed('rustbloom:rustbloom_engine', event => {
  const name = event.player ? event.player.username : 'Iemand'
  event.server.tell(Text.gold(`${name} heeft de Rustbloom Engine gebouwd. De wereld is in balans!`))
  event.server.runCommandSilent('playsound minecraft:ui.toast.challenge_complete master @a')
})
