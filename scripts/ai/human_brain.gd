class_name HumanBrain
extends RefCounted
## F.E.A.R.-style brain for human enemies (Wardens).
##
##   working memory (Enemy.threat / threat_visible / mem, filled by sensors)
##   -> goal selection (highest relevance, with a little hysteresis)
##   -> Goap.plan() over the actions whose procedural checks pass right now
##   -> executor runs one action at a time; an action can fail, which replans
##
## Every action boils down to F.E.A.R.'s three states: go somewhere (Enemy's
## A* navigation), play an "animation" (a timed pose: reload, throw, unpin) or
## use something (a pinned or downed ally). The squad layer (Squad) adds
## orders on top: flank this point, help that ally.

var a: Enemy
var goal_name := ""
var goal_rel := 0.0
var plan: Array = []
var step := 0
var act_t := 0.0
var think_t := 0.0
var cover := {}
var phase := 0
var phase_t := 0.0
var strafe := 1.0
var safe_point := Vector3.INF
var reloc := Vector3.INF

const GOALS := {
	"kill": {"target_dead": true},
	"cover": {"in_cover": true},
	"help": {"ally_helped": true},
	"investigate": {"area_searched": true},
	"idle": {"idle": true},
}


func _init(agent: Enemy) -> void:
	a = agent
	strafe = 1.0 if randf() < 0.5 else -1.0


# ------------------------------------------------------------ world state ----

func _ally():
	var al = a.squad_order.get("ally")
	if al != null and is_instance_valid(al) and al.alive and (al.state == "pinned" or al.state == "downed" \
			or (al.state == "dragged" and al.dragger == a)):
		return al
	return null


func facts() -> Dictionary:
	var al = _ally()
	return {
		"has_target": a.threat != null,
		"target_visible": a.threat_visible,
		"in_cover": not cover.is_empty() and a.flat_dist(cover.pos) < 0.9,
		"weapon_loaded": a.mag > 0,
		"armed": a.armed,
		"has_grenade": a.grenades > 0,
		"at_ally": al != null and a.flat_dist(al.global_position) < 1.5,
		"fresh_spot": a.shots_here < 2,
	}


func _relevance(g: String) -> float:
	match g:
		"help":
			if _ally() == null:
				return 0.0
			# cowards won't run out under fire to save anyone
			var brave: float = a.trt("bravery")
			return 0.95 if (a.under_fire_t <= 0.0 or brave > 0.4) else 0.5
		"cover":
			if a.has_shield:
				return 0.0
			if a.panic_t > 0.0:
				return 0.99
			if a.threat == null or not a.armed:
				return 0.0
			var f := facts()
			if f.in_cover:
				return 0.0
			var br: float = a.trt("bravery")
			if a.under_fire_t > 0.0:
				# the brave keep pushing (kill is 0.8), the timid dive for cover
				return lerpf(0.95, 0.7, br)
			return 0.75 if a.hp < lerpf(40.0, 20.0, br) else 0.0
		"kill":
			if a.threat == null:
				return 0.0
			return 0.8 if a.threat_visible else 0.7
		"investigate":
			return 0.45 if a.alerted and a.threat == null and a.disturbance != Vector3.INF else 0.0
		_:
			return 0.1


