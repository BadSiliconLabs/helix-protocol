# Helix Protocol: TODO

Working list, newest requests first. `[x]` done (in the next release unless noted), `[~]` in progress, `[ ]` not started.

## Next
- [ ] **More levels** (each with its own materials and mood)
- [ ] Debug overlay in ghost mode: each enemy's goal / plan / state / traits above its head
- [ ] Smart objects: soldiers flip desks for cover, use doors deliberately
- [ ] Update the older test suites for the v2.4 / v2.5 changes (tether-first loadout, orbit, no aim pull): smoke, desktop, spear, touch, physics, saw, sandbox, lighting
- [ ] Visual pass on new poses (crouch, writhing, dragging, pinned) in screenshots
- [ ] Play-test on a device (not possible from here)

## Done (v3.0)
- [x] **Chapter 4 "Harbor"** (story chapter): survivor camp, flooded offices, service tunnels, a Husk-nest pump station, an outdoor park, a freight lift
  - [x] Story engine: triggers (areas, flags, dead groups, items, NPC distance), actions (dialogue, radio, quests, spawns, doors, collapses, explosions, countdowns, checkpoints, waypoints, data logs, ending)
  - [x] NPCs: talk (USE), follow, walk places, step aside, catch up when left behind, armed ones fight; can't be killed (they complain when shot)
  - [x] Quests: main line + 2 side quests (rescue Pell, medical supplies) with rewards; quest log, objective marker with distance
  - [x] Special tools in the secondary slot (you drop your gun for them): Arc Cutter (welds); breach charges (props you throw with the tether, they stick) + remote detonator (arm / disarm / detonate several)
  - [x] Power-cell puzzle (tether the cell out of its cradle, carry it home, drop it in the generator)
  - [x] 5 data logs, scripted events, a 90-second siege, an ending with a reveal
- [x] Terrain: rolling outdoor ground (heightfield with smooth normals, collision, navigation), woods (broadleaf + pines), boulders, rock cliffs
- [x] HD look: CC0 photo-scanned PBR materials (ambientCG) with normal + roughness maps and "bumped" baked light, smooth filtering
- [x] Source-style UI: vector font, rounded translucent panels, HEALTH / SUIT / AMMO readouts, text weapon slots, smooth round touch buttons
- [x] Debug / UX pass: quest-race fix (finishing a step before it was announced), long text wraps, long messages shrink to fit, skip dialogue, stuck NPCs shove furniture, no gap above the cracked wall
- [x] Tests: tests/harbor_play (whole chapter, side quests, tools), tests/ui_shots

## Next
- [ ] Epilogue / new game plus
- [ ] Wardens' other gear (shields, Hunter plates on the body) as modelled meshes
- [ ] Device play-test

## Done (v3.24)
- [x] Windows (1- and 2-cell walls) and skylights with light shafts + baked daylight
- [x] Chapter 1 redrawn with corridors, lobby, wings (pilot for the other chapters)

## Next (levels)
- [ ] Redraw chapters 2-7 the same way (corridors, varied rooms), keeping story triggers

## Done (v3.23)
- [x] Level design language: two-tone walls + trim, accent light strips, door frames + chevrons, floor walkway paint, ceiling grid, room-code signs, hall columns

## Done (v3.22)
- [x] Picture quality: full-res default, MSAA option, anisotropic 16x/4x, smooth vignette, lamp pools, exposure

## Done (v3.21)
- [x] Poly Haven models for props, pickups, pistol, rifle (scripts/poly_models.gd; tests/poly_gallery, tests/weapon_shots)
- [x] LONGBOW scoped rifle: scope zoom, overlay, touch SCOPE button (tests/rifle_test)

## Done (v3.20)
- [x] Kill House challenge level (clear_all) (tests/killhouse_test, tests/killhouse_shots)
- [x] Batched persistent crater decals (600) with grit puffs
- [x] HUD minimap + clock + hostiles left; laser sight; procedural cloud sky per level; sand material

