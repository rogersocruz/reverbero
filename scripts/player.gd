class_name Player
extends CharacterBody3D
## Primeira pessoa com um corpo so: a mesma malha que o jogador ve olhando para baixo faz sombra e aparece no espelho.
## A cabeca (camada 2) so existe para espelhos e sombras, porque a camera esta dentro dela.

@export var eye_height := 1.65
@export var crouch_eye := 1.02
@export var walk_speed := 1.5
@export var run_speed := 3.7
@export var crouch_speed := 0.8
@export var tired_walk := 0.8 ## fracao do andar quando o folego acabou
@export var recover_to_run := 0.3 ## folego minimo para voltar a correr depois de esgotar
@export var stand_height := 1.72
@export var crouch_height := 1.12
@export var mouse_sensitivity := 0.0021
@export var bob_amount := 0.022
@export var run_bob := 0.05
@export var reach := 2.0
@export var jump_height := 0.45 ## metros
@export var jump_cost := 0.05 ## folego por pulo
@export var air_control := 0.35 ## quanto se muda de direcao no ar
@export var neck_back := 0.125 ## o pescoco fica atras dos olhos
@export var bow_back := 0.07
@export var shove_strength := 2.6 ## m/s que um empurrao da em quem o leva
@export var bump_speed := 2.4 ## m/s; daqui para cima, esbarrar em alguem derruba
@export var face_light := 0.9 ## luz que so o rosto dos moradores recebe, de perto
@export var scope_fov := 13.0 ## campo de vista pelo binoculo, em graus
@export var fly_speed := 5.0
@export var fly_boost := 3.0

var held: Usable
var bag: Usable ## nas costas
var pockets: Array[Pouch] = []
var _back: BoneAttachment3D
var _straps: Node3D ## so existem com a mochila vestida
var locked := false
var scoping := false ## olhando pelo que tem "zooms"
var zoom := 0.0 ## 0..1
var _fov := 62.0
var aiming := false ## botao direito apertado
var using := false ## botao esquerdo ou R apertado, para o que se usa segurando
var _over := 0.0 ## passando por cima de algo no chao
var _over_want := 0.0
var _slow := 1.0 ## empurrar peso ou pisar em alguem atrasa
var _next_shot := 0.0
var car: Car ## dentro de um carro, no volante ou de carona
var _seat_at := Vector3.ZERO
var _glance := 0.0 ## no carro, a cabeca vira e o corpo nao
var _low := 0.0 ## quanto os olhos descem por estar sentado no carro
var _greeted := 0.0
var _arc: ThrowArc
@export var body_mass := 70.0 ## kg
@export var kick_limit := 3.0 ## kg: ate aqui o pe empurra sem sentir
@export var shot_gap := 0.42
@export var shot_reach := 90.0
@export var shot_damage := 2.2
var _chew := 0.0 ## a cabeca acompanha a mastigacao
var running := false
var crouching := false
var flying := false
var noclip := false
var speed_scale := 1.0 ## multiplicador do console
var _crouch := 0.0
var _run_mix := 0.0
var _spent := false
var _pitch := 0.0
var _kick := Vector3.ZERO ## tranco da camera: inclinacao, giro, tombo
var _pushed := Vector3.ZERO ## empurrao recebido
var _seated := 0.0
var seat: Node3D ## onde esta sentado
@onready var cam: Camera3D = $Camera
var hands := Hands.new()
var vitals := Vitals.new()
var habit := Habit.new()
var smoking: Cigarette ## o que esta sendo fumado
var against := 0.0 ## 0..1, a arma voltada para si (segurar X); solta, desiste
@export var against_seconds := 2.4
@onready var body: Node3D = $Body
@onready var _shape: CollisionShape3D = find_children("*", "CollisionShape3D", false, false)[0]
var rig: BodyRig
var _jump_from := 3.0 ## velocidade vertical na saida do chao
var _air_time := 0.0
var _land := 0.0 ## segundos que faltam da aterrissagem
var _bump_wait := 0.0
var _dip := 0.0 ## a camera afunda ao cair
var _lean := Vector3.ZERO
var _stooped := 0.0 ## abaixado para pegar algo, 0..1
var _queued := Callable() ## o que foi pedido com a mao ocupada pegando algo
var _want_jump := 0.0
@export var swim_seconds := 48.0 ## quanto se nada ate faltar o ar
@export var swim_depth := 1.42 ## m de agua: dai em diante nao da pe
var _deep := 0.0
var _splash_wait := 0.0


func _ready() -> void:
	add_child(vitals)
	add_child(habit)
	cam.position.y = eye_height
	_fov = cam.fov
	rig = BodyRig.new(body)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2 if m.name.begins_with("head") else 1
		m.extra_cull_margin = 1.0
	# de perto o rosto dos outros nunca some na sombra: uma luz fraca que so existe para eles
	var fill := OmniLight3D.new()
	fill.light_color = Color("c9d2cf")
	fill.light_energy = face_light
	fill.light_specular = 0.15
	fill.omni_range = 5.0
	fill.omni_attenuation = 0.7
	fill.light_cull_mask = 4
	fill.position = Vector3(0.25, 0.3, 0)
	cam.add_child(fill)
	cam.add_child(hands)
	hands.setup(self)
	hands.struck.connect(_strike)
	for side: String in ["esquerdo", "direito"]:
		var p := Pouch.new("bolso " + side, Vector2i(1, 2), 0.09)
		add_child(p)
		pockets.append(p)
	_back = BoneAttachment3D.new()
	_back.bone_name = "chest"
	rig.sk.add_child(_back)


