class_name Squad
extends Node
## The squad layer over the Wardens' individual planners (F.E.A.R. style).
##
## Every so often it looks at all the humans and hands out orders, which the
## agents' own planners then work out how to carry out:
##   help  - the nearest able teammate goes to unpin / drag a wounded ally
##   flank - one soldier circles to the side of the player while the rest
##           keep him busy from the front
## It also keeps track of claimed cover spots and voices the radio chatter
## (shown as subtitles): the callouts are driven by the behaviour, so what you
## hear is what they're actually doing.

const LINES := {
	"contact": ["CONTACT!", "THERE HE IS!", "TARGET SIGHTED!", "EYES ON TARGET!"],
	"creature": ["CREATURE! OPEN FIRE!", "MUTANT INCOMING!", "KILL THAT THING!"],
	"flank": ["FLANKING!", "MOVING TO FLANK!", "I'LL GO AROUND!"],
	"cover": ["TAKING COVER!", "MOVING TO COVER!", "GET DOWN!"],
	"reload": ["RELOADING!", "CHANGING MAG!", "COVER ME, RELOADING!"],
	"grenade": ["GRENADE OUT!", "FIRE IN THE HOLE!", "FRAG OUT!"],
	"lost": ["LOST VISUAL!", "WHERE DID HE GO?", "I DON'T SEE HIM!"],
	"pinned": ["I'M PINNED! GET ME OFF THIS WALL!", "I'M STUCK! HELP ME!", "AAGH! I CAN'T MOVE!"],
	"pinned_fire": ["COVERING FIRE!", "I CAN STILL SHOOT!", "COME ON THEN!"],
	"help_coming": ["HOLD ON, I'M COMING!", "I'VE GOT YOU!", "MOVING TO HIM!"],
	"unpin": ["HOLD STILL!", "THIS IS GONNA HURT!", "PULLING IT OUT!"],
	"drag": ["MAN DOWN! PULLING HIM OUT!", "I'VE GOT HIM, COVER ME!", "DRAGGING HIM TO COVER!"],
	"scream": ["AAAAAGH!", "MY ARM! MY ARM!", "OH GOD! OH GOD!", "IT'S GONE! IT'S GONE!"],
	"passout": ["...", "I CAN'T... FEEL...", "MEDIC..."],
	"man_down": ["MAN DOWN!", "WE LOST ONE!", "HE'S DOWN!"],
	"spear": ["WHAT THE HELL WAS THAT?!", "WATCH THE PIPES!", "HE'S THROWING STUFF!"],
	"freed": ["I'M OFF! THANKS!", "GOD, THAT HURT.", "BACK IN THE FIGHT!"],
	"tough": ["IT'S JUST AN ARM!", "I'M STILL IN THIS!", "THAT ALL YOU GOT?!"],
	"panic": ["HE'S DEAD! HE'S DEAD!", "I'M NOT DYING HERE!", "FALL BACK! FALL BACK!"],
	"shield_lost": ["MY SHIELD!", "I'M EXPOSED!", "IT TOOK MY SHIELD!"],
	"self_free": ["RRAAGH! I'M LOOSE!", "GET... THIS... OUT!", "I'M FREE! I'M FREE!"],
	"grabbed": ["IT'S GOT ME! IT'S GOT ME!", "PUT ME DOWN! PUT ME DOWN!", "NO NO NO NO!"],
	"body": ["IT'S THROWING OUR GUYS!", "INCOMING BODY!", "IT'S USING HIM AS A ROCK!"],
}
## always worth hearing, whoever is talking
const URGENT := ["scream", "pinned", "panic", "man_down", "self_free", "tough", "grabbed", "body"]

var t := 0.0
## cover cell (Vector2i) -> agent
var claimed := {}
var line_cd := {}
var agent_cd := {}
var next_id := 1


func _ready() -> void:
	G.squad = self


func _exit_tree() -> void:
	if G.squad == self:
		G.squad = null


func register(e: Enemy) -> int:
	next_id += 1
	return next_id - 1


func claim(e: Enemy, cell: Vector2i) -> void:
	for c in claimed.keys():
		if claimed[c] == e:
			claimed.erase(c)
	claimed[cell] = e


