class_name PropModels
extends RefCounted
## Physics props and pickups, modelled with Mk. Each prop model is centred
## on its body origin and matches its collision shape (Prop.KINDS).

static var _cache := {}


static func has(kind: String) -> bool:
	return kind in ["crate", "barrel", "cardboard", "block", "pipe", "plate", "charge", "cell", "cabinet", "desk", "chair", "shield", "can"]


static func build(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		var m: Mk
		match kind:
			"crate": m = _crate()
			"barrel": m = _barrel()
			"cardboard": m = _cardboard()
			"block": m = _block()
			"pipe": m = _pipe()
			"plate": m = _plate()
			"charge": m = _charge()
			"cell": m = _cell()
			"cabinet": m = _cabinet()
			"desk": m = _desk()
			"chair": m = _chair()
			"shield": m = _shield()
			"can": m = _can()
			# pickups
			"health": m = _medkit(false)
			"medcase": m = _medkit(true)
			"armor": m = _battery()
			"ammo": m = _ammo()
			"grenade": m = _grenades()
			"gene": m = _vial()
		_cache[kind] = m.mesh() if m else null
	return _cache[kind]


# ------------------------------------------------------------------ props
static func _crate() -> Mk:
	var m := Mk.new("planks")
	m.uvs = 1.6
	var h := 0.55
	var wood := Color(0.62, 0.45, 0.26)
	var frame := Color(0.45, 0.31, 0.17)
	# panels, set in a little
	m.paint(wood, 0.0).box(Vector3(1.04, 1.04, 1.04), Vector3.ZERO, 0.01)
	# battens along all twelve edges
	m.paint(frame, 0.0)
	var t := 0.1
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			m.box(Vector3(1.1, t, t), Vector3(0, a * (h - t * 0.5), b * (h - t * 0.5)), 0.012)
			m.box(Vector3(t, 1.1 - 2 * t, t), Vector3(a * (h - t * 0.5), 0, b * (h - t * 0.5)), 0.012)
			m.box(Vector3(t, t, 1.1 - 2 * t), Vector3(a * (h - t * 0.5), b * (h - t * 0.5), 0), 0.012)
	# a diagonal brace on each side face
	for side in 4:
		var ang := side * PI * 0.5
		var bas := Basis(Vector3.UP, ang)
		m.at(Transform3D(bas * Basis(Vector3.BACK, PI * 0.25), bas * Vector3(0, 0, h - 0.035)))
		m.box(Vector3(1.12, 0.09, 0.035), Vector3.ZERO, 0.01)
	m.at(Transform3D())
	# stencilled band (paint) and corner nails
	m.tex("gunmetal").paint(Color(0.12, 0.12, 0.12), 0.6)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			for c in [-1.0, 1.0]:
				m.box(Vector3(0.02, 0.02, 0.02), Vector3(a * 0.5, b * 0.5, c * 0.555), 0.004)
	return m


static func _barrel() -> Mk:
	var m := Mk.new("rust")
	m.uvs = 2.0
	var red := Color(0.55, 0.1, 0.06)
	var r := 0.4
	var hh := 0.575
	# drum: chimes top and bottom, two rolling hoops, slightly bulged body
	m.paint(red, 0.45).lathe([Vector2(0, -hh), Vector2(r - 0.03, -hh), Vector2(r - 0.01, -hh + 0.01), Vector2(r, -hh + 0.04),
		Vector2(r - 0.015, -hh + 0.06), Vector2(r - 0.01, -0.36), Vector2(r + 0.012, -0.345), Vector2(r + 0.012, -0.315), Vector2(r - 0.008, -0.3),
		Vector2(r - 0.004, 0.0), Vector2(r - 0.008, 0.3), Vector2(r + 0.012, 0.315), Vector2(r + 0.012, 0.345), Vector2(r - 0.01, 0.36),
		Vector2(r - 0.015, hh - 0.06), Vector2(r, hh - 0.04), Vector2(r - 0.01, hh - 0.01), Vector2(r - 0.03, hh),
		Vector2(r - 0.04, hh - 0.025), Vector2(0, hh - 0.025)], 20)
	# hazard band: a yellow stripe with a black edge
	m.paint(Color(0.85, 0.66, 0.08), 0.2).lathe([Vector2(r - 0.004, -0.1), Vector2(r + 0.002, -0.1), Vector2(r + 0.002, 0.1), Vector2(r - 0.004, 0.1)], 20)
	m.paint(Color(0.05, 0.05, 0.05), 0.2).lathe([Vector2(r - 0.003, -0.12), Vector2(r + 0.003, -0.12), Vector2(r + 0.003, -0.1), Vector2(r - 0.003, -0.1)], 20)
	m.lathe([Vector2(r - 0.003, 0.1), Vector2(r + 0.003, 0.1), Vector2(r + 0.003, 0.12), Vector2(r - 0.003, 0.12)], 20)
	# bungs in the lid
	m.tex("gunmetal").paint(Color(0.4, 0.4, 0.42), 0.8)
	m.cyl(0.045, 0.025, Vector3(0.2, hh - 0.015, 0), "y", 12, 0.005)
	m.cyl(0.03, 0.02, Vector3(-0.22, hh - 0.018, 0.06), "y", 10, 0.004)
	return m


static func _cardboard() -> Mk:
	var m := Mk.new("fabric")
	m.uvs = 3.0
	var card := Color(0.6, 0.44, 0.27)
	m.paint(card, 0.0).box(Vector3(0.55, 0.42, 0.5), Vector3.ZERO, 0.012)
	# the seam between the top flaps and packing tape over it
	m.paint(card * 0.55, 0.0).box(Vector3(0.556, 0.006, 0.008), Vector3(0, 0.211, 0), 0.001)
	m.paint(Color(0.72, 0.6, 0.38), 0.15).box(Vector3(0.6, 0.004, 0.08), Vector3(0, 0.212, 0), 0.001)
	m.box(Vector3(0.004, 0.14, 0.08), Vector3(0.277, 0.14, 0), 0.001)
	m.box(Vector3(0.004, 0.14, 0.08), Vector3(-0.277, 0.14, 0), 0.001)
	# a printed label
	m.paint(Color(0.85, 0.83, 0.76), 0.0).box(Vector3(0.18, 0.1, 0.004), Vector3(-0.1, 0.0, -0.251), 0.001)
	m.paint(Color(0.2, 0.2, 0.2), 0.0).box(Vector3(0.12, 0.012, 0.004), Vector3(-0.1, 0.02, -0.253), 0.0005)
	m.box(Vector3(0.08, 0.012, 0.004), Vector3(-0.12, -0.01, -0.253), 0.0005)
	return m


static func _block() -> Mk:
	# a cinder block: two long walls, three webs, two hollow cores
	var m := Mk.new("concrete")
	m.uvs = 4.0
	var c := Color(0.62, 0.61, 0.58)
	m.paint(c, 0.0)
	for s in [-1.0, 1.0]:
		m.box(Vector3(0.4, 0.2, 0.034), Vector3(0, 0, s * 0.083), 0.006)
	for x in [-0.183, 0.0, 0.183]:
		m.box(Vector3(0.034, 0.2, 0.135), Vector3(x, 0, 0), 0.004)
	return m


static func _pipe() -> Mk:
	# a length of steel pipe, threaded at one end, a flange at the other
	var m := Mk.new("gunmetal")
	m.uvs = 3.0
	var r := 0.05
	m.paint(Color(0.48, 0.44, 0.38), 0.75)
	var p := [Vector2(0, -0.9), Vector2(r * 1.7, -0.9), Vector2(r * 1.7, -0.875), Vector2(r * 1.15, -0.86),
		Vector2(r, -0.84), Vector2(r, 0.82)]
	for k in 6:
		p.append(Vector2(r * 0.96, 0.83 + k * 0.012))
		p.append(Vector2(r * 1.02, 0.836 + k * 0.012))
	p.append(Vector2(r * 0.96, 0.9))
	p.append(Vector2(r * 0.6, 0.9))
	p.append(Vector2(r * 0.6, 0.87))
	p.append(Vector2(0, 0.87))
	m.spin(p, Vector3.ZERO, "z", 12)
	m.paint(Color(0.35, 0.32, 0.28), 0.7)
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		m.cyl(0.009, 0.03, Vector3(cos(a) * r * 1.4, sin(a) * r * 1.4, 0.89), "z", 6, 0.002)
	return m


static func _plate() -> Mk:
	# a Hunter armour plate: curved slab, raised rim, mag-lock studs
	var m := Mk.new("armor")
	var dark := Color(0.18, 0.18, 0.2)
	m.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	m.paint(dark, 0.7).extrude([Vector2(-0.25, -0.13), Vector2(-0.2, -0.21), Vector2(0.2, -0.21), Vector2(0.25, -0.13),
		Vector2(0.25, 0.15), Vector2(0.2, 0.21), Vector2(-0.2, 0.21), Vector2(-0.25, 0.15)], -0.04, 0.02, 0.012)
	m.paint(Color(0.3, 0.3, 0.33), 0.8).extrude([Vector2(-0.18, -0.15), Vector2(0.18, -0.15), Vector2(0.2, -0.1),
		Vector2(0.2, 0.12), Vector2(0.17, 0.16), Vector2(-0.17, 0.16), Vector2(-0.2, 0.12), Vector2(-0.2, -0.1)], 0.02, 0.04, 0.008)
	m.at(Transform3D())
	m.paint(Color(0.7, 0.55, 0.2), 0.9)
	for sx in [-0.17, 0.17]:
		for sy in [-0.17, 0.17]:
			m.cyl(0.018, 0.012, Vector3(sx, sy, 0.041), "z", 10, 0.003)
	return m


static func _charge() -> Mk:
	# two bricks of putty explosive taped together, a detonator box, wires
	var m := Mk.new("fabric")
	m.paint(Color(0.48, 0.46, 0.3), 0.0)
	m.box(Vector3(0.36, 0.12, 0.13), Vector3(0, -0.06, 0), 0.02)
	m.box(Vector3(0.36, 0.12, 0.13), Vector3(0, 0.065, 0), 0.02)
	m.paint(Color(0.1, 0.1, 0.1), 0.0)
	for x in [-0.12, 0.12]:
		m.box(Vector3(0.05, 0.26, 0.142), Vector3(x, 0, 0), 0.006)
	m.tex("gunmetal").paint(Color(0.22, 0.23, 0.24), 0.6).box(Vector3(0.12, 0.05, 0.08), Vector3(0, 0.15, 0), 0.006)
	m.paint(Color(0.7, 0.1, 0.08), 0.1).tube([Vector3(-0.04, 0.15, 0.04), Vector3(-0.08, 0.14, 0.075), Vector3(-0.15, 0.1, 0.07)], 0.006, 6)
	m.paint(Color(0.1, 0.3, 0.75), 0.1).tube([Vector3(0.0, 0.15, 0.04), Vector3(0.04, 0.13, 0.08), Vector3(0.14, 0.08, 0.07)], 0.006, 6)
	return m


static func _cell() -> Mk:
	# a power cell: steel canister, end caps, glowing core window, terminals
	var m := Mk.new("gunmetal")
	m.paint(Color(0.55, 0.57, 0.6), 0.8).lathe([Vector2(0, -0.31), Vector2(0.13, -0.31), Vector2(0.15, -0.29), Vector2(0.15, -0.22),
		Vector2(0.11, -0.2), Vector2(0.11, 0.2), Vector2(0.15, 0.22), Vector2(0.15, 0.29), Vector2(0.13, 0.31), Vector2(0, 0.31)], 12)
	m.paint(Color(0.15, 0.16, 0.17), 0.6)
	for k in 6:
		var a := TAU * k / 6.0
		m.at(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)).box(Vector3(0.03, 0.4, 0.03), Vector3(0.14, 0, 0), 0.006)
	m.at(Transform3D())
	m.tex("glow").paint(Color(0.35, 1.0, 0.7), 0.0).cyl(0.124, 0.38, Vector3.ZERO, "y", 12, 0.002)
	m.tex("gunmetal").paint(Color(0.75, 0.55, 0.3), 0.9)
	for x in [-0.06, 0.06]:
		m.cyl(0.025, 0.05, Vector3(x, 0.33, 0), "y", 8, 0.004)
	return m


