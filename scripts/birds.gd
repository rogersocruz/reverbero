class_name Birds
extends Node3D
## Um bando palido que passa de vez em quando, sempre na mesma direcao. So na rua.

@export var count := 9
@export var every := Vector2(18.0, 45.0) ## segundos entre passagens
@export var height := 13.0
var _birds: Array[Node3D] = []
var _wait := 6.0
var _time := 0.0
var _way := Vector3(1, 0, 0.18)
var _city: City


func _ready() -> void:
	_city = get_parent()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("93a19f")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in count:
		var b := Node3D.new()
		for s: float in [-1.0, 1.0]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v: Vector3 in [Vector3(0, 0, 0.12), Vector3(0, 0, -0.16), Vector3(0.42 * s, 0, -0.1)]:
				st.add_vertex(v)
			var w := MeshInstance3D.new()
			w.mesh = st.commit()
			w.material_override = mat
			b.add_child(w)
		add_child(b)
		_birds.append(b)
	visible = false


func _process(delta: float) -> void:
	_time += delta
	if not visible:
		_wait -= delta
		if _wait <= 0.0 and _city.place == null and not _city.mourning and _city.hour != "noite" and not _city.indoors(_city.player.global_position):
			visible = true
			var p := _city.player.global_position
			global_position = p - _way * 34.0 + Vector3(0, height, randf_range(-4, 4))
			look_at(global_position + _way)
			rotate_object_local(Vector3.UP, PI)
			Sfx.play("wings", p + Vector3(-6, height * 0.6, 0), -2.0, "Ambience", 0.9)
		return
	global_position += _way.normalized() * 7.5 * delta
	for i in count:
		# formacao solta: cada um respira um pouco fora do lugar
		var row := (i + 1) / 2
		var side := 1.0 if i % 2 else -1.0
		_birds[i].position = Vector3(side * row * 0.9 + 0.2 * sin(_time * 0.9 + i), 0.25 * sin(_time * 1.3 + i * 2.0), -row * 0.8)
		var flap := sin(_time * 9.0 + i * 0.8) * (0.35 + 0.35 * sin(_time * 0.7 + i))
		_birds[i].get_child(0).rotation.z = -flap
		_birds[i].get_child(1).rotation.z = flap
	if global_position.distance_to(_city.player.global_position) > 50.0:
		visible = false
		_wait = randf_range(every.x, every.y)
