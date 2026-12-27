class_name Animal
extends AnimatableBody3D
## Bicho. Montado em pecas (tools/make_animals.py), uma por junta; as patas acham o chao por conta (IK de dois ossos), e assim ele anda, senta e deita.
## Cachorro e gato andam e se deixam afagar; pombo, gaivota e pato andam em bando, e o bando inteiro percebe o que um percebe.
## Ninguem morre aqui: o bicho ferido foge, e a dor dele chega a todos, como qualquer outra.

enum Do { REST, WALK, SIT, LIE, SCARED, COME, EAT, FETCH, FLY, SWIM, STARE }
const KINDS := {
	"dog": {"name": "cachorro", "legs": true, "y": 0.47, "hips": Vector3(0.072, -0.03, 0.2), "rear": Vector3(0.07, -0.02, -0.22), "bones": Vector2(0.235, 0.205), "head": Vector3(0, 0.15, 0.385), "tail": Vector3(0, 0.03, -0.3), "walk": 1.0, "run": 4.6, "r": 0.17, "say": "bark"},
	"cat": {"name": "gato", "legs": true, "y": 0.262, "hips": Vector3(0.036, -0.012, 0.125), "rear": Vector3(0.036, -0.008, -0.125), "bones": Vector2(0.125, 0.116), "head": Vector3(0, 0.06, 0.225), "tail": Vector3(0, 0.012, -0.195), "walk": 0.65, "run": 4.2, "r": 0.11, "say": "meow"},
	"pigeon": {"name": "pombo", "legs": false, "k": 1.0, "walk": 0.35, "run": 0.8, "r": 0.07, "say": "coo"},
	"gull": {"name": "gaivota", "legs": false, "k": 1.45, "walk": 0.4, "run": 0.9, "r": 0.1, "say": "gull"},
	"duck": {"name": "pato", "legs": false, "k": 1.75, "walk": 0.3, "run": 0.9, "r": 0.12, "say": "quack"},
}
const DIR := "res://assets/models/animals/"
static var on := true ## os testes antigos desligam
static var all: Array[Animal] = []
static var yours: Animal = null ## o cachorro que resolveu ir com voce; um so
@export var shy := 2.3 ## m: a ave levanta voo
@export var sees := 9.0 ## m em que percebe comida, bola e gente
@export var joins := 0.75 ## confianca com que o cachorro passa a ir junto
@export var lost := 34.0 ## m; mais longe que isso, ele acha o caminho e aparece atras de voce
@export var near := 55.0 ## m do jogador; mais longe, fica parado
var kind := "dog"
var born := 0 ## a semente dele: a quadra que o fez nao faz outro igual enquanto ele anda com voce
var home := Rect2() ## por onde anda, no plano (x, z) do mundo
var flock: Array = [] ## as aves do mesmo bando
var trust := 0.0 ## -1..1, do bicho em voce
var doing := Do.REST
var _k := {}
var _city: City
var _body: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = [] ## coxas: frente e, frente d, tras e, tras d
var _wings: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _to := Vector3.ZERO
var _timer := 0.0
var _think := 0.0
var _phase := 0.0
var _speed := 0.0
var _pose := 0.0 ## 0 em pe, 1 sentado, 2 deitado
var _wag := 0.0
var _peck := 0.0
var _tired := 0.0
var _limp := 0.0
var _follow := 0.0
var _late := 0.0
var _said := 0.0
var _still := 0.0 ## ha quanto tempo voce esta parado por perto
var _from := Vector3.ZERO
var _up := Vector3.ZERO
var _t := 0.0
var _long := 1.0
var _look := Vector3.INF
var _prey: Usable
var _mouth: Usable
var _wet := false
var _rng := RandomNumberGenerator.new()


