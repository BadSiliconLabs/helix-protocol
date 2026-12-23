extends Node
## Weapons in hand + every prop and pickup lined up in the sandbox hall.
## godot --resolution 1280x720 res://tests/gallery_shots.tscn -- <out>
var out := ""
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
func view(from: Vector3, at: Vector3) -> void:
	var p: Player = G.player
	p.global_position = from
	var d := at - (from + Vector3(0, 1.62, 0))
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.rotation.y = p.yaw
	p.head.rotation.x = p.pitch
func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("sandbox")
	await wait(1.5)
	G.god = true
	G.ai_off = true
	G.hud.visible = false
	var lv: Level = G.level
	var p: Player = G.player
	view(lv.cell_center(12, 6), lv.cell_center(12, 2) + Vector3(0, 1.3, 0))
	for k in ["pistol", "smg", "shotgun", "tether", "cutter", "detonator"]:
		p.weapons[k].owned = true
		if k != "tether":
			p.secondary = k
		p.cur = "x" if k != "pistol" else "smg"
		p.cur = ""
		p.cur = "tether" if k != "tether" else "pistol"
		p._select(k)
		await wait(0.9)
		await snap("w_" + k)
	# close-ups of each gun model (world materials), three-quarter side view
	p.vm.visible = false
	view(lv.cell_center(12, 6), lv.cell_center(12, 2) + Vector3(0, 1.3, 0))
	await wait(0.2)
	var cam: Camera3D = p.cam
	for k in ["pistol", "smg", "shotgun", "tether", "cutter", "detonator"]:
		var d: Dictionary = GunModels.build(k)
		var holder := Node3D.new()
		G.main.world.add_child(holder)
		var mi := MeshInstance3D.new()
		mi.mesh = d.body
		holder.add_child(mi)
		for mm in Mk.apply(mi, false):
			mm.set_shader_parameter("amb", Color(0.55, 0.55, 0.58))
		for part in d.get("parts", {}):
			var pm := MeshInstance3D.new()
			pm.mesh = d[part]
			pm.position = d.parts[part]
			holder.add_child(pm)
			for mm in Mk.apply(pm, false):
				mm.set_shader_parameter("amb", Color(0.55, 0.55, 0.58))
		var dist: float = {"pistol": 0.24, "smg": 0.55, "shotgun": 0.8, "tether": 0.45, "cutter": 0.45, "detonator": 0.3}[k]
		var ct := cam.global_transform
		holder.global_transform = Transform3D(ct.basis * Basis(Vector3.UP, PI * 0.5 + 0.35) * Basis(Vector3.RIGHT, 0.12), ct.origin - ct.basis.z * dist - ct.basis.y * dist * 0.1)
		await wait(0.2)
		await snap("m_" + k)
		holder.queue_free()
	# each prop on its own, close up (ghost: the camera stays put)
	G.ghost = true
	var kinds := ["crate", "barrel", "cardboard", "block", "can", "pipe", "cabinet", "desk", "chair", "cell", "charge", "plate", "shield", "saw"]
	var spot := lv.cell_center(12, 4)
	for k in kinds:
		var pr := Prop.new()
		G.main.world.add_child(pr)
		pr.setup(k, spot)
		pr.freeze = true
		pr.global_position = Vector3(spot.x, pr.global_position.y, spot.z)
		pr.rotation = Vector3(0, 0.6, 0)
		var dist := maxf(0.6, pr.radius * 1.7)
		p.vm.visible = false
		view(spot + Vector3(dist * 0.55, -1.62 + pr.global_position.y - spot.y + dist * 0.35, dist), pr.global_position)
		await wait(0.25)
		await snap("p_" + k)
		pr.queue_free()
	var pks := ["health", "armor", "ammo", "grenade", "medcase", "gene", "pistol", "smg", "shotgun", "tether", "cutter", "detonator"]
	for i in pks.size():
		G.main.spawn_pickup(pks[i], spot + Vector3((i % 6) * 0.7 - 1.75, 0, (i / 6) * 0.9))
	await wait(0.5)
	p.vm.visible = false
	view(spot + Vector3(0, -0.6, 2.6), spot + Vector3(0, 0.4, 0.4))
	await wait(0.3)
	await snap("p_pickups")
	get_tree().quit()