func look(rel: Vector2) -> void:
	if locked:
		return
	# de longe, a mesma mao move menos
	var fine := mouse_sensitivity * cam.fov / _fov
	if car:
		_glance = clampf(_glance - rel.x * fine, -2.4, 2.4)
	else:
		rotate_y(-rel.x * fine)
	hands.look(rel * cam.fov / _fov)
	_pitch = clampf(_pitch - rel.y * fine, -1.35, 1.35)


## Pede um pulo; vale por um instante, para quem aperta pouco antes de tocar o chao.
func jump() -> void:
	if not locked and car == null:
		_want_jump = 0.15


## Sai do chao, se houver chao e folego.
func _leap() -> void:
	if not is_on_floor() or crouching or flying or BodyAudio.air < jump_cost:
		return
	_jump_from = sqrt(2.0 * 9.8 * jump_height)
	velocity.y = _jump_from
	_want_jump = 0.0
	_land = 0.0
	if not BodyAudio.endless_air:
		BodyAudio.air -= jump_cost
	BodyAudio.step(true, 0.7)


func _physics_process(delta: float) -> void:
	if car: # quem me leva e o carro, no passo dele: ride()
		return
	var v := Vector2.ZERO
	var wants_run := false
	var wants_crouch := false
	if not locked:
		v.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		v.y = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		wants_run = Input.is_physical_key_pressed(KEY_SHIFT)
		wants_crouch = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
	if flying:
		_stand_up()
		_fly(v, delta)
		return
	if seat:
		_sit(v, delta)
		return
	crouching = wants_crouch or (crouching and not _can_stand())
	# sem folego nao corre; so volta a correr depois de recuperar um pouco
	if BodyAudio.air <= 0.0:
		_spent = true
	elif BodyAudio.air > recover_to_run:
		_spent = false
	running = wants_run and not crouching and not _spent and v.y <= 0.0 and v != Vector2.ZERO
	BodyAudio.holding = not locked and not running and Input.is_physical_key_pressed(KEY_F) and BodyAudio.air > 0.05
	_crouch = move_toward(_crouch, float(crouching), delta * 4.5)
	_fit_shape()
	var top := walk_speed * lerpf(tired_walk, 1.0, smoothstep(0.0, 0.3, BodyAudio.air))
	if crouching:
		top = crouch_speed
	elif running:
		top = run_speed
	top *= speed_scale * _slow * habit.pace() * lerpf(0.72, 1.0, smoothstep(0.0, 0.35, vitals.health))
	var deep := Water.depth(global_position)
	if deep > 0.05:
		top *= lerpf(1.0, 0.42, clampf(deep / 1.1, 0.0, 1.0))
		running = running and deep < 0.5
	if aiming:
		top *= 0.75
	var dir := (global_basis * Vector3(v.x, 0, v.y)).normalized() * top
	var grip := 7.0 * maxf(1.0, speed_scale) * (1.0 if is_on_floor() else air_control)
	velocity.x = move_toward(velocity.x, dir.x, delta * grip)
	velocity.z = move_toward(velocity.z, dir.z, delta * grip)
	if habit.drunk() > 0.05 and is_on_floor() and v != Vector2.ZERO: # as pernas nao seguem a linha
		velocity += global_basis.x * habit.stagger() * delta * 6.0
	velocity += _pushed
	_pushed = Vector3.ZERO
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	if deep > 0.05 or _deep > 0.05:
		_wade(deep, delta)
	if _queued.is_valid() and not hands.busy():
		var what := _queued
		_queued = Callable()
		if not locked:
			what.call()
	_want_jump -= delta
	if _want_jump > 0.0:
		_leap()
	_turn_gun(delta)
	var falling := -velocity.y
	var before := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	_bump(before)
	_tread(before, delta)
	if is_on_floor():
		if _air_time > 0.12:
			_touch_down(falling)
		_air_time = 0.0
	else:
		_air_time += delta
	var real := Vector2(velocity.x, velocity.z).length()
	BodyAudio.running = running and real > walk_speed * 1.2
	BodyAudio.moving = real > 0.3
	_animate(minf(real, run_speed * 1.6), delta)
	_place_camera(minf(real, run_speed), delta)


## Dentro d'agua: quem cai faz onda, quem anda empurra, e onde nao da pe o corpo boia com os olhos de fora. Espaco sobe.
func _wade(deep: float, delta: float) -> void:
	var w := Water.at(global_position + Vector3.UP * 0.02)
	if w and _deep <= 0.05:
		w.splash(global_position, clampf(-velocity.y * 0.9 + 0.6, 0.6, 5.0))
	_deep = deep
	BodyAudio.swimming = w != null and deep > swim_depth - 0.12
	if w == null:
		return
	if deep > swim_depth - 0.12:
		# nadar cansa; sem folego, a agua entra
		if not BodyAudio.endless_air:
			BodyAudio.air = maxf(0.0, BodyAudio.air - delta / (swim_seconds * BodyAudio.lungs))
		if BodyAudio.air <= 0.0:
			vitals.drain(0.05 * delta, "água")
		var want := (deep - swim_depth) * 3.0
		velocity.y = move_toward(velocity.y, clampf(want, -1.0, 1.6), delta * 14.0)
		if Input.is_physical_key_pressed(KEY_SPACE) and not locked:
			velocity.y = maxf(velocity.y, 1.0)
	var tide := Shore.current(global_position) # o mar devolve quem vai longe
	if tide != Vector3.ZERO:
		var along := velocity.dot(tide.normalized())
		velocity += tide.normalized() * clampf(tide.length() - along, 0.0, delta * 9.0)
	# na beira, Espaco sobe para fora, fundo ou raso
	if is_on_wall() and Input.is_physical_key_pressed(KEY_SPACE) and not locked:
		velocity.y = maxf(velocity.y, 3.0)
	var pace := Vector2(velocity.x, velocity.z).length()
	_splash_wait -= delta * pace
	if _splash_wait <= 0.0 and pace > 0.3:
		_splash_wait = 0.62
		w.ripple(global_position, 0.35)
		Sfx.play("wade", global_position + Vector3.UP * deep, -12.0)


