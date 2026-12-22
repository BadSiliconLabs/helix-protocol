class_name HelixStation
extends StaticBody3D
## Helix Sequencer: a gene-editing tank. Stand next to it and press
## SEQUENCE (touch) / E to spend gene samples on mutations.

const OFFERS := 3

var offers: Array = []
var free := false
var helix: Node3D
var t := 0.0
var amb := Color(0.6, 0.6, 0.6)


func setup(pos: Vector3, is_free: bool) -> void:
	free = is_free
	position = pos
	collision_layer = G.L_WORLD
	collision_mask = 0
	add_to_group("helix_station")
	add_to_group("fixtures")
	amb = G.level.sample_light(pos) * 1.4 + Color(0.15, 0.15, 0.15)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 2.3, 1.1)
	cs.shape = bs
	cs.position.y = 1.15
	add_child(cs)
	var base_col := Color(0.42, 0.46, 0.48)
	_box(Vector3(1.2, 0.3, 1.2), Vector3(0, 0.15, 0), base_col)
	_box(Vector3(1.2, 0.25, 1.2), Vector3(0, 2.2, 0), base_col)
	for sx in [-0.52, 0.52]:
		for sz in [-0.52, 0.52]:
			_box(Vector3(0.08, 1.8, 0.08), Vector3(sx, 1.2, sz), base_col * 0.7)
	# faintly glowing fluid core
	var core := MeshInstance3D.new()
	core.mesh = TexGen.box(Vector3(0.7, 1.75, 0.7))
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(0.15, 0.55, 0.45, 0.35)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.material_override = cm
	core.position.y = 1.2
	add_child(core)
	# rotating double helix of glowing rungs
	helix = Node3D.new()
	helix.position.y = 0.4
	add_child(helix)
	# merged into 3 meshes (one per colour): 42 separate pieces x 4 stations
	# was ~200 draw calls through walls
	var strands := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for st in strands:
		(st as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var bead := TexGen.box(Vector3(0.07, 0.07, 0.07))
	var rung := TexGen.box(Vector3(0.44, 0.015, 0.015))
	for i in 14:
		var y := i * 0.12
		var a := i * 0.55
		for k in 2:
			var aa := a + PI * k
			(strands[k] as SurfaceTool).append_from(bead, 0, Transform3D(Basis(), Vector3(cos(aa) * 0.22, y, sin(aa) * 0.22)))
		(strands[2] as SurfaceTool).append_from(rung, 0, Transform3D(Basis(Vector3.UP, -a), Vector3(0, y, 0)))
	var cols := [Color(0.45, 1.0, 0.85), Color(0.95, 0.5, 1.0), Color(0.5, 0.7, 0.7)]
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = (strands[k] as SurfaceTool).commit()
		mi.material_override = TexGen.glow_mat(cols[k])
		mi.visibility_range_end = 80.0
		helix.add_child(mi)
	var label := Label3D.new()
	label.font = Ui.font()
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.text = "HELIX SEQUENCER" + ("  (FREE)" if free else "")
	label.font_size = 72
	label.pixel_size = 0.004
	label.modulate = Color(0.55, 1.0, 0.85)
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.65
	add_child(label)
	# the tank's fluid lights up its surroundings
	var gl := OmniLight3D.new()
	gl.position.y = 1.3
	gl.light_color = Color(0.4, 1.0, 0.85)
	gl.omni_range = 4.5
	gl.light_energy = 1.1
	gl.distance_fade_enabled = true
	gl.distance_fade_begin = 20.0
	gl.distance_fade_length = 5.0
	add_child(gl)
	var lay: int = G.level.layer_at(pos)
	Lighting.apply_layer(self, lay)
	gl.light_cull_mask = Lighting.room_mask(lay)


func _box(size: Vector3, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(size, 0.03, 2.0)
	mi.material_override = TexGen.lit_mat("metal", col, amb)
	mi.position = pos
	mi.visibility_range_end = 90.0
	add_child(mi)


func _process(dt: float) -> void:
	t += dt
	helix.rotation.y = t * 0.9


## The mutations this station sells. Campaign stations roll a fixed random
## set the first time they're used; the sandbox station offers everything.
func get_offers(owned: Dictionary) -> Array:
	if free:
		return Mutations.available(owned)
	if offers.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		offers = Mutations.roll(owned, OFFERS, rng)
	return offers.filter(func(id): return Mutations.available(owned).has(id))


func price(owned_count: int) -> int:
	return 0 if free else Mutations.cost(owned_count)
