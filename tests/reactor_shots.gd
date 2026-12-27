extends Node
## Reactor Ring: one view per beat, AI off.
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
	G.main.start_game("reactor")
	await wait(2.5)
	G.god = true
	G.ai_off = true
	for e in G.enemies:
		if is_instance_valid(e):
			e.visible = false
	var shots := [
		["1_lobby", Vector3(50.0, 1.62, 77.0), Vector3(50.0, 1.4, 66.0)],
		["2_reveal", Vector3(50.0, 1.62, 63.0), Vector3(55.0, -1.0, 40.0)],
		["3_ring", Vector3(26.25, 1.62, 66.25), Vector3(26.25, 1.5, 30.0)],
		["4_ringN", Vector3(28.0, 1.62, 18.75), Vector3(60.0, 1.8, 18.75)],
		["5_stairtop", Vector3(55.0, 1.62, 21.0), Vector3(52.0, -4.0, 40.0)],
		["6_hall", Vector3(36.0, -4.38, 58.0), Vector3(50.0, -1.0, 40.0)],
		["7_core", Vector3(60.0, -4.38, 30.0), Vector3(48.0, 1.0, 44.0)],
		["8_bridge", Vector3(65.0, 1.62, 42.5), Vector3(36.0, 1.0, 42.5)],
		["9_coolant", Vector3(21.0, 1.62, 32.0), Vector3(11.0, 1.2, 40.0)],
		["10_exit", Vector3(71.0, 1.62, 42.5), Vector3(82.0, 1.2, 42.5)],
	]
	for s in shots:
		look(s[1], s[2])
		await wait(0.5)
		await snap(s[0])
	get_tree().quit()