## Correr para cima de alguem derruba a pessoa; e quem corre perde o passo.
func _bump(before: Vector3) -> void:
	_bump_wait -= get_physics_process_delta_time()
	if before.length() < bump_speed or _bump_wait > 0.0:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var c := hit.get_collider() as Citizen
		if c == null or before.normalized().dot(-hit.get_normal()) < 0.35:
			continue
		_bump_wait = 0.8
		if not c.bumped(before.normalized(), before.length()):
			continue
		velocity.x = before.x * 0.25
		velocity.z = before.z * 0.25
		_kick += Vector3(-0.13, 0.0, 0.07 if hit.get_normal().dot(global_basis.x) > 0.0 else -0.07)
		_dip = 0.09
		rig.jolt(-before, 0.8)
		BodyAudio.startle(0.5)
		return


## O que esta no chao, no caminho: o leve vai com o pe, o baixo se passa por cima, o grande se empurra devagar.
func _tread(before: Vector3, delta: float) -> void:
	_over_want = 0.0
	var slow := 1.0
	if before.length() > 0.2 and is_on_floor():
		var way := before.normalized()
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.3
		q.shape = ball
		q.transform.origin = global_position + Vector3.UP * 0.2 + way * 0.18
		q.collision_mask = Usable.LOOSE
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
			if hit.collider is Citizen:
				var c := hit.collider as Citizen
				_over_want = 0.24
				slow = minf(slow, 0.55)
				c.stepped_on(way, body_mass)
			elif hit.collider is Usable:
				var u := hit.collider as Usable
				if not u.has_tag("portable") or u.global_position.y > global_position.y + 0.35:
					continue
				var tall := (u.global_transform * u.extent()).size.y
				var kg := u.kilos()
				if tall < 0.035: # papel, talher deitado: nem se nota
					continue
				if u.has_tag("bounces") or kg < kick_limit:
					var side := way.cross(Vector3.UP) * signf((u.global_position - global_position).dot(way.cross(Vector3.UP))) * 0.25
					u.nudge((way + side) * before.length() * (1.5 if u.has_tag("bounces") else lerpf(1.15, 0.8, kg / kick_limit)))
				elif tall < 0.32:
					_over_want = maxf(_over_want, minf(tall, 0.24))
					slow = minf(slow, 0.8)
				else:
					var share := clampf(1.0 - kg / (body_mass * 0.5), 0.25, 0.9)
					u.nudge(way * before.length() * share)
					slow = minf(slow, share)
	_slow = move_toward(_slow, slow, delta * 4.0)
	_over = move_toward(_over, _over_want, delta * (1.6 if _over_want > _over else 0.9))


## Bate no chao: som, joelhos e camera conforme a queda.
func _touch_down(fall: float) -> void:
	_land = 0.45
	_dip = clampf(fall * 0.03, 0.03, 0.22)
	BodyAudio.step(true, clampf(fall / 2.6, 0.6, 1.8))
	if fall > 5.0:
		BodyAudio.startle(0.5)
	vitals.fell(fall)


func _animate(speed: float, delta: float) -> void:
	_land -= delta
	_dip = move_toward(_dip, 0.0, delta * 0.35)
	if _air_time > 0.08 and not crouching:
		rig.hold_at("jump_air", (_jump_from - velocity.y) / (2.0 * _jump_from), delta)
		_finish_pose(delta)
		return
	_run_mix = move_toward(_run_mix, smoothstep(walk_speed * 1.1, run_speed * 0.9, speed), delta * 4.0)
	if speed > 0.15:
		# de costas, o mesmo passo ao contrario
		var back := -1.0 if (velocity * global_basis).z > 0.2 else 1.0
		var step := rig.move("crouch_walk", speed * delta * back, delta) if crouching else rig.move("walk", speed * delta * back, delta, "run", _run_mix)
		if step and Debris.under(global_position + velocity.normalized() * 0.15):
			Sfx.play("glass", global_position, -20.0, "Things", 1.5)
		if step and (Events.world as City).sky.falls_on(global_position + Vector3.UP):
			Sfx.play("wade", global_position, -24.0, "Things", 1.4)
		if step:
			BodyAudio.step(_run_mix > 0.5, 0.35 if crouching else clampf(speed / walk_speed, 0.5, 1.6))
	elif _land > 0.0 and not crouching:
		rig.play("jump_land", delta, 0.08)
	else:
		rig.play("crouch" if crouching or _stooped > 0.3 else "idle_a", delta, 0.3)
	_finish_pose(delta)


func _finish_pose(delta: float) -> void:
	rig.breathe(BodyAudio.chest, BodyAudio.effort())
	rig.add("chest", 0.0, hands.torso())
	rig.head(-hands.torso() * 0.8, -_pitch * 0.7)


