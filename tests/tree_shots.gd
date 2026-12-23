extends Node
## Woods close-ups. godot --resolution 1280x720 res://tests/tree_shots.tscn -- <out> [level]
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var lvl := a[1] if a.size() > 1 else "ch5"
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game(lvl)
	await wait(1.0)
	G.god = true
	G.ghost = true
	G.ai_off = true
	G.hud.visible = false
	var lv: Level = G.level
	var views: Array = [[Vector2(20, 50), Vector2(30, 40), 1.0], [Vector2(8, 34), Vector2(22, 44), 1.0], [Vector2(40, 56), Vector2(30, 44), 6.0], [Vector2(28, 42), Vector2(30, 40), 0.5]]
	if lvl == "ch4":
		views = [[Vector2(20, 10), Vector2(30, 20), 1.0], [Vector2(40, 30), Vector2(30, 20), 5.0]]
	if lvl == "ch7":
		views = [[Vector2(4, 26), Vector2(30, 28), 0.0], [Vector2(24, 28), Vector2(56, 28), 0.0], [Vector2(22, 52), Vector2(32, 54), 0.5],
			[Vector2(31, 54), Vector2(33, 54), -2.4], [Vector2(62, 44), Vector2(72, 20), 0.0], [Vector2(64, 14), Vector2(80, 14), 12.0],
			[Vector2(84, 34), Vector2(66, 20), 8.0], [Vector2(60, 52), Vector2(70, 52), 0.0]]
	if lvl == "ch6":
		views = [[Vector2(12, 31), Vector2(5, 37), 0.0], [Vector2(42, 19), Vector2(46, 24), 1.5], [Vector2(61, 27), Vector2(61, 42), 0.5],
			[Vector2(38, 30), Vector2(50, 40), 4.0], [Vector2(70, 47), Vector2(85, 42), 0.0], [Vector2(46, 22), Vector2(46, 26), 1.0],
			[Vector2(20, 39), Vector2(30, 40), 0.4], [Vector2(30, 6), Vector2(40, 12), 0.0]]
	var i := 0
	for v in views:
		var f: Vector2 = v[0]
		var t: Vector2 = v[1]
		var fp := Vector3((f.x + 0.5) * lv.CELL, 0, (f.y + 0.5) * lv.CELL)
		fp.y = lv.terrain_h(fp.x, fp.z) + float(v[2])
		var tp := Vector3((t.x + 0.5) * lv.CELL, 0, (t.y + 0.5) * lv.CELL)
		tp.y = lv.terrain_h(tp.x, tp.z) + 2.5
		view(fp, tp)
		G.player.vm.visible = false
		await wait(0.5)
		G.player.vm.visible = false
		await snap("t%d" % i)
		i += 1
	get_tree().quit()
