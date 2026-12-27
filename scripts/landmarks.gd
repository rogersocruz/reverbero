class_name Landmarks
extends RefCounted
## Os locais da cidade: predios publicos de concreto, uma piscina, um parque, uma estatua enorme, e uma agua para nadar (lago, canal ou banhos). A cidade e dividida em
## regioes de 5 x 5 quadras; cada regiao tem um de cada, em quadras que a semente sorteia. O resto e rua e predio.
## `tall`: ve-se de longe, atraves da nevoa (town.gd o monta antes da quadra). `cover`: caixas onde nao chove dentro.

const REGION := 5
const KINDS := {
	"estatua": {"title": "Estátua", "tall": true, "tag": "monumento"},
	"caixa": {"title": "Caixa-d'água", "tall": true, "tag": "local"},
	"relogio": {"title": "Relógio", "tall": true, "tag": "monumento"},
	"biblioteca": {"title": "Biblioteca", "tag": "local"},
	"auditorio": {"title": "Auditório", "tag": "local"},
	"estacionamento": {"title": "Estacionamento", "tag": "local"},
	"estacao": {"title": "Estação", "tag": "local"},
	"piscina": {"title": "Piscina", "tag": "local"},
	"parque": {"title": "Parque", "tag": "local"},
	"lago": {"title": "Lago", "tag": "local"},
	"canal": {"title": "Canal", "tag": "local"},
	"banhos": {"title": "Banhos", "tag": "local"},
}
const WET := ["lago", "canal", "banhos"] ## destes, um por regiao
const STATUES := ["O Sentado", "Os Dois", "A Mão", "A Cabeça", "O Vão"]
const POOL := Rect2(27.5, 31.5, 26.0, 18.0) ## no chao da quadra
const POOL_DEEP := -2.3
## Buracos no chao da quadra, e neles: altura da agua e do fundo.
const HOLES := {"parque": Rect2(19.5, 21.5, 16.0, 12.0), "piscina": POOL, "lago": Rect2(20.5, 20.5, 40.0, 40.0), "canal": Rect2(33.0, 15.0, 15.0, 51.0), "banhos": Rect2(30.5, 27.5, 20.0, 28.0)}
const DEPTHS := {"parque": [-0.16, -0.75], "piscina": [-0.22, POOL_DEEP], "lago": [-0.45, -3.4], "canal": [-1.0, -3.6], "banhos": [-0.25, -2.5]}
const DECK := 3.2 ## altura de cada piso do estacionamento
const DECKS := 4
var _regions := {} ## Vector2i -> {quadra: local}
var _meshes := {}
var _mats: Dictionary


func _init(mats: Dictionary) -> void:
	_mats = mats


static func region_of(c: Vector2i) -> Vector2i:
	return Vector2i(floori(c.x / float(REGION)), floori((c.y + 2) / float(REGION)))


## O local desta quadra: {kind, title, tag, tall, cell, form, yaw}. Vazio: quadra comum. A do fim do beco e sempre a feira.
func at(c: Vector2i) -> Dictionary:
	if not Town.CITY.has_point(c):
		return {}
	return region(region_of(c)).get(c, {})


func region(r: Vector2i) -> Dictionary:
	if _regions.has(r):
		return _regions[r]
	var out := {}
	_regions[r] = out
	if not Town.CITY.has_point(Vector2i(r.x * REGION, r.y * REGION - 2)):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(r.x, r.y, Events.run_seed, 31))
	var free: Array[Vector2i] = []
	for x in REGION:
		for y in REGION:
			var c := Vector2i(r.x * REGION + x, r.y * REGION + y - 2)
			if c != Vector2i.ZERO:
				free.append(c)
	var wet: String = WET[posmod(hash(Vector3i(r.x, r.y, Events.run_seed)), WET.size())]
	for id: String in KINDS:
		if id in WET and id != wet:
			continue
		var c := free[rng.randi() % free.size()]
		free.erase(c)
		var e: Dictionary = (KINDS[id] as Dictionary).duplicate()
		e["kind"] = id
		e["cell"] = c
		e["yaw"] = PI / 2 * (rng.randi() % 4)
		if id == "estatua":
			e["form"] = posmod(rng.randi() % 2 + r.x * 2 + r.y * 3 + Events.run_seed, STATUES.size())
			e["title"] = STATUES[e.form]
		out[c] = e
	return out


