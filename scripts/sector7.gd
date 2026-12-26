class_name Sector7
extends RefCounted
## "Sector 7 Intake": a hand-built slice at human scale. The grid only gives
## the rooms their floor, walls and ceiling; everything that makes them read
## as real places (ducts, pipe runs, the guard booth, consoles, the
## observation window, the test apparatus, light fixtures) is detail brushes
## placed in metres (see Level._build_detail).
##
## Route: decontamination airlock -> security checkpoint (guard booth, scanner
## gate) -> service corridor under ducts -> stairwell down -> control room
## over the test chamber -> cramped maintenance passage down to the chamber
## floor (the fight) -> exit lift.

const C := 2.5
static var D: Array = []
static var LT: Array = []
static var SG: Array = []

const W := 37
const H := 25

# floor heights (metres)
const CTRL := -3.0
const PIT := -7.5


static func def() -> Dictionary:
	D = []
	LT = []
	SG = []
	var m := _map()
	_airlock()
	_checkpoint()
	_corridor()
	_stairs()
	_control()
	_passage()
	_chamber()
	_exit()
	return {
		"title": "SECTOR 7 INTAKE",
		"subtitle": "PROLOGUE  -  THE WAY IN",
		"menu_name": "PROLOGUE:  SECTOR 7 INTAKE",
		"blurb": "A hand-built slice: airlock, checkpoint, service corridor, control room over the test chamber.",
		"objective": "OBJECTIVE: REACH THE CHAMBER LIFT",
		"start_yaw": 0.0,
		"sky": [Color(0.36, 0.52, 0.74), Color(0.7, 0.76, 0.82), 0.5],
		"sandbox": false,
		"no_openings": true,
		"no_pillars": true,
		"map": m,
		"heights": [
			[19, 2, 20, 7, CTRL, "concrete"], [21, 3, 21, 3, CTRL],
			[22, 2, 29, 5, CTRL, "metal"], [30, 3, 34, 5, CTRL, "rust"],
			[34, 6, 34, 14, PIT, "rust"], [33, 14, 33, 14, PIT],
			[22, 6, 32, 19, PIT, "metal"], [27, 20, 27, 22, PIT],
		],
		"tall": [
			[9, 15, 20, 15, 3.4], [20, 9, 20, 14, 3.4], [19, 2, 20, 7, 6.0],
			[30, 3, 34, 5, 2.6], [34, 6, 34, 10, 7.4], [34, 11, 34, 14, 2.7], [33, 14, 33, 14, 2.7],
			[22, 6, 32, 19, 10.0], [1, 13, 7, 17, 3.2],
		],
		"floors": [
			[2, 19, 3, 21, "grate"], [1, 13, 7, 17, "tile"], [9, 15, 20, 15, "tile"], [20, 8, 20, 14, "tile"],
			[22, 2, 29, 5, "tile"], [30, 3, 34, 14, "grate"], [33, 14, 33, 14, "grate"],
			[22, 6, 32, 19, "concrete"], [27, 20, 27, 22, "grate"],
		],
		# where detail brushes stand in the way: the barrier rail, the apparatus
		"nav_block": [[4, 16, 5, 17], [26, 12, 28, 14]],
		"structures": [
			{"t": "ramp", "r": [19, 4, 20, 7], "up": "s", "h0": 0.0, "h1": 3.0, "tex": "concrete", "steps": true},
			{"t": "ramp", "r": [34, 6, 34, 10], "up": "n", "h0": 0.0, "h1": 4.5, "tex": "grate", "steps": true},
			{"t": "platform", "r": [22, 6, 22, 13], "h": 4.0, "tex": "grate", "rail": true},
			{"t": "ramp", "r": [22, 14, 22, 17], "up": "n", "h0": 0.0, "h1": 4.0, "tex": "grate", "steps": true},
		],
		"units": [
			["warden", 5.6, 14.0, 0.0], ["warden", 2, 13, 0.0],
			["husk", 14, 15, 0.0], ["warden", 20, 10, 0.0],
			["warden", 24, 3, 0.0], ["warden", 28, 2, 0.0],
			["husk", 34, 12, 0.0],
			["husk", 25, 10, 0.0], ["husk", 30, 12, 0.0], ["husk", 26, 17, 0.0], ["husk", 31, 18, 0.0],
			["warden", 30, 8, 0.0], ["marksman", 22, 9, 4.0],
			["smg", 6.4, 13.6, 0.0], ["ammo", 5.3, 14.5, 0.0], ["health", 3, 21, 0.0],
			["shotgun", 27, 2, 0.0], ["armor", 23, 2, 0.0], ["grenade", 33, 3, 0.0], ["health", 34, 13, 0.0],
			["ammo", 22, 7, 4.0],
		],
		"extra": [
			["crate", Vector2i(24, 12)], ["crate", Vector2i(25, 12)], ["barrel", Vector2i(31, 9)],
			["crate", Vector2i(29, 16)], ["block", Vector2i(24, 18)], ["crate", Vector2i(31, 15)],
			["cabinet", Vector2i(29, 2)],
			["crate", Vector2i(32, 7)],
		],
		"clutter": [],
		"detail": D,
		"lights": LT,
		"signs": SG,
		"light_zones": [
			[1, 13, 7, 21, Color(0.62, 0.7, 0.78)],
			[8, 8, 21, 16, Color(1.0, 0.9, 0.74)],
			[22, 2, 29, 5, Color(0.7, 0.86, 1.0)],
			[30, 3, 35, 15, Color(1.0, 0.52, 0.28)],
			[22, 6, 32, 23, Color(0.8, 0.92, 1.0)],
		],
		"checkpoints": [],
		"spawners": [],
		"stations": [Vector2i(1, 17)],
		"genes": [Vector2i(19, 2), Vector2i(32, 19)],
		"free_helix": false,
	}


