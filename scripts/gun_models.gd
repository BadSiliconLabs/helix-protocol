class_name GunModels
extends RefCounted
## The weapons, modelled with Mk (side profiles, lathed barrels, chamfers,
## worn edges). One model per weapon, shared by the first-person view and
## the pickups lying in the world.
##
## Gun space: the grip is at the origin (where the hand closes), the barrel
## points to -Z, up is +Y, the gun is centred on x = 0.
## build(kind) -> {"body": ArrayMesh, <moving part>: ArrayMesh, "parts": {name: Vector3 origin}}

const POLY := Color(0.16, 0.165, 0.17)
const DARK := Color(0.2, 0.21, 0.22)
const STEEL := Color(0.42, 0.44, 0.47)
const BLUED := Color(0.13, 0.135, 0.145)
const WOOD := Color(0.36, 0.21, 0.11)
const WOOD_D := Color(0.24, 0.14, 0.07)
const BRASS := Color(0.85, 0.65, 0.3)
const SHELL_RED := Color(0.62, 0.1, 0.07)
const TEAL := Color(0.35, 1.0, 0.85)

static var _cache := {}


static func build(kind: String) -> Dictionary:
	if not _cache.has(kind):
		match kind:
			"pistol": _cache[kind] = _pistol()
			"smg": _cache[kind] = _smg()
			"shotgun": _cache[kind] = _shotgun()
			"tether": _cache[kind] = _tether()
			"cutter": _cache[kind] = _cutter()
			"detonator": _cache[kind] = _detonator()
			_: _cache[kind] = {}
	return _cache[kind]


static func _rot(axis: Vector3, a: float, at := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(axis, a), at)


## Glowing bits (sights, coils, screens) go in their own "glow" surface.
static func _glow(m: Mk, c: Color) -> Mk:
	return m.tex("glow").paint(c, 0.0)


## The Wardens' bullpup carbine, in their gun-rig space (stock at the
## shoulder, +z; muzzle at z = -0.9). One surface: it gets merged into the
## Warden's body meshes.
static func carbine() -> ArrayMesh:
	if _cache.has("carbine"):
		return _cache["carbine"]
	var m := Mk.new("gunmetal")
	var shell := Color(0.3, 0.31, 0.34)
	m.paint(shell, 0.4).extrude([
		Vector2(0.2, 0.06), Vector2(0.2, -0.07), Vector2(0.14, -0.08), Vector2(0.06, -0.05), Vector2(-0.12, -0.05),
		Vector2(-0.15, -0.1), Vector2(-0.18, -0.17), Vector2(-0.22, -0.17), Vector2(-0.22, -0.05),
		Vector2(-0.46, -0.04), Vector2(-0.47, 0.06), Vector2(-0.3, 0.08), Vector2(0.1, 0.08)], -0.035, 0.035, 0.01)
	# magazine behind the grip, trigger guard
	m.paint(DARK, 0.5).extrude([Vector2(-0.02, -0.05), Vector2(0.06, -0.05), Vector2(0.05, -0.17), Vector2(0.0, -0.18)], -0.022, 0.022, 0.006)
	m.paint(DARK, 0.5).tube([Vector3(0, -0.05, -0.12), Vector3(0, -0.09, -0.11), Vector3(0, -0.095, -0.06), Vector3(0, -0.05, -0.04)], 0.006, 5)
	# handguard with vents, the barrel, a muzzle brake
	m.paint(DARK, 0.5).extrude([Vector2(-0.46, -0.03), Vector2(-0.72, -0.02), Vector2(-0.74, 0.02), Vector2(-0.72, 0.065), Vector2(-0.46, 0.07)], -0.032, 0.032, 0.008)
	m.paint(Color(0.05, 0.05, 0.05), 0.1)
	for k in 4:
		for sx in [-1.0, 1.0]:
			m.box(Vector3(0.006, 0.03, 0.03), Vector3(sx * 0.032, 0.025, -0.5 - k * 0.055), 0.002)
	m.paint(BLUED, 0.8).cyl(0.014, 0.16, Vector3(0, 0.03, -0.8), "z", 10, 0.002)
	m.paint(DARK, 0.6).spin([Vector2(0, -0.03), Vector2(0.022, -0.03), Vector2(0.025, -0.024), Vector2(0.025, 0.024), Vector2(0.022, 0.03), Vector2(0, 0.03)], Vector3(0, 0.03, -0.89), "z", 10)
	# optic on top, cheek rest, butt pad
	m.paint(DARK, 0.6).box(Vector3(0.04, 0.05, 0.14), Vector3(0, 0.11, -0.22), 0.008)
	m.cyl(0.024, 0.03, Vector3(0, 0.12, -0.3), "z", 10, 0.004)
	m.paint(Color(0.08, 0.08, 0.08), 0.0).box(Vector3(0.075, 0.14, 0.02), Vector3(0, -0.005, 0.2), 0.006)
	var out := m.mesh()
	_cache["carbine"] = out
	return out


