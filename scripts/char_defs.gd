class_name CharDefs
extends RefCounted
## Body shapes (SkinnedBody specs) and painted texture atlases for every
## character. One mesh + one 256 px texture per character, the classic way.
##
## Atlas layout (px):
##   torso   0,0 128x96     head  128,0 128x96    pelvis 0,96 128x32
##   upper   0,128 64x64    fore  64,128 64x64    thigh 128,128 64x64
##   shin  192,128 64x64    foot  128,192 64x32
## u runs round each part with the FRONT in the middle (x = 0.5 of the rect).

const R_TORSO := Rect2i(0, 0, 128, 96)
const R_HEAD := Rect2i(128, 0, 128, 96)
const R_PELVIS := Rect2i(0, 96, 128, 32)
const R_UPPER := Rect2i(0, 128, 64, 64)
const R_FORE := Rect2i(64, 128, 64, 64)
const R_THIGH := Rect2i(128, 128, 64, 64)
const R_SHIN := Rect2i(192, 128, 64, 64)
const R_FOOT := Rect2i(128, 192, 64, 32)

const BONES_FULL := [["pelvis", ""], ["chest", "pelvis"], ["head", "chest"],
	["upper_l", "chest"], ["fore_l", "upper_l"], ["upper_r", "chest"], ["fore_r", "upper_r"],
	["thigh_l", "pelvis"], ["shin_l", "thigh_l"], ["thigh_r", "pelvis"], ["shin_r", "thigh_r"]]
## skeleton bone -> ragdoll body
const BODY_OF := {"pelvis": "pelvis", "chest": "chest", "head": "head", "upper_l": "arm_l", "fore_l": "arm_l",
	"upper_r": "arm_r", "fore_r": "arm_r", "thigh_l": "thigh_l", "shin_l": "shin_l", "thigh_r": "thigh_r", "shin_r": "shin_r"}
## dismemberment limb -> skeleton bone to collapse
const LIMB_BONE := {"arm_l": "upper_l", "arm_r": "upper_r", "leg_l": "thigh_l", "leg_r": "thigh_r", "head": "head"}


static func _rings(list: Array, s: float) -> Array:
	var out: Array = []
	for r in list:
		var rr: Array = (r as Array).duplicate()
		rr[1] = (rr[1] as Vector3) * s
		rr[2] = float(rr[2]) * s
		rr[3] = float(rr[3]) * s
		out.append(rr)
	return out


static func _limbs(s: float, side: String, arm: Array, leg: Array, foot: Array) -> Array:
	var up := "upper_" + side
	var fo := "fore_" + side
	var th := "thigh_" + side
	var sh := "shin_" + side
	var a: Array = []
	for r in arm:
		var rr: Array = (r as Array).duplicate()
		rr[0] = up if rr[0] == "U" else fo
		if rr.size() > 4:
			rr[4] = {"C": "chest", "F": fo, "U": up}[rr[4]]
		a.append(rr)
	var l: Array = []
	for r in leg:
		var rr: Array = (r as Array).duplicate()
		rr[0] = th if rr[0] == "T" else sh
		if rr.size() > 4:
			rr[4] = {"P": "pelvis", "S": sh, "T": th}[rr[4]]
		l.append(rr)
	var f: Array = []
	for r in foot:
		var rr: Array = (r as Array).duplicate()
		rr[0] = sh
		f.append(rr)
	return [
		{"rect": R_UPPER, "segs": 8, "rings": _rings(a.slice(0, 4), s)},
		{"rect": R_FORE, "segs": 8, "cap1": true, "rings": _rings(a.slice(3), s)},
		{"rect": R_THIGH, "segs": 9, "rings": _rings(l.slice(0, 4), s)},
		{"rect": R_SHIN, "segs": 9, "cap1": true, "rings": _rings(l.slice(3), s)},
		{"rect": R_FOOT, "segs": 8, "axis": "z", "cap0": true, "cap1": true, "rings": _rings(f, s)},
	]


# ------------------------------------------------------------- shapes ----

static func warden_spec(s: float) -> Dictionary:
	var tubes: Array = [
		# torso: collar, broad shoulders, chest, ribs, narrow waist
		{"rect": R_TORSO, "segs": 14, "rings": _rings([
			["chest", Vector3(0, 0.54, 0.0), 0.085, 0.075], ["chest", Vector3(0, 0.5, 0.0), 0.17, 0.12],
			["chest", Vector3(0, 0.45, 0.0), 0.255, 0.15], ["chest", Vector3(0, 0.37, -0.012), 0.255, 0.165],
			["chest", Vector3(0, 0.27, -0.01), 0.24, 0.16], ["chest", Vector3(0, 0.16, 0), 0.215, 0.145],
			["chest", Vector3(0, 0.07, 0), 0.2, 0.135], ["chest", Vector3(0, 0.0, 0), 0.2, 0.135, "pelvis", 0.5]], s)},
		{"rect": R_PELVIS, "segs": 14, "cap1": true, "rings": _rings([
			["pelvis", Vector3(0, 0.12, 0), 0.2, 0.135, "chest", 0.5], ["pelvis", Vector3(0, 0.03, 0.005), 0.215, 0.145],
			["pelvis", Vector3(0, -0.05, 0.012), 0.21, 0.15], ["pelvis", Vector3(0, -0.12, 0.005), 0.17, 0.12]], s)},
		# helmet and gas mask: round dome, brim, the mask juts forward
		{"rect": R_HEAD, "segs": 14, "cap0": true, "rings": _rings([
			["head", Vector3(0, 0.36, 0.015), 0.02, 0.02], ["head", Vector3(0, 0.345, 0.015), 0.085, 0.095],
			["head", Vector3(0, 0.3, 0.012), 0.14, 0.15], ["head", Vector3(0, 0.24, 0.008), 0.16, 0.17],
			["head", Vector3(0, 0.205, 0.0), 0.158, 0.17], ["head", Vector3(0, 0.17, -0.018), 0.13, 0.16],
			["head", Vector3(0, 0.11, -0.035), 0.11, 0.15], ["head", Vector3(0, 0.06, -0.03), 0.09, 0.12],
			["head", Vector3(0, 0.0, 0), 0.068, 0.068, "chest", 0.5]], s)},
	]
	var arm := [["U", Vector3(0, 0.06, 0), 0.085, 0.09, "C", 0.35], ["U", Vector3(0, -0.04, 0), 0.088, 0.09],
		["U", Vector3(0, -0.17, 0), 0.068, 0.072], ["U", Vector3(0, -0.3, 0), 0.056, 0.059, "F", 0.5],
		["F", Vector3(0, -0.08, -0.005), 0.057, 0.06], ["F", Vector3(0, -0.22, 0), 0.047, 0.05],
		["F", Vector3(0, -0.29, 0), 0.046, 0.038], ["F", Vector3(0, -0.34, -0.01), 0.05, 0.034],
		["F", Vector3(0, -0.39, -0.012), 0.046, 0.03], ["F", Vector3(0, -0.43, -0.012), 0.025, 0.018]]
	var leg := [["T", Vector3(0, 0.06, 0), 0.105, 0.115, "P", 0.4], ["T", Vector3(0, -0.08, 0.005), 0.105, 0.115],
		["T", Vector3(0, -0.28, 0), 0.09, 0.1], ["T", Vector3(0, -0.47, 0), 0.072, 0.082, "S", 0.5],
		["S", Vector3(0, -0.06, -0.01), 0.074, 0.08], ["S", Vector3(0, -0.17, 0.008), 0.077, 0.085],
		["S", Vector3(0, -0.3, 0), 0.068, 0.074], ["S", Vector3(0, -0.37, 0), 0.08, 0.084], ["S", Vector3(0, -0.44, 0), 0.08, 0.084]]
	var foot := [["S", Vector3(0, -0.43, 0.07), 0.07, 0.055], ["S", Vector3(0, -0.445, -0.06), 0.078, 0.052],
		["S", Vector3(0, -0.455, -0.17), 0.072, 0.04], ["S", Vector3(0, -0.46, -0.22), 0.05, 0.025]]
	for side in ["l", "r"]:
		tubes.append_array(_limbs(s, side, arm, leg, foot))
	return {"bones": BONES_FULL, "tubes": tubes, "key": "warden%.2f" % s}


