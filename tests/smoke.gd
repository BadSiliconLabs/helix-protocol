extends Node
## Headless smoke test: godot --headless res://tests/smoke.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func aim_at(p: Player, target: Vector3) -> void:
	var d := target - p.cam.global_position
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	ok(G.main.state == "menu", "menu shown")
	G.main.start_game()
	await wait(0.3)
	var p: Player = G.player
	ok(p != null and p.alive, "player spawned")
	ok(G.enemies.size() == 16, "16 enemies spawned (%d)" % G.enemies.size())
	ok(get_tree().get_nodes_in_group("props").size() > 30, "props spawned")
	var start := p.global_position
	p.touch_move = Vector2(0, -1)
	await wait(1.5)
	p.touch_move = Vector2.ZERO
	ok(p.global_position.distance_to(start) > 3.0, "player moves (%.1f m)" % p.global_position.distance_to(start))
	ok(p.is_on_floor(), "player on floor")
	# teleport next to a warden and shoot it
	var target: Enemy = null
	for e in G.enemies:
		if e.kind == "warden":
			target = e
			break
	p.global_position = target.global_position + Vector3(5, 0, 0)
	p.velocity = Vector3.ZERO
	var t0 := Time.get_ticks_msec()
	p.touch_fire = true
	while target.alive and Time.get_ticks_msec() - t0 < 6000:
		aim_at(p, target.global_position + Vector3(0, 1.2, 0))
		await get_tree().physics_frame
	p.touch_fire = false
	ok(not target.alive, "warden killed by pistol")
	ok(G.kills >= 1, "kill counted")
	ok(p.weapons["pistol"].mag < 15 or p.weapons["pistol"].reserve < 45, "ammo consumed")
	# pickups / weapons
	ok(p.try_pickup("shotgun") and p.cur == "shotgun", "shotgun pickup + auto switch")
	ok(p.try_pickup("smg"), "smg pickup (3rd of 4 slots)")
	p.armor = 0
	ok(p.try_pickup("armor") and p.armor == 25, "armor pickup")
	# shotgun on a husk
	var husk: Enemy = null
	for e in G.enemies:
		if e.kind == "husk" and e.alive:
			husk = e
			break
	await wait(0.5)
	p.global_position = husk.global_position + Vector3(0, 0, 3)
	p.velocity = Vector3.ZERO
	p.health = 100
	p._select("shotgun")
	t0 = Time.get_ticks_msec()
	p.touch_fire = true
	while husk.alive and Time.get_ticks_msec() - t0 < 6000:
		aim_at(p, husk.global_position + Vector3(0, 1.0, 0))
		await get_tree().physics_frame
	p.touch_fire = false
	ok(not husk.alive, "husk killed by shotgun")
	# barrel explosion chain
	var barrel: Prop = null
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.kind == "barrel":
			barrel = pr
			break
	var nb := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.kind == "barrel":
			nb += 1
	barrel.take_damage(50.0, barrel.global_position, Vector3.FORWARD)
	await wait(1.0)
	var nb2 := 0
	for pr in get_tree().get_nodes_in_group("props"):
		if is_instance_valid(pr) and pr.kind == "barrel" and not pr.dead:
			nb2 += 1
	ok(nb2 < nb, "barrel exploded (%d -> %d)" % [nb, nb2])
	# enemy AI: let an alerted warden shoot at the player
	p.health = 100
	p.armor = 0
	var w2: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and e.alive:
			w2 = e
			break
	p.global_position = w2.global_position + Vector3(4, 0, 0)
	w2.alert()
	await wait(4.0)
	ok(p.health < 100, "warden AI damages player (hp %d)" % p.health)
	# hit marker + headshot detection
	var w3: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and e.alive:
			w3 = e
			break
	w3.take_damage(1.0, w3.global_position + Vector3(0, 1.8, 0), Vector3.FORWARD)
	ok(w3.last_hit_head, "headshot detected on helmet hit")
	w3.take_damage(1.0, w3.global_position + Vector3(0, 1.0, 0), Vector3.FORWARD)
	ok(not w3.last_hit_head, "body shot is not a headshot")
	G.hud.hitmarker(false, true)
	ok(G.hud.hm_t > 0.0, "hit marker shows")
	# grenade: throw at a husk and blow it up
	var hk: Enemy = null
	for e in G.enemies:
		if e.kind == "husk" and e.alive:
			hk = e
			break
	p.health = 100
	p.grenades = 1
	p.global_position = hk.global_position + Vector3(0, 0, 7)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.pitch = -0.25
	hk.set_physics_process(false)
	# random clutter in the throw path can deflect the grenade: clear it
	for pr in get_tree().get_nodes_in_group("props"):
		if (pr as Node3D).global_position.distance_to(hk.global_position + Vector3(0, 0, 3.5)) < 5.0:
			pr.queue_free()
	await wait(0.2)
	p.want_throw = true
	await wait(0.1)
	ok(p.grenades == 0, "grenade thrown")
	ok(get_tree().root.find_children("*", "Grenade", true, false).size() == 1, "grenade in world")
	await wait(2.6)
	ok(get_tree().root.find_children("*", "Grenade", true, false).size() == 0, "grenade detonated")
	ok(not hk.alive, "grenade killed husk")
	hk.set_physics_process(true)
	ok(p.try_pickup("grenade") and p.grenades == 2, "grenade pickup gives 2")
	# aim assist slows look and pulls toward a target in front
	G.touch_mode = true
	G.settings.assist = 1.0
	var w4: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and e.alive:
			w4 = e
			break
	w4.set_physics_process(false)
	p.global_position = w4.global_position + Vector3(0, 0, 8)
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame
	aim_at(p, w4.global_position + Vector3(0, 1.25, 0))
	p.yaw += 0.08
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok(p.assist_target == w4, "aim assist acquires target near crosshair")
	var y0 := p.yaw
	p.add_look(Vector2(0.1, 0))
	ok(absf(p.yaw - (y0 - 0.1)) > 0.01, "aim assist friction slows look")
	p.touch_fire = true
	var err0 := absf(wrapf(p.yaw - atan2(-(w4.global_position - p.global_position).x, -(w4.global_position - p.global_position).z), -PI, PI))
	await wait(0.3)
	p.touch_fire = false
	var err1 := absf(wrapf(p.yaw - atan2(-(w4.global_position - p.global_position).x, -(w4.global_position - p.global_position).z), -PI, PI))
	ok(err1 < err0, "aim assist pulls toward target while firing (%.3f -> %.3f)" % [err0, err1])
	G.touch_mode = false
	w4.set_physics_process(true)
	# pause
	G.main.toggle_pause()
	ok(get_tree().paused, "pause")
	G.main.toggle_pause()
	ok(not get_tree().paused, "unpause")
	# death
	p.take_damage(500.0, p.global_position)
	ok(G.main.state == "dead", "death state")
	await wait(2.2)
	ok(G.hud.overlay != null, "death screen shown")
	# respawn at the start checkpoint
	G.main.respawn()
	await wait(0.2)
	ok(G.alive_player() and G.main.state == "play", "respawn at checkpoint")
	# walk into the warehouse checkpoint
	p = G.player
	var lv: Level = G.level
	p.global_position = lv.cell_center(20, 22) + Vector3(0, 0.1, 0)
	await wait(0.2)
	ok(G.main.cp_tier == 1, "warehouse checkpoint reached")
	p.weapons["pistol"].reserve = 7
	p.take_damage(999.0, p.global_position)
	await wait(0.2)
	G.main.respawn()
	await wait(0.2)
	p = G.player
	ok(p.global_position.distance_to(lv.cell_center(21, 22)) < 1.0, "respawned at warehouse checkpoint")
	ok(p.weapons["pistol"].reserve != 7, "loadout restored from checkpoint")
	ok(G.main.deaths == 2, "deaths counted (%d)" % G.main.deaths)
	# restart and reach exit
	G.main.start_game()
	await wait(0.3)
	p = G.player
	var lvl: Level = G.level
	var ex := Vector3.ZERO
	for z in lvl.h:
		for x in lvl.w:
			if lvl.ch(x, z) == "X":
				ex = lvl.cell_center(x, z)
	p.global_position = ex + Vector3(0, 0.1, 0)
	await wait(0.3)
	ok(G.main.state == "done", "level complete at evac lift")
	G.main.to_menu()
	await wait(0.3)
	ok(G.main.state == "menu", "back to menu")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