# ------------------------------------------------------------------ map ----
static func _map() -> Array:
	var g: Array = []
	for z in H:
		var row: Array = []
		row.resize(W)
		row.fill("#")
		g.append(row)
	# rooms: [x0, z0, x1, z1, wall char]
	var rooms := [
		[2, 19, 3, 21, "M"], [1, 13, 7, 17, "T"], [9, 15, 20, 15, "#"], [20, 9, 20, 14, "#"],
		[19, 2, 20, 7, "#"], [22, 2, 29, 5, "M"], [31, 3, 34, 3, "R"], [34, 4, 34, 14, "R"],
		[22, 6, 32, 19, "M"], [27, 21, 27, 22, "M"],
	]
	for r in rooms:
		for z in range(int(r[1]) - 1, int(r[3]) + 2):
			for x in range(int(r[0]) - 1, int(r[2]) + 2):
				if g[z][x] == "#" or g[z][x] == "M" or g[z][x] == "T" or g[z][x] == "R":
					g[z][x] = r[4]
	for r in rooms:
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				g[z][x] = "."
	# the observation window cells are control-room floor; its ends stay wall
	g[5][22] = "M"
	g[5][29] = "M"
	for c in [[2, 18], [3, 18], [8, 15], [20, 8], [21, 3], [30, 3], [33, 14], [27, 20]]:
		g[c[1]][c[0]] = "D"
	g[22][27] = "X"
	g[21][3] = "P"
	var out: Array = []
	for row in g:
		out.append("".join(PackedStringArray(row)))
	return out


# -------------------------------------------------------------- helpers ----
static func box(p: Vector3, s: Vector3, m := "metal", solid := false, r := Vector3.ZERO) -> void:
	D.append({"t": "box", "p": [p.x, p.y, p.z], "s": [s.x, s.y, s.z], "r": [r.x, r.y, r.z], "m": m, "solid": solid})


static func wedge(p: Vector3, s: Vector3, m := "metal", solid := false, r := Vector3.ZERO) -> void:
	D.append({"t": "wedge", "p": [p.x, p.y, p.z], "s": [s.x, s.y, s.z], "r": [r.x, r.y, r.z], "m": m, "solid": solid})


static func cyl(p: Vector3, d: float, ln: float, m := "metal", axis := "y", solid := false) -> void:
	var r := Vector3.ZERO
	if axis == "x":
		r = Vector3(0, 0, 90)
	elif axis == "z":
		r = Vector3(90, 0, 0)
	D.append({"t": "cyl", "p": [p.x, p.y, p.z], "s": [d, ln, d], "r": [r.x, r.y, r.z], "m": m, "solid": solid})


static func light(p: Vector3, col: Color, r := 9.0) -> void:
	LT.append([p.x, p.y, p.z, col, r])


static func label(p: Vector3, yaw_deg: float, text: String, col: Color, px := 0.0035) -> void:
	SG.append([p, Vector3(sin(deg_to_rad(yaw_deg)), 0, cos(deg_to_rad(yaw_deg))), text, col, px])


## A pipe from a to b (axis-aligned), brackets every 2 m back to the wall.
static func pipe(a: Vector3, b: Vector3, d: float, m := "metal", wall := Vector3.ZERO) -> void:
	var v := b - a
	var ln := v.length()
	var axis := "x" if absf(v.x) > 0.01 else ("z" if absf(v.z) > 0.01 else "y")
	cyl((a + b) * 0.5, d, ln, m, axis)
	var n := int(ln / 2.0)
	for k in range(1, n + 1):
		var q := a + v * (float(k) / (n + 1))
		# a collar, and a strap back to the wall
		cyl(q, d + 0.05, 0.06, "gunmetal", axis)
		if wall != Vector3.ZERO:
			var wp := Vector3(wall.x if wall.x != 0.0 else q.x, wall.y if wall.y != 0.0 else q.y, wall.z if wall.z != 0.0 else q.z)
			var dv := wp - q
			box(q + dv * 0.5, Vector3(maxf(absf(dv.x), 0.04), maxf(absf(dv.y), 0.04), maxf(absf(dv.z), 0.04)), "gunmetal")


## A rectangular duct along x or z, flanges every 1.5 m, hangers to y_top.
static func duct(a: Vector3, b: Vector3, wd: float, ht: float, y_top: float) -> void:
	var v := b - a
	var ln := v.length()
	var along_x := absf(v.x) > 0.01
	var s := Vector3(ln, ht, wd) if along_x else Vector3(wd, ht, ln)
	box((a + b) * 0.5, s, "metal")
	var n := int(ln / 1.5)
	for k in range(n + 1):
		var q := a + v * (float(k) / maxf(1, n))
		var fs := Vector3(0.07, ht + 0.08, wd + 0.08) if along_x else Vector3(wd + 0.08, ht + 0.08, 0.07)
		box(q, fs, "gunmetal")
		if k % 2 == 1:
			var hl := y_top - (q.y + ht * 0.5)
			if hl > 0.02:
				for sd in [-1.0, 1.0]:
					var off := Vector3(0, 0, sd * (wd * 0.5 + 0.03)) if along_x else Vector3(sd * (wd * 0.5 + 0.03), 0, 0)
					box(q + off + Vector3(0, ht * 0.5 + hl * 0.5 - 0.05, 0), Vector3(0.03, hl + 0.1, 0.03), "gunmetal")


