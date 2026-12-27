class_name City
extends Node3D
## Rotas, lugares, elenco e a regra do mundo: a dor de um chega a todos.

@export var citizen_count := 24
@export var silence_seconds := 22.0
const PLAZA := Vector3(-44, 0, 11.5) ## centro da praca; build_world.gd usa o mesmo
const FAR := Vector3(-6000, 0, 0) ## onde o lugar visitado e montado, longe da colisao da cidade
const PEOPLE := 24 ## assets/models/people/p00..p23, feitos por tools/people_blender.py + tools/people_build.py
var fog := FogDrift.new()
var town: Town
var sky := Weather.new()
var day_energy := 1.0 ## luz do ambiente sem o tempo por cima
var _fog_end := -1.0
@export var town_fog := 42.0 ## nas ruas largas se ve um pouco mais longe
var place: Place ## null = na cidade
var where := "casa" ## id em places.gd
var hour := "dia" ## id em Daylight.HOURS
var frozen := false
var _weather := {} ## clima da cidade de dia, para voltar a ele
var _lamp_lights: Array = []
var _unlit: StandardMaterial3D
var _panes: Array[StandardMaterial3D] = [] ## janelas acesas
var player: Player
var accusing := false
var mourning := false ## a cidade esta parada agora
var grieving := false ## ja morreu alguem
var _deaths := 0
var citizens: Array[Citizen] = []
var _astar := AStar3D.new()
var _goals: Array[Dictionary] = []
var _tv_spots := {}
var _breath := AudioStreamPlayer.new()
var _street := AudioStreamPlayer.new()
var _next_breath := 4.0
var _spots: Array[Dictionary] = [] ## pontos de vontade: pos, yaw, kind, by
var _doors: Array[Fixture] = []
var _things: Array[Usable] = []
var _smog := 0.0 ## fumaca de cigarro no comodo onde voce esta
var _rooms: Array[AABB] = [] ## interiores, no mundo
var _wind := AudioStreamPlayer.new()
var _wind_time := 0.0
var _support_wait := 1.0


