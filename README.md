# HELIX PROTOCOL

An old-school, single player first-person shooter for mobile, built with **Godot 4**
(native Android / iOS export). The look is a throwback to mid-2000s PC shooters:
pixel textures, baked lighting, bevelled physics props, and a pixel-art interface
called **Helix OS** that feels like the hazard suit's own firmware.

Everything is generated in code at startup: the level geometry, the lighting,
all textures, every sound effect, the music and the pixel font. There are no
binary assets in the repo.

![Main menu](docs/u1_menu.jpg)
![HUD](docs/u5_hud.jpg)
![Warehouse](docs/a3_warehouse.jpg)
![Wardens and Husks](docs/a1_enemies.jpg)
![Helix Sequencer](docs/u7_sequencer.jpg)

## Dynamic lighting (v2.1)

![Warehouse lamps](docs/light_2_warehouse.jpg)
![Courtyard sun](docs/light_3_courtyard.jpg)
![Explosion light](docs/light_5_explosion.jpg)
![Flashlight](docs/light_4b_flashwall.jpg)

- **Real lights:** every ceiling lamp is a real-time spotlight in its area's colour. Props,
  enemies, ragdolls and your gun are lit by them as they move: a Warden walking under a lamp
  lights up, then fades into the dark between lamps.
- **Shadows:** the nearest lamp(s), your flashlight and the courtyard sun cast real shadows.
- **Flashlight** (touch button under pause, or **L**), with shadows.
- **Muzzle flashes, explosions and the Ocular Lance** light up the room for a moment;
  Wardens carry **rifle lights** so you see them coming in the dark.
- **Flickering lamps**, pulsing red emergency lights and a rotating beacon over the evac lift.
- **No light through walls:** the level is split into rooms (walls and doors) and each room
  gets its own render layer, so a lamp only lights its own room, for free.
- Baked lighting stays as the indirect "bounce" light, so dark corners aren't pitch black.
- **Options > Lighting:** `DYNAMIC` (default, 1 shadowed lamp), `DYNAMIC HIGH` (3 shadowed
  lamps, bigger and softer shadow maps) or `CLASSIC (BAKED)` (the v2.0 look, cheapest).

## Look and feel (v2.0)

- **Helix OS interface:** every screen (menus, level select, options, pause, death,
  HUD, inventory, sequencer, sandbox fabricator, touch buttons) uses one pixel-art style:
  a hand-made 5x7 pixel font rendered at integer scales, chamfered frames with corner
  brackets, a teal / violet / amber palette and 30+ pixel icons. It boots with a short
  firmware sequence, shows chapter titles, typewriter messages, a segmented health bar
  with a live ECG trace, and glitches when you take damage.
- **Textures:** 128px noise-based textures (concrete, tiles, metal, plating, crates,
  fabric, skin, gunmetal...) with embossed detail, built in ~0.1 s and cached on disk.
- **Models:** chamfered (bevelled) meshes for enemies, weapons, props, pickups and
  stations. Wardens have plated armour, helmets with glowing visors, backpacks and
  rifles; Husks have ribs, pustules, claws and torn clothes. New viewmodels with
  gloved hands, shell casings ejected from the pistol and SMG.
- **Lighting moods:** each area has its own light colour (cold lab, office
  fluorescents, sodium warehouse, red emergency exit), subtle bloom and a pixel
  vignette/film grain pass.
- **Music:** procedural ambient pads that crossfade into a combat track when alerted
  enemies are near (own volume slider in Options).

## The game

*Meridian Biolabs, Sector 7.* Containment failed. Fight your way out of the
lab wing, through the offices, the warehouse and the open courtyard to the
evac lift.

- **Weapons:** P-9 sidearm, Kestrel SMG, Breacher shotgun (hitscan, spread, recoil, reloads), plus frag grenades
- **Enemies:**
  - *Wardens*: armoured security troopers. They keep their distance, strafe and fire bursts.
  - *Husks*: mutated staff. They charge and claw you at close range.
- **Kinetic Tether:** a physics manipulator. GRAB pulls an object to you and carries it,
  FIRE launches it (or punts whatever is in front of you). Thrown objects crush enemies,
  crates smash on impact, barrels explode, and you can catch live grenades and send them back.
- **Physics everywhere (~130 rigid bodies):** desks, office chairs, filing cabinets, cardboard
  boxes, cinder blocks, pipes, paint cans, crates and explosive barrels. They react to bullets,
  explosions, the player and enemies, with impact sounds per material.
- **Jointed ragdolls (Jolt Physics):** dead enemies go limp as 9 jointed bodies (head, chest,
  pelvis, arms, thighs, shins) with knee hinges and limited joints; they drop their weapon.
  Shoot them, blast them, or drag them around by a limb with the tether.
- **Sawblades + dismemberment:** grab a blade with the tether and launch it; it flies flat,
  slices through anything in its path and sticks into walls (pull it back out). It cuts off the
  limb it hits (head, arms or legs). Enemies with enough health **survive the cut and are
  limited by it**: a Warden without its gun arm drops the gun and brawls, a one-armed Warden aims
  badly, Husks lose claw damage, and anything missing a leg drops to the floor and crawls.
  Stumps bleed, cut limbs fly off as physics gibs, and blades can also cut limbs off ragdolls.