## Todos os locais cujas quadras estao a ate `n` quadras de `c`.
func around(c: Vector2i, n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var a := region_of(c - Vector2i(n, n))
	var b := region_of(c + Vector2i(n, n))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for e: Dictionary in region(Vector2i(x, y)).values():
				var d: Vector2i = (e.cell as Vector2i) - c
				if maxi(absi(d.x), absi(d.y)) <= n:
					out.append(e)
	return out


## A malha do local, com o meio da quadra em (0, 0, 0).
func mesh(e: Dictionary) -> ArrayMesh:
	var key := "%s:%d" % [e.kind, e.get("form", 0)]
	if not _meshes.has(key):
		var m := Massing.new()
		match e.kind:
			"estatua": [_seated, _two, _hand, _head, _gap][e.form].call(m)
			"caixa": _water_tower(m)
			"relogio": _clock(m)
			"biblioteca": _library(m)
			"auditorio": _auditorium(m)
			"estacionamento": _parking(m)
			"estacao": _station(m)
			"piscina": _pool(m)
			"lago": _lake(m)
			"canal": _canal(m)
			"banhos": _baths(m)
		var mats := _mats
		if e.get("tall", false):
			mats = {"concrete": _mats.giant, "band": _mats.giant_light, "inlay": _mats.giant_dark, "pane": _mats.giant_dark}
		_meshes[key] = m.commit(mats)
	return _meshes[key]


## Onde o teto segura a chuva, no referencial do meio da quadra.
static func covers(kind: String) -> Array[AABB]:
	match kind:
		"biblioteca": return [AABB(Vector3(-20, 0, -20), Vector3(40, 22, 40))]
		"auditorio": return [AABB(Vector3(-19, 0, -17), Vector3(38, 14, 36))]
		"estacionamento": return [AABB(Vector3(-20, 0, -20), Vector3(40, DECK * DECKS - 0.3, 40)), AABB(Vector3(-20, 0, 20), Vector3(40, DECK * (DECKS - 1) - 0.3, 4))]
		"estacao": return [AABB(Vector3(-23, 0, -11), Vector3(46, 6.8, 22))]
		"banhos": return [AABB(Vector3(-16, 0, -20), Vector3(32, 9, 40))]
		"caixa": return [AABB(Vector3(-7, 0, -7), Vector3(14, 18, 14))]
	return []


# ---------- estatuas: gente feita de blocos, sem rosto

func _seated(m: Massing) -> void:
	_base(m, 7.5, 8.5)
	m.box("band", Vector3(-6.2, 2.0, -7.4), Vector3(6.2, 10.0, 0.2))
	for s: float in [-1.0, 1.0]:
		m.box("concrete", Vector3(s * 2.8 - 1.5, 2.0, 1.6), Vector3(s * 2.8 + 1.5, 3.4, 7.4))
		m.beam("concrete", Vector3(s * 2.8, 3.0, 4.4), Vector3(s * 2.7, 11.0, 4.0), Vector2(1.2, 1.3), Vector2(1.45, 1.5))
		m.beam("concrete", Vector3(s * 2.7, 11.3, 5.4), Vector3(s * 2.5, 11.8, -4.0), Vector2(1.5, 1.4), Vector2(1.9, 1.9))
		m.beam("concrete", Vector3(s * 5.0, 20.4, -2.6), Vector3(s * 5.2, 14.2, -0.6), Vector2(1.15, 1.25), Vector2(1.0, 1.05))
		m.beam("concrete", Vector3(s * 5.2, 14.4, -1.2), Vector3(s * 3.0, 13.4, 5.0), Vector2(1.0, 1.0), Vector2(0.85, 0.75))
		m.box("concrete", Vector3(s * 2.9 - 1.1, 12.6, 4.2), Vector3(s * 2.9 + 1.1, 13.5, 6.4))
	m.beam("concrete", Vector3(0, 10.4, -3.6), Vector3(0, 19.6, -2.8), Vector2(3.6, 2.4), Vector2(4.4, 2.2))
	m.beam("concrete", Vector3(-5.9, 20.2, -2.7), Vector3(5.9, 20.2, -2.7), Vector2(1.6, 1.3), Vector2(1.6, 1.3))
	m.beam("concrete", Vector3(0, 21.0, -2.4), Vector3(0, 23.6, -1.6), Vector2(1.1, 1.2), Vector2(1.0, 1.1))
	# a cabeca pende para a frente: olha quem passa
	m.beam("concrete", Vector3(0, 22.6, -1.2), Vector3(0, 27.4, 0.4), Vector2(1.7, 1.9), Vector2(1.9, 2.0), 8)


func _two(m: Massing) -> void:
	_base(m, 9.5, 5.5)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.5, 1.5]:
			m.box("concrete", Vector3(s * 6.4 - 1.6, 2.0, z - 1.0), Vector3(s * 6.4 + 1.6, 3.1, z + 1.0))
			m.beam("concrete", Vector3(s * 6.6, 2.8, z), Vector3(s * 5.4, 11.8, z * 0.9), Vector2(0.95, 1.0), Vector2(1.35, 1.2))
			m.beam("concrete", Vector3(s * 3.9, 18.6, z * 2.0), Vector3(s * 2.6, 13.4, z * 2.1), Vector2(0.9, 0.85), Vector2(0.75, 0.7))
			m.beam("concrete", Vector3(s * 2.8, 13.6, z * 2.1), Vector3(s * -1.4, 14.6, z * 2.0), Vector2(0.7, 0.7), Vector2(0.6, 0.6))
		m.beam("concrete", Vector3(s * 5.4, 11.0, 0), Vector3(s * 3.9, 19.6, 0), Vector2(1.5, 2.5), Vector2(1.5, 3.4))
		m.beam("concrete", Vector3(s * 3.7, 19.2, 0), Vector3(s * 3.0, 21.2, 0), Vector2(0.8, 0.9), Vector2(0.8, 0.9))
		m.beam("concrete", Vector3(s * 3.0, 20.6, 0), Vector3(s * 1.6, 24.6, 0), Vector2(1.45, 1.4), Vector2(1.6, 1.5), 8)


