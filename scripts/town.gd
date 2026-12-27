class_name Town
extends Node3D
## A cidade depois do beco: 40 x 40 quadras, cercada de mar (shore.gd), que nasce em volta de quem anda. Tudo sai da semente: a mesma semente da as mesmas ruas,
## casas e pessoas. A malha e de quadras de 66 m; cada uma tem a rua do lado oeste e a do norte. O que voce muda (levou, morreu,
## conheceu) fica guardado enquanto durar a partida.

const S := 66.0 ## passo da malha
const ROAD := 15.0 ## calcada 2,5 + asfalto 10 + calcada 2,5
const X0 := 71.0
const Z0 := -29.0
const LANE := 1.7
const CITY := Rect2i(0, -22, 40, 40) ## as quadras que existem; em volta, uma de mar
const CURB := 4.05 ## onde se estaciona, a partir do meio da rua
const WALK := 1.3 ## a que distancia da fachada se anda
const ENDS: Array[float] = [16.75, 64.25] ## as faixas de pedestre, dentro da quadra
const SIDES := ["w", "e", "n", "s"]
const HOMES := "res://scenes/homes/home_%d_%d.scn"
const STREETS := ["Rua da Espera", "Rua das Cadeiras", "Rua do Meio-dia", "Rua dos Copos", "Rua da Mão Dada", "Rua do Sono", "Rua do Pão", "Rua das Janelas", "Rua Comprida", "Rua do Fôlego", "Rua da Volta", "Rua Quase", "Rua do Vizinho", "Rua dos Casacos", "Rua da Sombra", "Rua do Outro", "Rua dos Relógios", "Rua do Domingo", "Rua Mansa", "Rua da Tosse", "Rua do Assobio", "Rua dos Dois", "Rua da Água", "Rua do Recado"]
@export var reach := 52.0 ## m: quadras mais perto que isto existem
@export var forget := 74.0
@export var residents := 5 ## moradores por quadra
@export var see := 50.0 ## m: gente mais longe que isto descansa
@export var traffic := 7
@export var taxis := 2 ## quantos do transito sao taxi

var city: City
var kit: CityKit
var marks: Landmarks ## os locais da semente
var cells := {} ## Vector2i -> dados da quadra montada
var cars: Array[Car] = []
var taken := {} ## Vector2i -> {lugar: true}: o que ja saiu dali
var people := {} ## Vector2i -> [Citizen]
var _todo: Array[Callable] = [] ## o que falta montar, um pouco por quadro
var _tick := 0.0
var _names: Array[String] = []
var _mouth := -1
var _active := true
var _tiles := {}
var _giants := {} ## Vector2i -> Node3D: o que se ve de longe
@export var horizon := 230.0 ## m: ate onde se adivinha uma estatua


func setup(c: City) -> void:
	city = c
	name = "Town"
	kit = CityKit.new(Events.run_seed)
	marks = Landmarks.new(kit.mats)
	city._panes.append(kit.mats.pane_lit)
	var rng := RandomNumberGenerator.new()
	rng.seed = Events.run_seed + 5
	_names.assign(STREETS)
	for i in range(_names.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var held := _names[i]
		_names[i] = _names[j]
		_names[j] = held
	# do beco ate a boca, pelo meio
	var a := city._astar
	var last := a.get_closest_point(Vector3(21, 0, 7.6))
	for p: Vector3 in [Vector3(27, 0, 11.0), Vector3(45, 0, 11.5), Vector3(68, 0, 12.6)]:
		_mouth = a.get_available_point_id()
		a.add_point(_mouth, p)
		a.connect_points(_mouth, last)
		last = _mouth
	Events.stimulus.connect(_on_stimulus)


# ---------- nomes

## 0 = ruas de norte a sul, 1 = de leste a oeste.
func street_name(axis: int, i: int) -> String:
	var n := posmod(i * 2 + axis, _names.size())
	@warning_ignore("integer_division")
	var again := absi(floori(float(i * 2 + axis) / _names.size()))
	return _names[n] + ("" if again == 0 else " %d" % (again + 1))


func place_name(p: Vector3) -> String:
	if p.x < City.FAR.x * 0.5:
		return "longe daqui"
	if p.x < -20.0:
		return "praça"
	if p.x < X0:
		return "beco"
	var c := cell_of(p)
	var l := p - corner(c)
	if is_sea(c) and Shore.out(p).length() > 0.0:
		if Shore.is_beach(c):
			return "praia" if Shore.out(p).z < 17.0 else "mar"
		return "mar" if Shore.out(p).length() > Shore.DECK else "beira-mar"
	return street_name(0, c.x) if l.x < l.z else street_name(1, c.y)


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - X0) / S), floori((p.z - Z0) / S))


func corner(c: Vector2i) -> Vector3:
	return Vector3(X0 + c.x * S, 0, Z0 + c.y * S)


## Meio do cruzamento.
func cross(n: Vector2i) -> Vector3:
	return corner(n) + Vector3(ROAD / 2, 0, ROAD / 2)


func reaches(p: Vector3) -> bool:
	return p.x > X0


static func is_sea(c: Vector2i) -> bool:
	return c.x >= 0 and not CITY.has_point(c)


## Dentro da cidade, ou no anel de mar em volta dela.
static func exists(c: Vector2i) -> bool:
	return c.x >= 0 and c.x <= CITY.end.x and c.y >= CITY.position.y - 1 and c.y <= CITY.end.y


static func clamped(c: Vector2i) -> Vector2i:
	return c.clamp(CITY.position, CITY.end - Vector2i.ONE)


# ---------- montar e desmontar

func _process(delta: float) -> void:
	if not _active:
		return
	if not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.4
	_cull()
	var p := city.player.global_position
	_keep_giants(p)
	if p.x < X0 - reach - 10.0 and cells.is_empty():
		return
	for c in _wanted(p, reach):
		if not cells.has(c):
			_load(c)
			break
	for c: Vector2i in cells.keys():
		if _gap(c, p) > forget:
			_unload(c)
			break
	_keep_traffic(p)


func _gap(c: Vector2i, p: Vector3) -> float:
	var o := corner(c)
	var d := Vector2(maxf(maxf(o.x - p.x, p.x - o.x - S), 0.0), maxf(maxf(o.z - p.z, p.z - o.z - S), 0.0))
	return d.length()


func _wanted(p: Vector3, far: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at := cell_of(p)
	for i in range(maxi(0, at.x - 1), at.x + 2):
		for j in range(at.y - 1, at.y + 2):
			if exists(Vector2i(i, j)) and _gap(Vector2i(i, j), p) < far:
				out.append(Vector2i(i, j))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _gap(a, p) < _gap(b, p))
	return out


## Tudo pronto em volta de um ponto, de uma vez: para chegar de taxi ou pelo console.
func settle(p: Vector3) -> void:
	for c: Vector2i in cells.keys():
		if _gap(c, p) > forget:
			_unload(c)
	for c in _wanted(p, reach):
		if not cells.has(c):
			_load(c)
	while not _todo.is_empty():
		(_todo.pop_front() as Callable).call()
	_keep_traffic(p)
	_cull()


## Fora da cidade nada disto anda.
func set_active(on: bool) -> void:
	_active = on
	visible = on
	for c in cars:
		c.set_physics_process(on)
		c._engine.stop()
		c.visible = on


func _load(c: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, Events.run_seed))
	var root := Node3D.new()
	root.name = "Cell_%d_%d" % [c.x, c.y + 500]
	root.position = corner(c)
	add_child(root)
	var kind := kind_of(c)
	rng.randf()
	var cell := {"root": root, "kind": kind, "covers": [], "points": [], "doors": [], "things": [], "spots": [], "rooms": [], "cars": [], "slot": 0, "rng": rng}
	cells[c] = cell
	if not taken.has(c):
		taken[c] = {}
	if kind == "mar":
		Shore.build(self, c, cell)
		_sea_paths(c, cell)
		if Shore.is_beach(c):
			for i in residents + 1:
				_todo.append(_resident.bind(c, i))
		return
	_ground(c, cell)
	_paths(c, cell)
	match kind:
		"predios": _row_of_buildings(c, cell)
		"casas": _row_of_houses(c, cell)
		"parque": _park(c, cell)
		"feira": _market(c, cell)
		_: _site(c, cell, marks.at(c))
	_puddles(root)
	if c.x == 0:
		_far_side(c, cell)
	_todo.append(_curbs.bind(c))
	if kind not in ["relogio", "lago", "banhos", "parque"]: # la o erro ja esta no meio
		_todo.append(_oddity.bind(c))
	_todo.append(_parked.bind(c))
	for i in residents:
		_todo.append(_resident.bind(c, i))
	_todo.append(_fauna.bind(c))


## O que ha numa quadra, sem monta-la: serve ao mapa. Quase tudo e predio; verde, so o parque.
func kind_of(c: Vector2i) -> String:
	if is_sea(c):
		return "mar"
	if c == Vector2i.ZERO:
		return "feira"
	var site := marks.at(c)
	if not site.is_empty():
		return site.kind
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, Events.run_seed))
	var k := rng.randf()
	return "predios" if k < 0.78 else ("casas" if k < 0.95 else "feira")


