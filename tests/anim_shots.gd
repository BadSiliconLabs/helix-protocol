extends Node
## Gait screenshots: godot --resolution 1400x700 res://tests/anim_shots.tscn -- <out>
var out := "user://shots"
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	G.settings.light = "classic"
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(3.5)
	G.hud.visible = false
	G.ghost = true
	var p: Player = G.player
	var lv: Level = G.level
	var w := Enemy.new()
	G.main.world.add_child(w)
	w.setup("warden", lv.cell_center(9, 7))
	var h := Enemy.new()
	G.main.world.add_child(h)
	h.setup("husk", lv.cell_center(15, 7))
	p.global_position = lv.cell_center(12, 3) + Vector3(0, 0.3, 0)
	p.yaw = PI
	p.pitch = -0.2
	p.vm.visible = false
	await wait(0.3)
	w.alert()
	h.alert()
	for i in 4:
		await wait(0.3)
		p.vm.visible = false
		await snap("g%d" % i)
	get_tree().quit()