static func put(on_: Node, kind_: String, home_: Rect2, seed_: int, flock_: Array = []) -> Animal:
	if is_instance_valid(yours) and yours.born == seed_ and yours.kind == kind_:
		return yours
	var a := Animal.new()
	a.kind = kind_
	a.home = home_
	a.born = seed_
	a._rng.seed = seed_
	a.flock = flock_
	flock_.append(a)
	on_.add_child(a)
	return a


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	_k = KINDS[kind]
	name = kind.to_pascal_case()
	sync_to_physics = false
	_city = Events.world as City
	_body = _piece("body", self)
	collision_mask = 0
	var c := CollisionShape3D.new()
	if _k.legs:
		collision_layer = Usable.WORLD
		_body.position.y = _k.y
		_head = _piece("head", _body)
		_head.position = _k.head
		_tail = _piece("tail", _body)
		_tail.position = _k.tail
		for i in 4:
			var up := _piece("leg_u", _body)
			up.position = (_k.hips if i < 2 else _k.rear) * Vector3(1 if i % 2 else -1, 1, 1)
			var low := _piece("leg_l", up)
			low.position.y = -(_k.bones as Vector2).x
			_legs.append(up)
		var s := CapsuleShape3D.new()
		s.radius = _k.r
		s.height = float((_k.hips as Vector3).z) * 4.0
		c.shape = s
		c.rotation.x = PI / 2
		c.position.y = _k.y
	else:
		collision_layer = Usable.LOOSE # os pes passam; a mira acha
		var k: float = _k.k
		_body.position.y = 0.092 * k
		_head = _piece("head", _body)
		_head.position = Vector3(0, 0.03, 0.085) * k
		for side: float in [1.0, -1.0]:
			var w := Node3D.new()
			w.position = Vector3(side * 0.036, 0.018, 0.0) * k
			w.scale.x = side
			_body.add_child(w)
			_wings.append(_piece("wing", w))
			var f := _piece("foot", _body)
			f.position = Vector3(side * 0.02, -0.04, -0.01) * k
			_feet.append(f)
		var s := SphereShape3D.new()
		s.radius = 0.1 * k
		c.shape = s
		c.position.y = 0.09 * k
	add_child(c)
	Events.stimulus.connect(_on_stimulus)
	_timer = _rng.randf_range(0.0, 4.0)
	var p := _somewhere()
	if p != Vector3.INF:
		global_position = p
	rotation.y = _rng.randf() * TAU
	if _wet:
		doing = Do.SWIM
	_dress(0.0)


func _piece(what: String, on_: Node3D) -> Node3D:
	var n: Node3D = (load("%s%s_%s.glb" % [DIR, kind, what]) as PackedScene).instantiate()
	on_.add_child(n)
	return n


## Um lugar livre dentro da area dele. O pato quer agua; os outros, chao seco.
func _somewhere() -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in 14:
		var x := _rng.randf_range(home.position.x, home.end.x)
		var z := _rng.randf_range(home.position.y, home.end.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.6, z), Vector3(x, -5, z), Usable.WORLD | Usable.WALL))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.9 or hit.position.y > 0.4:
			continue
		var w := Water.at(hit.position + Vector3.UP * 0.03)
		if kind == "duck":
			if w:
				_wet = true
				return Vector3(x, w.surface(), z)
			continue
		if w or not _free(hit.position):
			continue
		return hit.position
	return Vector3.INF


func _free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = float(_k.r) + 0.05
	q.shape = s
	q.transform.origin = p + Vector3.UP * (s.radius + 0.08)
	q.collision_mask = Usable.WORLD | Usable.WALL
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _physics_process(delta: float) -> void:
	if _city == null or not on or not is_visible_in_tree():
		return
	var d := global_position.distance_to(_city.player.global_position)
	if yours == self:
		_keep_up(d, delta)
	if d > near and doing != Do.FLY:
		return
	_timer -= delta
	_think -= delta
	_said -= delta
	_follow -= delta
	_limp = maxf(0.0, _limp - delta)
	_wag = move_toward(_wag, 0.0, delta * 0.25)
	if _think <= 0.0:
		_think = 0.2
		_notice(d)
	match doing:
		Do.FLY: _fly(delta)
		Do.SWIM: _swim(delta)
		_: _on_foot(delta)
	_dress(delta)


# ---------- ir junto

## Sai da quadra onde nasceu, que some quando fica longe, e passa a ser da cidade.
func _join() -> void:
	if yours == self or is_instance_valid(yours) or kind != "dog":
		return
	yours = self
	if get_parent() != _city:
		reparent(_city)


