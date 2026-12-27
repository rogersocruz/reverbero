class_name Shore
## Onde a cidade acaba: a ultima rua, um passeio de concreto e degraus largos que entram no mar. Dali em diante so ha agua e nevoa;
## quem nada para longe e trazido de volta. Um anel de quadras "mar" fecha a cidade ao norte, a leste e ao sul.
## `d` = metros para fora da ultima rua: 0 a DECK e o passeio, dali ate FOOT os degraus, e depois o fundo.

const DECK := 6.0
const RISE := 0.18
const RUN := 0.5
const COUNT := 23
const FOOT := DECK + RUN * COUNT
const BED := -RISE * COUNT
const LEVEL := -0.8 ## a agua
const BEYOND := 70.0 ## m de agua alem da quadra, ja dentro da nevoa
const HOLD := 33.0 ## m; dai em diante o mar empurra de volta
static var _meshes := {}
## A praia: um trecho da costa sul onde, em vez dos degraus, a cidade desce em areia.
const BEACH := 4 ## quadras
const SAND := 46.0 ## m da rua ate onde a areia vira fundo
static var _sand_shape: ConcavePolygonShape3D
static var _foam: ShaderMaterial


## A primeira quadra da praia; a semente escolhe onde.
static func beach() -> Vector2i:
	return Vector2i(3 + posmod(hash(Vector2i(Events.run_seed, 57)), Town.CITY.end.x - BEACH - 6), Town.CITY.end.y)


static func is_beach(c: Vector2i) -> bool:
	var b := beach()
	return c.y == b.y and c.x >= b.x and c.x < b.x + BEACH


## Altura da areia a `d` metros da rua. As dunas sao baixas e somem perto da agua.
static func sand(x: float, d: float) -> float:
	var y := lerpf(0.0, -1.05, smoothstep(1.0, 21.0, d)) if d < 21.0 else lerpf(-1.05, BED, smoothstep(21.0, SAND, d) * 0.6 + 0.4 * (d - 21.0) / (SAND - 21.0))
	var dune := smoothstep(2.0, 5.0, d) * smoothstep(17.0, 9.0, d)
	return y + dune * 0.07 * (sin(x * TAU * 3.0 / Town.S + d * 0.35) + 0.6 * sin(x * TAU * 8.0 / Town.S - d * 0.8))


## Este ponto esta na areia? Devolve a altura dela, ou INF.
static func ground(p: Vector3) -> float:
	var d := p.z - (Town.Z0 + Town.CITY.end.y * Town.S + Town.ROAD)
	if d < 0.0 or d > SAND or p.x < Town.X0:
		return INF
	var x := p.x - Town.X0
	return sand(fposmod(x, Town.S), d) if is_beach(Vector2i(floori(x / Town.S), Town.CITY.end.y)) else INF


## Quanto falta (ou passou) da ultima rua, em cada eixo, para fora.
static func out(p: Vector3) -> Vector3:
	var a := Vector2(Town.X0, Town.Z0 + Town.CITY.position.y * Town.S)
	var b := Vector2(Town.X0 + Town.CITY.end.x * Town.S + Town.ROAD, Town.Z0 + Town.CITY.end.y * Town.S + Town.ROAD)
	return Vector3(maxf(0.0, p.x - b.x), 0, p.z - b.y if p.z > b.y else minf(0.0, p.z - a.y))


## A corrente que devolve quem nadou demais, em m/s.
static func current(p: Vector3) -> Vector3:
	if p.x < Town.X0:
		return Vector3.ZERO
	var o := out(p)
	var push := Vector3.ZERO
	for i: int in [0, 2]:
		push[i] = -signf(o[i]) * clampf((absf(o[i]) - HOLD) * 0.3, 0.0, 2.4)
	return push


## Que lado e: "e", "s", "n", "se" ou "ne".
static func side(c: Vector2i) -> String:
	var s := "n" if c.y < Town.CITY.position.y else ("s" if c.y >= Town.CITY.end.y else "")
	return s + ("e" if c.x >= Town.CITY.end.x else "")


