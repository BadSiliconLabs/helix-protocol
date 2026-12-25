extends Node
## Chapter 1 (redrawn): the evac lift and every hostile can be reached.
## godot --headless res://tests/ch1_route.tscn
var fails := 0
func ok(c: bool, w: String) -> void:
	print(("PASS " if c else "FAIL ") + w)
	if not c:
		fails += 1
func _ready() -> void:
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.3).timeout
	G.main.start_game("ch1")
	await get_tree().create_timer(1.0).timeout
	var lv: Level = G.level
	var p: Player = G.player
	var ex := Vector2i(-1, -1)
	for z in lv.h:
		for x in lv.w:
			if lv.ch(x, z) == "X":
				ex = Vector2i(x, z)
	var path := lv.find_path(p.global_position, lv.cell_center(ex.x, ex.y))
	ok(path.size() > 20, "a route from the lab to the evac lift (%d points)" % path.size())
	var bad := 0
	for e in G.enemies:
		if lv.find_path(p.global_position, e.global_position).size() < 2:
			bad += 1
	ok(bad == 0, "every hostile is reachable (%d of %d not)" % [bad, G.enemies.size()])
	var wins := lv._windows.size()
	var sky := lv._skylights.size()
	ok(wins > 0 and sky > 0, "windows (%d) and skylights (%d)" % [wins, sky])
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit()
