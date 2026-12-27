class_name Car
extends CharacterBody3D
## Carro. Tres jeitos de andar: parado, no transito (segue a faixa, da passagem, vira nas esquinas) ou com voce no volante.
## Frente em -z. Ninguem tranca carro: o parado e de quem entrar; o que tem motorista, ele cede e vai junto.

enum Mode { PARKED, TRAFFIC, PLAYER }
const PAINTS: PackedStringArray = ["8d9a98", "68797d", "526265", "9fa9a4", "7f8c86", "485b5d", "a7aca4"]
const WHEELS := [Vector3(-0.74, 0.3, -1.3), Vector3(0.74, 0.3, -1.3), Vector3(-0.74, 0.3, 1.28), Vector3(0.74, 0.3, 1.28)]
const DRIVER := Vector3(-0.37, 0, 0.2)
const RIDER := Vector3(0.37, 0, 0.2)
const HALF := 2.1 ## metade do comprimento
@export var top_speed := 15.0 ## m/s
@export var reverse_speed := 4.0
@export var pull := 4.2 ## m/s2
@export var brakes := 11.0
@export var steer_angle := 0.55 ## radianos, parado; rapido, vira menos
@export var wheelbase := 2.6
@export var cruise := 7.0 ## velocidade no transito

var town: Town
var mode := Mode.PARKED
var taxi := false
var speed := 0.0 ## para a frente
var steer := 0.0
var rail: Array[Vector3] = [] ## por onde o transito vai passar
var node := Vector2i.ZERO ## esquina para onde vai
var heading := Vector2i(0, 1)
var hailed := 0.0 ## segundos esperando quem chamou
var kept := false ## voce ja dirigiu este: nao some
var driver: Node3D
var riding: Player ## voce, em qualquer banco
var paint := 0
var _wheels: Array[Node3D] = []
var _front: Array[Node3D] = []
var _column: Node3D
var _engine := AudioStreamPlayer3D.new()
var _lamp: SpotLight3D
var _stuck := 0.0
var _passing: Car ## carro parado que esta sendo contornado
var _block: Car ## quem esta na frente agora
var _in_cross := false
var _scan := 0.0
var _clear := INF ## metros livres a frente
var _hurt := {}
var _crash_wait := 0.0
var damage: CarDamage
static var _glass: StandardMaterial3D
static var _paints := {}


func _init(color := 0, is_taxi := false) -> void:
	paint = color
	taxi = is_taxi
	name = "Taxi" if taxi else "Car"
	motion_mode = MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.68, 1.05, 4.05)
	shape.shape = box
	shape.position.y = 0.82
	add_child(shape)


func _ready() -> void:
	var body: Node3D = load("res://assets/models/car.glb").instantiate()
	add_child(body)
	damage = CarDamage.new(self, body)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			match m.mesh.surface_get_material(s).resource_name:
				"lata": m.set_surface_override_material(s, _coat(m.mesh.surface_get_material(s)))
				"vidro_carro": m.set_surface_override_material(s, _pane())
	for i in 4:
		var hub := Node3D.new()
		hub.position = WHEELS[i]
		add_child(hub)
		var w: Node3D = load("res://assets/models/car_wheel.glb").instantiate()
		w.rotation.z = PI / 2
		var spin := Node3D.new()
		spin.add_child(w)
		hub.add_child(spin)
		_wheels.append(spin)
		if i < 2:
			_front.append(hub)
	_column = load("res://assets/models/car_steering.glb").instantiate()
	add_child(_column)
	_column.position = Vector3(-0.37, 0.93, -0.36)
	_column.rotation.x = -0.45
	if taxi:
		var sign_: Node3D = load("res://assets/models/taxi_sign.glb").instantiate()
		add_child(sign_)
		sign_.position = Vector3(0, 1.41, 0.25)
	var s: AudioStreamWAV = load("res://assets/audio/things/engine_0.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_engine.stream = s
	_engine.bus = "Things"
	_engine.unit_size = 3.5
	_engine.max_distance = 45.0
	_engine.position = Vector3(0, 0.6, -1.4)
	add_child(_engine)


func _coat(base: StandardMaterial3D) -> StandardMaterial3D:
	if not _paints.has(paint):
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = Color(PAINTS[paint % PAINTS.size()])
		m.metallic = 0.15
		_paints[paint] = m
	return _paints[paint]


static func _pane() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.32, 0.42, 0.43, 0.3)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.08
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


