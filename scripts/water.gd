class_name Water
extends MeshInstance3D
## Agua parada com corpo: quem entra afunda ate boiar, as coisas leves flutuam, as pesadas vao ao fundo, e tudo faz onda.
## `position` e o meio da superficie; `size` = largura, fundura, comprimento.

const RIPPLES := 8 ## igual ao de water.gdshader
static var all: Array[Water] = []
var size := Vector3.ONE
var roofed := false ## a chuva nao chega
var open_sea := false ## ondas maiores, e mais escura
var _drops := PackedVector4Array() ## x, z, quando, forca
var _next := 0
var _mat := ShaderMaterial.new()
var _clock := 0.0


func _init(s: Vector3) -> void:
	size = s
	name = "Water"
	var p := PlaneMesh.new()
	p.size = Vector2(s.x, s.z)
	p.subdivide_width = clampi(int(s.x * 2.0), 2, 60)
	p.subdivide_depth = clampi(int(s.z * 2.0), 2, 60)
	mesh = p
	_mat.shader = load("res://shaders/water.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.resize(RIPPLES)
	_drops.fill(Vector4(0, 0, -100, 0))


func _enter_tree() -> void:
	all.append(self)
	_mat.set_shader_parameter("roofed", 1.0 if roofed else 0.0)
	_mat.set_shader_parameter("swell", 5.5 if open_sea else 1.0)
	if open_sea:
		_mat.set_shader_parameter("shallow", Color("2c4245"))


func _exit_tree() -> void:
	all.erase(self)


func _process(delta: float) -> void:
	_clock += delta
	_mat.set_shader_parameter("clock", _clock)


func surface() -> float:
	return global_position.y


func _holds(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	return absf(l.x) < size.x / 2.0 and absf(l.z) < size.z / 2.0 and l.y < 0.0 and l.y > -size.y - 0.3


## A agua que cobre este ponto, ou null.
static func at(p: Vector3) -> Water:
	for w in all:
		if w.is_visible_in_tree() and w._holds(p):
			return w
	return null


## Quanto de agua ha acima deste ponto, em metros.
static func depth(p: Vector3) -> float:
	var w := at(p + Vector3.UP * 0.02)
	return 0.0 if w == null else w.surface() - p.y


func ripple(p: Vector3, strength: float) -> void:
	var l := global_transform.affine_inverse() * p
	_drops[_next] = Vector4(l.x, l.z, _clock, strength)
	_next = (_next + 1) % RIPPLES
	_mat.set_shader_parameter("drops", _drops)


## Algo caiu: onda, gotas e barulho, conforme o peso e a velocidade.
func splash(p: Vector3, force: float) -> void:
	var on := Vector3(p.x, surface(), p.z)
	ripple(on, clampf(force * 0.4, 0.15, 1.6))
	Sfx.play("splash", on, clampf(-16.0 + force * 5.0, -16.0, 3.0), "Things", clampf(1.35 - force * 0.12, 0.75, 1.4))
	Wounds.spray(get_tree().current_scene if Events.world == null else Events.world, on + Vector3.UP * 0.03, Vector3.UP, clampi(int(force * 9.0), 5, 46), Color("93a9ab"))
