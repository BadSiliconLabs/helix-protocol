class_name Story
extends Node
## Story levels: scripted events, quests, dialogue and quest items.
##
## The level definition's "story" holds:
##   "npcs":     [{id, name, look, x, z, yaw, armed, col, mode, talk: [...]}, ...]
##   "triggers": [{id, if: condition(s), do: [actions]}, ...]
## A trigger fires once, the first time its conditions hold. NPC talk entries
## ({if, do, once}) run when you TALK to them: the first entry whose
## conditions hold is used.
##
## Conditions (one, or a list that must all hold):
##   ["start"] ["enter", x0, z0, x1, z1] ["flag", f] ["notflag", f]
##   ["dead", tag] (every enemy with that tag is dead) ["has", item, n]
##   ["near", npc, metres] (an NPC is within reach of the player)
## Actions (run in order; "say" and "wait" take time):
##   ["say", who, text] ["radio", who, text] ["msg", text] ["wait", s]
##   ["flag", f] ["unflag", f] ["quest", id, text, "main"|"side"] ["done", id]
##   ["spawn", kind, x, z, h, tag, opts...]  opts: "alert", "drop", "hunt"
##   ["corpse", kind, x, z]  ["door", x, z, "lock"|"unlock"]
##   ["rubble", x, z] ["shake", amount] ["sfx", name] ["flash", a]
##   ["explode", x, z, radius, dmg] ["collapse", x0, z0, x1, z1, count]
##   ["give", what] ["take", item, n] ["item", item, n]
##   ["npc", id, "goto", x, z] / "follow" / "stay" / "cower" / "arm" / "face"
##   ["checkpoint"] ["countdown", secs, label, flag] ["chapter", t1, t2]
##   ["log", title, text] ["run", trigger_id] ["complete"]

const SPEAKER_COL := Color(0.55, 0.9, 1.0)
const RADIO_COL := Color(1.0, 0.75, 0.4)

var def: Dictionary = {}
var flags := {}
var items := {}
## [{id, text, kind, done, t}]
var quests: Array = []
var fired := {}
var npcs := {}
var talk_used := {}
## a conversation is playing (you can't start another one)
var busy := false
var countdown := -1.0
var countdown_label := ""
var countdown_flag := ""
var logs_read := {}
## quests finished before they were even announced (the player was quick)
var pre_done := {}
## USE during a line skips to the next one
var skip_req := false
## where the current objective is (shown on the HUD), or INF
var mark := Vector3.INF
var check_t := 0.0
var started := false


func _ready() -> void:
	G.story = self


func _exit_tree() -> void:
	if G.story == self:
		G.story = null


func setup(d: Dictionary) -> void:
	def = d
	for nd in d.get("npcs", []):
		var n := Npc.new()
		G.main.world.add_child(n)
		n.setup(nd)
		npcs[str(nd.id)] = n
	# tagged groups placed by the level count as spawned (for "dead" conditions)
	for e in G.enemies:
		if is_instance_valid(e) and e.tag != "":
			flags["spawned_" + e.tag] = true
	for ld in d.get("logs", []):
		var tm := Terminal.new()
		G.main.world.add_child(tm)
		tm.setup(Vector2i(int(ld.x), int(ld.z)), float(ld.get("yaw", 0.0)), str(ld.title), str(ld.text))
	for sd in d.get("sockets", []):
		var so := Socket.new()
		G.main.world.add_child(so)
		so.setup(sd)
	for bd in d.get("breakwalls", []):
		var bw := BreakWall.new()
		G.main.world.add_child(bw)
		bw.setup(Vector2i(int(bd.x), int(bd.z)), "cracked", str(bd.id))
	for lc in d.get("locked", []):
		var dr: Door = G.level.door_at(Vector2i(int(lc[0]), int(lc[1])))
		if dr:
			dr.set_locked(true)
	for wd in d.get("welds", []):
		_weld_door(wd)
	Prop.charge_homes.clear()
	for h in d.get("charge_homes", []):
		Prop.charge_homes.append(G.level.cell_center(int(h[0]), int(h[1])))


