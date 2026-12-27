class_name Level
extends Node3D
## Grid-based level: parses an ASCII map, builds merged meshes with baked
## per-vertex lighting (old-school lightmap look, very cheap on mobile),
## static collision, doors, and a BFS flow field for enemy navigation.
##
## Legend:
##   # concrete wall   M metal wall   T tiled wall   C rock / cliff   (space) solid
##   ~ invisible wall (the edge of an open world)
##   . indoor floor    , outdoor floor (open sky)    L floor + ceiling lamp
##   D door            X exit lift    P player start
##   w Warden (soldier)  h Husk (mutant)
##   + medkit  * suit cell  a ammo  n grenades  G SMG  S shotgun  K kinetic tether
##   c crate   b explosive barrel

const CELL := 2.5
const H_IN := 3.0
const H_OUT := 6.0
const SUN := Vector3(0.45, 0.8, 0.35)
## height of the darker lower band on indoor walls
const WAINSCOT := 1.1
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
	return "#MTBRC ~".contains(ch(x, z))


func is_out(x: int, z: int) -> bool:
	return in_bounds(x, z) and outdoor[z * w + x] == 1


func cell_center(x: int, z: int) -> Vector3:
	var p := Vector3((x + 0.5) * CELL, base_at(x, z), (z + 0.5) * CELL)
	if not _th.is_empty():
		p.y = terrain_h(p.x, p.z)
	return p


# ---------------------------------------------------------- floor levels ----
## Level "heights": [[x0, z0, x1, z1, y], ...] raise (or sink) the floor of
## an area; later entries win. Ceilings, walls, doors, lamps, structures and
## units in that area all stand on it. Where two areas of different height
## meet, a riser (a ledge) closes the gap; "ramp" structures with
## "steps": true make stairs between them.
var fbase := PackedFloat32Array()
var _has_base := false
## cell index -> ledge face texture (from the area's optional 6th entry)
var _ledge_tex := {}
## areas given as "smooth" (6th entry): on open terrain they're hills or
## hollows with gentle slopes instead of terraces with ledges
var _smooth := PackedByteArray()
var _smooth_rects: Array = []
## the smooth hills' height, on the terrain lattice
var _tb := PackedFloat32Array()


func is_smooth(x: int, z: int) -> bool:
	return not _smooth.is_empty() and in_bounds(x, z) and _smooth[z * w + x] == 1
## (_ao's floor reference for the faces being built)
var _ao_base := 0.0


func base_at(x: int, z: int) -> float:
	if fbase.is_empty() or not in_bounds(x, z):
		return 0.0
	return fbase[z * w + x]


## Floor height at a world point (ignoring terrain noise).
func base_at_p(p: Vector3) -> float:
	var c := world_to_cell(p)
	return base_at(c.x, c.y)


func _build_base() -> void:
	fbase.resize(w * h)
	fbase.fill(0.0)
	_smooth.resize(w * h)
	_smooth.fill(0)
	for r in def.get("heights", []):
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				if in_bounds(x, z):
					fbase[z * w + x] = float(r[4])
					_has_base = true
					if r.size() > 5:
						_ledge_tex[z * w + x] = str(r[5])
					_smooth[z * w + x] = 1 if r.size() > 5 and str(r[5]) == "smooth" else 0
		if r.size() > 5 and str(r[5]) == "smooth":
			_smooth_rects.append(r)


# ------------------------------------------------------------- terrain ----
## Rolling outdoor ground (level "terrain": {rect: [x0, z0, x1, z1], amp,
## seed, flat: [[x, z], ...]}): a smooth noise heightfield, flat at the
## rect's edges, at doors and under structures. Sampled on a lattice of
## _tsub points per cell; heights are bilinear in between.
const TSUB := 3
## terrain lattice points per cell (def "tsub": fewer on big maps)
var _tsub := TSUB
var _th := PackedFloat32Array()
var _tr := Rect2i()


var river := {}
var basins: Array = []
## the ground dips below 0 somewhere (rivers, basins)
var _sunk := false


## Distance (cells) from a point to the river's centre line.
func _river_dist(p: Vector2) -> float:
	var best := 1e9
	var pts: Array = river.pts
	for i in pts.size() - 1:
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


func _build_terrain() -> void:
	var td: Dictionary = def.get("terrain", {})
	if td.is_empty():
		return
	river = td.get("river", {})
	basins = td.get("basins", [])
	_sunk = not river.is_empty() or not basins.is_empty() or td.has("island")
	var r: Array = td.rect
	_tr = Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]) + 1, int(r[3]) - int(r[1]) + 1)
	var nz := FastNoiseLite.new()
	nz.seed = int(td.get("seed", 3))
	nz.frequency = float(td.get("freq", 0.03))
	nz.fractal_octaves = 3
	var amp := float(td.get("amp", 2.5))
	# flat spots: doors, special cells, structures, and the def's own list
	var flats: Array = []
	for z in range(_tr.position.y, _tr.end.y):
		for x in range(_tr.position.x, _tr.end.x):
			var c := ch(x, z)
			if c != "," and not is_solid(x, z):
				flats.append(Vector2(x + 0.5, z + 0.5))
			elif ground_blocked.has(Vector2i(x, z)) or decks.has(Vector2i(x, z)) or house_cells.has(Vector2i(x, z)):
				flats.append(Vector2(x + 0.5, z + 0.5))
			elif _has_base:
				# flat beside a ledge, so the riser meets the ground cleanly
				for d in DIRS8:
					if absf(base_at(x + d.x, z + d.y) - base_at(x, z)) > 0.01 and not is_solid(x + d.x, z + d.y) \
							and not _smooth_edge(x, z, x + d.x, z + d.y):
						flats.append(Vector2(x + 0.5, z + 0.5))
						break
	for f in td.get("flat", []):
		flats.append(Vector2(float(f[0]) + 0.5, float(f[1]) + 0.5))
	var nx := _tr.size.x * _tsub + 1
	var nzc := _tr.size.y * _tsub + 1
	_th.resize(nx * nzc)
	# flattening round each flat spot (each touches only the lattice near it)
	var fk := PackedFloat32Array()
	fk.resize(nx * nzc)
	fk.fill(1.0)
	for f in flats:
		var i0 := maxi(0, int(floorf((f.x - 3.2 - _tr.position.x) * _tsub)))
		var i1 := mini(nx - 1, int(ceilf((f.x + 3.2 - _tr.position.x) * _tsub)))
		var j0 := maxi(0, int(floorf((f.y - 3.2 - _tr.position.y) * _tsub)))
		var j1 := mini(nzc - 1, int(ceilf((f.y + 3.2 - _tr.position.y) * _tsub)))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var fd := Vector2(_tr.position.x + float(i) / _tsub, _tr.position.y + float(j) / _tsub).distance_to(f)
				if fd < 3.2:
					fk[j * nx + i] *= smoothstep(0.9, 3.2, fd)
	var isl: Dictionary = td.get("island", {})
	for j in nzc:
		for i in nx:
			var cx := _tr.position.x + float(i) / _tsub
			var cz := _tr.position.y + float(j) / _tsub
			var bd := minf(minf(cx - _tr.position.x, _tr.end.x - cx), minf(cz - _tr.position.y, _tr.end.y - cz))
			var k := smoothstep(0.6, 3.5, bd) * fk[j * nx + i]
			var n := nz.get_noise_2d(cx * CELL, cz * CELL) * 0.5 + 0.5
			var hv := maxf(0.0, n * amp * k)
			if not isl.is_empty():
				# hills inland, a beach, then the sea floor
				var dn := Island.coast(cx, cz)
				hv = lerpf(hv * (1.0 - smoothstep(0.7, 0.98, dn)), -float(isl.depth), smoothstep(0.9, 1.1, dn))

			if not river.is_empty():
				# the river bed: a smooth trough along the river's course
				var rd := _river_dist(Vector2(cx, cz))
				var hw := float(river.w) * 0.5
				var bank := 1.0 - smoothstep(hw - 0.5, hw + 2.2, rd)
				var bed := -float(river.depth) * (1.0 - smoothstep(0.0, hw, rd) * 0.75)
				hv = lerpf(hv * (1.0 - bank * 0.8), bed, bank)
			for bs in basins:
				# a sunken chamber with steep sides (a lock, a pit)
				var dx := maxf(float(bs[0]) - cx, cx - float(bs[2]) - 1.0)
				var dz := maxf(float(bs[1]) - cz, cz - float(bs[3]) - 1.0)
				var out := maxf(dx, dz)
				hv = lerpf(-float(bs[4]), hv, smoothstep(-0.4, 0.2, out))
			_th[j * nx + i] = hv
	# smooth hills: full height over their area, easing out round it
	_tb.resize(0)
	if not _smooth_rects.is_empty():
		_tb.resize(nx * nzc)
		_tb.fill(0.0)
		for j in nzc:
			for i in nx:
				var cx := _tr.position.x + float(i) / _tsub
				var cz := _tr.position.y + float(j) / _tsub
				var up := 0.0
				var dn := 0.0
				for sr in _smooth_rects:
					var hh := float(sr[4])
					var fall := maxf(3.0, absf(hh) * 1.5)
					var dx := maxf(maxf(float(sr[0]) - cx, cx - float(sr[2]) - 1.0), 0.0)
					var dz := maxf(maxf(float(sr[1]) - cz, cz - float(sr[3]) - 1.0), 0.0)
					var v := hh * (1.0 - smoothstep(0.0, fall, Vector2(dx, dz).length()))
					up = maxf(up, v)
					dn = minf(dn, v)
				_tb[j * nx + i] = up + dn
	# units were placed before the ground existed: stand them on it
	for lst in [spawns.enemies, spawns.pickups]:
		for e in lst:
			var p: Vector3 = e[1]
			e[1] = p + Vector3(0, terrain_h(p.x, p.z) - base_at_p(p), 0)


## Ground height at a world point (the floor level outside the terrain).
func terrain_h(wx: float, wz: float) -> float:
	var cx := int(floorf(wx / CELL))
	var cz := int(floorf(wz / CELL))
	var b := base_at(cx, cz)
	if _th.is_empty():
		return b
	# (smooth hills carry their height in the lattice, not per cell; a
	# building's floor is its own level, hill or no hill)
	if not is_terrain(cx, cz):
		return _lat(_th, wx, wz) + b
	if is_smooth(cx, cz):
		b = 0.0
	return _noise_h(wx, wz) + b


## Bilinear sample of a terrain lattice (0 outside the terrain rect).
func _lat(arr: PackedFloat32Array, wx: float, wz: float) -> float:
	if arr.is_empty():
		return 0.0
	var fx := (wx / CELL - _tr.position.x) * _tsub
	var fz := (wz / CELL - _tr.position.y) * _tsub
	var nx := _tr.size.x * _tsub + 1
	var nzc := _tr.size.y * _tsub + 1
	if fx < 0.0 or fz < 0.0 or fx > nx - 1 or fz > nzc - 1:
		return 0.0
	var i := mini(int(fx), nx - 2)
	var j := mini(int(fz), nzc - 2)
	var u := fx - i
	var v := fz - j
	return lerpf(lerpf(arr[j * nx + i], arr[j * nx + i + 1], u), lerpf(arr[(j + 1) * nx + i], arr[(j + 1) * nx + i + 1], u), v)


func is_terrain(x: int, z: int) -> bool:
	return not _th.is_empty() and _tr.has_point(Vector2i(x, z)) and is_out(x, z) and not is_solid(x, z)


func _tpoint(wx: float, wz: float) -> Vector3:
	return Vector3(wx, terrain_h(wx, wz), wz)


## The terrain's own rise at a point: noise plus smooth hills (no stepped
## floor level).
func _noise_h(wx: float, wz: float) -> float:
	return _lat(_th, wx, wz) + _lat(_tb, wx, wz)


