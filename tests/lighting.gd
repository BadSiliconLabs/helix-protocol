extends Node
## Lighting test: godot --headless res://tests/lighting.tscn

var fails := 0

func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	var saved: String = G.settings.light
	# ---- classic: baked only
	G.settings.light = "classic"
	G.main.start_game("ch1")
	await wait(0.4)
	var lv: Level = G.level
	ok(not lv.dynamic, "classic mode bakes everything")
	var real := 0
	for e in lv.lighting.lamps:
		if e.light is SpotLight3D:
			real += 1
	ok(real == 0, "classic mode has no lamp lights (%d)" % real)
	ok(lv.lighting.sun == null, "classic mode has no sun light")
	# ---- dynamic
	G.settings.light = "dynamic"
	G.main.start_game("ch1")
	await wait(0.6)
	lv = G.level
	var L: Lighting = lv.lighting
	ok(lv.dynamic, "dynamic mode")
	var spots := 0
	for e in L.lamps:
		if e.light is SpotLight3D:
			spots += 1
	ok(spots >= 20, "ceiling lamps are real spotlights (%d)" % spots)
	ok(L.sun != null and L.sun.light_cull_mask == lv.sky_bit(), "sun only lights the open-sky layer")
	# rooms: a lamp never lights a cell in another room nearby (no leaks through walls)
	var rooms := {}
	for v in lv.room:
		if v >= 0:
			rooms[v] = true
	ok(rooms.size() >= 6, "level split into rooms (%d)" % rooms.size())
	var leaks := 0
	for e in L.lamps:
		if not (e.light is SpotLight3D):
			continue
		var lp: Vector3 = (e.light as Node3D).global_position
		var lc := lv.world_to_cell(lp)
		var my_room: int = lv.room[lc.y * lv.w + lc.x]
		var mask: int = (e.light as Light3D).light_cull_mask
		for dz in range(-4, 5):
			for dx in range(-4, 5):
				var x := lc.x + dx
				var z := lc.y + dz
				if not lv.in_bounds(x, z) or lv.room[z * lv.w + x] < 0:
					continue
				if lv.room[z * lv.w + x] != my_room and (lv.layer_of_cell(x, z) & mask) != 0:
					leaks += 1
	ok(leaks == 0, "lamps can't light neighbouring rooms (%d leaking cells)" % leaks)
	var bad_layers := 0
	for c in lv.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial and c.layers & ~3 == 0:
			bad_layers += 1
	ok(bad_layers == 0, "every level mesh is on a room layer (%d not)" % bad_layers)
	# winding: front faces must face the room (lights use the face normal)
	var wrong := 0
	var checked := 0
	for c in lv.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial and (c as MeshInstance3D).mesh:
			var arr := (c as MeshInstance3D).mesh.surface_get_arrays(0)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in range(0, mini(v.size(), 60), 3):
				checked += 1
				if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(n[i]) > 0.0:
					wrong += 1
	ok(checked > 100 and wrong == 0, "level faces wound to face their normal (%d of %d wrong)" % [wrong, checked])
	# shadow budget
	await wait(0.6)
	var shadowed := 0
	for e in L.lamps:
		if e.light and (e.light as Light3D).shadow_enabled:
			shadowed += 1
	ok(shadowed >= 1 and shadowed <= L.shadow_budget, "only the nearest lamps cast shadows (%d, budget %d)" % [shadowed, L.shadow_budget])
	# flashlight
	var p: Player = G.player
	ok(not p.flashlight.visible, "flashlight starts off")
	p.toggle_flashlight()
	ok(p.flashlight.visible and p.flashlight.shadow_enabled, "flashlight toggles on, with shadows")
	p.toggle_flashlight()
	ok(not p.flashlight.visible, "flashlight toggles off")
	# muzzle light
	p.touch_fire = true
	var seen := false
	for i in 20:
		await get_tree().process_frame
		if p.muzzle_light.visible:
			seen = true
			break
	ok(seen, "firing lights up the muzzle")
	p.touch_fire = false
	await wait(0.3)
	ok(not p.muzzle_light.visible, "muzzle light goes out")
	# short-lived lights
	G.fx.explosion(p.global_position + Vector3(0, 0, -4))
	var lit := false
	for f in L.pool:
		if (f.light as OmniLight3D).visible and float(f.t) > 0.0:
			lit = true
	ok(lit, "explosions light the room")
	await wait(1.0)
	var still := 0
	for f in L.pool:
		if (f.light as OmniLight3D).visible:
			still += 1
	ok(still == 0, "flash lights fade out")
	# enemies: merged meshes, wardens carry a rifle light, right room layer
	var w: Enemy = null
	for e in G.enemies:
		if e.kind == "warden":
			w = e
			break
	var drawn := 0
	var stack: Array = [w.model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			drawn += 1
	# (vs ~45 separate boxes unmerged; arms now have elbow pivots and the rifle its own rig)
	ok(drawn <= 32, "warden draws as few merged meshes (%d)" % drawn)
	ok(w.gun_light != null and w.gun_light.is_visible_in_tree(), "warden has a rifle light")
	ok(w.cur_layer == lv.layer_at(w.global_position), "warden is on its room's layer")
	var pr: Prop = get_tree().get_nodes_in_group("props")[0]
	await wait(0.4)
	ok(pr.cur_layer == lv.layer_at(pr.global_position), "props are on their room's layer")
	G.settings.light = saved
	print("RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)
