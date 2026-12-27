class_name Houses
extends RefCounted
## As casas da rua e as coisas na calcada, para tools/build_world.gd. Medidas de uma casa: 7 x 7 m, pe-direito 2.6.
## Frente em z = 0, a rua em +z. `flip` espelha a planta. Cada casa tem UM erro, marcado com "erro:".

const W := 7.0
const D := 7.0
const H := 2.6
const KINDS := ["mesa", "livros", "cozinha", "cama", "oficina", "banheira", "vazia"]
const KNIFE: Array[String] = ["portable", "cuts", "metal"]
const CUP: Array[String] = ["portable", "holds_liquid"]
var b: Node ## build_world
var use: Script = load("res://scripts/usable.gd")
var fix: Script = load("res://scripts/fixture.gd")
var flip := false


func _init(builder: Node) -> void:
	b = builder


func _x(x: float) -> float:
	return W - x if flip else x


func _yaw(a: float) -> float:
	return -a if flip else a


func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(_x(x), y, z)


func _holes(list: Array) -> Array:
	if not flip:
		return list
	var out := []
	for o: Array in list:
		out.push_front([W - o[1], W - o[0], o[2], o[3]])
	return out


# ---------- pecas

static func bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var k: Node = m
		while k != n:
			t = (k as Node3D).transform * t
			k = k.get_parent()
		var a := t * m.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


