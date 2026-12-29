class_name Hud
extends CanvasLayer
## "Helix OS": the overlay your gene implant projects onto your vision.
## Pixel panels drawn by one painter (vitals with a live ECG, weapon readout,
## inventory strip, crosshair, messages, boot sequence, damage glitches),
## plus full-screen pages (death, completion, spawn menu, Helix Sequencer,
## inventory) built from the Ui kit.

const TEAL := Ui.TEAL
const WARN := Ui.RED

var root: Control
var painter: Painter
var touch: TouchControls
var overlay: Control = null
var hits: Array = []
var hm_t := 0.0
var hm_kill := false
var hm_head := false
var msg_text := ""
var msg_t := 0.0
var msg_age := 0.0
var title_a := ""
var title_b := ""
var title_t := 0.0
var dmg_a := 0.0
var white_a := 0.0
var glitch_t := 0.0
var boot_t := 0.0
var heart_t := 0.0
var ecg := PackedFloat32Array()
var ecg_phase := 0.0
var spawn_panel: Control = null
var spawn_at := Vector3.ZERO
var spawn_yaw := 0.0
var spawn_n := 0
var inv_panel: Control = null
var helix_panel: Control = null
var helix_station = null

const SPAWN_ITEMS := [["WARDEN", "warden"], ["HUSK", "husk"], ["BRUTE", "brute"], ["CRAWLER", "crawler"], ["OOZE", "ooze"],
	["SPITTER OOZE", "ooze_spit"], ["ARMOURED OOZE", "ooze_armor"], ["THE HUNTER", "hunter"],
	["SHIELD TROOPER", "shield"], ["MARKSMAN", "marksman"], ["CRATE", "crate"], ["BARREL", "barrel"],
	["SAWBLADE", "saw"], ["CARDBOARD", "cardboard"], ["CABINET", "cabinet"], ["DESK", "desk"],
	["CHAIR", "chair"], ["PIPE", "pipe"], ["CINDER BLOCK", "block"], ["PAINT CAN", "can"],
	["GAS CANISTER", "canister"], ["SHOCK CELL", "shockcell"], ["LONGBOW RIFLE", "rifle"],
	["MEDKIT", "health"], ["SUIT CELL", "armor"], ["AMMO", "ammo"], ["GRENADES", "grenade"],
	["P-9 PISTOL", "pistol"], ["KESTREL SMG", "smg"], ["BREACHER", "shotgun"]]
const ITEM_ICON := {"warden": "spawn", "husk": "spawn", "brute": "spawn", "crawler": "spawn", "shield": "spawn", "marksman": "spawn", "crate": "inv", "barrel": "nade", "saw": "saw",
	"cardboard": "cardboard", "cabinet": "inv", "desk": "inv", "chair": "inv", "pipe": "pipe", "block": "block", "canister": "nade", "shockcell": "inv",
	"can": "can", "health": "health", "armor": "suit", "ammo": "reload", "grenade": "nade",
	"pistol": "pistol", "smg": "smg", "shotgun": "shotgun", "rifle": "shotgun"}


class Painter extends Control:
	var hud: Hud

	func _draw() -> void:
		hud._paint(self)


## kept for older call sites (main.gd menus)
static func style_button(b: Button, fsize := 30) -> void:
	Ui.style_button(b, Ui.TEAL, Ui.SM if fsize < 30 else Ui.MD)


func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	painter = Painter.new()
	painter.hud = self
	painter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(painter)
	ecg.resize(48)
	ecg.fill(0.0)
	if G.touch_mode:
		touch = TouchControls.new()
		root.add_child(touch)


# ------------------------------------------------------------- events ----

func damage(from: Vector3, amount: float) -> void:
	dmg_a = minf(0.6, dmg_a + 0.15 + amount * 0.02)
	# only real hits glitch the overlay, and briefly
	if amount >= 15.0:
		glitch_t = maxf(glitch_t, clampf(amount * 0.006, 0.06, 0.16))
	if G.player != null and is_instance_valid(G.player):
		var p: Player = G.player
		var local := p.global_transform.basis.inverse() * (from - p.global_position)
		hits.append([atan2(local.z, local.x), 1.0])


func flash_white(a: float) -> void:
	white_a = maxf(white_a, a)


func message(text: String) -> void:
	msg_text = text
	msg_t = 2.8
	msg_age = 0.0


## Radio chatter from the enemy squad, shown as subtitles.
var subs: Array = []


func subtitle(speaker: String, text: String, col: Color, dur := 3.2) -> void:
	# long lines wrap onto a second subtitle line
	var parts: Array = []
	var rest := text
	while rest.length() > 58:
		var cut := rest.substr(0, 58).rfind(" ")
		if cut < 20:
			cut = 58
		parts.append(rest.substr(0, cut))
		rest = rest.substr(cut).strip_edges()
	parts.append(rest)
	for i in parts.size():
		subs.append([speaker if i == 0 else "", parts[i], col, dur])
	while subs.size() > 4:
		subs.pop_front()


## A data log: full-screen text page (the game pauses while you read).
func show_log(title: String, body: String) -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_screen(title, "", Color(0.0, 0.05, 0.04, 0.92), Ui.TEAL, [["CLOSE", func():
		close_overlay()
		get_tree().paused = false
		if not G.touch_mode:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED]])
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var vb: VBoxContainer = overlay.get_node("box")
	var lb: Label = vb.get_child(1)
	lb.text = body
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD
	lb.custom_minimum_size = Vector2(minf(900.0, root.get_viewport_rect().size.x - 160.0), 0)
	lb.add_theme_font_size_override("font_size", Ui.XS)
	lb.add_theme_color_override("font_color", Ui.BONE)


func clear_subtitles() -> void:
	subs.clear()


func log_open() -> bool:
	return overlay != null and get_tree().paused


func chapter(t1: String, t2: String) -> void:
	title_a = t1
	title_b = t2
	title_t = 0.0
	boot_t = 0.0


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


func _process(dt: float) -> void:
	var rdt := dt / maxf(Engine.time_scale, 0.01)
	if G.main and G.main.state == "play":
		play_t += dt
	hm_t = maxf(0.0, hm_t - rdt)
	msg_t = maxf(0.0, msg_t - rdt)
	msg_age += rdt
	title_t += rdt
	boot_t += rdt
	dmg_a = move_toward(dmg_a, 0.0, rdt * 0.9)
	white_a = move_toward(white_a, 0.0, rdt * 1.6)
	glitch_t = maxf(0.0, glitch_t - rdt)
	for h in hits:
		h[1] = float(h[1]) - rdt * 0.9
	hits = hits.filter(func(h): return float(h[1]) > 0.0)
	var p: Player = G.player if G.player != null and is_instance_valid(G.player) else null
	if p and p.alive:
		# ECG: a heartbeat blip whose rate rises as health falls
		var bpm := lerpf(150.0, 70.0, clampf(p.health / 100.0, 0.0, 1.0))
		ecg_phase += rdt * bpm / 60.0
		var ph := fmod(ecg_phase, 1.0)
		var v := 0.0
		if ph < 0.06:
			v = ph / 0.06
		elif ph < 0.12:
			v = 1.0 - (ph - 0.06) / 0.06 * 1.6
		elif ph < 0.18:
			v = -0.6 + (ph - 0.12) / 0.06 * 0.6
		ecg.remove_at(0)
		ecg.append(v)
		if p.health < 25.0:
			heart_t -= rdt
			if heart_t <= 0.0:
				heart_t = 0.85
				G.sfx.play("heart", null, -2.0, 0.0)
	painter.queue_redraw()
	# keep result-screen buttons on screen on any aspect ratio
	if overlay and is_instance_valid(overlay) and overlay.has_node("box"):
		var vs := root.get_viewport_rect().size
		var ob: Control = overlay.get_node("box")
		ob.position.y = clampf(vs.y * 0.16, 10.0, maxf(10.0, vs.y - ob.size.y - 16.0))


# ------------------------------------------------------------ painting ----

