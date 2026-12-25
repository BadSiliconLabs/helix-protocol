class_name MapView
extends Control
## The level map (M / MAP): the layout seen from above, shaded by height,
## with you (an arrow), the exit, Helix Sequencers and named landmarks.
## Opening it pauses the game; any key, click or tap closes it.

var tex: ImageTexture
var lv: Level
var t := 0.0
var opened_t := 0.0


func setup(level: Level) -> void:
	lv = level
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tex = ImageTexture.create_from_image(MapView.render(lv))


## One pixel per cell (also the HUD's minimap).
static func render(lv: Level) -> Image:
	var img := Image.create(lv.w, lv.h, false, Image.FORMAT_RGBA8)
	var sea_y: float = lv.def.water[0][4] if lv.def.has("water") and lv.def.get("open_world", false) else -INF
	var lo := INF
	var hi := -INF
	for z in lv.h:
		for x in lv.w:
			if not lv.is_solid(x, z):
				var y := lv.cell_center(x, z).y
				lo = minf(lo, y)
				hi = maxf(hi, y)
	var span := maxf(hi - lo, 1.0)
	for z in lv.h:
		for x in lv.w:
			var c := lv.ch(x, z)
			var col := Color(0, 0, 0, 0)
			if c == "~":
				col = Color(0.1, 0.22, 0.32)
			elif lv.is_solid(x, z):
				col = Color(0.62, 0.6, 0.55) if c != "C" else Color(0.38, 0.34, 0.3)
			else:
				var y := lv.cell_center(x, z).y
				var k := (y - lo) / span
				if y < sea_y - 0.05:
					col = Color(0.1, 0.22, 0.32).lerp(Color(0.22, 0.42, 0.55), clampf(1.0 + (y - sea_y) / 5.0, 0.0, 1.0))
				elif c == "X":
					col = Color(0.95, 0.3, 0.2)
				elif lv.is_out(x, z):
					col = Color(0.22, 0.36, 0.18).lerp(Color(0.62, 0.66, 0.4), k)
				else:
					col = Color(0.3, 0.3, 0.33).lerp(Color(0.55, 0.55, 0.6), k)
				if lv.ground_blocked.has(Vector2i(x, z)) or lv.decks.has(Vector2i(x, z)):
					col = col.lerp(Color(0.55, 0.42, 0.3), 0.6)
			img.set_pixel(x, z, col)
	return img


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _map_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var avail := vs - Vector2(40, 110)
	var s := minf(avail.x / lv.w, avail.y / lv.h)
	var sz := Vector2(lv.w, lv.h) * s
	return Rect2((vs - sz) * 0.5 + Vector2(0, 20), sz)


func _to_map(r: Rect2, p: Vector3) -> Vector2:
	return r.position + Vector2(p.x, p.z) / Level.CELL * (r.size.x / lv.w)


func _draw() -> void:
	if lv == null or not is_instance_valid(lv):
		return
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.03, 0.04, 0.88))
	var r := _map_rect()
	draw_texture_rect(tex, r, false)
	draw_rect(r, Color(Ui.TEAL, 0.6), false, 2.0)
	var font := Ui.font()
	var title: String = lv.def.get("title", "MAP")
	draw_string(font, Vector2(20, 44), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Ui.BONE)
	draw_string(font, Vector2(20, vs.y - 18), "M / TAP TO CLOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Ui.MUTED, 0.8))
	var cs := r.size.x / lv.w
	# Helix Sequencers
	for sc in lv.def.get("stations", []):
		var p := r.position + (Vector2(sc) + Vector2(0.5, 0.5)) * cs
		draw_circle(p, maxf(4.0, cs * 0.8), Color(0.3, 0.95, 0.75))
	# named places
	for lm in lv.def.get("landmarks", []):
		var p := r.position + (Vector2(lm[1]) + Vector2(0.5, 0.5)) * cs
		draw_circle(p, 3.0, Ui.BONE)
		draw_string(font, p + Vector2(6, -4), str(lm[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.BONE)
	# live markers (supply drops...)
	for mk in lv.markers:
		var p := _to_map(r, mk[1])
		var col: Color = mk[2]
		draw_circle(p, 5.0, col)
		draw_arc(p, 9.0 + 5.0 * fmod(t * 1.5, 1.0), 0, TAU, 24, Color(col, 1.0 - fmod(t * 1.5, 1.0)), 2.0)
		draw_string(font, p + Vector2(12, 5), str(mk[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	# the exit, pulsing
	var ex := Vector2.ZERO
	var n := 0
	for z in lv.h:
		for x in lv.w:
			if lv.ch(x, z) == "X":
				ex += Vector2(x + 0.5, z + 0.5)
				n += 1
	if n > 0:
		var p := r.position + ex / n * cs
		var pr := 8.0 + 4.0 * sin(t * 5.0)
		draw_arc(p, pr, 0, TAU, 24, Color(0.95, 0.3, 0.2), 2.5)
		draw_string(font, p + Vector2(pr + 4, 6), "EVAC" if lv.def.get("open_world", false) else "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.4, 0.3))
	# you
	if G.alive_player():
		var pl: Player = G.player
		var p := _to_map(r, pl.global_position)
		var f := Vector2(-sin(pl.yaw), -cos(pl.yaw))
		var sd := Vector2(-f.y, f.x)
		var a := 11.0
		draw_colored_polygon(PackedVector2Array([p + f * a, p - f * a * 0.6 + sd * a * 0.6, p - f * a * 0.3, p - f * a * 0.6 - sd * a * 0.6]), Color(1.0, 0.85, 0.3))


func _gui_input(e: InputEvent) -> void:
	if t < 0.15:
		return
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		accept_event()
		if G.hud:
			G.hud.close_map()