## Fase do passo, 0..1, para as maos balancarem junto com as pernas.
func step_phase() -> float:
	return rig.phase


func _place_camera(speed: float, delta: float) -> void:
	# abaixar para pegar: so quem esta de pe e no chao
	_stooped = hands.stoop() * (1.0 - _crouch) if seat == null and car == null and not flying else 0.0
	var turn := rig.phase * TAU
	var amount := minf(speed / walk_speed, 1.0)
	var bob := lerpf(bob_amount, run_bob, _run_mix) * amount
	var heave := (BodyAudio.chest - 0.5) * lerpf(0.006, 0.026, BodyAudio.effort())
	# o corpo desce quando o pe toca o chao (fases 0 e 0.5) e pende para o pe de apoio
	var eye := lerpf(eye_height, crouch_eye, smoothstep(0.0, 1.0, _crouch)) + heave - pow(cos(turn), 2.0) * bob - _dip + _over - _low - _stooped * 0.8
	# os olhos giram em torno do pescoco: olhar para baixo leva a camera para a frente, e o peito nao tapa a vista
	var nod := Vector3(0, 0.13, -neck_back).rotated(Vector3.RIGHT, _pitch * 0.8) - Vector3(0, 0.13, -neck_back)
	cam.position = Vector3(-sin(turn) * bob * 0.6, eye, -0.24 * _stooped) + nod
	_kick = _kick.lerp(Vector3.ZERO, 1.0 - exp(-delta * 9.0))
	cam.rotation = habit.swim() + Vector3(_pitch + _kick.x, _kick.y + _glance, sin(turn) * 0.009 * _run_mix * amount + _kick.z)
	_look_far(delta)
	_chew = maxf(0.0, _chew - delta)
	cam.rotation.x += sin(_chew * 15.0) * 0.0045 * minf(1.0, _chew)
	_seat_body(delta)
	hands.update(delta, speed, BodyAudio.chest)
	rig.settle(delta)


## O binoculo sobe ao olho e a vista fecha; largar, correr ou guardar abaixa.
func _look_far(delta: float) -> void:
	_next_shot -= delta
	_greeted -= delta
	if scoping and (held == null or not held.has_tag("zooms") or running or locked):
		scoping = false
	if aiming and (locked or running or seat and not (held and Uses.second(held) == "eye")):
		aiming = false
	hands.study = hands.study if not aiming or Uses.second(held) != "study" else true
	var near := scope_fov
	if held and held.has_tag("takes_photos"):
		near = Photo.FOV
	elif held and held.has_tag("shoots"):
		near = 46.0
	zoom = move_toward(zoom, float(sighting()), delta * (2.6 if held and held.has_tag("zooms") else 4.5))
	cam.fov = lerpf(_fov, near, smoothstep(0.45, 1.0, zoom))
	if _arc == null:
		_arc = ThrowArc.new()
		get_parent().add_child(_arc)
	_arc.show_path(self, aiming and held != null and Uses.second(held) == "throw" and not hands.busy())


## O que se leva ao olho (binoculo, camera, arma) esta no olho.
func sighting() -> bool:
	return scoping or (aiming and held != null and Uses.second(held) == "eye")


# ---------- os dois botoes

## Botao esquerdo: o uso normal do que esta na mao. Mirando para jogar, joga; arma atira; lamina ataca; mao vazia empurra.
func primary() -> void:
	if car:
		if car.player_drives():
			car.honk()
		return
	if held and aiming and Uses.second(held) == "throw":
		throw()
		aiming = false
	elif held and held.has_tag("shoots"):
		shoot()
	elif held and Uses.verb_of(held) != "":
		use_held()
	else:
		attack()


## Botao direito: mira, ou o segundo uso. De maos vazias, um aceno.
func secondary(on: bool) -> void:
	if not on:
		if aiming and held and Uses.second(held) == "study":
			hands.study = false
		aiming = false
		return
	if locked or car:
		return
	if held == null:
		greet()
	else:
		aiming = true


## Aceno: quem ve responde, e isso conta.
func greet() -> void:
	if hands.busy() or _greeted > 0.0:
		return
	_greeted = 1.6
	hands.wave()
	Events.add_fact("você", "acenou para", "todos", global_position)
	for c in Events.world.get("citizens") as Array[Citizen]:
		if c.visible and c.global_position.distance_to(global_position) < 9.0 and (-global_basis.z).dot((c.global_position - global_position).normalized()) > 0.3:
			c.waved_at()
	(Events.world as City).town.hail(global_position)


