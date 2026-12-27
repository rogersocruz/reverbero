class_name Smoke
extends GPUParticles3D
## Uma baforada: sai da boca, abre e some.

static var _dot: ParticleProcessMaterial


## O fio que sobe da brasa.
static func wisp() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 2.4
	p.local_coords = false
	p.emitting = false
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 4.0
	m.initial_velocity_min = 0.05
	m.initial_velocity_max = 0.09
	m.gravity = Vector3(0, 0.03, 0)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.12
	m.turbulence_noise_scale = 1.4
	m.turbulence_influence_max = 0.06
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.12))
	grow.add_point(Vector2(1, 1.0))
	var g := CurveTexture.new()
	g.curve = grow
	m.scale_curve = g
	var fade := Gradient.new()
	fade.set_color(0, Color(0.62, 0.69, 0.69, 0.3))
	fade.set_color(1, Color(0.5, 0.57, 0.57, 0.0))
	var f := GradientTexture1D.new()
	f.gradient = fade
	m.color_ramp = f
	p.process_material = m
	p.draw_pass_1 = _quad(0.055)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## A baforada demora: sai em fio, freia no ar, abre e fica pairando antes de sumir.
static func breath(player: Player, much := 1.0) -> void:
	var p := Smoke.new()
	p.amount = int(40 * much)
	p.lifetime = 9.0
	p.one_shot = true
	p.explosiveness = 0.86
	if _dot == null:
		_dot = ParticleProcessMaterial.new()
		_dot.direction = Vector3(0, 0.1, -1)
		_dot.spread = 21.0
		_dot.initial_velocity_min = 0.16
		_dot.initial_velocity_max = 1.25
		_dot.scale_min = 0.45
		_dot.scale_max = 1.25
		_dot.turbulence_enabled = true
		_dot.turbulence_noise_strength = 0.35
		_dot.turbulence_noise_scale = 2.2
		_dot.turbulence_influence_max = 0.05
		_dot.damping_min = 0.4
		_dot.damping_max = 0.7
		_dot.gravity = Vector3(0, 0.012, 0)
		_dot.angle_max = 360.0
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.12))
		grow.add_point(Vector2(0.3, 0.6))
		grow.add_point(Vector2(1, 1.0))
		var g := CurveTexture.new()
		g.curve = grow
		_dot.scale_curve = g
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		fade.colors = PackedColorArray([Color(0.58, 0.65, 0.65, 0.15), Color(0.54, 0.61, 0.61, 0.075), Color(0.48, 0.55, 0.55, 0.0)])
		var f := GradientTexture1D.new()
		f.gradient = fade
		_dot.color_ramp = f
	p.process_material = _dot
	p.draw_pass_1 = _quad(0.5)
	player.get_parent().add_child(p)
	p.global_transform = player.cam.global_transform.orthonormalized().translated_local(Vector3(0, -0.08, -0.34))
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var r := Gradient.new()
	r.set_color(0, Color.WHITE)
	r.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = r
	soft.width = 32
	soft.height = 32
	m.albedo_texture = soft
	q.material = m
	return q