## Estatuas e torres existem antes da quadra: aparecem na nevoa, de longe.
func _keep_giants(p: Vector3) -> void:
	var on := city.place == null and p.x > X0 - 60.0
	if on:
		for e in marks.around(cell_of(p), 4):
			var c: Vector2i = e.cell
			if e.get("tall", false) and not _giants.has(c) and cell_of(p).x >= -1 and _gap(c, p) < horizon - 30.0:
				var g := _part({"root": self}, Transform3D(Basis(Vector3.UP, e.yaw), corner(c) + Vector3(ROAD + 25.5, 0, ROAD + 25.5)))
				_shape_of(g, e)
				_giants[c] = g
				break
	for c: Vector2i in _giants.keys():
		if not on or _gap(c, p) > horizon:
			(_giants[c] as Node).queue_free()
			_giants.erase(c)


## A malha de um local, com a colisao dela.
func _shape_of(on: Node3D, e: Dictionary) -> void:
	var m := _mesh(on, marks.mesh(e), Vector3.ZERO, 0.0)
	var s := StaticBody3D.new()
	s.name = "Solid"
	s.collision_layer = Usable.WORLD if Landmarks.HOLES.has(e.kind) else Usable.WORLD | Usable.WALL
	var k := CollisionShape3D.new()
	if not m.mesh.has_meta("shape"):
		var t := m.mesh.create_trimesh_shape()
		t.backface_collision = true
		m.mesh.set_meta("shape", t)
	k.shape = m.mesh.get_meta("shape")
	s.add_child(k)
	on.add_child(s)


## Um local da cidade (landmarks.gd): praca de concreto, o que ha no meio dela e bancos em volta.
func _site(c: Vector2i, cell: Dictionary, e: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var pool: bool = Landmarks.HOLES.has(e.kind)
	var on := _part(cell, Transform3D(Basis(Vector3.UP, 0.0 if pool else float(e.yaw)), Vector3(ROAD + 25.5, 0, ROAD + 25.5)))
	if not e.get("tall", false):
		_shape_of(on, e)
	for a in Landmarks.covers(e.kind):
		(cell.covers as Array).append(on.global_transform * a)
	for side in 4:
		var by := _part(cell, _side(side))
		if e.kind in ["piscina", "lago"] or e.get("tall", false):
			_bench(c, cell, by, Vector3(18.0 if side % 2 else 33.0, 0, -1.4), 0.0)
	if pool:
		var r: Rect2 = Landmarks.HOLES[e.kind]
		var deep: Array = Landmarks.DEPTHS[e.kind]
		var w := Water.new(Vector3(r.size.x, float(deep[0]) - float(deep[1]), r.size.y))
		w.roofed = e.kind == "banhos"
		on.add_child(w)
		w.position = Vector3(r.get_center().x - 40.5, deep[0], r.get_center().y - 40.5)
	match e.kind:
		"piscina":
			_thing(c, cell, on, "ball", Vector3(2, 0, 11))
		"lago": # o erro: um lugar para sentar, no meio da agua, com a luz acesa
			_seat(c, cell, on, Vector3(0, 0.2, 0.3), 0.0)
			(cell.spots as Array).pop_back()
			city._spots.pop_back()
			var l := _model(on, "floor_lamp", Vector3(0.9, 0.2, -0.3), 0.0, Vector3(0.2, 1.4, 0.2))
			var o := OmniLight3D.new()
			o.position = Vector3(0, 1.45, 0)
			o.light_color = Color("e09a50")
			o.light_energy = 1.6
			o.omni_range = 8.0
			l.add_child(o)
		"canal":
			for z: float in [-17.0, 17.0]:
				for x: float in [-10.5, 10.5]:
					_model(on, "street_lamp", Vector3(x, 0, z), 0.0 if x < 0.0 else PI, Vector3(0.15, 3.0, 0.15))
					_bench(c, cell, on, Vector3(x, 0, z * 0.55), PI / 2 if x < 0.0 else -PI / 2)
		"banhos": # o erro: as roupas dobradas em fila, e ninguem na agua
			for k in 9:
				_thing(c, cell, on, "folded_cloth", Vector3(-10.6, 0, -9.6 + 2.4 * k), PI / 2)
			for x: float in [-3.0, 3.0]:
				_bench(c, cell, on, Vector3(x, 0, -16.6), 0.0)
		"estatua", "relogio":
			if rng.randf() < 0.5 or e.kind == "estatua": # dois espelhos d'agua rasos, um de cada lado
				for s: float in [-1.0, 1.0]:
					_basin(on, Vector3(s * 17.0, 0, 0), Vector2(5, 22))
		"estacionamento":
			_thing(c, cell, on, "gas_can", Vector3(-18.0, 0, -12.0), 0.4)
			_thing(c, cell, on, "gas_can", Vector3(-17.6, 0, -11.5), 1.2)
			_thing(c, cell, on, "axe", Vector3(17.6, 0.03, 12.0), 0.7)
			for k in 5:
				_todo.append(_stand_car.bind(c, on, Vector3(-14.4 + 9.6 * (k % 4), 0, -14.4 if k < 4 else 4.8), rng.randi() % Car.PAINTS.size()))
		"estacao":
			for s: float in [-1.0, 1.0]:
				for x: float in [-12.0, 4.0]:
					_model(on, "public_bench", Vector3(x, 0.16, s * 6.8), PI if s > 0.0 else 0.0, Vector3(1.5, 0.46, 0.42))


## Tanque raso com borda de concreto.
func _basin(on: Node3D, at: Vector3, size: Vector2) -> void:
	var h := size / 2.0
	var m := Massing.new()
	for q: Array in [[Vector3(-h.x, 0, -h.y), Vector3(h.x, 0.42, -h.y + 0.4)], [Vector3(-h.x, 0, h.y - 0.4), Vector3(h.x, 0.42, h.y)], [Vector3(-h.x, 0, -h.y), Vector3(-h.x + 0.4, 0.42, h.y)], [Vector3(h.x - 0.4, 0, -h.y), Vector3(h.x, 0.42, h.y)]]:
		m.box("concrete", q[0], q[1])
		_solid(on, at + q[0], at + q[1], Usable.WORLD)
	m.box("inlay", Vector3(-h.x + 0.4, 0, -h.y + 0.4), Vector3(h.x - 0.4, 0.02, h.y - 0.4))
	_mesh(on, m.commit(kit.mats), at, 0.0)
	var w := Water.new(Vector3(size.x - 0.8, 0.34, size.y - 0.8))
	on.add_child(w)
	w.position = at + Vector3(0, 0.34, 0)


func _stand_car(c: Vector2i, on: Node3D, pos: Vector3, paint: int) -> void:
	if not cells.has(c) or not is_instance_valid(on):
		return
	var car := Car.new(paint)
	car.town = self
	add_child(car)
	car.global_transform = on.global_transform * Transform3D(Basis.IDENTITY, pos)
	cars.append(car)
	(cells[c].cars as Array).append(car)


## Pocas nas duas ruas: um filme rente ao chao que so aparece molhado.
func _puddles(root: Node3D) -> void:
	for r: Array in [[Vector3(ROAD / 2, 0.018, S / 2), Vector2(ROAD, S)], [Vector3((S + ROAD) / 2, 0.018, ROAD / 2), Vector2(S - ROAD, ROAD)]]:
		var m := MeshInstance3D.new()
		m.name = "Puddles"
		var q := PlaneMesh.new()
		q.size = r[1]
		q.material = Weather.puddle_material()
		m.mesh = q
		m.position = r[0]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)


func _unload(c: Vector2i) -> void:
	var cell: Dictionary = cells[c]
	cells.erase(c)
	for id: int in cell.points:
		city._astar.remove_point(id)
	for d: Fixture in cell.doors:
		city._doors.erase(d)
	for u: Variant in cell.things:
		city._things.erase(u)
	for s: Dictionary in cell.spots:
		city._spots.erase(s)
	for r: AABB in cell.rooms:
		city._rooms.erase(r)
	for car: Car in cell.cars:
		if is_instance_valid(car) and not car.kept:
			cars.erase(car)
			car.queue_free()
	for who: Citizen in people.get(c, []):
		if who.visible and who.has_meta("following"): # vem com voce, para onde for
			continue
		if who.state != Citizen.State.DEAD:
			who.pause_routine()
		who.show_up(false)
		who.set_meta("away", true)
	# quem so estava de passagem volta para onde mora
	for who in city.citizens:
		if who.visible and who.state != Citizen.State.DEAD and who.cell != c and who.global_position.x > X0 and cell_of(who.global_position) == c:
			who.pause_routine()
			who.global_position = city.goal_for(who, rng_of(who)).pos
	(cell.root as Node3D).queue_free()


func rng_of(who: Citizen) -> RandomNumberGenerator:
	return who._rng


## Levaram dali: nao volta a nascer, e nao some com a quadra.
func took(u: Usable) -> void:
	if not u.has_meta("cell"):
		return
	var c: Vector2i = u.get_meta("cell")
	taken[c][u.get_meta("slot")] = true
	if cells.has(c):
		(cells[c].things as Array).erase(u)
	u.remove_meta("cell")
	u.rootless = true
	u.parent_home = city
	if is_ancestor_of(u):
		u.reparent(city)


# ---------- chao e caminhos

