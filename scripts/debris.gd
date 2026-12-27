class_name Debris
extends RigidBody3D
## Um pedaco do que se quebrou: cai, quica, para e fica. Os mais velhos somem primeiro.

const LIMIT := 240
static var _all: Array[Debris] = []
var _age := 0.0


static func toss(mesh: Mesh, at: Transform3D, v: Vector3, on: Node3D = null) -> Debris:
	var world := on if on else Events.world
	var d := Debris.new()
	d.collision_layer = 0
	d.collision_mask = Usable.WORLD | Usable.WALL
	d.gravity_scale = 1.0
	d.angular_damp = 1.5
	d.linear_damp = 0.25
	var m := MeshInstance3D.new()
	m.mesh = mesh
	d.add_child(m)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = mesh.get_aabb().size.max(Vector3.ONE * 0.02)
	c.shape = b
	c.position = mesh.get_aabb().get_center()
	d.add_child(c)
	d.mass = clampf(b.size.x * b.size.y * b.size.z * 900.0, 0.02, 20.0)
	world.add_child(d)
	d.global_transform = at
	d.linear_velocity = v
	d.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	_all.append(d)
	while _all.size() > LIMIT:
		var old: Variant = _all.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()
	return d


## Ha cacos sob este pe?
static func under(p: Vector3) -> bool:
	for o: Variant in _all:
		if is_instance_valid(o) and (o as Debris).freeze and (o as Debris).global_position.distance_squared_to(p) < 0.09:
			return true
	return false


static func count() -> int:
	return _all.filter(func(o: Variant) -> bool: return is_instance_valid(o)).size()


func _physics_process(delta: float) -> void:
	_age += delta
	var w := Water.at(global_position)
	if w:
		linear_velocity = linear_velocity.lerp(Vector3(0, -0.5, 0), minf(1.0, delta * 5.0))
	if global_position.y < -20.0:
		queue_free()
	elif (_age > 1.2 and linear_velocity.length() < 0.08) or _age > 7.0:
		freeze = true # parado, nao custa mais nada
		set_physics_process(false)
