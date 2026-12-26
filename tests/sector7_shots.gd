extends Node
## Sector 7 Intake: one view per space, AI off.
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
	G.main.start_game("sector7")
	await wait(2.5)
	G.god = true
	G.ai_off = true
	for e in G.enemies:
		if is_instance_valid(e):
			e.visible = false
	var shots := [
		["airlock", Vector3(7.5, 1.62, 54.0), Vector3(7.5, 1.4, 46.0)],
		["checkpoint", Vector3(6.0, 1.62, 44.0), Vector3(15.0, 1.3, 36.0)],
		["gate", Vector3(9.0, 1.62, 41.0), Vector3(22.0, 1.4, 39.0)],
		["corridor", Vector3(23.5, 1.62, 38.8), Vector3(50.0, 1.8, 38.8)],
		["corridor2", Vector3(51.25, 1.62, 38.0), Vector3(51.25, 1.6, 22.0)],
		["stairs", Vector3(50.0, 1.62, 21.0), Vector3(50.0, -2.0, 7.0)],
		["control", Vector3(57.0, -1.38, 6.5), Vector3(68.0, -2.0, 15.0)],
		["window", Vector3(64.0, -1.38, 12.0), Vector3(68.0, -5.5, 30.0)],
		["passage", Vector3(78.5, -1.38, 8.8), Vector3(87.0, -1.5, 8.8)],
		["shaft", Vector3(86.25, -1.4, 13.0), Vector3(86.25, -6.0, 30.0)],
		["chamber", Vector3(80.5, -5.88, 46.0), Vector3(66.0, -4.0, 25.0)],
		["chamber2", Vector3(58.0, -5.88, 47.0), Vector3(68.0, -3.0, 18.0)],
	]
	for s in shots:
		look(s[1], s[2])
		await wait(0.5)
		await snap(s[0])
	get_tree().quit()
