extends Node
## Spectator arena: does a big fight break out, and what happens in it?
## godot --headless res://tests/arena_live.tscn
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game("arena")
	await wait(0.5)
	print("ghost %s spectator %s" % [G.ghost, G.spectator])
	var seen := {}
	for step in 18:
		await wait(5.0)
		var alive := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive)
		var fam := {"warden": 0, "husk": 0}
		var alerted := 0
		for e in alive:
			fam[e.kind] += 1
			if e.alerted:
				alerted += 1
			seen[e.state] = true
			if e.state == "pinned":
				seen["pinned_" + e.kind] = true
			if e.carry_body != null:
				seen["brute_carrying"] = true
		var flying := 0
		for p in get_tree().get_nodes_in_group("props"):
			if p.spear_t > 0.0 and p.natural:
				flying += 1
		print("t=%2ds soldiers %d monsters %d alerted %d corpses %d" % [(step + 1) * 5, fam.warden, fam.husk, alerted, get_tree().get_nodes_in_group("ragdolls").size()])
	print("STATES SEEN: ", seen.keys())
	for e in G.enemies:
		if is_instance_valid(e) and e.alive:
			var th = e.threat
			print("  %s/%s at %s y%.1f state %s threat %s vis %s path %d" % [e.kind, e.variant, G.level.world_to_cell(e.global_position), e.global_position.y, e.state, (th.variant if th is Enemy else str(th)) if th else "-", e.threat_visible, e.nav_path.size()])
	var mons := G.enemies.filter(func(e): return is_instance_valid(e) and e.alive and e.kind == "husk")
	await wait(1.0)
	for e in mons:
		if is_instance_valid(e) and e.alive and e.velocity.length() < 0.2:
			var hits := []
			for i in e.get_slide_collision_count():
				var o = e.get_slide_collision(i).get_collider()
				hits.append("%s%s" % [o.get_class(), ("/" + o.kind + (" frozen" if o.freeze else "") + (" mass %.0f" % o.mass)) if o is Prop else (" " + str(o.name))])
			print("STUCK %s at %s touching %s" % [e.variant, e.global_position.snapped(Vector3.ONE * 0.1), hits])
	get_tree().quit()