## Done (v3.19)
- [x] Rendering pass: macro noise, caustics, Fresnel rim, leaf SSS, ground AO near structures, enemy contact shadows, soft shadows, per-level haze, ACES tone mapping

## Done (v3.18)
- [x] Gas canister (rocket + explode) and shock cell (chain lightning, stun, recharge) (tests/special_throwables, tests/toy_shots)
- [x] Pipes, saws, canisters, shock cells on the island; canisters + shock cells in every chapter's clutter
- [x] Island: sea level below inland hollows; indoor floors on smooth hills not raised twice (tests/island_audit)

## Done (v3.17)
- [x] Island supply drops (scripts/supply_drop.gd): parachute, flare smoke, map marker, loot, contest squads (tests/island_test, tests/drop_shots)
- [x] Enemy distance LOD (1/3 animation rate, no shadows past 35 m)
- [x] Enemy goto goal (roaming patrols and drop squads walk to their destination)

## Done (v3.16)
- [x] Performance: batched structure meshes, bigger chunks on big maps, prop visibility ranges, island terrain tsub 2, auto resolution, phone shadow defaults; perf_probe / perf_break tests

## Done (v3.15)
- [x] Free-standing turned houses ("house" structures): walls, door, windows, gabled roof, lamp; nav round walls + door links; island village and cabins use them

## Done (v3.14)
- [x] Structures turned off the grid (per touching group, bounded displacement); tests/view_shots helper

## Done (v3.13)
- [x] Level map (M / MAP): height-shaded, landmarks, sequencers, exit, player (scripts/map_view.gd)
- [x] Open world: far enemies sleep / hide; sun shadow area follows the camera

## Done (v3.12.1)
- [x] Smooth hills ("smooth" floor areas on terrain), mixed with terraces

## Done (v3.12)
- [x] Open-world island (scripts/island.gd, scripts/roam_director.gd; tests/island_test, tests/island_shots)
- [x] Floor levels ("heights"), ledges, stairs ("steps" ramps), nav over them (tests/heights_test, tests/heights_shots)
- [x] Elevation in every chapter
- [x] Roofs and wall caps ("roofs"); invisible world edge ("~")
- [x] Faster level build (terrain lattice lighting, local flats, light buckets); terrain collision in its own body (Jolt sub-shape limit)
- [x] Map dressing (Level._dress): corner chamfers with collision, pilasters, baseboards, cornices, ceiling beams, pipe runs, outdoor buttresses
- [x] Rock walls displaced by seamless 3D noise with recomputed normals
- [x] Dead code removed (Ooze fuse / absorb)

## Done (v3.11)
- [x] Shared gel field for all Oozes (clustered SDF volumes), boid flocking brains, walk-through jelly (own collision layer) with slow + burn, burst-and-puddle death (tests/ooze_test, tests/ooze_fx_shots)

## Done (v3.10)
- [x] Coherent sound set: one recording per sound, guns from the Free Firearm Sound Library (CC0)
- [x] Oozes merge (fuse) and bud (split); pseudopod as tapered SDF capsules (no gap) (tests/ooze_test, tests/ooze_fx_shots)
- [x] Mantle out of water onto ledges; level rim around the Upriver lock (tests/water_test)

## Done (v3.9)
- [x] SDF Ooze (scripts/ooze_sdf.gd): raymarched metaballs, depth-correct, LOD steps, option to fall back
- [x] Recorded sounds (sounds/, scripts/sound_bank.gd, tools/build_sound_bank.py): CC0 / CC-BY, credited
- [x] Leg cut topples, arm cut staggers; downed next to a wall: slump sitting against it
- [x] Ragdoll limb cuts take the whole limb along (jointed)
- [x] Crawlers: slower, skitter rhythm, telegraphed pounce
- [x] Accessories (eyes, lenses, teeth, pustules) snapped onto the skinned bodies
- [x] Soft round dust / smoke / droplet particles that fade
- [x] Tests: sever_shots, creature_shots (any kinds), ooze_shots variants

