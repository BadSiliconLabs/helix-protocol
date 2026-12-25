class_name Pickup
extends Node3D
## Floating item. Collected by walking over it.

var kind := ""
var t := 0.0
var model: Node3D
var light := Color.WHITE
## seconds before it can be collected (dropped weapons)
var delay := 0.0


func setup(k: String, pos: Vector3) -> void:
	kind = k
	position = pos
	add_to_group("pickups")
	t = randf() * 6.0
	light = (G.level.sample_light(pos) as Color) * 1.3 + Color(0.1, 0.1, 0.1)
	model = Node3D.new()
	add_child(model)
	if _modelled(k):
		Lighting.apply_layer(model, G.level.layer_at(pos))
		return
	match k:
		"health":
			_p(Vector3(0.5, 0.26, 0.32), Vector3.ZERO, Color(0.85, 0.87, 0.85))
			_g(Vector3(0.3, 0.03, 0.08), Vector3(0, 0.14, 0), Color(0.3, 1.0, 0.75))
			_g(Vector3(0.08, 0.03, 0.22), Vector3(0, 0.14, 0), Color(0.3, 1.0, 0.75))
		"armor":
			_p(Vector3(0.24, 0.46, 0.24), Vector3.ZERO, Color(0.2, 0.24, 0.26))
			_g(Vector3(0.26, 0.08, 0.26), Vector3(0, 0.05, 0), Color(0.3, 0.8, 1.0))
			_p(Vector3(0.12, 0.06, 0.12), Vector3(0, 0.26, 0), Color(0.6, 0.6, 0.6))
		"ammo":
			_p(Vector3(0.42, 0.24, 0.26), Vector3.ZERO, Color(0.35, 0.38, 0.2))
			_p(Vector3(0.44, 0.05, 0.28), Vector3(0, 0.04, 0), Color(0.75, 0.6, 0.25))
		"gene":
			_g(Vector3(0.1, 0.26, 0.1), Vector3.ZERO, Color(0.4, 1.0, 0.7))
			_p(Vector3(0.14, 0.05, 0.14), Vector3(0, 0.15, 0), Color(0.6, 0.62, 0.64))
			_p(Vector3(0.14, 0.05, 0.14), Vector3(0, -0.15, 0), Color(0.6, 0.62, 0.64))
			_g(Vector3(0.03, 0.2, 0.03), Vector3(0.09, 0, 0), Color(0.95, 0.5, 1.0))
		"pistol":
			_p(Vector3(0.06, 0.07, 0.26), Vector3.ZERO, Color(0.24, 0.25, 0.27))
			_p(Vector3(0.05, 0.14, 0.07), Vector3(0, -0.09, 0.08), Color(0.13, 0.13, 0.14))
		"tether":
			_p(Vector3(0.13, 0.12, 0.3), Vector3.ZERO, Color(0.46, 0.48, 0.5))
			_p(Vector3(0.08, 0.05, 0.24), Vector3(0, 0.08, 0.02), Color(0.26, 0.26, 0.28))
			_p(Vector3(0.05, 0.12, 0.07), Vector3(0, -0.1, 0.1), Color(0.26, 0.26, 0.28))
			for rz in [-0.18, -0.25]:
				_g(Vector3(0.18, 0.18, 0.025), Vector3(0, 0, rz), Color(0.45, 1.0, 0.9))
		"grenade":
			for gx in [-0.1, 0.1]:
				_p(Vector3(0.17, 0.2, 0.17), Vector3(gx, 0, 0), Color(0.3, 0.36, 0.22))
				_p(Vector3(0.08, 0.06, 0.08), Vector3(gx, 0.13, 0), Color(0.45, 0.45, 0.45))
			_g(Vector3(0.05, 0.03, 0.05), Vector3(0.1, 0.17, 0), Color(1.0, 0.15, 0.1))
		"smg":
			_p(Vector3(0.08, 0.1, 0.5), Vector3.ZERO, Color(0.15, 0.15, 0.16))
			_p(Vector3(0.05, 0.2, 0.07), Vector3(0, -0.12, 0.02), Color(0.12, 0.12, 0.12))
			_g(Vector3(0.09, 0.02, 0.2), Vector3(0, 0.06, -0.05), Color(0.3, 1.0, 0.8))
		"medcase":
			_p(Vector3(0.46, 0.3, 0.2), Vector3.ZERO, Color(0.92, 0.92, 0.9))
			_g(Vector3(0.22, 0.06, 0.21), Vector3(0, 0, 0), Color(1.0, 0.25, 0.2))
			_g(Vector3(0.06, 0.2, 0.21), Vector3(0, 0, 0), Color(1.0, 0.25, 0.2))
			_p(Vector3(0.16, 0.05, 0.04), Vector3(0, 0.17, 0), Color(0.3, 0.3, 0.3))
		"detonator":
			_p(Vector3(0.12, 0.26, 0.08), Vector3.ZERO, Color(0.32, 0.34, 0.3))
			_g(Vector3(0.06, 0.04, 0.05), Vector3(0, 0.08, -0.03), Color(1.0, 0.15, 0.1))
			_p(Vector3(0.02, 0.22, 0.02), Vector3(0.04, 0.22, 0), Color(0.1, 0.1, 0.1))
		"cutter":
			_p(Vector3(0.1, 0.12, 0.34), Vector3.ZERO, Color(0.85, 0.5, 0.15))
			_p(Vector3(0.05, 0.05, 0.18), Vector3(0, 0, -0.24), Color(0.3, 0.3, 0.32))
			_g(Vector3(0.04, 0.04, 0.04), Vector3(0, 0, -0.34), Color(1.0, 0.6, 0.2))
			_p(Vector3(0.05, 0.12, 0.06), Vector3(0, -0.1, 0.08), Color(0.2, 0.2, 0.22))
		"shotgun":
			_p(Vector3(0.07, 0.07, 0.8), Vector3(0, 0.02, -0.1), Color(0.16, 0.16, 0.17))
			_p(Vector3(0.08, 0.1, 0.3), Vector3(0, -0.02, 0.3), Color(0.38, 0.24, 0.13))
			_p(Vector3(0.08, 0.07, 0.18), Vector3(0, -0.04, -0.2), Color(0.38, 0.24, 0.13))
	Lighting.apply_layer(model, G.level.layer_at(pos))


