extends Node
## Spear wardens into walls / corners / floor at many angles; nobody may end
## up inside a wall (pinned, or after being unpinned).
## godot --headless res://tests/pin_stress.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func overlap(e: Enemy) -> int:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), e.global_position + Vector3(0, 0.95, 0))
	q.collision_mask = G.L_WORLD
	var hits := e.get_world_3d().direct_space_state.intersect_shape(q, 8)
	# ignore the spear itself and the floor slab
	return hits.filter(func(h): return not (h.collider is Prop) and not h.collider.is_in_group("fixtures")).size()

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(0.4)
	G.ai_off = true
	G.player.global_position = G.level.cell_center(12, 8)
	var lv: Level = G.level
	var cases := []
	# north wall straight and angled, a corner, the floor
	for ang in [0.0, 25.0, 50.0, -40.0, 70.0]:
		cases.append([lv.cell_center(8 + cases.size() * 3, 2), deg_to_rad(ang), 0.0])
	cases.append([lv.cell_center(1, 2), deg_to_rad(-45.0), 0.0])   # into the NW corner
	cases.append([lv.cell_center(23, 1), deg_to_rad(45.0), 0.0])   # NE corner
	cases.append([lv.cell_center(6, 5), 0.0, -60.0])                # down into the floor
	cases.append([lv.cell_center(1, 6), deg_to_rad(-90.0), 0.0])   # west wall
	cases.append([lv.cell_center(10, 1), deg_to_rad(10.0), 20.0])  # up into the wall top
	cases.append([lv.cell_center(16, 3), deg_to_rad(-20.0), -15.0])
	cases.append([lv.cell_center(20, 2), deg_to_rad(35.0), 0.0])
	var pinned: Array = []
	var i := 0
	for c in cases:
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup("warden", c[0])
		e.hp = 400.0
		await get_tree().physics_frame
		var yaw: float = c[1]
		var pitch := deg_to_rad(float(c[2]))
		var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)).normalized()
		var pipe := Prop.new()
		G.main.world.add_child(pipe)
		var start: Vector3 = e.global_position + Vector3(0, 1.1, 0) - dir * 2.2
		pipe.setup("pipe", start)
		await get_tree().physics_frame
		pipe.global_position = start
		pipe.launch_spear(dir, 45.0)
		pinned.append([e, pipe, i])
		i += 1
	await wait(1.5)
	for pr in pinned:
		var e: Enemy = pr[0]
		if not e.alive:
			continue
		var cell := lv.world_to_cell(e.global_position)
		var ov := overlap(e)
		ok(e.state != "pinned" or (lv.walkable(cell) and ov == 0), "case %d pinned (%s): body clear of walls (cell ok %s, overlaps %d, pos %s)" % [pr[2], e.state, lv.walkable(cell), ov, str(e.global_position.snapped(Vector3.ONE * 0.01))])
	# now free everyone and let them stand
	for pr in pinned:
		var e: Enemy = pr[0]
		if e.alive and e.state == "pinned":
			e.unpin(true)
	await wait(1.0)
	for pr in pinned:
		var e: Enemy = pr[0]
		if not e.alive:
			continue
		var cell := lv.world_to_cell(e.global_position)
		ok(lv.walkable(cell) and overlap(e) == 0, "case %d after unpin (%s): clear of walls (pos %s)" % [pr[2], e.state, str(e.global_position.snapped(Vector3.ONE * 0.01))])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