func _keep_up(d: float, delta: float) -> void:
	if trust < 0.0: # voce o feriu
		yours = null
		return
	var p := _city.player.global_position
	if doing != Do.SCARED:
		_follow = 10.0
	home = Rect2(p.x - 5.0, p.z - 5.0, 10.0, 10.0)
	_late -= delta
	if d < lost or _late > 0.0 or _city.place != null or _city.player.car != null:
		return
	_late = 1.5
	var back := _city.player.cam.global_basis.z
	back = Vector3(back.x, 0, back.z).normalized()
	for i in 10:
		var o := p + back.rotated(Vector3.UP, _rng.randf_range(-0.8, 0.8)) * _rng.randf_range(11.0, 17.0)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x, 1.6, o.z), Vector3(o.x, -3, o.z), Usable.WORLD | Usable.WALL))
		if hit.is_empty() or absf(hit.position.y - p.y) > 0.6 or Water.at(hit.position + Vector3.UP * 0.03) or _city.sky._covered(hit.position) or not _free(hit.position):
			continue
		global_position = hit.position
		doing = Do.COME
		return


# ---------- perceber

func _notice(d: float) -> void:
	var p := _city.player
	var moving := Vector2(p.velocity.x, p.velocity.z).length()
	_still = _still + 0.2 if moving < 0.2 and d < 8.0 else 0.0
	_look = p.cam.global_position if d < 5.0 else Vector3.INF
	if doing in [Do.FLY, Do.SCARED]:
		return
	if not _k.legs:
		if not _wet and d < shy * (0.55 if p.crouching else (1.35 if p.running else 1.0)) and (moving > 0.3 or d < 1.0):
			_flock_up(p.global_position)
		elif _still > 7.0 and doing != Do.STARE and flock.size() > 2: # parado tempo demais: o bando todo olha, junto
			for a: Variant in flock:
				if is_instance_valid(a) and (a as Animal).doing in [Do.REST, Do.WALK, Do.EAT]:
					(a as Animal).doing = Do.STARE
					(a as Animal)._timer = 4.5
			_still = -14.0
		elif doing in [Do.REST, Do.WALK]:
			_smell_food()
		return
	var armed := p.held != null and (p.held.has_tag("cuts") or p.held.has_tag("shoots"))
	if trust < -0.3 and d < 5.0:
		_run_from(p.global_position)
	elif armed and d < 4.0 and kind == "dog" and trust < 0.6:
		_speak(4.0)
		_run_from(p.global_position)
	elif kind == "cat" and d < 2.6 and p.running:
		_run_from(p.global_position)
	elif doing in [Do.FETCH, Do.EAT]:
		return
	elif Dread.on and _near_horror():
		return
	elif kind == "dog" and _see_ball():
		return
	elif p.held != null and p.held.has_tag("edible") and d < 6.0 and trust > -0.3: # senta na frente e espera
		_beg(d)
	elif _follow > 0.0 and d > 2.4:
		doing = Do.COME
	elif doing in [Do.REST, Do.WALK]:
		_smell_food()


func _beg(d: float) -> void:
	if d > 1.7:
		doing = Do.COME
	elif doing != Do.SIT:
		doing = Do.SIT
		_timer = 3.0
	else:
		_timer = maxf(_timer, 1.0)
		_wag = 0.7


## Um corpo, uma parte solta: ele para longe, senta e fica olhando.
func _near_horror() -> bool:
	for s in Dread.scenes:
		if is_instance_valid(s.node) and (s.node as Node3D).is_visible_in_tree() and (s.node as Node3D).global_position.distance_to(global_position) < 7.0:
			var at := (s.node as Node3D).global_position
			_look = at
			if at.distance_to(global_position) < 2.5:
				_run_from(at)
				return true
			if doing != Do.SIT:
				doing = Do.SIT
				_said = minf(_said, 0.0)
			_timer = 5.0
			_turn(at, 0.2)
			if _said <= 0.0 and kind == "dog":
				_said = _rng.randf_range(5.0, 11.0)
				Sfx.play("whine", global_position + Vector3.UP * 0.5, -10.0)
			return true
	return false


