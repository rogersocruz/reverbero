extends Node3D
## Folhas para conferir o elenco: corpos inteiros, rostos de perto e as expressoes.
## SHOTS=/pasta godot --path . res://tools/preview_faces.tscn

const MOODS := [{}, {"blink": 1.0}, {"smile": 0.9, "squint": 0.4}, {"brow_up": 0.9, "wide": 0.9, "open": 0.35, "stretch": 0.5}, {"brow_down": 1.0, "squint": 0.9, "sneer": 0.8, "stretch": 0.6, "open": 0.5}, {"brow_up": 0.8, "frown": 1.0}, {"open": 0.7}, {"round": 1.0, "open": 0.2}]
var _out := OS.get_environment("SHOTS")
var _made: Array[Node] = []


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("68797d")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	sun.light_energy = 0.7
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0, 0, 20)
	add_child(cam)
	cam.size = 4.0
	for i in 24:
		@warning_ignore("integer_division")
		_put(i, Vector3((i % 12) * 0.62 - 3.4, 0.1 - (i / 12) * 1.95, 0), 0.35, {}, false)
	await _shoot("elenco")
	cam.size = 1.32
	for i in 24:
		@warning_ignore("integer_division")
		_put(i, Vector3((i % 8) * 0.3 - 1.05, 0.33 - (i / 8) * 0.43, (i / 8) * 1.5), 0.3, {}, true)
	await _shoot("rostos")
	for k in 3:
		@warning_ignore("integer_division")
		for i in 24:
			_put([2, 9, 15, 0, 6, 12, 21, 4, 19][i / 8 + k * 3], Vector3((i % 8) * 0.3 - 1.05, 0.33 - (i / 8) * 0.43, (i / 8) * 1.5), 0.2, MOODS[i % 8], true)
		await _shoot("caras_%d" % k)
	get_tree().quit()


func _put(who: int, at: Vector3, turn: float, mood: Dictionary, close: bool) -> void:
	var m: Node3D = load("res://assets/models/people/p%02d.glb" % who).instantiate()
	add_child(m)
	_made.append(m)
	var rig := BodyRig.new(m)
	rig.play("idle_a", 0.5)
	rig.head(0, 0)
	rig.settle()
	m.rotation.y = turn
	m.position = at - Vector3(0, rig.head_height() if close else 0.0, 0)
	var head: MeshInstance3D = m.find_child("head_mesh", true, false)
	for k: String in mood:
		head.set_blend_shape_value(head.find_blend_shape_by_name(k), mood[k])


func _shoot(id: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, id])
	for n in _made:
		n.queue_free()
	_made.clear()