## Done (v3.8)
- [x] Juice: landing impact, shake roll, strafe lean, sprint carry pose, muzzle smoke, enemy hit flash, near-miss crack, explosion shockwave / dust ring / scorch / close flash, material impacts, low-health desaturation, room reverb (tests/juice_test, tests/juice_shots)
- [x] Modelled riot shield on shield troopers; Chapter 5 lift house lit
- [x] Fix: crash when a level ended during a dialogue line
- [x] tests/tour_shots: a screenshot tour of every chapter

## Done (v3.7.3)
- [x] NPCs hold weapons properly: elbows, the modelled SMG on a carry rig, two-hand IK, low ready / aiming (tests/npc_shots)

## Done (v3.7.2)
- [x] Closed character meshes: capped tube ends, shoulder / hip root rings bound to the body, torso / neck overlap into their parent; Husk shoulders brought in (tests/creature_shots: every creature on a flat backdrop)

## Done (v3.7.1)
- [x] Level select scrolls on short / phone screens (touch drag, scrollbar, wheel); a drag never starts a level (tests/levels_scroll)

## Done (v3.7)
- [x] Chapter 7 "The Spire": plaza assault, the storm canal (swim under the floodwall), the atrium decks, the Helix Core (pull three cells), H-3 Prime, the ending (tests/spire_play)
- [x] Model kit (scripts/mk.gd): extruded profiles with chamfers and worn edges, lathes, tubes, vertex-colour paint, photo grain + normal maps
- [x] Weapons modelled (scripts/gun_models.gd): P-9, Kestrel SMG, Breacher, Kinetic Tether, Arc Cutter, Remote Detonator; modelled gloves and sleeves; the Wardens' carbine
- [x] Props and pickups modelled (scripts/prop_models.gd) (tests/gallery_shots)
- [x] Sky dome no longer hides geometry beyond 60 m

## Done (v3.6)
- [x] Trees rebuilt: procedural branching trunks with root flare, leaf-card crowns with rounded normals and inner shadow, denser pines (folded boughs, no cone core), per-tree tint; undergrowth (grass, ferns, bushes, reeds, logs, stumps) (tests/tree_shots)
- [x] Water: river carved into the terrain, basins, swimming / diving / wading, air and drowning, underwater fog, buoyancy and current for props and bodies, splashes, Oozes dissolve (tests/water_test)
- [x] Chapter 6 "Upriver": the beached ferry, the riverside road, the flooded lock dive, the bridge post (power it or swim), the south bank, Kestrel Mill, Brandt, the assault and a second Hunter (tests/upriver_play)
- [x] The Chapter 4 cistern is flooded (shallow water)

## Done (v3.5)
- [x] Chapter 5 "The Surface": rail yard, street, park, checkpoint, dock; Okafor and Rook follow you; two ways through the checkpoint; a dock holdout; the ending on the ferry (tests/surface_play)
- [x] The Hunter (boss): three armour plates only the tether can tear off, relentless tracking, taunts, a boss bar; a scripted first sighting
- [x] Ooze Spitter (acid globs, burning pools) and Armoured Ooze (crystal shell cracked only by heavy hits / blasts) (tests/hunter_test)
- [x] The tether rips shields / armour plates before grabbing loose props in the same beam
- [x] Oozes see past what they have swallowed

## Done (v3.4)
- [x] The Cistern (Harbor): an Ooze colony with a big Ooze, a side quest, a lore log (the Oozes are Helix subjects 1-6)
- [x] Vaulting: nav links over one-cell low blocks; enemies hop over waist-high cover (tests/vault_test)
- [x] Fingers (soldiers' gloves, survivors' hands), survivors' mouths move when they talk
- [x] Armlet inventory: orbit cards sized to fit

## Done (v3.3)
- [x] **The Ooze** (third faction): flowing jelly with a brain core (tests/ooze_test)
  - [x] Only the core kills it (shots must pass through it); the body regrows; battering it exposes the core
  - [x] Pseudopod lash; engulfs the helpless; eats corpses and grows; big blasts split it
  - [x] Unique interactions: rip the exposed brain out with the tether; swallows thrown things and spits them back (pipes as spears); a blast inside it (swallowed grenade / barrel) kills it; paint dyes it, slows it, leaves coloured tracks
  - [x] Fights Wardens and Husks; in the spawn menu, the arena and Harbor