func _smell_food() -> void:
	for u in _city._things:
		if is_instance_valid(u) and u.has_tag("edible") and u.visible and u.loose and not u.carried and not u.has_meta("gone") and u.global_position.y < global_position.y + 0.25 and u.global_position.distance_to(global_position) < sees:
			_prey = u
			doing = Do.EAT
			_to = u.global_position
			_timer = 12.0
			return


func _see_ball() -> bool:
	if _mouth or trust < -0.1:
		return false
	for u in _city._things:
		if is_instance_valid(u) and u.has_tag("bounces") and u._flying and not u.carried and u.global_position.distance_to(global_position) < 14.0:
			_prey = u
			doing = Do.FETCH
			_timer = 14.0
			_wag = 1.0
			_speak(0.0)
			return true
	return false


func _on_stimulus(what: String, _topic: String, pos: Vector3, radius: float, _source: Node) -> void:
	if not on or what not in ["shot", "noise", "fire", "call"] or not is_visible_in_tree() or global_position.distance_to(pos) > radius:
		return
	if what == "call":
		if kind == "dog" and trust > -0.3:
			_follow = 8.0
	elif not _k.legs:
		if not _wet:
			_flock_up(pos)
	else:
		_run_from(pos)


func _speak(wait: float) -> void:
	if _said > 0.0:
		return
	_said = maxf(wait, 1.0) * _rng.randf_range(0.8, 1.4)
	_peck = 0.0
	Sfx.play(_k.say, global_position + Vector3.UP * 0.3, -9.0 if _k.legs else -14.0, "Things", 0.95)


# ---------- voce

func verb() -> String:
	if doing in [Do.FLY, Do.SCARED]:
		return ""
	var held := _city.player.held
	if held and held.has_tag("edible"):
		return "dar %s ao %s" % [held.item_name, _k.name] if kind != "gull" else "dar %s à gaivota" % held.item_name
	return "afagar o " + (_k.name as String) if _k.legs else ""


func pet(p: Player) -> void:
	if verb() == "":
		return
	if p.held and p.held.has_tag("edible"):
		var u := p.held
		p.hands.push(global_position + Vector3.UP * 0.2)
		p.drop()
		u.rest_at(global_position + (p.global_position - global_position).limit_length(0.45), 0.0)
		trust = minf(1.0, trust + 0.4)
		_prey = u
		doing = Do.EAT
		_to = u.global_position
		_timer = 12.0
		Events.add_fact("você", "deu comida ao", _k.name, global_position)
		return
	if trust < -0.3:
		_run_from(p.global_position)
		return
	p.hands.push(_head.global_position + Vector3.UP * 0.06)
	trust = minf(1.0, trust + 0.2)
	_wag = 1.0
	_follow = 30.0 if kind == "dog" and trust > 0.35 else 0.0
	if trust >= joins:
		_join()
	doing = Do.SIT
	_timer = 4.0
	_turn(p.global_position, 0.5)
	Sfx.play("purr" if kind == "cat" else "wrap", global_position + Vector3.UP * 0.3, -12.0)
	Events.add_fact("você", "fez carinho no", _k.name, global_position)


## Dor de bicho tambem e de todos.
func hurt(way: Vector3, amount: float) -> void:
	Wounds.spray(_city, global_position + Vector3.UP * 0.25, -way + Vector3.UP * 0.5, 8)
	Fluid.pour(global_position + Vector3.UP * 0.2, "sangue", 0.08)
	trust = -1.0
	_follow = 0.0
	_limp = 60.0
	_let_go()
	Sfx.play("whine" if kind == "dog" else _k.say, global_position + Vector3.UP * 0.3, 0.0, "Things", 1.15)
	_city.player.feel(amount)
	_city.share_yours("thigh_l" if _k.legs else "arm_l", amount)
	Events.add_fact("você", "machucou", _k.name, global_position)
	if _k.legs:
		_run_from(global_position - way)
	else:
		_flock_up(global_position - way)


func _run_from(p: Vector3) -> void:
	_let_go()
	_follow = 0.0
	doing = Do.SCARED
	_timer = _rng.randf_range(2.5, 4.0)
	_pick_escape(p)


