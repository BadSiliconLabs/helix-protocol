class_name Yard7
extends Dress
## "Surface": the third hand-built level, outside at dusk (rules in reactor.gd).
##
##  - Goal first: out of the lift shed the radio mast and its red beacon
##    stand over the compound to the north-east, 25 m tall, seen all the way.
##  - Obvious way blocked: the road north is under a collapsed gantry that's
##    still burning; you can see the mast through the wreck, not reach it.
##  - Detour as the level: through the pump house, up to its mezzanine, out
##    on the pipe-rack catwalk, looking down on the container yard you're
##    about to fight through. Down the far stair, through the containers
##    (cover, flanks, a marksman on top), up the ramp to the mast.
##  - Contrast: open yard, cramped pump house, high catwalk, then the yard.

const W := 44
const H := 34
const DECK := 4.0
const MAST := 3.0


static func def() -> Dictionary:
	D = []
	LT = []
	SG = []
	var m := _map()
	_shed()
	_south_yard()
	_wreck()
	_pump_house()
	_catwalk()
	_north_yard()
	_compound()
	return {
		"title": "SURFACE",
		"subtitle": "SECTOR 7  -  PART 3",
		"menu_name": "SECTOR 7, PART 3:  SURFACE",
		"blurb": "Out at last, at dusk. The mast is right there; the road to it isn't.",
		"objective": "OBJECTIVE: REACH THE RADIO MAST",
		"start_yaw": 0.0,
		"sky": [Color(0.18, 0.22, 0.4), Color(0.98, 0.58, 0.36), 0.42],
		"fog": [Color(0.78, 0.56, 0.48), 0.0028, 0.0, 0.0],
		"sandbox": false,
		"dress": true,
		"no_pillars": true,
		"h_out": 6.0,
		"map": m,
		"heights": [
			[22, 21, 29, 22, DECK, "concrete"], [26, 20, 26, 20, DECK],
			[32, 2, 40, 10, MAST, "concrete"],
		],
		"tall": [[22, 21, 29, 22, 3.5], [22, 23, 29, 27, 7.5], [3, 29, 6, 31, 3.4]],
		"floors": [
			[3, 29, 6, 31, "grate"], [22, 21, 29, 27, "concrete"], [2, 18, 20, 28, "ground"],
			[9, 2, 12, 17, "concrete"], [13, 2, 30, 12, "ground"], [31, 2, 40, 10, "concrete"],
		],
		"structures": [
			{"t": "ramp", "r": [28, 23, 29, 26], "up": "n", "h0": 0.0, "h1": DECK, "tex": "grate", "steps": true},
			{"t": "platform", "r": [26, 8, 27, 19], "h": DECK, "tex": "grate", "rail": true},
			{"t": "ramp", "r": [26, 4, 27, 7], "up": "s", "h0": 0.0, "h1": DECK, "tex": "grate", "steps": true},
			{"t": "ramp", "r": [30, 5, 31, 7], "up": "e", "h0": 0.0, "h1": MAST, "tex": "concrete", "steps": true},
			# shipping containers in the north yard
			{"t": "block", "r": [15, 5, 17, 6], "h": 2.6, "tex": "rust"},
			{"t": "ramp", "r": [13, 6, 14, 6], "up": "e", "h0": 0.0, "h1": 2.6, "tex": "planks"},
			{"t": "block", "r": [20, 10, 22, 11], "h": 2.6, "tex": "metal"},
			{"t": "block", "r": [18, 9, 18, 11], "h": 2.6, "tex": "rust"},
			{"t": "block", "r": [22, 3, 22, 5], "h": 2.6, "tex": "metal"},
			{"t": "block", "r": [13, 9, 14, 9], "h": 2.6, "tex": "rust"},
		],
		"nav_block": [[9, 13, 12, 14], [36, 4, 38, 6], [24, 25, 25, 26], [17, 23, 17, 26], [27, 23, 27, 26], [30, 4, 31, 4], [30, 8, 31, 8]],
		"units": [
			["warden", 8, 22, 0.0], ["warden", 15, 25, 0.0], ["husk", 11, 18, 0.0], ["husk", 18, 19, 0.0],
			["husk", 24, 24, 0.0], ["husk", 26, 26, 0.0], ["warden", 23, 21, DECK - DECK],
			["warden", 14, 4, 0.0], ["warden", 19, 8, 0.0], ["warden", 23, 8, 0.0], ["warden", 19, 3, 0.0],
			["marksman", 16, 5, 2.6], ["husk", 28, 10, 0.0], ["husk", 14, 11, 0.0],
			["shield", 34, 6, 0.0], ["warden", 38, 3, 0.0], ["warden", 33, 9, 0.0],
			["health", 6, 29, 0.0], ["ammo", 3, 29, 0.0], ["shotgun", 19, 27, 0.0],
			["health", 22, 27, 0.0], ["armor", 29, 21, 0.0], ["grenade", 22, 21, 0.0],
			["ammo", 27, 9, DECK], ["rifle", 26, 18, DECK], ["health", 29, 3, 0.0], ["ammo", 13, 2, 0.0],
			["health", 40, 2, 0.0],
		],
		"extra": [
			["barrel", Vector2i(13, 22)], ["crate", Vector2i(14, 22)], ["crate", Vector2i(3, 19)],
			["barrel", Vector2i(19, 21)], ["crate", Vector2i(18, 8)], ["barrel", Vector2i(24, 8)],
			["crate", Vector2i(35, 9)], ["barrel", Vector2i(39, 4)],
		],
		"clutter": [],
		"detail": D,
		"lights": LT,
		"signs": SG,
		"light_zones": [
			[3, 29, 6, 31, Color(1.0, 0.85, 0.6)],
			[22, 21, 29, 27, Color(0.75, 0.9, 1.0)],
		],
		"checkpoints": [
			[1, [Vector2i(26, 20)], Vector2i(26, 19), 0.0],
			[2, [Vector2i(26, 4), Vector2i(27, 4)], Vector2i(26, 3), 0.0],
		],
		"spawners": [],
		"stations": [Vector2i(3, 31), Vector2i(29, 2)],
		"genes": [Vector2i(2, 27), Vector2i(29, 27), Vector2i(13, 2), Vector2i(40, 10)],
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
	# outdoor areas first, then buildings carved over them
	var outs := [
		[2, 18, 20, 28],            # south yard
		[9, 2, 12, 17],             # the road north (blocked by the wreck)
		[13, 2, 30, 12],            # north yard
		[26, 13, 27, 19],           # the alley under the catwalk
		[31, 2, 40, 10],            # the mast compound
	]
	for r in outs:
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				g[z][x] = ","
	# the lift shed and the pump house (indoor, metal walls)
	for r in [[3, 29, 6, 31], [22, 21, 29, 27]]:
		for z in range(int(r[1]) - 1, int(r[3]) + 2):
			for x in range(int(r[0]) - 1, int(r[2]) + 2):
				if g[z][x] == "#":
					g[z][x] = "M"
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				g[z][x] = "."
	# brick round the south yard, rusted sheet round the north yard
	for z in H:
		for x in W:
			if g[z][x] != "#":
				continue
			var near_out := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var nz: int = z + d.y
				if nx >= 0 and nz >= 0 and nx < W and nz < H and g[nz][nx] == ",":
					near_out = true
			if near_out:
				g[z][x] = "B" if z >= 17 else "M"
	# rock behind the compound and along the north edge: the hill
	for x in W:
		if g[0][x] == "#":
			g[0][x] = "C"
	for z in range(0, 12):
		if g[z][41] == "#":
			g[z][41] = "C"
	for c in [[4, 28], [5, 28], [21, 24], [26, 20]]:
		g[c[1]][c[0]] = "D"
	g[9][39] = "X"
	g[30][4] = "P"
	var out: Array = []
	for row in g:
		out.append("".join(PackedStringArray(row)))
	return out


static func cm(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(x * C, y, z * C)


# ---------------------------------------------------------------- spaces ----
static func _shed() -> void:
	# x 7.5..17.5, z 72.5..80: the lift we came up in
	box(Vector3(12.5, 3.2, 79.4), Vector3(9.0, 0.3, 1.2), "gunmetal")
	box(Vector3(12.5, 0.05, 79.0), Vector3(8.6, 0.1, 1.8), "grate")
	box(Vector3(12.5, 3.0, 78.05), Vector3(8.6, 0.25, 0.12), "metal")
	fixture(Vector3(12.5, 3.35, 75.5), 0.5, 2.0, Color(1.0, 0.85, 0.6), true, 8.0)
	label(Vector3(12.5, 2.6, 79.9), 180.0, "LIFT 7-E", Color(0.5, 1.0, 0.7))
	label(Vector3(12.5, 3.15, 72.55), 0.0, "SURFACE  -  YARD 3", Color(1.0, 0.82, 0.3))


static func _south_yard() -> void:
	var sodium := Color(1.0, 0.7, 0.4)
	# floodlight poles round the yard
	for p in [cm(3.5, 19.5), cm(19.5, 19.5), cm(19.5, 27.5), cm(8.5, 27.0)]:
		cyl(p + Vector3(0, 3.5, 0), 0.22, 7.0, "gunmetal", "y", true)
		box(p + Vector3(0, 7.1, 0), Vector3(1.4, 0.3, 0.5), "gunmetal")
		box(p + Vector3(0, 6.93, 0), Vector3(1.2, 0.05, 0.36), "glow:" + sodium.to_html(false))
		light(p + Vector3(0, 6.4, 0), sodium, 15.0)
	# a parked truck by the pump house (cover), jersey barriers
	box(cm(17.0, 24.5, 1.1), Vector3(2.4, 2.2, 5.5), "metal", true)
	box(cm(17.0, 26.6, 0.9), Vector3(2.4, 1.8, 2.0), "rust", true)
	box(cm(17.0, 27.4, 1.5), Vector3(2.2, 0.8, 0.05), "glass")
	for zz in [21.0, 23.4]:
		cyl(cm(16.55, zz, 0.45), 0.9, 0.4, "gunmetal", "x", true)
		cyl(cm(17.45, zz, 0.45), 0.9, 0.4, "gunmetal", "x", true)
	for b in [[5.0, 23.0, 0.0], [7.0, 20.5, 90.0], [13.5, 26.5, 0.0], [12.0, 19.0, 35.0]]:
		box(cm(b[0], b[1], 0.45), Vector3(2.4, 0.9, 0.5), "concrete", true, Vector3(0, b[2], 0))
	# the wall lamp over the pump house door: warm, the way on
	bulkhead(cm(20.97, 23.0, 2.6), Vector3(-1, 0, 0), Color(1.0, 0.82, 0.5), true, 8.0)
	label(cm(20.98, 24.5, 3.1), -90.0, "PUMP HOUSE 2", Color(1.0, 0.82, 0.3))


static func _wreck() -> void:
	# the road north, x 22.5..32.5, blocked at z 32.5..37.5 by a fallen gantry
	var fire := Color(1.0, 0.5, 0.15)
	D.append({"t": "box", "p": [27.5, 2.2, 34.5], "s": [12.0, 0.9, 0.9], "r": [0, 12, 18], "m": "rust", "solid": true})
	D.append({"t": "box", "p": [26.5, 1.0, 36.0], "s": [0.8, 0.8, 9.0], "r": [25, 70, 0], "m": "rust", "solid": true})
	D.append({"t": "box", "p": [29.0, 3.4, 33.6], "s": [0.6, 7.5, 0.6], "r": [0, 0, -55], "m": "gunmetal", "solid": true})
	D.append({"t": "box", "p": [24.5, 0.8, 33.0], "s": [3.0, 1.6, 2.2], "r": [0, 20, 8], "m": "metal", "solid": true})
	D.append({"t": "box", "p": [30.5, 0.7, 35.5], "s": [2.6, 1.4, 2.0], "r": [6, -15, 0], "m": "crate", "solid": true})
	# a chain-link fence line behind it (you see through, can't pass)
	for k in 5:
		box(Vector3(22.7 + k * 2.4, 1.5, 32.7), Vector3(0.08, 3.0, 0.08), "gunmetal", true)
	box(Vector3(27.5, 1.5, 32.7), Vector3(9.8, 2.8, 0.03), "grate", true)
	# fires
	for p in [Vector3(25.5, 0.4, 34.0), Vector3(28.8, 0.4, 36.2)]:
		box(p, Vector3(0.9, 0.5, 0.9), "glow:ff7a20")
		box(p + Vector3(0, 0.45, 0), Vector3(0.5, 0.5, 0.5), "glow:ffc040")
		light(p + Vector3(0, 1.0, 0), fire, 9.0)
	label(Vector3(27.5, 2.2, 32.75), 0.0, "ROAD CLOSED", Color(1.0, 0.4, 0.2))


static func _pump_house() -> void:
	# x 55..75, z 52.5..70; floor 0 to the south, the mezzanine (4) to the north
	var cold := Color(0.75, 0.9, 1.0)
	for p in [Vector3(60.0, 0, 64.0), Vector3(64.5, 0, 66.5)]:
		cyl(p + Vector3(0, 1.0, 0), 2.0, 2.0, "metal", "y", true)
		cyl(p + Vector3(0, 2.2, 0), 1.4, 0.4, "gunmetal", "y", true)
		cyl(p + Vector3(0, 0.1, 0), 2.4, 0.2, "concrete", "y", true)
		cyl(p + Vector3(0, 4.6, 0), 0.5, 4.4, "rust")
		cyl(p + Vector3(1.4, 1.0, 0), 0.6, 0.8, "rust", "x")
	pipe(Vector3(55.2, 6.2, 69.6), Vector3(74.8, 6.2, 69.6), 0.6, "rust", Vector3(0, 7.5, 0))
	pipe(Vector3(55.2, 6.9, 68.8), Vector3(74.8, 6.9, 68.8), 0.3, "metal", Vector3(0, 7.5, 0))
	# the mezzanine's edge rail and its supports
	railing(Vector3(55.3, DECK, 57.45), Vector3(69.8, DECK, 57.45), 1.05)
	for xx in [58.0, 63.0, 68.0]:
		box(Vector3(xx, DECK * 0.5, 57.3), Vector3(0.3, DECK, 0.3), "gunmetal", true)
	console(Vector3(60.0, DECK, 53.3), 2.4, 0.0)
	fixture(Vector3(62.0, 7.44, 63.0), 0.5, 3.0, cold, true, 12.0)
	fixture(Vector3(65.0, DECK + 3.44, 54.5), 1.4, 0.5, cold, true, 8.0)
	bulkhead(Vector3(65.0, DECK + 2.3, 52.55), Vector3(0, 0, 1), Color(1.0, 0.82, 0.5), false)
	label(Vector3(65.0, DECK + 2.7, 52.56), 0.0, "PIPE RACK ACCESS", Color(1.0, 0.82, 0.3))


static func _catwalk() -> void:
	# x 65..70, z 20..50 at 4: the big lines run alongside it, east
	for k in 3:
		var y := DECK + 0.6 + k * 0.75
		pipe(Vector3(70.4 + k * 0.05, y, 50.0), Vector3(70.4 + k * 0.05, y, 20.0), 0.55 - k * 0.12, "rust" if k != 1 else "metal")
	# trestles under the deck and the pipes
	for zz in [21.25, 28.75, 36.25, 43.75]:
		box(Vector3(70.4, (DECK + 2.4) * 0.5, zz), Vector3(0.3, DECK + 2.4, 0.3), "gunmetal", true)
		box(Vector3(68.75, DECK + 2.5, zz), Vector3(3.6, 0.2, 0.25), "gunmetal")
	for zz in [24.0, 34.0, 44.0]:
		bulkhead(Vector3(70.1, DECK + 1.6, zz), Vector3(-1, 0, 0), Color(1.0, 0.7, 0.4), true, 8.0)


static func _north_yard() -> void:
	var sodium := Color(1.0, 0.7, 0.4)
	for p in [cm(14.0, 3.0), cm(24.5, 10.5), cm(19.0, 8.5)]:
		cyl(p + Vector3(0, 3.5, 0), 0.22, 7.0, "gunmetal", "y", true)
		box(p + Vector3(0, 6.93, 0), Vector3(1.2, 0.05, 0.36), "glow:" + sodium.to_html(false))
		box(p + Vector3(0, 7.1, 0), Vector3(1.4, 0.3, 0.5), "gunmetal")
		light(p + Vector3(0, 6.4, 0), sodium, 15.0)
	# container doors and ribs so the blocks read as containers
	for c in [[15, 5, 17, 6], [20, 10, 22, 11], [22, 3, 22, 5], [13, 9, 14, 9], [18, 9, 18, 11]]:
		var x0 := float(c[0]) * C
		var x1 := (float(c[2]) + 1.0) * C
		var z0 := float(c[1]) * C
		var z1 := (float(c[3]) + 1.0) * C
		var along_x := (x1 - x0) >= (z1 - z0)
		var ln := (x1 - x0) if along_x else (z1 - z0)
		var n := int(ln / 0.6)
		for k in n:
			var t := (float(k) + 0.5) / n
			for sd in [0, 1]:
				if along_x:
					box(Vector3(lerpf(x0, x1, t), 1.3, z0 - 0.03 if sd == 0 else z1 + 0.03), Vector3(0.12, 2.5, 0.06), "gunmetal")
				else:
					box(Vector3(x0 - 0.03 if sd == 0 else x1 + 0.03, 1.3, lerpf(z0, z1, t)), Vector3(0.06, 2.5, 0.12), "gunmetal")
		box(Vector3((x0 + x1) * 0.5, 2.62, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.08, 0.06, z1 - z0 + 0.08), "gunmetal")
	label(cm(30.97, 6.0, 4.2), -90.0, "MAST  ^", Color(1.0, 0.82, 0.3))


static func _compound() -> void:
	# x 80..102.5, z 5..27.5 raised to 3: the mast, a radio hut, the pickup point
	var y := MAST
	var red := Color(1.0, 0.15, 0.1)
	var mx := 93.75
	var mz := 13.75
	var top := 30.0
	# four legs leaning in, cross braces every 3 m, a beacon on top
	FAR = true
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lean := 9.0
			D.append({"t": "box", "p": [mx + sx * 1.6, y + top * 0.5, mz + sz * 1.6], "s": [0.55, top, 0.55], "r": [-sz * lean * 0.35, 0, sx * lean * 0.35], "m": "gunmetal", "solid": true, "far": true})
	for k in 10:
		var hy := y + 1.5 + k * 3.0
		var half := 2.6 - k * 0.24
		for side in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
			for sg in [-1.0, 1.0]:
				var off: Vector3 = Vector3(side.z, 0, side.x) * half * sg
				box(Vector3(mx, hy, mz) + off, side * half * 2.0 + Vector3(0.25, 0.25, 0.25), "metal")
	box(Vector3(mx, y + top + 0.3, mz), Vector3(1.0, 0.4, 1.0), "gunmetal")
	cyl(Vector3(mx, y + top + 2.5, mz), 0.1, 4.0, "metal")
	cyl(Vector3(mx, y + top + 4.6, mz), 1.3, 1.0, "glow:" + red.to_html(false))
	light(Vector3(mx, y + top + 3.5, mz), red, 20.0)
	for k in 3:
		cyl(Vector3(mx, y + 9.0 + k * 7.0, mz), 0.9, 0.6, "glow:" + red.to_html(false))
	FAR = false
	# the radio hut, dishes on the mast
	box(Vector3(85.5, y + 1.4, 7.5), Vector3(4.0, 2.8, 3.5), "metal", true)
	box(Vector3(85.5, y + 2.9, 7.5), Vector3(4.4, 0.2, 3.9), "gunmetal")
	box(Vector3(85.5, y + 1.6, 9.26), Vector3(1.6, 0.6, 0.02), "glow:ffd080")
	for k in 2:
		D.append({"t": "cyl", "p": [mx + 1.2, y + 12.0 + k * 5.0, mz + 1.3], "s": [2.6, 0.2, 2.6], "r": [70, 40 + k * 90, 0], "m": "metal", "solid": false})
	# the pickup point: pad markings round the exit
	for k in 4:
		var a := TAU * k / 4.0
		paint(Vector3(98.75 + cos(a) * 2.0, y, 23.75 + sin(a) * 2.0), Vector3(98.75 + cos(a + TAU / 4.0) * 2.0, y, 23.75 + sin(a + TAU / 4.0) * 2.0), 0.18)
	label(Vector3(85.5, y + 2.4, 9.3), 0.0, "RELAY 3", Color(1.0, 0.82, 0.3))
	# floodlights on the compound
	for p in [Vector3(82.0, y, 25.0), Vector3(101.0, y, 6.0)]:
		cyl(p + Vector3(0, 3.5, 0), 0.22, 7.0, "gunmetal", "y", true)
		box(p + Vector3(0, 6.93, 0), Vector3(1.2, 0.05, 0.36), "glow:fff0d0")
		light(p + Vector3(0, 6.4, 0), Color(1.0, 0.92, 0.8), 15.0)
