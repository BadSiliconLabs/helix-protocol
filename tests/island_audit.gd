extends Node
## Island audit: things floating, sunk, in water or stuck; the player walking
## about from many spots; enemies that never move.
## godot --headless res://tests/island_audit.tscn
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func ground(lv: Level, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p - Vector3(0, 30, 0), G.L_WORLD)
	var hit: Dictionary = lv.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else (hit.position as Vector3).y
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("island")
	await wait(3.0)
	G.god = true
	var lv: Level = G.level
	# 1. pickups and props: floating / buried / in the sea
	var bad := 0
	for n in get_tree().get_nodes_in_group("pickups"):
		var p: Vector3 = (n as Node3D).global_position
		var gy := ground(lv, p)
		if gy == INF or p.y - gy > 1.2 or p.y < gy - 0.3:
			bad += 1
			if bad < 12:
				print("  pickup %s at %s ground %.2f cell %s" % [n.get("kind"), p, gy, lv.world_to_cell(p)])
		var pw: Water = lv.water_at(p)
		if pw != null and p.y < pw.y:
			print("  pickup %s in water at %s" % [n.get("kind"), lv.world_to_cell(p)])
	var badp := 0
	for n in get_tree().get_nodes_in_group("props"):
		var p: Vector3 = (n as Node3D).global_position
		var w2: Water = lv.water_at(p)
		if p.y < -9.0 or (w2 != null and p.y < w2.y):
			badp += 1
			if badp < 12:
				print("  prop %s at %s cell %s" % [n.get("kind"), p, lv.world_to_cell(p)])
	print("PICKUPS BAD %d, PROPS BAD %d" % [bad, badp])
	# 2. enemies: in water, under ground, inside walls, never moving
	var start := {}
	var wet := 0
	for e in G.enemies:
		if not is_instance_valid(e):
			continue
		start[e] = e.global_position
		var w3: Water = lv.water_at(e.global_position)
		if w3 != null and e.global_position.y + 0.5 < w3.y:
			wet += 1
			print("  enemy %s in water at %s" % [e.kind, lv.world_to_cell(e.global_position)])
	print("ENEMIES IN WATER %d of %d" % [wet, G.enemies.size()])
	# 3. the player: dropped at spots all over the island, walks forward
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stuck := 0
	var fell := 0
	var tries := 0
	var p: Player = G.player
	for i in 400:
		if tries >= 40:
			break
		var c := Vector2i(rng.randi_range(6, lv.w - 7), rng.randi_range(6, lv.h - 7))
		if not lv.walkable(c) or lv.deep_water(c):
			continue
		var at := lv.cell_center(c.x, c.y)
		if at.y < -0.2:
			continue
		tries += 1
		p.global_position = at + Vector3(0, 0.4, 0)
		p.velocity = Vector3.ZERO
		p.yaw = rng.randf() * TAU
		p.rotation.y = p.yaw
		await wait(0.25)
		var y0 := p.global_position.y
		var a := p.global_position
		p.touch_move = Vector2(0, -1)
		await wait(1.2)
		p.touch_move = Vector2.ZERO
		var b := p.global_position
		var gy := ground(lv, b)
		if b.y < gy - 0.5 or b.y < -8.0:
			fell += 1
			print("  player fell through at %s (y %.2f, ground %.2f)" % [c, b.y, gy])
		elif Vector2(b.x - a.x, b.z - a.z).length() < 0.6:
			stuck += 1
			print("  player stuck at %s (%s, moved %.2f) %s" % [c, lv.ch(c.x, c.y), Vector2(b.x - a.x, b.z - a.z).length(), "house" if lv.house_cells.has(c) else ""])
	print("PLAYER: %d spots, %d stuck, %d fell" % [tries, stuck, fell])
	# 4. after a minute: enemies that should be about but haven't moved
	p.global_position = lv.cell_center(56, 60) + Vector3(0, 0.5, 0)
	await wait(30.0)
	var still := 0
	var under := 0
	for e in start:
		if not is_instance_valid(e) or not e.alive:
			continue
		if e.global_position.y < ground(lv, e.global_position) - 0.6:
			under += 1
			print("  enemy %s under ground at %s" % [e.kind, lv.world_to_cell(e.global_position)])
		if e.process_mode != Node.PROCESS_MODE_DISABLED and e.alerted and e.global_position.distance_to(start[e]) < 0.5:
			still += 1
			var ec := lv.world_to_cell(e.global_position)
			print("  enemy %s alerted but never moved at %s house %s threat %s nav_failed %s path %d" % [e.kind, ec, lv.house_cells.has(ec), e.threat, e.nav_failed, e.nav_path.size()])
	print("ENEMIES UNDER %d, STUCK %d" % [under, still])
	get_tree().quit()
