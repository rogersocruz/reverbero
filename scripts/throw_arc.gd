class_name ThrowArc
extends MultiMeshInstance3D
## Por onde vai passar o que se joga, enquanto se mira com o botao direito.

const DOTS := 22
const GAP := 0.055 ## segundos de voo entre um ponto e outro


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := SphereMesh.new()
	ball.radius = 0.014
	ball.height = 0.028
	ball.radial_segments = 6
	ball.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("c6d0d0")
	ball.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = ball
	multimesh.instance_count = DOTS
	visible = false


func show_path(p: Player, on: bool) -> void:
	visible = on
	if not on:
		return
	var v := p.throw_speed(p.held)
	var at := p.cam.global_position + p.cam.global_basis * Vector3(0.12, -0.1, -0.45)
	var fall := 9.8 * (0.4 if p.held.has_tag("paper") else (0.75 if p.held.has_tag("cuts") else 1.0))
	var space := p.get_world_3d().direct_space_state
	var n := 0
	for i in DOTS:
		var to := at + v * GAP
		v.y -= fall * GAP
		var q := PhysicsRayQueryParameters3D.create(at, to)
		q.exclude = [p.get_rid()]
		var hit := space.intersect_ray(q)
		if hit:
			multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 2.2), hit.position))
			n += 1
			break
		at = to
		multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, at))
		n += 1
	multimesh.visible_instance_count = n