func _txt(c: CanvasItem, pos: Vector2, text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := Ui.font()
	var sh := float(maxi(1, size / 12))
	c.draw_string(f, pos + Vector2(sh, sh), text, align, width, size, Color(0, 0, 0, col.a * 0.7))
	c.draw_string(f, pos, text, align, width, size, col)


## (the pixel icons are gone: the HUD uses text, Source-style)
func _icon(_c: CanvasItem, _iname: String, _pos: Vector2, _scale: int, _col: Color) -> void:
	pass


func _bar(c: CanvasItem, pos: Vector2, segs: int, filled: float, seg_w: float, seg_h: float, col: Color) -> void:
	for i in segs:
		var r := Rect2(pos + Vector2(i * (seg_w + 3.0), 0), Vector2(seg_w, seg_h))
		var full := float(i) < filled
		c.draw_rect(r, col if full else Color(col, 0.16))
		if full:
			c.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color(1, 1, 1, 0.25))


## The in-game HUD is drawn at this scale (Options > HUD SIZE).
static func hud_scale() -> float:
	return clampf(float(G.settings.get("hud", 0.75)), 0.5, 1.0)


func _paint(c: CanvasItem) -> void:
	var sc := hud_scale()
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	var vs := (c as Control).get_rect().size / sc
	var p: Player = G.player if G.player != null and is_instance_valid(G.player) else null
	var touch_mode := G.touch_mode
	var screens_open := overlay != null or spawn_menu_open() or helix_open() or inventory_open()
	# boot-in: panels materialise after the implant "boots"
	var boot_a := clampf((boot_t - 0.5) / 0.5, 0.0, 1.0)
	var jit := Vector2.ZERO
	if glitch_t > 0.0:
		jit = Vector2(randi_range(-2, 2), randi_range(-1, 1))
	# --- full-screen tints: damage, low health vignette, flash, overclock
	if p and p.in_gel and Ooze.slow_at(p.cam.global_position) < 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.25, 0.75, 0.35, 0.35))
	if p and p.under:
		# underwater: murky green, darker at the edges, and an air gauge
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.06, 0.17, 0.15, 0.5))
		for i in 5:
			c.draw_rect(Rect2(Vector2(i * 22, i * 22), vs - Vector2(i * 44, i * 44)), Color(0.02, 0.06, 0.05, 0.22 * (1.0 - i / 5.0)), false, 22.0)
	if p and p.alive and p.air < Player.AIR_MAX - 0.05:
		var aw := 200.0
		var ax := vs.x * 0.5 - aw * 0.5
		var ay := vs.y - 120.0
		var af := clampf(p.air / Player.AIR_MAX, 0.0, 1.0)
		var acol := Ui.TEAL if af > 0.3 else Ui.RED
		_txt(c, Vector2(vs.x * 0.5, ay - 8), "AIR", Ui.SM, acol, HORIZONTAL_ALIGNMENT_CENTER, 0)
		c.draw_rect(Rect2(ax, ay, aw, 8), Color(0, 0, 0, 0.45))
		c.draw_rect(Rect2(ax, ay, aw * af, 8), acol)
	if p and p.alive and p.health < 25.0:
		dmg_a = maxf(dmg_a, 0.18 + 0.1 * sin(Time.get_ticks_msec() * 0.007))
	if dmg_a > 0.01:
		for i in 6:
			c.draw_rect(Rect2(Vector2(i * 12, i * 12), vs - Vector2(i * 24, i * 24)), Color(0.7, 0.04, 0.03, dmg_a * (1.0 - i / 6.0)), false, 12.0)
	if white_a > 0.01:
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 0.95, 0.8, white_a))
	if Engine.time_scale < 1.0:
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.45, 0.25, 0.9, 0.12))
		for i in 4:
			c.draw_rect(Rect2(Vector2(i * 10, i * 10), vs - Vector2(i * 20, i * 20)), Color(0.6, 0.4, 1.0, 0.18 * (1.0 - i / 4.0)), false, 10.0)
		var left: float = G.main.slow_real_t if G.main else 0.0
		_txt(c, Vector2(vs.x * 0.5, 150), "OVERCLOCK", Ui.SM, Ui.VIOLET, HORIZONTAL_ALIGNMENT_CENTER, 0)
		var bw := 220.0
		c.draw_rect(Rect2(vs.x * 0.5 - bw * 0.5, 160, bw, 9), Color(Ui.VIOLET, 0.2))
		c.draw_rect(Rect2(vs.x * 0.5 - bw * 0.5, 160, bw * clampf(left / Player.SLOW_SECS, 0.0, 1.0), 9), Ui.VIOLET)
	# --- glitch bands
	if glitch_t > 0.0:
		for i in randi_range(1, 2):
			var y := randf() * vs.y
			var gcol: Color = [Ui.TEAL, Ui.RED, Ui.VIOLET][randi() % 3]
			c.draw_rect(Rect2(randf_range(-30, 30), y, vs.x, randf_range(2, 5)), Color(gcol, 0.12))
	if p == null:
		return
	if get_tree().paused and overlay == null:
		return
	if p.scope_k > 0.55:
		_paint_scope(c, vs, p.scope_k)
	elif not screens_open:
		_paint_crosshair(c, vs, p)
	if boot_t < 3.0:
		_paint_boot(c, vs, p)
	if boot_a <= 0.0:
		return
	# --- vitals (Source style: label + big number in rounded dark panels)
	var vit := Rect2(Vector2(16, 12) + jit, Vector2(332, 96))
	if not touch_mode:
		vit.position = Vector2(16, vs.y - 112) + jit
	var hp := p.health
	var hp_col := Ui.TEAL if hp >= 25.0 else Ui.RED
	if hp < 25.0 and int(Time.get_ticks_msec() / 250) % 2 == 0:
		hp_col = Color(hp_col, 0.6)
	var hr := Rect2(vit.position, Vector2(222, 84))
	c.draw_style_box(Ui.panel(0.5 if hp < 25.0 else 0.38), hr)
	if hp < 25.0:
		c.draw_style_box(Ui.frame(Ui.RED, Color(0.5, 0.05, 0.02, 0.35), 0.0, false, 0), hr)
	_txt(c, hr.position + Vector2(14, 72), "HEALTH", Ui.XS, Color(hp_col, 0.85))
	_txt(c, hr.position + Vector2(86, 68), str(int(ceilf(hp))), Ui.XL, hp_col, HORIZONTAL_ALIGNMENT_RIGHT, 124)
	var ar := Rect2(vit.position + Vector2(230, 0), Vector2(186, 84))
	c.draw_style_box(Ui.panel(), ar)
	_txt(c, ar.position + Vector2(14, 72), "SUIT", Ui.XS, Color(Ui.TEAL, 0.85))
	_txt(c, ar.position + Vector2(54, 68), str(int(p.armor)), Ui.XL, Ui.TEAL if p.armor > 0 else Color(Ui.TEAL, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 122)
	# helix gene counter
	var hx := Rect2(Vector2(ar.end.x + 8, vit.position.y), Vector2(110, 84))
	c.draw_style_box(Ui.panel(), hx)
	_txt(c, hx.position + Vector2(12, 72), "GENES", Ui.XS, Color(Ui.VIOLET, 0.85))
	_txt(c, hx.position + Vector2(10, 50), str(p.genes), Ui.LG, Ui.VIOLET, HORIZONTAL_ALIGNMENT_RIGHT, 88)
	# --- weapon readout (bottom right): name, magazine, reserve, grenades
	var right_gap := 16.0
	if touch_mode:
		var sandbox: bool = G.main != null and G.main.level_def.get("sandbox", false)
		right_gap = (260.0 + (85.0 if sandbox else 0.0)) / sc
	var wr := Rect2(Vector2(vs.x - right_gap - 340, vit.position.y), Vector2(340, 84))
	var w: Dictionary = p.weapons[p.cur]
	var wname: String = Player.WDEF[p.cur].name
	var no_ammo: bool = int(Player.WDEF[p.cur].mag) < 0
	var big := "" if no_ammo else str(w.mag)
	var small := "" if no_ammo else str(w.reserve)
	var hint := ""
	var big_col := Ui.RED if (int(w.mag) == 0 and not no_ammo) else Ui.TEAL
	if p.cur == "tether":
		hint = "FIRE: PUNT   GRAB: PULL"
	elif p.cur == "cutter":
		hint = "HOLD FIRE: CUT"
	elif p.cur == "detonator":
		big = str(p.marked_count())
		small = "ARMED"
		hint = "GRAB: ARM / DISARM   FIRE: DETONATE"
		big_col = Ui.RED if p.marked_count() > 0 else Color(Ui.TEAL, 0.5)
	if p.held_body != null and is_instance_valid(p.held_body) and (p.hand_carry or p.cur == "tether"):
		var hb = p.held_body
		wname = p.item_name(hb) + ("" if p.hand_carry else "   ORBIT %d/%d" % [p.held_count(), p.orbit_cap])
		big = ""
		small = ""
		hint = "FIRE: SET DOWN" if p.hand_carry else ("HOLD FIRE: CHARGE" if p.has_mut("overcharge") else "FIRE: LAUNCH")
	c.draw_style_box(Ui.panel(), wr)
	_txt(c, wr.position + Vector2(14, 24), wname, Ui.XS, Color(Ui.TEAL, 0.85))
	if big != "":
		_txt(c, wr.position + Vector2(14, 72), "AMMO" if small != "ARMED" else "ARMED", Ui.XS, Color(Ui.TEAL, 0.85))
		_txt(c, wr.position + Vector2(70, 72), big, Ui.XL, big_col, HORIZONTAL_ALIGNMENT_RIGHT, 110)
		if small != "ARMED":
			_txt(c, wr.position + Vector2(190, 72), small, Ui.MD, Color(Ui.TEAL, 0.8))
	else:
		_txt(c, wr.position + Vector2(14, 64), hint, Ui.XS, Color(Ui.BONE, 0.8))
	# grenades: their own little panel, like the secondary ammo counter
	var gr := Rect2(Vector2(wr.end.x - 132, wr.position.y - 50), Vector2(132, 42))
	c.draw_style_box(Ui.panel(), gr)
	_txt(c, gr.position + Vector2(12, 28), "GRENADES", Ui.XS, Color(Ui.AMBER, 0.85))
	_txt(c, gr.position + Vector2(84, 31), str(p.grenades), Ui.SM, Ui.AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 36)
	# --- active abilities (keyboard play: touch screens have buttons for them)
	if not touch_mode:
		_paint_abilities(c, p, Rect2(wr.position - Vector2(0, 52), wr.size))
	# --- weapon slots (Source-style selector strip) + the tether's orbit
	var slot_w := 92.0
	var owned := p.owned_weapons()
	var n_orb := p.orbit_cap if p.tether_owned() else 0
	var n_slots := clampi(owned.size(), 2, 4)
	var strip_w := n_slots * (slot_w + 6.0) + (n_orb * 58.0 + 14.0 if n_orb > 0 else 0.0)
	var sp := Vector2(floorf((vs.x - strip_w) * 0.5), (vit.end.y + 10.0) if touch_mode else (vs.y - 54.0))
	for i in n_slots:
		var k: String = owned[i] if i < owned.size() else ""
		var r := Rect2(sp + Vector2(i * (slot_w + 6.0), 0), Vector2(slot_w, 38))
		var has: bool = k != ""
		var active := has and k == p.cur and not p.hand_carry
		c.draw_style_box(Ui.frame(Ui.TEAL, Color(0.45, 0.36, 0.1, 0.55) if active else Color(0, 0, 0, 0.6 if has else 0.3), 0.0, false, 0), r)
		_txt(c, r.position + Vector2(8, 16), str(i + 1), 13, Color(Ui.TEAL, 0.7))
		if has:
			_txt(c, r.position + Vector2(0, 30), str(Player.SHORT.get(k, k)), Ui.XS, Color(Ui.TEAL if active else Ui.BONE, 1.0 if active else 0.6), HORIZONTAL_ALIGNMENT_CENTER, slot_w)
	if n_orb > 0:
		var ox := sp.x + n_slots * (slot_w + 6.0) + 8.0
		var things: Array = []
		if p.held_body and not p.hand_carry:
			things.append(p.held_body)
		things.append_array(p.orbit)
		for i in n_orb:
			var r := Rect2(Vector2(ox + i * 58.0, sp.y + 2), Vector2(52, 34))
			var b = things[i] if i < things.size() else null
			var front: bool = b != null and b == p.held_body
			c.draw_style_box(Ui.frame(Ui.VIOLET, Color(0.3, 0.2, 0.45, 0.55) if front else Color(0, 0, 0, 0.55 if b else 0.25), 0.0, false, 0), r)
			if b and is_instance_valid(b):
				var nm := p.item_name(b)
				_txt(c, r.position + Vector2(0, 23), nm.substr(0, 5), 12, Color(Ui.VIOLET, 1.0 if front else 0.65), HORIZONTAL_ALIGNMENT_CENTER, 52)
	# --- prompts and messages
	if not touch_mode and p.context != "" and is_instance_valid(p.context_target) and overlay == null:
		var ptxt := "[E]  "
		match p.context:
			"helix":
				ptxt += "SEQUENCE DNA"
			"orbit":
				ptxt += "PULL INTO ORBIT: " + p.item_name(p.context_target)
			"swap":
				ptxt += "SWAP %s FOR %s" % [Player.WDEF[p.secondary].name if p.secondary != "" else "-", Player.WDEF[p.context_target.kind].name]
			"pickup":
				ptxt += "PICK UP " + p.item_name(p.context_target)
			"putdown":
				ptxt += "PUT DOWN"
			"interact":
				ptxt += p.context_target.interact_label()
		var tw := ptxt.length() * 18.0 + 40.0
		var pr := Rect2(Vector2(floorf((vs.x - tw) * 0.5), floorf(vs.y * 0.62)), Vector2(tw, 44))
		c.draw_style_box(Ui.panel(0.42), pr)
		_txt(c, pr.position + Vector2(20, 32), ptxt, Ui.SM, Ui.BONE)
	if msg_t > 0.0 and msg_text != "":
		var shown := mini(msg_text.length(), int(msg_age * 60.0))
		var mt := msg_text.substr(0, shown) + ("_" if shown < msg_text.length() else "")
		var ma := clampf(msg_t, 0.0, 1.0)
		# long messages use the small font so they fit on a phone
		var msz := Ui.SM if msg_text.length() <= 44 else Ui.XS
		var mw := msg_text.length() * (18.0 if msz == Ui.SM else 12.0) + 40.0
		var mr := Rect2(Vector2(floorf((vs.x - mw) * 0.5), floorf(vs.y * (0.56 if touch_mode else 0.7))), Vector2(mw, 42))
		c.draw_style_box(Ui.panel(0.4 * ma), mr)
		_txt(c, mr.position + Vector2(20, 31 if msz == Ui.SM else 27), mt, msz, Color(Ui.TEAL, ma))
	# --- chapter title (typed in, holds, fades)
	if title_a != "" and title_t < 6.5 and not screens_open:
		var ta := clampf(6.5 - title_t, 0.0, 1.0)
		var n1 := mini(title_a.length(), int(maxf(0.0, title_t - 0.6) * 18.0))
		var n2 := mini(title_b.length(), int(maxf(0.0, title_t - 1.4) * 40.0))
		var ty := floorf(vs.y * (0.36 if touch_mode else 0.6))
		var shown_a := title_a.substr(0, n1)
		if n1 < title_a.length() and n1 > 0:
			shown_a += "#"
		# centred on touch screens so it clears the left FIRE button
		var tx := 0.0 if touch_mode else 64.0
		var tal := HORIZONTAL_ALIGNMENT_CENTER if touch_mode else HORIZONTAL_ALIGNMENT_LEFT
		var tw := vs.x if touch_mode else -1.0
		_txt(c, Vector2(tx, ty), shown_a, Ui.XL, Color(Ui.BONE, ta), tal, tw)
		_txt(c, Vector2(tx + (0.0 if touch_mode else 4.0), ty + 44), title_b.substr(0, n2), Ui.SM, Color(Ui.TEAL, ta), tal, tw)
	# --- enemy radio subtitles
	var sy := vs.y - (170.0 if touch_mode else 120.0)
	for i in range(subs.size() - 1, -1, -1):
		var sb: Array = subs[i]
		sb[3] = float(sb[3]) - get_process_delta_time()
		if float(sb[3]) <= 0.0:
			continue
		var sa := clampf(float(sb[3]), 0.0, 1.0)
		var line: String = ("%s:  %s" % [sb[0], sb[1]]) if str(sb[0]) != "" else str(sb[1])
		var lw := line.length() * 12.0 + 24.0
		var lr := Rect2(Vector2(floorf((vs.x - lw) * 0.5), sy - 22.0), Vector2(lw, 28))
		c.draw_rect(lr, Color(0.03, 0.02, 0.02, 0.6 * sa))
		_txt(c, lr.position + Vector2(12, 21), line, Ui.XS, Color(sb[2], sa))
		sy -= 32.0
	subs = subs.filter(func(x): return float(x[3]) > 0.0)
	_paint_story(c, vs, vit, touch_mode, screens_open)
	if G.story == null and not screens_open:
		_paint_minimap(c, vs, vit, touch_mode)
	if not screens_open:
		_paint_boss(c, vs, p)
	if not screens_open:
		_paint_charges(c, p)
	if G.ghost:
		_txt(c, Vector2(vs.x * 0.5, 54), "GHOST MODE", Ui.XS, Color(Ui.VIOLET, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if G.settings.fps:
		_txt(c, Vector2(vs.x * 0.5, 30), "%d FPS" % Engine.get_frames_per_second(), Ui.XS, Ui.MUTED, HORIZONTAL_ALIGNMENT_CENTER, 0)


## Remote detonator: a marker on every armed charge, a ring on the one you point at.
func _paint_charges(c: CanvasItem, p: Player) -> void:
	if p.cur != "detonator":
		return
	var sc := hud_scale()
	var aimed := p.aimed_charge()
	for n in get_tree().get_nodes_in_group("charges"):
		var pr: Prop = n
		if pr.dead or (not pr.armed and pr != aimed):
			continue
		if p.cam.is_position_behind(pr.global_position):
			continue
		var sp := p.cam.unproject_position(pr.global_position) / sc
		if pr.armed:
			var pts := PackedVector2Array([sp + Vector2(0, -12), sp + Vector2(12, 0), sp + Vector2(0, 12), sp + Vector2(-12, 0), sp + Vector2(0, -12)])
			c.draw_polyline(pts, Ui.RED, 3.0)
		if pr == aimed:
			c.draw_arc(sp, 20.0, 0.0, TAU, 20, Ui.BONE if not pr.armed else Ui.AMBER, 2.0)


## A boss bar for the Hunter (plates first, then health).
func _paint_boss(c: CanvasItem, vs: Vector2, p: Player) -> void:
	for e in G.enemies:
		if not is_instance_valid(e) or not e.alive or e.variant != "hunter" or not e.alerted:
			continue
		if e.global_position.distance_to(p.global_position) > 45.0:
			continue
		var w := minf(560.0, vs.x * 0.5)
		var r := Rect2(Vector2(floorf((vs.x - w) * 0.5), 132), Vector2(w, 46))
		c.draw_style_box(Ui.panel(0.45), r)
		_txt(c, r.position + Vector2(12, 20), "THE HUNTER", Ui.XS, Ui.RED)
		var bw := w - 24.0
		var k: float = clampf(e.hp / maxf(1.0, e.hp_max), 0.0, 1.0)
		c.draw_rect(Rect2(r.position + Vector2(12, 28), Vector2(bw, 8)), Color(0.3, 0.05, 0.04, 0.8))
		c.draw_rect(Rect2(r.position + Vector2(12, 28), Vector2(bw * k, 8)), Ui.RED)
		for i in 3:
			var pr := Rect2(r.position + Vector2(w - 12 - (3 - i) * 26, 8), Vector2(20, 12))
			c.draw_rect(pr, Color(Ui.BONE, 0.9) if i < e.plates else Color(Ui.BONE, 0.15))
		if e.plates > 0:
			_txt(c, r.position + Vector2(130, 20), "ARMOURED - TEAR THE PLATES OFF (GRAB)", 13, Color(Ui.BONE, 0.75))
		return


## Through the rifle's scope: black all round a round lens, a fine
## crosshair with heavy outer posts, a red dot, the lens edge darkening.
func _paint_scope(c: CanvasItem, vs: Vector2, k: float) -> void:
	var ctr := vs * 0.5
	var r := minf(vs.x, vs.y) * 0.46
	var blk := Color(0, 0, 0, clampf((k - 0.55) / 0.3, 0.0, 1.0))
	c.draw_rect(Rect2(0, 0, ctr.x - r, vs.y), blk)
	c.draw_rect(Rect2(ctr.x + r, 0, vs.x - ctr.x - r, vs.y), blk)
	c.draw_rect(Rect2(ctr.x - r, 0, r * 2.0, ctr.y - r), blk)
	c.draw_rect(Rect2(ctr.x - r, ctr.y + r, r * 2.0, vs.y - ctr.y - r), blk)
	c.draw_arc(ctr, r + r * 0.26, 0.0, TAU, 96, blk, r * 0.52)
	for i in 6:
		c.draw_arc(ctr, r - i * 5.0, 0.0, TAU, 96, Color(0, 0, 0, blk.a * 0.22 * (1.0 - i / 6.0)), 6.0)
	var ln := Color(0, 0, 0, blk.a * 0.9)
	c.draw_line(ctr - Vector2(r, 0), ctr + Vector2(r, 0), ln, 1.5)
	c.draw_line(ctr - Vector2(0, r), ctr + Vector2(0, r), ln, 1.5)
	for sd in [-1.0, 1.0]:
		c.draw_line(ctr + Vector2(sd * r, 0), ctr + Vector2(sd * r * 0.32, 0), ln, 6.0)
		c.draw_line(ctr + Vector2(0, sd * r), ctr + Vector2(0, sd * r * 0.32), ln, 6.0)
		for m in range(1, 5):
			var o := float(m) * r * 0.06
			c.draw_line(ctr + Vector2(sd * o, -4), ctr + Vector2(sd * o, 4), ln, 1.5)
			c.draw_line(ctr + Vector2(-4, sd * o), ctr + Vector2(4, sd * o), ln, 1.5)
	c.draw_circle(ctr, 2.5, Color(1.0, 0.15, 0.1, blk.a))


## Levels without a story: a minimap (north up, you in the middle, the
## exit / evac and live markers on it), the time on the clock and how many
## enemies are left.
var _mini_tex: ImageTexture
var _mini_lv: Level = null
var play_t := 0.0
var _mini_exit := Vector3.INF


func _paint_minimap(c: CanvasItem, vs: Vector2, vit: Rect2, touch_mode: bool) -> void:
	var lv: Level = G.level
	var p: Player = G.player
	if lv == null or p == null or not is_instance_valid(lv):
		return
	if _mini_lv != lv:
		_mini_lv = lv
		_mini_tex = ImageTexture.create_from_image(MapView.render(lv))
		play_t = 0.0
		var ex := Vector2.ZERO
		var n := 0
		for z in lv.h:
			for x in lv.w:
				if lv.ch(x, z) == "X":
					ex += Vector2(x + 0.5, z + 0.5)
					n += 1
		_mini_exit = Vector3(ex.x / n * Level.CELL, 0, ex.y / n * Level.CELL) if n > 0 else Vector3.INF
	var size := 176.0
	var pos := Vector2(16, (vit.end.y + 14.0) if touch_mode else 16.0)
	var r := Rect2(pos, Vector2(size, size))
	c.draw_style_box(Ui.panel(0.42), r.grow(4.0))
	var cells := 22.0
	var pc := Vector2(p.global_position.x, p.global_position.z) / Level.CELL
	var src := Rect2(pc - Vector2(cells, cells) * 0.5, Vector2(cells, cells))
	c.draw_texture_rect_region(_mini_tex, r, src, Color(1, 1, 1, 0.82))
	var k := size / cells
	var to_r := func(w: Vector3) -> Vector2:
		return r.position + (Vector2(w.x, w.z) / Level.CELL - src.position) * k
	# live markers and the exit, kept on the edge when out of range
	var pts: Array = []
	for mk in lv.markers:
		pts.append([mk[1], mk[2]])
	if _mini_exit != Vector3.INF:
		pts.append([_mini_exit, Color(0.95, 0.3, 0.2)])
	for pt in pts:
		var q: Vector2 = to_r.call(pt[0])
		var ctr := r.get_center()
		if not r.grow(-6.0).has_point(q):
			q = ctr + (q - ctr).limit_length(size * 0.5 - 6.0)
		c.draw_circle(q, 4.5, pt[1])
	# you
	var ctr2 := r.get_center()
	var f := Vector2(-sin(p.yaw), -cos(p.yaw))
	var sd := Vector2(-f.y, f.x)
	c.draw_colored_polygon(PackedVector2Array([ctr2 + f * 9.0, ctr2 - f * 6.0 + sd * 6.0, ctr2 - f * 3.0, ctr2 - f * 6.0 - sd * 6.0]), Ui.TEAL)
	# the clock and who's left
	var left := 0
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			left += 1
	var t := int(play_t)
	_txt(c, pos + Vector2(2, size + 30), "%02d:%02d" % [t / 60, t % 60], Ui.SM, Ui.TEAL)
	_txt(c, pos + Vector2(size - 122, size + 30), "%d LEFT" % left, Ui.SM, Ui.TEAL, HORIZONTAL_ALIGNMENT_RIGHT, 120)


## Story levels: quest log (top left) and the countdown (top centre).
func _paint_story(c: CanvasItem, vs: Vector2, vit: Rect2, touch_mode: bool, screens_open: bool) -> void:
	var st: Story = G.story
	if st == null or screens_open:
		return
	var lines: Array = st.quest_lines()
	if touch_mode and lines.size() > 2:
		lines = lines.slice(0, 2)
	if not lines.is_empty():
		var qp := Vector2(16, (vit.end.y + 64.0) if touch_mode else 16.0)
		var qw := 470.0
		# wrap each objective to the panel width
		var rows: Array = []
		for q in lines:
			var done: bool = q.done
			var pre := "[X] " if done else ("> " if q.kind == "main" else "+ ")
			var words: PackedStringArray = (pre + str(q.text)).split(" ")
			var cur := ""
			for wd in words:
				if (cur + " " + wd).length() > 36 and cur != "":
					rows.append([cur, q])
					cur = "   " + wd
				else:
					cur = wd if cur == "" else cur + " " + wd
			rows.append([cur, q])
		var qh := 30.0 + rows.size() * 24.0
		c.draw_style_box(Ui.panel(0.36), Rect2(qp, Vector2(qw, qh)))
		_txt(c, qp + Vector2(14, 22), "OBJECTIVES", Ui.XS, Color(Ui.TEAL, 0.9))
		var y := qp.y + 44.0
		for row in rows:
			var q: Dictionary = row[1]
			var done: bool = q.done
			var a := clampf(5.0 - float(q.t), 0.0, 1.0) if done else 1.0
			var col := Ui.MUTED if done else (Ui.BONE if q.kind == "main" else Ui.TEAL)
			_txt(c, Vector2(qp.x + 14, y), str(row[0]), Ui.XS, Color(col, a))
			y += 24.0
	# where to go: a marker on the current objective, with the distance
	if st.mark != Vector3.INF and G.alive_player():
		var p: Player = G.player
		var sc := hud_scale()
		var d := p.global_position.distance_to(st.mark)
		if d > 3.0:
			var sp: Vector2
			var behind := p.cam.is_position_behind(st.mark)
			sp = p.cam.unproject_position(st.mark) / sc
			if behind:
				sp = Vector2(vs.x - sp.x, vs.y - 40.0)
			sp = sp.clamp(Vector2(40, 90), vs - Vector2(40, 130))
			var pts := PackedVector2Array([sp + Vector2(0, -10), sp + Vector2(8, 0), sp + Vector2(0, 10), sp + Vector2(-8, 0), sp + Vector2(0, -10)])
			c.draw_polyline(pts, Color(Ui.AMBER, 0.85), 2.0)
			_txt(c, sp + Vector2(-30, 28), "%d M" % int(d), Ui.XS, Color(Ui.AMBER, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 60)
	if st.countdown >= 0.0:
		var secs := int(ceilf(st.countdown))
		var tt := "%s  %d:%02d" % [st.countdown_label, secs / 60, secs % 60]
		var tw := tt.length() * 24.0 + 40.0
		var r := Rect2(Vector2(floorf((vs.x - tw) * 0.5), 74), Vector2(tw, 50))
		c.draw_style_box(Ui.panel(0.45), r)
		var blink := secs <= 10 and int(Time.get_ticks_msec() / 300) % 2 == 0
		_txt(c, r.position + Vector2(20, 36), tt, Ui.SM, Ui.RED if blink else Ui.AMBER)


## One chip per active mutation above the weapon panel: key, icon, name and
## a cooldown bar; the Lance chip lights up while it's armed.
func _paint_abilities(c: CanvasItem, p: Player, wr: Rect2) -> void:
	var ids: Array = []
	for id in Mutations.ACTIVE:
		if p.has_mut(id):
			ids.append(id)
	if ids.is_empty():
		return
	var cw := 128.0
	var ch := 44.0
	var gap := 8.0
	var x0 := wr.end.x - ids.size() * (cw + gap) + gap
	for i in ids.size():
		var id: String = ids[i]
		var r := Rect2(Vector2(x0 + i * (cw + gap), wr.position.y - ch - 10.0), Vector2(cw, ch))
		var cd: float = p.ability_cd.get(id, 0.0)
		var full: float = {"graft": 0.3, "lance": Player.LANCE_CD, "slow": Player.SLOW_CD,
			"barrage": Player.BARRAGE_CD, "repulse": Player.REPULSE_CD}[id]
		var ready := cd <= 0.0
		var armed := id == "lance" and p.lance_armed
		var active := id == "slow" and Engine.time_scale < 1.0
		var col := Ui.VIOLET if ready else Ui.MUTED
		if armed or active:
			col = Ui.BONE
		c.draw_style_box(Ui.frame(col, Color(0.02, 0.06, 0.07, 0.8 if ready else 0.6), 0.9 if (armed or active) else 0.5), r)
		_icon(c, id, r.position + Vector2(8, 11), 2, Color(col, 1.0 if ready else 0.6))
		# key cap
		var key: String = str(Mutations.DEFS[id].get("key", "?"))
		var kr := Rect2(r.position + Vector2(cw - 30, 11), Vector2(22, 22))
		c.draw_rect(kr, Color(col, 0.25))
		c.draw_rect(kr, col, false, 2.0)
		_txt(c, kr.position + Vector2(0, 17), key, Ui.XS, Ui.BONE, HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		var label := "ARMED" if armed else str(Mutations.DEFS[id].button)
		_txt(c, r.position + Vector2(36, 29), label, Ui.XS, Color(col, 0.95))
		if not ready:
			var k := 1.0 - cd / full
			c.draw_rect(Rect2(r.position + Vector2(6, ch - 6), Vector2((cw - 12) * k, 3)), Ui.VIOLET)


func _paint_boot(c: CanvasItem, vs: Vector2, p: Player) -> void:
	var lines := ["HELIX OS 3.29", "> CORTEX LINK ........ OK", "> VITALS ............ OK",
		"> GENOME ............ " + ("UNMODIFIED" if p.mutations.is_empty() else "%d EDITS" % p.mutation_count()),
		"> OVERLAY ONLINE"]
	var a := clampf(3.0 - boot_t, 0.0, 1.0)
	var pos := Vector2(24, 150.0) if G.touch_mode else Vector2(24, floorf(vs.y * 0.3))
	for i in lines.size():
		var t := boot_t - i * 0.18
		if t <= 0.0:
			break
		var s: String = lines[i]
		var n := mini(s.length(), int(t * 70.0))
		_txt(c, pos + Vector2(0, i * 26), s.substr(0, n), Ui.XS, Color(Ui.TEAL if i > 0 else Ui.BONE, a * 0.9))


func _paint_crosshair(c: CanvasItem, vs: Vector2, p: Player) -> void:
	var ct := (vs * 0.5).floor()
	var col := Color(Ui.TEAL, 0.9)
	if not p.alive:
		return
	c.draw_rect(Rect2(ct - Vector2(1, 1), Vector2(3, 3)), col)
	if p.cur == "shotgun" and not p.hand_carry:
		# circle reticle the size of the actual pellet spread (it widens while
		# moving or in the air, and dims while the pump cycles)
		var mv := Vector2(p.velocity.x, p.velocity.z).length()
		var spread := float(Player.WDEF.shotgun.spread) * (1.0 + mv * 0.08) * (1.0 if p.is_on_floor() else 1.6)
		var rad := maxf(12.0, spread / tan(deg_to_rad(p.cam.fov) * 0.5) * vs.y * 0.5)
		var cc := Color(col, 0.35 if p.fire_cd > 0.0 else 0.9)
		var dots := clampi(int(rad * 0.7), 20, 64)
		for i in dots:
			var aa := TAU * i / dots
			c.draw_rect(Rect2((ct + Vector2(cos(aa), sin(aa)) * rad).floor() - Vector2(1, 1), Vector2(3, 3)), cc)
	else:
		for o in [Vector2(10, -1), Vector2(-13, -1), Vector2(-1, 10), Vector2(-1, -13)]:
			c.draw_rect(Rect2(ct + (o as Vector2), Vector2(3, 3)), col)
	# damage direction chevrons
	for h in hits:
		var a: float = h[0]
		var t: float = h[1]
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		for k in range(-3, 4):
			var pt := ct + dir * (120.0 - absi(k) * 4.0) + side * k * 6.0
			c.draw_rect(Rect2(pt.floor(), Vector2(6, 6)), Color(Ui.RED, clampf(t, 0.0, 1.0)))
	# hit marker
	if hm_t > 0.0:
		var k := clampf(hm_t / 0.18, 0.0, 1.0)
		var hc := Color(Ui.RED, k) if hm_kill else Color(Ui.BONE, k)
		var n := 5 if (hm_head or hm_kill) else 4
		for dv in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			for i in n:
				var q := ct + (dv as Vector2) * (8 + i * 3)
				c.draw_rect(Rect2(q - Vector2(1, 1), Vector2(4, 4)), hc)
	# tether: how much it holds (pips under the crosshair) and the charge ring
	if p.tether_owned() and p.held_count() > 0 and (p.powered() or p.held_count() > 0):
		var hc := p.held_count()
		for i in p.orbit_cap:
			var q := ct + Vector2((i - (p.orbit_cap - 1) * 0.5) * 8.0 - 2.0, 22.0)
			c.draw_rect(Rect2(q.floor(), Vector2(5, 5)), Color(Ui.VIOLET, 0.9 if i < hc else 0.2))
	if p.charge > 0.0:
		var steps := 28
		var done := int(steps * p.charge)
		for i in done:
			var aa := -PI * 0.5 + TAU * i / steps
			c.draw_rect(Rect2((ct + Vector2(cos(aa), sin(aa)) * 30.0).floor() - Vector2(2, 2), Vector2(4, 4)), Color(Ui.BONE if p.charge >= 1.0 else Ui.VIOLET, 0.95))
	# armed lance: a pixel eye ring
	if p.lance_armed:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.012)
		for i in 16:
			var aa := TAU * i / 16.0
			c.draw_rect(Rect2((ct + Vector2(cos(aa), sin(aa)) * 22.0).floor() - Vector2(2, 2), Vector2(4, 4)), Color(Ui.TEAL, pulse))
	# Echo Sense: enemies through walls
	if p.has_mut("echo"):
		for e in G.enemies:
			if not is_instance_valid(e) or not e.alive:
				continue
			var wp: Vector3 = e.global_position + Vector3(0, 1.1, 0)
			var dd := wp.distance_to(p.cam.global_position)
			if dd > 32.0 or p.cam.is_position_behind(wp):
				continue
			# screen pixels -> the HUD's scaled drawing space
			var spt := (p.cam.unproject_position(wp) / hud_scale()).floor()
			var ea := clampf(1.2 - dd / 32.0, 0.25, 1.0)
			for o in [Vector2(0, -8), Vector2(8, 0), Vector2(0, 8), Vector2(-8, 0), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4), Vector2(-4, -4)]:
				c.draw_rect(Rect2(spt + (o as Vector2) - Vector2(1, 1), Vector2(3, 3)), Color(Ui.AMBER, ea))
	# tether / graft lock brackets
	if p.tether_hint or p.held_body != null:
		var bs := 26.0 if p.held_body != null else 20.0
		var bc := Color(Ui.VIOLET if p.held_body else Ui.TEAL, 0.9)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := ct + Vector2(sx, sy) * bs
				c.draw_rect(Rect2(corner - Vector2(1, 1) - Vector2(maxf(sx, 0) * 8, 0), Vector2(10, 3)), bc)
				c.draw_rect(Rect2(corner - Vector2(1, 1) - Vector2(0, maxf(sy, 0) * 8), Vector2(3, 10)), bc)


# ------------------------------------------------------------- screens ----

func _page_bg(parent: Control, tint: Color) -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = tint
	parent.add_child(bg)


func _screen(head: String, body: String, tint: Color, accent: Color, buttons: Array) -> void:
	if overlay:
		overlay.queue_free()
	if touch:
		touch.release_all()
		touch.visible = false
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	_page_bg(overlay, tint)
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(80, root.get_viewport_rect().size.y * 0.16)
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	vb.add_child(Ui.label(head, Ui.XL, accent))
	vb.add_child(Ui.label(body, Ui.SM, Ui.MUTED))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	vb.add_child(spacer)
	for bt in buttons:
		var btn := Ui.make_button(bt[0], accent, Ui.SM, 460)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(bt[1])
		vb.add_child(btn)


func show_death() -> void:
	_screen("VITALS LOST", "SUBJECT FLATLINED. HELIX BACKUP AVAILABLE.", Color(0.22, 0.0, 0.02, 0.6), Ui.RED, [
		["RESPAWN AT CHECKPOINT", func(): G.main.respawn()],
		["RESTART LEVEL", func(): G.main.start_game()],
		["MAIN MENU", func(): G.main.to_menu()],
	])


func show_complete(kills: int, total: int, secs: float, deaths: int, muts := 0) -> void:
	var mins := int(secs) / 60
	var s := int(secs) % 60
	var nx := Levels.next_of(G.main.current_level)
	var body := "HOSTILES NEUTRALISED  %d / %d\nTIME  %d:%02d\nDEATHS  %d\nMUTATIONS  %d" % [kills, total, mins, s, deaths, muts]
	var btns := []
	if nx != "":
		body += "\n\nNEXT  -  %s\nYOUR WEAPON, GEAR, GENES AND MUTATIONS COME WITH YOU" % str(Levels.get_def(nx).title)
		btns.append(["NEXT LEVEL", func(): G.main.next_level()])
	btns.append(["PLAY AGAIN", func(): G.main.start_game()])
	btns.append(["MAIN MENU", func(): G.main.to_menu()])
	_screen("SECTOR CLEARED", body, Color(0.0, 0.08, 0.08, 0.75), Ui.TEAL, btns)


## Full-screen page: returns [page root, content vbox].
func _page(accent: Color) -> Array:
	var pg := Control.new()
	pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(pg)
	_page_bg(pg, Color(0.0, 0.03, 0.04, 0.88))
	var vs := root.get_viewport_rect().size
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Ui.frame(accent, Color(0.02, 0.06, 0.07, 0.92), 0.6, true, 14))
	frame.position = Vector2(24, 14)
	frame.size = Vector2(_pw() + 48, vs.y - 28)
	pg.add_child(frame)
	_fit_page.call_deferred(frame)
	inv_rect = Rect2()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)
	return [pg, vb]


var inv_rect := Rect2()


func _wrap_all(n: Node, w: float) -> void:
	for c in n.get_children():
		if c is Label:
			(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
			(c as Label).custom_minimum_size.x = minf((c as Label).custom_minimum_size.x, w)
		elif c is Button:
			(c as Button).custom_minimum_size.x = minf((c as Button).custom_minimum_size.x, w)
			(c as Button).clip_text = true
		_wrap_all(c, w)


func _inv_w() -> float:
	return inv_rect.size.x - 70.0 if inv_rect.size.x > 200.0 else _pw()


## Semi-diegetic inventory: the page becomes the screen of the wrist
## computer, which is raised into view; a CRT look (phosphor glow, scanlines).
func _wristify(pg: Control, p: Player) -> void:
	inv_rect = p.wrist_screen_rect(1.0)
	var bg: Control = pg.get_child(0)
	if bg is ColorRect:
		(bg as ColorRect).color = Color(0, 0, 0, 0.3)
	var frame: PanelContainer = pg.get_child(pg.get_child_count() - 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.07, 0.04, 0.9)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(0.4, 1.0, 0.6, 0.18)
	sb.shadow_size = 10
	frame.add_theme_stylebox_override("panel", sb)
	frame.set_meta("wrist", true)
	var lines := Scanlines.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(lines)
	var follow := WristFollow.new()
	follow.hud = self
	follow.frame = frame
	follow.lines = lines
	follow.player = p
	pg.add_child(follow)
	p.wrist_k = 0.0


class Scanlines extends Control:
	func _draw() -> void:
		for y in range(0, int(size.y), 3):
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.16), 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 1.0, 0.5, 0.03))


