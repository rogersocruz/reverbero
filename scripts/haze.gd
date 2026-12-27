class_name Haze
extends Node3D
## Fumaca presa num comodo fechado. Cada baforada ali dentro engrossa o ar; ela custa minutos a sair e se arrasta perto do teto.

@export var per_puff := 0.13 ## quanto cada baforada soma, de 1
@export var clears := 260.0 ## s ate o ar limpar, do mais denso
static var all: Array[Haze] = []
var box := AABB()
var density := 0.0
var _now := 0.0 ## o que ja se espalhou
var _mat := ShaderMaterial.new()
var _soft: GPUParticles3D


## Uma baforada em `p`. A ceu aberto nao faz nada.
static func puff(city: City, p: Vector3, much := 1.0) -> void:
	var room := city.room_at(p)
	if not room.has_volume():
		return
	for h in all:
		if h.box.is_equal_approx(room):
			h.density = minf(1.0, h.density + h.per_puff * much)
			return
	var h := Haze.new()
	h.box = room
	h.density = h.per_puff * much
	(city.place if city.place else city).add_child(h)


## Quao denso esta o ar aqui, 0..1.
static func at(p: Vector3) -> float:
	var most := 0.0
	for h in all:
		if h.is_visible_in_tree() and h.box.grow(0.2).has_point(p):
			most = maxf(most, h._now)
	return most


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	top_level = true
	global_position = box.get_center() + Vector3.UP * box.size.y * 0.12
	_mat.shader = load("res://shaders/fog_puff.gdshader")
	_mat.set_shader_parameter("color", Color("8b9c9b"))
	_mat.set_shader_parameter("puff", FogDrift.soft())
	_mat.set_shader_parameter("strength", 0.0)
	for k: Array in [["home_min", Vector3.ONE * 90000.0], ["home_max", Vector3.ONE * 90001.0], ["near_from", 0.15], ["near_to", 1.3], ["melt", 0.5]]:
		_mat.set_shader_parameter(k[0], k[1])
	_mat.render_priority = 1
	var quad := QuadMesh.new()
	quad.material = _mat
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(maxf(0.3, box.size.x / 2.0 - 0.7), box.size.y * 0.28, maxf(0.3, box.size.z / 2.0 - 0.7))
	m.gravity = Vector3.ZERO
	m.direction = Vector3(1, 0.1, 0.4)
	m.spread = 180.0
	m.initial_velocity_min = 0.01
	m.initial_velocity_max = 0.05
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.angular_velocity_min = -3.0
	m.angular_velocity_max = 3.0
	m.scale_min = 1.7
	m.scale_max = 3.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	m.color_ramp = ramp
	_soft = GPUParticles3D.new()
	_soft.process_material = m
	_soft.draw_pass_1 = quad
	_soft.amount = clampi(int(box.get_volume() * 0.8), 30, 110)
	_soft.lifetime = 22.0
	_soft.preprocess = 22.0
	_soft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soft.visibility_aabb = AABB(-box.size, box.size * 2.0)
	add_child(_soft)


func _process(delta: float) -> void:
	density -= delta / clears
	_now = move_toward(_now, maxf(density, 0.0), delta * 0.035) # leva alguns segundos para encher o comodo
	_mat.set_shader_parameter("strength", 1.15 * pow(_now, 0.75))
	if density <= 0.0 and _now <= 0.0:
		queue_free()