## As caixas de uma faixa entre `d0` e `d1`, no chao da quadra: [x0, z0, x1, z1].
static func band(how: String, d0: float, d1: float) -> Array:
	const R := Town.ROAD
	const L := Town.S
	match how:
		"e": return [[R + d0, 0.0, R + d1, L]]
		"s": return [[0.0, R + d0, L, R + d1]]
		"n": return [[0.0, L - d1, L, L - d0]]
		"se": return [[R + d0, 0.0, R + d1, R + d1], [0.0, R + d0, R + d0, R + d1]]
	return [[R + d0, L - d1, R + d1, L], [0.0, L - d1, R + d0, L - d0]]


static func build(town: Town, c: Vector2i, cell: Dictionary) -> void:
	var how := side(c)
	var root: Node3D = cell.root
	var rng: RandomNumberGenerator = cell.rng
	if is_beach(c):
		_build_beach(town, c, cell, rng)
		return
	if not _meshes.has(how) or (_meshes[how] as Array).is_empty():
		_meshes[how] = _make(how, town.kit.mats)
	for m: Mesh in _meshes[how]:
		town._mesh(root, m, Vector3.ZERO, 0.0)
	# o que segura os pes: rua e passeio, uma rampa por baixo dos degraus, e o fundo
	for q: Array in _streets(how) + band(how, 0.0, DECK):
		town._solid(root, Vector3(q[0], BED - 0.5, q[1]), Vector3(q[2], 0, q[3]), Usable.WORLD)
	for q: Array in band(how, FOOT - 0.4, 64.0 + BEYOND):
		town._solid(root, Vector3(q[0], BED - 0.6, q[1]), Vector3(q[2], BED, q[3]), Usable.WORLD)
	var ramp := StaticBody3D.new()
	ramp.name = "Solid"
	ramp.collision_layer = Usable.WORLD
	var k := CollisionShape3D.new()
	var slope := ConcavePolygonShape3D.new()
	slope.backface_collision = true
	slope.set_faces(_slope(how))
	k.shape = slope
	ramp.add_child(k)
	root.add_child(ramp)
	for q: Array in band(how, DECK, 51.0 + BEYOND):
		var w := Water.new(Vector3(q[2] - q[0], LEVEL - BED, q[3] - q[1]))
		w.open_sea = true
		root.add_child(w)
		w.position = Vector3((q[0] + q[2]) / 2.0, LEVEL, (q[1] + q[3]) / 2.0)
	if c.x == 0: # o quebra-mar, onde a cidade encosta no beco
		var z: float = Town.ROAD if how == "s" else Town.S
		var far := (1.0 if how == "s" else -1.0) * (51.0 + BEYOND)
		var wall := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.6, 9.0, absf(far) + 30.0)
		b.material = town.kit.mats.concrete
		wall.mesh = b
		wall.position = Vector3(-0.8, 0.2, z + far / 2.0)
		root.add_child(wall)
		town._solid(root, wall.position - b.size / 2.0, wall.position + b.size / 2.0)
	if how in ["e", "s", "n"]:
		_furnish(town, c, cell, how, rng)


## Bancos virados para o mar, postes, e gente parada olhando. O erro: cadeiras postas dentro da agua, viradas para o fundo.
static func _furnish(town: Town, c: Vector2i, cell: Dictionary, how: String, rng: RandomNumberGenerator) -> void:
	# +z = para o mar, x ao longo, a partir da ultima rua
	var at: Transform3D = {
		"e": Transform3D(Basis(Vector3.UP, PI / 2), Vector3(Town.ROAD, 0, Town.S)),
		"s": Transform3D(Basis.IDENTITY, Vector3(0, 0, Town.ROAD)),
		"n": Transform3D(Basis(Vector3.UP, PI), Vector3(Town.S, 0, Town.S)),
	}[how]
	var on := town._part(cell, at)
	for x: float in [11.0, 33.0, 55.0]:
		var lamp := town._model(on, "street_lamp", Vector3(x, 0, 5.3), PI / 2, Vector3(0.15, 3.0, 0.15))
		lamp.name = "StreetLamp"
	for x: float in [6.0, 22.0, 44.0, 60.0]:
		town._bench(c, cell, on, Vector3(x, 0, 3.4), 0.0)
	for i in 5:
		town._spot(c, cell, on, "look", Vector3(9.0 + 11.5 * i + rng.randf_range(-3, 3), 0, 5.0), 0.0)
	if rng.randf() < 0.45:
		var x0 := rng.randf_range(12, 40)
		for i in 6:
			town._model(on, "chair", Vector3(x0 + 1.15 * i, -RISE * 10, DECK + RUN * 9.5), 0.0, Vector3(0.45, 0.9, 0.45))
	town.city.light_lamps(cell.root, town.city.hour == "noite")


