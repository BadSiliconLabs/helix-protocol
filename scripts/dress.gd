class_name Dress
extends RefCounted
## Detail-brush vocabulary (metres) shared by hand-built levels (Sector7) and
## the auto-dresser that fits every chapter with the same kit: corridor ducts
## and pipe bundles, wall equipment, consoles, gantries, facade fittings.
## Builders append to D (brushes), LT (lights) and SG (signs).

const C := 2.5
static var D: Array = []
static var LT: Array = []
static var SG: Array = []
## while true, pieces are landmarks: never faded out with distance
static var FAR := false


# -------------------------------------------------------------- helpers ----
static func box(p: Vector3, s: Vector3, m := "metal", solid := false, r := Vector3.ZERO) -> void:
	D.append({"t": "box", "p": [p.x, p.y, p.z], "s": [s.x, s.y, s.z], "r": [r.x, r.y, r.z], "m": m, "solid": solid, "far": FAR})


static func wedge(p: Vector3, s: Vector3, m := "metal", solid := false, r := Vector3.ZERO) -> void:
	D.append({"t": "wedge", "p": [p.x, p.y, p.z], "s": [s.x, s.y, s.z], "r": [r.x, r.y, r.z], "m": m, "solid": solid})


static func cyl(p: Vector3, d: float, ln: float, m := "metal", axis := "y", solid := false) -> void:
	var r := Vector3.ZERO
	if axis == "x":
		r = Vector3(0, 0, 90)
	elif axis == "z":
		r = Vector3(90, 0, 0)
	D.append({"t": "cyl", "p": [p.x, p.y, p.z], "s": [d, ln, d], "r": [r.x, r.y, r.z], "m": m, "solid": solid, "far": FAR})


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




# --------------------------------------------------------- auto-dresser ----
## Fit a grid level with the kit, from what its cells say: corridors get
## ducts and pipe bundles, rooms get equipment along their walls, tall halls
## get gantries and light banks, building faces outside get fittings.
## Only shallow pieces go on walls and only above head height overhead, so
## nothing changes where you (or the enemies) can walk.
static var _corr := {}


static func auto(lv: Level) -> void:
	_corr.clear()
	_corridors(lv)
	_rooms(lv)
	_tall(lv)
	_ceilings(lv)
	_facades(lv)


static func _open_in(lv: Level, x: int, z: int) -> bool:
	return lv.in_bounds(x, z) and not lv.is_solid(x, z) and not lv.is_out(x, z) \
		and lv.ch(x, z) != "D" and not lv.decks.has(Vector2i(x, z)) and not lv.ground_blocked.has(Vector2i(x, z))


static func _near_door(lv: Level, x: int, z: int) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if lv.ch(x + dx, z + dz) == "D" or lv.ch(x + dx, z + dz) == "X":
				return true
	return false


## Corridor runs one or two cells wide, three or more long.
static func _corridors(lv: Level) -> void:
	for ax in [0, 1]:
		var along := Vector2i(1, 0) if ax == 0 else Vector2i(0, 1)
		var across := Vector2i(0, 1) if ax == 0 else Vector2i(1, 0)
		var seen := {}
		for z in lv.h:
			for x in lv.w:
				var c := Vector2i(x, z)
				if seen.has(c):
					continue
				var wd := _width(lv, c, across)
				if wd == 0:
					continue
				# extend along while the profile holds
				var n := 0
				var base := lv.base_at(x, z)
				var top := lv.ceil_h(x, z)
				while true:
					var q := c + along * n
					if _width(lv, q, across) != wd or absf(lv.base_at(q.x, q.y) - base) > 0.01 or absf(lv.ceil_h(q.x, q.y) - top) > 0.01:
						break
					seen[q] = true
					n += 1
				if n < 3:
					continue
				for k in n:
					for j in wd:
						_corr[c + along * k + across * j] = true
				_corridor_run(lv, c, along, across, n, wd, base, top)


static func _width(lv: Level, c: Vector2i, across: Vector2i) -> int:
	if not _open_in(lv, c.x, c.y) or not lv.is_solid(c.x - across.x, c.y - across.y):
		return 0
	if lv.is_solid(c.x + across.x, c.y + across.y):
		return 1
	var c2 := c + across
	if _open_in(lv, c2.x, c2.y) and lv.is_solid(c2.x + across.x, c2.y + across.y):
		return 2
	return 0


