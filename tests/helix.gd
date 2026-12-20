extends Node
## Inventory + Helix mutations: godot --headless res://tests/helix.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func aim_at(p: Player, target: Vector3) -> void:
	var d := target - p.cam.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch

func pickups(kind: String) -> Array:
	return get_tree().get_nodes_in_group("pickups").filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion() and n.kind == kind)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch1")
	await wait(0.4)
	var p: Player = G.player
	var lv: Level = G.level
	for e in G.enemies:
		e.set_physics_process(false)
	# ------------------------------------------- weapons + hands (no tether)
	ok(p.owned_weapons() == ["pistol"] and p.orbit_cap == 3 and not p.tether_owned(), "start: pistol, orbit capacity 3, no tether")
	ok(p.try_pickup("smg") and p.owned_weapons() == ["pistol", "smg"], "SMG joins the weapon bar")
	ok(p.try_pickup("shotgun") and p.owned_weapons().size() == 3, "weapons never need a free slot")
	var spot := lv.cell_center(30, 6)
	p.global_position = spot
	p.velocity = Vector3.ZERO
	var obj := Prop.new()
	G.main.world.add_child(obj)
	obj.setup("can", spot + Vector3(0, 0, -1.6))
	obj.global_position = spot + Vector3(0, 0.15, -1.6)
	await wait(0.4)
	aim_at(p, obj.global_position)
	await frames(2)
	ok(p.context == "pickup", "without the tether a small object offers PICK UP")
	p.want_use = true
	await frames(3)
	ok(p.hand_carry and p.held_body == obj and not p.vm.visible, "carried by hand (gun lowered)")
	ok(p.context == "putdown", "holding it offers PUT DOWN")
	p.want_use = true
	await frames(3)
	ok(p.held_body == null and not p.hand_carry and p.vm.visible, "PUT DOWN: hands free, gun back")
	obj.queue_free()
	# heavy things can't be picked up by hand
	var heavy := Prop.new()
	G.main.world.add_child(heavy)
	heavy.setup("crate", spot + Vector3(0, 0, -1.8))
	await wait(0.4)
	aim_at(p, heavy.global_position)
	await frames(2)
	ok(p.context == "", "a crate is too heavy to pick up by hand")
	heavy.queue_free()
	p.pitch = 0.0
	p.head.rotation.x = 0.0

	# ------------------------------------------------------- genes + station
	ok(p.genes == 0, "no gene samples yet")
	var w: Enemy = G.enemies[0]
	w.take_damage(999.0, w.global_position + Vector3(0, 1, 0), Vector3.FORWARD)
	await frames(2)
	ok(pickups("gene").size() >= 8, "enemies drop gene samples (%d genes in level)" % pickups("gene").size())
	ok(p.try_pickup("gene") and p.genes == 1, "collecting a sample")
	var stations := get_tree().get_nodes_in_group("helix_station")
	ok(stations.size() == 4, "chapter 1 has 4 Helix stations")
	var st: HelixStation = stations[0]
	p.global_position = st.global_position + Vector3(0, 0.05, 1.6)
	p.velocity = Vector3.ZERO
	await frames(3)
	ok(p.context == "helix", "standing at a station offers SEQUENCE")
	p.want_use = true
	await frames(3)
	ok(G.hud.helix_open() and get_tree().paused, "sequencer opens and pauses")
	var offers: Array = st.get_offers(p.mutations)
	ok(offers.size() == 3, "station offers 3 mutations %s" % str(offers))
	ok(not G.hud.buy_mutation(offers[0]), "can't afford with 1 sample (cost %d)" % Mutations.cost(0))
	p.genes = 20
	G.hud._build_helix()
	var first: String = offers[0]
	ok(G.hud.buy_mutation(first) and p.has_mut(first) and p.genes == 20 - Mutations.cost(0), "bought %s for %d" % [first, Mutations.cost(0)])
	ok(st.price(p.mutation_count()) == Mutations.cost(1), "next edit costs more (%d)" % st.price(p.mutation_count()))
	# (stackable ones like the Storage Gland stay on offer until maxed)
	var maxed: bool = int(p.mutations.get(first, 0)) >= int(Mutations.DEFS[first].stack)
	ok(st.get_offers(p.mutations).has(first) != maxed, "bought mutation leaves the offer list once maxed (%s)" % first)
	G.main.toggle_pause()   # back / pause closes the sequencer
	ok(not G.hud.helix_open() and not get_tree().paused, "pause/back closes the sequencer")

	# --------------------------------------------------- each mutation works
	p.mutations.clear()
	p._apply_stats()
	# storage gland: one more object in the orbit
	p.apply_mutation("storage")
	ok(p.orbit_cap == 4, "Storage Gland: orbit holds 4")
	ok(p.try_pickup("tether") and p.cur == "tether", "the Kinetic Tether")
	p.global_position = spot
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.pitch = 0.0
	await frames(3)
	# ---------------------------------------------------------- the orbit
	var things: Array = []
	for k in 5:
		var pr := Prop.new()
		G.main.world.add_child(pr)
		pr.setup(["can", "block", "pipe", "cardboard", "can"][k], spot + Vector3(-2.0 + k * 1.0, 0, -2.0))
		things.append(pr)
	await wait(0.6)
	# GRAB takes things into the front; the previous one moves into the orbit
	for k in 4:
		aim_at(p, things[k].global_position)
		await frames(2)
		p.want_reload = true
		await wait(0.25)
	ok(p.held_body == things[3] and p.orbit.size() == 3 and p.held_count() == 4, "GRAB x4: one in front, three orbiting (%d/%d)" % [p.held_count(), p.orbit_cap])
	aim_at(p, things[4].global_position)
	await frames(2)
	p.want_reload = true
	await wait(0.2)
	ok(p.held_count() == 4 and not things[4].held, "a fifth is refused: ORBIT FULL")
	await wait(0.6)
	var far := 0.0
	for b in p.orbit:
		far = maxf(far, (b as Node3D).global_position.distance_to(p.global_position + Vector3(0, 1.15, 0)))
	ok(far < 2.2, "orbiting objects stay close around you (%.2f m)" % far)
	var fwd := -p.global_transform.basis.z
	var in_front := 0
	for b in p.orbit:
		if ((b as Node3D).global_position - p.global_position).dot(fwd) > 0.6:
			in_front += 1
	ok(in_front == 0, "...and never across your view")
	# cycling brings the next one to the front
	var was_front := p.held_body
	var next = p.orbit[0]
	p.wheel_dir = 1
	await frames(2)
	ok(p.held_body == next and p.orbit.has(was_front), "wheel: the next orbiting object comes to the front")
	p.wheel_dir = -1
	await frames(2)
	ok(p.held_body == was_front, "wheel the other way brings it back")
	# FIRE launches the front one, the next moves up
	p.pitch = 0.05
	var launched := p.held_body
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	await frames(1)
	var lsp := launched.linear_velocity.length() if is_instance_valid(launched) else 99.0
	await wait(0.3)
	ok(lsp > 10.0, "FIRE launches the front object (%.0f m/s)" % lsp)
	ok(p.held_body != null and p.held_count() == 3, "...and the next one moves up (%d left)" % p.held_count())
	# switching to a gun keeps the orbit; E pulls small things in with a gun out
	p._select("pistol")
	await wait(0.5)
	ok(p.held_body == null and p.orbit.size() == 3 and p.vm.visible, "with a gun out, everything orbits and the gun is up")
	var blk := Prop.new()
	G.main.world.add_child(blk)
	blk.setup("block", p.global_position - p.global_transform.basis.z * 1.4)
	things.append(blk)
	await wait(0.5)
	aim_at(p, blk.global_position)
	await frames(2)
	ok(p.context == "orbit", "E on a small object: PULL INTO ORBIT")
	p.want_use = true
	await frames(2)
	ok(p.orbit.size() == 4 and blk.held, "pulled in without switching weapons (%d/%d)" % [p.held_count(), p.orbit_cap])
	p._select("tether")
	await wait(0.5)
	ok(p.held_body != null and p.held_count() == 4, "back on the tether, an orbiting object comes to the front")
	# heavy objects: held in front only; switching to a gun sets them down
	p.orbit_release(0)
	await wait(0.3)
	var cr2 := Prop.new()
	G.main.world.add_child(cr2)
	cr2.setup("crate", p.global_position + p.global_transform.basis.x * 2.5)
	await wait(0.6)
	aim_at(p, cr2.global_position)
	await frames(2)
	p.want_reload = true
	await wait(0.4)
	ok(p.held_body == cr2 and not p.orbitable(cr2), "tether holds a crate in front (too heavy to orbit)")
	p._select("pistol")
	await frames(3)
	ok(p.held_body == null and not cr2.held, "switching to a gun sets the crate down")
	# inventory screen: weapons + orbit, RELEASE
	G.hud.toggle_inventory()
	ok(G.hud.inventory_open() and get_tree().paused, "inventory screen opens and pauses")
	var og: GridContainer = G.hud.inv_panel.find_child("orbit", true, false)
	ok(og != null and og.get_child_count() == p.orbit_cap, "shows the orbit (%d places)" % p.orbit_cap)
	var n0 := p.held_count()
	var rel: Button = G.hud.inv_panel.find_child("release_0", true, false)
	rel.pressed.emit()
	ok(p.held_count() == n0 - 1, "RELEASE lets one go")
	G.main.toggle_pause()
	ok(not G.hud.inventory_open() and not get_tree().paused, "pause/back closes the inventory")
	# checkpoint state rebuilds the orbit
	var st0 := p.capture_state()
	ok((st0.orbit as Array).size() == p.held_count(), "checkpoints remember the orbit (%s)" % str(st0.orbit))
	p.release_all()
	await wait(0.2)
	for junk in things + [cr2]:
		if is_instance_valid(junk):
			junk.queue_free()
	await frames(2)
	# double jump
	p.global_position = spot
	p.velocity = Vector3.ZERO
	await frames(10)
	p.want_jump = true
	await frames(12)
	p.want_jump = true
	await frames(1)
	var vy_no_mut := p.velocity.y
	await wait(1.0)
	p.apply_mutation("double_jump")
	p.want_jump = true
	await frames(12)
	var vy_before := p.velocity.y
	p.want_jump = true
	await frames(1)
	ok(vy_no_mut < 4.0 and p.velocity.y > vy_before + 1.5, "Spring Tendons: mid-air jump (vy %.1f -> %.1f)" % [vy_before, p.velocity.y])
	await wait(1.2)
	# high jump
	var peak0 := 0.0
	p.want_jump = true
	for i in 50:
		await get_tree().physics_frame
		peak0 = maxf(peak0, p.global_position.y)
	await wait(0.6)
	p.mutations.erase("double_jump")
	p.apply_mutation("high_jump")
	var peak1 := 0.0
	p.want_jump = true
	for i in 60:
		await get_tree().physics_frame
		peak1 = maxf(peak1, p.global_position.y)
	ok(peak1 > peak0 * 1.6, "Hollow Bones: much higher jump (%.2f m -> %.2f m)" % [peak0, peak1])
	await wait(0.8)
	# kinetic graft: grab with a gun in hand, launch
	p._select("pistol")
	await wait(0.5)
	p.apply_mutation("graft")
	var crate := Prop.new()
	G.main.world.add_child(crate)
	crate.setup("crate", spot + Vector3(0, 0, -3))
	await wait(0.5)
	aim_at(p, crate.global_position)
	await frames(1)
	p.want_ability = "graft"
	await wait(0.5)
	ok(p.held_body == crate and p.cur == "pistol", "Kinetic Graft: carrying a crate while holding the pistol")
	p._select("smg") if p.weapons["smg"].owned else p._select("tether")
	await wait(0.4)
	ok(p.held_body == crate, "switching weapons keeps the graft hold")
	p.want_ability = "graft"
	await frames(3)
	ok(p.held_body == null and crate.linear_velocity.length() > 10.0, "graft launches it (%.0f m/s)" % crate.linear_velocity.length())
	# with the graft, a small object carried by hand is launched by FIRE
	var can2 := Prop.new()
	G.main.world.add_child(can2)
	# behind you: the crate just launched forward may bounce back, and a fast
	# hit bursts a paint can
	can2.setup("can", p.global_position + Vector3(0, 0, 1.4))
	p.yaw = PI
	await wait(0.5)
	aim_at(p, can2.global_position)
	await frames(2)
	p.want_use = true
	await frames(3)
	ok(not p.hand_carry and p.held_body == can2, "E pulls the can in; with the graft it's held in front")
	p.pitch = 0.1
	await wait(0.3)
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	ok(p.held_body != can2 and can2.linear_velocity.length() > 8.0, "with the Kinetic Graft FIRE launches it (%.0f m/s)" % can2.linear_velocity.length())
	# ocular lance: pierce two wardens in a line
	p.apply_mutation("lance")
	var wa: Enemy = null
	var wb: Enemy = null
	for e in G.enemies:
		if e.alive and e.kind == "warden":
			if wa == null:
				wa = e
			elif wb == null:
				wb = e
	p.global_position = spot + Vector3(4, 0, 0)
	p.velocity = Vector3.ZERO
	wa.global_position = p.global_position + Vector3(0, 0, -5)
	wb.global_position = p.global_position + Vector3(0, 0, -9)
	await frames(2)
	aim_at(p, wa.global_position + Vector3(0, 1.2, 0))
	await frames(1)
	p.want_ability = "lance"
	await frames(3)
	ok(p.lance_armed and wa.alive, "LANCE button arms it (nothing fired yet)")
	p.touch_fire = true
	await frames(3)
	p.touch_fire = false
	ok(not p.lance_armed and not wa.alive and not wb.alive, "FIRE releases it: pierces and kills two wardens in a line")
	ok(p.ability_cd.lance > 7.0, "lance on cooldown")
	p.want_ability = "lance"
	await frames(2)
	ok(not p.lance_armed, "can't arm it again while recharging")
	# reflex overclock
	p.apply_mutation("slow")
	p.want_ability = "slow"
	await frames(2)
	ok(Engine.time_scale <= 0.21, "Reflex Overclock slows the world to x%.2f" % Engine.time_scale)
	var t0 := Time.get_ticks_msec()
	while Engine.time_scale < 1.0 and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	var real := (Time.get_ticks_msec() - t0) / 1000.0
	ok(Engine.time_scale == 1.0 and real > 6.0 and real < 8.5, "time returns to normal after ~7 real seconds (%.1f s)" % real)
	# second heart
	p.apply_mutation("second_heart")
	p.health = 30.0
	p.armor = 0.0
	p.take_damage(80.0, p.global_position)
	ok(p.alive and p.health == 40.0, "Second Heart: survive a lethal hit on 40")
	p.take_damage(80.0, p.global_position)
	ok(not p.alive, "...but only once")
	await wait(0.3)
	G.main.respawn()
	await wait(0.4)
	p = G.player
	ok(p.has_mut("storage") or p.mutation_count() == 0, "respawn restores the checkpoint genome")

	# fresh run for the remaining passives
	G.main.start_game("ch1")
	await wait(0.4)
	p = G.player
	for e in G.enemies:
		e.set_physics_process(false)
	ok(p.mutation_count() == 0 and p.genes == 0 and p.orbit_cap == 3, "restart wipes the run's genome")
	# regen
	p.apply_mutation("regen")
	p.health = 20.0
	p.calm_t = 0.0
	await wait(5.5)
	ok(p.health > 25.0 and p.health <= 60.0, "Regenerative Tissue heals out of combat (%.0f)" % p.health)
	# chitin
	p.apply_mutation("chitin")
	p.armor = 0.0
	p.health = 100.0
	p.take_damage(50.0, p.global_position)
	ok(is_equal_approx(p.health, 60.0), "Chitin Plating: 20%% less damage (took %.0f of 50)" % (100.0 - p.health))
	p.armor = 140.0
	ok(p.try_pickup("armor") and p.armor == 150.0, "Chitin: suit charge cap 150")
	# toxic blood
	p.apply_mutation("toxic")
	p.health = 100.0
	var hk: Enemy = null
	for e in G.enemies:
		if e.alive and e.kind == "husk":
			hk = e
			break
	hk.set_physics_process(true)
	hk.global_position = p.global_position + Vector3(0, 0, -1.3)
	hk.alert()
	var hk_hp := hk.hp
	await wait(2.5)
	ok(p.health < 100.0 and (hk.hp < hk_hp or not hk.alive), "Toxic Blood: the husk's bite poisons it (husk hp %d -> %d)" % [hk_hp, hk.hp])
	hk.set_physics_process(false)
	# echo sense + pheromone just need to be wired
	p.apply_mutation("echo")
	ok(p.has_mut("echo"), "Echo Sense active")
	p.apply_mutation("pheromone")
	var w2: Enemy = null
	for e in G.enemies:
		if e.alive and e.kind == "warden" and not e.alerted:
			w2 = e
			break
	w2.set_physics_process(true)
	w2.model.rotation.y = 0.0
	p.global_position = w2.global_position + Vector3(0, 0, -5)
	p.velocity = Vector3.ZERO
	await wait(1.0)
	ok(not w2.alerted, "Pheromone Mask: a warden 5 m away doesn't notice you")
	ok(Mutations.DEFS.size() == 18, "18 mutations defined")
	Engine.time_scale = 1.0
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)

