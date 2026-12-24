extends Node
## The open-world island builds, has its pieces, and is crossable.
## godot --headless res://tests/island_test.tscn [-- print]
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	G.no_autopause = true
	var d := Island.def()
	if "print" in OS.get_cmdline_user_args():
		for r in d.map:
			print(r)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	Level.profile = true
	var t0 := Time.get_ticks_msec()
	G.main.start_game("island")
	var ms := Time.get_ticks_msec() - t0
	print("build: %d ms" % ms)
	ok(ms < 30000, "the island builds in under 30 s (%d ms)" % ms)
	await wait(1.0)
	G.god = true
	var lv: Level = G.level
	var p: Player = G.player
	ok(p.global_position.y > Island.SEA_Y, "the player starts on dry land (y %.2f)" % p.global_position.y)
	ok(G.enemies.size() >= 40, "the island is busy (%d enemies)" % G.enemies.size())
	var pk := get_tree().get_nodes_in_group("pickups").size()
	print("pickups: %d, structures: %d, heights: %d" % [pk, lv.structures.size(), (d.heights as Array).size()])
	var ex := Vector2i(-1, -1)
	for z in lv.h:
		for x in lv.w:
			if lv.ch(x, z) == "X":
				ex = Vector2i(x, z)
	ok(ex.x >= 0, "there is an evac pad (%s)" % ex)
	var path := lv.find_path(p.global_position, lv.cell_center(ex.x, ex.y) + Vector3(0, 0.1, 0))
	ok(path.size() > 10, "a walkable route from the beach to the evac pad (%d points)" % path.size())
	# turned houses: walls block, the door lets you (and paths) in
	var houses := 0
	var reach := 0
	var thru := 0
	for st in lv.structures:
		if st.t != "house":
			continue
		houses += 1
		var r: Array = st.r
		var c := Vector3((r[0] + r[2] + 1) * 0.5 * Level.CELL, 0, (r[1] + r[3] + 1) * 0.5 * Level.CELL)
		c.y = lv.terrain_h(c.x, c.z)
		var out := c + Vector3(0, 0, 14.0)
		out.y = lv.terrain_h(out.x, out.z)
		var hp := lv.find_path(out, c)
		if hp.size() > 1:
			reach += 1
		# a ray straight through the middle of a wall side hits something
		var yb := Basis(Vector3.UP, float(st.yaw))
		var side := "e" if st.door != "e" else "w"
		var dv: Vector3 = yb * (Vector3(1, 0, 0) if side == "e" else Vector3(-1, 0, 0))
		var hw: float = (r[2] - r[0] + 1) * 0.5 * Level.CELL
		var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.5, 0) + yb * Vector3(0, 0, 0.9), c + Vector3(0, 0.5, 0) + yb * Vector3(0, 0, 0.9) + dv * (hw + 2.0), G.L_WORLD)
		if not lv.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			thru += 1
	ok(houses >= 6, "free-standing houses (%d)" % houses)
	ok(reach == houses, "a path into every house (%d of %d)" % [reach, houses])
	ok(thru == houses, "house walls are solid (%d of %d)" % [thru, houses])
	# the sea: deep water off the coast, and an edge you can't swim past
	var sea := lv.cell_center(2, 56)
	ok(sea.y < Island.SEA_Y - 1.5, "the sea is deep at the edge (floor %.2f)" % sea.y)
	ok(lv.is_solid(0, 56), "the world ends at the edge")
	for cc in [Vector2i(59, 29), Vector2i(77, 45), Vector2i(56, 60)]:
		var o := lv.cell_center(cc.x, cc.y)
		var q := PhysicsRayQueryParameters3D.create(o + Vector3(0, 20, 0), o - Vector3(0, 30, 0), G.L_WORLD)
		var hit: Dictionary = lv.get_world_3d().direct_space_state.intersect_ray(q)
		print("  ray %s: centre y %.2f hit %s" % [cc, o.y, hit.get("position", "none")])
	# play a little: nothing falls through the world
	await wait(4.0)
	var lost := 0
	for e in G.enemies:
		if is_instance_valid(e) and e.global_position.y < -6.0:
			lost += 1
			if lost < 6:
				print("  lost %s at %s cell %s ground %.2f" % [e.kind, e.global_position, lv.world_to_cell(e.global_position), lv.terrain_h(e.global_position.x, e.global_position.z)])
	ok(lost == 0, "no enemy fell through the ground (%d)" % lost)
	# far-off enemies sleep; near ones don't
	await wait(1.0)
	var asleep := 0
	var wrong := 0
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		var dd: float = e.global_position.distance_to(p.global_position)
		if e.process_mode == Node.PROCESS_MODE_DISABLED:
			asleep += 1
			if dd < RoamDirector.WAKE:
				wrong += 1
		elif dd > RoamDirector.SLEEP + 5.0:
			wrong += 1
	ok(asleep > 10 and wrong == 0, "far enemies sleep (%d asleep, %d wrong)" % [asleep, wrong])
	ok(lv.lighting.sun_follow, "the sun follows the camera on a big map")
	# the map
	G.hud.toggle_map()
	await wait(0.3)
	ok(G.hud.map_open() and get_tree().paused, "the map opens and pauses")
	if OS.get_cmdline_user_args().size() > 0 and OS.get_cmdline_user_args()[0] != "print":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/map.png")
	G.hud.close_map()
	await wait(0.2)
	ok(not G.hud.map_open() and not get_tree().paused, "...and closes")
	# a supply drop: falls, lands, is on the map, spills loot; others go for it
	G.ai_off = false
	var rd: RoamDirector = null
	for n in G.main.world.get_children():
		if n is RoamDirector:
			rd = n
	ok(rd != null and rd.supply_drop(), "a supply drop is sent")
	var sd: SupplyDrop = null
	for n in G.main.world.get_children():
		if n is SupplyDrop:
			sd = n
	ok(sd != null and lv.markers.size() == 1, "...and marked on the map")
	var errands: Array = []
	for e in G.enemies:
		if is_instance_valid(e) and e.has_meta("errand"):
			errands.append([e, e.global_position.distance_to(sd.target)])
	var pk0 := get_tree().get_nodes_in_group("pickups").size()
	for i in 200:
		await wait(0.1)
		if sd.landed:
			break
	ok(sd.landed and absf(sd.global_position.y - sd.target.y) < 0.05, "it lands (%s)" % sd.global_position)
	await wait(0.5)
	ok(get_tree().get_nodes_in_group("pickups").size() >= pk0 + 6, "loot spills out (%d -> %d)" % [pk0, get_tree().get_nodes_in_group("pickups").size()])
	await wait(8.0)
	var closer := 0
	for er in errands:
		if is_instance_valid(er[0]) and (er[0] as Node3D).global_position.distance_to(sd.target) < float(er[1]) - 4.0:
			closer += 1
	ok(errands.size() >= 3 and closer >= errands.size() / 2, "others head for it (%d of %d closer)" % [closer, errands.size()])
	G.ai_off = true
	# quiet around the player: the island sends company
	G.ai_off = true
	for e in G.enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 60.0:
			e.queue_free()
	await wait(0.5)
	var before := G.enemies.size()
	await wait(24.0)
	ok(G.enemies.size() > before, "the roaming director brings more (%d -> %d)" % [before, G.enemies.size()])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
