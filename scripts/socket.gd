class_name Socket
extends Node3D
## A power-cell socket. Drop a power cell (carry it with the tether) close
## to it and it snaps in; pull it out with the tether. Sets story flags
## "<id>_in" / "<id>_out". A "keep" socket never lets go once filled.

var id := ""
var keep := false
var holds: Prop = null
var t := 0.0
var glow: MeshInstance3D
var glow_on: Material
var glow_off: Material


func setup(d: Dictionary) -> void:
	id = str(d.id)
	keep = d.get("keep", false)
	position = G.level.cell_center(int(d.x), int(d.z)) + Vector3(0, float(d.get("h", 0.0)), 0)
	add_to_group("fixtures")
	var amb: Color = G.level.sample_light(position + Vector3(0, 1, 0)) * 1.2
	var base := MeshInstance3D.new()
	base.mesh = TexGen.bevel_box(Vector3(0.75, 0.14, 0.75), 0.03, 4.0)
	base.material_override = TexGen.lit_mat("metal", Color(0.5, 0.52, 0.55), amb)
	base.position.y = 0.07
	add_child(base)
	for sx in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = TexGen.bevel_box(Vector3(0.1, 0.55, 0.5), 0.02, 4.0)
		post.material_override = base.material_override
		post.position = Vector3(sx * 0.3, 0.35, 0)
		add_child(post)
	glow_on = TexGen.glow_mat(Color(0.4, 1.0, 0.7))
	glow_off = TexGen.glow_mat(Color(1.0, 0.35, 0.2))
	glow = MeshInstance3D.new()
	glow.mesh = TexGen.bevel_box(Vector3(0.42, 0.03, 0.42), 0.005, 4.0)
	glow.material_override = glow_off
	glow.position.y = 0.15
	add_child(glow)
	Lighting.apply_layer(self, G.level.layer_at(position + Vector3(0, 1, 0)))
	if d.get("filled", false):
		var pr := Prop.new()
		G.main.world.add_child.call_deferred(pr)
		pr.setup("cell", position)
		_seat.call_deferred(pr, true)


func snap_point() -> Vector3:
	return global_position + Vector3(0, 0.15 + 0.32, 0)


func _seat(pr: Prop, quiet := false) -> void:
	holds = pr
	pr.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	pr.freeze = true
	pr.linear_velocity = Vector3.ZERO
	pr.global_transform = Transform3D(Basis(), snap_point())
	glow.material_override = glow_on
	if keep:
		# locked in for good: the tether can't find it any more
		pr.collision_layer = 0
		pr.remove_from_group("props")
	if not quiet:
		G.sfx.play("checkpoint", global_position, 0.0, 0.0)
		G.fx.sparks(snap_point(), Vector3.UP, 12)
		if G.story:
			G.story.set_flag(id + "_in")


func _physics_process(dt: float) -> void:
	t -= dt
	if t > 0.0:
		return
	t = 0.1
	if holds != null:
		if not is_instance_valid(holds) or holds.held or holds.global_position.distance_to(snap_point()) > 0.4:
			holds = null
			glow.material_override = glow_off
			G.sfx.play("tether_grab", global_position, 0.0, 0.0)
			if G.story:
				G.story.set_flag(id + "_out")
		return
	for n in get_tree().get_nodes_in_group("props"):
		var pr := n as Prop
		if pr == null or pr.kind != "cell" or pr.held or pr.freeze:
			continue
		if pr.global_position.distance_to(snap_point()) < 1.0:
			_seat(pr)
			return
