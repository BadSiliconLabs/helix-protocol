extends Node
## Character close-ups. godot --resolution 1600x720 res://tests/model_shots.tscn -- <out>
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(p: Player, from: Vector3, at: Vector3) -> void:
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
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	for e in G.enemies.duplicate():
		e.queue_free()
	var lv: Level = G.level
	var base := lv.cell_center(30, 42)
	var kinds := ["warden", "shield", "marksman", "husk", "brute", "crawler"]
	for i in kinds.size():
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup(kinds[i], base + Vector3(-4.5 + i * 1.8, 0, 0))
		e.model.rotation.y = 0.35
	await wait(1.0)
	var p: Player = G.player
	p.vm.visible = false
	view(p, base + Vector3(0, 0.2, -5.0), base + Vector3(0, 1.0, 0))
	await wait(0.3)
	p.vm.visible = false
	await snap("m1_lineup")
	view(p, base + Vector3(-4.5 + 0.3, 0.3, -1.6), base + Vector3(-4.5, 1.5, 0))
	await wait(0.2)
	await snap("m2_warden")
	view(p, base + Vector3(0.9 + 0.3, 0.0, -1.7), base + Vector3(0.9, 1.1, 0))
	await wait(0.2)
	await snap("m3_husk")
	var ok: Npc = G.story.npcs.okafor
	view(p, ok.global_position + Vector3(0.6, 0.1, -1.8), ok.global_position + Vector3(0, 1.4, 0))
	await wait(0.2)
	await snap("m4_npc")
	p.vm.visible = true
	view(p, base + Vector3(6, 0, 0), base + Vector3(6, 1.5, -5))
	await wait(0.3)
	await snap("m5_vm")
	get_tree().quit()
