extends Node
## A supply drop coming down and landed. godot --resolution 960x540 res://tests/drop_shots.tscn -- <out>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func look(at: Vector3) -> void:
	var p: Player = G.player
	var d := at - (p.global_position + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("island")
	await wait(1.5)
	G.god = true
	G.ai_off = true
	G.hud.visible = false
	var rd: RoamDirector = null
	for n in G.main.world.get_children():
		if n is RoamDirector:
			rd = n
	rd.supply_drop()
	var sd: SupplyDrop = null
	for n in G.main.world.get_children():
		if n is SupplyDrop:
			sd = n
	await wait(6.0)
	look(sd.global_position)
	G.player.vm.visible = false
	await wait(0.2)
	await snap("falling")
	for i in 200:
		await wait(0.1)
		if sd.landed:
			break
	await wait(6.0)
	look(sd.global_position + Vector3(0, 6, 0))
	await wait(0.2)
	await snap("landed")
	# up close
	G.ghost = true
	G.player.global_position = sd.global_position + Vector3(6, 0.5, 5)
	look(sd.global_position + Vector3(0, 1, 0))
	await wait(0.5)
	await snap("close")
	G.hud.visible = true
	G.hud.toggle_map()
	await wait(0.3)
	await snap("map")
	get_tree().quit()
