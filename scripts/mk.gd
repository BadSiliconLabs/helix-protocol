class_name Mk
extends RefCounted
## Model kit: hard-surface models built in code as ONE mesh (one surface per
## detail texture), the way a modeller would block them out:
##
##   extrude()  a side profile (a polygon in the z/y plane) pushed out along x,
##              with chamfered edges: guns, frames, brackets, handles
##   box()      a chamfered box (an extruded rectangle)
##   lathe()    a profile spun around an axis: barrels, cans, knobs, muzzles
##   cyl()      a chamfered cylinder along any axis
##   tube()     a round tube along a path: wires, bails, rails
##
## Paint is per vertex: rgb = colour, a = how metallic. Chamfers are painted
## a little lighter (worn edges catch the light), surfaces facing down a
## little darker (cheap ambient occlusion). A photo texture adds grain on top.
##
##   var m := Mk.new()
##   m.paint(Color(0.2, 0.2, 0.22), 0.8).extrude([...], -0.015, 0.015)
##   m.at(Transform3D(...)).paint(...).cyl(0.01, 0.1, Vector3.ZERO, "z")
##   mesh_instance.mesh = m.mesh()

var sts := {}            # detail texture -> SurfaceTool
var order: Array = []    # detail textures in surface order
var st: SurfaceTool
var xf := Transform3D()
var col := Color(0.5, 0.5, 0.5, 0.0)
var wear := 0.3
var uvs := 5.0           # texture repeats per metre
var shade := true


func _init(detail := "gunmetal") -> void:
	tex(detail)


## Switch to another detail texture (its own surface / material).
func tex(name: String) -> Mk:
	if not sts.has(name):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[name] = s
		order.append(name)
	st = sts[name]
	return self


func at(t: Transform3D) -> Mk:
	xf = t
	return self


func paint(c: Color, metal := 0.0) -> Mk:
	col = Color(c.r, c.g, c.b, metal)
	return self


func _wear_col(c: Color) -> Color:
	var to := Color(0.78, 0.77, 0.74) if c.a > 0.5 else Color(minf(1.0, c.r * 1.5 + 0.06), minf(1.0, c.g * 1.5 + 0.06), minf(1.0, c.b * 1.5 + 0.06))
	var w := c.lerp(to, wear)
	w.a = c.a
	return w


func _v(p: Vector3, n: Vector3, c: Color, uv = null) -> void:
	var wp := xf * p
	var wn := (xf.basis * n).normalized()
	var k := 1.0
	if shade:
		k = 0.8 + 0.2 * clampf(wn.y * 0.5 + 0.5, 0.0, 1.0)
	st.set_color(Color(c.r * k, c.g * k, c.b * k, c.a))
	st.set_normal(wn)
	if uv == null:
		var a := wn.abs()
		if a.x >= a.y and a.x >= a.z:
			uv = Vector2(wp.z, wp.y) * uvs
		elif a.y >= a.z:
			uv = Vector2(wp.x, wp.z) * uvs
		else:
			uv = Vector2(wp.x, wp.y) * uvs
	st.set_uv(uv)
	st.add_vertex(wp)


## A triangle facing n (local space); fixes the winding (Godot: clockwise =
## front). Per-vertex normals / colours / uvs are optional.
func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ns = null, cs = null, uv = null) -> void:
	var va := [a, b, c]
	var vn: Array = ns if ns != null else [n, n, n]
	var vc: Array = cs if cs != null else [col, col, col]
	var vu: Array = uv if uv != null else [null, null, null]
	var order_i := [0, 1, 2]
	if (b - a).cross(c - a).dot(n) > 0.0:
		order_i = [0, 2, 1]
	for i in order_i:
		_v(va[i], vn[i], vc[i], vu[i])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ns = null, cs = null, uv = null) -> void:
	tri(a, b, c, n, [ns[0], ns[1], ns[2]] if ns != null else null, [cs[0], cs[1], cs[2]] if cs != null else null, [uv[0], uv[1], uv[2]] if uv != null else null)
	tri(a, c, d, n, [ns[0], ns[2], ns[3]] if ns != null else null, [cs[0], cs[2], cs[3]] if cs != null else null, [uv[0], uv[2], uv[3]] if uv != null else null)


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		var q := p[(i + 1) % p.size()]
		a += p[i].x * q.y - q.x * p[i].y
	return a * 0.5