## Areia ate o mar, guarda-sois de concreto, a torre, um trapiche. O erro: pegadas que entram na agua, e nenhuma que volte.
static func _build_beach(town: Town, c: Vector2i, cell: Dictionary, rng: RandomNumberGenerator) -> void:
	var root: Node3D = cell.root
	if not _meshes.has("beach") or (_meshes.beach as Array).is_empty():
		_meshes["beach"] = _make("s", town.kit.mats, true) + _make_sand(town.kit.mats)
	for m: Mesh in _meshes.beach:
		town._mesh(root, m, Vector3.ZERO, 0.0)
	town._solid(root, Vector3(0, -0.6, 0), Vector3(Town.S, 0, Town.ROAD), Usable.WORLD)
	town._solid(root, Vector3(0, BED - 0.6, Town.ROAD + SAND - 0.5), Vector3(Town.S, BED, 64.0 + BEYOND), Usable.WORLD)
	var bed := StaticBody3D.new()
	bed.name = "Sand"
	bed.collision_layer = Usable.WORLD
	var k := CollisionShape3D.new()
	k.shape = _sand_shape
	bed.add_child(k)
	root.add_child(bed)
	var w := Water.new(Vector3(Town.S, LEVEL - BED, 51.0 + BEYOND - 13.0))
	w.open_sea = true
	root.add_child(w)
	w.position = Vector3(Town.S / 2, LEVEL, (Town.ROAD + 13.0 + 66.0 + BEYOND) / 2)
	# a espuma vai e vem na beira
	var foam := MeshInstance3D.new()
	foam.name = "Foam"
	foam.mesh = _strip(12.0, 23.0)
	if _foam == null:
		_foam = ShaderMaterial.new()
		_foam.shader = load("res://shaders/foam.gdshader")
	foam.material_override = _foam
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(foam)
	var surf := AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = load("res://assets/audio/things/surf_0.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	surf.stream = s
	surf.bus = "Ambience"
	surf.unit_size = 12.0
	surf.max_distance = 90.0
	surf.volume_db = -4.0
	surf.position = Vector3(Town.S / 2, 0, Town.ROAD + 20.0)
	surf.autoplay = true
	root.add_child(surf)
	# a cidade continua dos dois lados em degraus: um muro separa
	var n := c.x - beach().x
	for x: float in ([0.0] if n == 0 else []) + ([Town.S] if n == BEACH - 1 else []):
		slab(town, root, "concrete", Vector3(x - 0.9, BED, Town.ROAD), Vector3(x + 0.9, 0.35, Town.ROAD + 30.0))
	var on := town._part(cell, Transform3D(Basis.IDENTITY, Vector3(0, 0, Town.ROAD)))
	for x: float in [16.5, 49.5]:
		town._model(on, "street_lamp", Vector3(x, 0, -0.7), PI / 2, Vector3(0.15, 3.0, 0.15)).name = "StreetLamp"
	for x: float in [7.0, 26.0, 58.0]:
		town._bench(c, cell, on, Vector3(x, 0, -1.6), 0.0)
	# guarda-sois: uma laje, um pilar, e cadeiras viradas para o mar
	for row in 2:
		for i in 6:
			var x := 7.5 + 10.2 * i + rng.randf_range(-0.8, 0.8)
			var d := 6.5 + 5.2 * row
			if (n == 1 and absf(x - 33.0) < 5.0) or (n == 2 and absf(x - 27.0) < 3.2) or (n == 2 and row == 1 and absf(x - 44.0) < 4.0) or rng.randf() < 0.2:
				continue
			var y := sand(x, d)
			slab(town, on, "concrete", Vector3(x - 0.11, y - 0.4, d - 0.11), Vector3(x + 0.11, y + 2.25, d + 0.11))
			slab(town, on, "band", Vector3(x - 1.35, y + 2.25, d - 1.35), Vector3(x + 1.35, y + 2.39, d + 1.35))
			for q: float in [-0.8, 0.8]:
				if rng.randf() < 0.75:
					town._seat(c, cell, on, Vector3(x + q, sand(x + q, d + 0.3), d + 0.3), rng.randf_range(-0.15, 0.15))
	for i in 5:
		var x := 5.0 + 13.5 * i + rng.randf_range(-3, 3)
		town._spot(c, cell, on, "look", Vector3(x, sand(x, 14.6), 14.6), 0.0)
	# toalhas estendidas, com a roupa ao lado
	for i in 3:
		var x := 9.0 + 19.0 * i + rng.randf_range(-3, 3)
		var d := rng.randf_range(9.0, 13.0)
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.8, 0.02, 1.7)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = [Color("7c8f92"), Color("a3aca6"), Color("596b6f")][i]
		mat.roughness = 1.0
		b.material = mat
		m.mesh = b
		on.add_child(m)
		m.position = Vector3(x, sand(x, d) + 0.035, d)
		m.rotation = Vector3(atan2(sand(x, d) - sand(x, d + 1.0), 1.0), rng.randf_range(-0.2, 0.2), 0)
		if i == 0:
			town._thing(c, cell, on, "folded_cloth", Vector3(x + 0.7, sand(x + 0.7, d), d - 0.4), 0.3)
	match n:
		0:
			town._newsstand(c, cell, on, Vector3(40.0, 0, -1.5))
		1: # o trapiche entra na agua; no fim dele, um banco e uma luz
			slab(town, on, "concrete", Vector3(31.2, -0.05, 1.0), Vector3(34.8, 0.12, 40.0))
			for z: float in [8.0, 16.0, 24.0, 32.0, 39.0]:
				slab(town, on, "band", Vector3(31.6, BED, z - 0.3), Vector3(34.4, -0.05, z + 0.3))
			town._model(on, "public_bench", Vector3(33.0, 0.12, 38.6), 0.0, Vector3(1.5, 0.46, 0.42))
			town._model(on, "street_lamp", Vector3(34.4, 0.12, 36.6), 0.0, Vector3(0.15, 3.0, 0.15)).name = "StreetLamp"
		2:
			_tower(town, on, Vector3(44.0, sand(44.0, 12.0), 12.0))
			town._thing(c, cell, on, "ball", Vector3(20.0, sand(20.0, 9.0), 9.0))
			_footprints(on, 27.0)
	var gulls := []
	var o := root.global_position + Vector3(0, 0, Town.ROAD)
	for i in 5:
		Animal.put(root, "gull", Rect2(o.x + 3, o.z + 2, 60, 15), rng.randi(), gulls)
	if n % 2 == 0:
		Animal.put(root, "dog", Rect2(o.x + 4, o.z + 1, 58, 14), rng.randi())
	town.city.light_lamps(root, town.city.hour == "noite")


