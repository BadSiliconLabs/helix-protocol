class_name Goap
extends RefCounted
## Goal-Oriented Action Planning, after Jeff Orkin's F.E.A.R. planner.
##
## World state: a small Dictionary of bool facts ({"weapon_loaded": true, ...}).
## Action: {"name", "pre": {fact: value}, "eff": {fact: value}, "cost": float}.
## Procedural preconditions (is there a cover spot? can a grenade reach?) are
## checked by the caller before planning: it only passes usable actions in.
##
## plan() runs A* through world states (nodes) and actions (edges), cheapest
## total cost first, with "number of unmet goal facts" as the heuristic.
## Plans are short (1-4 steps), so this is cheap enough to run often.

const MAX_EXPANSIONS := 200


static func satisfies(state: Dictionary, want: Dictionary) -> bool:
	for k in want:
		if state.get(k, false) != want[k]:
			return false
	return true


static func _unmet(state: Dictionary, want: Dictionary) -> int:
	var n := 0
	for k in want:
		if state.get(k, false) != want[k]:
			n += 1
	return n


static func _key(state: Dictionary) -> String:
	var ks := state.keys()
	ks.sort()
	var out := ""
	for k in ks:
		if state[k]:
			out += str(k) + ";"
	return out


## Cheapest action sequence that turns `start` into a state meeting `goal`.
## Returns an Array of action dictionaries ([] = no plan, or already done).
static func plan(start: Dictionary, goal: Dictionary, actions: Array) -> Array:
	if satisfies(start, goal):
		return []
	var open: Array = [{"state": start, "g": 0.0, "f": float(_unmet(start, goal)), "path": []}]
	var seen := {_key(start): 0.0}
	var expansions := 0
	while not open.is_empty() and expansions < MAX_EXPANSIONS:
		# lowest f first (the open list stays tiny, a linear scan is fine)
		var bi := 0
		for i in open.size():
			if open[i].f < open[bi].f:
				bi = i
		var n: Dictionary = open[bi]
		open.remove_at(bi)
		expansions += 1
		if satisfies(n.state, goal):
			return n.path
		if (n.path as Array).size() >= 5:
			continue
		for a in actions:
			if not satisfies(n.state, a.pre):
				continue
			var s2: Dictionary = (n.state as Dictionary).duplicate()
			var changed := false
			for k in a.eff:
				if s2.get(k, false) != a.eff[k]:
					changed = true
				s2[k] = a.eff[k]
			if not changed:
				continue
			var g: float = n.g + float(a.cost)
			var key := _key(s2)
			if seen.has(key) and seen[key] <= g:
				continue
			seen[key] = g
			var path: Array = (n.path as Array).duplicate()
			path.append(a)
			open.append({"state": s2, "g": g, "f": g + _unmet(s2, goal), "path": path})
	return []
