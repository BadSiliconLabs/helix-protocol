class_name Spawner
extends StaticBody3D
## Sandbox spawner console. Shoot (or tether-punt) the console and it spawns
## its thing on the glowing pad in front of it.

const COOLDOWN := 0.6

var thing := "crate"
var facing := Vector3(0, 0, 1)
var cd := 0.0
var button: MeshInstance3D
var button_col := Color(0.4, 1.0, 0.85)
var flash_t := 0.0
var amb := Color(0.6, 0.6, 0.6)


func setup(t: String, cell_center: Vector3, dir: Vector2i) -> void:
	thing = t
	add_to_group("fixtures")
	facing = Vector3(dir.x, 0, dir.y).normalized()
	collision_layer = G.L_WORLD
	collision_mask = 0
	# sit back against the wall the console faces away from
	position = cell_center - facing * 0.75
	basis = Basis.looking_at(facing, Vector3.UP)
	amb = G.level.sample_light(cell_center) * 1.5 + Color(0.15, 0.15, 0.15)
	button_col = Color(1.0, 0.45, 0.3) if t == "warden" or t == "husk" else Color(0.4, 1.0, 0.85)
	_box(Vector3(1.3, 1.05, 0.5), Vector3(0, 0.525, 0), Color(0.5, 0.53, 0.56), true)
	# glowing trim so consoles read from across the room
	var trim := MeshInstance3D.new()
	trim.mesh = TexGen.box(Vector3(1.34, 0.06, 0.06))
	trim.material_override = TexGen.glow_mat(button_col * 0.8)
	trim.position = Vector3(0, 0.98, -0.26)
	add_child(trim)
	_box(Vector3(1.2, 0.08, 0.6), Vector3(0, 1.08, -0.05), Color(0.2, 0.21, 0.22), false)
	_box(Vector3(1.0, 0.3, 0.05), Vector3(0, 0.8, -0.27), Color(0.08, 0.1, 0.1), false)
	button = MeshInstance3D.new()
	button.mesh = TexGen.box(Vector3(0.36, 0.12, 0.36))
	button.material_override = TexGen.glow_mat(button_col)
	button.position = Vector3(0, 1.16, -0.05)
	add_child(button)
	var label := Label3D.new()
	label.font = Ui.font()
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.text = t.to_upper()
	label.font_size = 96
	label.pixel_size = 0.004
	label.modulate = button_col
	label.outline_size = 14
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 1.75, -0.1)
	add_child(label)
	var hint := Label3D.new()
	hint.font = Ui.font()
	hint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hint.text = "SHOOT TO SPAWN"
	hint.font_size = 32
	hint.pixel_size = 0.004
	hint.modulate = Color(0.7, 0.8, 0.78)
	hint.position = Vector3(0, 0.75, -0.3)
	hint.rotation.y = PI
	add_child(hint)
	# spawn pad on the floor in front
	var pad := MeshInstance3D.new()
	pad.mesh = TexGen.box(Vector3(1.6, 0.03, 1.6))
	pad.material_override = TexGen.glow_mat(button_col * 0.35)
	pad.position = Vector3(0, 0.015, -2.4)
	add_child(pad)
	Lighting.apply_layer(self, G.level.layer_at(cell_center))


func _box(size: Vector3, pos: Vector3, col: Color, solid: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = TexGen.box(size)
	mi.material_override = TexGen.lit_mat("metal", col, amb)
	mi.position = pos
	add_child(mi)
	if solid:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = pos
		add_child(cs)


func spawn_point() -> Vector3:
	return global_position + facing * 2.4


func _process(dt: float) -> void:
	cd -= dt
	if flash_t > 0.0:
		flash_t -= dt
		button.position.y = 1.16 - 0.05 * clampf(flash_t / 0.2, 0.0, 1.0)


func take_damage(_dmg: float, pos: Vector3, dir: Vector3) -> void:
	G.fx.sparks(pos, -dir, 3)
	activate()


func activate() -> void:
	if cd > 0.0:
		return
	cd = COOLDOWN
	flash_t = 0.2
	G.sfx.play("checkpoint", global_position + Vector3(0, 1, 0), -6.0, 0.05)
	var yaw := atan2(-facing.x, -facing.z)
	G.main.spawn_thing(thing, spawn_point() + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), yaw)
