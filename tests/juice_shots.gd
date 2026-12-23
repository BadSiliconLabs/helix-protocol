extends Node
## godot --resolution 1280x720 res://tests/juice_shots.tscn -- <out>
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.5)
	G.ai_off = true
	G.god = true
	var p: Player = G.player
	var lv: Level = G.level
	p.global_position = lv.cell_center(12, 7)
	p.yaw = 0.0
	p.rotation.y = 0.0
	await wait(0.5)
	G.main.explode(lv.cell_center(12, 3) + Vector3(0, 0.3, 0), 3.0, 0.0)
	await wait(0.12)
	await snap("j1_blast")
	await wait(1.6)
	await snap("j2_scorch")
	for i in 40:
		p.sprinting = true
		p.velocity = Vector3(0, p.velocity.y, -7)
		await get_tree().process_frame
	await snap("j3_sprint")
	p.sprinting = false
	p.velocity = Vector3.ZERO
	G.god = false
	p.health = 10.0
	await wait(2.0)
	await snap("j4_hurt")
	get_tree().quit()
