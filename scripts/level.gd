class_name Level
extends Node3D
## Grid-based level: parses an ASCII map, builds merged meshes with baked
## per-vertex lighting (old-school lightmap look, very cheap on mobile),
## static collision, doors, and a BFS flow field for enemy navigation.
##
## Legend:
##   # concrete wall   M metal wall   T tiled wall   (space) solid
##   . indoor floor    , outdoor floor (open sky)    L floor + ceiling lamp
##   D door            X exit lift    P player start
##   w Warden (soldier)  h Husk (mutant)
##   + medkit  * suit cell  a ammo  n grenades  G SMG  S shotgun  K kinetic tether
##   c crate   b explosive barrel

const CELL := 2.5
const H_IN := 3.0
const H_OUT := 6.0
const SUN := Vector3(0.45, 0.8, 0.35)
## level meshes are split into CHUNK x CHUNK cell blocks so frustum culling
## works and no block is touched by more lights than a mobile GPU allows
const CHUNK := 4
## Render layers. Bit 1/2: indoor/outdoor (the sun only lights outdoor
## things). Bits 3..20: one per room colour, so a lamp only lights its own
## room and never leaks through a wall into the next one.
const VIS_IN := 1
const VIS_OUT := 2
const ROOM_BITS := 18
## rooms closer than this (cells) must not share a layer
const ROOM_SEP := 5
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIRS8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


var w := 0
var h := 0
var grid: Array = []
var outdoor := PackedByteArray()
var lights: Array = []
var doors: Array = []
var spawns := {"player": Vector3.ZERO, "enemies": [], "props": [], "pickups": []}
var flow := PackedInt32Array()
var dyn := PackedColorArray()
var _flow_cell := Vector2i(-999, -999)
var _sts := {}
## real-time lights for the lamps (false = "classic": everything baked)
var dynamic := true
var lighting: Lighting
## room id per cell (-1 = solid), and each room's layer bit
var room := PackedInt32Array()
var room_bit: Array = []
## the level definition this was built from (see Levels.DEFS)
var def: Dictionary = Levels.DEFS["ch1"]


# ------------------------------------------------------------- queries ----

func in_bounds(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < w and z < h


func ch(x: int, z: int) -> String:
	if not in_bounds(x, z):
		return "#"
	var row: String = grid[z]
	return row[x]


func is_solid(x: int, z: int) -> bool:
	return "#MT ".contains(ch(x, z))


func is_out(x: int, z: int) -> bool:
	return in_bounds(x, z) and outdoor[z * w + x] == 1


func cell_center(x: int, z: int) -> Vector3:
	return Vector3((x + 0.5) * CELL, 0.0, (z + 0.5) * CELL)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))


# --------------------------------------------------------------- build ----

func build(d: Dictionary = Levels.DEFS["ch1"]) -> void:
	def = d
	dynamic = G.settings.get("light", "dynamic") != "classic"
	_parse()
	_build_rooms()
	_clutter()
	_build_mesh()
	_build_collision()
	_build_lamps()
	_bake_dyn()
	_build_doors()
	_build_nav()
	lighting = Lighting.new()
	add_child(lighting)
	lighting.setup(self)


