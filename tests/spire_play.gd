extends Node
## Chapter 7 "The Spire": scripted run. godot --headless res://tests/spire_play.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func tp(c: Vector2i, h := 0.0) -> void:
	G.player.global_position = G.level.cell_center(c.x, c.y) + Vector3(0, h + 0.1, 0)
	G.player.velocity = Vector3.ZERO
func flag(f: String) -> bool:
	return G.story.flags.has(f)
func until_flag(f: String, limit: float) -> void:
	var t := 0.0
	while not flag(f) and t < limit:
		await wait(0.5)
		t += 0.5
func kill_tag(t: String) -> void:
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e.tag == t:
			e._die(Vector3.FORWARD, 200.0)
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch7")
	await wait(1.0)
	G.god = true
	var st: Story = G.story
	var lv: Level = G.level
	ok(st.npcs.size() == 5, "Brandt, Okafor, Rook and two fighters")
	await wait(14.0)
	ok(st.quests.any(func(q): return q.id == "in"), "told to go in through the canal")
	ok(lv.door_at(Vector2i(56, 28)).locked, "the blast doors are sealed")
	tp(Vector2i(30, 28))
	await wait(2.0)
	ok(st.fired.has("assault"), "the resistance storms the plaza")
	G.ai_off = true
	tp(Vector2i(10, 50))
	await until_flag("in_canal", 6.0)
	ok(flag("in_canal"), "down at the canal")
	# the floodwall: closed above the water, a gap below it
	var space := lv.get_world_3d().direct_space_state
	var y_surf := -0.3
	var q := PhysicsRayQueryParameters3D.create(lv.cell_center(28, 54) + Vector3(0, 0, 0) * 0.0 + Vector3(0, y_surf - lv.cell_center(28, 54).y, 0), lv.cell_center(35, 54) + Vector3(0, y_surf - lv.cell_center(35, 54).y, 0), G.L_WORLD)
	ok(not space.intersect_ray(q).is_empty(), "the floodwall blocks the surface")
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(lv.cell_center(28, 54).x, -2.4, lv.cell_center(28, 54).z), Vector3(lv.cell_center(35, 54).x, -2.4, lv.cell_center(35, 54).z), G.L_WORLD)
	ok(space.intersect_ray(q2).is_empty(), "there is a gap under the waterline")
	# swim it: dive and push east
	var p: Player = G.player
	p.global_position = Vector3(lv.cell_center(28, 54).x, -3.0, lv.cell_center(28, 54).z)
	p.velocity = Vector3.ZERO
	p.yaw = -PI * 0.5
	p.pitch = -0.15
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
	Input.action_press("move_forward")
	Input.action_press("crouch")
	var t := 0.0
	while p.global_position.x < lv.cell_center(34, 54).x and t < 14.0:
		await wait(0.25)
		t += 0.25
	Input.action_release("crouch")
	Input.action_release("move_forward")
	ok(p.global_position.x >= lv.cell_center(34, 54).x, "swam under the floodwall (%.1f s, air %.1f)" % [t, p.air])
	await wait(2.0)
	ok(st.fired.has("under"), "through to the far side")
	tp(Vector2i(64, 52))
	await until_flag("spawned_base", 1.0)
	await wait(2.0)
	ok(st.quests.any(func(q3): return q3.id == "core"), "find the Helix Core")
	# the core deck: pull the three cells
	tp(Vector2i(72, 15), 12.0)
	await wait(1.0)
	ok(G.player.global_position.y > 11.0, "standing on the core deck (%.1f)" % G.player.global_position.y)
	for id in ["core1", "core2", "core3"]:
		for n in get_tree().get_nodes_in_group("fixtures"):
			if n is Socket and (n as Socket).id == id and (n as Socket).holds:
				var c: Prop = (n as Socket).holds
				c.freeze = false
				c.global_position += Vector3(0, 0, 2.2)
		await wait(1.0)
	await until_flag("core_down", 8.0)
	ok(flag("core_down"), "the Helix Core goes dark")
	G.ai_off = false
	await until_flag("guard_in", 60.0)
	ok(G.enemies.any(func(e): return is_instance_valid(e) and e.alive and e.tag == "prime"), "H-3 Prime comes for you")
	for k in 3:
		kill_tag("prime")
		kill_tag("guard")
		await wait(1.5)
	await until_flag("doors_open", 30.0)
	ok(flag("doors_open") and not lv.door_at(Vector2i(56, 28)).locked, "the blast doors open")
	tp(Vector2i(52, 28))
	t = 0.0
	while G.main.state != "done" and t < 60.0:
		st.skip_line()
		await wait(1.0)
		t += 1.0
	ok(G.main.state == "done", "the campaign ends outside the Spire (%.0f s)" % t)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