## Runs while the game is paused: raises the armlet and keeps the page on its screen.
class WristFollow extends Node:
	var hud
	var frame: Control
	var lines: Control
	var player: Player

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(dt: float) -> void:
		if not is_instance_valid(player):
			return
		player.wrist_k = minf(1.0, player.wrist_k + dt * 4.0)
		player.wrist_pose(player.wrist_k)
		var r: Rect2 = player.wrist_screen_rect(player.wrist_k)
		var rr := r.grow(-4.0)
		frame.position = rr.position
		frame.size = rr.size
		frame.modulate.a = clampf((player.wrist_k - 0.35) / 0.4, 0.0, 1.0)
		lines.position = rr.position
		lines.size = rr.size
		lines.modulate.a = frame.modulate.a
		lines.queue_redraw()


## Content width for overlay pages: capped so they don't sprawl on wide screens.
func _pw() -> float:
	return minf(root.get_viewport_rect().size.x - 96.0, 1100.0)


## Shrink a page frame to its content and centre it.
func _fit_page(frame: PanelContainer) -> void:
	if not is_instance_valid(frame):
		return
	var vs := root.get_viewport_rect().size
	var vb: Control = frame.get_child(0).get_child(0)
	var want := vb.get_combined_minimum_size() + Vector2(56, 60)
	frame.size = Vector2(minf(want.x, vs.x - 48), minf(want.y, vs.y - 28))
	frame.position = ((vs - frame.size) * 0.5).floor()


