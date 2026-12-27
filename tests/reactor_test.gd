extends Node
## Reactor Ring: the lift and every hostile are reachable, and the player
## can actually walk the whole route (detail brushes don't block it).
## godot --headless res://tests/reactor_test.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("reactor")
	await wait(1.0)
	var lv: Level = G.level
	var p: Player = G.player
	ok(lv.def.get("detail", []).size() > 150, "detail brushes (%d)" % lv.def.detail.size())
	var ex := Vector2i(-1, -1)
	for z in lv.h:
		for x in lv.w:
			if lv.ch(x, z) == "X":
				ex = Vector2i(x, z)
	var goal := lv.cell_center(ex.x, ex.y)
	var path := lv.find_path(p.global_position, goal)
	ok(path.size() > 20, "a route from the arrival lift to the east lift (%d points)" % path.size())
	var bad := 0
	for e in G.enemies:
		if lv.find_path(p.global_position, e.global_position).size() < 2:
			bad += 1
			print("unreachable: %s at cell %s" % [e.name, lv.world_to_cell(e.global_position)])
	ok(bad == 0, "every hostile is reachable (%d of %d not)" % [bad, G.enemies.size()])
	# walk it: steer along the path, re-planning from wherever we are
	G.god = true
	G.ai_off = true
	for e in G.enemies.duplicate():
		e.queue_free()
	var t := 0.0
	var stuck := 0.0
	var last := p.global_position
	var reached := false
	var furthest := 1e9
	while t < 150.0:
		var pp := lv.find_path(p.global_position, goal)
		var d := goal - p.global_position
		d.y = 0
		furthest = minf(furthest, d.length())
		if d.length() < 1.6 or G.main.state == "done":
			reached = true
			break
		var tgt := goal
		for qi in range(1 if pp.size() > 1 else 0, pp.size()):
			var q: Vector3 = pp[qi]
			var dq: Vector3 = q - p.global_position
			dq.y = 0
			if dq.length() > 0.9:
				tgt = q
				break
		var v := tgt - p.global_position
		p.yaw = atan2(-v.x, -v.z)
		p.rotation.y = p.yaw
		p.touch_move = Vector2(0, -1)
		await wait(0.25)
		t += 0.25
		if int(t * 4) % 20 == 0:
			print("t %.0f cell %s y %.1f" % [t, lv.world_to_cell(p.global_position), p.global_position.y])
		if p.global_position.distance_to(last) < 0.2:
			stuck += 0.25
			if stuck > 4.0:
				print("stuck at %s (cell %s)" % [p.global_position, lv.world_to_cell(p.global_position)])
				break
		else:
			stuck = 0.0
		last = p.global_position
	p.touch_move = Vector2.ZERO
	ok(reached, "walked from the arrival lift to the east lift in %.0f s (closest %.1f m)" % [t, furthest])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