func player_drives() -> bool:
	return riding != null and mode == Mode.PLAYER


## Poe alguem ao volante: uma pessoa do elenco, sentada, com as maos no aro.
func seat_driver(who: int) -> void:
	driver = load("res://assets/models/people/p%02d.glb" % who).instantiate()
	add_child(driver)
	driver.position = DRIVER + Vector3(0, -0.02, 0.05)
	driver.rotation.y = PI
	for m: MeshInstance3D in driver.find_children("*", "MeshInstance3D", true, false):
		m.layers = 1 if m.name.begins_with("body") else 1 | 4
	var rig := BodyRig.new(driver)
	rig.play("sit", 1.0, 0.0)
	rig.play("sit", 0.1, 0.0)
	rig.touch("l", to_global(Vector3(-0.53, 0.95, -0.38)), 1.0)
	rig.touch("r", to_global(Vector3(-0.21, 0.95, -0.38)), 1.0)
	rig.curl = 0.8
	rig.settle(0.1)


# ---------- voce

func verb() -> String:
	if taxi and driver:
		return "entrar no táxi" if absf(speed) < 1.0 else ""
	if driver:
		return "pedir o carro" if absf(speed) < 1.0 else ""
	return "dirigir"


func use(p: Player) -> void:
	if taxi and driver:
		if absf(speed) < 1.0:
			hailed = maxf(hailed, 20.0)
			Events.taxi_opened.emit(self)
		return
	if driver:
		if absf(speed) >= 1.0:
			return
		Events.spoke.emit("Pode levar. A gente vai junto.", 2.6)
	drive(p)


func drive(p: Player) -> void:
	if driver: # ele passa para o lado: aqui o que e de um e de todos
		driver.position.x = RIDER.x + 0.05
		driver = null
	mode = Mode.PLAYER
	kept = true
	rail.clear()
	riding = p
	p.enter_car(self, DRIVER)
	town.adopt(self)
	Sfx.play("door_close", global_position + Vector3.UP, -4.0)
	Events.add_fact("você", "dirigiu", "um carro", global_position)


func leave() -> void:
	var p := riding
	if p == null:
		return
	riding = null
	if mode == Mode.PLAYER:
		mode = Mode.PARKED
	Sfx.play("door_close", global_position + Vector3.UP, -4.0)
	p.leave_car(_way_out(p))


## Sai sem abrir a porta: a cena mudou.
func release() -> void:
	var p := riding
	riding = null
	if mode == Mode.PLAYER:
		mode = Mode.PARKED
		speed = 0.0
	if p:
		p.leave_car(p.global_position)


## O primeiro lado livre: a porta do motorista, a do outro lado, atras, na frente.
func _way_out(p: Player) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.26
	q.shape = ball
	q.collision_mask = Usable.WORLD | Usable.WALL
	q.exclude = [p.get_rid(), get_rid()]
	for o: Vector3 in [Vector3(-1.35, 0, 0.2), Vector3(1.35, 0, 0.2), Vector3(-1.35, 0, 1.4), Vector3(1.35, 0, 1.4), Vector3(0, 0, 2.7), Vector3(0, 0, -2.7)]:
		var at := to_global(o)
		q.transform.origin = at + Vector3.UP * 0.9
		var wall := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, at + Vector3.UP * 0.9)
		wall.exclude = q.exclude
		if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(wall).is_empty():
			return at
	return to_global(Vector3(0, 1.45, 0))