static func _cabinet() -> Mk:
	# a steel filing cabinet: three drawers with label holders and handles
	var m := Mk.new("metal")
	var grey := Color(0.46, 0.49, 0.47)
	m.paint(grey, 0.5).box(Vector3(0.5, 1.3, 0.6), Vector3.ZERO, 0.012)
	m.paint(Color(0.18, 0.19, 0.19), 0.4).box(Vector3(0.46, 0.04, 0.58), Vector3(0, -0.63, 0.0), 0.004)
	for k in 3:
		var y := 0.38 - k * 0.4
		m.paint(grey * 1.08, 0.5).box(Vector3(0.44, 0.36, 0.02), Vector3(0, y, -0.305), 0.006)
		m.paint(Color(0.7, 0.71, 0.72), 0.85).box(Vector3(0.18, 0.035, 0.03), Vector3(0, y - 0.02, -0.325), 0.008)
		m.box(Vector3(0.08, 0.045, 0.006), Vector3(0, y + 0.1, -0.317), 0.002)
		m.paint(Color(0.88, 0.86, 0.78), 0.0).box(Vector3(0.068, 0.033, 0.004), Vector3(0, y + 0.1, -0.32), 0.001)
	return m


static func _desk() -> Mk:
	# matches the "desk" collision parts (centred on their bounds)
	var m := Mk.new("desk")
	m.uvs = 1.5
	var oy := -0.375
	var wood := Color(0.52, 0.36, 0.22)
	m.paint(wood, 0.0).box(Vector3(1.4, 0.06, 0.7), Vector3(0, 0.72 + oy, 0), 0.012)
	m.paint(wood * 0.8, 0.0).box(Vector3(1.4, 0.03, 0.04), Vector3(0, 0.69 + oy, -0.33), 0.006)
	m.tex("metal").paint(Color(0.3, 0.31, 0.32), 0.4)
	m.box(Vector3(0.06, 0.69, 0.66), Vector3(-0.65, 0.345 + oy, 0), 0.008)
	m.box(Vector3(1.24, 0.4, 0.04), Vector3(0, 0.5 + oy, 0.3), 0.006)
	# a drawer pedestal on the right
	m.paint(Color(0.34, 0.35, 0.36), 0.4).box(Vector3(0.4, 0.69, 0.62), Vector3(0.45, 0.345 + oy, 0), 0.008)
	for k in 3:
		var y := 0.58 - k * 0.22 + oy
		m.paint(Color(0.38, 0.39, 0.4), 0.4).box(Vector3(0.37, 0.2, 0.02), Vector3(0.45, y, -0.31), 0.004)
		m.paint(Color(0.7, 0.7, 0.72), 0.85).box(Vector3(0.12, 0.022, 0.024), Vector3(0.45, y + 0.04, -0.325), 0.006)
	return m


