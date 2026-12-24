extends Node
## The tether toys: canister and shock cell, at rest, in the air, going off.
## godot --resolution 960x540 res://tests/toy_shots.tscn -- <out>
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
func prop(k: String, p: Vector3) -> Prop:
	var pr := Prop.new()
	G.main.world.add_child(pr)
	pr.setup(k, p)
	await get_tree().physics_frame
	pr.global_position = p
	return pr
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	var lv: Level = G.level
	var c := lv.cell_center(12, 14)
	await prop("canister", c + Vector3(-1.0, 0.4, 0))
	await prop("shockcell", c + Vector3(0.0, 0.3, 0))
	await prop("pipe", c + Vector3(1.0, 0.1, 0.3))
	await prop("saw", c + Vector3(2.0, 0.1, -0.3))
	await wait(1.0)
	look(c + Vector3(0.5, 1.4, 3.2), c + Vector3(0.5, 0.2, 0))
	G.player.vm.visible = false
	await wait(0.3)
	await snap("toys")
	# lightning through a group
	var ws: Array = []
	for o in [Vector3(-2, 0, -5), Vector3(0, 0, -6), Vector3(2, 0, -5.5), Vector3(1, 0, -8)]:
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup("warden", c + o)
		e.hp = 900.0
		ws.append(e)
	await wait(0.6)
	var sc := await prop("shockcell", c + Vector3(-1.5, 0.3, -4.0))
	look(c + Vector3(0, 2.0, 2.0), c + Vector3(0, 1.0, -6.0))
	G.player.vm.visible = false
	await wait(0.2)
	sc.discharge(sc.global_position)
	await wait(0.05)
	await snap("lightning")
	await wait(0.6)
	await snap("stunned")
	# a canister rocket
	var can := await prop("canister", c + Vector3(-6, 1.2, 2))
	can.launch_rocket(Vector3(1, 0.15, -0.2).normalized(), 14.0)
	look(c + Vector3(-3, 2.0, 7.0), c + Vector3(-2, 1.5, 0.5))
	G.player.vm.visible = false
	await wait(0.35)
	await snap("rocket")
	get_tree().quit()
