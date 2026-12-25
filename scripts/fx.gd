class_name Fx
extends Node3D
## Pooled particles, bullet-hole decals and tracers.

const MAXP := 160
## bullet marks: one batched mesh (a single draw), the oldest recycled
const MAXD := 600
const MAXT := 12


class P:
	var mi: MeshInstance3D
	var vel := Vector3.ZERO
	var life := 0.0
	var max_life := 1.0
	var size := 0.1
	var grav := 0.0
	var grow := 0.0
	var floor_y := 0.0


var parts: Array = []
var pidx := 0
var decals: Array = []
var didx := 0
var tracers: Array = []
var tlife: Array = []
var tidx := 0
var pmats := {}
var quad: QuadMesh
var hole_mat: StandardMaterial3D


func _ready() -> void:
	quad = QuadMesh.new()
	quad.size = Vector2.ONE
	var defs := {
		"spark": Color(1.0, 0.85, 0.45),
		"blood": Color(0.45, 0.04, 0.03),
		"goo": Color(0.55, 0.6, 0.15),
		"debris": Color(0.42, 0.3, 0.17),
		"smoke": Color(0.22, 0.22, 0.22),
		"fire": Color(1.0, 0.55, 0.15),
		"dust": Color(0.5, 0.48, 0.44),
		"brass": Color(0.95, 0.72, 0.3),
		"trail": Color(0.5, 1.0, 0.92),
		"water": Color(0.62, 0.72, 0.72),
		"foam": Color(0.85, 0.9, 0.9),
		"flare": Color(0.9, 0.22, 0.14),
	}
	for k in defs:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = defs[k]
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		if k == "fire" or k == "spark" or k == "trail":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = TexGen.tex("flash")
		elif k in ["dust", "smoke", "water", "foam", "debris", "goo", "blood", "flare"]:
			# soft round puffs and droplets, not flat squares
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_texture = _soft_tex(k in ["dust", "smoke", "foam", "flare"])
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pmats[k] = m
	for i in MAXP:
		var p := P.new()
		p.mi = MeshInstance3D.new()
		p.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.mi.mesh = quad
		p.mi.visible = false
		p.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p.mi)
		parts.append(p)
	hole_mat = StandardMaterial3D.new()
	hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole_mat.albedo_texture = TexGen.tex("hole")
	hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	hole_mat.alpha_scissor_threshold = 0.5
	hole_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hole_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var tm := TexGen.glow_mat(Color(1.0, 0.85, 0.45))
	var tb := BoxMesh.new()
	tb.size = Vector3(0.025, 0.025, 1.0)
	for i in MAXT:
		var t := MeshInstance3D.new()
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.mesh = tb
		t.material_override = tm
		t.visible = false
		add_child(t)
		tracers.append(t)
		tlife.append(0.0)


## A round sprite: a soft fading puff (dust, smoke) or a hard-edged drop.
var _soft := {}


func _soft_tex(puff: bool) -> Texture2D:
	if _soft.has(puff):
		return _soft[puff]
	var g := Gradient.new()
	if puff:
		g.set_color(0, Color(1, 1, 1, 0.55))
		g.set_color(1, Color(1, 1, 1, 0.0))
	else:
		g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_soft[puff] = t
	return t


func spawn(kind: String, pos: Vector3, vel: Vector3, life: float, size: float, grav := 0.0, grow := 0.0) -> void:
	var p: P = parts[pidx]
	pidx = (pidx + 1) % MAXP
	p.mi.material_override = pmats[kind]
	p.mi.position = pos
	p.mi.scale = Vector3.ONE * size
	p.mi.visible = true
	p.vel = vel
	p.life = life
	p.max_life = life
	p.size = size
	p.grav = grav
	p.grow = grow
	p.floor_y = 0.0
	if grav != 0.0 and G.level and is_instance_valid(G.level):
		p.floor_y = G.level.terrain_h(pos.x, pos.z)
	p.mi.transparency = 0.0


func _rv(s: float) -> Vector3:
	return Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))


func sparks(pos: Vector3, n: Vector3, count: int) -> void:
	for i in count:
		spawn("spark", pos + n * 0.03, (n * 2.5 + _rv(2.2)), randf_range(0.15, 0.35), 0.09, 9.0)
	spawn("dust", pos + n * 0.05, n * 0.4 + Vector3(0, 0.3, 0), 0.5, 0.18, 0.0, 1.5)


