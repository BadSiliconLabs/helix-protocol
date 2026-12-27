class_name Flora
## Procedural plants, built once as templates and stamped into the woods.
##
## Trees are grown from a trunk with root flare and branches that fork,
## each a tapered tube of bark. The crown is leaf cards clustered on the
## branch tips, with normals pointing away from the crown's centre (so the
## whole crown shades like one soft volume instead of flat cards) and
## vertex colours that darken towards the inside (a cheap ambient occlusion).
## Pines get whorls of folded bough cards around a tapering trunk.
##
## A template is {"bark": arrays, "leaves": arrays, "needles": arrays,
## "ferns": ..., "grass": ..., "r": trunk radius, "h": height}; each "arrays"
## is a Buf of non-indexed triangles.

static var _cache := {}


static func template(kind: String, i: int) -> Dictionary:
	var k := "%s%d" % [kind, i]
	if not _cache.has(k):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(k) + 4441
		var t := {}
		match kind:
			"oak": t = _oak(rng, false)
			"tall": t = _oak(rng, true)
			"pine": t = _pine(rng)
			"bush": t = _bush(rng)
			"fern": t = _fern(rng)
			"grass": t = _grass(rng)
			"log": t = _log(rng)
			"stump": t = _stump(rng)
		_cache[k] = t
	return _cache[k]


class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()


static func _new_arrays() -> Buf:
	return Buf.new()


## Far LOD: while a tree is grown, each near buffer can have a "far" twin
## that gets the same branches with fewer sides (twigs dropped) and every
## other leaf card / bough, made bigger to cover the same crown.
static var _mirror := {}
static var _n := 0


static func _twin(a: Buf) -> Buf:
	var f := Buf.new()
	_mirror[a] = f
	return f


static func _v(a: Buf, p: Vector3, n: Vector3, c: float, uv: Vector2) -> void:
	a.v.append(p)
	a.n.append(n)
	a.c.append(Color(c, c, c))
	a.u.append(uv)


## A tapered tube of bark along a polyline (pts, radii, ao per point).
static func _tube(a: Buf, pts: Array, radii: Array, aos: Array, segs: int, cap_end := false) -> void:
	if _mirror.has(a) and segs > 4:
		_tube_now(_mirror[a], pts, radii, aos, maxi(3, segs / 2), cap_end)
	_tube_now(a, pts, radii, aos, segs, cap_end)


static func _tube_now(a: Buf, pts: Array, radii: Array, aos: Array, segs: int, cap_end := false) -> void:
	var n := pts.size()
	var frames: Array = []
	var ref := Vector3.FORWARD
	for i in n:
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			t = (pts[i] - pts[i - 1]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		if absf(t.dot(ref)) > 0.95:
			ref = Vector3.RIGHT
		var bx := t.cross(ref).normalized()
		var bz := bx.cross(t).normalized()
		ref = bz
		frames.append([bx, bz])
	var wraps := maxf(1.0, roundf(TAU * float(radii[0]) / 0.7))
	var vlen := 0.0
	var vs: Array = [0.0]
	for i in range(1, n):
		vlen += (pts[i] as Vector3).distance_to(pts[i - 1])
		vs.append(vlen)
	var ring := func(i: int, s: int) -> Array:
		var th := TAU * s / segs
		var f: Array = frames[i]
		var d: Vector3 = (f[0] as Vector3) * cos(th) + (f[1] as Vector3) * sin(th)
		return [pts[i] + d * float(radii[i]), d, Vector2(wraps * s / segs, float(vs[i]) / 1.2)]
	for i in n - 1:
		for s in segs:
			var q00: Array = ring.call(i, s)
			var q01: Array = ring.call(i, s + 1)
			var q10: Array = ring.call(i + 1, s)
			var q11: Array = ring.call(i + 1, s + 1)
			var c0: float = aos[i]
			var c1: float = aos[i + 1]
			for q in [[q00, c0], [q10, c1], [q11, c1], [q00, c0], [q11, c1], [q01, c0]]:
				var r: Array = q[0]
				_v(a, r[0], r[1], q[1], r[2])
	if cap_end:
		var e := n - 1
		var tn: Vector3 = (pts[e] - pts[e - 1]).normalized()
		for s in segs:
			var q0: Array = ring.call(e, s)
			var q1: Array = ring.call(e, s + 1)
			var th0 := TAU * s / segs
			var th1 := TAU * (s + 1) / segs
			_v(a, pts[e], tn, 0.9, Vector2(0.5, 0.5))
			_v(a, q0[0], tn, 0.9, Vector2(0.5 + 0.5 * cos(th0), 0.5 + 0.5 * sin(th0)))
			_v(a, q1[0], tn, 0.9, Vector2(0.5 + 0.5 * cos(th1), 0.5 + 0.5 * sin(th1)))


## A gently bent branch from p0 along dir.
static func _limb(rng: RandomNumberGenerator, p0: Vector3, dir: Vector3, length: float, steps: int, droop: float) -> Array:
	var pts: Array = [p0]
	var d := dir.normalized()
	var p := p0
	for i in steps:
		var bend := Vector3(rng.randf_range(-0.18, 0.18), -droop, rng.randf_range(-0.18, 0.18))
		d = (d + bend * (1.0 / steps) * 2.0).normalized()
		p += d * length / steps
		pts.append(p)
	return pts


## One leaf card (a single quad) at c, facing roughly `face`.
static func _card(a: Buf, c: Vector3, face: Vector3, size: float, rng: RandomNumberGenerator, centre: Vector3, rad: float, ao_lo := 0.42) -> void:
	var f := (face + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.4, 0.6), rng.randf_range(-0.7, 0.7))).normalized()
	var up := Vector3.UP if absf(f.y) < 0.9 else Vector3.FORWARD
	var rx := up.cross(f).normalized().rotated(f, rng.randf_range(-0.6, 0.6))
	var ry := f.cross(rx).normalized()
	_n += 1
	_card_quad(a, c, rx, ry, size, centre, rad, ao_lo)
	if _mirror.has(a) and _n % 2 == 0:
		_card_quad(_mirror[a], c, rx, ry, size * 1.45, centre, rad, ao_lo)


