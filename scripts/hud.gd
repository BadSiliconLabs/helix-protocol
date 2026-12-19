class_name Hud
extends CanvasLayer
## In-game HUD: health / suit / ammo readouts, crosshair, damage direction,
## messages, chapter title, and death / completion screens.

const TEAL := Color(0.55, 0.95, 0.85)
const WARN := Color(1.0, 0.38, 0.25)

var root: Control
var hp_panel: PanelContainer
var hp_val: Label
var ar_panel: PanelContainer
var ar_val: Label
var am_panel: PanelContainer
var am_val: Label
var am_res: Label
var am_name: Label
var cross: Crosshair
var dmg_rect: ColorRect
var white_rect: ColorRect
var title: Label
var sub: Label
var title_t := 0.0
var msg: Label
var msg_t := 0.0
var touch: TouchControls
var overlay: Control
var hits: Array = []
var gr_val: Label
var fps_label: Label
var hm_t := 0.0
var hm_kill := false
var hm_head := false
var heart_t := 0.0
# sandbox spawn menu
const SPAWN_ITEMS := [["WARDEN", "warden"], ["HUSK", "husk"], ["CRATE", "crate"], ["BARREL", "barrel"],
	["SAWBLADE", "saw"], ["CARDBOARD", "cardboard"], ["CABINET", "cabinet"], ["DESK", "desk"],
	["CHAIR", "chair"], ["PIPE", "pipe"], ["CINDER BLOCK", "block"], ["PAINT CAN", "can"],
	["MEDKIT", "health"], ["SUIT CELL", "armor"], ["AMMO", "ammo"], ["GRENADES", "grenade"]]
var spawn_panel: Control
var spawn_at := Vector3.ZERO
var spawn_yaw := 0.0
var spawn_n := 0
# the Helix + inventory
var gene_panel: PanelContainer
var gene_val: Label
var inv_label: RichTextLabel
var prompt: Label
var slow_rect: ColorRect
var helix_panel: Control
var helix_station = null


class Crosshair extends Control:
	var hud: Hud

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.6, 1.0, 0.9, 0.85)
		draw_circle(c, 1.6, col)
		for o in [Vector2(11, 0), Vector2(-11, 0), Vector2(0, 11), Vector2(0, -11)]:
			draw_rect(Rect2(c + (o as Vector2) - Vector2(1, 1), Vector2(2, 2)), col)
		for h in hud.hits:
			var a: float = h[0]
			var t: float = h[1]
			draw_arc(c, 120.0, a - 0.35, a + 0.35, 16, Color(1, 0.15, 0.1, clampf(t, 0.0, 1.0)), 9.0)
		var pl = G.player
		if pl != null and is_instance_valid(pl) and pl.lance_armed:
			var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
			draw_arc(c, 18.0, 0, TAU, 32, Color(0.55, 1.0, 0.9, pulse), 3.0)
			draw_arc(c, 26.0, -0.5, 0.5, 12, Color(0.55, 1.0, 0.9, pulse), 2.0)
			draw_arc(c, 26.0, PI - 0.5, PI + 0.5, 12, Color(0.55, 1.0, 0.9, pulse), 2.0)
		# Echo Sense: mark every enemy nearby, through walls
		if pl != null and is_instance_valid(pl) and pl.alive and pl.has_mut("echo"):
			var cam: Camera3D = pl.cam
			for e in G.enemies:
				if not is_instance_valid(e) or not e.alive:
					continue
				var wp: Vector3 = e.global_position + Vector3(0, 1.1, 0)
				var dd := wp.distance_to(cam.global_position)
				if dd > 32.0 or cam.is_position_behind(wp):
					continue
				var sp := cam.unproject_position(wp)
				var a := clampf(1.2 - dd / 32.0, 0.25, 1.0)
				var ecol := Color(1.0, 0.55, 0.2, a)
				var er := 7.0
				draw_polyline(PackedVector2Array([sp + Vector2(0, -er), sp + Vector2(er, 0), sp + Vector2(0, er), sp + Vector2(-er, 0), sp + Vector2(0, -er)]), ecol, 2.0)
		# tether: brackets when something grabbable is under the crosshair
		if pl != null and is_instance_valid(pl) and (pl.tether_hint or pl.held_body != null):
			var bc := Color(0.45, 1.0, 0.9, 0.9)
			var bs := 26.0 if pl.held_body != null else 20.0
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := c + Vector2(sx, sy) * bs
					draw_line(corner, corner - Vector2(sx * 8.0, 0), bc, 2.0)
					draw_line(corner, corner - Vector2(0, sy * 8.0), bc, 2.0)
		# hit marker
		if hud.hm_t > 0.0:
			var k := clampf(hud.hm_t / 0.18, 0.0, 1.0)
			var hc := Color(1.0, 0.25, 0.2, k) if hud.hm_kill else Color(1, 1, 1, k)
			var r0 := 9.0
			var r1 := 22.0 if hud.hm_head or hud.hm_kill else 17.0
			var wdt := 4.0 if hud.hm_kill else 3.0
			for dv in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var dd: Vector2 = (dv as Vector2).normalized()
				draw_line(c + dd * (r0 - 1.5), c + dd * (r1 + 1.5), Color(0, 0, 0, 0.6 * k), wdt + 3.0)
				draw_line(c + dd * r0, c + dd * r1, hc, wdt)


