class_name SkinnedBody
extends Node3D
## A character as ONE skinned, textured mesh (the classic approach): a
## low-poly body made of rings along the limbs, torso and head, skinned to a
## Skeleton3D so joints bend smoothly, with a painted texture atlas
## (CharDefs paints it) and a photo-detail texture on top.
##
## The skeleton follows "driver" nodes placed in the character's animation
## pivots (so all the existing procedural animation keeps working), or, once
## the character is a ragdoll, the ragdoll's rigid bodies.
##
## spec: {
##   "bones": [[name, parent or ""], ...]               (parents first)
##   "tubes": [{"rect": Rect2i (atlas px), "segs": int, "axis": "y"|"z",
##              "cap0": bool, "cap1": bool,
##              "rings": [[bone, local centre, rx, rz, other bone, its weight], ...]}]
## }
## Ring centres are in the bone's own frame (the driver's rest frame), so a
## character is described like its old part list: relative to its pivots.

const ATLAS := 256.0

var skel: Skeleton3D
var mi: MeshInstance3D
var mat: ShaderMaterial
var drivers := {}       # bone -> Node3D
var bidx := {}          # bone -> index
var rest_g := {}        # bone -> Transform3D (skeleton space, rest)
var hidden := {}
var follow := {}        # bone -> [RigidBody3D, offset]
var statics := {}       # bone -> ArrayMesh in the bone's local space (for gibs)

static var _shader: Shader

const SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, cull_back;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dnorm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float dscale = 5.0;
uniform float dstr = 0.5;
uniform float vshade = 1.0;
uniform float rim = 0.55;
void fragment() {
	vec3 base = texture(atlas, UV).rgb * tint.rgb;
	vec3 d = texture(detail, UV * dscale).rgb;
	float dl = dot(d, vec3(0.3333));
	base *= mix(1.0, clamp(0.45 + dl * 1.1, 0.55, 1.45), dstr);
	ALBEDO = base;
	// a Fresnel rim picks the silhouette out of the background
	EMISSION = base * amb.rgb + base * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * rim * (amb.rgb + vec3(0.25));
	NORMAL_MAP = texture(dnorm, UV * dscale).rgb;
	NORMAL_MAP_DEPTH = dstr;
	ROUGHNESS = 0.78;
	SPECULAR = 0.3;
}
"""


func setup(spec: Dictionary, drv: Dictionary, atlas: Texture2D, detail := "fabric", detail_strength := 0.5) -> void:
	drivers = drv
	skel = Skeleton3D.new()
	add_child(skel)
	var inv := skel.global_transform.affine_inverse()
	for b in spec.bones:
		var name_b: String = b[0]
		var i := skel.add_bone(name_b)
		bidx[name_b] = i
		var g: Transform3D = inv * (drivers[name_b] as Node3D).global_transform
		rest_g[name_b] = g
		if str(b[1]) != "":
			skel.set_bone_parent(i, bidx[b[1]])
			skel.set_bone_rest(i, (rest_g[b[1]] as Transform3D).affine_inverse() * g)
		else:
			skel.set_bone_rest(i, g)
	skel.reset_bone_poses()
	_build_mesh(spec)
	mi.skeleton = mi.get_path_to(skel)
	mi.skin = skel.create_skin_from_rest_transforms()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("atlas", atlas)
	if detail != "" and TexGen.hd_ok(detail):
		mat.set_shader_parameter("detail", TexGen._hd_t(detail, "c"))
		var nm := TexGen._hd_t(detail, "n")
		if nm:
			mat.set_shader_parameter("dnorm", nm)
		mat.set_shader_parameter("dstr", detail_strength)
	else:
		mat.set_shader_parameter("dstr", 0.0)
	mi.material_override = mat
	sync()


## Ring vertex: u (0..1) around the ring, front (u = 0.5) facing -Z (or +Y
## for "z" tubes, which run forward like feet).
static func _ring_off(axis: String, u: float, rx: float, rz: float) -> Vector3:
	var th := (u - 0.5) * TAU
	if axis == "z":
		return Vector3(sin(th) * rx, cos(th) * rz, 0)
	return Vector3(sin(th) * rx, 0, -cos(th) * rz)


static var _mesh_cache := {}


func _build_mesh(spec: Dictionary) -> void:
	var ck: String = spec.get("key", "")
	if ck != "" and _mesh_cache.has(ck):
		mi = MeshInstance3D.new()
		mi.mesh = _mesh_cache[ck][0]
		mi.visibility_range_end = 95.0
		add_child(mi)
		statics = _mesh_cache[ck][1]
		return
	_build_mesh_now(spec)
	if ck != "":
		_mesh_cache[ck] = [mi.mesh, statics]


func _build_mesh_now(spec: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var per_bone := {}   # bone -> SurfaceTool (static gib meshes)
	for tube in _closed_tubes(spec.tubes):
		var rect: Rect2i = tube.rect
		var segs: int = tube.get("segs", 10)
		var axis: String = tube.get("axis", "y")
		var rings: Array = tube.rings
		var n := rings.size()
		# vertices: rows of (segs + 1) (the seam is duplicated for the UVs)
		var pts: Array = []
		var bones_w: Array = []
		var uvs: Array = []
		for r in n:
			var rg: Array = rings[r]
			var b: String = rg[0]
			var c: Vector3 = rg[1]
			var w2: float = float(rg[5]) if rg.size() > 5 else 0.0
			var b2: String = str(rg[4]) if rg.size() > 4 else ""
			var tf: Transform3D = rest_g[b]
			for s in segs + 1:
				var u := float(s) / segs
				var lp := c + _ring_off(axis, u, float(rg[2]), float(rg[3]))
				pts.append(tf * lp)
				bones_w.append([b, 1.0 - w2, b2, w2])
				uvs.append(Vector2((rect.position.x + u * rect.size.x) / ATLAS, (rect.position.y + float(r) / maxf(1.0, n - 1) * rect.size.y) / ATLAS))
		var tris: Array = []
		for r in n - 1:
			for s in segs:
				var a := r * (segs + 1) + s
				var bq := a + 1
				var cq := a + segs + 2
				var dq := a + segs + 1
				tris.append([a, dq, cq])
				tris.append([a, cq, bq])
		# end caps (a fan to the ring centre)
		for capi in [0, 1]:
			if not tube.get("cap%d" % capi, false):
				continue
			var r := 0 if capi == 0 else n - 1
			var rg: Array = rings[r]
			var ctr: Vector3 = (rest_g[rg[0]] as Transform3D) * (rg[1] as Vector3)
			var ci := pts.size()
			pts.append(ctr)
			bones_w.append(bones_w[r * (segs + 1)])
			uvs.append(uvs[r * (segs + 1) + segs / 2])
			for s in segs:
				var a := r * (segs + 1) + s
				if capi == 0:
					tris.append([ci, a + 1, a] if axis == "y" else [ci, a, a + 1])
				else:
					tris.append([ci, a, a + 1] if axis == "y" else [ci, a + 1, a])
		for t in tris:
			for k in t:
				_vert(st, pts[k], bones_w[k], uvs[k])
			# the static copy for gibs goes with the triangle's main bone
			var mb: String = bones_w[t[0]][0]
			if not per_bone.has(mb):
				per_bone[mb] = SurfaceTool.new()
				(per_bone[mb] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			var inv: Transform3D = (rest_g[mb] as Transform3D).affine_inverse()
			for k in t:
				(per_bone[mb] as SurfaceTool).set_uv(uvs[k])
				(per_bone[mb] as SurfaceTool).add_vertex(inv * (pts[k] as Vector3))
	st.generate_normals()
	st.generate_tangents()
	mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.visibility_range_end = 95.0
	add_child(mi)
	for b in per_bone:
		var sb: SurfaceTool = per_bone[b]
		sb.generate_normals()
		sb.generate_tangents()
		statics[b] = sb.commit()


## Make the body watertight: every tube end is capped, and a limb whose
## first ring blends into its parent bone (shoulder -> chest, hip -> pelvis)
## gets a root ring buried inside the parent, bound to it, so the limb grows
## out of the body instead of floating next to it.
func _closed_tubes(tubes: Array) -> Array:
	var out: Array = []
	for tube in tubes:
		var t: Dictionary = (tube as Dictionary).duplicate()
		var rings: Array = (t.rings as Array).duplicate()
		var r0: Array = rings[0]
		if r0.size() > 5 and str(r0[4]) != "" and bidx.has(str(r0[4])) and bidx.has(str(r0[0])) \
				and skel.get_bone_parent(bidx[str(r0[0])]) == bidx[str(r0[4])]:
			var b: String = r0[0]
			var pb: String = r0[4]
			var p: Vector3 = (rest_g[b] as Transform3D) * (r0[1] as Vector3)
			var c: Vector3 = (rest_g[pb] as Transform3D).origin
			# a root ring toward the parent's axis at the same height (buried in
			# the body, moves with it), then a fuller ring half way out: the
			# deltoid / hip that the limb grows from
			var rx := float(r0[2])
			var rz := float(r0[3])
			var root := p.lerp(Vector3(c.x, p.y, c.z), 0.75)
			var mid := p.lerp(root, 0.45) + Vector3(0, maxf(rx, rz) * 0.3, 0)
			rings.insert(0, [b, (rest_g[b] as Transform3D).affine_inverse() * mid, rx * 1.28, rz * 1.22, pb, 0.55])
			rings.insert(0, [pb, (rest_g[pb] as Transform3D).affine_inverse() * root, rx * 1.15, rz * 1.1])
		# a part that ends against its parent (torso -> pelvis, neck -> chest)
		# runs on a little way inside it, bound to it: no gap opens when bending
		var rl: Array = rings[rings.size() - 1]
		if rings.size() > 1 and rl.size() > 5 and str(rl[4]) != "" and bidx.has(str(rl[4])) and bidx.has(str(rl[0])) \
				and skel.get_bone_parent(bidx[str(rl[0])]) == bidx[str(rl[4])]:
			var rp: Array = rings[rings.size() - 2]
			var pe: Vector3 = (rest_g[str(rl[0])] as Transform3D) * (rl[1] as Vector3)
			var pp: Vector3 = (rest_g[str(rp[0])] as Transform3D) * (rp[1] as Vector3)
			var into := pe + (pe - pp).normalized() * maxf(float(rl[2]), float(rl[3])) * 0.6
			var pb2: String = rl[4]
			rings.append([pb2, (rest_g[pb2] as Transform3D).affine_inverse() * into, float(rl[2]) * 0.72, float(rl[3]) * 0.72])
		t.rings = rings
		t.cap0 = true
		t.cap1 = true
		out.append(t)
	return out


func _vert(st: SurfaceTool, p: Vector3, bw: Array, uv: Vector2) -> void:
	var bones := PackedInt32Array([bidx[bw[0]], bidx[bw[2]] if str(bw[2]) != "" else 0, 0, 0])
	var w := PackedFloat32Array([bw[1], bw[3] if str(bw[2]) != "" else 0.0, 0.0, 0.0])
	st.set_uv(uv)
	st.set_bones(bones)
	st.set_weights(w)
	st.add_vertex(p)


## Pose the skeleton from the drivers (alive) or the ragdoll bodies (dead).
func sync() -> void:
	if skel == null:
		return
	var inv := skel.global_transform.affine_inverse()
	for b in bidx:
		var g: Transform3D
		if hidden.has(b):
			# a cut-off limb: its bones sit at the joint on the body, shrunk to
			# nothing (never out where the severed piece flew off to, or the
			# skin round the joint stretches after it)
			var pi: int = skel.get_bone_parent(bidx[b])
			var pg: Transform3D = skel.get_bone_global_pose(pi) if pi >= 0 else Transform3D()
			g = pg * skel.get_bone_rest(bidx[b])
			g.basis = g.basis.orthonormalized().scaled(Vector3(0.001, 0.001, 0.001))
			skel.set_bone_global_pose(bidx[b], g)
			continue
		if follow.has(b):
			var f: Array = follow[b]
			if not is_instance_valid(f[0]):
				continue
			g = inv * (f[0] as Node3D).global_transform * (f[1] as Transform3D)
		elif drivers.has(b) and is_instance_valid(drivers[b]):
			g = inv * (drivers[b] as Node3D).global_transform
		else:
			continue
		skel.set_bone_global_pose(bidx[b], g.orthonormalized())


## A cut-off limb: collapse it on the body (children too).
func hide_bone(b: String) -> void:
	if not bidx.has(b):
		return
	hidden[b] = true
	for c in bidx:
		if _is_child_of(c, b):
			hidden[c] = true


func _is_child_of(c: String, b: String) -> bool:
	var i: int = skel.get_bone_parent(bidx[c])
	while i >= 0:
		if skel.get_bone_name(i) == b:
			return true
		i = skel.get_bone_parent(i)
	return false


## A loose copy of a bone's piece of the body, posed where that bone is now
## (for gibs). Includes the bone's children (a cut arm keeps its forearm).
func limb_meshes(b: String, with_children := true) -> Array:
	var out: Array = []
	for c in bidx:
		if (c == b or (with_children and _is_child_of(c, b))) and statics.has(c) and not hidden.has(c):
			var m := MeshInstance3D.new()
			m.mesh = statics[c]
			m.material_override = mat
			out.append([m, skel.global_transform * skel.get_bone_global_pose(bidx[c])])
	return out


## The character died: follow these ragdoll bodies (bone -> body name map).
func attach_ragdoll(bodies: Dictionary, body_of: Dictionary) -> void:
	for b in bidx:
		var bn: String = body_of.get(b, "")
		if bn == "" or not bodies.has(bn):
			continue
		var body: Node3D = bodies[bn]
		var bone_g: Transform3D = skel.global_transform * skel.get_bone_global_pose(bidx[b])
		follow[b] = [body, body.global_transform.affine_inverse() * bone_g]