func _ready() -> void:
	Events.world = self
	Dread.scenes.clear()
	player = $Player
	_find_things()
	_build_routes()
	var rng := RandomNumberGenerator.new()
	rng.seed = Events.run_seed
	fog.target = player
	fog.environment = ($Environment as WorldEnvironment).environment
	add_child(fog)
	var cast := range(PEOPLE)
	for i in range(PEOPLE - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var held: int = cast[i]
		cast[i] = cast[j]
		cast[j] = held
	for i in citizen_count:
		var c := _make_citizen(cast[i % PEOPLE], rng)
		var ids := _astar.get_point_ids()
		# os tres primeiros comecam perto da sua porta; ninguem comeca dentro de casa
		var p := _astar.get_point_position(ids[rng.randi() % ids.size()])
		if i < 3 or not _on_street(p):
			p = Vector3(-7.0 + fposmod(i * 5.0, 26.0), 0, 7.6 if i % 2 else 15.4)
		c.position = p + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		add_child(c)
		c.setup(self, i, Events.run_seed)
		citizens.append(c)
	_name_everyone()
	Fire.reset()
	Animal.yours = null
	Dialogue.you.clear()
	town = Town.new()
	add_child(town)
	town.setup(self)
	sky.city = self
	add_child(sky)
	for c in citizens:
		var i := citizens.find(c)
		c.name_street(town.street_name(i % 2, i % 3))
	_weather = {"ambient": fog.environment.ambient_light_color, "energy": fog.environment.ambient_light_energy, "air": fog.color, "begin": fog.begin, "end": fog.end}
	_fog_end = fog.end
	day_energy = fog.environment.ambient_light_energy
	_find_windows()
	_switch_lamps(false)
	Town.tag_walls(self)
	Surface.apply(self)
	add_child(_breath)
	add_child(_street)
	_breath.stream = load("res://assets/audio/ambience/city_breath.wav")
	var s: AudioStreamWAV = load("res://assets/audio/ambience/street.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_street.stream = s
	_street.play()
	for a: AudioStreamPlayer in [_breath, _street, _wind]:
		a.bus = "Ambience"
	add_child(_wind)
	var w: AudioStreamWAV = load("res://assets/audio/things/wind_0.wav")
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	_wind.stream = w
	_wind.volume_db = -60.0
	_wind.play()
	add_child(Birds.new())
	Animal.put(self, "dog", Rect2(-6, 7.6, 40, 7.4), Events.run_seed + 5)
	Animal.put(self, "cat", Rect2(0, 7.2, 24, 1.6), Events.run_seed + 6)
	var doves := []
	for i in 7:
		Animal.put(self, "pigeon", Rect2(-33, 7, 12, 9), Events.run_seed + 10 + i, doves)
	var tidy := Tidy.new()
	tidy.city = self
	add_child(tidy)


## No beco ninguem repete o primeiro nome.
func _name_everyone() -> void:
	var used := {}
	for c in citizens:
		var n := 0
		while used.has(c.persona.first) and n < 40:
			n += 1
			c.be(Persona.make(c.number + n * 1000, c.voice.woman, ""))
		used[c.persona.first] = true


func _find_things() -> void:
	for n: Node in find_children("*", "StaticBody3D", true, false):
		if n is Fixture and (n as Fixture).has_tag("door"):
			_doors.append(n)
		elif n is Usable and (n as Usable).has_tag("portable"):
			_things.append(n)
	for m: Node3D in find_children("Spot*", "Marker3D", true, false):
		_spots.append({"pos": m.global_position, "yaw": m.global_rotation.y, "kind": m.get_meta("kind"), "by": null})
	for h: Node3D in find_children("House*", "Node3D", false, false) + get_node("Street").find_children("House*", "Node3D", false, false):
		var size: Vector3 = h.get_meta("size")
		_rooms.append(h.global_transform * AABB(Vector3(0, -0.2, -size.z), size + Vector3(0, 0.4, 0)))


func _on_street(p: Vector3) -> bool:
	return p.z > 6.5 and p.z < 16.6 or p.x < -20.0 or p.x > 71.0


## O comodo fechado em volta deste ponto; vazio = a ceu aberto.
func room_at(p: Vector3) -> AABB:
	if place:
		if place.outdoor:
			return AABB()
		var c := (p / 9.0).floor() * 9.0
		return AABB(Vector3(c.x, player.global_position.y - 0.1, c.z), Vector3(9, 3, 9))
	if is_inside_home(p):
		return AABB(Vector3(0, 0, 0), Vector3(7.2, 2.7, 5.9))
	for r in _rooms:
		if r.has_point(p):
			return r
	return AABB()


## Dentro de alguma casa (a sua ou a de alguem).
func indoors(p: Vector3) -> bool:
	return is_inside_home(p) or _rooms.any(func(r: AABB) -> bool: return r.has_point(p + Vector3.UP))


func spots() -> Array[Dictionary]:
	if place:
		return []
	return _spots


static var _torso: CapsuleShape3D
static var _slim: CapsuleShape3D


## O corpo em pe para as contas de espaco: dos 30 cm (passa por cima do meio-fio) ate os ombros, com o centro a 95 cm.
static func torso() -> CapsuleShape3D:
	if _torso == null:
		_torso = CapsuleShape3D.new()
		_torso.radius = 0.2
		_torso.height = 1.3
		_slim = CapsuleShape3D.new()
		_slim.radius = 0.185
		_slim.height = 1.27
	return _torso


## O que ocupa o lugar de alguem em pe em `p`. `loose`: so o que nao e parede.
func blockers(p: Vector3, loose := false) -> Array[RID]:
	torso()
	var out: Array[RID] = []
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _slim
	q.transform.origin = p + Vector3.UP * 0.95
	q.collision_mask = Usable.WORLD if loose else Usable.WORLD | Usable.WALL
	q.exclude = bodies()
	for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
		if (loose and (h.collider as CollisionObject3D).collision_layer & Usable.WALL) or (h.collider is Fixture and _doors.has(h.collider as Fixture)):
			continue
		out.append(h.rid)
	return out


## O ponto livre mais perto de `p`, sem passar para o outro lado de uma parede. Se nao houver, o proprio `p`.
func free_near(p: Vector3, far: float) -> Vector3:
	if blockers(p).is_empty():
		return p
	var r := 0.06
	while r <= far:
		for k in 16:
			var o := p + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * k / 16.0)
			if blockers(o).is_empty() and _open(p, o):
				return o
		r += 0.06
	return p


## Empurraozinho para o lado, para ninguem atravessar ninguem.
func crowd(me: Citizen, way: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for c in citizens:
		if c == me or not c.visible:
			continue
		var d := me.global_position - c.global_position
		d.y = 0.0
		var l := d.length()
		if l > 1.0 or l < 0.001 or (way != Vector3.ZERO and d.dot(way) > 0.2 * l):
			continue
		var away := d / l
		if way != Vector3.ZERO:
			# desvia sempre pela propria direita: assim dois que se cruzam nao dancam
			away = (away + way.cross(Vector3.UP) * 1.2).normalized()
		out += away * (1.0 - l)
	return out


func open_doors(me: Citizen, way: Vector3) -> void:
	if place:
		return
	for d in _doors:
		var mid := d._shut_global() * Vector3(0.44, 0, 0)
		var to := mid - me.global_position
		to.y = 0.0
		if to.length() < 1.05 and (to.dot(way) > -0.2 or to.length() < 0.6):
			d.let_through(me)


## Algo fora do lugar que ninguem foi buscar.
func astray(me: Citizen) -> Usable:
	if place:
		return null
	for u in _things:
		if is_instance_valid(u) and u.astray() and u._afloat == null and Water.at(u.global_position) == null and not u.has_meta("wanted") and player.held != u and u.global_position.distance_to(me.global_position) < 30.0 and u.global_position.distance_to(player.global_position) > 3.0:
			return u
	return null


## Comida solta mais perto, que ninguem esta segurando.
func nearest_food(me: Citizen) -> Usable:
	var best: Usable = null
	for u in _things:
		if is_instance_valid(u) and u.has_tag("edible") and u.visible and not u.carried and u != player.held and (best == null or me._far(u) < me._far(best)):
			best = u
	return best


func company_for(me: Citizen) -> Citizen:
	var best: Citizen = null
	var near := 24.0
	for c in citizens:
		if c == me or not c.visible or c.state != Citizen.State.IDLE or c._partner or not c._seat.is_empty():
			continue
		var d := me.global_position.distance_to(c.global_position) - 6.0 * float(c.needs.company)
		if d < near:
			near = d
			best = c
	return best


func bodies() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for c in citizens:
		out.append(c.get_rid())
	return out


func passer_by(me: Citizen) -> Node3D:
	for c in citizens:
		if c != me and c.visible and me.global_position.distance_to(c.global_position) < 5.0 and me.global_basis.z.dot(c.global_position - me.global_position) > 0.0:
			return c
	return null


## A regra do mundo: o que um sente, todos sentem, no mesmo lugar do corpo. Chega antes em quem esta perto.
func share_pain(who: Citizen, bone: String, amount: float) -> void:
	player.feel(amount)
	Events.scribble_amount = minf(1.0, Events.scribble_amount + 0.03 * amount)
	for c in citizens:
		if c != who and c.visible:
			var late := 0.12 + c.global_position.distance_to(who.global_position) * 0.03
			get_tree().create_timer(late).timeout.connect(c.feel.bind(bone, amount, who))


## A sua dor chega a todos, no mesmo lugar do corpo.
func share_yours(bone: String, amount: float) -> void:
	Events.scribble_amount = minf(1.0, Events.scribble_amount + 0.02 * amount)
	for c in citizens:
		if c.visible:
			get_tree().create_timer(0.12 + c.global_position.distance_to(player.global_position) * 0.03).timeout.connect(c.feel_you.bind(bone, amount))


## O que voce toma, e o que lhe falta, quem esta perto sente tambem.
func share_mood(kind: String) -> void:
	var near: Citizen = null
	for c in citizens:
		if c.visible and c.global_position.distance_to(player.global_position) < 9.0 and c.state not in Citizen.BUSY:
			c.catch_mood(kind)
			if near == null or c.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
				near = c
	if near:
		near.remark_mood(kind)


## A arma voltada para voce: quem ve pede que nao.
func plead() -> void:
	for c in citizens:
		if c.visible and c.global_position.distance_to(player.global_position) < 8.0:
			c.beg()


## Caminho para longe de `from`: o ponto mais distante cujo caminho nao passe por ele.
func escape(me: Citizen, from: Vector3) -> Array[Vector3]:
	var best: Array[Vector3] = []
	var top := -INF
	var ends: Array[Vector3] = []
	if place:
		ends.assign(place.reachable)
	elif me.cell != null:
		for k in 14:
			ends.append(town.goal(me.cell, me._rng).pos)
	else:
		for g in _goals:
			ends.append(g.pos)
		for s in _spots:
			if not s.has("cell"):
				ends.append(s.pos)
	for k in mini(14, ends.size()):
		var e := ends[(k * 7 + randi()) % ends.size()]
		var d := me.global_position.distance_to(e)
		if d > 32.0 or d < 4.0:
			continue
		var path := route(me.global_position, e)
		if path.is_empty():
			continue
		var score := e.distance_to(from) - d * 0.3 + (4.0 if not place and indoors(e) else 0.0)
		if (path[0] - me.global_position).normalized().dot((from - me.global_position).normalized()) > 0.4:
			score -= 14.0
		if score > top:
			top = score
			best = path
	return best


## Janelas acesas dos predios: palidas de dia, ambar a noite.
func _find_windows() -> void:
	for part: String in ["Street", "Plaza"]:
		for m: MeshInstance3D in get_node(part).find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count() if m.mesh else 0:
				var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
				if mat and mat.emission_enabled and mat.resource_name != "ambar" and not _panes.has(mat):
					_panes.append(mat)
					mat.set_meta("day", mat.emission)


func set_hour(id: String) -> void:
	if not Daylight.HOURS.has(id):
		return
	hour = id
	_switch_lamps(id == "noite")
	for m in _panes:
		m.emission = Color("d18f4a") if id == "noite" else m.get_meta("day")
	_set_weather()


func freeze(on: bool) -> void:
	frozen = on
	for c in citizens:
		c.set_physics_process(not on and c.visible)


## De dia so um poste fica aceso: o da Borda. A noite, todos.
func _switch_lamps(on: bool) -> void:
	for l: Variant in _lamp_lights:
		if is_instance_valid(l):
			(l as Node).queue_free()
	_lamp_lights.clear()
	for l: Node in find_children("StreetLamp*", "StaticBody3D", true, false):
		if l.has_meta("lit"):
			continue
		_lamp(l, on)


## Os postes de uma quadra que acabou de nascer.
func light_lamps(root: Node, on: bool) -> void:
	for l: Node in root.find_children("StreetLamp*", "StaticBody3D", true, false):
		if not l.has_meta("lit"):
			_lamp(l, on)


func _lamp(l: Node, on: bool) -> void:
	if _unlit == null:
		_unlit = StandardMaterial3D.new()
		_unlit.albedo_color = Color("5d6a6b")
	for m: MeshInstance3D in l.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(s).resource_name == "ambar":
				m.set_surface_override_material(s, null if on else _unlit)
	if on:
		var light := OmniLight3D.new()
		light.position = Vector3(-0.85, 4.1, 0)
		light.light_color = Color("e09a50")
		light.light_energy = 2.0
		light.omni_range = 9.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 34.0
		l.add_child(light)
		_lamp_lights.append(light)


## Uma pessoa do elenco, cada uma com corpo, rosto e cabelo proprios; a cor da roupa varia por partida.
func _make_citizen(who: int, rng: RandomNumberGenerator) -> Citizen:
	var c := Citizen.new()
	c.sync_to_physics = false
	var m: Node3D = load("res://assets/models/people/p%02d.glb" % who).instantiate()
	c.add_child(m)
	m.scale = Vector3.ONE * rng.randf_range(0.97, 1.03)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.87
	c.add_child(shape)
	var shirt := Color.from_hsv(rng.randf_range(0.42, 0.56), rng.randf_range(0.04, 0.16), rng.randf_range(0.42, 0.7))
	var trousers := Color.from_hsv(rng.randf_range(0.45, 0.58), rng.randf_range(0.06, 0.2), rng.randf_range(0.3, 0.46))
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 if mi.name.begins_with("body") else 1 | 4 # a 3a camada e a que a luz do rosto (player.gd) alcanca
		for s in mi.mesh.get_surface_count():
			var mat: StandardMaterial3D = mi.mesh.surface_get_material(s)
			if mat.resource_name in ["camisa", "calca"]:
				mat = mat.duplicate()
				mat.albedo_color = shirt if mat.resource_name == "camisa" else trousers
				mi.set_surface_override_material(s, mat)
	return c


func _build_routes() -> void:
	var by := {}
	var add := func(p: Vector3, links: Array) -> int:
		var id := _astar.get_point_count()
		_astar.add_point(id, p)
		for l: int in links:
			_astar.connect_points(id, l)
		return id
	# as duas calcadas, com um ponto na frente de cada porta; de vez em quando, uma travessia
	var cross := [-19.0, -8.0, 1.45, 12.0, 21.0]
	var houses := get_node("Street").find_children("House*", "Node3D", false, false)
	var front := {}
	for side in 2:
		var z := 7.6 if side == 0 else 15.4
		var xs: Array = cross.map(func(x: float) -> Array: return [x, null])
		for h: Node3D in houses:
			var out: Vector3 = h.global_transform * (h.get_meta("ways") as PackedVector3Array)[0]
			if absf(out.z - z) < 1.0:
				xs.append([out.x, h])
		xs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var last_id := -1
		for e: Array in xs:
			var pid: int = add.call(Vector3(e[0], 0, z), [] if last_id < 0 else [last_id])
			last_id = pid
			if e[1]:
				front[e[1]] = pid
			else:
				by[e[0]] = by.get(e[0], []) + [pid]
				if side == 1:
					_astar.connect_points(by[e[0]][0], pid)
	for h: Node3D in houses:
		var ways: PackedVector3Array = h.get_meta("ways")
		var ids: Array[int] = [front[h]]
		for i in range(1, ways.size()):
			ids.append(add.call(h.global_transform * ways[i], [ids[i - 1]] if i < 4 else []))
		for l: Vector2i in h.get_meta("links", []):
			_astar.connect_points(ids[l.x], ids[l.y])
	var gate: int = add.call(PLAZA + Vector3(18, 0, 0), by[-19.0])
	var first := -1
	var last := -1
	for k in 8:
		var ang := TAU * k / 8.0
		var r: int = add.call(PLAZA + Vector3(cos(ang), 0, sin(ang)) * 12.0, [] if last < 0 else [last])
		if k == 0:
			first = r
			_astar.connect_points(r, gate)
		last = r
	_astar.connect_points(last, first)
	var door: int = add.call(Vector3(1.45, 0, 5.3), [by[1.45][0]])
	for p: Vector3 in [Vector3(1.75, 0, 4.75), Vector3(1.9, 0, 3.95), Vector3(2.6, 0, 4.4)]:
		add.call(p, [door])
		_tv_spots[p] = null
	for pid in _astar.get_point_ids():
		var p := _astar.get_point_position(pid)
		if _on_street(p):
			_goals.append({"pos": p})
	for b: Node3D in get_tree().get_nodes_in_group("bench"):
		for off: float in [-0.35, 0.35]:
			_spots.append({"pos": b.global_transform * Vector3(off, 0, 0.12), "yaw": b.global_rotation.y, "kind": "seat", "by": null})


## Leva o jogador a um lugar de places.gd. Os moradores vao junto: a cidade e a mesma gente.
func go(id: String) -> void:
	var street := Places.in_town(id)
	var entry := town.arrival(id) if street else Places.find(id)
	if entry.is_empty():
		return
	where = id
	if player.car:
		player.car.release()
	player.velocity = Vector3.ZERO
	if place:
		remove_child(place)
		place.queue_free()
		place = null
	if entry.has("scene"):
		place = (load(Places.DIR + (entry.scene as String) + ".scn") as PackedScene).instantiate()
		place.position = FAR
		add_child(place)
		Surface.apply(place)
	for part: String in ["Kitnet", "Street", "Plaza", "Edge", "Overcast"]:
		(get_node(part) as Node3D).visible = place == null
	town.set_active(place == null)
	_set_weather()
	if place:
		var spot: Array = place.spawns.get(entry.get("entry", ""), [place.spawn, place.spawn_yaw])
		player.arrive(place.to_global(spot[0]), deg_to_rad(spot[1]))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var people: Array[RID] = [player.get_rid()]
		for c in citizens:
			people.append(c.get_rid())
		Town.tag_walls(place)
		place.prepare(people)
		if place.outdoor:
			await _waiting_taxi()
	else:
		player.arrive(entry.pos, deg_to_rad(entry.yaw))
		if street:
			town.settle(entry.pos)
		await get_tree().physics_frame
	_move_people()


## Ao ar livre ha sempre um taxi esperando perto da chegada, se couber.
func _waiting_taxi() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.0, 4.6)
	q.shape = box
	q.exclude = bodies()
	for k in 40:
		var way := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y + 0.7 + 0.45 * k)
		var at := player.global_position + way * (4.5 + 0.2 * k)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 0.4))
		if down.is_empty() or absf(down.position.y - player.global_position.y) > 0.08 or (down.normal as Vector3).y < 0.99:
			continue
		q.transform = Transform3D(Basis(Vector3.UP, player.rotation.y + 1.2), down.position + Vector3.UP * 0.8)
		if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, at + Vector3.UP)).is_empty():
			var car := Car.new(1, true)
			car.town = town
			place.add_child(car)
			car.global_position = down.position
			car.rotation.y = player.rotation.y + 1.2
			car.seat_driver(randi() % PEOPLE)
			return