static func style_button(b: Button, fsize := 30) -> void:
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color(0.75, 0.88, 0.84))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", TEAL)
	b.custom_minimum_size = Vector2(260, fsize + 22)


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	dmg_rect = ColorRect.new()
	dmg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dmg_rect.color = Color(0.7, 0.0, 0.0, 0.0)
	dmg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dmg_rect)
	white_rect = ColorRect.new()
	white_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white_rect.color = Color(1, 0.9, 0.7, 0.0)
	white_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(white_rect)

	cross = Crosshair.new()
	cross.hud = self
	cross.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)

	var r := _panel("HEALTH")
	hp_panel = r[0]
	hp_val = r[1]
	r = _panel("SUIT")
	ar_panel = r[0]
	ar_val = r[1]
	r = _panel("")
	am_panel = r[0]
	am_val = r[1]
	var hb: HBoxContainer = am_panel.get_child(0)
	am_name = hb.get_child(0)
	am_res = _label(22, TEAL)
	hb.add_child(am_res)
	gr_val = _label(15, TEAL)
	gr_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(gr_val)
	fps_label = _label(16, Color(0.8, 0.9, 0.85))
	root.add_child(fps_label)
	r = _panel("HELIX")
	gene_panel = r[0]
	gene_val = r[1]
	gene_val.add_theme_color_override("font_color", Color(0.55, 1.0, 0.75))
	inv_label = RichTextLabel.new()
	inv_label.bbcode_enabled = true
	inv_label.fit_content = true
	inv_label.scroll_active = false
	inv_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	inv_label.custom_minimum_size = Vector2(420, 0)
	inv_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_label.add_theme_font_size_override("normal_font_size", 17)
	root.add_child(inv_label)
	prompt = _label(24, Color(0.9, 1.0, 0.95))
	root.add_child(prompt)
	slow_rect = ColorRect.new()
	slow_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slow_rect.color = Color(0.2, 0.9, 0.8, 0.0)
	slow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(slow_rect)
	root.move_child(slow_rect, 0)

	title = _label(54, Color(0.85, 0.92, 0.9))
	sub = _label(24, TEAL)
	msg = _label(22, TEAL)
	for l in [title, sub, msg]:
		l.modulate.a = 0.0
		root.add_child(l)

	if G.touch_mode:
		touch = TouchControls.new()
		root.add_child(touch)
	if G.main and G.main.level_def.sandbox:
		_build_spawn_menu()


func _label(fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _panel(caption: String) -> Array:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.03, 0.04, 0.5)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(hb)
	var t := _label(15, TEAL)
	t.text = caption
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var v := _label(44, TEAL)
	hb.add_child(t)
	hb.add_child(v)
	root.add_child(pc)
	return [pc, v]


# ------------------------------------------------------------- events ----