func _pick_escape(p: Vector3) -> void:
	var away := global_position - p
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
	var best := -1.0
	for i in 7:
		var way := away.rotated(Vector3.UP, (0.45 * ceilf(i / 2.0)) * (1 if i % 2 else -1))
		var free := _room(way, 6.0)
		if free > best + 0.05:
			best = free
			_to = global_position + way * 6.0 * free
		if free >= 1.0:
			return


# ---------- andar

func _on_foot(delta: float) -> void:
	var p := _city.player
	var want := 0.0
	match doing:
		Do.REST, Do.SIT, Do.LIE, Do.STARE:
			if doing == Do.STARE:
				_turn(p.global_position, delta * 0.8)
			if _timer <= 0.0:
				_next()
			if _k.legs and doing != Do.STARE and global_position.distance_to(p.global_position) < 0.62: # da licenca
				_to = global_position + (global_position - p.global_position).normalized() * 0.9
				doing = Do.WALK
				_timer = 2.0
		Do.WALK:
			want = _k.walk
			if _timer <= 0.0:
				_next()
		Do.SCARED:
			want = _k.run
			if _timer <= 0.0:
				_next()
		Do.COME:
			_to = p.global_position
			var d := global_position.distance_to(_to)
			want = float(_k.run) * (0.62 if d < 9.0 else 1.15) if d > 5.0 else float(_k.walk) * 1.7
			if d < 1.5:
				doing = Do.SIT
				_timer = 3.0
		Do.EAT:
			if not is_instance_valid(_prey) or _prey.carried or _prey.has_meta("gone") or _timer <= 0.0:
				_next()
			elif _flat(_prey.global_position) > float(_k.r) + 0.22:
				_to = _prey.global_position
				want = float(_k.walk) * 1.6
			else:
				_turn(_prey.global_position, delta)
				_peck = 1.0
				if _said <= 0.0:
					_said = 1.3
					Sfx.play("bite", global_position, -18.0)
					if _prey.bite():
						Matter.vanish(_prey)
						_next()
		Do.FETCH:
			want = _run_after_ball(p)
	_speed = move_toward(_speed, want * (0.6 if _limp > 0.0 else 1.0), delta * 7.0)
	if _speed > 0.02:
		_walk(delta)


func _run_after_ball(p: Player) -> float:
	if _mouth:
		_to = p.global_position
		if _flat(_to) < 1.35 or _timer < -14.0:
			_let_go()
			trust = minf(1.0, trust + 0.12)
			doing = Do.SIT
			_timer = 4.0
			_wag = 1.0
			return 0.0
		return float(_k.run) * 0.7
	if not is_instance_valid(_prey) or _prey.carried or _timer <= 0.0:
		_next()
		return 0.0
	_to = _prey.global_position
	if _flat(_to) < 0.5 and _prey.global_position.y < global_position.y + 0.6:
		_mouth = _prey
		_city.town.took(_mouth)
		_mouth.carried = true
		_mouth._flying = false
		_mouth.collision_layer = 0
		_mouth.set_physics_process(false)
		_mouth.reparent(_head)
		_mouth.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0.26) - _mouth.extent().get_center())
		Sfx.play("take", global_position + Vector3.UP * 0.4, -12.0)
	return _k.run


func _let_go() -> void:
	if _mouth == null:
		return
	var u := _mouth
	_mouth = null
	if not is_instance_valid(u):
		return
	u.reparent(_city)
	u.carried = false
	u.rest_at(global_position + global_basis.z * (0.5 if _k.legs else 0.2), rotation.y)
	u.settle()


func _next() -> void:
	_prey = null
	_peck = 0.0
	if _wet:
		doing = Do.SWIM
		return
	var r := _rng.randf()
	if r < 0.5 or doing == Do.SCARED:
		var p := _somewhere()
		if p != Vector3.INF:
			# passeio curto: um pedaco do caminho ate la
			_to = global_position.move_toward(p, _rng.randf_range(1.0, 9.0) if _k.legs else _rng.randf_range(0.3, 1.6))
			doing = Do.WALK
			_timer = 14.0
			return
	doing = Do.REST
	if _k.legs and r > 0.62:
		doing = Do.LIE if r > 0.85 else Do.SIT
	_timer = _rng.randf_range(4.0, 16.0) if _k.legs else _rng.randf_range(1.0, 5.0)
	if r > 0.9 and kind != "dog":
		_speak(6.0)