## Seal a door with weld beads on the face you come from.
func _weld_door(wd: Dictionary) -> void:
	var c := Vector2i(int(wd.door[0]), int(wd.door[1]))
	var dr: Door = G.level.door_at(c)
	if dr:
		dr.set_locked(true)
	var centre: Vector3 = G.level.cell_center(c.x, c.y)
	var n: Vector3 = {"n": Vector3(0, 0, -1), "s": Vector3(0, 0, 1), "e": Vector3(1, 0, 0), "w": Vector3(-1, 0, 0)}[str(wd.face)]
	var side := Vector3(-n.z, 0, n.x)
	var spots := [[-0.95, 0.5, true], [0.95, 0.5, true], [-0.95, 2.2, true], [0.95, 2.2, true], [0.0, 2.75, false], [0.0, 0.25, false]]
	for i in int(wd.get("n", 4)):
		var sp: Array = spots[i]
		var w := Weld.new()
		G.main.world.add_child(w)
		w.setup(str(wd.group), centre + side * float(sp[0]) + n * 0.2 + Vector3(0, float(sp[1]), 0), sp[2])


# ------------------------------------------------------------- running ----

func _physics_process(dt: float) -> void:
	if countdown >= 0.0:
		countdown -= dt
		if countdown <= 0.0:
			countdown = -1.0
			if countdown_flag != "":
				set_flag(countdown_flag)
	for q in quests:
		if q.done:
			q.t = float(q.t) + dt
	check_t -= dt
	if check_t > 0.0:
		return
	check_t = 0.15
	if not G.alive_player() or G.main.state != "play":
		return
	started = true
	for tr in def.get("triggers", []):
		if fired.has(tr.id):
			continue
		if cond(tr.get("if")):
			fired[tr.id] = true
			run(tr.get("do", []))


func set_flag(f: String) -> void:
	if flags.has(f):
		return
	flags[f] = true
	check_t = 0.0


func cond(c) -> bool:
	if c == null or (c is Array and c.is_empty()):
		return true
	if c[0] is Array:
		for sub in c:
			if not cond(sub):
				return false
		return true
	match str(c[0]):
		"start":
			return true
		"enter":
			if not G.alive_player():
				return false
			var pc: Vector2i = G.level.world_to_cell(G.player.global_position)
			return pc.x >= int(c[1]) and pc.y >= int(c[2]) and pc.x <= int(c[3]) and pc.y <= int(c[4])
		"flag":
			return flags.has(c[1])
		"notflag":
			return not flags.has(c[1])
		"dead":
			return _tag_dead(str(c[1]))
		"has":
			return int(items.get(c[1], 0)) >= int(c[2])
		"holding":
			return G.alive_player() and G.player.secondary == str(c[1])
		"notholding":
			return not G.alive_player() or G.player.secondary != str(c[1])
		"near":
			var n = npcs.get(c[1])
			return n != null and G.alive_player() and n.global_position.distance_to(G.player.global_position) < float(c[2])
	push_warning("story: unknown condition %s" % str(c))
	return false


func _tag_dead(tag: String) -> bool:
	var any := false
	for e in G.enemies:
		if is_instance_valid(e) and e.tag == tag:
			any = true
			if e.alive and e.state != "downed":
				return false
	return any or flags.has("spawned_" + tag)


func run(actions: Array) -> void:
	for a in actions:
		if not is_inside_tree() or G.story != self:
			return
		await act(a)


func _wait(s: float) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(s, false).timeout