func damage(from: Vector3, amount: float) -> void:
	dmg_rect.color.a = minf(0.55, dmg_rect.color.a + 0.12 + amount * 0.02)
	if G.alive_player() or G.player != null:
		var p: Player = G.player
		var local := p.global_transform.basis.inverse() * (from - p.global_position)
		hits.append([atan2(local.z, local.x), 1.0])


# --------------------------------------------------------- spawn menu ----

func _build_spawn_menu() -> void:
	spawn_panel = Control.new()
	spawn_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spawn_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	spawn_panel.visible = false
	root.add_child(spawn_panel)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.03, 0.04, 0.82)
	spawn_panel.add_child(bg)
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(50, 24)
	vb.add_theme_constant_override("separation", 6)
	spawn_panel.add_child(vb)
	var t := _label(34, Color(0.9, 0.95, 0.93))
	t.text = "SPAWN  -  tap to place where you're aiming"
	vb.add_child(t)
	var grid := GridContainer.new()
	grid.name = "grid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for it in SPAWN_ITEMS:
		var b := _spawn_button(it[0])
		var kind: String = it[1]
		b.pressed.connect(func(): spawn(kind))
		grid.add_child(b)
	var tg := GridContainer.new()
	tg.columns = 3
	tg.add_theme_constant_override("h_separation", 24)
	vb.add_child(tg)
	for opt in [["GOD MODE", "god"], ["INFINITE AMMO", "inf_ammo"], ["ENEMY AI OFF", "ai_off"]]:
		var c := CheckButton.new()
		c.text = opt[0]
		c.name = "toggle_" + str(opt[1])
		c.focus_mode = Control.FOCUS_NONE
		c.button_pressed = bool(G.get(opt[1]))
		c.add_theme_font_size_override("font_size", 20)
		c.add_theme_color_override("font_color", Color(0.75, 0.88, 0.84))
		c.add_theme_color_override("font_pressed_color", TEAL)
		c.add_theme_color_override("font_hover_pressed_color", TEAL)
		var key: String = opt[1]
		c.toggled.connect(func(on: bool): G.set(key, on))
		tg.add_child(c)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	for act in [["GIVE ALL WEAPONS", func():
			if G.alive_player():
				G.player.give_all()
				message("ALL WEAPONS")],
			["CLEAR ALL", func():
				G.main.clear_all()
				message("CLEARED")],
			["CLOSE", func(): toggle_spawn_menu()]]:
		var b := _spawn_button(act[0])
		b.pressed.connect(act[1])
		row.add_child(b)


func _spawn_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(250, 52)
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.12, 0.13, 0.9)
	sb.border_color = Color(0.35, 0.7, 0.62)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	var sh := sb.duplicate() as StyleBoxFlat
	sh.bg_color = Color(0.12, 0.26, 0.26, 0.95)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_color_override("font_color", Color(0.8, 0.95, 0.9))
	return b


func spawn_menu_open() -> bool:
	return spawn_panel != null and spawn_panel.visible


func toggle_spawn_menu() -> void:
	if spawn_panel == null or not G.alive_player():
		return
	var open := not spawn_panel.visible
	if open:
		# remember where the player is aiming: things spawn there
		var p: Player = G.player
		var o := p.cam.global_position
		var fwd := -p.cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(o, o + fwd * 25.0, G.L_WORLD | G.L_PROP | G.L_DEBRIS)
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		spawn_at = (r.position as Vector3) - fwd * 0.7 if not r.is_empty() else o + fwd * 8.0
		var flat := Vector3(spawn_at.x - p.global_position.x, 0, spawn_at.z - p.global_position.z)
		if flat.length() < 1.5:
			spawn_at = p.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 1.5
		spawn_yaw = atan2(fwd.x, fwd.z)
		spawn_n = 0
	spawn_panel.visible = open
	get_tree().paused = open
	if touch:
		touch.release_all()
		touch.visible = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Spawn one thing at the aim point; repeated spawns spiral outwards a bit.
func spawn(kind: String) -> void:
	var a := spawn_n * 2.4
	var off := Vector3(cos(a), 0, sin(a)) * minf(0.45 * spawn_n, 2.5)
	spawn_n += 1
	G.main.spawn_thing(kind, spawn_at + off, spawn_yaw)
	message("SPAWNED " + kind.to_upper())


