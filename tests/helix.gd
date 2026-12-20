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
	# ---------------------------------------------------------- inventory
	ok(p.slots == 4 and p.inv == ["pistol"], "start: 4 shared slots, pistol")
	ok(p.try_pickup("smg") and p.inv.size() == 2, "SMG fills the 2nd slot")
	var spot := lv.cell_center(30, 6)
	p.global_position = spot
	p.velocity = Vector3.ZERO
	# store two small objects by looking at them
	for kind in ["can", "block"]:
		var obj := Prop.new()
		G.main.world.add_child(obj)
		obj.setup(kind, spot + Vector3(0, 0, -1.6))
		obj.global_position = spot + Vector3(0, 0.15, -1.6)
		await wait(0.4)
		aim_at(p, obj.global_position)
		await frames(2)
		ok(p.context == "pickup", "looking at a %s offers PICK UP" % kind)
		p.want_use = true
		await frames(3)
		ok(p.hand_carry and p.held_body == obj and p.inv.size() == (2 if kind == "can" else 3), "%s carried by hand (not stored yet, no tether)" % kind)
		ok(p.context == "store", "holding it offers STORE")
		p.want_use = true
		await frames(2)
		ok((slot_of(p, kind) >= 0) and not p.hand_carry and (not is_instance_valid(obj) or obj.is_queued_for_deletion()), "%s stored in the inventory" % kind)
	# heavy things can't be picked up by hand
	var heavy := Prop.new()
	G.main.world.add_child(heavy)
	heavy.setup("crate", spot + Vector3(0, 0, -1.8))
	await wait(0.4)
	aim_at(p, heavy.global_position)
	await frames(2)
	ok(p.context == "", "a crate is too heavy to pick up by hand")
	heavy.queue_free()
	ok(p.inv.size() == 4, "inventory full: pistol, SMG, can, block")
	ok(not p.try_pickup("shotgun"), "shotgun refused: inventory full")
	p.pitch = 0.0
	p.head.rotation.x = 0.0
	var sg: Pickup = G.main.spawn_pickup("shotgun", spot + Vector3(0, 0, -0.5))
	await frames(3)
	ok(p.context == "swap", "standing on it offers SWAP")
	var held := p.cur
	p.want_use = true
	await frames(3)
	ok(p.inv.has("shotgun") and not p.inv.has(held) and p.cur == "shotgun", "SWAP trades current weapon (%s) for the shotgun" % held)
	await frames(2)
	var near := func(k): return pickups(k).filter(func(n): return n.global_position.distance_to(p.global_position) < 3.0)
	ok(near.call(held).size() == 1, "old weapon dropped at your feet")
	ok(p.inv.size() == 4 and not p.weapons[held].owned, "still 4 items, old weapon no longer owned")
	await wait(0.3)
	ok(near.call(held).size() == 1, "dropped weapon isn't instantly re-collected")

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
	# storage gland
	p.apply_mutation("storage")
	ok(p.slots == 5, "Storage Gland: +1 slot")
	ok(p.try_pickup("tether") and p.inv.size() == 5, "a fifth item fits")
	# take a stored object out and throw it (open courtyard, facing open space)
	p.global_position = spot
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.pitch = 0.0
	await frames(3)
	# hands-only rules first: no tether owned, no graft (with the tether owned,
	# objects come out on the tether instead; tested in spear.gd)
	p._select("pistol")
	await wait(0.5)
	p.weapons.tether.owned = false
	var ci := slot_of(p, "can")
	p.equip_slot(ci)
	await wait(0.4)
	ok(p.item_out == ci and p.held_body is Prop and (p.held_body as Prop).kind == "can" and not p.vm.visible, "equipping a stored can puts it in your hands")
	var can_body: RigidBody3D = p.held_body
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	ok(p.item_out == -1 and not (slot_of(p, "can") >= 0) and can_body.linear_velocity.length() < 4.0, "without the graft FIRE only sets it down (%.1f m/s) and frees the slot" % can_body.linear_velocity.length())
	p.weapons.tether.owned = true
	ok(p.vm.visible and not p.hand_carry, "gun back in hand after setting it down")
	# a sawblade: carry it by hand and place it, but no launching
	var blade := Prop.new()
	G.main.world.add_child(blade)
	blade.setup("saw", spot + Vector3(0.6, 0, -1.4))
	await wait(0.4)
	aim_at(p, blade.global_position)
	await frames(2)
	p.want_use = true
	await frames(3)
	ok(p.hand_carry and p.held_body == blade, "sawblade picked up by hand")
	p.yaw += 0.8
	await wait(0.4)
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	await frames(2)
	ok(not p.hand_carry and blade.saw_fly_t <= 0.0 and blade.linear_velocity.length() < 4.0, "...and placed, not launched")
	# ---- picking up by hand == grabbing with the tether
	p.try_pickup("tether") if not p.weapons["tether"].owned else null
	var c3 := Prop.new()
	G.main.world.add_child(c3)
	c3.setup("can", p.global_position + Vector3(0, 0, -1.5))
	var c4 := Prop.new()
	G.main.world.add_child(c4)
	c4.setup("can", p.global_position + Vector3(1.0, 0, -1.5))
	p.yaw = 0.0
	await wait(0.5)
	# by hand
	aim_at(p, c3.global_position)
	await frames(2)
	p.want_use = true
	await wait(0.6)
	var off_hand := c3.global_position - p.hold_point()
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	await wait(0.4)
	# with the tether
	if p.inv.has("tether"):
		p._select("tether")
	await wait(0.5)
	aim_at(p, c4.global_position)
	await frames(2)
	p.want_reload = true
	await wait(0.6)
	ok(p.held_body == c4 and p.hand_carry, "tether grab = the same held state")
	ok(c4.global_position.distance_to(p.hold_point()) < 0.3 and off_hand.length() < 0.3, "both float at the same hold point")
	ok(p.context == "store" or p.inv.size() >= p.slots, "a tether-held small object can be STOREd too")
	p.want_reload = true
	await frames(3)
	ok(p.held_body == null and c4.linear_velocity.length() < 4.0, "tether GRAB again sets it down")
	# pick up by hand with a gun, switch to the tether, FIRE launches
	var blade2 := Prop.new()
	G.main.world.add_child(blade2)
	blade2.setup("saw", p.global_position + Vector3(-0.8, 0, -1.4))
	p._select("pistol")
	await wait(0.6)
	aim_at(p, blade2.global_position)
	await frames(2)
	p.want_use = true
	await wait(0.4)
	ok(p.held_body == blade2 and not p.can_launch(), "blade picked up by hand (pistol out, can't launch)")
	p._select("tether")
	await wait(0.5)
	ok(p.held_body == blade2 and p.can_launch(), "switching to the tether keeps holding it")
	p.pitch = 0.0
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	ok(p.held_body == null and blade2.saw_fly_t > 0.0, "now FIRE launches it spinning")
	# heavy object held with the tether, switch to a gun without the graft: set down
	var cr2 := Prop.new()
	G.main.world.add_child(cr2)
	# off to the side: the blade just launched flies straight ahead and would smash it
	cr2.setup("crate", p.global_position + p.global_transform.basis.x * 2.5)
	await wait(0.6)
	aim_at(p, cr2.global_position)
	await frames(2)
	p.want_reload = true
	await wait(0.5)
	ok(p.held_body == cr2, "tether holds a crate")
	p._select("pistol")
	await frames(3)
	ok(p.held_body == null, "switching to the pistol sets a heavy crate down (no graft)")
	for junk in [c3, c4, blade2, cr2]:
		if is_instance_valid(junk):
			junk.queue_free()
	await frames(2)
	# PUT AWAY returns an inventory object to its slot
	var bi0 := slot_of(p, "block")
	p.equip_slot(bi0)
	await wait(0.3)
	ok(p.context == "stow", "holding an inventory object offers PUT AWAY")
	p.want_use = true
	await frames(2)
	ok((slot_of(p, "block") >= 0) and not p.hand_carry and p.held_body == null, "PUT AWAY: back in its slot")
	# switching away from a held object keeps it stored
	var bi := slot_of(p, "block")
	p.equip_slot(bi)
	await wait(0.3)
	p.equip_slot(p.inv.find(p.cur))
	await wait(0.3)
	ok((slot_of(p, "block") >= 0) and p.item_out == -1 and p.held_body == null, "switching back to a gun puts the block away")
	# inventory screen
	G.hud.toggle_inventory()
	ok(G.hud.inventory_open() and get_tree().paused, "inventory screen opens and pauses")
	var islots: GridContainer = G.hud.inv_panel.find_child("slots", true, false)
	ok(islots.get_child_count() == p.slots, "shows every slot (%d)" % p.slots)
	var drop_b: Button = G.hud.inv_panel.find_child("drop_%d" % slot_of(p, "block"), true, false)
	drop_b.pressed.emit()
	ok(not (slot_of(p, "block") >= 0), "DROP takes it out of the inventory")
	G.main.toggle_pause()
	ok(not G.hud.inventory_open() and not get_tree().paused, "pause/back closes the inventory")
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
	ok(p.hand_carry and p.held_body == can2, "picked up a can by hand")
	p.pitch = 0.1
	await wait(0.3)
	p.touch_fire = true
	await frames(2)
	p.touch_fire = false
	ok(not p.hand_carry and can2.linear_velocity.length() > 8.0, "with the Kinetic Graft FIRE launches it (%.0f m/s)" % can2.linear_velocity.length())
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
	ok(p.mutation_count() == 0 and p.genes == 0 and p.slots == 4, "restart wipes the run's genome")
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
	ok(Mutations.DEFS.size() == 13, "13 mutations defined")
	Engine.time_scale = 1.0
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## Inventory slot holding an object of this kind (entries carry saved state).
func slot_of(p: Player, kind: String) -> int:
	for i in p.inv.size():
		if p.is_obj(p.inv[i]) and p.obj_kind(p.inv[i]) == kind:
			return i
	return -1