func claimed_except(e: Enemy) -> Dictionary:
	var out := {}
	for c in claimed:
		var o = claimed[c]
		if o != e and is_instance_valid(o) and o.alive and o.state == "normal":
			out[c] = true
	return out


## Radio chatter: rate-limited per line and per soldier, only when you're
## close enough to hear it.
func say(e: Enemy, key: String) -> void:
	if not LINES.has(key) or not G.alive_player():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(line_cd.get(key, 0.0)) or now < float(agent_cd.get(e, 0.0)):
		return
	if e.global_position.distance_to(G.player.global_position) > 34.0:
		return
	# quiet types talk less
	if not URGENT.has(key) and randf() > float(e.trt("chatty", 1.0)):
		return
	line_cd[key] = now + (1.2 if key == "scream" else 3.0)
	agent_cd[e] = now + 2.2
	var opts: Array = LINES[key]
	var text: String = opts[randi() % opts.size()]
	G.sfx.play("radio", e.global_position + Vector3(0, 1.6, 0), -6.0, 0.15)
	if G.hud:
		G.hud.subtitle("WARDEN-%d" % e.id, text, Color(1.0, 0.45, 0.35) if key in ["scream", "pinned", "passout", "grabbed"] else Color(0.85, 0.9, 0.8))


func _physics_process(dt: float) -> void:
	t -= dt
	if t > 0.0:
		return
	t = 0.6
	var humans: Array = []
	for e in G.enemies:
		if is_instance_valid(e) and e.alive and e.kind == "warden":
			humans.append(e)
	_assign_help(humans)
	_assign_flank(humans)


func _able(e: Enemy) -> bool:
	return e.state == "normal" and e.alerted


## Wounded allies (pinned or downed): send the nearest able teammate.
func _assign_help(humans: Array) -> void:
	for w in humans:
		if w.state != "pinned" and w.state != "downed":
			continue
		if w.state == "downed" and w.conscious and randf() < 0.0:
			continue
		var has_helper := false
		for o in humans:
			if o != w and o.squad_order.get("ally") == w:
				has_helper = true
				break
		if has_helper:
			continue
		var best: Enemy = null
		var bd := 26.0
		for o in humans:
			if o == w or not _able(o) or o.squad_order.get("type", "") == "help":
				continue
			# loyalty runs with nerve: cowards rarely volunteer
			if float(o.trt("bravery")) < 0.25 and o.under_fire_t > 0.0:
				continue
			var d: float = o.global_position.distance_to(w.global_position)
			if d < bd and not G.level.find_path(o.global_position, w.global_position).is_empty():
				bd = d
				best = o
		if best:
			best.squad_order = {"type": "help", "ally": w}


## One soldier circles around the side while the others hold the front.
func _assign_flank(humans: Array) -> void:
	if not G.alive_player():
		return
	var engaged: Array = humans.filter(func(e): return _able(e) and e.armed and e.threat == G.player)
	var bold: Array = engaged.filter(func(e): return float(e.trt("bravery")) > 0.35)
	if engaged.size() < 2:
		return
	for e in engaged:
		if e.squad_order.get("type", "") == "flank":
			return
	var pp: Vector3 = G.player.global_position
	var centre := Vector3.ZERO
	for e in engaged:
		centre += e.global_position
	centre /= engaged.size()
	var front := (pp - centre)
	front.y = 0.0
	front = front.normalized()
	var side := Vector3(-front.z, 0, front.x)
	var best: Enemy = null
	var best_pt := Vector3.ZERO
	var bd := INF
	for sgn in [1.0, -1.0]:
		var pt: Vector3 = pp + side * float(sgn) * 7.0 - front * 1.5
		var c: Vector2i = G.level.world_to_cell(pt)
		if not G.level.walkable(c):
			continue
		pt = G.level.cell_center(c.x, c.y)
		for e in bold:
			var d: float = e.global_position.distance_to(pt)
			if d < bd and not G.level.find_path(e.global_position, pt).is_empty():
				bd = d
				best = e
				best_pt = pt
	if best and bd < 22.0:
		best.squad_order = {"type": "flank", "point": best_pt}
