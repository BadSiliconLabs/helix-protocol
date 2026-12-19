class_name TexGen
extends RefCounted
## Procedural low-res textures and simple meshes. Everything is generated at
## runtime so the project ships with zero binary art assets.

const S := 64

static var _tex := {}
static var _mats := {}


# ---------------------------------------------------------------- noise ----

static func hsh(x: int, y: int, s: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 65535) / 65535.0


static func vnoise(x: float, y: float, p: int, s: int) -> float:
	var xi := int(floorf(x))
	var yi := int(floorf(y))
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var x0 := posmod(xi, p)
	var x1 := posmod(xi + 1, p)
	var y0 := posmod(yi, p)
	var y1 := posmod(yi + 1, p)
	var a := lerpf(hsh(x0, y0, s), hsh(x1, y0, s), fx)
	var b := lerpf(hsh(x0, y1, s), hsh(x1, y1, s), fx)
	return lerpf(a, b, fy)


## Tileable fractal noise; u, v in 0..1.
static func fbm(u: float, v: float, base: int, s: int, octaves := 4) -> float:
	var sum := 0.0
	var amp := 0.5
	var p := base
	for i in octaves:
		sum += amp * vnoise(u * p, v * p, p, s + i * 17)
		amp *= 0.5
		p *= 2
	return sum / (1.0 - pow(0.5, octaves))


# ------------------------------------------------------------- textures ----

static func tex(tname: String) -> ImageTexture:
	if _tex.has(tname):
		return _tex[tname]
	var img: Image
	match tname:
		"concrete": img = _concrete()
		"metal": img = _metal()
		"tile": img = _tile()
		"floor": img = _floor()
		"ceiling": img = _ceiling()
		"ground": img = _ground()
		"crate": img = _crate()
		"barrel": img = _barrel()
		"door": img = _door()
		"cardboard": img = _cardboard()
		"paintcan": img = _paintcan()
		"cabinet": img = _cabinet()
		"desk": img = _desk()
		"exit": img = _exit()
		"hole": img = _hole()
		"flash": img = _flash()
		"sky": img = _sky()
		_: img = _grain()
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[tname] = t
	return t


static func _img(w := S, h := S, alpha := false) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8 if alpha else Image.FORMAT_RGB8)