## Pancada em qualquer ponto da lata: amassa, quebra vidro, fere o motor. `force` em m/s.
func batter(at: Vector3, way: Vector3, force: float, shot := false) -> void:
	damage.hit(at, way, force, shot)
	if not shot:
		Sfx.play("crash", at, clampf(force * 1.4 - 16.0, -16.0, 2.0), "Things", 1.2 if force < 3.0 else 1.0)
	if damage.dead() and mode == Mode.TRAFFIC:
		mode = Mode.PARKED
		rail.clear()
	elif driver and mode == Mode.TRAFFIC:
		_stuck = -1.5


func honk() -> void:
	Sfx.play("horn", global_position + Vector3.UP * 0.7, -2.0)
	Events.emit_stimulus("noise", "buzina", global_position, 14.0, self)


func _physics_process(delta: float) -> void:
	_crash_wait -= delta
	hailed = maxf(0.0, hailed - delta)
	match mode:
		Mode.PLAYER: _drive(delta)
		Mode.TRAFFIC: _follow_rail(delta)
		Mode.PARKED: _coast(delta)
	_dress(delta)
	damage.tick(delta)
	if riding:
		riding.ride(delta)
	if absf(speed) > 1.2:
		_run_into_people()


func _drive(delta: float) -> void:
	var gas := 0.0
	var turn := 0.0
	var hold := false
	if riding and not riding.locked:
		gas = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		turn = float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
		hold = Input.is_physical_key_pressed(KEY_SPACE)
	_move(gas, turn, hold, delta)


func _coast(delta: float) -> void:
	if speed != 0.0:
		_move(0.0, 0.0, true, delta)


## Modelo de bicicleta: as rodas da frente viram, o carro gira em torno das de tras.
func _move(gas: float, turn: float, hold: bool, delta: float) -> void:
	var braking := gas != 0.0 and speed != 0.0 and signf(gas) != signf(speed)
	var grip := (Events.world as City).sky.grip()
	if damage.dead():
		gas = 0.0
	if hold:
		if absf(speed) > 7.0 and _crash_wait <= 0.0:
			_crash_wait = 0.7
			Sfx.play("skid", global_position, -8.0)
		speed = move_toward(speed, 0.0, brakes * 1.2 * grip * delta)
	elif braking:
		speed = move_toward(speed, 0.0, brakes * grip * delta)
	elif gas != 0.0:
		var top := (top_speed if gas > 0.0 else -reverse_speed) * damage.pace()
		speed = move_toward(speed, top, pull * grip * (1.0 - 0.6 * absf(speed) / top_speed) * delta)
	else:
		speed = move_toward(speed, 0.0, 1.3 * delta)
	var sharp := steer_angle * lerpf(1.0, 0.3, clampf(absf(speed) / top_speed, 0.0, 1.0))
	steer = move_toward(steer, turn * sharp * lerpf(0.6, 1.0, grip), delta * 1.5)
	if not damage.flat.is_empty() and absf(speed) > 1.0: # puxa para o lado do pneu murcho
		for i: int in damage.flat:
			steer -= signf((WHEELS[i] as Vector3).x) * 0.05 * delta * 3.0
	rotate_y(speed / wheelbase * tan(steer) * delta)
	var fwd := -global_basis.z
	velocity = fwd * speed
	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0
	if get_slide_collision_count() > 0:
		_hit_wall(fwd)


func _hit_wall(fwd: Vector3) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is Citizen:
			continue
		var into := maxf(0.0, -hit.get_normal().dot(fwd * signf(speed)))
		var force := absf(speed) * into
		if force < 0.4:
			continue
		if force > 1.5 and _crash_wait <= 0.0:
			_crash_wait = 0.5
			Sfx.play("crash", hit.get_position(), clampf(force * 1.6 - 14.0, -14.0, 4.0))
			Events.emit_stimulus("noise", "batida", hit.get_position(), 20.0, self)
			if riding:
				riding.crash(force)
			batter(hit.get_position(), hit.get_normal(), force)
			var other := hit.get_collider() as Car
			if other:
				other.pushed(fwd * signf(speed) * force)
				other.batter(hit.get_position(), -hit.get_normal(), force * 0.8)
			else:
				Matter.strike({"collider": hit.get_collider(), "position": hit.get_position(), "normal": hit.get_normal()}, fwd * signf(speed), force * 1.4, false)
				Wounds.spray(Events.world, hit.get_position(), hit.get_normal(), clampi(int(force * 4.0), 6, 50), Color("8d9896"))
		speed *= clampf(1.0 - into * 1.1, -0.12, 1.0)
		return


