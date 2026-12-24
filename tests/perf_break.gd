extends Node
## What's being drawn: visible geometry by owner, with surface counts.
## godot --resolution 1280x720 res://tests/perf_break.tscn -- <level>
func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func _owner_kind(n: Node) -> String:
	var p := n
	while p:
		if p is Enemy:
			return "enemy:" + str((p as Enemy).kind)
		if p is Prop:
			return "prop"
		if p is Pickup:
			return "pickup"
		if p is Lighting:
			return "lighting"
		if p is Level:
			break
		var sc = p.get_script()
		if sc and (sc as Script).get_global_name() != "" and (sc as Script).get_global_name() not in ["Main"]:
			return (sc as Script).get_global_name()
		p = p.get_parent()
	var par := n.get_parent()
	if par is Level:
		return "level:" + (str((n as MeshInstance3D).material_override.resource_name) if n is MeshInstance3D and (n as MeshInstance3D).material_override else n.get_class())
	return "level:" + par.get_class()
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	G.no_autopause = true
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	G.main.start_game(a[0] if a.size() > 0 else "island")
	await wait(2.0)
	var cam := get_viewport().get_camera_3d()
	var fr := cam.get_frustum()
	var tally := {}
	var tri := {}
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh == null:
			continue
		var aabb := gi.global_transform * gi.get_aabb()
		var inside := true
		for pl in fr:
			var pos := aabb.get_support(pl.normal)
			if pl.is_point_over(aabb.get_support(-pl.normal)) and pl.is_point_over(pos):
				inside = false
				break
		if not inside:
			continue
		if gi.visibility_range_end > 0.0 and cam.global_position.distance_to(aabb.get_center()) > gi.visibility_range_end:
			continue
		var k := _owner_kind(gi)
		var surf := 1
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			surf = (gi as MeshInstance3D).mesh.get_surface_count()
		elif gi is MultiMeshInstance3D:
			k += "(mm)"
		tally[k] = tally.get(k, 0) + surf
		var tris := 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var msh: Mesh = (gi as MeshInstance3D).mesh
			for si in msh.get_surface_count():
				var arr := msh.surface_get_arrays(si)
				var ix = arr[Mesh.ARRAY_INDEX]
				tris += (ix.size() if ix != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			if gi is MeshInstance3D and (gi as MeshInstance3D).material_override:
				k = k + " " + str((gi as MeshInstance3D).material_override.get_meta("tname", ""))
		tri[k] = tri.get(k, 0) + tris
	var ks := tally.keys()
	ks.sort_custom(func(x, y): return tally[x] > tally[y])
	for k in ks.slice(0, 12):
		print("%5d  %s" % [tally[k], k])
	var tk := tri.keys()
	tk.sort_custom(func(x, y): return tri[x] > tri[y])
	for k in tk.slice(0, 14):
		print("tris %7d  %s" % [tri[k], k])
	get_tree().quit()