## Push a side profile out along x. profile: points (z, y), any winding,
## simple polygon (concave is fine). x0..x1: thickness. bevel: chamfer size.
func extrude(profile: Array, x0: float, x1: float, bevel := 0.004) -> Mk:
	var p := PackedVector2Array(profile)
	if _area(p) < 0.0:
		p.reverse()
	var n := p.size()
	var minlen := INF
	for i in n:
		minlen = minf(minlen, p[i].distance_to(p[(i + 1) % n]))
	var b := minf(bevel, minf(minlen * 0.3, (x1 - x0) * 0.3))
	# outward edge normals (2D), and the inset outline for the chamfer
	var en: Array = []
	for i in n:
		var e := p[(i + 1) % n] - p[i]
		en.append(Vector2(e.y, -e.x).normalized())
	var q := PackedVector2Array()
	var vn: Array = []   # smoothed wall normal per vertex (or null = hard)
	for i in n:
		var n0: Vector2 = en[(i - 1 + n) % n]
		var n1: Vector2 = en[i]
		var m := (n0 + n1) / maxf(0.3, 1.0 + n0.dot(n1))
		q.append(p[i] - m * b)
		vn.append((n0 + n1).normalized() if n0.dot(n1) > 0.82 else null)
	var tris := Geometry2D.triangulate_polygon(q)
	if tris.is_empty():
		tris = Geometry2D.triangulate_polygon(p)
		q = p
	var c := col
	var wc := _wear_col(col)
	# caps
	for side in [x0, x1]:
		var nx := Vector3(1, 0, 0) if side == x1 else Vector3(-1, 0, 0)
		for t in range(0, tris.size(), 3):
			var a := q[tris[t]]
			var bb := q[tris[t + 1]]
			var cc := q[tris[t + 2]]
			tri(Vector3(side, a.y, a.x), Vector3(side, bb.y, bb.x), Vector3(side, cc.y, cc.x), nx)
	# chamfer bands and the wall
	for i in n:
		var j := (i + 1) % n
		var e2: Vector2 = en[i]
		var wn := Vector3(0, e2.y, e2.x)
		var na: Vector3 = wn if vn[i] == null else Vector3(0, (vn[i] as Vector2).y, (vn[i] as Vector2).x)
		var nb: Vector3 = wn if vn[j] == null else Vector3(0, (vn[j] as Vector2).y, (vn[j] as Vector2).x)
		var xa := x0 + b
		var xb := x1 - b
		quad(Vector3(xa, p[i].y, p[i].x), Vector3(xa, p[j].y, p[j].x), Vector3(xb, p[j].y, p[j].x), Vector3(xb, p[i].y, p[i].x), wn, [na, nb, nb, na])
		for s in [-1.0, 1.0]:
			var xe := x1 if s > 0.0 else x0
			var xi := xb if s > 0.0 else xa
			var cn := (wn + Vector3(s, 0, 0)).normalized()
			quad(Vector3(xi, p[i].y, p[i].x), Vector3(xi, p[j].y, p[j].x), Vector3(xe, q[j].y, q[j].x), Vector3(xe, q[i].y, q[i].x), cn,
				[(na + Vector3(s, 0, 0)).normalized(), (nb + Vector3(s, 0, 0)).normalized(), cn, cn], [wc, wc, wc, wc])
	return self


## A chamfered box centred at c.
func box(size: Vector3, c := Vector3.ZERO, bevel := 0.004) -> Mk:
	var hz := size.z * 0.5
	var hy := size.y * 0.5
	var prof := [Vector2(c.z - hz, c.y - hy), Vector2(c.z + hz, c.y - hy), Vector2(c.z + hz, c.y + hy), Vector2(c.z - hz, c.y + hy)]
	return extrude(prof, c.x - size.x * 0.5, c.x + size.x * 0.5, bevel)


