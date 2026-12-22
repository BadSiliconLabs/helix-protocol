class_name Terminal
extends StaticBody3D
## A data log: a console with a glowing screen. USE to read it.

var title := ""
var text := ""
var screen: MeshInstance3D
var t := 0.0


func setup(c: Vector2i, yaw: float, ttl: String, body: String) -> void:
	title = ttl
	text = body
	position = G.level.cell_center(c.x, c.y)
	rotation.y = yaw
	collision_layer = G.L_WORLD
	collision_mask = 0
	add_to_group("interact")
	add_to_group("fixtures")
	var amb: Color = G.level.sample_light(position + Vector3(0, 1, 0)) * 1.2
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 1.1, 0.5)
	cs.shape = bs
	cs.position.y = 0.55
	add_child(cs)
	_part(Vector3(0.8, 0.9, 0.5), Vector3(0, 0.45, 0), TexGen.lit_mat("metal", Color(0.55, 0.58, 0.6), amb))
	_part(Vector3(0.7, 0.45, 0.08), Vector3(0, 1.15, 0.12), TexGen.lit_mat("gunmetal", Color(0.3, 0.32, 0.34), amb))
	_part(Vector3(0.7, 0.06, 0.32), Vector3(0, 0.93, -0.05), TexGen.lit_mat("gunmetal", Color(0.25, 0.26, 0.27), amb))
	screen = _part(Vector3(0.6, 0.36, 0.02), Vector3(0, 1.15, 0.07), TexGen.glow_mat(Color(0.35, 1.0, 0.75)))
	Lighting.apply_layer(self, G.level.layer_at(position + Vector3(0, 1, 0)))


func _part(s: Vector3, p: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.bevel_box(s, 0.02, 4.0)
	mi.material_override = m
	mi.position = p
	add_child(mi)
	return mi


func _process(dt: float) -> void:
	t += dt
	# unread logs blink
	var read: bool = G.story != null and G.story.logs_read.has(title)
	screen.visible = read or fmod(t, 1.2) < 0.9


func interact_label() -> String:
	return "READ: " + title


func interact_short() -> String:
	return "READ"


func can_interact() -> bool:
	return true


func interact() -> void:
	if G.story:
		G.story.read_log(title, text)