func _parse() -> void:
	var map: Array = def.map
	h = map.size()
	for r in map:
		w = maxi(w, (r as String).length())
	for z in h:
		var row: String = map[z]
		while row.length() < w:
			row += " "
		grid.append(row)
	outdoor.resize(w * h)
	outdoor.fill(0)
	for z in h:
		for x in w:
			if ch(x, z) == ",":
				outdoor[z * w + x] = 1
	for z in h:
		for x in w:
			var c := ch(x, z)
			# entity cells surrounded by sky are outdoor too
			if c != "," and c != "D" and not is_solid(x, z):
				var n := 0
				for d in DIRS:
					if ch(x + d.x, z + d.y) == ",":
						n += 1
				if n >= 2:
					outdoor[z * w + x] = 1
			var p := cell_center(x, z)
			match c:
				"L":
					lights.append({"pos": Vector3(p.x, H_IN - 0.3, p.z), "col": _zone_color(x, z), "r": 13.5})
				"X":
					lights.append({"pos": Vector3(p.x, 1.6, p.z), "col": Color(0.3, 0.9, 0.8), "r": 5.0})
				"P":
					spawns.player = p
				"w":
					spawns.enemies.append(["warden", p])
				"h":
					spawns.enemies.append(["husk", p])
				"+":
					spawns.pickups.append(["health", p])
				"*":
					spawns.pickups.append(["armor", p])
				"a":
					spawns.pickups.append(["ammo", p])
				"n":
					spawns.pickups.append(["grenade", p])
				"K":
					# the tether is always yours now: its old spot holds grenades
					spawns.pickups.append(["grenade", p])
				"G":
					spawns.pickups.append(["smg", p])
				"S":
					spawns.pickups.append(["shotgun", p])
				"c":
					spawns.props.append(["crate", p])
				"b":
					spawns.props.append(["barrel", p])