static func slab(town: Town, on: Node3D, mat: String, from: Vector3, to: Vector3, solid := true) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = to - from
	b.material = town.kit.mats[mat]
	m.mesh = b
	m.position = (from + to) / 2
	on.add_child(m)
	if solid:
		town._solid(on, from, to, Usable.WORLD)


## O que segura os pes numa escada ou num plano inclinado, de `low` a `high`.
static func ramp(town: Town, on: Node3D, low: Vector3, high: Vector3, wide: float) -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	b.collision_layer = Usable.WORLD
	var k := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(wide, 0.2, low.distance_to(high))
	k.shape = s
	b.add_child(k)
	on.add_child(b)
	b.transform = Transform3D(Basis.looking_at(high - low), (low + high) / 2)
	b.position -= b.basis.y * 0.1


## A torre de quem olha o mar: escada, piso, um banco, um teto. Ninguem nela.
static func _tower(town: Town, on: Node3D, at: Vector3) -> void:
	for i in 8:
		slab(town, on, "band" if i % 2 else "concrete", at + Vector3(-0.55, -0.5, -4.0 + 0.36 * i), at + Vector3(0.55, 0.24 * (i + 1), -3.64 + 0.36 * i), false)
	ramp(town, on, at + Vector3(0, 0, -4.2), at + Vector3(0, 1.92, -1.12), 1.1)
	slab(town, on, "concrete", at + Vector3(-1.1, -0.6, -1.12), at + Vector3(1.1, 1.92, 1.1))
	for q: float in [-1.0, 1.0]:
		slab(town, on, "band", at + Vector3(q * 1.0 - 0.1, 1.92, -1.1), at + Vector3(q * 1.0 + 0.1, 4.3, 1.1))
	slab(town, on, "band", at + Vector3(-1.4, 4.3, -1.4), at + Vector3(1.4, 4.45, 1.5))
	slab(town, on, "concrete", at + Vector3(-0.9, 1.92, -0.5), at + Vector3(0.9, 2.36, -0.1))


