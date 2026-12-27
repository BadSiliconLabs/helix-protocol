extends Node
## Surface: one view per beat, AI off.
## godot --resolution 1280x720 res://tests/sector7_shots.tscn -- <out>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func look(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from - Vector3(0, 1.62, 0)
	var d := at - from
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("yard7")
	await wait(2.5)
	G.god = true
	G.ai_off = true
	for e in G.enemies:
		if is_instance_valid(e):
			e.visible = false
	var shots := [
		["1_out", Vector3(11.25, 1.62, 68.5), Vector3(93.75, 14.0, 13.75)],
		["2_yard", Vector3(8.0, 1.62, 66.0), Vector3(27.5, 1.5, 34.0)],
		["3_wreck", Vector3(27.5, 1.62, 44.0), Vector3(27.5, 2.0, 30.0)],
		["4_pump", Vector3(56.0, 1.62, 61.0), Vector3(72.0, 3.0, 56.0)],
		["5_mezz", Vector3(58.0, 5.62, 55.0), Vector3(70.0, 3.0, 65.0)],
		["6_catwalk", Vector3(66.25, 5.62, 48.0), Vector3(50.0, 1.0, 20.0)],
		["7_catwalk2", Vector3(67.5, 5.62, 44.0), Vector3(67.5, 5.0, 15.0)],
		["8_containers", Vector3(70.0, 1.62, 8.0), Vector3(40.0, 1.5, 20.0)],
		["9_mast", Vector3(72.0, 1.62, 15.0), Vector3(93.75, 12.0, 13.75)],
		["10_pad", Vector3(84.0, 4.62, 20.0), Vector3(99.0, 3.5, 24.0)],
	]
	for s in shots:
		look(s[1], s[2])
		await wait(0.5)
		await snap(s[0])
	get_tree().quit()