func _clutter() -> void:
	for ep in def.extra:
		var ec: Vector2i = ep[1]
		spawns.props.append([ep[0], cell_center(ec.x, ec.y)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var keep_clear: Array = def.get("stations", [])
	var used := {}
	for area in def.clutter:
		var cells: Array[Vector2i] = []
		for z in range(area[1], area[3] + 1):
			for x in range(area[0], area[2] + 1):
				var c := ch(x, z)
				if c != "." and c != ",":
					continue
				var open := 0
				var near_special := false
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var nc := ch(x + dx, z + dz)
						if "DPKX".contains(nc):
							near_special = true
				for d in DIRS:
					if not is_solid(x + d.x, z + d.y):
						open += 1
				for sc in keep_clear:
					if absi((sc as Vector2i).x - x) <= 1 and absi((sc as Vector2i).y - z) <= 1:
						near_special = true
				if open >= 3 and not near_special:
					cells.append(Vector2i(x, z))
		for entry in area[4]:
			for i in int(entry[1]):
				if cells.is_empty():
					break
				var cell: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
				# small things may share a cell, big furniture gets its own
				if str(entry[0]) in ["desk", "cabinet"]:
					cells.erase(cell)
					if used.has(cell):
						continue
				used[cell] = true
				spawns.props.append([entry[0], cell_center(cell.x, cell.y)])


## Lamp colour by area (level "light_zones": [x0, z0, x1, z1, colour]).
func _zone_color(x: int, z: int) -> Color:
	for zn in def.get("light_zones", []):
		if x >= int(zn[0]) and z >= int(zn[1]) and x <= int(zn[2]) and z <= int(zn[3]):
			return zn[4]
	return Color(1.0, 0.86, 0.64)


# Visibility test in the XZ plane against solid cells.
func _los2d(a: Vector3, b: Vector3) -> bool:
	var dx := b.x - a.x
	var dz := b.z - a.z
	var dist := sqrt(dx * dx + dz * dz)
	var steps := int(dist / (CELL * 0.2)) + 1
	for i in range(1, steps):
		var t := float(i) / steps
		if is_solid(int(floorf((a.x + dx * t) / CELL)), int(floorf((a.z + dz * t) / CELL))):
			return false
	return true


## Static lighting at a point. n == ZERO means omnidirectional (for actors).
## With dynamic lighting only the indirect part is baked (sky, bounce light);
## real lights add the direct part at runtime. kind: 0 wall, 1 floor,
## 2 ceiling, -1 actor.
func light_at(p: Vector3, n: Vector3, kind := -1) -> Color:
	var direct := 1.0
	var sun_k := 1.0
	if dynamic:
		# ceilings get no direct light from the downward lamps: more bounce
		# walls sit outside the downward lamp cones, so they keep more baked
		# light; floors keep little, so lamp pools and shadows read clearly
		direct = {0: 0.4, 1: 0.22, 2: 0.45}.get(kind, 0.3)
		sun_k = 0.25
	var q := p + n * 0.15
	var c := world_to_cell(q)
	var col := Color(0.15, 0.155, 0.17)
	if is_out(c.x, c.y):
		var sky := 0.6 + 0.25 * maxf(n.y, 0.0)
		var sun := maxf(0.0, n.dot(SUN.normalized())) * 0.3 * sun_k
		if dynamic:
			sky *= 0.75
		col += Color(0.4, 0.43, 0.48) * sky + Color(1.0, 0.9, 0.75) * sun
	else:
		for d in DIRS:
			if is_out(c.x + d.x, c.y + d.y):
				col += Color(0.16, 0.17, 0.19)
				break
	for L in lights:
		var lp: Vector3 = L.pos
		var dv := lp - q
		var d := dv.length()
		var r: float = L.r
		if d >= r or d < 0.001:
			continue
		if not _los2d(q, lp):
			continue
		var ndl := 0.7
		if n != Vector3.ZERO:
			ndl = clampf(n.dot(dv / d), 0.0, 1.0)
		var att := pow(1.0 - d / r, 1.25)
		col += (L.col as Color) * att * (0.35 + 0.65 * ndl) * 1.9 * direct
	return Color(minf(col.r, 1.0), minf(col.g, 1.0), minf(col.b, 1.0))


func _ao(p: Vector3, kind: int) -> float:
	if kind == 0:
		if p.y < 0.01:
			return 0.62
		if absf(p.y - H_IN) < 0.01:
			return 0.85
		return 1.0
	var s := 0
	for off in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		if is_solid(int(floorf((p.x + off.x) / CELL)), int(floorf((p.z + off.y) / CELL))):
			s += 1
	return 1.0 - (0.17 if kind == 1 else 0.1) * s


func _st(key: String) -> SurfaceTool:
	if not _sts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sts[key] = st
	return _sts[key]


## Emit a subdivided quad with per-vertex baked light. kind: 0 wall, 1 floor, 2 ceiling.
func _quad(key: String, o: Vector3, ua: Vector3, va: Vector3, n: Vector3, nu: int, nv: int, uv0: Vector2, uvd: Vector2, kind: int) -> void:
	var cc := world_to_cell(o + ua * 0.5 + va * 0.5 + n * 0.2)
	var st := _st("%s|%d|%d|%d" % [key, cc.x / CHUNK, cc.y / CHUNK, layer_of_cell(cc.x, cc.y)])
	var pts := []
	var cols := []
	var uvs := []
	for j in nv + 1:
		for i in nu + 1:
			var fu := float(i) / nu
			var fv := float(j) / nv
			var p := o + ua * fu + va * fv
			pts.append(p)
			cols.append(light_at(p, n, kind) * _ao(p, kind))
			uvs.append(uv0 + Vector2(uvd.x * fu, uvd.y * fv))
	# Godot's front faces are clockwise: flip the winding if needed, or
	# lights see the face from behind (inverted normal)
	var flip := ua.cross(va).dot(n) > 0.0
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			var b := a + 1
			var c := a + nu + 2
			var d := a + nu + 1
			for idx in ([a, c, b, a, d, c] if flip else [a, b, c, a, c, d]):
				st.set_color(cols[idx])
				st.set_normal(n)
				st.set_uv(uvs[idx])
				st.add_vertex(pts[idx])


## Geometry of the boundary between cell (x,z) and its neighbour in direction d,
## facing towards the neighbour. Returns [origin, u_axis, normal].
func _face_geom(x: int, z: int, d: Vector2i) -> Array:
	if d == Vector2i(1, 0):
		return [Vector3((x + 1) * CELL, 0, z * CELL), Vector3(0, 0, CELL), Vector3(1, 0, 0)]
	if d == Vector2i(-1, 0):
		return [Vector3(x * CELL, 0, (z + 1) * CELL), Vector3(0, 0, -CELL), Vector3(-1, 0, 0)]
	if d == Vector2i(0, 1):
		return [Vector3((x + 1) * CELL, 0, (z + 1) * CELL), Vector3(-CELL, 0, 0), Vector3(0, 0, 1)]
	return [Vector3(x * CELL, 0, z * CELL), Vector3(CELL, 0, 0), Vector3(0, 0, -1)]


func _wall_key(c: String) -> String:
	match c:
		"M":
			return "metal"
		"T":
			return "tile"
	return "concrete"


func _build_mesh() -> void:
	for z in h:
		for x in w:
			if is_solid(x, z):
				var key := _wall_key(ch(x, z))
				for d in DIRS:
					var nx: int = x + d.x
					var nz: int = z + d.y
					if not in_bounds(nx, nz) or is_solid(nx, nz):
						continue
					var hgt := H_OUT if is_out(nx, nz) else H_IN
					var f := _face_geom(x, z, d)
					_quad(key, f[0], f[1], Vector3(0, hgt, 0), f[2], 2, 2 if hgt == H_IN else 4,
						Vector2(0, hgt / H_IN), Vector2(1, -hgt / H_IN), 0)
				continue
			var c := ch(x, z)
			var o := Vector3(x * CELL, 0, z * CELL)
			var fk := "floor"
			if is_out(x, z):
				fk = "ground"
			elif c == "X":
				fk = "exit"
			_quad(fk, o, Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.UP, 2, 2, Vector2.ZERO, Vector2.ONE, 1)
			if not is_out(x, z):
				_quad("ceiling", o + Vector3(0, H_IN, 0), Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.DOWN, 2, 2, Vector2.ZERO, Vector2.ONE, 2)
			# lintel above doors that open onto the courtyard
			if c == "D":
				var lk := "concrete"
				for d in DIRS:
					if is_solid(x + d.x, z + d.y):
						lk = _wall_key(ch(x + d.x, z + d.y))
						break
				for d in DIRS:
					if is_out(x + d.x, z + d.y):
						var f := _face_geom(x, z, d)
						var lo: Vector3 = f[0]
						lo.y = H_IN
						var lh := H_OUT - H_IN
						_quad(lk, lo, f[1], Vector3(0, lh, 0), f[2], 2, 2, Vector2(0, lh / H_IN), Vector2(1, -lh / H_IN), 0)
	for key in _sts.keys():
		var st: SurfaceTool = _sts[key]
		var parts: PackedStringArray = (key as String).split("|")
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = TexGen.mat(parts[0])
		mi.layers = int(parts[3])
		# walls must block lamp light (shadows), or it bleeds into the next room
		# only walls can block light; floors and ceilings never need to cast
		var caster := dynamic and parts[0] not in ["floor", "ground", "exit", "ceiling"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if caster else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_sts.clear()


func _box_shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = G.L_WORLD
	body.collision_mask = 0
	add_child(body)
	# floor slab
	_box_shape(body, Vector3(w * CELL * 0.5, -0.5, h * CELL * 0.5), Vector3(w * CELL, 1.0, h * CELL))
	for z in h:
		# merged horizontal runs of walls
		var x := 0
		while x < w:
			if is_solid(x, z):
				var x0 := x
				while x < w and is_solid(x, z):
					x += 1
				var len_c := x - x0
				_box_shape(body, Vector3((x0 + len_c * 0.5) * CELL, 3.0, (z + 0.5) * CELL), Vector3(len_c * CELL, 8.0, CELL))
			else:
				x += 1
		# merged ceiling runs (so shots don't vanish through the roof)
		x = 0
		while x < w:
			if not is_solid(x, z) and not is_out(x, z):
				var x0 := x
				while x < w and not is_solid(x, z) and not is_out(x, z):
					x += 1
				var len_c := x - x0
				_box_shape(body, Vector3((x0 + len_c * 0.5) * CELL, H_IN + 0.25, (z + 0.5) * CELL), Vector3(len_c * CELL, 0.5, CELL))
			else:
				x += 1


func _build_lamps() -> void:
	var teal := TexGen.glow_mat(Color(0.5, 1.0, 0.9))
	var frame := TexGen.lit_mat("metal", Color(0.3, 0.31, 0.33), Color(0.9, 0.9, 0.9))
	for L in lights:
		var p: Vector3 = L.pos
		if p.y > 2.0:
			var lc: Color = L.col
			var f := MeshInstance3D.new()
			f.mesh = TexGen.bevel_box(Vector3(1.05, 0.12, 0.52), 0.03, 3.0)
			f.material_override = frame
			f.position = Vector3(p.x, H_IN - 0.06, p.z)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.layers = layer_at(p)
			add_child(f)
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(0.9, 0.04, 0.38))
			b.material_override = TexGen.glow_mat(Color(minf(1.0, lc.r * 1.1 + 0.1), minf(1.0, lc.g * 1.1 + 0.1), minf(1.0, lc.b * 1.1 + 0.1)))
			b.position = Vector3(p.x, H_IN - 0.13, p.z)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
			L["panel"] = b
		else:
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(1.6, 0.06, 0.3))
			b.material_override = teal
			b.position = Vector3(p.x, H_IN - 0.04, p.z)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
			L["panel"] = b


func _bake_dyn() -> void:
	dyn.resize(w * h)
	for z in h:
		for x in w:
			if not is_solid(x, z):
				dyn[z * w + x] = light_at(cell_center(x, z) + Vector3(0, 1.2, 0), Vector3.ZERO, -1)
	# solid cells borrow from a neighbour so bilinear sampling near walls stays sane
	for z in h:
		for x in w:
			if is_solid(x, z):
				var c := Color(0.1, 0.1, 0.11)
				for d in DIRS:
					var nx: int = x + d.x
					var nz: int = z + d.y
					if in_bounds(nx, nz) and not is_solid(nx, nz):
						c = dyn[nz * w + nx]
						break
				dyn[z * w + x] = c


func _dl(x: int, z: int) -> Color:
	if not in_bounds(x, z):
		return Color(0.1, 0.1, 0.11)
	return dyn[z * w + x]


## Ambient (baked) light for an object at p, as used by TexGen.lit_mat.
func ambient_at(p: Vector3) -> Color:
	if dynamic:
		# real lights add the direct part on top
		return sample_light(p) * 1.05 + Color(0.04, 0.04, 0.04)
	return sample_light(p) * 1.3 + Color(0.05, 0.05, 0.05)


## Render layers for something standing at p (room bit + indoor/outdoor).
func layer_at(p: Vector3) -> int:
	var c := world_to_cell(p)
	return layer_of_cell(c.x, c.y)


func layer_of_cell(x: int, z: int) -> int:
	if not in_bounds(x, z) or room[z * w + x] < 0:
		# inside a wall: borrow a neighbour's room
		for d in DIRS8:
			var nx: int = x + d.x
			var nz: int = z + d.y
			if in_bounds(nx, nz) and room[nz * w + nx] >= 0:
				return layer_of_cell(nx, nz)
		return VIS_IN
	return int(room_bit[room[z * w + x]]) | (VIS_OUT if is_out(x, z) else VIS_IN)


## Rooms: floor areas split by walls and doors. Door cells join the first
## room next to them. Rooms near each other get different layer bits.
func _build_rooms() -> void:
	room.resize(w * h)
	room.fill(-1)
	var n := 0
	for z in h:
		for x in w:
			if is_solid(x, z) or ch(x, z) == "D" or room[z * w + x] >= 0:
				continue
			var q: Array[Vector2i] = [Vector2i(x, z)]
			room[z * w + x] = n
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				for d in DIRS:
					var nx: int = c.x + d.x
					var nz: int = c.y + d.y
					if in_bounds(nx, nz) and room[nz * w + nx] < 0 and not is_solid(nx, nz) and ch(nx, nz) != "D":
						room[nz * w + nx] = n
						q.append(Vector2i(nx, nz))
			n += 1
	for z in h:
		for x in w:
			if ch(x, z) == "D":
				for d in DIRS:
					if in_bounds(x + d.x, z + d.y) and room[(z + d.y) * w + x + d.x] >= 0 and ch(x + d.x, z + d.y) != "D":
						room[z * w + x] = room[(z + d.y) * w + x + d.x]
						break
	# remaining door cells (double doors) take a door neighbour's room
	for z in h:
		for x in w:
			if ch(x, z) == "D" and room[z * w + x] < 0:
				for d in DIRS:
					if in_bounds(x + d.x, z + d.y) and room[(z + d.y) * w + x + d.x] >= 0:
						room[z * w + x] = room[(z + d.y) * w + x + d.x]
						break
	# which rooms are close to each other
	var near: Array = []
	for i in n:
		near.append({})
	for z in h:
		for x in w:
			var a := room[z * w + x]
			if a < 0:
				continue
			for dz in range(-ROOM_SEP, ROOM_SEP + 1):
				for dx in range(-ROOM_SEP, ROOM_SEP + 1):
					var nx := x + dx
					var nz := z + dz
					if in_bounds(nx, nz):
						var b := room[nz * w + nx]
						if b >= 0 and b != a:
							near[a][b] = true
	# outdoor rooms share one reserved colour (the "sun" lights only that)
	var is_out_room := {}
	for z in h:
		for x in w:
			if room[z * w + x] >= 0 and is_out(x, z) and ch(x, z) != "D":
				is_out_room[room[z * w + x]] = true
	# greedy colouring, biggest neighbourhoods first
	var order := range(n)
	order.sort_custom(func(a, b): return near[a].size() > near[b].size())
	var col := []
	col.resize(n)
	col.fill(-1)
	for r in order:
		if is_out_room.has(r):
			col[r] = ROOM_BITS - 1
			continue
		var used := {}
		for o in near[r]:
			if col[o] >= 0:
				used[col[o]] = true
		var c := 0
		while used.has(c) and c < ROOM_BITS - 2:
			c += 1
		col[r] = c
	room_bit.clear()
	for r in n:
		room_bit.append(1 << (2 + int(col[r])))


## Render-layer bit shared by all outdoor areas.
func sky_bit() -> int:
	return 1 << (2 + ROOM_BITS - 1)


## Is this world position under the open sky?
func outdoor_at(p: Vector3) -> bool:
	var c := world_to_cell(p)
	return is_out(c.x, c.y)


## Smoothly interpolated light for moving objects.
func sample_light(p: Vector3) -> Color:
	var fx := p.x / CELL - 0.5
	var fz := p.z / CELL - 0.5
	var x0 := int(floorf(fx))
	var z0 := int(floorf(fz))
	var tx := fx - x0
	var tz := fz - z0
	var a := _dl(x0, z0).lerp(_dl(x0 + 1, z0), tx)
	var b := _dl(x0, z0 + 1).lerp(_dl(x0 + 1, z0 + 1), tx)
	return a.lerp(b, tz)


func _build_doors() -> void:
	for z in h:
		for x in w:
			if ch(x, z) != "D":
				continue
			var span_x := is_solid(x - 1, z) or is_solid(x + 1, z) or ch(x - 1, z) == "D" or ch(x + 1, z) == "D"
			var d := Door.new()
			add_child(d)
			d.setup(cell_center(x, z), span_x, sample_light(cell_center(x, z)))
			doors.append(d)


# ---------------------------------------------------------- navigation ----

## Breadth-first distance field towards the target's cell.
func update_flow(target: Vector3) -> void:
	var c := world_to_cell(target)
	if c == _flow_cell and flow.size() == w * h:
		return
	_flow_cell = c
	flow.resize(w * h)
	flow.fill(99999)
	if not in_bounds(c.x, c.y) or is_solid(c.x, c.y):
		return
	var q: Array[Vector2i] = [c]
	flow[c.y * w + c.x] = 0
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		var cd := flow[cur.y * w + cur.x]
		for d in DIRS:
			var nx: int = cur.x + d.x
			var nz: int = cur.y + d.y
			if not in_bounds(nx, nz) or is_solid(nx, nz):
				continue
			var i := nz * w + nx
			if flow[i] > cd + 1:
				flow[i] = cd + 1
				q.append(Vector2i(nx, nz))


# ---------------------------------------------------------- navigation ----

var nav: AStarGrid2D


func _build_nav() -> void:
	nav = AStarGrid2D.new()
	nav.region = Rect2i(0, 0, w, h)
	nav.cell_size = Vector2(CELL, CELL)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	for z in h:
		for x in w:
			if is_solid(x, z):
				nav.set_point_solid(Vector2i(x, z), true)


func walkable(c: Vector2i) -> bool:
	return in_bounds(c.x, c.y) and not is_solid(c.x, c.y)


## Path between two world points as cell-centre waypoints (empty: no path).
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := _nearest_walkable(world_to_cell(from))
	var b := _nearest_walkable(world_to_cell(to))
	if not walkable(a) or not walkable(b):
		return out
	for c in nav.get_id_path(a, b):
		out.append(cell_center(c.x, c.y))
	if out.size() > 0:
		out[out.size() - 1] = Vector3(to.x, 0.0, to.z)
	return out


## (things pinned to a wall stand in a wall cell: use the cell next to it)
func _nearest_walkable(c: Vector2i) -> Vector2i:
	if walkable(c):
		return c
	for d in DIRS8:
		var n := Vector2i(c.x + d.x, c.y + d.y)
		if walkable(n):
			return n
	return c


func _sees(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, G.L_WORLD | G.L_PROP)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## A cover spot near `from` against a threat at `threat`: crouched there you
## can't be seen; standing up (half cover) or stepping to `peek` you can shoot.
## Returns {} when there's nothing usable. `claimed` holds taken cells.
func find_cover(from: Vector3, threat: Vector3, radius_cells: int, claimed: Dictionary) -> Dictionary:
	var fc := world_to_cell(from)
	var eye := threat + Vector3(0, 1.5, 0)
	var cands: Array = []
	for dz in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			var c := Vector2i(fc.x + dx, fc.y + dz)
			if not walkable(c) or claimed.has(c) or ch(c.x, c.y) == "D":
				continue
			var p := cell_center(c.x, c.y)
			var td := Vector2(p.x - threat.x, p.z - threat.z).length()
			if td < 4.0 or td > 24.0:
				continue
			cands.append([Vector2(dx, dz).length() + absf(td - 11.0) * 0.15, c, p])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var tries := 0
	for cd in cands:
		tries += 1
		if tries > 36:
			break
		var p: Vector3 = cd[2]
		if _sees(eye, p + Vector3(0, 0.9, 0)):
			continue
		if _sees(eye, p + Vector3(0, 1.6, 0)):
			return {"cell": cd[1], "pos": p, "peek": p, "half": true}
		for d in DIRS:
			var pc := Vector2i(cd[1].x + d.x, cd[1].y + d.y)
			if walkable(pc):
				var pp := cell_center(pc.x, pc.y)
				if _sees(eye, pp + Vector3(0, 1.5, 0)):
					return {"cell": cd[1], "pos": p, "peek": pp, "half": false}
	return {}


## Direction to step along the flow field, or ZERO when already in target cell.
func flow_dir(p: Vector3) -> Vector3:
	if flow.size() != w * h:
		return Vector3.ZERO
	var c := world_to_cell(p)
	if not in_bounds(c.x, c.y):
		return Vector3.ZERO
	var best := flow[c.y * w + c.x]
	if best == 0 or best >= 99999:
		return Vector3.ZERO
	var bc := c
	for d in DIRS8:
		var nx: int = c.x + d.x
		var nz: int = c.y + d.y
		if not in_bounds(nx, nz) or is_solid(nx, nz):
			continue
		if d.x != 0 and d.y != 0 and (is_solid(c.x + d.x, c.y) or is_solid(c.x, c.y + d.y)):
			continue
		var v := flow[nz * w + nx]
		if v < best:
			best = v
			bc = Vector2i(nx, nz)
	var t := cell_center(bc.x, bc.y)
	var dv := Vector3(t.x - p.x, 0, t.z - p.z)
	if dv.length() < 0.05:
		return Vector3.ZERO
	return dv.normalized()
