extends Node
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	G.ghost = true
	G.ai_off = true
	G.hud.visible = false
	var lv: Level = G.level
	G.player.vm.visible = false
	view(lv.cell_center(10, 53) + Vector3(0, 0.3, 0), lv.cell_center(11, 61) + Vector3(0, 0.6, 0))
	await wait(0.6)
	G.player.vm.visible = false
	await snap("c1_cistern")
	var ok: Npc = G.story.npcs.okafor
	ok.talk_t = 5.0
	view(ok.global_position + Vector3(0.0, 0.05, -1.25), ok.global_position + Vector3(0, 1.55, 0))
	await wait(0.4)
	await snap("c2_face")
	view(ok.global_position + Vector3(-0.9, -0.3, -0.9), ok.global_position + Vector3(-0.2, 0.9, 0))
	await wait(0.2)
	await snap("c3_hands")
	get_tree().quit()