func _set_weather() -> void:
	var w := _weather
	if place:
		w = {"ambient": place.ambient, "energy": place.ambient_energy, "air": place.air, "begin": place.fog_begin, "end": place.fog_end}
	# dentro de um predio a hora so entra pela fresta por onde o sol passa
	if place == null or place.outdoor:
		w = Daylight.mix(hour, w)
	var sun: DirectionalLight3D = (place if place else self).get_node_or_null("Sun" if place else "Overcast")
	if sun:
		Daylight.aim_sun(hour, sun)
	fog.environment.ambient_light_color = w.ambient
	fog.environment.ambient_light_energy = w.energy
	day_energy = w.energy
	_fog_end = w.end
	fog.set_air(w.air, w.begin, w.end, place == null or place.puffs)


func _here() -> String:
	return Places.find(where).get("scene", "") if place else ""


## Quem cabe no lugar aparece nele; os outros esperam fora de cena. Quem morreu fica onde caiu.
func _move_people() -> void:
	var n := 0
	var free: Array[Vector3] = [] ## ninguem aparece na frente de quem chega
	if place:
		for p in place.reachable:
			if p.distance_to(player.global_position) > 5.0:
				free.append(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = Events.run_seed + hash(where)
	for c in citizens:
		c.remove_meta("far")
		if c.cell != null: # quem mora la fora fica la
			if not c.has_meta("away"):
				c.show_up(place == null)
			continue
		if c.state == Citizen.State.DEAD:
			c.show_up(c.died_in == _here() and not c.has_meta("gone"))
			continue
		c.pause_routine()
		if place == null:
			var p: Vector3 = _goals[rng.randi() % _goals.size()].pos
			c.global_position = p + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
			c.show_up(true)
		elif n < place.still.size():
			var s := place.still[n]
			c.global_position = place.to_global(Vector3(s.x, s.y, s.z))
			c.sit_still(deg_to_rad(s.w))
			c.show_up(true)
		elif n - place.still.size() < place.people and not free.is_empty():
			c.global_position = free[(n * 7 + 3) % free.size()] + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			c.show_up(true)
		else:
			c.show_up(false)
		n += 1
	freeze(frozen)


func is_inside_home(p: Vector3) -> bool:
	return p.x > 0.0 and p.x < 7.2 and p.z > 0.0 and p.z < 5.9


func goal_for(c: Citizen, rng: RandomNumberGenerator) -> Dictionary:
	if c.cell != null and place == null:
		return town.goal(c.cell, rng)
	return random_goal(rng)


func random_goal(rng: RandomNumberGenerator) -> Dictionary:
	if place:
		return place.random_goal(rng, player.global_position)
	return _goals[rng.randi() % _goals.size()]


## O ponto do caminho mais perto que se alcanca sem parede no meio.
func _reachable_point(p: Vector3) -> int:
	var best := _astar.get_closest_point(p)
	if _open(p, _astar.get_point_position(best)):
		return best
	var near: Array = []
	for id in _astar.get_point_ids():
		var d := _astar.get_point_position(id).distance_to(p)
		if d < 11.0:
			near.append([d, id])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in near.slice(0, 12):
		if _open(p, _astar.get_point_position(e[1])):
			return e[1]
	return best


func _open(a: Vector3, b: Vector3) -> bool:
	var up := Vector3.UP * 0.95
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + up, b + up, Usable.WALL)).is_empty()


