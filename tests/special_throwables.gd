extends Node
## Gas canister (rocket + boom) and shock cell (chain lightning + stun).
## godot --headless res://tests/special_throwables.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func mk(k: String, c: Vector2i) -> Enemy:
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup(k, G.level.cell_center(c.x, c.y))
	return e
func prop(k: String, p: Vector3) -> Prop:
	var pr := Prop.new()
	G.main.world.add_child(pr)
	pr.setup(k, p)
	await get_tree().physics_frame
	pr.global_position = p
	return pr
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	for e in G.enemies.duplicate():
		e.queue_free()
	for pr in get_tree().get_nodes_in_group("props"):
		if (pr as Node3D).global_position.z > 10 * Level.CELL:
			pr.queue_free()
	await wait(0.2)
	var lv: Level = G.level
	# 1. a punted canister flies at a husk and blows it apart
	var h := mk("husk", Vector2i(6, 12))
	var c0 := lv.cell_center(6, 17) + Vector3(0, 1.2, 0)
	var can := await prop("canister", c0)
	var dir := (h.global_position + Vector3(0, 1, 0) - c0).normalized()
	can.launch_rocket(dir, 16.0)
	ok(can.rocket_t > 0.0, "a punted canister lights up")
	var boomed := false
	for i in 150:
		await get_tree().physics_frame
		if not is_instance_valid(can) or can.dead:
			boomed = true
			break
	ok(boomed, "...flies and goes off")
	await wait(0.2)
	ok(not is_instance_valid(h) or not h.alive, "...and the husk is dead")
	# 2. a shot canister spins off on its own and goes off
	var can2 := await prop("canister", lv.cell_center(20, 17) + Vector3(0, 0.5, 0))
	await wait(0.5)
	can2.take_damage(12.0, can2.global_position, Vector3.FORWARD)
	ok(can2.rocket_t > 0.0 and can2.rocket_wild, "a shot canister ignites (wild)")
	var gone := false
	for i in 200:
		await get_tree().physics_frame
		if not is_instance_valid(can2) or can2.dead:
			gone = true
			break
	ok(gone, "...and goes off within a few seconds")
	# 3. a shock cell thrown into a group: lightning hops, all stunned
	var ws: Array = []
	for c in [Vector2i(12, 12), Vector2i(13, 13), Vector2i(14, 12), Vector2i(12, 14)]:
		var w := mk("warden", c)
		w.hp = 500.0
		ws.append(w)
	await wait(0.3)
	var hp0: float = ws[0].hp
	var sc := await prop("shockcell", lv.cell_center(12, 17) + Vector3(0, 1.2, 0))
	sc.linear_velocity = (ws[0].global_position + Vector3(0, 1.0, 0) - sc.global_position).normalized() * 14.0
	var shocked := 0
	for i in 60:
		await get_tree().physics_frame
		shocked = 0
		for w in ws:
			if is_instance_valid(w) and w.shock_t > 0.0:
				shocked += 1
		if shocked >= 3:
			break
	ok(shocked >= 3, "a thrown shock cell stuns the group (%d of 4)" % shocked)
	ok(ws[0].hp < hp0, "...and hurts them (%.0f -> %.0f)" % [hp0, ws[0].hp])
	ok(sc.shock_cd > 0.0, "...then it's recharging")
	var p0: Vector3 = ws[1].global_position
	G.ai_off = false
	await wait(1.0)
	ok(ws[1].global_position.distance_to(p0) < 0.4, "stunned soldiers stay put")
	await wait(4.0)
	ok(sc.shock_cd <= 0.0, "it recharges")
	# shooting it discharges it too
	sc.take_damage(10.0, sc.global_position, Vector3.FORWARD)
	ok(sc.shock_cd > 0.0, "a shot discharges it")
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
