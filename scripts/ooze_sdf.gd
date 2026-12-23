class_name OozeSDF
extends MeshInstance3D
## The Ooze drawn as a signed distance field: a smooth union ("metaballs")
## of up to MAXB spheres, raymarched inside a box that bounds them. Balls
## that come near each other merge like liquid; a stretched pseudopod is a
## string of balls that necks and beads; droplets pinch off and fall.
##
## The box is drawn from the inside (back faces), so the camera can be in
## it; the shader writes the true depth of the surface it hits, so walls and
## floors cut the liquid properly and the brain shows through it.
##
## Ooze fills `balls` (world xyz + radius) every frame and calls commit().

const MAXB := 16

const SHADER := """
shader_type spatial;
render_mode blend_mix, cull_front, depth_draw_never, ambient_light_disabled, unshaded;
uniform vec4 balls[16];
uniform int nballs = 0;
// tapered capsules (the pseudopod): a = start xyz + radius, b = end xyz + radius
uniform vec4 cap_a[4];
uniform vec4 cap_b[4];
uniform int ncaps = 0;
uniform float k = 0.28;
uniform float floor_y = -100.0;
uniform vec4 col : source_color = vec4(0.35, 0.95, 0.6, 0.48);
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float hurt = 0.0;
uniform float thin = 0.0;
uniform float wob = 1.0;
uniform int steps = 40;
uniform vec3 light_dir = vec3(0.4, 0.8, 0.3);

float smin(float a, float b, float kk) {
	float h = max(kk - abs(a - b), 0.0) / kk;
	return min(a, b) - h * h * kk * 0.25;
}

float sdf(vec3 p) {
	float d = 1e5;
	for (int i = 0; i < 16; i++) {
		if (i >= nballs) break;
		vec4 b = balls[i];
		d = smin(d, length(p - b.xyz) - b.w, k);
	}
	for (int i = 0; i < 4; i++) {
		if (i >= ncaps) break;
		vec3 pa = p - cap_a[i].xyz;
		vec3 ba = cap_b[i].xyz - cap_a[i].xyz;
		float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
		d = smin(d, length(pa - ba * h) - mix(cap_a[i].w, cap_b[i].w, h), k * 0.6);
	}
	// a living surface: slow ripples
	d += (sin(p.x * 7.0 + TIME * 3.1) * sin(p.z * 6.0 - TIME * 2.3) + sin(p.y * 9.0 + TIME * 4.2) * 0.5) * 0.018 * wob;
	// it can't sink into the floor: it spreads on it
	d = max(d, floor_y - p.y);
	return d;
}

vec3 nrm(vec3 p) {
	vec2 e = vec2(0.006, -0.006);
	return normalize(e.xyy * sdf(p + e.xyy) + e.yyx * sdf(p + e.yyx) + e.yxy * sdf(p + e.yxy) + e.xxx * sdf(p + e.xxx));
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd = normalize(wp - ro);
	float tmax = length(wp - ro);
	// start where the ray enters the bounding box (or at the eye)
	vec3 bmin = (MODEL_MATRIX * vec4(-0.5, -0.5, -0.5, 1.0)).xyz;
	vec3 bmax = (MODEL_MATRIX * vec4(0.5, 0.5, 0.5, 1.0)).xyz;
	vec3 lo = min(bmin, bmax);
	vec3 hi = max(bmin, bmax);
	vec3 inv = 1.0 / rd;
	vec3 t0 = (lo - ro) * inv;
	vec3 t1 = (hi - ro) * inv;
	float tin = max(max(min(t0.x, t1.x), min(t0.y, t1.y)), min(t0.z, t1.z));
	float t = max(tin, 0.0);
	bool hit = false;
	for (int i = 0; i < 64; i++) {
		if (i >= steps) break;
		float d = sdf(ro + rd * t);
		if (d < 0.0015 * t + 0.002) { hit = true; break; }
		t += d * 0.9;
		if (t > tmax) break;
	}
	if (!hit) discard;
	vec3 p = ro + rd * t;
	vec3 n = nrm(p);
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	// (OpenGL / Compatibility: NDC depth -1..1 -> 0..1)
	DEPTH = clip.z / clip.w * 0.5 + 0.5;
	// shading: wet, glossy, glowing a little from inside
	vec3 v = -rd;
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.4);
	vec3 l = normalize(light_dir);
	float dif = clamp(dot(n, l), 0.0, 1.0) * 0.5 + 0.5;
	vec3 h = normalize(l + v);
	float spec = pow(clamp(dot(n, h), 0.0, 1.0), 60.0);
	// thicker in the middle of the mass: march on a little to see how deep it is
	float th = 0.0;
	for (int j = 1; j <= 4; j++) {
		th += clamp(-sdf(p + rd * 0.12 * float(j)), 0.0, 0.2);
	}
	vec3 c = col.rgb * (amb.rgb * 0.9 + 0.25) * dif;
	c += col.rgb * fres * 0.9 * (amb.rgb + 0.3);
	c += vec3(1.0) * spec * 0.8 * (amb.rgb + 0.4);
	c += vec3(hurt, hurt * 0.15, 0.0);
	ALBEDO = c;
	ALPHA = clamp(col.a * (1.0 - thin * 0.6) + fres * 0.35 + th * 0.6 + spec * 0.4, 0.06, 0.95);
}
"""

static var _shader: Shader
var mat: ShaderMaterial
var balls := PackedVector4Array()
## [a: Vector4, b: Vector4] tapered capsules (up to 4)
var caps: Array = []


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = _shader
	mesh = BoxMesh.new()
	material_override = mat
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.0


## Upload the balls and fit the box round them (plus the blend margin).
func commit(floor_y: float, blend: float) -> void:
	var n := mini(balls.size(), MAXB)
	if n == 0:
		visible = false
		return
	visible = true
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var up := PackedVector4Array()
	up.resize(MAXB)
	for i in n:
		var b := balls[i]
		up[i] = b
		var c := Vector3(b.x, b.y, b.z)
		lo = lo.min(c - Vector3.ONE * b.w)
		hi = hi.max(c + Vector3.ONE * b.w)
	var ca := PackedVector4Array()
	var cb := PackedVector4Array()
	ca.resize(4)
	cb.resize(4)
	var nc := mini(caps.size(), 4)
	for i in nc:
		var a4: Vector4 = caps[i][0]
		var b4: Vector4 = caps[i][1]
		ca[i] = a4
		cb[i] = b4
		for e in [a4, b4]:
			var c2 := Vector3(e.x, e.y, e.z)
			lo = lo.min(c2 - Vector3.ONE * e.w)
			hi = hi.max(c2 + Vector3.ONE * e.w)
	mat.set_shader_parameter("cap_a", ca)
	mat.set_shader_parameter("cap_b", cb)
	mat.set_shader_parameter("ncaps", nc)
	var m := Vector3.ONE * (blend * 0.5 + 0.08)
	lo -= m
	hi += m
	lo.y = maxf(lo.y, floor_y - 0.02)
	global_transform = Transform3D(Basis.from_scale(hi - lo), (lo + hi) * 0.5)
	mat.set_shader_parameter("balls", up)
	mat.set_shader_parameter("nballs", n)
	mat.set_shader_parameter("k", blend)
	mat.set_shader_parameter("floor_y", floor_y)
	# far away: fewer steps
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		var dist := cam.global_position.distance_to((lo + hi) * 0.5)
		mat.set_shader_parameter("steps", 40 if dist < 12.0 else (28 if dist < 30.0 else 18))