func act(a: Array) -> void:
	match str(a[0]):
		"say", "radio":
			var who := str(a[1])
			var n = npcs.get(who)
			var who_name: String = n.display if n else who
			var text := str(a[2])
			var dur := clampf(1.4 + text.length() * 0.055, 2.2, 7.0)
			var col: Color = (n.col if n else SPEAKER_COL) if a[0] == "say" else RADIO_COL
			if a[0] == "radio":
				G.sfx.play("radio", null, -8.0, 0.1)
			if n:
				n.talk_t = dur
			if G.hud:
				G.hud.subtitle(who_name, text, col, dur + 0.6)
			skip_req = false
			var waited := 0.0
			while waited < dur and not skip_req:
				# (the level can end mid-line: stop quietly)
				if not is_inside_tree():
					return
				await get_tree().physics_frame
				if not is_inside_tree():
					return
				waited += get_physics_process_delta_time()
			if skip_req and G.hud:
				G.hud.clear_subtitles()
			skip_req = false
		"msg":
			if G.hud:
				G.hud.message(str(a[1]))
		"wait":
			await _wait(float(a[1]))
		"flag":
			set_flag(str(a[1]))
		"unflag":
			flags.erase(str(a[1]))
		"quest":
			_quest(str(a[1]), str(a[2]), str(a[3]) if a.size() > 3 else "main")
		"mark":
			mark = G.level.cell_center(int(a[1]), int(a[2])) + Vector3(0, float(a[3]) if a.size() > 3 else 1.0, 0) if a.size() > 2 else Vector3.INF
		"done":
			if not quests.any(func(q): return q.id == a[1]):
				pre_done[a[1]] = true
			for q in quests:
				if q.id == a[1] and not q.done:
					q.done = true
					q.t = 0.0
					G.sfx.play("checkpoint", null, -4.0, 0.0)
					if G.hud:
						G.hud.message(("QUEST COMPLETE: " if q.kind == "side" else "OBJECTIVE COMPLETE: ") + str(q.text))
		"spawn":
			_spawn(a)
		"corpse":
			var e := Enemy.new()
			G.main.world.add_child(e)
			e.setup(str(a[1]), G.level.cell_center(int(a[2]), int(a[3])))
			e.take_damage(999.0, e.global_position + Vector3(0, 1.0, 0), Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized())
		"door":
			var d: Door = G.level.door_at(Vector2i(int(a[1]), int(a[2])))
			if d:
				d.set_locked(str(a[3]) == "lock")
		"rubble":
			var rb := BreakWall.new()
			G.main.world.add_child(rb)
			rb.setup(Vector2i(int(a[1]), int(a[2])), "rubble", "")
		"shake":
			if G.alive_player():
				G.player.shake = minf(1.0, G.player.shake + float(a[1]))
		"sfx":
			G.sfx.play(str(a[1]), null, -2.0, 0.05)
		"flash":
			if G.hud:
				G.hud.flash_white(float(a[1]))
		"explode":
			G.main.explode(G.level.cell_center(int(a[1]), int(a[2])) + Vector3(0, 1.0, 0), float(a[3]), float(a[4]))
		"collapse":
			_collapse(a)
		"give":
			if G.alive_player():
				G.player.give_item(str(a[1]))
		"item":
			items[a[1]] = int(items.get(a[1], 0)) + int(a[2])
		"take":
			items[a[1]] = maxi(0, int(items.get(a[1], 0)) - int(a[2]))
		"npc":
			var n = npcs.get(str(a[1]))
			if n:
				n.command(a.slice(2))
		"checkpoint":
			if G.alive_player():
				G.main.story_checkpoint()
		"countdown":
			countdown = float(a[1])
			countdown_label = str(a[2])
			countdown_flag = str(a[3])
		"chapter":
			if G.hud:
				G.hud.chapter(str(a[1]), str(a[2]))
		"log":
			read_log(str(a[1]), str(a[2]))
		"run":
			for tr in def.get("triggers", []):
				if tr.id == a[1]:
					fired[tr.id] = true
					await run(tr.get("do", []))
		"despawn":
			# gone in a flash (the Hunter showing itself, then vanishing)
			for e in G.enemies.duplicate():
				if is_instance_valid(e) and e.tag == str(a[1]):
					G.fx.explosion(e.global_position + Vector3(0, 1.0, 0))
					G.sfx.play("slowmo_out", e.global_position, 0.0, 0.0)
					G.enemies.erase(e)
					e.queue_free()
		"complete":
			G.main.level_complete()
		_:
			push_warning("story: unknown action %s" % str(a))