## Spin a profile [(radius, height), ...] (bottom to top) around local Y.
## Hard edges between profile segments that turn sharply.
func lathe(prof: Array, segs := 16, a0 := 0.0, a1 := TAU, off := Vector3.ZERO) -> Mk:
	var m := prof.size()
	var sn: Array = []   # 2D normal per segment
	for i in m - 1:
		var d: Vector2 = (prof[i + 1] as Vector2) - (prof[i] as Vector2)
		sn.append(Vector2(d.y, -d.x).normalized())
	var full := absf(a1 - a0 - TAU) < 0.001
	var wc := _wear_col(col)
	for i in m - 1:
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var s: Vector2 = sn[i]
		# smooth into the neighbours if the turn is gentle
		var s0 := s
		var s1 := s
		if i > 0 and (sn[i - 1] as Vector2).dot(s) > 0.8:
			s0 = ((sn[i - 1] as Vector2) + s).normalized()
		if i < m - 2 and (sn[i + 1] as Vector2).dot(s) > 0.8:
			s1 = ((sn[i + 1] as Vector2) + s).normalized()
		# short slanted segments are chamfers: paint them worn
		var is_ch := p0.distance_to(p1) < 0.012 and absf(s.x) > 0.3 and absf(s.y) > 0.3
		var cc := wc if is_ch else col
		for k in segs:
			var t0 := lerpf(a0, a1, float(k) / segs)
			var t1 := lerpf(a0, a1, float(k + 1) / segs)
			var r0 := Vector3(cos(t0), 0, sin(t0))
			var r1 := Vector3(cos(t1), 0, sin(t1))
			var A := off + r0 * p0.x + Vector3(0, p0.y, 0)
			var B := off + r1 * p0.x + Vector3(0, p0.y, 0)
			var C := off + r1 * p1.x + Vector3(0, p1.y, 0)
			var D := off + r0 * p1.x + Vector3(0, p1.y, 0)
			var nA := (r0 * s0.x + Vector3(0, s0.y, 0)).normalized()
			var nB := (r1 * s0.x + Vector3(0, s0.y, 0)).normalized()
			var nC := (r1 * s1.x + Vector3(0, s1.y, 0)).normalized()
			var nD := (r0 * s1.x + Vector3(0, s1.y, 0)).normalized()
			var circ := maxf(0.02, (p0.x + p1.x) * 0.5) * TAU * uvs
			var u0 := float(k) / segs * circ
			var u1 := float(k + 1) / segs * circ
			var uv := [Vector2(u0, p0.y * uvs), Vector2(u1, p0.y * uvs), Vector2(u1, p1.y * uvs), Vector2(u0, p1.y * uvs)]
			var face := ((nA + nB + nC + nD) * 0.25).normalized()
			if p0.x < 0.0005:
				tri(A, C, D, face, [nA, nC, nD], [cc, cc, cc], [uv[0], uv[2], uv[3]])
			elif p1.x < 0.0005:
				tri(A, B, C, face, [nA, nB, nC], [cc, cc, cc], [uv[0], uv[1], uv[2]])
			else:
				quad(A, B, C, D, face, [nA, nB, nC, nD], [cc, cc, cc, cc], uv)
	if not full:
		pass
	return self


## A chamfered cylinder of radius r, length h, centred at c, along "x"/"y"/"z".
func cyl(r: float, h: float, c := Vector3.ZERO, axis := "y", segs := 14, bevel := 0.003, r_top := -1.0) -> Mk:
	var rt := r if r_top < 0.0 else r_top
	var b := minf(bevel, minf(r, h) * 0.3)
	var prof := [Vector2(0, -h * 0.5), Vector2(r - b, -h * 0.5), Vector2(r, -h * 0.5 + b), Vector2(rt, h * 0.5 - b), Vector2(rt - b, h * 0.5), Vector2(0, h * 0.5)]
	return spin(prof, c, axis, segs)