func blood(pos: Vector3, dir: Vector3, goo: bool) -> void:
	var k := "goo" if goo else "blood"
	for i in 6:
		spawn(k, pos, dir * 1.5 + _rv(1.6) + Vector3(0, 1.0, 0), randf_range(0.3, 0.6), randf_range(0.07, 0.14), 9.0)


## A bullet hitting a surface, by material: "metal" sparks and pings,
## "wood" splinters, "dirt" kicks up earth, "concrete" (default) dust.
func impact(pos: Vector3, n: Vector3, mat: String) -> void:
	match mat:
		"metal":
			sparks(pos, n, 6)
		"wood":
			for i in 5:
				spawn("debris", pos + n * 0.03, n * randf_range(1.5, 3.0) + _rv(1.5) + Vector3(0, 1.0, 0), randf_range(0.4, 0.7), randf_range(0.03, 0.06), 12.0)
			spawn("dust", pos + n * 0.05, n * 0.5, 0.5, 0.12, 0.0, 1.4)
		"dirt":
			for i in 6:
				spawn("debris", pos + n * 0.03, n * randf_range(1.0, 2.5) + _rv(1.0) + Vector3(0, 2.0, 0), randf_range(0.4, 0.8), randf_range(0.04, 0.08), 12.0)
			spawn("dust", pos + n * 0.05, n * 0.6 + Vector3(0, 0.5, 0), 0.9, 0.3, -0.2, 2.0)
		_:
			for i in 3:
				spawn("dust", pos + n * 0.05, n * randf_range(0.6, 1.4) + _rv(0.4), randf_range(0.5, 0.9), randf_range(0.1, 0.18), 0.5, 1.8)
			for i in 3:
				spawn("debris", pos + n * 0.03, n * 2.0 + _rv(1.5), 0.35, 0.03, 12.0)


## Something hit the water: a crown of droplets, a column for big ones, foam.
func splash(pos: Vector3, size := 1.0) -> void:
	var n := int(6 + size * 8)
	for i in n:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0, sin(a)) * randf_range(0.6, 2.0) * size
		spawn("water", pos + out * 0.1, out + Vector3(0, randf_range(2.5, 5.0) * sqrt(size), 0), randf_range(0.45, 0.8), randf_range(0.05, 0.11) * (0.7 + size * 0.3), 12.0)
	if size > 1.2:
		for i in 4:
			spawn("foam", pos + _rv(0.2), Vector3(0, randf_range(4.0, 7.0), 0) + _rv(0.6), randf_range(0.5, 0.8), 0.25 * size, 12.0, 0.6)
	spawn("foam", pos + Vector3(0, 0.03, 0), Vector3.ZERO, 0.6, 0.4 * size, 0.0, 2.2)


func debris(pos: Vector3, count: int) -> void:
	for i in count:
		spawn("debris", pos + _rv(0.3), _rv(3.0) + Vector3(0, 3.0, 0), randf_range(0.5, 0.9), randf_range(0.08, 0.2), 12.0)
	spawn("dust", pos, Vector3(0, 0.5, 0), 0.7, 0.5, 0.0, 1.5)


## Streak behind something the tether launched.
func trail(pos: Vector3) -> void:
	spawn("trail", pos, Vector3.ZERO, 0.22, 0.13)


## Ejected shell casing.
func shell(pos: Vector3, vel: Vector3) -> void:
	spawn("brass", pos, vel, 1.2, 0.03, 11.0)


func muzzle(pos: Vector3) -> void:
	spawn("fire", pos, Vector3.ZERO, 0.05, 0.35)
	light(pos, Color(1.0, 0.78, 0.45), 2.4, 6.0, 0.08)


## Short real-time light (see Lighting.flash).
func light(pos: Vector3, col: Color, energy: float, rng: float, dur: float) -> void:
	if G.level and G.level.lighting:
		G.level.lighting.flash(pos, col, energy, rng, dur)