func _ground(c: Vector2i, cell: Dictionary) -> void:
	var root: Node3D = cell.root
	var soft: bool = cell.kind == "parque"
	var hole: Rect2 = Landmarks.HOLES.get(cell.kind, Rect2())
	var which := Landmarks.HOLES.keys().find(cell.kind) + 1
	for i in 4:
		for j in 4:
			var key := Vector3i(i, j, int(soft) + 2 * int(c.x == 0) + 4 * which)
			if not _tiles.has(key):
				_tiles[key] = _tile(i, j, soft, c.x == 0, hole)
			_mesh(root, _tiles[key], Vector3.ZERO, 0.0)
	if not hole.has_area():
		_solid(root, Vector3(0, -0.6, 0), Vector3(S, 0, S), Usable.WORLD)
		return
	var r := hole
	for q: Array in [[0.0, 0.0, S, r.position.y], [0.0, r.end.y, S, S], [0.0, r.position.y, r.position.x, r.end.y], [r.end.x, r.position.y, S, r.end.y]]:
		if absf(q[2] - q[0]) > 0.01 and absf(q[3] - q[1]) > 0.01:
			_solid(root, Vector3(q[0], float(Landmarks.DEPTHS[cell.kind][1]) - 0.6, q[1]), Vector3(q[2], 0, q[3]), Usable.WORLD)


## Um pedaco do chao: a malha e cortada em 16 para caberem as luzes dos postes.
func _tile(i: int, j: int, soft: bool, edge: bool, hole := Rect2()) -> ArrayMesh:
	var m := Massing.new()
	var a := Vector2(i, j) * CityKit.TILE
	var put := func(mat: String, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
		var lo := Vector2(maxf(x0, a.x), maxf(z0, a.y))
		var hi := Vector2(minf(x1, a.x + CityKit.TILE), minf(z1, a.y + CityKit.TILE))
		if hi.x - lo.x > 0.01 and hi.y - lo.y > 0.01:
			m.box(mat, Vector3(lo.x, -0.1, lo.y), Vector3(hi.x, y, hi.y))
	if hole.has_area():
		var r := hole
		for q: Array in [[ROAD, ROAD, S, r.position.y], [ROAD, r.end.y, S, S], [ROAD, r.position.y, r.position.x, r.end.y], [r.end.x, r.position.y, S, r.end.y]]:
			put.call("lawn" if soft else "ground", q[0], q[1], q[2], q[3], 0.0)
	else:
		put.call("lawn" if soft else "ground", ROAD, ROAD, S, S, 0.0)
	# as duas ruas: asfalto, meio-fio e calcada
	put.call("asphalt", 2.5, 0, 12.5, S, 0.0)
	put.call("asphalt", ROAD, 2.5, S, 12.5, 0.0)
	put.call("asphalt", 0, 2.5, 2.5, 12.5, 0.0)
	put.call("asphalt", 12.5, 2.5, ROAD, 12.5, 0.0)
	put.call("ground", 0, 0, 2.5, 2.5, 0.0)
	put.call("ground", 12.5, 0, ROAD, 2.5, 0.0)
	put.call("ground", 0, 12.5, 2.5, S, 0.0)
	put.call("ground", 12.5, 12.5, ROAD, S, 0.0)
	put.call("ground", ROAD, 0, S, 2.5, 0.0)
	put.call("ground", ROAD, 12.5, S, ROAD, 0.0)
	if soft: # calcamento em volta da quadra
		put.call("ground", ROAD, ROAD, S, ROAD + 0.4, 0.006)
	for x: float in [2.4, 12.5]:
		put.call("inlay", x, 12.5, x + 0.1, S, 0.012)
	for z: float in [2.4, 12.5]:
		put.call("inlay", 12.5, z, S, z + 0.1, 0.012)
	# linha do meio, tracejada, e as faixas de pedestre
	var t := 19.0
	while t < 61.0:
		put.call("band", 7.43, t, 7.57, t + 2.0, 0.005)
		put.call("band", t, 7.43, t + 2.0, 7.57, 0.005)
		t += 4.4
	for e in ENDS:
		for k in 9:
			var u := 2.9 + 1.06 * k
			put.call("band", u, e - 1.2, u + 0.55, e + 1.2, 0.005)
			put.call("band", e - 1.2, u, e + 1.2, u + 0.55, 0.005)
	if edge: # a primeira avenida nao tem rua do outro lado: a calcada segue reta
		put.call("ground", 0, 0, 2.4, ROAD, 0.01)
		put.call("inlay", 2.4, 0, 2.5, ROAD, 0.014)
	return m.commit(kit.mats)


func _id(c: Vector2i, k: int) -> int:
	return 1000000 + (c.x * 1000 + c.y + 500) * 100 + k


## Referencial de um lado da quadra: origem no canto, +z para a rua, +x ao longo da fachada; e o comprimento.
func _side(s: int) -> Transform3D:
	match s:
		0: return Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(ROAD, 0, ROAD))
		1: return Transform3D(Basis(Vector3.UP, PI / 2), Vector3(S, 0, S))
		2: return Transform3D(Basis(Vector3.UP, PI), Vector3(S, 0, ROAD))
	return Transform3D(Basis.IDENTITY, Vector3(ROAD, 0, S))


func _add_point(c: Vector2i, cell: Dictionary, k: int, p: Vector3, links: Array = []) -> void:
	var id := _id(c, k)
	city._astar.add_point(id, corner(c) + p)
	(cell.points as Array).append(id)
	for l: int in links:
		if city._astar.has_point(l):
			city._astar.connect_points(id, l)


## A calcada de ca da rua da beira-mar: os mesmos numeros de uma quadra comum, so do lado que encosta na cidade.
func _sea_paths(c: Vector2i, cell: Dictionary) -> void:
	var lo := ROAD - WALK
	var hi := S + WALK
	var mid := (lo + hi) / 2.0
	var how := Shore.side(c)
	if how == "e":
		_add_point(c, cell, 0, Vector3(lo, 0, ENDS[0]), [_id(c + Vector2i.LEFT, 2)])
		_add_point(c, cell, 12, Vector3(lo, 0, mid), [_id(c, 0)])
		_add_point(c, cell, 1, Vector3(lo, 0, ENDS[1]), [_id(c, 12), _id(c + Vector2i.LEFT, 3)])
	elif how == "s":
		_add_point(c, cell, 4, Vector3(ENDS[0], 0, lo), [_id(c + Vector2i.UP, 6)])
		_add_point(c, cell, 14, Vector3(mid, 0, lo), [_id(c, 4)])
		_add_point(c, cell, 5, Vector3(ENDS[1], 0, lo), [_id(c, 14), _id(c + Vector2i.UP, 7)])
		if Shore.is_beach(c): # pela areia: tres pontos perto da rua, tres na beira da agua
			for i in 3:
				var x := 11.0 + 22.0 * i + (5.0 if i == 1 else 0.0)
				_add_point(c, cell, 20 + i, Vector3(x, Shore.sand(x, 3.0), ROAD + 3.0), [_id(c, [4, 14, 5][i])])
				_add_point(c, cell, 23 + i, Vector3(x, Shore.sand(x, 14.0), ROAD + 14.0), [_id(c, 20 + i)])
	elif how == "n":
		_add_point(c, cell, 6, Vector3(ENDS[0], 0, hi), [_id(c + Vector2i.DOWN, 4)])
		_add_point(c, cell, 15, Vector3(mid, 0, hi), [_id(c, 6)])
		_add_point(c, cell, 7, Vector3(ENDS[1], 0, hi), [_id(c, 15), _id(c + Vector2i.DOWN, 5)])


## A volta da quadra. Pontas 0 a 7 (lado x 2 + ponta), quinas 8 a 11, meios 12 a 15; a calcada do beco, 16 a 18.
func _paths(c: Vector2i, cell: Dictionary) -> void:
	var lo := ROAD - WALK
	var hi := S + WALK
	var mid := (lo + hi) / 2.0
	var spots := {
		0: Vector3(lo, 0, ENDS[0]), 1: Vector3(lo, 0, ENDS[1]), 2: Vector3(hi, 0, ENDS[0]), 3: Vector3(hi, 0, ENDS[1]),
		4: Vector3(ENDS[0], 0, lo), 5: Vector3(ENDS[1], 0, lo), 6: Vector3(ENDS[0], 0, hi), 7: Vector3(ENDS[1], 0, hi),
		8: Vector3(lo, 0, lo), 9: Vector3(hi, 0, lo), 10: Vector3(lo, 0, hi), 11: Vector3(hi, 0, hi),
		12: Vector3(lo, 0, mid), 13: Vector3(hi, 0, mid), 14: Vector3(mid, 0, lo), 15: Vector3(mid, 0, hi),
	}
	for k: int in spots:
		_add_point(c, cell, k, spots[k])
	for l: Array in [[8, 0], [0, 12], [12, 1], [1, 10], [9, 2], [2, 13], [13, 3], [3, 11], [8, 4], [4, 14], [14, 5], [5, 9], [10, 6], [6, 15], [15, 7], [7, 11]]:
		city._astar.connect_points(_id(c, l[0]), _id(c, l[1]))
	# atravessar a rua, so na faixa
	for e in 2:
		for l: Array in [[c + Vector2i.LEFT, e, 2 + e], [c + Vector2i.RIGHT, 2 + e, e], [c + Vector2i.UP, 4 + e, 6 + e], [c + Vector2i.DOWN, 6 + e, 4 + e]]:
			var other := _id(l[0], l[2])
			if city._astar.has_point(other):
				city._astar.connect_points(_id(c, l[1]), other)
	if c.x == 0:
		for e in 2:
			_add_point(c, cell, 16 + e, Vector3(WALK, 0, ENDS[e]), [_id(c, e)])
		city._astar.connect_points(_id(c, 16), _id(c, 17))
		for l: Array in [[c + Vector2i.UP, 16, 17], [c + Vector2i.DOWN, 17, 16]]:
			if city._astar.has_point(_id(l[0], l[2])):
				city._astar.connect_points(_id(c, l[1]), _id(l[0], l[2]))
		if c.y == 0:
			_add_point(c, cell, 18, Vector3(WALK, 0, 41.5), [_id(c, 16), _id(c, 17), _mouth])
			city._astar.disconnect_points(_id(c, 16), _id(c, 17))