## A gloved hand. "grip": closed round a vertical grip at the origin (fingers
## across the front, thumb over the top). "under": cupping a horizontal
## pump / handguard from below. side 1 = right hand, -1 = left.
static func glove(kind: String, side: float) -> ArrayMesh:
	var key := "glove_%s_%d" % [kind, int(side)]
	if _cache.has(key):
		return _cache[key]
	var m := Mk.new("fabric")
	m.uvs = 14.0
	var g := Color(0.27, 0.28, 0.26)
	var x := side
	m.paint(g, 0.0)
	if kind == "grip":
		# back of the hand and the heel of the palm behind the grip
		m.box(Vector3(0.068, 0.095, 0.06), Vector3(0.024 * x, -0.008, 0.05), 0.018)
		m.box(Vector3(0.03, 0.09, 0.08), Vector3(0.03 * x, -0.005, 0.006), 0.012)
		# four fingers wrapped round the front of the grip, knuckles proud
		for k in 4:
			var y := 0.03 - k * 0.022
			var r := 0.0115 - k * 0.0006
			m.tube([Vector3(0.033 * x, y, 0.016), Vector3(0.036 * x, y, -0.024), Vector3(0.012 * x, y - 0.002, -0.044),
				Vector3(-0.022 * x, y - 0.003, -0.038), Vector3(-0.034 * x, y - 0.004, -0.012)], r, 7)
		# thumb over the top of the grip
		m.tube([Vector3(0.03 * x, 0.03, 0.04), Vector3(0.012 * x, 0.052, 0.012), Vector3(-0.012 * x, 0.052, -0.012), Vector3(-0.026 * x, 0.046, -0.032)], 0.012, 7)
		# knuckle seam and a wrist strap
		m.paint(g * 0.7, 0.0).box(Vector3(0.012, 0.09, 0.05), Vector3(0.056 * x, -0.008, 0.04), 0.004)
		m.paint(Color(0.16, 0.16, 0.15), 0.2).box(Vector3(0.074, 0.03, 0.07), Vector3(0.024 * x, -0.06, 0.075), 0.008)
	else:
		# palm under the pump, fingers curling up its far side, thumb on the near side
		m.box(Vector3(0.075, 0.03, 0.1), Vector3(0, -0.038, 0), 0.012)
		for k in 4:
			var z := -0.036 + k * 0.024
			m.tube([Vector3(0.02, -0.04, z), Vector3(-0.03, -0.036, z), Vector3(-0.046, -0.01, z), Vector3(-0.04, 0.02, z)], 0.0112, 7)
		m.tube([Vector3(0.03, -0.035, 0.04), Vector3(0.042, -0.01, 0.01), Vector3(0.04, 0.008, -0.03)], 0.012, 7)
		m.box(Vector3(0.07, 0.06, 0.06), Vector3(-0.015, -0.055, 0.06), 0.016)
	var out := m.mesh()
	_cache[key] = out
	return out


## A forearm: padded sleeve running back along +z from a rigid cuff.
static func sleeve(length: float) -> ArrayMesh:
	var key := "sleeve_%.2f" % length
	if _cache.has(key):
		return _cache[key]
	var m := Mk.new("fabric")
	m.uvs = 8.0
	var sl := Color(0.24, 0.36, 0.38)
	# (spun along "z", profile height h lands at z = -h: the sleeve runs to +z)
	var prof := [Vector2(0, -length)]
	var n := 5
	for k in range(n, -1, -1):
		var f := float(k) / n
		var r := lerpf(0.046, 0.058, f) + (0.004 if k % 2 == 1 else 0.0)
		prof.append(Vector2(r, -(0.03 + f * (length - 0.03))))
	prof.append(Vector2(0.04, 0.02))
	prof.append(Vector2(0, 0.02))
	m.paint(sl, 0.0).spin(prof, Vector3.ZERO, "z", 12)
	m.tex("armor").paint(Color(0.3, 0.33, 0.36), 0.4).spin([Vector2(0, -0.04), Vector2(0.045, -0.04), Vector2(0.05, -0.03), Vector2(0.05, 0.03), Vector2(0.046, 0.04), Vector2(0, 0.04)], Vector3(0, 0, -0.005), "z", 12)
	m.box(Vector3(0.06, 0.02, 0.07), Vector3(0, 0.05, 0.0), 0.006)
	var out := m.mesh()
	_cache[key] = out
	return out


