class_name Island
extends RefCounted
## The open-world island (no story): built from a seed into an ordinary level
## definition. A wobbly coastline in a shallow sea, rolling wooded hills, a
## mesa with a camp on top, a cliff plateau in the north with a lighthouse
## and the evac pad, a fishing village, a soldier compound with a watchtower
## and container yard, overgrown ruins with an ooze pit, a jetty at the
## landing beach, and monsters roaming the woods in between.

const N := 112
const C := Vector2(56.0, 57.0)
const R := 43.0
const SEA_Y := -2.2   # (below every inland hollow: the sea mustn't flood them)

static var _def := {}
static var _nz: FastNoiseLite


## Normalised distance from the island's centre (< 1: land, > 1: sea), with
## a ragged coast. Shared with the terrain builder so both agree.
static func coast(x: float, z: float) -> float:
	if _nz == null:
		_nz = FastNoiseLite.new()
		_nz.seed = 4242
		_nz.frequency = 0.05
		_nz.fractal_octaves = 3
	var d := Vector2(x, z).distance_to(C) / R
	return d * (1.0 - 0.2 * _nz.get_noise_2d(x, z))


static func def() -> Dictionary:
	if _def.is_empty():
		_def = _Gen.new().make()
	return _def


class _Gen:
	var g: Array = []   # rows of single-character strings
	var used := {}      # Vector2i -> true (taken by a feature)
	var rng := RandomNumberGenerator.new()
	var structures: Array = []
	var units: Array = []
	var heights: Array = []
	var tall: Array = []
	var floors: Array = []
	var lamps: Array = []
	var clutter: Array = []
	var extra: Array = []
	var paths: Array = []
	var genes: Array = []
	var stations: Array = []
	var zones: Array = []
	var landmarks: Array = []

	func put(x: int, z: int, c: String) -> void:
		if x > 0 and z > 0 and x < N - 1 and z < N - 1:
			g[z][x] = c

	func at(x: int, z: int) -> String:
		return g[z][x]

	func land(x: int, z: int, lim := 0.8) -> bool:
		return Island.coast(x + 0.5, z + 0.5) < lim

	## Is the whole rect on dry land and free?
	func open_rect(x0: int, z0: int, x1: int, z1: int, lim := 0.8) -> bool:
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				if used.has(Vector2i(x, z)) or not land(x, z, lim):
					return false
		return true

	func claim(x0: int, z0: int, x1: int, z1: int, margin := 1) -> void:
		for z in range(z0 - margin, z1 + margin + 1):
			for x in range(x0 - margin, x1 + margin + 1):
				used[Vector2i(x, z)] = true
		paths.append([x0 - margin, z0 - margin, x1 + margin, z1 + margin])

	## A walled room: wall char on the border, floor inside, doors, a lamp.
	func room(x0: int, z0: int, x1: int, z1: int, wall: String, doors: Array, lamp_at := Vector2i(-1, -1)) -> void:
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var edge := x == x0 or x == x1 or z == z0 or z == z1
				put(x, z, wall if edge else ".")
		for d in doors:
			put(d.x, d.y, "D")
		if lamp_at.x >= 0:
			put(lamp_at.x, lamp_at.y, "L")

	func unit(kind: String, x: int, z: int, hh := 0.0) -> void:
		units.append([kind, x, z, hh])

	# ------------------------------------------------------------ features --

	## A cottage: a free-standing house turned at its own angle, furnished,
	## someone (or something) inside.
	func cottage(x0: int, z0: int, wv: int, dv: int, door_side: String, wall: String, who := "", loot := "") -> void:
		var x1 := x0 + wv - 1
		var z1 := z0 + dv - 1
		var yaw := rng.randf_range(0.18, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
		var tex: String = {"B": "brick", "T": "concrete", "R": "planks", "M": "metal"}.get(wall, "planks")
		structures.append({"t": "house", "r": [x0, z0, x1, z1], "yaw": yaw, "door": door_side, "wall": tex,
			"roof": "rust" if rng.randf() < 0.6 else "planks", "floor": "planks"})
		var c0 := Vector2((x0 + x1 + 1) * 0.5, (z0 + z1 + 1) * 0.5)
		var rb := Basis(Vector3.UP, yaw)
		var hx := wv * 0.5 - 0.75
		var hz := dv * 0.5 - 0.75
		var spot := func(fx: float, fz: float) -> Vector2:
			var q: Vector3 = rb * Vector3(fx * hx, 0, fz * hz)
			return c0 + Vector2(q.x, q.z)
		# furniture against the back wall, a box or two
		var back := -1.0 if door_side == "s" else 1.0
		for f in [["cabinet", -0.6, back * 0.85], ["desk", 0.4, back * 0.7], ["chair", 0.4, back * 0.2], ["cardboard", -0.7, -back * 0.5], ["can", 0.1, 0.0]]:
			if door_side in ["e", "w"]:
				extra.append([f[0], spot.call(float(f[2]) * (1.0 if door_side == "w" else -1.0), float(f[1]))])
			else:
				extra.append([f[0], spot.call(float(f[1]), float(f[2]))])
		if who != "":
			var p: Vector2 = spot.call(-0.2, 0.1)
			units.append([who, p.x, p.y, 0.0])
		if loot != "":
			var p2: Vector2 = spot.call(0.6, -0.3)
			units.append([loot, p2.x, p2.y, 0.0])
		claim(x0, z0, x1, z1, 2)

	func village(cx: int, cz: int) -> void:
		landmarks.append(["VILLAGE", Vector2i(cx, cz)])
		var spots := [[-10, -8, 5, 4, "s"], [-2, -9, 6, 4, "s"], [5, -8, 4, 4, "s"], [-11, 4, 5, 4, "n"], [-3, 4, 5, 5, "n"],
			[5, 5, 4, 4, "n"], [10, -2, 4, 4, "w"]]
		var walls := ["B", "B", "R", "T", "B", "R", "T"]
		var i := 0
		for s in spots:
			var x0: int = cx + int(s[0])
			var z0: int = cz + int(s[1])
			var m := 1
			if open_rect(x0 - m, z0 - m, x0 + int(s[2]) + m - 1, z0 + int(s[3]) + m - 1, 0.86):
				cottage(x0, z0, int(s[2]), int(s[3]), str(s[4]), walls[i],
					["husk", "warden", "crawler", "husk", "warden", "", "husk"][i], ["health", "ammo", "grenade", "ammo", "armor", "health", ""][i])
			i += 1
		# the lane through the middle: dirt, a well, barrels, a cart of crates
		floors.append([cx - 13, cz - 2, cx + 9, cz + 2, "dirt"])
		paths.append([cx - 13, cz - 2, cx + 9, cz + 2])
		structures.append({"t": "block", "r": [cx - 1, cz - 1, cx, cz], "h": 0.9, "tex": "brick", "band": false})
		for p in [[-6, -1, "barrel"], [5, 1, "crate"], [6, 1, "crate"], [-9, 1, "barrel"], [3, -2, "cardboard"],
				[-11, 0, "saw"], [-10, 0, "saw"], [8, -1, "pipe"], [8, 0, "pipe"], [1, 2, "canister"], [-4, -2, "shockcell"]]:
			extra.append([p[2], Vector2i(cx + int(p[0]), cz + int(p[1]))])
		unit("warden", cx - 4, cz)
		unit("warden", cx + 4, cz + 1)
		genes.append(Vector2i(cx + 2, cz - 1))
		stations.append(Vector2i(cx - 3, cz + 1))

	## The soldier compound: a two-room bunker, a container yard, a watchtower.
	func compound(cx: int, cz: int) -> void:
		landmarks.append(["COMPOUND", Vector2i(cx, cz)])
		var x0 := cx - 7
		var z0 := cz - 5
		room(x0, z0, x0 + 13, z0 + 9, "M", [Vector2i(x0 + 3, z0 + 9), Vector2i(x0 + 13, z0 + 4)], Vector2i(x0 + 3, z0 + 3))
		for z in range(z0 + 1, z0 + 9):
			put(x0 + 7, z, "M")
		put(x0 + 7, z0 + 4, "D")
		put(x0 + 10, z0 + 3, "L")
		put(x0 + 10, z0 + 6, "L")
		zones.append([x0 + 1, z0 + 1, x0 + 12, z0 + 8, Color(1.0, 0.85, 0.65)])
		floors.append([x0 + 1, z0 + 1, x0 + 12, z0 + 8, "concrete"])
		clutter.append([x0 + 1, z0 + 1, x0 + 6, z0 + 8, [["desk", 2], ["chair", 3], ["cabinet", 2], ["can", 3]]])
		clutter.append([x0 + 8, z0 + 1, x0 + 12, z0 + 8, [["crate", 3], ["block", 2], ["pipe", 2]]])
		unit("warden", x0 + 2, z0 + 6)
		unit("shield", x0 + 10, z0 + 5)
		unit("ammo", x0 + 5, z0 + 2)
		unit("armor", x0 + 11, z0 + 7)
		unit("smg", x0 + 9, z0 + 2)
		claim(x0, z0, x0 + 13, z0 + 9, 2)
		# the yard to the south: containers, one climbable
		var yz := z0 + 12
		structures.append({"t": "block", "r": [x0, yz, x0 + 1, yz + 3], "h": 2.6, "tex": "rust"})
		structures.append({"t": "block", "r": [x0 + 4, yz + 1, x0 + 7, yz + 2], "h": 2.6, "tex": "metal"})
		structures.append({"t": "block", "r": [x0 + 4, yz + 3, x0 + 5, yz + 3], "h": 5.2, "tex": "rust"})
		structures.append({"t": "ramp", "r": [x0 + 8, yz + 1, x0 + 11, yz + 2], "up": "w", "h0": 0.0, "h1": 2.6, "tex": "planks"})
		structures.append({"t": "block", "r": [x0 + 10, yz + 5, x0 + 13, yz + 6], "h": 2.6, "tex": "rust"})
		floors.append([x0 - 1, yz - 1, x0 + 14, yz + 7, "concrete"])
		unit("warden", x0 + 5, yz + 1, 2.6)
		unit("warden", x0 + 2, yz + 5)
		unit("marksman", x0 + 12, yz + 5, 2.6)
		unit("grenade", x0 + 6, yz + 5)
		extra.append(["barrel", Vector2i(x0 + 3, yz)])
		extra.append(["barrel", Vector2i(x0 + 3, yz + 1)])
		extra.append(["crate", Vector2i(x0 + 9, yz + 4)])
		for t in [["canister", 2, yz + 4], ["canister", 3, yz + 4], ["canister", 8, yz + 6], ["shockcell", 6, yz + 4],
				["shockcell", 11, yz + 3], ["pipe", 1, yz + 5], ["pipe", 9, yz], ["saw", 12, yz + 1]]:
			extra.append([t[0], Vector2i(x0 + int(t[1]), int(t[2]))])
		claim(x0 - 1, yz - 1, x0 + 14, yz + 7, 1)
		# watchtower at the corner
		var tx := x0 + 16
		var tz := z0 - 1
		tower(tx, tz, 6.0)
		unit("marksman", tx + 1, tz + 1, 6.0)

	## A platform on legs with a ramp up its south side.
	func tower(tx: int, tz: int, hh: float) -> void:
		structures.append({"t": "platform", "r": [tx, tz, tx + 2, tz + 2], "h": hh, "tex": "grate"})
		var n := int(ceilf(hh / 0.65))
		structures.append({"t": "ramp", "r": [tx + 1, tz + 3, tx + 1, tz + 2 + n], "up": "n", "h0": 0.0, "h1": hh, "tex": "grate"})
		claim(tx, tz, tx + 2, tz + 2 + n, 1)

	## A flat-topped rock with a camp on it, stairs cut into one side.
	func mesa(x0: int, z0: int, x1: int, z1: int, hh: float) -> void:
		landmarks.append(["MESA CAMP", Vector2i((x0 + x1) / 2, (z0 + z1) / 2)])
		heights.append([x0, z0, x1, z1, hh, "rock"])
		var mx := (x0 + x1) / 2
		structures.append({"t": "ramp", "r": [mx - 1, z1 + 1, mx, z1 + 4], "up": "n", "h0": 0.0, "h1": hh, "steps": true, "tex": "concrete"})
		# the camp: crates for cover, a lookout, supplies
		structures.append({"t": "block", "r": [mx - 3, z0 + 3, mx - 2, z0 + 3], "h": 1.1, "tex": "crate"})
		structures.append({"t": "block", "r": [mx + 2, z0 + 5, mx + 2, z0 + 6], "h": 1.1, "tex": "crate"})
		structures.append({"t": "platform", "r": [x0 + 1, z0 + 1, x0 + 2, z0 + 2], "h": 2.4, "tex": "planks"})
		structures.append({"t": "ramp", "r": [x0 + 3, z0 + 1, x0 + 5, z0 + 1], "up": "w", "h0": 0.0, "h1": 2.4, "tex": "planks"})
		unit("warden", mx, z0 + 4)
		unit("warden", mx - 2, z0 + 6)
		unit("marksman", x0 + 1, z0 + 1, 2.4)
		unit("rifle", mx + 1, z0 + 2)
		unit("health", mx - 1, z0 + 2)
		extra.append(["barrel", Vector2i(x1 - 1, z0 + 1)])
		extra.append(["canister", Vector2i(x1 - 2, z0 + 1)])
		extra.append(["canister", Vector2i(x0 + 4, z1 - 1)])
		extra.append(["shockcell", Vector2i(mx + 2, z1 - 2)])
		extra.append(["pipe", Vector2i(mx - 3, z1 - 1)])
		extra.append(["crate", Vector2i(x1 - 1, z1 - 1)])
		genes.append(Vector2i(x1 - 2, z0 + 2))
		claim(x0, z0, x1, z1 + 4, 2)

	## The northern plateau: lighthouse, radio hut, the evac pad.
	func headland(x0: int, z0: int, x1: int, z1: int, hh: float) -> void:
		landmarks.append(["LIGHTHOUSE", Vector2i(x0 + 3, z0 + 2)])
		# a green hill (no cliffs): walk up any side
		heights.append([x0, z0, x1, z1, hh, "smooth"])
		var mx := (x0 + x1) / 2
		# lighthouse: a tall tower with a gallery at the top and a lamp
		var lx := x0 + 3
		var lz := z0 + 2
		structures.append({"t": "block", "r": [lx, lz, lx + 1, lz + 1], "h": 13.0, "tex": "brick", "band": false})
		structures.append({"t": "platform", "r": [lx - 1, lz - 1, lx + 2, lz + 2], "h": 9.0, "tex": "grate"})
		structures.append({"t": "ramp", "r": [lx + 3, lz - 1, lx + 15, lz - 1], "up": "w", "h0": 0.0, "h1": 9.0, "tex": "grate"})
		lamps.append([lx + 3, lz - 1, 12.8])
		unit("marksman", lx - 1, lz + 2, 9.0)
		unit("armor", lx + 2, lz - 1, 9.0)
		unit("rifle", lx, lz - 1, 9.0)
		# radio hut
		var hx := mx + 1
		room(hx, z0 + 2, hx + 6, z0 + 6, "M", [Vector2i(hx + 3, z0 + 6)], Vector2i(hx + 3, z0 + 4))
		clutter.append([hx + 1, z0 + 3, hx + 5, z0 + 5, [["desk", 2], ["chair", 1], ["cabinet", 1]]])
		unit("warden", hx + 2, z0 + 4)
		unit("ammo", hx + 5, z0 + 3)
		stations.append(Vector2i(hx + 1, z0 + 5))
		extra.append(["shockcell", Vector2i(hx + 4, z0 + 4)])
		extra.append(["canister", Vector2i(x1 - 7, z1 - 1)])
		# the evac pad
		for z in range(z1 - 3, z1 - 1):
			for x in range(x1 - 5, x1 - 2):
				put(x, z, "X")
		floors.append([x1 - 6, z1 - 4, x1 - 2, z1 - 1, "hazard"])
		unit("shield", x1 - 6, z1 - 2)
		unit("warden", x1 - 3, z1 - 5)
		claim(x0, z0, x1, z1, 5)

	## A rolling hill: just ground (trees stay), nothing built on its slopes.
	func hill(x0: int, z0: int, x1: int, z1: int, hh: float) -> void:
		heights.append([x0, z0, x1, z1, hh, "smooth"])
		var m := int(ceilf(maxf(3.0, hh * 1.5)))
		for z in range(z0 - m, z1 + m + 1):
			for x in range(x0 - m, x1 + m + 1):
				used[Vector2i(x, z)] = true

	## Broken walls in the woods, an ooze pit, things moving in the dark.
	func ruins(cx: int, cz: int) -> void:
		landmarks.append(["RUINS", Vector2i(cx, cz)])
		var segs := [[-6, -5, 5, 0], [-6, -5, 0, 6], [2, -4, 6, 0], [-3, 3, 7, 0], [5, -1, 0, 5], [-8, 1, 0, 3]]
		for s in segs:
			var x := cx + int(s[0])
			var z := cz + int(s[1])
			var dx := 1 if int(s[2]) > 0 else 0
			var dz := 1 if int(s[3]) > 0 else 0
			var n := maxi(int(s[2]), int(s[3]))
			for i in n:
				# gaps where it fell down
				if rng.randf() < 0.22:
					continue
				put(x + dx * i, z + dz * i, "R")
		structures.append({"t": "block", "r": [cx - 2, cz - 1, cx - 1, cz - 1], "h": 0.8, "tex": "brick", "band": false})
		structures.append({"t": "block", "r": [cx + 1, cz + 1, cx + 1, cz + 2], "h": 1.3, "tex": "brick", "band": false})
		unit("husk", cx - 3, cz - 2)
		unit("husk", cx + 2, cz - 2)
		unit("brute", cx, cz + 1)
		unit("crawler", cx - 4, cz + 2)
		unit("grenade", cx - 1, cz)
		for t in [["pipe", -4, -1], ["pipe", -4, 0], ["pipe", 3, 2], ["saw", 0, -3], ["saw", 4, 3], ["shockcell", -2, 3]]:
			extra.append([t[0], Vector2i(cx + int(t[1]), cz + int(t[2]))])
		genes.append(Vector2i(cx + 3, cz - 1))
		claim(cx - 8, cz - 5, cx + 7, cz + 7, 1)

	func ooze_pit(x0: int, z0: int, x1: int, z1: int) -> void:
		landmarks.append(["OOZE PIT", Vector2i((x0 + x1) / 2, (z0 + z1) / 2)])
		heights.append([x0, z0, x1, z1, -1.8, "concrete"])
		structures.append({"t": "ramp", "r": [x0, z0, x0 + 1, z0 + 2], "up": "w", "h0": 0.0, "h1": 1.8, "steps": true, "tex": "concrete"})
		structures.append({"t": "ramp", "r": [x1 - 2, z1 - 1, x1, z1], "up": "s", "h0": 0.0, "h1": 1.8, "steps": true, "tex": "concrete"})
		floors.append([x0, z0, x1, z1, "rust"])
		unit("ooze_big", (x0 + x1) / 2, (z0 + z1) / 2)
		unit("ooze", x0 + 3, z1 - 2)
		unit("ooze_small", x1 - 2, z0 + 2)
		unit("medcase", x1 - 1, z0 + 1)
		claim(x0, z0, x1 + 1, z1 + 1, 1)

	## The landing: a jetty out into the sea from the start beach.
	func jetty(x: int, z: int) -> void:
		structures.append({"t": "platform", "r": [x - 1, z, x + 1, z + 9], "h": 0.35, "base": -4.0, "tex": "planks", "legs": "planks", "rail": true})
		structures.append({"t": "block", "r": [x, z + 7, x + 1, z + 8], "h": 1.5, "tex": "crate"})

	# -------------------------------------------------------------- make --

	func make() -> Dictionary:
		rng.seed = 90210
		for z in N:
			var row: Array = []
			for x in N:
				row.append("~" if x == 0 or z == 0 or x == N - 1 or z == N - 1 else ",")
			g.append(row)
		# the landing beach: the first dry cell north of the south shore
		var sx := 56
		var sz := N - 2
		while sz > 0 and Island.coast(sx + 0.5, sz + 0.5) > 0.9:
			sz -= 1
		jetty(sx, sz + 1)
		landmarks.append(["LANDING", Vector2i(sx, sz)])
		put(sx, sz - 1, "P")
		claim(sx - 3, sz - 3, sx + 3, sz + 1, 0)
		paths.append([sx - 2, sz - 8, sx + 2, sz + 1])
		units.append(["ammo", sx + 2, sz - 2, 0.0])
		units.append(["health", sx - 2, sz - 2, 0.0])
		extra.append(["crate", Vector2i(sx + 3, sz - 1)])
		extra.append(["crate", Vector2i(sx + 3, sz)])
		# something for the tether straight away
		extra.append(["pipe", Vector2i(sx - 2, sz - 1)])
		extra.append(["pipe", Vector2i(sx - 2, sz)])
		extra.append(["saw", Vector2i(sx - 3, sz - 1)])
		extra.append(["canister", Vector2i(sx + 2, sz - 3)])
		# the big pieces, roughly where they belong (nudged if the coast says no)
		var spots := [
			["headland", 46, 25, 20, 8],
			["mesa", 72, 37, 10, 8],
			["compound", 69, 63, 0, 0],
			["village", 37, 70, 0, 0],
			["ruins", 36, 42, 0, 0],
			["pit", 48, 50, 7, 6],
		]
		for s in spots:
			var placed := false
			for tries in 60:
				var ox := 0 if tries == 0 else rng.randi_range(-4, 4)
				var oz := 0 if tries == 0 else rng.randi_range(-4, 4)
				var x: int = int(s[1]) + ox
				var z: int = int(s[2]) + oz
				match s[0]:
					"headland":
						if open_rect(x - 1, z - 1, x + int(s[3]) + 5, z + int(s[4]) + 5, 0.88):
							headland(x, z, x + int(s[3]), z + int(s[4]), 3.0)
							placed = true
					"mesa":
						if open_rect(x - 2, z - 2, x + int(s[3]) + 2, z + int(s[4]) + 6):
							mesa(x, z, x + int(s[3]), z + int(s[4]), 4.5)
							placed = true
					"compound":
						if open_rect(x - 9, z - 8, x + 12, z + 15, 0.86):
							compound(x, z)
							placed = true
					"village":
						if open_rect(x - 2, z - 2, x + 2, z + 2, 0.7):
							village(x, z)
							placed = true
					"ruins":
						if open_rect(x - 9, z - 6, x + 8, z + 8, 0.86):
							ruins(x, z)
							placed = true
					"pit":
						if open_rect(x - 1, z - 1, x + int(s[3]) + 2, z + int(s[4]) + 2):
							ooze_pit(x, z, x + int(s[3]), z + int(s[4]))
							placed = true
				if placed:
					break
			if not placed:
				push_warning("island: no room for " + str(s[0]))
		# hunters' cabins and camps in the woods

		var cab := 0
		for tries in 800:
			if cab >= 5:
				break
			var x := rng.randi_range(14, N - 22)
			var z := rng.randi_range(14, N - 22)
			var wv := rng.randi_range(4, 5)
			var dv := rng.randi_range(3, 4)
			if open_rect(x - 2, z - 2, x + wv + 1, z + dv + 1, 0.85):
				cottage(x, z, wv, dv, ["s", "n", "e", "w"][cab % 4], ["B", "R", "T", "B", "M"][cab],
					["warden", "husk", "crawler", "hunter", "warden"][cab], ["ammo", "health", "grenade", "armor", "shotgun"][cab])
				cab += 1
		var camp := 0
		for tries in 200:
			if camp >= 4:
				break
			var x := rng.randi_range(12, N - 16)
			var z := rng.randi_range(12, N - 16)
			if not open_rect(x - 1, z - 1, x + 6, z + 5, 0.8):
				continue
			structures.append({"t": "block", "r": [x, z, x + 1, z], "h": 1.1, "tex": "crate"})
			structures.append({"t": "block", "r": [x + 4, z + 2, x + 4, z + 3], "h": 1.1, "tex": "crate"})
			structures.append({"t": "block", "r": [x + 1, z + 4, x + 2, z + 4], "h": 0.7, "tex": "planks"})
			extra.append(["barrel", Vector2i(x + 5, z)])
			extra.append(["cardboard", Vector2i(x + 2, z + 2)])
			extra.append([["pipe", "saw", "canister", "shockcell"][camp % 4], Vector2i(x + 5, z + 4)])
			extra.append([["saw", "pipe", "pipe", "canister"][camp % 4], Vector2i(x, z + 3)])
			floors.append([x - 1, z - 1, x + 6, z + 5, "dirt"])
			unit(["warden", "husk", "warden", "brute"][camp], x + 2, z + 1)
			unit(["warden", "crawler", "shield", "husk"][camp], x + 3, z + 3)
			unit(["ammo", "medcase", "grenade", "ammo"][camp], x + 1, z + 2)
			claim(x - 1, z - 1, x + 6, z + 5, 1)
			camp += 1
		# rolling hills between the landmarks
		var hills := 0
		for tries in 300:
			if hills >= 4:
				break
			var sw := rng.randi_range(4, 9)
			var sd := rng.randi_range(4, 8)
			var hh := rng.randf_range(2.5, 5.5)
			var m := int(ceilf(hh * 1.5))
			var x := rng.randi_range(12, N - 22)
			var z := rng.randi_range(12, N - 22)
			if open_rect(x - m, z - m, x + sw + m, z + sd + m, 0.8):
				hill(x, z, x + sw, z + sd, hh)
				hills += 1
		# lone towers, boulders and stashes about the hills

		for i in 4:
			for tries in 30:
				var x := rng.randi_range(14, N - 18)
				var z := rng.randi_range(14, N - 18)
				if open_rect(x - 1, z - 1, x + 3, z + 13, 0.78):
					tower(x, z, 5.0)
					unit("marksman" if i % 2 == 0 else "warden", x + 1, z + 1, 5.0)
					unit(["ammo", "grenade", "health", "armor"][i], x, z + 2, 5.0)
					break
		# the wild: packs of monsters in the woods, a few patrols, supplies
		var packs := 0
		for tries in 400:
			if packs >= 16:
				break
			var x := rng.randi_range(8, N - 9)
			var z := rng.randi_range(8, N - 9)
			if not open_rect(x - 1, z - 1, x + 1, z + 1, 0.85):
				continue
			if Vector2(x, z).distance_to(Vector2(sx, sz)) < 16.0:
				continue
			var kinds: Array = [["husk", "husk"], ["crawler", "crawler", "crawler"], ["husk", "brute"], ["warden", "warden"], ["ooze"], ["hunter"], ["crawler", "husk"], ["shield", "warden"]][packs % 8]
			var k := 0
			for kd in kinds:
				unit(kd, x + k % 2, z + k / 2)
				k += 1
			used[Vector2i(x, z)] = true
			packs += 1
		var stash := 0
		for tries in 400:
			if stash >= 22:
				break
			var x := rng.randi_range(8, N - 9)
			var z := rng.randi_range(8, N - 9)
			if not open_rect(x, z, x, z, 0.88):
				continue
			unit(["ammo", "health", "ammo", "grenade", "armor", "ammo", "health", "smg", "shotgun", "medcase", "ammo"][stash % 11], x, z)
			if stash % 3 == 0:
				extra.append(["crate", Vector2i(x + 1, z)])
			if stash % 4 == 1:
				extra.append(["barrel", Vector2i(x, z + 1)])
			used[Vector2i(x, z)] = true
			stash += 1
		for tries in 200:
			if genes.size() >= 9:
				break
			var x := rng.randi_range(8, N - 9)
			var z := rng.randi_range(8, N - 9)
			if open_rect(x, z, x, z, 0.85):
				genes.append(Vector2i(x, z))
				used[Vector2i(x, z)] = true
		# everything else: grass (sand-coloured mud along the shore, see "shore")
		floors.append([1, 1, N - 2, N - 2, "grass"])
		# tether toys lying about the woods
		var toys := 0
		for tries in 400:
			if toys >= 16:
				break
			var x := rng.randi_range(8, N - 9)
			var z := rng.randi_range(8, N - 9)
			if not open_rect(x, z, x, z, 0.82):
				continue
			extra.append([["pipe", "saw", "canister", "pipe", "shockcell", "saw"][toys % 6], Vector2i(x, z)])
			used[Vector2i(x, z)] = true
			toys += 1
		var rows: Array = []
		for row in g:

			rows.append("".join(PackedStringArray(row)))
		return {
			"title": "THE ISLAND",
			"subtitle": "OPEN WORLD  -  NO STORY, NO RULES",
			"menu_name": "OPEN WORLD:  THE ISLAND",
			"blurb": "A big island to roam: woods, a village, a soldier compound, a mesa camp, ruins and a lighthouse. Reach the evac pad when you've had enough.",
			"objective": "EXPLORE THE ISLAND  -  EVAC PAD ON THE NORTH CLIFFS",
			"start_yaw": 0.0,
			"sandbox": false,
			"open_world": true,
			"roofs": true,
			"chunk": 14,
			"tsub": 2,
			"h_out": 4.2,
			"map": rows,
			"heights": heights,
			"tall": tall,
			"floors": floors,
			"structures": structures,
			"units": units,
			"lamps": lamps,
			"terrain": {"rect": [1, 1, N - 2, N - 2], "amp": 6.5, "seed": 57, "freq": 0.022, "island": {"depth": 7.0}},
			"water": [[1, 1, N - 2, N - 2, SEA_Y, -7.5]],
			"water_sky": Color(0.56, 0.7, 0.8),
			# sea haze: the far side of the island fades into the sky
			"fog": [Color(0.66, 0.76, 0.86), 0.0032, 0.0, 0.012],
			"sky": [Color(0.24, 0.47, 0.82), Color(0.68, 0.79, 0.9), 0.38],
			"woods": [[2, 2, N - 3, N - 3, 0.3]],
			"rocks": [[2, 2, N - 3, N - 3, 40]],
			"paths": paths,
			"clutter": clutter,
			"extra": extra,
			"checkpoints": [],
			"spawners": [],
			"stations": stations,
			"light_zones": zones,
			"genes": genes,
			"landmarks": landmarks,
			"free_helix": false,
		}