static func _chair() -> Mk:
	# an office chair: seat cushion, backrest, gas lift, five-star base
	var m := Mk.new("fabric")
	var oy := -0.395
	var fab := Color(0.22, 0.25, 0.32)
	m.paint(fab, 0.0).box(Vector3(0.46, 0.08, 0.46), Vector3(0, 0.46 + oy, 0), 0.03)
	m.box(Vector3(0.44, 0.46, 0.07), Vector3(0, 0.76 + oy, 0.21), 0.03)
	m.tex("gunmetal").paint(Color(0.12, 0.12, 0.13), 0.3)
	m.box(Vector3(0.06, 0.25, 0.03), Vector3(0, 0.52 + oy, 0.235), 0.008)
	m.box(Vector3(0.2, 0.03, 0.2), Vector3(0, 0.41 + oy, 0), 0.006)
	m.paint(Color(0.55, 0.56, 0.58), 0.85).cyl(0.022, 0.26, Vector3(0, 0.27 + oy, 0), "y", 10, 0.003)
	m.paint(Color(0.12, 0.12, 0.13), 0.3).cyl(0.035, 0.1, Vector3(0, 0.12 + oy, 0), "y", 10, 0.006)
	for k in 5:
		var a := TAU * k / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		m.tube([Vector3(0, 0.07 + oy, 0), d * 0.24 + Vector3(0, 0.05 + oy, 0)], 0.018, 6)
		m.cyl(0.026, 0.03, d * 0.24 + Vector3(0, 0.022 + oy, 0), "x", 8, 0.004)
	return m