func _hand(m: Massing) -> void:
	m.box("band", Vector3(-8, 0, -6), Vector3(8, 0.5, 6))
	m.beam("concrete", Vector3(0, -0.5, 0), Vector3(0, 5.0, 0), Vector2(3.3, 1.9), Vector2(3.1, 1.7), 8)
	m.beam("concrete", Vector3(0, 4.6, 0), Vector3(0, 13.0, 0.4), Vector2(3.6, 1.6), Vector2(4.7, 1.4))
	for i in 4:
		var x := -3.6 + 2.4 * i
		var long: float = [3.6, 4.5, 4.9, 4.2][i]
		var spread := (i - 1.5) * 0.35
		var a := Vector3(x, 12.6, 0.4)
		var b := a + Vector3(spread, long, 0.5)
		var c := b + Vector3(spread * 0.6, long * 0.7, 1.5)
		var d := c + Vector3(spread * 0.3, long * 0.42, 1.7)
		m.beam("concrete", a, b, Vector2(1.08, 1.1), Vector2(1.0, 1.0))
		m.beam("concrete", b - Vector3(0, 0.3, 0.1), c, Vector2(0.98, 0.98), Vector2(0.9, 0.9))
		m.beam("concrete", c - Vector3(0, 0.25, 0.2), d, Vector2(0.88, 0.88), Vector2(0.72, 0.7))
	m.beam("concrete", Vector3(3.0, 6.0, 0.4), Vector3(6.8, 10.4, 1.8), Vector2(1.5, 1.4), Vector2(1.2, 1.15))
	m.beam("concrete", Vector3(6.6, 10.1, 1.7), Vector3(7.9, 14.2, 3.0), Vector2(1.15, 1.1), Vector2(0.85, 0.8))


