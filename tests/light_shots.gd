extends Node
## Lighting showcase + cost probe:
##   godot --resolution 1600x720 res://tests/light_shots.tscn -- <out_dir> <classic|dynamic|high>

var out := "user://shots"
var mode := "dynamic"

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + mode + "_" + n + ".png")
	var vp := get_viewport()
	print("COST %s %s draws=%d shadow_draws=%d objs=%d" % [mode, n,
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)])

func look(p: Player, from: Vector3, at: Vector3) -> void:
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		mode = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	G.settings.light = mode
	G.touch_mode = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	G.main.start_game("ch1")
	await wait(4.5)
	G.ai_off = true
	G.hud.visible = false
	if args.size() > 2:
		G.level.lighting.shadow_budget = int(args[2])
		if G.level.lighting.sun and int(args[2]) == 0:
			G.level.lighting.sun.shadow_enabled = false
		for e in G.level.lighting.lamps:
			if e.light:
				e.light.shadow_enabled = false
	var p: Player = G.player
	var lv: Level = G.level
	var w: Enemy = null
	for e in G.enemies:
		if e.kind == "warden" and w == null:
			w = e
	# warden under a warehouse lamp (shadow on the floor)
	var c := lv.cell_center(23, 18)
	w.global_position = c + Vector3(0.6, 0, 0.8)
	w.model.rotation.y = 2.4
	await wait(0.4)
	look(p, c + Vector3(-3.5, 0, 4.5), c + Vector3(0.5, 0.4, 0.5))
	await wait(0.6)
	await snap("1_lamp")
	look(p, lv.cell_center(21, 15), lv.cell_center(32, 25) + Vector3(0, 1.2, 0))
	await wait(0.5)
	await snap("2_warehouse")
	# courtyard sun
	look(p, lv.cell_center(22, 10), lv.cell_center(32, 3) + Vector3(0, 0.5, 0))
	await wait(0.5)
	await snap("3_courtyard")
	# offices with flashlight on, toward a corner
	look(p, lv.cell_center(10, 6), lv.cell_center(16, 9) + Vector3(0, 0.6, 0))
	p.toggle_flashlight()
	await wait(0.5)
	print("FLASH visible=%s fwd=%s camfwd=%s mask=%d energy=%.1f" % [p.flashlight.is_visible_in_tree(), -p.flashlight.global_transform.basis.z, -p.cam.global_transform.basis.z, p.flashlight.light_cull_mask, p.flashlight.light_energy])
	await snap("4_flashlight")
	look(p, lv.cell_center(12, 3), lv.cell_center(12, 1) + Vector3(0, 1.4, 0))
	await wait(0.3)
	await snap("4b_flashwall")
	p.toggle_flashlight()
	# muzzle flash + explosion lighting in the lab corridor
	look(p, lv.cell_center(2, 21), lv.cell_center(10, 24) + Vector3(0, 1.4, 0))
	G.fx.explosion(lv.cell_center(7, 23) + Vector3(0, 0.3, 0))
	await wait(0.08)
	await snap("5_explosion")
	await wait(1.0)
	await snap("6_lab")
	look(p, lv.cell_center(42, 17), lv.cell_center(42, 23) + Vector3(0, 1.2, 0))
	await wait(0.5)
	await snap("7_exit")
	get_tree().quit()