func _tnormal(wx: float, wz: float) -> Vector3:
	var e := CELL / _tsub
	var hx := _noise_h(wx + e, wz) - _noise_h(wx - e, wz)
	var hz := _noise_h(wx, wz + e) - _noise_h(wx, wz - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


## Woods and boulders: level "woods": [[x0, z0, x1, z1, density], ...],
## "rocks": [[x0, z0, x1, z1, count], ...], "paths": rects kept clear.
## Trunks / canopies / rocks are merged into one mesh per chunk and material.
static var _blobs: Array = []


static func _blob(seed_i: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nz := FastNoiseLite.new()
	nz.seed = seed_i
	nz.frequency = 1.3
	for i in v.size():
		var p := v[i]
		v[i] = p * (1.0 + 0.32 * nz.get_noise_3dv(p))
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _tree_ok(c: Vector2i) -> bool:
	if not is_terrain(c.x, c.y) or ground_blocked.has(c) or decks.has(c) or house_cells.has(c):
		return false
	if not river.is_empty() and _river_dist(Vector2(c.x + 0.5, c.y + 0.5)) < float(river.w) * 0.5 + 1.6:
		return false
	if terrain_h((c.x + 0.5) * CELL, (c.y + 0.5) * CELL) < -0.1:
		return false
	for pr in def.get("paths", []):
		if c.x >= int(pr[0]) and c.y >= int(pr[1]) and c.x <= int(pr[2]) and c.y <= int(pr[3]):
			return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nc := ch(c.x + dx, c.y + dz)
			if nc != "," and not is_solid(c.x + dx, c.y + dz):
				return false
	return true


func _build_woods() -> void:
	if not def.has("woods") and not def.has("rocks"):
		return
	if _blobs.is_empty():
		for i in 5:
			_blobs.append(_blob(31 + i * 7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var groups := {}   # "mat|chunk|layer" -> items
	var body := StaticBody3D.new()
	body.collision_layer = G.L_WORLD
	body.collision_mask = 0
	add_child(body)
	var fb := {}   # "mat|chunk|layer" -> Flora buffer
	var kinds := {"oak": 6, "tall": 4, "pine": 5, "bush": 4, "fern": 3, "grass": 3, "log": 3, "stump": 2}
	for wd in def.get("woods", []):
		for z in range(int(wd[1]), int(wd[3]) + 1):
			for x in range(int(wd[0]), int(wd[2]) + 1):
				var c := Vector2i(x, z)
				var key := "|%d|%d|%d" % [x / _chunk, z / _chunk, layer_of_cell(x, z)]
				var tree := rng.randf() <= float(wd[4]) and _tree_ok(c)
				if not tree:
					_undergrowth(fb, rng, c, key, float(wd[4]), body)
					continue
				var wx := (x + rng.randf_range(0.25, 0.75)) * CELL
				var wz := (z + rng.randf_range(0.25, 0.75)) * CELL
				var base := _tpoint(wx, wz)
				var lit := light_at(base + Vector3(0, 2.0, 0), Vector3.ZERO, -1)
				var roll := rng.randf()
				var kind := "pine" if roll < 0.42 else ("oak" if roll < 0.78 else "tall")
				var t: Dictionary = Flora.template(kind, rng.randi() % int(kinds[kind]))
				var sc := rng.randf_range(0.85, 1.2)
				var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), base)
				var hue := Color(rng.randf_range(0.88, 1.1), rng.randf_range(0.94, 1.06), rng.randf_range(0.8, 1.0))
				# near and far versions (the far one is a quarter of the geometry)
				for lod in ["", "_far"]:
					_stamp(fb, "bark" + lod + key, t["bark" + lod], tf, lit * Color(0.62, 0.6, 0.58))
					if t.has("leaves"):
						_stamp(fb, "leaves" + lod + key, t["leaves" + lod], tf, lit * hue)
					if t.has("needles"):
						_stamp(fb, "needles" + lod + key, t["needles" + lod], tf, lit * hue)
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = float(t.r) * sc + 0.06
				cyl.height = 5.0
				cs.shape = cyl
				cs.position = base + Vector3(0, 2.4, 0)
				body.add_child(cs)
				# ferns and grass at its feet
				if rng.randf() < 0.5:
					_stamp(fb, "fern" + key, Flora.template("fern", rng.randi() % 3).ferns, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _tpoint(wx + rng.randf_range(-0.9, 0.9), wz + rng.randf_range(-0.9, 0.9))), lit * 0.8)
	for key in fb:
		var parts: PackedStringArray = (key as String).split("|")
		var mi := MeshInstance3D.new()
		var m: String = parts[0]
		var far := m.ends_with("_far")
		var near_set := m in ["bark", "leaves", "needles"]
		m = m.trim_suffix("_far")
		mi.mesh = Flora.build(fb[key], m not in ["leaves", "needles", "fern", "grass"])
		mi.material_override = TexGen.leaf_mat({"fern": "needles", "grass": "grassblades"}.get(m, m)) if m in ["leaves", "needles", "fern", "grass"] else TexGen.mat(m)
		mi.layers = int(parts[3])
		mi.visibility_range_end = {"grass": 32.0, "fern": 45.0}.get(m, 115.0)
		if near_set:
			# (switches to the quarter-geometry version at ~34 m from the
			# chunk's centre: past that the difference doesn't show)
			mi.visibility_range_end = TREE_LOD
		elif far:
			mi.visibility_range_begin = TREE_LOD
		# shadows: trunks near you always; foliage only on "high" lighting
		# (alpha-tested leaves in the shadow pass cost ~10% of a forest frame)
		var shade := near_set and (m == "bark" or str(G.settings.get("light", "dynamic")) == "high")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for rd in def.get("rocks", []):
		for i in int(rd[4]):
			var c := Vector2i(rng.randi_range(int(rd[0]), int(rd[2])), rng.randi_range(int(rd[1]), int(rd[3])))
			if not _tree_ok(c):
				continue
			var p := _tpoint((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)
			var sc := Vector3(rng.randf_range(0.8, 1.8), rng.randf_range(0.5, 1.2), rng.randf_range(0.8, 1.8))
			var tf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(sc), p + Vector3(0, sc.y * 0.35, 0))
			var blob: ArrayMesh = _blobs[rng.randi() % _blobs.size()]
			_add_item(groups, "rock|%d|%d|%d" % [c.x / _chunk, c.y / _chunk, layer_of_cell(c.x, c.y)], [blob, tf, light_at(p + Vector3(0, 1, 0), Vector3.ZERO, -1), true])
			var rcs := CollisionShape3D.new()
			rcs.shape = blob.create_convex_shape(true, true)
			rcs.transform = tf
			body.add_child(rcs)
			if sc.x > 1.3 and sc.z > 1.3:
				ground_blocked[c] = true
	for key in groups:
		var parts: PackedStringArray = (key as String).split("|")
		var mi := MeshInstance3D.new()
		mi.mesh = TexGen.merge(groups[key])
		mi.material_override = TexGen.leaf_mat(parts[0]) if parts[0] in ["leaves", "needles"] else TexGen.mat(parts[0])
		mi.layers = int(parts[3])
		mi.visibility_range_end = 110.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if parts[0] != "foliage" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# --------------------------------------------------------------- water ----
var waters: Array = []


func _build_water() -> void:
	# caustics shimmer on whatever's under the first water
	var wl: Array = def.get("water", [])
	if wl.is_empty():
		TexGen.set_caustics(Vector4.ZERO, -1000.0)
	else:
		var w0: Array = wl[0]
		TexGen.set_caustics(Vector4(float(w0[0]) * CELL, float(w0[1]) * CELL, (float(w0[2]) + 1.0) * CELL, (float(w0[3]) + 1.0) * CELL), float(w0[4]))
	for wd in def.get("water", []):
		var wt := Water.new()
		add_child(wt)
		var r := Rect2(float(wd[0]) * CELL, float(wd[1]) * CELL, (float(wd[2]) - float(wd[0]) + 1.0) * CELL, (float(wd[3]) - float(wd[1]) + 1.0) * CELL)
		var fl := Vector2(float(wd[6]), float(wd[7])) if wd.size() > 7 else Vector2.ZERO
		wt.setup(r, float(wd[4]), float(wd[5]), fl, def.get("water_sky", Color(0.42, 0.47, 0.5)))
		waters.append(wt)


## The water a point is in (or over), or null.
func water_at(p: Vector3) -> Water:
	for wt in waters:
		if (wt as Water).contains(p):
			return wt
	return null


## Where a line crosses a water surface (from above or below), or null.
func water_cross(a: Vector3, b: Vector3):
	for wt in waters:
		var wy: float = (wt as Water).y
		if (a.y - wy) * (b.y - wy) >= 0.0:
			continue
		var p := a.lerp(b, (a.y - wy) / (a.y - b.y))
		if (wt as Water).rect.has_point(Vector2(p.x, p.z)):
			return p
	return null


## Water surface height at a cell's centre, or -INF if dry.
func _water_y(c: Vector2i) -> float:
	var p := Vector3((c.x + 0.5) * CELL, 0.0, (c.y + 0.5) * CELL)
	for wt in waters:
		if (wt as Water).rect.has_point(Vector2(p.x, p.z)):
			return (wt as Water).y
	return -INF


## Too deep to wade: walkers keep out (swimmers don't care).
func deep_water(c: Vector2i) -> bool:
	var wy := _water_y(c)
	return wy > -INF and terrain_h((c.x + 0.5) * CELL, (c.y + 0.5) * CELL) < wy - 1.05


func _stamp(fb: Dictionary, key: String, src: Flora.Buf, tf: Transform3D, tint: Color) -> void:
	if not fb.has(key):
		fb[key] = Flora._new_arrays()
	Flora.stamp(fb[key], src, tf, tint)


## Ground cover for a woods cell without a tree: grass tufts, ferns, bushes,
## the odd fallen log or stump.
func _undergrowth(fb: Dictionary, rng: RandomNumberGenerator, c: Vector2i, key: String, dens: float, body: StaticBody3D) -> void:
	if not is_terrain(c.x, c.y) or decks.has(c) or house_cells.has(c) or ch(c.x, c.y) != ",":
		return
	var on_path := false
	for pr in def.get("paths", []):
		if c.x >= int(pr[0]) and c.y >= int(pr[1]) and c.x <= int(pr[2]) and c.y <= int(pr[3]):
			on_path = true
	var wx := (c.x + 0.5) * CELL
	var wz := (c.y + 0.5) * CELL
	var lit := light_at(_tpoint(wx, wz) + Vector3(0, 1.0, 0), Vector3.ZERO, -1)
	if terrain_h(wx, wz) < -0.5:
		return
	if not river.is_empty():
		var rd := _river_dist(Vector2(c.x + 0.5, c.y + 0.5))
		var hw := float(river.w) * 0.5
		if rd < hw - 1.2:
			return
		if rd < hw + 1.8:
			# reeds along the banks
			for k in rng.randi_range(2, 4):
				var p := _tpoint(wx + rng.randf_range(-1.2, 1.2), wz + rng.randf_range(-1.2, 1.2))
				var s := rng.randf_range(1.6, 2.3)
				_stamp(fb, "grass" + key, Flora.template("grass", rng.randi() % 3).grass, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 0.6, s, s * 0.6)), p), lit * Color(0.9, 0.95, 0.7))
			return
	# grass everywhere but thinner on paths
	for k in (rng.randi_range(0, 1) if on_path else rng.randi_range(1, 3)):
		var p := _tpoint(wx + rng.randf_range(-1.2, 1.2), wz + rng.randf_range(-1.2, 1.2))
		var s := rng.randf_range(0.8, 1.3)
		_stamp(fb, "grass" + key, Flora.template("grass", rng.randi() % 3).grass, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p), lit * Color(rng.randf_range(0.85, 1.05), 1.0, rng.randf_range(0.8, 1.0)))
	if on_path or ground_blocked.has(c):
		return
	var r := rng.randf()
	var p := _tpoint(wx + rng.randf_range(-0.6, 0.6), wz + rng.randf_range(-0.6, 0.6))
	var rot := Basis(Vector3.UP, rng.randf() * TAU)
	if r < 0.1 + dens * 0.25:
		_stamp(fb, "fern" + key, Flora.template("fern", rng.randi() % 3).ferns, Transform3D(rot.scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), p), lit * 0.85)
	elif r < 0.16 + dens * 0.4:
		var t: Dictionary = Flora.template("bush", rng.randi() % 4)
		var tf := Transform3D(rot.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), p)
		_stamp(fb, "leaves" + key, t.leaves, tf, lit * Color(0.9, 1.0, 0.85))
		_stamp(fb, "leaves_far" + key, t.leaves, tf, lit * Color(0.9, 1.0, 0.85))
		_stamp(fb, "bark" + key, t.bark, tf, lit * 0.8)
	elif r < 0.175 + dens * 0.42:
		# a fallen log or a stump (solid; enemies route round it)
		var lg := rng.randf() < 0.6
		var t: Dictionary = Flora.template("log" if lg else "stump", rng.randi() % (3 if lg else 2))
		var tf := Transform3D(rot, p - Vector3(0, 0.08, 0))
		_stamp(fb, "bark" + key, t.bark, tf, lit * 0.8)
		_stamp(fb, "bark_far" + key, t.bark, tf, lit * 0.8)
		var cs := CollisionShape3D.new()
		if lg:
			var bx := BoxShape3D.new()
			bx.size = Vector3(float(t.h), float(t.r) * 1.7, float(t.r) * 1.9)
			cs.shape = bx
			cs.transform = Transform3D(rot, p + rot * Vector3(0, float(t.r) * 0.8, 0))
		else:
			var cy := CylinderShape3D.new()
			cy.radius = float(t.r) * 1.1
			cy.height = float(t.h) + 0.3
			cs.shape = cy
			cs.position = p + Vector3(0, float(t.h) * 0.5, 0)
		body.add_child(cs)
		ground_blocked[c] = true


func _add_item(groups: Dictionary, key: String, item: Array) -> void:
	if not groups.has(key):
		groups[key] = []
	groups[key].append(item)


## One terrain cell as _tsub x _tsub smooth-shaded quads (render + collision).
var _tfaces := PackedVector3Array()


func _terrain_cell(x: int, z: int, key: String) -> void:
	var st := _st("%s|%d|%d|%d" % [key, x / _chunk, z / _chunk, layer_of_cell(x, z)])
	var e := CELL / _tsub
	# (this cell's own floor level, also on its far edges)
	var fb := 0.0 if is_smooth(x, z) else base_at(x, z)
	# the cell's lattice: each point lit once, shared by the triangles round it
	var pts: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	var cols: Array[Color] = []
	for j in _tsub + 1:
		for i in _tsub + 1:
			var wx := x * CELL + i * e
			var wz := z * CELL + j * e
			var p := Vector3(wx, _noise_h(wx, wz) + fb, wz)
			var n := _tnormal(wx, wz)
			pts.append(p)
			nrm.append(n)
			cols.append(light_at(p, n, 1) * _ao(p, 1))
	for j in _tsub:
		for i in _tsub:
			var a := j * (_tsub + 1) + i
			for idx in [a, a + 1, a + _tsub + 2, a, a + _tsub + 2, a + _tsub + 1]:
				var p: Vector3 = pts[idx]
				st.set_color(cols[idx])
				st.set_normal(nrm[idx])
				st.set_uv(Vector2(p.x, p.z) / CELL)
				st.add_vertex(p)
				_tfaces.append(p)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floorf(p.x / CELL)), int(floorf(p.z / CELL)))


# --------------------------------------------------------------- build ----

## print how long each build step takes
static var profile := false


## mesh chunk size in cells (bigger on big maps: fewer, larger draws)
var _chunk := CHUNK


func build(d: Dictionary = Levels.DEFS["ch1"]) -> void:
	TexGen.clear_merge_cache()
	_los_cache.clear()
	_los_caching = true
	def = d
	dynamic = G.settings.get("light", "dynamic") != "classic"
	var _t3 := Time.get_ticks_msec()
	_parse()
	_chunk = int(def.get("chunk", 8 if w * h > 4000 else CHUNK))
	_tsub = int(def.get("tsub", TSUB))
	if profile: print("_parse() %d ms" % (Time.get_ticks_msec() - _t3))
	var _t6 := Time.get_ticks_msec()
	_build_heights()
	if profile: print("_build_heights() %d ms" % (Time.get_ticks_msec() - _t6))
	var _t9 := Time.get_ticks_msec()
	_parse_structures()
	if profile: print("_parse_structures() %d ms" % (Time.get_ticks_msec() - _t9))
	var _t12 := Time.get_ticks_msec()
	_build_terrain()
	if profile: print("_build_terrain() %d ms" % (Time.get_ticks_msec() - _t12))
	var _t15 := Time.get_ticks_msec()
	_build_rooms()
	if profile: print("_build_rooms() %d ms" % (Time.get_ticks_msec() - _t15))
	var _t18 := Time.get_ticks_msec()
	_clutter()
	if profile: print("_clutter() %d ms" % (Time.get_ticks_msec() - _t18))
	var _t21 := Time.get_ticks_msec()
	_build_mesh()
	if profile: print("_build_mesh() %d ms" % (Time.get_ticks_msec() - _t21))
	var _t24 := Time.get_ticks_msec()
	_build_collision()
	if profile: print("_build_collision() %d ms" % (Time.get_ticks_msec() - _t24))
	var _t27 := Time.get_ticks_msec()
	_bake_dyn()
	if profile: print("_bake_dyn() %d ms" % (Time.get_ticks_msec() - _t27))
	var _t30 := Time.get_ticks_msec()
	_build_structures()
	if profile: print("_build_structures() %d ms" % (Time.get_ticks_msec() - _t30))
	var _t31 := Time.get_ticks_msec()
	_build_detail()
	if profile: print("_build_detail() %d ms" % (Time.get_ticks_msec() - _t31))
	var _t33 := Time.get_ticks_msec()
	_build_woods()
	if profile: print("_build_woods() %d ms" % (Time.get_ticks_msec() - _t33))
	var _t36 := Time.get_ticks_msec()
	_los_caching = false
	_los_cache.clear()
	_build_water()
	if profile: print("_build_water() %d ms" % (Time.get_ticks_msec() - _t36))
	var _t39 := Time.get_ticks_msec()
	_build_lamps()
	if profile: print("_build_lamps() %d ms" % (Time.get_ticks_msec() - _t39))
	var _t42 := Time.get_ticks_msec()
	_build_doors()
	_build_signs()
	_build_shafts()
	if profile: print("_build_doors() %d ms" % (Time.get_ticks_msec() - _t42))
	var _t45 := Time.get_ticks_msec()
	_build_nav()
	if profile: print("_build_nav() %d ms" % (Time.get_ticks_msec() - _t45))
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
	_build_base()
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
					lights.append({"pos": Vector3(p.x, H_IN - 0.3, p.z), "col": _zone_color(x, z), "r": 13.5, "cell": Vector2i(x, z)})
				"X":
					lights.append({"pos": Vector3(p.x, p.y + 1.6, p.z), "col": Color(0.3, 0.9, 0.8), "r": 5.0, "glow": true})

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
		if ep[1] is Vector2:
			var ev: Vector2 = ep[1]
			spawns.props.append([ep[0], Vector3(ev.x * CELL, terrain_h(ev.x * CELL, ev.y * CELL) + 0.17, ev.y * CELL)])
			continue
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
				# not inside containers / under ramps / beside ramp feet
				if ground_blocked.has(Vector2i(x, z)):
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
## (light_at asks the same question for every vertex up a wall: the test is
## 2D, so it's cached by the two ground positions while the level builds)
var _los_cache := {}
var _los_caching := false


func _los2d(a: Vector3, b: Vector3) -> bool:
	if not _los_caching:
		return _los2d_raw(a, b)
	var key := Vector4(a.x, a.z, b.x, b.z)
	var hit = _los_cache.get(key)
	if hit != null:
		return hit
	var r := _los2d_raw(a, b)
	_los_cache[key] = r
	return r