static func _card_quad(a: Buf, c: Vector3, rx: Vector3, ry: Vector3, size: float, centre: Vector3, rad: float, ao_lo: float) -> void:
	var h := size * 0.5
	var q := [c - rx * h + ry * h, c + rx * h + ry * h, c + rx * h - ry * h, c - rx * h - ry * h]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for idx in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = q[idx]
		var off := p - centre
		var nrm := (off / maxf(rad, 0.1) + Vector3(0, 0.35, 0)).normalized()
		var depth := clampf(off.length() / maxf(rad, 0.1), 0.0, 1.0)
		var ao := lerpf(ao_lo, 1.0, depth * depth) * lerpf(0.82, 1.0, clampf(off.y / maxf(rad, 0.1) * 0.5 + 0.5, 0.0, 1.0))
		_v(a, p, nrm, ao, uv[idx])


static func _oak(rng: RandomNumberGenerator, tall: bool) -> Dictionary:
	var bark := _new_arrays()
	var leaves := _new_arrays()
	var bark_f := _twin(bark)
	var leaves_f := _twin(leaves)
	var r0 := rng.randf_range(0.2, 0.3) if not tall else rng.randf_range(0.15, 0.22)
	var th := rng.randf_range(2.2, 3.2) if not tall else rng.randf_range(4.2, 5.6)
	# trunk with root flare
	var tpts: Array = [Vector3(0, -0.2, 0), Vector3(0, 0.15, 0)]
	var trad: Array = [r0 * 1.9, r0 * 1.3]
	var tao: Array = [0.55, 0.7]
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 1, rng.randf_range(-0.12, 0.12)).normalized()
	for i in range(1, 6):
		var f := i / 5.0
		tpts.append(Vector3(0, 0.15, 0) + lean * th * f + Vector3(sin(f * 3.0 + rng.randf()) * 0.08, 0, cos(f * 2.0) * 0.06))
		trad.append(r0 * lerpf(1.05, 0.72, f))
		tao.append(lerpf(0.72, 0.9, f))
	_tube(bark, tpts, trad, tao, 8)
	var top: Vector3 = tpts[tpts.size() - 1]
	# main branches fork from the top of the trunk
	var tips: Array = []   # [pos, dir]
	var nb := rng.randi_range(3, 5)
	var a0 := rng.randf() * TAU
	for b in nb:
		var ang := a0 + TAU * b / nb + rng.randf_range(-0.4, 0.4)
		var up := rng.randf_range(0.9, 1.6) if not tall else rng.randf_range(1.8, 2.8)
		var dir := Vector3(cos(ang), up, sin(ang)).normalized()
		var start: Vector3 = top - lean * rng.randf_range(0.0, 0.6)
		var ln := rng.randf_range(1.6, 2.4) if not tall else rng.randf_range(1.5, 2.2)
		var pts := _limb(rng, start, dir, ln, 3, 0.08)
		var rr := r0 * 0.55
		_tube(bark, pts, [rr, rr * 0.75, rr * 0.5, rr * 0.3], [0.7, 0.72, 0.75, 0.8], 5)
		tips.append([pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()])
		# side twigs from the middle of each branch
		for s in 2:
			var sp: Vector3 = (pts[1] as Vector3).lerp(pts[2], rng.randf())
			var sd := (dir + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.5), rng.randf_range(-1, 1))).normalized()
			var spts := _limb(rng, sp, sd, rng.randf_range(0.9, 1.4), 2, 0.12)
			_tube(bark, spts, [rr * 0.4, rr * 0.25, rr * 0.12], [0.72, 0.76, 0.8], 4)
			tips.append([spts[2], sd])
	if tall:
		# a few lower branches along the trunk
		for s in 3:
			var f := rng.randf_range(0.5, 0.85)
			var sp: Vector3 = Vector3(0, 0.15, 0) + lean * th * f
			var ang := rng.randf() * TAU
			var sd := Vector3(cos(ang), 0.8, sin(ang)).normalized()
			var spts := _limb(rng, sp, sd, rng.randf_range(1.0, 1.5), 2, 0.15)
			_tube(bark, spts, [r0 * 0.3, r0 * 0.2, r0 * 0.1], [0.7, 0.74, 0.78], 4)
			tips.append([spts[2], sd])
	# the crown: leaf clusters around each tip and along the way to the trunk
	var centre := Vector3.ZERO
	for t in tips:
		centre += t[0]
	centre /= tips.size()
	var rad := 0.0
	for t in tips:
		rad = maxf(rad, (t[0] as Vector3).distance_to(centre))
	rad += 0.8
	for t in tips:
		var p: Vector3 = t[0]
		var d: Vector3 = t[1]
		for k in rng.randi_range(5, 7):
			var c := p + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.5, 0.6), rng.randf_range(-0.7, 0.7)) + d * rng.randf_range(-0.3, 0.4)
			var face := (c - centre).normalized()
			_card(leaves, c, face, rng.randf_range(1.2, 1.75), rng, centre, rad)
	# a few cards deep inside so the crown never looks hollow
	for k in 6:
		var c := centre + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.4), rng.randf_range(-0.6, 0.6)) * rad
		_card(leaves, c, (c - centre).normalized(), 1.6, rng, centre, rad)
	_mirror.clear()
	return {"bark": bark, "leaves": leaves, "bark_far": bark_f, "leaves_far": leaves_f, "r": r0, "h": centre.y + rad}


