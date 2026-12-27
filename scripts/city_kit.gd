class_name CityKit
extends RefCounted
## As pecas da cidade que nasce andando: materiais, predios, casas fechadas e pedacos de chao. As malhas sao feitas uma vez
## por partida, a partir da semente, e repetidas; os quarteiroes (town.gd) so as arrumam.

const FLOOR := 3.1
const GROUND := 2.75
const DEEP := 10.0
const WIDTHS: Array[float] = [10.0, 12.0, 14.0, 16.0]
const TILE := 16.5
## O que nao esta em things.gd, por ja existir nas casas do beco.
const OLD := {
	"apple": ["maçã", ["edible"], {}], "bread": ["pão", ["edible"], {}], "cup": ["xícara", ["holds_liquid"], {}], "ball": ["bola", ["bounces"], {}],
	"book": ["livro", ["readable"], {}], "bottle": ["garrafa", ["holds_liquid"], {}], "umbrella": ["guarda-chuva", ["long"], {}],
	"folded_cloth": ["roupa dobrada", ["cleans"], {}],
}
var mats := {}
var buildings := {} ## "largura:variante" -> malha
var uppers := {} ## igual, sem o terreo
var cottages: Array[ArrayMesh] = []
var roofs: Array[ArrayMesh] = []
var _rng := RandomNumberGenerator.new()


func _init(seed_: int) -> void:
	_rng.seed = seed_ + 77
	_mat("wall", "plaster", "93a09f", 0.5)
	_mat("concrete", "concrete", "82908e", 0.333)
	_mat("ground", "concrete", "6f7d7b", 0.5)
	_mat("asphalt", "concrete", "4d5b5b", 0.4)
	_mat("lawn", "plaster", "51655a", 0.6)
	_mat("hedge", "plaster", "3f5548", 1.6)
	_mat("sand", "plaster", "98a29b", 0.7)
	_mat("band", "concrete", "93a19f", 0.333)
	_mat("inlay", "", "4b5958", 1)
	_mat("pane", "", "1a2526", 1, 0.3)
	_mat("pane_lit", "", "6d7f80", 1)
	mats.pane_lit.emission_enabled = true
	mats.pane_lit.emission = Color("5f7374")
	mats.pane_lit.set_meta("day", mats.pane_lit.emission)
	for g: Array in [["giant", "7d8b89"], ["giant_light", "8d9b99"], ["giant_dark", "3d4a49"]]:
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/giant.gdshader")
		s.set_shader_parameter("color", Color(g[1]))
		s.set_shader_parameter("tex", load("res://assets/textures/concrete.png"))
		mats[g[0]] = s


func _mat(n: String, tex: String, color: String, uv: float, rough := 0.9) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	if tex != "":
		m.albedo_texture = load("res://assets/textures/%s.png" % tex)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * uv
		m.uv1_triplanar_sharpness = 8.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = rough
	m.resource_name = n
	m.set_meta("dry", [m.albedo_color, rough])
	mats[n] = m


## Predio pronto para a largura pedida; `v` escolhe entre os desenhos desta partida.
func building(w: float, v: int, ground := true) -> Array:
	var pool := buildings if ground else uppers
	var key := "%d:%d" % [int(w), v % 3]
	if not pool.has(key):
		var r := RandomNumberGenerator.new()
		r.seed = _rng.seed + hash(key)
		var floors := r.randi_range(2, 5) if ground else 4
		pool[key] = [_building(w, floors, r.randi() % 4, ground, r), GROUND + floors * FLOOR]
	return pool[key]