## A ceiling light: housing + glowing lens, and (optionally) a real light.
static func fixture(p: Vector3, sx: float, sz: float, col: Color, real := true, r := 9.0) -> void:
	box(p + Vector3(0, 0.06, 0), Vector3(sx + 0.1, 0.1, sz + 0.1), "gunmetal")
	box(p, Vector3(sx, 0.03, sz), "glow:" + col.to_html(false))
	if real:
		light(p - Vector3(0, 0.25, 0), col, r)


## A caged bulkhead lamp on a wall (n: the wall's outward normal).
static func bulkhead(p: Vector3, n: Vector3, col: Color, real := true, r := 7.0) -> void:
	var side := Vector3(n.z, 0, n.x).abs()
	box(p - n * 0.04, Vector3(0.34, 0.24, 0.34) * (side + Vector3(0, 1, 0)) + n.abs() * 0.08, "gunmetal")
	box(p + n * 0.06, Vector3(0.22, 0.12, 0.22) * (side + Vector3(0, 1, 0)) + n.abs() * 0.1, "glow:" + col.to_html(false))
	for k in [-1.0, 1.0]:
		box(p + n * 0.1 + side * k * 0.09, Vector3(0.02, 0.16, 0.02) + n.abs() * 0.02, "gunmetal")
	if real:
		light(p + n * 0.5, col, r)


## A console: base cabinet, sloped desk, glowing screens. Faces -z unless yaw.
static func console(p: Vector3, wd: float, yaw: float, scr := Color(0.3, 0.85, 1.0)) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	box(p + b * Vector3(0, 0.42, 0), Vector3(wd, 0.84, 0.62), "gunmetal", true, Vector3(0, yaw, 0))
	box(p + b * Vector3(0, 0.87, -0.05), Vector3(wd + 0.06, 0.06, 0.78), "desk", false, Vector3(0, yaw, 0))
	# the angled instrument panel behind the desk
	box(p + b * Vector3(0, 1.15, 0.22), Vector3(wd, 0.5, 0.08), "gunmetal", false, Vector3(-28, yaw, 0))
	var n := maxi(1, int(wd / 0.7))
	for k in n:
		var x := (float(k) + 0.5) / n * wd - wd * 0.5
		box(p + b * Vector3(x, 1.16, 0.17), Vector3(wd / n - 0.12, 0.34, 0.02), "glow:" + scr.to_html(false), false, Vector3(-28, yaw, 0))
		# buttons on the desk
		box(p + b * Vector3(x - 0.12, 0.91, -0.2), Vector3(0.06, 0.02, 0.04), "glow:ffb040", false, Vector3(0, yaw, 0))
		box(p + b * Vector3(x + 0.05, 0.91, -0.2), Vector3(0.06, 0.02, 0.04), "glow:40ff70", false, Vector3(0, yaw, 0))


## A railing from a to b at floor height a.y.
static func railing(a: Vector3, b: Vector3, ht := 1.0) -> void:
	var v := b - a
	var ln := v.length()
	var axis := "x" if absf(v.x) > absf(v.z) else "z"
	var n := maxi(1, int(ln / 1.2))
	for k in range(n + 1):
		var q := a + v * (float(k) / n)
		box(q + Vector3(0, ht * 0.5, 0), Vector3(0.06, ht, 0.06), "gunmetal", true)
	cyl((a + b) * 0.5 + Vector3(0, ht, 0), 0.06, ln, "metal", axis, true)
	cyl((a + b) * 0.5 + Vector3(0, ht * 0.5, 0), 0.04, ln, "metal", axis)


## Yellow floor paint line from a to b (on the floor at a.y).
static func paint(a: Vector3, b: Vector3, wd := 0.1) -> void:
	var v := b - a
	var s := Vector3(absf(v.x) + wd, 0.012, absf(v.z) + wd)
	box((a + b) * 0.5 + Vector3(0, 0.007, 0), s, "paint")


## Hazard stripes (alternating paint and dark) along x or z.
static func hazard(a: Vector3, b: Vector3, wd := 0.3) -> void:
	var v := b - a
	var ln := v.length()
	var n := int(ln / 0.3)
	var dirv := v / ln
	for k in n:
		if k % 2 == 0:
			var q := a + dirv * (float(k) + 0.5) * (ln / n)
			var s := Vector3(ln / n, 0.012, wd) if absf(v.x) > 0.01 else Vector3(wd, 0.012, ln / n)
			box(q + Vector3(0, 0.008, 0), s, "paint")


# ---------------------------------------------------------------- rooms ----
static func _airlock() -> void:
	# x 5..10, z 47.5..55, floor 0, ceiling 3
	var cold := Color(0.75, 0.92, 1.0)
	for zz in [49.6, 52.9]:
		# decontamination frames: posts, header, spray nozzles
		for xx in [5.18, 9.82]:
			box(Vector3(xx, 1.5, zz), Vector3(0.3, 3.0, 0.3), "gunmetal", true)
			for yy in [0.6, 1.2, 1.8, 2.4]:
				cyl(Vector3(xx + (0.18 if xx < 7 else -0.18), yy, zz), 0.06, 0.12, "metal", "x")
		box(Vector3(7.5, 2.82, zz), Vector3(4.6, 0.36, 0.34), "gunmetal")
		box(Vector3(7.5, 2.62, zz), Vector3(3.6, 0.04, 0.12), "glow:" + cold.to_html(false))
		hazard(Vector3(5.3, 0, zz), Vector3(9.7, 0, zz), 0.34)
	# drain grate down the middle, benches against the walls
	box(Vector3(7.5, 0.006, 51.2), Vector3(0.5, 0.012, 6.5), "grate")
	box(Vector3(5.35, 0.45, 51.25), Vector3(0.6, 0.08, 2.4), "planks", true)
	for zz in [50.3, 52.2]:
		box(Vector3(5.35, 0.21, zz), Vector3(0.5, 0.42, 0.08), "gunmetal", true)
	# wall pipes: supply lines into the nozzles
	pipe(Vector3(9.85, 2.55, 47.6), Vector3(9.85, 2.55, 54.9), 0.12, "metal", Vector3(10.0, 2.55, 0))
	pipe(Vector3(9.85, 2.3, 47.6), Vector3(9.85, 2.3, 54.9), 0.08, "rust", Vector3(10.0, 2.3, 0))
	# status lamps over the inner door
	box(Vector3(6.6, 2.75, 47.62), Vector3(0.3, 0.18, 0.06), "glow:ff3020")
	box(Vector3(8.4, 2.75, 47.62), Vector3(0.3, 0.18, 0.06), "glow:30ff60")
	fixture(Vector3(7.5, 2.94, 51.2), 0.5, 2.2, cold, true, 8.0)
	label(Vector3(7.5, 2.25, 54.97), 180.0, "DECONTAMINATION", Color(0.6, 0.9, 1.0))
	label(Vector3(7.5, 2.3, 47.53), 0.0, "SECTOR 7  >  INTAKE", Color(1.0, 0.8, 0.3))