func _los2d_raw(a: Vector3, b: Vector3) -> bool:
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
		direct = 0.4 if kind == 0 else (0.22 if kind == 1 else (0.45 if kind == 2 else 0.3))
		sun_k = 0.25
	var q := p + n * 0.15
	var c := world_to_cell(q)
	var col := Color(0.15, 0.155, 0.17)
	if _force_out or is_out(c.x, c.y):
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
		# daylight through windows and skylights
		var dl: float = _daylight.get(c, 0.0)
		if dl > 0.0:
			col += Color(0.5, 0.53, 0.58) * dl * (0.75 if dynamic else 1.0)
	for L in _lights_near(c):
		var lp: Vector3 = L.pos
		var dv := lp - q
		var d := dv.length()
		var r: float = L.r
		if d >= r or d < 0.001:
			continue
		if not _los2d(q, lp):
			continue
		if _shaded_by_platform(q, lp):
			continue
		var ndl := 0.7
		if n != Vector3.ZERO:
			ndl = clampf(n.dot(dv / d), 0.0, 1.0)
		var att := pow(1.0 - d / r, 1.25)
		col += (L.col as Color) * att * (0.35 + 0.65 * ndl) * 1.9 * direct
	return Color(minf(col.r, 1.0), minf(col.g, 1.0), minf(col.b, 1.0))


## (roofs are lit like open ground)
var _force_out := false
## lights that can reach each 4x4-cell block (light_at is called per vertex)
var _lgrid := {}
var _lgrid_n := -1


func _lights_near(c: Vector2i) -> Array:
	if _lgrid_n != lights.size():
		_lgrid.clear()
		_lgrid_n = lights.size()
	var k := Vector2i(c.x >> 2, c.y >> 2)
	if _lgrid.has(k):
		return _lgrid[k]
	var r0 := Rect2(Vector2(k.x * 4, k.y * 4) * CELL, Vector2(4, 4) * CELL)
	var out: Array = []
	for L in lights:
		var lp: Vector3 = L.pos
		var cp := Vector2(clampf(lp.x, r0.position.x, r0.end.x), clampf(lp.z, r0.position.y, r0.end.y))
		if cp.distance_to(Vector2(lp.x, lp.z)) < float(L.r) + 0.5:
			out.append(L)
	_lgrid[k] = out
	return out


func _ao(p: Vector3, kind: int) -> float:
	if kind == 0:
		if p.y - _ao_base < 0.01:
			return 0.62
		if p.y - _ao_base > 2.9:
			return 0.85
		return 1.0
	var s := 0.0
	for off in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		var oc := Vector2i(int(floorf((p.x + off.x) / CELL)), int(floorf((p.z + off.y) / CELL)))
		if is_solid(oc.x, oc.y):
			s += 1.0
		elif kind == 1 and (ground_blocked.has(oc) or house_cells.has(oc)):
			# (containers, blocks, houses: the ground round them darkens too)
			s += 0.5
	return 1.0 - (0.17 if kind == 1 else 0.1) * s


func _st(key: String) -> SurfaceTool:
	if not _sts.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sts[key] = st
	return _sts[key]


## Emit a subdivided quad with per-vertex baked light. kind: 0 wall, 1 floor, 2 ceiling.
var _rocky := false
var _rock_noise: FastNoiseLite


## Where a rock-wall vertex really is: the same 3D offset for the same point
## (so neighbouring faces stay joined), bigger in the middle of the wall.
func _rock_off(p: Vector3) -> Vector3:
	if _rock_noise == null:
		_rock_noise = FastNoiseLite.new()
		_rock_noise.seed = 77
		_rock_noise.frequency = 0.45
		_rock_noise.fractal_octaves = 3
	var nz := _rock_noise
	var k := clampf(p.y / 1.2, 0.0, 1.0) * 0.6 + 0.4
	return Vector3(nz.get_noise_3d(p.x, p.y, p.z), nz.get_noise_3d(p.x + 31.0, p.y * 0.6, p.z - 17.0) * 0.5, nz.get_noise_3d(p.x - 53.0, p.y, p.z + 29.0)) * 0.55 * k


# ------------------------------------------------------------- dressing ----
## Breaking up the grid: chamfered inside corners (indoors, outdoors and in
## the rock), pilasters on long walls, baseboards and cornices indoors, and
## pipe runs along some walls under the ceiling.
func _dress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(def.get("title", "")))
	var body := StaticBody3D.new()
	body.collision_layer = G.L_WORLD
	body.collision_mask = 0
	add_child(body)
	var pipes: Array = []
	for z in h:
		for x in w:
			if is_solid(x, z) or not in_bounds(x, z):
				continue
			var c := ch(x, z)
			if c == "D" or is_terrain(x, z) or decks.has(Vector2i(x, z)) or ground_blocked.has(Vector2i(x, z)):
				continue
			var out := is_out(x, z)
			var fb := base_at(x, z)
			var hgt := ceil_h(x, z) - fb
			_ao_base = fb
			# inside corners: a 45-degree wall piece
			for dx in [-1, 1]:
				for dz in [-1, 1]:
					if not (is_solid(x + dx, z) and is_solid(x, z + dz) and is_solid(x + dx, z + dz)):
						continue
					if ch(x + dx, z) == "~" or ch(x, z + dz) == "~" or ch(x + dx, z + dz) == "~":
						continue
					if ch(x - dx, z) == "D" or ch(x, z - dz) == "D":
						continue
					var wk := _wall_key(ch(x + dx, z))
					var L := 2.4 if wk == "rock" else (1.7 if out else 1.0)
					var P := Vector3((x + (1 if dx > 0 else 0)) * CELL, fb, (z + (1 if dz > 0 else 0)) * CELL)
					var A := P + Vector3(0, 0, -dz * L)
					var B := P + Vector3(-dx * L, 0, 0)
					var nn := Vector3(-dx, 0, -dz).normalized()
					if wk == "rock":
						_rocky = true
					_quad(wk, A, B - A, Vector3(0, hgt, 0), nn, 2 if wk != "rock" else 3, maxi(2, int(ceilf(hgt / (1.5 if wk != "rock" else 0.7)))), Vector2.ZERO, Vector2(L / CELL * 1.4, -hgt / H_IN), 0)
					_rocky = false
					if out:
						_tri(wk, A + Vector3(0, hgt, 0), B + Vector3(0, hgt, 0), P + Vector3(0, hgt, 0), Vector3.UP, 0)
					var cs := CollisionShape3D.new()
					var cv := ConvexPolygonShape3D.new()
					cv.points = PackedVector3Array([A, B, P, A + Vector3(0, hgt, 0), B + Vector3(0, hgt, 0), P + Vector3(0, hgt, 0)])
					cs.shape = cv
					body.add_child(cs)
			if out:
				# outdoor walls: heavy buttresses now and then (not on rock)
				for d in DIRS:
					var wx2: int = x + d.x
					var wz2: int = z + d.y
					if not is_solid(wx2, wz2) or _wall_key(ch(wx2, wz2)) == "rock" or ch(wx2, wz2) == "~":
						continue
					var al := Vector2i(absi(d.y), absi(d.x))
					var ix := x * al.x + z * al.y
					if ix % 4 != 2 or is_solid(x - al.x, z - al.y) or is_solid(x + al.x, z + al.y):
						continue
					var f2 := _face_geom(wx2, wz2, -d)
					var nn2: Vector3 = f2[2]
					var sd: Vector3 = (f2[1] as Vector3).normalized()
					var mid2: Vector3 = (f2[0] as Vector3) + (f2[1] as Vector3) * 0.5 + Vector3(0, fb, 0)
					var bw := 0.45
					var bd := 0.55
					var bh := hgt * 0.8
					var wk2 := _wall_key(ch(wx2, wz2))
					_quad(wk2, mid2 - sd * bw + nn2 * bd, sd * bw * 2.0, Vector3(0, bh, 0), nn2, 1, maxi(2, int(bh / 1.5)), Vector2.ZERO, Vector2(0.36, -bh / H_IN), 0)
					_quad(wk2, mid2 - sd * bw, nn2 * bd, Vector3(0, bh, 0), -sd, 1, maxi(2, int(bh / 1.5)), Vector2.ZERO, Vector2(0.22, -bh / H_IN), 0)
					_quad(wk2, mid2 + sd * bw + nn2 * bd, -nn2 * bd, Vector3(0, bh, 0), sd, 1, maxi(2, int(bh / 1.5)), Vector2.ZERO, Vector2(0.22, -bh / H_IN), 0)
					_quad(wk2, mid2 - sd * bw + Vector3(0, bh, 0), sd * bw * 2.0, nn2 * bd, Vector3.UP, 1, 1, Vector2.ZERO, Vector2(0.36, 0.2), 0)
					var bc := CollisionShape3D.new()
					var bbx := BoxShape3D.new()
					bbx.size = Vector3(absf(sd.x) * bw * 2.0 + absf(nn2.x) * bd, bh, absf(sd.z) * bw * 2.0 + absf(nn2.z) * bd)
					bc.shape = bbx
					bc.position = mid2 + nn2 * bd * 0.5 + Vector3(0, bh * 0.5, 0)
					body.add_child(bc)
				continue
			# indoor walls: baseboard, cornice, a pilaster every few cells, pipes
			for d in DIRS:
				var wx: int = x + d.x
				var wz: int = z + d.y
				if not is_solid(wx, wz):
					continue
				var wk := _wall_key(ch(wx, wz))
				var f := _face_geom(wx, wz, -d)
				var o: Vector3 = f[0] + Vector3(0, fb, 0)
				var ua: Vector3 = f[1]
				var nn: Vector3 = f[2]
				# baseboard (dark trim) and cornice (pale)
				_quad("gunmetal", o + nn * 0.035, ua, Vector3(0, 0.14, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.1), 0)
				_quad("gunmetal", o + nn * 0.035 + Vector3(0, 0.14, 0), ua, -nn * 0.035, Vector3.UP, 1, 1, Vector2.ZERO, Vector2(1, 0.05), 0)
				_quad("concrete", o + nn * 0.09 + Vector3(0, hgt - 0.16, 0), ua, Vector3(0, 0.16, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.1), 0)
				_quad("concrete", o + Vector3(0, hgt - 0.16, 0), ua, nn * 0.09, Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(1, 0.05), 0)
				if hgt > 2.0 and hgt <= 6.5:
					# the trim rail on the two-tone line
					_quad("gunmetal", o + nn * 0.045 + Vector3(0, WAINSCOT - 0.035, 0), ua, Vector3(0, 0.07, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.06), 0)
					_quad("gunmetal", o + Vector3(0, WAINSCOT + 0.035, 0) + nn * 0.045, ua, -nn * 0.045, Vector3.UP, 1, 1, Vector2.ZERO, Vector2(1, 0.03), 0)
					# a strip of light in the area's colour, just under the cornice
					_flat_col = _accent(x, z)
					_quad("accent", o + nn * 0.093 + Vector3(0, hgt - 0.24, 0), ua, Vector3(0, 0.07, 0), nn, 1, 1, Vector2.ZERO, Vector2.ONE, 0)
					_flat_col = Color(0, 0, 0, 0)
				# a painted walkway line on the floor along the wall
				if c != "D" and not decks.has(Vector2i(x, z)):
					_quad("paint", o + nn * 0.42 + Vector3(0, 0.006, 0), ua, nn * 0.07, Vector3.UP, 1, 1, Vector2.ZERO, Vector2(1, 0.05), 1)
				# along a straight wall: pilasters every third cell
				var along := Vector2i(absi(d.y), absi(d.x))
				var idx := (x * along.x + z * along.y)
				var run_ok := is_solid(wx - along.x, wz - along.y) and is_solid(wx + along.x, wz + along.y) \
					and not is_solid(x - along.x, z - along.y) and not is_solid(x + along.x, z + along.y)
				if run_ok and idx % 3 == 1 and hgt <= 6.0 and not _windows.has(Vector2i(wx, wz)):
					var mid := o + ua * 0.5
					var side := ua.normalized()
					var pw := 0.22
					var pd := 0.16
					_quad(wk, mid - side * pw + nn * pd, side * pw * 2.0, Vector3(0, hgt, 0), nn, 1, maxi(2, int(hgt / 1.5)), Vector2.ZERO, Vector2(0.2, -hgt / H_IN), 0)
					_quad(wk, mid - side * pw, nn * pd, Vector3(0, hgt, 0), -side, 1, maxi(2, int(hgt / 1.5)), Vector2.ZERO, Vector2(0.07, -hgt / H_IN), 0)
					_quad(wk, mid + side * pw + nn * pd, -nn * pd, Vector3(0, hgt, 0), side, 1, maxi(2, int(hgt / 1.5)), Vector2.ZERO, Vector2(0.07, -hgt / H_IN), 0)
					# a vertical light strip up the face of each pilaster
					_flat_col = _accent(x, z)
					_quad("accent", mid - side * 0.035 + nn * (pd + 0.006) + Vector3(0, WAINSCOT + 0.2, 0), side * 0.07, Vector3(0, hgt - WAINSCOT - 0.55, 0), nn, 1, 1, Vector2.ZERO, Vector2.ONE, 0)
					_flat_col = Color(0, 0, 0, 0)
					var pc := CollisionShape3D.new()
					var pb := BoxShape3D.new()
					pb.size = Vector3(absf(side.x) * pw * 2.0 + absf(nn.x) * pd, hgt, absf(side.z) * pw * 2.0 + absf(nn.z) * pd)
					pc.shape = pb
					pc.position = mid + nn * pd * 0.5 + Vector3(0, hgt * 0.5, 0)
					body.add_child(pc)
				# a pipe run under the ceiling (industrial walls, now and then)
				if wk in ["metal", "tile", "concrete", "rust"] and run_ok and idx % 5 == 0 and rng.randf() < 0.45:
					pipes.append([o + ua * 0.5 + nn * 0.16 + Vector3(0, hgt - 0.42, 0), ua.normalized(), CELL * 3.0, layer_of_cell(x, z)])
	_ao_base = 0.0
	_beams()
	_beams_z()
	_door_frames()
	if not pipes.is_empty():

		_build_pipes(pipes)


## Ceiling beams: wall to wall across indoor rooms, every third row, as one
## piece per run (runs of 5+ cells under the same ceiling).
func _beams() -> void:
	for z in range(1, h - 1):
		if z % 3 != 0:
			continue
		var x := 0
		while x < w:
			if is_solid(x, z) or is_out(x, z) or ch(x, z) == "D" or ceil_h(x, z) > 6.0:
				x += 1
				continue
			var x0 := x
			var hh := ceil_h(x, z)
			while x < w and not is_solid(x, z) and not is_out(x, z) and ch(x, z) != "D" and absf(ceil_h(x, z) - hh) < 0.01:
				x += 1
			if x - x0 < 5 or not is_solid(x0 - 1, z) or not is_solid(x, z):
				continue
			var o := Vector3(x0 * CELL, hh - 0.32, (z + 0.5) * CELL - 0.16)
			var ua := Vector3((x - x0) * CELL, 0, 0)
			var segs := x - x0
			_quad("concrete", o, ua, Vector3(0, 0, 0.32), Vector3.DOWN, segs, 1, Vector2.ZERO, Vector2(segs, 0.12), 0)
			_quad("concrete", o, ua, Vector3(0, 0.32, 0), Vector3(0, 0, -1), segs, 1, Vector2.ZERO, Vector2(segs, 0.12), 0)
			_quad("concrete", o + Vector3(0, 0, 0.32), ua, Vector3(0, 0.32, 0), Vector3(0, 0, 1), segs, 1, Vector2.ZERO, Vector2(segs, 0.12), 0)


## The accent colour for an area: its lamp colour, a little saturated.
func _accent(x: int, z: int) -> Color:
	var c := _zone_color(x, z)
	return Color(c.r, c.g, c.b).lerp(Color(c.r * c.r, c.g * c.g, c.b * c.b), 0.35) * 0.95 + Color(0.03, 0.03, 0.03, 1.0)