## Frente em z = 0, centrado em x. Quatro jeitos de fachada: faixas, grade, varandas, cego.
func _building(w: float, floors: int, style: int, ground: bool, r: RandomNumberGenerator) -> ArrayMesh:
	var m := Massing.new()
	var top := GROUND + floors * FLOOR
	var h := w / 2.0
	var n := int(w / 2.7)
	var pitch := (w - 1.0) / n
	m.box("concrete", Vector3(-h, 0.0 if ground else GROUND, -DEEP), Vector3(h, top, -0.25))
	for f in floors:
		var y := GROUND + f * FLOOR
		for i in n:
			var x := -h + 0.5 + pitch * (i + 0.5)
			var lit := r.randf() < 0.16
			match style:
				0: m.window(x, pitch - 0.5, y + 1.0, y + FLOOR - 0.35, -0.25, lit)
				1: m.window(x, pitch * 0.6, y + 0.85, y + FLOOR - 0.45, -0.25, lit)
				2: m.window(x, pitch * 0.7, y + 0.1, y + FLOOR - 0.6, -0.25, lit)
				3:
					if (i + f) % 2 == 0:
						m.window(x, 0.55, y + 0.5, y + FLOOR - 0.5, 0.0, lit)
		match style:
			0:
				m.box("band", Vector3(-h - 0.12, y - 0.15, -DEEP - 0.05), Vector3(h + 0.12, y + 1.0, 0.4))
				for i in n + 1:
					var x := -h + 0.5 + pitch * i
					m.box("concrete", Vector3(maxf(-h, x - 0.3), y + 1.0, -0.3), Vector3(minf(h, x + 0.3), y + FLOOR - 0.15, 0.05))
			1:
				m.box("concrete", Vector3(-h, y - 0.45, -0.3), Vector3(h, y + 0.85, 0.0))
				for i in n + 1:
					var x := -h + 0.5 + pitch * i
					m.box("band", Vector3(maxf(-h, x - pitch * 0.2), y - 0.45, -0.3), Vector3(minf(h, x + pitch * 0.2), y + FLOOR - 0.45, 0.12))
			2:
				m.box("band", Vector3(-h, y - 0.14, -0.3), Vector3(h, y + 0.04, 1.1))
				m.box("band", Vector3(-h, y + 0.04, 1.0), Vector3(h, y + 0.95, 1.1))
				for q: float in [-h, h - 0.14]:
					m.box("concrete", Vector3(q, y + 0.04, -0.3), Vector3(q + 0.14, y + FLOOR - 0.14, 1.05))
			3:
				m.box("concrete", Vector3(-h, y, -0.3), Vector3(h, y + FLOOR, 0.0))
				m.box("inlay", Vector3(-h, y - 0.05, -0.3), Vector3(h, y + 0.03, 0.02))
		# as empenas tambem tem janela: a esquina se ve de lado
		for q: float in [-1.0, 1.0]:
			for k in 3:
				var z := -2.4 - 2.6 * k
				m.box("pane_lit" if r.randf() < 0.1 else "pane", Vector3(q * (h - 0.05), y + 1.1, z - 0.55), Vector3(q * (h + 0.02), y + 2.3, z + 0.55))
	m.box("band", Vector3(-h - 0.05, top - 0.15, -DEEP), Vector3(h + 0.05, top + r.randf_range(0.5, 1.1), 0.15))
	if r.randf() < 0.5:
		m.box("concrete", Vector3(-h * 0.5, top, -DEEP + 1.5), Vector3(h * 0.3, top + 2.4, -4.0))
	if ground:
		m.box("inlay", Vector3(-h, 0, -0.3), Vector3(h, 0.3, 0.05))
		var side := (h - 1.3) / 2.0 + 1.3
		for q: float in [-1.0, 1.0]:
			var ww := h - 2.3
			m.window(q * side, ww, 1.0, 2.35, -0.25, r.randf() < 0.3)
			m.box("concrete", Vector3(q * side - ww / 2, 0.3, -0.3), Vector3(q * side + ww / 2, 1.0, -0.06))
			m.box("concrete", Vector3(q * (side - ww / 2) - 0.3, 0.3, -0.3), Vector3(q * (side - ww / 2) + 0.3, 2.6, 0.05))
			m.box("concrete", Vector3(q * (side + ww / 2) - 0.3, 0.3, -0.3), Vector3(q * (side + ww / 2) + 0.3, 2.6, 0.05))
		m.box("concrete", Vector3(-h, 2.3, -0.3), Vector3(h, GROUND, 0.0))
		_door(m)
	return m.commit(mats)


func _door(m: Massing, x := 0.0) -> void:
	m.box("band", Vector3(x - 0.98, 0.0, -0.3), Vector3(x, 2.3, -0.16))
	m.box("pane", Vector3(x + 0.05, 0.0, -0.3), Vector3(x + 0.98, 2.3, -0.2))
	m.box("inlay", Vector3(x - 0.16, 0.98, -0.16), Vector3(x - 0.1, 1.12, -0.09))


## Casas fechadas de 7 m e os telhados que as casas abertas recebem por cima.
func cottage(v: int) -> ArrayMesh:
	if cottages.is_empty():
		for i in 5:
			cottages.append(_cottage(i))
	return cottages[v % cottages.size()]


func _cottage(i: int) -> ArrayMesh:
	var m := Massing.new()
	var two := i % 2 == 1
	var top := GROUND + (FLOOR if two else 0.0)
	m.box("wall" if i % 3 else "concrete", Vector3(-3.5, 0, -7), Vector3(3.5, top, -0.12))
	m.box("inlay", Vector3(-3.5, 0, -0.2), Vector3(3.5, 0.3, -0.07))
	var x := -1.9 if i % 2 else 1.9
	m.window(-x * 0.8, 2.2, 0.9, 2.2, -0.12, i == 2)
	m.box("band", Vector3(x - 0.5, 0, -0.2), Vector3(x + 0.5, 2.1, -0.06))
	m.box("inlay", Vector3(x + 0.3, 0.98, -0.06), Vector3(x + 0.36, 1.12, 0.0))
	if two:
		for q: float in [-1.8, 1.8]:
			m.window(q, 1.5, GROUND + 0.8, top - 0.6, -0.12, i == 3)
		m.box("band", Vector3(-3.6, GROUND - 0.1, -7), Vector3(3.6, GROUND + 0.1, 0.05))
	_roof(m, top, i % 3)
	return m.commit(mats)


func _roof(m: Massing, y: float, kind: int) -> void:
	match kind:
		0: m.box("band", Vector3(-3.8, y, -7.3), Vector3(3.8, y + 0.28, 0.6))
		1: m.prism("band", -3.7, 3.7, PackedVector2Array([Vector2(0.5, y), Vector2(0.5, y + 0.14), Vector2(-3.5, y + 1.7), Vector2(-7.4, y + 0.14), Vector2(-7.4, y)]))
		2: m.prism("concrete", -3.7, 3.7, PackedVector2Array([Vector2(0.5, y), Vector2(0.5, y + 1.3), Vector2(-7.3, y + 0.2), Vector2(-7.3, y)]))


func roof(v: int) -> ArrayMesh:
	if roofs.is_empty():
		for i in 3:
			var m := Massing.new()
			_roof(m, 2.74, i)
			roofs.append(m.commit(mats))
	return roofs[v % 3]


## Um objeto novo em folha, dos de things.gd ou dos antigos.
static func thing(id: String) -> Usable:
	return Things.build(id, OLD[id]) if OLD.has(id) else Things.make(id)