func _card(text: String, iname: String, accent: Color, w: float, h: float, size := Ui.XS) -> Button:
	var b := Ui.make_button(text, accent, size)
	b.custom_minimum_size = Vector2(w, h)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	if false and iname != "":
		var t := Ui.icon(iname, 3)
		b.icon = t
		b.add_theme_color_override("icon_normal_color", accent)
		b.add_theme_color_override("icon_hover_color", Ui.BONE)
		b.add_theme_color_override("icon_pressed_color", Ui.BONE)
		b.add_theme_constant_override("h_separation", 14)
	return b


# ---------------------------------------------------------- spawn menu ----

func spawn_menu_open() -> bool:
	return spawn_panel != null and is_instance_valid(spawn_panel) and spawn_panel.visible


func toggle_spawn_menu() -> void:
	if not G.alive_player() or not (G.main and G.main.level_def.sandbox):
		return
	var open := not spawn_menu_open()
	if open:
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
		if spawn_panel == null or not is_instance_valid(spawn_panel):
			_build_spawn_menu()
	if spawn_panel == null:
		return
	spawn_panel.visible = open
	get_tree().paused = open
	if touch:
		touch.release_all()
		touch.visible = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_spawn_menu() -> void:
	var pg := Control.new()
	pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pg.process_mode = Node.PROCESS_MODE_ALWAYS
	pg.visible = false
	root.add_child(pg)
	spawn_panel = pg
	_page_bg(pg, Color(0.0, 0.03, 0.04, 0.86))
	var vs := root.get_viewport_rect().size
	var vb := VBoxContainer.new()
	vb.name = "box"
	vb.position = Vector2(40, 20)
	vb.add_theme_constant_override("separation", 8)
	pg.add_child(vb)
	vb.add_child(Ui.label("FABRICATOR", Ui.MD, Ui.BONE))
	vb.add_child(Ui.label("TAP TO PRINT WHERE YOU WERE AIMING", Ui.XS, Ui.MUTED))
	var grid := GridContainer.new()
	grid.name = "grid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	var cw := (vs.x - 80 - 24) / 5.0
	for it in SPAWN_ITEMS:
		var kind: String = it[1]
		var acc := Ui.RED if kind in ["warden", "husk", "brute", "crawler", "shield", "marksman", "ooze", "ooze_spit", "ooze_armor", "hunter"] else (Ui.AMBER if kind in ["health", "armor", "ammo", "grenade"] else Ui.TEAL)
		var b := _card(it[0], ITEM_ICON.get(kind, "spawn"), acc, cw, 40, Ui.XS)
		b.text = it[0]
		b.pressed.connect(func(): spawn(kind))
		grid.add_child(b)
	var tg := HBoxContainer.new()
	tg.add_theme_constant_override("separation", 30)
	vb.add_child(tg)
	for opt in [["GOD MODE", "god"], ["INFINITE AMMO", "inf_ammo"], ["ENEMY AI OFF", "ai_off"], ["GHOST MODE (F2)", "ghost"]]:
		var c := CheckButton.new()
		c.text = opt[0]
		c.name = "toggle_" + str(opt[1])
		Ui.style_check(c)
		c.button_pressed = bool(G.get(opt[1]))
		var key: String = opt[1]
		c.toggled.connect(func(on: bool): G.set(key, on))
		tg.add_child(c)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	for act in [["REFILL AMMO", Ui.TEAL, func():
			if G.alive_player():
				G.player.give_all()
				message("ALL WEAPONS")],
			["CLEAR ALL", Ui.RED, func():
				G.main.clear_all()
				message("CLEARED")],
			["CLOSE", Ui.BONE, func(): toggle_spawn_menu()]]:
		var b := Ui.make_button(act[0], act[1], Ui.SM, cw)
		b.pressed.connect(act[2])
		row.add_child(b)


