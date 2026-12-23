class_name Water
extends Node3D
## A body of water (level "water": [[x0, z0, x1, z1, surface y, bottom y,
## flow x, flow z], ...] in cells): a rippling surface seen from above and
## below, buoyancy and current for anything physical in it, splashes.
##
## Floaters: wooden props, barrels, bodies; metal sinks. Oozes dissolve in it.

var rect: Rect2          # world xz
var y := 0.0
var bottom := -2.0
var flow := Vector2.ZERO
var area: Area3D

static var _shader: Shader
static var _nmap: NoiseTexture2D

const SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, ambient_light_disabled;
uniform sampler2D nmap : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec4 deep : source_color = vec4(0.05, 0.09, 0.08, 1.0);
uniform vec4 sky : source_color = vec4(0.42, 0.47, 0.5, 1.0);
uniform vec2 flow = vec2(0.0);
uniform float alpha = 0.8;
void fragment() {
	vec2 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 uv1 = w * 0.09 - flow * TIME * 0.06 + vec2(TIME * 0.008, 0.0);
	vec2 uv2 = w * 0.17 - flow * TIME * 0.09 + vec2(0.0, -TIME * 0.011);
	vec3 n = normalize(texture(nmap, uv1).rgb + texture(nmap, uv2).rgb - 1.0);
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.55;
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	if (FRONT_FACING) {
		ALBEDO = deep.rgb;
		EMISSION = mix(deep.rgb * 1.6, sky.rgb * 0.8, fres);
		ALPHA = mix(alpha, 0.97, fres);
		ROUGHNESS = 0.06;
		SPECULAR = 0.7;
	} else {
		// from underneath: a bright, wobbling ceiling of light
		ALBEDO = vec3(0.0);
		EMISSION = sky.rgb * 0.55 + vec3(0.1, 0.16, 0.14) * n.x;
		ALPHA = 0.85;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}
}
"""


func setup(r: Rect2, surface_y: float, bottom_y: float, fl: Vector2, sky_col: Color) -> void:
	rect = r
	y = surface_y
	bottom = bottom_y
	flow = fl
	add_to_group("water")
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
		_nmap = NoiseTexture2D.new()
		_nmap.width = 256
		_nmap.height = 256
		_nmap.seamless = true
		_nmap.as_normal_map = true
		_nmap.bump_strength = 6.0
		var nz := FastNoiseLite.new()
		nz.frequency = 0.02
		nz.fractal_octaves = 3
		_nmap.noise = nz
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = r.size
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("nmap", _nmap)
	m.set_shader_parameter("flow", fl)
	m.set_shader_parameter("sky", sky_col)
	# (a shallow flood shows the floor through it)
	m.set_shader_parameter("alpha", 0.5 if surface_y - bottom_y < 0.8 else 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(r.position.x + r.size.x * 0.5, y, r.position.y + r.size.y * 0.5)
	add_child(mi)
	area = Area3D.new()
	area.collision_layer = 0
	area.collision_mask = G.L_PROP | G.L_DEBRIS | G.L_BLADE
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(r.size.x, y - bottom + 0.6, r.size.y)
	cs.shape = bx
	cs.position = Vector3(mi.position.x, (y + bottom) * 0.5 + 0.3, mi.position.z)
	area.add_child(cs)
	add_child(area)


func contains(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z)) and p.y > bottom - 0.5 and p.y < y + 2.5


func _physics_process(dt: float) -> void:
	for b in area.get_overlapping_bodies():
		var rb := b as RigidBody3D
		if rb == null or rb.freeze or rb.gravity_scale == 0.0:
			continue
		var depth := y - rb.global_position.y
		if depth < -0.4:
			continue
		var sub := clampf(depth / 0.5 + 0.5, 0.0, 1.0)
		var buoy := _buoyancy(rb)
		# up-thrust (only the submerged share), drag, and the current
		rb.apply_central_force(Vector3.UP * rb.mass * 15.0 * buoy * sub * rb.gravity_scale)
		var drag := 1.0 - minf(0.9, dt * 2.6 * sub)
		rb.linear_velocity = Vector3(rb.linear_velocity.x * drag, rb.linear_velocity.y * (1.0 - minf(0.9, dt * 3.5 * sub)), rb.linear_velocity.z * drag)
		rb.angular_velocity *= 1.0 - minf(0.9, dt * 2.0 * sub)
		if flow != Vector2.ZERO and sub > 0.1:
			rb.apply_central_force(Vector3(flow.x, 0, flow.y) * rb.mass * 2.2 * sub)
		# a splash when something lands in it hard
		if not rb.has_meta("wet") and depth > -0.1:
			rb.set_meta("wet", true)
			if rb.linear_velocity.length() > 4.0:
				splash(Vector3(rb.global_position.x, y, rb.global_position.z), clampf(rb.mass / 40.0, 0.5, 2.0))
	# (forget "wet" for things that left so the next fall splashes again)
	for b in area.get_overlapping_bodies():
		if b is RigidBody3D and b.has_meta("wet") and (b as Node3D).global_position.y > y + 0.6:
			b.remove_meta("wet")


static func _buoyancy(rb: RigidBody3D) -> float:
	if rb is Prop:
		var k: String = (rb as Prop).kind
		if k in ["crate", "barrel", "cardboard", "chair", "desk", "can", "plate", "charge", "cell"]:
			return 1.45 if k != "charge" else 1.2
		return 0.6     # metal pipes, saws, cabinets, blocks of concrete sink (slowly)
	if rb.collision_layer == G.L_DEBRIS:
		return 1.15    # bodies float
	return 0.8


func splash(p: Vector3, size := 1.0) -> void:
	G.fx.splash(Vector3(p.x, y + 0.02, p.z), size)
	G.sfx.play("splash", p, -6.0 + size * 4.0, 0.2)