- **v2.7: new enemies.** *Brute* (huge, throws props at you, takes two spears to pin),
  *Crawler* (fast pack hunters that pounce), *Shield trooper* (blocks shots and pipes from the
  front; rip the shield off with the tether), *Marksman* (red laser warning, heavy shots,
  relocates to high ground).
- **v3.24: buildings, not boxes.** The levels felt like a maze of rooms with no way out of
  them. Now, everywhere: **windows** wherever a room backs onto the open air (a sill, a deep reveal
  through the wall, a steel frame and glass; daylight falls into the room), and **skylights** in
  the big rooms (a light well up through the roof, glass, a soft shaft of light, daylight on the
  floor). **Chapter 1 is redrawn** as a building you move through: a lab wing on its own corridor,
  an office wing along a spine corridor with offices either side, a tall lobby under skylights
  joining them, a passage out to the courtyard, a loading bay into the warehouse, and a long
  service corridor past the security office to the evac lift.
- **v3.23: a design language for the levels.** Every indoor space now follows the same
  architectural vocabulary, generated from the maps: **two-tone walls** (a darker lower band with a
  steel trim rail at waist height), **light strips** in each area's own colour along the top of
  the walls and up every pilaster (the labs cool white, the warehouse sodium orange, the exit red),
  **door frames** (steel jambs with hazard bands, chevrons on the floor at each threshold),
  **painted walkway lines** along the walls, a **ceiling grid** of beams both ways, **room codes**
  lit beside the doors (C-02, D-03...) and **columns** in the big halls of the non-story levels.
- **v3.22: sharper picture.** Full resolution by default on desktop (80% on phones, auto
  resolution still steps in), **anti-aliasing** (MSAA: 4x on desktop, 2x on phones; Options >
  ANTI-ALIASING), 16x anisotropic texture filtering on desktop (4x on phones: floors and walls stay
  sharp at a glancing angle), a smooth vignette instead of the banded one, brighter and wider lamp
  pools and a little more exposure.
- **v3.21: real models, and a scoped rifle.** Props, pickups and two guns are now Poly Haven
  photo-scanned models (CC0, one library, so they match each other and the photo-textured levels;
  see `models/polyhaven/CREDITS.txt`): the crate, the explosive barrel, the cardboard box, the
  steel shelves, the office desk, the school chair, the gas canister (a propane tank), the ammo
  box, the medkit, the grenade, the pistol and a new rifle. Their materials go through the game's
  own lighting (baked light, rim, macro noise) and their collision follows the real shape.
  **LONGBOW rifle**: a bolt-action with a scope, 110 damage (a body shot drops a soldier), five
  rounds, a bolt cycle you hear. **Right mouse** (or the **SCOPE** button on touch) looks through
  the scope: the view zooms right in, the gun drops away, a black surround with a fine crosshair,
  posts and a red dot; still, it's dead on, from the hip it's wild; mouse look slows to match.
  Found on the mesa camp and the lighthouse gallery, at the Kill House start, in supply drops and
  in the sandbox spawn menu. The SMG and shotgun keep their own models (Poly Haven has none).
- **v3.20: kill house.** A new challenge level, **Kill House** (PLAY menu, after The Island): a
  training house of open-roofed concrete rooms on sand, doorways all through it, cover, two
  catwalks; eighteen hostiles, an SMG and a shotgun at the start, and the round ends when the last
  one drops (your time is on the score screen). Everywhere: **bullet marks** are now one batched
  mesh of 600 chipped craters (and wider scuffs) that stay and pile up into clusters, with a puff
  of grit off each hit; **a minimap** (top left on levels without a story: north up, you in the
  middle, the exit and live markers on it) with the clock and how many hostiles are left; a red
  **laser sight** dot where your gun points (Options > LASER SIGHT); a **real sky**: a gradient
  with drifting clouds and a glow round the sun, per level (clear over the island, the sandbox and
  the kill house, hazy blue over the labs, smog over the foundry, overcast in the city).
- **v3.19: the look.** A rendering pass along the lines of "twelve words that make it real":
  **procedural noise** (big soft patches over grass, dirt, forest and rock, so the ground stops
  tiling), **ambient occlusion** (the ground darkens round containers, blocks and houses, and
  every enemy has a soft contact shadow), **soft shadows** (soft-edged sun and lamp shadows on
  desktop), **subsurface scattering** (leaves light up when the sun is behind them), **water
  caustics** (rippling light on river beds, the cistern floor and the shallows round the island),
  **Fresnel rim light** (enemies, props and models pick up a rim at their silhouettes), **haze**
  per level (outdoors the air takes on the sky's colour with distance; the island fades into a
  sea haze), **ACES filmic tone mapping** with bloom retuned to it. Normal and roughness maps
  were already in. Left out: volumetric fog and planar reflections (not available / too costly
  on the phone renderer).