func _quest(id: String, text: String, kind: String) -> void:
	for q in quests:
		if q.id == id:
			q.text = text
			if G.hud:
				G.hud.message("UPDATED: " + text)
			return
	if pre_done.has(id):
		quests.append({"id": id, "text": text, "kind": kind, "done": true, "t": 0.0})
		return
	quests.append({"id": id, "text": text, "kind": kind, "done": false, "t": 0.0})
	G.sfx.play("armor", null, -6.0, 0.0)
	if G.hud:
		G.hud.message(("NEW QUEST: " if kind == "side" else "NEW OBJECTIVE: ") + text)


func _spawn(a: Array) -> void:
	var kind := str(a[1])
	var h := float(a[4]) if a.size() > 4 else 0.0
	var tag := str(a[5]) if a.size() > 5 else ""
	var opts: Array = a.slice(6) if a.size() > 6 else []
	var p: Vector3 = G.level.cell_center(int(a[2]), int(a[3])) + Vector3(0, h, 0)
	if opts.has("drop"):
		p.y += 5.0
	var e: Enemy = Ooze.new() if kind.begins_with("ooze") else Enemy.new()
	G.main.world.add_child(e)
	e.setup(kind, p)
	e.tag = tag
	if tag != "":
		flags["spawned_" + tag] = true
	if opts.has("alert") or opts.has("hunt"):
		e.alert()
	if opts.has("hunt") and G.alive_player():
		e.last_known = G.player.global_position
		e.disturbance = G.player.global_position
	G.main.total_enemies += 1


func _collapse(a: Array) -> void:
	G.sfx.play("explode", null, -6.0, 0.1)
	if G.alive_player():
		G.player.shake = 1.0
	var x0 := int(a[1])
	var z0 := int(a[2])
	var x1 := int(a[3])
	var z1 := int(a[4])
	for i in int(a[5]):
		var c := Vector2i(randi_range(x0, x1), randi_range(z0, z1))
		var p: Vector3 = G.level.cell_center(c.x, c.y) * Vector3(1, 0, 1) + Vector3(randf_range(-1, 1), G.level.ceil_h(c.x, c.y) - 0.6, randf_range(-1, 1))
		var pr := Prop.new()
		G.main.world.add_child(pr)
		pr.setup(["block", "block", "pipe", "crate"][randi() % 4], p)
		pr.global_position = p
		pr.linear_velocity = Vector3(randf_range(-1, 1), -4.0, randf_range(-1, 1))
		G.fx.debris(p, 6)


# ------------------------------------------------------------ dialogue ----

## TALK to an NPC: play the first talk entry whose conditions hold.
func talk(id: String) -> void:
	if busy:
		return
	var n = npcs.get(id)
	if n == null:
		return
	var nd: Dictionary = n.def
	var entries: Array = nd.get("talk", [])
	for i in entries.size():
		var en: Dictionary = entries[i]
		var key := "%s#%d" % [id, i]
		if en.get("once", false) and talk_used.has(key):
			continue
		if not cond(en.get("if")):
			continue
		talk_used[key] = true
		busy = true
		n.talk_t = 2.0
		await run(en.get("do", []))
		busy = false
		return


func read_log(title: String, text: String) -> void:
	logs_read[title] = true
	if G.hud:
		G.hud.show_log(title, text)


func skip_line() -> void:
	skip_req = true


## Active quests first (main before side), then recently finished ones.
func quest_lines() -> Array:
	var out: Array = []
	for kind in ["main", "side"]:
		for q in quests:
			if q.kind == kind and not q.done:
				out.append(q)
	for q in quests:
		if q.done and float(q.t) < 5.0:
			out.append(q)
	return out