## The other way across: beams along Z every third column, so big ceilings
## read as a grid (a hair lower where they cross the X beams).
func _beams_z() -> void:
	for x in range(1, w - 1):
		if x % 3 != 0:
			continue
		var z := 0
		while z < h:
			if is_solid(x, z) or is_out(x, z) or ch(x, z) == "D" or ceil_h(x, z) > 6.0:
				z += 1
				continue
			var z0 := z
			var hh := ceil_h(x, z)
			while z < h and not is_solid(x, z) and not is_out(x, z) and ch(x, z) != "D" and absf(ceil_h(x, z) - hh) < 0.01:
				z += 1
			if z - z0 < 5 or not is_solid(x, z0 - 1) or not is_solid(x, z):
				continue
			var o := Vector3((x + 0.5) * CELL - 0.14, hh - 0.3, z0 * CELL)
			var va := Vector3(0, 0, (z - z0) * CELL)
			var segs := z - z0
			_quad("concrete", o, Vector3(0.28, 0, 0), va, Vector3.DOWN, 1, segs, Vector2.ZERO, Vector2(0.12, segs), 0)
			_quad("concrete", o, va, Vector3(0, 0.3, 0), Vector3(-1, 0, 0), segs, 1, Vector2.ZERO, Vector2(segs, 0.12), 0)
			_quad("concrete", o + Vector3(0.28, 0, 0), va, Vector3(0, 0.3, 0), Vector3(1, 0, 0), segs, 1, Vector2.ZERO, Vector2(segs, 0.12), 0)


## Doorways: steel jambs with a hazard band on both faces, chevrons on the
## floor either side, and a lit room code on the wall beside the door.
var _signs: Array = []


func _door_frames() -> void:
	var rid := {}
	for z in h:
		for x in w:
			if ch(x, z) != "D":
				continue
			var fb := base_at(x, z)
			var top := minf(ceil_h(x, z) - fb, 3.0)
			# the doorway runs along `pass_d`; the jambs sit at its two sides
			var span_x := is_solid(x - 1, z) or is_solid(x + 1, z) or ch(x - 1, z) == "D" or ch(x + 1, z) == "D"
			var pass_d := Vector2i(0, 1) if span_x else Vector2i(1, 0)
			var side := Vector3(1, 0, 0) if span_x else Vector3(0, 0, 1)
			var ctr := cell_center(x, z) * Vector3(1, 0, 1) + Vector3(0, fb, 0)
			for sg: int in [-1, 1]:
				var face := ctr + Vector3(pass_d.x, 0, pass_d.y) * (CELL * 0.5 * sg)
				var nn := Vector3(pass_d.x, 0, pass_d.y) * sg
				var rc := Vector2i(x, z) + pass_d * sg
				if not in_bounds(rc.x, rc.y) or is_solid(rc.x, rc.y):
					continue
				_ao_base = fb
				for js: float in [-1.0, 1.0]:
					# (only where a wall actually flanks the doorway)
					var wc := Vector2i(x, z) + Vector2i(int(side.x * js), int(side.z * js))
					if not is_solid(wc.x, wc.y):
						continue
					var jc := face + side * (CELL * 0.5 * js)
					var a := jc - side * (0.2 * js)
					_quad("gunmetal", a + nn * 0.14 - side * 0.0, side * (0.2 * js), Vector3(0, top, 0), nn, 1, 2, Vector2.ZERO, Vector2(0.2, 1.0), 0)
					_quad("gunmetal", a, nn * 0.14, Vector3(0, top, 0), -side * js, 1, 2, Vector2.ZERO, Vector2(0.1, 1.0), 0)
					_quad("hazard", a + nn * 0.145 + Vector3(0, 1.0, 0), side * (0.2 * js), Vector3(0, 0.35, 0), nn, 1, 1, Vector2.ZERO, Vector2(0.3, 0.5), 0)
				# chevrons on the floor at the threshold
				_quad("hazard", face - side * (CELL * 0.5) + Vector3(0, 0.007, 0), side * CELL, nn * 0.35, Vector3.UP, 2, 1, Vector2.ZERO, Vector2(2.0, 0.3), 1)
				# a lit room code by the door, on the room's side
				if not is_out(rc.x, rc.y) and _signs.size() < 48:
					var r := room[rc.y * w + rc.x] if room.size() == w * h else -1
					if r >= 0:
						if not rid.has(r):
							rid[r] = rid.size() + 1
						_signs.append([face + nn * 0.02 + side * (CELL * 0.5 + 0.55) + Vector3(0, 2.05, 0), nn, "%s-%02d" % [char(65 + int(rid[r]) % 6), int(rid[r])], _accent(x, z)])
	_ao_base = 0.0


func _build_signs() -> void:
	for sgn in _signs:
		var l := Label3D.new()
		l.text = sgn[2]
		l.font = Ui.font()
		l.font_size = 64
		l.pixel_size = float(sgn[4]) if sgn.size() > 4 and float(sgn[4]) > 0.0 else 0.0035
		l.modulate = (sgn[3] as Color) * 1.4
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.visibility_range_end = 28.0
		add_child(l)
		var nn: Vector3 = sgn[1]
		l.look_at_from_position(sgn[0], sgn[0] - nn, Vector3.UP)
	_signs.clear()


func _build_pipes(runs: Array) -> void:
	var by_layer := {}
	var cyl := TexGen.prim("cyl", Vector3(0.12, 1.0, 0.12))
	var band := TexGen.prim("cyl", Vector3(0.15, 0.05, 0.15))
	for r in runs:
		var at: Vector3 = r[0]
		var dir: Vector3 = r[1]
		var ln: float = r[2]
		var lay: int = r[3]
		if not by_layer.has(lay):
			by_layer[lay] = []
		var lit := light_at(at, Vector3.UP, 0)
		var bas := Basis(Vector3.UP.cross(dir).normalized(), PI * 0.5) if absf(dir.x) > 0.5 else Basis(Vector3.RIGHT, PI * 0.5)
		for k in [-1.0, 1.0]:
			var p := at + Vector3(0, k * 0.09 + 0.09, 0)
			by_layer[lay].append([cyl, Transform3D(bas * Basis.from_scale(Vector3(1, ln, 1)), p), lit * (0.75 if k < 0 else 0.6), true])
		for t in [-0.4, 0.0, 0.4]:
			by_layer[lay].append([band, Transform3D(bas, at + dir * ln * t + Vector3(0, 0.09, 0)), lit * 0.45, true])
	for lay in by_layer:
		var mi := MeshInstance3D.new()
		mi.mesh = TexGen.merge(by_layer[lay])
		mi.material_override = TexGen.mat("gunmetal")
		mi.layers = lay
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)



## A single triangle on the level mesh (lit like _quad), facing n.
func _tri(key: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, kind: int) -> void:
	var cc := world_to_cell((a + b + c) / 3.0 + n * 0.2)
	var st := _st("%s|%d|%d|%d" % [key, cc.x / _chunk, cc.y / _chunk, layer_of_cell(cc.x, cc.y)])
	var pts := [a, b, c]
	if (b - a).cross(c - a).dot(n) > 0.0:
		pts = [a, c, b]
	for p in pts:
		st.set_color(light_at(p, n, kind) * _ao(p, kind))
		st.set_normal(n)
		st.set_uv(Vector2(p.x + p.z, p.y) / CELL)
		st.add_vertex(p)


## (design language: a tint on the baked light, or a flat colour for the
## glowing accent strips)
var _tint := Color.WHITE
var _flat_col := Color(0, 0, 0, 0)


func _quad(key: String, o: Vector3, ua: Vector3, va: Vector3, n: Vector3, nu: int, nv: int, uv0: Vector2, uvd: Vector2, kind: int) -> void:
	var cc := world_to_cell(o + ua * 0.5 + va * 0.5 + n * 0.2)
	var st := _st("%s|%d|%d|%d" % [key, cc.x / _chunk, cc.y / _chunk, layer_of_cell(cc.x, cc.y)])
	var pts := []
	var cols := []
	var uvs := []
	for j in nv + 1:
		for i in nu + 1:
			var fu := float(i) / nu
			var fv := float(j) / nv
			var p := o + ua * fu + va * fv
			cols.append(_flat_col if _flat_col.a > 0.0 else light_at(p, n, kind) * _ao(p, kind) * _tint)
			if _rocky:
				p += _rock_off(p)
			pts.append(p)
			uvs.append(uv0 + Vector2(uvd.x * fu, uvd.y * fv))
	# displaced (rock): per-vertex normals from the bumpy grid
	var nrm := []
	for j in nv + 1:
		for i in nu + 1:
			if not _rocky:
				nrm.append(n)
				continue
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, nu)
			var j0 := maxi(j - 1, 0)
			var j1 := mini(j + 1, nv)
			var du: Vector3 = pts[j * (nu + 1) + i1] - pts[j * (nu + 1) + i0]
			var dv: Vector3 = pts[j1 * (nu + 1) + i] - pts[j0 * (nu + 1) + i]
			var cn := du.cross(dv).normalized()
			if cn.dot(n) < 0.0:
				cn = -cn
			nrm.append(cn.lerp(n, 0.25).normalized())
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
				st.set_normal(nrm[idx])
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
		"B":
			return "brick"
		"R":
			return "rust"
		"C":
			return "rock"
	return "concrete"


