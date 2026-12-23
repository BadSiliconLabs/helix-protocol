extends Node
## Limb loss on a flat backdrop: arm off (stagger), leg off (topple), and a
## Warden downed with its back to a wall (slump). godot --resolution 960x720 res://tests/sever_shots.tscn -- <out>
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
	G.ai_off = true
	G.hud.visible = false
	G.player.vm.visible = false
	for grp in ["props", "pickups"]:
		for n in get_tree().get_nodes_in_group(grp):
			(n as Node3D).visible = false
	var env: Environment = G.main.world_env
	env.glow_enabled = false
	var lv: Level = G.level
	var spot := lv.cell_center(12, 5)
	# husk loses an arm
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", spot)
	await wait(0.5)
	h.sever("arm_l", Vector3(1, 0, 0), 6.0)
	await wait(0.12)
	view(spot + Vector3(0, 1.3, -2.2), spot + Vector3(0, 1.0, 0))
	G.player.vm.visible = false
	await wait(0.05)
	await snap("s1_arm_stagger")
	await wait(1.2)
	await snap("s2_arm_after")
	view(spot + Vector3(-1.6, 1.5, -1.0), spot + Vector3(0, 1.2, 0))
	await wait(0.1)
	await snap("s3_arm_stump")
	h.queue_free()
	# warden loses a leg
	var w := Enemy.new()
	G.main.world.add_child(w)
	w.setup("warden", spot)
	await wait(0.5)
	view(spot + Vector3(2.2, 1.2, -0.6), spot + Vector3(0, 0.8, 0))
	w.sever("leg_r", Vector3(0, 0, 1), 6.0)
	await wait(0.3)
	G.player.vm.visible = false
	await snap("s4_leg_falling")
	await wait(0.8)
	await snap("s5_leg_down")
	w.queue_free()
	# a warden downed with its back to the wall
	var wall_spot := lv.cell_center(12, 1) + Vector3(0, 0, -0.6)
	var w2 := Enemy.new()
	G.main.world.add_child(w2)
	w2.setup("warden", wall_spot)
	await wait(0.5)
	G.ai_off = false
	w2.go_down()
	await wait(1.8)
	view(wall_spot + Vector3(0.8, 1.2, 2.6), wall_spot + Vector3(0, 0.6, 0))
	G.player.vm.visible = false
	await wait(0.1)
	await snap("s6_slump")
	print("slumped=", w2.slumped)
	w2.queue_free()
	# a corpse: cut the arm and a leg off the ragdoll and let them fly
	G.ai_off = true
	var w3 := Enemy.new()
	G.main.world.add_child(w3)
	w3.setup("warden", spot)
	await wait(0.4)
	w3.take_damage(999.0, w3.global_position + Vector3(0, 1.2, 0), Vector3(0, 0, 1))
	await wait(1.5)
	var rd: Ragdoll = null
	for n in get_tree().get_nodes_in_group("ragdolls"):
		rd = n
	if rd:
		rd.sever_bone("arm_l", Vector3(-1, 0.5, 0) * 3.0)
		rd.sever_bone("thigh_r", Vector3(1, 0.5, 0) * 3.0)
		await wait(1.5)
		var c: Vector3 = (rd.bodies["chest"] as Node3D).global_position
		view(c + Vector3(0.5, 2.2, 2.8), c)
		G.player.vm.visible = false
		await wait(0.1)
		await snap("s7_corpse_cut")
		# how far does any skinned vertex sit from the body now? (stretching)
		var skin: SkinnedBody = rd.skin
		var far := 0.0
		for b in skin.bidx:
			if skin.hidden.has(b):
				var bg: Transform3D = skin.skel.global_transform * skin.skel.get_bone_global_pose(skin.bidx[b])
				far = maxf(far, bg.origin.distance_to(c))
		print("hidden bones within ", far, " m of the chest")
	# a living husk losing a leg: does anything stretch while it topples?
	var h2 := Enemy.new()
	G.main.world.add_child(h2)
	h2.setup("husk", spot + Vector3(3, 0, 0))
	await wait(0.4)
	h2.sever("leg_l", Vector3(0, 0, 1), 8.0)
	await wait(1.0)
	view(h2.global_position + Vector3(0, 1.5, 2.4), h2.global_position + Vector3(0, 0.3, 0))
	G.player.vm.visible = false
	await wait(0.1)
	await snap("s8_husk_leg")
	get_tree().quit()