## Um tiro: reto, instantaneo, e a rua inteira ouve. Mirando, vai onde se aponta.
func shoot() -> void:
	if against > 0.0: # a caminho, o gatilho nao responde
		if against > 0.97:
			_last_shot()
		return
	if hands.busy() or _next_shot > 0.0:
		return
	var gun := held
	_next_shot = shot_gap
	if gun.left <= 0:
		Sfx.play("dry", gun.global_position, -6.0)
		Events.spoke.emit("Sem balas. R recarrega.", 1.6)
		return
	gun.left -= 1
	var loose := (0.004 if zoom > 0.7 else 0.03) * (2.2 if velocity.length() > 2.0 else 1.0)
	var way := (-cam.global_basis.z + cam.global_basis.x * randfn(0.0, loose) + cam.global_basis.y * randfn(0.0, loose)).normalized()
	var from := cam.global_position
	hands.recoil()
	_kick += Vector3(0.055, randf_range(-0.012, 0.012), 0.012)
	BodyAudio.startle(0.7)
	Sfx.play("shot", gun.global_position, 10.0)
	var flash := OmniLight3D.new()
	flash.light_color = Color("e09a50")
	flash.light_energy = 3.0
	flash.omni_range = 7.0
	get_parent().add_child(flash)
	flash.global_position = from + way * 0.7
	get_tree().create_timer(0.06).timeout.connect(flash.queue_free)
	var q := PhysicsRayQueryParameters3D.create(from, from + way * shot_reach)
	q.exclude = (Events.world as City).bodies()
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	var limit: float = from.distance_to(wall.position) if wall else shot_reach
	var best := {}
	for c in Events.world.get("citizens") as Array[Citizen]:
		if not c.visible:
			continue
		var hit := c.hit_body.hit(from, from + way * limit, 0.015)
		if not hit.is_empty() and (best.is_empty() or float(hit.distance) < float(best.distance)):
			best = hit
			best["who"] = c
	if not best.is_empty():
		(best.who as Citizen).hurt({"weapon": gun.item_name, "cuts": true, "kind": "shot", "damage": shot_damage * float(best.scale), "from": best.point - way * 0.6, "way": way, "part": best.part, "scale": best.scale, "sweep": Vector3.UP, "by": self})
	elif wall and wall.collider is Animal:
		(wall.collider as Animal).hurt(way, 1.0)
	elif wall:
		BulletHole.at(wall)
	Events.emit_stimulus("shot", gun.item_name, from, 70.0, self)
	Events.add_fact("você", "atirou com", gun.item_name, global_position)


func chew() -> void:
	_chew = 1.5


## Mantem o pescoco debaixo dos olhos: as capturas inclinam o tronco, e sem isto o peito entraria na camera.
func _seat_body(delta: float) -> void:
	var neck := to_local(rig.bone_point("neck", Vector3.ZERO)) - body.position
	# olhando para baixo o tronco recua, como quem curva o pescoco para ver os pes
	var bow := maxf(0.0, -sin(_pitch)) * bow_back
	var want := Vector3(-neck.x * 0.5, 0, neck_back + bow - neck.z)
	_lean = _lean.lerp(want, minf(1.0, delta * 9.0))
	body.position = _lean + Vector3.UP * _over


func _fit_shape() -> void:
	var cap := _shape.shape as CapsuleShape3D
	cap.height = lerpf(stand_height, crouch_height, _crouch)
	_shape.position.y = cap.height / 2.0 + 0.01


func _stand_up() -> void:
	crouching = false
	running = false
	_crouch = 0.0
	_run_mix = 0.0
	BodyAudio.running = false
	BodyAudio.moving = false
	BodyAudio.holding = false
	_fit_shape()


func _can_stand() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	q.shape = ball
	q.exclude = [get_rid()]
	for y: float in [crouch_height + 0.12, stand_height - 0.22]:
		q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * y)
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return false
	return true


## Centro do rosto do corpo, para o espelho.
func face() -> Vector3:
	return rig.bone_point("head", Vector3(0, 0.09, 0.06))


func _fly(v: Vector2, delta: float) -> void:
	var up := 0.0
	var boost := 1.0
	if not locked:
		up = float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_C))
		boost = fly_boost if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	var dir := (cam.global_basis * Vector3(v.x, 0, v.y) + Vector3.UP * up).limit_length()
	velocity = velocity.lerp(dir * fly_speed * speed_scale * boost, minf(1.0, delta * 8.0))
	move_and_slide()
	rig.play("idle_a", delta)
	_finish_pose(delta)
	_place_camera(0.0, delta)


func set_flying(on: bool) -> void:
	flying = on
	velocity = Vector3.ZERO
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if on else CharacterBody3D.MOTION_MODE_GROUNDED
	if not on and noclip:
		set_noclip(false)


## Atravessar paredes sem voar seria cair pelo chao; por isso um liga o outro.
func set_noclip(on: bool) -> void:
	noclip = on
	_shape.disabled = on
	if on and not flying:
		set_flying(true)


## Chega a um lugar novo, parado e olhando para a frente.
func arrive(pos: Vector3, yaw: float) -> void:
	velocity = Vector3.ZERO
	global_position = pos + Vector3.UP * 0.02
	rotation.y = yaw
	_pitch = 0.0
	reset_physics_interpolation()


# ---------- no carro

func enter_car(c: Car, at: Vector3) -> void:
	seat = null
	set_flying(false)
	_stand_up()
	velocity = Vector3.ZERO
	aiming = false
	using = false
	scoping = false
	_glance = 0.0
	_over = 0.0
	_seat_at = at
	_shape.disabled = true
	_want_jump = 0.0
	car = c
	rotation.y = c.global_rotation.y


func leave_car(to: Vector3) -> void:
	car = null
	_low = 0.0
	_shape.disabled = noclip
	rotation.y += _glance
	_glance = 0.0
	velocity = Vector3.ZERO
	global_position = to + Vector3.UP * 0.02
	reset_physics_interpolation()


## Chamado pelo carro depois de andar, para o corpo nunca ficar um quadro atras do banco.
func ride(delta: float) -> void:
	global_position = car.to_global(_seat_at)
	rotation.y = car.global_rotation.y
	_low = move_toward(_low, 0.47, delta * 1.6)
	hands.steer = car.steer / car.steer_angle if car.player_drives() else 0.0
	rig.play("sit", delta, 0.3)
	_finish_pose(delta)
	_place_camera(0.0, delta)


