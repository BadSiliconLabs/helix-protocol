class_name PolyModels
extends RefCounted
## Models from Poly Haven (polyhaven.com, CC0): props, pickups and guns,
## all from the one library so they match each other (and the photo
## textures of the levels). Each glTF is merged into one mesh (a surface per
## material) and its PBR materials are turned into the game's HD material,
## so they take the baked light like everything else.

const DIR := "res://models/polyhaven/%s/%s.gltf"
## game kind -> Poly Haven model
const MAP := {
	"crate": "wooden_crate_01", "barrel": "Barrel_01", "cardboard": "cardboard_box_01",
	"cabinet": "steel_frame_shelves_01", "desk": "metal_office_desk", "chair": "SchoolChair_01",
	"can": "can_rusted", "canister": "propane_tank",
	"ammo": "ammo_box", "health": "medical_box", "grenade": "stick_grenade",
	"pistol": "service_pistol", "rifle": "bolt_action_rifle_7_62",
	"pistol_frame": "service_pistol", "pistol_slide": "service_pistol",
}
## only these parts of a model (the scans include spares: a second pistol,
## loose magazines and rounds, the rifle's bolt in two positions)
const ONLY := {"pistol": ["pistol_a", "slide_a", "hammer_a", "trigger_a"],
	"pistol_frame": ["pistol_a", "hammer_a", "trigger_a"], "pistol_slide": ["slide_a"]}
const SKIP := {"rifle": ["bolt_b", "bullet"]}
## props: how big (fit the height "h" or the longest side "max"), and the shape
const FIT := {
	"crate": ["h", 0.8, "box"], "barrel": ["h", 1.15, "cyl"], "cardboard": ["max", 0.55, "box"],
	"cabinet": ["h", 1.6, "box"], "desk": ["max", 1.5, "box"], "chair": ["h", 0.95, "box"],
	"canister": ["h", 0.78, "cyl"],
	"ammo": ["max", 0.42, ""], "health": ["max", 0.55, ""], "grenade": ["max", 0.36, ""],
}
static var _cache := {}


static func has(kind: String) -> bool:
	return MAP.has(kind) and ResourceLoader.exists(DIR % [MAP[kind], MAP[kind]])


## [mesh, aabb]: the whole model merged, in its own units (metres).
static func get_model(kind: String) -> Array:
	var id: String = MAP[kind]
	if _cache.has(kind):
		return _cache[kind]
	var scn: PackedScene = load(DIR % [id, id])
	var root := scn.instantiate()
	var by_mat := {}   # material -> SurfaceTool
	var mats := {}
	_collect(root, Transform3D(), by_mat, mats, kind)
	# merged per material, then simplified copies for distance (LODs): the
	# importer's LODs don't survive the merge, and these models are ~5k
	# triangles each, far more than a prop across the room needs
	var im := ImporterMesh.new()
	for mk in by_mat:
		var st: SurfaceTool = by_mat[mk]
		st.generate_tangents()
		var arr := st.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, _convert(mats[mk]))
	im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	root.free()
	var res := [out, out.get_aabb()]
	_cache[kind] = res
	return res


static func _collect(n: Node, xf: Transform3D, by_mat: Dictionary, mats: Dictionary, id: String) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var nm := str(n.name)
	var keep := true
	if ONLY.has(id) and n is MeshInstance3D:
		keep = false
		for o in ONLY[id]:
			if nm.ends_with(o):
				keep = true
	if SKIP.has(id):
		for o in SKIP[id]:
			if o in nm:
				keep = false
	if keep and n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m: Mesh = (n as MeshInstance3D).mesh
		for si in m.get_surface_count():
			var mat: Material = (n as MeshInstance3D).get_active_material(si)
			var key := mat.get_instance_id() if mat else 0
			if not by_mat.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[key] = st
				mats[key] = mat
			(by_mat[key] as SurfaceTool).append_from(m, si, t)
	for c in n.get_children():
		_collect(c, t, by_mat, mats, id)


static func _convert(src: Material) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TexGen._hd_mat("concrete").shader
	var sm := src as BaseMaterial3D
	if sm:
		m.set_shader_parameter("tex", sm.albedo_texture)
		m.set_shader_parameter("tint", sm.albedo_color)
		if sm.normal_texture:
			m.set_shader_parameter("nmap", sm.normal_texture)
		else:
			m.set_shader_parameter("bump", 0.0)
		if sm.roughness_texture:
			m.set_shader_parameter("rmap", sm.roughness_texture)
			m.set_shader_parameter("rch", int(sm.roughness_texture_channel))
	m.set_shader_parameter("gain", 1.15)
	m.set_shader_parameter("uvs", 1.0)
	m.set_shader_parameter("rim", 0.35)
	return m


## The scale that sizes this kind's model as FIT says.
static func fit_scale(kind: String) -> float:
	var ab: AABB = get_model(kind)[1]
	var f: Array = FIT[kind]
	var ext := ab.size.y if f[0] == "h" else maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
	return float(f[1]) / maxf(ext, 0.001)


## A MeshInstance of the model at `k`, centred on the origin, with its own
## copies of the materials (each object takes the light where it is).
static func make(kind: String, k: float) -> MeshInstance3D:
	var md := get_model(kind)
	var ab: AABB = md[1]
	var mi := MeshInstance3D.new()
	mi.mesh = md[0]
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -ab.get_center() * k)
	for si in mi.mesh.get_surface_count():
		mi.set_surface_override_material(si, mi.mesh.surface_get_material(si).duplicate())
	return mi


## For the first-person view: the model in the viewmodel's projection (its
## own FOV, depth squeezed so it never pokes into walls).
static func make_vm(kind: String, xf: Transform3D) -> MeshInstance3D:
	var md := get_model(kind)
	var mi := MeshInstance3D.new()
	mi.mesh = md[0]
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for si in mi.mesh.get_surface_count():
		var m: ShaderMaterial = mi.mesh.surface_get_material(si).duplicate()
		m.shader = TexGen.hd_vm_shader()
		m.set_shader_parameter("rim", 0.0)
		mi.set_surface_override_material(si, m)
	return mi


## A MeshInstance with the model scaled to fit `size` (its longest matching
## extent, or uniform on `axis`), centred on the origin.
static func instance(kind: String, size: Vector3) -> MeshInstance3D:
	var md := get_model(kind)
	var ab: AABB = md[1]
	var k := minf(size.x / maxf(ab.size.x, 0.001), minf(size.y / maxf(ab.size.y, 0.001), size.z / maxf(ab.size.z, 0.001)))
	var mi := MeshInstance3D.new()
	mi.mesh = md[0]
	mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -ab.get_center() * k)
	return mi
