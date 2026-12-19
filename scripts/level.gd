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
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIRS8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

## Loose physics clutter per area: [x0, z0, x1, z1, [[kind, count], ...]].
## Cells are picked with a fixed seed, so the layout is the same every run.
const CLUTTER := [
	[1, 1, 18, 10, [["desk", 6], ["chair", 7], ["cabinet", 4], ["cardboard", 4], ["can", 3]]],
	[1, 17, 10, 28, [["desk", 2], ["chair", 3], ["cabinet", 3], ["can", 4], ["cardboard", 2]]],
	[20, 14, 35, 28, [["cardboard", 8], ["pipe", 5], ["block", 7], ["can", 5], ["saw", 5]]],
	[21, 1, 40, 11, [["block", 8], ["pipe", 4], ["can", 4], ["cardboard", 2], ["saw", 3]]],
	[38, 16, 46, 21, [["cabinet", 2], ["cardboard", 3], ["block", 2], ["saw", 2]]],
]
## Hand-placed props: sawblades waiting next to the Kinetic Tether pickup.
const EXTRA_PROPS := [["saw", Vector2i(16, 23)], ["saw", Vector2i(17, 22)], ["saw", Vector2i(13, 23)]]

const MAP := [
	"TTTTTTTTTTTTTTTTTTTT#####################MMMMMMM",
	"T..L....T...+..L...T#,,,,,,,,,,,,,,,,,,,,MMMMMMM",
	"T.......T.........aT#,,,b,,,,,,,,,,,,w,,,MMMMMMM",
	"T..h....D....h.....D,,,,,,,,c,,,,,,,,,,,,MMMMMMM",
	"T.......T.........+T#,,,,,,,,,,,,,,,,,,,,MMMMMMM",
	"TTTTDTTTT..........T#,,,,b,,,,,,,,,,,,,,,D..L.MM",
	"T.......T....L.....T#,,,,n,,,,,,w,,,,,,,,M....MM",
	"T..*....T...S.....hT#,,,,,,,,,,,,,,,,,,,,MMM..MM",
	"T.......D..........D,,,,,,,,,,,c,,,,,,,,,MMMw.MM",
	"T..L....T.....n....T#,,,,,,b,,,,,,,,,w,,,MMML.MM",
	"T.......T....a.....T#,,,,,,,,,,,,,,,,,,,,MMM..MM",
	"TTTTDTTTTTTTTTTTTTTT#,,,,,,,,,,,,,,,,,,,,MMM..MM",
	"####.######################,,,,##########MMM..MM",
	"####.######################DDDD######MMMMMMM..MM",
	"####.###############..c.....L.....cc#MMMMMMM..MM",
	"####L###############........w......c#MMMMMMMDDMM",
	"TTTTDTTTTTTT########.cc.............#M.........M",
	"T..........T########.c....bb....c...#M..L...L..M",
	"T..L....L..T########...L.......L....#M....w....M",
	"T........n.T########....cc....w.....#M.b.....b.M",
	"T...+......T########....cc.........h#M..h...h..M",
	"T..........TMMMMMMM#..b......cc.....#M.n..+....M",
	"T....P.....D..KL...D........wcc.....#MMMM.L.MMMM",
	"T..........D.......D..n...........a.#MMMM...MMMM",
	"T..........TMMMMMMM#...L...bc..L....#MMMMXXXMMMM",
	"T..........T########.cc.........w...#MMMMMMMMMMM",
	"T..L....L..T########.c..b.....cc....#MMMMMMMMMMM",
	"T...a......T########....h......c..G.#MMMMMMMMMMM",
	"T..........T########...L.......*L...#MMMMMMMMMMM",
	"TTTTTTTTTTTT########################MMMMMMMMMMMM",
]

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

func build() -> void:
	_parse()
	_clutter()
	_build_mesh()
	_build_collision()
	_build_lamps()
	_bake_dyn()
	_build_doors()


func _parse() -> void:
	h = MAP.size()
	for r in MAP:
		w = maxi(w, (r as String).length())
	for z in h:
		var row: String = MAP[z]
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
					lights.append({"pos": Vector3(p.x, H_IN - 0.3, p.z), "col": Color(1.0, 0.86, 0.64), "r": 13.5})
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
					spawns.pickups.append(["tether", p])
				"G":
					spawns.pickups.append(["smg", p])
				"S":
					spawns.pickups.append(["shotgun", p])
				"c":
					spawns.props.append(["crate", p])
				"b":
					spawns.props.append(["barrel", p])


func _clutter() -> void:
	for ep in EXTRA_PROPS:
		var ec: Vector2i = ep[1]
		spawns.props.append([ep[0], cell_center(ec.x, ec.y)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var used := {}
	for area in CLUTTER:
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
func light_at(p: Vector3, n: Vector3) -> Color:
	var q := p + n * 0.15
	var c := world_to_cell(q)
	var col := Color(0.15, 0.155, 0.17)
	if is_out(c.x, c.y):
		var sky := 0.6 + 0.25 * maxf(n.y, 0.0)
		var sun := maxf(0.0, n.dot(SUN.normalized())) * 0.3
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
		col += (L.col as Color) * att * (0.35 + 0.65 * ndl) * 1.9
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
	var st := _st(key)
	var pts := []
	var cols := []
	var uvs := []
	for j in nv + 1:
		for i in nu + 1:
			var fu := float(i) / nu
			var fv := float(j) / nv
			var p := o + ua * fu + va * fv
			pts.append(p)
			cols.append(light_at(p, n) * _ao(p, kind))
			uvs.append(uv0 + Vector2(uvd.x * fu, uvd.y * fv))
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			var b := a + 1
			var c := a + nu + 2
			var d := a + nu + 1
			for idx in [a, b, c, a, c, d]:
				st.set_color(cols[idx])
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
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = TexGen.mat(key)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var warm := TexGen.glow_mat(Color(1.0, 0.95, 0.8))
	var teal := TexGen.glow_mat(Color(0.5, 1.0, 0.9))
	var frame := TexGen.glow_mat(Color(0.12, 0.12, 0.13))
	for L in lights:
		var p: Vector3 = L.pos
		if p.y > 2.0:
			var f := MeshInstance3D.new()
			f.mesh = TexGen.box(Vector3(1.0, 0.1, 0.5))
			f.material_override = frame
			f.position = Vector3(p.x, H_IN - 0.05, p.z)
			add_child(f)
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(0.86, 0.04, 0.36))
			b.material_override = warm
			b.position = Vector3(p.x, H_IN - 0.11, p.z)
			add_child(b)
		else:
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(1.6, 0.06, 0.3))
			b.material_override = teal
			b.position = Vector3(p.x, H_IN - 0.04, p.z)
			add_child(b)


func _bake_dyn() -> void:
	dyn.resize(w * h)
	for z in h:
		for x in w:
			if not is_solid(x, z):
				dyn[z * w + x] = light_at(cell_center(x, z) + Vector3(0, 1.2, 0), Vector3.ZERO)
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