## lathe() along any axis, centred at c.
func spin(prof: Array, c := Vector3.ZERO, axis := "y", segs := 14) -> Mk:
	var keep := xf
	var bas := Basis()
	match axis:
		"x":
			bas = Basis(Vector3.BACK, -PI * 0.5)
		"z":
			bas = Basis(Vector3.RIGHT, -PI * 0.5)
	xf = keep * Transform3D(bas, c)
	lathe(prof, segs)
	xf = keep
	return self


## A round tube along a path (no end caps unless capped).
func tube(pts: Array, r: float, segs := 8, capped := true) -> Mk:
	var n := pts.size()
	var ref := Vector3.UP
	var frames: Array = []
	for i in n:
		var t: Vector3
		if i == 0:
			t = ((pts[1] as Vector3) - (pts[0] as Vector3)).normalized()
		elif i == n - 1:
			t = ((pts[i] as Vector3) - (pts[i - 1] as Vector3)).normalized()
		else:
			t = ((pts[i + 1] as Vector3) - (pts[i - 1] as Vector3)).normalized()
		if absf(t.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var bx := t.cross(ref).normalized()
		var bz := bx.cross(t).normalized()
		ref = bz
		frames.append([bx, bz, t])
	for i in n - 1:
		for k in segs:
			var t0 := TAU * k / segs
			var t1 := TAU * (k + 1) / segs
			var f0: Array = frames[i]
			var f1: Array = frames[i + 1]
			var d00: Vector3 = (f0[0] as Vector3) * cos(t0) + (f0[1] as Vector3) * sin(t0)
			var d01: Vector3 = (f0[0] as Vector3) * cos(t1) + (f0[1] as Vector3) * sin(t1)
			var d10: Vector3 = (f1[0] as Vector3) * cos(t0) + (f1[1] as Vector3) * sin(t0)
			var d11: Vector3 = (f1[0] as Vector3) * cos(t1) + (f1[1] as Vector3) * sin(t1)
			var A: Vector3 = (pts[i] as Vector3) + d00 * r
			var B: Vector3 = (pts[i] as Vector3) + d01 * r
			var C: Vector3 = (pts[i + 1] as Vector3) + d11 * r
			var D: Vector3 = (pts[i + 1] as Vector3) + d10 * r
			quad(A, B, C, D, ((d00 + d01 + d10 + d11) * 0.25).normalized(), [d00, d01, d11, d10])
	if capped:
		for e in [0, n - 1]:
			var f: Array = frames[e]
			var tn: Vector3 = f[2] if e == n - 1 else -(f[2] as Vector3)
			for k in segs:
				var t0 := TAU * k / segs
				var t1 := TAU * (k + 1) / segs
				var a: Vector3 = (pts[e] as Vector3) + ((f[0] as Vector3) * cos(t0) + (f[1] as Vector3) * sin(t0)) * r
				var bq: Vector3 = (pts[e] as Vector3) + ((f[0] as Vector3) * cos(t1) + (f[1] as Vector3) * sin(t1)) * r
				tri(pts[e], a, bq, tn)
	return self


## Rows of small boxes (grip texture, serrations, vents): n boxes from a to b.
func row(size: Vector3, a: Vector3, b: Vector3, n: int, bevel := 0.001) -> Mk:
	for i in n:
		box(size, a.lerp(b, float(i) / maxf(1.0, n - 1)), bevel)
	return self


func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	for name in order:
		var s: SurfaceTool = sts[name]
		s.generate_tangents()
		var arr := s.commit_to_arrays()
		if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_name(out.get_surface_count() - 1, name)
	return out


## Materials for each surface of a built mesh (by the surface's texture name).
static func apply(mi: MeshInstance3D, vm: bool) -> Array:
	var mats: Array = []
	for i in mi.mesh.get_surface_count():
		var m := TexGen.model_mat(mi.mesh.surface_get_name(i), vm)
		mi.set_surface_override_material(i, m)
		mats.append(m)
	return mats
