extends Node
## Inventario sem jogar: mochila, camera, fotos e o painel, em imagens.
## SHOTS=/pasta godot --path . res://tools/preview_inventory.tscn


func _ready() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var city: City = main.city
	var p := city.player
	await _wait(1.0)
	main._text.text = ""
	_at(p, Vector3(5.9, 0, 5.3), Vector3(6.6, 0.4, 4.3))
	await _wait(0.5)
	await _shot("i_quarto")
	p.pick_up(city.find_child("Backpack", true, false))
	await _wait(1.0)
	await _shot("i_mochila_na_mao")
	p.wear()
	p.pick_up(city.find_child("Polaroid", true, false))
	await _wait(1.0)
	await _shot("i_camera_na_mao")
	_at(p, Vector3(0.86, 0, 0.95), Vector3(0.85, 1.5, 0.0))
	await _wait(0.8)
	await _shot("i_espelho")
	p.rotation.y += 2.4
	await _wait(0.6)
	p._pitch = -1.2
	await _wait(0.6)
	await _shot("i_para_baixo")
	for view: Array in [[Vector3(0.86, 0, 0.95), Vector3(0.85, 1.5, 0.0)], [Vector3(1.45, 0, 8.6), Vector3(12, 1.6, 10.5)], [Vector3(-27, 0, 11.5), Vector3(-44, 3.2, 11.5)]]:
		_at(p, view[0], view[1])
		await _wait(0.6)
		p.use_held()
		await _wait(0.52)
		await _shot("i_no_olho_%d" % int(-view[0].x))
		await _wait(0.6)
		await _shot("i_saindo_%d" % int(-view[0].x))
		await _wait(2.0)
	for item: String in ["KitchenKnife", "Book", "Cup", "Apple"]:
		p.pick_up(city.find_child(item, true, false))
		await _wait(0.7)
	await _wait(8.0)
	main.inventory.toggle()
	await _wait(0.4)
	await _shot("i_painel")
	var photo: Usable = p.pockets[0].entries[0].items[-1]
	main.inventory._chosen = photo
	await _wait(0.3)
	await _shot("i_painel_foto")
	print(city.find_child("Apple", true, false).extent(), " na mao: ", p.held, " ", p.held.get_children())
	for i in 2:
		p.pockets[0].flip(p.pockets[0].entries[0], 1)
		main.inventory._chosen = p.pockets[0].entries[0].items[-1]
		await _wait(0.3)
		await _shot("i_painel_foto_%d" % i)
	main.inventory.toggle()
	p.equip(photo)
	await _wait(1.2)
	await _shot("i_foto_na_mao")
	p.use_held()
	await _wait(0.8)
	await _shot("i_foto_perto")
	p.drop()
	p._pitch = -0.7
	await _wait(0.8)
	await _shot("i_foto_no_chao")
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