## A pine: a tapering trunk all the way up, whorls of drooping folded boughs.
static func _pine(rng: RandomNumberGenerator) -> Dictionary:
	var bark := _new_arrays()
	var nd := _new_arrays()
	var bark_f := _twin(bark)
	var nd_f := _twin(nd)
	var th := rng.randf_range(6.5, 9.5)
	var r0 := rng.randf_range(0.17, 0.26)
	var pts: Array = [Vector3(0, -0.2, 0), Vector3(0, 0.2, 0)]
	var rad: Array = [r0 * 1.7, r0 * 1.15]
	var ao: Array = [0.55, 0.62]
	for i in range(1, 7):
		var f := i / 6.0
		pts.append(Vector3(sin(f * 2.4) * 0.05, 0.2 + th * f, cos(f * 1.7) * 0.05))
		rad.append(r0 * lerpf(1.0, 0.08, f))
		ao.append(lerpf(0.62, 0.8, f))
	_tube(bark, pts, rad, ao, 7)
	var crown0 := rng.randf_range(0.28, 0.38)
	var tiers := rng.randi_range(8, 10)
	var a0 := rng.randf() * TAU
	for k in tiers:
		var f := float(k) / (tiers - 1)
		var y := lerpf(th * crown0, th * 0.97, f)
		var reach := lerpf(2.5, 0.55, pow(f, 0.85)) * rng.randf_range(0.9, 1.1)
		var n := 9 if f < 0.5 else (7 if f < 0.85 else 5)
		a0 += 0.7
		for j in n:
			var ang := a0 + TAU * j / n + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(ang), 0, sin(ang))
			var droop := lerpf(-0.5, -0.12, f) + rng.randf_range(-0.12, 0.12)
			var d := (out + Vector3(0, droop, 0)).normalized()
			_bough(nd, Vector3(0, y, 0) + out * 0.05, d, reach, reach * 1.05, lerpf(0.45, 0.85, f))
			# a shorter, steeper bough between tiers fills the gaps
			if f < 0.9:
				var ang2 := ang + PI / n
				var out2 := Vector3(cos(ang2), 0, sin(ang2))
				var d2 := (out2 + Vector3(0, droop - 0.25, 0)).normalized()
				_bough(nd, Vector3(0, y + th * 0.035, 0), d2, reach * 0.7, reach * 0.8, lerpf(0.38, 0.8, f), false)
	# the leader at the very top
	_bough(nd, Vector3(0, th * 0.9, 0), Vector3(0.05, 1, 0).normalized(), 1.1, 0.6, 0.95)
	_bough(nd, Vector3(0, th * 0.9, 0), Vector3(-0.05, 1, 0.05).normalized(), 1.0, 0.6, 0.95)
	_mirror.clear()
	return {"bark": bark, "needles": nd, "bark_far": bark_f, "needles_far": nd_f, "r": r0, "h": th}


