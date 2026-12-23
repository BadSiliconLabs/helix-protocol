extends Node
## Chapter 5 "The Surface": scripted run. godot [--resolution 1600x720] res://tests/surface_play.tscn -- [shots dir]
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
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else ""
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch5")
	await wait(1.0)
	G.god = true
	var st: Story = G.story
	var lv: Level = G.level
	ok(st != null and st.npcs.size() == 2, "Okafor and Rook are with you")
	await wait(4.0)
	ok(st.npcs.okafor.mode == "follow" and st.npcs.rook.mode == "follow", "they follow")
	look(lv.cell_center(20, 12) + Vector3(0, 1.0, 0))
	await snap("s1_yard")
	tp(Vector2i(28, 12))
	await wait(6.0)
	tp(Vector2i(33, 12))
	await wait(1.2)
	ok(flag("spawned_cameo"), "the Hunter shows itself on the column")
	look(lv.cell_center(53, 6) + Vector3(0, 6.0, 0))
	await snap("s2_hunter")
	await wait(14.0)
	ok(not G.enemies.any(func(e): return is_instance_valid(e) and e.tag == "cameo"), "...and vanishes")
	# the gate: cut the welds
	tp(Vector2i(59, 12))
	await wait(1.0)
	for w in get_tree().get_nodes_in_group("welds"):
		w.cut(5.0)
	await wait(1.0)
	ok(flag("gate_open") and not lv.door_at(Vector2i(61, 12)).locked, "the welded gate opens")
	# the park on the way (screenshots)
	tp(Vector2i(28, 36))
	look(lv.cell_center(35, 45) + Vector3(0, 1.0, 0))
	await wait(0.5)
	await snap("s3_park")
	tp(Vector2i(68, 24))
	look(lv.cell_center(68, 12) + Vector3(0, 2.0, 0))
	await wait(0.5)
	await snap("s4_checkpoint")
	tp(Vector2i(68, 7))
	await wait(2.0)
	ok(flag("dock_open") and not lv.door_at(Vector2i(76, 38)).locked, "the barracks open the dock gate")
	tp(Vector2i(80, 39))
	await wait(26.0)
	ok(st.countdown > 0.0, "holding the dock (%.0f s to the ferry)" % st.countdown)
	ok(G.enemies.any(func(e): return is_instance_valid(e) and e.alive and e.variant == "hunter"), "the Hunter comes for you")
	look(lv.cell_center(72, 39) + Vector3(0, 1.5, 0))
	await snap("s5_dock")
	st.countdown = 0.5
	await wait(8.0)
	ok(flag("ferry"), "the ferry arrives")
	tp(Vector2i(89, 39))
	var t := 0.0
	while G.main.state != "done" and t < 40.0:
		await wait(1.0)
		t += 1.0
	ok(G.main.state == "done", "the chapter ends on the ferry (%.0f s)" % t)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