func _flat(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _turn(p: Vector3, delta: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(d.x, d.z), delta * 6.0)


## Quanto da para andar nesta direcao, de 0 a 1.
func _room(way: Vector3, far: float) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = _k.r
	q.shape = s
	q.transform.origin = global_position + Vector3.UP * (float(_k.r) + 0.09)
	q.motion = way * far
	q.collision_mask = Usable.WORLD | Usable.WALL
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.cast_motion(q)[0]


func _walk(delta: float) -> void:
	var to := _to - global_position
	to.y = 0.0
	if to.length() < 0.15:
		if doing == Do.SCARED:
			_pick_escape(_city.player.global_position)
		elif doing == Do.WALK:
			_next()
		return
	_turn(_to, delta)
	var way := global_basis.z
	var hop := minf(_speed * delta, to.length()) * clampf(way.dot(to.normalized()), 0.15, 1.0)
	if _room(way, hop + float(_k.r) * 0.4) < 1.0:
		_stuck()
		return
	var p := global_position + way * hop
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.4, p + Vector3.DOWN * 0.6, Usable.WORLD | Usable.WALL, [get_rid()]))
	if hit.is_empty() or absf(hit.position.y - p.y) > 0.3 or Water.depth(hit.position) > 0.12: # beira d'agua, degrau alto
		_stuck()
		return
	p.y = lerpf(p.y, hit.position.y, minf(1.0, delta * 14.0))
	global_position = p
	_phase += hop / (float(_k.y) * 1.15 if _k.legs else 0.09 * float(_k.k)) * PI


func _stuck() -> void:
	_speed *= 0.5
	if doing == Do.SCARED:
		_pick_escape(_city.player.global_position)
	elif doing == Do.WALK:
		_next()
	else: # vai a algum lugar: tenta pelo lado mais livre
		var way := (_to - global_position)
		way.y = 0.0
		way = way.normalized()
		var side := way.rotated(Vector3.UP, 0.9)
		var other := way.rotated(Vector3.UP, -0.9)
		rotation.y = atan2(side.x, side.z) if _room(side, 0.8) > _room(other, 0.8) else atan2(other.x, other.z)


# ---------- voar e nadar

func _flock_up(from: Vector3) -> void:
	for a: Variant in flock:
		if is_instance_valid(a) and (a as Animal).doing != Do.FLY and not (a as Animal)._wet:
			(a as Animal)._take_off(from)
	Sfx.play("wings", global_position + Vector3.UP, -4.0)


func _take_off(from: Vector3) -> void:
	var goal := Vector3.INF
	for i in 6:
		var p := _somewhere()
		if p != Vector3.INF and (goal == Vector3.INF or p.distance_to(from) > goal.distance_to(from)):
			goal = p
		if goal != Vector3.INF and goal.distance_to(from) > 12.0:
			break
	if goal == Vector3.INF:
		goal = global_position
	_from = global_position
	_to = goal
	var far := _from.distance_to(goal)
	_up = (_from + goal) * 0.5 + Vector3(_rng.randf_range(-7, 7), _rng.randf_range(9.0, 15.0) + far * 0.12, _rng.randf_range(-7, 7))
	_long = 2.6 + far / 7.5 + _rng.randf_range(0.0, 1.4)
	_t = -_rng.randf_range(0.0, 0.12)
	doing = Do.FLY


func _fly(delta: float) -> void:
	_t += delta / _long
	if _t < 0.0:
		return
	var t := minf(1.0, _t)
	var e := 1.0 - pow(1.0 - t, 1.5) # sai depressa, pousa devagar
	var p := _from.lerp(_up, e).lerp(_up.lerp(_to, e), e)
	var v := p - global_position
	global_position = p
	if Vector2(v.x, v.z).length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), minf(1.0, delta * 7.0))
	_body.rotation.x = lerpf(_body.rotation.x, clampf(-v.y / maxf(v.length(), 0.001), -0.6, 0.5) if t < 0.93 else -0.5, minf(1.0, delta * 6.0))
	if t >= 1.0:
		_body.rotation.x = 0.0
		doing = Do.REST
		_timer = _rng.randf_range(1.0, 5.0)
	elif kind == "gull" and _said <= 0.0:
		_speak(5.0)


