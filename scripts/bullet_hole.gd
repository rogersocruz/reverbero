class_name BulletHole
## A marca de um tiro numa superficie. As mais velhas somem.

const LIMIT := 80
static var _all: Array[Node3D] = []
static var _mat: StandardMaterial3D


static func at(hit: Dictionary) -> void:
	var on := hit.collider as Node3D
	var n: Vector3 = hit.normal
	Matter.strike(hit, -n, 1.0, true)
	if on is Usable and (on as Usable).has_tag("fuel") and (on as Usable).full: # o galao fura, vaza e pega
		Matter.shatter(on, hit.position, n, Vector3.UP)
	Fire.spark(hit.position, 0.3, 0.9)
	if not is_instance_valid(on) or not on.is_visible_in_tree():
		return
	Sfx.play("clink" if on is Car else "thud", hit.position, -2.0)
	Wounds.spray(on.get_tree().current_scene if Events.world == null else Events.world, hit.position + n * 0.03, n, 10, Color("8d9896"))
	if n.is_zero_approx():
		return
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color("16211f")
		_mat.roughness = 1.0
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.011
	c.bottom_radius = 0.017
	c.height = 0.003
	c.radial_segments = 8
	c.rings = 1
	c.material = _mat
	m.mesh = c
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)
	var side := n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP).normalized()
	m.global_transform = Transform3D(Basis(side, n, side.cross(n)), hit.position)
	_all.append(m)
	if _all.size() > LIMIT:
		var old: Variant = _all.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()