static func _shield() -> Mk:
	# a Warden riot shield: curved-edged slab, a viewport, a rim
	var m := Mk.new("metal")
	m.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	m.paint(Color(0.55, 0.58, 0.64), 0.6).extrude([Vector2(-0.39, -0.6), Vector2(0.39, -0.6), Vector2(0.39, 0.5),
		Vector2(0.3, 0.6), Vector2(-0.3, 0.6), Vector2(-0.39, 0.5)], -0.035, 0.035, 0.015)
	m.at(Transform3D())
	m.paint(Color(0.05, 0.07, 0.09), 0.9).box(Vector3(0.44, 0.13, 0.01), Vector3(0, 0.34, -0.036), 0.004)
	m.paint(Color(0.85, 0.8, 0.2), 0.2).box(Vector3(0.6, 0.06, 0.006), Vector3(0, -0.2, -0.036), 0.002)
	m.paint(Color(0.2, 0.2, 0.22), 0.5).box(Vector3(0.12, 0.04, 0.06), Vector3(0, 0.0, 0.06), 0.008)
	return m


static func _can() -> Mk:
	# a paint tin: rolled rims and a wire bail (the label is the paint colour,
	# added by Prop)
	var m := Mk.new("gunmetal")
	var r := 0.12
	m.paint(Color(0.62, 0.63, 0.65), 0.85).lathe([Vector2(0, -0.13), Vector2(r - 0.006, -0.13), Vector2(r + 0.004, -0.124),
		Vector2(r + 0.004, -0.114), Vector2(r, -0.11), Vector2(r, 0.11), Vector2(r + 0.004, 0.114), Vector2(r + 0.004, 0.126),
		Vector2(r - 0.008, 0.13), Vector2(r - 0.012, 0.122), Vector2(0, 0.122)], 16)
	m.paint(Color(0.35, 0.35, 0.36), 0.8).tube([Vector3(-r - 0.004, 0.05, 0), Vector3(-r * 0.8, 0.2, 0), Vector3(0, 0.26, 0), Vector3(r * 0.8, 0.2, 0), Vector3(r + 0.004, 0.05, 0)], 0.004, 5)
	return m


