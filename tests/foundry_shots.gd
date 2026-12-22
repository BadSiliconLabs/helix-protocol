extends Node
## The Foundry: screenshots + nav sanity. godot --resolution 1600x720 res://tests/foundry_shots.tscn -- <out>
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
	G.main.start_game("ch2")
	await wait(4.0)
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	var p: Player = G.player
	var lv: Level = G.level
	p.vm.visible = false
	# nav: ground -> catwalk, ground -> container top, ground -> upper floor
	for pair in [[Vector2i(6, 11), Vector2i(10, 1), 4.0], [Vector2i(30, 12), Vector2i(25, 4), 2.6], [Vector2i(18, 28), Vector2i(6, 22), 3.5], [Vector2i(30, 12), Vector2i(39, 9), 4.0]]:
		var a: Vector3 = lv.cell_center(pair[0].x, pair[0].y)
		var b: Vector3 = lv.cell_center(pair[1].x, pair[1].y) + Vector3(0, pair[2], 0)
		var path := lv.find_path(a, b)
		print("NAV %s -> %s (h %.1f): %d waypoints, ends at y %.2f" % [pair[0], pair[1], pair[2], path.size(), path[path.size() - 1].y if path.size() > 0 else -1.0])
	var shots := [
		["f1_hall", lv.cell_center(16, 12) + Vector3(0, 1.0, 0), lv.cell_center(5, 2) + Vector3(0, 3.0, 0)],
		["f2_catwalk", lv.cell_center(17, 1) + Vector3(0, 4.0, 0), lv.cell_center(4, 10) + Vector3(0, 0.0, 0)],
		["f3_yard", lv.cell_center(23, 12) + Vector3(0, 0.5, 0), lv.cell_center(38, 5) + Vector3(0, 2.0, 0)],
		["f4_yard_high", lv.cell_center(39, 9) + Vector3(0, 4.0, 0), lv.cell_center(28, 22) + Vector3(0, 0.0, 0)],
		["f5_office", lv.cell_center(19, 27) + Vector3(0, 0.2, 0), lv.cell_center(10, 18) + Vector3(0, 3.0, 0)],
		["f6_upper", lv.cell_center(3, 29) + Vector3(0, 3.5, 0), lv.cell_center(14, 17) + Vector3(0, 3.0, 0)],
	]
	for sh in shots:
		view(p, sh[1], sh[2])
		await wait(0.4)
		p.vm.visible = false
		await snap(sh[0])
	# walk up the plank ramp onto the container (north)
	G.ghost = false
	p.global_position = lv.cell_center(25, 11) + Vector3(1.25, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0
	p.rotation.y = 0.0
	await wait(0.3)
	p.touch_move = Vector2(0, -1)
	await wait(3.0)
	p.touch_move = Vector2.ZERO
	print("RAMP player y after walking up: %.2f (container top 2.6), cell %s" % [p.global_position.y, lv.world_to_cell(p.global_position)])
	var on_deck := 0
	for e in G.enemies:
		if e.global_position.y > 2.0:
			on_deck += 1
	print("UNITS on decks: %d" % on_deck)
	get_tree().quit()
