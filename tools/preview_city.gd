extends Node
## Fotos da rua, das casas por dentro e de um golpe, para conferir de olho:
## SHOTS=/pasta godot --path . res://tools/preview_city.tscn -- casas rua golpe

var out := OS.get_environment("SHOTS")
var main: Control
var city: City
var p: Player


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	city = main.city
	p = city.player
	var want := OS.get_cmdline_user_args()
	if want.is_empty() or want.has("rua"):
		await _street()
	if want.is_empty() or want.has("casas"):
		await _houses()
	if want.has("repetir"):
		await _again()
	if want.has("quedas"):
		await _falls()
	if want.has("rostos"):
		await _faces()
	if want.is_empty() or want.has("golpe"):
		await _fight()
	get_tree().quit()


func _look(from: Vector3, to: Vector3) -> void:
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := to - (from + Vector3(0, p.eye_height, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _shot(n: String, wait := 0.5) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("foto ", n)


func _street() -> void:
	var views := [[Vector3(1.45, 0, 8.4), Vector3(-10, 1.4, 14)], [Vector3(1.45, 0, 8.4), Vector3(14, 1.2, 13)], [Vector3(21.5, 0, 10.8), Vector3(25, 0.8, 13.8)], [Vector3(12.5, 0, 11.5), Vector3(18, 0.7, 13.5)], [Vector3(-8, 0, 11.4), Vector3(-13, 0.8, 8.6)], [Vector3(20, 0, 10.5), Vector3(17, 1.4, 6)]]
	for i in views.size():
		_look(views[i][0], views[i][1])
		await _shot("rua_%d" % i, 1.2)


func _houses() -> void:
	city.freeze(true)
	for c in city.citizens:
		c.visible = false
	for i in 7:
		var h: Node3D = city.get_node("Street/House%d" % i)
		var ways: PackedVector3Array = h.get_meta("ways")
		var g := func(v: Vector3) -> Vector3: return h.global_transform * v
		var side := signf(ways[4].x - ways[1].x)
		for d: Node in h.find_children("DoorLeaf*", "StaticBody3D", true, false) + h.find_children("FridgeDoor*", "StaticBody3D", true, false) + h.find_children("Drawer*", "StaticBody3D", true, false):
			if d is Fixture:
				(d as Fixture).set_open(true)
		_look(g.call(ways[1]), g.call(ways[4] + Vector3(0.6 * side, 0.8, 0.2)))
		await _shot("casa%d_a" % i, 1.0)
		_look(g.call(ways[5] + Vector3(0.3 * side, 0, 0)), g.call(ways[1] + Vector3(0.6 * side, 0.9, -0.2)))
		await _shot("casa%d_b" % i)
		_look(g.call(ways[3] + Vector3(-0.2 * side, 0, 0.0)), g.call(Vector3(ways[3].x + 1.6 * side, 0.5, -6.4)))
		await _shot("casa%d_c" % i)


func _stage(n: int) -> Citizen:
	for c in city.citizens:
		c.show_up(true)
		c.pause_routine()
		c.global_position = Vector3(-30 - city.citizens.find(c), 0, 11.5)
		c._timer = 999
	var v := city.citizens[n]
	v.global_position = Vector3(3, 0, 11.5)
	v.rotation.y = -PI / 2
	return v


func _bare(on: bool, cam: Camera3D) -> void:
	main._mat.set_shader_parameter("enabled", not on)
	main.vp.size = Vector2i(1440, 810) if on else Vector2i(480, 270)
	cam.current = on
	if not on:
		p.cam.current = true


## Esbarrar correndo, levantar, e as mortes: camera de lado, quadro a quadro.
func _falls() -> void:
	var cam := Camera3D.new()
	cam.fov = 42
	p.get_viewport().add_child(cam)
	cam.global_position = Vector3(3, 1.1, 16.6)
	cam.look_at(Vector3(3, 0.7, 11.5))
	var row := 0
	for front: bool in [true, false]:
		var v := _stage(2 + row)
		v.rotation.y = -PI / 2 if front else PI / 2
		_look(Vector3(0.6, 0, 11.5), Vector3(3, 1.3, 11.5))
		_bare(true, cam)
		await get_tree().create_timer(0.5).timeout
		p.running = true
		p.velocity = Vector3(3.6, 0, 0)
		for k in 60:
			await get_tree().physics_frame
			p.velocity.x = 3.6
			if v.state == Citizen.State.DOWN:
				break
		print("esbarrao: ", Citizen.State.keys()[v.state], " ", v._fall, " ", v.global_position)
		p.global_position = Vector3(0.5, 0, 11.5)
		for k in 9:
			await _shot("queda_%d_%d" % [row, k], [0.02, 0.25, 0.25, 0.3, 0.9, 0.7, 0.6, 0.6, 1.0][k])
		row += 1
	for clip: String in ["die_back", "die_front", "die_side"]:
		var v := _stage(4 + row)
		await get_tree().create_timer(0.3).timeout
		_bare(true, cam)
		v._hit_way = Vector3(1, 0, 0) if clip != "die_front" else Vector3(-1, 0, 0)
		v.state = Citizen.State.DEAD
		v.face.mood = "dead"
		v._topple(v._hit_way, clip, clip)
		for k in 6:
			await _shot("queda_%d_%d" % [row, k], 0.33)
		row += 1
	_bare(false, cam)
	cam.queue_free()


## Como o rosto se le de verdade, em primeira pessoa e com o filtro: uma pessoa por linha, um humor por foto.
func _faces() -> void:
	for n in 4:
		var v := _stage([0, 2, 6, 15][n])
		v.rotation.y = -PI / 2
		_look(Vector3(1.9, 0, 11.5), Vector3(3, v._eye - 0.06, 11.5))
		await get_tree().create_timer(0.6).timeout
		for k in 3:
			v.fear = [0.0, 0.9, 0.0][k]
			v.trust = [0.8, 0.0, 0.0][k]
			v.state = [Citizen.State.TALK, Citizen.State.IDLE, Citizen.State.PAIN][k]
			v._timer = 9.0
			if k == 0:
				v._mutter("A gente dormiu bem. Dormiu, não dormiu?")
			await _shot("rosto_%d_%d" % [n, k], 0.7)


## Seis golpes no mesmo lugar: o corte tem de crescer, sem buraco nem peca solta.
func _again() -> void:
	city.freeze(true)
	var v: Citizen = city.citizens[0]
	v.global_position = Vector3(4, 0, 9)
	v.rotation.y = -PI / 2
	v.show_up(true)
	v.state = Citizen.State.IDLE
	v.health = 99.0
	_look(Vector3(1, 0, 14), Vector3(4, 1.25, 9))
	main._mat.set_shader_parameter("enabled", false)
	main.vp.size = Vector2i(1440, 810)
	var cam := Camera3D.new()
	cam.fov = 30
	p.get_viewport().add_child(cam)
	for row in 2:
		for n in 6:
			var from := v.global_position + Vector3(-1.0, 1.55, 0.0)
			var to := v._rig.bone_point("chest" if row == 0 else "arm_r", Vector3(0, 0.06 if row == 0 else -0.1, 0))
			if v.wounds == null:
				v.wounds = Wounds.new(v)
			var hit := v.wounds.probe(from, (to - from).normalized(), 3.0)
			if hit:
				v.wounds.cut(hit, Vector3(0, -0.35, 1).normalized(), 0.095, 0.021)
			for k in 40:
				v.wounds.tick(0.04)
			var at := v.wounds.where(v.wounds.last)
			cam.global_position = at + Vector3(-1.3, 0.1, 0.35)
			cam.look_at(at)
			cam.current = true
			await _shot("abre_%d_%d" % [row, n], 0.1)
		print("cortes ", v.wounds.cuts.size(), " tamanho ", v.wounds.cuts[v.wounds.last].length, " x ", v.wounds.cuts[v.wounds.last].width)


## Um golpe em camera propria, sem filtro, em varios instantes.
func _fight() -> void:
	city.freeze(false)
	for c in city.citizens:
		c.show_up(true)
		c.global_position += Vector3(0, 0, 0)
	var v: Citizen = city.citizens[0]
	for i in range(1, 6):
		city.citizens[i]._stop_everything()
		city.citizens[i].global_position = Vector3(5.2 + i * 0.9, 0, 10.5 + 0.5 * (i % 3))
		city.citizens[i].state = Citizen.State.IDLE
		city.citizens[i]._timer = 99
	for u: Node in city.find_children("KitchenKnife*", "StaticBody3D", true, false):
		p.pick_up(u as Usable)
		break
	v._stop_everything()
	v.health = 4.0
	v.state = Citizen.State.IDLE
	v._timer = 99
	v.global_position = Vector3(4, 0, 9)
	v.rotation.y = -PI / 2
	_look(Vector3(2.95, 0, 9.0), Vector3(4, 1.25, 9))
	var cam := Camera3D.new()
	cam.fov = 32
	cam.cull_mask = 3
	p.get_viewport().add_child(cam)
	await _shot("golpe_fp0", 0.9)
	for n in 3:
		v.state = Citizen.State.IDLE
		v._timer = 99
		v.global_position = Vector3(4, 0, 9)
		v.rotation.y = -PI / 2
		_look(Vector3(2.95, 0, 9.0), Vector3(4, 1.25, 9))
		await get_tree().create_timer(0.3).timeout
		p.attack()
		for k in 4:
			await _shot("golpe_%d_fp%d" % [n, k], 0.09)
		main._mat.set_shader_parameter("enabled", false)
		var size: Vector2i = main.vp.size
		main.vp.size = Vector2i(1440, 810)
		cam.current = true
		for k in 2:
			var at := v.wounds.where(v.wounds.cuts.size() - 1) if v.wounds and not v.wounds.cuts.is_empty() else v.global_position + Vector3.UP * 1.2
			cam.global_position = at + (Vector3(-1.0, 0.15, 0.55) if k == 1 else Vector3(-2.4, 0.2, 2.4)) * 1.0
			cam.look_at(at)
			await _shot("golpe_%d_fora%d" % [n, k], 0.03)
		p.cam.current = true
		main.vp.size = size
		main._mat.set_shader_parameter("enabled", true)
		await get_tree().create_timer(0.8).timeout
	print("saude %.1f  cortes %d  estado %s  confianca %.1f" % [v.health, v.wounds.cuts.size() if v.wounds else 0, Citizen.State.keys()[v.state], v.trust])
	print("estados: ", city.citizens.map(func(c: Citizen) -> String: return Citizen.State.keys()[c.state]))
	await _shot("golpe_depois", 1.5)
