extends Node
## Performance probe: for each level, a few seconds at the start and at a
## couple of other spots; frame / process / physics time, draw calls,
## primitives, objects, nodes, lights.
## godot --resolution 1280x720 res://tests/perf_probe.tscn -- [levels...]
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func sample(tag: String, secs: float) -> void:
	var n := 0
	var fr := 0.0
	var pr := 0.0
	var ph := 0.0
	var dc := 0.0
	var prim := 0.0
	var obj := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	var worst := 0.0
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame
		else:
			await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		worst = maxf(worst, dt)
		fr += dt
		pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		obj += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		n += 1
	var lights := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if (l as Light3D).visible and (l as Light3D).is_visible_in_tree():
			lights += 1
	print("%-22s fps %5.0f  frame %6.1f ms (worst %5.0f)  process %5.2f  physics %5.2f  draws %5.0f  prims %7.0fk  objs %5.0f  nodes %d  lights %d  enemies %d" % [
		tag, n / secs, fr / n, worst, pr / n, ph / n, dc / n, prim / n / 1000.0, obj / n, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), lights, G.enemies.size()])
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var lvls: Array = a if a.size() > 0 else ["ch1", "ch4", "ch6", "ch7", "island"]
	G.no_autopause = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	for lvl in lvls:
		G.main.start_game(lvl)
		await wait(2.0)
		G.god = true
		await sample(lvl + " start", 3.0)
		# a look round: face the other way
		G.player.yaw += PI
		G.player.rotation.y = G.player.yaw
		await sample(lvl + " turned", 2.0)
		# middle of the map
		var lv: Level = G.level
		var mid := lv.cell_center(lv.w / 2, lv.h / 2)
		var c := lv.world_to_cell(mid)
		if lv.walkable(c):
			G.player.global_position = mid + Vector3(0, 0.3, 0)
			await wait(1.0)
			await sample(lvl + " middle", 2.0)
	get_tree().quit()