# ------------------------------------------------------------------ P-9
static func _pistol() -> Dictionary:
	var m := Mk.new("gunmetal")
	m.wear = 0.35
	# polymer frame: dust cover, beavertail, raked grip
	m.paint(POLY, 0.1).extrude([
		Vector2(-0.142, 0.062), Vector2(0.036, 0.062), Vector2(0.05, 0.052), Vector2(0.066, 0.046),
		Vector2(0.06, 0.036), Vector2(0.04, 0.032), Vector2(0.034, 0.02), Vector2(0.05, -0.07),
		Vector2(0.046, -0.082), Vector2(0.002, -0.082), Vector2(-0.012, -0.072), Vector2(-0.022, 0.008),
		Vector2(-0.03, 0.022), Vector2(-0.072, 0.034), Vector2(-0.142, 0.042)], -0.0145, 0.0145, 0.004)
	# stippled grip panels and finger grooves
	m.tex("fabric").paint(Color(0.12, 0.12, 0.125), 0.0)
	for sx in [-1.0, 1.0]:
		m.extrude([Vector2(0.03, 0.012), Vector2(0.044, -0.064), Vector2(0.004, -0.07), Vector2(-0.012, 0.004)], sx * 0.0145 - 0.002, sx * 0.0145 + 0.002, 0.0015)
	m.tex("gunmetal")
	# trigger guard and trigger
	m.paint(POLY, 0.1).tube([Vector3(0, 0.012, -0.022), Vector3(0, 0.0, -0.032), Vector3(0, -0.004, -0.052), Vector3(0, 0.004, -0.068), Vector3(0, 0.03, -0.074)], 0.0045, 6)
	m.paint(BLUED, 0.7).extrude([Vector2(-0.034, 0.03), Vector2(-0.03, 0.03), Vector2(-0.036, 0.012), Vector2(-0.044, 0.006), Vector2(-0.042, 0.016)], -0.003, 0.003, 0.0008)
	# accessory rail under the dust cover
	m.paint(POLY, 0.1).row(Vector3(0.026, 0.005, 0.006), Vector3(0, 0.036, -0.08), Vector3(0, 0.036, -0.13), 5, 0.001)
	# magazine base plate, slide release, takedown lever
	m.paint(BLUED, 0.6).box(Vector3(0.03, 0.008, 0.05), Vector3(0, -0.086, 0.022), 0.002)
	m.paint(BLUED, 0.7).box(Vector3(0.004, 0.006, 0.026), Vector3(-0.016, 0.054, -0.01), 0.001)
	m.box(Vector3(0.004, 0.008, 0.01), Vector3(-0.016, 0.05, -0.052), 0.001)
	# --- the slide (moves): its own origin
	var s := Mk.new("gunmetal")
	s.wear = 0.45
	s.paint(STEEL, 0.85).extrude([
		Vector2(-0.096, -0.016), Vector2(0.094, -0.016), Vector2(0.096, 0.004), Vector2(0.09, 0.017),
		Vector2(-0.084, 0.017), Vector2(-0.096, 0.006)], -0.0155, 0.0155, 0.0035)
	# rear and front cocking serrations
	s.paint(Color(0.3, 0.31, 0.33), 0.85)
	for sx in [-1.0, 1.0]:
		s.row(Vector3(0.002, 0.024, 0.0025), Vector3(sx * 0.0158, 0.0, 0.058), Vector3(sx * 0.0158, 0.0, 0.088), 7, 0.0004)
		s.row(Vector3(0.002, 0.018, 0.0025), Vector3(sx * 0.0158, 0.002, -0.07), Vector3(sx * 0.0158, 0.002, -0.084), 4, 0.0004)
	# ejection port, barrel hood showing through it
	s.paint(Color(0.05, 0.05, 0.055), 0.2).box(Vector3(0.006, 0.014, 0.04), Vector3(0.0135, 0.008, -0.005), 0.001)
	s.paint(BRASS * 0.8, 0.8).box(Vector3(0.004, 0.01, 0.034), Vector3(0.0128, 0.01, -0.005), 0.001)
	# sights
	s.paint(BLUED, 0.6).box(Vector3(0.006, 0.007, 0.006), Vector3(0, 0.02, -0.085), 0.001)
	s.box(Vector3(0.022, 0.008, 0.007), Vector3(0, 0.02, 0.085), 0.001)
	# muzzle: the barrel crown inside the slide
	s.paint(BLUED, 0.7).cyl(0.0085, 0.006, Vector3(0, -0.002, -0.097), "z", 12, 0.001)
	s.paint(Color(0.02, 0.02, 0.02), 0.0).cyl(0.0045, 0.004, Vector3(0, -0.002, -0.0995), "z", 10, 0.0005)
	_glow(s, Color(0.4, 1.0, 0.7)).box(Vector3(0.003, 0.003, 0.002), Vector3(0, 0.022, -0.0885), 0.0004)
	s.box(Vector3(0.002, 0.003, 0.002), Vector3(-0.006, 0.022, 0.0886), 0.0003)
	s.box(Vector3(0.002, 0.003, 0.002), Vector3(0.006, 0.022, 0.0886), 0.0003)
	return {"body": m.mesh(), "slide": s.mesh(), "parts": {"slide": Vector3(0, 0.078, -0.05)}}