func _build_mesh() -> void:
	_find_openings()
	for z in h:
		for x in w:
			if is_solid(x, z):
				if ch(x, z) == "~":
					continue   # (the invisible edge of the world: out at sea)
				var key := _wall_key(ch(x, z))
				for d in DIRS:
					var nx: int = x + d.x
					var nz: int = z + d.y
					if not in_bounds(nx, nz) or is_solid(nx, nz):
						continue
					var nb := base_at(nx, nz)
					var hgt := ceil_h(nx, nz) - nb
					var f := _face_geom(x, z, d)
					var fo: Vector3 = f[0]
					fo.y = nb
					_ao_base = nb
					if _windows.has(Vector2i(x, z)) and hgt > WIN_TOP + 0.2:
						_window_face(key, fo, f[1], f[2], hgt, not is_out(nx, nz), int(_windows[Vector2i(x, z)]))
						_ao_base = 0.0
						continue
					if _sunk and is_terrain(nx, nz):
						# (walls along carved ground reach down past the river bed)
						fo.y -= 5.0
						hgt += 5.0
					if key == "rock":
						# cliffs: finely cut and pushed about by noise (see _quad)
						_rocky = true
						_quad(key, fo, f[1], Vector3(0, hgt, 0), f[2], 5, maxi(3, int(ceilf(hgt / 0.7))),
							Vector2(0, hgt / H_IN), Vector2(1, -hgt / H_IN), 0)
						_rocky = false
					elif not is_out(nx, nz) and hgt > 2.0 and hgt <= 6.5:
						# indoors, two-tone: a darker lower band (the trim rail on
						# top of it is dressing)
						_tint = Color(0.6, 0.61, 0.66)
						_quad(key, fo, f[1], Vector3(0, WAINSCOT, 0), f[2], 2, 1,
							Vector2(0, hgt / H_IN), Vector2(1, -WAINSCOT / H_IN), 0)
						_tint = Color.WHITE
						var uh := hgt - WAINSCOT
						_quad(key, fo + Vector3(0, WAINSCOT, 0), f[1], Vector3(0, uh, 0), f[2], 2, maxi(1, int(ceilf(uh / 1.5))),
							Vector2(0, uh / H_IN), Vector2(1, -uh / H_IN), 0)
					else:
						_quad(key, fo, f[1], Vector3(0, hgt, 0), f[2], 2, maxi(2, int(ceilf(hgt / 1.5))),
							Vector2(0, hgt / H_IN), Vector2(1, -hgt / H_IN), 0)
				_ao_base = 0.0
				continue
			var c := ch(x, z)
			var fb := base_at(x, z)
			var o := Vector3(x * CELL, fb, z * CELL)
			_ao_base = fb
			if _has_base:
				_ledges(x, z)
			var fk := "floor"
			if is_out(x, z):
				fk = "ground"
			elif c == "X":
				fk = "exit"
			fk = _floor_tex(x, z, fk)
			if is_terrain(x, z):
				_ao_base = 0.0
				if _sunk and fk == "grass":
					# mud on the river bed and the banks below the waterline
					var lo := INF
					for k in 4:
						lo = minf(lo, terrain_h((x + float(k % 2)) * CELL, (z + float(k / 2)) * CELL))
					if lo < -0.3:
						fk = "dirt"
					elif def.terrain.has("island") and lo < 0.6 and Island.coast(x + 0.5, z + 0.5) > 0.86:
						fk = "dirt"   # (the beach)

				_terrain_cell(x, z, fk)
				continue
			_quad(fk, o, Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.UP, 2, 2, Vector2.ZERO, Vector2.ONE, 1)
			if not is_out(x, z) and _skylights.has(Vector2i(x, z)):
				_skylight(x, z, o, ceil_h(x, z))
			elif not is_out(x, z):
				_quad("ceiling", Vector3(o.x, ceil_h(x, z), o.z), Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.DOWN, 2, 2, Vector2.ZERO, Vector2.ONE, 2)
			_ao_base = 0.0
			# lintel above doors that open onto the courtyard
			if c == "D" or (_has_base and not is_out(x, z)):

				var lk := "concrete"
				for d in DIRS:
					if is_solid(x + d.x, z + d.y):
						lk = _wall_key(ch(x + d.x, z + d.y))
						break
				# (also into any taller room or hall)
				for d in DIRS:
					var nh := ceil_h(x + d.x, z + d.y)
					if nh > ceil_h(x, z) + 0.05:
						var f := _face_geom(x, z, d)
						var lo: Vector3 = f[0]
						lo.y = ceil_h(x, z)
						var lh := nh - lo.y
						_quad(lk, lo, f[1], Vector3(0, lh, 0), f[2], 2, maxi(2, int(ceilf(lh / 1.5))), Vector2(0, lh / H_IN), Vector2(1, -lh / H_IN), 0)
	if def.get("roofs", false):
		_roofs()
	_dress()
	var _tc := Time.get_ticks_msec()
	for key in _sts.keys():
		var st: SurfaceTool = _sts[key]
		var parts: PackedStringArray = (key as String).split("|")
		var mi := MeshInstance3D.new()
		st.generate_tangents()
		mi.mesh = st.commit()
		mi.material_override = _special_mat(parts[0])
		mi.layers = int(parts[3])
		# walls must block lamp light (shadows), or it bleeds into the next room
		# only walls can block light; floors and ceilings never need to cast
		# (open ground doesn't either: it only shades itself, badly, under the sun)
		var caster := dynamic and parts[0] not in ["floor", "ground", "exit", "ceiling", "grass", "dirt", "forest", "accent", "paint", "hazard", "sand", "glass"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if caster else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_sts.clear()
	if profile: print("  mesh commit+tangents %d ms" % (Time.get_ticks_msec() - _tc))


## Where this cell's floor stands above a neighbour's: the ledge face down to
## it, with a steel nosing along the edge.
func _ledges(x: int, z: int) -> void:
	var fb := base_at(x, z)
	for d in DIRS:
		var nx: int = x + d.x
		var nz: int = z + d.y
		if not in_bounds(nx, nz) or is_solid(nx, nz):
			continue
		var nb := base_at(nx, nz)
		if nb > fb - 0.01 or _smooth_edge(x, z, nx, nz):
			continue
		var f := _face_geom(x, z, d)
		var o: Vector3 = f[0]
		o.y = nb
		if _sunk and is_terrain(nx, nz):
			o.y -= 5.0
		var rh := fb - o.y
		var out := is_out(x, z) or is_out(nx, nz)
		var key: String = _ledge_tex.get(z * w + x, def.get("riser", "concrete" if not out else "brick"))

		_ao_base = nb
		# (no rock displacement here: it would open cracks along the top edge)
		_quad(key, o, f[1], Vector3(0, rh, 0), f[2], 2 if key != "rock" else 4, maxi(1, int(ceilf(rh / (1.5 if key != "rock" else 0.7)))),
			Vector2(0, rh / H_IN), Vector2(1, -rh / H_IN), 0)

		if key != "rock":
			var nn: Vector3 = f[2]
			_quad("hazard" if rh < 1.3 else "gunmetal", o + Vector3(0, rh - 0.1, 0) + nn * 0.02, f[1], Vector3(0, 0.1, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.08), 0)
		_ao_base = fb


## Seen from the hills, buildings need tops: a roof over every indoor cell at
## the height of the outside walls, and a cap on every wall.
func _roofs() -> void:
	_force_out = true
	for z in h:
		for x in w:
			var o := Vector3(x * CELL, 0, z * CELL)
			if is_solid(x, z):
				if ch(x, z) == "~":
					continue
				var top := -INF
				for d in DIRS8:
					var nx: int = x + d.x
					var nz: int = z + d.y
					if in_bounds(nx, nz) and not is_solid(nx, nz):
						top = maxf(top, _roof_y(nx, nz))
				if top > -INF:
					_quad(_wall_key(ch(x, z)), o + Vector3(0, top, 0), Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.UP, 1, 1, Vector2.ZERO, Vector2.ONE, 2)
			elif not is_out(x, z):
				_quad("rust", o + Vector3(0, _roof_y(x, z), 0), Vector3(CELL, 0, 0), Vector3(0, 0, CELL), Vector3.UP, 1, 1, Vector2.ZERO, Vector2.ONE, 2)
	_force_out = false


func _roof_y(x: int, z: int) -> float:
	if is_out(x, z):
		return ceil_h(x, z)
	return maxf(ceil_h(x, z), float(def.get("h_out", H_OUT)) + base_at(x, z))


## Two open-terrain cells either side of a smooth hill's edge (no ledge).
func _smooth_edge(x: int, z: int, nx: int, nz: int) -> bool:
	return (is_smooth(x, z) or is_smooth(nx, nz)) and is_terrain(x, z) and is_terrain(nx, nz)


## Level surfaces with their own look: the glowing accent strips (flat
## vertex colour, bright enough to bloom) and floor paint (yellow, lit).
static var _accent_mat: StandardMaterial3D
static var _paint_mat: ShaderMaterial
static var _glow_mat: StandardMaterial3D
static var _glass_mat: StandardMaterial3D


func _special_mat(key: String) -> Material:
	if key.begins_with("glow"):
		# light panels, screens, indicator strips: their colour is the vertex
		# colour, so every one shares this material (and a batch)
		if _glow_mat == null:
			_glow_mat = StandardMaterial3D.new()
			_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_glow_mat.vertex_color_use_as_albedo = true
			_glow_mat.albedo_color = Color(1.6, 1.6, 1.6)
		return _glow_mat
	if key == "accent":
		if _accent_mat == null:
			_accent_mat = StandardMaterial3D.new()
			_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_accent_mat.vertex_color_use_as_albedo = true
			_accent_mat.albedo_color = Color(1.7, 1.7, 1.7)
		return _accent_mat
	if key == "glass":
		if _glass_mat:
			return _glass_mat
		var gm := StandardMaterial3D.new()
		_glass_mat = gm
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.albedo_color = Color(0.62, 0.74, 0.8, 0.14)
		gm.roughness = 0.05
		gm.metallic_specular = 0.9
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return gm
	if key == "paint":
		if _paint_mat == null:
			_paint_mat = TexGen.mat("concrete").duplicate()
			_paint_mat.set_shader_parameter("tint", Color(1.05, 0.78, 0.18))
			_paint_mat.set_shader_parameter("macro", 0.0)
		return _paint_mat
	return TexGen.mat(key)


# ------------------------------------------------------------- openness ----
## Windows where one wall stands between a room and the open air, and
## skylights in big rooms: views out, daylight in (baked), light shafts.
const WIN_SILL := 1.0
const WIN_TOP := 2.3
const WIN_MARGIN := 0.35
var _windows := {}     # wall cell -> reveal depth in cells (0: the far cell of a thick wall)
var _skylights := {}   # floor cell -> true
var _daylight := {}    # cell -> extra daylight 0..1
var _shafts: Array = []


func _find_openings() -> void:
	_windows.clear()
	_skylights.clear()
	_daylight.clear()
	if def.get("no_openings", false):
		return
	for z in range(1, h - 1):
		for x in range(1, w - 1):
			var c := ch(x, z)
			if not "#MTBR".contains(c) or (x + z) % 2 != 0:
				continue
			for ax in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var a: Vector2i = Vector2i(x, z) + ax
				var b: Vector2i = Vector2i(x, z) - ax
				var thick := 1
				# (walls two cells thick: look through both)
				if not is_solid(a.x, a.y) and is_solid(b.x, b.y) and "#MTBR".contains(ch(b.x, b.y)) and not _windows.has(b):
					var b2: Vector2i = b - ax
					if not is_solid(b2.x, b2.y) and is_out(b2.x, b2.y) and not is_out(a.x, a.y):
						var pp2 := Vector2i(ax.y, ax.x)
						if is_solid(b.x + pp2.x, b.y + pp2.y) and is_solid(b.x - pp2.x, b.y - pp2.y):
							b = b2
							thick = 2
				if is_solid(a.x, a.y) or is_solid(b.x, b.y):
					continue
				var a_in := not is_out(a.x, a.y) and ch(a.x, a.y) != "D"
				var b_in := not is_out(b.x, b.y) and ch(b.x, b.y) != "D"
				if a_in == b_in:
					continue
				var inside: Vector2i = a if a_in else b
				# a straight wall, no doors next to it, room enough under the ceiling
				var pp := Vector2i(ax.y, ax.x)
				if not is_solid(x + pp.x, z + pp.y) or not is_solid(x - pp.x, z - pp.y):
					continue
				if ch(inside.x + pp.x, inside.y + pp.y) == "D" or ch(inside.x - pp.x, inside.y - pp.y) == "D":
					continue
				if ceil_h(inside.x, inside.y) - base_at(inside.x, inside.y) < WIN_TOP + 0.4 or absf(base_at(a.x, a.y) - base_at(b.x, b.y)) > 0.05:
					continue
				if thick == 2:
					if inside != a:
						continue
					_windows[Vector2i(x, z)] = 2
					_windows[Vector2i(x, z) - ax] = 0
				else:
					_windows[Vector2i(x, z)] = 1
				# daylight spills in: strongest by the window, fading into the room
				var into: Vector2i = inside - Vector2i(x, z)
				for k in 4:
					for l in range(-1, 2):
						var dc: Vector2i = inside + into * k + pp * l
						var v := (1.0 - k * 0.24) * (1.0 if l == 0 else 0.55) * 0.55
						_daylight[dc] = maxf(_daylight.get(dc, 0.0), v)
				break
	# skylights: in big rooms, between the beams, not where a lamp hangs
	var sizes := {}
	for i in room.size():
		if room[i] >= 0:
			sizes[room[i]] = sizes.get(room[i], 0) + 1
	for z in range(1, h - 1):
		for x in range(1, w - 1):
			if x % 3 != 1 or z % 3 != 1 or is_out(x, z) or ch(x, z) != ".":
				continue
			if sizes.get(room[z * w + x], 0) < 40 or ceil_h(x, z) - base_at(x, z) > 6.5:
				continue
			var ok := true
			for d in DIRS8:
				var nc: Vector2i = Vector2i(x, z) + d
				if is_solid(nc.x, nc.y) or is_out(nc.x, nc.y) or ch(nc.x, nc.y) in ["D", "L"]:
					ok = false
			if not ok or decks.has(Vector2i(x, z)):
				continue
			_skylights[Vector2i(x, z)] = true
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var dc := Vector2i(x + dx, z + dz)
					var v := 0.85 * (1.0 - Vector2(dx, dz).length() / 3.2)
					if v > 0.0:
						_daylight[dc] = maxf(_daylight.get(dc, 0.0), v)


## A window wall face: solid below the sill and above the lintel, posts
## either side of the opening, and (once per window, from the room side)
## the deep reveal through the wall with a pane of glass.
func _window_face(key: String, fo: Vector3, ua: Vector3, nn: Vector3, hgt: float, inside: bool, cells := 1) -> void:
	var side := ua.normalized()
	var wdt := ua.length()
	if inside:
		_tint = Color(0.6, 0.61, 0.66)
	_quad(key, fo, ua, Vector3(0, WIN_SILL, 0), nn, 2, 1, Vector2(0, hgt / H_IN), Vector2(1, -WIN_SILL / H_IN), 0)
	_tint = Color.WHITE
	_quad(key, fo + Vector3(0, WIN_TOP, 0), ua, Vector3(0, hgt - WIN_TOP, 0), nn, 2, 1, Vector2(0, (hgt - WIN_TOP) / H_IN), Vector2(1, -(hgt - WIN_TOP) / H_IN), 0)
	for e in [0.0, wdt - WIN_MARGIN]:
		_quad(key, fo + side * e + Vector3(0, WIN_SILL, 0), side * WIN_MARGIN, Vector3(0, WIN_TOP - WIN_SILL, 0), nn, 1, 1, Vector2.ZERO, Vector2(WIN_MARGIN / CELL, -(WIN_TOP - WIN_SILL) / H_IN), 0)
	if not inside or cells == 0:
		return
	# the reveal: from this face back through the wall
	var a := fo + side * WIN_MARGIN
	var ow := wdt - WIN_MARGIN * 2.0
	var depth := -nn * CELL * cells
	_quad("concrete", a + Vector3(0, WIN_SILL, 0), side * ow, depth, Vector3.UP, 1, 1, Vector2.ZERO, Vector2(1, 1), 0)
	_quad("concrete", a + Vector3(0, WIN_TOP, 0), side * ow, depth, Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(1, 1), 0)
	_quad("concrete", a + Vector3(0, WIN_SILL, 0), depth, Vector3(0, WIN_TOP - WIN_SILL, 0), side, 1, 1, Vector2.ZERO, Vector2(1, 0.5), 0)
	_quad("concrete", a + side * ow + Vector3(0, WIN_SILL, 0), depth, Vector3(0, WIN_TOP - WIN_SILL, 0), -side, 1, 1, Vector2.ZERO, Vector2(1, 0.5), 0)
	# steel frame and the glass, set in the middle of the wall
	var mid := a + depth * 0.5
	_quad("gunmetal", mid + Vector3(0, WIN_SILL, 0), side * ow, Vector3(0, 0.06, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.05), 0)
	_quad("gunmetal", mid + Vector3(0, WIN_TOP - 0.06, 0), side * ow, Vector3(0, 0.06, 0), nn, 1, 1, Vector2.ZERO, Vector2(1, 0.05), 0)
	_quad("gunmetal", mid + side * (ow * 0.5 - 0.03) + Vector3(0, WIN_SILL, 0), side * 0.06, Vector3(0, WIN_TOP - WIN_SILL, 0), nn, 1, 1, Vector2.ZERO, Vector2(0.05, 1), 0)
	_quad("glass", mid + Vector3(0, WIN_SILL, 0), side * ow, Vector3(0, WIN_TOP - WIN_SILL, 0), nn, 1, 1, Vector2.ZERO, Vector2.ONE, 0)


## A skylight: the ceiling as a frame round an opening, a light well up
## through the roof, glass on top, a shaft of light below.
func _skylight(x: int, z: int, o: Vector3, cy: float) -> void:
	var m := 0.35
	var inner := CELL - m * 2.0
	var top := cy + 0.9
	o.y = cy
	_quad("ceiling", o, Vector3(CELL, 0, 0), Vector3(0, 0, m), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(1, 0.14), 2)
	_quad("ceiling", o + Vector3(0, 0, CELL - m), Vector3(CELL, 0, 0), Vector3(0, 0, m), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(1, 0.14), 2)
	_quad("ceiling", o + Vector3(0, 0, m), Vector3(m, 0, 0), Vector3(0, 0, inner), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(0.14, 0.72), 2)
	_quad("ceiling", o + Vector3(CELL - m, 0, m), Vector3(m, 0, 0), Vector3(0, 0, inner), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(0.14, 0.72), 2)
	var a := o + Vector3(m, 0, m)
	_quad("concrete", a, Vector3(inner, 0, 0), Vector3(0, top - cy, 0), Vector3(0, 0, 1), 1, 1, Vector2.ZERO, Vector2(1, 0.4), 0)
	_quad("concrete", a + Vector3(0, 0, inner), Vector3(inner, 0, 0), Vector3(0, top - cy, 0), Vector3(0, 0, -1), 1, 1, Vector2.ZERO, Vector2(1, 0.4), 0)
	_quad("concrete", a, Vector3(0, 0, inner), Vector3(0, top - cy, 0), Vector3(1, 0, 0), 1, 1, Vector2.ZERO, Vector2(1, 0.4), 0)
	_quad("concrete", a + Vector3(inner, 0, 0), Vector3(0, 0, inner), Vector3(0, top - cy, 0), Vector3(-1, 0, 0), 1, 1, Vector2.ZERO, Vector2(1, 0.4), 0)
	_quad("gunmetal", a + Vector3(inner * 0.5 - 0.03, top - 0.02, 0), Vector3(0.06, 0, 0), Vector3(0, 0, inner), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2(0.05, 1), 0)
	_quad("glass", a + Vector3(0, top, 0), Vector3(inner, 0, 0), Vector3(0, 0, inner), Vector3.DOWN, 1, 1, Vector2.ZERO, Vector2.ONE, 2)
	_shafts.append([Vector3((x + 0.5) * CELL, top, (z + 0.5) * CELL), top - base_at(x, z), inner, layer_of_cell(x, z)])


## The light shafts under the skylights: two crossed soft, additive planes.
func _build_shafts() -> void:
	if _shafts.is_empty():
		return
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.96, 0.85, 0.16))
	gr.set_color(1, Color(1.0, 0.96, 0.85, 0.0))
	gt.gradient = gr
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.albedo_texture = gt
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# (gone when you're right in it: a shaft of light, not a pane)
	sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	sm.distance_fade_min_distance = 2.0
	sm.distance_fade_max_distance = 7.0
	for sh in _shafts:
		var top: Vector3 = sh[0]
		var hh: float = sh[1]
		var wd: float = sh[2]
		for rot in [0.0, PI * 0.5]:
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(wd, hh)
			mi.mesh = q
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = int(sh[3])
			mi.visibility_range_end = 45.0
			# leaning a little with the sun
			mi.transform = Transform3D(Basis(Vector3.UP, rot) * Basis(Vector3(1, 0, 0), 0.12), top - Vector3(0, hh * 0.5, 0))
			add_child(mi)
	_shafts.clear()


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
	# floor slab (with carved ground, only under the flat floors: the
	# terrain's own collision covers the rest)
	if _has_base and not _sunk:
		# per-row runs of the same floor level, each a slab from below the
		# lowest ground up to its own floor (so ledges are solid)
		for z in h:
			var x := 0
			while x < w:
				var x0 := x
				var b := base_at(x, z)
				while x < w and absf(base_at(x, z) - b) < 0.001:
					x += 1
				var bot := minf(b, 0.0) - 1.0
				_box_shape(body, Vector3((x0 + (x - x0) * 0.5) * CELL, (b + bot) * 0.5, (z + 0.5) * CELL), Vector3((x - x0) * CELL, b - bot, CELL))
	elif not _sunk:
		_box_shape(body, Vector3(w * CELL * 0.5, -0.5, h * CELL * 0.5), Vector3(w * CELL, 1.0, h * CELL))
	else:

		_box_shape(body, Vector3(w * CELL * 0.5, -10.5, h * CELL * 0.5), Vector3(w * CELL, 1.0, h * CELL))
		for z in h:
			var x := 0
			while x < w:
				if not is_terrain(x, z):
					var x0 := x
					var b := base_at(x, z)
					while x < w and not is_terrain(x, z) and absf(base_at(x, z) - b) < 0.001:
						x += 1
					var bot := minf(b, 0.0) - 1.0
					_box_shape(body, Vector3((x0 + (x - x0) * 0.5) * CELL, (b + bot) * 0.5, (z + 0.5) * CELL), Vector3((x - x0) * CELL, b - bot, CELL))

				else:
					x += 1
	if _tfaces.size() > 0:
		var tcs := CollisionShape3D.new()
		var cps := ConcavePolygonShape3D.new()
		# (faces are clockwise from above already; collide from both sides to be safe)
		cps.backface_collision = true
		cps.set_faces(_tfaces)
		tcs.shape = cps
		# (a body of its own: Jolt can't index a big mesh inside a big compound)
		var tbody := StaticBody3D.new()
		tbody.collision_layer = G.L_WORLD
		tbody.collision_mask = 0
		add_child(tbody)
		tbody.add_child(tcs)

	for z in h:
		# merged horizontal runs of walls
		var x := 0
		while x < w:
			if is_solid(x, z):
				var x0 := x
				while x < w and is_solid(x, z):
					x += 1
				var len_c := x - x0
				_box_shape(body, Vector3((x0 + len_c * 0.5) * CELL, 9.5, (z + 0.5) * CELL), Vector3(len_c * CELL, 41.0, CELL))
			else:
				x += 1
		# merged ceiling runs (so shots don't vanish through the roof)
		x = 0
		while x < w:
			if not is_solid(x, z) and not is_out(x, z):
				var x0 := x
				var ch0 := ceil_h(x, z)
				while x < w and not is_solid(x, z) and not is_out(x, z) and absf(ceil_h(x, z) - ch0) < 0.01:
					x += 1
				var len_c := x - x0
				_box_shape(body, Vector3((x0 + len_c * 0.5) * CELL, ch0 + 0.25, (z + 0.5) * CELL), Vector3(len_c * CELL, 0.5, CELL))
			else:
				x += 1