## Spawn one thing at the aim point; repeated spawns spiral outwards a bit.
func spawn(kind: String) -> void:
	var a := spawn_n * 2.4
	var off := Vector3(cos(a), 0, sin(a)) * minf(0.45 * spawn_n, 2.5)
	spawn_n += 1
	G.main.spawn_thing(kind, spawn_at + off, spawn_yaw)
	message("PRINTED " + kind.to_upper())


# ----------------------------------------------------------------- map ----

var map_view: MapView


func map_open() -> bool:
	return map_view != null and is_instance_valid(map_view)


func toggle_map() -> void:
	if map_open():
		close_map()
	elif G.alive_player() and G.level and not inventory_open() and not helix_open() and not spawn_menu_open():
		get_tree().paused = true
		if touch:
			touch.release_all()
			touch.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		map_view = MapView.new()
		map_view.setup(G.level)
		root.add_child(map_view)


func close_map() -> void:
	if map_open():
		map_view.queue_free()
	map_view = null
	get_tree().paused = false
	if touch:
		touch.visible = true
	if not G.touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ----------------------------------------------------------- inventory ----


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
		painter.visible = false
		_build_inventory()


func close_inventory() -> void:
	if inventory_open():
		inv_panel.queue_free()
	inv_panel = null
	painter.visible = true
	if G.alive_player():
		G.player.wrist_pose(0.0)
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
	var pv := _page(Ui.TEAL)
	inv_panel = pv[0]
	var vb: VBoxContainer = pv[1]
	_wristify(pv[0], p)
	vb.add_child(Ui.label("WEAPONS", Ui.MD, Ui.BONE))
	var grid := GridContainer.new()
	grid.name = "weapons"
	grid.columns = 2 if inv_rect.size.x > 200.0 else 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var cols := 2 if inv_rect.size.x > 200.0 else 4
	var cw := (_inv_w() - 30) / float(cols)
	var lo := p.owned_weapons()
	for i in 2:
		var k: String = lo[i] if i < lo.size() else ""
		var has: bool = k != ""
		var b := _card("%d  %s%s" % [i + 1, Player.SHORT[k], "\nIN HAND" if k == p.cur else ("\nMAIN" if k == "tether" else "")] if has else "%d  ---" % (i + 1),
			k if has else "", Ui.TEAL if has else Ui.MUTED, cw, 64, Ui.SM)
		b.name = "weapon_%d" % i
		b.disabled = not has
		b.pressed.connect(func():
			p._select(k)
			close_inventory())
		grid.add_child(b)
	if p.tether_owned():
		vb.add_child(Ui.label("ORBIT   %d / %d" % [p.held_count(), p.orbit_cap], Ui.MD, Ui.VIOLET))
		var hl := Ui.label("GRAB TO ADD (E PULLS SMALL THINGS IN). WHEEL / ORBIT BUTTON CYCLES. FIRE LAUNCHES THE ONE IN FRONT.", Ui.XS, Ui.MUTED)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD
		hl.custom_minimum_size = Vector2(_inv_w(), 0)
		vb.add_child(hl)
		var og := GridContainer.new()
		og.name = "orbit"
		og.columns = 3 if inv_rect.size.x > 200.0 else 4
		var ocw := (_inv_w() - 20.0 - 10.0 * (og.columns - 1)) / float(og.columns)
		og.add_theme_constant_override("h_separation", 10)
		og.add_theme_constant_override("v_separation", 10)
		vb.add_child(og)
		var things: Array = []
		if p.held_body and not p.hand_carry:
			things.append(p.held_body)
		things.append_array(p.orbit)
		for i in p.orbit_cap:
			var cell := VBoxContainer.new()
			cell.add_theme_constant_override("separation", 4)
			og.add_child(cell)
			var body = things[i] if i < things.size() else null
			if body != null and is_instance_valid(body):
				var front: bool = body == p.held_body
				var kk := str(body.get("kind")) if body is Prop else "hand"
				var b := _card("%s\n%s" % [p.item_name(body), "IN FRONT" if front else "ORBITING"], kk if Ui.ICONS.has(kk) else "hand", Ui.VIOLET, ocw, 64, Ui.SM)
				b.name = "orbit_%d" % i
				cell.add_child(b)
				var d := Ui.make_button("RELEASE", Ui.RED, Ui.XS, ocw)
				d.name = "release_%d" % i
				d.pressed.connect(func():
					if body == p.held_body:
						p._release_held(false)
					else:
						p.orbit_release(p.orbit.find(body))
					_build_inventory())
				cell.add_child(d)
			else:
				var b := _card("EMPTY", "", Ui.MUTED, ocw, 64, Ui.SM)
				b.name = "orbit_%d" % i
				b.disabled = true
				cell.add_child(b)
	else:
		vb.add_child(Ui.label("SMALL OBJECTS: PICK UP AND CARRY ONE BY HAND. FIND THE KINETIC TETHER TO HOLD AND LAUNCH THEM.", Ui.XS, Ui.MUTED))
	vb.add_child(Ui.label("GENOME   %d GENE SAMPLES" % p.genes, Ui.SM, Ui.VIOLET))
	if p.mutations.is_empty():
		vb.add_child(Ui.label("UNMODIFIED. COLLECT GENE SAMPLES AND FIND A HELIX SEQUENCER.", Ui.XS, Ui.MUTED))
	for id in p.mutations:
		var d: Dictionary = Mutations.DEFS[id]
		var tag := "[%s] " % d.button if d.active else ""
		var ml := Ui.label("%s%s%s - %s" % [tag, d.name, (" x%d" % p.mutations[id]) if int(p.mutations[id]) > 1 else "", d.desc], Ui.XS, Ui.BONE)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD
		ml.custom_minimum_size = Vector2(_inv_w(), 0)
		vb.add_child(ml)
	var close := Ui.make_button("CLOSE", Ui.BONE, Ui.SM)
	close.pressed.connect(close_inventory)
	vb.add_child(close)
	if inv_rect.size.x > 200.0:
		# on the armlet: everything wraps to its screen, nothing pushes it wider
		_wrap_all(vb, inv_rect.size.x - 70.0)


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
	var vs := root.get_viewport_rect().size
	var pv := _page(Ui.VIOLET)
	helix_panel = pv[0]
	var vb: VBoxContainer = pv[1]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	var hi := TextureRect.new()
	hi.texture = Ui.icon("helix")
	hi.custom_minimum_size = Vector2(44, 44)
	hi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hi.stretch_mode = TextureRect.STRETCH_SCALE
	hi.modulate = Ui.VIOLET
	head.add_child(hi)
	head.add_child(Ui.label("HELIX SEQUENCER", Ui.MD, Ui.BONE))
	var price: int = st.price(p.mutation_count())
	vb.add_child(Ui.label("GENE SAMPLES  %d        NEXT EDIT  %s" % [p.genes, "FREE" if price == 0 else str(price)], Ui.SM, Ui.VIOLET))
	var owned := []
	for id in p.mutations:
		var nm: String = Mutations.DEFS[id].name
		owned.append(nm + (" x%d" % p.mutations[id] if int(p.mutations[id]) > 1 else ""))
	var ol := Ui.label("GENOME: " + (", ".join(owned) if not owned.is_empty() else "UNMODIFIED"), Ui.XS, Ui.MUTED)
	ol.autowrap_mode = TextServer.AUTOWRAP_WORD
	ol.custom_minimum_size = Vector2(_pw(), 0)
	vb.add_child(ol)
	var offers: Array = st.get_offers(p.mutations)
	var grid := GridContainer.new()
	grid.name = "offers"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)
	var card_w := (_pw() - 24) / 3.0 - 4.0
	if offers.is_empty():
		vb.add_child(Ui.label("NOTHING LEFT TO SEQUENCE HERE.", Ui.SM, Ui.MUTED))
	for id in offers:
		var d: Dictionary = Mutations.DEFS[id]
		var tag := "ACTIVE  [%s]" % d.button if d.active else "PASSIVE"
		var ic := str(id) if Ui.ICONS.has(id) else "helix"
		var b := _card("%s\n%s\n\n%s" % [d.name, tag, d.desc], ic, Ui.VIOLET if d.active else Ui.TEAL, card_w, 170)
		b.name = "buy_" + str(id)
		b.disabled = p.genes < price
		var mid: String = id
		b.pressed.connect(func(): buy_mutation(mid))
		grid.add_child(b)
	var close := Ui.make_button("CLOSE", Ui.BONE, Ui.SM)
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
	glitch_t = 0.35
	_build_helix()
	if touch:
		touch.queue_redraw()
	return true
