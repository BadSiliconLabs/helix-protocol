extends Node
## The Containment Ring: screenshots + nav sanity. godot --resolution 1600x720 res://tests/foundry_shots.tscn -- <out>
var out := "user://shots"
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(p: Player, from: Vector3, at: Vector3) -> void:
	p.global_position = from
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch3")
	await wait(4.0)
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	var p: Player = G.player
	var lv: Level = G.level
	p.vm.visible = false
	# nav: ground -> catwalk, ground -> container top, ground -> upper floor
	for pair in [[Vector2i(11, 14), Vector2i(10, 2), 4.5], [Vector2i(11, 14), Vector2i(3, 9), 3.0], [Vector2i(11, 14), Vector2i(31, 13), 0.0], [Vector2i(11, 20), Vector2i(30, 26), 0.0], [Vector2i(30, 26), Vector2i(36, 27), 3.9], [Vector2i(30, 26), Vector2i(28, 22), 2.6], [Vector2i(40, 16), Vector2i(40, 2), 3.2], [Vector2i(11, 14), Vector2i(44, 14), 0.0]]:
		var a: Vector3 = lv.cell_center(pair[0].x, pair[0].y)
		var b: Vector3 = lv.cell_center(pair[1].x, pair[1].y) + Vector3(0, pair[2], 0)
		var path := lv.find_path(a, b)
		print("NAV %s -> %s (h %.1f): %d waypoints, ends at y %.2f" % [pair[0], pair[1], pair[2], path.size(), path[path.size() - 1].y if path.size() > 0 else -1.0])
	var shots := [
		["r1_atrium", lv.cell_center(11, 15) + Vector3(0, 0.2, 0), lv.cell_center(11, 3) + Vector3(0, 3.5, 0)],
		["r2_gallery", lv.cell_center(17, 2) + Vector3(0, 4.5, 0), lv.cell_center(8, 12) + Vector3(0, 0.0, 0)],
		["r3_killhouse", lv.cell_center(11, 20) + Vector3(0, 0.2, 0), lv.cell_center(11, 31) + Vector3(0, 0.5, 0)],
		["r4_tunnel", lv.cell_center(26, 7) + Vector3(0, 0.0, 0), lv.cell_center(26, 4) + Vector3(0, 0.5, 0)],
		["r5_pit", lv.cell_center(25, 26) + Vector3(0, 0.2, 0), lv.cell_center(40, 27) + Vector3(0, 2.0, 0)],
		["r6_pit_high", lv.cell_center(36, 27) + Vector3(0, 3.9, 0), lv.cell_center(28, 30) + Vector3(0, 0.0, 0)],
		["r7_hall", lv.cell_center(40, 15) + Vector3(0, 0.2, 0), lv.cell_center(41, 3) + Vector3(0, 2.0, 0)],
	]
	for sh in shots:
		view(p, sh[1], sh[2])
		await wait(0.4)
		p.vm.visible = false
		await snap(sh[0])
	G.ghost = false
	var on_deck := 0
	for e in G.enemies:
		if e.global_position.y > 2.0:
			on_deck += 1
	print("UNITS on decks: %d" % on_deck)
	get_tree().quit()