# ----------------------------------------------------------- inventory ----

var inv_panel: Control = null


func inventory_open() -> bool:
	return inv_panel != null and is_instance_valid(inv_panel)


func toggle_inventory() -> void:
	if inventory_open():
		close_inventory()
	elif G.alive_player() and not helix_open() and not spawn_menu_open():
		get_tree().paused = true
		if touch:
			touch.release_all()
			touch.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_build_inventory()


func close_inventory() -> void:
	if inventory_open():
		inv_panel.queue_free()
	inv_panel = null
	get_tree().paused = false
	if touch:
		touch.visible = true
	if not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_inventory() -> void:
	if inventory_open():
		inv_panel.queue_free()
	var p: Player = G.player
	var vs := root.get_viewport_rect().size
	inv_panel = Control.new()
	inv_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inv_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(inv_panel)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.03, 0.05, 0.9)
	inv_panel.add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 16)
	scroll.size = Vector2(vs.x - 80, vs.y - 32)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_panel.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.custom_minimum_size = Vector2(vs.x - 100, 0)
	vb.add_theme_constant_override("separation", 8)
	scroll.add_child(vb)
	var t := _label(32, Color(0.85, 0.97, 0.93))
	t.text = "INVENTORY   %d / %d   -   tap a slot to use it" % [p.inv.size(), p.slots]
	vb.add_child(t)
	var grid := GridContainer.new()
	grid.name = "slots"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var cw := (vs.x - 100 - 30) / 4.0 - 2.0
	for i in p.slots:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		grid.add_child(cell)
		var b := _spawn_button("")
		b.name = "slot_%d" % i
		b.custom_minimum_size = Vector2(cw, 70)
		cell.add_child(b)
		if i < p.inv.size():
			var e: String = p.inv[i]
			var active: bool = i == p.item_out or (p.item_out < 0 and e == p.cur)
			b.text = "%s\n%s" % [p.slot_name(e), ("OBJECT" if p.is_obj(e) else "WEAPON") + ("  (IN HAND)" if active else "")]
			if active:
				b.add_theme_color_override("font_color", Color(0.6, 1.0, 0.85))
			var idx := i
			b.pressed.connect(func():
				p.equip_slot(idx)
				close_inventory())
			var d := Button.new()
			d.name = "drop_%d" % i
			d.text = "DROP"
			Hud.style_button(d, 16)
			d.custom_minimum_size = Vector2(cw, 30)
			d.alignment = HORIZONTAL_ALIGNMENT_CENTER
			d.pressed.connect(func():
				p.drop_slot(idx)
				_build_inventory())
			cell.add_child(d)
		else:
			b.text = "EMPTY"
			b.disabled = true
			var pad := Control.new()
			pad.custom_minimum_size = Vector2(cw, 30)
			cell.add_child(pad)
	var hint := _label(16, Color(0.6, 0.8, 0.75))
	hint.text = "Small objects (paint cans, cinder blocks, pipes, boxes, sawblades): tap PICK UP to carry one, then STORE to keep it.\nFIRE sets it down. Launching it needs the Kinetic Tether or the Kinetic Graft mutation. Heavy objects need the tether."
	vb.add_child(hint)
	var gt := _label(26, Color(0.75, 0.6, 1.0))
	gt.text = "GENOME   (%d gene samples)" % p.genes
	vb.add_child(gt)
	if p.mutations.is_empty():
		var none := _label(17, Color(0.6, 0.75, 0.7))
		none.text = "Unmodified. Collect gene samples and visit a Helix Sequencer."
		vb.add_child(none)
	for id in p.mutations:
		var d: Dictionary = Mutations.DEFS[id]
		var ml := _label(17, Color(0.8, 0.95, 0.9))
		var tag := "[%s]  " % d.button if d.active else ""
		ml.text = "%s%s%s  -  %s" % [tag, d.name, (" x%d" % p.mutations[id]) if int(p.mutations[id]) > 1 else "", d.desc]
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD
		ml.custom_minimum_size = Vector2(vs.x - 110, 0)
		vb.add_child(ml)
	var close := _spawn_button("CLOSE")
	close.pressed.connect(close_inventory)
	vb.add_child(close)