static func _checkpoint() -> void:
	# x 2.5..20, z 32.5..45, floor 0, ceiling 3.2
	var y0 := 0.0
	# guard booth over cells 5..6 x 13..14: x 12.5..17.5, z 32.5..37.5
	var bx0 := 12.6
	var bx1 := 17.4
	var bz1 := 37.4
	# low walls (south and west), with a door gap on the east end of the south side
	box(Vector3((bx0 + 15.9) * 0.5, 0.55, bz1), Vector3(15.9 - bx0, 1.1, 0.2), "concrete", true)
	box(Vector3(bx0, 0.55, (32.5 + bz1) * 0.5), Vector3(0.2, 1.1, bz1 - 32.5), "concrete", true)
	# glass above them, mullions, the counter
	box(Vector3((bx0 + 15.9) * 0.5, 1.75, bz1), Vector3(15.9 - bx0, 1.3, 0.05), "glass")
	box(Vector3(bx0, 1.75, (32.5 + bz1) * 0.5), Vector3(0.05, 1.3, bz1 - 32.5), "glass")
	for xx in [bx0, 14.25, 15.9]:
		box(Vector3(xx, 1.75, bz1), Vector3(0.1, 1.3, 0.12), "gunmetal", true)
	for zz in [34.9]:
		box(Vector3(bx0, 1.75, zz), Vector3(0.12, 1.3, 0.1), "gunmetal", true)
	box(Vector3((bx0 + 15.9) * 0.5, 1.13, bz1 + 0.12), Vector3(15.9 - bx0 + 0.1, 0.06, 0.5), "desk", true)
	box(Vector3(bx0 - 0.12, 1.13, (32.5 + bz1) * 0.5), Vector3(0.5, 0.06, bz1 - 32.5), "desk", true)
	# door post and the east end
	box(Vector3(bx1, 1.3, bz1), Vector3(0.12, 2.6, 0.12), "gunmetal", true)
	# roof slab with an edge band
	box(Vector3((bx0 + bx1) * 0.5, 2.48, (32.5 + bz1) * 0.5), Vector3(bx1 - bx0 + 0.3, 0.14, bz1 - 32.5 + 0.3), "gunmetal")
	box(Vector3((bx0 + bx1) * 0.5, 2.42, bz1 + 0.15), Vector3(bx1 - bx0 + 0.3, 0.05, 0.03), "glow:ffb050")
	# inside: desk, monitors, chair
	box(Vector3(15.0, 0.4, 33.1), Vector3(3.6, 0.8, 0.9), "desk", true)
	for xx in [13.9, 15.0, 16.1]:
		box(Vector3(xx, 1.05, 33.0), Vector3(0.7, 0.45, 0.06), "gunmetal", false, Vector3(-8, 0, 0))
		box(Vector3(xx, 1.05, 33.04), Vector3(0.6, 0.36, 0.02), "glow:5fd8ff", false, Vector3(-8, 0, 0))
	box(Vector3(15.0, 0.5, 34.3), Vector3(0.5, 0.08, 0.5), "fabric")
	fixture(Vector3(15.0, 2.36, 35.0), 0.4, 1.4, Color(0.95, 0.98, 1.0), true, 6.0)
	# scanner gate in the gap between booth and barrier, the barrier rail
	var gx := 12.5
	for zz in [38.0, 40.6]:
		box(Vector3(gx, 1.15, zz), Vector3(0.36, 2.3, 0.3), "gunmetal", true)
		box(Vector3(gx + 0.19, 1.15, zz), Vector3(0.02, 1.8, 0.12), "glow:ff5040")
	box(Vector3(gx, 2.4, 39.3), Vector3(0.36, 0.24, 2.9), "gunmetal", true)
	railing(Vector3(gx, y0, 40.9), Vector3(gx, y0, 44.9), 1.05)
	paint(Vector3(gx + 0.6, 0, 37.7), Vector3(gx + 0.6, 0, 40.9), 0.08)
	paint(Vector3(gx - 0.6, 0, 37.7), Vector3(gx - 0.6, 0, 40.9), 0.08)
	# ceiling grid of lay-in panels
	for xx in [5.0, 9.0, 18.5]:
		for zz in [35.0, 39.5, 43.0]:
			fixture(Vector3(xx, 3.17, zz), 1.2, 0.6, Color(0.92, 0.97, 1.0), xx == 9.0 and zz == 43.0, 8.0)
	# benches, a vending machine, notice boards
	box(Vector3(3.0, 0.45, 38.5), Vector3(0.6, 0.08, 3.0), "planks", true)
	box(Vector3(19.4, 1.0, 43.5), Vector3(0.9, 2.0, 1.1), "gunmetal", true)
	box(Vector3(18.93, 1.25, 43.5), Vector3(0.03, 1.2, 0.8), "glow:ff8040")
	box(Vector3(6.0, 1.6, 32.52), Vector3(1.6, 1.0, 0.04), "desk")
	box(Vector3(6.0, 1.6, 32.55), Vector3(1.4, 0.8, 0.02), "glow:2a3c48")
	label(Vector3(15.0, 2.85, 32.54), 0.0, "SECURITY  CHECKPOINT  7-A", Color(1.0, 0.82, 0.3))
	label(Vector3(19.96, 2.0, 38.75), -90.0, "SERVICE  >", Color(0.6, 0.9, 1.0))
	# cable tray along the north wall up high
	box(Vector3(11.25, 2.95, 32.75), Vector3(17.5, 0.08, 0.4), "grate")
	pipe(Vector3(2.6, 2.75, 32.7), Vector3(12.4, 2.75, 32.7), 0.1, "metal")


