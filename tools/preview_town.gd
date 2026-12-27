extends Node
## Passeio pela cidade que nasce andando: fotografa quadras, carros, painel do taxi e jornal, e mede o tempo de cada quadro.
## SHOTS=pasta godot --path . res://tools/preview_town.tscn -- --seed=7

var main: Control
var city: City
var dir := OS.get_environment("SHOTS")


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	city = main.city
	await _wait(1.0)
	main.keys.shown = false
	var p := city.player
	p.arrive(Vector3(62, 0, 12.6), deg_to_rad(-90))
	await _wait(6.0)
	await _shot("00_boca")
	p.arrive(Vector3(72.5, 0, 14.0), deg_to_rad(-60))
	await _wait(1.0)
	await _shot("01_avenida_n")
	p.arrive(Vector3(72.5, 0, 14.0), deg_to_rad(-125))
	await _shot("02_avenida_s")
	var worst := 0.0
	var i := 3
	for q: Array in [[Vector2i(0, 0), -90.0], [Vector2i(1, 0), 0.0], [Vector2i(1, 1), 180.0], [Vector2i(2, 1), -90.0], [Vector2i(2, -1), 90.0], [Vector2i(3, 0), -45.0], [Vector2i(0, 2), 0.0], [Vector2i(5, 4), 20.0]]:
		var c: Vector2i = q[0]
		p.arrive(city.town.corner(c) + Vector3(13.7, 0, 20.5), deg_to_rad(q[1]))
		var t := Time.get_ticks_msec()
		city.town.settle(p.global_position)
		var took := Time.get_ticks_msec() - t
		await _wait(1.5)
		print("%s %s: montou em %d ms, fps %d, gente %d, carros %d, objetos %d, tri %d" % [c, city.town.cells[c].kind, took, Engine.get_frames_per_second(), city.citizens.filter(func(o: Citizen) -> bool: return o.visible).size(), city.town.cars.size(), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		await _shot("%02d_%d_%d_%s" % [i, c.x, c.y, city.town.cells[c].kind])
		p.rotation.y += PI / 2
		await _shot("%02db_%d_%d" % [i, c.x, c.y])
		i += 1
	# quanto custa a montagem aos poucos, andando depressa
	p.arrive(city.town.corner(Vector2i(6, 0)) + Vector3(13.7, 0, 20.5), PI)
	for k in 700:
		p.global_position.z += 0.2
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	print("pior quadro andando: %.0f ms" % worst)
	# dirigir
	p.arrive(city.town.corner(Vector2i(1, 0)) + Vector3(13.7, 0, 30), PI / 2)
	city.town.settle(p.global_position)
	await _wait(1.0)
	var car := city.town._add_car(false, RandomNumberGenerator.new())
	car.global_position = city.town.corner(Vector2i(1, 0)) + Vector3(9.2, 0, 36)
	await _shot("20_carro_fora")
	p.arrive(car.global_position + Vector3(-2.6, 0, -2.6), deg_to_rad(-140))
	await _wait(0.6)
	await _shot("21_carro_perto")
	car.drive(p)
	await _wait(1.6)
	await _shot("22_volante")
	p._glance = 0.9
	p._pitch = -0.4
	await _wait(0.3)
	await _shot("23_volante_lado")
	car.leave()
	await _wait(0.5)
	main.taxi.open(car)
	await _wait(0.3)
	await _shot("24_painel_taxi")
	main.taxi.close()
	NewsPanel.open(CityKit.thing("newspaper"))
	await _wait(0.3)
	await _shot("25_jornal")
	main.news.close()
	city.set_hour("noite")
	await _wait(1.0)
	await _shot("26_noite")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