static func _cracks(img: Image, seed_v: int, count: int, factor: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var w := img.get_width()
	var h := img.get_height()
	for c in count:
		var x := rng.randi_range(0, w - 1)
		var y := rng.randi_range(0, h - 1)
		var steps := rng.randi_range(12, 34)
		for i in steps:
			x = posmod(x + rng.randi_range(-1, 1), w)
			y = posmod(y + 1, h)
			img.set_pixel(x, y, img.get_pixel(x, y) * factor)


static func _concrete() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var g := 0.42 + (fbm(u, v, 4, 11) - 0.5) * 0.3 + (hsh(x, y, 3) - 0.5) * 0.07
			if y == 0 or y == 31:
				g *= 0.7
			elif y == 1 or y == 32:
				g *= 1.1
			if fbm(u, v, 2, 5) > 0.63:
				g *= 0.84
			img.set_pixel(x, y, Color(g, g * 0.97, g * 0.93))
	_cracks(img, 7, 4, 0.62)
	return img


static func _metal() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var g := 0.36 + (fbm(u, v, 8, 21) - 0.5) * 0.12 + (hsh(x, 0, 9) - 0.5) * 0.05
			var c := Color(g * 0.92, g, g * 1.06)
			var px := x % 32
			var py := y % 32
			if px == 0 or py == 0:
				c = c * 0.5
			elif px == 1 or py == 1:
				c = c * 1.25
			if (px == 4 or px == 28) and (py == 4 or py == 28):
				c = Color(0.6, 0.62, 0.64)
			elif (px == 5 or px == 29) and (py == 5 or py == 29):
				c = c * 0.55
			var rust := fbm(u, v, 4, 33)
			if rust > 0.64:
				c = c.lerp(Color(0.38, 0.21, 0.1), clampf((rust - 0.64) * 3.0, 0.0, 1.0))
			img.set_pixel(x, y, c)
	return img


static func _tile() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var tint := 0.88 + hsh(x / 16, y / 16, 4) * 0.12
			var c := Color(0.70, 0.77, 0.72) * tint
			if x % 16 == 0 or y % 16 == 0:
				c = Color(0.36, 0.38, 0.36)
			c = c * (1.0 - fbm(u, v, 4, 44) * 0.32) * (1.0 - v * v * 0.22)
			c = c * (0.96 + hsh(x, y, 5) * 0.06)
			img.set_pixel(x, y, c)
	_cracks(img, 19, 2, 0.6)
	return img


static func _floor() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var t := ((x / 32) + (y / 32)) % 2
			var g := (0.33 if t == 0 else 0.26) + (fbm(u, v, 8, 55) - 0.5) * 0.1 + (hsh(x, y, 6) - 0.5) * 0.04
			if x % 32 == 0 or y % 32 == 0:
				g = 0.15
			img.set_pixel(x, y, Color(g, g * 0.97, g * 0.92))
	return img


static func _ceiling() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var g := 0.52 + (hsh(x, y, 8) - 0.5) * 0.06
			if hsh(x, y, 12) > 0.93:
				g -= 0.12
			if x % 32 == 0 or y % 32 == 0:
				g = 0.28
			elif x % 32 == 1 or y % 32 == 1:
				g = 0.62
			img.set_pixel(x, y, Color(g, g, g * 0.97))
	return img


static func _ground() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var g := 0.29 + (fbm(u, v, 4, 66) - 0.5) * 0.22 + (hsh(x, y, 2) - 0.5) * 0.09
			var c := Color(g, g * 0.98, g * 0.92)
			if fbm(u, v, 2, 77) < 0.33:
				c = c.lerp(Color(0.12, 0.14, 0.17), 0.6)
			img.set_pixel(x, y, c)
	_cracks(img, 3, 5, 0.6)
	return img


static func _crate() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var g := 0.8 + hsh(x / 6, y, 5) * 0.25
			var c := Color(0.55, 0.39, 0.22) * g
			if y % 16 == 0:
				c = c * 0.55
			var border := x < 6 or x > 57 or y < 6 or y > 57
			var diag := absi(x - y) < 4 or absi(x + y - 63) < 4
			if border or diag:
				c = Color(0.45, 0.31, 0.17) * (0.85 + hsh(x / 5, y / 5, 9) * 0.2)
			if (x == 6 or x == 57) and y >= 6 and y <= 57:
				c = c * 0.55
			if (y == 6 or y == 57) and x >= 6 and x <= 57:
				c = c * 0.55
			if (x == 2 or x == 61) and (y == 2 or y == 61):
				c = Color(0.62, 0.62, 0.6)
			img.set_pixel(x, y, c)
	return img


static func _barrel() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var c := Color(0.6, 0.14, 0.09) * (0.82 + fbm(u, v, 8, 88) * 0.3)
			if y == 9 or y == 10 or y == 53 or y == 54:
				c = c * 0.5
			elif y == 11 or y == 55:
				c = c * 1.25
			if y >= 25 and y < 39:
				c = Color(0.88, 0.72, 0.1) if ((x + y) / 6) % 2 == 0 else Color(0.08, 0.08, 0.08)
			if hsh(x, y, 31) > 0.975:
				c = Color(0.55, 0.53, 0.5)
			if y < 3 or y > 60:
				c = c * 0.6
			img.set_pixel(x, y, c)
	return img


static func _cardboard() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var c := Color(0.62, 0.46, 0.28) * (0.88 + fbm(u, v, 8, 121) * 0.2)
			if x % 6 == 0:
				c = c * 0.94
			if y >= 28 and y < 36:
				c = Color(0.72, 0.66, 0.5) * (0.92 + hsh(x, y, 4) * 0.1)
			if x < 2 or x > 61 or y < 2 or y > 61:
				c = c * 0.7
			if x > 8 and x < 22 and y > 44 and y < 54 and hsh(x / 2, y / 2, 8) > 0.45:
				c = Color(0.15, 0.13, 0.1)
			img.set_pixel(x, y, c)
	return img


static func _paintcan() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var c := Color(0.78, 0.78, 0.76) * (0.9 + hsh(x, y, 3) * 0.1)
			if y > 20 and y < 44:
				c = Color(0.2, 0.45, 0.6) if (x / 32) % 2 == 0 else Color(0.75, 0.3, 0.15)
			if y < 4 or y > 59:
				c = Color(0.5, 0.5, 0.5)
			if hsh(x, y, 9) > 0.97:
				c = c * 0.6
			img.set_pixel(x, y, c)
	return img


static func _cabinet() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var c := Color(0.42, 0.44, 0.42) * (0.9 + fbm(u, v, 8, 141) * 0.15)
			var dy := y % 21
			if dy == 0:
				c = c * 0.45
			elif dy == 1:
				c = c * 1.2
			if dy >= 7 and dy <= 9 and x >= 24 and x <= 39:
				c = Color(0.7, 0.7, 0.68)
			if dy >= 3 and dy <= 5 and x >= 28 and x <= 35:
				c = Color(0.85, 0.83, 0.75)
			img.set_pixel(x, y, c)
	return img


static func _desk() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var g := 0.85 + hsh(x / 8, y, 7) * 0.15
			var c := Color(0.55, 0.42, 0.3) * g
			if x < 2 or x > 61 or y < 2 or y > 61:
				c = Color(0.2, 0.2, 0.2)
			img.set_pixel(x, y, c)
	return img


static func _door() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var c := Color(0.3, 0.35, 0.36) * (0.88 + fbm(u, v, 8, 91) * 0.22)
			if y % 16 == 8:
				c = c * 1.25
			elif y % 16 == 9:
				c = c * 0.65
			if x == 31 or x == 32:
				c = Color(0.08, 0.09, 0.09)
			if y > 54 or y < 5:
				c = Color(0.86, 0.7, 0.1) if ((x + y) / 5) % 2 == 0 else Color(0.09, 0.09, 0.08)
			if x < 2 or x > 61:
				c = c * 0.6
			img.set_pixel(x, y, c)
	return img


static func _exit() -> Image:
	var img := _img()
	for y in S:
		for x in S:
			var c := Color(0.3, 0.32, 0.32)
			if x % 8 < 6 and y % 8 < 6:
				c = Color(0.08, 0.09, 0.09)
			var ax := absi(x - 32)
			if ax < 20 and posmod(y + ax, 22) < 5:
				c = Color(0.3, 0.95, 0.82)
			img.set_pixel(x, y, c)
	return img


static func _hole() -> Image:
	var img := _img(32, 32, true)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() + (hsh(x, y, 3) - 0.5) * 4.0
			var c := Color(0, 0, 0, 0)
			if d < 5.0:
				c = Color(0.03, 0.03, 0.03, 1.0)
			elif d < 10.0:
				c = Color(0.16, 0.15, 0.14, 1.0 if hsh(x, y, 4) > (d - 5.0) / 5.0 else 0.0)
			img.set_pixel(x, y, c)
	return img


static func _flash() -> Image:
	var img := _img(32, 32, true)
	for y in 32:
		for x in 32:
			var p := Vector2(x - 15.5, y - 15.5)
			var r := p.length() / 16.0
			var a := p.angle()
			var spikes := 0.55 + 0.45 * absf(cos(a * 3.0))
			var k := clampf(1.0 - r / spikes, 0.0, 1.0)
			k = k * k
			img.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * k, 0.5 + 0.5 * k, k))
	return img


