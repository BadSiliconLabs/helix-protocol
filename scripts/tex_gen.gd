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

## v2 textures: 128 px, height-map embossed, cached to user:// after the
## first launch (generation is too slow to repeat on every phone start).
const T2 := 128
const TEX_VERSION := 5
const V2 := ["concrete", "metal", "tile", "floor", "ceiling", "ground", "crate", "barrel", "door",
	"armor", "fabric", "skin", "gunmetal", "desk", "brick", "grate", "rust", "planks", "hazard"]
static var _nz := {}


static func tex(tname: String) -> ImageTexture:
	if _tex.has(tname):
		return _tex[tname]
	if tname in V2:
		var path := "user://texcache_v%d/%s.png" % [TEX_VERSION, tname]
		var cached: Image = null
		if FileAccess.file_exists(path):
			cached = Image.load_from_file(path)
		if cached == null:
			cached = _gen_v2(tname)
			DirAccess.make_dir_recursive_absolute("user://texcache_v%d" % TEX_VERSION)
			cached.save_png(path)
		cached.generate_mipmaps()
		var tv := ImageTexture.create_from_image(cached)
		_tex[tname] = tv
		return tv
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
		"splat": img = _splat()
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


## Paint splat: a lumpy blob with droplets around it (alpha), the red
## channel carries a little sheen variation.
static func _splat() -> Image:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5) - c
			var a := atan2(p.y, p.x)
			var r := 9.0 + 2.2 * sin(a * 3.0 + 1.0) + 1.6 * sin(a * 7.0) + 1.2 * sin(a * 11.0 + 2.0)
			var inside := p.length() < r
			# droplets
			for k in 7:
				var da := k * 0.9 + 0.4
				var dc := Vector2(cos(da), sin(da)) * (12.5 + (k % 3) * 1.3)
				if p.distance_to(dc) < 1.2 + (k % 2):
					inside = true
			var sheen := 0.5 + 0.5 * sin(p.x * 0.4 + p.y * 0.25)
			img.set_pixel(x, y, Color(sheen, sheen, sheen, 1.0 if inside else 0.0))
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

