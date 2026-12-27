class_name Lighting
extends Node3D
## Real-time lights for a level.
##
## Lighting modes (Options > LIGHTING, G.settings.light):
##   classic  everything baked into vertex colours (v1 look, cheapest);
##            only short flashes and the flashlight are real lights
##   dynamic  ceiling lamps are real spotlights with shadows, the courtyard
##            has a shadow-casting sun, baked light is only the indirect fill
##   high     as dynamic, with larger/softer shadow maps and longer shadow range
##
## Also runs flickering lamps, red emergency pulsing, the exit lift beacon,
## and a small pool of short-lived lights (muzzle flashes, explosions...).

const POOL := 6

var level: Level
var mode := "dynamic"
var lamps: Array = []       # [{light, panel, col, energy, flicker, pulse, seed}]
var beacons: Array = []
var sun: SpotLight3D
var sun_box := Rect2()
var sun_follow := false
var _sun_at := Vector3.INF
var pool: Array = []        # [{light, t, dur, energy}]
var t := 0.0
var shadow_t := 0.0
## how many of the nearest lamps cast shadows (each costs a render pass)
var shadow_budget := 2


static func quality() -> String:
	return str(G.settings.get("light", "dynamic"))


static func shadows() -> bool:
	return quality() != "classic"


## Put every visual of `node` on the given render layers (see Level.layer_at):
## that decides which room's lamps, and whether the sun, light it.
static func apply_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for c in node.get_children():
		apply_layer(c, layer)


## Lights that should only reach one room use this as their cull mask.
static func room_mask(layer: int) -> int:
	return layer & ~(Level.VIS_IN | Level.VIS_OUT)


func setup(lvl: Level) -> void:
	level = lvl
	mode = quality()
	shadow_budget = {"classic": 0, "dynamic": 1, "high": 3}.get(mode, 1)
	if OS.has_feature("mobile") and mode == "dynamic":
		# (each shadowed lamp re-renders the room around it every frame)
		shadow_budget = 0
	_configure_viewport()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for L in level.lights:
		var p: Vector3 = L.pos
		var col: Color = L.col
		var e := {"panel": L.get("panel"), "col": col, "seed": rng.randf() * 100.0,
			"flicker": false, "pulse": false, "light": null, "energy": 0.0}
		var red := col.r > 0.9 and col.g < 0.4
		if L.get("hand", false):
			# hand-placed: a plain omni of the given reach (baked in classic mode)
			if not level.dynamic:
				lamps.append(e)
				continue
			var hl := OmniLight3D.new()
			hl.position = p
			hl.light_color = col
			hl.omni_range = float(L.get("r", 10.0))
			hl.omni_attenuation = 1.2
			hl.light_energy = 1.8
			hl.light_specular = 0.3
			hl.light_cull_mask = room_mask(level.layer_at(p))
			_fade(hl, 30.0)
			add_child(hl)
			e.light = hl
			e.energy = hl.light_energy
		elif p.y > 2.0 and not L.get("glow", false):
			e.flicker = not red and rng.randf() < 0.14
			e.pulse = red
			if level.dynamic:
				var sl := SpotLight3D.new()
				sl.position = Vector3(p.x, p.y + 0.1, p.z)
				sl.rotation.x = -PI * 0.5
				sl.light_color = col
				sl.spot_range = 15.0
				sl.spot_angle = 82.0
				sl.spot_attenuation = 1.15
				sl.spot_angle_attenuation = 0.7
				sl.light_energy = 6.0
				sl.light_specular = 0.35
				sl.light_cull_mask = room_mask(level.layer_at(p))
				_fade(sl, 24.0)
				add_child(sl)
				e.light = sl
				e.energy = sl.light_energy
		else:
			# exit lift glow strip
			var ol := OmniLight3D.new()
			ol.position = p
			ol.light_color = col
			ol.omni_range = 5.5
			ol.light_energy = 1.2
			ol.light_cull_mask = room_mask(level.layer_at(p))
			_fade(ol, 26.0)
			add_child(ol)
			e.light = ol
			e.energy = ol.light_energy
		lamps.append(e)
	if level.dynamic and _has_outdoor():
		_make_sun()
	_make_beacons()
	for i in POOL:
		var ol := OmniLight3D.new()
		ol.visible = false
		ol.shadow_enabled = false
		add_child(ol)
		pool.append({"light": ol, "t": 0.0, "dur": 1.0, "energy": 1.0})