# ------------------------------------------------------------- Kestrel SMG
static func _smg() -> Dictionary:
	var m := Mk.new("gunmetal")
	m.wear = 0.3
	# lower receiver + pistol grip (polymer)
	m.paint(POLY, 0.1).extrude([
		Vector2(-0.18, 0.074), Vector2(0.05, 0.074), Vector2(0.062, 0.06), Vector2(0.04, 0.04),
		Vector2(0.034, 0.02), Vector2(0.052, -0.07), Vector2(0.046, -0.082), Vector2(0.004, -0.082),
		Vector2(-0.01, -0.07), Vector2(-0.02, 0.012), Vector2(-0.04, 0.03), Vector2(-0.1, 0.036),
		Vector2(-0.12, 0.05), Vector2(-0.18, 0.05)], -0.019, 0.019, 0.004)
	m.tex("fabric").paint(Color(0.11, 0.11, 0.115), 0.0)
	for sx in [-1.0, 1.0]:
		m.extrude([Vector2(0.03, 0.012), Vector2(0.046, -0.066), Vector2(0.006, -0.072), Vector2(-0.01, 0.006)], sx * 0.019 - 0.002, sx * 0.019 + 0.002, 0.0015)
	m.tex("gunmetal")
	m.paint(POLY, 0.1).tube([Vector3(0, 0.014, -0.02), Vector3(0, 0.0, -0.032), Vector3(0, -0.004, -0.056), Vector3(0, 0.008, -0.072), Vector3(0, 0.036, -0.08)], 0.005, 6)
	m.paint(BLUED, 0.7).extrude([Vector2(-0.036, 0.036), Vector2(-0.031, 0.036), Vector2(-0.038, 0.016), Vector2(-0.047, 0.01), Vector2(-0.045, 0.022)], -0.003, 0.003, 0.0008)
	# upper receiver (steel), top rail, charging handle
	m.paint(DARK, 0.6).extrude([
		Vector2(-0.2, 0.074), Vector2(0.07, 0.074), Vector2(0.074, 0.12), Vector2(0.06, 0.13),
		Vector2(-0.19, 0.13), Vector2(-0.2, 0.12)], -0.024, 0.024, 0.005)
	m.paint(BLUED, 0.6).box(Vector3(0.024, 0.008, 0.25), Vector3(0, 0.135, -0.06), 0.001)
	m.row(Vector3(0.026, 0.006, 0.006), Vector3(0, 0.142, -0.17), Vector3(0, 0.142, 0.05), 12, 0.0008)
	m.paint(STEEL, 0.8).box(Vector3(0.012, 0.014, 0.03), Vector3(-0.03, 0.11, 0.01), 0.002)
	m.paint(Color(0.05, 0.05, 0.05), 0.2).box(Vector3(0.006, 0.026, 0.05), Vector3(0.023, 0.1, -0.03), 0.001)
	# barrel shroud: a perforated tube, then the barrel and a muzzle brake
	m.paint(DARK, 0.6).spin([Vector2(0, -0.11), Vector2(0.022, -0.11), Vector2(0.026, -0.104), Vector2(0.026, 0.104), Vector2(0.022, 0.11), Vector2(0, 0.11)], Vector3(0, 0.096, -0.31), "z", 16)
	m.paint(Color(0.04, 0.04, 0.045), 0.1)
	for k in 5:
		for sx in [-1.0, 1.0]:
			m.box(Vector3(0.006, 0.012, 0.022), Vector3(sx * 0.024, 0.096, -0.24 - k * 0.035), 0.002)
	m.paint(BLUED, 0.7).cyl(0.011, 0.06, Vector3(0, 0.096, -0.445), "z", 12, 0.002)
	m.paint(DARK, 0.6).spin([Vector2(0, -0.026), Vector2(0.015, -0.026), Vector2(0.017, -0.022), Vector2(0.017, 0.022), Vector2(0.015, 0.026), Vector2(0, 0.026)], Vector3(0, 0.096, -0.49), "z", 12)
	m.paint(Color(0.03, 0.03, 0.03), 0.0)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.006, 0.006, 0.014), Vector3(sx * 0.016, 0.1, -0.49), 0.001)
	# curved magazine
	m.paint(Color(0.14, 0.145, 0.15), 0.3).extrude([
		Vector2(-0.1, 0.04), Vector2(-0.055, 0.04), Vector2(-0.06, -0.04), Vector2(-0.075, -0.11),
		Vector2(-0.12, -0.12), Vector2(-0.11, -0.04)], -0.013, 0.013, 0.003)
	m.paint(BLUED, 0.5).extrude([Vector2(-0.073, -0.108), Vector2(-0.124, -0.12), Vector2(-0.126, -0.132), Vector2(-0.072, -0.12)], -0.015, 0.015, 0.002)
	# vertical foregrip on the shroud
	m.paint(POLY, 0.1).extrude([Vector2(-0.3, 0.074), Vector2(-0.26, 0.074), Vector2(-0.262, -0.02), Vector2(-0.272, -0.03), Vector2(-0.29, -0.03), Vector2(-0.298, -0.02)], -0.015, 0.015, 0.004)
	m.paint(BLUED, 0.6).box(Vector3(0.03, 0.012, 0.06), Vector3(0, 0.077, -0.28), 0.002)
	# stock folded away: just the hinge block at the back
	m.paint(DARK, 0.6).box(Vector3(0.05, 0.05, 0.02), Vector3(0, 0.1, 0.075), 0.004)
	# red-dot sight
	m.paint(DARK, 0.6).box(Vector3(0.03, 0.012, 0.05), Vector3(0, 0.15, -0.02), 0.002)
	m.spin([Vector2(0, -0.022), Vector2(0.015, -0.022), Vector2(0.017, -0.018), Vector2(0.017, 0.018), Vector2(0.015, 0.022), Vector2(0, 0.022)], Vector3(0, 0.172, -0.02), "z", 14)
	_glow(m, Color(1.0, 0.25, 0.2)).box(Vector3(0.004, 0.004, 0.001), Vector3(0, 0.172, 0.0025), 0.0004)
	return {"body": m.mesh(), "parts": {}}


