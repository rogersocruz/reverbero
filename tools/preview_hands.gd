extends Node
## Folha das maos, para conferir as poses sem jogar:
## SHOTS=/pasta godot --path . res://tools/preview_hands.tscn


func _ready() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main._mat.set_shader_parameter("enabled", false)
	main.vp.size = Vector2i(1440, 810)
	var p: Player = main.city.player
	var h := p.hands
	await _wait(1.0)
	main._text.text = ""
	_at(p, Vector3(-12, 0, 11.5), Vector3(-2, 1.2, 11.5))
	await _wait(0.8)
	await _shot("h_rest")
	for id: String in ["run", "crouch", "tired", "chest"]:
		# congela a pose pedida nas duas maos
		p.set_physics_process(false)
		for i in 60:
			for side: String in ["right", "left"]:
				h._arm(side, {"pose": id}, 0.05, 0.0, 0.5)
		p.rig.settle()
		await _shot("h_" + id)
	p.set_physics_process(true)
	for item: String in ["cup", "kitchen_knife"]:
		_at(p, Vector3(3.6, 0, 3.75), Vector3(3.95 if item == "cup" else 3.45, 0.93, 2.9))
		await _wait(0.5)
		p.interact()
		for i in 5:
			await _shot("h_%s_%d" % [item, i])
			await _wait(0.07)
		await _wait(0.6)
		await _shot("h_%s_hold" % item)
		if item == "cup":
			p.drop()
			await _shot("h_drop")
	_at(p, Vector3(-12, 0, 11.5), Vector3(-2, 1.4, 11.5))
	await _wait(0.6)
	p.attack()
	for i in 5:
		await _shot("h_stab_%d" % i)
		await _wait(0.03)
	# olhando para o proprio corpo
	for view: Array in [["h_down", -1.3], ["h_belly", -0.8]]:
		p.drop()
		p._pitch = view[1]
		await _wait(0.8)
		await _shot(view[0])
	get_tree().quit()


func _at(p: Player, pos: Vector3, look_at: Vector3) -> void:
	p.global_position = pos
	var d := look_at - (pos + Vector3(0, p.eye_height, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTS"), n])
