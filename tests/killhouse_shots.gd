extends Node
## Kill House in play: HUD (minimap, clock), laser dot, a wall shot up.
## godot --resolution 1280x720 res://tests/killhouse_shots.tscn -- <out>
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
	G.main.start_game("killhouse")
	await wait(2.5)
	G.god = true
	G.ai_off = true
	var lv: Level = G.level
	var p: Player = G.player
	p.give_all()
	p._select("smg")
	await wait(1.0)
	await snap("start")
	# shoot up the wall ahead: a burst's worth of marks in a cluster
	var o := p.cam.global_position
	var fwd := -p.cam.global_transform.basis.z
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 70:
		var d := (fwd + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.08, 0.1), rng.randf_range(-0.12, 0.12))).normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 40.0, G.L_WORLD)
		var r: Dictionary = lv.get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty():
			G.fx.decal(r.position, r.normal)
	await wait(0.15)
	await snap("shot")
	await wait(1.5)
	await snap("shot2")
	# a corridor view down the house
	look(lv.cell_center(12, 15) + Vector3(0, 1.62, 0), lv.cell_center(12, 8) + Vector3(0, 1.2, 0))
	await wait(0.6)
	await snap("corridor")
	look(lv.cell_center(20, 21) + Vector3(0, 1.62, 0), lv.cell_center(27, 15) + Vector3(0, 2.0, 0))
	await wait(0.6)
	await snap("room")
	get_tree().quit()