static func _corridor_run(lv: Level, c: Vector2i, along: Vector2i, across: Vector2i, n: int, wd: int, base: float, top: float) -> void:
	var hgt := top - base
	if hgt < 2.7 or hgt > 6.0:
		return
	var al := Vector3(along.x, 0, along.y)
	var ac := Vector3(across.x, 0, across.y)
	var o := Vector3(c.x * C, base, c.y * C)          # the run's corner (min x, min z)
	var a0 := o + ac * 0.0
	var ln := n * C
	var span := wd * C
	var flip := (c.x * 31 + c.y * 17) % 2 == 0
	# duct on one side, pipes on the other
	var duct_side := 0.55 if not flip else span - 0.55
	var pipe_side := span - 0.15 if not flip else 0.15
	var wall_dir := ac if not flip else -ac      # from the pipes to their wall
	var dy := base + hgt - 0.28 - 0.22
	if hgt >= 2.95:
		duct(a0 + ac * duct_side + Vector3(0, dy - base, 0) + al * 0.1, a0 + ac * duct_side + Vector3(0, dy - base, 0) + al * (ln - 0.1), 0.8, 0.44, top)
	var wall_pt := a0 + ac * (span if not flip else 0.0)
	for pp in [[0.22, 0.2, "gunmetal"], [0.47, 0.13, "metal"], [0.66, 0.08, "rust"]]:
		var y: float = base + hgt - float(pp[0])
		var a := a0 + ac * pipe_side + al * 0.05
		a.y = y
		var b := a + al * (ln - 0.1)
		var wp := Vector3(wall_pt.x if across.x != 0 else 0.0, 0.0, wall_pt.z if across.y != 0 else 0.0)
		if wp.x == 0.0 and wp.z == 0.0:
			wp = Vector3(0.001, 0, 0)
		pipe(a, b, float(pp[1]), str(pp[2]), wp)
	# caged lamps every third cell on the pipe wall (glow only: the level's lamps light it)
	var col := lv._zone_color(c.x, c.y)
	for k in range(1, n, 3):
		var p := a0 + ac * (span - 0.03 if not flip else 0.03) + al * (k * C + C * 0.5)
		p.y = base + 2.0
		bulkhead(p, -wall_dir, col, false)
	# a cable tray along the duct-side wall
	var tp := a0 + ac * (0.12 if not flip else span - 0.12) + al * (ln * 0.5)
	tp.y = base + hgt - 0.9
	box(tp, (al * (ln - 0.2) + ac * 0.24).abs() + Vector3(0, 0.05, 0), "grate")