# ---------- pecas

func _mesh(root: Node3D, mesh: Mesh, pos: Vector3, yaw: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation.y = yaw
	root.add_child(m)
	return m


func _solid(root: Node3D, from: Vector3, to: Vector3, layer := Usable.WORLD | Usable.WALL) -> void:
	var s := StaticBody3D.new()
	s.name = "Solid"
	s.collision_layer = layer
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = (to - from).abs()
	c.shape = b
	s.position = (from + to) / 2
	s.add_child(c)
	root.add_child(s, true)


func _model(root: Node3D, file: String, pos: Vector3, yaw: float, col: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = file.to_pascal_case()
	b.position = pos
	b.rotation.y = yaw
	root.add_child(b, true)
	b.add_child((load("res://assets/models/%s.glb" % file) as PackedScene).instantiate())
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = col
	c.shape = s
	c.position.y = col.y / 2
	b.add_child(c)
	b.set_meta("prop", file)
	return b


## No referencial de um lado (ou de qualquer parte) da quadra.
func _part(cell: Dictionary, at: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.transform = at
	(cell.root as Node3D).add_child(n)
	return n


func _spot(c: Vector2i, cell: Dictionary, on: Node3D, kind: String, pos: Vector3, yaw: float) -> void:
	var s := {"pos": on.global_transform * pos, "yaw": on.global_rotation.y + yaw, "kind": kind, "by": null, "cell": c}
	city._spots.append(s)
	(cell.spots as Array).append(s)


## Objeto que se pode levar. Cada lugar tem um numero: o que ja foi levado nao nasce de novo.
func _thing(c: Vector2i, cell: Dictionary, on: Node3D, id: String, pos: Vector3, yaw := 0.0) -> void:
	cell.slot += 1
	if taken[c].has(cell.slot):
		return
	var u := CityKit.thing(id)
	u.position = pos
	u.rotation.y = yaw
	u.set_meta("cell", c)
	u.set_meta("slot", cell.slot)
	on.add_child(u, true)
	(cell.things as Array).append(u)
	city._things.append(u)


func _bench(c: Vector2i, cell: Dictionary, on: Node3D, pos: Vector3, yaw: float) -> void:
	var b := _model(on, "public_bench", pos, yaw, Vector3(1.5, 0.46, 0.42))
	for off: float in [-0.35, 0.35]:
		_spot(c, cell, b, "seat", Vector3(off, 0, 0.12), 0.0)


func _seat(c: Vector2i, cell: Dictionary, on: Node3D, pos: Vector3, yaw: float) -> void:
	var b := Usable.new()
	b.name = "Chair"
	b.item_name = "cadeira"
	b.tags = PackedStringArray(["sit"])
	b.position = pos
	b.rotation.y = yaw
	b.add_child((load("res://assets/models/chair.glb") as PackedScene).instantiate())
	var k := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.45, 0.9, 0.45)
	k.shape = s
	k.position.y = 0.45
	b.add_child(k)
	on.add_child(b, true)
	_spot(c, cell, b, "seat", Vector3(0, 0, 0.12), 0.0)


## Uma casa aberta, das sete plantas do beco, com as suas portas, coisas e caminhos.
func _home(c: Vector2i, cell: Dictionary, side: int, at: float, kind: int, flip: int, k: int) -> void:
	if cells.get(c) != cell:
		return
	var path := HOMES % [kind, flip]
	var h: Node3D = (load(path) as PackedScene).instantiate()
	h.transform = _side(side) * Transform3D(Basis.IDENTITY, Vector3(at, 0, 0))
	(cell.root as Node3D).add_child(h)
	Surface.apply(h)
	tag_walls(h)
	for n: Node in h.find_children("*", "StaticBody3D", true, false):
		if n is Fixture and (n as Fixture).has_tag("door"):
			city._doors.append(n)
			(cell.doors as Array).append(n)
		elif n is Usable and (n as Usable).has_tag("portable"):
			cell.slot += 1
			if taken[c].has(cell.slot):
				n.queue_free()
				continue
			n.set_meta("cell", c)
			n.set_meta("slot", cell.slot)
			city._things.append(n)
			(cell.things as Array).append(n)
	for m: Node3D in h.find_children("Spot*", "Marker3D", true, false):
		_spot(c, cell, m, m.get_meta("kind"), Vector3.ZERO, 0.0)
	var size: Vector3 = h.get_meta("size")
	var room := h.global_transform * AABB(Vector3(0, -0.2, -size.z), size + Vector3(0, 0.4, 0))
	city._rooms.append(room)
	(cell.rooms as Array).append(room)
	var ways: PackedVector3Array = h.get_meta("ways")
	var out := h.global_transform * ways[0] - corner(c)
	for i in ways.size():
		var p := h.global_transform * ways[i] - corner(c)
		var links: Array = []
		if i == 0: # entra na calcada entre os dois pontos vizinhos
			for q: int in [[0, 1, 12, 8, 10], [2, 3, 13, 9, 11], [4, 5, 14, 8, 9], [6, 7, 15, 10, 11]][side]:
				if city._astar.get_point_position(_id(c, q)).distance_to(corner(c) + out) < 28.0:
					links.append(_id(c, q))
		elif i < 4:
			links = [_id(c, k + i - 1)]
		_add_point(c, cell, k + i, p, links)
	for l: Vector2i in h.get_meta("links", []):
		city._astar.connect_points(_id(c, k + l.x), _id(c, k + l.y))


## Paredes numa camada propria: e nela que os moradores esbarram.
static func tag_walls(root: Node) -> void:
	for b: Node in root.find_children("*", "StaticBody3D", true, false):
		if not b is Usable and (b.get_parent() is MeshInstance3D or b.name.begins_with("Solid")):
			(b as StaticBody3D).collision_layer |= Usable.WALL


# ---------- os quatro tipos de quadra

## Predios lado a lado na volta toda. Em um ou dois, o terreo sao duas casas abertas.
func _row_of_buildings(c: Vector2i, cell: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var homes := 0
	for side in 4:
		var on := _part(cell, _side(side))
		var from := 0.0 if side < 2 else CityKit.DEEP + 1.0
		var to := 51.0 - from
		for w in _widths(to - from, rng):
			var x: float = from + w / 2
			if w == 14.0 and homes < 2 and rng.randf() < 0.6:
				var up := kit.building(14.0, rng.randi(), false)
				_mesh(on, up[0], Vector3(x, 0, 0), 0.0)
				_solid(on, Vector3(x - 7, 2.76, -CityKit.DEEP), Vector3(x + 7, up[1], 0))
				_solid(on, Vector3(x - 7, 0, -CityKit.DEEP), Vector3(x + 7, 2.75, -7.0))
				for q in 2:
					_todo.append(_home.bind(c, cell, side, x - 7 + 7 * q, rng.randi() % 7, rng.randi() % 2, 20 + 10 * homes))
					homes += 1
			else:
				_put_building(on, x, w, rng)
			from += w + 1.0
			if from < to:
				_gap_wall(on, from - 1.0)


## Larguras que enchem o comprimento, com um metro entre elas.
func _widths(length: float, rng: RandomNumberGenerator) -> Array[float]:
	var out: Array[float] = []
	var left := length
	while left >= 10.0:
		var fits := CityKit.WIDTHS.filter(func(w: float) -> bool: return w <= left and (left - w - 1.0 >= 10.0 or left - w < 3.5))
		var w: float = fits[rng.randi() % fits.size()] if not fits.is_empty() else 10.0
		out.append(w)
		left -= w + 1.0
	return out


func _put_building(on: Node3D, x: float, w: float, rng: RandomNumberGenerator) -> void:
	var b := kit.building(w, rng.randi())
	_mesh(on, b[0], Vector3(x, 0, 0), 0.0)
	_solid(on, Vector3(x - w / 2, 0, -CityKit.DEEP), Vector3(x + w / 2, b[1], 0.02))


func _gap_wall(on: Node3D, x: float, w := 1.0) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(w, 6.5, 7.0)
	b.material = kit.mats.inlay
	m.mesh = b
	m.position = Vector3(x + w / 2, 3.25, -4.4)
	on.add_child(m)
	_solid(on, Vector3(x, 0, -7.9), Vector3(x + w, 6.5, -0.9))


## Casas com quintal: umas abertas, outras fechadas, muro baixo entre elas.
func _row_of_houses(c: Vector2i, cell: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var homes := 0
	for side in 4:
		var on := _part(cell, _side(side))
		var n := 6 if side < 2 else 3
		var from := 0.75 if side < 2 else 13.5
		for i in n:
			var x := from + 8.5 * i
			if homes < 4 and rng.randf() < 0.3:
				_mesh(on, kit.roof(rng.randi()), Vector3(x + 3.5, 0, 0), 0.0)
				_todo.append(_home.bind(c, cell, side, x, rng.randi() % 7, rng.randi() % 2, 20 + 10 * homes))
				homes += 1
			else:
				var v := rng.randi() % 5
				_mesh(on, kit.cottage(v), Vector3(x + 3.5, 0, 0), 0.0)
				_solid(on, Vector3(x, 0, -7), Vector3(x + 7, 5.8 if v % 2 else 2.9, 0))
			if i < n - 1 or side >= 2:
				_low_wall(on, x + 7.0, 1.5)
			if rng.randf() < 0.4:
				_model(on, "planter", Vector3(x + (5.4 if rng.randf() < 0.5 else 4.2), 0, 0.42), 0.0, Vector3(1.3, 0.46, 0.66))
		if side >= 2:
			for q: Array in [[7.2, 6.3], [38.9, 4.9]]:
				_low_wall(on, q[0], q[1])
	var yard := _part(cell, Transform3D(Basis.IDENTITY, Vector3(ROAD, 0, ROAD)))
	for i in 2:
		_model(yard, "street_tree", Vector3(rng.randf_range(11, 40), 0, rng.randf_range(11, 40)), rng.randf() * TAU, Vector3(0.3, 2.4, 0.3))


func _low_wall(on: Node3D, x: float, w: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(w, 1.25, 0.18)
	b.material = kit.mats.band
	m.mesh = b
	m.position = Vector3(x + w / 2, 0.625, -0.3)
	on.add_child(m)
	_solid(on, Vector3(x, 0, -0.39), Vector3(x + w, 1.25, -0.21))


## Os meios dos quatro lados se encontram no centro.
func _middle(c: Vector2i, cell: Dictionary) -> void:
	var m := ROAD + 25.5
	_add_point(c, cell, 19, Vector3(m, 0, m - 3.0), [_id(c, 12), _id(c, 13), _id(c, 14)])
	_add_point(c, cell, 60, Vector3(m, 0, m + 4.0), [_id(c, 12), _id(c, 13), _id(c, 15)])


## O parque: quatro cantos em volta da fonte (lago, parquinho, coreto, mesas), cerca viva em volta. O erro: os balancos.
func _park(c: Vector2i, cell: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var on := _part(cell, Transform3D(Basis.IDENTITY, Vector3(ROAD + 25.5, 0, ROAD + 25.5)))
	_middle(c, cell)
	for a: Array in [[Vector3(-25.5, -0.05, -1.4), Vector3(25.5, 0.008, 1.4)], [Vector3(-1.4, -0.05, -25.5), Vector3(1.4, 0.007, 25.5)], [Vector3(-4.0, -0.05, -4.0), Vector3(4.0, 0.006, 4.0)],
			[Vector3(-13.6, -0.05, -6.6), Vector3(-12.4, 0.006, -1.4)], [Vector3(12.4, -0.05, -6.4), Vector3(13.6, 0.006, -1.4)], [Vector3(12.4, -0.05, 1.4), Vector3(13.6, 0.006, 8.0)], [Vector3(-13.6, -0.05, 1.4), Vector3(-12.4, 0.006, 8.0)]]:
		Shore.slab(self, on, "ground", a[0], a[1], false)
	_model(on, "fountain", Vector3(0, 0, 0.6), 0.0, Vector3(0.5, 0.88, 0.5))
	_spot(c, cell, on, "drink", Vector3(0, 0, 1.15), PI)
	# cerca viva, aberta onde os caminhos saem
	for side in 4:
		var t := Basis(Vector3.UP, PI / 2 * side)
		for q: Array in [[-25.0, -2.6], [2.6, 25.0]]:
			var a := t * Vector3(q[0], 0, 24.2)
			var b := t * Vector3(q[1], 0, 25.0)
			Shore.slab(self, on, "hedge", Vector3(minf(a.x, b.x), 0, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), 0.95, maxf(a.z, b.z)))
	# lago raso, com patos e uma laje para ficar olhando
	var r: Rect2 = Landmarks.HOLES.parque
	var deep: Array = Landmarks.DEPTHS.parque
	var lo := Vector3(r.position.x - 40.5, deep[1], r.position.y - 40.5)
	var hi := Vector3(r.end.x - 40.5, 0.0, r.end.y - 40.5)
	Shore.slab(self, on, "inlay", Vector3(lo.x, float(deep[1]) - 0.3, lo.z), Vector3(hi.x, deep[1], hi.z))
	for q: Array in [[lo.x - 0.4, lo.z - 0.4, hi.x + 0.4, lo.z], [lo.x - 0.4, hi.z, hi.x + 0.4, hi.z + 0.4], [lo.x - 0.4, lo.z, lo.x, hi.z], [hi.x, lo.z, hi.x + 0.4, hi.z]]:
		Shore.slab(self, on, "band", Vector3(q[0], deep[1], q[1]), Vector3(q[2], 0.05, q[3]), false)
	var w := Water.new(Vector3(r.size.x, float(deep[0]) - float(deep[1]), r.size.y))
	on.add_child(w)
	w.position = Vector3((lo.x + hi.x) / 2, deep[0], (lo.z + hi.z) / 2)
	Shore.slab(self, on, "concrete", Vector3(-13.8, float(deep[1]), hi.z - 3.4), Vector3(-12.2, 0.06, hi.z + 0.4))
	_spot(c, cell, on, "look", Vector3(-13.0, 0, hi.z + 0.7), PI)
	for x: float in [-18.5, -8.0]:
		_bench(c, cell, on, Vector3(x, 0, hi.z + 1.3), PI)
	_playground(on)
	# coreto: uma laje redonda sobre seis pilares, um degrau, e ninguem tocando
	var stand := Vector3(13.0, 0, 12.5)
	for q: Array in [[3.6, -0.1, 0.16], [3.9, 2.95, 3.2], [2.2, 3.2, 3.42]]:
		var m := MeshInstance3D.new()
		var y := CylinderMesh.new()
		y.top_radius = q[0]
		y.bottom_radius = q[0]
		y.height = float(q[2]) - float(q[1])
		y.radial_segments = 12
		y.rings = 1
		y.material = kit.mats.concrete if q[1] < 1.0 else kit.mats.band
		m.mesh = y
		m.position = stand + Vector3(0, (float(q[1]) + float(q[2])) / 2, 0)
		on.add_child(m)
	_solid(on, stand + Vector3(-2.7, -0.1, -2.7), stand + Vector3(2.7, 0.16, 2.7), Usable.WORLD)
	for k in 6:
		var a := stand + Vector3(3.1, 0, 0).rotated(Vector3.UP, TAU * k / 6.0 + 0.5)
		Shore.slab(self, on, "concrete", a - Vector3(0.14, 0, 0.14), a + Vector3(0.14, 2.96, 0.14))
	(cell.covers as Array).append(on.global_transform * AABB(stand + Vector3(-2.8, 0, -2.8), Vector3(5.6, 3.0, 5.6)))
	for k in 3:
		var turn := PI * 0.5 + (k - 1) * 0.75
		var at := stand + Vector3(0, 0, 5.6).rotated(Vector3.UP, turn + PI)
		_bench(c, cell, on, at, turn)
	# mesas na sombra
	for q: Vector3 in [Vector3(-9.0, 0, 10.0), Vector3(-15.5, 0, 12.5), Vector3(-10.0, 0, 17.0)]:
		_model(on, "cafe_table", q, 0.0, Vector3(0.6, 0.72, 0.6))
		for s: float in [-1.0, 1.0]:
			_seat(c, cell, on, q + Vector3(s * 0.62, 0, 0), -s * PI / 2)
	_thing(c, cell, on, "apple", Vector3(-9.0, 0.73, 10.0))
	_thing(c, cell, on, "bread", Vector3(-15.4, 0.73, 12.5), 0.4)
	_thing(c, cell, on, "music_box", stand + Vector3(0, 0.17, 0), 0.5)
	# arvores, fora do que ja tem dono
	var keep: Array[Rect2] = [Rect2(-22.5, -20.5, 19, 16.5), Rect2(4.5, -21.5, 18, 15.5), Rect2(7.0, 6.5, 12, 12), Rect2(-2.8, -26, 5.6, 52), Rect2(-26, -2.8, 52, 5.6), Rect2(-5, -5, 10, 10), Rect2(-14.6, 0, 3.2, 9), Rect2(11.4, 0, 3.2, 9)]
	for q: Vector2 in [Vector2(-9, 10), Vector2(-15.5, 12.5), Vector2(-10, 17)]:
		keep.append(Rect2(q - Vector2.ONE * 1.3, Vector2.ONE * 2.6))
	var trees: Array[Vector2] = []
	for i in 90:
		var p := Vector2(rng.randf_range(-22.8, 22.8), rng.randf_range(-22.8, 22.8))
		if trees.size() < 24 and not keep.any(func(k: Rect2) -> bool: return k.has_point(p)) and not trees.any(func(o: Vector2) -> bool: return o.distance_to(p) < 3.0):
			trees.append(p)
			_model(on, "street_tree", Vector3(p.x, 0, p.y), rng.randf() * TAU, Vector3(0.3, 2.4, 0.3)).scale = Vector3.ONE * rng.randf_range(0.95, 1.45)
	for q: Array in [[Vector3(-8, 0, 2.0), PI], [Vector3(9, 0, 2.1), PI], [Vector3(-2.0, 0, 11), PI / 2], [Vector3(2.0, 0, -12), -PI / 2]]:
		_bench(c, cell, on, q[0], q[1])
	for q: Vector3 in [Vector3(-4.6, 0, -3.2), Vector3(4.6, 0, 3.2), Vector3(-4.6, 0, 3.4), Vector3(4.6, 0, -3.4)]:
		_model(on, "planter", q, 0.0, Vector3(1.3, 0.46, 0.66))
	for q: Vector3 in [Vector3(-4.2, 0, -1.9), Vector3(4.2, 0, 1.9), Vector3(-19.0, 0, 1.9), Vector3(19.0, 0, -1.9), Vector3(1.9, 0, 19.0), Vector3(-1.9, 0, -19.0)]:
		_model(on, "street_lamp", q, 0.0, Vector3(0.15, 3.0, 0.15)).name = "StreetLamp"
	_thing(c, cell, on, "ball", Vector3(-5.5, 0, 14.0))
	_thing(c, cell, on, "newspaper", Vector3(-8.4, 0.47, 2.0), 0.3)
	_spot(c, cell, on, "look", Vector3(6.4, 0, -1.8), PI)
	_spot(c, cell, on, "sweep", Vector3(-6, 0, 0.6), 0.6)
	city.light_lamps(cell.root, city.hour == "noite")


## Caixa de areia, balancos, escorrega e gangorra, tudo de concreto e tubo.
func _playground(on: Node3D) -> void:
	Shore.slab(self, on, "band", Vector3(5.6, -0.1, -20.6), Vector3(21.4, 0.07, -6.4), false)
	Shore.slab(self, on, "sand", Vector3(5.9, -0.1, -20.3), Vector3(21.1, 0.085, -6.7), false)
	_solid(on, Vector3(5.6, -0.2, -20.6), Vector3(21.4, 0.08, -6.4), Usable.WORLD)
	# balancos: portico e tres assentos
	var at := Vector3(13.0, 0.08, -17.0)
	for q: float in [-3.0, 3.0]:
		for s: float in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			var y := BoxMesh.new()
			y.size = Vector3(0.12, 2.75, 0.12)
			y.material = kit.mats.inlay
			leg.mesh = y
			leg.position = at + Vector3(q, 1.28, s * 0.45)
			leg.rotation.x = -s * 0.33
			on.add_child(leg)
		_solid(on, at + Vector3(q - 0.08, 0, -0.85), at + Vector3(q + 0.08, 2.5, 0.85), Usable.WORLD)
	Shore.slab(self, on, "inlay", at + Vector3(-3.1, 2.5, -0.08), at + Vector3(3.1, 2.64, 0.08))
	var set_ := Swings.new()
	set_.position = at + Vector3(0, 2.5, 0)
	on.add_child(set_)
	for x: float in [-1.9, 0.0, 1.9]:
		var hang := Node3D.new()
		hang.position.x = x
		set_.add_child(hang)
		set_.seats.append(hang)
		for part: Array in [[Vector3(-0.23, -1.03, 0), Vector3(0.018, 2.06, 0.018), "inlay"], [Vector3(0.23, -1.03, 0), Vector3(0.018, 2.06, 0.018), "inlay"], [Vector3(0, -2.06, 0), Vector3(0.52, 0.045, 0.2), "band"]]:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = part[1]
			b.material = kit.mats[part[2]]
			m.mesh = b
			m.position = part[0]
			hang.add_child(m)
	# escorrega
	var top := Vector3(9.0, 0.08, -11.0)
	for i in 6:
		Shore.slab(self, on, "band" if i % 2 else "concrete", top + Vector3(-0.45, 0, -2.6 + 0.3 * i), top + Vector3(0.45, 0.25 * (i + 1), -2.3 + 0.3 * i), false)
	Shore.ramp(self, on, top + Vector3(0, 0, -2.75), top + Vector3(0, 1.5, -0.8), 0.9)
	Shore.slab(self, on, "concrete", top + Vector3(-0.45, 0, -0.8), top + Vector3(0.45, 1.5, 0.1))
	var chute := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(0.8, 0.12, 3.25)
	b2.material = kit.mats.band
	chute.mesh = b2
	chute.position = top + Vector3(0, 0.76, 1.5)
	chute.rotation.x = 0.48
	on.add_child(chute)
	Shore.ramp(self, on, top + Vector3(0, 0.08, 2.98), top + Vector3(0, 1.52, 0.1), 0.8)
	# gangorra, parada de um lado so
	var see := Vector3(17.5, 0.08, -10.0)
	Shore.slab(self, on, "concrete", see + Vector3(-0.25, 0, -0.2), see + Vector3(0.25, 0.45, 0.2))
	var plank := MeshInstance3D.new()
	var b3 := BoxMesh.new()
	b3.size = Vector3(0.3, 0.07, 3.2)
	b3.material = kit.mats.band
	plank.mesh = b3
	plank.position = see + Vector3(0, 0.5, 0)
	plank.rotation.x = 0.27
	on.add_child(plank)


## Bichos da quadra, com numero proprio para nao mudar o resto do sorteio.
func _fauna(c: Vector2i) -> void:
	if not Animal.on or not cells.has(c):
		return
	var cell: Dictionary = cells[c]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(c.x, c.y, Events.run_seed, 88))
	var o := corner(c)
	var root: Node3D = cell.root
	var kind: String = cell.kind
	var all := Rect2(o.x + ROAD + 1, o.z + ROAD + 1, 49, 49)
	match kind:
		"parque":
			var birds := []
			for i in 9:
				Animal.put(root, "pigeon", Rect2(o.x + ROAD + 19, o.z + ROAD + 19, 13, 13), rng.randi(), birds)
			var ducks := []
			var r: Rect2 = Landmarks.HOLES.parque
			for i in 5:
				Animal.put(root, "duck", Rect2(o.x + r.position.x + 0.6, o.z + r.position.y + 0.6, r.size.x - 1.2, r.size.y - 1.2), rng.randi(), ducks)
			for i in 2:
				Animal.put(root, "dog", all, rng.randi())
			Animal.put(root, "cat", all, rng.randi())
		"lago":
			var ducks := []
			var r: Rect2 = Landmarks.HOLES.lago
			for i in 6:
				Animal.put(root, "duck", Rect2(o.x + r.position.x + 5, o.z + r.position.y + 5, r.size.x - 10, 8), rng.randi(), ducks)
		"feira", "estatua", "relogio":
			var birds := []
			for i in 7:
				Animal.put(root, "pigeon", all.grow(-14), rng.randi(), birds)
		_:
			var walk := Rect2(o.x + 12.8, o.z + 13, 2.0, 50) if rng.randf() < 0.5 else Rect2(o.x + 16, o.z + 12.8, 46, 2.0)
			var luck := rng.randf()
			if luck < 0.3:
				Animal.put(root, "cat", walk, rng.randi())
			elif luck < 0.5:
				Animal.put(root, "dog", walk, rng.randi())
			elif luck < 0.68:
				var birds := []
				for i in 5:
					Animal.put(root, "pigeon", walk, rng.randi(), birds)


## Feira: barracas, mesas, e a banca de jornal.
func _market(c: Vector2i, cell: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var on := _part(cell, Transform3D(Basis.IDENTITY, Vector3(ROAD, 0, ROAD)))
	_middle(c, cell)
	var food := ["apple", "pear", "orange", "banana", "carrot", "cheese", "bread", "egg", "grapes", "bun", "biscuit", "juice_box"]
	for i in 6:
		var at := Vector3(5.5 + 8.0 * i, 0, 14.0 if i % 2 else 33.5)
		_model(on, "stall", at, 0.0, Vector3(1.8, 0.83, 0.8))
		_spot(c, cell, on, "look", at + Vector3(0, 0, 0.95), PI)
		for k in 5:
			_thing(c, cell, on, food[rng.randi() % food.size()], at + Vector3(-0.66 + 0.33 * k, 0.835, rng.randf_range(-0.2, 0.2)), rng.randf() * 0.8)
	for i in 4:
		var at := Vector3(9.0 + 11.0 * i, 0, 43.0 if i % 2 else 5.5)
		_model(on, "cafe_table", at, 0.0, Vector3(0.6, 0.73, 0.6))
		for q: float in [-1.0, 1.0]:
			_seat(c, cell, on, at + Vector3(0.62 * q, 0, 0), -PI / 2 * q)
			_thing(c, cell, on, "cup", at + Vector3(0.18 * q, 0.735, 0.05))
	# a banca de jornal, virada para a avenida
	_newsstand(c, cell, on, Vector3(2.2, 0, 23.4))
	for i in 8:
		var p := Vector3(rng.randf_range(4, 47), 0, 22.0 + (i % 2) * 6.5)
		if i < 2: # nas mesas e na barraca, sem ninguem cuidando: e de quem quiser
			_thing(c, cell, on, ["liquor", "beer"][i], Vector3(9.0 + 22.0 * i, 0.735, 5.72), 0.4)
			_thing(c, cell, on, ["cigarettes", "powder"][i], Vector3(20.1 + 22.0 * i, 0.735, 43.2), 0.9)
		if p.x > 6.0 and absf(p.x - 25.5) > 2.0:
			_model(on, "street_tree", p, rng.randf() * TAU, Vector3(0.3, 2.4, 0.3))


func _newsstand(c: Vector2i, cell: Dictionary, on: Node3D, at: Vector3) -> void:
	_model(on, "stall", at, -PI / 2, Vector3(1.8, 0.83, 0.8))
	for k in 4:
		if k == 3:
			_thing(c, cell, on, "cigarettes", at + Vector3(-0.22, 0.835, 0.2), 0.3)
			_thing(c, cell, on, "lighter", at + Vector3(-0.24, 0.835, 0.34), 0.8)
			_thing(c, cell, on, "alcohol", at + Vector3(0.24, 0.835, 0.7), 0.2)
		_thing(c, cell, on, "newspaper", at + Vector3(0.12 * (k % 2), 0.835, -0.6 + 0.36 * k), -PI / 2 + 0.06 * k)
	_spot(c, cell, on, "look", at + Vector3(-0.95, 0, 0), PI / 2)


## O outro lado da primeira avenida: predios de costas para o beco, com a boca dele livre.
func _far_side(c: Vector2i, cell: Dictionary) -> void:
	var rng: RandomNumberGenerator = cell.rng
	var on := _part(cell, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, S)))
	# ao longo de -z: 0 e o fim da quadra. O beco ocupa z 24.5 a 56.5 na primeira.
	var parts: Array = [[0.0, S]] if c.y != 0 else [[0.0, S - 56.6], [S - 24.4, S]]
	for r: Array in parts:
		var from: float = r[0]
		var length: float = r[1] - r[0]
		for w in _widths(length, rng):
			_put_building(on, from + w / 2, w, rng)
			from += w
			if from < r[1] - 0.05:
				_gap_wall(on, from, minf(1.0, r[1] - from))
				from += 1.0
		if from < r[1] - 0.05:
			_gap_wall(on, from, r[1] - from)


## Postes, arvores, bancos e caixas de correio na beira da calcada.
func _curbs(c: Vector2i) -> void:
	if not cells.has(c):
		return
	var cell: Dictionary = cells[c]
	var rng: RandomNumberGenerator = cell.rng
	for side in 4:
		var on := _part(cell, _side(side))
		for x: float in [9.0, 25.5, 42.0]:
			_model(on, "street_lamp", Vector3(x, 0, 2.15), PI / 2, Vector3(0.15, 3.0, 0.15))
		for x: float in [14.5, 20.0, 31.0, 36.5]:
			var k := rng.randf()
			if k < 0.14:
				_model(on, "street_tree", Vector3(x, 0, 2.1), rng.randf() * TAU, Vector3(0.3, 2.4, 0.3))
			elif k < 0.34:
				_bench(c, cell, on, Vector3(x, 0, 2.12), PI)
			elif k < 0.44:
				_model(on, "mailbox", Vector3(x, 0, 2.15), PI, Vector3(0.34, 1.22, 0.22))
			elif k < 0.54:
				_model(on, "bicycle", Vector3(x, 0, 2.1), 0.0, Vector3(1.7, 1.0, 0.3))
		if rng.randf() < 0.5:
			_spot(c, cell, on, "sweep", Vector3(rng.randf_range(12, 38), 0, 1.0), rng.randf() * TAU)
		_spot(c, cell, on, "look", Vector3(rng.randf_range(12, 38), 0, 1.2), 0.0)
	if c.x == 0:
		var on := _part(cell, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 0, S)))
		for x: float in [6.0, 21.0, 45.0, 60.0]:
			_model(on, "street_lamp", Vector3(x, 0, 2.15), PI / 2, Vector3(0.15, 3.0, 0.15))
	city.light_lamps(cell.root, city.hour == "noite")


## O erro da quadra: um so.
func _oddity(c: Vector2i) -> void:
	if not cells.has(c):
		return
	var cell: Dictionary = cells[c]
	var rng: RandomNumberGenerator = cell.rng
	var on := _part(cell, _side(rng.randi() % 4))
	match rng.randi() % 7:
		0: # uma cadeira no meio da rua, virada para a parede
			_model(on, "chair", Vector3(25.5, 0, 2.0), PI, Vector3(0.45, 0.9, 0.45))
		1: # oito caixas de correio na mesma porta
			for i in 8:
				_model(on, "mailbox", Vector3(21.5 + 0.42 * i, 0, 0.35), 0.0, Vector3(0.34, 1.22, 0.22))
		2: # uma banheira na calcada
			_model(on, "bathtub", Vector3(28.0, 0, 0.5), 0.0, Vector3(1.7, 0.56, 0.75))
		3: # um poste aceso de dia
			var l := _model(on, "street_lamp", Vector3(28.2, 0, 2.15), PI / 2, Vector3(0.15, 3.0, 0.15))
			l.set_meta("lit", true)
			var o := OmniLight3D.new()
			o.position = Vector3(-0.85, 4.1, 0)
			o.light_color = Color("e09a50")
			o.light_energy = 2.0
			o.omni_range = 9.0
			l.add_child(o)
		4: # uma cama feita, do lado de fora
			_model(on, "bed", Vector3(28.0, 0, 0.62), PI / 2, Vector3(0.95, 0.5, 2.05))
		5: # guarda-chuvas em fila, fechados
			for i in 6:
				_thing(c, cell, on, "umbrella", Vector3(22.0 + 0.9 * i, 0.42, 0.4))
		6: # uma televisao virada para um banco vazio
			_model(on, "tv_stand", Vector3(28.0, 0, 0.3), 0.0, Vector3(1.1, 0.42, 0.5))
			_model(on, "tv", Vector3(28.0, 0.42, 0.3), 0.0, Vector3(0.56, 0.52, 0.42))


# ---------- gente

func _resident(c: Vector2i, i: int) -> void:
	if not cells.has(c):
		return
	var list: Array = people.get_or_add(c, [])
	if i < list.size():
		var old: Citizen = list[i]
		if old.has_meta("following") or old.has_meta("gone"):
			return
		old.remove_meta("away")
		old.remove_meta("far")
		if old.state != Citizen.State.DEAD:
			old.global_position = goal(c, old._rng).pos
		old.show_up(true)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(c.x, c.y, i, Events.run_seed))
	var who := city._make_citizen(rng.randi() % City.PEOPLE, rng)
	who.cell = c
	who.position = goal(c, rng).pos + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	city.add_child(who)
	who.setup(city, 1000 + absi(hash(Vector3i(c.x, c.y, i))) % 900000, Events.run_seed)
	who.id = "morador_%d_%d_%d" % [c.x, c.y, i]
	who.name_street(street_name(rng.randi() % 2, c.x if rng.randf() < 0.5 else c.y))
	list.append(who)
	city.citizens.append(who)