static func _footprints(on: Node3D, x: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var d := 4.0
	var i := 0
	while d < 21.0:
		var side := 0.1 if i % 2 else -0.1
		var cx := x + side + 0.5 * sin(d * 0.21)
		for part: Array in [[0.0, 0.05, 0.075], [0.13, 0.055, 0.06]]: # calcanhar e a frente do pe
			for k in 7:
				var a := TAU * k / 7.0
				var b := TAU * (k + 1) / 7.0
				for q: Vector2 in [Vector2.ZERO, Vector2(cos(a), sin(a)), Vector2(cos(b), sin(b))]:
					var px := cx + q.x * float(part[1])
					var pd := d + float(part[0]) + q.y * float(part[2])
					st.add_vertex(Vector3(px, sand(px, pd) + 0.012, pd))
		d += 0.62
		i += 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5b6764")
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	var m := MeshInstance3D.new()
	m.name = "Footprints"
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)


## A areia em quatro malhas (as luzes por malha sao poucas), e a colisao dela.
static func _make_sand(mats: Dictionary) -> Array:
	var out_ := []
	var all := PackedVector3Array()
	var nx := 44
	var nz := 46
	for part in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(part * nx / 4, (part + 1) * nx / 4):
			for j in nz:
				var v: Array[Vector3] = []
				var ns: Array[Vector3] = []
				for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var x := Town.S * q.x / nx
					var d := SAND * q.y / nz
					v.append(Vector3(x, sand(x, d), Town.ROAD + d))
					ns.append(Vector3(sand(x - 0.3, d) - sand(x + 0.3, d), 0.6, sand(x, d - 0.3) - sand(x, d + 0.3)).normalized())
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(ns[k])
					st.add_vertex(v[k])
					all.append(v[k])
		st.set_material(mats.sand)
		out_.append(st.commit())
	var m := Massing.new()
	m.box("sand", Vector3(0, BED - 0.2, Town.ROAD + SAND - 0.2), Vector3(Town.S, BED, 66.0 + BEYOND))
	out_.append(m.commit(mats))
	_sand_shape = ConcavePolygonShape3D.new()
	_sand_shape.backface_collision = true
	_sand_shape.set_faces(all)
	return out_