# ------------------------------------------------------- helix sequencer ----

func helix_open() -> bool:
	return helix_panel != null and is_instance_valid(helix_panel)


func open_helix(station) -> void:
	if helix_open() or not G.alive_player():
		return
	helix_station = station
	get_tree().paused = true
	if touch:
		touch.release_all()
		touch.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	G.sfx.play("tether_grab", null, -4.0, 0.0)
	_build_helix()


func close_helix() -> void:
	if helix_open():
		helix_panel.queue_free()
	helix_panel = null
	helix_station = null
	get_tree().paused = false
	if touch:
		touch.visible = true
	if not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_helix() -> void:
	if helix_open():
		helix_panel.queue_free()
	var p: Player = G.player
	var st = helix_station
	helix_panel = Control.new()
	helix_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	helix_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(helix_panel)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.05, 0.05, 0.88)
	helix_panel.add_child(bg)
	var vs := root.get_viewport_rect().size
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(40, 18)
	vb.custom_minimum_size = Vector2(vs.x - 80, 0)
	vb.add_theme_constant_override("separation", 8)
	helix_panel.add_child(vb)
	var t := _label(34, Color(0.75, 1.0, 0.9))
	t.text = "HELIX SEQUENCER"
	vb.add_child(t)
	var price: int = st.price(p.mutation_count())
	var info := _label(19, Color(0.75, 0.9, 0.85))
	info.text = "Gene samples: %d      Next edit costs: %s" % [p.genes, "FREE" if price == 0 else str(price)]
	vb.add_child(info)
	var owned := []
	for id in p.mutations:
		var nm: String = Mutations.DEFS[id].name
		owned.append(nm + (" x%d" % p.mutations[id] if int(p.mutations[id]) > 1 else ""))
	var ol := _label(16, Color(0.55, 0.8, 0.72))
	ol.text = "Your genome: " + (", ".join(owned) if not owned.is_empty() else "unmodified")
	ol.autowrap_mode = TextServer.AUTOWRAP_WORD
	ol.custom_minimum_size = Vector2(vs.x - 80, 0)
	vb.add_child(ol)
	var offers: Array = st.get_offers(p.mutations)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(vs.x - 80, vs.y - 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "offers"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	var card_w := (vs.x - 80 - 24) / 3.0 - 4.0
	if offers.is_empty():
		var none := _label(20, TEAL)
		none.text = "Nothing left to sequence here."
		grid.add_child(none)
	for id in offers:
		var d: Dictionary = Mutations.DEFS[id]
		var b := Button.new()
		b.name = "buy_" + str(id)
		var tag := "ACTIVE [%s]" % d.button if d.active else "PASSIVE"
		b.text = "%s\n%s\n\n%s" % [d.name, tag, d.desc]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(card_w, 150)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.14, 0.13, 0.95)
		sb.border_color = Color(0.55, 0.45, 0.95) if d.active else Color(0.35, 0.75, 0.65)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override("normal", sb)
		var sh := sb.duplicate() as StyleBoxFlat
		sh.bg_color = Color(0.1, 0.25, 0.24, 0.95)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sh)
		b.add_theme_stylebox_override("disabled", sb)
		b.add_theme_color_override("font_color", Color(0.85, 1.0, 0.95))
		b.add_theme_color_override("font_disabled_color", Color(0.4, 0.5, 0.48))
		b.disabled = p.genes < price
		var mid: String = id
		b.pressed.connect(func(): buy_mutation(mid))
		grid.add_child(b)
	var close := _spawn_button("CLOSE")
	close.pressed.connect(close_helix)
	vb.add_child(close)


func buy_mutation(id: String) -> bool:
	var p: Player = G.player
	if p == null or helix_station == null:
		return false
	var price: int = helix_station.price(p.mutation_count())
	if p.genes < price or not Mutations.available(p.mutations).has(id):
		return false
	p.genes -= price
	p.apply_mutation(id)
	_build_helix()
	if touch:
		touch.queue_redraw()
	return true


func hitmarker(kill: bool, head: bool) -> void:
	hm_t = 0.22 if kill else 0.14
	hm_kill = kill
	hm_head = head


