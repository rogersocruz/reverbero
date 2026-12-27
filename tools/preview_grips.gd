extends Node
## Folha da pegada: cada objeto na mao, visto pelos olhos do jogador, e a folga entre os dedos e a malha.
## SHOTS=/pasta godot --path . res://tools/preview_grips.tscn


func _ready() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main._mat.set_shader_parameter("enabled", false)
	main.vp.size = Vector2i(960, 540)
	var city: City = main.city
	city.sky.auto = false
	var p := city.player
	for w: CanvasItem in [main.keys, main.map, main._hint, main._text]:
		w.modulate.a = 0.0
	await _wait(1.0)
	p.arrive(Vector3(-12, 0, 11.5), -PI / 2)
	p._pitch = -0.42
	var only := OS.get_environment("ITENS").split(",", false)
	for id: String in Things.LIST.keys() + CityKit.OLD.keys():
		if not only.is_empty() and not id in only:
			continue
		var u := CityKit.thing(id)
		city.add_child(u)
		u.rest_at(p.global_position + Vector3(0.6, 0.0, 0.1), 0.4)
		u.settle()
		p.pick_up(u)
		await _wait(1.6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(620, 330, 640, 480)).save_png("%s/%s.png" % [OS.get_environment("SHOTS"), id])
		p.consume(u)
		await _wait(0.6)
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