## Outro carro bateu neste: anda um pouco com o tranco.
func pushed(v: Vector3) -> void:
	if mode == Mode.PARKED:
		speed = clampf(-global_basis.z.dot(v) * 0.5, -5.0, 5.0)
	else:
		speed = 0.0
		_stuck = -2.0


## Gente na frente do carro. No transito ele freia; no volante, freia quem quiser.
func _run_into_people() -> void:
	var city := Events.world as City
	var fwd := -global_basis.z * signf(speed)
	for c in city.citizens:
		if not c.visible or c.global_position.distance_to(global_position) > 3.2:
			continue
		var l := to_local(c.global_position)
		if absf(l.x) < 1.05 and absf(l.z) < HALF + 0.3 and l.z * signf(speed) < 0.6:
			c.run_over((fwd + (c.global_position - global_position).normalized() * 0.4).normalized(), absf(speed), riding if mode == Mode.PLAYER else null)
			if not _hurt.has(c) and mode == Mode.PLAYER:
				_hurt[c] = true
				Sfx.play("body", c.global_position + Vector3.UP * 0.5, 2.0)
				riding.crash(absf(speed) * 0.4)
				if absf(speed) > 4.0:
					damage.hit(c.global_position + Vector3.UP * 0.7, -fwd, absf(speed) * 0.35, false)
			speed *= 0.9
	var p := city.player
	if p.car == null and p.global_position.distance_to(global_position) < 3.2 and p.global_position.y < 1.0:
		var l := to_local(p.global_position)
		if absf(l.x) < 1.05 and absf(l.z) < HALF + 0.3 and absf(speed) > 2.0 and _crash_wait <= 0.0:
			_crash_wait = 1.0
			p.shoved(fwd + global_basis.x * signf(l.x) * 0.6, absf(speed) * 0.7)
			p.vitals.hurt(clampf((absf(speed) - 1.5) * 0.085, 0.04, 0.95), "carro", "thigh_l", absf(speed) > 5.0)
			speed *= 0.3


# ---------- transito

func _follow_rail(delta: float) -> void:
	if rail.size() < 3:
		town.extend_rail(self)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.12
		_clear = _free_ahead()
	var want := cruise
	var waiting := hailed > 0.0 and _near_caller()
	if waiting:
		want = 0.0
	want = minf(want, maxf(0.0, (_clear - 1.6) * 1.1))
	# devagar nas curvas
	if rail.size() > 1:
		var way := (rail[1] - rail[0]).normalized()
		want = minf(want, lerpf(2.8, cruise, clampf((-global_basis.z).dot(way) * 3.0 - 2.0, 0.0, 1.0)))
	speed = move_toward(speed, want, delta * (brakes if want < speed else 2.6))
	if speed < 0.3 and want < 0.3 and not waiting:
		_stuck += delta
		if _stuck > 1.8 and is_instance_valid(_block) and _block.mode == Mode.PARKED:
			_go_around(_block)
		if _stuck > 5.0:
			_stuck = randf_range(-3.0, 0.0)
			if global_position.distance_to((Events.world as City).player.global_position) < 25.0:
				honk()
	else:
		_stuck = maxf(0.0, _stuck - delta)
	var go := speed * delta
	while go > 0.0 and not rail.is_empty():
		var to := rail[0] - global_position
		to.y = 0.0
		var d := to.length()
		if d <= go:
			global_position = Vector3(rail[0].x, 0, rail[0].z)
			rail.pop_front()
			go -= d
		else:
			global_position += to / d * go
			go = 0.0
	if not rail.is_empty():
		var ahead := rail[0]
		if global_position.distance_to(ahead) < 1.5 and rail.size() > 1:
			ahead = rail[1]
		var way := ahead - global_position
		if way.length() > 0.3:
			var yaw := atan2(-way.x, -way.z)
			var turn := wrapf(yaw - rotation.y, -PI, PI)
			steer = lerpf(steer, clampf(turn * 1.2, -0.5, 0.5), minf(1.0, delta * 6.0))
			rotation.y += turn * minf(1.0, delta * maxf(speed, 0.2) * 0.9)


