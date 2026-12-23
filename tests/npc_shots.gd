extends Node
## Armed and unarmed NPCs on a flat backdrop: low ready, aiming, talking.
## godot --resolution 960x720 res://tests/npc_shots.tscn -- <out>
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
	G.main.start_game("sandbox")
	await wait(1.5)
	G.god = true
	G.ghost = true
	G.hud.visible = false
	G.player.vm.visible = false
	G.level.visible = false
	G.main.sky.visible = false
	for grp in ["props", "pickups", "fixtures"]:
		for n in get_tree().get_nodes_in_group(grp):
			(n as Node3D).visible = false
	for n in G.main.world.get_children():
		if n is Spawner:
			(n as Node3D).visible = false
	var env: Environment = G.main.world_env
	env.background_color = Color(0.93, 0.93, 0.93)
	env.fog_enabled = false
	env.glow_enabled = false
	for n in G.main.get_children():
		if n is CanvasLayer and (n as CanvasLayer).layer == 1:
			(n as CanvasLayer).visible = false
	var n := Npc.new()
	G.main.world.add_child(n)
	n.setup({"id": "t", "name": "T", "look": "guard", "x": 12, "z": 5, "yaw": 0.0, "col": Color.WHITE, "armed": true, "talk": []})
	await wait(1.0)
	var c := n.global_position + Vector3(0, 1.2, 0)
	var fwd: Vector3 = -n.model.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	for v in [["front", fwd + side * 0.4], ["side", side]]:
		view(c + (v[1] as Vector3).normalized() * 2.0 + Vector3(0, 0.2, 0), c)
		await wait(0.2)
		await snap("low_" + v[0])
	# aiming at something in front
	var tgt := Node3D.new()
	G.main.world.add_child(tgt)
	tgt.global_position = n.global_position + fwd * 8.0 + Vector3(0, 1.2, 0)
	for i in 40:
		n.aim_at = tgt
		await get_tree().process_frame
	for v in [["front", fwd + side * 0.4], ["side", side]]:
		view(c + (v[1] as Vector3).normalized() * 2.0 + Vector3(0, 0.2, 0), c)
		for i in 6:
			n.aim_at = tgt
			await get_tree().process_frame
		await snap("aim_" + v[0])
	get_tree().quit()