func _swim(delta: float) -> void:
	var w := Water.at(global_position + Vector3.DOWN * 0.05)
	if w == null:
		return
	var p := _city.player.global_position
	var d := global_position.distance_to(p)
	if _timer <= 0.0 or _flat(_to) < 0.3:
		var to := _somewhere()
		_to = to if to != Vector3.INF else global_position
		_timer = _rng.randf_range(6.0, 15.0)
		if _rng.randf() < 0.25:
			_speak(8.0)
	if d < 3.0: # nada para longe
		_to = global_position + (global_position - p).normalized() * 3.0
	_turn(_to, delta * 0.3)
	_speed = move_toward(_speed, float(_k.run) if d < 3.0 else float(_k.walk), delta)
	var next := global_position + global_basis.z * _speed * delta
	var ahead := next + global_basis.z * 0.35
	if Water.at(Vector3(ahead.x, w.surface() - 0.08, ahead.z)) == null or _room(global_basis.z, 0.4) < 1.0:
		_to = _somewhere()
		rotation.y += delta * 1.6
		return
	next.y = w.surface() - 0.02 + 0.012 * sin(Time.get_ticks_msec() * 0.0016 + float(get_instance_id() % 7))
	global_position = next
	_think = minf(_think, 0.2)
	if fmod(_timer, 1.6) < delta:
		w.ripple(global_position, 0.12)


# ---------- corpo

func _dress(delta: float) -> void:
	var soft := minf(1.0, delta * 9.0) if delta > 0.0 else 1.0
	var now := Time.get_ticks_msec() / 1000.0 + float(get_instance_id() % 100)
	if _k.legs:
		_stand(delta, soft, now)
	else:
		_perch(soft, now)


func _stand(delta: float, soft: float, now: float) -> void:
	var want := 1.0 if doing == Do.SIT else (2.0 if doing == Do.LIE else 0.0)
	_pose = move_toward(_pose, want, delta * 2.4)
	var sit := clampf(1.0 - absf(_pose - 1.0), 0.0, 1.0)
	var lie := clampf(_pose - 1.0, 0.0, 1.0)
	var y: float = _k.y
	var go := clampf(_speed / float(_k.run), 0.0, 1.0)
	var step := clampf(_speed * 0.16 / y, 0.0, 0.75) * y * 0.85
	var run := smoothstep(0.35, 0.8, go)
	var limp := 0.05 * y if _limp > 0.0 and _speed > 0.1 else 0.0
	_body.position.y = y * (1.0 - 0.33 * sit - 0.63 * lie) + 0.02 * y * sin(_phase * 2.0) * clampf(_speed, 0.0, 1.0) - limp * maxf(0.0, sin(_phase)) + 0.004 * sin(now * 1.9)
	_body.rotation.x = -0.62 * sit + 0.1 * run * sin(_phase)
	# as patas, no referencial do bicho; o corpo mexe e elas ficam
	var inv := _body.transform.affine_inverse()
	for i in 4:
		var front := i < 2
		var hip: Vector3 = _legs[i].position
		var beat := _phase + PI * float((i % 2 == 0) == front) + run * (0.0 if front else 1.4)
		var foot := Vector3(hip.x, 0.026 * y / 0.47, hip.z)
		foot.z += cos(beat) * step
		foot.y += maxf(0.0, -sin(beat)) * step * 0.55
		foot = foot.lerp(Vector3(hip.x * (1.0 if front else 1.6), foot.y, (hip.z * 0.72) if front else hip.z * 0.42), sit)
		foot = foot.lerp(Vector3(hip.x * 1.35, foot.y, hip.z + y * (0.86 if front else 0.42)), lie)
		_reach(_legs[i], inv * foot, front)
	# cabeca: procura voce, baixa para comer, ou anda olhando em volta
	var yaw := 0.35 * sin(now * 0.5) * float(doing != Do.SCARED)
	var pitch := 0.62 * sit + 0.12 * sin(now * 0.33)
	if _look != Vector3.INF and _peck <= 0.0:
		var l := _body.global_transform.affine_inverse() * _look - _head.position
		yaw = clampf(atan2(l.x, l.z), -1.2, 1.2)
		pitch = clampf(-atan2(l.y, Vector2(l.x, l.z).length()), -0.9, 0.9)
	if _peck > 0.0:
		yaw = 0.0
		pitch = 1.15 + 0.12 * sin(now * 9.0)
		_body.rotation.x += 0.22
	_head.rotation.x = lerpf(_head.rotation.x, pitch, soft)
	_head.rotation.y = lerpf(_head.rotation.y, yaw, soft)
	_tail.rotation.y = sin(now * (13.0 if _wag > 0.0 and kind == "dog" else 1.4)) * (0.6 * _wag + 0.12)
	_tail.rotation.x = 0.55 if doing == Do.SCARED or trust < -0.3 else (0.45 * sit if kind == "cat" else 0.0)