## Um ponto para ir a pe: quase sempre na propria quadra, as vezes na de um vizinho.
func goal(c: Vector2i, rng: RandomNumberGenerator) -> Dictionary:
	var at := c
	if not cells.has(c): # a casa dele ficou longe: serve a quadra montada mais perto dela
		if cells.is_empty():
			return {"pos": city._astar.get_point_position(_mouth)}
		for o: Vector2i in cells:
			if not cells.has(at) or (o - c).length_squared() < (at - c).length_squared():
				at = o
	elif rng.randf() < 0.3:
		var n := c + ([Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array)[rng.randi() % 4] as Vector2i
		if cells.has(n):
			at = n
	var last := _id(at, rng.randi() % 16)
	if is_sea(at): # a beira-mar so tem tres pontos; na esquina dela, nenhum
		var few: Array = cells[at].points
		last = few[rng.randi() % few.size()] if not few.is_empty() else (_id(c, rng.randi() % 16) if cells.has(c) and not is_sea(c) else _mouth)
	return {"pos": city._astar.get_point_position(last)}


## Longe da vista ninguem precisa andar. So vale fora do beco, para la nada mudar.
func _cull() -> void:
	var p := city.player.global_position
	var on := p.x > 50.0
	for c in city.citizens:
		if c.has_meta("away"):
			continue
		var d := c.global_position.distance_to(p)
		if c.has_meta("far"):
			if not on or d < see:
				c.remove_meta("far")
				c.show_up(true)
		elif on and d > see + 6.0 and c.visible and not c.has_meta("following"):
			c.set_meta("far", true)
			c.show_up(false)


# ---------- carros

func _add_car(taxi: bool, rng: RandomNumberGenerator) -> Car:
	var car := Car.new(1 if taxi else rng.randi() % Car.PAINTS.size(), taxi)
	car.town = self
	add_child(car)
	cars.append(car)
	return car


## Parados junto ao meio-fio, dos dois lados da rua oeste e da norte. Na boca do beco, dois taxis esperam.
func _parked(c: Vector2i) -> void:
	if not cells.has(c):
		return
	var cell: Dictionary = cells[c]
	var rng: RandomNumberGenerator = cell.rng
	for axis in 2:
		for q: float in [-1.0, 1.0]:
			for t: float in [23.5, 30.5, 49.5, 56.5]:
				var first := c == Vector2i.ZERO and axis == 0 and q < 0.0 and t in [30.5, 49.5]
				if c == Vector2i.ZERO and axis == 0 and q < 0.0 and not first:
					continue
				if not first and rng.randf() > 0.3:
					continue
				var car := _add_car(first, rng)
				var along := t + rng.randf_range(-0.4, 0.4)
				# cada lado aponta para onde a sua faixa vai
				if axis == 0:
					car.position = corner(c) + Vector3(ROAD / 2 + CURB * q, 0, along)
					car.rotation.y = PI if q < 0.0 else 0.0
				else:
					car.position = corner(c) + Vector3(along, 0, ROAD / 2 + CURB * q)
					car.rotation.y = PI / 2 if q < 0.0 else -PI / 2
				if first:
					car.seat_driver(rng.randi() % City.PEOPLE)
				(cell.cars as Array).append(car)


## Voce entrou: este carro e da partida, nao da quadra.
func adopt(car: Car) -> void:
	for c: Vector2i in cells:
		(cells[c].cars as Array).erase(car)


func _right(h: Vector2i) -> Vector3:
	return Vector3(-h.y, 0, h.x)


func _exit_ok(n: Vector2i, h: Vector2i) -> bool:
	var to := n + h
	return to.x >= 0 and to.x <= CITY.end.x and to.y >= CITY.position.y and to.y <= CITY.end.y


func _keep_traffic(p: Vector3) -> void:
	if p.x < X0 - 45.0:
		return
	var running: Array[Car] = []
	for car in cars:
		if car.mode == Car.Mode.TRAFFIC:
			running.append(car)
			if car.riding == null and car.global_position.distance_to(p) > 105.0:
				_enter(car, p, 46.0)
	if running.size() < traffic:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var car := _add_car(running.size() < taxis, rng)
		car.cruise = rng.randf_range(5.8, 8.2)
		car.seat_driver(rng.randi() % City.PEOPLE)
		car.mode = Car.Mode.TRAFFIC
		_enter(car, p, 46.0)


## Poe um carro na rua, fora da vista (`far` metros), numa faixa livre.
func _enter(car: Car, p: Vector3, far: float) -> void:
	var at := cell_of(p)
	for turn in 24:
		var n := Vector2i(at.x + randi() % 4 - 1, at.y + randi() % 4 - 1).clamp(CITY.position, CITY.end)
		var h := ([Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array)[randi() % 4] as Vector2i
		if not _exit_ok(n, h):
			continue
		var pos := cross(n) + Vector3(h.x, 0, h.y) * randf_range(10.0, 50.0) + _right(h) * LANE
		var d := pos.distance_to(p)
		if d < far or d > 95.0 or cars.any(func(o: Car) -> bool: return o != car and o.global_position.distance_to(pos) < 9.0):
			continue
		send(car, n, h, pos)
		return
	car.global_position = Vector3(p.x + 300.0, 0, p.z) # nao coube: tenta de novo na proxima


func send(car: Car, from: Vector2i, h: Vector2i, pos: Vector3) -> void:
	car.rail.clear()
	car.mode = Car.Mode.TRAFFIC
	car.global_position = pos
	car.rotation.y = atan2(-h.x, -h.y)
	car.heading = h
	car.node = from + h
	car.speed = car.cruise * 0.6
	extend_rail(car)


## Mais um trecho: ate a esquina, a curva e a saida dela.
func extend_rail(car: Car) -> void:
	var h := car.heading
	var c := cross(car.node)
	var dir := Vector3(h.x, 0, h.y)
	var ways: Array[Vector2i] = []
	for w: Vector2i in [h, h, Vector2i(-h.y, h.x), Vector2i(h.y, -h.x)]: # reto vale dois
		if _exit_ok(car.node, w):
			ways.append(w)
	var out := ways[randi() % ways.size()]
	var go := Vector3(out.x, 0, out.y)
	var a := c - dir * 7.5 + _right(h) * LANE
	var b := c + go * 7.5 + _right(out) * LANE
	car.rail.append(a)
	if out != h:
		var mid := c + _right(h) * LANE + _right(out) * LANE
		for i in range(1, 8):
			var t := i / 8.0
			car.rail.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	car.rail.append(b)
	car.rail.append(c + go * (S / 2) + _right(out) * LANE)
	car.heading = out
	car.node += out


## Quem ja esta no cruzamento passa primeiro. Devolve quantos metros faltam ate a linha de espera.
func wait_at_cross(car: Car) -> float:
	var p := car.global_position
	var n := Vector2i(roundi((p.x - X0 - ROAD / 2) / S), roundi((p.z - Z0 - ROAD / 2) / S))
	var c := cross(n)
	var fwd := -car.global_basis.z
	var d := c - p
	if maxf(absf(d.x), absf(d.z)) < 8.6:
		return INF
	var ahead := d.dot(fwd)
	if ahead < 8.6 or ahead > 19.0 or absf(d.dot(car.global_basis.x)) > 4.0:
		return INF
	for o in cars:
		if o == car or (o.mode == Car.Mode.PARKED and absf(o.speed) < 0.3):
			continue
		var e := o.global_position - c
		if maxf(absf(e.x), absf(e.z)) < 7.8 and absf(o.global_basis.z.dot(fwd)) < 0.9:
			return ahead - 7.5 - Car.HALF
	return INF


# ---------- taxi

## Apito, ou aceno: o taxi mais perto encosta. Se nenhum esta por perto, vem um.
func hail(p: Vector3) -> bool:
	if not _active or p.x < X0 - 12.0:
		return false
	var best: Car = null
	for car in cars:
		if car.taxi and car.mode == Car.Mode.TRAFFIC and car.riding == null and car.global_position.distance_to(p) < 45.0 and car.to_local(p).z < -8.0 and _passes(car, p):
			if best == null or car.global_position.distance_to(p) < best.global_position.distance_to(p):
				best = car
	if best == null:
		for car in cars:
			if car.taxi and car.mode == Car.Mode.TRAFFIC and car.riding == null:
				best = car
		if best == null:
			return false
		# entra na rua mais proxima, na faixa que passa por voce
		var c := cell_of(Vector3(maxf(p.x, X0 + 1.0), 0, p.z))
		var spot := {}
		for n: Vector2i in [c, c + Vector2i.RIGHT, c + Vector2i.DOWN, c + Vector2i.ONE, c + Vector2i.UP]:
			for h: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not _exit_ok(n, h):
					continue
				var dir := Vector3(h.x, 0, h.y)
				var line := cross(n) + _right(h) * LANE
				var along := (p - line).dot(dir)
				var off := absf((p - line).dot(_right(h)))
				if along < 14.0 or along > 58.0 or (spot and off > float(spot.off)):
					continue
				spot = {"off": off, "n": n, "h": h, "pos": line + dir * maxf(8.0, along - 42.0)}
		if spot.is_empty():
			return false
		send(best, spot.n, spot.h, spot.pos)
	best.hailed = 30.0
	return true


## O caminho que ele ja tem passa perto de `p`?
func _passes(car: Car, p: Vector3) -> bool:
	var a := car.global_position
	for b in car.rail:
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) < 9.0:
			return true
		a = b
	return false


func _on_stimulus(kind: String, topic: String, pos: Vector3, _radius: float, source: Node) -> void:
	if kind == "call" and source == city.player and topic == "apito" and hail(pos):
		Events.spoke.emit("Um táxi ouviu.", 1.6)


## Os locais da regiao onde voce esta, do mais perto ao mais longe.
func destinations() -> Array[Dictionary]:
	var here := cell_of(city.player.global_position) if city.place == null else Vector2i.ZERO
	here = clamped(here)
	var near := marks.around(here, 5)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ((a.cell as Vector2i) - here).length_squared() < ((b.cell as Vector2i) - here).length_squared())
	var out: Array[Dictionary] = []
	for e in near:
		var n: Vector2i = e.cell
		if e.kind == "parque": # o parque tem linha propria em Places
			continue
		if n != here and out.size() < 9 and not out.any(func(o: Dictionary) -> bool: return o.title == e.title):
			out.append({"id": "rua:%d:%d" % [n.x, n.y], "title": e.title, "group": "Na cidade"})
	return out


