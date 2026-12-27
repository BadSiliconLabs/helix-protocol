class_name Reactor
extends Dress
## "Reactor Ring": the second hand-built level.
##
## Level design rules (every new level follows them):
##  1. Show the goal first. From the arrival lift you look through a window
##     into the reactor hall and see the exit, a green lift light across a
##     bridge that's blown in the middle.
##  2. The obvious way is blocked. The broken bridge turns the trip into the
##     level: round the ring, down into the hall, up the far side.
##  3. Contrast. A cramped lift lobby, then the ring corridor, then a hall
##     35 m across and 16 m high, then cramped again. Quiet, then a fight.
##  4. Verticality. Look down into the hall, go down into it, climb out.
##  5. Loops. The ring goes round both ways, so fights come from two sides
##     and you can flank.
##  6. Light leads. Warm work lights mark the way on; red emergency light
##     everywhere else; the core's cyan glow is the landmark.
##  7. The place tells what happened. Sealed blast doors, the blown bridge,
##     scorch on the core shroud, signs.
##  8. Human scale. Corridors one cell wide under 3 m ceilings, doors you
##     walk through, rails at hip height.

const W := 36
const H := 33
const HALL := -6.0


static func def() -> Dictionary:
	D = []
	LT = []
	SG = []
	var m := _map()
	_lobby()
	_ring()
	_bays()
	_hall()
	_side_rooms()
	_exit()
	return {
		"title": "REACTOR RING",
		"subtitle": "SECTOR 7  -  PART 2",
		"menu_name": "SECTOR 7, PART 2:  REACTOR RING",
		"blurb": "The bridge over the reactor is down. Round the ring, into the hall, out the far side.",
		"objective": "OBJECTIVE: CROSS THE REACTOR HALL TO THE EAST LIFT",
		"start_yaw": 0.0,
		"sky": [Color(0.36, 0.52, 0.74), Color(0.7, 0.76, 0.82), 0.5],
		"sandbox": false,
		"dress": true,
		"no_openings": true,
		"no_pillars": true,
		"map": m,
		"heights": [
			[13, 10, 26, 23, HALL, "metal"],
		],
		"tall": [
			[13, 10, 26, 23, 16.0], [18, 28, 21, 31, 3.6], [4, 12, 8, 16, 4.0],
		],
		"floors": [
			[18, 28, 21, 31, "grate"], [13, 10, 26, 23, "concrete"],
			[4, 12, 8, 16, "tile"], [14, 3, 17, 5, "tile"], [31, 15, 32, 18, "grate"],
		],
		"structures": [
			# the stair down from the north bay along into the hall
			{"t": "ramp", "r": [21, 10, 22, 14], "up": "n", "h0": 0.0, "h1": 6.0, "tex": "grate", "steps": true},
			# the far stair up to the east end of the bridge
			{"t": "ramp", "r": [25, 18, 26, 22], "up": "n", "h0": 0.0, "h1": 6.0, "tex": "grate", "steps": true},
			# the bridge: a west stub and an east end, blown out between
			{"t": "platform", "r": [13, 16, 16, 17], "h": 6.0, "tex": "grate", "rail": true},
			{"t": "platform", "r": [23, 16, 26, 17], "h": 6.0, "tex": "grate", "rail": true},
		],
		"nav_block": [[18, 15, 21, 18], [24, 18, 24, 22], [23, 10, 23, 14], [20, 10, 20, 14]],
		"units": [
			# the ring: a patrol either side of the lobby, more to the north
			["warden", 12, 26, 0.0], ["warden", 26, 26, 0.0],
			["warden", 10, 15, 0.0], ["warden", 24, 7, 0.0], ["husk", 13, 7, 0.0],
			# side rooms
			["husk", 6, 13, 0.0], ["husk", 5, 15, 0.0], ["warden", 16, 4, 0.0],
			# the hall: husks round the core, soldiers, a marksman on the west stub
			["husk", 15, 12, 0.0], ["husk", 24, 12, 0.0], ["husk", 15, 21, 0.0], ["husk", 23, 21, 0.0],
			["husk", 17, 20, 0.0], ["warden", 23, 14, 0.0], ["warden", 16, 22, 0.0],
			["marksman", 14, 16, 6.0], ["shield", 24, 16, 6.0],
			# east ring
			["warden", 29, 11, 0.0], ["warden", 29, 21, 0.0],
			# supplies
			["health", 18, 29, 0.0], ["ammo", 21, 29, 0.0],
			["shotgun", 7, 14, 0.0], ["ammo", 4, 12, 0.0], ["health", 8, 16, 0.0],
			["armor", 14, 3, 0.0], ["grenade", 17, 3, 0.0], ["smg", 15, 5, 0.0],
			["ammo", 14, 13, 0.0], ["health", 25, 23, 0.0], ["rifle", 13, 17, 6.0],
			["health", 29, 16, 0.0],
		],
		"extra": [
			["crate", Vector2i(14, 22)], ["crate", Vector2i(15, 22)], ["barrel", Vector2i(24, 11)],
			["crate", Vector2i(13, 11)], ["block", Vector2i(23, 20)], ["barrel", Vector2i(17, 13)],
			["cabinet", Vector2i(4, 16)],
		],
		"clutter": [],
		"detail": D,
		"lights": LT,
		"signs": SG,
		"light_zones": [
			[18, 27, 21, 31, Color(1.0, 0.86, 0.64)],
			[9, 6, 30, 27, Color(1.0, 0.5, 0.36)],
			[13, 10, 26, 23, Color(0.55, 0.9, 1.0)],
			[3, 11, 8, 17, Color(0.7, 0.9, 1.0)],
			[13, 2, 18, 6, Color(0.95, 0.95, 0.85)],
			[30, 14, 33, 19, Color(0.5, 1.0, 0.7)],
		],
		"checkpoints": [
			[1, [Vector2i(21, 9), Vector2i(22, 9)], Vector2i(21, 8), PI],
			[2, [Vector2i(27, 16), Vector2i(27, 17)], Vector2i(28, 16), -PI * 0.5],
		],
		"spawners": [],
		"stations": [Vector2i(8, 12), Vector2i(29, 23)],
		"genes": [Vector2i(14, 5), Vector2i(26, 10), Vector2i(13, 23), Vector2i(31, 15)],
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
	var rooms := [
		[18, 28, 21, 31, "M"],                                   # arrival lobby
		[10, 7, 28, 7, "#"], [10, 26, 28, 26, "#"], [10, 7, 10, 26, "#"],   # the ring (a U)
		[29, 9, 29, 24, "#"],                                    # its sealed-off east side
		[13, 10, 26, 23, "M"],                                   # the reactor hall
		[21, 8, 22, 9, "M"], [19, 24, 20, 25, "M"], [11, 16, 12, 17, "M"], [27, 16, 28, 17, "M"],   # bays
		[4, 12, 8, 16, "T"], [14, 3, 17, 5, "T"],                # coolant control, lockers
		[31, 15, 32, 18, "M"],                                   # the east lift
	]
	for r in rooms:
		for z in range(int(r[1]) - 1, int(r[3]) + 2):
			for x in range(int(r[0]) - 1, int(r[2]) + 2):
				if "#MTR".contains(g[z][x]):
					g[z][x] = r[4]
	for r in rooms:
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				g[z][x] = "."
	for c in [[19, 27], [20, 27], [9, 14], [15, 6], [30, 16]]:
		g[c[1]][c[0]] = "D"
	g[17][32] = "X"
	g[30][19] = "P"
	var out: Array = []
	for row in g:
		out.append("".join(PackedStringArray(row)))
	return out


static func cm(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(x * C, y, z * C)


# ---------------------------------------------------------------- spaces ----
static func _lobby() -> void:
	# x 45..55, z 70..80; the lift we came down in at the south end
	var warm := Color(1.0, 0.85, 0.6)
	for xx in [45.6, 54.4]:
		box(Vector3(xx, 1.8, 78.2), Vector3(0.25, 3.6, 3.4), "gunmetal")
	box(Vector3(50.0, 3.35, 78.2), Vector3(9.0, 0.3, 3.4), "gunmetal")
	box(Vector3(50.0, 3.15, 76.7), Vector3(8.6, 0.3, 0.12), "metal")      # the lift gate, rolled up
	box(Vector3(50.0, 0.05, 78.6), Vector3(8.6, 0.1, 2.6), "grate")
	box(Vector3(50.0, 3.0, 76.5), Vector3(8.8, 0.12, 0.2), "glow:ffb040")
	label(Vector3(50.0, 2.75, 76.4), 180.0, "LIFT 7-R  -  OUT OF SERVICE", Color(1.0, 0.6, 0.3))
	fixture(Vector3(50.0, 3.55, 73.5), 0.5, 2.4, warm, true, 9.0)
	label(Vector3(50.0, 2.6, 70.05), 0.0, "REACTOR LEVEL  R1", Color(1.0, 0.82, 0.3), 0.006)
	box(Vector3(45.35, 0.45, 73.0), Vector3(0.6, 0.08, 3.0), "planks", true)
	hazard(Vector3(47.5, 0.0, 70.3), Vector3(52.5, 0.0, 70.3), 0.34)


static func _ring() -> void:
	var red := Color(1.0, 0.25, 0.15)
	# emergency lamps round the ring (real light every other one)
	var spots := [[13.0, 7.0, 1], [17.5, 7.0, 0], [22.0, 7.0, 1], [26.5, 7.0, 0],
		[13.0, 26.0, 1], [17.0, 26.0, 0], [23.0, 26.0, 1], [27.0, 26.0, 0],
		[10.0, 10.5, 1], [10.0, 14.5, 0], [10.0, 19.5, 1], [10.0, 23.5, 0],
		[29.0, 11.5, 1], [29.0, 20.5, 1]]
	for s in spots:
		var p := cm(float(s[0]) + 0.5, float(s[1]) + 0.5, 2.85)
		box(p, Vector3(0.3, 0.12, 0.3), "glow:" + red.to_html(false))
		box(p + Vector3(0, 0.08, 0), Vector3(0.4, 0.06, 0.4), "gunmetal")
		light(p - Vector3(0, 0.4, 0), red if int(s[2]) == 1 else Color(1.0, 0.55, 0.35), 8.5)
	# sealed blast doors where the ring used to go on round the east side
	for zz in [7, 26]:
		var f := cm(29.0, zz + 0.5, 0.0) - Vector3(0.06, 0, 0)
		box(f + Vector3(0, 1.45, 0), Vector3(0.12, 2.9, 2.3), "rust")
		for k in 5:
			box(f + Vector3(-0.08, 0.3 + k * 0.55, 0), Vector3(0.05, 0.22, 2.2), "paint" if k % 2 == 0 else "gunmetal")
		box(f + Vector3(-0.09, 2.7, 0.9), Vector3(0.04, 0.16, 0.16), "glow:ff2010")
		label(f + Vector3(-0.1, 2.45, 0), -90.0, "SEALED  -  CONTAINMENT", Color(1.0, 0.3, 0.2))
	# warm work lights mark the way on: the north bay
	bulkhead(cm(21.0, 7.02, 2.3), Vector3(0, 0, 1), Color(1.0, 0.8, 0.5), true, 8.0)
	label(cm(22.0, 7.03, 2.6), 0.0, "CORE ACCESS  v", Color(1.0, 0.82, 0.3))
	label(cm(10.03, 14.5, 2.2), 90.0, "COOLANT CONTROL  >", Color(0.6, 0.9, 1.0))
	label(cm(16.6, 7.012, 2.3), 0.0, "LOCKERS", Color(0.9, 0.9, 0.8))
	# scorch and debris: something came round the ring this way
	box(cm(11.0, 22.0, 0.15), Vector3(0.9, 0.3, 1.4), "concrete", false, Vector3(0, 25, 8))
	box(cm(25.0, 7.5, 0.12), Vector3(1.1, 0.24, 0.6), "rust", false, Vector3(0, -30, 0))


static func _bays() -> void:
	# headers over each bay's open side, from the bay ceiling (3) to the hall's (10)
	box(Vector3(55.0, 6.5, 25.0), Vector3(5.6, 7.0, 0.4), "metal", true)
	box(Vector3(50.0, 6.5, 60.0), Vector3(5.6, 7.0, 0.4), "metal", true)
	box(Vector3(32.5, 6.5, 42.5), Vector3(0.4, 7.0, 5.6), "metal", true)
	box(Vector3(67.5, 6.5, 42.5), Vector3(0.4, 7.0, 5.6), "metal", true)
	# the south bay is a viewing window: parapet, armoured glass, mullions
	box(Vector3(50.0, 0.5, 60.25), Vector3(5.0, 1.0, 0.3), "metal", true)
	box(Vector3(50.0, 1.03, 60.35), Vector3(5.0, 0.06, 0.5), "gunmetal", true)
	box(Vector3(50.0, 2.0, 60.15), Vector3(5.0, 2.0, 0.06), "glass", true)
	for xx in [47.5, 50.0, 52.5]:
		box(Vector3(xx, 2.0, 60.15), Vector3(0.14, 2.0, 0.2), "gunmetal", true)
	label(Vector3(50.0, 0.7, 60.42), 0.0, "REACTOR HALL", Color(0.6, 0.95, 1.0))
	# the north bay: hazard edge at the top of the stair
	hazard(Vector3(52.6, 0.0, 24.7), Vector3(57.4, 0.0, 24.7), 0.3)
	fixture(Vector3(55.0, 2.94, 22.5), 0.4, 1.6, Color(1.0, 0.85, 0.6), true, 9.0)
	# the east bay: the way out, lit green
	fixture(Vector3(70.0, 2.94, 42.5), 1.6, 0.4, Color(0.5, 1.0, 0.7), true, 9.0)
	label(Vector3(70.0, 2.4, 40.03), 0.0, "EAST LIFT  >", Color(0.5, 1.0, 0.7))


static func _hall() -> void:
	# hall x 32.5..67.5, z 25..60, floor -6, ceiling 10
	var y := HALL
	var core := Color(0.35, 0.95, 1.0)
	var cx := 50.0
	var cz := 42.5
	# the core: plinth, shroud, glowing bands, a crown up into the ceiling
	FAR = true
	cyl(Vector3(cx, y + 0.5, cz), 9.0, 1.0, "concrete", "y", true)
	cyl(Vector3(cx, y + 1.2, cz), 7.4, 0.4, "gunmetal", "y", true)
	cyl(Vector3(cx, y + 6.0, cz), 6.0, 9.6, "metal", "y", true)
	for k in 6:
		cyl(Vector3(cx, y + 2.2 + k * 1.5, cz), 6.3, 0.22, "gunmetal")
		cyl(Vector3(cx, y + 2.6 + k * 1.5, cz), 6.12, 0.1, "glow:" + core.to_html(false))
	cyl(Vector3(cx, y + 11.2, cz), 7.0, 0.8, "gunmetal")
	cyl(Vector3(cx, y + 13.5, cz), 2.4, 4.0, "metal")
	FAR = false
	light(Vector3(cx, y + 4.0, cz - 5.0), core, 14.0)
	light(Vector3(cx, y + 4.0, cz + 5.0), core, 14.0)
	light(Vector3(cx - 9.0, y + 9.0, cz), core, 14.0)
	light(Vector3(cx + 9.0, y + 9.0, cz), core, 14.0)
	# coolant lines from the core out to the walls along the floor
	for a in [0.0, 90.0, 180.0, 270.0]:
		var dv := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var e := Vector3(cx, y + 0.35, cz) + dv * 4.6
		var f := Vector3(cx, y + 0.35, cz) + Vector3(dv.x * 16.5, 0, dv.z * 16.5)
		cyl((e + f) * 0.5, 0.5, (f - e).length(), "rust", "x" if absf(dv.x) > 0.5 else "z")
		for k in 3:
			cyl(e + (f - e) * (0.25 + k * 0.25), 0.62, 0.12, "gunmetal", "x" if absf(dv.x) > 0.5 else "z")
	# the blown bridge: torn ends hanging into the gap, wreckage below
	D.append({"t": "box", "p": [43.4, -0.6, 42.5], "s": [2.2, 0.2, 4.6], "r": [0, 0, -38], "m": "grate", "solid": false})
	D.append({"t": "box", "p": [56.6, -0.7, 42.5], "s": [2.4, 0.2, 4.6], "r": [0, 0, 42], "m": "grate", "solid": false})
	D.append({"t": "box", "p": [41.0, y + 0.4, 50.0], "s": [3.0, 0.2, 2.2], "r": [12, 30, 6], "m": "grate", "solid": true})
	D.append({"t": "box", "p": [58.5, y + 0.35, 35.0], "s": [2.6, 0.2, 2.0], "r": [-8, -20, 10], "m": "grate", "solid": true})
	# bridge supports down to the floor
	for xx in [34.5, 38.5, 59.5, 64.5]:
		for zz in [40.4, 44.6]:
			box(Vector3(xx, y + 2.9, zz), Vector3(0.3, 5.8, 0.3), "gunmetal", true)
	# hand rails down the open sides of each stair, with posts
	var tilt := -(90.0 - rad_to_deg(atan2(6.0, 12.5)))
	for st in [[52.55, 25.0], [57.45, 25.0], [62.55, 45.0]]:
		var xx: float = st[0]
		var z0: float = st[1]
		D.append({"t": "cyl", "p": [xx, y + 4.0, z0 + 6.25], "s": [0.06, 13.87, 0.06], "r": [tilt, 0, 0], "m": "metal", "solid": false})
		for k in 5:
			var zz := z0 + 1.25 + k * 2.5
			var fy := -(zz - z0) / 12.5 * 6.0
			box(Vector3(xx, fy + 0.5, zz), Vector3(0.06, 1.0, 0.06), "gunmetal")
	# floor: a hazard ring round the core, grated channels
	for k in 12:
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		var p0 := Vector3(cx + cos(a0) * 6.0, 0, cz + sin(a0) * 6.0)
		var p1 := Vector3(cx + cos(a1) * 6.0, 0, cz + sin(a1) * 6.0)
		var mid := (p0 + p1) * 0.5
		D.append({"t": "box", "p": [mid.x, y + 0.008, mid.z], "s": [(p1 - p0).length(), 0.012, 0.35], "r": [0, -rad_to_deg(atan2(p1.z - p0.z, p1.x - p0.x)), 0], "m": "paint", "solid": false})
	# low light at floor level so the fight reads
	light(Vector3(37.0, y + 3.0, 28.0), Color(0.6, 0.85, 1.0), 11.0)
	light(Vector3(63.0, y + 3.0, 57.0), Color(0.6, 0.85, 1.0), 11.0)
	light(Vector3(37.0, y + 3.0, 57.0), Color(1.0, 0.4, 0.25), 9.0)
	label(Vector3(50.0, y + 9.0, 59.8), 180.0, "R1  CORE", Color(0.6, 0.95, 1.0), 0.012)


static func _side_rooms() -> void:
	# coolant control: x 10..22.5, z 30..42.5, tanks and a console wall
	for p in [Vector3(12.0, 0, 32.0), Vector3(12.0, 0, 40.5)]:
		cyl(p + Vector3(0, 1.6, 0), 2.2, 3.2, "metal", "y", true)
		cyl(p + Vector3(0, 3.3, 0), 2.3, 0.2, "gunmetal")
		cyl(p + Vector3(0, 0.1, 0), 2.4, 0.2, "gunmetal")
		box(p + Vector3(1.15, 1.6, 0), Vector3(0.04, 0.8, 0.3), "glow:40d0ff")
		pipe(p + Vector3(0, 3.6, 0), p + Vector3(0, 3.6, 0) + Vector3(9.0, 0, 0), 0.18, "rust", Vector3(0, 4.0, 0))
	console(Vector3(19.0, 0, 41.8), 3.0, 0.0)
	fixture(Vector3(17.0, 3.94, 36.0), 1.4, 0.5, Color(0.8, 0.95, 1.0), true, 9.0)
	label(Vector3(16.25, 2.8, 30.05), 0.0, "COOLANT CONTROL", Color(0.6, 0.9, 1.0))
	# lockers: x 35..45, z 7.5..15
	for xx in [36.0, 38.0, 40.0, 42.0]:
		box(Vector3(xx, 0.95, 7.85), Vector3(1.9, 1.9, 0.6), "gunmetal", true)
		for k in [-0.6, 0.0, 0.6]:
			box(Vector3(xx + k, 1.0, 8.17), Vector3(0.55, 1.7, 0.03), "metal")
	box(Vector3(43.9, 0.45, 11.5), Vector3(0.5, 0.08, 3.0), "planks", true)
	fixture(Vector3(40.0, 2.94, 11.25), 1.2, 0.4, Color(0.95, 0.95, 0.85), true, 8.0)


static func _exit() -> void:
	# x 77.5..82.5, z 37.5..47.5
	fixture(Vector3(80.0, 2.94, 42.5), 0.5, 2.0, Color(0.5, 1.0, 0.7), true, 8.0)
	label(Vector3(82.45, 2.3, 42.5), -90.0, "LIFT 7-E  -  SURFACE", Color(0.5, 1.0, 0.7))
	hazard(Vector3(77.8, 0.0, 41.2), Vector3(77.8, 0.0, 43.8), 0.3)