## Dois ossos ate `foot` (no referencial do corpo). Cotovelo para tras, joelho para a frente.
func _reach(leg: Node3D, foot: Vector3, front: bool) -> void:
	var a: float = (_k.bones as Vector2).x
	var b: float = (_k.bones as Vector2).y
	var d := foot - leg.position
	var far := clampf(Vector2(d.y, d.z).length(), absf(a - b) + 0.01, a + b - 0.002)
	var line := atan2(-d.z, -d.y)
	var open := acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	var knee := PI - acos(clampf((a * a + b * b - far * far) / (2.0 * a * b), -1.0, 1.0))
	var s := 1.0 if front else -1.0
	leg.rotation.x = line + open * s
	leg.rotation.z = clampf(-d.x * 1.5, -0.4, 0.4) * -1.0
	(leg.get_child(leg.get_child_count() - 1) as Node3D).rotation.x = -knee * s


func _perch(soft: float, now: float) -> void:
	var fly := doing == Do.FLY and _t >= 0.0
	var k: float = _k.k
	_body.position.y = 0.0 if fly else ((0.035 if _wet else 0.092) * k)
	for i in 2:
		var w := _wings[i]
		if fly:
			var glide := kind == "gull" and _t > 0.3 and _t < 0.85
			var flap := 0.16 if glide else sin(now * (17.0 if kind == "pigeon" else 11.0)) * 0.85 + 0.15
			w.transform = Transform3D(Basis(Vector3.BACK, flap), Vector3.ZERO)
		else: # dobrada: a ponta para tras, colada ao corpo
			w.transform = Transform3D((Basis(Vector3.UP, 1.5) * Basis(Vector3.RIGHT, -1.15)).scaled_local(Vector3(0.6, 1.0, 0.8)), Vector3(0.004, 0.004, 0.05) * k)
		_feet[i].visible = not _wet
		_feet[i].rotation.x = 1.2 if fly else sin(_phase + PI * i) * 0.6 * clampf(_speed * 4.0, 0.0, 1.0)
	var down := 0.0
	var yaw := 0.7 * sin(floorf(now * 0.9 + sin(now * 0.4)) * 2.3) # aos trancos
	if doing in [Do.REST, Do.WALK, Do.EAT] and not _wet and (_peck > 0.0 or sin(now * 0.8) > 0.25):
		down = maxf(0.0, sin(now * 7.0)) * 1.5
		yaw *= 0.2
	if doing == Do.STARE:
		var l := _body.global_transform.affine_inverse() * _city.player.cam.global_position
		yaw = clampf(atan2(l.x, l.z), -1.4, 1.4)
		down = -0.1
	if fly:
		yaw = 0.0
		down = 0.75
	_head.rotation.x = lerpf(_head.rotation.x, down, soft * 1.4)
	_head.rotation.y = lerpf(_head.rotation.y, yaw, minf(1.0, soft * 2.0))
	# o pescoco vai e volta a cada passo
	_head.position.z = (0.085 + (0.014 * sin(_phase * 2.0) if _speed > 0.05 else 0.0)) * k
