extends Node
## A chapter as dressed: views down corridors and across lit rooms, AI off.
## godot --resolution 1280x720 res://tests/chapter_shots.tscn -- <out> <level>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + n + ".png")
func look(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from - Vector3(0, 1.62, 0)
	p.velocity = Vector3.ZERO
	var d := at - from
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	G.no_autopause = true
	var args := OS.get_cmdline_user_args()
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game(args[1])
	await wait(2.5)
	G.god = true
	G.ai_off = true
	for e in G.enemies:
		if is_instance_valid(e):
			e.visible = false
	var lv: Level = G.level
	await snap("0_start")
	var corr: Array = Dress._corr.keys()
	corr.sort()
	var views := []
	# corridor views: from a corridor cell, look along its open axis
	var step := maxi(1, corr.size() / 4)
	for i in range(0, corr.size(), step):
		var c: Vector2i = corr[i]
		var ax := Vector3(1, 0, 0) if lv.is_solid(c.x, c.y - 1) or lv.is_solid(c.x, c.y + 1) else Vector3(0, 0, 1)
		if lv.is_solid(c.x + int(ax.x), c.y + int(ax.z)):
			ax = -ax
		var p := lv.cell_center(c.x, c.y) + Vector3(0, 1.62, 0)
		views.append(["corr%d" % views.size(), p, p + ax * 10.0 + Vector3(0, 0.2, 0)])
		if views.size() >= 4:
			break
	# room views: from each lamp, look across to the farthest open cell in a few directions
	var n := 0
	for L in lv.lights:
		if not L.has("cell") or n >= 5:
			continue
		var c: Vector2i = L.cell
		if Dress._corr.has(c):
			continue
		n += 1
		var best := Vector3.ZERO
		var bl := 0
		for d in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var k := 1
			while not lv.is_solid(c.x + d.x * k, c.y + d.y * k) and k < 12:
				k += 1
			if k > bl:
				bl = k
				best = Vector3(d.x, 0, d.y)
		var p := lv.cell_center(c.x, c.y) - best.normalized() * 1.0 + Vector3(0, 1.62, 0)
		views.append(["room%d" % n, p, p + best * 8.0 + Vector3(0, 0.3, 0)])
	for v in views:
		look(v[1], v[2])
		await wait(0.5)
		await snap(v[0])
	get_tree().quit()