## Equipment along room walls, by the wall's material.
static func _rooms(lv: Level) -> void:
	for z in lv.h:
		for x in lv.w:
			if not _open_in(lv, x, z) or _corr.has(Vector2i(x, z)):
				continue
			var base := lv.base_at(x, z)
			var hgt := lv.ceil_h(x, z) - base
			for d: Vector2i in Level.DIRS:
				var wx := x + d.x
				var wz := z + d.y
				if not lv.is_solid(wx, wz) or lv.ch(wx, wz) == "~" or lv._windows.has(Vector2i(wx, wz)):
					continue
				var along := Vector2i(absi(d.y), absi(d.x))
				var idx := x * along.x + z * along.y
				if idx % 3 == 1:
					continue   # (a pilaster stands there)
				if not (lv.is_solid(wx - along.x, wz - along.y) and lv.is_solid(wx + along.x, wz + along.y)):
					continue
				var wk := lv._wall_key(lv.ch(wx, wz))
				if wk == "rock":
					continue
				var h := absi(x * 73856093 ^ z * 19349663 ^ (d.x + 2) * 83492791 ^ (d.y + 5)) % 7
				var n := Vector3(-d.x, 0, -d.y)                       # into the room
				var side := Vector3(along.x, 0, along.y)
				var wall := Vector3((x + 0.5) * C, base, (z + 0.5) * C) - n * (C * 0.5)
				var deep := _open_in(lv, x - d.x, z - d.y) and _open_in(lv, x - 2 * d.x, z - 2 * d.y)
				var free := deep and not _near_door(lv, x, z)
				var col := lv._zone_color(x, z)
				match h:
					0, 1:
						# electrical panels, a conduit up to the ceiling
						for k in [-0.35, 0.35]:
							box(wall + side * k + n * 0.08 + Vector3(0, 1.45, 0), side.abs() * 0.55 + n.abs() * 0.16 + Vector3(0, 0.8, 0), "gunmetal")
						box(wall + side * 0.5 + n * 0.17 + Vector3(0, 1.7, 0), side.abs() * 0.08 + n.abs() * 0.02 + Vector3(0, 0.05, 0), "glow:40ff70")
						cyl(wall + side * -0.35 + n * 0.06 + Vector3(0, (1.85 + hgt) * 0.5, 0), 0.06, hgt - 1.85, "metal")
					2:
						if free and wk in ["tile", "metal"] and hgt <= 6.5:
							# a console against the wall, screens facing the room
							var yaw := rad_to_deg(atan2(n.x, n.z)) + 180.0
							console(wall + n * 0.45, 1.8, yaw, col.lerp(Color(0.3, 0.85, 1.0), 0.6))
						elif free:
							# a steel locker bank
							box(wall + n * 0.3 + Vector3(0, 0.95, 0), side.abs() * 1.6 + n.abs() * 0.55 + Vector3(0, 1.9, 0), "gunmetal", true)
							for k in [-0.53, 0.0, 0.53]:
								box(wall + side * k + n * 0.58 + Vector3(0, 1.0, 0), side.abs() * 0.48 + n.abs() * 0.02 + Vector3(0, 1.7, 0), "metal")
					3:
						# twin risers floor to ceiling with collars
						for k in [-0.45, -0.2]:
							cyl(wall + side * k + n * 0.14 + Vector3(0, hgt * 0.5, 0), 0.14, hgt, "metal" if k < -0.3 else "rust")
							for yy in [0.6, hgt - 0.6]:
								cyl(wall + side * k + n * 0.14 + Vector3(0, yy, 0), 0.2, 0.08, "gunmetal")
						cyl(wall + side * -0.2 + n * 0.3 + Vector3(0, 1.3, 0), 0.32, 0.04, "rust", "x" if absf(n.x) > 0.5 else "z")
					4:
						# a wall screen / notice board
						box(wall + n * 0.04 + Vector3(0, 1.65, 0), side.abs() * 1.3 + n.abs() * 0.06 + Vector3(0, 0.8, 0), "gunmetal")
						box(wall + n * 0.08 + Vector3(0, 1.65, 0), side.abs() * 1.15 + n.abs() * 0.02 + Vector3(0, 0.65, 0), "glow:" + (col * 0.35).to_html(false))
					5:
						# a vent grille up high
						box(wall + n * 0.05 + Vector3(0, hgt - 0.7, 0), side.abs() * 0.9 + n.abs() * 0.1 + Vector3(0, 0.45, 0), "grate")
						box(wall + n * 0.02 + Vector3(0, hgt - 0.7, 0), side.abs() * 1.0 + n.abs() * 0.06 + Vector3(0, 0.55, 0), "gunmetal")
					_:
						pass


## Tall halls: steel gantry beams across and banks of lights high on the walls.
static func _tall(lv: Level) -> void:
	for z in range(1, lv.h - 1):
		if z % 4 != 2:
			continue
		var x := 0
		while x < lv.w:
			var hh := lv.ceil_h(x, z) - lv.base_at(x, z)
			if not _open_in(lv, x, z) or hh <= 5.0:
				x += 1
				continue
			var x0 := x
			var top := lv.ceil_h(x, z)
			while x < lv.w and _open_in(lv, x, z) and absf(lv.ceil_h(x, z) - top) < 0.01:
				x += 1
			if x - x0 < 4 or not lv.is_solid(x0 - 1, z) or not lv.is_solid(x, z):
				continue
			var mid := Vector3((x0 + x) * 0.5 * C, top - 0.55, (z + 0.5) * C)
			box(mid, Vector3((x - x0) * C, 0.5, 0.36), "rust")
			box(mid + Vector3(0, -0.27, 0), Vector3((x - x0) * C, 0.05, 0.5), "gunmetal")
	for z in lv.h:
		for x in lv.w:
			if not _open_in(lv, x, z):
				continue
			var base := lv.base_at(x, z)
			var hgt := lv.ceil_h(x, z) - base
			if hgt <= 5.0:
				continue
			for d: Vector2i in Level.DIRS:
				if not lv.is_solid(x + d.x, z + d.y) or lv.ch(x + d.x, z + d.y) == "~":
					continue
				var along := Vector2i(absi(d.y), absi(d.x))
				if (x * along.x + z * along.y) % 4 != 0:
					continue
				var n := Vector3(-d.x, 0, -d.y)
				var side := Vector3(along.x, 0, along.y)
				var wall := Vector3((x + 0.5) * C, base, (z + 0.5) * C) - n * (C * 0.5)
				var p := wall + n * 0.18 + Vector3(0, hgt - 1.3, 0)
				box(p, side.abs() * 2.0 + n.abs() * 0.3 + Vector3(0, 0.34, 0), "gunmetal", false, Vector3.ZERO)
				box(p + n * 0.16 - Vector3(0, 0.05, 0), side.abs() * 1.8 + n.abs() * 0.02 + Vector3(0, 0.16, 0), "glow:" + lv._zone_color(x, z).lerp(Color.WHITE, 0.4).to_html(false))
				# a mid-height ledge band in the bay
				box(wall + n * 0.1 + Vector3(0, 3.2, 0), side.abs() * C + n.abs() * 0.2 + Vector3(0, 0.22, 0), "metal")


