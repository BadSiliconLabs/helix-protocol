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
	ok(p.try_pickup("smg"), "smg pickup")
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