## O carro bateu: o tranco chega aqui.
func crash(force: float) -> void:
	_kick += Vector3(-0.03, 0.0, randf_range(-0.02, 0.02)) * clampf(force, 0.5, 6.0)
	BodyAudio.startle(clampf(force * 0.12, 0.1, 0.9))
	if force > 6.0:
		hands.pain = maxf(hands.pain, 0.8)
	vitals.hurt((force - 3.5) * 0.035, "carro", "chest", force > 9.0)


func target() -> Node:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * reach)
	q.exclude = [get_rid()]
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.collider if hit else null


## O que a mira encontra, com ponto e normal; vazio = nada perto.
func aim(far: float) -> Dictionary:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * far)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)


## A mao ainda esta buscando um objeto: o comando espera ela chegar, em vez de se perder.
func _later(what: Callable) -> bool:
	if hands._pick <= 0.0:
		return false
	_queued = what
	return true


func interact() -> void:
	if _later(interact):
		return
	if car:
		if not car.player_drives():
			return
		if absf(car.speed) < 3.0:
			car.leave()
		else:
			Events.spoke.emit("Pare o carro primeiro. Espaço freia.", 1.6)
		return
	if hands.busy():
		return
	var t := target()
	if seat and not t is Citizen:
		stand()
	elif t is Usable:
		if not (t as Usable).has_tag("portable"):
			hands.push((t as Usable).touch_point())
		(t as Usable).use(self)
	elif t is Citizen:
		(t as Citizen).talk()
	elif t is Car:
		(t as Car).use(self)
	elif t is Animal:
		(t as Animal).pet(self)


## Senta num lugar e olha em volta; qualquer passo levanta.
func sit_on(where: Node3D) -> void:
	seat = where
	velocity = Vector3.ZERO
	_seated = 0.0


func stand() -> void:
	if seat == null:
		return
	global_position = seat.global_position + seat.global_basis.z * 0.55
	global_position.y = seat.global_position.y + 0.02
	seat = null


func _sit(v: Vector2, delta: float) -> void:
	_stand_up()
	if v != Vector2.ZERO and _seated > 0.6:
		stand()
		return
	_seated += delta
	var k := 1.0 - exp(-delta * 5.0)
	global_position = global_position.lerp(seat.global_position + seat.global_basis.z * 0.1, k)
	velocity = Vector3.ZERO
	rig.play("sit_down" if _seated < BodyRig.length_of("sit_down") else "sit", delta, 0.3)
	_finish_pose(delta)
	_place_camera(0.0, delta)
	cam.position.y -= 0.47 * smoothstep(0.1, 0.9, _seated)


func attack() -> void:
	if _later(attack):
		return
	if hands.busy() or seat or BodyAudio.air < 0.04:
		return
	hands.swing("" if held else "shove")
	if not BodyAudio.endless_air:
		BodyAudio.air -= 0.025
	Sfx.play("swing", cam.global_position - cam.global_basis.z * 0.4, -8.0)


## O golpe encosta: procura quem esta no arco e entrega o que o objeto sabe fazer (as etiquetas), nao o que ele e.
func _strike(kind: String) -> void:
	var way := -cam.global_basis.z
	var found := _in_arc(kind)
	var t: Node = found.get("who")
	if t is Usable:
		_kick += Vector3(0.02, 0, 0.012)
		if held:
			Matter.blow(t, (t as Usable)._middle(), way, 0.35 + (2.4 if held.has_tag("chops") else 0.0) + held.kilos() * (1.0 if held.has_tag("long") or held.has_tag("metal") else 0.6))
		Sfx.play("thud", (t as Usable).global_position, -6.0)
		return
	if t is Animal:
		_kick += Vector3(0.015, 0, 0.01)
		if held and kind != "shove":
			hands.stick()
			(t as Animal).hurt(way, 0.8 if held.has_tag("cuts") else 0.4)
		else:
			(t as Animal)._run_from(global_position) if (t as Animal)._k.legs else (t as Animal)._flock_up(global_position)
		return
	if t is Car or (t is StaticBody3D and not t is Citizen): # morador tambem e StaticBody3D
		_kick += Vector3(0.02, 0, 0.012)
		if held:
			Matter.strike({"collider": t, "position": found.at, "normal": -way}, way, 0.8 + held.kilos() * 1.5, false)
		Sfx.play("thud", found.at, -9.0, "Things", 1.2)
		return
	if not t is Citizen:
		return
	var c := t as Citizen
	if kind == "shove":
		_kick += Vector3(-0.015, 0, 0)
		c.shoved(way, shove_strength * (1.5 if running else 1.0))
		return
	hands.stick()
	_kick += Vector3(0.012, 0.03 if kind == "slash" else -0.03, 0.02 if kind == "slash" else -0.02)
	var sweep := cam.global_basis * (Hands.SWINGS[kind].sweep as Vector3)
	if held and held.has_tag("cuts"):
		BodyAudio.startle(0.75)
		hands.stain(0.6)
	c.hurt({"weapon": held.item_name if held else "mão", "cuts": held != null and held.has_tag("cuts"), "deep": 2.3 if held and held.has_tag("chops") else 1.0, "kind": kind, "from": cam.global_position, "way": found.way, "part": found.part, "scale": found.scale, "sweep": sweep, "by": self})