## Outside: building faces get conduit, vents, AC boxes and wall lamps.
static func _facades(lv: Level) -> void:
	for z in lv.h:
		for x in lv.w:
			if not lv.in_bounds(x, z) or lv.is_solid(x, z) or not lv.is_out(x, z) or lv.is_terrain(x, z):
				continue
			var base := lv.base_at(x, z)
			for d: Vector2i in Level.DIRS:
				var wx := x + d.x
				var wz := z + d.y
				if not lv.is_solid(wx, wz) or lv.ch(wx, wz) == "~" or lv._wall_key(lv.ch(wx, wz)) == "rock" or lv._windows.has(Vector2i(wx, wz)):
					continue
				var along := Vector2i(absi(d.y), absi(d.x))
				if not (lv.is_solid(wx - along.x, wz - along.y) and lv.is_solid(wx + along.x, wz + along.y)):
					continue
				var idx := x * along.x + z * along.y
				var n := Vector3(-d.x, 0, -d.y)
				var side := Vector3(along.x, 0, along.y)
				var wall := Vector3((x + 0.5) * C, base, (z + 0.5) * C) - n * (C * 0.5)
				match idx % 5:
					0:
						cyl(wall + side * 0.6 + n * 0.1 + Vector3(0, 2.6, 0), 0.12, 5.2, "gunmetal")
						box(wall + side * 0.6 + n * 0.12 + Vector3(0, 1.2, 0), side.abs() * 0.4 + n.abs() * 0.2 + Vector3(0, 0.5, 0), "gunmetal")
					2:
						box(wall + n * 0.32 + Vector3(0, 2.9, 0), side.abs() * 1.0 + n.abs() * 0.6 + Vector3(0, 0.75, 0), "metal")
						box(wall + n * 0.63 + Vector3(0, 2.9, 0), side.abs() * 0.6 + n.abs() * 0.02 + Vector3(0, 0.55, 0), "grate")
						box(wall + n * 0.3 + Vector3(0, 2.48, 0), side.abs() * 1.0 + n.abs() * 0.6 + Vector3(0, 0.06, 0), "gunmetal")
					3:
						bulkhead(wall + n * 0.03 + Vector3(0, 3.2, 0), n, Color(1.0, 0.85, 0.6), false)
					_:
						pass


## Low rooms: a suspended-ceiling grid (runners every 1.25 m), one strip per
## run of cells under the same ceiling.
static func _ceil_ok(lv: Level, x: int, z: int, top: float) -> bool:
	return _open_in(lv, x, z) and not _corr.has(Vector2i(x, z)) \
		and absf(lv.ceil_h(x, z) - top) < 0.01 and lv.ceil_h(x, z) - lv.base_at(x, z) <= 4.0


static func _ceilings(lv: Level) -> void:
	for ax in [0, 1]:
		var lines: int = (lv.h if ax == 0 else lv.w) * 2
		var kmax: int = lv.w if ax == 0 else lv.h
		for li in lines:
			var row: int = li / 2
			var off := 0.25 + 0.5 * (li % 2)     # two runners per cell
			var k := 0
			while k < kmax:
				var x: int = k if ax == 0 else row
				var z: int = row if ax == 0 else k
				var top := lv.ceil_h(x, z)
				if not _ceil_ok(lv, x, z, top):
					k += 1
					continue
				var k0 := k
				while k < kmax and _ceil_ok(lv, k if ax == 0 else row, row if ax == 0 else k, top):
					k += 1
				var ln := (k - k0) * C
				if k - k0 < 2:
					continue
				if ax == 0:
					box(Vector3((k0 + k) * 0.5 * C, top - 0.02, (row + off) * C), Vector3(ln, 0.035, 0.05), "gunmetal")
				else:
					box(Vector3((row + off) * C, top - 0.02, (k0 + k) * 0.5 * C), Vector3(0.05, 0.035, ln), "gunmetal")