func explosion(pos: Vector3) -> void:
	light(pos + Vector3(0, 0.8, 0), Color(1.0, 0.62, 0.3), 7.0, 14.0, 0.7)
	_shockwave(pos)
	# a scorch mark and a ring of dust rolling out along the ground
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.5, 0), pos + Vector3(0, -3.0, 0), G.L_WORLD)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		paint_splat(r.position, r.normal, Color(0.04, 0.035, 0.03), 2.4)
		for i in 16:
			var a := TAU * i / 16.0 + randf() * 0.3
			var d := Vector3(cos(a), 0, sin(a))
			spawn("dust", r.position + d * 0.6 + Vector3(0, 0.15, 0), d * randf_range(5.0, 8.0) + Vector3(0, 0.4, 0), randf_range(0.6, 1.0), randf_range(0.35, 0.6), -0.3, 2.5)
	for i in 8:
		spawn("spark", pos + _rv(0.3), _rv(9.0) + Vector3(0, 4.0, 0), randf_range(0.4, 0.9), 0.07, 9.0)
	spawn("fire", pos, Vector3.ZERO, 0.25, 3.2, 0.0, 0.5)
	for i in 18:
		spawn("fire", pos + _rv(0.6), _rv(5.0) + Vector3(0, 2.5, 0), randf_range(0.25, 0.55), randf_range(0.5, 1.0), 2.0)
	for i in 12:
		spawn("smoke", pos + _rv(0.8), _rv(1.0) + Vector3(0, 1.6, 0), randf_range(1.2, 2.2), randf_range(0.6, 1.0), -0.5, 2.0)
	for i in 10:
		spawn("debris", pos, _rv(7.0) + Vector3(0, 5.0, 0), randf_range(0.6, 1.1), randf_range(0.08, 0.16), 14.0)


## An expanding, fading ring of hot air.
var _ring_mesh: Mesh
var _ring_mat: ShaderMaterial
var rings: Array = []


func _shockwave(pos: Vector3) -> void:
	if _ring_mesh == null:
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		_ring_mesh = qm
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float a = 1.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.62, 0.86, d) * (1.0 - smoothstep(0.88, 1.0, d));
	ALBEDO = vec3(1.0, 0.72, 0.4) * ring * a;
	ALPHA = ring * a;
}
"""
		_ring_mat = ShaderMaterial.new()
		_ring_mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	mi.material_override = _ring_mat.duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), pos + Vector3(0, 0.3, 0))
	rings.append([mi, 0.0])


func _rings_tick(dt: float) -> void:
	for r in rings:
		r[1] = float(r[1]) + dt
		var t: float = r[1] / 0.45
		var mi: MeshInstance3D = r[0]
		mi.scale = Vector3.ONE * (1.0 + t * 13.0)
		(mi.material_override as ShaderMaterial).set_shader_parameter("a", maxf(0.0, 1.0 - t) * 0.45)
		if t >= 1.0:
			mi.queue_free()
	rings = rings.filter(func(r): return float(r[1]) < 0.45)


# ---------------------------------------------------------------- paint ----

const MAXS := 90
## lit like the world (ambient + real lights) and glossy, so wet paint shines
const SPLAT_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
uniform sampler2D tex : filter_nearest;
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.5) discard;
	vec3 c = col.rgb * (0.82 + 0.18 * t.r);
	ALBEDO = c;
	EMISSION = c * amb.rgb;
	ROUGHNESS = 0.18;
	SPECULAR = 0.7;
}
"""
var splats: Array = []
var sidx := 0
var _splat_shader: Shader
var _paint_pm := {}


## Billboard particle material for a paint colour.
func _paint_kind(col: Color) -> String:
	var key := "paint_" + col.to_html(false)
	if not pmats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col * 0.8
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		pmats[key] = m
	return key


## Flying paint blobs.
func paint_spray(pos: Vector3, vel: Vector3, col: Color, count: int, spread: float) -> void:
	var k := _paint_kind(col)
	for i in count:
		spawn(k, pos, vel + _rv(spread), randf_range(0.35, 0.8), randf_range(0.05, 0.11), 9.8)