func _head(m: Massing) -> void:
	# meio enterrada, um pouco tombada; tem nariz e testa, e nada onde seriam os olhos e a boca
	m.beam("concrete", Vector3(0.6, -2.0, -0.6), Vector3(0.2, 4.4, 0.0), Vector2(4.4, 5.0), Vector2(5.7, 6.4), 8)
	m.beam("concrete", Vector3(0.2, 4.4, 0.0), Vector3(-0.8, 10.6, -0.4), Vector2(5.7, 6.4), Vector2(5.9, 6.6), 8)
	m.beam("concrete", Vector3(-0.8, 10.6, -0.4), Vector3(-1.5, 14.6, -1.0), Vector2(5.9, 6.6), Vector2(3.4, 3.9), 8)
	m.beam("concrete", Vector3(-0.1, 4.6, 6.4), Vector3(-0.8, 9.6, 6.2), Vector2(1.15, 1.5), Vector2(0.7, 0.7))
	m.beam("concrete", Vector3(-5.0, 9.7, 5.2), Vector3(3.6, 9.9, 5.2), Vector2(0.75, 1.3), Vector2(0.75, 1.3))
	for s: float in [-1.0, 1.0]:
		m.beam("concrete", Vector3(s * 6.0 + 0.1, 4.8, -1.0), Vector3(s * 6.2 - 0.8, 8.8, -1.2), Vector2(0.5, 1.2), Vector2(0.6, 1.5))


func _gap(m: Massing) -> void:
	for s: float in [-1.0, 1.0]:
		m.beam("concrete", Vector3(s * 9.0, 0, 0), Vector3(s * 7.4, 23.0, 0), Vector2(2.4, 5.5), Vector2(2.0, 4.4))
	m.box("concrete", Vector3(-10.5, 22.6, -4.8), Vector3(10.5, 27.0, 4.8))
	# um cubo preso no alto, no meio do vao
	m.beam("band", Vector3(0, 22.8, 0), Vector3(0, 18.6, 0), Vector2(0.35, 0.35), Vector2(0.35, 0.35))
	m.box("inlay", Vector3(-2.6, 13.4, -2.6), Vector3(2.6, 18.6, 2.6))


func _base(m: Massing, x: float, z: float) -> void:
	m.box("band", Vector3(-x, 0, -z), Vector3(x, 0.45, z))
	m.box("band", Vector3(-x + 0.8, 0.45, -z + 0.8), Vector3(x - 0.8, 2.0, z - 0.8))


# ---------- predios publicos

func _water_tower(m: Massing) -> void:
	for a: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.beam("concrete", Vector3(a.x * 6.6, 0, a.y * 6.6), Vector3(a.x * 4.6, 19.0, a.y * 4.6), Vector2(0.95, 0.95), Vector2(1.2, 1.2))
	for y: float in [6.5, 13.0]:
		var r := lerpf(6.6, 4.6, y / 19.0)
		for s: float in [-1.0, 1.0]:
			m.box("band", Vector3(-r, y - 0.4, s * r - 0.4), Vector3(r, y + 0.4, s * r + 0.4))
			m.box("band", Vector3(s * r - 0.4, y - 0.4, -r), Vector3(s * r + 0.4, y + 0.4, r))
	m.beam("concrete", Vector3(0, 0, 0), Vector3(0, 19, 0), Vector2(1.3, 1.3), Vector2(1.3, 1.3), 8)
	m.beam("concrete", Vector3(0, 18.4, 0), Vector3(0, 22.0, 0), Vector2(6.0, 6.0), Vector2(9.2, 9.2), 8)
	m.beam("band", Vector3(0, 22.0, 0), Vector3(0, 28.0, 0), Vector2(9.2, 9.2), Vector2(9.2, 9.2), 8)
	m.beam("concrete", Vector3(0, 28.0, 0), Vector3(0, 29.4, 0), Vector2(9.2, 9.2), Vector2(5.0, 5.0), 8)