static func _corridor() -> void:
	# east leg z 37.5..40 from x 22.5 to 52.5, north leg x 50..52.5 from z 22.5; ceiling 3.4
	var warm := Color(1.0, 0.86, 0.66)
	duct(Vector3(22.5, 3.0, 38.1), Vector3(50.7, 3.0, 38.1), 0.9, 0.5, 3.4)
	box(Vector3(50.7, 3.0, 38.1), Vector3(1.0, 0.58, 1.0), "gunmetal")
	duct(Vector3(50.7, 3.0, 37.6), Vector3(50.7, 3.0, 22.6), 0.9, 0.5, 3.4)
	# pipe bundle on the opposite wall
	pipe(Vector3(22.5, 2.75, 39.8), Vector3(52.3, 2.75, 39.8), 0.16, "metal", Vector3(0, 2.75, 40.0))
	pipe(Vector3(22.5, 2.5, 39.82), Vector3(52.3, 2.5, 39.82), 0.1, "rust", Vector3(0, 2.5, 40.0))
	pipe(Vector3(22.5, 3.15, 39.75), Vector3(52.3, 3.15, 39.75), 0.22, "gunmetal", Vector3(0, 3.15, 40.0))
	pipe(Vector3(52.3, 2.75, 39.8), Vector3(52.3, 2.75, 22.6), 0.16, "metal", Vector3(52.5, 2.75, 0))
	pipe(Vector3(52.32, 3.15, 39.8), Vector3(52.32, 3.15, 22.6), 0.22, "gunmetal", Vector3(52.5, 3.15, 0))
	# a valve and a gauge
	cyl(Vector3(36.0, 2.75, 39.55), 0.36, 0.04, "rust", "z")
	cyl(Vector3(36.0, 2.75, 39.66), 0.06, 0.2, "gunmetal", "z")
	cyl(Vector3(36.6, 2.25, 39.93), 0.2, 0.05, "gunmetal", "z")
	box(Vector3(36.6, 2.25, 39.9), Vector3(0.14, 0.14, 0.02), "glow:e8f0d0")
	# bulkhead lamps on the south wall, between ribs
	for xx in [26.0, 33.5, 41.0, 48.0]:
		bulkhead(Vector3(xx, 2.2, 39.95), Vector3(0, 0, -1), warm, xx != 33.5, 7.0)
	for zz in [33.0, 26.0]:
		bulkhead(Vector3(52.45, 2.2, zz), Vector3(-1, 0, 0), warm, true, 7.0)
	# wall ribs every 3.75 m: the corridor is a structure, not a tube
	for xx in [24.4, 28.15, 31.9, 35.65, 39.4, 43.15, 46.9]:
		for zz in [37.6, 39.9]:
			box(Vector3(xx, 1.7, zz), Vector3(0.24, 3.4, 0.2), "concrete")
	for zz in [36.0, 32.25, 28.5, 24.75]:
		for xx in [50.1, 52.4]:
			box(Vector3(xx, 1.7, zz), Vector3(0.2, 3.4, 0.24), "concrete")
	# electrical panels, a fire hose cabinet, a door to nowhere (sealed)
	for xx in [30.0, 30.8]:
		box(Vector3(xx, 1.5, 37.58), Vector3(0.6, 0.9, 0.16), "gunmetal")
		box(Vector3(xx + 0.15, 1.75, 37.67), Vector3(0.08, 0.05, 0.02), "glow:40ff60")
	box(Vector3(44.0, 1.2, 37.6), Vector3(0.8, 1.0, 0.2), "rust")
	box(Vector3(44.0, 1.2, 37.71), Vector3(0.6, 0.8, 0.02), "glow:b02010")
	box(Vector3(39.4, 1.1, 37.55), Vector3(1.4, 2.2, 0.1), "metal")
	box(Vector3(39.4, 2.3, 37.6), Vector3(0.4, 0.12, 0.04), "glow:ff3020")
	# floor: edge lines and a crossing stripe at the corner
	paint(Vector3(22.5, 0, 37.65), Vector3(50.0, 0, 37.65), 0.06)
	paint(Vector3(22.5, 0, 39.85), Vector3(52.35, 0, 39.85), 0.06)
	paint(Vector3(52.35, 0, 39.85), Vector3(52.35, 0, 22.5), 0.06)
	paint(Vector3(50.15, 0, 37.65), Vector3(50.15, 0, 22.5), 0.06)
	hazard(Vector3(50.1, 0, 23.0), Vector3(52.4, 0, 23.0), 0.3)
	label(Vector3(51.25, 2.55, 22.53), 0.0, "B1  CONTROL  /  OBSERVATION", Color(0.6, 0.9, 1.0))
	label(Vector3(22.55, 2.0, 38.75), 90.0, "<  INTAKE", Color(1.0, 0.8, 0.3))