static func husk_spec(s: float) -> Dictionary:
	var tubes: Array = [
		# wasted torso: bony shoulders, sunken belly, a hunch at the back
		{"rect": R_TORSO, "segs": 14, "rings": _rings([
			["chest", Vector3(0, 0.62, -0.02), 0.065, 0.055], ["chest", Vector3(0, 0.58, 0.01), 0.15, 0.1],
			["chest", Vector3(0, 0.53, 0.02), 0.205, 0.13], ["chest", Vector3(0, 0.44, 0.01), 0.2, 0.14],
			["chest", Vector3(0, 0.33, 0.015), 0.175, 0.12], ["chest", Vector3(0, 0.22, 0.02), 0.145, 0.095],
			["chest", Vector3(0, 0.1, 0.01), 0.14, 0.09], ["chest", Vector3(0, 0.0, 0), 0.16, 0.105, "pelvis", 0.5]], s)},
		{"rect": R_PELVIS, "segs": 12, "cap1": true, "rings": _rings([
			["pelvis", Vector3(0, 0.1, 0), 0.16, 0.105, "chest", 0.5], ["pelvis", Vector3(0, 0.02, 0.005), 0.185, 0.12],
			["pelvis", Vector3(0, -0.06, 0.01), 0.18, 0.12], ["pelvis", Vector3(0, -0.11, 0.0), 0.15, 0.1]], s)},
		# long skull, heavy brow, hollow cheeks, jaw hanging forward
		{"rect": R_HEAD, "segs": 14, "cap0": true, "rings": _rings([
			["head", Vector3(0, 0.38, -0.02), 0.02, 0.02], ["head", Vector3(0, 0.35, -0.02), 0.085, 0.1],
			["head", Vector3(0, 0.3, -0.03), 0.125, 0.15], ["head", Vector3(0, 0.24, -0.045), 0.13, 0.16],
			["head", Vector3(0, 0.18, -0.06), 0.105, 0.15], ["head", Vector3(0, 0.12, -0.08), 0.095, 0.13],
			["head", Vector3(0, 0.07, -0.1), 0.085, 0.11], ["head", Vector3(0, 0.03, -0.07), 0.065, 0.08],
			["head", Vector3(0, 0.0, 0), 0.05, 0.05, "chest", 0.5]], s)},
	]
	var arm := [["U", Vector3(0, 0.05, 0), 0.065, 0.065, "C", 0.35], ["U", Vector3(0, -0.06, 0), 0.055, 0.055],
		["U", Vector3(0, -0.25, 0), 0.042, 0.044], ["U", Vector3(0, -0.46, 0), 0.042, 0.042, "F", 0.5],
		["F", Vector3(0, -0.06, 0), 0.04, 0.04], ["F", Vector3(0, -0.3, 0), 0.031, 0.032],
		["F", Vector3(0, -0.42, 0), 0.036, 0.028], ["F", Vector3(0, -0.5, -0.01), 0.052, 0.024], ["F", Vector3(0, -0.57, -0.02), 0.032, 0.016]]
	var leg := [["T", Vector3(0, 0.05, 0), 0.085, 0.09, "P", 0.4], ["T", Vector3(0, -0.1, 0), 0.075, 0.08],
		["T", Vector3(0, -0.28, 0), 0.06, 0.066], ["T", Vector3(0, -0.4, 0), 0.058, 0.062, "S", 0.5],
		["S", Vector3(0, -0.07, 0.006), 0.05, 0.056], ["S", Vector3(0, -0.2, 0.01), 0.048, 0.054],
		["S", Vector3(0, -0.33, 0), 0.038, 0.042], ["S", Vector3(0, -0.39, 0), 0.046, 0.05]]
	var foot := [["S", Vector3(0, -0.38, 0.05), 0.055, 0.04], ["S", Vector3(0, -0.4, -0.09), 0.065, 0.032], ["S", Vector3(0, -0.41, -0.21), 0.05, 0.02]]
	for side in ["l", "r"]:
		tubes.append_array(_limbs(s, side, arm, leg, foot))
	return {"bones": BONES_FULL, "tubes": tubes, "key": "husk%.2f" % s}


## Reshape a spec: per atlas region, multiply ring radii (and shift centres).
static func _morph(spec: Dictionary, key: String, mul: Dictionary) -> Dictionary:
	var out := {"bones": spec.bones, "tubes": [], "key": key}
	for t in spec.tubes:
		var tt: Dictionary = (t as Dictionary).duplicate()
		var m: Array = mul.get(tt.rect, [1.0, 1.0, Vector3.ZERO])
		var rings: Array = []
		for r in tt.rings:
			var rr: Array = (r as Array).duplicate()
			rr[2] = float(rr[2]) * float(m[0])
			rr[3] = float(rr[3]) * float(m[1])
			rr[1] = (rr[1] as Vector3) + (m[2] as Vector3) * ((rr[1] as Vector3).y if m.size() > 3 else 1.0)
			rings.append(rr)
		tt.rings = rings
		out.tubes.append(tt)
	return out