## Modelled pickups: the real gun models, and item models from PropModels.
func _modelled(k: String) -> bool:
	var meshes: Array = []
	if k in ["pistol", "rifle"] and PolyModels.has(k):
		# the Poly Haven guns, lying on their side
		var gmi := PolyModels.make(k, 1.15 if k == "pistol" else 0.75)
		gmi.visibility_range_end = 60.0
		gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(gmi)
		for si in gmi.mesh.get_surface_count():
			gmi.get_surface_override_material(si).set_shader_parameter("amb", light * 1.15)
		return true
	if k in ["pistol", "smg", "shotgun", "tether", "cutter", "detonator"]:
		var d: Dictionary = GunModels.build(k)
		meshes.append([d.body, Vector3.ZERO])
		for part in d.get("parts", {}):
			meshes.append([d[part], d.parts[part]])
		# (lying on its side, a little bigger so it reads from a distance)
		model.rotation = Vector3(0, 0, 0)
		model.scale = Vector3.ONE * 1.25
	elif k in ["health", "ammo", "grenade"] and PolyModels.has(k) and str(G.settings.get("tex", "hd")) == "hd":
		# Poly Haven scans: the ammo box, the medical box, the grenade
		var pmi := PolyModels.make(k, PolyModels.fit_scale(k))
		pmi.visibility_range_end = 60.0
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(pmi)
		for si in pmi.mesh.get_surface_count():
			pmi.get_surface_override_material(si).set_shader_parameter("amb", light * 1.15)
		return true
	elif k in ["health", "medcase", "armor", "ammo", "grenade", "gene"]:
		meshes.append([PropModels.build(k), Vector3.ZERO])
	else:
		return false
	for e in meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.position = e[1]
		mi.visibility_range_end = 60.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(mi)
		for m in Mk.apply(mi, false):
			m.set_shader_parameter("amb", light * 1.15)
	return true


func _p(size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, minf(0.02, minf(size.x, minf(size.y, size.z)) * 0.25), 6.0)
	mi.material_override = TexGen.lit_mat("armor", col, light * 1.15)
	mi.position = pos
	mi.visibility_range_end = 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)


func _g(size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, 0.004, 6.0)
	mi.material_override = TexGen.glow_mat(col)
	mi.position = pos
	mi.visibility_range_end = 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)


func _process(dt: float) -> void:
	t += dt
	delay -= dt
	model.rotation.y = t * 1.4
	model.position.y = 0.45 + sin(t * 2.5) * 0.07
	if not G.alive_player():
		return
	var pp: Vector3 = G.player.global_position
	var me := global_position
	if delay <= 0.0 and absf(pp.y - me.y) < 1.6 and Vector2(pp.x - me.x, pp.z - me.z).length() < 1.0:
		if G.player.try_pickup(kind):
			queue_free()
