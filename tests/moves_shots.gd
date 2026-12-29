extends Node
## The kick, the slide, the touch layout and the level-complete screen.
## godot --resolution 1280x720 res://tests/moves_shots.tscn -- <out>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.progress_path = "user://progress_test.cfg"
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(5.0)
	G.god = true
	var p: Player = G.player
	var yd: Vector3 = G.level.cell_center(4, 15)
	p.global_position = yd
	p.yaw = -PI * 0.5
	p._select("pistol")
	var e := Enemy.new()
	G.main.world.add_child(e)
	e.setup("warden", yd + Vector3(1.7, 0, 0))
	await wait(0.5)
	e.global_position = p.global_position + Vector3(1.7, 0, 0)
	p.want_kick = true
	for i in 3:
		await wait(0.07)
		await snap("kick%d" % i)
	e.queue_free()
	p.global_position = yd
	p.touch_move = Vector2(0, -1)
	await wait(0.7)
	p.touch_crouch = true
	await wait(0.25)
	await snap("slide")
	p.touch_crouch = false
	p.touch_move = Vector2.ZERO
	await wait(0.6)
	G.touch_mode = true
	for id in Mutations.ACTIVE:
		p.mutations[id] = 1
	var tc := TouchControls.new()
	G.hud.add_child(tc)
	await wait(0.3)
	await snap("touch")
	tc.queue_free()
	G.touch_mode = false
	G.main.start_game("sector7")
	await wait(1.0)
	G.main.level_complete()
	await wait(0.6)
	await snap("complete")
	G.main.to_menu()
	await wait(1.0)
	await snap("menu")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.progress_path))
	get_tree().quit()