## Nome de quem os fatos citam por id, se voce ja o conhece.
func known_name(id: String) -> String:
	for c in citizens:
		if c.id == id and c.known > 0:
			return c.persona.first
	return ""


func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	if place:
		return place.route(from, to)
	var out: Array[Vector3] = []
	var a := _reachable_point(from)
	var b := _reachable_point(to)
	for p in _astar.get_point_path(a, b):
		out.append(p)
	if out.is_empty(): # a rua que levava ate la nao existe mais
		return out
	# nao volta ate o primeiro ponto se ja passou dele
	if out.size() > 1 and _on_street(from) and _on_street(out[1]) and from.distance_to(out[1]) < out[0].distance_to(out[1]):
		out.pop_front()
	var sand := Shore.ground(to)
	out.append(Vector3(to.x, sand if sand != INF else 0.0, to.z))
	return out


func claim_tv_spot(c: Citizen) -> Vector3:
	for p: Vector3 in _tv_spots:
		if _tv_spots[p] == c:
			return p
	for p: Vector3 in _tv_spots:
		var o: Citizen = _tv_spots[p]
		if o == null or o.state == Citizen.State.DEAD or (o._tv and o.state in [Citizen.State.IDLE, Citizen.State.SIT]):
			_tv_spots[p] = c
			return p
	return Vector3.INF


