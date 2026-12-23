extends Node
## Every UI screen at one window size. godot --resolution WxH res://tests/ui_audit.tscn -- <out> <tag> [touch]
var out := ""
var tag := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, n])
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	tag = a[1]
	if a.size() > 2:
		G.touch_mode = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(1.0)
	await snap("menu")
	G.main._show_levels()
	await wait(0.3)
	await snap("levels")
	G.main._open_options("menu")
	await wait(0.3)
	await snap("options")
	G.main._close_options()
	G.main.start_game("ch4")
	await wait(8.0)
	G.god = true
	G.player.health = 100
	G.player.armor = 100
	G.player.genes = 12
	await snap("hud")
	G.hud.toggle_inventory()
	await wait(0.8)
	await snap("inventory")
	G.hud.close_inventory()
	await wait(0.2)
	G.hud.open_helix(get_tree().get_nodes_in_group("helix_station")[0])
	await wait(0.3)
	await snap("helix")
	G.hud.close_helix()
	await wait(0.2)
	G.main.toggle_pause()
	await wait(0.3)
	await snap("pause")
	G.main.toggle_pause()
	G.story.read_log("SECTOR 7 PERSONNEL MEMO", G.story.def.logs[1].text)
	await wait(0.3)
	await snap("log")
	G.hud.close_overlay()
	get_tree().paused = false
	G.main.level_complete()
	await wait(0.5)
	await snap("complete")
	G.main.start_game("sandbox")
	await wait(3.0)
	G.hud.toggle_spawn_menu()
	await wait(0.3)
	await snap("spawn")
	G.hud.toggle_spawn_menu()
	G.player.take_damage(999, G.player.global_position)
	await wait(2.5)
	await snap("death")
	get_tree().quit()
