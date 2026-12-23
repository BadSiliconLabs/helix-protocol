extends Node
## Every creature on a flat backdrop (front, side, back), so holes and gaps
## show as background colour. godot --resolution 1280x720 res://tests/creature_shots.tscn -- <out> [r g b]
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
	var bg := Color(0.95, 0.95, 0.95) if a.size() < 4 else Color(float(a[1]), float(a[2]), float(a[3]))
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.5)
	G.god = true
	G.ai_off = true
	G.ghost = true
	G.hud.visible = false
	G.player.vm.visible = false
	var spot: Vector3 = G.level.cell_center(12, 5)
	# flat backdrop: no level, no sky, no fog
	G.level.visible = false
	for grp in ["props", "pickups", "fixtures"]:
		for n in get_tree().get_nodes_in_group(grp):
			(n as Node3D).visible = false
	for n in G.main.world.get_children():
		if n is Spawner:
			(n as Node3D).visible = false
	G.main.sky.visible = false
	var env: Environment = G.main.world_env
	env.background_color = bg
	env.fog_enabled = false
	env.glow_enabled = false
	# the vignette overlay too
	for n in G.main.get_children():
		if n is CanvasLayer and (n as CanvasLayer).layer == 1:
			(n as CanvasLayer).visible = false
	var kinds: Array = ["warden", "husk", "brute", "crawler", "shield", "hunter", "marksman"]
	if a.size() == 2 or (a.size() > 4):
		kinds = a.slice(1) if a.size() == 2 else a.slice(4)
	for k in kinds:
		var e: Enemy = Ooze.new() if (k as String).begins_with("ooze") else Enemy.new()
		G.main.world.add_child(e)
		e.setup(k, spot)
		await wait(0.6)
		var h: float = {"brute": 1.4, "hunter": 1.4, "crawler": 0.45}.get(k, 1.1)
		if (k as String).begins_with("ooze"):
			h = 0.6
		var dist := 1.9 if k != "brute" and k != "hunter" else 2.6
		var c := e.global_position + Vector3(0, h, 0)
		var fwd: Vector3 = -e.model.global_transform.basis.z if e.model else Vector3.FORWARD
		fwd.y = 0
		fwd = fwd.normalized()
		var side := fwd.cross(Vector3.UP)
		for v in [["front", fwd], ["side", side], ["back", -fwd + side * 0.6]]:
			G.player.vm.visible = false
			view(c + (v[1] as Vector3).normalized() * dist + Vector3(0, 0.25, 0), c)
			await wait(0.15)
			await snap("%s_%s" % [k, v[0]])
		e.queue_free()
		await wait(0.1)
	get_tree().quit()