## Morreu alguem: a cidade inteira para, leva a mao ao peito e depois procura de onde veio.
func mourn(_who: Citizen) -> void:
	BodyAudio.startle(1.0)
	Events.scribble_amount = minf(1.0, Events.scribble_amount + 0.2)
	_street.stop()
	_deaths += 1
	var death := _deaths
	mourning = true
	grieving = true
	await get_tree().create_timer(1.3).timeout
	for c in citizens:
		c.silence(true)
	await get_tree().create_timer(silence_seconds * 0.4).timeout
	accusing = true
	await get_tree().create_timer(silence_seconds * 0.6).timeout
	accusing = false
	# se morreu mais alguem no meio, quem encerra o silencio e a ultima morte
	if death == _deaths:
		mourning = false
	for c in citizens:
		c.silence(false)
	_street.play()


## O que ja saiu do lugar e perdeu o apoio cai. So perto de voce: longe ninguem ve.
func _check_supports(delta: float) -> void:
	_support_wait -= delta
	if _support_wait > 0.0:
		return
	_support_wait = 0.35
	var ball := SphereShape3D.new()
	ball.radius = 9.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = player.global_position
	q.collision_mask = Usable.LOOSE
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 48):
		if hit.collider is Usable:
			(hit.collider as Usable).check_support()