static func _stairs() -> void:
	# x 47.5..52.5, landing z 5..10 at -3, stairs z 10..20 rising south to 0
	var y := CTRL
	# centre rail down the stairs (sloped), wall rails
	for xx in [50.0]:
		for zz in [11.0, 13.5, 16.0, 18.5]:
			var fy: float = y + (float(zz) - 10.0) * 0.3
			box(Vector3(xx, fy + 0.5, zz), Vector3(0.07, 1.0, 0.07), "gunmetal", true)
		D.append({"t": "cyl", "p": [xx, y + 2.5, 15.0], "s": [0.07, 10.44, 0.07], "r": [90.0 - rad_to_deg(atan2(3.0, 10.0)), 0, 0], "m": "metal", "solid": false})
	for xx in [47.62, 52.38]:
		D.append({"t": "cyl", "p": [xx, y + 1.5 + 0.95, 15.0], "s": [0.05, 10.44, 0.05], "r": [90.0 - rad_to_deg(atan2(3.0, 10.0)), 0, 0], "m": "metal", "solid": false})
	# vertical risers in the corner, a tall wall lamp, a fire extinguisher
	for k in 3:
		cyl(Vector3(52.25 - k * 0.22, y + 3.0, 5.25), 0.14, 6.0, "metal" if k != 1 else "rust")
	bulkhead(Vector3(48.0, y + 4.6, 5.05), Vector3(0, 0, 1), Color(1.0, 0.85, 0.62), true, 9.0)
	fixture(Vector3(50.0, 2.9, 17.5), 0.4, 1.6, Color(1.0, 0.9, 0.72), true, 10.0)
	fixture(Vector3(50.0, 2.9, 8.0), 0.4, 1.6, Color(1.0, 0.9, 0.72), true, 9.0)
	bulkhead(Vector3(47.55, y + 2.3, 8.0), Vector3(1, 0, 0), Color(1.0, 0.85, 0.62), false)
	box(Vector3(52.37, y + 0.9, 8.5), Vector3(0.12, 0.6, 0.18), "rust")
	box(Vector3(50.0, y + 0.007, 9.9), Vector3(5.0, 0.012, 0.3), "paint")
	label(Vector3(47.53, y + 2.2, 6.25), 90.0, "LEVEL B1", Color(1.0, 0.82, 0.3), 0.005)


static func _control() -> void:
	# x 55..75, z 5..15, floor -3, ceiling 0; the window at z 15 over the pit
	var y := CTRL
	var x0 := 57.5
	var x1 := 72.5
	# parapet, armoured glass, mullions, sill
	box(Vector3((x0 + x1) * 0.5, y + 0.5, 14.85), Vector3(x1 - x0, 1.0, 0.3), "metal", true)
	box(Vector3((x0 + x1) * 0.5, y + 1.03, 14.75), Vector3(x1 - x0, 0.06, 0.5), "gunmetal", true)
	box(Vector3((x0 + x1) * 0.5, y + 2.0, 14.9), Vector3(x1 - x0, 2.0, 0.06), "glass", true)
	for k in 7:
		var xx := x0 + k * 2.5
		box(Vector3(xx, y + 2.0, 14.9), Vector3(0.14, 2.0, 0.2), "gunmetal", true)
		# raked struts on the chamber side
		box(Vector3(xx, y + 2.0, 15.1), Vector3(0.1, 2.1, 0.12), "metal", false, Vector3(-12, 0, 0))
	# the wall above the window, seen from the chamber
	box(Vector3((x0 + x1) * 0.5, 1.25, 15.1), Vector3(x1 - x0 + 0.8, 2.5, 0.4), "metal", true)
	box(Vector3((x0 + x1) * 0.5, -0.05, 15.25), Vector3(x1 - x0 + 0.8, 0.12, 0.2), "gunmetal")
	# consoles along the window, chairs
	for xx in [59.6, 65.0, 70.4]:
		console(Vector3(xx, y, 13.6), 2.8, 0.0)
		box(Vector3(xx, y + 0.5, 12.4), Vector3(0.5, 0.08, 0.5), "fabric")
		box(Vector3(xx, y + 0.8, 12.15), Vector3(0.5, 0.5, 0.06), "fabric")
		box(Vector3(xx, y + 0.25, 12.4), Vector3(0.06, 0.5, 0.06), "gunmetal")
	# a supervisor's raised desk at the back
	box(Vector3(65.0, y + 0.12, 7.0), Vector3(6.0, 0.24, 2.4), "metal", true)
	console(Vector3(65.0, y + 0.24, 7.2), 3.6, 0.0, Color(1.0, 0.7, 0.3))
	# big status wall on the north side
	box(Vector3(65.0, y + 1.9, 5.06), Vector3(8.0, 1.6, 0.1), "gunmetal")
	box(Vector3(62.5, y + 1.9, 5.12), Vector3(2.6, 1.3, 0.02), "glow:1c5a78")
	box(Vector3(65.4, y + 1.9, 5.12), Vector3(2.6, 1.3, 0.02), "glow:1c5a78")
	box(Vector3(68.1, y + 2.15, 5.12), Vector3(2.2, 0.6, 0.02), "glow:a83a20")
	box(Vector3(68.1, y + 1.6, 5.12), Vector3(2.2, 0.4, 0.02), "glow:30a050")
	for k in 6:
		box(Vector3(61.6 + k * 0.38, y + 1.9 + sin(k * 1.3) * 0.3, 5.14), Vector3(0.3, 0.05, 0.01), "glow:aef4ff")
	# cable runs from the consoles into a floor trench
	box(Vector3(65.0, y + 0.01, 11.9), Vector3(14.0, 0.02, 0.4), "grate")
	# ceiling: recessed light troffers, a duct
	for xx in [59.0, 65.0, 71.0]:
		fixture(Vector3(xx, -0.04, 10.0), 1.4, 0.5, Color(0.8, 0.92, 1.0), xx == 65.0, 11.0)
	fixture(Vector3(65.0, -0.04, 6.4), 3.0, 0.3, Color(0.8, 0.92, 1.0), false)
	duct(Vector3(55.0, -0.35, 5.6), Vector3(75.0, -0.35, 5.6), 0.7, 0.4, 0.0)
	label(Vector3(65.0, y + 2.85, 5.12), 0.0, "TEST CHAMBER 7  -  OBSERVATION", Color(0.6, 0.9, 1.0))
	label(Vector3(74.95, y + 2.1, 8.75), -90.0, "MAINTENANCE  >", Color(1.0, 0.6, 0.3))
	# the chamber's own light, low enough to show the room from up here
	light(Vector3(65.0, y + 1.8, 9.5), Color(0.7, 0.85, 1.0), 6.0)


