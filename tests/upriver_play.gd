extends Node
## Chapter 6 "Upriver": scripted run. godot [--resolution 1600x720] res://tests/upriver_play.tscn -- [shots dir]
var fails := 0
var out := ""
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func tp(c: Vector2i, h := 0.0) -> void:
	G.player.global_position = G.level.cell_center(c.x, c.y) + Vector3(0, h + 0.1, 0)
	G.player.velocity = Vector3.ZERO
func look(p: Vector3) -> void:
	var pl: Player = G.player
	var d := p - (pl.global_position + Vector3(0, 1.62, 0))
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	pl.rotation.y = pl.yaw
	pl.head.rotation.x = pl.pitch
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
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else ""
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch6")
	await wait(1.0)
	G.god = true
	var st: Story = G.story
	var lv: Level = G.level
	ok(st != null and st.npcs.size() == 6, "Okafor, Rook, Mae, Brandt and two fighters are placed")
	await wait(13.0)
	ok(st.npcs.okafor.mode == "follow" and st.npcs.rook.mode == "follow", "Okafor and Rook follow")
	ok(st.quests.any(func(q): return q.id == "mill"), "the Mill quest is given")
	look(lv.cell_center(4, 37) + Vector3(0, 1.0, 0))
	await snap("u1_ferry")
	ok(lv.door_at(Vector2i(61, 28)).locked, "the bridge gate is sealed")
	tp(Vector2i(55, 27))
	await wait(6.0)
	ok(st.quests.any(func(q): return q.id == "power"), "the bridge house needs power")
	# the lock: dive, pull the cell (AI paused so nothing eats or shoots the cell)
	G.ai_off = true
	tp(Vector2i(45, 21))
	await wait(1.0)
	var cradle: Socket = null
	for n in get_tree().get_nodes_in_group("fixtures"):
		if n is Socket and (n as Socket).id == "cradle":
			cradle = n
	var cell: Prop = cradle.holds
	ok(cell != null, "the cell sits in the sunken cradle")
	tp(Vector2i(47, 23), 0.2)
	look(cradle.global_position)
	await wait(0.6)
	ok(G.player.swimming, "swimming in the lock")
	await snap("u2_lock_dive")
	cell.freeze = false
	cell.global_position += Vector3(0, 1.3, 0)
	await wait(1.5)
	ok(flag("cradle_out"), "the cell is out of the cradle")
	await wait(3.0)
	# carry it to the bridge house socket
	var bs: Socket = null
	for n in get_tree().get_nodes_in_group("fixtures"):
		if n is Socket and (n as Socket).id == "bridge":
			bs = n
	tp(Vector2i(57, 23))
	cell.linear_velocity = Vector3.ZERO
	cell.global_position = bs.snap_point() + Vector3(0, 0.3, 0)
	await wait(1.5)
	ok(flag("bridge_in") and flag("bridge_open"), "the cell powers the bridge house")
	await wait(1.0)
	ok(not lv.door_at(Vector2i(61, 28)).locked, "the bridge gate opens")
	tp(Vector2i(61, 30))
	look(lv.cell_center(61, 44) + Vector3(0, 1.0, 0))
	await wait(0.6)
	await snap("u3_bridge")
	G.ai_off = false
	kill_tag("bridge")
	# across: the south bank
	tp(Vector2i(61, 46))
	await wait(2.0)
	ok(flag("crossed"), "across the river")
	tp(Vector2i(40, 47))
	look(lv.cell_center(40, 38) + Vector3(0, 0.5, 0))
	await wait(0.6)
	await snap("u4_river")
	tp(Vector2i(70, 47))
	await until_flag("mill_open", 15.0)
	await wait(0.5)
	ok(flag("mill_open") and not lv.door_at(Vector2i(73, 47)).locked, "Brandt opens the Mill gate")
	tp(Vector2i(80, 47))
	await wait(5.0)
	ok(st.quests.any(func(q): return q.id == "talk"), "told to find Brandt")
	look(lv.cell_center(90, 40) + Vector3(0, 1.5, 0))
	await snap("u5_mill")
	# talk to Brandt
	tp(Vector2i(90, 33))
	await wait(0.5)
	st.talk("brandt")
	var t := 0.0
	while not flag("met_brandt") and t < 40.0:
		st.skip_line()
		await wait(0.5)
		t += 0.5
	ok(flag("met_brandt"), "Brandt tells you about the first six")
	await until_flag("waves_in", 100.0)
	ok(flag("waves_in"), "the Mill is attacked")
	ok(G.enemies.any(func(e): return is_instance_valid(e) and e.alive and e.variant == "hunter"), "a second Hunter")
	await snap("u6_assault")
	for k in 3:
		for tg in ["a1", "a2", "a3", "hunter2"]:
			kill_tag(tg)
		await wait(1.5)
	ok(flag("assault_over"), "the assault is beaten off")
	await wait(6.0)
	tp(Vector2i(88, 41))
	t = 0.0
	while G.main.state != "done" and t < 60.0:
		st.skip_line()
		await wait(1.0)
		t += 1.0
	ok(G.main.state == "done", "the chapter ends with Brandt (%.0f s)" % t)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