# --------------------------------------------------------------- Breacher
static func _shotgun() -> Dictionary:
	var m := Mk.new("gunmetal")
	m.wear = 0.35
	# receiver with loading port
	m.paint(BLUED, 0.75).extrude([
		Vector2(-0.17, 0.04), Vector2(0.03, 0.04), Vector2(0.03, 0.098), Vector2(0.0, 0.112),
		Vector2(-0.17, 0.112)], -0.026, 0.026, 0.005)
	m.paint(Color(0.04, 0.04, 0.04), 0.1).box(Vector3(0.008, 0.03, 0.08), Vector3(0.024, 0.074, -0.06), 0.002)
	m.box(Vector3(0.03, 0.006, 0.07), Vector3(0, 0.04, -0.1), 0.001)
	# trigger guard and trigger
	m.paint(BLUED, 0.7).tube([Vector3(0, 0.04, 0.02), Vector3(0, 0.012, 0.012), Vector3(0, 0.004, -0.016), Vector3(0, 0.014, -0.04), Vector3(0, 0.04, -0.046)], 0.0045, 6)
	m.extrude([Vector2(-0.012, 0.04), Vector2(-0.007, 0.04), Vector2(-0.012, 0.02), Vector2(-0.021, 0.013), Vector2(-0.019, 0.026)], -0.003, 0.003, 0.0008)
	# stock with pistol-grip wrist (wood) and a rubber butt pad
	m.tex("desk").paint(WOOD, 0.0).extrude([
		Vector2(0.03, 0.098), Vector2(0.1, 0.082), Vector2(0.37, 0.06), Vector2(0.375, -0.07),
		Vector2(0.3, -0.06), Vector2(0.12, -0.0), Vector2(0.075, -0.07), Vector2(0.04, -0.07),
		Vector2(0.05, 0.0), Vector2(0.03, 0.04)], -0.023, 0.023, 0.007)
	m.tex("gunmetal").paint(Color(0.07, 0.07, 0.07), 0.0).extrude([Vector2(0.372, 0.062), Vector2(0.395, 0.064), Vector2(0.4, -0.074), Vector2(0.377, -0.072)], -0.025, 0.025, 0.004)
	# barrel over the magazine tube, bead sight, barrel band
	m.paint(BLUED, 0.8).cyl(0.015, 0.55, Vector3(0, 0.094, -0.44), "z", 14, 0.002)
	m.paint(Color(0.02, 0.02, 0.02), 0.0).cyl(0.011, 0.004, Vector3(0, 0.094, -0.716), "z", 12, 0.0005)
	m.paint(BLUED * 1.2, 0.75).cyl(0.0145, 0.47, Vector3(0, 0.06, -0.4), "z", 14, 0.003)
	m.paint(STEEL, 0.85).box(Vector3(0.034, 0.06, 0.018), Vector3(0, 0.077, -0.6), 0.004)
	m.paint(BRASS, 0.9).spin([Vector2(0, 0), Vector2(0.004, 0), Vector2(0.004, 0.003), Vector2(0.002, 0.006), Vector2(0, 0.007)], Vector3(0, 0.109, -0.7), "y", 8)
	# side saddle: four shells (red hulls, brass heads)
	m.paint(BLUED, 0.6).box(Vector3(0.008, 0.032, 0.13), Vector3(-0.03, 0.075, -0.09), 0.002)
	for k in 4:
		var z := -0.135 + k * 0.03
		m.paint(SHELL_RED, 0.0).cyl(0.0105, 0.05, Vector3(-0.044, 0.075, z), "y", 10, 0.002)
		m.paint(BRASS, 0.9).cyl(0.011, 0.014, Vector3(-0.044, 0.1, z), "y", 10, 0.002)
	# --- the pump (moves)
	var p := Mk.new("desk")
	p.paint(WOOD, 0.0).spin([Vector2(0, -0.09), Vector2(0.024, -0.09), Vector2(0.03, -0.082), Vector2(0.03, 0.082), Vector2(0.024, 0.09), Vector2(0, 0.09)], Vector3.ZERO, "z", 16)
	p.paint(WOOD_D, 0.0)
	for k in 7:
		p.spin([Vector2(0.0, -0.004), Vector2(0.0305, -0.004), Vector2(0.0305, 0.004), Vector2(0.0, 0.004)], Vector3(0, 0, -0.065 + k * 0.022), "z", 16)
	return {"body": m.mesh(), "pump": p.mesh(), "parts": {"pump": Vector3(0, 0.06, -0.37)}}