## Uma faixa rente a areia, de `a` a `b` metros; UV.y guarda os metros.
static func _strip(a: float, b: float) -> ArrayMesh:
	if _meshes.has("strip"):
		return _meshes.strip[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 44:
		for j in int(b - a):
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var x := Town.S * q.x / 44.0
				var d := a + q.y
				st.set_uv(Vector2(x, d))
				st.add_vertex(Vector3(x, maxf(sand(x, d) + 0.02, LEVEL + 0.03), Town.ROAD + d))
	_meshes["strip"] = [st.commit()]
	return _meshes.strip[0]


static func _streets(how: String) -> Array:
	match how:
		"e": return [[0.0, 0.0, Town.ROAD, Town.S]]
		"s": return [[0.0, 0.0, Town.S, Town.ROAD]]
		"se": return [[0.0, 0.0, Town.ROAD, Town.ROAD]]
	return []


## A rampa sob os degraus, em triangulos.
static func _slope(how: String) -> PackedVector3Array:
	var out_ := PackedVector3Array()
	const R := Town.ROAD
	const L := Town.S
	const A := DECK - RUN
	const B := FOOT
	var quads: Array = []
	match how:
		"e": quads = [[Vector2(R + A, 0), Vector2(R + A, L), Vector2(R + B, L), Vector2(R + B, 0)]]
		"s": quads = [[Vector2(0, R + A), Vector2(L, R + A), Vector2(L, R + B), Vector2(0, R + B)]]
		"n": quads = [[Vector2(0, L - A), Vector2(L, L - A), Vector2(L, L - B), Vector2(0, L - B)]]
		"se": quads = [[Vector2(R + A, 0), Vector2(R + A, R + A), Vector2(R + B, R + B), Vector2(R + B, 0)], [Vector2(0, R + A), Vector2(R + A, R + A), Vector2(R + B, R + B), Vector2(0, R + B)]]
		"ne": quads = [[Vector2(R + A, L), Vector2(R + A, L - A), Vector2(R + B, L - B), Vector2(R + B, L)], [Vector2(0, L - A), Vector2(R + A, L - A), Vector2(R + B, L - B), Vector2(0, L - B)]]
	for q: Array in quads:
		var v: Array[Vector3] = []
		for i in 4:
			v.append(Vector3(q[i].x, 0.0 if i < 2 else BED, q[i].y))
		out_.append_array(PackedVector3Array([v[0], v[1], v[2], v[0], v[2], v[3]]))
	return out_


static func _make(how: String, mats: Dictionary, only_street := false) -> Array:
	var out_ := []
	# a rua, em pedacos, para caberem as luzes dos postes
	for part in 4:
		var m := Massing.new()
		var a := part * Town.S / 4.0
		var b := a + Town.S / 4.0
		var lay := func(mat: String, u0: float, v0: float, u1: float, v1: float, y: float) -> void:
			# u: atraves da rua; v: ao longo
			var p := maxf(v0, a)
			var q := minf(v1, b)
			if q - p < 0.01:
				return
			if how == "s":
				m.box(mat, Vector3(p, -0.1, u0), Vector3(q, y, u1))
			else:
				m.box(mat, Vector3(u0, -0.1, p), Vector3(u1, y, q))
		var long: float = {"e": Town.S, "s": Town.S, "se": Town.ROAD}.get(how, 0.0)
		if long > 0.0:
			lay.call("asphalt", 2.5, 0.0, 12.5, long, 0.0)
			lay.call("asphalt", 0.0, 2.5, 2.5, 12.5, 0.0)
			lay.call("ground", 0.0, 0.0, 2.5, 2.5, 0.0)
			lay.call("ground", 0.0, 12.5, 2.5, long, 0.0)
			lay.call("ground", 12.5, 0.0, 15.0, long, 0.0)
			for u: float in [2.4, 12.5]:
				lay.call("inlay", u, 12.5 if u < 3.0 else 0.0, u + 0.1, long, 0.012)
			var t := 19.0
			while t < 61.0 and long > 20.0:
				lay.call("band", 7.43, t, 7.57, t + 2.0, 0.005)
				t += 4.4
			if long > 20.0:
				for e in Town.ENDS:
					for k in 9:
						lay.call("band", 2.9 + 1.06 * k, e - 1.2, 3.45 + 1.06 * k, e + 1.2, 0.005)
		if part == 0 and not only_street:
			for q: Array in band(how, 0.0, DECK):
				m.box("concrete", Vector3(q[0], -0.5, q[1]), Vector3(q[2], 0.004, q[3]))
			for q: Array in band(how, DECK - 0.35, DECK):
				m.box("band", Vector3(q[0], -0.4, q[1]), Vector3(q[2], 0.012, q[3]))
			for i in COUNT:
				for q: Array in band(how, DECK + RUN * i, DECK + RUN * (i + 1)):
					m.box("concrete" if i % 2 else "band", Vector3(q[0], -RISE * (i + 1) - 0.4, q[1]), Vector3(q[2], -RISE * (i + 1), q[3]))
			for q: Array in band(how, FOOT, 51.0 + BEYOND):
				m.box("inlay", Vector3(q[0], BED - 0.2, q[1]), Vector3(q[2], BED, q[3]))
		if not m._tools.is_empty():
			out_.append(m.commit(mats))
	return out_