func _build_lamps() -> void:
	var teal := TexGen.glow_mat(Color(0.5, 1.0, 0.9))
	var frame := TexGen.lit_mat("metal", Color(0.3, 0.31, 0.33), Color(0.9, 0.9, 0.9))
	for L in lights:
		var p: Vector3 = L.pos
		if L.get("hand", false):
			continue   # (hand-placed lights bring their own fixtures)
		if p.y > 2.0:
			var lc: Color = L.col
			var f := MeshInstance3D.new()
			f.mesh = TexGen.bevel_box(Vector3(1.05, 0.12, 0.52), 0.03, 3.0)
			f.material_override = frame
			f.position = Vector3(p.x, p.y + 0.24, p.z)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.layers = layer_at(p)
			add_child(f)
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(0.9, 0.04, 0.38))
			b.material_override = TexGen.glow_mat(Color(minf(1.0, lc.r * 1.1 + 0.1), minf(1.0, lc.g * 1.1 + 0.1), minf(1.0, lc.b * 1.1 + 0.1)))
			b.position = Vector3(p.x, p.y + 0.17, p.z)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(b)
			L["panel"] = b
		else:
			var b := MeshInstance3D.new()
			b.mesh = TexGen.box(Vector3(1.6, 0.06, 0.3))
			b.material_override = teal
			b.position = Vector3(p.x, ceil_h(int(p.x / CELL), int(p.z / CELL)) - 0.04, p.z)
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
			if not in_bounds(nx, nz) or is_solid(nx, nz) or nav_block.has(Vector2i(nx, nz)):
				continue
			# (a ledge: only where a ramp or stairs climb it)
			if _has_base and absf(base_at(nx, nz) - base_at(cur.x, cur.y)) > 0.6 \
					and not ground_blocked.has(Vector2i(nx, nz)) and not ground_blocked.has(cur):
				continue
			var i := nz * w + nx

			if flow[i] > cd + 1:
				flow[i] = cd + 1
				q.append(Vector2i(nx, nz))


# ---------------------------------------------------------- navigation ----

## Navigation graph: one node per walkable cell on the ground, plus one per
## cell on every platform, block top and ramp; edges between neighbours on
## the same surface, and where ramps meet the ground or a platform.
var nav := AStar3D.new()
## Vector2i -> Array of [node id, height]
var nav_cells := {}


func _nid(layer: int, c: Vector2i) -> int:
	return layer * w * h + c.y * w + c.x


func _nav_add(layer: int, c: Vector2i, y: float) -> void:
	var id := _nid(layer, c)
	var cc := cell_center(c.x, c.y)
	nav.add_point(id, Vector3(cc.x, y, cc.z))
	if not nav_cells.has(c):
		nav_cells[c] = []
	nav_cells[c].append([id, y])


func _build_nav() -> void:
	nav.clear()
	nav_cells.clear()
	nav.reserve_space(w * h * 2)
	var surf := {}   # layer -> {cell: height}
	surf[0] = {}
	for z in h:
		for x in w:
			var c := Vector2i(x, z)
			if not is_solid(x, z) and not ground_blocked.has(c) and not deep_water(c) and not nav_block.has(c):
				surf[0][c] = terrain_h((x + 0.5) * CELL, (z + 0.5) * CELL)
	for k in structures.size():
		var st: Dictionary = structures[k]
		surf[k + 1] = {}
		if st.t == "house":
			continue
		for c in st.cells:
			surf[k + 1][c] = _struct_height_at(st, c)
	for layer in surf:
		for c in surf[layer]:
			_nav_add(layer, c, surf[layer][c])
	# neighbours on the same surface (diagonals only around open corners)
	for layer in surf:
		var cells: Dictionary = surf[layer]
		for c in cells:
			for d in DIRS8:
				var n: Vector2i = c + d
				if not cells.has(n):
					continue
				if d.x != 0 and d.y != 0 and not (cells.has(Vector2i(c.x + d.x, c.y)) and cells.has(Vector2i(c.x, c.y + d.y))):
					continue
				# (along a ramp or stairs the slope is smooth: steeper steps are fine)
				var lim := 1.6 if layer > 0 and structures[layer - 1].t == "ramp" else 0.7
				# (a hillside is a slope, not a step)
				if layer == 0 and is_terrain(c.x, c.y) and is_terrain(n.x, n.y):
					lim = 1.1
				if absf(float(cells[c]) - float(cells[n])) > lim:
					continue
				if layer == 0 and _crosses_wall(c, n):
					continue
				var a := _nid(layer, c)
				var b := _nid(layer, n)
				if not nav.are_points_connected(a, b):
					nav.connect_points(a, b)
	for dl in _door_links:
		var ia := _nid(0, dl[0])
		var ib := _nid(0, dl[1])
		if dl[0] != dl[1] and nav.has_point(ia) and nav.has_point(ib) and not nav.are_points_connected(ia, ib):
			nav.connect_points(ia, ib)
	# vault links: across a one-cell-thick low block (waist-high cover)
	for st in structures:
		if st.t != "block" or float(st.h) > 1.25:
			continue
		for c in st.cells:
			for ax in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a: Vector2i = c - ax
				var b: Vector2i = c + ax
				if not surf[0].has(a) or not surf[0].has(b) or st.cells.has(a) or st.cells.has(b):
					continue
				var ia := _nid(0, a)
				var ib := _nid(0, b)
				if nav.has_point(ia) and nav.has_point(ib) and not nav.are_points_connected(ia, ib):
					nav.connect_points(ia, ib)
	# different surfaces that meet at the same height (ramp ends, landings)
	for c in nav_cells:
		for d in DIRS:
			var n: Vector2i = c + d
			if not nav_cells.has(n):
				continue
			for pa in nav_cells[c]:
				for pb in nav_cells[n]:
					var la := int(pa[0]) / (w * h)
					var lb := int(pb[0]) / (w * h)
					var lim := 0.45
					if (la > 0 and structures[la - 1].t == "ramp") or (lb > 0 and structures[lb - 1].t == "ramp"):
						lim = 0.85
					if la != lb and absf(float(pa[1]) - float(pb[1])) < lim:

						if not nav.are_points_connected(pa[0], pb[0]):
							nav.connect_points(pa[0], pb[0])


## Close / reopen a cell for navigation (rubble, cracked walls, locked doors).
func set_blocked(c: Vector2i, b: bool) -> void:
	for nd in nav_cells.get(c, []):
		nav.set_point_disabled(int(nd[0]), b)


func door_at(c: Vector2i) -> Door:
	for d in doors:
		if is_instance_valid(d) and world_to_cell(d.global_position) == c:
			return d
	return null


func walkable(c: Vector2i) -> bool:
	return in_bounds(c.x, c.y) and not is_solid(c.x, c.y)


## The nav node for a world position: the surface under it in that cell.
func _node_for(p: Vector3) -> int:
	var c := world_to_cell(p)
	var cands: Array = []
	if nav_cells.has(c):
		cands = nav_cells[c]
	else:
		for d in DIRS8:
			if nav_cells.has(c + d):
				cands = nav_cells[c + d]
				break
	var best := -1
	var bd := INF
	for nd in cands:
		var dy := p.y - float(nd[1])
		var cost := absf(dy) + (3.0 if dy < -0.8 else 0.0)
		if cost < bd:
			bd = cost
			best = nd[0]
	return best


## Path between two world points (waypoints carry their height; empty: none).
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _node_for(from)
	var b := _node_for(to)
	if a < 0 or b < 0:
		return PackedVector3Array()
	var out := nav.get_point_path(a, b)
	if out.size() > 0 and world_to_cell(to) == world_to_cell(out[out.size() - 1]):
		out[out.size() - 1] = Vector3(to.x, out[out.size() - 1].y, to.z)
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


# ---------------------------------------------------------- vertical levels ----
# Level defs can add:
#   "h_out": ceiling-free height of outdoor walls (default H_OUT)
#   "tall": [[x0, z0, x1, z1, h], ...]   indoor ceiling heights per area
#   "floors": [[x0, z0, x1, z1, tex], ...] floor material per area
#   "structures": [{...}, ...]  platforms, blocks, ramps (see _parse_structures)
#   "lamps": [[x, z, h], ...]   extra lamps at a given height (upper floors)
#   "units": [[kind, x, z, h], ...] enemies / pickups standing on structures
#   "heights": [[x0, z0, x1, z1, y(, ledge tex)], ...] floor levels (see base_at);
#               structure, lamp and unit heights count from the floor they stand on
#   "roofs": true   roofs over buildings and tops on walls (seen from hills)

var hmap := PackedFloat32Array()
var structures: Array = []
## Vector2i -> true: the ground there is covered (block, ramp, low platform)
var ground_blocked := {}
## Vector2i -> true: kept off the nav grid (level "nav_block": [[x0, z0, x1, z1], ...])
## where detail brushes stand in the way (railings, booths, machinery)
var nav_block := {}
## Vector2i -> Array of platform / block-top heights over that cell
var decks := {}
## things shown on the map while they last: [label, world position, colour]
var markers: Array = []
## Vector2i -> true: under a free-standing house (flat ground, no trees)
var house_cells := {}
## Vector2i -> Array of [a: Vector2, b: Vector2]: house walls (world xz) that
## paths must not cross
var _walls2d := {}
## [inside cell, outside cell] pairs: a path through each house door
var _door_links: Array = []


func _build_heights() -> void:
	hmap.resize(w * h)
	var hout: float = def.get("h_out", H_OUT)
	for z in h:
		for x in w:
			hmap[z * w + x] = 0.0 if is_solid(x, z) else (hout if is_out(x, z) else H_IN) + base_at(x, z)
	for t in def.get("tall", []):
		for z in range(t[1], t[3] + 1):
			for x in range(t[0], t[2] + 1):
				if in_bounds(x, z) and not is_solid(x, z) and not is_out(x, z) and ch(x, z) != "D":
					hmap[z * w + x] = float(t[4]) + base_at(x, z)


## Ceiling height of a cell (outdoor: the height of the walls around it),
## in world space (floor level included).
func ceil_h(x: int, z: int) -> float:
	if not in_bounds(x, z):
		return 0.0
	return hmap[z * w + x]


## What a bullet hit at p (surface normal n): "metal", "wood", "dirt" or "concrete".
func surface_mat(p: Vector3, n: Vector3) -> String:
	var tex := ""
	if n.y > 0.6:
		var c := world_to_cell(p + Vector3(0, 0.1, 0))
		tex = _floor_tex(c.x, c.y, "ground" if is_out(c.x, c.y) else "floor")
	else:
		var c := world_to_cell(p - n * 0.3)
		if is_solid(c.x, c.y):
			tex = _wall_key(ch(c.x, c.y))
		else:
			tex = "metal"   # structures: platforms, containers, blocks
	if tex in ["metal", "grate", "rust", "gunmetal", "hazard"]:
		return "metal"
	if tex in ["planks", "crate", "desk"]:
		return "wood"
	if tex in ["grass", "dirt", "ground", "forest"]:
		return "dirt"
	return "concrete"


func _floor_tex(x: int, z: int, fallback: String) -> String:
	for f in def.get("floors", []):
		if x >= f[0] and x <= f[2] and z >= f[1] and z <= f[3]:
			return str(f[4])
	return fallback


## Structures:
##   {"t": "platform", "r": [x0, z0, x1, z1], "h": 4.0, "tex": "grate", "rail": true}
##   {"t": "block",    "r": [...], "h": 2.6, "tex": "rust"}         walkable top
##   {"t": "ramp",     "r": [...], "up": "n"|"s"|"e"|"w", "h0": 0.0, "h1": 4.0, "tex": "planks"}
func _parse_structures() -> void:
	structures.clear()
	ground_blocked.clear()
	nav_block.clear()
	for r in def.get("nav_block", []):
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				nav_block[Vector2i(x, z)] = true
	decks.clear()
	house_cells.clear()
	for sd in def.get("structures", []) + _pillars():
		var st: Dictionary = (sd as Dictionary).duplicate()
		var r: Array = st.r
		# heights are given from the floor the structure stands on
		var fb := base_at(int(r[0]), int(r[1]))
		for k in ["h", "h0", "h1", "base"]:
			if st.has(k):
				st[k] = float(st[k]) + fb
		st.fb = fb
		st.cells = []
		for z in range(r[1], r[3] + 1):
			for x in range(r[0], r[2] + 1):
				st.cells.append(Vector2i(x, z))
		match st.t:
			"pillar":
				for c in st.cells:
					ground_blocked[c] = true
			"house":
				# the turned footprint, and a cell round it
				var c0 := Vector2(float(r[0] + r[2] + 1) * 0.5, float(r[1] + r[3] + 1) * 0.5)
				var hx := float(r[2] - r[0] + 1) * 0.5
				var hz := float(r[3] - r[1] + 1) * 0.5
				var yb := Basis(Vector3.UP, float(st.get("yaw", 0.0)))
				var lo := Vector2(INF, INF)
				var hi := -lo
				for k in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
					var q: Vector3 = yb * Vector3(k.x, 0, k.y)
					lo = lo.min(c0 + Vector2(q.x, q.z))
					hi = hi.max(c0 + Vector2(q.x, q.z))
				for z in range(int(floorf(lo.y)) - 1, int(ceilf(hi.y)) + 1):
					for x in range(int(floorf(lo.x)) - 1, int(ceilf(hi.x)) + 1):
						house_cells[Vector2i(x, z)] = true
			"block":
				for c in st.cells:
					ground_blocked[c] = true
			"ramp":
				for c in st.cells:
					ground_blocked[c] = true
			"platform":
				# too low to walk under
				if float(st.h) < 2.3:
					for c in st.cells:
						ground_blocked[c] = true
		if st.t != "ramp" and st.t != "house" and st.t != "pillar":
			for c in st.cells:
				if not decks.has(c):
					decks[c] = []
				decks[c].append(float(st.h))
		structures.append(st)
	# lamps hang under whatever deck is over them, below their ceiling
	for L in lights:
		if not L.has("cell"):
			continue
		var c: Vector2i = L.cell
		var y := ceil_h(c.x, c.y) - 0.3
		for dh in decks.get(c, []):
			if dh < y + 0.3:
				y = minf(y, dh - 0.45)
		L.pos.y = y
	# hand-placed lights (metres): [x, y, z, colour, range]
	for hl in def.get("lights", []):
		lights.append({"pos": Vector3(float(hl[0]), float(hl[1]), float(hl[2])), "col": hl[3], "r": float(hl[4]) if hl.size() > 4 else 11.0, "hand": true})
	for lp in def.get("lamps", []):
		var p := cell_center(lp[0], lp[1])
		lights.append({"pos": Vector3(p.x, p.y + float(lp[2]) - 0.3, p.z), "col": _zone_color(lp[0], lp[1]), "r": 13.5})

	for u in def.get("units", []):
		var p := cell_center(u[1], u[2]) + Vector3(0, float(u[3]) + 0.05, 0)
		if u[1] is float:
			# (an exact spot, in cells: inside a turned house)
			var cc := Vector2i(int(floorf(u[1])), int(floorf(u[2])))
			p = Vector3(float(u[1]) * CELL, base_at(cc.x, cc.y) + float(u[3]) + 0.05, float(u[2]) * CELL)
		if u[0] in ["warden", "husk", "brute", "crawler", "shield", "marksman", "hunter"] or str(u[0]).begins_with("ooze"):
			spawns.enemies.append([u[0], p, str(u[4]) if u.size() > 4 else ""])
		else:
			spawns.pickups.append([u[0], p])