- **v3.18: new tether toys, island fixes.** Two new throwables, everywhere (the island, and in
  every chapter's clutter; the sandbox spawn menu has them too):
  - **Gas canister** (red, hazard band). Punt it and the valve snaps: it rockets off where you
    aimed, trailing gas and flame, and explodes on whatever it hits. Shoot one lying about and it
    spins off on its own and goes up a moment later.
  - **Shock cell** (blue glowing coils). Throw it hard into a group (or shoot it): lightning
    jumps from enemy to enemy (up to five), hurting and stunning each where they stand. The coils
    go dark and it recharges in four seconds: pick it up and throw it again.
  The island now has pipes and saw blades too (the landing beach, the compound, the village, the
  ruins, the camps, the mesa, and a scatter through the woods). Fixes: the island's sea was a
  plane at -0.35 m over the whole map, so inland hollows (the ooze pit) were flooded and their
  oozes dissolved: the sea is now at -2.2 m, below every hollow. Floors of buildings on a smooth
  hill (the radio hut) were raised twice, putting its soldier and ammo on the roof.
  `tests/island_audit` (floating/buried/wet things, the player dropped at 40 spots, enemies that
  never move) and `tests/special_throwables`.
- **v3.17: supply drops, cheaper crowds.** On the island a supply crate parachutes in every
  three or four minutes, 35-75 m from you: red flare smoke you can see across the island, a
  marker on the map, armour, health, ammo, grenades, a gun and sometimes a gene sample spilled
  round it, and a soldier squad and a monster pack sent for it from the other side. Enemies
  farther than 35 m animate at a third of the rate and cast no shadows. Fix: enemies sent
  somewhere (roaming patrols, drop squads) now actually walk there (a new "go to" goal; before,
  monsters given a destination stood still).
- **v3.16: performance.** Structure boxes (containers, crates, platforms, stairs, house walls and
  roofs) are merged into one mesh per texture per group, lit by vertex colour, instead of a mesh
  and a material each; big maps use bigger mesh chunks (8 cells, the island 14); small props vanish
  past 35 m (big ones past 70 m). The island's draw calls drop from ~2700 to ~950 and its terrain
  is half as dense. **Auto resolution** (on by default, in Options): when frames run slow the 3D
  render scale drops (to 50%) and creeps back up to your RENDER SCALE when there's headroom. On
  phones, lamps don't cast shadows in DYNAMIC lighting (the sun still does) and distant trees
  don't cast sun shadows. Still slow? Set LIGHTING to CLASSIC and turn FLUID OOZE off.
  `tests/perf_probe` (fps, draw calls, triangles per level) and `tests/perf_break` (what's drawn,
  by owner) measure it.
- **v3.15: real houses.** The island's village and hunters' cabins are free-standing houses
  turned at their own angles: a wooden floor, walls with a door and open windows (you can shoot
  through them), a pitched roof with gables, a warm lamp inside, furniture, and someone or
  something at home. Paths go round their walls and in by the door. Level defs can place them
  with `{"t": "house", "r": [...], "yaw": ..., "door": "s", "wall": ..., "roof": ...}`; units and
  props can be given exact (fractional) cell positions.
- **v3.14: off the grid.** Free-standing structures (containers, crates, platforms with their
  ramps, towers, camp cover) are each turned by a few degrees about their middle, so yards and
  camps no longer look laid out on graph paper. Groups that touch turn together (a ramp stays on
  its platform); anything against a wall, sunk in water or marked `"square"` stays square. The turn
  is limited so nothing moves more than ~0.75 m, which keeps paths and units on top valid.
- **v3.13: map, sharper island.** **M** (or the **MAP** button) shows the level from above, shaded
  by height: the coast, buildings, named landmarks, Helix Sequencers, the exit / evac pad and you.
  It pauses the game; any key or tap closes it. On the island, enemies far from you stop thinking
  (and very far ones aren't drawn), which keeps a big busy map cheap, and the sun's shadow area
  follows you instead of being stretched over the whole island, so shadows are sharp.
- **v3.12.1: smooth hills.** A floor-level area marked `"smooth"` on open terrain becomes a hill
  (or hollow) with gentle walkable slopes instead of a terrace with a cliff. Half and half now:
  the island's north headland and some new rolling hills are smooth, the mesa stays a cliff;
  Chapter 4's plateau is a hill, Chapter 5's rock hill stays a cliff; built-up terraces stay.
- **v3.12: The Island, floor levels, less square maps.**
  - **Open world: The Island** (PLAY menu, after Chapter 7). No story: a big island to roam,
    generated from a seed into an ordinary level. A ragged coastline in a shallow sea (swim out
    and you hit the edge of the world), rolling wooded hills, a cliff headland in the north with
    a lighthouse, a radio hut and the evac pad (reach it to finish), a mesa with a camp on top, a
    fishing village, a soldier compound with a container yard and a watchtower, overgrown ruins,
    a sunken ooze pit, hunters' cabins, camps, lone towers and supply stashes, and a jetty at the
    landing beach. Soldiers and monsters fight each other near you, and when it gets quiet a
    patrol or a pack turns up somewhere out of sight (`scripts/roam_director.gd`).
  - **Maps go up and down.** Level defs take `"heights"`: areas with their own floor level
    (raised terraces, sunken pits). Ceilings, walls, doors, lamps, structures and units in an
    area stand on it; ledges get a face and a nosing; `"ramp"` structures with `"steps": true`
    are stairs (smooth to walk, stepped to look at). Every chapter got some: a raised courtyard
    terrace and a sunken warehouse floor in Chapter 1, a terrace in the Foundry yard, a sunken
    feeding pit in Chapter 3, a raised hall and a rocky plateau in Chapter 4, a concrete terrace
    and a rock hill in Chapter 5, a raised compound in Chapter 6, a terrace round the tower in
    Chapter 7. Enemies path over stairs and no longer turn back to the cell they just left.
  - Buildings seen from above have roofs and wall tops (`"roofs"` in a level def). Level
    building is faster (lattice-shared terrain light, flats spread only where they reach,
    lights bucketed by area).
  - Every map gets a dressing pass: inside corners are cut at 45
  degrees (wider outdoors, widest in the rock), long indoor walls get pilasters, rooms get
  baseboards, cornices and wall-to-wall ceiling beams, some industrial rooms get pipe runs under
  the ceiling, and outdoor walls get buttresses. Rock cliffs are no longer flat slabs: they are
  finely cut and pushed about by 3D noise (seamless at the corners) with proper normals. Code
  cleanup: the old Ooze absorb logic is gone (the shared gel replaces it).
- **v3.11: Ooze colonies.** All Oozes are drawn as one field: those near each other share a
  single gel mass, so their jelly flows together and apart continuously as they move, and the
  brains swim inside it like a flock (they keep apart, stay together and move together). The
  jelly is a fluid now: you and other creatures wade into it (slowed, burned by it, a green murk
  when your head is in it), while shots and the tether still hit it. Death: the brain bursts,
  drops fly out, and the jelly slumps into a spreading puddle that leaves a stain and soaks away.
- **v3.10.1:** cut-off limbs no longer stretch: a severed limb's bones stay at the joint on the
  body (shrunk to nothing) instead of following the flying piece, so the skin closes into a
  stump. Guns sound heavier: each shot is layered over a pitch-dropping sub thump, EQ'd for
  body and presence, compressed, saturated and mastered louder.
- **v3.10:** **Sounds redone as a coherent set**: each gun is ONE clean shot from the CC0 Free
  Firearm Sound Library (Walther PPQ, Carl Gustaf M45, Mossberg pump, AR-15 for the Wardens),
  cut tight so rapid fire doesn't smear, and every other sound is a single recording varied only
  by a little pitch. **Oozes merge and split**: two that meet flow together into one bigger Ooze
  (you see the liquid join), and a badly hurt one pinches off a bud that crawls away to flank
  you; the pseudopod is a continuous rope of liquid from deep in the body. **Climb out of
  water**: swim into a ledge (up to ~1.4 m above the water) and you pull yourself up onto it;
  the Upriver lock has a level rim, so you can always get out after diving for the cell.
- **v3.9:** **Fluid Oozes**: the Ooze is now raymarched as a signed distance field: a smooth
  union of metaballs (body, trailing lobes, the pseudopod, drops that pinch off and fall) that
  merge and stretch like real liquid, glossy and translucent with the brain floating inside;
  walls and props cut it correctly (it writes its true depth). Options: FLUID OOZE (SDF) to fall
  back to the old meshes on weak phones. **Recorded sounds**: guns, explosions, impacts,
  breaking, footsteps, doors, water, slime and creature voices are now real recordings (CC0 /
  CC-BY packs from OpenGameArt, several takes each, see sounds/CREDITS.txt); the synthesized
  sounds that remain are softened. **Animation**: losing a leg topples an enemy face-down,
  losing an arm staggers it; a Warden that goes down next to a wall sits slumped against it
  instead of falling into it; a leg cut off a corpse takes the whole leg (it still bends at the
  knee). **Crawlers** are slower, skitter in darts and freezes, and wind up visibly before they
  pounce. Eyes, goggle lenses, teeth and pustules sit on the bodies instead of floating; dust
  and smoke are soft puffs instead of squares.
- **v3.8: polish and juice.** Hard landings dip the camera, thud and kick up dust; camera shake
  now rolls as well as jolts; you lean slightly into strafes; the gun swings down and across
  while sprinting; a wisp of smoke curls from the muzzle; enemies flash when every round lands;
  near misses crack past your head; explosions throw out a shockwave ring and a ground dust
  ring, leave a scorch mark and white out the screen up close; bullets hit by material (sparks
  and a ping on metal, splinters on wood, earth on the ground, dust on concrete); the world
  drains of colour when you're badly hurt; rooms echo (more indoors, little outside). Shield
  troopers carry the modelled riot shield; the Chapter 5 lift house is lit; a crash when a
  level ended mid-dialogue is fixed.
- **v3.7.3:** armed NPCs (Rook, the resistance fighters, Brandt) carry the modelled SMG
  properly: two hands on it (grip and foregrip) through elbows and two-bone IK, at low ready
  while walking and raised to the shoulder when they shoot.
- **v3.7.2:** characters are watertight: every body part is capped, arms and legs grow out of
  the shoulders and hips (no more floating limbs on Husks and Brutes), and the torso runs on
  into the pelvis so no gap opens at the waist when they hunch.
- **v3.7.1:** the level select scrolls (drag it with a finger, or the scrollbar / mouse wheel);
  the title and BACK stay on screen, so every level is reachable on phones.
- **v3.7:** **Chapter 7: The Spire** (the finale): the resistance storms the plaza in front of
  the Directorate's tower while you go in underneath, down the storm canal and under its
  floodwall, up the Spire's atrium to the Helix Core. Pull its three cells, survive H-3
  "Prime" and walk out the front door. **New weapon and object models**: every gun is now a
  modelled mesh (side profiles with chamfered, worn edges, lathed barrels, real sights,
  slides, trigger guards, shell saddles, coils), with modelled gloves and sleeves; the Wardens
  carry a bullpup carbine; crates, barrels, boxes, cinder blocks, pipes, paint tins, filing
  cabinets, desks, office chairs, power cells, charges, armour plates, riot shields and every
  pickup are modelled too. The sky no longer hides anything more than 60 m away.
- **v3.6:** **Chapter 6: Upriver**: the ferry is holed and beached below a Warden bridge post.
  Follow the river on foot with Okafor and Rook: a ruined riverside road, a **flooded lock** you
  dive into for a power cell, a bridge post whose gate it powers (or swim the river instead), the
  ooze-infested south bank and **Kestrel Mill**, the resistance base, where you meet Brandt and
  hold the yard against an assault and a second Hunter. **Real water**: a carved river with a
  current, swimming (look to steer, jump up, crouch to dive, bob up to breathe), wading slows
  you, an air gauge and drowning, underwater murk, splashes (bodies, bullets, footsteps).
  Wood and bodies float, metal sinks, the current carries them. **Oozes dissolve in open
  water**, baring the brain. The Chapter 4 cistern is now flooded. **New trees**: grown
  branching trunks with root flare, crowns shaded as one soft volume, denser pines with folded
  boughs; undergrowth of grass, ferns, bushes, reeds, fallen logs and stumps.
- **v3.5:** **Chapter 5: The Surface**: out of the lift into a ruined city at dusk with Dr. Okafor
  and Rook following you: a rail yard, a dead street, an overgrown park full of Oozes, a Warden
  checkpoint (cut the welded gate with the workshop's cutter, or blow the cracked wall with the
  ranger hut's charges), and a last stand on the ferry dock. **The Hunter**: an armoured unit
  built to bring you back; bullets bounce off its plates until you tear them off with the tether
  (boss bar). New Oozes: the **Spitter** lobs acid that leaves burning pools; the **Armoured
  Ooze** wears a crystal shell that only heavy hits and blasts can crack.
- **v3.4:** **The Cistern**: a flooded, green-lit Ooze colony under Harbor's offices, with a side
  quest from Tomas, a big Ooze, paint cans and barrels to use on them, and a disposal log that
  reveals what the Oozes really are. Enemies vault waist-high cover (navigation routes over it).
  Gloved fingers for soldiers, fingers and talking mouths for survivors. Inventory armlet layout
  fixed on phone screens.
- **v3.3:** a third faction, the **Ooze**: living jelly that flows across the floor with a brain
  floating inside. Only the brain kills it: shots have to pass through it (the jelly regrows);
  batter the body to expose the brain, then rip it out with the tether. It lashes with
  pseudopods, swallows thrown objects and spits them back (pipes as spears), eats corpses to
  grow, splits in two from big blasts; a grenade inside it is fatal; paint dyes it, slows it and
  makes it leave coloured tracks. Monsters redesigned: necrotic Husks with a bone blade, Brutes
  as red-muscled hulks with bone plates, spiny dark Crawlers with glowing spots. The inventory is
  now on the **Helix Armlet**, a wrist computer you raise into view. Stagger on hard hits, death
  throes before the ragdoll, pine trees with needle boughs, soldier texture variants.
- **v3.2:** characters are now proper single-mesh models: one skinned, textured mesh per
  character (smooth knees, elbows and waist) with a painted 512 px texture (plates, straps,
  pouches, faces, ribs, wounds, grime, baked shading) and photo detail on top. Ragdolls and
  severed limbs use the same mesh. New animations: falling over (knees buckle, then a topple),
  pinned (the pinned arm up the pipe, clawing, kicking, then limp), crawling away on the back,
  getting up after being freed, being dragged by the collar. Trees have leaf cards (see-through
  leafy branches that sway in the wind).
- **v3.1:** new character models: Wardens in dark armour with round gas-mask lenses, filter
  snouts, pouches and packs; emaciated Husks with ribcages, spines, split jaws and claws;
  lumpy Brutes; survivors with faces, hair, hands and outfits; rounder rifles and barrels;
  HD materials on the first-person weapons. UI fixes for overlapping / overflowing screens
  (pause, spawn menu toggles, quest log on phones, chapter title over menus).
- **v3.0:** **Chapter 4: Harbor**, a big story chapter in the spirit of the classic story
  shooters: a survivor camp with people to talk to (USE), a main quest line and side quests
  (rescue Pell, find medical supplies), data logs, scripted events (tunnel collapse, alarms,
  Warden squads breaching in, a timed siege while the freight lift comes down) and a story.
  Special tools take your secondary slot (you drop your gun for them): the **Arc Cutter** cuts
  welded doors; **breach charges** are objects you carry and throw with the tether (they
  stick), and the **remote detonator** arms them (right click / GRAB, again to disarm) and
  sets them all off (FIRE). A big outdoor park with **rolling ground, woods and rock cliffs**.
  New look: **HD photo-scanned materials** with normal maps everywhere (CC0, ambientCG) and a
  **Source-style UI** (clean font, translucent rounded panels, amber readouts). Objective
  marker with distance, skippable dialogue (USE).
- **v2.9:** any pipe moving fast enough, end first, impales: blown off the floor by a barrel,
  dropped from a gantry, hurled by a Brute. Brutes pick up downed soldiers (kicking and
  screaming) and soldiers' corpses and throw them at the other soldiers, bowling them over.
  Pinned soldiers no longer collapse into the wall when the pipe is pulled out. New
  **Arena: Spectator Battle**: watch soldiers and monsters fight in ghost mode, with
  reinforcements arriving for whichever side is losing.
- **v2.8:** new chapter, *The Containment Ring*: five areas, each built for one enemy type:
  an observation atrium with sniper galleries (marksmen), a killhouse of half-walls and pillars
  that squads flank around, crawlspace tunnels (crawler packs), an open-air scrap pit full of heavy
  junk where a fire team on the containers meets brutes and crawlers, and a feeding hall of brick
  pillars to pin things to.
- **v2.6:** vertical levels (catwalks, platforms, ramps, climbable containers, two-storey
  buildings, per-area heights) and a new chapter, *The Foundry*; every enemy has its own
  personality (strength, nerve, aim, toughness...); better enemy animation (knees, gait);
  ghost debug mode (F2 / pause menu: fly, unseen, untouchable); mobile aim pull removed
  (optional slowdown only). See TODO.md for what's next.
- **Loadout (v2.5):** the Kinetic Tether is your main weapon, always with you (key 1), plus ONE
  gun (key 2): the P-9, Kestrel or Breacher. Stand on another gun and press E to swap.
- **Two kinds of enemy:**
  - *Monsters* (Husks) attack anything, you or the soldiers. Cut their limbs off and they keep
    coming. Spear one and it stays alive, pinned in place and still clawing; pinned by an arm or
    a leg, it tears that limb off to get free.
  - *Humans* (Wardens) run an F.E.A.R.-style planner (GOAP: goals, actions with costs, an A*
    planner that replans when the plan breaks) plus a squad coordinator. They take cover and
    shoot from it, advance, flank, throw grenades at your last known position, reload, search
    when they lose you, and fight the monsters too. Lose a limb and they go down screaming,
    then pass out. Spear one to a wall and he keeps firing until he faints; a teammate comes to
    pull the pipe out, or drags a downed man to cover. Their radio chatter is subtitled.
- **The Kinetic Tether is the star (v2.4):** it holds several objects at once. The one in
  front fires on FIRE; the others orbit behind and beside you as real physics objects (that
  orbit *is* your object inventory). GRAB adds what you aim at, E pulls small things in even
  with a gun out, the mouse wheel / ORBIT button cycles which one is in front. 3 at first,
  +1 per Storage Gland. Launches are faster (pipes 55 m/s), leave streaks, and kills freeze
  the frame for a split second. Weapons have their own bar (1-4, Q).
- **Tether mutations:** Overcharge (hold FIRE to charge a launch), Barrage (X: fire the whole
  orbit), Recall (launched things fly back into orbit), Kinetic Shield (orbiting objects
  block bullets), Repulse (Z: shockwave).
- **Pipe spears:** launch a pipe with the tether and it flies point-first: it runs an enemy
  through and nails the body to the wall or floor it hits (grab the pipe to pull it out).
  Sawblades are carried and thrown square to your view, so you can angle them.
- **Dropping keeps momentum:** set something down while moving or turning and it carries on.
- **Paint cans:** throw one and it bursts, splashing paint over the floor and walls; shoot one
  and it springs a leak, squirting paint into a growing puddle until it runs dry.
- **Pickups:** medkits, suit cells (armour), ammo.
- **Checkpoints** at the warehouse, courtyard and final corridor. Dying lets you respawn there with the loadout you had.
- **Touch aim assist** (adjustable), hit markers, a headshot sound, hit flashes and vibration.
- Automatic sliding blast doors, a stealth/alert system (enemies hear gunfire and
  call each other), and flow-field pathfinding so they hunt you through the map.

## The Helix

The game's gimmick: **edit your own DNA mid-run**.

- **Gene samples** drop from enemies (Husks carry 2, Wardens 1) and are hidden around the level.
- Spend them at **Helix Sequencer** tanks (4 in Chapter 1). Walk up and press **SEQUENCE**
  (touch) or **E**. Each sequencer offers 3 random mutations, and every edit costs more than the
  last (3, 5, 7...), so each run ends up with a different build.
- Your genome is saved at checkpoints and wiped when you restart the level.
- The Sandbox has a free sequencer that offers everything.

| Mutation | | What it does |
|---|---|---|
| Kinetic Graft | active (GRAFT / F) | integrated tether: grab and launch objects while holding any gun; uses no slot |
| Ocular Lance | active (LANCE / V) | arm it, then FIRE: huge piercing beam from your eye; 8 s recharge |
| Reflex Overclock | active (SLOW / C) | 7 s of bullet time at 1/5 speed; you move and shoot at full speed |
| Storage Gland | passive, x2 | +1 inventory slot |
| Spring Tendons | passive | double jump |
| Hollow Bones | passive | much higher jump |
| Echo Sense | passive | enemies marked on screen through walls |
| Second Heart | passive | survive one lethal hit on 40 HP (regrows at checkpoints) |
| Toxic Blood | passive | melee attackers take heavy poison damage |
| Pheromone Mask | passive | enemies notice you later and hear your gunfire from half as far |
| Regenerative Tissue | passive | heal up to 60 out of combat |
| Chitin Plating | passive | suit charge cap 150, 20% less damage |
| Adrenal Gland | passive | faster sprint, 30% faster reloads |

### Inventory

You have **4 slots** shared by weapons and small objects (Storage Gland adds more). The **INV**
button (I on desktop) opens the inventory: tap a slot to use it, DROP to put it on the floor, and
your genome is listed underneath.

- **Weapons:** walking over one fills a free slot. When you're full, a **SWAP** button (E) trades the
  gun in your hands for the one on the floor.
- **Holding objects is one system**: whether you **PICK UP** something by hand, grab it with the
  **Kinetic Tether** (GRAB) or the **Kinetic Graft**, it's held the same way, in the same place, and
  you can **STORE** it (small objects) or set it down the same way.
- **What you can do depends on the tool, not on how you picked it up:**
  - by hand: only small objects (paint cans, cinder blocks, pipes, cardboard boxes, sawblades)
    within reach; FIRE **sets it down**
  - tether in hand or the Graft: heavy objects too, from range; FIRE **launches** it toward the
    crosshair (blades come out spinning)
- Pick a sawblade up by hand, switch to the tether, and FIRE launches it. Switching away from the
  tether while holding something heavy (without the Graft) sets it down.
- The Kinetic Tether item takes a slot, but the Kinetic Graft mutation does not.

## Levels

Pick a level from **PLAY** on the main menu (**M** / **MAP** shows a map of it in game):

- **Chapter 1: Containment Breach**: the campaign level described above.
- **Chapter 2: The Foundry**: catwalks, container stacks and a two-storey office block.
- **Chapter 3: The Containment Ring**: one arena per enemy type (see v2.8 above).
- **Chapter 4: Harbor**: the story chapter (see v3.0 above).
- **Chapter 5: The Surface**: the city above, the Hunter, the ferry (see v3.5 above).
- **Chapter 6: Upriver**: the river, the flooded lock, Kestrel Mill (see v3.6 above).
- **Chapter 7: The Spire**: the plaza, the storm canal, the Helix Core (see v3.7 above).
- **Challenge: Kill House**: clear every room of a training house against the clock.
- **Open World: The Island**: no story; roam a big island, reach the evac pad when you want out
  (see v3.12 above).
- **Arena: Spectator Battle**: you start in ghost mode (fly, unseen); soldiers dig in on the west
  side, monsters come out of the nest in the east, and reinforcements keep both sides going.
  The spawn menu works here too. Turn ghost mode off (F2 / pause menu) to join in.
- **Sandbox: Test Chamber**: a lit hall with pillars that opens onto an outdoor yard. You start with
  every weapon, max grenades, the Kinetic Tether and sawblades lying around. Along the hall wall are
  **spawner consoles** (Warden, Husk, Crate, Barrel, Sawblade, Cardboard, Cabinet, Desk): **shoot
  or punt a console's button** and it spawns its thing on the pad in front of it. The **SPAWN**
  button (B on desktop) opens a spawn menu that places any of 16 things where you're aiming,
  with **God mode**, **Infinite ammo**, **Enemy AI off**, **Give all weapons** and **Clear all**.

Levels are defined in `scripts/levels.gd` (ASCII map, clutter, checkpoints, spawners), so adding
another one is mostly drawing a new map.

## Controls

**Touch (phone / tablet, landscape)**

| Control | Action |
|---|---|
| Left side of screen | Floating move stick (push it all the way to sprint) |
| Right side of screen | Drag to look |
| FIRE (right, and a second one on the left) | Hold to shoot with either thumb. You can drag on it to aim while firing. |
| JUMP / RELOAD / SWAP | Jump, reload, next weapon. With the Kinetic Tether, RELOAD becomes GRAB / DROP. |
| NADE | Throw a grenade (the label shows how many you have) |
| SEQUENCE / SWAP / PICK UP / STORE / PUT AWAY (center) | Context action: Helix station, weapon swap, small objects |
| INV (top right) | Inventory screen |
| Flashlight (under the pause button) | Toggle the flashlight |
| GRAFT / LANCE / SLOW | Active mutation abilities (appear once you have them) |
| RESTART (top right) | Restart the level (tap twice to confirm) |
| SPAWN (top right, sandbox only) | Open the spawn menu |
| `II` (top right) | Pause |

**Keyboard and mouse (Windows / desktop)**

| Key | Action |
|---|---|
| WASD, mouse | Move, look (click the window to capture the mouse) |
| Left click | Fire |
| Space / Shift / Ctrl | Jump / sprint / crouch (hold) |
| Ctrl while sprinting | Slide (bowls enemies over; jump out of it to keep the speed) |
| Hold Space at a ledge | Climb onto it (up to about 2.3 m) |
| H or middle click | Kick (shoves enemies off ledges and into walls, opens a riot shield, launches props) |
| R | Reload |
| Mouse wheel | Cycle the tether's orbit (or weapons when there's nothing to cycle) |
| Q / 1 / 2 | Switch weapon / Kinetic Tether / your gun |
| Tab (or I) | Inventory |
| E | Sequence / swap / pick up / store |
| G | Throw a grenade |
| T or right click | Grab with the tether |
| F / V / C / X / Z | Abilities: Graft / Lance / Overclock / Barrage / Repulse |
| L | Flashlight |
| B | Spawn menu (sandbox) |
| Esc | Pause |

## Running it

1. Install **Godot 4.3 or newer** (standard build, not .NET): https://godotengine.org/download
2. Open Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** to play on desktop.

## Building the Android app (APK)

1. In Godot: **Editor > Manage Export Templates > Download and Install**.
2. Install the Android SDK (Android Studio is the easiest way), plus **OpenJDK 17**.
3. **Editor > Editor Settings > Export > Android**: set the *Java SDK Path* and the *Android SDK Path*.
   Godot creates a debug keystore for you automatically.
4. **Project > Export > Add... > Android**. Recommended settings:
   - *Architectures*: `arm64-v8a` (also tick `armeabi-v7a` for older phones)
   - *Screen > Orientation* follows the project setting (sensor landscape)
   - *Package > Unique Name*: e.g. `com.yourname.helixprotocol`
5. Plug in a phone with USB debugging enabled and click the **Remote Debug / one-click deploy**
   icon in the editor toolbar, or click **Export Project** to get an `.apk`.

This repo already includes an Android preset (`export_presets.cfg`). From the command line:

```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=~/.local/share/godot/keystores/helix-release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=helix
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...   # see helix-release.txt next to the keystore
godot --headless --export-release "Android" build/HelixProtocol.apk
```

For a Play Store release, export an `.aab` with your own release keystore.

## Building for iOS

You need a Mac with Xcode. Use **Project > Export > Add... > iOS**, set your Apple Team ID
and bundle identifier, export the Xcode project, then build and run it from Xcode.

## Project layout

```
project.godot          engine config (GL Compatibility renderer, landscape, 0.75 render scale)
scenes/main.tscn       entry scene, just runs scripts/main.gd
scripts/
  g.gd                 autoload: shared state, settings
  main.gd              menus, pause, options, game flow, explosions
  levels.gd            level definitions (maps, clutter, checkpoints, spawners)
  level.gd             ASCII map -> meshes + baked vertex lighting + collision + pathfinding
  spawner.gd           sandbox spawner consoles
  mutations.gd         Helix mutation definitions + offer rolling
  helix_station.gd     Helix Sequencer tank
  tex_gen.gd           procedural pixel textures and box/cylinder meshes
  sfx.gd               procedural sound synthesis + voice pools
  player.gd            movement, weapons, viewmodel
  enemy.gd             Warden and Husk AI
  prop.gd              physics props (crates, barrels, furniture, junk) + impact damage
  ragdoll.gd           jointed ragdolls built from enemy models (+ ragdoll_part.gd)
  grenade.gd, door.gd, pickup.gd, fx.gd
  ui.gd                Helix OS: pixel font, palette, frames, icons, button styles
  lighting.gd          real-time lights: lamps, sun, shadows budget, flicker, beacons, flashes
  hud.gd, touch_controls.gd
```

### Editing the level

Each level's map lives in `Levels.DEFS` in `scripts/levels.gd` as ASCII art (one character per
2.5 m cell). The legend is at the top of that file. You can add a light (`L`), drop in
enemies (`w`, `h`), props (`c`, `b`) or pickups (`+ * a G S`), or carve new rooms with
`.` (indoor) or `,` (open sky). Lighting is re-baked each time the level loads.

### Tests

```
godot --headless res://tests/smoke.tscn          # plays through: move, shoot, explode, die, reach exit
godot --headless res://tests/touch.tscn          # injects real multi-touch events: stick, look, fire
godot --headless res://tests/physics.tscn        # props settle, tether grab/carry/launch, impact kills, ragdolls
godot --headless res://tests/saw.tscn            # sawblades, dismemberment, crawling/disarmed enemies, wall embedding
godot --headless res://tests/sandbox.tscn        # level select, spawner consoles, spawn menu, sandbox toggles
godot --headless res://tests/helix.tscn          # inventory/swap, gene samples, sequencer, every mutation
godot --headless res://tests/lighting.tscn       # lighting modes, rooms (no leaks), shadow budget, flashlight, flashes
godot --resolution 1600x720 res://tests/light_shots.tscn -- /tmp/shots dynamic   # lighting screenshots + draw-call cost
xvfb-run godot --rendering-driver opengl3 res://tests/closeup.tscn -- /tmp/shots # viewmodel / pickup close-ups
xvfb-run godot --rendering-driver opengl3 res://tests/shots.tscn -- /tmp/shots   # screenshots
```

### Performance knobs

- *Options > Render Scale* (default 0.75) is the single biggest win on weaker phones.
- *Options > Lighting*: `CLASSIC (BAKED)` has no lamp lights at all (only short flashes and
  the flashlight). Each shadowed light makes the Compatibility renderer draw everything it
  touches again, so `DYNAMIC` keeps shadows to the nearest lamp.
- Lights are limited to their room through render layers (`light_cull_mask`). Directional
  lights ignore cull masks in the Compatibility renderer, so the sun is a far spotlight.
- Enemies are merged into a few meshes per body part (one draw each), with the original
  boxes kept as invisible proxies for ragdolls and dismemberment.