## Varre o arco do golpe, do centro para fora na direcao da lamina, e devolve a primeira parte de corpo (HitBody) ou objeto no caminho.
func _in_arc(kind: String) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var near: Array[Citizen] = []
	var skip: Array[RID] = [get_rid()]
	for c in Events.world.get("citizens") as Array[Citizen]:
		if c.visible and c.global_position.distance_to(global_position) < reach + 1.6:
			near.append(c)
		skip.append(c.get_rid())
	var sweep: Vector3 = Hands.SWINGS[kind].sweep if Hands.SWINGS.has(kind) else Vector3.RIGHT
	sweep = (cam.global_basis * Vector3(sweep.x, sweep.y, 0)).normalized()
	var far := reach + (0.0 if kind != "stab" else 0.1)
	var solid := {}
	for a: float in ([0.0, 0.07, -0.07, 0.14, -0.14] if kind == "stab" else [0.0, 0.1, -0.1, 0.2, -0.2, 0.3, -0.3, 0.42, -0.42]):
		for low: float in [0.0, -0.16, -0.34]: # o braco desce mais do que o olho
			var way := (-cam.global_basis.z + sweep * a + Vector3.UP * low).normalized()
			var q := PhysicsRayQueryParameters3D.create(from, from + way * far)
			q.exclude = skip
			var wall := space.intersect_ray(q)
			var limit: float = from.distance_to(wall.position) if wall else far
			var best := {}
			for c in near:
				var hit := c.hit_body.hit(from, from + way * limit)
				if not hit.is_empty() and (best.is_empty() or float(hit.distance) < float(best.distance)):
					best = hit
					best["who"] = c
			if not best.is_empty():
				# a linha do golpe passa pelo eixo da parte atingida: assim a ferida abre nela
				best["way"] = (best.center.lerp(best.point, 0.5) - from).normalized()
				return best
			if wall and wall.collider is Animal:
				return {"who": wall.collider, "at": wall.position}
			if wall and wall.collider is Usable and low > -0.3:
				return {"who": wall.collider}
			if wall and kind != "shove" and low == 0.0 and a == 0.0 and not wall.collider is Citizen: # parede, vidro, carro: vale se ninguem estiver no arco
				solid = {"who": wall.collider, "at": wall.position}
	return solid


## Alguem me empurrou.
func shoved(way: Vector3, strength: float) -> void:
	way.y = 0.0
	_pushed += way.normalized() * strength
	_kick += Vector3(-0.09, 0, 0.05)
	rig.jolt(way, 1.0)
	BodyAudio.startle(0.7)
	Sfx.play("thud", global_position + Vector3.UP, -2.0)


## A dor de outra pessoa chega aqui tambem.
func feel(amount: float) -> void:
	hands.pain = maxf(hands.pain, amount * 1.6)
	_kick += Vector3(0.05, 0.0, randf_range(-0.05, 0.05)) * amount
	BodyAudio.startle(0.45 + 0.5 * amount)
	if vitals.health > 0.12: # a dor dos outros desgasta, mas nao mata
		vitals.drain(vitals.shared * amount * amount * habit.numb(), "dor")


## Usa o que esta na mao: comer, beber, acender. O que a coisa faz esta nas etiquetas dela.
## O primeiro objeto com esta etiqueta que esta com voce: na mao, no bolso ou na mochila.
func carrying(tag: String) -> Usable:
	if held and held.has_tag(tag):
		return held
	for h in pouches():
		for e in h.entries:
			for u: Usable in e.items:
				if u.has_tag(tag):
					return u
	return null


func use_held() -> void:
	if _later(use_held):
		return
	if held == null and smoking and not locked:
		smoking.act()
		return
	if held and not hands.busy() and not seat and not car:
		held.use_in_hand(self)


## Com que forca e para onde sai o que se joga: a lamina vai reta e rapida, a bola em arco, o pesado cai perto.
func throw_speed(item: Usable) -> Vector3:
	var way := -cam.global_basis.z
	var strong := 1.0 if aiming else 0.85
	if item.has_tag("cuts"):
		return way * 15.0 * strong + Vector3.UP * 0.5
	if item.has_tag("bounces"):
		return way * 9.0 * strong + Vector3.UP * 2.2
	if item.has_tag("paper"):
		return way * 5.0 * strong + Vector3.UP * 0.8
	return way * clampf(10.5 - item.kilos() * 0.9, 3.0, 10.5) * strong + Vector3.UP * 1.6


## Joga o que esta na mao.
func throw() -> void:
	if _later(throw):
		return
	if held == null or hands.busy():
		return
	var item := held
	var speed := throw_speed(item)
	drop()
	hands.fling()
	# com algo colado na cara, sai de antes dele
	var way := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + way * 0.5)
	q.exclude = [get_rid(), item.get_rid()]
	var wall := get_world_3d().direct_space_state.intersect_ray(q)
	item.global_position = cam.global_position + way * (0.45 if wall.is_empty() else maxf(0.0, cam.global_position.distance_to(wall.position) - 0.05))
	item.fly(speed, cam.global_position, self)
	_kick += Vector3(0.02, 0, 0)
	Sfx.play("swing", item.global_position, -8.0)
	Events.add_fact("você", "jogou", item.item_name, global_position)


func pick_up(item: Usable) -> void:
	if held and store(held) == "":
		drop()
	if Events.world is City:
		(Events.world as City).town.took(item)
	_detach(item)
	held = item
	hands.take(item)
	item.collision_layer = 0
	if item.kilos() > 2.0: # o peso puxa o corpo
		_kick += Vector3(-0.012, 0.0, -0.01) * minf(item.kilos(), 6.0) * 0.5
	Events.add_fact("você", "pegou", item.item_name, global_position)


