extends Node3D
## Folha de contato das animacoes, para conferir sem jogar:
## SHOTS=/pasta godot --path . res://tools/preview_animations.tscn

const FRAMES := 8


func _ready() -> void:
	var out := OS.get_environment("SHOTS")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("68797d")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.6
	cam.position = Vector3(5.6, 3.1, 20)
	add_child(cam)
	var lib: AnimationLibrary = load("res://assets/animations/human.tres")
	var names: Array = Array(lib.get_animation_list())
	if not OS.get_cmdline_user_args().is_empty(): # so os clipes pedidos: -- run fall
		names = Array(OS.get_cmdline_user_args())
	for page in ceili(names.size() / 4.0):
		var made: Array[Node] = []
		for row in 4:
			if page * 4 + row >= names.size():
				break
			var clip: String = names[page * 4 + row]
			var y := 6.0 - row * 2.1 - 0.9
			var floor_line := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(14, 0.01, 3)
			floor_line.mesh = box
			floor_line.position = Vector3(5.6, y - 0.005, 0)
			var label := Label3D.new()
			label.text = clip
			label.pixel_size = 0.008
			label.position = Vector3(-0.9, y + 1.9, 0)
			for n: Node in [floor_line, label]:
				add_child(n)
				made.append(n)
			for i in FRAMES:
				var m: Node3D = load("res://assets/models/people/p%02d.glb" % ((page * 4 + row) % 14)).instantiate()
				add_child(m)
				made.append(m)
				m.position = Vector3(i * 1.6, y, 0)
				m.rotation.y = PI / 2
				var a := lib.get_animation(clip)
				var rig := BodyRig.new(m)
				var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
				for t in a.get_track_count():
					var b := sk.find_bone(a.track_get_path(t).get_subname(0))
					if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
						sk.set_bone_pose_position(b, a.position_track_interpolate(t, a.length * i / (FRAMES - 1.0)) * (sk.get_bone_rest(b).origin.y / 0.95))
					else:
						sk.set_bone_pose_rotation(b, a.rotation_track_interpolate(t, a.length * i / (FRAMES - 1.0)))
				rig.settle()
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		if out != "":
			get_viewport().get_texture().get_image().save_png("%s/anim_%d.png" % [out, page])
		for n in made:
			n.queue_free()
	get_tree().quit()
