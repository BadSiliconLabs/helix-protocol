extends Node
## Viewmodels (pistol, rifle), the scope, the props.
## godot --resolution 1280x720 res://tests/weapon_shots.tscn -- <out>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("killhouse")
	await wait(2.5)
	G.god = true
	G.ai_off = true
	var p: Player = G.player
	var lv: Level = G.level
	p.secondary = ""
	p.give_item("pistol")
	await wait(0.2)
	p._select("pistol")
	await wait(1.0)
	await snap("pistol")
	p.give_item("rifle")
	await wait(0.2)
	p._select("rifle")
	await wait(1.0)
	await snap("rifle")
	# look at someone, scope in
	var e: Enemy = null
	for x in G.enemies:
		if is_instance_valid(x):
			e = x
			break
	p.global_position = lv.cell_center(4, 20) + Vector3(0, 0.1, 0)
	var t := lv.cell_center(4, 13) + Vector3(0, 1.4, 0)
	var en := Enemy.new()
	G.main.world.add_child(en)
	en.setup("warden", lv.cell_center(4, 14))
	await wait(0.4)
	var aim := t - p.cam.global_position
	p.yaw = atan2(-aim.x, -aim.z)
	p.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
	p.touch_scope = true
	await wait(1.0)
	await snap("scope")
	p.touch_scope = false
	await wait(0.6)
	# the props up close
	G.ghost = true
	for pr in get_tree().get_nodes_in_group("props"):
		pr.queue_free()
	var base := lv.cell_center(12, 22)
	var x := -2.4
	for k in ["crate", "barrel", "cardboard", "cabinet", "desk", "chair", "canister"]:
		var pr := Prop.new()
		G.main.world.add_child(pr)
		pr.setup(k, base + Vector3(x, 0, 0))
		x += 1.2
	for k in ["ammo", "health", "grenade", "rifle", "pistol"]:
		G.main.spawn_pickup(k, base + Vector3(x - 8.6, 0.2, 1.6))
		x += 0.9
	await wait(1.5)
	p.global_position = base + Vector3(1.2, 0.4, 4.6)
	p.yaw = 0.0
	p.pitch = -0.25
	p.rotation.y = 0.0
	p.head.rotation.x = -0.25
	p.vm.visible = false
	G.hud.visible = false
	await wait(0.6)
	await snap("props")
	get_tree().quit()