## Brute: a hulk. Huge chest and back, the head sunk between the shoulders,
## club arms, thick short legs.
static func brute_spec(s: float) -> Dictionary:
	return _morph(husk_spec(s), "brute%.2f" % s, {
		R_TORSO: [1.55, 1.5, Vector3(0, 0, 0.02)], R_PELVIS: [1.3, 1.3, Vector3.ZERO],
		R_HEAD: [0.78, 0.8, Vector3(0, -0.06, -0.04) * s], R_UPPER: [1.9, 1.9, Vector3.ZERO],
		R_FORE: [2.1, 2.1, Vector3.ZERO], R_THIGH: [1.45, 1.45, Vector3.ZERO],
		R_SHIN: [1.4, 1.4, Vector3.ZERO], R_FOOT: [1.3, 1.2, Vector3.ZERO]})


## Crawler: spindly, long-limbed, a stretched head.
static func crawler_spec(s: float) -> Dictionary:
	return _morph(husk_spec(s), "crawler%.2f" % s, {
		R_TORSO: [0.85, 0.8, Vector3.ZERO], R_PELVIS: [0.8, 0.8, Vector3.ZERO],
		R_HEAD: [0.85, 1.35, Vector3(0, 0, -0.05) * s], R_UPPER: [0.75, 0.75, Vector3.ZERO],
		R_FORE: [0.75, 0.75, Vector3.ZERO], R_THIGH: [0.8, 0.8, Vector3.ZERO],
		R_SHIN: [0.75, 0.75, Vector3.ZERO], R_FOOT: [0.8, 0.8, Vector3.ZERO]})


## Survivors: single-piece limbs (no elbow / knee pivots in Npc).
static func npc_spec() -> Dictionary:
	var tubes: Array = [
		{"rect": R_TORSO, "segs": 14, "rings": [
			["chest", Vector3(0, 0.6, 0.0), 0.07, 0.065], ["chest", Vector3(0, 0.56, 0.0), 0.15, 0.1],
			["chest", Vector3(0, 0.51, 0.0), 0.215, 0.125], ["chest", Vector3(0, 0.42, -0.01), 0.215, 0.135],
			["chest", Vector3(0, 0.3, -0.005), 0.2, 0.13], ["chest", Vector3(0, 0.17, 0), 0.185, 0.12],
			["chest", Vector3(0, 0.07, 0), 0.18, 0.118], ["chest", Vector3(0, 0.0, 0), 0.185, 0.12, "pelvis", 0.5]]},
		{"rect": R_PELVIS, "segs": 14, "cap1": true, "rings": [
			["pelvis", Vector3(0, 0.09, 0), 0.185, 0.12, "chest", 0.5], ["pelvis", Vector3(0, 0.01, 0.006), 0.2, 0.13],
			["pelvis", Vector3(0, -0.06, 0.012), 0.195, 0.13], ["pelvis", Vector3(0, -0.11, 0.004), 0.16, 0.11]]},
		{"rect": R_HEAD, "segs": 14, "cap0": true, "rings": [
			["head", Vector3(0, 0.32, 0.015), 0.02, 0.02], ["head", Vector3(0, 0.305, 0.015), 0.075, 0.085],
			["head", Vector3(0, 0.27, 0.01), 0.108, 0.12], ["head", Vector3(0, 0.22, 0.0), 0.118, 0.13],
			["head", Vector3(0, 0.17, -0.008), 0.115, 0.128], ["head", Vector3(0, 0.12, -0.016), 0.1, 0.118],
			["head", Vector3(0, 0.075, -0.024), 0.08, 0.1], ["head", Vector3(0, 0.04, -0.02), 0.06, 0.075],
			["head", Vector3(0, 0.0, 0), 0.055, 0.055, "chest", 0.5]]},
	]
	for side in ["l", "r"]:
		var up: String = "upper_" + side
		var th: String = "thigh_" + side
		# upper arm and forearm (elbow 0.31 below the shoulder)
		var fo: String = "fore_" + side
		tubes.append({"rect": R_UPPER, "segs": 10, "rings": [
			[up, Vector3(0, 0.05, 0), 0.075, 0.08, "chest", 0.35], [up, Vector3(0, -0.05, 0), 0.07, 0.074],
			[up, Vector3(0, -0.2, 0), 0.057, 0.061], [up, Vector3(0, -0.31, 0), 0.05, 0.053, fo, 0.5]]})
		tubes.append({"rect": R_FORE, "segs": 10, "cap1": true, "rings": [
			[up, Vector3(0, -0.31, 0), 0.05, 0.053, fo, 0.5],
			[fo, Vector3(0, -0.09, -0.005), 0.052, 0.056], [fo, Vector3(0, -0.21, 0), 0.04, 0.043],
			[fo, Vector3(0, -0.26, -0.005), 0.046, 0.026], [fo, Vector3(0, -0.32, -0.01), 0.04, 0.022], [fo, Vector3(0, -0.36, -0.012), 0.022, 0.014]]})
		tubes.append({"rect": R_THIGH, "segs": 10, "cap1": true, "rings": [
			[th, Vector3(0, 0.05, 0), 0.098, 0.105, "pelvis", 0.4], [th, Vector3(0, -0.12, 0.005), 0.094, 0.1],
			[th, Vector3(0, -0.38, 0), 0.072, 0.078], [th, Vector3(0, -0.48, -0.006), 0.066, 0.07],
			[th, Vector3(0, -0.6, 0.01), 0.066, 0.074], [th, Vector3(0, -0.78, 0), 0.052, 0.056], [th, Vector3(0, -0.87, 0), 0.054, 0.058]]})
		tubes.append({"rect": R_FOOT, "segs": 8, "axis": "z", "cap0": true, "cap1": true, "rings": [
			[th, Vector3(0, -0.88, 0.05), 0.058, 0.05], [th, Vector3(0, -0.9, -0.07), 0.062, 0.042],
			[th, Vector3(0, -0.91, -0.15), 0.054, 0.03], [th, Vector3(0, -0.915, -0.19), 0.035, 0.02]]})
	return {"bones": [["pelvis", ""], ["chest", "pelvis"], ["head", "chest"], ["upper_l", "chest"], ["fore_l", "upper_l"],
		["upper_r", "chest"], ["fore_r", "upper_r"], ["thigh_l", "pelvis"], ["thigh_r", "pelvis"]], "tubes": tubes, "key": "npc2"}