## A paint splat on a surface. Returns it so a leak can keep growing it.
func paint_splat(pos: Vector3, n: Vector3, col: Color, size: float) -> MeshInstance3D:
	if _splat_shader == null:
		_splat_shader = Shader.new()
		_splat_shader.code = SPLAT_SHADER
	var d: MeshInstance3D
	if splats.size() < MAXS:
		d = MeshInstance3D.new()
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		d.mesh = q
		var m := ShaderMaterial.new()
		m.shader = _splat_shader
		m.set_shader_parameter("tex", TexGen.tex("splat"))
		d.material_override = m
		add_child(d)
		splats.append(d)
	else:
		d = splats[sidx]
		sidx = (sidx + 1) % MAXS
	var m: ShaderMaterial = d.material_override
	m.set_shader_parameter("col", col)
	if G.level:
		m.set_shader_parameter("amb", G.level.ambient_at(pos))
		d.layers = G.level.layer_at(pos)
	var up := Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP
	# tiny staggered offsets so overlapping splats don't z-fight
	var lift := 0.006 + 0.0004 * (splats.find(d) % 12)
	d.transform = Transform3D(Basis.looking_at(-n, up), pos + n * lift)
	d.rotate_object_local(Vector3(0, 0, 1), randf() * TAU)
	d.scale = Vector3(size, size, 1.0)
	d.visible = true
	return d