func _configure_viewport() -> void:
	var vp := get_viewport()
	var high := mode == "high"
	vp.positional_shadow_atlas_size = 4096 if high else 2048
	vp.positional_shadow_atlas_16_bits = false
	# quadrant 0 holds the big ones (flashlight), the rest the ceiling lamps
	vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	vp.set_positional_shadow_atlas_quadrant_subdiv(1, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(2, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(3, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	# soft shadow edges (hard on phones: each soft tap is another texture read)
	var soft := RenderingServer.SHADOW_QUALITY_SOFT_LOW if high else (RenderingServer.SHADOW_QUALITY_HARD if OS.has_feature("mobile") else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)


func _shadowed(l: Light3D, bias: float) -> void:
	if mode == "classic":
		return
	l.shadow_enabled = true
	l.shadow_bias = bias
	l.shadow_normal_bias = 2.0
	l.shadow_opacity = 0.92
	if mode == "high":
		l.shadow_blur = 1.5


func _fade(l: Light3D, dist: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = dist
	l.distance_fade_length = 6.0
	l.distance_fade_shadow = 22.0 if mode == "high" else 14.0


func _has_outdoor() -> bool:
	for v in level.outdoor:
		if v == 1:
			return true
	return false


## The sun. A DirectionalLight3D can't be limited to outdoor areas in the
## Compatibility renderer (it ignores light_cull_mask), so the sun is a far,
## narrow spotlight per open-sky area: near-parallel rays, real shadows, and
## it only touches the outdoor layer.
func _make_sun() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for z in level.h:
		for x in level.w:
			if level.is_out(x, z):
				lo = Vector2(minf(lo.x, x), minf(lo.y, z))
				hi = Vector2(maxf(hi.x, x + 1), maxf(hi.y, z + 1))
	var c := Vector3((lo.x + hi.x) * 0.5 * Level.CELL, 0.0, (lo.y + hi.y) * 0.5 * Level.CELL)
	var radius := (hi - lo).length() * 0.5 * Level.CELL + 3.0
	var dist := 90.0
	var s := SpotLight3D.new()
	add_child(s)
	s.look_at_from_position(c + Level.SUN.normalized() * dist, c, Vector3.UP)
	s.light_color = Color(1.0, 0.9, 0.76)
	s.light_energy = 2.2
	s.light_specular = 0.3
	s.spot_range = dist * 3.0
	s.spot_attenuation = 0.0
	# a big open map: the sun's light (and its shadow map) follows the
	# camera over a smaller area, so shadows stay sharp
	sun_follow = radius > 100.0
	s.spot_angle = rad_to_deg(atan((62.0 if sun_follow else radius) / dist))
	s.spot_angle_attenuation = 0.05
	s.light_cull_mask = level.sky_bit()
	if mode != "classic":
		s.shadow_enabled = true
		s.shadow_bias = 0.15
		s.shadow_normal_bias = 2.5
		s.shadow_opacity = 0.85
		s.shadow_blur = 1.2 if mode == "high" else 0.8
	sun = s
	sun_box = Rect2(lo * Level.CELL, (hi - lo) * Level.CELL)


## Rotating emergency beacon over the exit lift.
func _make_beacons() -> void:
	var xs: Array = []
	for z in level.h:
		for x in level.w:
			if level.ch(x, z) == "X":
				xs.append(level.cell_center(x, z))
	if xs.is_empty():
		return
	var c := Vector3.ZERO
	for p in xs:
		c += p
	c /= xs.size()
	var root := Node3D.new()
	var cc := level.world_to_cell(c)
	root.position = Vector3(c.x, level.ceil_h(cc.x, cc.y) - 0.25, c.z)
	add_child(root)
	var housing := MeshInstance3D.new()
	housing.mesh = TexGen.cylinder(0.14, 0.2, 10)
	housing.material_override = TexGen.glow_mat(Color(1.0, 0.35, 0.15))
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(housing)
	var spin := Node3D.new()
	root.add_child(spin)
	for k in 2:
		var sl := SpotLight3D.new()
		sl.light_color = Color(1.0, 0.32, 0.12)
		sl.spot_range = 12.0
		sl.spot_angle = 22.0
		sl.light_energy = 3.0
		sl.rotation = Vector3(-0.35, PI * k, 0)
		sl.light_cull_mask = room_mask(level.layer_at(root.position))
		_fade(sl, 26.0)
		spin.add_child(sl)
	beacons.append(spin)


func _process(dt: float) -> void:
	t += dt
	if sun_follow and sun:
		var cam := get_viewport().get_camera_3d()
		if cam:
			# (snapped, so the shadows don't crawl as you walk)
			var c := (cam.global_position * Vector3(1, 0, 1)).snapped(Vector3(6, 1, 6))
			if c != _sun_at:
				_sun_at = c
				sun.look_at_from_position(c + Level.SUN.normalized() * 90.0, c, Vector3.UP)
	shadow_t -= dt
	if shadow_t <= 0.0:
		shadow_t = 0.25
		_assign_shadows()
	for b in beacons:
		(b as Node3D).rotation.y = t * 4.0
	for e in lamps:
		if not (e.flicker or e.pulse):
			continue
		var k := 1.0
		var s: float = e.seed
		if e.flicker:
			# mostly steady, with bursts of stutter every few seconds
			var burst := sin(t * 0.7 + s) > 0.82
			if burst:
				k = 0.15 if sin(t * 37.0 + s * 3.0) + sin(t * 23.0 + s) > 0.4 else 1.0
		else:
			k = 0.72 + 0.28 * sin(t * 2.2 + s)
		if e.light:
			(e.light as Light3D).light_energy = float(e.energy) * k
		if e.panel and is_instance_valid(e.panel):
			var pc: Color = e.col
			var m := (e.panel as MeshInstance3D).material_override as StandardMaterial3D
			m.albedo_color = Color(minf(1.0, pc.r * 1.1 + 0.1), minf(1.0, pc.g * 1.1 + 0.1), minf(1.0, pc.b * 1.1 + 0.1)) * (0.35 + 0.65 * k)
	for f in pool:
		if f.t <= 0.0:
			continue
		f.t -= dt
		var ol: OmniLight3D = f.light
		if f.t <= 0.0:
			ol.visible = false
		else:
			var k := float(f.t) / float(f.dur)
			ol.light_energy = float(f.energy) * k * k


## Only the lamps nearest the camera cast shadows.
func _assign_shadows() -> void:
	if shadow_budget <= 0:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	if sun and mode != "classic":
		# the sun's shadow map is only worth rendering near the open sky
		var near := sun_box.grow(14.0).has_point(Vector2(cp.x, cp.z))
		if sun.shadow_enabled != near:
			sun.shadow_enabled = near
	var cands: Array = []
	for e in lamps:
		var l = e.light
		if l is SpotLight3D:
			var d: float = (l as Node3D).global_position.distance_squared_to(cp)
			if d < 16.0 * 16.0:
				cands.append([d, l])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var on := {}
	for i in mini(shadow_budget, cands.size()):
		on[cands[i][1]] = true
	for e in lamps:
		var l = e.light
		if l is SpotLight3D:
			var want := on.has(l)
			if (l as Light3D).shadow_enabled != want:
				if want:
					_shadowed(l, 0.1)
				else:
					(l as Light3D).shadow_enabled = false


## Short-lived light (muzzle flash, explosion, spark burst). Reuses the
## oldest pooled light, so it never costs more than POOL lights.
func flash(pos: Vector3, col: Color, energy: float, rng: float, dur: float) -> void:
	var best: Dictionary = pool[0]
	for f in pool:
		if f.t < best.t:
			best = f
	var ol: OmniLight3D = best.light
	ol.global_position = pos
	ol.light_color = col
	ol.omni_range = rng
	ol.omni_attenuation = 1.4
	ol.light_energy = energy
	ol.visible = true
	best.t = dur
	best.dur = dur
	best.energy = energy
