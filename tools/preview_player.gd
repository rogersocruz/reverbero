extends Node
## O jogador visto de fora, em varias situacoes, para conferir se bracos e maos parecem de gente:
## SHOTS=/pasta godot --path . res://tools/preview_player.tscn


func _ready() -> void:
	var out := OS.get_environment("SHOTS")
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var city: City = main.city
	var p := city.player
	city.freeze(true)
	p.global_position = Vector3(-10, 0.02, 11.5)
	p.rotation.y = -PI / 2
	var cam := Camera3D.new()
	cam.fov = 30
	cam.cull_mask = 3
	p.get_viewport().add_child(cam)
	main._mat.set_shader_parameter("enabled", false)
	main.vp.size = Vector2i(1440, 810)
	var knife: Usable
	var cup: Usable
	for u: Node in city.find_children("*", "StaticBody3D", true, false):
		if u is Usable and (u as Usable).item_name == "faca":
			knife = u
		elif u is Usable and (u as Usable).item_name == "xícara":
			cup = u
	for step: String in ["parado", "andando", "correndo", "faca", "copo", "alcance"]:
		var keys: Array = {"andando": [KEY_W], "correndo": [KEY_W, KEY_SHIFT]}.get(step, [])
		for k: Key in keys:
			_key(k, true)
		if step == "faca":
			p.pick_up(knife)
		elif step == "copo":
			p.pick_up(cup)
		elif step == "alcance":
			p.drop()
			p.hands.push(p.cam.global_position + Vector3(0.1, -0.2, -0.6))
		await get_tree().create_timer(0.12 if step == "alcance" else 1.3).timeout
		get_tree().paused = false
		var i := 0
		for a: float in [0.0, 0.9, 1.57]:
			var c := p.global_position + Vector3.UP * 1.05
			cam.global_position = c + Vector3(cos(a), 0.08, sin(a)) * 3.6
			cam.look_at(c)
			cam.current = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/pl_%s_%d.png" % [out, step, i])
			i += 1
		p.cam.current = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/pl_%s_%d.png" % [out, step, 3])
		for k: Key in keys:
			_key(k, false)
		await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _key(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