# ---------------------------------------------------------- Kinetic Tether
static func _tether() -> Dictionary:
	var m := Mk.new("armor")
	m.wear = 0.35
	var shell := Color(0.4, 0.43, 0.47)
	# pistol grip
	m.tex("gunmetal").paint(POLY, 0.1).extrude([
		Vector2(-0.01, 0.05), Vector2(0.04, 0.05), Vector2(0.036, 0.02), Vector2(0.05, -0.07),
		Vector2(0.044, -0.082), Vector2(0.002, -0.082), Vector2(-0.012, -0.07), Vector2(-0.022, 0.01)], -0.017, 0.017, 0.004)
	m.paint(POLY, 0.1).tube([Vector3(0, 0.014, -0.022), Vector3(0, 0.0, -0.034), Vector3(0, -0.002, -0.056), Vector3(0, 0.012, -0.07), Vector3(0, 0.05, -0.072)], 0.0045, 6)
	# main housing: a long armoured body, wider at the back
	m.tex("armor").paint(shell, 0.45).extrude([
		Vector2(-0.2, 0.05), Vector2(0.09, 0.05), Vector2(0.11, 0.08), Vector2(0.1, 0.13),
		Vector2(-0.06, 0.14), Vector2(-0.16, 0.125), Vector2(-0.2, 0.1)], -0.04, 0.04, 0.008)
	# a darker spine and side vents
	m.tex("gunmetal").paint(DARK, 0.6).extrude([
		Vector2(-0.12, 0.135), Vector2(0.08, 0.128), Vector2(0.085, 0.15), Vector2(-0.1, 0.158)], -0.022, 0.022, 0.004)
	m.paint(Color(0.05, 0.05, 0.055), 0.2)
	for k in 4:
		for sx in [-1.0, 1.0]:
			m.box(Vector3(0.004, 0.036, 0.008), Vector3(sx * 0.04, 0.095, 0.0 + k * 0.02), 0.001)
	# power cell in a cradle on the left side
	m.paint(STEEL, 0.8).cyl(0.018, 0.12, Vector3(-0.05, 0.085, -0.02), "z", 12, 0.003)
	_glow(m, TEAL).cyl(0.0185, 0.07, Vector3(-0.05, 0.085, -0.02), "z", 12, 0.001)
	m.tex("gunmetal")
	# emitter: a stepped barrel with prongs and three coil rings
	m.paint(DARK, 0.6).spin([Vector2(0, 0.0), Vector2(0.034, 0.0), Vector2(0.038, 0.006), Vector2(0.038, 0.05),
		Vector2(0.03, 0.06), Vector2(0.026, 0.13), Vector2(0.02, 0.14), Vector2(0, 0.14)], Vector3(0, 0.095, -0.2), "z", 18)
	for k in 3:
		var z := -0.24 - k * 0.04
		m.paint(STEEL, 0.85).spin([Vector2(0.026, -0.008), Vector2(0.046, -0.008), Vector2(0.05, -0.004), Vector2(0.05, 0.004), Vector2(0.046, 0.008), Vector2(0.026, 0.008)], Vector3(0, 0.095, z), "z", 18)
		_glow(m, TEAL).spin([Vector2(0.0501, -0.003), Vector2(0.0525, -0.003), Vector2(0.0525, 0.003), Vector2(0.0501, 0.003)], Vector3(0, 0.095, z), "z", 18)
		m.tex("gunmetal")
	m.paint(STEEL * 0.8, 0.85)
	for k in 3:
		var a := TAU * k / 3.0 + PI * 0.5
		var o := Vector3(cos(a) * 0.04, 0.095 + sin(a) * 0.04, 0)
		m.at(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), o - Vector3(0, 0, 0))).box(Vector3(0.008, 0.008, 0.075), Vector3(0, 0, -0.3), 0.002)
		m.at(Transform3D())
	_glow(m, Color(0.6, 1.2, 1.1)).spin([Vector2(0, -0.014), Vector2(0.01, -0.01), Vector2(0.014, 0), Vector2(0.01, 0.01), Vector2(0, 0.014)], Vector3(0, 0.095, -0.345), "z", 12)
	# support handle on the left
	m.tex("gunmetal").paint(POLY, 0.1).extrude([Vector2(-0.17, 0.06), Vector2(-0.13, 0.06), Vector2(-0.135, -0.03), Vector2(-0.165, -0.03)], -0.075, -0.045, 0.004)
	m.paint(DARK, 0.5).box(Vector3(0.03, 0.02, 0.05), Vector3(-0.055, 0.07, -0.15), 0.003)
	# status strip
	_glow(m, Color(0.4, 1.1, 0.95)).box(Vector3(0.003, 0.012, 0.1), Vector3(0.041, 0.1, -0.06), 0.001)
	return {"body": m.mesh(), "parts": {}}


