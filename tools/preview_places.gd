extends Node
## Visita cada lugar do menu, fotografa e grava as miniaturas (assets/textures/places/).
## SHOTS=/pasta godot --path . res://tools/preview_places.tscn [-- id id...]

const THUMB := Vector2i(336, 176)


func _ready() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var city: City = main.city
	var only := OS.get_cmdline_user_args()
	await get_tree().create_timer(1.0).timeout
	main._text.text = ""
	main.keys.shown = false
	main.map.shown = false
	for p: Dictionary in Places.LIST:
		if not only.is_empty() and not p.id in only:
			continue
		await city.go(p.id)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var world: Image = main.vp.get_texture().get_image()
		var full := get_viewport().get_texture().get_image()
		if OS.get_environment("SHOTS") != "":
			full.save_png("%s/p_%s.png" % [OS.get_environment("SHOTS"), p.id])
		full.resize(THUMB.x, THUMB.x * full.get_height() / full.get_width(), Image.INTERPOLATE_LANCZOS)
		full.crop(THUMB.x, THUMB.y)
		full.save_png("res://assets/textures/places/%s.png" % p.id)
		var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		print("%-15s y %.2f  gente %d  objetos %d  triangulos %d  fps %d %.1f ms %s" % [p.id, city.player.global_position.y, city.citizens.filter(func(c: Citizen) -> bool: return c.visible).size(), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Engine.get_frames_per_second(), ms, "" if world else ""])
	get_tree().quit()