## Deixaram um carro no meio da rua: passa pelo lado que tiver mais espaco e volta para a faixa.
func _go_around(o: Car) -> void:
	if rail.is_empty() or _passing == o:
		return
	var fwd := -global_basis.z
	fwd = Vector3(roundf(fwd.x), 0, roundf(fwd.z))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var ahead := (o.global_position - global_position).dot(fwd)
	if fwd.length() != 1.0 or (rail[0] - global_position).dot(fwd) < ahead + 7.0:
		return
	var lat := (o.global_position - global_position).dot(side)
	var shift := lat + 2.2 if lat + 2.2 < 1.6 else lat - 2.2
	_passing = o
	_stuck = 0.0
	var line := global_position
	rail.push_front(line + fwd * (ahead + 7.0))
	rail.push_front(line + fwd * (ahead + 3.2) + side * shift)
	rail.push_front(line + fwd * maxf(1.5, ahead - 2.6) + side * shift)


## Quem chamou esta ao lado, ou ja ficou para tras.
func _near_caller() -> bool:
	var p := (Events.world as City).player
	return to_local(p.global_position).z > -5.0 and global_position.distance_to(p.global_position) < 14.0


## Metros ate o que estiver na frente: carro, gente, voce, ou alguem no cruzamento.
func _free_ahead() -> float:
	var city := Events.world as City
	var fwd := -global_basis.z
	var right := global_basis.x
	var best := INF
	var bodies: Array[Vector3] = []
	for c in city.citizens:
		if c.visible:
			bodies.append(c.global_position)
	if city.player.car == null:
		bodies.append(city.player.global_position)
	for p in bodies:
		var d := p - global_position
		var ahead := d.dot(fwd)
		if ahead > 0.0 and ahead < 16.0 and absf(d.dot(right)) < 1.5:
			best = minf(best, ahead - HALF)
	_block = null
	if _passing and (not is_instance_valid(_passing) or to_local(_passing.global_position).z > 3.0):
		_passing = null
	for o in town.cars:
		if o == self or o == _passing:
			continue
		var d := o.global_position - global_position
		var ahead := d.dot(fwd)
		if ahead > 0.0 and ahead < 20.0 and absf(d.dot(right)) < 1.75:
			var along := absf(o.global_basis.z.dot(fwd))
			var free := ahead - HALF - lerpf(0.9, HALF, along)
			if free < best:
				best = free
				_block = o
	var gap := town.wait_at_cross(self)
	if _stuck > 3.5: # ninguem cede: alguem vai
		gap = INF
	return minf(best, gap)


# ---------- aparencia

func _dress(delta: float) -> void:
	for w in _wheels:
		w.rotate_x(-speed * delta / 0.3)
	for h in _front:
		h.rotation.y = steer
	_column.rotation.z = steer * 3.0
	var on := mode != Mode.PARKED or absf(speed) > 0.3
	if on != _engine.playing:
		_engine.playing = on
	if on:
		var k := clampf(absf(speed) / top_speed, 0.0, 1.0)
		_engine.pitch_scale = 0.75 + 1.5 * k
		_engine.volume_db = lerpf(-20.0, -8.0, k) + (2.0 if mode == Mode.PLAYER else -4.0)
	var dark := mode == Mode.PLAYER and (Events.world as City).hour != "dia"
	if dark and _lamp == null:
		_lamp = SpotLight3D.new()
		_lamp.light_color = Color("dfe3d8")
		_lamp.light_energy = 5.0
		_lamp.spot_range = 26.0
		_lamp.spot_angle = 34.0
		_lamp.position = Vector3(0, 0.75, -2.1)
		_lamp.rotation.x = -0.07
		add_child(_lamp)
	if _lamp:
		_lamp.visible = dark