- [x] Monster redesign: necrotic Husk (peeled skin, bone blade), Brute hulk (red muscle, bone plates, sunken head), Crawler (spiny, dark leathery hide, glowing spots)
- [x] Semi-diegetic inventory: the Helix Armlet wrist computer rises into view, the inventory on its CRT screen
- [x] Stagger on hard hits; death throe (crumple) before the ragdoll on light kills
- [x] Pine trees with needle boughs (tools/make_needles.gd); soldier texture variants

## Done (v3.2)
- [x] Characters as ONE skinned, textured mesh each (SkinnedBody + CharDefs): ring-built bodies with anatomy, a skeleton driven by the animation pivots, smooth joints; painted 512 px atlases (cached in memory and on disk) with baked shading, bevelled plates, straps, buckles, rivets, stitching, grime, faces; photo detail texture on top
- [x] Ragdolls drive the skinned mesh from their bodies; severing collapses the limb on the body and the cut piece carries a static copy
- [x] Survivors: the same approach, plus nose and ears
- [x] Animations: falling over, pinned (struggle / limp), crawling away, getting up, being dragged
- [x] Leaf cards: a branch texture built from CC0 leaves (tools/make_leaves.gd), crossed alpha-tested cards that sway, around a dark core
- [x] Tests: tests/anim2_shots, tests/rag_shots, tests/model_shots

## Done (v3.1)
- [x] New models built from rounded shapes (capsules, ellipsoids, tapered cylinders, organic blobs) on the same bones: Warden (helmet, gas mask with round lenses and filter, vest pouches, pack, antenna, knee pads, boots), Husk (wasted body, ribs, spine, split jaw with teeth, glowing eyes, claws), Brute (hump, spine spurs, swollen arms), Marksman (long round barrel, scope, red lenses), survivors (faces with eyes / brows / nose / ears / mouth, hair, hands, lab coat / vest / collar)
- [x] Viewmodels: round barrels, tubes and sleeves; HD gunmetal / fabric materials
- [x] UI audit at phone / tablet / desktop sizes (tests/ui_audit): HUD hidden behind the pause menu, smooth switch toggles with spacing, compact quest log on touch, chapter title never over full-screen pages, touch labels shrink to fit, no duplicate grenade count

## Done (v2.9)
- [x] Any pipe moving fast enough (11 m/s+), end first, impales: dropped from high up, knocked flying, thrown by a Brute; blasts send nearby pipes flying point first (shrapnel spears); a pipe that only tumbled in needs 14 m/s to stick into concrete
- [x] Brutes pick up downed soldiers (who scream and kick up there) and soldiers' corpses, and throw them at other soldiers (or you): leading the target, only with a clear line; a body that hits someone hurts them and can knock a soldier down; a thrown soldier lands downed (or dead); if he dies up there the Brute throws the corpse
- [x] Fix: a soldier pinned with his back to a wall collapsed into it when the pipe came out: bodies now fall where there's room (and slide off the wall if needed)
- [x] **Arena: Spectator Battle**: start in ghost mode; a soldier outpost (watch platform, sandbags) vs a monster nest across a yard full of pipes, barrels and pillars; monsters hunt, reinforcements arrive for whichever side runs low; spawn menu available
- [x] Tests: tests/throwables (unpin into wall, dropped / flat / blast pipes, brute throws downed soldier and corpse), tests/arena_live