static func _sky() -> Image:
	var w := 128
	var h := 64
	var img := _img(w, h)
	var top := Color(0.22, 0.26, 0.31)
	var hor := Color(0.6, 0.62, 0.6)
	for y in h:
		for x in w:
			var u := float(x) / w
			var v := float(y) / h
			var t := clampf(v * 2.0, 0.0, 1.0)
			var c := top.lerp(hor, t * t)
			var n := fbm(u, v, 8, 99)
			c = c.lerp(Color(0.72, 0.72, 0.74), clampf((n - 0.45) * 2.2, 0.0, 1.0) * 0.55 * (1.0 - t * 0.6))
			if v > 0.5:
				c = hor * 0.8
			img.set_pixel(x, y, c)
	return img


static func _grain() -> Image:
	var img := _img(32, 32)
	for y in 32:
		for x in 32:
			var g := 0.86 + hsh(x, y, 1) * 0.14
			img.set_pixel(x, y, Color(g, g, g))
	return img


# ------------------------------------------------------------ materials ----

## Shared unshaded material for baked-lit level geometry.
static func mat(tname: String) -> StandardMaterial3D:
	if _mats.has(tname):
		return _mats[tname]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex(tname)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mats[tname] = m
	return m


## First-person weapon material: normal depth testing within the viewmodel,
## but depth is squeezed right up against the near plane so the gun never
## pokes through walls.
const VM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Godot 4.3+ uses reversed-Z (near plane = w), so pull depth towards w.
	POSITION.z = mix(POSITION.w, POSITION.z, 0.06);
}
void fragment() {
	ALBEDO = texture(tex, UV).rgb * COLOR.rgb * tint.rgb;
}
"""
static var _vm_shader: Shader


static func vm_mat(col: Color) -> ShaderMaterial:
	if _vm_shader == null:
		_vm_shader = Shader.new()
		_vm_shader.code = VM_SHADER
	var m := ShaderMaterial.new()
	m.shader = _vm_shader
	m.set_shader_parameter("tex", tex("grain"))
	m.set_shader_parameter("tint", col)
	return m


## Fresh per-object material whose albedo_color is driven by sampled light.
static func lit_mat(tname: String, col := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex(tname)
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return m


static func glow_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


# --------------------------------------------------------------- meshes ----

## Box with full 0..1 UVs per face and baked per-face shading in vertex colour
## (fake directional light, since all materials are unshaded).
static func box(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hs := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), 0.85],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), 0.62],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), 0.74],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.7],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), 1.0],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.45],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var a: Vector3 = (f[1] as Vector3) * hs
		var b: Vector3 = (f[2] as Vector3) * hs
		var k: float = f[3]
		var c := n * hs
		var p := [c - a - b, c + a - b, c + a + b, c - a + b]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(Color(k, k, k))
			st.set_normal(n)
			st.set_uv(uv[i])
			st.add_vertex(p[i])
	return st.commit()


## Flat circular saw blade lying in the XZ plane: jagged teeth, steel body,
## dark hub. Shading is baked into vertex colours.
static func sawblade(r: float, thick: float, teeth := 20) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := thick * 0.5
	var n := teeth * 2
	var outline: Array[Vector3] = []
	for i in n:
		# sawtooth: tip, then a notch slightly rotated back
		var a := TAU * i / n
		var rr := r if i % 2 == 0 else r * 0.84
		if i % 2 == 1:
			a -= TAU / n * 0.6
		outline.append(Vector3(cos(a) * rr, 0, sin(a) * rr))
	var hub := r * 0.22
	for side in [1.0, -1.0]:
		var y: float = hh * side
		var shade := 0.95 if side > 0 else 0.6
		for i in n:
			var p0: Vector3 = outline[i]
			var p1: Vector3 = outline[(i + 1) % n]
			var h0 := p0.normalized() * hub
			var h1 := p1.normalized() * hub
			# steel ring between hub and teeth
			for v in [[h0, 0.8], [p0, 1.0], [p1, 1.0], [h0, 0.8], [p1, 1.0], [h1, 0.8]]:
				var k: float = v[1] * shade
				st.set_color(Color(0.72 * k, 0.74 * k, 0.76 * k))
				st.set_uv(Vector2(0.5, 0.5))
				st.add_vertex((v[0] as Vector3) + Vector3(0, y, 0))
			# dark hub
			for v in [Vector3.ZERO, h0, h1]:
				st.set_color(Color(0.18, 0.18, 0.2) * shade)
				st.set_uv(Vector2(0.5, 0.5))
				st.add_vertex(v + Vector3(0, y, 0))
	# rim
	for i in n:
		var p0: Vector3 = outline[i]
		var p1: Vector3 = outline[(i + 1) % n]
		for v in [p0 + Vector3(0, -hh, 0), p1 + Vector3(0, -hh, 0), p1 + Vector3(0, hh, 0), p0 + Vector3(0, -hh, 0), p1 + Vector3(0, hh, 0), p0 + Vector3(0, hh, 0)]:
			st.set_color(Color(0.55, 0.56, 0.58))
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(v)
	return st.commit()


## Upright cylinder centred on origin; side UVs wrap u around, v top->bottom.
static func cylinder(r: float, h: float, seg := 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := h * 0.5
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var k0 := 0.6 + 0.4 * maxf(0.0, cos(a0 - 0.8))
		var k1 := 0.6 + 0.4 * maxf(0.0, cos(a1 - 0.8))
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var verts := [
			[p0 + Vector3(0, -hh, 0), Vector2(u0, 1), k0],
			[p1 + Vector3(0, -hh, 0), Vector2(u1, 1), k1],
			[p1 + Vector3(0, hh, 0), Vector2(u1, 0), k1],
			[p0 + Vector3(0, -hh, 0), Vector2(u0, 1), k0],
			[p1 + Vector3(0, hh, 0), Vector2(u1, 0), k1],
			[p0 + Vector3(0, hh, 0), Vector2(u0, 0), k0],
		]
		for v in verts:
			var kk: float = v[2]
			st.set_color(Color(kk, kk, kk))
			st.set_uv(v[1])
			st.add_vertex(v[0])
		# caps (sample a dark rim row of the texture)
		for cap in [[hh, 0.95, p0, p1], [-hh, 0.4, p1, p0]]:
			var y: float = cap[0]
			var ck: float = cap[1]
			var ca: Vector3 = cap[2]
			var cb: Vector3 = cap[3]
			for p in [Vector3(0, y, 0), ca + Vector3(0, y, 0), cb + Vector3(0, y, 0)]:
				st.set_color(Color(ck, ck, ck))
				st.set_uv(Vector2(0.5, 0.02))
				st.add_vertex(p)
	return st.commit()
