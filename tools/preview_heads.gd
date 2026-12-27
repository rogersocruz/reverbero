extends Node3D
## Folha das cabecas virando, de perto, para conferir se so o pescoco torce:
## SHOTS=/pasta godot --path . res://tools/preview_heads.tscn [-- pagina]

const TURNS := [Vector2(0, 0), Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.45), Vector2(0, -0.45), Vector2(0.7, 0.35)] ## giro, inclinacao
const PER_PAGE := 4


func _ready() -> void:
	var out := OS.get_environment("SHOTS")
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
	cam.size = 2.5
	cam.position = Vector3(1.85, 0, 20)
	add_child(cam)
	var files: PackedStringArray = ["player"]
	var i := 0
	while ResourceLoader.exists("res://assets/models/people/p%02d.glb" % i):
		files.append("people/p%02d" % i)
		i += 1
	for page in ceili(files.size() / float(PER_PAGE)):
		var made: Array[Node] = []
		for row in PER_PAGE:
			if page * PER_PAGE + row >= files.size():
				break
			for t in TURNS.size():
				var m: Node3D = load("res://assets/models/%s.glb" % files[page * PER_PAGE + row]).instantiate()
				add_child(m)
				made.append(m)
				var rig := BodyRig.new(m)
				rig.play("idle_a", 0.5)
				rig.head(TURNS[t].x, TURNS[t].y)
				rig.settle()
				m.rotation.y = 1.45 if t == 0 else 0.35
				m.position = Vector3(t * 0.74, 0.88 - row * 0.62 - rig.head_height(), 0)
				# so o busto interessa: as linhas de baixo ficam na frente
				m.position.z = row * 1.5
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		if out != "":
			get_viewport().get_texture().get_image().save_png("%s/heads_%d.png" % [out, page])
		for n in made:
			n.queue_free()
	get_tree().quit()
