extends Node
## Poly Haven models in a row on a plain floor, with their sizes.
## godot --resolution 1280x720 res://tests/poly_gallery.tscn -- <out>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	var root := Node3D.new()
	add_child(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	root.add_child(sun)
	var x := 0.0
	for k in PolyModels.MAP:
		var md := PolyModels.get_model(k)
		var ab: AABB = md[1]
		print("%-10s %-24s size %s" % [k, PolyModels.MAP[k], ab.size])
		var mi := MeshInstance3D.new()
		mi.mesh = md[0]
		var sc := 1.0 / maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
		mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3(x, 0, 0) - ab.get_center() * sc)
		for si in mi.mesh.get_surface_count():
			(mi.mesh.surface_get_material(si) as ShaderMaterial).set_shader_parameter("amb", Color(0.6, 0.6, 0.6))
		root.add_child(mi)
		x += 1.3
	cam.position = Vector3(x * 0.5 - 0.65, 1.6, 6.5)
	cam.look_at(Vector3(x * 0.5 - 0.65, 0, 0))
	cam.fov = 75
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png(out + "/gallery.png")
	get_tree().quit()