## Done (v2.8)
- [x] **Chapter 3: "The Containment Ring"**: places that let each enemy type show what it can do
  - [x] Observation atrium (9 m tall): a sniper gallery along the wall and a sniper tower, low cover below. *Marksmen*
  - [x] Killhouse: half-walls and pillars in loops so squads can flank, and a shield trooper pushes up the middle. *Wardens, Shield*
  - [x] Crawlspace tunnels (2.6 m ceiling, dead ends, green light): a crawler pack and a husk waiting. *Crawlers*
  - [x] Scrap pit (open air): heavy junk for brutes to throw, containers and a climbable stack with a fire team on top, crawlers in the junk; humans and monsters fight each other here. *Brutes, infighting*
  - [x] Feeding hall (red, brick pillars, a gantry): walls everywhere to pin things to. *Pinning*
  - [x] Two routes through (killhouse + pit, or the tunnels), 3 checkpoints, 2 sequencers, 5 gene samples
  - [x] Tests: tests/ring_shots (nav to every perch + screenshots), tests/ring_live (AI running in each area)

## Done (v2.7.1)
- [x] Fix: pinned enemies getting stuck inside walls: bodies settle against the wall surface (its normal, re-settled for 0.3 s after the spear sticks), the physics engine pushes them out of overlaps, walls take priority over fixtures, a freed body steps to the nearest spot where it fits, dragged bodies never enter walls, pinned bodies never go under the floor; stress test with 12 angles / corners / floor (tests/pin_stress)
- [x] Pinned enemies take damage from other spears and thrown things; a second spear pins another limb; sawing off a pinned limb releases that spear (and frees the body if nothing else holds it); monsters must tear each pinned limb loose; a spear through the body stops them (tests/multipin)
- [x] Fix: "ENEMY AI OFF" froze pinned bodies in mid-air
- [x] Draw distance about doubled for enemies, props, pickups and stations; lighter fog
- [x] Monsters and humans only start fighting each other within ~32 m of the player, so rooms aren't full of corpses when you arrive (started fights continue)

## Done (v2.7)
- [x] **New enemy types** (each also rolls its own personality):
  - [x] Monster *Brute*: 1.45x size, ~260 HP, ploughs through crates, rips props off the floor and hurls them at you, shrugs off the first spear
  - [x] Monster *Crawler*: small, low, fast, pounces, zig-zags when you aim at it; comes in packs
  - [x] Human *Shield* trooper: riot shield stops bullets, pipes and thrown things from the front; pushes in steadily; GRAB with the tether rips the shield away (and you can throw it)
  - [x] Human *Marksman*: long rifle with a red laser that warns you while it aims, heavy single shots (deadly at range), relocates to high ground after two shots
  - [x] All in The Foundry and the sandbox spawn menu

## Done (v2.6)
- [x] **Vertical levels**: per-area ceiling heights, platforms / catwalks with railings and supports, solid blocks with walkable tops, ramps, 3D navigation (enemies path up ramps and along catwalks), baked light respects decks, extra lamps per height, units placed on structures
- [x] New materials: brick, rusted corrugated metal, steel grating, wooden planks, hazard stripes
- [x] **New level: "The Foundry"** (chapter 2): tall foundry hall with catwalks and a furnace, container yard with a climbable container stack and a watchtower, two-storey brick office block with an upper floor, freight lift
- [x] Per-individual personalities (monsters: strength, stalker, hunger, claws, speed, health, skin, silent; humans: bravery, aim, reflexes, toughness, chattiness, grenades)
  - weak monsters stay pinned until prey comes into lunge range; strong ones tear free; the strongest work off a body pin
  - tough humans fight on after losing a limb, keep firing longer when pinned, some pull the pipe out themselves; cowards hug cover, panic when a friend dies, rarely rescue under fire; brave ones flank and rescue
- [x] Fix: a pinned Warden could end up inside the wall and shoot through it
- [x] Fix: the launch trail no longer starts in front of the camera
- [x] Mobile aim assist: no more pulling; optional, off-by-default slowdown only ("AIM SLOWDOWN")
- [x] Debug ghost mode (F2, pause menu, sandbox menu): fly, invisible, intangible, can still shoot and use the tether
- [x] Better enemy animation: knees, real gait (lifting leg bends), bob and lean, turning shuffle, husk lurch / reach / head twitch, hit jerk, kneeling crouch, downed pose