## A bough: a card folded down its spine like a shallow roof (visible from
## the side as well as from below). The twig end sits at p0 (v = 1).
static func _bough(a: Buf, p0: Vector3, d: Vector3, length: float, width: float, ao_tip: float, far_ok := true) -> void:
	_n += 1
	if far_ok and _mirror.has(a) and _n % 2 == 0:
		_bough_now(_mirror[a], p0, d, length * 1.05, width * 1.6, ao_tip)
	_bough_now(a, p0, d, length, width, ao_tip)


static func _bough_now(a: Buf, p0: Vector3, d: Vector3, length: float, width: float, ao_tip: float) -> void:
	var side := Vector3.UP.cross(d)
	if side.length() < 0.1:
		side = Vector3.RIGHT
	side = side.normalized()
	var up := d.cross(side).normalized()
	if up.y < 0:
		up = -up
	var p1 := p0 + d * length
	var fold := up * width * 0.22
	var wl := side * width * 0.5
	var ao0 := ao_tip * 0.55
	# left half then right half; normals lean outwards and up
	var nl := (up * 0.8 - side * 0.4 + d * 0.3).normalized()
	var nr := (up * 0.8 + side * 0.4 + d * 0.3).normalized()
	var spine := [p0 + fold * 0.3, p1 + fold * 0.2]
	var lft := [p0 - wl * 0.35, p1 - wl - fold * 0.4]
	var rgt := [p0 + wl * 0.35, p1 + wl - fold * 0.4]
	# u: 0 left edge, 0.5 spine, 1 right edge; v: 1 at the twig end, 0 at the tip
	var quad := func(e0: Vector3, e1: Vector3, s0: Vector3, s1: Vector3, u_e: float, n: Vector3) -> void:
		var vv := [[s0, Vector2(0.5, 1), ao0], [e0, Vector2(u_e, 1), ao0], [e1, Vector2(u_e, 0), ao_tip], [s1, Vector2(0.5, 0), ao_tip]]
		for idx in [0, 1, 2, 0, 2, 3]:
			var q: Array = vv[idx]
			_v(a, q[0], n, q[2], q[1])
	quad.call(lft[0], lft[1], spine[0], spine[1], 0.0, nl)
	quad.call(rgt[0], rgt[1], spine[0], spine[1], 1.0, nr)


static func _bush(rng: RandomNumberGenerator) -> Dictionary:
	var leaves := _new_arrays()
	var bark := _new_arrays()
	var centre := Vector3(0, rng.randf_range(0.55, 0.8), 0)
	var rad := rng.randf_range(0.8, 1.2)
	for s in 4:
		var ang := rng.randf() * TAU
		var spts := _limb(rng, Vector3(0, -0.1, 0), Vector3(cos(ang) * 0.5, 1, sin(ang) * 0.5), rad * 1.1, 2, 0.1)
		_tube(bark, spts, [0.04, 0.03, 0.015], [0.5, 0.6, 0.7], 4)
	for k in rng.randi_range(9, 12):
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1)).normalized()
		var c := centre + dir * rad * rng.randf_range(0.3, 0.75) * Vector3(1, 0.7, 1)
		_card(leaves, c, dir, rng.randf_range(0.8, 1.15), rng, centre, rad + 0.3, 0.5)
	return {"bark": bark, "leaves": leaves, "r": 0.0, "h": centre.y + rad}