## "rua:3:-2" -> onde se chega: a calcada da esquina.
func arrival(id: String) -> Dictionary:
	if id == "praia":
		var b := Shore.beach() + Vector2i(1, 0)
		return {"pos": corner(b) + Vector3(44.0, 0.02, ROAD - WALK), "yaw": 180.0, "cell": b + Vector2i.UP}
	if id == "parque": # o mais perto
		var here := clamped(cell_of(city.player.global_position) if city.place == null else Vector2i.ZERO)
		var parks := marks.around(here, 8).filter(func(e: Dictionary) -> bool: return e.kind == "parque")
		parks.sort_custom(func(m: Dictionary, n: Dictionary) -> bool: return ((m.cell as Vector2i) - here).length_squared() < ((n.cell as Vector2i) - here).length_squared())
		var o: Vector2i = parks[0].cell
		return {"pos": corner(o) + Vector3(ROAD - WALK, 0.02, ROAD + 25.5), "yaw": -90.0, "cell": o}
	var p := id.split(":")
	var c := clamped(Vector2i(p[1].to_int(), p[2].to_int()))
	return {"pos": corner(c) + Vector3(ROAD - WALK, 0, 20.5), "yaw": 40.0, "cell": c}


## Entra, anda um pouco, e o caminho se fecha em nevoa ate la.
func ride(car: Car, id: String, menu: GameMenu) -> void:
	var p := city.player
	car.riding = p
	p.enter_car(car, Car.RIDER)
	Sfx.play("door_close", car.global_position + Vector3.UP, -4.0)
	if car.mode == Car.Mode.PARKED and is_ancestor_of(car):
		adopt(car)
		var n := Vector2i(roundi((car.global_position.x - X0 - ROAD / 2) / S), roundi((car.global_position.z - Z0 - ROAD / 2) / S))
		var f := -car.global_basis.z
		var h := Vector2i(roundi(f.x), roundi(f.z))
		var c := cross(n)
		if (c - car.global_position).dot(f) < 0.0:
			n += h
		car.heading = h
		car.node = n
		car.mode = Car.Mode.TRAFFIC
		var line := cross(n) + _right(h) * LANE
		car.rail = [line + f * ((car.global_position - line).dot(f) + 7.0)]
	Events.add_fact("você", "pegou", "um táxi", car.global_position)
	await get_tree().create_timer(3.4).timeout
	if p.car != car:
		return
	await menu.travel(id)
	if Places.in_town(id) and is_instance_valid(car) and is_ancestor_of(car):
		var c: Vector2i = arrival(id).cell
		send(car, c + Vector2i.DOWN, Vector2i.UP, cross(c) + Vector3(LANE, 0, 14.0))
