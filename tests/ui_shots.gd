extends Node
## UI screenshots: menu, level select, in-game HUD (desktop + touch), pause, a data log.
## godot --resolution 1600x720 res://tests/ui_shots.tscn -- <out>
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
	await wait(1.5)
	await snap("u1_menu")
	G.main._show_levels()
	await wait(0.4)
	await snap("u2_levels")
	G.main.start_game("ch4")
	await wait(9.0)
	G.god = true
	G.player.health = 64
	G.player.armor = 35
	await snap("u3_hud")
	G.main.toggle_pause()
	await wait(0.4)
	await snap("u4_pause")
	G.main.toggle_pause()
	await wait(0.3)
	G.story.read_log("HARBOR NOTICE BOARD", G.story.def.logs[0].text)
	await wait(0.4)
	await snap("u5_log")
	G.hud.close_overlay()
	get_tree().paused = false
	G.touch_mode = true
	G.main.start_game("ch4")
	await wait(9.0)
	await snap("u6_touch")
	get_tree().quit()
