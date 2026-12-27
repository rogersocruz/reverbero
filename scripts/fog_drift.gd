class_name FogDrift
extends Node3D
## Nevoa da cidade: encurta a visao (neblina do ambiente) e poe farrapos em movimento em volta do jogador.
## `thickness` 1 = normal; o console muda com "nevoa".

@export var color := Color("546b69")
@export var puff_color := Color("6f8683") ## um tom acima da neblina, para o movimento aparecer
@export var begin := 3.0 ## metros ate a nevoa comecar
@export var end := 25.0 ## alem disto nao se ve mais nada
@export var curve := 0.9 ## menor que 1 fecha mais cedo
@export var puffs := 200
@export var area := Vector3(23, 2.6, 23) ## meia caixa em volta do jogador
@export var wind := Vector3(0.32, 0.0, 0.14)
@export var strength := 0.55
var target: Node3D
var environment: Environment
var thickness := 1.0
var _particles := GPUParticles3D.new()
var _mat := ShaderMaterial.new()
var _last := Vector3.INF
var _drifting := true


func _ready() -> void:
	_mat.shader = load("res://shaders/fog_puff.gdshader")
	_mat.set_shader_parameter("color", puff_color)
	_mat.set_shader_parameter("puff", soft())
	_mat.render_priority = 1
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _mat
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = area
	p.gravity = Vector3.ZERO
	p.direction = wind.normalized()
	p.spread = 25.0
	p.initial_velocity_min = wind.length() * 0.6
	p.initial_velocity_max = wind.length() * 1.6
	p.scale_min = 3.5
	p.scale_max = 9.0
	p.angle_min = -25.0
	p.angle_max = 25.0
	# nasce e morre transparente
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	p.color_ramp = ramp
	_particles.process_material = p
	_particles.draw_pass_1 = quad
	_particles.amount = puffs
	_particles.lifetime = 16.0
	_particles.preprocess = 16.0
	_particles.local_coords = false
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_particles.visibility_aabb = AABB(-area * 1.6, area * 3.2)
	add_child(_particles)
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = color
	environment.background_color = color
	environment.fog_density = 1.0
	set_thickness(1.0)


## Outro lugar, outro ar.
func set_air(air: Color, from: float, to: float, drifting: bool) -> void:
	begin = from
	end = to
	_drifting = drifting
	environment.fog_light_color = air
	environment.background_color = air
	_mat.set_shader_parameter("color", air.lerp(Color.WHITE, 0.16))
	set_thickness(thickness)
	_last = Vector3.INF


func set_thickness(v: float) -> void:
	thickness = clampf(v, 0.0, 3.0)
	environment.fog_enabled = thickness > 0.0
	_particles.visible = thickness > 0.0 and _drifting
	var k := maxf(thickness, 0.05)
	environment.fog_depth_begin = begin / k
	environment.fog_depth_end = end / k
	environment.fog_depth_curve = curve
	_mat.set_shader_parameter("strength", minf(strength * k, 0.85))
	_mat.set_shader_parameter("far_from", end / k * 0.6)
	_mat.set_shader_parameter("far_to", end / k * 0.95)


func _process(_delta: float) -> void:
	var p := target.global_position
	global_position = Vector3(p.x, 1.9, p.z)
	# teleporte (console, inicio): refaz a nevoa ja formada
	if p.distance_to(_last) > 8.0:
		_particles.restart()
	_last = p


## Mancha macia e irregular, feita uma vez ao abrir.
static func soft() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.028
	n.fractal_octaves = 3
	var s := 96
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var r := Vector2(x - s / 2.0 + 0.5, y - s / 2.0 + 0.5).length() / (s / 2.0)
			var a := smoothstep(1.0, 0.15, r) * clampf(0.62 + n.get_noise_2d(x, y) * 1.1, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
