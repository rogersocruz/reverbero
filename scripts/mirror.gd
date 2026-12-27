class_name Mirror
extends Node3D
## Reflexo planar: camera espelhada com frustum que coincide com o vidro (plano proximo = espelho),
## entao nada atras do vidro aparece e a imagem encaixa sem distorcer. +Z local aponta para o comodo.

@export var glass := Vector2(0.6, 0.8)
@export var pixels := Vector2i(150, 200)
var _vp := SubViewport.new()
var _cam := Camera3D.new()
@onready var _quad: MeshInstance3D = $Glass


func _ready() -> void:
	_vp.size = pixels
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_vp.add_child(_cam)
	_cam.cull_mask = 1 | 2
	_cam.current = true
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_color = Color(0.9, 0.95, 0.95)
	m.uv1_scale = Vector3(-1, 1, 1)
	m.uv1_offset = Vector3(1, 0, 0)
	_quad.material_override = m


func reflect_point(p: Vector3) -> Vector3:
	var l := to_local(p)
	l.z = -l.z
	return to_global(l)


func _process(_d: float) -> void:
	var main := get_viewport().get_camera_3d()
	if main == null:
		return
	var eye := to_local(main.global_position)
	var active := eye.z > 0.05 and eye.length() < 9.0
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:
		return
	# olho refletido, atras do vidro, olhando para o comodo (+Z local)
	_cam.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(eye.x, eye.y, -eye.z))
	_cam.set_frustum(glass.y, Vector2(eye.x, -eye.y), eye.z, 60.0)