# ----------------------------------------------------------- painting ----
## Painted at 512 px; all coordinates below are in the 256 px layout (P = 2).
const P := 2
const CACHE_VER := 3
static var _tex_cache := {}


## The atlas for a key, painted once (and kept on disk: painting is slow on phones).
static func atlas(key: String, painter: Callable) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := "user://charcache_v%d/%s.png" % [CACHE_VER, key.validate_filename()]
	var img: Image = null
	if FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null:
		img = painter.call()
		DirAccess.make_dir_recursive_absolute("user://charcache_v%d" % CACHE_VER)
		img.save_png(path)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


static func _px(part: Rect2i) -> Rect2i:
	return Rect2i(part.position * P, part.size * P)


## Base colour with layered grain (cloth / skin / metal noise).
static func _fill(img: Image, r: Rect2i, c: Color, noise := 0.06, seed_i := 1) -> void:
	var rp := _px(r)
	var nz := FastNoiseLite.new()
	nz.seed = seed_i
	nz.frequency = 0.08
	nz.fractal_octaves = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_i
	for y in range(rp.position.y, rp.end.y):
		for x in range(rp.position.x, rp.end.x):
			var k := 1.0 + nz.get_noise_2d(x, y) * noise * 2.0 + rng.randf_range(-noise, noise) * 0.5
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))


## Baked shading like the classic games: the front catches the light, the
## sides and back fall off, the top / bottom of a part darken into the joints.
static func _shade(img: Image, part: Rect2i, side := 0.35, top := 0.15, bottom := 0.25) -> void:
	var rp := _px(part)
	for y in range(rp.position.y, rp.end.y):
		var v := float(y - rp.position.y) / rp.size.y
		var kv := 1.0 - top * clampf(1.0 - v * 6.0, 0.0, 1.0) - bottom * clampf((v - 0.8) * 5.0, 0.0, 1.0)
		for x in range(rp.position.x, rp.end.x):
			var u := float(x - rp.position.x) / rp.size.x
			var ku := 1.0 - side * (0.5 - 0.5 * cos((u - 0.5) * TAU)) + 0.08 * cos((u - 0.5) * TAU)
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * ku * kv, c.g * ku * kv, c.b * ku * kv))


static func _u2x(part: Rect2i, u: float) -> int:
	return int((part.position.x + u * part.size.x) * P)


static func _v2y(part: Rect2i, v: float) -> int:
	return int((part.position.y + v * part.size.y) * P)


## A panel in a part's (u, v) (u wraps round the seam). bevel: lit top edge,
## shadowed bottom edge and a dark outline, like a painted armour plate.
static func _box(img: Image, part: Rect2i, u0: float, v0: float, u1: float, v1: float, c: Color, edge := Color(0, 0, 0, 0), bevel := true) -> void:
	var rp := _px(part)
	var x0 := _u2x(part, u0)
	var x1 := _u2x(part, u1)
	var y0 := clampi(_v2y(part, v0), rp.position.y, rp.end.y)
	var y1 := clampi(_v2y(part, v1), rp.position.y, rp.end.y)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var xx := rp.position.x + posmod(x - rp.position.x, rp.size.x)
			var g := img.get_pixel(xx, y)
			# keep the grain of what is underneath
			var lum := (g.r + g.g + g.b) / 3.0
			var k := clampf(0.75 + lum * 0.6, 0.8, 1.2)
			var col := Color(c.r * k, c.g * k, c.b * k)
			if bevel:
				if y - y0 < 2:
					col = col * 1.3
				elif y1 - y <= 2:
					col = col * 0.55
				elif x - x0 < 2:
					col = col * 1.12
				elif x1 - x <= 2:
					col = col * 0.7
			if edge.a > 0.0 and (y == y0 or y == y1 - 1 or x == x0 or x == x1 - 1):
				col = edge
			img.set_pixel(xx, y, Color(col.r, col.g, col.b))


static func _disc(img: Image, part: Rect2i, u: float, v: float, rad: float, c: Color) -> void:
	var rp := _px(part)
	var cx := (part.position.x + u * part.size.x) * P
	var cy := (part.position.y + v * part.size.y) * P
	var rr := rad * P
	for y in range(int(cy - rr) - 1, int(cy + rr) + 2):
		for x in range(int(cx - rr) - 1, int(cx + rr) + 2):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			if d <= rr + 0.5 and rp.has_point(Vector2i(x, y)):
				var a := clampf(rr + 0.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(c, a))


static func _line(img: Image, part: Rect2i, u0: float, v0: float, u1: float, v1: float, c: Color, w := 1) -> void:
	var rp := _px(part)
	var a := Vector2(_u2x(part, u0), _v2y(part, v0))
	var b := Vector2(_u2x(part, u1), _v2y(part, v1))
	var n := int(a.distance_to(b)) + 1
	for i in n:
		var p := a.lerp(b, float(i) / n)
		for dy in w:
			for dx in w:
				var q := Vector2i(int(p.x) + dx, int(p.y) + dy)
				q.x = rp.position.x + posmod(q.x - rp.position.x, rp.size.x)
				if rp.has_point(q):
					img.set_pixelv(q, c)


## Stitches along a seam.
static func _stitch(img: Image, part: Rect2i, u0: float, v0: float, u1: float, v1: float, c: Color) -> void:
	var rp := _px(part)
	var a := Vector2(_u2x(part, u0), _v2y(part, v0))
	var b := Vector2(_u2x(part, u1), _v2y(part, v1))
	var n := int(a.distance_to(b) / 4.0)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var q := Vector2i(p)
		if rp.has_point(q):
			img.set_pixelv(q, c)
			if rp.has_point(q + Vector2i(1, 0)):
				img.set_pixelv(q + Vector2i(1, 0), c)


## Dirt and scuffs: noise blotches that darken (and warm) the surface.
static func _grime(img: Image, part: Rect2i, amount: float, seed_i: int, col := Color(0.25, 0.2, 0.15)) -> void:
	var rp := _px(part)
	var nz := FastNoiseLite.new()
	nz.seed = seed_i
	nz.frequency = 0.035
	nz.fractal_octaves = 3
	for y in range(rp.position.y, rp.end.y):
		for x in range(rp.position.x, rp.end.x):
			var n := nz.get_noise_2d(x, y)
			if n > 0.15:
				var k := clampf((n - 0.15) * 2.5, 0.0, 1.0) * amount
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(col, k))


