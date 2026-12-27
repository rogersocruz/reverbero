extends Node
## Os objetos de things.gd sem jogar: cada um na mao, uma mordida, os usos e os lugares onde estao.
## SHOTS=/pasta godot --path . res://tools/preview_things.tscn [-- pear chalk]

var p: Player
var main: Control


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var city: City = main.city
	p = city.player
	await _wait(1.0)
	var only := OS.get_cmdline_user_args() # -- pear chalk: so estes, sem os lugares
	for view: Array in [] if not only.is_empty() else [["cozinha", Vector3(3.3, 0, 4.0), Vector3(3.4, 0.9, 2.8)], ["cama", Vector3(5.9, 0, 4.3), Vector3(6.7, 0.45, 3.5)], ["pia", Vector3(0.86, 0, 1.0), Vector3(0.85, 0.9, 0.2)], ["banca", Vector3(24.6, 0, 14.6), Vector3(24.6, 0.8, 13.5)], ["mesa", Vector3(17.6, 0, 14.4), Vector3(18.2, 0.7, 13.6)]]:
		_at(view[1], view[2])
		await _wait(0.6)
		await _shot("lugar_" + view[0])
	# em pe na rua, um por um
	_at(Vector3(5.0, 0, 11.0), Vector3(12, 1.2, 11.0))
	for id: String in Things.LIST:
		if not only.is_empty() and not only.has(id):
			continue
		var u := Things.make(id)
		city.add_child(u)
		u.rootless = true
		u.global_position = p.to_global(Vector3(0.2, 1.0, -0.6))
		p.pick_up(u)
		await _wait(0.9)
		await _shot("mao_" + id)
		if u.has_tag("edible"):
			p.use_held()
			await _wait(0.7)
			p.hands._use = 0.0
			p.use_held()
			await _wait(1.7)
			await _shot("mao_%s_mordida" % id)
		if p.held == u:
			p.consume(u)
		await _wait(0.4)
	get_tree().quit()


func _at(pos: Vector3, look_at: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := look_at - (pos + Vector3(0, p.eye_height, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	if OS.get_environment("SHOTS") != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("SHOTS"), n])
