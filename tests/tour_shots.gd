extends Node
## A visual tour: for each chapter, the start view plus one view per light
## zone (looking across it). godot --resolution 1280x720 res://tests/tour_shots.tscn -- <out> [levels...]
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from - Vector3(0, 1.62, 0)
	var d := at - from
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var lvls: Array = a.slice(1) if a.size() > 1 else ["ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7"]
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	for lvl in lvls:
		G.main.start_game(lvl)
		await wait(1.5)
		G.god = true
		G.ghost = true
		G.ai_off = true
		G.hud.visible = false
		G.player.vm.visible = false
		var lv: Level = G.level
		await wait(0.5)
		await snap("%s_0" % lvl)
		var i := 1
		for z in lv.def.get("light_zones", []):
			var c0 := lv.cell_center(int(z[0]), int(z[1]))
			var c1 := lv.cell_center(int(z[2]), int(z[3]))
			var h := lv.ceil_h(int((z[0] + z[2]) / 2), int((z[1] + z[3]) / 2))
			var eye := c0.lerp(c1, 0.15) + Vector3(0, minf(1.7, h * 0.6), 0) + Vector3(1.2, 0, 1.2)
			var at := c0.lerp(c1, 0.75) + Vector3(0, 1.0, 0)
			if c0.distance_to(c1) < 4.0:
				continue
			view(eye, at)
			G.player.vm.visible = false
			await wait(0.35)
			await snap("%s_%d" % [lvl, i])
			i += 1
			if i > 5:
				break
	get_tree().quit()