## Actions usable right now (procedural preconditions checked here).
func _actions() -> Array:
	var out: Array = []
	var t = a.threat
	var td: float = a.flat_dist(a.threat_pos()) if t != null else 99.0
	if a.armed and a.variant == "marksman":
		# snipe from where he is, then move to a new vantage point
		out.append({"name": "snipe", "pre": {"weapon_loaded": true, "target_visible": true, "fresh_spot": true}, "eff": {"target_dead": true}, "cost": 1.5})
		out.append({"name": "relocate", "pre": {}, "eff": {"fresh_spot": true, "target_visible": true}, "cost": 2.0})
		out.append({"name": "reload", "pre": {}, "eff": {"weapon_loaded": true}, "cost": 1.0})
	elif a.armed and a.has_shield:
		# the shield is his cover: he just keeps pushing in, firing
		out.append({"name": "attack", "pre": {"weapon_loaded": true, "target_visible": true}, "eff": {"target_dead": true}, "cost": 1.5})
		out.append({"name": "reload", "pre": {}, "eff": {"weapon_loaded": true}, "cost": 1.0})
	elif a.armed:
		var brave: float = a.trt("bravery")
		out.append({"name": "attack", "pre": {"weapon_loaded": true, "target_visible": true}, "eff": {"target_dead": true}, "cost": 3.0 + (1.0 - brave) * 2.5})
		out.append({"name": "reload", "pre": {}, "eff": {"weapon_loaded": true}, "cost": 1.0})
		if t != null:
			if cover.is_empty() or a.flat_dist(cover.pos) > 0.9:
				var c: Dictionary = G.level.find_cover(a.global_position, a.threat_pos(), 5, G.squad.claimed_except(a))
				if not c.is_empty():
					cover = c
			if not cover.is_empty():
				out.append({"name": "goto_cover", "pre": {}, "eff": {"in_cover": true}, "cost": 1.5 + a.flat_dist(cover.pos) / 6.0})
				out.append({"name": "attack_cover", "pre": {"weapon_loaded": true, "in_cover": true}, "eff": {"target_dead": true}, "cost": 2.0})
		if t != null and not a.threat_visible and a.grenades > 0 and td > 5.0 and td < 20.0 and a.time - a.threat_seen_t() < 8.0:
			out.append({"name": "grenade", "pre": {"has_grenade": true}, "eff": {"target_dead": true}, "cost": 2.5})
	if t != null:
		var flank: bool = a.squad_order.get("type", "") == "flank"
		var adv := 1.0 if a.has_shield else 3.5 - float(a.trt("bravery"))
		out.append({"name": "flank" if flank else "advance", "pre": {}, "eff": {"target_visible": true}, "cost": 2.0 if flank else adv})
		if td < 2.2:
			out.append({"name": "melee", "pre": {}, "eff": {"target_dead": true}, "cost": 1.0})
		elif not a.armed:
			out.append({"name": "rush", "pre": {}, "eff": {"target_dead": true}, "cost": 3.0})
	var al = _ally()
	if al != null:
		out.append({"name": "goto_ally", "pre": {}, "eff": {"at_ally": true}, "cost": 1.0})
		out.append({"name": "unpin" if al.state == "pinned" else "drag", "pre": {"at_ally": true}, "eff": {"ally_helped": true}, "cost": 1.0})
	out.append({"name": "search", "pre": {}, "eff": {"area_searched": true}, "cost": 1.0})
	out.append({"name": "idle", "pre": {}, "eff": {"idle": true}, "cost": 1.0})
	return out


# ---------------------------------------------------------------- update ----

## Returns the move vector for this frame (the Enemy integrates it).
func update(dt: float) -> Vector3:
	think_t -= dt
	if think_t <= 0.0 or plan.is_empty() or step >= plan.size():
		think_t = 0.45
		var best := "idle"
		var br := 0.1
		for g in GOALS:
			var r := _relevance(g)
			if r > br:
				br = r
				best = g
		# hysteresis: don't flip-flop between close goals
		var cur_r := _relevance(goal_name) + (0.06 if goal_name != "" else 0.0)
		if best != goal_name and br > cur_r or plan.is_empty() or step >= plan.size():
			_replan(best, br)
	if plan.is_empty() or step >= plan.size():
		return Vector3.ZERO
	var act: Dictionary = plan[step]
	act_t += dt
	var res: Array = _run(act.name, dt)
	var status: int = res[0]
	if status == 1:
		step += 1
		act_t = 0.0
		phase = 0
		phase_t = 0.0
		if step < plan.size():
			_begin(plan[step].name)
	elif status == -1:
		plan = []
	return res[1]


func _replan(g: String, rel: float) -> void:
	goal_name = g
	goal_rel = rel
	plan = Goap.plan(facts(), GOALS[g], _actions())
	step = 0
	act_t = 0.0
	phase = 0
	phase_t = 0.0
	if not plan.is_empty():
		_begin(plan[0].name)


func _begin(n: String) -> void:
	a.crouched = false
	a.aim_t = 0.0
	reloc = Vector3.INF
	match n:
		"goto_cover":
			G.squad.claim(a, cover.cell)
			if a.under_fire_t > 0.0 or randf() < 0.3:
				a.say("cover")
		"reload":
			if randf() < 0.6:
				a.say("reload")
		"flank":
			a.say("flank")
		"grenade":
			a.say("grenade")
		"goto_ally":
			var al = _ally()
			if al:
				a.say("help_coming")
		"unpin":
			a.say("unpin")
		"drag":
			a.say("drag")
			safe_point = Vector3.INF