## O movel sumiu: tudo o que estava em cima dele deixa de ter lugar.
func unsettle(box: AABB) -> void:
	var over := box.grow(0.06)
	over.size.y += 0.5
	var shape := BoxShape3D.new()
	shape.size = over.size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform.origin = over.get_center()
	q.collision_mask = Usable.LOOSE
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 32):
		if hit.collider is Usable:
			(hit.collider as Usable).loose = true
	_support_wait = 0.0


func _physics_process(delta: float) -> void:
	_check_supports(delta)


func _process(delta: float) -> void:
	var outside := place.outdoor if place else not indoors(player.global_position)
	_wind_time += delta
	var gust := 0.5 + 0.5 * sin(_wind_time * 0.21) * sin(_wind_time * 0.083 + 1.0)
	_wind.volume_db = lerpf(_wind.volume_db, (-21.0 + 9.0 * gust) if outside and not mourning else -50.0, minf(1.0, delta * 1.5))
	RenderingServer.global_shader_parameter_set("gust", gust)
	if place == null:
		# as ruas largas pedem um pouco mais de vista que o beco
		var far: float = maxf(fog.end, 0.1)
		var want := maxf(_fog_end, town_fog) if player.global_position.x > 66.0 else _fog_end
		want *= 1.0 - 0.3 * sky.rain
		_smog = move_toward(_smog, Haze.at(player.cam.global_position), delta * 0.25)
		want *= 1.0 - 0.72 * _smog # num comodo cheio de fumaca, a parede da frente some
		if absf(far - want) > 0.05:
			fog.end = move_toward(far, want, delta * 6.0)
			fog.set_thickness(fog.thickness)
		# atras da nevoa nao se ve nada: nao vale desenhar
		var open := player.global_position.x > 66.0
		player.cam.far = 160.0 if not open or fog.thickness < 1.0 else (62.0 if town._giants.is_empty() else town.horizon)
		for id: String in ["giant", "giant_light", "giant_dark"]:
			var g: ShaderMaterial = town.kit.mats[id]
			g.set_shader_parameter("fog_color", fog.environment.fog_light_color)
			g.set_shader_parameter("fog_begin", fog.environment.fog_depth_begin)
			g.set_shader_parameter("fog_end", fog.environment.fog_depth_end)
			g.set_shader_parameter("last", town.horizon / clampf(fog.thickness, 0.4, 3.0) * (1.0 - 0.35 * sky.rain))
			g.set_shader_parameter("thin", clampf(fog.thickness * 4.0, 0.0, 1.0))
	if place:
		player.cam.far = 160.0
		place.wrap_player(player)
		place.follow(player.global_position)
		if player.global_position.y < -25.0:
			go(where)
	_street.volume_db = lerpf(_street.volume_db, -9.0 if outside else -26.0, delta * 2.0)
	_next_breath -= delta
	if _next_breath <= 0.0:
		_next_breath = 5.2
		_breath.volume_db = -4.0 if accusing else (-17.0 if outside else -34.0)
		_breath.play()