## Bullet marks: chipped craters (four variants in one atlas, now and then
## a wider scuff of chipped-off surface), lit like the spot they're on, that
## stay and pile up into the clusters a firefight leaves on a wall.
const DECAL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
varying vec4 cd;
void vertex() {
	cd = INSTANCE_CUSTOM;
}
void fragment() {
	float v = floor(cd.r * 4.0 + 0.5);
	vec2 uv = UV * 0.5 + vec2(mod(v, 2.0), floor(v / 2.0)) * 0.5;
	vec4 c = texture(atlas, uv);
	ALBEDO = c.rgb * cd.g;
	ALPHA = c.a;
}
"""
var _dmm: MultiMesh
var _dn := 0


func _decals_init() -> void:
	_dmm = MultiMesh.new()
	_dmm.transform_format = MultiMesh.TRANSFORM_3D
	_dmm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_dmm.mesh = q
	_dmm.instance_count = MAXD
	_dmm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _dmm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = DECAL_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("atlas", _crater_atlas())
	mmi.material_override = m
	# (the marks are everywhere: never culled as one box)
	mmi.custom_aabb = AABB(Vector3(-1000, -200, -1000), Vector3(2000, 400, 2000))
	add_child(mmi)


func decal(pos: Vector3, n: Vector3) -> void:
	if _dmm == null:
		_decals_init()
	var up := Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP
	var b := Basis.looking_at(-n, up) * Basis(Vector3(0, 0, 1), randf() * TAU)
	var scuff := randf() < 0.18
	var sz := randf_range(0.5, 0.75) if scuff else randf_range(0.2, 0.3)
	var t := Transform3D(b.scaled(Vector3(sz, sz, 1.0)), pos + n * (0.006 + 0.0004 * (didx % 9)))
	var light := 0.9
	if G.level:
		var l: Color = G.level.sample_light(pos + n * 0.3)
		light = clampf((l.r + l.g + l.b) / 3.0 * 1.6 + 0.12, 0.15, 1.15)
	_dmm.set_instance_transform(didx, t)
	_dmm.set_instance_custom_data(didx, Color((3.0 if scuff else float(randi() % 3)) / 4.0, light, 0.0, 1.0))
	didx = (didx + 1) % MAXD
	_dn = mini(_dn + 1, MAXD)
	_dmm.visible_instance_count = _dn
	# a puff of grit off the wall
	for i in 3:
		spawn("dust", pos + n * 0.05, n * randf_range(0.6, 1.4) + _rv(0.5), randf_range(0.5, 0.9), randf_range(0.12, 0.22), 1.5, 2.0)


## Four 128 px crater cells: three bullet holes (dark punched core, a ring of
## chipped-off surface, specks) and one wide scuff.
static var _atlas: ImageTexture


static func _crater_atlas() -> ImageTexture:
	if _atlas:
		return _atlas
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	for cell in 4:
		var ox := (cell % 2) * 128
		var oy := (cell / 2) * 128
		var scuff := cell == 3
		nz.seed = 100 + cell
		var core := 0.0 if scuff else rng.randf_range(6.0, 9.0)
		var ring := 58.0 if scuff else rng.randf_range(24.0, 34.0)
		for y in 128:
			for x in 128:
				var dx := x - 63.5
				var dy := y - 63.5
				var d := sqrt(dx * dx + dy * dy)
				var wob := nz.get_noise_2d(x + ox, y + oy)
				var r := ring * (0.75 + 0.45 * (wob * 0.5 + 0.5))
				var col := Color(0, 0, 0, 0)
				if not scuff and d < core * (0.9 + 0.3 * wob):
					col = Color(0.03, 0.028, 0.025, 1.0)
				elif d < r:
					var k := d / r
					# chipped surface: mottled grey, darker near the hole
					var g := 0.3 + 0.24 * (nz.get_noise_2d(x * 3.1 + ox, y * 3.1 + oy) * 0.5 + 0.5) + 0.1 * k
					var a := (1.0 - smoothstep(0.6, 1.0, k)) * (0.7 if scuff else 0.95)
					if not scuff and k < 0.5:
						g *= 0.45 + k
					col = Color(g, g * 0.97, g * 0.93, a)
				# a few specks thrown out round it
				if col.a == 0.0 and d < ring * 1.6 and rng.randf() < 0.012:
					col = Color(0.2, 0.19, 0.18, 0.8)
				img.set_pixel(ox + x, oy + y, col)
	img.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(img)
	return _atlas


func tracer(a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.5:
		return
	var t: MeshInstance3D = tracers[tidx]
	tlife[tidx] = 0.06
	tidx = (tidx + 1) % MAXT
	var dir := (b - a) / dist
	var up := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
	t.transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	t.scale = Vector3(1, 1, dist)
	t.visible = true


## Thick glowing beam (Ocular Lance) that fades by thinning out.
var beams: Array = []

func beam(a: Vector3, b: Vector3, col: Color, width: float, life: float) -> void:
	var dist := a.distance_to(b)
	if dist < 0.3:
		return
	light(a.lerp(b, 0.15), col, 3.0, 9.0, life * 1.6)
	light(b, col, 4.0, 7.0, life * 2.0)
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = Vector3(width, width, 1.0)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	add_child(mi)
	var dir := (b - a) / dist
	var up := Vector3.RIGHT if absf(dir.y) > 0.9 else Vector3.UP
	mi.transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	mi.scale = Vector3(1, 1, dist)
	beams.append([mi, life, life])
	for i in 8:
		spawn("spark", a.lerp(b, randf()), Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), 0.4, 0.08, 4.0)


func _process(dt: float) -> void:
	_rings_tick(dt)
	for bm in beams:
		bm[1] -= dt
		var k: float = maxf(float(bm[1]) / float(bm[2]), 0.0)
		(bm[0] as MeshInstance3D).scale.x = k
		(bm[0] as MeshInstance3D).scale.y = k
		if bm[1] <= 0.0:
			(bm[0] as MeshInstance3D).queue_free()
	beams = beams.filter(func(x): return x[1] > 0.0)
	for p in parts:
		var pp: P = p
		if pp.life <= 0.0:
			continue
		pp.life -= dt
		if pp.life <= 0.0:
			pp.mi.visible = false
			continue
		pp.vel.y -= pp.grav * dt
		pp.mi.position += pp.vel * dt
		if pp.mi.position.y < pp.floor_y + 0.03 and pp.vel.y < 0.0:

			pp.vel = Vector3(pp.vel.x * 0.3, 0.0, pp.vel.z * 0.3)
		var k := pp.life / pp.max_life
		var s := pp.size * (k if pp.grow == 0.0 else 1.0 + (1.0 - k) * pp.grow)
		if pp.grow != 0.0 and k < 0.3:
			s *= k / 0.3
		pp.mi.scale = Vector3.ONE * s
		# puffs thin out as they spread
		if pp.grow != 0.0:
			pp.mi.transparency = clampf(1.0 - k * 1.4, 0.0, 1.0)
	for i in MAXT:
		if tlife[i] > 0.0:
			tlife[i] -= dt
			if tlife[i] <= 0.0:
				(tracers[i] as MeshInstance3D).visible = false