## Big empty halls get columns: on a 4-cell grid, only where a 5x5 block
## round the spot is plain open floor indoors (no doors, lamps, spawns,
## structures or anything placed), and only on levels without a story.
func _pillars() -> Array:
	var out: Array = []
	if def.has("story") or def.get("open_world", false) or def.get("no_pillars", false):
		return out
	var taken := {}
	for sd in def.get("structures", []):
		var r: Array = sd.r
		for z in range(int(r[1]) - 1, int(r[3]) + 2):
			for x in range(int(r[0]) - 1, int(r[2]) + 2):
				taken[Vector2i(x, z)] = true
	for u in def.get("units", []):
		taken[Vector2i(int(u[1]), int(u[2]))] = true
	for key in ["stations", "genes"]:
		for c in def.get(key, []):
			taken[c] = true
	for ep in def.get("extra", []):
		if ep[1] is Vector2i:
			taken[ep[1]] = true
	for cp in def.get("checkpoints", []):
		for c in cp[1]:
			taken[c] = true
		taken[cp[2]] = true
	for z in range(3, h - 3):
		for x in range(3, w - 3):
			if x % 4 != 2 or z % 4 != 2:
				continue
			var ok := ch(x, z) == "." and not is_out(x, z)
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var c := Vector2i(x + dx, z + dz)
					var cc := ch(c.x, c.y)
					# clear of walls, doors and the exit by two cells...
					if is_solid(c.x, c.y) or cc == "D" or cc == "X" or is_out(c.x, c.y):
						ok = false
					# ...and nothing placed right next to it
					if absi(dx) <= 1 and absi(dz) <= 1 and (taken.has(c) or (cc != "." and cc != "L")):
						ok = false
			if not ok:
				continue
			out.append({"t": "pillar", "r": [x, z, x, z], "h": ceil_h(x, z) - base_at(x, z), "tex": "concrete", "square": true})
	return out


func _struct_height_at(st: Dictionary, c: Vector2i) -> float:
	if st.t != "ramp":
		return float(st.h)
	var r: Array = st.r
	var h0 := float(st.h0)
	var h1 := float(st.h1)
	var k := 0.5
	match st.up:
		"n":
			k = (float(r[3]) - c.y + 0.5) / float(r[3] - r[1] + 1)
		"s":
			k = (c.y - float(r[1]) + 0.5) / float(r[3] - r[1] + 1)
		"e":
			k = (c.x - float(r[0]) + 0.5) / float(r[2] - r[0] + 1)
		"w":
			k = (float(r[2]) - c.x + 0.5) / float(r[2] - r[0] + 1)
	return lerpf(h0, h1, k)


## Is the lamp at lp hidden from point q by a deck between them?
func _shaded_by_platform(q: Vector3, lp: Vector3) -> bool:
	var c := world_to_cell(q)
	for dh in decks.get(c, []):
		if q.y < dh - 0.05 and lp.y > dh:
			return true
	var lc := world_to_cell(lp)
	for dh in decks.get(lc, []):
		if lp.y < dh and q.y > dh + 0.05:
			return true
	return false


## Structures that touch (a platform, its ramp) form a group, and a free-
## standing group is turned by a few degrees about its middle so the place
## doesn't look laid out on graph paper. The turn is kept small enough that
## nothing moves more than ~0.75 m (nav, units and ramp joints stay put).
func _structure_groups() -> Array:
	var gid: Array = []
	for i in structures.size():
		gid.append(i)
	var find := func(i: int) -> int:
		while gid[i] != i:
			i = gid[i]
		return i
	var owner := {}
	for i in structures.size():
		for c in structures[i].cells:
			for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if owner.has(n):
					var a: int = find.call(i)
					var b: int = find.call(owner[n])
					if a != b:
						gid[a] = b
			owner[c] = i
	var groups := {}
	for i in structures.size():
		var r: int = find.call(i)
		if not groups.has(r):
			groups[r] = []
		groups[r].append(i)
	return groups.values()


func _group_yaw(members: Array, rng: RandomNumberGenerator) -> Array:
	for i in members:
		var st: Dictionary = structures[i]
		if st.has("yaw"):
			# a free-standing building: turned as it was laid out
			var r: Array = st.r
			return [float(st.yaw), Vector3((r[0] + r[2] + 1) * 0.5 * CELL, 0, (r[1] + r[3] + 1) * 0.5 * CELL)]
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in members:
		var st: Dictionary = structures[i]
		# pinned in place: sunk into water / pits, or told to stay square
		if st.has("base") or st.get("square", false) or def.get("square", false):
			return [0.0, Vector3.ZERO]
		for c in st.cells:
			# against a wall or a building: keep square
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var nx: int = c.x + dx
					var nz: int = c.y + dz
					if is_solid(nx, nz) or ch(nx, nz) == "D" or ch(nx, nz) == "X":
						return [0.0, Vector3.ZERO]
			lo = lo.min(Vector2(c.x, c.y))
			hi = hi.max(Vector2(c.x + 1, c.y + 1))
	var ctr := (lo + hi) * 0.5 * CELL
	var rad := ((hi - lo) * 0.5 * CELL).length()
	var lim := minf(deg_to_rad(16.0), asin(clampf(0.75 / maxf(rad, 0.1), 0.0, 1.0)))
	var a := rng.randf_range(0.35, 1.0) * lim * (1.0 if rng.randf() < 0.5 else -1.0)
	return [a, Vector3(ctr.x, 0, ctr.y)]


## (where _struct_box puts its meshes: the level, or a turned group's body)
var _sparent: Node3D = null


func _build_structures() -> void:
	if structures.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(def.get("title", ""))) + 17
	var steel := Color(0.55, 0.57, 0.6)
	var body_of := {}
	for grp in _structure_groups():
		var yp: Array = _group_yaw(grp, rng)
		var gb := StaticBody3D.new()
		gb.collision_layer = G.L_WORLD
		gb.collision_mask = 0
		var pv: Vector3 = yp[1]
		var rot := Transform3D(Basis(Vector3.UP, float(yp[0])), Vector3.ZERO)
		gb.transform = Transform3D(Basis(), pv) * rot * Transform3D(Basis(), -pv)
		add_child(gb)
		for i in grp:
			body_of[i] = gb
	for si in structures.size():
		var st: Dictionary = structures[si]
		var body: StaticBody3D = body_of[si]
		_sparent = body
		var r: Array = st.r
		var x0 := float(r[0]) * CELL
		var z0 := float(r[1]) * CELL
		var x1 := float(r[2] + 1) * CELL
		var z1 := float(r[3] + 1) * CELL
		var ctr := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var size := Vector3(x1 - x0, 0, z1 - z0)
		var tex: String = st.get("tex", "metal")
		var amb := ambient_at(ctr + Vector3(0, float(st.get("h", st.get("h1", 1.0))), 0))
		var lay := layer_at(ctr)
		match st.t:
			"pillar":
				# a column: darker base, a steel band, the rest of it up to the ceiling
				var ph := float(st.h)
				var b0 := float(st.fb)
				var pc2 := ctr + Vector3(0, b0, 0)
				_struct_box(body, pc2 + Vector3(0, WAINSCOT * 0.5, 0), Vector3(0.82, WAINSCOT, 0.82), st.tex, amb * 0.62, lay, true)
				_struct_box(null, pc2 + Vector3(0, WAINSCOT, 0), Vector3(0.86, 0.08, 0.86), "gunmetal", amb, lay, false)
				_struct_box(body, pc2 + Vector3(0, WAINSCOT + (ph - b0 - WAINSCOT) * 0.5, 0), Vector3(0.78, ph - b0 - WAINSCOT, 0.78), st.tex, amb, lay, true)
				_struct_box(null, pc2 + Vector3(0, ph - b0 - 0.1, 0), Vector3(0.9, 0.2, 0.9), "concrete", amb, lay, false)
			"house":
				_build_house(body, st, ctr, size, amb, lay)
			"block":
				var hh := float(st.h)
				var b0 := float(st.get("base", st.fb))   # (sunk into water or a pit)
				_struct_box(body, ctr + Vector3(0, (hh + b0) * 0.5, 0), Vector3(size.x, hh - b0, size.z), tex, amb, lay, true)
				# hazard band along the top edge
				if st.get("band", true):
						_struct_box(null, ctr + Vector3(0, hh - 0.06, 0), Vector3(size.x + 0.02, 0.12, size.z + 0.02), "hazard", amb, lay, false)
			"platform":
				var hh := float(st.h)
				_struct_box(body, ctr + Vector3(0, hh - 0.1, 0), Vector3(size.x, 0.2, size.z), tex, amb, lay, true)
				# supports
				var nx := maxi(2, int(size.x / 5.0) + 1)
				var nz := maxi(2, int(size.z / 5.0) + 1)
				for ix in nx:
					for iz in nz:
						if ix != 0 and ix != nx - 1 and iz != 0 and iz != nz - 1:
							continue
						var px := lerpf(x0 + 0.3, x1 - 0.3, float(ix) / (nx - 1))
						var pz := lerpf(z0 + 0.3, z1 - 0.3, float(iz) / (nz - 1))
						if is_solid(int(px / CELL), int(pz / CELL)):
							continue
						var b0 := float(st.get("base", st.fb))
						var thin: bool = not st.has("base")
						_struct_box(body, Vector3(px, (hh - 0.2 + b0) * 0.5, pz), Vector3(0.22 if thin else 0.4, hh - 0.2 - b0, 0.22 if thin else 0.4), "gunmetal" if thin else st.get("legs", "concrete"), amb, lay, true)
				if st.get("rail", true):
					_rails(body, st, amb, lay)
			"ramp":
				var h0 := float(st.h0)
				var h1 := float(st.h1)
				var along_z: bool = st.up == "n" or st.up == "s"
				var run := size.z if along_z else size.x
				var wid := size.x if along_z else size.z
				var rise := h1 - h0
				var length := sqrt(run * run + rise * rise)
				var ang := atan2(rise, run)
				var bas := Basis()
				match st.up:
					# (rotating about +X by +a lifts the -Z end: north is up-slope)
					"n":
						bas = Basis(Vector3.RIGHT, ang)
					"s":
						bas = Basis(Vector3.RIGHT, -ang)
					"e":
						bas = Basis(Vector3.BACK, ang)
					"w":
						bas = Basis(Vector3.BACK, -ang)
				var bsize := Vector3(wid, 0.2, length) if along_z else Vector3(length, 0.2, wid)
				# top surface flush with h0 at the bottom and h1 at the top
				var centre := ctr + Vector3(0, (h0 + h1) * 0.5, 0) - bas * Vector3(0, 0.1, 0)
				if st.get("steps", false):
					# stairs: a smooth slope to walk on, solid steps to look at
					var cs := CollisionShape3D.new()
					var bsh := BoxShape3D.new()
					bsh.size = bsize
					cs.shape = bsh
					cs.transform = Transform3D(bas, centre)
					body.add_child(cs)
					var u := {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}[st.up] as Vector3
					var n_st := maxi(2, int(roundf(absf(rise) / 0.26)))
					var start := ctr - u * run * 0.5
					var bot := minf(h0, h1) - 0.02
					for k in n_st:
						var top := h0 + rise * float(k + 1) / n_st
						var sc := start + u * run * (float(k) + 0.5) / n_st
						var ssz := Vector3(wid, top - bot, run / n_st) if along_z else Vector3(run / n_st, top - bot, wid)
						_struct_box(null, Vector3(sc.x, (top + bot) * 0.5, sc.z), ssz, tex, amb, lay, false)
						# a steel nosing on each tread
						var nsz := Vector3(wid, 0.04, 0.06) if along_z else Vector3(0.06, 0.04, wid)
						_struct_box(null, Vector3(sc.x, top + 0.01, sc.z) - u * (run / n_st * 0.5 - 0.03), nsz, "hazard" if k == n_st - 1 else "gunmetal", amb, lay, false)
				else:
					_struct_box(body, centre, bsize, tex, amb, lay, true, bas)

				# side rails
				for sgn in [-1.0, 1.0]:
					var side := Vector3(sgn * (wid * 0.5 - 0.05), 0.55, 0) if along_z else Vector3(0, 0.55, sgn * (wid * 0.5 - 0.05))
					var rsz := Vector3(0.06, 0.06, length) if along_z else Vector3(length, 0.06, 0.06)
					_struct_box(null, centre + bas * side, rsz, "gunmetal", amb, lay, false, bas)
	_flush_batches()
	_sparent = null