static func _passage() -> void:
	# x 77.5..87.5 z 7.5..10 at -3, then x 85..87.5 z 10..37.5 (stairs down z 15..27.5)
	var y := CTRL
	var hot := Color(1.0, 0.45, 0.2)
	# a big main overhead, smaller lines on the walls
	pipe(Vector3(77.5, y + 2.2, 8.1), Vector3(86.6, y + 2.2, 8.1), 0.42, "rust", Vector3(0, y + 2.6, 8.1))
	pipe(Vector3(86.6, y + 2.2, 8.1), Vector3(86.6, y + 2.2, 15.0), 0.42, "rust", Vector3(86.6, y + 2.6, 0))
	pipe(Vector3(77.5, y + 1.6, 9.85), Vector3(87.3, y + 1.6, 9.85), 0.12, "metal", Vector3(0, y + 1.6, 10.0))
	pipe(Vector3(77.5, y + 1.35, 9.86), Vector3(85.0, y + 1.35, 9.86), 0.08, "gunmetal", Vector3(0, y + 1.35, 10.0))
	cyl(Vector3(82.0, y + 1.6, 9.62), 0.3, 0.04, "rust", "z")
	# the shaft: pipes running down beside the stairs
	for k in 3:
		cyl(Vector3(85.15 + k * 0.2, -3.5, 26.0 - k * 0.3), 0.12, 8.0, "rust" if k == 1 else "metal")
	pipe(Vector3(87.3, -4.0, 15.0), Vector3(87.3, -4.0, 37.3), 0.18, "gunmetal", Vector3(87.5, -4.0, 0))
	pipe(Vector3(87.3, -5.5, 15.0), Vector3(87.3, -5.5, 37.3), 0.1, "metal", Vector3(87.5, -5.5, 0))
	# junction boxes and a breaker panel
	box(Vector3(80.0, y + 1.3, 7.6), Vector3(0.7, 0.9, 0.2), "gunmetal")
	box(Vector3(80.15, y + 1.55, 7.71), Vector3(0.1, 0.06, 0.02), "glow:ff4020")
	# dim red work lights
	bulkhead(Vector3(83.5, y + 2.0, 7.55), Vector3(0, 0, 1), hot, true, 6.0)
	bulkhead(Vector3(85.05, -4.4, 22.0), Vector3(1, 0, 0), hot, true, 8.0)
	bulkhead(Vector3(87.45, -1.3, 16.5), Vector3(-1, 0, 0), hot, true, 7.0)
	bulkhead(Vector3(85.05, PIT + 2.1, 33.5), Vector3(1, 0, 0), hot, true, 6.0)
	hazard(Vector3(85.1, PIT, 36.1), Vector3(87.4, PIT, 36.1), 0.3)
	label(Vector3(86.25, y + 1.9, 7.55), 0.0, "AUTHORISED  ONLY", Color(1.0, 0.45, 0.25))