func close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null
	if touch:
		touch.release_all()
		touch.visible = true


func flash_white(a: float) -> void:
	white_rect.color.a = maxf(white_rect.color.a, a)


func message(text: String) -> void:
	msg.text = text
	msg_t = 2.5


func chapter(t1: String, t2: String) -> void:
	title.text = t1
	sub.text = t2
	title_t = 6.0


# --------------------------------------------------------------- frame ----

func _process(dt: float) -> void:
	var vs := root.get_viewport_rect().size
	var p: Player = G.player if G.player != null and is_instance_valid(G.player) else null
	if p:
		hp_val.text = str(int(ceilf(p.health)))
		hp_val.add_theme_color_override("font_color", WARN if p.health < 25.0 else TEAL)
		ar_val.text = str(int(p.armor))
		var w: Dictionary = p.weapons[p.cur]
		am_val.text = "--" if p.cur == "tether" else str(w.mag)
		am_res.text = "" if p.cur == "tether" else str(w.reserve)
		if p.hand_carry:
			am_val.text = "--"
			am_res.text = "FIRE: LAUNCH" if p.can_launch() else "FIRE: SET DOWN"
		am_name.text = Player.WDEF[p.cur].name
		if p.hand_carry and is_instance_valid(p.held_body):
			var hb = p.held_body
			am_name.text = "BODY" if hb is RagdollPart else ("GRENADE" if hb is Grenade else str(Player.STORABLE.get(hb.kind, str(hb.kind).to_upper())))
		am_val.add_theme_color_override("font_color", WARN if int(w.mag) == 0 and p.cur != "tether" else TEAL)
		gr_val.text = "  NADES %d" % p.grenades
		gene_val.text = str(p.genes)
		var parts := []
		for i in p.slots:
			if i < p.inv.size():
				var k: String = p.inv[i]
				var nm: String = p.slot_name(k)
				var active: bool = i == p.item_out or (p.item_out < 0 and k == p.cur)
				var col := "#c6a8ff" if p.is_obj(k) else "#6f9a90"
				parts.append(("[color=#9ff5dd][b] %s [/b][/color]" % nm) if active else ("[color=%s] %s [/color]" % [col, nm]))
			else:
				parts.append("[color=#3d5752] --- [/color]")
		inv_label.text = "[center]" + " | ".join(parts) + "[/center]"
		# context prompt (desktop shows the key; touch shows a USE button)
		# (the target can be destroyed between the physics step and this frame)
		prompt.visible = p.alive and p.context != "" and is_instance_valid(p.context_target) and not G.touch_mode and overlay == null
		if prompt.visible:
			match p.context:
				"helix":
					prompt.text = "[E]  SEQUENCE DNA"
				"swap":
					prompt.text = "[E]  SWAP FOR " + str(Player.WDEF[p.context_target.kind].name)
				"store":
					prompt.text = "[E]  STORE " + str(Player.STORABLE.get(p.context_target.kind, ""))
				"pickup":
					prompt.text = "[E]  PICK UP " + str(Player.STORABLE.get(p.context_target.kind, ""))
				"stow":
					prompt.text = "[E]  PUT AWAY"
			prompt.position = Vector2((vs.x - prompt.size.x) * 0.5, vs.y * 0.62)
		# low-health heartbeat + pulsing red edge
		if p.alive and p.health < 25.0:
			heart_t -= dt
			if heart_t <= 0.0:
				heart_t = 0.85
				G.sfx.play("heart", null, -2.0, 0.0)
			dmg_rect.color.a = maxf(dmg_rect.color.a, 0.1 + 0.08 * sin(Time.get_ticks_msec() * 0.007))
	var m := 22.0
	if G.touch_mode:
		hp_panel.position = Vector2(m, 14)
		ar_panel.position = Vector2(m + hp_panel.size.x + 10, 14)
		gene_panel.position = Vector2(ar_panel.position.x + ar_panel.size.x + 10, 14)
		inv_label.position = Vector2((vs.x - inv_label.size.x) * 0.5, 84)
		am_panel.position = Vector2(vs.x - am_panel.size.x - (360 if spawn_panel else 275), 14)
	else:
		hp_panel.position = Vector2(m, vs.y - hp_panel.size.y - m)
		ar_panel.position = Vector2(m + hp_panel.size.x + 12, vs.y - ar_panel.size.y - m)
		gene_panel.position = Vector2(ar_panel.position.x + ar_panel.size.x + 12, vs.y - gene_panel.size.y - m)
		inv_label.position = Vector2((vs.x - inv_label.size.x) * 0.5, vs.y - 44)
		am_panel.position = Vector2(vs.x - am_panel.size.x - m, vs.y - am_panel.size.y - m)

	hm_t = maxf(0.0, hm_t - dt)
	slow_rect.color.a = 0.16 if Engine.time_scale < 1.0 else 0.0
	fps_label.visible = bool(G.settings.fps)
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		fps_label.position = Vector2((vs.x - fps_label.size.x) * 0.5, 8)
	dmg_rect.color.a = move_toward(dmg_rect.color.a, 0.0, dt * 0.9)
	white_rect.color.a = move_toward(white_rect.color.a, 0.0, dt * 1.6)
	for h in hits:
		h[1] = float(h[1]) - dt * 0.9
	hits = hits.filter(func(h): return float(h[1]) > 0.0)
	cross.visible = p != null and p.alive and overlay == null and not spawn_menu_open() and not helix_open() and not inventory_open()
	cross.queue_redraw()

	if overlay and is_instance_valid(overlay) and overlay.has_node("box"):
		var ob: Control = overlay.get_node("box")
		ob.position.y = clampf(vs.y * 0.16, 10.0, maxf(10.0, vs.y - ob.size.y - 16.0))
	title_t = maxf(0.0, title_t - dt)
	var ta := clampf(minf(title_t, 6.0 - title_t) / 1.2, 0.0, 1.0)
	title.modulate.a = ta
	sub.modulate.a = ta
	var ty := vs.y * (0.2 if G.touch_mode else 0.62)
	title.position = Vector2(70, ty)
	sub.position = Vector2(74, ty + 66)
	msg_t = maxf(0.0, msg_t - dt)
	msg.modulate.a = clampf(msg_t, 0.0, 1.0)
	# above the touch context button (SEQUENCE / PICK UP / ...)
	msg.position = Vector2((vs.x - msg.size.x) * 0.5, vs.y * (0.6 if G.touch_mode else 0.7))