func _clock(m: Massing) -> void:
	_base(m, 5.5, 5.5)
	for a: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m.box("concrete", Vector3(a.x * 2.6 - 0.8, 2, a.y * 2.6 - 0.8), Vector3(a.x * 2.6 + 0.8, 24, a.y * 2.6 + 0.8))
	m.box("inlay", Vector3(-2.2, 2, -2.2), Vector3(2.2, 23, 2.2))
	for i in 5:
		m.box("band", Vector3(-3.5, 5.0 + 3.4 * i, -3.5), Vector3(3.5, 5.5 + 3.4 * i, 3.5))
	m.box("concrete", Vector3(-4.4, 21.5, -4.4), Vector3(4.4, 30.0, 4.4))
	# quatro mostradores sem numero
	for i in 4:
		var t := Basis(Vector3.UP, PI / 2 * i)
		m.beam("band", t * Vector3(0, 25.8, 4.3), t * Vector3(0, 25.8, 4.75), Vector2(3.2, 3.2), Vector2(3.2, 3.2), 8)
		m.beam("inlay", t * Vector3(0, 25.8, 4.85), t * Vector3(0, 28.2, 4.85), Vector2(0.16, 0.08), Vector2(0.1, 0.08))
		m.beam("inlay", t * Vector3(0, 25.8, 4.85), t * Vector3(1.5, 25.0, 4.85), Vector2(0.18, 0.08), Vector2(0.14, 0.08))


## Um predio de ponta-cabeca: cada andar sai mais que o de baixo. O terreo e aberto, entre pilares.
func _library(m: Massing) -> void:
	for x: float in [-10.5, -3.5, 3.5, 10.5]:
		for z: float in [-10.5, -3.5, 3.5, 10.5]:
			m.box("concrete", Vector3(x - 0.5, 0, z - 0.5), Vector3(x + 0.5, 4.6, z + 0.5))
	m.box("concrete", Vector3(-4.4, 0, -4.4), Vector3(4.4, 4.6, 4.4))
	m.box("pane", Vector3(-1.4, 0, 4.4), Vector3(1.4, 2.6, 4.46))
	for i in 5:
		var h := 12.0 + 2.0 * i
		var y := 4.6 + 3.4 * i
		m.box("pane_lit" if i == 2 else "pane", Vector3(-h + 0.9, y + 1.2, -h + 0.9), Vector3(h - 0.9, y + 3.0, h - 0.9))
		m.box("band", Vector3(-h, y, -h), Vector3(h, y + 1.3, h))
		m.box("concrete", Vector3(-h, y + 2.9, -h), Vector3(h, y + 3.4, h))
		var k := -h + 2.0
		while k < h - 0.5:
			for s: float in [-1.0, 1.0]:
				m.box("concrete", Vector3(k - 0.22, y + 1.3, s * (h - 0.5) - 0.4), Vector3(k + 0.22, y + 2.9, s * (h - 0.5) + 0.4))
				m.box("concrete", Vector3(s * (h - 0.5) - 0.4, y + 1.3, k - 0.22), Vector3(s * (h - 0.5) + 0.4, y + 2.9, k + 0.22))
			k += 2.6


func _auditorium(m: Massing) -> void:
	m.prism("concrete", -19, 19, PackedVector2Array([Vector2(-17, 0), Vector2(12, 0), Vector2(19, 9), Vector2(19, 11.5), Vector2(-19, 19), Vector2(-19, 15)]))
	for i in 9:
		var x := -18.0 + 4.5 * i
		m.beam("band", Vector3(x, 0, 13.0), Vector3(x, 9.2, 20.2), Vector2(0.45, 0.7), Vector2(0.45, 0.7))
		m.beam("band", Vector3(x, 0, -17.6), Vector3(x, 15.4, -19.6), Vector2(0.45, 0.6), Vector2(0.45, 0.6))
	for s: float in [-1.0, 1.0]:
		for k in 4:
			m.box("band", Vector3(s * 19 - 0.3, 0, -14.5 + 7.0 * k), Vector3(s * 19 + 0.3, 14.5 - 1.5 * k, -13.3 + 7.0 * k))
	m.box("pane", Vector3(-9, 0, 11), Vector3(9, 3.0, 12.6))
	m.box("concrete", Vector3(-10, 3.0, 11), Vector3(10, 3.6, 17.5))