## Lighting model (shared by the world, objects, enemies and the viewmodel):
##   final = albedo * ambient  (baked indirect light, through EMISSION)
##         + albedo * real lights  (Godot omni / spot / directional lights)
## In "classic" lighting mode no lamp lights exist and the ambient term holds
## the full baked lighting, which reproduces the old unshaded look exactly.
const LIT_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, %s;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
// how much the baked vertex shade (bevel highlights) also darkens direct light
uniform float vshade = 0.4;
uniform float rough = 0.8;
uniform float spec = 0.3;
// procedural macro noise (big patches, breaks up the tiling), water
// caustics on what's under water, a Fresnel rim on objects
uniform sampler2D macro_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float macro = 0.0;
uniform vec4 caus_rect = vec4(0.0);
uniform float caus_y = -1000.0;
uniform float rim = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float caustic(vec2 p, float t) {
	vec2 q = p * 1.25;
	float c = sin(q.x * 2.1 + t * 1.1 + sin(q.y * 1.7 + t * 0.7) * 1.6);
	c += sin(q.y * 2.3 - t * 0.9 + sin(q.x * 1.9 - t * 0.6) * 1.6);
	c = abs(c) * 0.5;
	return pow(clamp(1.0 - c, 0.0, 1.0), 7.0) * 1.8;
}
vec3 macro_tint(vec3 a) {
	if (macro <= 0.0) { return a; }
	float m1 = texture(macro_tex, wpos.xz * 0.011).r;
	float m2 = texture(macro_tex, wpos.xz * 0.057 + vec2(0.37, 0.11)).r;
	return a * mix(1.0, (0.68 + 0.64 * m1) * (0.86 + 0.28 * m2), macro);
}
vec3 extras(vec3 a, vec3 n, vec3 v, vec3 ambc) {
	vec3 e = vec3(0.0);
	if (wpos.y < caus_y && wpos.x > caus_rect.x && wpos.z > caus_rect.y && wpos.x < caus_rect.z && wpos.z < caus_rect.w) {
		float dep = caus_y - wpos.y;
		e += a * caustic(wpos.xz, TIME) * 0.55 * exp(-dep * 0.28) * smoothstep(0.0, 0.25, dep);
	}
	if (rim > 0.0) {
		e += a * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0) * rim * (ambc + vec3(0.25));
	}
	return e;
}
void fragment() {
	vec3 a = macro_tint(texture(tex, UV).rgb * tint.rgb);
	ALBEDO = a * mix(vec3(1.0), COLOR.rgb, vshade);
	EMISSION = a * COLOR.rgb * amb.rgb + extras(a, NORMAL, VIEW, amb.rgb);
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""
static var _shaders := {}

## HD materials: CC0 photo-scanned PBR textures (ambientCG.com), with normal
## and roughness maps. The baked light is "bumped" too: the normal map
## shades the baked (emission) term against a fixed key direction, so the
## relief reads everywhere, not only under real-time lamps (a cheap version
## of Source's bumped lightmaps).
const HD_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, %s;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rmap : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float vshade = 0.4;
uniform float rough = 0.8;
uniform float spec = 0.3;
uniform float uvs = 1.0;
uniform float gain = 1.0;
uniform float bump = 1.0;
// which channel of rmap holds roughness (Poly Haven ARM maps: green)
uniform int rch = 0;
// procedural macro noise (big patches, breaks up the tiling), water
// caustics on what's under water, a Fresnel rim on objects
uniform sampler2D macro_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float macro = 0.0;
uniform vec4 caus_rect = vec4(0.0);
uniform float caus_y = -1000.0;
uniform float rim = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float caustic(vec2 p, float t) {
	vec2 q = p * 1.25;
	float c = sin(q.x * 2.1 + t * 1.1 + sin(q.y * 1.7 + t * 0.7) * 1.6);
	c += sin(q.y * 2.3 - t * 0.9 + sin(q.x * 1.9 - t * 0.6) * 1.6);
	c = abs(c) * 0.5;
	return pow(clamp(1.0 - c, 0.0, 1.0), 7.0) * 1.8;
}
vec3 macro_tint(vec3 a) {
	if (macro <= 0.0) { return a; }
	float m1 = texture(macro_tex, wpos.xz * 0.011).r;
	float m2 = texture(macro_tex, wpos.xz * 0.057 + vec2(0.37, 0.11)).r;
	return a * mix(1.0, (0.68 + 0.64 * m1) * (0.86 + 0.28 * m2), macro);
}
vec3 extras(vec3 a, vec3 n, vec3 v, vec3 ambc) {
	vec3 e = vec3(0.0);
	if (wpos.y < caus_y && wpos.x > caus_rect.x && wpos.z > caus_rect.y && wpos.x < caus_rect.z && wpos.z < caus_rect.w) {
		float dep = caus_y - wpos.y;
		e += a * caustic(wpos.xz, TIME) * 0.55 * exp(-dep * 0.28) * smoothstep(0.0, 0.25, dep);
	}
	if (rim > 0.0) {
		e += a * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0) * rim * (ambc + vec3(0.25));
	}
	return e;
}
void fragment() {
	vec2 uv = UV * uvs;
	vec3 a = macro_tint(texture(tex, uv).rgb * tint.rgb * gain);
	vec3 nt = texture(nmap, uv).rgb;
	vec3 tn = normalize(nt * 2.0 - 1.0);
	float relief = 0.72 + 0.42 * clamp(dot(tn, normalize(vec3(-0.35, 0.5, 0.8))), 0.0, 1.0);
	relief = mix(1.0, relief, bump);
	ALBEDO = a * mix(vec3(1.0), COLOR.rgb, vshade);
	EMISSION = a * COLOR.rgb * amb.rgb * relief + extras(a, NORMAL, VIEW, amb.rgb);
	NORMAL_MAP = nt;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = clamp(texture(rmap, uv)[rch] * rough * 1.25, 0.05, 1.0);
	SPECULAR = spec;
}
"""
## key -> [uv scale, brightness gain]
const HD := {
	"concrete": [1.0, 1.3], "metal": [1.0, 1.8], "tile": [1.5, 1.1], "floor": [1.0, 1.4],
	"ceiling": [1.0, 1.1], "ground": [1.0, 0.85], "brick": [1.6, 1.25], "grate": [1.0, 1.7],
	"rust": [1.0, 1.1], "planks": [1.0, 1.25], "crate": [1.0, 1.15], "desk": [1.0, 1.2],
	"armor": [1.0, 1.0], "fabric": [1.0, 1.3], "gunmetal": [1.0, 1.6],
	"grass": [1.0, 0.72], "dirt": [1.0, 0.7], "forest": [1.0, 1.0], "rock": [1.0, 1.1],
	"bark": [1.0, 1.1], "foliage": [2.0, 1.15],
}
static var _hd_shaders := {}
static var _hd_tex := {}


## materials made from another's photo textures, tinted
const HD_ALIAS := {"sand": ["dirt", Color(1.18, 1.06, 0.88)]}


static func hd_ok(tname: String) -> bool:
	if HD_ALIAS.has(tname):
		return hd_ok(str(HD_ALIAS[tname][0]))
	return HD.has(tname) and str(G.settings.get("tex", "hd")) == "hd" and ResourceLoader.exists("res://textures/hd/%s_c.jpg" % tname)


static func _hd_t(tname: String, kind: String) -> Texture2D:
	var k := tname + kind
	if not _hd_tex.has(k):
		var p := "res://textures/hd/%s_%s.jpg" % [tname, kind]
		_hd_tex[k] = load(p) if ResourceLoader.exists(p) else null
	return _hd_tex[k]


static func _hd_mat(tname: String, cull := "cull_back") -> ShaderMaterial:
	if HD_ALIAS.has(tname):
		var am := _hd_mat(str(HD_ALIAS[tname][0]), cull)
		am.set_shader_parameter("tint", HD_ALIAS[tname][1])
		return am
	if not _hd_shaders.has(cull):
		var sh := Shader.new()
		sh.code = HD_SHADER % cull
		_hd_shaders[cull] = sh
	var m := ShaderMaterial.new()
	m.shader = _hd_shaders[cull]
	m.set_shader_parameter("tex", _hd_t(tname, "c"))
	var nm := _hd_t(tname, "n")
	if nm:
		m.set_shader_parameter("nmap", nm)
	else:
		m.set_shader_parameter("bump", 0.0)
	var rm := _hd_t(tname, "r")
	if rm:
		m.set_shader_parameter("rmap", rm)
	m.set_shader_parameter("uvs", float(HD[tname][0]))
	m.set_shader_parameter("gain", float(HD[tname][1]))
	return m


static var _hd_vm: Shader


## The HD material drawn like the viewmodel (see VM_SHADER).
static func hd_vm_shader() -> Shader:
	if _hd_vm == null:
		_hd_vm = Shader.new()
		_hd_vm.code = (HD_SHADER % "cull_back").replace("""void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}""", """const float VM_TAN = 0.52;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.xy *= (1.0 / abs(PROJECTION_MATRIX[1][1])) / VM_TAN;
	POSITION.z = mix(POSITION.w, POSITION.z, 0.06);
}""")
	return _hd_vm


static func _lit_shader(cull: String) -> Shader:
	if not _shaders.has(cull):
		var sh := Shader.new()
		sh.code = LIT_SHADER % cull
		_shaders[cull] = sh
	return _shaders[cull]


## Shared material for level geometry: baked light comes in vertex colours.
static func mat(tname: String) -> ShaderMaterial:
	if _mats.has(tname):
		return _mats[tname]
	var m: ShaderMaterial
	if hd_ok(tname):
		m = _hd_mat(tname)
	else:
		m = ShaderMaterial.new()
		m.shader = _lit_shader("cull_back")
		m.set_shader_parameter("tex", tex(tname))
	m.set_shader_parameter("amb", Color.WHITE)
	m.set_shader_parameter("vshade", 0.0)
	if tname in MACRO:
		m.set_shader_parameter("macro", MACRO[tname])
		m.set_shader_parameter("macro_tex", macro_noise())
	m.set_shader_parameter("rough", 0.55 if tname in ["tile", "floor", "metal"] else 0.85)
	m.set_shader_parameter("spec", 0.4 if tname in ["tile", "floor", "metal"] else (0.04 if tname in ["grass", "dirt", "forest", "bark", "rock"] else 0.2))
	_mats[tname] = m
	return m


## A cheaper material for small detail pieces: the plain lit shader on the
## same texture (no normal map, macro noise or caustics); pipes, brackets and
## panels are too small for the HD shader's work to show.
static var _lite: Dictionary = {}


static func mat_lite(tname: String) -> ShaderMaterial:
	if _lite.has(tname):
		return _lite[tname]
	var m := ShaderMaterial.new()
	m.shader = _lit_shader("cull_back")
	m.set_shader_parameter("tex", tex(tname))
	m.set_shader_parameter("amb", Color.WHITE)
	m.set_shader_parameter("vshade", 0.0)
	_lite[tname] = m
	return m


## First-person weapon material: normal depth testing within the viewmodel,
## but depth is squeezed right up against the near plane so the gun never
## pokes through walls. Lit like everything else.
const VM_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, cull_back;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 amb : source_color = vec4(0.6, 0.6, 0.6, 1.0);
// the viewmodel has its own, narrower field of view (like Source games):
// no fisheye stretching, and the gun keeps its size when the FOV changes
const float VM_TAN = 0.52;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// (abs: the Compatibility renderer flips Y when drawing off-screen)
	POSITION.xy *= (1.0 / abs(PROJECTION_MATRIX[1][1])) / VM_TAN;
	// Godot 4.3+ uses reversed-Z (near plane = w), so pull depth towards w.
	POSITION.z = mix(POSITION.w, POSITION.z, 0.06);
}
void fragment() {
	vec3 a = texture(tex, UV).rgb * tint.rgb;
	ALBEDO = a * mix(1.0, COLOR.r, 0.4);
	EMISSION = a * COLOR.rgb * amb.rgb;
	ROUGHNESS = 0.5;
	SPECULAR = 0.5;
}
"""
static var _vm_shader: Shader
## must match VM_TAN in the shader: tan(half the viewmodel FOV)
const VM_TAN := 0.52