# ------------------------------------------------------------- screens ----

func _screen(head: String, body: String, tint: Color, buttons: Array) -> void:
	if overlay:
		overlay.queue_free()
	if touch:
		touch.release_all()
		touch.visible = false
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = tint
	overlay.add_child(bg)
	# top-left anchored (a centre anchor plus an offset pushed the buttons
	# off the bottom of tall-aspect phone screens); _process keeps it on screen
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(80, root.get_viewport_rect().size.y * 0.16)
	vb.add_theme_constant_override("separation", 8)
	overlay.add_child(vb)
	var h := _label(52, Color(0.9, 0.95, 0.93))
	h.text = head
	vb.add_child(h)
	var b := _label(22, TEAL)
	b.text = body
	vb.add_child(b)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vb.add_child(spacer)
	for bt in buttons:
		var btn := Button.new()
		btn.text = bt[0]
		style_button(btn, 30)
		btn.pressed.connect(bt[1])
		vb.add_child(btn)


func show_death() -> void:
	_screen("YOU HAVE DIED", "Subject vitals lost.", Color(0.25, 0.0, 0.0, 0.55), [
		["RESPAWN AT CHECKPOINT", func(): G.main.respawn()],
		["RESTART LEVEL", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])


func show_complete(kills: int, total: int, secs: float, deaths: int, muts := 0) -> void:
	var mins := int(secs) / 60
	var s := int(secs) % 60
	var body := "Hostiles neutralised: %d / %d\nTime: %d:%02d\nDeaths: %d\nMutations: %d\n\nEvac lift engaged. To be continued..." % [kills, total, mins, s, deaths, muts]
	_screen("SECTOR CLEARED", body, Color(0.0, 0.08, 0.08, 0.7), [
		["PLAY AGAIN", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])
