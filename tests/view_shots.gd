extends Node
## Screenshots from given views.
## godot --resolution 960x540 res://tests/view_shots.tscn -- <out> <level> <name>:<ex>,<ey>,<ez>:<lx>,<ly>,<lz> ...
## (eye and look-at in cells: x, height in metres, z)
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game(a[1])
	await wait(1.5)
	G.god = true
	G.ghost = true
	G.ai_off = true
	G.hud.visible = false
	for v in a.slice(2):
		var parts: PackedStringArray = v.split(":")
		var e := parts[1].split_floats(",")
		var l := parts[2].split_floats(",")
		var from := Vector3(e[0] * Level.CELL, e[1], e[2] * Level.CELL)
		var at := Vector3(l[0] * Level.CELL, l[1], l[2] * Level.CELL)
		var p: Player = G.player
		p.global_position = from - Vector3(0, 1.62, 0)
		var d := at - from
		p.yaw = atan2(-d.x, -d.z)
		p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		p.rotation.y = p.yaw
		p.head.rotation.x = p.pitch
		p.vm.visible = false
		await wait(0.5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0] + "/" + parts[0] + ".png")
	get_tree().quit()
