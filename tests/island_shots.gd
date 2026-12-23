extends Node
## Views of the island. godot --resolution 960x540 res://tests/island_shots.tscn -- <out>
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
	out = OS.get_cmdline_user_args()[0]
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("island")
	await wait(1.5)
	G.god = true
	G.ghost = true
	G.ai_off = true
	G.hud.visible = false
	var lv: Level = G.level
	var P: Vector3 = G.player.global_position
	var views := [
		["start", P + Vector3(0, 1.7, 0), P + Vector3(0, 3, -40)],
		["aerial", Vector3(140, 70, 260), Vector3(140, 0, 130)],
		["aerial2", Vector3(30, 50, 30), Vector3(140, 0, 150)],
	]
	# each landmark: from a little way off
	var marks := {}
	for st in lv.structures:
		if st.t == "platform" and float(st.h) > 8.0:
			marks["lighthouse"] = lv.cell_center(st.r[0], st.r[1])
	for r in lv.def.heights:
		marks["h%d" % marks.size()] = lv.cell_center(int((r[0] + r[2]) / 2), int((r[1] + r[3]) / 2))
	for z in lv.h:
		for x in lv.w:
			if lv.ch(x, z) == "D" and not marks.has("door%d" % (x / 30)):
				marks["door%d" % (x / 30)] = lv.cell_center(x, z)
	for k in marks:
		var m: Vector3 = marks[k]
		views.append([k, m + Vector3(14, 6, 16), m + Vector3(0, 1.5, 0)])
	for v in views:
		view(v[1], v[2])
		G.player.vm.visible = false
		await wait(0.5)
		await snap(v[0])
	get_tree().quit()