## A fern: arching fronds in a rosette (the needle bough texture reads as a frond).
static func _fern(rng: RandomNumberGenerator) -> Dictionary:
	var a := _new_arrays()
	var n := rng.randi_range(6, 9)
	var a0 := rng.randf() * TAU
	for j in n:
		var ang := a0 + TAU * j / n + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(ang), 0, sin(ang))
		var ln := rng.randf_range(0.7, 1.1)
		var rise := rng.randf_range(0.5, 1.2)
		# two segments: up and out, then arching down
		var p0 := Vector3(0, 0.02, 0)
		var d0 := (out + Vector3(0, rise, 0)).normalized()
		var p1 := p0 + d0 * ln * 0.55
		var d1 := (out + Vector3(0, -0.35, 0)).normalized()
		_bough(a, p0, d0, ln * 0.55, ln * 0.38, 0.8)
		_bough(a, p1, d1, ln * 0.5, ln * 0.32, 1.0)
	return {"ferns": a, "r": 0.0, "h": 0.8}


## A grass tuft: three crossed cards.
static func _grass(rng: RandomNumberGenerator) -> Dictionary:
	var a := _new_arrays()
	var h := rng.randf_range(0.35, 0.6)
	var w := rng.randf_range(0.6, 0.9)
	for k in 3:
		var ang := PI * k / 3.0 + rng.randf_range(-0.2, 0.2)
		var s := Vector3(cos(ang), 0, sin(ang)) * w * 0.5
		var tl := Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08))
		var q := [-s + tl, s + tl, s + Vector3(0, -0.03, 0), -s + Vector3(0, -0.03, 0)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		var ao := [1.0, 1.0, 0.5, 0.5]
		for idx in [0, 1, 2, 0, 2, 3]:
			_v(a, q[idx], Vector3.UP, ao[idx], uv[idx])
	return {"grass": a, "r": 0.0, "h": h}


## A fallen trunk with a broken end, lying along X.
static func _log(rng: RandomNumberGenerator) -> Dictionary:
	var bark := _new_arrays()
	var ln := rng.randf_range(3.0, 4.6)
	var r := rng.randf_range(0.22, 0.32)
	var pts: Array = []
	var rad: Array = []
	var ao: Array = []
	for i in 5:
		var f := i / 4.0
		pts.append(Vector3((f - 0.5) * ln, r * 0.8 + sin(f * 3.0) * 0.04, sin(f * 2.0) * 0.1))
		rad.append(r * lerpf(1.1, 0.8, f))
		ao.append(0.65)
	_tube(bark, pts, rad, ao, 8, true)
	# a snapped-off branch stub
	var bp: Vector3 = (pts[2] as Vector3) + Vector3(0, r * 0.6, 0)
	_tube(bark, [bp, bp + Vector3(0.3, 0.55, 0.15)], [r * 0.35, r * 0.18], [0.65, 0.75], 5, true)
	return {"bark": bark, "r": r, "h": ln}


static func _stump(rng: RandomNumberGenerator) -> Dictionary:
	var bark := _new_arrays()
	var r := rng.randf_range(0.25, 0.38)
	var h := rng.randf_range(0.4, 0.8)
	_tube(bark, [Vector3(0, -0.2, 0), Vector3(0, 0.1, 0), Vector3(0, h, 0)], [r * 1.6, r * 1.15, r], [0.55, 0.65, 0.75], 8, true)
	return {"bark": bark, "r": r, "h": h}


## Stamp a template's part into a merge buffer, transformed and tinted.
static func stamp(buf: Buf, src: Buf, tf: Transform3D, tint: Color) -> void:
	buf.v.append_array(tf * src.v)
	var rot := Transform3D(tf.basis.orthonormalized(), Vector3.ZERO)
	buf.n.append_array(rot * src.n)
	var cs := src.c
	var out := PackedColorArray()
	out.resize(cs.size())
	for i in cs.size():
		var c := cs[i]
		out[i] = Color(c.r * tint.r, c.g * tint.g, c.b * tint.b)
	buf.c.append_array(out)
	buf.u.append_array(src.u)


## (tangents only when the material has a normal map: the leaf shader
## doesn't, and generating them was half the forest's build time)
static func build(buf: Buf, tangents := true) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = buf.v
	a[Mesh.ARRAY_NORMAL] = buf.n
	a[Mesh.ARRAY_COLOR] = buf.c
	a[Mesh.ARRAY_TEX_UV] = buf.u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return TexGen.with_tangents(m) if tangents else m