## Run one action: returns [status (1 done, 0 running, -1 failed), move].
func _run(n: String, dt: float) -> Array:
	var t = a.threat
	var tp: Vector3 = a.threat_pos() if t != null else Vector3.ZERO
	match n:
		"idle":
			if a.threat != null or _ally() != null or (a.alerted and a.disturbance != Vector3.INF):
				return [-1, Vector3.ZERO]
			return [0, Vector3.ZERO]
		"snipe":
			if t == null or a.mag <= 0 or not a.threat_visible:
				a.aim_t = 0.0
				return [-1, Vector3.ZERO]
			if a.aim_t < 0.0:
				# after the shot: work the bolt
				a.aim_t = minf(a.aim_t + dt * 0.8, 0.0) if a.aim_t < -0.05 else 0.001
				return [1 if a.aim_t >= 0.0 else 0, Vector3.ZERO]
			if a.aim_t == 0.0:
				a.aim_t = 0.001
			a.snipe_tick(t, dt)
			return [0, Vector3.ZERO]
		"relocate":
			if reloc == Vector3.INF:
				reloc = _vantage_point()
			a.move_to(reloc)
			var mv: Vector3 = a.nav_move()
			if a.nav_arrived or a.nav_failed or act_t > 12.0:
				a.shots_here = 0
				return [1, Vector3.ZERO]
			return [0, mv]
		"attack":
			if t == null or a.mag <= 0:
				return [-1, Vector3.ZERO]
			if not a.threat_visible:
				return [-1 if act_t > 1.0 else 0, Vector3.ZERO]
			a.face_point(tp)
			a.try_burst()
			if a.has_shield:
				# steady push straight at the target behind the shield
				var td2 := a.flat_dist(tp)
				var tod := tp - a.global_position
				tod.y = 0.0
				return [0, tod.normalized() * (0.6 if td2 > 4.0 else 0.0)]
			if act_t > 5.0:
				return [-1, Vector3.ZERO]
			var to := tp - a.global_position
			to.y = 0.0
			var d := to.length()
			var dir := to / maxf(d, 0.01)
			var side := Vector3(-dir.z, 0, dir.x) * strafe
			phase_t -= dt
			if phase_t <= 0.0:
				phase_t = randf_range(1.0, 2.2)
				strafe = -strafe
			if d > 15.0:
				return [0, dir]
			if d < 5.0:
				return [0, -dir * 0.8 + side * 0.5]
			return [0, side * 0.7]
		"goto_cover":
			if cover.is_empty():
				return [-1, Vector3.ZERO]
			a.move_to(cover.pos)
			var mv: Vector3 = a.nav_move()
			if t != null and a.threat_visible:
				a.face_point(tp)
				a.try_burst()
			if a.flat_dist(cover.pos) < 0.7:
				return [1, Vector3.ZERO]
			if a.nav_failed or act_t > 9.0:
				cover = {}
				return [-1, Vector3.ZERO]
			return [0, mv]
		"attack_cover":
			if cover.is_empty() or t == null or a.mag <= 0:
				a.crouched = false
				return [-1, Vector3.ZERO]
			# compromised: the threat can see us crouched here
			phase_t -= dt
			if int(act_t * 2.0) != int((act_t - dt) * 2.0):
				if G.level._sees(tp + Vector3(0, 1.5, 0), cover.pos + Vector3(0, 0.9, 0)):
					cover = {}
					a.crouched = false
					return [-1, Vector3.ZERO]
			if a.flat_dist(tp) > 26.0 or act_t > 14.0:
				a.crouched = false
				return [-1, Vector3.ZERO]
			match phase:
				0:
					# hide
					a.crouched = true
					a.face_point(tp)
					if phase_t <= 0.0:
						phase = 1
						phase_t = 3.0
					return [0, (cover.pos - a.global_position) * Vector3(1, 0, 1) * 2.0]
				1:
					# peek: stand up (half cover) or step out
					a.crouched = false
					a.face_point(tp)
					var pk: Vector3 = cover.peek
					if a.flat_dist(pk) > 0.4:
						a.move_to(pk)
						if phase_t <= 0.0:
							phase = 0
							phase_t = randf_range(1.0, 2.0)
						return [0, a.nav_move()]
					if a.threat_visible:
						a.try_burst()
					if phase_t <= 0.0 or (a.burst == 0 and a.fire_t > 0.6 and phase_t < 2.2):
						phase = 0
						phase_t = randf_range(1.0, 2.2)
					return [0, Vector3.ZERO]
		"reload":
			a.crouched = not cover.is_empty() and a.flat_dist(cover.pos) < 0.9
			a.reload_pose = act_t
			if act_t > 1.8:
				a.mag = Enemy.MAG
				a.reload_pose = -1.0
				return [1, Vector3.ZERO]
			return [0, Vector3.ZERO]
		"advance", "flank":
			if t == null:
				return [-1, Vector3.ZERO]
			if a.threat_visible and act_t > 0.3:
				return [1, Vector3.ZERO]
			var goal: Vector3 = a.squad_order.get("point", a.mem_pos(t)) if n == "flank" else a.mem_pos(t)
			a.move_to(goal)
			var mv: Vector3 = a.nav_move()
			if a.nav_arrived or a.nav_failed or act_t > 12.0:
				if n == "flank":
					a.squad_order = {}
				if not a.threat_visible:
					a.lose_threat()
				return [-1, Vector3.ZERO]
			return [0, mv]
		"grenade":
			a.face_point(a.mem_pos(t) if t != null else a.global_position)
			if act_t > 0.55:
				a.throw_grenade(a.mem_pos(t) if t != null else a.global_position)
				return [1, Vector3.ZERO]
			return [0, Vector3.ZERO]
		"melee":
			if t == null:
				return [-1, Vector3.ZERO]
			a.face_point(tp)
			var r: int = a.melee_tick(t, dt)
			return [r, Vector3.ZERO]
		"rush":
			if t == null:
				return [-1, Vector3.ZERO]
			if a.flat_dist(tp) < 1.9:
				return [1, Vector3.ZERO]
			a.move_to(tp)
			a.face_point(tp)
			return [-1 if a.nav_failed or act_t > 10.0 else 0, a.nav_move()]
		"goto_ally":
			var al = _ally()
			if al == null:
				return [-1, Vector3.ZERO]
			if a.flat_dist(al.global_position) < 1.4:
				return [1, Vector3.ZERO]
			a.move_to(al.global_position)
			return [-1 if a.nav_failed or act_t > 14.0 else 0, a.nav_move()]
		"unpin":
			var al = _ally()
			if al == null or al.state != "pinned":
				return [1, Vector3.ZERO]
			a.face_point(al.global_position)
			a.reload_pose = act_t
			if act_t > 2.6:
				a.reload_pose = -1.0
				al.unpin(true)
				a.squad_order = {}
				return [1, Vector3.ZERO]
			return [0, Vector3.ZERO]
		"drag":
			var al = _ally()
			if al == null:
				return [1, Vector3.ZERO]
			if al.state == "downed":
				al.start_drag(a)
			if safe_point == Vector3.INF:
				safe_point = _safe_point()
			a.move_to(safe_point)
			var mv: Vector3 = a.nav_move()
			if a.nav_arrived or a.nav_failed or act_t > 10.0:
				al.end_drag()
				a.squad_order = {}
				return [1, Vector3.ZERO]
			return [0, mv * 0.45]
		"search":
			var p: Vector3 = a.disturbance
			if p == Vector3.INF:
				return [1, Vector3.ZERO]
			if a.threat != null:
				return [-1, Vector3.ZERO]
			a.move_to(p)
			var mv: Vector3 = a.nav_move()
			if a.nav_arrived or a.nav_failed or act_t > 14.0:
				if act_t > 2.0 and phase_t <= -2.5:
					a.disturbance = Vector3.INF
					return [1, Vector3.ZERO]
				phase_t -= dt
				a.model.rotation.y += dt * 1.2
				return [0, Vector3.ZERO]
			return [0, mv]
	return [-1, Vector3.ZERO]


