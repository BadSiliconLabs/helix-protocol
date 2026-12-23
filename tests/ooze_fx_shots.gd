extends Node
## Ooze liquid behaviour: the pseudopod rope, two merging, a bud pinching off.
## godot --resolution 1280x720 res://tests/ooze_fx_shots.tscn -- <out>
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
	var lv: Level = G.level
	var c := lv.cell_center(12, 5)
	# the lash, side on
	var a := Ooze.new()
	G.main.world.add_child(a)
	a.setup("ooze", c)
	var dummy := Node3D.new()
	G.main.world.add_child(dummy)
	dummy.global_position = c + Vector3(-2.8, 1.0, 0)
	await wait(0.4)
	G.ai_off = true
	a._lash(dummy)
	await wait(0.27)
	view(c + Vector3(-1.3, 1.6, 3.6), c + Vector3(-1.3, 0.8, 0))
	G.player.vm.visible = false
	await snap("f1_lash")
	await wait(0.6)
	# a colony: three brains flocking inside one shared gel mass
	var b := Ooze.new()
	G.main.world.add_child(b)
	b.setup("ooze", c + Vector3(1.6, 0, 0.4))
	var b2 := Ooze.new()
	G.main.world.add_child(b2)
	b2.setup("ooze_small", c + Vector3(0.8, 0, -1.2))
	G.ai_off = false
	await wait(2.0)
	view(c + Vector3(1.0, 2.2, 4.2), c + Vector3(0.8, 0.4, -0.3))
	G.player.vm.visible = false
	await wait(0.1)
	await snap("f2_colony")
	# death: burst, slump, puddle
	a._die(Vector3.UP, 100.0)
	await wait(0.18)
	await snap("f3_death_burst")
	await wait(0.9)
	await snap("f3b_death_puddle")
	var big: Ooze = b
	# a bud pinching off
	G.ai_off = false
	big.bud_cd = 0.0
	big.body_hp = big.body_max * 0.3
	for i in 12:
		if big.bud != null:
			break
		big.take_damage(1.0, big.center() + Vector3(big.radius * 0.75, 0.2, 0.0), Vector3(0, 0, -1))
	await wait(0.3)
	view(big.global_position + Vector3(0, 1.8, 3.6), big.global_position + Vector3(0, 0.6, 0))
	G.player.vm.visible = false
	await snap("f4_budding")
	print("bud: ", big.bud != null)
	# inside the jelly
	G.ghost = false
	G.player.global_position = big.global_position + Vector3(0, -0.3, 0)
	G.player.pitch = -0.2
	await wait(0.4)
	G.hud.visible = true
	G.player.vm.visible = true
	await wait(0.1)
	await snap("f5_inside")
	get_tree().quit()
