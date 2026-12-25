extends Node
## Floor levels: raised terraces and sunken pits stand where the map says,
## stairs join them (nav and on foot), and the player can climb them.
## godot --headless res://tests/heights_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func ray_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 12, 0), G.L_WORLD)
	var lv0: Level = G.level
	var hit: Dictionary = lv0.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if hit.is_empty() else (hit.position as Vector3).y
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	for lvl in ["ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7"]:
		G.main.start_game(lvl)
		await wait(1.0)
		G.god = true
		G.ai_off = true
		var lv: Level = G.level
		var hs: Array = lv.def.get("heights", [])
		ok(not hs.is_empty(), "%s has floor levels" % lvl)
		for r in hs:
			# a free cell near the middle of the area
			var found := false
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var c := Vector2i(int((r[0] + r[2]) / 2) + dx, int((r[1] + r[3]) / 2) + dz)
					if found or lv.is_solid(c.x, c.y) or lv.ground_blocked.has(c) or lv.decks.has(c):
						continue
					found = true
					var y := ray_y(lv.cell_center(c.x, c.y) * Vector3(1, 0, 1) + Vector3(0, float(r[4]) + 1.0, 0))
					var want := float(r[4])
					ok(y > want - 0.06 and y < want + 3.0, "%s floor at %s is %.2f (level %.1f)" % [lvl, c, y, want])
			ok(found, "%s area %s has a free cell" % [lvl, r])
		# every flight of stairs joins the floor below to the floor above
		for st in lv.structures:
			if st.t != "ramp" or not st.get("steps", false):
				continue
			var rr: Array = st.r
			var u: Vector2i = {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "e": Vector2i(1, 0), "w": Vector2i(-1, 0)}[st.up]
			var mid := Vector2i(int((rr[0] + rr[2]) / 2), int((rr[1] + rr[3]) / 2))
			var lo := mid
			var hi := mid
			while (st.cells as Array).has(lo):
				lo -= u
			while (st.cells as Array).has(hi):
				hi += u
			var path := lv.find_path(lv.cell_center(lo.x, lo.y), lv.cell_center(hi.x, hi.y) + Vector3(0, 0.1, 0))
			var top := path.size() > 0 and absf(path[path.size() - 1].y - lv.base_at(hi.x, hi.y)) < 0.3
			ok(path.size() > 0 and top, "%s stairs %s: a path from %s up to %s (%d points)" % [lvl, rr, lo, hi, path.size()])
	# on foot: the player walks up the courtyard stairs in chapter 1
	G.main.start_game("ch1")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	for e in G.enemies.duplicate():
		e.queue_free()
	var lv: Level = G.level
	var p: Player = G.player
	p.global_position = lv.cell_center(31, 6) + Vector3(0, 0.1, 0)
	p.yaw = -PI * 0.5
	p.rotation.y = p.yaw
	p.velocity = Vector3.ZERO
	await wait(0.3)
	p.touch_move = Vector2(0, -1)
	await wait(2.6)
	p.touch_move = Vector2.ZERO
	var c := lv.world_to_cell(p.global_position)
	ok(c.x >= 35 and p.global_position.y > 1.3, "the player climbs onto the terrace (cell %s, y %.2f)" % [c, p.global_position.y])
	# ...and walks off the ledge back down (no invisible wall)
	p.global_position = lv.cell_center(37, 11) + Vector3(0, 0.1, 0)
	p.yaw = PI * 0.5
	p.rotation.y = p.yaw
	await wait(0.3)
	p.touch_move = Vector2(0, -1)
	await wait(1.5)
	p.touch_move = Vector2.ZERO
	await wait(0.5)
	c = lv.world_to_cell(p.global_position)
	ok(c.x <= 34 and p.global_position.y < 0.3, "...and drops off its edge (cell %s, y %.2f)" % [c, p.global_position.y])
	# into the warehouse pit and out by the stairs
	p.global_position = lv.cell_center(25, 30) + Vector3(0, 0.2, 0)
	await wait(0.5)
	ok(absf(p.global_position.y + 1.2) < 0.15, "the warehouse pit floor is at -1.2 (%.2f)" % p.global_position.y)
	# an enemy follows the player up the stairs
	G.ai_off = false
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", lv.cell_center(30, 4))
	p.global_position = lv.cell_center(38, 6) + Vector3(0, 0.1, 0)
	h.alert()
	h.threat = p
	var up := false
	for i in 120:
		await wait(0.1)
		if lv.world_to_cell(h.global_position).x >= 35 and h.global_position.y > 1.3:
			up = true
			break
	ok(up, "a husk follows up the stairs (at %s, y %.2f)" % [lv.world_to_cell(h.global_position), h.global_position.y])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