## Pisos abertos; do lado +z, uma rampa por andar, uma em cima da outra. Sobe-se a pe ate o alto.
func _parking(m: Massing) -> void:
	const H := 20.0
	for x: float in [-19.2, -9.6, 0.0, 9.6, 19.2]:
		for z: float in [-19.2, -9.6, 0.0, 9.6, 19.2]:
			m.box("concrete", Vector3(x - 0.4, 0, z - 0.4), Vector3(x + 0.4, DECK * DECKS - 0.3, z + 0.4))
	for i in range(1, DECKS + 1):
		var y := DECK * i
		m.box("concrete", Vector3(-H, y - 0.35, -H), Vector3(H, y, H))
		m.box("band", Vector3(-H - 0.2, y - 0.5, -H - 0.2), Vector3(H + 0.2, y + 1.0, -H))
		for s: float in [-1.0, 1.0]:
			m.box("band", Vector3(s * H - (0.2 if s < 0 else 0.0), y - 0.5, -H), Vector3(s * H + (0.0 if s < 0 else 0.2), y + 1.0, H))
		# a frente fica aberta nas duas pontas, onde a rampa chega e sai
		var last := i == DECKS
		m.box("band", Vector3(-H if last else -15.0, y, H - 0.2), Vector3(12.0, y + 1.0, H))
		m.box("band", Vector3(17.0, y, H - 0.2), Vector3(H, y + 1.0, H))
		# patamares
		m.box("concrete", Vector3(11.0, y - 0.35, H), Vector3(17.2, y, H + 4))
		m.box("band", Vector3(11.0, y - 0.5, H + 4), Vector3(17.2, y + 1.0, H + 4.2))
		m.box("band", Vector3(17.0, y - 0.5, H), Vector3(17.2, y + 1.0, H + 4))
		if not last:
			m.box("concrete", Vector3(-19.0, y - 0.35, H), Vector3(-14.0, y, H + 4))
			m.box("band", Vector3(-19.2, y - 0.5, H + 4), Vector3(-14.0, y + 1.0, H + 4.2))
			m.box("band", Vector3(-19.2, y - 0.5, H), Vector3(-19.0, y + 1.0, H + 4))
	for i in DECKS:
		var a := Vector3(-14.0, DECK * i, 0)
		var b := Vector3(11.0, DECK * (i + 1), 0)
		var z0 := Vector3(0, 0, H)
		var z1 := Vector3(0, 0, H + 4)
		var t := Vector3(0, -0.3, 0)
		m.face("concrete", a + z0, b + z0, b + z1, a + z1, Vector3.UP)
		m.face("concrete", a + z0 + t, b + z0 + t, b + z1 + t, a + z1 + t, Vector3.DOWN)
		for z: Vector3 in [z0, z1]:
			var up := Vector3(0, 1.0, 0)
			m.face("band", a + z + t, b + z + t, b + z + up, a + z + up, Vector3.BACK)
			m.face("band", a + z + t, b + z + t, b + z + up, a + z + up, Vector3.FORWARD)


func _station(m: Massing) -> void:
	for s: float in [-1.0, 1.0]:
		m.box("band", Vector3(-23, -0.1, s * 6.0 - 2.6), Vector3(23, 0.16, s * 6.0 + 2.6))
		for i in 6:
			var x := -20.0 + 8.0 * i
			m.beam("concrete", Vector3(x, 0, s * 6.0), Vector3(x, 6.0, s * 8.2), Vector2(0.4, 0.55), Vector2(0.4, 0.9))
			m.beam("concrete", Vector3(x, 2.6, s * 6.6), Vector3(x, 6.0, s * 2.4), Vector2(0.4, 0.4), Vector2(0.4, 0.6))
	for z: float in [-1.1, -0.5, 0.5, 1.1]:
		m.box("inlay", Vector3(-25.4, 0, z - 0.05), Vector3(25.4, 0.03, z + 0.05))
	m.box("concrete", Vector3(-23, 5.9, -11), Vector3(23, 6.8, 11))
	m.box("band", Vector3(-23.3, 6.6, -11.3), Vector3(23.3, 7.6, 11.3))