static func _new() -> Image:
	var img := Image.create(256 * P, 256 * P, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5))
	return img


static func warden_atlas(plate: Color, suit: Color, visor: Color, v := 0) -> Texture2D:
	return atlas("warden_%s_%s_%d" % [plate.to_html(), visor.to_html(), v], func(): return _paint_warden(plate, suit, visor, v))


static func _paint_warden(plate: Color, suit: Color, visor: Color, v := 0) -> Image:
	var img := _new()
	# variants: a different grime pattern, a unit number, a tweak to the cloth
	suit = suit * [1.0, 0.92, 1.08][v % 3]
	var dark := Color(0.12, 0.13, 0.14)
	var strap := Color(0.24, 0.23, 0.19)
	var metal := Color(0.55, 0.57, 0.6)
	var all_parts := [R_TORSO, R_PELVIS, R_UPPER, R_FORE, R_THIGH, R_SHIN]
	for r in all_parts:
		_fill(img, r, suit, 0.09, r.position.x * 7 + r.position.y)
	# cloth seams and folds
	for r in all_parts:
		_stitch(img, r, 0.25, 0.0, 0.25, 1.0, suit * 0.6)
		_stitch(img, r, 0.75, 0.0, 0.75, 1.0, suit * 0.6)
	# torso: collar, front plate with a raised chest piece, back plate, webbing, pouches
	_box(img, R_TORSO, 0.0, 0.0, 1.0, 0.11, dark, Color(0, 0, 0, 0), false)
	_box(img, R_TORSO, 0.27, 0.16, 0.73, 0.68, plate, plate * 0.5)
	_box(img, R_TORSO, 0.34, 0.2, 0.66, 0.4, plate * 1.08, plate * 0.55)
	_box(img, R_TORSO, -0.21, 0.16, 0.21, 0.72, plate * 0.85, plate * 0.45)
	for u in [0.3, 0.7, 0.04, 0.96]:
		_disc(img, R_TORSO, u, 0.2, 1.2, metal)
		_disc(img, R_TORSO, u, 0.64, 1.2, metal)
	_box(img, R_TORSO, 0.235, 0.1, 0.275, 1.0, strap, Color(0, 0, 0, 0), true)
	_box(img, R_TORSO, 0.725, 0.1, 0.765, 1.0, strap, Color(0, 0, 0, 0), true)
	_box(img, R_TORSO, 0.24, 0.45, 0.27, 0.5, metal)
	_box(img, R_TORSO, 0.73, 0.45, 0.76, 0.5, metal)
	for k in 3:
		var u := 0.335 + k * 0.115
		_box(img, R_TORSO, u, 0.6, u + 0.1, 0.86, strap, strap * 0.45)
		_box(img, R_TORSO, u, 0.6, u + 0.1, 0.68, strap * 1.2, strap * 0.45)
		_disc(img, R_TORSO, u + 0.05, 0.645, 1.0, metal)
	_box(img, R_TORSO, 0.6, 0.23, 0.66, 0.29, Color(1.0, 0.65, 0.2), Color(0, 0, 0, 0), false)
	_box(img, R_TORSO, 0.37, 0.43, 0.48, 0.47, Color(0.85, 0.85, 0.8), Color(0, 0, 0, 0), false)
	for k in v + 1:
		_box(img, R_TORSO, 0.36 + k * 0.035, 0.24, 0.385 + k * 0.035, 0.34, Color(0.85, 0.83, 0.75), Color(0, 0, 0, 0), false)
	_shade(img, R_TORSO, 0.4, 0.2, 0.3)
	_grime(img, R_TORSO, 0.35, 21 + v * 7)
	# belt with buckle, pouches, holster
	_box(img, R_PELVIS, 0.0, 0.0, 1.0, 0.3, strap, strap * 0.5)
	_box(img, R_PELVIS, 0.46, 0.02, 0.54, 0.28, metal, metal * 0.5)
	for u in [0.34, 0.62]:
		_box(img, R_PELVIS, u - 0.045, 0.3, u + 0.045, 0.78, strap, strap * 0.45)
		_box(img, R_PELVIS, u - 0.045, 0.3, u + 0.045, 0.45, strap * 1.2, strap * 0.45)
	_box(img, R_PELVIS, 0.72, 0.25, 0.81, 1.0, dark, dark * 0.5)
	_shade(img, R_PELVIS, 0.4, 0.1, 0.35)
	_grime(img, R_PELVIS, 0.4, 22)
	# helmet + gas mask: dome with a rim and a vent, a rubber mask, round lenses, a filter
	_fill(img, R_HEAD, plate, 0.06, 7)
	_box(img, R_HEAD, 0.4, 0.06, 0.6, 0.12, plate * 0.7, Color(0, 0, 0, 0), true)
	_box(img, R_HEAD, 0.0, 0.42, 1.0, 0.47, dark * 1.5, Color(0, 0, 0, 0), true)
	_box(img, R_HEAD, 0.27, 0.47, 0.73, 1.0, dark * 1.4, Color(0, 0, 0, 0), false)
	_box(img, R_HEAD, 0.0, 0.8, 1.0, 1.0, dark, Color(0, 0, 0, 0), false)
	for u in [0.43, 0.57]:
		_disc(img, R_HEAD, u, 0.56, 8.0, metal * 0.6)
		_disc(img, R_HEAD, u, 0.56, 6.5, dark * 0.4)
		_disc(img, R_HEAD, u, 0.56, 5.0, visor * 0.8)
		_disc(img, R_HEAD, u - 0.012, 0.54, 1.5, Color(1, 1, 1))
	_disc(img, R_HEAD, 0.5, 0.75, 9.0, Color(0.07, 0.07, 0.08))
	for k in 4:
		_line(img, R_HEAD, 0.47, 0.705 + k * 0.03, 0.53, 0.705 + k * 0.03, Color(0.22, 0.22, 0.24))
	_disc(img, R_HEAD, 0.65, 0.74, 7.0, strap)
	_disc(img, R_HEAD, 0.65, 0.74, 3.5, strap * 0.6)
	_shade(img, R_HEAD, 0.35, 0.0, 0.3)
	# limbs: shoulder pads, bracers, gloves with knuckles, thigh plates, knee pads, boots
	_box(img, R_UPPER, 0.0, 0.0, 1.0, 0.3, plate, plate * 0.5)
	_box(img, R_UPPER, 0.0, 0.3, 1.0, 0.34, strap, Color(0, 0, 0, 0), false)
	_box(img, R_FORE, 0.28, 0.12, 0.72, 0.55, plate, plate * 0.5)
	_box(img, R_FORE, 0.0, 0.62, 1.0, 1.0, dark * 1.3, Color(0, 0, 0, 0), false)
	for k in 4:
		_line(img, R_FORE, 0.38 + k * 0.08, 0.8, 0.38 + k * 0.08, 1.0, dark * 0.7)
	_box(img, R_THIGH, 0.31, 0.1, 0.69, 0.6, plate, plate * 0.5)
	_box(img, R_THIGH, 0.0, 0.25, 1.0, 0.29, strap, Color(0, 0, 0, 0), false)
	_box(img, R_THIGH, 0.79, 0.32, 0.96, 0.66, strap, strap * 0.45)
	_box(img, R_SHIN, 0.28, 0.0, 0.72, 0.2, plate * 1.05, plate * 0.5)
	_box(img, R_SHIN, 0.32, 0.24, 0.68, 0.62, plate * 0.9, plate * 0.5)
	_box(img, R_SHIN, 0.0, 0.68, 1.0, 1.0, Color(0.15, 0.13, 0.11), Color(0, 0, 0, 0), false)
	for k in 4:
		_line(img, R_SHIN, 0.42, 0.72 + k * 0.06, 0.58, 0.75 + k * 0.06, Color(0.3, 0.28, 0.24))
	_fill(img, R_FOOT, Color(0.14, 0.12, 0.11), 0.06, 9)
	_box(img, R_FOOT, 0.0, 0.0, 1.0, 0.2, Color(0.08, 0.08, 0.08), Color(0, 0, 0, 0), false)
	for r in [R_UPPER, R_FORE, R_THIGH, R_SHIN, R_FOOT]:
		_shade(img, r, 0.4, 0.12, 0.3)
		_grime(img, r, 0.45, r.position.x + 31)
	return img