## Objeto solto: a colisao sai do tamanho do modelo.
func item(p: Node, file: String, name: String, tags: Array, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = b._model(p, file, pos, yaw, Vector3.ZERO, use, {"item_name": name, "tags": PackedStringArray(["portable"] + tags)})
	var box := bounds(n)
	_shape(n, box.get_center(), box.size.max(Vector3.ONE * 0.05))
	n.set("reach_at", box.get_center())
	if tags.has("waters"):
		n.set("sips", 3)
	if tags.has("emits_light"):
		var l: OmniLight3D = b._lamp(n, Vector3(0, 0.08, 0), "e09a50", 1.1, 4.5)
		l.visible = false
	return n


func _shape(n: Node, center: Vector3, size: Vector3) -> void:
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	c.position = center
	n.add_child(c, true)


func fixture(p: Node, file: String, name: String, tags: Array, pos: Vector3, yaw: float, props := {}) -> Node3D:
	var all := {"item_name": name, "tags": PackedStringArray(tags)}
	all.merge(props)
	var n: Node3D = b._model(p, file, pos, yaw, Vector3.ZERO, fix, all)
	var box := bounds(n)
	_shape(n, box.get_center(), box.size.max(Vector3.ONE * 0.04))
	n.set("reach_at", box.get_center())
	return n


func door(p: Node, hinge: Vector3, yaw := 0.0, open := false) -> Node3D:
	return fixture(p, "door_leaf", "a porta", ["opens", "door"], hinge, yaw, {"turn": 98.0, "on": open, "reach_at": Vector3(0.79, 1.0, 0)})


## Torneira em cima de uma pia ja posta: o fio de agua cai de `from` ate `fall` metros abaixo.
func tap(sink: Node3D, from: Vector3, fall: float) -> void:
	var n := StaticBody3D.new()
	n.name = "Tap"
	n.set_script(fix)
	n.set("item_name", "a torneira")
	n.set("tags", PackedStringArray(["water"]))
	n.position = from
	sink.add_child(n, true)
	_shape(n, Vector3(0, -0.05, -0.05), Vector3(0.14, 0.3, 0.22))
	var m := MeshInstance3D.new()
	m.name = "Stream"
	var c := CylinderMesh.new()
	c.top_radius = 0.008
	c.bottom_radius = 0.006
	c.height = fall
	c.radial_segments = 6
	c.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("a9c0c2")
	mat.roughness = 0.1
	c.material = mat
	m.mesh = c
	m.position.y = -fall / 2
	n.add_child(m)


func spot(p: Node, kind: String, pos: Vector3, yaw: float) -> void:
	var m := Marker3D.new()
	m.name = "Spot"
	m.position = pos
	m.rotation.y = yaw
	m.set_meta("kind", kind)
	p.add_child(m, true)


func seat(p: Node, file: String, name: String, pos: Vector3, yaw: float, col: Vector3) -> Node3D:
	var n: Node3D = b._model(p, file, pos, yaw, col, use, {"item_name": name, "tags": PackedStringArray(["sit"])})
	spot(p, "seat", pos + Vector3(sin(yaw), 0, cos(yaw)) * 0.12, yaw)
	return n


func drawers(p: Node, pos: Vector3, yaw: float) -> Array[Node3D]:
	var body: Node3D = b._model(p, "drawer_body", pos, yaw)
	_shape(body, Vector3(0, 0.35, -0.21), Vector3(0.7, 0.7, 0.03))
	_shape(body, Vector3(0, 0.7, 0), Vector3(0.7, 0.03, 0.44))
	for s: float in [-0.34, 0.34]:
		_shape(body, Vector3(s, 0.35, 0), Vector3(0.03, 0.7, 0.44))
	var out: Array[Node3D] = []
	for i in 3:
		var d: Node3D = b._model(body, "drawer", Vector3(0, 0.02 + 0.23 * i, 0), 0.0, Vector3.ZERO, fix, {"item_name": "a gaveta", "tags": PackedStringArray(["opens"]), "slide": Vector3(0, 0, 0.31), "seconds": 0.55, "reach_at": Vector3(0, 0.1, 0.24)})
		_shape(d, Vector3(0, 0.11, 0.222), Vector3(0.64, 0.2, 0.035))
		out.append(d)
	return out


func fridge(p: Node, pos: Vector3, yaw: float) -> Node3D:
	var body: Node3D = b._model(p, "fridge_body", pos, yaw)
	_shape(body, Vector3(0, 0.82, -0.28), Vector3(0.66, 1.65, 0.04))
	for s: float in [-0.305, 0.305]:
		_shape(body, Vector3(s, 0.82, 0), Vector3(0.05, 1.65, 0.6))
	for y: float in [0.03, 1.62]:
		_shape(body, Vector3(0, y, 0), Vector3(0.6, 0.06, 0.6))
	fixture(body, "fridge_door", "a geladeira", ["opens"], Vector3(-0.33, 0, 0.3), 0.0, {"turn": -108.0, "reach_at": Vector3(0.6, 0.95, 0.09)})
	return body


func curtain(p: Node, from: Vector3, to: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.name = "Curtain"
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_Z
	q.size = Vector2(absf(to.x - from.x), absf(to.y - from.y))
	q.subdivide_width = 18
	q.subdivide_depth = 8
	m.mesh = q
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/curtain.gdshader")
	m.material_override = s
	m.position = (from + to) / 2
	p.add_child(m, true)


func books(p: Node, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	b._model(p, "bookshelf", pos, yaw, Vector3(1.22, 2.0, 0.32))
	var m := Massing.new()
	for y: float in [0.075, 0.465, 0.855, 1.245, 1.635]:
		var x := -0.57
		while x < 0.5:
			var w := rng.randf_range(0.022, 0.05)
			if rng.randf() < 0.93:
				m.box(["book_a", "book_b", "book_c"][rng.randi() % 3], Vector3(x, y, -0.1), Vector3(x + w - 0.003, y + rng.randf_range(0.2, 0.29), 0.09 + rng.randf_range(-0.02, 0.01)))
			x += w
	var mi := MeshInstance3D.new()
	mi.name = "Books"
	mi.mesh = m.commit(b.mats)
	mi.position = pos
	mi.rotation.y = yaw
	p.add_child(mi, true)


# ---------- casa

func house(p: Node, i: int, pos: Vector3, yaw: float, mirrored: bool) -> void:
	flip = mirrored
	var kind: String = KINDS[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + i
	var h := Node3D.new()
	h.name = "House%d" % i
	h.position = pos
	h.rotation.y = yaw
	p.add_child(h)
	h.set_meta("kind", kind)
	h.set_meta("size", Vector3(W, H, D))
	h.set_meta("ways", PackedVector3Array([_at(1.65, 0, 1.5), _at(1.65, 0, -0.8), _at(1.65, 0, -2.6), _at(1.65, 0, -4.75), _at(4.4, 0, -2.45), _at(5.45, 0, -3.3), _at(5.45, 0, -5.0)]))
	h.set_meta("links", [Vector2i(2, 4), Vector2i(4, 5), Vector2i(5, 6)])
	_shell(h)
	if kind == "vazia":
		# erro: uma casa em que ninguem mora, com a luz acesa
		spot(h, "look", _at(4.15, 0, -0.7), 0)
		return
	_bedroom(h, kind)
	_bath(h, kind)
	_kitchen(h, kind)
	match kind:
		"mesa":
			b._model(h, "dining_table", _at(4.1, 0, -1.4), 0, Vector3(1.5, 0.75, 0.85))
			# erro: oito pratos e uma cadeira so
			for k in 8:
				item(h, "plate", "prato", ["breakable"], _at(3.55 + 0.37 * (k % 4), 0.75, -1.4 + (0.24 if k < 4 else -0.24)))
			seat(h, "chair", "cadeira", _at(3.0, 0, -1.4), _yaw(PI / 2), Vector3(0.45, 0.9, 0.45))
			_sofa(h)
		"livros":
			books(h, _at(0.3, 0, -2.6), _yaw(PI / 2), rng)
			books(h, _at(3.0, 0, -0.42), PI, rng)
			b._model(h, "rug", _at(5.2, 0, -1.7), PI / 2)
			seat(h, "chair", "cadeira", _at(5.6, 0, -1.2), _yaw(-PI / 2), Vector3(0.45, 0.9, 0.45))
			b._model(h, "floor_lamp", _at(6.3, 0, -0.55), 0, Vector3(0.2, 1.5, 0.2))
			item(h, "book", "livro", ["readable"], _at(4.55, 0.0, -1.3), 0.3)
			item(h, "book", "livro", ["readable"], _at(4.6, 0.034, -1.28), 0.1)
			# erro: uma porta que abre para a parede
			var z := -2.75
			fixture(h, "door_leaf", "a porta", ["opens"], Vector3(_x(6.83), 0, z if flip else z + 0.88), -PI / 2 if flip else PI / 2, {"turn": 98.0 if not flip else 98.0, "reach_at": Vector3(0.79, 1.0, 0)})
			spot(h, "look", _at(4.15, 0, -0.7), 0)
		"cozinha":
			b._model(h, "counter", _at(4.2, 0, -1.35), 0, Vector3(1.66, 0.92, 0.66))
			var f := fridge(h, _at(6.5, 0, -1.4), _yaw(-PI / 2))
			# erro: o radio toca dentro da geladeira
			fixture(f, "radio", "o rádio", ["plays"], Vector3(0, 0.865, 0.0), 0.0, {"song": "home", "on": true})
			item(f, "bottle", "garrafa", ["holds_liquid"], Vector3(-0.14, 0.465, 0.05))
			item(f, "apple", "maçã", ["edible"], Vector3(0.12, 0.465, 0.08))
			b._model(h, "shelf_unit", _at(0.4, 0, -2.6), _yaw(PI / 2), Vector3(1.6, 1.5, 0.5))
			for k in 4:
				item(h, "bowl", "tigela", ["holds_liquid"], _at(0.42, 1.01, -3.1 + 0.33 * k))
			item(h, "bread", "pão", ["edible"], _at(3.9, 0.92, -1.3), 0.3)
			item(h, "kitchen_knife", "faca", ["cuts", "metal"], _at(4.35, 0.92, -1.25), 0.4)
			item(h, "cup", "xícara", ["holds_liquid"], _at(4.75, 0.92, -1.45))
			spot(h, "cook", _at(4.2, 0, -2.0), 0)
		"cama":
			_sofa(h)
			b._model(h, "rug", _at(4.6, 0, -1.6), PI / 2)
			b._model(h, "floor_lamp", _at(6.45, 0, -0.45), 0, Vector3(0.2, 1.5, 0.2))
			item(h, "folded_cloth", "lençol", [], _at(6.4, 0.42, -1.9), 1.6)
			spot(h, "look", _at(4.15, 0, -0.7), 0)
		"oficina":
			b._model(h, "workbench", _at(4.1, 0, -0.85), PI, Vector3(1.7, 0.89, 0.7))
			item(h, "scissors", "tesoura", ["cuts", "metal"], _at(3.7, 0.89, -0.9), 0.5)
			item(h, "wood_box", "caixa", ["two_hands"], _at(4.35, 0.89, -0.8), 0.1)
			item(h, "lantern", "lanterna", ["emits_light"], _at(4.72, 0.89, -1.0))
			b._model(h, "shelf_unit", _at(0.4, 0, -2.6), _yaw(PI / 2), Vector3(1.6, 1.5, 0.5))
			item(h, "watering_can", "regador", ["waters", "holds_liquid"], _at(0.42, 0.58, -2.2))
			item(h, "ball", "bola", ["bounces"], _at(0.42, 0.58, -2.95))
			item(h, "wood_box", "caixa", ["two_hands"], _at(0.42, 1.01, -2.6), PI / 2)
			seat(h, "chair", "cadeira", _at(6.3, 0, -2.2), _yaw(-PI / 2), Vector3(0.45, 0.9, 0.45))
			# erro: quatro guarda-chuvas iguais, onde nunca chove
			b._model(h, "coat_rack", Vector3(_x(6.87), 1.55, -1.0), _yaw(-PI / 2))
			for k in 4:
				item(h, "umbrella", "guarda-chuva", ["long"], _at(6.78, 1.17, -1.36 + 0.24 * k), _yaw(-PI / 2))
			spot(h, "sweep", _at(3.6, 0, -2.45), 0.6)
		"banheira":
			# erro: a banheira na sala
			b._model(h, "bathtub", _at(5.0, 0, -1.35), 0, Vector3(1.7, 0.56, 0.75))
			b._box(h, "Water", _at(4.24, 0.40, -1.65), _at(5.76, 0.42, -1.05), "water", false)
			b._model(h, "cafe_table", _at(3.2, 0, -1.1), 0, Vector3(0.6, 0.73, 0.6))
			item(h, "book", "livro", ["readable"], _at(3.2, 0.735, -1.1), 0.5)
			seat(h, "chair", "cadeira", _at(2.6, 0, -1.1), _yaw(PI / 2), Vector3(0.45, 0.9, 0.45))
			item(h, "folded_cloth", "toalha", ["cleans"], _at(6.3, 0.0, -1.4), 1.6)
			spot(h, "sweep", _at(3.9, 0, -2.6), 0.5)
	if kind in ["cama", "oficina"]:
		spot(h, "wash", _at(4.15, 0, 0.62), PI)


## Metade de um terreo sem porta, para onde nao cabe uma casa.
func blank(p: Node, pos: Vector3, yaw: float) -> void:
	var m := Massing.new()
	m.box("concrete", Vector3(0, 0, -D), Vector3(W, H + 0.15, -0.25))
	m.box("inlay", Vector3(0, 0, -0.3), Vector3(W, 0.32, 0.06))
	for x: float in [1.95, 5.05]:
		m.window(x, 1.7, 1.15, 2.2, -0.25, false)
	for q: Array in [[0.0, 1.1], [2.8, 4.2], [5.9, W]]:
		m.box("concrete", Vector3(q[0], 0.32, -0.3), Vector3(q[1], H + 0.15, 0.05))
	m.box("concrete", Vector3(0, 0.32, -0.3), Vector3(W, 1.15, -0.06))
	m.box("concrete", Vector3(0, 2.2, -0.3), Vector3(W, H + 0.15, 0.0))
	var mi: MeshInstance3D = b._put(p, m.commit(b.mats), "Blank", pos, yaw)
	b._solid(mi, Vector3(0, 0, -D), Vector3(W, H, 0.05))


func _shell(h: Node3D) -> void:
	b._box(h, "Floor", Vector3(0, -0.1, -D), Vector3(W, 0.004, 0), "floor")
	b._box(h, "FloorBath", _at(4.36, 0, -D), _at(W, 0.012, -4.1), "tile", false)
	b._box(h, "Ceiling", Vector3(0, H, -D), Vector3(W, H + 0.14, 0), "ceiling")
	var front := _holes([[1.2, 2.1, 0, 2.1], [3.4, 4.9, 0.8, 2.2]])
	b._wall(h, "Front", true, 0, W, -0.06, H + 0.14, front, "concrete")
	b._wall(h, "FrontIn", true, 0.12, W - 0.12, -0.18, H, front, "wall")
	b._wall(h, "Back", true, 0, W, -D + 0.06, H, [])
	b._wall(h, "SideA", false, -D, 0, 0.06, H, [])
	b._wall(h, "SideB", false, -D, 0, W - 0.06, H, [])
	b._wall(h, "Middle", true, 0.12, W - 0.12, -4.1, H, _holes([[1.2, 2.1, 0, 2.1], [5.0, 5.9, 0, 2.1]]))
	b._wall(h, "Bath", false, -D + 0.12, -4.16, _x(4.3), H, [])
	# batentes e a esquadria: linhas finas, nada de fechadura
	b._box(h, "Sill", _at(3.34, 0.76, 0.05), _at(4.96, 0.8, -0.27), "band", false)
	for x: float in [3.4, 4.13, 4.86]:
		b._box(h, "Bar", _at(x, 0.8, -0.1), _at(x + 0.04, 2.2, -0.14), "inlay", false)
	b._box(h, "Glass", _at(3.4, 0.8, -0.115), _at(4.9, 2.2, -0.125), "glass", true)
	b._box(h, "Step", _at(1.1, 0, 0.0), _at(2.2, 0.012, 0.35), "band", false)
	curtain(h, _at(3.3, 0.72, -0.33), _at(3.75, 2.32, -0.33))
	curtain(h, _at(4.55, 0.72, -0.33), _at(5.0, 2.32, -0.33))
	for d: Array in [[1.2, -0.12], [1.2, -4.1], [5.0, -4.1]]:
		door(h, Vector3((W - d[0] - 0.9 if flip else d[0]) + 0.01, 0.014, d[1]))
	var living: OmniLight3D = b._lamp(h, _at(3.3, 2.3, -2.1), "a9bcbe", 0.55, 4.6, true)
	var bed: OmniLight3D = b._lamp(h, _at(2.2, 2.3, -5.5), "a9bcbe", 0.42, 3.6)
	var bath: OmniLight3D = b._lamp(h, _at(5.6, 2.3, -5.5), "b4c4c6", 0.55, 3.0)
	for l: OmniLight3D in [living, bed, bath]:
		l.distance_fade_enabled = true
		l.distance_fade_begin = 15.0
		l.distance_fade_shadow = 10.0
		l.distance_fade_length = 4.0
	living.name = "LightLiving"
	bed.name = "LightBed"
	bath.name = "LightBath"
	for s: Array in [["LightLiving", _at(2.4, 1.2, -0.245), PI], ["LightBed", _at(2.4, 1.2, -4.165), PI], ["LightBath", _at(4.8, 1.2, -4.165), PI]]:
		var links: Array[NodePath] = [NodePath("../" + s[0])]
		fixture(h, "light_switch", "a luz", ["switch"], s[1], s[2], {"on": true, "linked": links, "reach_at": Vector3.ZERO})


func _sofa(h: Node3D) -> void:
	var n: Node3D = b._model(h, "sofa", _at(6.4, 0, -1.7), _yaw(-PI / 2), Vector3(1.55, 0.5, 0.8), use, {"item_name": "sofá", "tags": PackedStringArray(["sit"])})
	n.set("reach_at", Vector3(0, 0.45, 0))
	for z: float in [-2.05, -1.35]:
		spot(h, "seat", _at(6.26, 0, z), _yaw(-PI / 2))


func _kitchen(h: Node3D, kind: String) -> void:
	var k: Node3D = b._model(h, "kitchenette", _at(3.55, 0, -3.72), 0, Vector3(1.5, 0.88, 0.6))
	tap(k, Vector3(-0.35, 1.14, -0.05), 0.24)
	item(h, "pan", "panela", ["metal", "two_hands"], Vector3(_x(3.55) + 0.5, 0.895, -3.72), -0.5)
	item(h, "cup", "xícara", ["holds_liquid"], Vector3(_x(3.55) - 0.05, 0.89, -3.62))
	if kind != "cozinha":
		item(h, "kitchen_knife", "faca", ["cuts", "metal"], Vector3(_x(3.55) + 0.05, 0.89, -3.82), 0.15)
	if kind in ["mesa", "cama"]:
		item(h, "bread" if kind == "mesa" else "apple", "pão" if kind == "mesa" else "maçã", ["edible"], Vector3(_x(3.55) - 0.62, 0.89, -3.6), 0.5)
	spot(h, "cook", Vector3(_x(3.55) + 0.4, 0, -3.12), PI)
	spot(h, "drink", Vector3(_x(3.55) - 0.35, 0, -3.12), PI)
	item(h, "broom", "vassoura", ["long", "cleans"], _at(0.24, 0.174, -3.85), _yaw(PI / 2))


func _bedroom(h: Node3D, kind: String) -> void:
	b._model(h, "bed", _at(3.68, 0, -5.88), 0, Vector3(0.95, 0.5, 2.05))
	b._model(h, "wardrobe", _at(0.85, 0, -6.6), 0, Vector3(1.22, 2.2, 0.55))
	var d := drawers(h, _at(2.35, 0, -6.64), 0)
	item(d[2], "folded_cloth", "pano", ["cleans"], Vector3(-0.12, 0.022, 0), 0.0)
	item(d[1], ["book", "scissors", "spoon", "book", "spoon", "cup"][KINDS.find(kind)], ["livro", "tesoura", "colher", "livro", "colher", "xícara"][KINDS.find(kind)], [["readable"], ["cuts", "metal"], ["metal"], ["readable"], ["metal"], ["holds_liquid"]][KINDS.find(kind)], Vector3(0.05, 0.022, 0.02), 0.2)
	item(h, "lantern", "lanterna", ["emits_light"], _at(2.35, 0.71, -6.64))
	seat(h, "chair", "cadeira", _at(0.5, 0, -5.4), _yaw(PI / 2), Vector3(0.45, 0.9, 0.45))
	if kind == "cama":
		# erro: cinco travesseiros numa cama de um so
		for k in 5:
			item(h, "pillow", "travesseiro", ["two_hands"], _at(3.68, 0.47 + 0.125 * k, -6.55 + 0.02 * (k % 2)), 0.06 * (k % 3))


func _bath(h: Node3D, kind: String) -> void:
	var s: Node3D = b._model(h, "sink", _at(5.4, 0, -6.64), 0, Vector3(0.7, 0.88, 0.46))
	tap(s, Vector3(0, 1.04, -0.07), 0.15)
	b._model(h, "toilet", _at(6.45, 0, -6.58), 0, Vector3(0.38, 0.6, 0.55))
	spot(h, "drink", _at(5.4, 0, -6.05), PI)
	if kind != "banheira":
		b._model(h, "bathtub", _at(6.48, 0, -5.05), _yaw(-PI / 2), Vector3(1.7, 0.56, 0.75))


# ---------- calcada

func sidewalk(s: Node3D) -> void:
	flip = false
	for t: Vector3 in [Vector3(-15.5, 0, 9.3), Vector3(16.0, 0, 9.3), Vector3(31.0, 0, 9.3), Vector3(-1.5, 0, 13.6), Vector3(9.0, 0, 13.6), Vector3(29.5, 0, 13.6)]:
		b._model(s, "street_tree", t, t.x, Vector3(0.3, 2.4, 0.3))
	for q: Vector3 in [Vector3(4.55, 0, 6.6), Vector3(9.2, 0, 6.6), Vector3(6.3, 0, 16.5), Vector3(-0.7, 0, 16.5), Vector3(14.4, 0, 6.6), Vector3(-15.65, 0, 16.5)]:
		b._model(s, "planter", q, 0, Vector3(1.3, 0.46, 0.66))
	b._model(s, "bicycle", Vector3(23.4, 0, 6.5), 0.0, Vector3(1.7, 1.0, 0.3))
	b._model(s, "bicycle", Vector3(-3.0, 0, 6.5), PI, Vector3(1.7, 1.0, 0.3))
	b._model(s, "mailbox", Vector3(2.4, 0, 6.55), 0, Vector3(0.34, 1.22, 0.22))
	b._model(s, "mailbox", Vector3(11.0, 0, 16.6), PI, Vector3(0.34, 1.22, 0.22))
	# mesas na rua
	for x: float in [15.0, 18.2]:
		b._model(s, "cafe_table", Vector3(x, 0, 13.6), 0, Vector3(0.6, 0.73, 0.6))
		for q: float in [-1.0, 1.0]:
			seat(s, "chair", "cadeira", Vector3(x + 0.62 * q, 0, 13.6), -PI / 2 * q, Vector3(0.45, 0.9, 0.45))
			item(s, "cup", "xícara", ["holds_liquid"], Vector3(x + 0.18 * q, 0.735, 13.6 + 0.05 * q))
	# banca: o que tem ali e de quem quiser
	b._model(s, "stall", Vector3(24.6, 0, 13.6), 0, Vector3(1.8, 0.83, 0.8))
	for k in 4:
		item(s, "apple", "maçã", ["edible"], Vector3(23.95 + 0.11 * (k % 2), 0.83, 13.72 - 0.12 * (k / 2)))
	item(s, "bread", "pão", ["edible"], Vector3(24.4, 0.83, 13.65), 0.2)
	item(s, "bread", "pão", ["edible"], Vector3(24.42, 0.83, 13.48), 0.2)
	item(s, "bottle", "garrafa", ["holds_liquid"], Vector3(24.8, 0.83, 13.5))
	item(s, "book", "livro", ["readable"], Vector3(25.05, 0.83, 13.65), 0.1)
	item(s, "lantern", "lanterna", ["emits_light"], Vector3(25.3, 0.83, 13.6))
	spot(s, "look", Vector3(24.6, 0, 14.55), PI)
	var f: Node3D = b._model(s, "fountain", Vector3(-10.5, 0, 9.0), PI / 2, Vector3(0.5, 0.88, 0.5))
	tap(f, Vector3(-0.08, 0.99, 0), 0.12)
	spot(s, "drink", Vector3(-10.5, 0, 8.45), 0)
	item(s, "ball", "bola", ["bounces"], Vector3(-13.6, 0, 13.4))
	item(s, "umbrella", "guarda-chuva", ["long"], Vector3(12.75, 0.49, 6.92), PI / 2).rotation.x = PI / 2
	item(s, "watering_can", "regador", ["waters", "holds_liquid"], Vector3(9.95, 0, 6.75), 0.6)
	item(s, "broom", "vassoura", ["long", "cleans"], Vector3(8.2, 0.17, 6.22), 0.0)
	spot(s, "sweep", Vector3(7.2, 0, 7.05), 0.5)
	spot(s, "sweep", Vector3(-4.0, 0, 16.0), PI)
	spot(s, "sweep", Vector3(-12.0, 0, 7.0), 0.3)
	spot(s, "look", Vector3(-17.0, 0, 8.3), 0.2)
	spot(s, "look", Vector3(3.6, 0, 14.6), PI)
