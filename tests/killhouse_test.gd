extends Node
## Kill House: builds, every hostile is reachable, clearing it ends the round.
## godot --headless res://tests/killhouse_test.tscn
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
	G.main.start_game("killhouse")
	await wait(1.5)
	G.god = true
	var lv: Level = G.level
	var p: Player = G.player
	ok(G.enemies.size() >= 15, "the house is manned (%d)" % G.enemies.size())
	var unreach := 0
	for e in G.enemies:
		var path := lv.find_path(p.global_position, e.global_position)
		if path.size() < 2:
			unreach += 1
			print("  unreachable %s at %s" % [e.kind, lv.world_to_cell(e.global_position)])
	ok(unreach == 0, "every hostile can be reached (%d not)" % unreach)
	ok(G.main.state == "play", "the round is on")
	for e in G.enemies.duplicate():
		if is_instance_valid(e) and e.alive:
			e.take_damage(9999.0, e.global_position + Vector3(0, 1, 0), Vector3.FORWARD)
	await wait(3.0)
	ok(G.main.state == "done", "clearing the house ends the round (%s)" % G.main.state)
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