static func husk_atlas(skin: Color, rag: Color, rng_seed := 3) -> Texture2D:
	var v := rng_seed % 4
	return atlas("husk_%s_%d" % [skin.to_html(), v], func(): return _paint_husk(skin, rag, v))


## Husk: necrotic grey-green skin peeling off red muscle.
static func husk2_atlas(rng_seed := 3) -> Texture2D:
	var v := rng_seed % 3
	return atlas("husk2_%d" % v, func():
		var img := _paint_husk(Color(0.66, 0.7, 0.6), Color(0.42, 0.45, 0.4), v)
		_peel(img, v, Color(0.55, 0.12, 0.1))
		return img)


## Brute: raw striated muscle under pale bony plates and scars.
static func brute_atlas(rng_seed := 3) -> Texture2D:
	var v := rng_seed % 2
	return atlas("brute_%d" % v, func():
		var img := _paint_husk(Color(0.62, 0.22, 0.18), Color(0.3, 0.26, 0.22), v + 10)
		var bone := Color(0.86, 0.8, 0.66)
		for part in [R_TORSO, R_UPPER, R_FORE, R_THIGH]:
			# muscle fibres
			var rp := _px(part)
			for x in range(rp.position.x, rp.end.x, 3):
				_line(img, part, float(x - rp.position.x) / rp.size.x, 0.0, float(x - rp.position.x) / rp.size.x + 0.02, 1.0, Color(0.42, 0.1, 0.08))
		# bony plates on the back, the shoulders and the forearms (clubs)
		_box(img, R_TORSO, -0.25, 0.05, 0.25, 0.5, bone, bone * 0.55)
		_box(img, R_TORSO, -0.18, 0.55, 0.18, 0.85, bone * 0.92, bone * 0.55)
		_box(img, R_UPPER, 0.0, 0.0, 1.0, 0.35, bone, bone * 0.55)
		_box(img, R_FORE, 0.0, 0.55, 1.0, 1.0, bone * 0.95, bone * 0.55)
		for k in 6:
			_line(img, R_TORSO, 0.3 + k * 0.08, 0.2, 0.36 + k * 0.08, 0.5, Color(0.85, 0.6, 0.55), 2)
		for part in [R_TORSO, R_UPPER, R_FORE, R_THIGH, R_SHIN, R_HEAD]:
			_shade(img, part, 0.3, 0.1, 0.25)
		return img)


## Crawler: dark leathery hide with glowing spots.
static func crawler_atlas(rng_seed := 3) -> Texture2D:
	var v := rng_seed % 2
	return atlas("crawler_%d" % v, func():
		var img := _paint_husk(Color(0.3, 0.28, 0.26), Color(0.2, 0.19, 0.17), v + 20)
		var rng := RandomNumberGenerator.new()
		rng.seed = 99 + v
		for part in [R_TORSO, R_UPPER, R_FORE, R_THIGH, R_SHIN, R_HEAD]:
			for k in 14:
				var u := rng.randf()
				var vv := rng.randf()
				_disc(img, part, u, vv, rng.randf_range(1.5, 3.0), Color(0.55, 1.0, 0.6))
				_disc(img, part, u, vv, 0.8, Color(0.9, 1.0, 0.9))
		return img)


