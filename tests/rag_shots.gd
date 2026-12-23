extends Node
## Skinned ragdolls and dismemberment. godot --resolution 1600x720 res://tests/rag_shots.tscn -- <out>
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("ch4")
	await wait(1.0)
	G.god = true
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	for e in G.enemies.duplicate():
		e.queue_free()
	var base: Vector3 = G.level.cell_center(32, 41)
	var es: Array = []
	for i in 4:
		var e := Enemy.new()
		G.main.world.add_child(e)
		e.setup(["warden", "husk", "warden", "brute"][i], base + Vector3(-3.0 + i * 2.0, 0, 0))
		e.model.rotation.y = 0.0
		e.hp = 500
		es.append(e)
	await wait(0.4)
	var p: Player = G.player
	p.vm.visible = false
	p.global_position = base + Vector3(0, 0.3, 4.5)
	p.yaw = 0.0
	p.rotation.y = 0.0
	p.head.rotation.x = -0.25
	es[2].sever("arm_l", Vector3(-1, 0.3, 0), 3.0)
	es[3].sever("arm_r", Vector3(1, 0.3, 0), 3.0)
	await wait(0.6)
	p.vm.visible = false
	await snap("r1_severed")
	for e in es:
		e.take_damage(999, e.global_position + Vector3(0, 1.0, 0), Vector3(0, 0, -1))
	await wait(1.8)
	await snap("r2_ragdolls")
	get_tree().quit()