## Sai de onde estava guardado: bolso, mochila ou costas.
func _detach(item: Usable) -> void:
	if item.get_parent() is Pouch:
		(item.get_parent() as Pouch).take(item)
	if item == bag:
		bag = null
		_straps.free()
	item.carried = false


## Acabou: some da mao e do mundo.
func consume(item: Usable) -> void:
	if item == held:
		held = null
		hands.release(to_global(Vector3(0.25, 0.95, -0.12)))
	item.reparent(get_parent())
	item.visible = false
	item.collision_layer = 0
	item.carried = true


## Entrega a alguem o que esta na mao; quem recebe cuida do resto.
func hand_over() -> Usable:
	var item := held
	held = null
	hands.release(cam.global_position - cam.global_basis.z * 0.55)
	item.carried = true
	return item


## Larga no chao, ou sobre o que estiver na frente.
func drop() -> void:
	if held == null and smoking and smoking.step != Cigarette.Step.PULL and not car: # de maos vazias, joga fora o cigarro
		smoking.flick()
		return
	if held == null or car:
		return
	var item := held
	held = null
	set_down(item)
	hands.release(item.global_position)


func set_down(item: Usable, spread := 0.0) -> void:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 1.1 - Vector3.UP * 0.1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var p: Vector3 = hit.position + hit.normal * 0.12 if hit else q.to
	p += global_basis * Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread))
	var down := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0)
	down.exclude = [item.get_rid()] + (Events.world as City).bodies() if Events.world is City else [get_rid()]
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(down)
	_detach(item)
	item.reparent(get_parent())
	item.rest_at(floor_hit.position if floor_hit else p, rotation.y)
	item.settle()
	if item.rootless:
		item.home = item.global_transform
		item.parent_home = item.get_parent()
	Events.add_fact("você", "largou", item.item_name, item.global_position)


# ---------- guardar

## Bolsos e, se estiver vestida, a mochila.
func pouches() -> Array[Pouch]:
	var out := pockets.duplicate()
	if bag:
		out.append(bag.pouch)
	return out


## Guarda no primeiro lugar em que couber e diz onde; "" = nao cabe.
func store(item: Usable) -> String:
	for p in pouches():
		if p.put(item):
			_put_away(item)
			return p.title
	return ""


## Guarda num lugar escolhido (o painel do inventario).
func store_at(items: Array, p: Pouch, at: Vector2i, turned: bool) -> bool:
	var first := items[0] as Usable # a lista pode ser a propria pilha, que se esvazia ao mudar de lugar
	if not p.place(items, at, turned):
		return false
	_put_away(first)
	return true


func _put_away(item: Usable) -> void:
	Sfx.play("page" if item.has_tag("paper") else "take", global_position + Vector3.UP, -12.0)
	if item == held:
		held = null
		hands.release(to_global(Vector3(0.25, 0.95, -0.12)))
		Events.add_fact("você", "guardou", item.item_name, global_position)


## Guarda o que esta na mao (tecla B).
func stash() -> void:
	if _later(stash):
		return
	if held == null or hands.busy():
		return
	if held.has_tag("bag"):
		wear()
	elif store(held) == "":
		Events.spoke.emit("Não cabe.", 1.6)


## Tira do bolso, da mochila ou das costas para a mao. O que estava na mao vai para onde couber, ou para o chao.
func equip(item: Usable) -> void:
	if _later(equip.bind(item)):
		return
	if item == held or hands.busy():
		return
	var before := held
	_detach(item)
	item.reparent(get_parent())
	item.global_position = to_global(Vector3(0.25, 0.95, -0.12))
	if before and store(before) == "":
		drop()
	held = item
	item.collision_layer = 0
	hands.take(item)
	Sfx.play("take", item.global_position, -12.0)


## Veste a mochila que esta na mao.
func wear() -> void:
	if held == null or not held.has_tag("bag") or bag:
		return
	bag = held
	held = null
	hands.release(to_global(Vector3(0.25, 1.3, -0.1)))
	bag.carried = true
	bag.reparent(_back)
	bag.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.05, -0.195))
	_straps = load("res://assets/models/backpack_straps.glb").instantiate()
	_back.add_child(_straps)
	Sfx.play("take", global_position + Vector3.UP, -6.0)
	Events.add_fact("você", "vestiu", bag.item_name, global_position)


## A arma contra si: segurar X vira o cano devagar e escurece; soltar desiste. Virada, espera o clique (_last_shot).
func _turn_gun(delta: float) -> void:
	var on := held != null and held.has_tag("shoots") and not locked and not aiming and seat == null and not hands.busy() and Input.is_physical_key_pressed(KEY_X)
	against = move_toward(against, float(on), delta / (against_seconds if on else 0.5))
	if against <= 0.0:
		return
	BodyAudio.tension = maxf(BodyAudio.tension, 0.4 + 0.6 * against)
	if on and against > 0.3:
		(Events.world as City).plead()


## A arma ja esta voltada para voce, e so o clique decide. Nada se ve: corta para o escuro.
func _last_shot() -> void:
	if held.left <= 0:
		Sfx.play("dry", cam.global_position, -4.0)
		return
	held.left -= 1
	against = 0.0
	Sfx.play("shot", cam.global_position, 10.0)
	Events.emit_stimulus("shot", held.item_name, cam.global_position, 70.0, self)
	if Vitals.mortal:
		vitals.die("arma")
	else:
		vitals.died.emit("arma")


## O que esta no centro da vista, mesmo longe.
func in_view(far: float) -> Node:
	return aim(far).get("collider")