## Skin peeled back in patches to show red muscle.
static func _peel(img: Image, rng_seed: int, muscle: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed + 300
	for k in 9:
		var part: Rect2i = [R_TORSO, R_TORSO, R_UPPER, R_FORE, R_SHIN, R_THIGH, R_HEAD, R_UPPER, R_FORE][k]
		var u := rng.randf_range(0.1, 0.9)
		var vv := rng.randf_range(0.2, 0.8)
		var w := rng.randf_range(0.08, 0.18)
		var h := rng.randf_range(0.08, 0.2)
		_box(img, part, u, vv, u + w, vv + h, muscle, Color(0.85, 0.75, 0.65))
		for f in 4:
			_line(img, part, u + w * f / 4.0, vv, u + w * f / 4.0 + 0.01, vv + h, muscle * 0.7)


static func _paint_husk(skin: Color, rag: Color, rng_seed: int) -> Image:
	var img := _new()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed + 77
	var wound := Color(0.45, 0.07, 0.07)
	var vein := Color(0.5, 0.28, 0.34)
	var bruise := Color(0.45, 0.4, 0.5)
	for r in [R_TORSO, R_HEAD, R_UPPER, R_FORE, R_SHIN, R_FOOT]:
		_fill(img, r, skin, 0.12, r.position.x * 3 + r.position.y + rng_seed)
		_grime(img, r, 0.45, r.position.y + 5 + rng_seed, bruise)
	for r in [R_PELVIS, R_THIGH]:
		_fill(img, r, rag, 0.14, r.position.y + 5)
		_grime(img, r, 0.6, r.position.y + 9, Color(0.2, 0.17, 0.12))
		_grime(img, r, 0.4, r.position.y + 19, Color(0.35, 0.08, 0.06))
	# torn trouser legs show skin below the knees
	_box(img, R_THIGH, 0.0, 0.72, 1.0, 1.0, skin, Color(0, 0, 0, 0), false)
	for k in 7:
		var u := rng.randf()
		_box(img, R_THIGH, u, rng.randf_range(0.5, 0.7), u + rng.randf_range(0.04, 0.1), 0.75, skin, Color(0, 0, 0, 0), false)
	# veins
	var rp_list := [R_TORSO, R_HEAD, R_UPPER, R_FORE, R_SHIN]
	for r in rp_list:
		var rp := _px(r)
		for k in 9:
			var p := Vector2(rng.randf_range(rp.position.x, rp.end.x), rng.randf_range(rp.position.y, rp.end.y))
			for step in 50:
				p += Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(0.3, 1.6))
				var q := Vector2i(p)
				if rp.has_point(q):
					img.set_pixelv(q, img.get_pixelv(q).lerp(vein, 0.65))
	# ribcage: shadowed gaps and lit ribs curving round the sides; sternum; spine
	for k in 6:
		var v := 0.18 + k * 0.085
		_line(img, R_TORSO, 0.22, v + 0.05, 0.5, v, skin * 0.55, 3)
		_line(img, R_TORSO, 0.5, v, 0.78, v + 0.05, skin * 0.55, 3)
		_line(img, R_TORSO, 0.22, v + 0.07, 0.5, v + 0.025, skin * 1.18, 2)
		_line(img, R_TORSO, 0.5, v + 0.025, 0.78, v + 0.07, skin * 1.18, 2)
	_line(img, R_TORSO, 0.5, 0.12, 0.5, 0.6, skin * 1.2, 3)
	for k in 8:
		_disc(img, R_TORSO, 0.0, 0.1 + k * 0.11, 3.0, skin * 1.2)
		_disc(img, R_TORSO, 1.0, 0.1 + k * 0.11, 3.0, skin * 1.2)
		_disc(img, R_TORSO, 0.0, 0.1 + k * 0.11 + 0.04, 2.0, skin * 0.7)
	# wounds with dark centres
	for k in 6:
		var part: Rect2i = [R_TORSO, R_TORSO, R_UPPER, R_FORE, R_SHIN, R_HEAD][k]
		var u := rng.randf_range(0.2, 0.8)
		var v := rng.randf_range(0.3, 0.7)
		var rad := rng.randf_range(4.0, 8.0)
		_disc(img, part, u, v, rad * 1.4, Color(0.6, 0.25, 0.25))
		_disc(img, part, u, v, rad, wound)
		_disc(img, part, u, v, rad * 0.45, Color(0.18, 0.02, 0.02))
	# face: brow ridge, sunken sockets, cheekbones, a split mouth with teeth, nose holes
	_box(img, R_HEAD, 0.34, 0.4, 0.66, 0.44, skin * 1.15, Color(0, 0, 0, 0), false)
	for u in [0.43, 0.57]:
		_disc(img, R_HEAD, u, 0.5, 7.0, skin * 0.45)
		_disc(img, R_HEAD, u, 0.5, 4.5, Color(0.12, 0.03, 0.03))
		_disc(img, R_HEAD, u + (0.05 if u > 0.5 else -0.05), 0.6, 4.0, skin * 1.15)
	_box(img, R_HEAD, 0.41, 0.7, 0.59, 0.82, Color(0.15, 0.03, 0.03), Color(0, 0, 0, 0), false)
	_line(img, R_HEAD, 0.59, 0.76, 0.64, 0.86, Color(0.3, 0.06, 0.05), 2)
	for k in 7:
		var u := 0.42 + k * 0.024
		_box(img, R_HEAD, u, 0.7, u + 0.016, 0.745, Color(0.9, 0.86, 0.7), Color(0, 0, 0, 0), false)
		_box(img, R_HEAD, u, 0.775, u + 0.016, 0.82, Color(0.85, 0.8, 0.62), Color(0, 0, 0, 0), false)
	_disc(img, R_HEAD, 0.48, 0.63, 1.8, Color(0.12, 0.04, 0.04))
	_disc(img, R_HEAD, 0.52, 0.63, 1.8, Color(0.12, 0.04, 0.04))
	for r in [R_TORSO, R_HEAD, R_PELVIS, R_UPPER, R_FORE, R_THIGH, R_SHIN, R_FOOT]:
		_shade(img, r, 0.35, 0.12, 0.3)
	return img


static func npc_atlas(lk: Dictionary) -> Texture2D:
	return atlas("npc_%s_%s_%s" % [(lk.top as Color).to_html(), (lk.skin as Color).to_html(), lk.get("coat", false)], func(): return _paint_npc(lk))