static var _vm_hd_shader: Shader


static func vm_mat(col: Color, texname := "grain") -> ShaderMaterial:
	if _vm_shader == null:
		_vm_shader = Shader.new()
		_vm_shader.code = VM_SHADER
		_vm_hd_shader = Shader.new()
		_vm_hd_shader.code = VM_SHADER.replace("uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;", "uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform float gain = 1.0;").replace("vec3 a = texture(tex, UV).rgb * tint.rgb;", "vec3 a = texture(tex, UV * 2.0).rgb * tint.rgb * gain;")
	var m := ShaderMaterial.new()
	if hd_ok(texname):
		m.shader = _vm_hd_shader
		m.set_shader_parameter("tex", _hd_t(texname, "c"))
		m.set_shader_parameter("gain", float(HD[texname][1]) * 1.2)
		m.set_shader_parameter("tint", col)
		return m
	m.shader = _vm_shader
	m.set_shader_parameter("tex", tex(texname))
	m.set_shader_parameter("tint", col)
	return m


## Materials for Mk models: paint comes from vertex colours (rgb colour,
## alpha = metallic), the photo texture only adds grain and a normal map.
const MODEL_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, cull_back;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dnorm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 amb : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float dstr = 0.6;
uniform float nstr = 0.6;
uniform float glow = 0.0;
uniform float gain = 1.0;
uniform float rim = 0.5;
//VM_VERTEX
void fragment() {
	vec3 d = texture(detail, UV).rgb;
	float dl = dot(d, vec3(0.3333));
	vec3 base = COLOR.rgb * tint.rgb * gain * mix(1.0, clamp(0.45 + dl * 1.15, 0.55, 1.45), dstr);
	ALBEDO = base;
	EMISSION = base * amb.rgb + base * glow + base * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * rim * (amb.rgb + vec3(0.25));
	NORMAL_MAP = texture(dnorm, UV).rgb;
	NORMAL_MAP_DEPTH = nstr;
	METALLIC = COLOR.a * 0.55;
	ROUGHNESS = mix(0.82, 0.3, COLOR.a);
	SPECULAR = 0.5;
}
"""
const MODEL_VM_VERTEX := """
const float VM_TAN = 0.52;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.xy *= (1.0 / abs(PROJECTION_MATRIX[1][1])) / VM_TAN;
	POSITION.z = mix(POSITION.w, POSITION.z, 0.06);
}
"""
static var _model_sh := {}
## per-texture strength of the grain (photo textures differ a lot)
const MODEL_DETAIL := {"gunmetal": [0.45, 0.5], "fabric": [0.55, 0.7], "desk": [0.9, 0.5], "planks": [0.85, 0.6],
	"metal": [0.5, 0.5], "armor": [0.5, 0.6], "concrete": [0.7, 0.8], "rust": [0.9, 0.7], "crate": [0.8, 0.6], "grate": [0.4, 0.5]}


static func model_mat(detail: String, vm := false) -> ShaderMaterial:
	var key := "vm" if vm else "world"
	if not _model_sh.has(key):
		var sh := Shader.new()
		sh.code = MODEL_SHADER.replace("//VM_VERTEX", MODEL_VM_VERTEX if vm else "")
		_model_sh[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _model_sh[key]
	if detail == "glow":
		# self-lit bits: sights, coils, screens
		m.set_shader_parameter("dstr", 0.0)
		m.set_shader_parameter("nstr", 0.0)
		m.set_shader_parameter("glow", 1.6)
		m.set_shader_parameter("amb", Color(0.2, 0.2, 0.2))
	elif hd_ok(detail):
		m.set_shader_parameter("detail", _hd_t(detail, "c"))
		var nm := _hd_t(detail, "n")
		if nm:
			m.set_shader_parameter("dnorm", nm)
		var ds: Array = MODEL_DETAIL.get(detail, [0.6, 0.6])
		m.set_shader_parameter("dstr", ds[0])
		m.set_shader_parameter("nstr", ds[1])
		m.set_shader_parameter("gain", 1.0 if vm else 1.3)
	else:
		m.set_shader_parameter("detail", tex(detail) if detail != "" else null)
		m.set_shader_parameter("dstr", 0.3)
		m.set_shader_parameter("nstr", 0.0)
	return m


## Fresh per-object lit material. `col` is the surface colour; the ambient
## (baked indirect light where the object is) is set with set_amb().
## Ground that gets big soft patches of procedural noise (strength).
const MACRO := {"grass": 0.55, "dirt": 0.5, "forest": 0.5, "ground": 0.45, "rock": 0.35, "sand": 0.5}
static var _macro: NoiseTexture2D


static func macro_noise() -> NoiseTexture2D:
	if _macro == null:
		var nz := FastNoiseLite.new()
		nz.seed = 9
		nz.frequency = 0.012
		nz.fractal_octaves = 3
		_macro = NoiseTexture2D.new()
		_macro.width = 256
		_macro.height = 256
		_macro.seamless = true
		_macro.noise = nz
	return _macro


## Water caustics on every world material: the first water's rect (world
## x0, z0, x1, z1) and surface height; y -1000 turns them off.
static func set_caustics(rect: Vector4, y: float) -> void:
	for k in _mats:
		var m: ShaderMaterial = _mats[k]
		m.set_shader_parameter("caus_rect", rect)
		m.set_shader_parameter("caus_y", y)


static func lit_mat(tname: String, col := Color.WHITE, ambient := Color(0.5, 0.5, 0.5)) -> ShaderMaterial:
	var m: ShaderMaterial
	if hd_ok(tname):
		m = _hd_mat(tname)
	else:
		m = ShaderMaterial.new()
		m.shader = _lit_shader("cull_back")
		m.set_shader_parameter("tex", tex(tname))
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("amb", ambient)
	# objects get a Fresnel rim (world geometry doesn't)
	m.set_shader_parameter("rim", 0.45)
	if tname in ["gunmetal", "metal", "barrel"]:
		m.set_shader_parameter("rough", 0.45)
		m.set_shader_parameter("spec", 0.55)
	return m


## Merge [mesh, transform, colour, flat] items into one mesh. Vertex colours
## are multiplied by the item colour (flat = replace them), so differently
## tinted parts can share one material.
## Source arrays per mesh for merge(), unindexed, with a note of whether all
## its vertex colours are the same (then a merge can fill, not loop).
## Cleared at each level build (it holds the meshes).
static var _merge_src: Dictionary = {}


static func clear_merge_cache() -> void:
	_merge_src.clear()


static func _src_arrays(mesh: ArrayMesh) -> Array:
	if _merge_src.has(mesh):
		return _merge_src[mesh]
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx != null:
		var ii: PackedInt32Array = idx
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var c2 := PackedColorArray()
		var u2 := PackedVector2Array()
		v2.resize(ii.size())
		n2.resize(ii.size())
		if c.size() > 0:
			c2.resize(ii.size())
		if u.size() > 0:
			u2.resize(ii.size())
		for k in ii.size():
			var i := ii[k]
			v2[k] = v[i]
			n2[k] = n[i]
			if c.size() > 0:
				c2[k] = c[i]
			if u.size() > 0:
				u2[k] = u[i]
		v = v2
		n = n2
		c = c2
		u = u2
	if u.size() == 0:
		u.resize(v.size())
	# one colour throughout? (most boxes are white)
	var one = null
	if c.size() == 0:
		one = Color.WHITE
	else:
		var c0 := c[0]
		one = c0
		for k in c.size():
			if c[k] != c0:
				one = null
				break
	var res := [v, n, c, u, one]
	_merge_src[mesh] = res
	return res


## Bake many meshes into one: each item is [mesh, transform, tint, flat]
## (flat: every vertex gets the tint as is). Whole arrays are transformed and
## appended at once; only vertex colours that vary get a per-vertex loop.
## `tangents` is for materials with a normal map (it's the slow part).
static func merge(items: Array, tangents := true) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for it in items:
		var src := _src_arrays(it[0])
		var tr: Transform3D = it[1]
		var tint: Color = it[2]
		var flat: bool = it[3]
		var v: PackedVector3Array = src[0]
		var n: PackedVector3Array = src[1]
		var c: PackedColorArray = src[2]
		var cnt := v.size()
		verts.append_array(tr * v)
		var sc := tr.basis.get_scale()
		if absf(sc.x - sc.y) < 0.001 and absf(sc.y - sc.z) < 0.001:
			norms.append_array(Transform3D(tr.basis.orthonormalized(), Vector3.ZERO) * n)
		else:
			var nn := Transform3D(tr.basis, Vector3.ZERO) * n
			for k in nn.size():
				nn[k] = nn[k].normalized()
			norms.append_array(nn)
		var cc := PackedColorArray()
		cc.resize(cnt)
		if flat:
			cc.fill(tint)
		elif src[4] != null:
			var k0: Color = src[4]
			cc.fill(Color(k0.r * tint.r, k0.g * tint.g, k0.b * tint.b))
		else:
			for k in cnt:
				var kc := c[k]
				cc[k] = Color(kc.r * tint.r, kc.g * tint.g, kc.b * tint.b)
		cols.append_array(cc)
		uvs.append_array(src[3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = uvs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return with_tangents(out) if tangents else out


## Rounded model pieces for characters and weapons, built at their real
## size (so lighting stays right) and cached:
##   "cap"  capsule, axis Y (size.x = diameter, size.y = length)
##   "cyl"  cylinder, axis Y, optional taper (top radius / bottom radius)
##   "sph"  ellipsoid (size = full extents, x/z share a radius... x used)
##   "blob" lumpy organic ellipsoid (noise-deformed), size = full extents
static var _prims := {}


static func prim(kind: String, size: Vector3, taper := 1.0, seed_i := 0) -> ArrayMesh:
	var key := "%s|%.3f|%.3f|%.3f|%.2f|%d" % [kind, size.x, size.y, size.z, taper, seed_i]
	if _prims.has(key):
		return _prims[key]
	var src: PrimitiveMesh
	match kind:
		"cap":
			var cm := CapsuleMesh.new()
			cm.radius = maxf(0.005, minf(size.x, size.z) * 0.5)
			cm.height = maxf(size.y, cm.radius * 2.0 + 0.001)
			cm.radial_segments = 10
			cm.rings = 3
			src = cm
		"cyl":
			var cy := CylinderMesh.new()
			cy.bottom_radius = maxf(0.003, size.x * 0.5)
			cy.top_radius = maxf(0.0, size.x * 0.5 * taper)
			cy.height = size.y
			cy.radial_segments = 10
			cy.rings = 1
			src = cy
		_:
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 12
			sm.rings = 7
			src = sm
	var arr := src.get_mesh_arrays()
	if kind == "sph" or kind == "blob":
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nz: FastNoiseLite = null
		if kind == "blob":
			nz = FastNoiseLite.new()
			nz.seed = 17 + seed_i
			nz.frequency = 2.2
		for i in v.size():
			var p := v[i]
			if nz:
				p *= 1.0 + 0.22 * nz.get_noise_3dv(p * 2.0)
			v[i] = Vector3(p.x * size.x, p.y * size.y, p.z * size.z)
		arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	if kind == "sph" or kind == "blob":
		st.generate_normals()
	st.generate_tangents()
	var out := st.commit()
	_prims[key] = out
	return out


## Leaf cards: alpha-tested branch texture, double-sided, swaying in the wind.
## The baked light comes in the vertex colour (like the level geometry).
const LEAF_SHADER := """
shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float gain = 1.0;
uniform float tip_only = 0.0;
// subsurface: the sun behind a leaf shines through it
uniform vec3 sun_dir = vec3(0.45, 0.8, 0.35);
uniform float sss = 1.0;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.4 + w.x * 0.37 + w.z * 0.29) + 0.5 * sin(TIME * 2.3 + w.y * 0.8);
	sway *= mix(1.0, (1.0 - UV.y) * 1.6, tip_only);
	VERTEX += vec3(sway * 0.05, sway * 0.02, sway * 0.04);
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	// two-sided cards keep the crown's rounded normals on both faces
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 a = c.rgb * gain;
	ALBEDO = a * 0.55;
	vec3 sv = normalize((VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz);
	float bl = pow(clamp(dot(-VIEW, sv), 0.0, 1.0), 5.0);
	EMISSION = a * COLOR.rgb + a * bl * sss * vec3(1.0, 0.95, 0.55) * 0.9;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
}
"""
static var _leaf_mats := {}


static func leaf_mat(tex_name := "leaves") -> ShaderMaterial:
	if not _leaf_mats.has(tex_name):
		var sh := Shader.new()
		sh.code = LEAF_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		var ext := "jpg" if ResourceLoader.exists("res://textures/hd/%s_c.jpg" % tex_name) else "png"
		m.set_shader_parameter("tex", load("res://textures/hd/%s_c.%s" % [tex_name, ext]))
		m.set_shader_parameter("gain", {"leaves": 1.25, "grassblades": 1.35}.get(tex_name, 1.5))
		m.set_shader_parameter("tip_only", 1.0 if tex_name == "grassblades" else 0.0)
		_leaf_mats[tex_name] = m
	return _leaf_mats[tex_name]


## Normal maps need tangents.
static func with_tangents(mesh: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	st.generate_tangents()
	return st.commit()


static func set_amb(m: Material, ambient: Color) -> void:
	(m as ShaderMaterial).set_shader_parameter("amb", ambient)


static func set_tint(m: Material, col: Color) -> void:
	(m as ShaderMaterial).set_shader_parameter("tint", col)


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
	st.generate_tangents()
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
				st.set_normal(Vector3(0, side, 0))
				st.set_uv(Vector2(0.5, 0.5))
				st.add_vertex((v[0] as Vector3) + Vector3(0, y, 0))
			# dark hub
			for v in [Vector3.ZERO, h0, h1]:
				st.set_color(Color(0.18, 0.18, 0.2) * shade)
				st.set_normal(Vector3(0, side, 0))
				st.set_uv(Vector2(0.5, 0.5))
				st.add_vertex(v + Vector3(0, y, 0))
	# rim
	for i in n:
		var p0: Vector3 = outline[i]
		var p1: Vector3 = outline[(i + 1) % n]
		for v in [p0 + Vector3(0, -hh, 0), p1 + Vector3(0, -hh, 0), p1 + Vector3(0, hh, 0), p0 + Vector3(0, -hh, 0), p1 + Vector3(0, hh, 0), p0 + Vector3(0, hh, 0)]:
			st.set_color(Color(0.55, 0.56, 0.58))
			st.set_normal(((p0 + p1) * 0.5).normalized())
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(v)
	st.generate_tangents()
	return st.commit()


const _LIGHT := Vector3(0.3, 0.9, 0.4)


static func _shade_n(n: Vector3) -> float:
	return 0.5 + 0.5 * (0.5 + 0.5 * n.dot(_LIGHT.normalized()))


static func _uv_for(p: Vector3, n: Vector3, uvd: float) -> Vector2:
	var a := n.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector2(p.z, -p.y) * uvd
	if a.y >= a.z:
		return Vector2(p.x, p.z) * uvd
	return Vector2(p.x, -p.y) * uvd


## Triangle with Godot's clockwise front face, whatever order it's given in.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, k: float, uvd: float) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_color(Color(k, k, k))
		st.set_normal(n)
		st.set_uv(_uv_for(v, n, uvd))
		st.add_vertex(v)


static var _bevel_cache := {}


## Chamfered box: 6 faces, 12 bevelled edges and 8 corner facets. Bevels catch
## the (baked) light so low-poly parts read as solid, made objects.
static func bevel_box(size: Vector3, bevel := 0.02, uvd := 4.0) -> ArrayMesh:
	var key := "%s|%f|%f" % [size, bevel, uvd]
	if _bevel_cache.has(key):
		return _bevel_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.45)
	var hi := h - Vector3(b, b, b)
	var fv := func(s: Vector3, axis: int) -> Vector3:
		var v := Vector3(s.x * hi.x, s.y * hi.y, s.z * hi.z)
		v[axis] = s[axis] * h[axis]
		return v
	var signs := [-1.0, 1.0]
	# faces
	for axis in 3:
		for sa in signs:
			var n := Vector3.ZERO
			n[axis] = sa
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			var q := []
			for cu in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var s := Vector3.ZERO
				s[axis] = sa
				s[u] = cu[0]
				s[w] = cu[1]
				q.append(fv.call(s, axis))
			var k := _shade_n(n)
			_tri(st, q[0], q[1], q[2], n, k, uvd)
			_tri(st, q[0], q[2], q[3], n, k, uvd)
	if b > 0.0005:
		# edges between two faces
		for a1 in 3:
			for a2 in range(a1 + 1, 3):
				var a3 := 3 - a1 - a2
				for s1 in signs:
					for s2 in signs:
						var n := Vector3.ZERO
						n[a1] = s1
						n[a2] = s2
						n = n.normalized()
						var q := []
						for s3 in [-1.0, 1.0]:
							var s := Vector3.ZERO
							s[a1] = s1
							s[a2] = s2
							s[a3] = s3
							q.append(fv.call(s, a1))
							q.append(fv.call(s, a2))
						var k := minf(1.0, _shade_n(n) + 0.1)
						_tri(st, q[0], q[1], q[3], n, k, uvd)
						_tri(st, q[0], q[3], q[2], n, k, uvd)
		# corners
		for sx in signs:
			for sy in signs:
				for sz in signs:
					var s := Vector3(sx, sy, sz)
					var n := s.normalized()
					_tri(st, fv.call(s, 0), fv.call(s, 1), fv.call(s, 2), n, minf(1.0, _shade_n(n) + 0.1), uvd)
	st.generate_tangents()
	var m := st.commit()
	_bevel_cache[key] = m
	return m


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
			var vp: Vector3 = v[0]
			st.set_color(Color(kk, kk, kk))
			st.set_normal(Vector3(vp.x, 0, vp.z).normalized())
			st.set_uv(v[1])
			st.add_vertex(vp)
		# caps (sample a dark rim row of the texture)
		for cap in [[hh, 0.95, p0, p1], [-hh, 0.4, p1, p0]]:
			var y: float = cap[0]
			var ck: float = cap[1]
			var ca: Vector3 = cap[2]
			var cb: Vector3 = cap[3]
			for p in [Vector3(0, y, 0), ca + Vector3(0, y, 0), cb + Vector3(0, y, 0)]:
				st.set_color(Color(ck, ck, ck))
				st.set_normal(Vector3(0, signf(y), 0))
				st.set_uv(Vector2(0.5, 0.02))
				st.add_vertex(p)
	st.generate_tangents()
	return st.commit()


# ------------------------------------------------------- v2 generators ----

## Tileable fBm / cellular noise from the engine (C++), as floats 0..1.
static func _noise(seed_v: int, freq: float, oct := 4, cellular := false) -> PackedFloat32Array:
	var key := "%d|%f|%d|%s" % [seed_v, freq, oct, cellular]
	if _nz.has(key):
		return _nz[key]
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = oct
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if oct > 1 else FastNoiseLite.FRACTAL_NONE
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else FastNoiseLite.TYPE_PERLIN
	if cellular:
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var img := n.get_seamless_image(T2, T2, false, false, 0.1, true)
	img.convert(Image.FORMAT_L8)
	var d := img.get_data()
	var out := PackedFloat32Array()
	out.resize(T2 * T2)
	for i in T2 * T2:
		out[i] = d[i] / 255.0
	_nz[key] = out
	return out


## Albedo * emboss lighting from the height map (light from the top-left).
static func _compose(col: PackedColorArray, hgt: PackedFloat32Array, emb: float) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(T2 * T2 * 3)
	for y in T2:
		var ym := posmod(y - 1, T2) * T2
		var yp := posmod(y + 1, T2) * T2
		for x in T2:
			var i := y * T2 + x
			var shade := 1.0 + (hgt[yp + posmod(x + 1, T2)] - hgt[ym + posmod(x - 1, T2)]) * emb
			var c := col[i]
			bytes[i * 3] = clampi(int(c.r * shade * 255.0), 0, 255)
			bytes[i * 3 + 1] = clampi(int(c.g * shade * 255.0), 0, 255)
			bytes[i * 3 + 2] = clampi(int(c.b * shade * 255.0), 0, 255)
	return Image.create_from_data(T2, T2, false, Image.FORMAT_RGB8, bytes)


static func _arrays() -> Array:
	var c := PackedColorArray()
	c.resize(T2 * T2)
	var h := PackedFloat32Array()
	h.resize(T2 * T2)
	return [c, h]


static func _crack_walk(col: PackedColorArray, hgt: PackedFloat32Array, seed_v: int, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for k in count:
		var x := rng.randi_range(0, T2 - 1)
		var y := rng.randi_range(0, T2 - 1)
		for i in rng.randi_range(18, 50):
			x = posmod(x + rng.randi_range(-1, 1), T2)
			y = posmod(y + 1, T2)
			var j := y * T2 + x
			col[j] = col[j] * 0.55
			hgt[j] -= 0.6


static func _gen_v2(tname: String) -> Image:
	var ar := _arrays()
	var col: PackedColorArray = ar[0]
	var hgt: PackedFloat32Array = ar[1]
	var emb := 1.5
	match tname:
		"concrete":
			var n1 := _noise(11, 0.03, 5)
			var n2 := _noise(12, 0.07, 3)
			var cel := _noise(13, 0.09, 1, true)
			var fine := _noise(14, 0.4, 2)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var g := 0.44 + (n1[i] - 0.5) * 0.22 + (fine[i] - 0.5) * 0.07
					var h := n1[i] * 0.4 + fine[i] * 0.12
					var sx := x % 64
					var sy := y % 64
					if sy <= 1:
						h -= 1.2
						g *= 0.6
					elif sx == 0:
						h -= 0.8
						g *= 0.72
					for hp in [Vector2(14, 14), Vector2(50, 14), Vector2(14, 50), Vector2(50, 50)]:
						var d := Vector2(sx, sy).distance_to(hp)
						if d < 2.8:
							h -= 1.2 * (1.0 - d / 2.8)
							g *= 0.35 + d * 0.2
					if n2[i] > 0.6:
						g *= 1.0 - (n2[i] - 0.6) * 1.1
					if cel[i] < 0.07:
						g *= 0.82
						h -= 0.4
					col[i] = Color(g, g * 0.98, g * 0.94)
					hgt[i] = h
			_crack_walk(col, hgt, 7, 5)
			emb = 1.0
		"metal":
			var n1 := _noise(21, 0.04, 4)
			var rust := _noise(23, 0.05, 4)
			var fine := _noise(24, 0.5, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var px := x % 64
					var py := y % 64
					var edge := mini(mini(px, py), mini(63 - px, 63 - py))
					var h := 1.0 if edge > 3 else edge / 3.0
					var streak := (hsh(x / 24, y, 3) - 0.5) * 0.06
					var c := Color(0.36, 0.40, 0.43) * (0.88 + n1[i] * 0.22) + Color(streak, streak, streak) + Color(1, 1, 1) * (fine[i] - 0.5) * 0.04
					if edge == 0:
						c = Color(0.12, 0.13, 0.14)
					for rv in [Vector2(6, 6), Vector2(57, 6), Vector2(6, 57), Vector2(57, 57), Vector2(32, 6), Vector2(32, 57)]:
						var d := Vector2(px, py).distance_to(rv)
						if d < 2.4:
							h += 1.2 * (1.0 - d / 2.4)
							c = c * 1.25
					var r := rust[i]
					if r > 0.6 or (r > 0.5 and edge < 6):
						c = c.lerp(Color(0.45, 0.24, 0.11), clampf((r - 0.5) * 2.5, 0.0, 0.85))
					if py > 46:
						c = c * (1.0 - (py - 46) / 70.0)
					col[i] = c
					hgt[i] = h
			emb = 2.2
		"tile":
			var dirt := _noise(31, 0.03, 4)
			var fine := _noise(32, 0.45, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var tx := x % 32
					var ty := y % 32
					var tid := (x / 32) + (y / 32) * 4
					var edge := mini(mini(tx, ty), mini(31 - tx, 31 - ty))
					var c: Color
					var h := 0.0
					if edge <= 1:
						c = Color(0.3, 0.31, 0.29) * (0.9 + fine[i] * 0.2)
					else:
						h = minf(1.0, (edge - 1) / 2.0)
						var tint := 0.88 + hsh(tid, 0, 4) * 0.12
						c = Color(0.74, 0.8, 0.75) * tint
						if tx < 7 and ty < 7:
							c = c * 1.06
						if hsh(tid, 1, 9) > 0.88 and absi(tx - ty) < 1:
							c = c * 0.5
							h -= 0.5
					c = c * (1.0 - dirt[i] * 0.3) * (1.0 - pow(float(y) / T2, 2.0) * 0.2)
					col[i] = c
					hgt[i] = h
			emb = 1.6
		"floor":
			var scuff := _noise(41, 0.06, 3)
			var fine := _noise(42, 0.5, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var tx := x % 32
					var ty := y % 32
					var dark := ((x / 32) + (y / 32)) % 2 == 1
					var edge := mini(mini(tx, ty), mini(31 - tx, 31 - ty))
					var g := (0.27 if dark else 0.36) + (fine[i] - 0.5) * 0.04
					if scuff[i] > 0.6:
						g *= 1.0 - (scuff[i] - 0.6) * 0.8
					var h := minf(1.0, edge / 1.5)
					if edge == 0:
						g = 0.13
					col[i] = Color(g, g * 0.97, g * 0.92)
					hgt[i] = h
			emb = 1.0
		"ceiling":
			var stain := _noise(51, 0.04, 4)
			var fine := _noise(52, 0.5, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var px := x % 64
					var py := y % 64
					var c: Color
					var h := 0.0
					if px < 3 or py < 3:
						c = Color(0.66, 0.67, 0.66)
						h = 1.0
					else:
						var g := 0.56 + (fine[i] - 0.5) * 0.05
						c = Color(g, g, g * 0.97)
						if px % 6 == 3 and py % 6 == 3:
							c = c * 0.68
							h = -0.5
						if stain[i] > 0.66:
							c = c.lerp(Color(0.42, 0.36, 0.26), (stain[i] - 0.66) * 1.8)
					col[i] = c
					hgt[i] = h
			emb = 1.4
		"ground":
			var n1 := _noise(61, 0.035, 5)
			var pud := _noise(62, 0.02, 3)
			var fine := _noise(63, 0.6, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var g := 0.28 + (n1[i] - 0.5) * 0.14
					var f := fine[i]
					if f > 0.72:
						g += 0.07
					elif f < 0.25:
						g -= 0.05
					var c := Color(g, g * 0.98, g * 0.93)
					var h := f * 0.5 + n1[i] * 0.3
					if pud[i] < 0.22:
						c = c.lerp(Color(0.1, 0.12, 0.15), 0.65)
						h = 0.0
					col[i] = c
					hgt[i] = h
			_crack_walk(col, hgt, 3, 6)
			emb = 1.0
		"crate":
			var grain := _noise(71, 0.03, 3)
			var fine := _noise(72, 0.5, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var gx := grain[y * T2 + (x / 6)]
					var wood := Color(0.58, 0.41, 0.23) * (0.78 + gx * 0.35) * (0.95 + fine[i] * 0.1)
					var frame := x < 13 or x > 114 or y < 13 or y > 114
					var brace := (absi(x - y) < 8 or absi(x + y - 127) < 8) and not frame
					var h := 0.3
					var c := wood
					if frame:
						c = Color(0.47, 0.32, 0.17) * (0.8 + gx * 0.3)
						var fe := mini(mini(x, y), mini(127 - x, 127 - y))
						h = 1.0 if fe > 1 else 0.4
						if x >= 11 and x <= 116 and y >= 11 and y <= 116:
							h = 0.6
					elif brace:
						c = Color(0.5, 0.35, 0.19) * (0.8 + gx * 0.3)
						h = 0.9
					elif (y - 13) % 26 == 0:
						c = c * 0.4
						h = 0.0
					for nv in [Vector2(6, 6), Vector2(121, 6), Vector2(6, 121), Vector2(121, 121), Vector2(64, 6), Vector2(64, 121)]:
						if Vector2(x, y).distance_to(nv) < 2.2:
							c = Color(0.62, 0.62, 0.6)
							h = 1.3
					col[i] = c
					hgt[i] = h
			emb = 2.0
		"barrel":
			var n1 := _noise(81, 0.05, 4)
			var chip := _noise(82, 0.12, 1, true)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var c := Color(0.62, 0.13, 0.08) * (0.84 + n1[i] * 0.25)
					var h := 0.5
					for rb in [24, 104]:
						var d := absi(y - rb)
						if d <= 3:
							h = 1.0 + (3 - d) * 0.3
							c = c * (1.15 if y < rb else 0.8)
					if y >= 54 and y < 74:
						c = Color(0.9, 0.74, 0.1) if ((x + y) / 10) % 2 == 0 else Color(0.08, 0.08, 0.08)
					if chip[i] < 0.04:
						c = Color(0.46, 0.46, 0.48)
						h -= 0.3
					if n1[i] > 0.72 and y > 30:
						c = c.lerp(Color(0.35, 0.18, 0.08), 0.5)
					if y < 4 or y > 123:
						c = Color(0.3, 0.3, 0.32)
					col[i] = c
					hgt[i] = h
			emb = 1.5
		"door":
			var n1 := _noise(91, 0.05, 4)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var c := Color(0.32, 0.37, 0.38) * (0.88 + n1[i] * 0.2)
					var h := 0.5
					var ry := y % 32
					if ry < 3:
						h = 1.0
						c = c * 1.15
					if x == 63 or x == 64:
						c = Color(0.06, 0.07, 0.07)
						h = 0.0
					if y >= 24 and y < 36 and x > 36 and x < 92 and x != 63 and x != 64:
						c = Color(0.08, 0.12, 0.14)
						h = 0.1
						if (x - y) % 12 < 2:
							c = Color(0.3, 0.42, 0.45)
					if y < 10 or y > 117:
						c = Color(0.9, 0.72, 0.1) if ((x + y) / 8) % 2 == 0 else Color(0.08, 0.08, 0.07)
						h = 0.7
					col[i] = c
					hgt[i] = h
			emb = 2.0
		"armor":
			var n1 := _noise(101, 0.04, 3)
			var fine := _noise(102, 0.5, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var g := 0.82 + (n1[i] - 0.5) * 0.1 + (fine[i] - 0.5) * 0.04
					var h := 0.5
					if y % 64 == 0:
						g *= 0.55
						h = 0.0
					col[i] = Color(g, g, g)
					hgt[i] = h
			# scratches: bright thin lines
			var rng := RandomNumberGenerator.new()
			rng.seed = 103
			for k in 14:
				var x := rng.randi_range(0, T2 - 1)
				var y := rng.randi_range(0, T2 - 1)
				var dx := rng.randi_range(-1, 1)
				for j in rng.randi_range(6, 18):
					x = posmod(x + dx + rng.randi_range(0, 1), T2)
					y = posmod(y + 1, T2)
					col[y * T2 + x] = Color(1.0, 1.0, 1.0)
			emb = 1.2
		"fabric":
			var n1 := _noise(111, 0.05, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var tw := 0.84 if (x + y) % 4 < 2 else 0.74
					var g := tw * (0.9 + n1[i] * 0.15)
					col[i] = Color(g, g, g)
					hgt[i] = tw
			emb = 0.7
		"skin":
			var n1 := _noise(121, 0.04, 4)
			var vein := _noise(122, 0.03, 3)
			var blot := _noise(123, 0.06, 2)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var g := 0.84 + (n1[i] - 0.5) * 0.18
					var c := Color(g, g * 0.95, g * 0.9)
					if absf(vein[i] - 0.5) < 0.018:
						c = Color(0.55, 0.32, 0.4)
					if blot[i] > 0.66:
						c = c.lerp(Color(0.75, 0.45, 0.42), (blot[i] - 0.66) * 2.0)
					col[i] = c
					hgt[i] = n1[i]
			emb = 0.9
		"gunmetal":
			var n1 := _noise(131, 0.05, 3)
			var fine := _noise(132, 0.55, 1)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var g := 0.78 + (n1[i] - 0.5) * 0.1 + (fine[i] - 0.5) * 0.06
					if y % 16 == 0:
						g *= 0.85
					if n1[i] > 0.72:
						g += 0.05
					col[i] = Color(g, g, g * 1.02)
					hgt[i] = 0.5 if y % 16 != 0 else 0.2
			emb = 1.0
		"desk":
			var grain := _noise(141, 0.03, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var gx := grain[y * T2 + (x / 8)]
					var c := Color(0.6, 0.46, 0.33) * (0.85 + gx * 0.22)
					var h := 0.5
					if x < 3 or x > 124 or y < 3 or y > 124:
						c = Color(0.2, 0.2, 0.2)
						h = 1.0
					col[i] = c
					hgt[i] = h
			emb = 1.0
		"brick":
			# red brick, offset courses, sooty mortar
			var n1 := _noise(151, 0.05, 4)
			var fine := _noise(152, 0.45, 2)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var row := y / 16
					var bx := (x + (8 if row % 2 == 1 else 0)) % 32
					var by := y % 16
					var mortar := bx < 2 or by < 2
					var bid := hsh((x + (8 if row % 2 == 1 else 0)) / 32, row, 9)
					var c := Color(0.55, 0.24, 0.18) * (0.75 + bid * 0.4) * (0.9 + n1[i] * 0.2)
					c += Color(1, 1, 1) * (fine[i] - 0.5) * 0.05
					var h := 0.7 + fine[i] * 0.2
					if mortar:
						c = Color(0.38, 0.36, 0.33) * (0.8 + n1[i] * 0.3)
						h = 0.1
					if n1[i] < 0.3:
						c *= 0.75
					col[i] = c
					hgt[i] = h
			emb = 1.2
		"grate":
			# steel floor grating: bars + dark holes
			var n1 := _noise(161, 0.06, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var bar := (x % 16) < 4 or (y % 8) < 2
					var c := Color(0.42, 0.44, 0.46) * (0.85 + n1[i] * 0.3) if bar else Color(0.05, 0.05, 0.06)
					if bar and n1[i] > 0.66:
						c = c.lerp(Color(0.42, 0.24, 0.12), 0.5)
					col[i] = c
					hgt[i] = 1.0 if bar else 0.0
			emb = 1.4
		"rust":
			# corrugated, rusting sheet metal
			var n1 := _noise(171, 0.04, 4)
			var n2 := _noise(172, 0.12, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var wave := 0.5 + 0.5 * sin(x * TAU / 16.0)
					var base := Color(0.32, 0.38, 0.4).lerp(Color(0.48, 0.25, 0.12), clampf((n1[i] - 0.35) * 2.2, 0.0, 1.0))
					var c := base * (0.7 + wave * 0.45) * (0.9 + n2[i] * 0.2)
					if n2[i] > 0.7:
						c = c.lerp(Color(0.25, 0.12, 0.06), 0.6)
					col[i] = c
					hgt[i] = wave
			emb = 1.3
		"planks":
			# worn wooden floor boards
			var grain := _noise(181, 0.03, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var board := y / 21
					var off := int(hsh(board, 3, 5) * 128.0)
					var seam := y % 21 == 0 or (x + off) % 64 == 0
					var gx := grain[(y % 128) * T2 + ((x * 3 + board * 17) % 128) / 4]
					var c := Color(0.5, 0.34, 0.2) * (0.7 + hsh(board, 1, 7) * 0.35) * (0.85 + gx * 0.3)
					var h := 0.6 + gx * 0.2
					if seam:
						c = Color(0.12, 0.08, 0.05)
						h = 0.0
					col[i] = c
					hgt[i] = h
			emb = 1.0
		"hazard":
			# yellow / black warning stripes, scuffed
			var n1 := _noise(191, 0.08, 3)
			for y in T2:
				for x in T2:
					var i := y * T2 + x
					var stripe := int((x + y) / 22) % 2 == 0
					var c := Color(0.85, 0.65, 0.1) if stripe else Color(0.1, 0.1, 0.1)
					c *= 0.8 + n1[i] * 0.3
					if n1[i] < 0.25:
						c = c.lerp(Color(0.3, 0.3, 0.3), 0.4)
					col[i] = c
					hgt[i] = 0.5
			emb = 0.6
	return _compose(col, hgt, emb)