## Marksman: a new spot within reach that sees the target, high up if possible.
func _vantage_point() -> Vector3:
	var lv: Level = G.level
	var best := a.global_position
	var bs := INF
	var tp: Vector3 = a.threat_pos() if a.threat != null else a.global_position
	var keys: Array = lv.nav_cells.keys()
	keys.shuffle()
	var tries := 0
	for c in keys:
		var cc: Vector2i = c
		var p := lv.cell_center(cc.x, cc.y)
		var d := Vector2(p.x - a.global_position.x, p.z - a.global_position.z).length()
		if d < 4.0 or d > 15.0:
			continue
		tries += 1
		if tries > 50:
			break
		for nd in lv.nav_cells[c]:
			var y := float(nd[1])
			var spot := p + Vector3(0, y, 0)
			if not lv._sees(spot + Vector3(0, 1.6, 0), tp):
				continue
			var score := d * 0.3 - (6.0 if y > 1.5 else 0.0) + randf() * 2.0
			if score < bs:
				bs = score
				best = spot
	return best


## Somewhere out of the threat's sight to drag a wounded ally to.
func _safe_point() -> Vector3:
	var t = a.threat
	if t != null:
		var c: Dictionary = G.level.find_cover(a.global_position, a.threat_pos(), 5, G.squad.claimed_except(a))
		if not c.is_empty():
			return c.pos
		var away: Vector3 = a.global_position - a.threat_pos()
		away.y = 0.0
		return a.global_position + away.normalized() * 6.0
	return a.global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