# -------------------------------------------------------------- Arc Cutter
static func _cutter() -> Dictionary:
	var m := Mk.new("armor")
	var orange := Color(0.85, 0.42, 0.1)
	m.tex("gunmetal").paint(POLY, 0.1).extrude([
		Vector2(-0.02, 0.05), Vector2(0.04, 0.05), Vector2(0.036, 0.02), Vector2(0.05, -0.07),
		Vector2(0.044, -0.082), Vector2(0.002, -0.082), Vector2(-0.012, -0.07), Vector2(-0.022, 0.01)], -0.018, 0.018, 0.004)
	m.paint(POLY, 0.1).tube([Vector3(0, 0.014, -0.022), Vector3(0, -0.002, -0.04), Vector3(0, 0.01, -0.07), Vector3(0, 0.05, -0.075)], 0.005, 6)
	# orange torch body with a carry handle
	m.tex("armor").paint(orange, 0.2).extrude([
		Vector2(-0.22, 0.05), Vector2(0.08, 0.05), Vector2(0.1, 0.075), Vector2(0.09, 0.12),
		Vector2(-0.18, 0.12), Vector2(-0.22, 0.095)], -0.042, 0.042, 0.009)
	m.paint(Color(0.12, 0.12, 0.12), 0.1).extrude([
		Vector2(-0.12, 0.12), Vector2(-0.1, 0.12), Vector2(-0.09, 0.16), Vector2(0.03, 0.16), Vector2(0.04, 0.12),
		Vector2(0.06, 0.12), Vector2(0.05, 0.175), Vector2(-0.11, 0.175)], -0.012, 0.012, 0.003)
	# hazard stripe band
	m.paint(Color(0.9, 0.75, 0.1), 0.1).box(Vector3(0.086, 0.012, 0.03), Vector3(0, 0.07, -0.16), 0.002)
	# gas bottle on the side
	m.paint(Color(0.22, 0.42, 0.26), 0.3).spin([Vector2(0, -0.08), Vector2(0.026, -0.08), Vector2(0.03, -0.07), Vector2(0.03, 0.06), Vector2(0.02, 0.08), Vector2(0.008, 0.086), Vector2(0, 0.086)], Vector3(-0.07, 0.085, -0.02), "z", 14)
	m.paint(BRASS, 0.9).cyl(0.009, 0.022, Vector3(-0.07, 0.085, -0.115), "z", 10, 0.002)
	m.paint(Color(0.08, 0.08, 0.08), 0.1).tube([Vector3(-0.07, 0.085, -0.125), Vector3(-0.07, 0.07, -0.16), Vector3(-0.04, 0.07, -0.21), Vector3(0, 0.085, -0.23)], 0.005, 6)
	# nozzle: stepped copper tip
	m.paint(STEEL, 0.85).spin([Vector2(0, 0.0), Vector2(0.026, 0.0), Vector2(0.026, 0.05), Vector2(0.016, 0.07), Vector2(0.014, 0.14), Vector2(0, 0.14)], Vector3(0, 0.085, -0.22), "z", 14)
	m.paint(Color(0.75, 0.42, 0.22), 0.9).spin([Vector2(0, 0.0), Vector2(0.014, 0.0), Vector2(0.01, 0.04), Vector2(0.006, 0.045), Vector2(0, 0.045)], Vector3(0, 0.085, -0.36), "z", 12)
	_glow(m, Color(1.2, 0.6, 0.25)).cyl(0.0045, 0.006, Vector3(0, 0.085, -0.406), "z", 8, 0.001)
	_glow(m, Color(1.0, 0.75, 0.2)).box(Vector3(0.003, 0.012, 0.06), Vector3(0.043, 0.1, -0.05), 0.001)
	return {"body": m.mesh(), "parts": {}}