# ---------------------------------------------------------------- pickups
static func _medkit(big: bool) -> Mk:
	var m := Mk.new("armor")
	var s := Vector3(0.46, 0.3, 0.2) if big else Vector3(0.5, 0.26, 0.32)
	var white := Color(0.85, 0.86, 0.84)
	m.paint(white, 0.1).box(s, Vector3.ZERO, 0.03)
	m.paint(Color(0.3, 0.3, 0.32), 0.4).box(Vector3(s.x + 0.006, 0.02, s.z + 0.006), Vector3(0, s.y * 0.15, 0), 0.004)
	var face := Vector3(0, s.y * 0.5 + 0.002, 0) if not big else Vector3(0, 0, -s.z * 0.5 - 0.002)
	var red := Color(0.8, 0.1, 0.08)
	m.paint(red, 0.0)
	if big:
		m.box(Vector3(0.18, 0.05, 0.006), face, 0.002)
		m.box(Vector3(0.05, 0.18, 0.006), face, 0.002)
	else:
		m.box(Vector3(0.18, 0.006, 0.05), face, 0.002)
		m.box(Vector3(0.05, 0.006, 0.18), face, 0.002)
	m.paint(Color(0.25, 0.25, 0.27), 0.5)
	var top := s.y * 0.5
	m.tube([Vector3(-0.07, top, 0), Vector3(-0.06, top + 0.04, 0), Vector3(0.06, top + 0.04, 0), Vector3(0.07, top, 0)], 0.01, 6)
	for x in [-s.x * 0.32, s.x * 0.32]:
		m.box(Vector3(0.04, 0.05, 0.015), Vector3(x, s.y * 0.15, -s.z * 0.5 - 0.006), 0.004)
	return m