## Um quadrado de agua com margens que descem dos quatro lados, e no meio uma laje onde cabe uma pessoa.
func _lake(m: Massing) -> void:
	var h := 20.0
	var b := 11.0
	var y: float = DEPTHS.lago[1]
	for i in 4:
		var t := Basis(Vector3.UP, PI / 2 * i)
		m.face("band", t * Vector3(-h, 0, h), t * Vector3(h, 0, h), t * Vector3(b, y, b), t * Vector3(-b, y, b), Vector3.UP)
	m.face("inlay", Vector3(-b, y, -b), Vector3(b, y, -b), Vector3(b, y, b), Vector3(-b, y, b), Vector3.UP)
	m.box("concrete", Vector3(-1.9, y, -1.9), Vector3(1.9, 0.2, 1.9))
	for s: float in [-1.0, 1.0]: # duas laminas de concreto que entram na agua
		m.box("concrete", Vector3(s * 15.0 - 0.4, y, -9.0), Vector3(s * 15.0 + 0.4, 5.5, 9.0))


## Corta a quadra de rua a rua: paredes a prumo, uma ponte, duas rampas para entrar, e nas pontas a boca escura de um tunel.
func _canal(m: Massing) -> void:
	var y: float = DEPTHS.canal[1]
	var x0 := -7.5
	var x1 := 7.5
	var e := 25.5
	m.face("inlay", Vector3(x0, y, -e), Vector3(x1, y, -e), Vector3(x1, y, e), Vector3(x0, y, e), Vector3.UP)
	for s: float in [-1.0, 1.0]:
		m.face("band", Vector3(s * 7.5, y, -e), Vector3(s * 7.5, y, e), Vector3(s * 7.5, 0, e), Vector3(s * 7.5, 0, -e), Vector3(-s, 0, 0))
		m.face("concrete", Vector3(x0, y, s * e), Vector3(x1, y, s * e), Vector3(x1, 0, s * e), Vector3(x0, 0, s * e), Vector3(0, 0, -s))
		m.box("pane", Vector3(-4.5, y, s * e - 0.06), Vector3(4.5, -0.45, s * e + 0.06))
		m.box("concrete", Vector3(x0, 0, s * e - 0.5), Vector3(x1, 1.0, s * e - 0.05))
		# muretas, abertas onde a rampa desce e onde a ponte cruza
		for q: Array in [[-e, -3.0], [3.0, e]]:
			var a: float = q[0]
			var b: float = q[1]
			if s < 0.0:
				a = maxf(a, -22.5) if a < -20.0 else a
				b = minf(b, 22.5) if b > 20.0 else b
			m.box("concrete", Vector3(s * 7.5 - 0.0 if s > 0.0 else -8.0, 0, a), Vector3(8.0 if s > 0.0 else -7.5, 0.9, b))
	# as rampas correm coladas na parede oeste, das pontas para o meio
	for s: float in [-1.0, 1.0]:
		var top := s * 24.8
		var low := s * 10.0
		m.face("concrete", Vector3(-7.5, 0, top), Vector3(-5.3, 0, top), Vector3(-5.3, y, low), Vector3(-7.5, y, low), Vector3.UP)
		m.face("band", Vector3(-5.3, 0, top), Vector3(-5.3, y, low), Vector3(-5.3, y, top), Vector3(-5.3, y, top), Vector3.RIGHT)
		m.face("band", Vector3(-7.5, 0, top), Vector3(-5.3, 0, top), Vector3(-5.3, y, top), Vector3(-7.5, y, top), Vector3(0, 0, s))
	m.box("concrete", Vector3(-7.5, -0.4, -1.6), Vector3(7.5, 0.0, 1.6))
	for s: float in [-1.0, 1.0]:
		m.box("band", Vector3(-7.5, -0.4, s * 1.6 - 0.15), Vector3(7.5, 0.95, s * 1.6 + 0.15))