static func _paint_npc(lk: Dictionary) -> Image:
	var img := _new()
	var top: Color = lk.top
	var legs: Color = lk.legs
	var skin: Color = lk.skin
	var hair: Color = lk.hair
	var shoe := Color(0.12, 0.11, 0.1)
	_fill(img, R_TORSO, top, 0.06, 11)
	_fill(img, R_UPPER, top, 0.06, 12)
	_fill(img, R_PELVIS, legs, 0.07, 13)
	_fill(img, R_THIGH, legs, 0.07, 14)
	_fill(img, R_FOOT, shoe, 0.05, 15)
	_fill(img, R_HEAD, skin, 0.035, 16)
	# hands, shoes, belt with buckle, trouser seams and creases
	_box(img, R_UPPER, 0.0, 0.82, 1.0, 1.0, skin, Color(0, 0, 0, 0), false)
	_box(img, R_THIGH, 0.0, 0.93, 1.0, 1.0, shoe, Color(0, 0, 0, 0), false)
	_box(img, R_PELVIS, 0.0, 0.0, 1.0, 0.2, Color(0.15, 0.11, 0.08), Color(0, 0, 0, 0), true)
	_box(img, R_PELVIS, 0.47, 0.02, 0.53, 0.18, Color(0.7, 0.62, 0.4), Color(0, 0, 0, 0), true)
	_stitch(img, R_THIGH, 0.25, 0.0, 0.25, 0.93, legs * 0.65)
	_stitch(img, R_THIGH, 0.75, 0.0, 0.75, 0.93, legs * 0.65)
	for k in 3:
		_line(img, R_THIGH, 0.4, 0.5 + k * 0.05, 0.6, 0.52 + k * 0.05, legs * 0.8)
	if lk.get("coat", false):
		# open lab coat over a blue shirt and tie, lapels, pockets, a pen
		_box(img, R_TORSO, 0.42, 0.06, 0.58, 1.0, Color(0.55, 0.62, 0.75), Color(0, 0, 0, 0), false)
		_box(img, R_TORSO, 0.48, 0.12, 0.52, 0.72, Color(0.38, 0.14, 0.2), Color(0, 0, 0, 0), false)
		_line(img, R_TORSO, 0.42, 0.06, 0.42, 1.0, top * 0.6, 2)
		_line(img, R_TORSO, 0.58, 0.06, 0.58, 1.0, top * 0.6, 2)
		_line(img, R_TORSO, 0.42, 0.06, 0.36, 0.3, top * 0.75, 2)
		_line(img, R_TORSO, 0.58, 0.06, 0.64, 0.3, top * 0.75, 2)
		_box(img, R_TORSO, 0.6, 0.32, 0.69, 0.42, top * 0.92, top * 0.7)
		_box(img, R_TORSO, 0.62, 0.26, 0.633, 0.36, Color(0.2, 0.3, 0.8), Color(0, 0, 0, 0), false)
		_box(img, R_TORSO, 0.32, 0.7, 0.4, 0.82, top * 0.92, top * 0.7)
		_box(img, R_UPPER, 0.0, 0.6, 1.0, 0.82, top, Color(0, 0, 0, 0), false)
		_fill(img, R_PELVIS, top, 0.05, 17)
		_box(img, R_PELVIS, 0.43, 0.0, 0.57, 1.0, legs, Color(0, 0, 0, 0), false)
	elif lk.get("vest", false):
		_box(img, R_TORSO, 0.14, 0.1, 0.86, 0.86, Color(0.17, 0.19, 0.17), Color(0.09, 0.1, 0.09))
		for u in [0.38, 0.5, 0.62]:
			_box(img, R_TORSO, u - 0.045, 0.55, u + 0.045, 0.76, Color(0.25, 0.26, 0.2), Color(0.12, 0.12, 0.1))
		_box(img, R_UPPER, 0.0, 0.62, 1.0, 0.82, skin, Color(0, 0, 0, 0), false)
	else:
		# work shirt / overall: collar, placket with buttons, a chest pocket
		_box(img, R_TORSO, 0.0, 0.0, 1.0, 0.1, top * 0.8, Color(0, 0, 0, 0), true)
		_line(img, R_TORSO, 0.5, 0.1, 0.5, 1.0, top * 0.7, 2)
		for k in 5:
			_disc(img, R_TORSO, 0.52, 0.18 + k * 0.15, 1.1, top * 0.55)
		_box(img, R_TORSO, 0.58, 0.25, 0.68, 0.38, top * 0.92, top * 0.65)
		_box(img, R_UPPER, 0.0, 0.62, 1.0, 0.82, skin, Color(0, 0, 0, 0), false)
		_box(img, R_UPPER, 0.0, 0.58, 1.0, 0.62, top * 0.8, Color(0, 0, 0, 0), false)
	# face: hair, brows, eyes, nose, cheeks, lips, ears, stubble shadow
	_box(img, R_HEAD, 0.0, 0.0, 1.0, 0.23, hair, Color(0, 0, 0, 0), false)
	_box(img, R_HEAD, -0.32, 0.23, 0.32, 0.78, hair, Color(0, 0, 0, 0), false)
	for k in 30:
		var u := randf()
		_line(img, R_HEAD, u, 0.0, u + randf_range(-0.03, 0.03), 0.2, hair * 0.75)
	for u in [0.43, 0.57]:
		_disc(img, R_HEAD, u, 0.46, 3.6, skin * 0.75)
		_disc(img, R_HEAD, u, 0.455, 3.0, Color(0.95, 0.93, 0.9))
		_disc(img, R_HEAD, u, 0.455, 1.7, Color(0.25, 0.16, 0.1))
		_disc(img, R_HEAD, u, 0.455, 0.8, Color(0.05, 0.03, 0.02))
		_box(img, R_HEAD, u - 0.04, 0.37, u + 0.04, 0.395, hair * 0.9, Color(0, 0, 0, 0), false)
		_disc(img, R_HEAD, u + (0.06 if u > 0.5 else -0.06), 0.58, 5.0, skin * Color(1.06, 0.95, 0.93))
	_box(img, R_HEAD, 0.485, 0.47, 0.515, 0.6, skin * 1.08, Color(0, 0, 0, 0), false)
	_box(img, R_HEAD, 0.475, 0.6, 0.525, 0.62, skin * 0.7, Color(0, 0, 0, 0), false)
	_box(img, R_HEAD, 0.455, 0.67, 0.545, 0.695, skin * Color(0.85, 0.6, 0.58), Color(0, 0, 0, 0), false)
	_box(img, R_HEAD, 0.46, 0.695, 0.54, 0.71, skin * 0.7, Color(0, 0, 0, 0), false)
	for u in [0.32, 0.68]:
		_box(img, R_HEAD, u - 0.02, 0.4, u + 0.02, 0.58, skin * 0.85, Color(0, 0, 0, 0), true)
	for r in [R_TORSO, R_UPPER, R_PELVIS, R_THIGH, R_FOOT]:
		_shade(img, r, 0.35, 0.1, 0.25)
		_grime(img, r, 0.25, r.position.x + 41)
	_shade(img, R_HEAD, 0.3, 0.0, 0.25)
	# the arm was painted shoulder-to-fingertips on one strip; the elbow
	# splits it: top half -> upper arm, bottom half -> forearm
	var up := _px(R_UPPER)
	var fo := _px(R_FORE)
	var strip := img.get_region(up)
	var top_half := strip.get_region(Rect2i(0, 0, up.size.x, up.size.y / 2))
	var low_half := strip.get_region(Rect2i(0, up.size.y / 2, up.size.x, up.size.y / 2))
	top_half.resize(up.size.x, up.size.y, Image.INTERPOLATE_BILINEAR)
	low_half.resize(fo.size.x, fo.size.y, Image.INTERPOLATE_BILINEAR)
	img.blit_rect(top_half, Rect2i(Vector2i.ZERO, up.size), up.position)
	img.blit_rect(low_half, Rect2i(Vector2i.ZERO, fo.size), fo.position)
	return img