## A free-standing house (any angle): a floor, walls with a door and windows,
## a pitched roof with gables, a lamp inside. Walls are recorded so paths
## go round them, through the door.
##   {"t": "house", "r": [...], "yaw": 0.3, "door": "s", "wall": "planks",
##    "roof": "rust", "wall_h": 2.9}
func _build_house(body: StaticBody3D, st: Dictionary, ctr: Vector3, size: Vector3, amb: Color, lay: int) -> void:
	var y0: float = st.fb
	var hh: float = st.get("wall_h", 2.9)
	var th := 0.25
	var wt: String = st.get("wall", "planks")
	var rt: String = st.get("roof", "rust")
	var door: String = st.get("door", "s")
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_struct_box(body, ctr + Vector3(0, y0 + 0.07, 0), Vector3(size.x - 0.05, 0.14, size.z - 0.05), st.get("floor", "planks"), amb * 0.75, lay, true)
	# walls: [side, from, to] in the house's frame
	var sides := {"n": [Vector3(-hx, 0, -hz + th * 0.5), Vector3(hx, 0, -hz + th * 0.5)],
		"s": [Vector3(-hx, 0, hz - th * 0.5), Vector3(hx, 0, hz - th * 0.5)],
		"w": [Vector3(-hx + th * 0.5, 0, -hz + th), Vector3(-hx + th * 0.5, 0, hz - th)],
		"e": [Vector3(hx - th * 0.5, 0, -hz + th), Vector3(hx - th * 0.5, 0, hz - th)]}
	for sd in sides:
		var a: Vector3 = ctr + sides[sd][0] + Vector3(0, y0, 0)
		var b: Vector3 = ctr + sides[sd][1] + Vector3(0, y0, 0)
		var ln := a.distance_to(b)
		var gaps: Array = []
		if sd == door:
			gaps.append([0.5, 1.5, 0.0, 2.25])
		elif ln > 3.5:
			if ln > 7.0:
				gaps.append([0.27, 1.1, 0.95, 2.05])
				gaps.append([0.73, 1.1, 0.95, 2.05])
			else:
				gaps.append([0.5, 1.2, 0.95, 2.05])
		_wall_run(body, a, b, gaps, hh, th, wt, amb, lay)
	# (paths in and out by the door, whatever the house's angle)
	var dn: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "w": Vector3(-1, 0, 0), "e": Vector3(1, 0, 0)}[door]
	var dc := ctr + Vector3(dn.x * hx, y0, dn.z * hz)
	_door_links.append([world_to_cell(body.transform * (dc - dn * 1.1)), world_to_cell(body.transform * (dc + dn * 1.3))])
	# the roof: ridge along the long side, two slabs, gables at the ends
	var long_x := size.x >= size.z
	var r0 := Basis() if long_x else Basis(Vector3.UP, PI * 0.5)
	var lng := size.x if long_x else size.z
	var sht := size.z if long_x else size.x
	var pitch := deg_to_rad(28.0)
	var rise := sht * 0.5 * tan(pitch)
	var span := sht * 0.5 + 0.5
	var slab_l := span / cos(pitch)
	for sg in [-1.0, 1.0]:
		var c := Vector3(0, y0 + hh + rise - span * 0.5 * tan(pitch) + 0.09, sg * span * 0.5)
		_struct_box(body, ctr + r0 * c, Vector3(lng + 0.8, 0.14, slab_l), rt, amb * 0.9, lay, true, r0 * Basis(Vector3.RIGHT, sg * pitch))
	_struct_box(null, ctr + r0 * Vector3(0, y0 + hh + rise + 0.12, 0), Vector3(lng + 0.85, 0.16, 0.2), "gunmetal", amb, lay, false, r0)
	for sg in [-1.0, 1.0]:
		_batch_add(_gable_mesh(sht - th * 2.0, rise, th), Transform3D(r0, ctr + r0 * Vector3(sg * (lng * 0.5 - th * 0.5), y0 + hh, 0)), wt, amb * 1.15, lay)
	# a lamp inside (warm, no shadows, gone at a distance)
	var ol := OmniLight3D.new()
	ol.position = ctr + Vector3(0, y0 + hh - 0.35, 0)
	ol.light_color = Color(1.0, 0.8, 0.55)
	ol.light_energy = 1.1
	ol.omni_range = maxf(size.x, size.z) * 0.75
	ol.light_cull_mask = lay
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 35.0
	ol.distance_fade_length = 10.0
	body.add_child(ol)
	var bulb := MeshInstance3D.new()
	bulb.mesh = TexGen.box(Vector3(0.3, 0.08, 0.3))
	bulb.material_override = TexGen.glow_mat(Color(1.0, 0.85, 0.6))
	bulb.position = ol.position + Vector3(0, 0.25, 0)
	body.add_child(bulb)


## One wall from a to b (on the floor), with gaps [t, width, bottom, top]:
## solid stretches, sills and lintels; solid parts (and windows) block paths.
func _wall_run(body: StaticBody3D, a: Vector3, b: Vector3, gaps: Array, hh: float, th: float, tex: String, amb: Color, lay: int) -> void:
	var ln := a.distance_to(b)
	var dir := (b - a) / ln
	var along_x := absf(dir.x) > 0.5
	var t := 0.0
	var pieces: Array = []   # [t0, t1, y0, y1]
	for gp in gaps:
		var g0: float = float(gp[0]) * ln - float(gp[1]) * 0.5
		var g1: float = float(gp[0]) * ln + float(gp[1]) * 0.5
		pieces.append([t, g0, 0.0, hh])
		if float(gp[2]) > 0.0:
			pieces.append([g0, g1, 0.0, float(gp[2])])
		pieces.append([g0, g1, float(gp[3]), hh])
		if float(gp[2]) > 0.0:
			_wall_seg(body, a + dir * g0, a + dir * g1)
		t = g1
	pieces.append([t, ln, 0.0, hh])
	for pc in pieces:
		var l0: float = pc[0]
		var l1: float = pc[1]
		if l1 - l0 < 0.02:
			continue
		var mid := a + dir * (l0 + l1) * 0.5 + Vector3(0, (float(pc[2]) + float(pc[3])) * 0.5, 0)
		var sz := Vector3(l1 - l0, float(pc[3]) - float(pc[2]), th) if along_x else Vector3(th, float(pc[3]) - float(pc[2]), l1 - l0)
		_struct_box(body, mid, sz, tex, amb, lay, true)
		if float(pc[2]) == 0.0 and float(pc[3]) >= hh - 0.01:
			_wall_seg(body, a + dir * l0, a + dir * l1)


## Record a wall (in the body's frame) for the path finder.
func _wall_seg(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var wa := body.transform * a
	var wb := body.transform * b
	var s := [Vector2(wa.x, wa.z), Vector2(wb.x, wb.z)]
	var n := int(ceilf(wa.distance_to(wb) / 0.5)) + 1
	for i in n + 1:
		var p := wa.lerp(wb, float(i) / n)
		var c := world_to_cell(p)
		for d in DIRS8 + [Vector2i.ZERO]:
			var k: Vector2i = c + d
			if not _walls2d.has(k):
				_walls2d[k] = []
			if not (_walls2d[k] as Array).has(s):
				_walls2d[k].append(s)


## Does the step between two neighbouring cells go through a house wall?
func _crosses_wall(c: Vector2i, n: Vector2i) -> bool:
	if not _walls2d.has(c):
		return false
	var a := Vector2((c.x + 0.5) * CELL, (c.y + 0.5) * CELL)
	var b := Vector2((n.x + 0.5) * CELL, (n.y + 0.5) * CELL)
	for s in _walls2d[c]:
		if Geometry2D.segment_intersects_segment(a, b, s[0], s[1]) != null:
			return true
	return false


## A triangular gable (wide at the bottom, `rise` tall, `th` thick), in its
## own frame: x across the thickness, z across the width.
func _gable_mesh(wid: float, rise: float, th: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := wid * 0.5
	for sx in [-th * 0.5, th * 0.5]:
		var pts := [Vector3(sx, 0, -hw), Vector3(sx, 0, hw), Vector3(sx, rise, 0)]
		if sx > 0.0:
			pts = [pts[0], pts[2], pts[1]]
		for q in pts:
			st.set_uv(Vector2(q.z, -q.y) / CELL)
			st.add_vertex(q)
	# the two sloping undersides (seen through the windows)
	for sg in [-1.0, 1.0]:
		var a := Vector3(-th * 0.5, 0, sg * hw)
		var b := Vector3(th * 0.5, 0, sg * hw)
		var c := Vector3(th * 0.5, rise, 0)
		var d := Vector3(-th * 0.5, rise, 0)
		var quad := [a, b, c, a, c, d] if sg > 0.0 else [a, c, b, a, d, c]
		for q in quad:
			st.set_uv(Vector2(q.x, q.y) / CELL)
			st.add_vertex(q)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Detail brushes (level def "detail"): free geometry over the grid, at any
## position, size and angle, for the architecture the grid can't draw: ducts,
## pipes, consoles, railings, frames, angled walls, light panels, glass.
##   {"t": "box" | "wedge" | "cyl", "p": [x, y, z] (metres, the centre),
##    "s": [sx, sy, sz] (cyl: diameter, length, -), "r": [rx, ry, rz] (degrees),
##    "m": material | "glow:#rrggbb" | "glass", "solid": true}
## A wedge rises from its +Z edge (height 0) to its -Z edge (full height).
func _build_detail() -> void:
	# hand-placed signs: [position, facing normal, text, colour(, pixel size)]
	for sg in def.get("signs", []):
		_signs.append(sg)
	var dl: Array = def.get("detail", [])
	# chapters are fitted with the kit automatically (see Dress.auto)
	if def.get("dress", str(def.get("menu_name", "")).begins_with("CHAPTER")):
		Dress.D = []
		Dress.auto(self)
		dl = dl + Dress.D
		Dress.D = []
	if dl.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = G.L_WORLD
	body.collision_mask = 0
	add_child(body)
	_sparent = self
	var shapes := {}
	for d in dl:
		var pa: Array = d.p
		var sa: Array = d.s
		var pos := Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		var sz := Vector3(float(sa[0]), float(sa[1]), float(sa[2]))
		var ra: Array = d.get("r", [0, 0, 0])
		var bas := Basis.from_euler(Vector3(deg_to_rad(float(ra[0])), deg_to_rad(float(ra[1])), deg_to_rad(float(ra[2]))))
		var t: String = d.get("t", "box")
		var m: String = d.get("m", "concrete")
		# (the same shape at the same size recurs hundreds of times: collars,
		# posts, brackets, lamps; build each once)
		var skey := "%s|%.3f|%.3f|%.3f" % [t, sz.x, sz.y, sz.z]
		var mesh: Mesh = shapes.get(skey)
		if mesh == null:
			match t:
				"cyl":
					mesh = TexGen.cylinder(sz.x * 0.5, sz.y, 14)
				"wedge":
					mesh = _wedge_mesh(sz)
				_:
					# (small pieces: a plain box; the bevel only shows on big ones)
					if minf(sz.x, minf(sz.y, sz.z)) < 0.15:
						mesh = TexGen.box(sz)
					else:
						mesh = TexGen.bevel_box(sz, minf(0.02, minf(sz.x, minf(sz.y, sz.z)) * 0.2), 0.4)
			shapes[skey] = mesh
		var amb: Color
		if m.begins_with("glow:"):
			amb = Color(m.substr(5))
		else:
			amb = ambient_at(pos) * 1.15
		_bchunk = Vector2i(int(floorf(pos.x / DETAIL_CHUNK)), int(floorf(pos.z / DETAIL_CHUNK)))
		if d.get("far", false):
			_bchunk = FAR_CHUNK   # (landmarks: seen from anywhere)
		_batch_add(mesh, Transform3D(bas, pos), "glow" if m.begins_with("glow:") else m, amb, layer_at(pos))
		if d.get("solid", true):
			var cs := CollisionShape3D.new()
			match t:
				"cyl":
					var cy := CylinderShape3D.new()
					cy.radius = sz.x * 0.5
					cy.height = sz.y
					cs.shape = cy
				"wedge":
					var cv := ConvexPolygonShape3D.new()
					cv.points = (mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					cs.shape = cv
				_:
					var bx := BoxShape3D.new()
					bx.size = sz
					cs.shape = bx
			cs.transform = Transform3D(bas, pos)
			body.add_child(cs)
	_detail_vis = 45.0 if OS.has_feature("mobile") else 70.0
	_flush_batches()
	_detail_vis = 0.0
	_bchunk = Vector2i(-1, -1)
	_sparent = null


func _wedge_mesh(sz: Vector3) -> ArrayMesh:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	# bottom corners, and the top edge at the back (-Z)
	var a := Vector3(-hx, -hy, hz)
	var b := Vector3(hx, -hy, hz)
	var c := Vector3(hx, -hy, -hz)
	var dd := Vector3(-hx, -hy, -hz)
	var e := Vector3(-hx, hy, -hz)
	var f := Vector3(hx, hy, -hz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[a, f, b], [a, e, f], [dd, c, f], [dd, f, e], [a, b, c], [a, c, dd], [a, dd, e], [b, f, c]]:
		for v in tri:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(v.x + v.z, v.y + v.z) / CELL)
			st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Structure meshes are batched: one merged mesh per (parent, texture,
## layer), lit by vertex colour like the level walls, instead of a mesh and a
## material per box (thousands of draw calls).
var _sbatch := {}
## detail brushes batch per chunk (so they're culled) and fade out with distance
var _bchunk := Vector2i(-1, -1)
const FAR_CHUNK := Vector2i(-999, -999)
## detail batches cover this many metres a side: big enough to keep the draw
## count down, small enough to still cull what's behind you
const DETAIL_CHUNK := 25.0
## trees: full geometry nearer than this, the light version beyond
const TREE_LOD := 34.0
## detail pieces can use the plain lit shader instead of the HD one (off: it
## measured no faster and the plain textures read worse on big pieces)
static var DETAIL_LITE := false
var _detail_vis := 0.0


func _batch_add(mesh: Mesh, xf: Transform3D, tex: String, amb: Color, lay: int) -> void:
	var par: Node3D = _sparent if _sparent else self
	var key := "%d|%s|%d|%d,%d" % [par.get_instance_id(), tex, lay, _bchunk.x, _bchunk.y]
	if not _sbatch.has(key):
		_sbatch[key] = [par, tex, lay, []]
	_sbatch[key][3].append([mesh, xf, amb, false])


func _flush_batches() -> void:
	for key in _sbatch:
		var b: Array = _sbatch[key]
		var mi := MeshInstance3D.new()
		var tk: String = str(b[1])
		var lite := _detail_vis > 0.0 and DETAIL_LITE and tk not in ["glow", "glass", "accent", "paint"]
		# (tangents only for the HD shader's normal map)
		mi.mesh = TexGen.merge(b[3], not lite and tk not in ["glow", "glass", "accent"])
		if lite:
			mi.material_override = TexGen.mat_lite(tk)
		else:
			mi.material_override = _special_mat(tk)
		if str(b[1]) == "glow" or b[1] == "glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = b[2]
		if _detail_vis > 0.0 and not str(key).ends_with("|-999,-999"):
			mi.visibility_range_end = _detail_vis
			mi.visibility_range_end_margin = 6.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		(b[0] as Node3D).add_child(mi)
	_sbatch.clear()


func _struct_box(body, pos: Vector3, size: Vector3, tex: String, amb: Color, lay: int, solid: bool, bas := Basis()) -> void:
	_batch_add(TexGen.bevel_box(size, minf(0.03, minf(size.x, minf(size.y, size.z)) * 0.2), 0.4), Transform3D(bas, pos), tex, amb * 1.15, lay)
	if solid and body:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.transform = Transform3D(bas, pos)
		body.add_child(cs)


## Railings along the open edges of a platform (not where a wall, another
## deck or a ramp meets it).
func _rails(body: StaticBody3D, st: Dictionary, amb: Color, lay: int) -> void:
	var hh := float(st.h)
	var mine := {}
	for c in st.cells:
		mine[c] = true
	for c in st.cells:
		for d in DIRS:
			var n: Vector2i = c + d
			if mine.has(n) or is_solid(n.x, n.y):
				continue
			# (a floor level with the deck: a walkway onto it, no rail)
			var joined := absf(base_at(n.x, n.y) - (base_at(c.x, c.y) + hh)) < 0.3 and not decks.has(n)
			for o in structures:
				if o == st:
					continue
				if (o.cells as Array).has(n):
					var oh := _struct_height_at(o, n)
					if absf(oh - hh) < 0.8:
						joined = true
			if joined:
				continue
			var p := cell_center(c.x, c.y)
			var e := p + Vector3(d.x, 0, d.y) * (CELL * 0.5 - 0.05)
			var along := Vector3(absf(d.y), 0, absf(d.x))
			var len := CELL
			# top bar, mid bar, two posts
			_struct_box(null, e + Vector3(0, hh + 1.0, 0), along * len + Vector3(0.06, 0.06, 0.06), "gunmetal", amb, lay, false)
			_struct_box(null, e + Vector3(0, hh + 0.55, 0), along * len + Vector3(0.04, 0.04, 0.04), "gunmetal", amb, lay, false)
			_struct_box(null, e + Vector3(0, hh + 0.5, 0) + along * (len * 0.5 - 0.1), Vector3(0.07, 1.0, 0.07), "gunmetal", amb, lay, false)
			# invisible collision so nobody walks off
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = along * len + Vector3(0.1, 1.1, 0.1)
			cs.shape = bs
			cs.position = e + Vector3(0, hh + 0.55, 0)
			body.add_child(cs)
