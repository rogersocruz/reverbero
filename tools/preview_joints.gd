extends Node3D
## Folha de contato das juntas em poses dificeis, de perto, para conferir se a malha dobra sem amassar:
## SHOTS=/pasta godot --path . res://tools/preview_joints.tscn

const WHO := ["people/p03", "people/p06", "people/p12", "player"]
## pose: osso -> graus. X negativo leva o membro para a frente
const POSES := [
	{},
	{"fore_l": Vector3(-125, 0, 0), "fore_r": Vector3(-60, 0, 0), "arm_l": Vector3(-20, 0, 0)},
	{"arm_l": Vector3(-150, 0, 0), "arm_r": Vector3(0, 0, -100)},
	{"thigh_l": Vector3(-95, 0, 0), "shin_l": Vector3(110, 0, 0), "thigh_r": Vector3(25, 0, 0), "shin_r": Vector3(50, 0, 0)},
	{"arm_r": Vector3(-45, 0, -5), "fore_r": Vector3(-95, 65, 0), "chest": Vector3(35, 25, 0)},
	{"clip": "run", "at": 0.1},
	{"clip": "sit", "at": 0.5},
	{"clip": "crouch", "at": 0.5},
]


func _ready() -> void:
	var out := OS.get_environment("SHOTS")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("68797d")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.1
	cam.position = Vector3(3.1, 0.0, 20)
	add_child(cam)
	for id: String in WHO:
		var path := "res://assets/models/%s.glb" % id
		if not ResourceLoader.exists(path):
			continue
		var made: Array[Node] = []
		for i in POSES.size():
			var m: Node3D = load(path).instantiate()
			add_child(m)
			made.append(m)
			m.position = Vector3((i % 4) * 2.05, 0.1 if i < 4 else -1.95, 0)
			m.rotation.y = 0.95
			var rig := BodyRig.new(m)
			var pose: Dictionary = POSES[i]
			if pose.has("clip"):
				rig.play(pose.clip, BodyRig.length_of(pose.clip) * float(pose.at))
			else:
				for b: String in pose:
					var e: Vector3 = pose[b] * (PI / 180.0)
					rig.rot(b, e.x, e.y, e.z)
			if rig.has_method("settle"):
				rig.call("settle")
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		if out != "":
			get_viewport().get_texture().get_image().save_png("%s/joints_%s.png" % [out, id.get_file()])
		for n in made:
			n.queue_free()
	get_tree().quit()
