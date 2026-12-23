extends Node
## Views of every flight of stairs and ledge.
## godot --resolution 960x540 res://tests/heights_shots.tscn -- <out> [levels...]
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
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var lvls: Array = a.slice(1) if a.size() > 1 else ["ch1", "ch2", "ch3", "ch4", "ch5", "ch6", "ch7"]
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	for lvl in lvls:
		G.main.start_game(lvl)
		await wait(1.5)
		G.god = true
		G.ghost = true
		G.ai_off = true
		G.hud.visible = false
		var lv: Level = G.level
		var i := 0
		for st in lv.structures:
			if st.t != "ramp" or not (st.get("steps", false) or lv.def.get("heights", []).size() > 0 and float(st.h1) - float(st.h0) <= 3.01 and st.get("tex") == "planks"):
				continue
			var rr: Array = st.r
			var u: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}[st.up]
			var mid := lv.cell_center(int((rr[0] + rr[2]) / 2), int((rr[1] + rr[3]) / 2)) * Vector3(1, 0, 1)
			var side := Vector3(u.z, 0, -u.x)
			var eye := mid - u * 7.5 + side * 3.0 + Vector3(0, float(st.h0) + 1.7, 0)
			view(eye, mid + u * 2.0 + Vector3(0, float(st.h1) * 0.6, 0))
			G.player.vm.visible = false
			await wait(0.4)
			await snap("%s_st%d" % [lvl, i])
			# from the top, looking back down over the edge
			var top := mid + u * 6.0 - side * 2.0 + Vector3(0, float(st.h1) + 1.7, 0)
			view(top, mid - u * 4.0 + Vector3(0, float(st.h0), 0))
			G.player.vm.visible = false
			await wait(0.4)
			await snap("%s_st%db" % [lvl, i])
			i += 1
	get_tree().quit()