## Um salao de concreto sobre a agua: pilares, teto com rasgos por onde entra a luz, e quatro entradas sem porta.
func _baths(m: Massing) -> void:
	var y: float = DEPTHS.banhos[1]
	var hx := 10.0
	var hz := 14.0
	# o tanque: rampa de um lado, fundo do outro
	var line := [Vector2(-hz, 0), Vector2(-hz + 5.0, -1.1), Vector2(-2.0, -1.1), Vector2(5.0, y), Vector2(hz, y)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		m.face("band", Vector3(-hx, a.y, a.x), Vector3(hx, a.y, a.x), Vector3(hx, b.y, b.x), Vector3(-hx, b.y, b.x), Vector3.UP)
		for s: float in [-1.0, 1.0]:
			m.face("inlay", Vector3(s * hx, a.y, a.x), Vector3(s * hx, b.y, b.x), Vector3(s * hx, 0, b.x), Vector3(s * hx, 0, a.x), Vector3(-s, 0, 0))
	m.face("inlay", Vector3(-hx, y, hz), Vector3(hx, y, hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz), Vector3.FORWARD)
	# paredes grossas, com a entrada no meio de cada uma
	for s: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			m.box("concrete", Vector3(minf(q * 2.0, q * 16.0), 0, s * 19.6 - 0.4), Vector3(maxf(q * 2.0, q * 16.0), 8.4, s * 19.6 + 0.4))
			m.box("concrete", Vector3(s * 15.6 - 0.4, 0, minf(q * 2.0, q * 19.2)), Vector3(s * 15.6 + 0.4, 8.4, maxf(q * 2.0, q * 19.2)))
		m.box("band", Vector3(-2.0, 2.8, s * 19.6 - 0.4), Vector3(2.0, 8.4, s * 19.6 + 0.4))
		m.box("band", Vector3(s * 15.6 - 0.4, 2.8, -2.0), Vector3(s * 15.6 + 0.4, 8.4, 2.0))
		for z: float in [-15.0, -7.5, 0.0, 7.5, 15.0]:
			m.box("concrete", Vector3(s * 11.2 - 0.45, 0, z - 0.45), Vector3(s * 11.2 + 0.45, 8.4, z + 0.45))
	# o teto em vigas: a luz desce em fatias
	for i in 9:
		var z := -20.0 + 5.0 * i
		m.box("concrete", Vector3(-16.4, 8.4, z - 1.9), Vector3(16.4, 9.6, z + 1.9))
	for s: float in [-1.0, 1.0]:
		m.box("band", Vector3(s * 11.2 - 0.6, 7.7, -20), Vector3(s * 11.2 + 0.6, 8.5, 20))


## O buraco da piscina, no referencial da quadra menos o meio: rampa, raso, rampa, fundo.
func _pool(m: Massing) -> void:
	var o := Vector3(POOL.position.x - 40.5, 0, POOL.position.y - 40.5)
	var z1 := POOL.size.y
	var line := [Vector2(0, 0), Vector2(5, -1.0), Vector2(11, -1.0), Vector2(16, POOL_DEEP), Vector2(POOL.size.x, POOL_DEEP)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		m.face("band", o + Vector3(a.x, a.y, 0), o + Vector3(b.x, b.y, 0), o + Vector3(b.x, b.y, z1), o + Vector3(a.x, a.y, z1), Vector3.UP)
		for z: float in [0.0, z1]:
			m.face("inlay" if i > 1 else "band", o + Vector3(a.x, a.y, z), o + Vector3(b.x, b.y, z), o + Vector3(b.x, 0, z), o + Vector3(a.x, 0, z), Vector3(0, 0, 1 if z == 0.0 else -1))
	var x := POOL.size.x
	m.face("inlay", o + Vector3(x, POOL_DEEP, 0), o + Vector3(x, POOL_DEEP, z1), o + Vector3(x, 0, z1), o + Vector3(x, 0, 0), Vector3.LEFT)
	# a torre de salto, e a arquibancada de concreto
	m.box("concrete", o + Vector3(x + 0.6, 0, z1 / 2 - 1.0), o + Vector3(x + 2.6, 5.0, z1 / 2 + 1.0))
	m.box("band", o + Vector3(x - 2.6, 5.0, z1 / 2 - 1.2), o + Vector3(x + 2.8, 5.4, z1 / 2 + 1.2))
	for k in 5:
		m.box("concrete", Vector3(-20, 0.45 * k, -13.5 - 1.1 * (k + 1)), Vector3(16, 0.45 * (k + 1), -13.5 - 1.1 * k))
