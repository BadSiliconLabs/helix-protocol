class_name Door
extends StaticBody3D
## Automatic sliding blast door. Opens when the player or an enemy is near.

var open := 0.0
var mesh: MeshInstance3D
## story levels: locked doors stay shut (red light) and enemies route around them
var locked := false
var lamp: MeshInstance3D
var span := true
## the floor the door stands on (it slides up from there)
var base_y := 0.0


func setup(center: Vector3, span_x: bool, light: Color) -> void:
	position = center
	base_y = center.y
	collision_layer = G.L_WORLD
	collision_mask = 0
	var sz := Vector3(Level.CELL, Level.H_IN, 0.3) if span_x else Vector3(0.3, Level.H_IN, Level.CELL)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position.y = Level.H_IN * 0.5
	add_child(cs)
	mesh = MeshInstance3D.new()
	mesh.mesh = TexGen.box(sz)
	mesh.material_override = TexGen.lit_mat("door", Color.WHITE, light * 1.2)
	mesh.position.y = Level.H_IN * 0.5
	add_child(mesh)
	# lit by the lamps of the rooms on both sides
	var lay := 0
	for off in [Vector3(Level.CELL, 0, 0), Vector3(-Level.CELL, 0, 0), Vector3(0, 0, Level.CELL), Vector3(0, 0, -Level.CELL)]:
		lay |= G.level.layer_at(center + off)
	mesh.layers = lay
	span = span_x
	lamp = MeshInstance3D.new()
	lamp.mesh = TexGen.box(Vector3(0.5, 0.12, 0.36) if span_x else Vector3(0.36, 0.12, 0.5))
	lamp.material_override = TexGen.glow_mat(Color(1.0, 0.2, 0.12))
	lamp.position.y = Level.H_IN - 0.35
	lamp.visible = false
	add_child(lamp)


func set_locked(b: bool) -> void:
	locked = b
	lamp.visible = b
	G.level.set_blocked(G.level.world_to_cell(global_position), b)
	if b:
		G.sfx.play("door", global_position + Vector3(0, 1.5, 0), 0.0)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _physics_process(dt: float) -> void:
	var c := global_position
	var near := false
	if locked:
		open = move_toward(open, 0.0, dt * 3.0)
		position.y = base_y + open * (Level.H_IN - 0.15)
		return
	for n in get_tree().get_nodes_in_group("npcs"):
		if _flat_dist(n.global_position, c) < 3.0:
			near = true
	if G.alive_player() and _flat_dist(G.player.global_position, c) < 3.6:
		near = true
	if not near:
		for e in G.enemies:
			if is_instance_valid(e) and e.alive and _flat_dist(e.global_position, c) < 2.8:
				near = true
				break
	var prev := open
	open = move_toward(open, 1.0 if near else 0.0, dt * 1.8)
	if prev != open and (prev == 0.0 or prev == 1.0):
		G.sfx.play("door", c + Vector3(0, 1.5, 0), -4.0)
	position.y = base_y + open * (Level.H_IN - 0.15)


func take_damage(_dmg: float, pos: Vector3, dir: Vector3) -> void:
	G.fx.sparks(pos, -dir, 4)