# ------------------------------------------------------- Remote Detonator
static func _detonator() -> Dictionary:
	var m := Mk.new("armor")
	var olive := Color(0.3, 0.33, 0.27)
	# handset body with a rounded top and a grip waist
	m.paint(olive, 0.2).extrude([
		Vector2(-0.04, -0.07), Vector2(0.03, -0.07), Vector2(0.026, 0.02), Vector2(0.032, 0.1),
		Vector2(0.024, 0.118), Vector2(-0.034, 0.118), Vector2(-0.042, 0.1), Vector2(-0.036, 0.02)], -0.026, 0.026, 0.008)
	m.tex("fabric").paint(Color(0.1, 0.1, 0.1), 0.0)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.004, 0.07, 0.05), Vector3(sx * 0.026, -0.03, -0.005), 0.002)
	m.tex("armor")
	# screen bezel, the arm switch guard and button, the antenna
	m.paint(Color(0.08, 0.09, 0.08), 0.2).box(Vector3(0.042, 0.038, 0.006), Vector3(0, 0.07, -0.04), 0.002)
	_glow(m, Color(0.4, 1.0, 0.5)).box(Vector3(0.034, 0.028, 0.002), Vector3(0, 0.07, -0.0435), 0.0005)
	m.tex("armor").paint(Color(0.85, 0.7, 0.1), 0.2).extrude([Vector2(-0.03, 0.118), Vector2(0.0, 0.118), Vector2(0.0, 0.13), Vector2(-0.03, 0.13)], -0.016, 0.016, 0.002)
	_glow(m, Color(1.2, 0.15, 0.1)).cyl(0.009, 0.014, Vector3(0, 0.128, -0.015), "y", 12, 0.002)
	m.tex("gunmetal").paint(BLUED, 0.7).cyl(0.007, 0.03, Vector3(0.016, 0.13, 0.012), "y", 10, 0.002)
	m.paint(Color(0.08, 0.08, 0.08), 0.5).tube([Vector3(0.016, 0.14, 0.012), Vector3(0.016, 0.26, 0.012)], 0.003, 6)
	_glow(m, Color(1.0, 0.8, 0.2)).spin([Vector2(0, -0.007), Vector2(0.007, 0), Vector2(0, 0.007)], Vector3(0.016, 0.265, 0.012), "y", 10)
	return {"body": m.mesh(), "parts": {}}