static func _battery() -> Mk:
	# a suit battery: a stubby canister with a glowing charge window
	var m := Mk.new("gunmetal")
	m.paint(Color(0.22, 0.25, 0.28), 0.7).lathe([Vector2(0, -0.23), Vector2(0.1, -0.23), Vector2(0.12, -0.21), Vector2(0.12, -0.12),
		Vector2(0.1, -0.1), Vector2(0.1, 0.1), Vector2(0.12, 0.12), Vector2(0.12, 0.21), Vector2(0.1, 0.23), Vector2(0, 0.23)], 14)
	m.tex("glow").paint(Color(0.3, 0.8, 1.0), 0.0).cyl(0.104, 0.18, Vector3.ZERO, "y", 14, 0.002)
	m.tex("gunmetal").paint(Color(0.6, 0.6, 0.62), 0.85).cyl(0.05, 0.05, Vector3(0, 0.25, 0), "y", 10, 0.008)
	return m


static func _ammo() -> Mk:
	# an olive ammo can with a hinged lid, latch and folding handle
	var m := Mk.new("armor")
	var olive := Color(0.3, 0.34, 0.2)
	m.paint(olive, 0.3).box(Vector3(0.42, 0.22, 0.24), Vector3(0, -0.01, 0), 0.012)
	m.paint(olive * 1.1, 0.3).box(Vector3(0.44, 0.045, 0.26), Vector3(0, 0.115, 0), 0.01)
	m.paint(Color(0.85, 0.7, 0.2), 0.1).box(Vector3(0.18, 0.04, 0.004), Vector3(0, 0.03, -0.121), 0.001)
	m.paint(Color(0.15, 0.16, 0.12), 0.5).tube([Vector3(-0.08, 0.14, 0), Vector3(-0.07, 0.16, 0), Vector3(0.07, 0.16, 0), Vector3(0.08, 0.14, 0)], 0.009, 6)
	m.box(Vector3(0.03, 0.08, 0.02), Vector3(0.222, 0.07, 0), 0.004)
	return m


static func _grenades() -> Mk:
	var m := Mk.new("armor")
	for gx in [-0.1, 0.1]:
		m.paint(Color(0.28, 0.33, 0.2), 0.3).lathe([Vector2(0, -0.1), Vector2(0.05, -0.095), Vector2(0.082, -0.06), Vector2(0.09, 0.0),
			Vector2(0.082, 0.06), Vector2(0.05, 0.09), Vector2(0.03, 0.1), Vector2(0, 0.1)], 14, 0.0, TAU, Vector3(gx, 0, 0))
		m.tex("gunmetal").paint(Color(0.5, 0.5, 0.52), 0.85).cyl(0.03, 0.04, Vector3(gx, 0.115, 0), "y", 10, 0.004)
		m.extrude([Vector2(-0.02, 0.13), Vector2(0.01, 0.13), Vector2(0.03, 0.08), Vector2(0.02, 0.06), Vector2(0.0, 0.11)], gx - 0.012, gx + 0.012, 0.003)
		m.paint(Color(0.7, 0.68, 0.6), 0.9).tube([Vector3(gx + 0.03, 0.12, -0.03), Vector3(gx + 0.05, 0.13, -0.05), Vector3(gx + 0.03, 0.14, -0.07), Vector3(gx + 0.01, 0.13, -0.05), Vector3(gx + 0.03, 0.12, -0.03)], 0.004, 5, false)
		m.tex("armor")
	return m


static func _vial() -> Mk:
	# a gene vial: steel caps around a glowing core
	var m := Mk.new("gunmetal")
	m.paint(Color(0.6, 0.62, 0.64), 0.85)
	m.cyl(0.07, 0.05, Vector3(0, 0.15, 0), "y", 12, 0.01)
	m.cyl(0.07, 0.05, Vector3(0, -0.15, 0), "y", 12, 0.01)
	for k in 3:
		var a := TAU * k / 3.0
		m.cyl(0.008, 0.26, Vector3(cos(a) * 0.06, 0, sin(a) * 0.06), "y", 6, 0.002)
	m.tex("glow").paint(Color(0.4, 1.0, 0.7), 0.0).cyl(0.045, 0.25, Vector3.ZERO, "y", 12, 0.01)
	return m