static func _chamber() -> void:
	# x 55..82.5, z 15..50, floor -7.5, ceiling 2.5
	var y := PIT
	var cx := 68.75
	var cz := 33.0
	var cold := Color(0.75, 0.9, 1.0)
	var core := Color(0.35, 1.0, 0.85)
	# the apparatus: plinth, column, coils, emitter head, cables
	cyl(Vector3(cx, y + 0.3, cz), 5.0, 0.6, "concrete", "y", true)
	cyl(Vector3(cx, y + 0.7, cz), 3.6, 0.2, "gunmetal", "y", true)
	cyl(Vector3(cx, y + 3.2, cz), 1.4, 5.0, "metal", "y", true)
	for k in 4:
		cyl(Vector3(cx, y + 1.8 + k * 0.9, cz), 1.9, 0.18, "gunmetal")
		cyl(Vector3(cx, y + 2.1 + k * 0.9, cz), 1.6, 0.06, "glow:" + core.to_html(false))
	cyl(Vector3(cx, y + 5.9, cz), 3.2, 0.5, "gunmetal")
	cyl(Vector3(cx, y + 5.6, cz), 2.4, 0.1, "glow:" + core.to_html(false))
	cyl(Vector3(cx, y + 7.2, cz), 0.5, 2.3, "metal")
	cyl(Vector3(cx, y + 8.6, cz), 2.0, 0.3, "gunmetal")
	light(Vector3(cx, y + 3.5, cz + 2.0), core, 11.0)
	for a in [0.0, 90.0, 180.0, 270.0]:
		var dv := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		# struts from the plinth to the column
		var sp := Vector3(cx, y + 1.6, cz) + dv * 1.6
		D.append({"t": "box", "p": [sp.x, sp.y, sp.z], "s": [0.16, 2.2, 0.16], "r": [dv.z * 28.0, 0, -dv.x * 28.0], "m": "gunmetal", "solid": false})
		# floor cables out to the walls
		var e := Vector3(cx, y + 0.08, cz) + dv * 2.5
		var f := Vector3(cx + dv.x * 13.0, y + 0.08, cz + dv.z * 15.5)
		cyl((e + f) * 0.5, 0.16, (f - e).length(), "gunmetal", "x" if absf(dv.x) > 0.5 else "z")
	# hazard ring around the plinth (an octagon of stripes)
	for k in 8:
		var a0 := TAU * k / 8.0
		var a1 := TAU * (k + 1) / 8.0
		var p0 := Vector3(cx + cos(a0) * 4.2, y, cz + sin(a0) * 4.2)
		var p1 := Vector3(cx + cos(a1) * 4.2, y, cz + sin(a1) * 4.2)
		var mid := (p0 + p1) * 0.5
		D.append({"t": "box", "p": [mid.x, y + 0.008, mid.z], "s": [(p1 - p0).length(), 0.012, 0.3], "r": [0, -rad_to_deg(atan2(p1.z - p0.z, p1.x - p0.x)), 0], "m": "paint", "solid": false})
	# wall ribs, a mid-height ledge band, high light banks
	for xx in [60.0, 65.0, 72.5, 77.5]:
		box(Vector3(xx, y + 5.0, 49.75), Vector3(0.6, 10.0, 0.5), "gunmetal")
		bulkhead(Vector3(xx, y + 7.5, 49.45), Vector3(0, 0, -1), cold, false)
	for zz in [20.0, 25.0, 30.0, 35.0, 40.0, 45.0]:
		if zz != 35.0:
			box(Vector3(82.25, y + 5.0, zz), Vector3(0.5, 10.0, 0.6), "gunmetal")
		box(Vector3(55.25, y + 5.0, zz), Vector3(0.5, 10.0, 0.6), "gunmetal")
	box(Vector3(82.4, y + 3.2, 32.5), Vector3(0.2, 0.25, 35.0), "metal")
	box(Vector3(55.1, y + 3.2, 32.5), Vector3(0.2, 0.25, 35.0), "metal")
	box(Vector3(68.75, y + 3.2, 49.9), Vector3(27.5, 0.25, 0.2), "metal")
	for zz in [22.5, 32.5, 42.5]:
		fixture(Vector3(82.3, y + 7.0, zz), 0.25, 3.0, cold, false)
		D.append({"t": "box", "p": [82.25, y + 7.0, zz], "s": [0.3, 0.3, 3.2], "r": [0, 0, 30], "m": "gunmetal", "solid": false})
	light(Vector3(80.0, y + 6.5, 25.0), cold, 14.0)
	light(Vector3(62.0, y + 3.0, 22.0), cold, 12.0)
	light(Vector3(74.0, y + 3.0, 45.0), cold, 12.0)
	light(Vector3(80.0, y + 6.5, 42.0), cold, 14.0)
	light(Vector3(59.0, y + 7.5, 42.0), cold, 13.0)
	# ceiling: a gantry crane over the apparatus
	box(Vector3(cx, 1.9, 20.0), Vector3(27.0, 0.5, 0.4), "rust")
	box(Vector3(cx, 1.9, 46.0), Vector3(27.0, 0.5, 0.4), "rust")
	box(Vector3(cx, 1.5, 33.0), Vector3(0.6, 0.6, 26.0), "rust")
	box(Vector3(cx, 1.0, 33.0), Vector3(1.2, 0.5, 1.2), "gunmetal")
	cyl(Vector3(cx, 0.0, 33.0), 0.05, 1.6, "gunmetal")
	for zz in [26.0, 40.0]:
		fixture(Vector3(cx - 6.0, 2.42, zz), 0.4, 4.0, cold, false)
		fixture(Vector3(cx + 6.0, 2.42, zz), 0.4, 4.0, cold, false)
	# cover: low concrete barriers and a cart
	box(Vector3(62.0, y + 0.5, 39.5), Vector3(2.4, 1.0, 0.5), "concrete", true)
	box(Vector3(76.0, y + 0.5, 26.0), Vector3(0.5, 1.0, 2.4), "concrete", true)
	box(Vector3(75.0, y + 0.5, 42.0), Vector3(2.4, 1.0, 0.5), "concrete", true, Vector3(0, 35, 0))
	box(Vector3(60.5, y + 0.45, 24.0), Vector3(1.4, 0.7, 0.8), "gunmetal", true)
	box(Vector3(60.5, y + 0.85, 24.0), Vector3(1.5, 0.06, 0.9), "metal", true)
	# floor lines: a walkway from the passage door to the lift
	paint(Vector3(81.0, y, 36.1), Vector3(69.0, y, 36.1), 0.1)
	paint(Vector3(69.0, y, 47.5), Vector3(69.0, y, 49.8), 0.1)
	hazard(Vector3(67.6, y, 49.7), Vector3(70.0, y, 49.7), 0.3)
	label(Vector3(68.75, y + 4.2, 49.82), 180.0, "TEST CHAMBER 7", Color(0.6, 0.95, 0.9), 0.008)
	label(Vector3(68.75, y + 2.6, 49.82), 180.0, "LIFT  v", Color(1.0, 0.8, 0.3))


static func _exit() -> void:
	var y := PIT
	bulkhead(Vector3(68.75, y + 2.3, 57.45), Vector3(0, 0, -1), Color(0.3, 0.95, 0.8), false)
	hazard(Vector3(67.6, y, 52.6), Vector3(70.0, y, 52.6), 0.3)
