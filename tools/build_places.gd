extends Node
## Gera scenes/places/*.scn a partir das imagens de references/. Rodar de novo sobrescreve edicoes manuais.
## godot --headless --path . res://tools/build_places.tscn [-- nome nome...]
## Cada lugar tem UM erro, anotado como "erro:". Frente = -Z; a entrada fica perto de z = 0.

var mats := {}
var k: PlaceKit


func _ready() -> void:
	_materials()
	var only := OS.get_cmdline_user_args()
	for id: String in ["azulejos", "escritorio", "diretoria", "divisorias", "contencao", "capsulas", "socorro", "garagem", "mercado", "galeria", "apartamento",
			"arquivo", "nave", "rotunda", "patio", "vao", "labirinto", "cubos", "avenida", "estacionamento", "vila"]:
		if only.is_empty() or id in only:
			k = PlaceKit.new(id, mats)
			call("_" + id)
			k.save(id)
	get_tree().quit()


func _mat(n: String, tex: String, color: String, uv := 1.0, rough := 0.9) -> StandardMaterial3D:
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
	mats[n] = m
	return m


func _glow(n: String, color: String, energy: float) -> void:
	var m := _mat(n, "", color)
	m.emission_enabled = true
	m.emission = Color(color)
	m.emission_energy_multiplier = energy


func _materials() -> void:
	_mat("concrete", "concrete", "87949a", 0.25)
	_mat("dark", "concrete", "4a5759", 0.25)
	_mat("deep", "concrete", "3d4a49", 0.25)
	_mat("pale", "concrete", "b4bebd", 0.25)
	_mat("white", "", "bcc7c8")
	_mat("panel", "panel", "b3bfc1", 0.5)
	_mat("ceiling", "panel", "8e9b9d", 0.8)
	_mat("tile", "grid", "c3cfd1", 2.0, 0.4)
	_mat("floor_tile", "grid", "93a0a0", 1.6, 0.6)
	_mat("carpet", "detail_cloth", "5b696b", 0.7)
	_mat("desk", "", "a7b2b3")
	_mat("wood", "detail_wood", "57504a", 0.8)
	_mat("metal", "", "75838a", 1.0, 0.45)
	_mat("black", "", "1d2727", 1.0, 0.5)
	_mat("pane", "", "24312f", 1.0, 0.25)
	_mat("line", "", "a9b4b2")
	_mat("leaf", "", "44584d")
	_mat("bark", "", "4d4c46")
	_mat("grass", "detail_cloth", "44554b", 0.5)
	_mat("brick", "concrete", "6d6a64", 0.6)
	_mat("ochre", "plaster", "b08a55", 0.6)
	_mat("ochre_floor", "detail_cloth", "8c6d45", 0.8)
	_mat("amber", "", "d18f4a")
	_mat("amber_dim", "plaster", "a9713f", 0.4)
	_mat("pack_a", "", "8fa0a1")
	_mat("pack_b", "", "6d8084")
	_mat("pack_c", "", "b7c0bf")
	_mat("box", "", "85807a")
	_glow("light", "dbe6e6", 1.3)
	_glow("sky", "a9bcbf", 0.75)
	_glow("haze", "7f9597", 0.55)
	_glow("lamp", "d18f4a", 1.3)
	_glow("lit", "c98a48", 0.65)
	for g: Array in [["glass", "8fb0b2", 0.16], ["wet", "3a4a4c", 0.78], ["wet_tile", "b5c3c5", 0.8]]:
		var m := _mat(g[0], "grid" if g[0] == "wet_tile" else "", g[1], 2.0, 0.15)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = g[2]
	(mats.glass as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED


# ---------- atalhos

func _air(color: String, from: float, to: float, ambient: String, energy: float) -> void:
	k.root.air = Color(color)
	k.root.fog_begin = from
	k.root.fog_end = to
	k.root.ambient = Color(ambient)
	k.root.ambient_energy = energy


func _start(x: float, z: float, yaw := 0.0, y := 0.0) -> void:
	k.root.spawn = Vector3(x, y, z)
	k.root.spawn_yaw = yaw


## Sala fechada: chao, forro e quatro paredes por dentro.
func _room(x0: float, z0: float, x1: float, z1: float, h: float, wall: String, ground: String, roof: String, skip := "") -> void:
	k.box(ground, x0, -0.2, z0, x1, 0, z1)
	k.box(roof, x0, h, z0, x1, h + 0.2, z1)
	if not "w" in skip:
		k.box(wall, x0 - 0.2, 0, z0, x0, h, z1)
	if not "e" in skip:
		k.box(wall, x1, 0, z0, x1 + 0.2, h, z1)
	if not "n" in skip:
		k.box(wall, x0, 0, z0 - 0.2, x1, h, z0)
	if not "s" in skip:
		k.box(wall, x0, 0, z1, x1, h, z1 + 0.2)


## Parede ao longo de X com uma porta aberta de `a` a `b`.
func _door_wall(mat: String, x0: float, x1: float, z: float, h: float, a: float, b: float, top := 2.2, thick := 0.2) -> void:
	k.box(mat, x0, 0, z, a, h, z + thick)
	k.box(mat, b, 0, z, x1, h, z + thick)
	k.box(mat, a, top, z, b, h, z + thick)


## Folha de porta sem fechadura: so uma chapa e um puxador.
func _door(x: float, z: float, w := 0.95, h := 2.1, mat := "metal") -> void:
	k.box(mat, x - w / 2, 0, z, x + w / 2, h, z + 0.06)
	k.box("black", x + w / 2 - 0.14, 1.0, z + 0.06, x + w / 2 - 0.1, 1.2, z + 0.1, false)


func _tube(x0: float, y: float, z0: float, x1: float, z1: float) -> void:
	k.box("light", x0, y - 0.05, z0, x1, y, z1, false)


func _screen(x: float, y: float, z: float) -> void:
	k.box("black", x - 0.24, y + 0.1, z - 0.02, x + 0.24, y + 0.44, z + 0.02, false)
	k.box("black", x - 0.04, y, z - 0.03, x + 0.04, y + 0.12, z + 0.03, false)


## Cadeira de escritorio, sentando para +Z.
func _swivel(x: float, z: float, yaw := 0.0) -> void:
	var keep := k.xf
	k.xf = keep * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, 0, z))
	k.box("black", -0.24, 0.42, -0.22, 0.24, 0.5, 0.24)
	k.box("black", -0.22, 0.56, -0.28, 0.22, 1.08, -0.22, false)
	k.box("metal", -0.03, 0.06, -0.03, 0.03, 0.42, 0.03, false)
	k.box("black", -0.27, 0.03, -0.03, 0.27, 0.07, 0.03, false)
	k.box("black", -0.03, 0.03, -0.27, 0.03, 0.07, 0.27, false)
	k.xf = keep


func _plant(x: float, y: float, z: float, h := 0.5) -> void:
	k.box("black", x - 0.09, y, z - 0.09, x + 0.09, y + 0.14, z + 0.09, false)
	for i in 5:
		var a := i * 1.256 + x
		var t := h * (0.6 + 0.12 * i)
		k.post("leaf", x + cos(a) * 0.05, z + sin(a) * 0.05, 0.008, y + 0.12, y + t, 4)
		k.frustum("leaf", Rect2(x + cos(a) * 0.05 - 0.02, z + sin(a) * 0.05 - 0.02, 0.04, 0.04), y + t - 0.12, Rect2(x + cos(a) * 0.13 - 0.05, z + sin(a) * 0.13 - 0.05, 0.1, 0.1), y + t)


func _car(x: float, z: float, yaw := 0.0) -> void:
	k.at(Vector3(x, 0, z), yaw)
	var paint: String = ["dark", "black", "metal"][k.rng.randi() % 3]
	k.box(paint, -0.85, 0.28, -2.1, 0.85, 0.82, 2.1)
	k.frustum("pane", Rect2(-0.8, -1.15, 1.6, 2.7), 0.82, Rect2(-0.62, -0.55, 1.24, 1.6), 1.36)
	k.box(paint, -0.62, 1.36, -0.55, 0.62, 1.4, 1.05, false)
	for s: float in [-1.0, 1.0]:
		for w: float in [-1.35, 1.3]:
			k.prism("black", s * 0.88 - 0.1, s * 0.88 + 0.1, _ring(w, 0.31, 0.31, 8))
	k.home()


func _ring(z: float, y: float, r: float, n: int) -> Array:
	var out := []
	for i in n:
		out.append(Vector2(z + cos(TAU * i / n) * r, y + sin(TAU * i / n) * r))
	return out


## Poste de rua com luz ambar.
func _street_lamp(x: float, z: float, yaw := 0.0, lit := true) -> void:
	k.at(Vector3(x, 0, z), yaw)
	k.post("black", 0, 0, 0.06, 0, 4.2, 6, 0.04, true)
	k.box("black", -0.95, 4.16, -0.04, 0, 4.22, 0.04, false)
	k.box("lamp" if lit else "metal", -1.0, 4.08, -0.09, -0.65, 4.16, 0.09, false)
	if lit:
		k.omni(Vector3(-0.85, 3.9, 0), "e09a50", 2.2, 9.0)
	k.home()


# ---------- interiores

func _azulejos() -> void:
	# referencias 07 e 22: corredor de azulejo branco sem fim. Modulos iguais de 12 m; andar neles nunca termina
	_air("9fb3b6", 14, 62, "a9bcc0", 0.42)
	_start(0, 0)
	k.root.loop_at = -36.0
	k.root.loop_length = 24.0
	k.root.music = {"base": 0.5, "silent": 1.0}
	k.mirror_floor("wet_tile", -5.2, -108, 5.2, 12)
	k.box("tile", -5.4, 0, 12, 5.4, 7, 12.2)
	for m in 10:
		var z := 12.0 - m * 12.0
		for s: float in [-1.0, 1.0]:
			k.box("tile", s * 5.2, 0, z - 12, s * 5.4, 7, z)
			# pilares e vigas
			k.box("tile", s * 1.9, 0, z - 7.2, s * 3.1, 7, z - 5.8)
			k.box("tile", s * 3.6, 2.9, z - 12, s * 5.2, 3.3, z, false)
			_tube(minf(s * 5.05, s * 5.18), 2.88, z - 12, maxf(s * 5.05, s * 5.18), z)
			k.box("tile", s * 3.1, 4.6, z - 7.0, s * 5.2, 5.6, z - 6.0, false)
			k.box("sky", s * 3.4, 6.98, z - 11, s * 5.0, 7.02, z - 1, false)
		k.box("tile", -1.9, 4.0, z - 7.0, 1.9, 5.0, z - 6.0, false)
		# erro: em um modulo a cada dois, a viga do alto nao encosta em nada
		k.box("tile", -1.9 if m % 2 else -1.5, 5.7, z - 1.4, 3.1 if m % 2 else 1.5, 6.4, z - 0.6, false)
		k.box("tile", -3.4, 7, z - 12, 3.4, 7.2, z, false)
		k.omni(Vector3(0, 5.4, z - 3), "dfeaec", 1.5, 12)
		k.omni(Vector3(4.2, 2.4, z - 9), "dfeaec", 0.7, 6)
		k.omni(Vector3(-4.2, 2.4, z - 9), "dfeaec", 0.7, 6)
	k.root.people = 0


func _desk(x: float, z: float, yaw: float, chair := true, chair_yaw := 180.0) -> void:
	k.at(Vector3(x, 0, z), yaw)
	k.box("desk", -0.8, 0.7, -0.36, 0.8, 0.75, 0.36)
	k.box("desk", -0.8, 0, -0.34, -0.42, 0.7, 0.32)
	k.box("desk", 0.74, 0, -0.34, 0.8, 0.7, 0.34, false)
	k.box("glass", -0.8, 0.75, -0.37, 0.8, 1.2, -0.35, false)
	_screen(0.1, 0.75, -0.12)
	k.box("white", -0.6, 0.75, -0.1, -0.35, 0.8, 0.22, false)
	k.box("black", -0.1, 0.75, 0.1, 0.3, 0.77, 0.24, false)
	if chair:
		_swivel(0.1, 0.75, chair_yaw)
	k.home()


func _escritorio() -> void:
	# referencias 02 e 38: fileiras identicas, corredor no meio, porta no fundo
	_air("8a9b9e", 10, 60, "93a6aa", 0.42)
	_start(0, 0)
	k.root.music = {"base": 0.7, "home": 0.8}
	_room(-9, -24, 9, 2, 3.1, "panel", "carpet", "ceiling")
	for r in 7:
		var z := -2.6 - r * 2.7
		for s: float in [-1.0, 1.0]:
			for c in 3:
				# erro: uma cadeira, no meio de todas, esta de costas para a mesa
				var odd := r == 3 and s > 0.0 and c == 0
				_desk(s * (2.3 + c * 1.9), z, 0, true, 0.0 if odd else 180.0)
			k.box("desk", s * 1.15, 0, z - 0.4, s * 1.4, 0.95, z + 0.4)
			_plant(s * 1.27, 0.95, z, 0.55)
	# salas de vidro dos lados
	for s: float in [-1.0, 1.0]:
		for i in 7:
			k.box("metal", s * 8.0 - 0.03, 0, 0.5 - i * 3.5 - 0.03, s * 8.0 + 0.03, 3.1, 0.5 - i * 3.5 + 0.03)
		k.box("glass", s * 8.0 - 0.01, 0, -20.5, s * 8.0 + 0.01, 3.1, 0.5)
		k.box("metal", s * 1.5, 0, -21.6, s * 2.2, 3.1, -21.2)
		k.box("glass", s * 2.2, 0, -21.42, s * 8, 3.1, -21.4)
	k.box("light", -4, 2.95, -23.99, 4, 3.05, -23.9, false)
	_door(0, -23.98, 1.1, 2.3, "white")
	for r in 4:
		for x: float in [-5.6, 0.0, 5.6]:
			k.box("light", x - 0.6, 3.07, -2.5 - r * 5.6 - 0.3, x + 0.6, 3.1, -2.5 - r * 5.6 + 0.3, false)
			k.omni(Vector3(x, 2.6, -2.5 - r * 5.6), "cfdfe2", 0.75, 7.5)
	for r in 8:
		k.point(0, 0.6 - r * 2.7)
	k.point(0, -22.6)
	k.point(-4.2, -22.6)
	k.point(4.2, -22.6)
	k.root.people = 2


func _diretoria() -> void:
	# referencias 01 e 28: sala escura de janelas palidas; na parede, um corredor ambar que nao acaba
	_air("80603a", 18, 74, "7d9196", 0.9)
	_start(5.5, 5.0, 28)
	k.root.spawns = {"corredor": [Vector3(6.0, 0, -14.0), 0.0]}
	k.root.music = {"base": 0.5, "home": 0.4, "silent": 0.7}
	k.box("carpet", -10, -0.2, -10, 10, 0, 7)
	k.box("ceiling", -10, 3.2, -10, 10, 3.4, 7)
	k.box("dark", -10, 0, 7, 10, 3.2, 7.2)
	k.box("dark", 10, 0, -10, 10.2, 3.2, 7)
	_door_wall("dark", -10, 10, -10.2, 3.2, 4.6, 7.4, 2.6)
	# janelas de luz palida
	k.box("dark", -10.2, 0, -10, -10, 1.0, 7)
	k.box("dark", -10.2, 2.4, -10, -10, 3.2, 7)
	k.box("sky", -10.3, 1.0, -10, -10.2, 2.4, 7, false)
	k.shape(Vector3(-10.2, 1, -10), Vector3(-10, 2.4, 7))
	for i in 9:
		k.box("metal", -10.05, 1.0, -9.9 + i * 2.1, -9.95, 2.4, -9.8 + i * 2.1, false)
	k.box("sky", -8.6, 1.0, -9.99, 2.2, 2.4, -9.97, false)
	for i in 7:
		k.box("dark", -8.7 + i * 1.8, 1.0, -9.97, -8.5 + i * 1.8, 2.4, -9.93, false)
	k.omni(Vector3(-8.6, 1.9, -5), "b4cad0", 1.3, 9, true)
	k.omni(Vector3(-8.6, 1.9, 3), "b4cad0", 1.2, 8)
	k.omni(Vector3(-3, 1.9, -8.8), "b4cad0", 0.8, 7)
	for d: Array in [[-6.8, 0.6, 90.0], [-3.6, -6.2, 0.0], [1.0, -3.0, 0.0]]:
		k.at(Vector3(d[0], 0, d[1]), d[2])
		k.box("wood", -1.5, 0, -0.45, 1.5, 0.76, 0.45)
		k.box("wood", -1.6, 0.76, -0.55, 1.6, 0.82, 0.55, false)
		k.home()
	_swivel(-3.6, -7.2, 0)
	_swivel(1.0, -4.0, 0)
	k.at(Vector3(-6.8, 0.82, 0.0))
	k.post("light", 0, 0, 0.05, 0.05, 0.7, 8)
	k.home()
	# erro: o corredor. Modulos de 6 m; depois de algumas portas, voce esta nas mesmas portas
	k.root.loop_at = -58.0
	k.root.loop_length = 24.0
	for m in 22:
		var z := -10.0 - m * 6.0
		k.box("ochre_floor", 4.2, -0.2, z - 6, 7.8, 0, z)
		k.box("amber_dim", 4.2, 2.8, z - 6, 7.8, 3.0, z)
		for s: float in [-1.0, 1.0]:
			k.box("amber_dim", 6 + s * 1.8, 0, z - 6, 6 + s * 2.0, 2.8, z)
			if m > 0:
				k.box("amber_dim", 6 + s * 1.35, 0, z - 0.5, 6 + s * 1.8, 2.8, z)
		if m > 0:
			k.box("amber_dim", 4.6, 2.5, z - 0.5, 7.4, 2.8, z, false)
		k.box("lamp", 7.68, 2.55, z - 5.4, 7.78, 2.65, z - 0.9, false)
		if m < 19:
			k.omni(Vector3(7.0, 2.1, z - 3), "e09a50", 2.2, 8)
	for p: Vector2 in [Vector2(5.5, 2), Vector2(-0.5, 1), Vector2(-4.5, -3), Vector2(3.5, -6), Vector2(-8, -8), Vector2(6, -8)]:
		k.point(p.x, p.y)
	k.root.people = 1


func _divisorias() -> void:
	# referencia 24: divisorias baixas num salao enorme, portas sem folha
	_air("8f7550", 8, 48, "d3ad78", 0.85)
	_start(3, 0.6)
	k.root.music = {"base": 0.6, "tv": 0.7}
	_room(-24, -46, 24, 2.6, 4.2, "ochre", "ochre_floor", "ochre")
	var n := 8
	var c := 6.0
	for i in n:
		for j in n:
			var x := -24 + i * c
			var z := -46 + j * c
			for side in 2:
				var kind := k.rng.randf()
				if kind < 0.24 or (side == 0 and i == 0) or (side == 1 and j == 0):
					continue
				k.at(Vector3(x, 0, z), 0 if side else -90)
				var a := k.rng.randf_range(0.8, c - 2.0)
				# erro: uma das portas tem um metro de altura
				var top := 1.0 if i == 4 and j == 6 and side == 1 else 2.05
				if top == 1.0 or kind < 0.86:
					if top == 1.0:
						a = 2.4
					k.box("ochre", 0, 0, -0.06, a, 2.5, 0.06)
					k.box("ochre", a + 1.0, 0, -0.06, c, 2.5, 0.06)
					k.box("ochre", a, top, -0.06, a + 1.0, 2.5, 0.06)
					if top > 1.0:
						k.point(a + 0.5, 0)
				else:
					k.box("ochre", 0, 0, -0.06, c, 2.5, 0.06)
				k.home()
			k.box("light", x + 2.4, 4.14, z + 2.2, x + 3.6, 4.2, z + 2.8, false)
			if (i + j) % 2 == 0:
				k.omni(Vector3(x + 3, 3.8, z + 2.5), "e8c08a", 0.9, 9)
			k.point(x + 3, z + 3)
	k.root.people = 3


func _contencao() -> void:
	# referencias 05, 34, 15 e 33: sala de concreto, nicho fundo e, atras, a sala branca da mesa
	_air("6f8285", 12, 50, "8ea2a6", 0.6)
	_start(3.2, 5.0, 24)
	k.root.music = {"silent": 0.9, "base": 0.3}
	_room(-5, -7, 5, 6, 3.6, "concrete", "dark", "dark", "ne")
	k.box("concrete", -5, 0, -7.2, 5, 3.6, -7)
	_tube(-4.9, 3.56, -6.6, -4.75, 5.5)
	_tube(-4.6, 3.56, -6.95, 3.6, -6.8)
	k.omni(Vector3(-3.6, 3.0, -3), "cfe0e2", 1.1, 9, true)
	k.omni(Vector3(0, 3.0, -5.6), "cfe0e2", 0.9, 8)
	k.omni(Vector3(-3, 3.0, 3), "cfe0e2", 0.7, 8)
	# porta pesada, sem fechadura; erro: aberta, ela da para a propria parede
	k.at(Vector3(-2.4, 0, -6.98), 62)
	k.box("dark", -0.06, 0.05, 0, 0.06, 2.25, 1.1)
	k.home()
	k.box("metal", -2.52, 0, -7.0, -2.42, 2.35, -6.92, false)
	k.box("metal", -1.3, 0, -7.0, -1.2, 2.35, -6.92, false)
	k.box("metal", -2.52, 2.28, -7.0, -1.2, 2.38, -6.92, false)
	# caixa de ar no forro
	k.box("metal", 2.0, 3.0, -6.4, 4.6, 3.6, -4.2, false)
	for i in 6:
		k.box("black", 1.98, 3.08 + i * 0.08, -6.2, 2.0, 3.12 + i * 0.08, -4.4, false)
	# lado leste: pilar largo e passagem funda (34)
	k.box("concrete", 5, 0, 1.5, 7.4, 3.6, 6)
	k.box("concrete", 5, 0, -7, 7.4, 3.6, -0.4)
	k.box("concrete", 5, 2.5, -0.4, 7.4, 3.6, 1.5)
	k.box("dark", 5, -0.2, -0.4, 7.4, 0, 1.5)
	# sala branca (15 e 33)
	k.box("white", 7.4, -0.2, -4, 13.4, 0, 4.4)
	k.box("panel", 7.4, 3.0, -4, 13.4, 3.2, 4.4)
	k.box("panel", 7.4, 0, -4.2, 13.4, 3.0, -4)
	k.box("panel", 7.4, 0, 4.4, 13.4, 3.0, 4.6)
	k.box("panel", 13.4, 0, -4, 13.6, 3.0, 4.4)
	k.box("panel", 7.3, 0, -4, 7.42, 3.0, -0.4)
	k.box("panel", 7.3, 0, 1.5, 7.42, 3.0, 4.4)
	k.box("panel", 7.3, 2.5, -0.4, 7.42, 3.0, 1.5)
	for s: Array in [[7.9, -3.9, 12.9, -3.75], [7.6, -3.4, 7.75, 3.9], [13.1, -3.4, 13.25, 3.9]]:
		_tube(s[0], 2.96, s[1], s[2], s[3])
	k.omni(Vector3(10.4, 2.5, -2), "e2ecee", 1.0, 7)
	k.omni(Vector3(10.4, 2.5, 2.4), "e2ecee", 0.8, 6)
	k.at(Vector3(10.6, 0, 0.4), 90)
	k.box("white", -1.1, 0.7, -0.5, 1.1, 0.75, 0.5)
	for x: float in [-1.04, 1.0]:
		k.box("metal", x, 0, -0.45, x + 0.04, 0.7, 0.45, false)
	# fone, caixinha com uma luz so, papel e caneta
	k.box("black", -0.72, 0.75, -0.12, -0.62, 0.87, 0.02, false)
	k.box("black", -0.48, 0.75, -0.12, -0.38, 0.87, 0.02, false)
	k.box("black", -0.72, 0.95, -0.08, -0.38, 0.97, -0.02, false)
	k.box("black", -0.72, 0.85, -0.08, -0.7, 0.96, -0.02, false)
	k.box("black", -0.4, 0.85, -0.08, -0.38, 0.96, -0.02, false)
	k.box("metal", -0.14, 0.75, -0.02, 0.16, 0.79, 0.16, false)
	k.box("lamp", 0.06, 0.79, 0.05, 0.09, 0.81, 0.08, false)
	k.box("line", 0.42, 0.75, -0.16, 0.74, 0.8, 0.26, false)
	k.box("black", 0.5, 0.8, 0.02, 0.66, 0.81, 0.035, false)
	k.home()
	k.model("chair", Vector3(11.7, 0, 0.4), -90, Vector3(0.45, 0.9, 0.45))
	_desk(12.6, -2.9, -90, false)
	for p: Vector2 in [Vector2(0, 2), Vector2(-3, -4), Vector2(3, -4), Vector2(3.4, 0.55), Vector2(8.4, 0.55), Vector2(9, 3), Vector2(9, -2.6)]:
		k.point(p.x, p.y)
	k.root.people = 1


func _capsulas() -> void:
	# referencia 32: parede de octogonos acesos, um corredor no meio
	_air("1f3332", 10, 46, "6f8c8f", 0.75)
	_start(0, 6.5)
	k.root.music = {"base": 0.3, "tension": 0.35, "silent": 0.8}
	_room(-11, -26, 11, 9, 9.6, "deep", "deep", "deep")
	for part in 3:
		# parede do fundo da sala (0) e os dois lados do corredor (1, 2)
		var at: Array = [[Vector3(0, 0, -2.4), 0.0], [Vector3(-1.5, 0, -2.4), 90.0], [Vector3(1.5, 0, -2.4), -90.0]][part]
		k.at(at[0], at[1])
		for col in 6:
			for row in 4:
				var x := (-9.75 + col * 2.75 + (5.75 if col > 2 else 0.0)) if part == 0 else (4.3 + col * 2.75) * (1.0 if part == 1 else -1.0)
				var y := 0.05 + row * 2.35
				var wall := Rect2(x - 1.375, y, 2.75, 2.35)
				k.hole("dark", wall, Rect2(x - 1.12, y + 0.12, 2.24, 2.1), 0.62, 0, 0.3, 0.1, 1, "metal")
				k.hole("white", Rect2(x - 1.05, y + 0.18, 2.1, 1.98), Rect2(x - 1.0, y + 0.22, 2.0, 1.9), 0.56, -0.3, 1.9, 0.12, 1, "white")
				k.box("panel", x - 0.9, y + 0.3, -2.25, x + 0.9, y + 2.05, -2.2, false)
				k.box("light", x - 0.5, y + 1.93, -1.9, x + 0.5, y + 1.97, -0.6, false)
				if part == 0 and row < 2:
					k.omni(Vector3(x, y + 1.4, -1.0), "d5e6e6", 0.5, 2.6)
				k.box("glass", x - 1.05, y + 0.2, -0.16, x + 1.05, y + 2.15, -0.15, false)
				if part == 0 and row < 2 and (col * 3 + row) % 4 != 1:
					# erro: so uma pessoa esta de costas para o corredor
					k.root.still.append(Vector4(x, y + 0.33 - 0.42 + 0.05, k.xf.origin.z - 1.5, 180.0 if col == 4 and row == 0 else 0.0))
					k.box("white", x - 0.35, y + 0.3, -1.9, x + 0.35, y + 0.37, -1.3, false)
		k.shape(Vector3(-11 if part == 0 else (0.0 if part == 1 else -21.0), 0, -0.4), Vector3(-1.5 if part == 0 else (21.0 if part == 1 else 0.0), 9.6, -0.1))
		if part == 0:
			k.shape(Vector3(1.5, 0, -0.4), Vector3(11, 9.6, -0.1))
			k.box("deep", -1.5, 4.8, -0.4, 1.5, 9.6, 0)
	k.home()
	for s: float in [-1.0, 1.0]:
		k.box("deep", s * 1.5, 0, -2.7, s * 2.9, 9.6, -2.4)
		k.box("deep", s * 1.5, 0, -5.4, s * 1.7, 9.6, -2.4)
		k.box("deep", s * 1.5, 0, -26, s * 1.7, 9.6, -21.8)
	for i in 8:
		k.box("light", -1.42, 0.0, -3.4 - i * 2.75, -1.36, 0.03, -1.2 - i * 2.75, false)
		k.box("light", 1.36, 0.0, -3.4 - i * 2.75, 1.42, 0.03, -1.2 - i * 2.75, false)
	for i in 5:
		k.omni(Vector3(0, 3.4, -4 - i * 4.6), "c5dcdc", 0.8, 6)
	k.omni(Vector3(-6, 5, 3), "bcd6d6", 1.1, 12)
	k.omni(Vector3(6, 5, 3), "bcd6d6", 1.1, 12)
	for z: float in [5.0, 0.5, -6.0, -13.0, -20.0]:
		k.point(0, z)
	for x: float in [-7.0, 7.0]:
		k.point(x, 0.8)
		k.point(x, 5.5)
	k.root.people = 2


func _stretcher(at: Vector3, yaw := 0.0, stand := false) -> void:
	k.xf = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	if stand:
		k.xf *= Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 1.0, 0))
	k.box("black", -1.0, 0.62, -0.32, 1.0, 0.72, 0.32)
	k.box("white", -0.95, 0.72, -0.3, 0.95, 0.76, 0.3, false)
	k.box("white", -0.95, 0.76, -0.24, -0.6, 0.83, 0.24, false)
	for s: float in [-1.0, 1.0]:
		k.box("metal", -0.7, 0.92, s * 0.34 - 0.015, 0.7, 0.95, s * 0.34 + 0.015, false)
		for x: float in [-0.7, 0.0, 0.7]:
			k.box("metal", x - 0.012, 0.66, s * 0.34 - 0.012, x + 0.012, 0.92, s * 0.34 + 0.012, false)
		for x: float in [-0.75, 0.75]:
			k.box("metal", x - 0.02, 0.1, s * 0.26 - 0.02, x + 0.02, 0.62, s * 0.26 + 0.02, false)
			k.box("black", x - 0.07, 0.0, s * 0.26 - 0.03, x + 0.07, 0.14, s * 0.26 + 0.03, false)
	k.box("metal", -0.8, 0.2, -0.24, 0.8, 0.24, 0.24, false)
	k.home()


func _locker(x: float, z: float) -> void:
	k.box("metal", x - 0.29, 0, z, x + 0.29, 1.9, z + 0.5)
	k.box("panel", x - 0.26, 0.04, z + 0.5, x + 0.26, 1.86, z + 0.52, false)
	k.box("black", x + 0.17, 0.95, z + 0.52, x + 0.2, 1.1, z + 0.55, false)


func _socorro() -> void:
	# referencias 29 e 19: galpao de concreto, macas, elevador, armarios
	_air("3f5052", 9, 44, "7c9096", 0.72)
	_start(1.0, 5.0, 4)
	k.root.music = {"base": 0.4, "silent": 0.7}
	_room(-11, -9, 11, 8, 4.4, "concrete", "dark", "dark", "n")
	for x: float in [-7.0, -1.2, 4.8]:
		k.box("concrete", x - 0.5, 0, -9, x + 0.5, 4.4, -7.8)
		k.frustum("concrete", Rect2(x - 0.5, -8.4, 1.0, 0.6), 3.2, Rect2(x - 0.9, -8.4, 1.8, 1.4), 3.9)
	for z: float in [-6.0, -1.0, 4.0]:
		k.box("concrete", -11, 3.9, z - 0.35, 11, 4.4, z + 0.35, false)
	# elevador
	k.box("concrete", -11, 0, -9.2, -7.5, 4.4, -9)
	k.box("metal", -6.5, 0, -9.2, -1.7, 4.4, -9)
	k.box("black", -5.6, 0, -9.0, -5.56, 2.3, -8.97, false)
	k.box("panel", -6.3, 0, -9.0, -4.9, 2.3, -8.98, false)
	k.box("light", -6.2, 4.36, -8.4, -3.6, 4.4, -8.0, false)
	k.omni(Vector3(-4.6, 3.6, -7.4), "d2e2e6", 1.3, 7, true)
	# deposito aberto com prateleiras
	_door_wall("concrete", -0.7, 11, -9.2, 4.4, 0.2, 2.0, 2.4)
	_room(-0.7, -13, 4.3, -9.2, 3.2, "dark", "dark", "dark", "s")
	for y in 5:
		k.box("metal", -0.2, 0.3 + y * 0.5, -12.9, 3.8, 0.34 + y * 0.5, -12.4, y == 1)
		for i in 9:
			if k.rng.randf() < 0.75:
				k.box(["pack_a", "pack_b", "pack_c"][k.rng.randi() % 3], 0.0 + i * 0.42, 0.34 + y * 0.5, -12.8, 0.3 + i * 0.42, 0.52 + y * 0.5 + k.rng.randf() * 0.14, -12.5, false)
	k.omni(Vector3(1.6, 2.7, -11), "c5d6da", 0.9, 5)
	_door(7.2, -8.99, 1.1, 2.3)
	# armarios
	for i in 9:
		k.at(Vector3(10.95, 0, -6.4 + i * 0.68), -90)
		_locker(0, 0)
	k.home()
	k.box("dark", 10.4, 2.3, -7.0, 10.9, 2.5, -0.4, false)
	_stretcher(Vector3(0.6, 0, -4.8), 12)
	_stretcher(Vector3(6.4, 0, -6.2), -4)
	_stretcher(Vector3(-6.4, 0, 1.6), 84)
	# erro: uma das macas esta de pe, sozinha
	_stretcher(Vector3(-8.4, 0, -5.2), 0, true)
	for p: Vector3 in [Vector3(1.5, 3.6, -1), Vector3(7, 3.6, 3), Vector3(-7, 3.6, 3)]:
		k.box("light", p.x - 0.6, 3.84, p.z - 0.1, p.x + 0.6, 3.9, p.z + 0.1, false)
		k.omni(p, "bfd2d6", 0.9, 8)
	for i in 3:
		k.box("metal", 10.86, 0, 4.6 + i * 0.16, 10.94, 4.4, 4.68 + i * 0.16, false)
	for p: Vector2 in [Vector2(1, 4), Vector2(-3, 0.5), Vector2(3.4, -2), Vector2(-3.4, -6.6), Vector2(1.1, -7.4), Vector2(1.1, -11), Vector2(8, 1), Vector2(7.4, -4)]:
		k.point(p.x, p.y)
	k.root.people = 2


func _garagem() -> void:
	# referencias 03 e 37: estacionamento coberto, vazio, pilares ate sumir
	_air("30423c", 8, 64, "7b9289", 1.4)
	_start(0, 6)
	k.root.music = {"base": 0.4, "street": 0.5, "silent": 0.5}
	_room(-27, -66, 27, 9, 3.3, "deep", "dark", "deep")
	for i in 6:
		for j in 9:
			var x := -22.5 + i * 9.0
			var z := 4.0 - j * 8.0
			k.box("concrete", x - 0.35, 0, z - 0.35, x + 0.35, 3.3, z + 0.35)
			k.box("line", x - 0.36, 0.9, z - 0.36, x + 0.36, 1.05, z + 0.36, false)
		k.box("dark", -22.5 + i * 9.0 - 0.25, 2.85, -66, -22.5 + i * 9.0 + 0.25, 3.3, 9, false)
	for j in 8:
		var z := 0.0 - j * 8.0
		for i in 3:
			var x := -18.0 + i * 18.0
			k.box("light", x - 0.7, 2.95, z - 0.06, x + 0.7, 3.0, z + 0.06, false)
			if (i + j) % 2 == 0:
				k.omni(Vector3(x, 2.7, z), "b5cfc1", 1.8, 12)
	# canos
	for x: float in [-4.6, -4.3, 5.2]:
		k.box("metal", x, 2.72, -66, x + 0.1, 2.82, 9, false)
	# vagas
	for s: float in [-1.0, 1.0]:
		for i in 22:
			k.box("line", s * 7.0, 0.0, -60.0 + i * 3.0, s * 12.0, 0.006, -59.9 + i * 3.0, false)
	for c: Vector3 in [Vector3(9.6, 0, -28.4), Vector3(-9.5, 0, -46.4)]:
		_car(c.x, c.z, 90)
	# erro: uma cadeira ocupa uma vaga
	k.model("chair", Vector3(-9.4, 0, -10.4), 90, Vector3(0.45, 0.9, 0.45))
	for j in 8:
		for x: float in [-13.5, 0.0, 13.5]:
			k.point(x, 0.0 - j * 8.0)
	k.root.people = 2


func _mercado() -> void:
	# referencia 12: mercadinho; as embalagens nao dizem nada
	_air("8a9b9b", 14, 50, "a0b1b1", 0.42)
	_start(3.4, 3.6, 40)
	k.root.music = {"base": 0.6, "home": 0.9}
	_room(-6, -8, 5, 5, 3.3, "white", "floor_tile", "white", "w")
	k.box("white", -6.2, 0, -8, -6, 1.0, 5)
	k.box("white", -6.2, 2.3, -8, -6, 3.3, 5)
	k.box("sky", -6.3, 1.0, -8, -6.2, 2.3, 5, false)
	k.shape(Vector3(-6.2, 1, -8), Vector3(-6, 2.3, 5))
	for z: float in [-8.0, -5.0, -3.2, -0.2, 1.6, 4.6]:
		k.box("white", -6.2, 1.0, z, -6.0, 2.3, z + 0.4, false)
	k.at(Vector3(-5.99, 0, -6.4), 90)
	_door(0, 0, 0.95, 2.1, "panel")
	k.home()
	# prateleiras: leste, fundo e uma ilha
	for run: Array in [[Vector3(4.95, 0, -2.6), -90.0, 7.0], [Vector3(1.8, 0, -7.95), 0.0, 5.6], [Vector3(-1.2, 0, -2.6), 90.0, 4.6], [Vector3(-1.24, 0, -2.6), -90.0, 4.6]]:
		k.at(run[0], run[1])
		var w: float = run[2]
		k.box("metal", -w / 2, 0, 0, w / 2, 0.14, 0.5)
		k.box("metal", -w / 2, 0, 0, w / 2, 2.1, 0.04)
		for y in 6:
			var h := 0.14 + y * 0.34
			k.box("panel", -w / 2, h, 0.04, w / 2, h + 0.02, 0.44, false)
			var x := -w / 2 + 0.05
			while x < w / 2 - 0.25:
				# fileiras de iguais
				var mat: String = ["pack_a", "pack_b", "pack_c", "white"][k.rng.randi() % 4]
				var pw := k.rng.randf_range(0.09, 0.2)
				var ph := k.rng.randf_range(0.14, 0.27)
				for i in k.rng.randi_range(2, 5):
					if x > w / 2 - 0.25:
						break
					# erro: uma unica embalagem ambar
					var odd: bool = run[2] == 7.0 and y == 3 and i == 1 and absf(x) < 0.45
					k.box("amber" if odd else mat, x, h + 0.02, 0.2, x + pw - 0.012, h + 0.02 + ph, 0.42, false)
					x += pw
		k.shape(Vector3(-w / 2, 0, 0), Vector3(w / 2, 2.1, 0.45))
	# geladeiras
	k.at(Vector3(-3.2, 0, -7.95))
	k.box("metal", -1.7, 0, 0, 1.7, 2.1, 0.1)
	k.box("light", -1.6, 1.98, 0.1, 1.6, 2.02, 0.5, false)
	for y in 4:
		k.box("panel", -1.6, 0.3 + y * 0.42, 0.1, 1.6, 0.32 + y * 0.42, 0.55, false)
	for i in 5:
		k.box("metal", -1.7 + i * 0.83, 0, 0.6, -1.62 + i * 0.83, 2.1, 0.66, false)
	k.box("metal", -1.7, 2.0, 0.0, 1.7, 2.15, 0.66)
	k.box("glass", -1.65, 0.1, 0.62, 1.65, 2.0, 0.64)
	k.home()
	k.omni(Vector3(-3.2, 1.6, -7.0), "cfe3e6", 0.6, 3)
	# balcao, caixa, caixas de papelao
	k.box("white", 0.6, 0, 1.2, 2.9, 0.9, 1.9)
	k.box("desk", 0.5, 0.9, 1.1, 3.0, 0.96, 2.0)
	k.at(Vector3(1.0, 0.96, 1.5), 160)
	k.box("metal", -0.2, 0, -0.2, 0.2, 0.12, 0.2, false)
	k.frustum("desk", Rect2(-0.18, -0.18, 0.36, 0.3), 0.12, Rect2(-0.16, -0.18, 0.32, 0.14), 0.34)
	k.home()
	for b: Array in [[-5.3, 0.0, 0.4], [-5.4, 0.42, 0.45], [-4.7, 0.0, 0.5], [-5.2, 0.0, 1.1], [-5.3, 0.42, 1.12]]:
		k.box("box", b[0] - 0.27, b[1], b[2] - 0.24, b[0] + 0.27, b[1] + 0.41, b[2] + 0.24)
	for z: float in [-5.4, -1.6, 2.2]:
		for d: float in [-0.12, 0.12]:
			_tube(-0.5 + d - 0.03, 3.18, z - 1.1, -0.5 + d + 0.03, z + 1.1)
		k.omni(Vector3(1.0, 2.8, z), "d6e2e0", 0.95, 7, z == -1.6)
		k.omni(Vector3(-3.4, 2.8, z), "d6e2e0", 0.6, 6)
	for p: Vector2 in [Vector2(3.6, 3.4), Vector2(1.8, 0.2), Vector2(1.8, -4), Vector2(1.6, -6.4), Vector2(-3.4, -6.2), Vector2(-3.4, -2), Vector2(-3.2, 2.8), Vector2(-0.4, 3.4)]:
		k.point(p.x, p.y)
	k.root.people = 2


func _palm(x: float, z: float, h: float) -> void:
	for i in 9:
		k.post("bark", x + sin(i * 0.5) * 0.04, z, 0.22 - i * 0.008, i * h / 9.0, (i + 1) * h / 9.0, 7, 0.17 - i * 0.008)
	k.shape(Vector3(x - 0.2, 0, z - 0.2), Vector3(x + 0.2, h, z + 0.2))
	for i in 15:
		var a := i * 2.4
		var up := 0.9 - (i % 3) * 0.55
		var from := Vector3(x, h, z)
		var out := Vector3(cos(a), 0, sin(a))
		var wide := out.cross(Vector3.UP)
		for s in 4:
			var p := func(t: float) -> Vector3: return from + out * t * 2.6 + Vector3.UP * (up * t * 2.2 - t * t * 2.6)
			var a0: Vector3 = p.call(s / 4.0)
			var a1: Vector3 = p.call((s + 1) / 4.0)
			var w0 := 0.34 * sin(PI * (s / 4.0 * 0.85 + 0.12))
			var w1 := 0.34 * sin(PI * ((s + 1) / 4.0 * 0.85 + 0.12))
			for side: float in [-1.0, 1.0]:
				for face: Vector3 in [Vector3.UP, Vector3.DOWN]:
					k.face("leaf", [a0, a1, a1 + wide * w1 * side + Vector3.DOWN * w1 * 0.7, a0 + wide * w0 * side + Vector3.DOWN * w0 * 0.7], face)


func _galeria() -> void:
	# referencia 40: galeria comercial vazia, palmeira, claraboia, piso espelhado
	_air("5c7078", 12, 66, "8396a2", 0.36)
	_start(0.8, 6)
	k.root.music = {"base": 0.5, "plaza": 0.9}
	k.mirror_floor("wet_tile", -9, -52, 9, 9)
	k.box("white", -9, 0, 9, 9, 8.6, 9.2)
	k.box("white", -9, 0, -52.2, 9, 8.6, -52)
	for s: float in [-1.0, 1.0]:
		k.box("panel", s * 9, 0, -52, s * 9.2, 8.6, 9)
		# piso de cima com guarda-corpo de vidro
		k.box("white", s * 5.6, 3.4, -52, s * 9, 3.9, 9)
		k.box("glass", s * 5.62, 3.9, -52, s * 5.66, 4.8, 9)
		k.box("metal", s * 5.58, 4.8, -52, s * 5.7, 4.86, 9, false)
		for i in 10:
			var z := 6.0 - i * 6.0
			k.box("white", s * 5.7, 0, z - 0.25, s * 6.2, 3.4, z + 0.25)
			k.box("light", s * 7.2, 3.36, z - 3.2, s * 7.7, 3.4, z - 2.7, false)
			if i % 2 == 0:
				k.omni(Vector3(s * 7.2, 3.0, z - 3), "c3d2dc", 0.9, 7)
			for level in 2:
				var y := level * 3.9
				# portas de enrolar; erro: uma, no terreo, esta aberta pela metade, e la dentro ha luz
				var open := level == 0 and s > 0.0 and i == 2
				k.box("pane", s * 8.98, y, z - 5.2, s * 8.9, y + 2.8, z - 0.8, false)
				for r in 14:
					var ry := y + r * 0.2
					if open and ry < 1.3:
						continue
					k.box("metal", s * 8.9, ry, z - 5.2, s * 8.84, ry + 0.17, z - 0.8, false)
				if open:
					k.box("lit", s * 8.9, 0.0, z - 5.1, s * 8.88, 1.3, z - 0.9, false)
					k.omni(Vector3(s * 8.3, 0.7, z - 3), "e09a50", 1.4, 4.5)
	# claraboia
	k.box("sky", -5.6, 8.6, -52, 5.6, 8.7, 9, false)
	for i in 21:
		k.box("metal", -5.6, 8.5, 9 - i * 3.0, 5.6, 8.6, 8.92 - i * 3.0, false)
	for x: float in [-3.7, -1.85, 0.0, 1.85, 3.7]:
		k.box("metal", x - 0.04, 8.5, -52, x + 0.04, 8.6, 9, false)
	for s: float in [-1.0, 1.0]:
		k.box("white", s * 5.6, 8.4, -52, s * 9, 8.6, 9, false)
	for i in 5:
		k.omni(Vector3(0, 7.2, 3 - i * 12.0), "b5c8dc", 1.3, 13)
	k.sun("c3d2dc", 0.5, -66, 35)
	# passarela e escada
	k.box("white", -5.6, 3.4, -24.5, 5.6, 3.9, -21.5)
	for z: float in [-24.5, -21.54]:
		k.box("glass", -5.6 if z < -22 else -2.4, 3.9, z, 5.6, 4.8, z + 0.04)
	k.stairs("metal", -4.6, -2.8, 0, -14.5, 23, 0.17, 0.3)
	for x: float in [-4.7, -2.76]:
		k.prism("panel", x, x + 0.06, [Vector2(-14.3, 0.0), Vector2(-14.3, 0.9), Vector2(-21.5, 4.8), Vector2(-21.5, 3.4)], false)
	k.box("dark", -2.4, 0, -5.4, 0.0, 0.12, -3.0)
	_palm(-1.2, -4.2, 4.6)
	k.box("dark", 0.4, 0, -33.4, 2.8, 0.12, -31.0)
	_palm(1.6, -32.2, 3.8)
	for z: float in [-9.0, -28.0, -40.0]:
		k.at(Vector3(3.4, 0, z), 90)
		k.box("white", -1.1, 0.38, -0.25, 1.1, 0.46, 0.25)
		k.box("white", -0.9, 0, -0.2, -0.6, 0.38, 0.2, false)
		k.box("white", 0.6, 0, -0.2, 0.9, 0.38, 0.2, false)
		k.seat(0, 0.12, 180)
		k.home()
	for i in 6:
		k.point(2.0, 4.0 - i * 9.5)
		k.point(-4.6 if i != 2 else -1.6, 4.0 - i * 9.5)
	k.root.people = 4


func _apartamento() -> void:
	# referencia 27: quatro comodos, janelas octogonais, nenhuma porta
	_air("8b9c9d", 14, 60, "93a6a6", 0.42)
	_start(3.6, 3.4, 40)
	k.root.outdoor = false
	k.root.music = {"home": 1.0, "base": 0.6}
	var h := 2.8
	k.box("pale", -5, -0.2, -5, 5, 0, 5)
	k.box("pale", -5, h, -5, 5, h + 0.2, 5)
	for side in 4:
		k.at(Vector3.ZERO, side * 90.0)
		# parede vista de dentro, com dois octogonos para a claridade la fora
		if side == 1 or side == 2:
			k.box("concrete", -5.2, 0, -5.2, 5.2, h, -5)
		else:
			for x: float in [-5.0, 0.0]:
				k.hole("concrete", Rect2(x, 0, 5, h), Rect2(x + 1.45, 0.35, 2.1, 2.1), 0.62, -5, 0.35, 0.0, 1, "pale")
				k.shape(Vector3(x, 0, -5.3), Vector3(x + 5, h, -5.05))
			k.box("sky", -5, 0, -5.5, 5, h, -5.45, false)
			k.omni(Vector3(-2.5, 1.5, -4.2), "c4d6d8", 0.8, 5.5, side == 0)
			k.omni(Vector3(2.5, 1.5, -4.2), "c4d6d8", 0.8, 5.5)
	k.home()
	# paredes internas
	k.box("concrete", -5, 0, 0.9, -3.4, h, 1.1)
	k.box("concrete", -2.2, 0, 0.9, 0.1, h, 1.1)
	k.box("concrete", -3.4, 2.15, 0.9, -2.2, h, 1.1)
	k.box("concrete", -0.1, 0, 1.1, 0.1, h, 2.2)
	k.box("concrete", -0.1, 0, 3.4, 0.1, h, 5)
	k.box("concrete", -0.1, 2.15, 2.2, 0.1, h, 3.4)
	k.box("concrete", 0.9, 0, -5, 1.1, h, -3.6)
	k.box("concrete", 0.9, 0, -2.4, 1.1, h, -0.8)
	k.box("concrete", 0.9, 2.15, -3.6, 1.1, h, -2.4)
	k.box("concrete", 1.1, 0, -1.0, 5, h, -0.8)
	# sofa em L e mesa baixa
	k.box("dark", -4.9, 0, -4.8, -1.4, 0.42, -4.0)
	k.box("dark", -4.9, 0, -4.0, -4.1, 0.42, -1.4)
	k.box("dark", -4.95, 0.42, -4.9, -1.4, 0.8, -4.7)
	k.box("dark", -4.95, 0.42, -4.7, -4.75, 0.8, -1.4)
	k.box("pale", -3.4, 0, -3.2, -2.2, 0.3, -2.2)
	k.seat(-2.4, -4.3, 0)
	k.seat(-4.4, -2.2, 90)
	# quarto: cama e a luz ambar
	k.box("dark", 2.6, 0, -4.9, 4.6, 0.36, -2.6)
	k.box("white", 2.6, 0.36, -4.9, 4.6, 0.5, -2.7)
	for x: float in [2.75, 3.7]:
		k.box("pale", x, 0.5, -4.8, x + 0.75, 0.62, -4.4, false)
	k.box("dark", 1.6, 0, -4.9, 2.4, 0.42, -4.4)
	k.post("lamp", 2.0, -4.65, 0.08, 0.44, 0.6, 8, 0.05)
	k.omni(Vector3(2.0, 0.85, -4.4), "e09a50", 1.1, 4.0)
	# banheiro e bancada
	k.box("pale", -4.9, 0, 1.3, -3.1, 0.55, 2.1)
	k.box("black", -4.75, 0.5, 1.42, -3.25, 0.552, 1.98, false)
	k.box("pale", -1.5, 0, 4.3, -0.2, 0.85, 4.9)
	k.box("black", -1.2, 0.852, 4.45, -0.6, 0.856, 4.8, false)
	k.omni(Vector3(-2.5, 2.3, 3.2), "c4d6d8", 0.7, 4.5)
	k.box("pale", 0.3, 0, 4.4, 4.8, 0.88, 4.9)
	k.box("wood", 2.0, 0.72, 1.4, 3.4, 0.76, 2.2)
	for x: float in [2.05, 3.3]:
		k.box("wood", x, 0, 1.45, x + 0.05, 0.72, 2.15, false)
	# erro: a poltrona olha para o canto da parede
	k.at(Vector3(4.2, 0, 0.0), 135)
	k.box("dark", -0.4, 0, -0.4, 0.4, 0.4, 0.4)
	k.box("dark", -0.4, 0.4, -0.4, 0.4, 0.9, -0.22)
	k.box("dark", -0.4, 0.4, -0.4, -0.26, 0.6, 0.4, false)
	k.box("dark", 0.26, 0.4, -0.4, 0.4, 0.6, 0.4, false)
	k.home()
	for p: Vector2 in [Vector2(3.4, 3.2), Vector2(1.4, 2.8), Vector2(-1.2, 2.8), Vector2(-2.8, 2.6), Vector2(-2.8, 0.2), Vector2(0.4, 0.2), Vector2(-0.4, -3.0), Vector2(1.8, -3.0)]:
		k.point(p.x, p.y)
	k.root.people = 1


# ---------- monumentos

func _arquivo() -> void:
	# referencia 36: dois paredoes de nichos, claraboia, chao em grade
	_air("a7b1b0", 16, 95, "b2bcba", 0.42)
	_start(0, 4)
	k.root.music = {"base": 0.4, "plaza": 0.5, "silent": 0.6}
	var c := 4.0
	k.box("pale", -7, -0.3, -76, 7, 0, 8)
	for i in 22:
		for x: float in [-4.6, 0.0]:
			k.box("dark", x + 0.35, 0.0, 7.6 - i * 3.8 - 3.1, x + 4.25, 0.012, 7.6 - i * 3.8, false)
	for s: float in [-1.0, 1.0]:
		k.at(Vector3(s * 7, 0, -34), -90.0 * s)
		k.box("dark", -42.2, -0.3, -4.2, 42.2, 24.4, -4.0)
		for i in 22:
			k.box("pale", -42.2 + i * c - 0.22 + 0.2, 0, -4, -42.0 + i * c + 0.22, 24, 0.0)
		for y in 7:
			k.box("pale", -42.2, y * c - 0.22 if y else 0.0, -4, 42.2, y * c + 0.22 if y else 0.06, 0.0)
		# erro: um nicho, entre centenas, foi fechado
		if s > 0:
			k.box("pale", -42.0 + 13 * c, c, -0.6, -42.0 + 14 * c, 2 * c, -0.02)
		for i: int in [6, 14, 17]:
			k.at(Vector3(s * 7, 0, -34), -90.0 * s)
			k.root.still.append(Vector4(s * 8.6, 0.06, -34 + (-40.0 + i * c) * s * 1.0, -90.0 * s))
			k.box("pale", -40.0 + i * c - 0.5, 0, -2.0, -40.0 + i * c + 0.5, 0.42, -1.5)
	k.home()
	k.box("pale", -7, 0, -76.3, 7, 24, -76)
	k.box("pale", -7, 0, 8, 7, 24, 8.3)
	for i in 3:
		for y in 6:
			k.box("dark", -5.9 + i * 4.2, y * c + 0.3, -75.99, -2.3 + i * 4.2, y * c + 3.7, -75.9, false)
	k.box("sky", -7, 24.4, -76, 7, 24.5, 8, false)
	for i in 14:
		k.box("line", -7, 24.2, 8 - i * 6.0, 7, 24.4, 7.85 - i * 6.0, false)
	k.sun("e6ecea", 1.5, -62, 52)
	for i in 9:
		k.point(0, 3 - i * 8.5)
	k.root.people = 3


func _nave() -> void:
	# referencia 08: escuro monumental, uma fresta de luz da altura do predio
	_air("55656a", 6, 120, "62757a", 1.1)
	_start(9, 8, 8)
	k.root.music = {"silent": 0.8, "edge": 0.4}
	k.box("deep", -45, -0.3, -80, 45, 0, 14)
	k.box("deep", -45, 0, 14, 45, 34, 15)
	k.box("deep", -46, 0, -80, -45, 34, 14)
	k.box("deep", 45, 0, -80, 46, 34, 14)
	# parede do fundo, partida pela fresta
	k.box("dark", -45, 0, -61, -6.35, 34, -60)
	k.box("dark", -5.65, 0, -61, 45, 34, -60)
	k.box("light", -7, 0, -62, -5, 34, -61.8, false)
	# erro: a linha de luz no chao comeca um passo ao lado da fresta que a faz
	k.prism("light", -4.35, -3.95, [Vector2(-59.9, 0.0), Vector2(-59.9, 0.012), Vector2(9.0, 0.012), Vector2(9.0, 0.0)])
	for i in 6:
		k.omni(Vector3(-6, 3.0, -56 + i * 10.0), "c9d8d9", 1.1, 12)
	# massas penduradas e pilares colossais
	for p: Array in [[14, -24, 13.0], [-24, -34, 15.0], [27, -46, 12.0], [-30, -6, 11.0]]:
		var x: float = p[0]
		var z: float = p[1]
		var y: float = p[2]
		k.box("deep", x - 5, 0, z - 5, x + 5, y, z + 5)
		k.frustum("deep", Rect2(x - 5, z - 5, 10, 10), y, Rect2(x - 9, z - 9, 18, 18), y + 6)
		k.box("deep", x - 9, y + 6, z - 9, x + 9, 34, z + 9)
		for i in 4:
			k.box("dark", x - 4 + i * 2.4, 0, z + 5, x - 3.2 + i * 2.4, y, z + 5.5)
	for i in 5:
		k.box("dark", -44 + i * 5.5, 22, -30, -40.5 + i * 5.5, 34, -26, false)
	k.box("sky", -44.9, 18, -28, -44.8, 26, -18, false)
	k.omni(Vector3(-41, 20, -23), "c9d8d9", 1.5, 22)
	for i in 5:
		k.box("deep", 16, 0, -4.0 + i * 0.9, 45, 1.2 - i * 0.24, -3.1 + i * 0.9)
	for p: Vector2 in [Vector2(8, 6), Vector2(4, -6), Vector2(-2, -18), Vector2(-9, -30), Vector2(-4, -44), Vector2(4, -52), Vector2(10, -40), Vector2(-14, -16)]:
		k.point(p.x, p.y)
	k.root.people = 2


## Anel de blocos: de r0 a r1, entre y0 e y1.
func _ring_wall(mat: String, r0: float, r1: float, y0: float, y1: float, n := 24, from := 0, to := -1, solid := true) -> void:
	for i in range(from, n if to < 0 else to):
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p := func(r: float, t: float, y: float) -> Vector3: return Vector3(cos(t) * r, y, sin(t) * r)
		var mid := (a + b) / 2
		var out := Vector3(cos(mid), 0, sin(mid))
		k.face(mat, [p.call(r0, a, y0), p.call(r0, a, y1), p.call(r0, b, y1), p.call(r0, b, y0)], -out)
		k.face(mat, [p.call(r1, a, y0), p.call(r1, a, y1), p.call(r1, b, y1), p.call(r1, b, y0)], out)
		k.face(mat, [p.call(r0, a, y0), p.call(r1, a, y0), p.call(r1, b, y0), p.call(r0, b, y0)], Vector3.DOWN)
		k.face(mat, [p.call(r0, a, y1), p.call(r1, a, y1), p.call(r1, b, y1), p.call(r0, b, y1)], Vector3.UP)
		if solid:
			var keep := k.xf
			k.at(out * (r0 + r1) / 2, -rad_to_deg(mid))
			k.shape(Vector3(-(r1 - r0) / 2, y0, -sin(PI / n) * r1), Vector3((r1 - r0) / 2, y1, sin(PI / n) * r1))
			k.xf = keep


func _rotunda() -> void:
	# referencia 18: salao redondo sob o predio, aro de concreto, rampa, luzes em volta
	_air("45544f", 10, 80, "7d9194", 1.2)
	_start(0, 15)
	k.root.music = {"base": 0.4, "plaza": 0.8}
	k.box("dark", -27, -0.3, -27, 27, 0, 27)
	_ring_wall("concrete", 26, 27, 0, 12, 32)
	_ring_wall("concrete", 11.5, 12.2, 6.2, 8.6, 32, 0, -1, false)
	_ring_wall("dark", 12.2, 26, 7.6, 8.0, 32, 0, -1, false)
	# galeria em volta, alcancada pela escada
	_ring_wall("concrete", 18.5, 26, 3.2, 3.6, 32)
	_ring_wall("concrete", 18.3, 18.6, 3.2, 4.4, 32, 0, 21)
	_ring_wall("concrete", 18.3, 18.6, 3.2, 4.4, 32, 23)
	# oculo palido no alto
	_ring_wall("concrete", 11.5, 12.0, 11, 14.8, 32, 0, -1, false)
	_ring_wall("dark", 0.01, 11.6, 14.6, 14.8, 32, 0, -1, false)
	_ring_wall("sky", 11.2, 11.5, 13.2, 14.0, 32, 20, 28, false)
	for i in 32:
		if i % 4 == 0:
			var a := TAU * (i + 0.5) / 32
			k.at(Vector3(cos(a) * 18.9, 0, sin(a) * 18.9), -rad_to_deg(a))
			k.box("concrete", -0.5, 0, -0.5, 0.5, 7.6, 0.5)
			k.frustum("concrete", Rect2(-0.5, -0.5, 1, 1), 2.4, Rect2(-0.6, -1.3, 1.2, 2.6), 3.2)
	k.home()
	for i in 24:
		var a := TAU * i / 24
		# erro: uma das luzes do aro desceu ate a altura dos olhos
		var y := 1.7 if i == 17 else 6.1
		var p := Vector3(cos(a) * 11.85, y, sin(a) * 11.85)
		k.box("light", p.x - 0.12, p.y - 0.06, p.z - 0.12, p.x + 0.12, p.y, p.z + 0.12, false)
		if i == 17:
			k.box("black", p.x - 0.008, p.y, p.z - 0.008, p.x + 0.008, 6.2, p.z + 0.008, false)
		if i % 3 == 0:
			k.omni(p + Vector3.DOWN * 0.4, "ccd9d4", 0.95, 9)
	for i in 8:
		var a := TAU * (i + 0.5) / 8
		k.omni(Vector3(cos(a) * 22, 2.7, sin(a) * 22), "a9bdb8", 0.7, 8)
	# escada reta ate a galeria, no vao do guarda-corpo (a -112 graus)
	k.at(Vector3.ZERO, 90.0 - rad_to_deg(TAU * 22.0 / 32))
	k.home()
	k.at(Vector3.ZERO, -rad_to_deg(TAU * 22.0 / 32) - 90.0)
	k.stairs("concrete", -1.6, 1.6, 0, -11.6, 21, 0.1715, 0.33)
	for x: float in [-1.85, 1.6]:
		k.prism("concrete", x, x + 0.25, [Vector2(-11.4, 0.0), Vector2(-11.4, 0.9), Vector2(-18.4, 4.5), Vector2(-18.4, 3.2)], true)
	k.home()
	k.sun("dfe6e2", 0.0, -60, 20, false)
	for i in 8:
		var a := TAU * (i + 0.25) / 8
		k.point(cos(a) * 9.5, sin(a) * 9.5)
	k.root.people = 4


func _patio() -> void:
	# referencia 31: patio de hospital, predios em balanco, passarelas
	_air("8a9899", 14, 95, "7f9194", 0.44)
	_start(1.5, 12, 6)
	k.root.outdoor = true
	k.root.puffs = true
	k.root.music = {"street": 0.6, "plaza": 0.5, "base": 0.6}
	k.box("dark", -30, -0.3, -80, 30, 0, 24)
	k.sun("b9c8ca", 0.75, -52, 38)
	# lado claro: faixas, vidro inclinado, torres em balanco
	k.box("concrete", -30, 0, -40, -9, 3.0, 24)
	for i in 3:
		k.box("pane", -9.02, 0.7 + i * 0.75, -39, -8.98, 1.05 + i * 0.75, 23, false)
	k.box("concrete", -30, 3.0, -40, -10.5, 5.2, 24)
	k.prism("pane", -30, -29.9, [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)])
	for i in 11:
		k.box("pane", -14.0, 5.2, 21.6 - i * 5.6, -13.9, 17, 26.4 - i * 5.6, false)
		k.box("metal", -13.95, 5.2, 21.2 - i * 5.6, -13.8, 17, 21.5 - i * 5.6, false)
	for y in 5:
		k.box("metal", -13.95, 7 + y * 2.2, -40, -13.8, 7.12 + y * 2.2, 24, false)
	k.box("concrete", -30, 5.2, -40, -14, 18, 24)
	for t: Array in [[-7.5, -14.0], [-9.0, -34.0]]:
		var x: float = t[0]
		var z: float = t[1]
		k.box("concrete", x - 2.4, 0, z - 2.4, x + 2.4, 9, z + 2.4)
		k.box("concrete", x - 0.4, 0, z + 2.4, x + 0.4, 9, z + 2.8, false)
		k.frustum("concrete", Rect2(x - 2.4, z - 2.4, 4.8, 4.8), 9, Rect2(x - 5.4, z - 5.0, 10.8, 10.0), 12)
		k.box("concrete", x - 5.4, 12, z - 5.0, x + 5.4, 15.4, z + 5.0)
		k.box("pane", x - 4.8, 12.9, z + 5.0, x + 4.8, 13.9, z + 5.04, false)
		k.box("pane", x + 5.4, 12.9, z - 4.4, x + 5.44, 13.9, z + 4.4, false)
		k.box("concrete", x - 4.0, 15.4, z - 4.0, x + 3.4, 20, z + 3.4)
	# lado escuro: degraus que sobem
	for i in 7:
		k.box("deep", 11 + i * 2.1, i * 3.4, -72, 30, (i + 1) * 3.4, 24, i < 2)
		for j in 24:
			var w := k.rng.randf_range(0.5, 1.7)
			var z := 22.0 - j * 4.0
			k.box("dark" if j % 3 else "black", 10.6 + i * 2.1, i * 3.4 + 0.5, z - w, 11 + i * 2.1, i * 3.4 + 0.5 + k.rng.randf_range(1.0, 2.6), z, false)
	# passarelas; erro: a segunda para no meio do ar
	k.box("dark", -2.5, 12.6, -16, 15.0, 14.6, -13)
	k.box("pane", -2.5, 13.2, -12.98, 15.0, 14.0, -12.94, false)
	k.box("dark", -4.0, 12.4, -36, 3.2, 14.2, -33.4)
	k.box("concrete", -30, 0, -80, 30, 14, -72)
	for i in 5:
		k.box("dark", 6.5, 0, -4.0 - i * 9.0, 9.8, 0.34, -9.0 - i * 9.0)
	for p: Vector2 in [Vector2(2, 9), Vector2(-3, 2), Vector2(3, -4), Vector2(1, -15), Vector2(4, -26), Vector2(-2, -25), Vector2(1, -38), Vector2(3, -52), Vector2(-6, -52), Vector2(-5, 12)]:
		k.point(p.x, p.y)
	k.root.people = 5


func _vao() -> void:
	# referencia 13: galerias em volta de um patio escuro, um andar igual ao outro
	_air("161e1d", 12, 70, "75837d", 1.0)
	_start(-9, 8.7, -38, 3.6)
	k.root.music = {"silent": 0.6, "base": 0.5, "edge": 0.3}
	k.box("dark", -22, -0.3, -28, 22, 0, 14)
	k.box("deep", -22, 18.4, -28, 22, 18.8, 14)
	for side in 4:
		var wide := 44.0 if side % 2 == 0 else 42.0
		k.at(Vector3(0, 0, -7), side * 90.0)
		var d := 21.0 if side % 2 == 0 else 22.0
		var edge := d - 6.0
		k.box("deep", -wide / 2, 0, -d - 0.3, wide / 2, 18.4, -d)
		for y in 5:
			var h := y * 3.6
			if y > 0:
				k.box("concrete", -wide / 2, h - 0.35, -d, wide / 2, h, -edge)
				var reach := 16.0 if side % 2 == 0 else 15.0
				if side == 3 and y == 1:
					# passagem para a escada
					k.box("concrete", -reach, h - 0.35, -edge, -0.95, h + 1.0, -edge + 0.25)
					k.box("concrete", 1.07, h - 0.35, -edge, reach, h + 1.0, -edge + 0.25)
				else:
					k.box("concrete", -reach, h - 0.35, -edge, reach, h + 1.0, -edge + 0.25)
			for i in 6:
				var x := -wide / 2 + 4 + i * (wide - 8) / 5.0
				if absf(x) < d - 5.5 and y < 5:
					k.box("concrete", x - 0.3, h, -edge - 0.7, x + 0.3, h + 3.3, -edge - 0.1)
				_vao_door(x, h, -d, side, y, i)
				if (i + y) % 2 == 0 and y < 4:
					k.box("light", x + 1.2, h + 3.2, -edge - 1.4, x + 1.7, h + 3.25, -edge - 0.9, false)
					if (i + side) % 2 == 0:
						k.omni(Vector3(x + 1.4, h + 2.8, -edge - 1.2), "d5d9c9", 1.5, 8)
	k.home()
	# escadas do chao ao primeiro andar
	k.at(Vector3(-13.0, 0, 6.0), 90)
	k.home()
	k.stairs("concrete", 13.0, 15.0, 0, 1.0, 21, 0.1715, 0.33)
	k.box("concrete", 13.0, 3.25, -7.95, 16.2, 3.6, -5.93)
	k.box("concrete", 12.8, 3.25, -7.95, 13.0, 4.6, -5.93)
	k.box("concrete", 12.8, 3.25, -8.15, 16.0, 4.6, -7.95)
	_street_lamp(0, -7)
	for p: Vector2 in [Vector2(-8, 0), Vector2(8, 0), Vector2(8, -14), Vector2(-8, -14), Vector2(0, -3)]:
		k.point(p.x, p.y)
	k.point(14.0, 2.4)
	k.point(8, 2.4)
	k.point(14.2, -6.9, 3.6)
	k.root.links.append(Vector2i(5, 7))
	k.point(18.5, -6.9, 3.6)
	k.point(18.5, 3.0, 3.6)
	for x: float in [-14.0, -5.0, 4.0, 13.0, 18.5]:
		k.point(x, 11.0, 3.6)
	k.root.people = 4


func _vao_door(x: float, h: float, z: float, side: int, y: int, i: int) -> void:
	# erro: uma porta, na galeria em frente, foi posta deitada
	if side == 0 and y == 1 and i == 3:
		k.box("metal", x - 1.05, h + 0.6, z, x + 1.05, h + 1.5, z + 0.06, false)
		return
	k.box("metal", x - 0.45, h, z, x + 0.45, h + 2.1, z + 0.06, false)
	k.box("black", x + 0.3, h + 1.0, z + 0.06, x + 0.34, h + 1.2, z + 0.1, false)


func _labirinto() -> void:
	# referencias 04, 14 e 39: labirinto de concreto, grades sobre os pocos, escadas para olhar de cima
	_air("93a1a1", 14, 80, "8b9da0", 0.44)
	_start(-6.6, 6.6, -14, 4.2)
	k.root.outdoor = true
	k.root.music = {"base": 0.4, "tension": 0.25, "silent": 0.7}
	k.sun("c4d0d0", 0.8, -40, 50)
	var n := 14
	var c := 3.5
	var x0 := -n * c / 2
	k.box("dark", x0 - 12, -0.3, -n * c - 12, -x0 + 12, 0, 14)
	# labirinto perfeito, cavado a partir da entrada, com alguns atalhos
	var open := {}
	var seen := {Vector2i(7, 0): true}
	var stack: Array[Vector2i] = [Vector2i(7, 0)]
	while not stack.is_empty():
		var at: Vector2i = stack.back()
		var ways: Array[Vector2i] = []
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var to := at + d
			if to.x >= 0 and to.y >= 0 and to.x < n and to.y < n and not seen.has(to):
				ways.append(to)
		if ways.is_empty():
			stack.pop_back()
			continue
		var next := ways[k.rng.randi() % ways.size()]
		seen[next] = true
		open[[mini(at.x, next.x), mini(at.y, next.y), at.x != next.x]] = true
		stack.append(next)
	var tall := 2.9
	for i in n + 1:
		for j in n + 1:
			var x := x0 + i * c
			var z := -j * c
			var gate := j == 0 and i == 7
			if i < n and not gate and not (j > 0 and j < n and (open.has([i, j - 1, false]) or k.rng.randf() < 0.07)):
				k.box("concrete", x - 0.25, 0, z - 0.25, x + c + 0.25, tall, z + 0.25)
			if j < n and not (i > 0 and i < n and (open.has([i - 1, j, true]) or k.rng.randf() < 0.07)):
				k.box("concrete", x - 0.25, 0, z - c - 0.25, x + 0.25, tall, z + 0.25)
			if i < n and j < n:
				k.point(x + c / 2, z - c / 2)
				if k.rng.randf() < 0.16:
					for g in 8:
						k.box("black", x + 0.4 * g + 0.35, tall - 0.12, z - c + 0.25, x + 0.4 * g + 0.37, tall - 0.1, z - 0.25, false)
						k.box("black", x + 0.25, tall - 0.12, z - 0.4 * g - 0.35, x + c - 0.25, tall - 0.1, z - 0.4 * g - 0.33, false)
	# na entrada, uma escada com corrimao ate um mirante
	k.box("concrete", -9.0, 0, 5.5, -5.0, 4.2, 9.5)
	k.at(Vector3(-5.0, 0, 7.5), 90)
	k.home()
	k.at(Vector3(2.6, 0, 7.4), 90)
	k.stairs("concrete", -1.2, 1.2, 0, 0, 25, 0.168, 0.304)
	for x: float in [-1.2, 1.14]:
		for i in 13:
			k.box("metal", x, 0.1 + i * 0.336, -0.3 - i * 0.608, x + 0.05, 1.1 + i * 0.336, -0.34 - i * 0.608, false)
		k.prism("metal", x, x + 0.06, [Vector2(0, 1.0), Vector2(0, 1.08), Vector2(-7.6, 5.28), Vector2(-7.6, 5.2)], false)
	k.home()
	for e: Array in [[-9.0, 5.5, -8.95, 9.5], [-9.0, 9.45, -5.0, 9.5], [-9.0, 5.5, -5.0, 5.55]]:
		k.box("metal", e[0], 5.2, e[1], e[2], 5.26, e[3])
		k.shape(Vector3(e[0], 4.2, e[1]), Vector3(e[2], 5.2, e[3]))
	# erro: a outra escada sobe e termina em nada
	k.at(Vector3(12.0, 0, 10.0), 0)
	k.stairs("pale", -0.9, 0.9, 0, 0, 13, 0.2, 0.3)
	for i in 13:
		k.box("amber", -0.9, 0.2 * i + 0.05, -0.3 * i, 0.9, 0.2 * i + 0.14, -0.3 * i + 0.012, false)
	k.home()
	k.box("concrete", x0 - 12.4, 0, -n * c - 12, x0 - 12, 5, 14)
	k.box("concrete", -x0 + 12, 0, -n * c - 12, -x0 + 12.4, 5, 14)
	k.box("concrete", x0 - 12, 0, 14, -x0 + 12, 5, 14.4)
	k.box("concrete", x0 - 12, 0, -n * c - 12.4, -x0 + 12, 5, -n * c - 12)
	k.point(1.75, 2.5)
	k.root.people = 5


# ---------- exteriores

func _cubos() -> void:
	# referencias 00 e 17: apartamentos em cubos de vidro, empilhados fora de prumo, sobre agua parada
	_air("3f6467", 8, 95, "5f878a", 0.42)
	_start(0, 10)
	k.root.outdoor = true
	k.root.music = {"base": 0.6, "plaza": 0.5, "home": 0.4}
	k.sun("b9d4d6", 0.5, -70, 10, false)
	k.mirror_floor("wet", -24, -70, 24, 16)
	k.box("concrete", -2.6, -0.2, -66, 2.6, 0.02, 14)
	k.box("sky", -7, 30, -71, 7, 52, -70.8, false)
	for s: float in [-1.0, 1.0]:
		for i in 9:
			for y in 7:
				var size := k.rng.randf_range(4.2, 5.6)
				var out := k.rng.randf_range(0.0, 2.6) + y * 0.35
				var x := s * (12.8 - out)
				var z := 6.0 - i * 8.0 + k.rng.randf_range(-1.2, 1.2)
				_cube(x, 0.05 + y * 5.0, z, size, s, y < 4 and k.rng.randf() < 0.5, s < 0 and i == 3 and y == 1)
	# barreiras: a agua nao se atravessa
	for s: float in [-1.0, 1.0]:
		k.shape(Vector3(s * 7.6, 0, -70), Vector3(s * 7.9, 4, 16))
	k.shape(Vector3(-24, 0, 16), Vector3(24, 4, 16.3))
	k.shape(Vector3(-24, 0, -66.3), Vector3(24, 4, -66))
	for i in 8:
		k.point(-1.2 if i % 2 else 1.2, 8 - i * 9.5)
	k.root.people = 5


func _cube(x: float, y: float, z: float, a: float, s: float, lit: bool, odd: bool) -> void:
	var h := a * 0.86
	var x1 := x + s * a
	var r := 0.09
	k.box("dark", x, y, z - a / 2, x1, y + 0.14, z + a / 2, false)
	k.box("dark", x, y + h, z - a / 2, x1, y + h + 0.14, z + a / 2, false)
	for cx: float in [x, x1]:
		for cz: float in [z - a / 2, z + a / 2]:
			k.box("black", cx - r / 2, y, cz - r / 2, cx + r / 2, y + h, cz + r / 2, false)
	k.box("glass", x + s * 0.02, y + 0.14, z - a / 2, x + s * 0.04, y + h, z + a / 2, false)
	k.box("glass", x, y + 0.14, z + a / 2, x1, y + h, z + a / 2 + 0.02, false)
	# erro: entre os cubos ambar, um aceso de branco
	if lit or odd:
		var glow := "light" if odd else "lit"
		k.box(glow, x1 - s * 0.6, y + 0.14, z - a / 2 + 0.2, x1 - s * 0.5, y + h, z + a / 2 - 0.2, false)
		k.box(glow, x + s * 0.8, y + h - 0.06, z - a / 2 + 0.5, x1 - s * 1.0, y + h, z + a / 2 - 0.5, false)
		k.box("wood", x1 - s * 1.6, y + 0.14, z - 0.9, x1 - s * 0.8, y + 0.6, z + 0.9, false)
		if y < 6:
			k.omni(Vector3(x + s * a * 0.5, y + h * 0.7, z), "dbe6e6" if odd else "e09a50", 1.0, a * 1.15)
		if k.rng.randf() < 0.6:
			_figure(x + s * 0.9, y + 0.14, z + k.rng.randf_range(-1.2, 1.2))
	else:
		k.box("pane", x1 - s * 0.6, y + 0.14, z - a / 2 + 0.2, x1 - s * 0.5, y + h, z + a / 2 - 0.2, false)


## Vulto de longe: so um recorte.
func _figure(x: float, y: float, z: float) -> void:
	for f: float in [-0.09, 0.09]:
		k.box("black", x - 0.07, y, z + f - 0.07, x + 0.07, y + 0.85, z + f + 0.07, false)
	k.box("black", x - 0.11, y + 0.85, z - 0.2, x + 0.11, y + 1.45, z + 0.2, false)
	k.post("black", x, z, 0.1, y + 1.5, y + 1.74, 6)


## Fachada de vaos repetidos virada para +Z, a partir do canto (x, y). kind: "grid", "round", "octagon"
func _facade(kind: String, x: float, y: float, cols: int, rows: int, w: float, h: float, mat := "concrete", glass := "pane") -> void:
	for i in cols:
		for j in rows:
			var wall := Rect2(x + i * w, y + j * h, w, h)
			var gap := wall.grow_individual(-w * 0.12, -h * 0.14, -w * 0.12, -h * 0.14)
			match kind:
				"grid":
					k.hole(mat, wall, gap, 0.02, 0, 0.7, 0.0)
				"round":
					k.hole(mat, wall, wall.grow_individual(-w * 0.14, -h * 0.1, -w * 0.14, -h * 0.1), minf(w, h) * 0.26, 0, 0.9, 0.12, 4)
				"octagon":
					k.hole(mat, wall, wall.grow_individual(-w * 0.1, -h * 0.12, -w * 0.1, -h * 0.2), h * 0.26, 0, 0.5, 0.16, 1)
	k.box(glass, x, y, -1.0, x + cols * w, y + rows * h, -0.72, false)


func _avenida() -> void:
	# referencias 30 (rua), 06, 10, 11, 16, 17, 20, 23, 25, 26 e 35 (predios)
	_air("7f8b7c", 10, 105, "8a988c", 0.42)
	_start(1.0, 10)
	k.root.outdoor = true
	k.root.puffs = true
	k.root.music = {"base": 0.7, "street": 1.0}
	k.sun("bcc8b6", 0.6, -32, 160)
	k.box("dark", -60, -0.3, -150, 60, 0, 24)
	for i in 14:
		k.box("line", -0.08, 0, 16 - i * 11.0, 0.08, 0.008, 11 - i * 11.0, false)
	for s: float in [-1.0, 1.0]:
		k.box("concrete", s * 6.5, 0, -118, s * 13, 0.06, 24)
		for i in 7:
			var z := 12.0 - i * 19.0
			k.post("black", s * 7.2, z, 0.08, 0, 8.6, 6, 0.05, true)
			k.box("black", s * 7.2 - 0.7, 8.6, z - 0.16, s * 7.2 + 0.7, 8.74, z + 0.16, false)
	# oeste
	k.at(Vector3(-13, 0, 24), 90)
	k.box("concrete", 0, 0, -9, 29, 19.2, -1)
	_facade("grid", 0, 0, 7, 6, 4.1, 3.2)
	for i in 14:
		k.box("white", 0.9 + (i * 5 % 7) * 4.1, (i * 3 % 6) * 3.2 + 0.5, -0.5, 1.6 + (i * 5 % 7) * 4.1, (i * 3 % 6) * 3.2 + 1.0, -0.15, false)
	k.at(Vector3(-13, 0, -10), 90)
	k.box("pale", 0, 0, -8, 18, 17.6, -0.95)
	_facade("octagon", 0, 0, 3, 4, 6, 4, "pale")
	for j in 5:
		k.prism("pale", 0, 18, [Vector2(0, j * 4 - 0.7 + 1.1), Vector2(0, j * 4 + 0.7), Vector2(0.9, j * 4 + 0.5), Vector2(0.9, j * 4 - 0.1)] if j else [Vector2(0, 0), Vector2(0, 0.6), Vector2(0.5, 0.5), Vector2(0.5, 0)])
	k.home()
	_tower_slab(-22, -40)
	_tower_futuro(-17.5, -60)
	_tower_cubes(-22, -82)
	# leste
	k.at(Vector3(13, 0, -20), -90)
	k.box("pale", 0, 0, -9, 44, 16.4, -1.2)
	_facade("round", 0, 4.4, 11, 3, 4, 4, "pale")
	k.box("pale", 0, 0, -1.2, 44, 1.2, 0)
	_facade("round", 0, 1.2, 11, 1, 4, 3.2, "pale")
	k.home()
	_tower_fins(22, -40)
	_tower_corner(19, -58)
	_block_flats(18.5, -80)
	# no fim, atravessado: o predio em degraus. erro: ele e o unico predio com cor
	k.at(Vector3(0, 0, -118))
	for i in 8:
		var w := 5.6
		var x := -24 + i * w
		var floors := i + 2
		k.box("amber_dim", x, 6.4 if i in [4] else 0.0, -9, x + w, floors * 3.2, 0)
		if i == 4:
			k.box("amber_dim", x, 0, -9, x + 0.7, 6.4, 0)
			k.box("amber_dim", x + w - 0.7, 0, -9, x + w, 6.4, 0)
		for j in floors:
			if i == 4 and j < 2:
				continue
			for q in 2:
				k.box("pane", x + 0.6 + q * 2.6, j * 3.2 + 0.9, 0, x + 2.2 + q * 2.6, j * 3.2 + 2.3, 0.04, false)
	k.home()
	for e: Array in [[-60, -128, 60, -127], [-13.4, 24, 13.4, 24.4], [-60, -128, -59, 24], [59, -128, 60, 24]]:
		k.shape(Vector3(e[0], 0, e[1]), Vector3(e[2], 6, e[3]))
	for i in 9:
		k.point(-9.5, 14 - i * 13.0, 0.06)
		k.point(9.5, 14 - i * 13.0, 0.06)
		if i % 3 == 1:
			k.point(0, 14 - i * 13.0)
	k.root.people = 6


## 16: torre alta de quatro asas
func _tower_slab(x: float, z: float) -> void:
	k.at(Vector3(x, 0, z))
	k.box("concrete", -5, 0, -5, 5, 5, 5)
	for a in 4:
		k.at(Vector3(x, 0, z), a * 90)
		k.box("concrete", -6, 5, 2.5, -1.2, 58, 6)
		k.box("concrete", 1.2, 5, 2.5, 6, 58, 6)
		k.box("dark", -1.2, 5, 2.5, 1.2, 60, 4.2, false)
		for i in 17:
			for w: float in [-5.4, -3.2, 1.7, 3.9]:
				k.box("pane", w, 6 + i * 3.0, 6.0, w + 1.5, 7.4 + i * 3.0, 6.03, false)
	k.at(Vector3(x, 0, z))
	k.box("concrete", -3, 58, -3, 3, 62, 3, false)
	k.home()


## 06: torre pequena de volumes arredondados
func _tower_futuro(x: float, z: float) -> void:
	k.at(Vector3(x, 0, z), 90)
	k.box("white", -4.2, 0, -4, -1.6, 19, 2)
	k.box("black", -1.7, 1, 0.5, -1.3, 18, 1.8, false)
	k.box("white", -1.6, 0, -4, 3.6, 17, 0.4)
	for f: Array in [[3.0, 3.4, 2.6], [7.0, 3.0, 2.0], [10.8, 3.8, 3.2], [14.4, 4.0, 3.6]]:
		k.frustum("white", Rect2(-1.6, -1, f[1] + 1.0, f[2] + 0.4), f[0] - 0.6, Rect2(-1.6, -1, f[1] + 1.6, f[2] + 1.0), f[0])
		k.box("white", -1.6, f[0], -1, f[1], f[0] + 0.8, f[2])
		k.box("lit" if f[0] == 3.0 else "pane", -1.5, f[0] + 0.8, -1, f[1] - 0.25, f[0] + 1.9, f[2] - 0.25, false)
		k.box("white", -1.6, f[0] + 1.9, -1, f[1], f[0] + 2.3, f[2])
	k.box("metal", -0.6, 17, -3, 1.6, 18.2, -1, false)
	k.box("metal", 2.0, 5.6, 0.4, 2.8, 6.2, 0.8, false)
	k.home()


## 17: cubos de concreto empilhados
func _tower_cubes(x: float, z: float) -> void:
	for y in 11:
		for i in 4:
			var o := Vector2(-2.2 if i % 2 else 2.2, -2.2 if i < 2 else 2.2) + Vector2(k.rng.randf_range(-1, 1), k.rng.randf_range(-1, 1)) * 0.9
			k.at(Vector3(x + o.x, y * 3.7, z + o.y), [0.0, 90.0, 180.0, 270.0][k.rng.randi() % 4])
			k.hole("concrete", Rect2(-2.1, 0, 4.2, 3.7), Rect2(-1.3, 0.8, 2.6, 2.0), 0.02, 2.4, 0.6, 0, 1)
			k.box("pane", -1.4, 0.7, 1.7, 1.4, 2.9, 1.8, false)
			k.box("concrete", -2.1, 0, -2.1, 2.1, 3.7, 1.75, y < 2)
			for e: Array in [[-2.1, 0.0, 2.1, 0.02], [-2.1, 3.68, 2.1, 3.7]]:
				k.box("concrete", e[0], e[1], 1.75, e[2], e[3], 2.4, false)
			for e: float in [-2.1, 2.08]:
				k.box("concrete", e, 0, 1.75, e + 0.02, 3.7, 2.4, false)
	k.home()


## 20: torre de quinas com abas
func _tower_fins(x: float, z: float) -> void:
	k.at(Vector3(x, 0, z), 45)
	k.box("pale", -4, 0, -4, 4, 50, 4)
	k.at(Vector3(x, 0, z))
	for i in 15:
		k.frustum("pale", Rect2(-4.6, -4.6, 9.2, 9.2), 3.0 + i * 3.2, Rect2(-6.6, -6.6, 13.2, 13.2), 3.5 + i * 3.2)
	k.home()


## 11: bloco de quina, vao escuro com luzes pequenas
func _tower_corner(x: float, z: float) -> void:
	k.at(Vector3(x, 0, z), -40)
	k.box("dark", -4, 0, -5, 4, 3, 5)
	k.box("concrete", -5, 3, -6, 5, 23, 5.2)
	k.hole("concrete", Rect2(-5, 3, 10, 20), Rect2(-4.2, 4.2, 8.4, 17.6), 0.02, 6, 0.8)
	k.box("pane", -4.4, 4, 5.2, 4.4, 22, 5.24, false)
	for i in 4:
		k.box("dark", -4.3, 6.6 + i * 4.2, 5.2, 4.3, 7.1 + i * 4.2, 5.8, false)
		for q in 2:
			k.box("lamp", -2 + q * 4, 6.5 + i * 4.2, 5.5, -1.85 + q * 4, 6.58 + i * 4.2, 5.65, false)
	k.home()


## 35: predio de apartamentos com varandas acesas
func _block_flats(x: float, z: float) -> void:
	k.at(Vector3(x, 0, z), -90)
	k.box("white", -6, 0, -8, 6, 17, -0.02)
	for j in 5:
		for i in 2:
			var a := -5.4 + i * 6.2
			var lit := i == 0 and j in [1, 2, 3]
			k.box("lit" if lit else "pane", a, j * 3.3 + 0.7, 0.0, a + 4.4, j * 3.3 + 2.8, 0.03, false)
			k.box("white", a - 0.2, j * 3.3 + 0.3, 0, a + 4.6, j * 3.3 + 0.5, 1.4, false)
			k.box("white", a - 0.2, j * 3.3 + 0.5, 1.3, a + 4.6, j * 3.3 + 1.3, 1.4, false)
		k.box("metal", -0.7, j * 3.3 + 1.4, 0, 0.1, j * 3.3 + 2.0, 0.4, false)
	k.box("white", -5, 17, -6, -1, 19.4, -2, false)
	k.home()


func _estacionamento() -> void:
	# referencias 21 e 37: patio de carros ao anoitecer, lojas acesas, paredoes e frestas de ceu
	_air("56636f", 14, 260, "7c8c9b", 0.7)
	_start(2, 13)
	k.root.outdoor = true
	k.root.music = {"base": 0.5, "street": 0.5, "edge": 0.5}
	k.sun("9fb0bf", 0.35, -30, 170)
	k.box("dark", -46, -0.3, -110, 46, 0, 22)
	for row in 4:
		for i in 16:
			var x := -34.0 + i * 3.0
			var z := 6.0 - row * 9.0
			k.box("line", x - 0.05, 0, z - 2.5, x + 0.05, 0.008, z + 2.5, false)
			# erro: todos os carros olham para as lojas, menos um
			if i < 15 and k.rng.randf() < 0.45 and not (row == 0 and i in [11, 12]):
				_car(x + 1.5, z, 180.0 if row == 1 and i in [12, 13] and not k.root.has_meta("odd") else 0.0)
				if row == 1 and i in [12, 13]:
					k.root.set_meta("odd", true)
	k.root.remove_meta("odd")
	# lojas: vitrines sem nome
	k.box("dark", -40, 0, -46, 40, 4.4, -34)
	for i in 10:
		var x := -38.0 + i * 7.8
		var on: String = ["lit", "pane", "light", "pane", "pane"][i % 5]
		k.box(on, x, 0.4, -34, x + 5.6, 2.6, -33.95, false)
		k.box("line" if on == "light" else ("lamp" if on == "lit" else "metal"), x - 0.4, 3.0, -34, x + 6.0, 3.6, -33.8, false)
		for q in 4:
			k.box("black", x + q * 1.87 - 0.04, 0.0, -34, x + q * 1.87 + 0.04, 2.6, -33.88, false)
		if on != "pane":
			k.omni(Vector3(x + 2.8, 1.9, -31.6), "e09a50" if on == "lit" else "d3e0e6", 1.4, 9)
	# morros de concreto, viaduto e torres com o ceu entre elas
	k.frustum("deep", Rect2(-46, -74, 34, 28), 0, Rect2(-46, -70, 28, 20), 13)
	k.frustum("deep", Rect2(8, -74, 38, 28), 0, Rect2(12, -70, 34, 20), 17)
	k.box("dark", -46, 17, -84, 46, 18.4, -80, false)
	for x: float in [-9.0, -2.0, 5.0]:
		k.box("dark", x, 0, -83, x + 1.0, 17, -81, false)
	k.box("sky", -30, 0, -111, 30, 92, -110.6, false)
	for t: Array in [[-46.0, -14.0], [-10.5, -4.0], [-1.0, 7.5], [16.0, 46.0]]:
		k.box("deep", t[0], 0, -108, t[1], 92, -96, false)
	for s: float in [-1.0, 1.0]:
		for y in 22:
			for i in 7:
				if k.rng.randf() < 0.8:
					k.box("pane" if k.rng.randf() < 0.96 else "lit", s * (18 + i * 3.6), 26 + y * 2.9, -96, s * (19.6 + i * 3.6), 27.4 + y * 2.9, -95.9, false)
	# 37: edificio-garagem aceso
	k.at(Vector3(-46, 0, -8), 90)
	for j in 5:
		k.box("concrete", -20, j * 3.2 + 2.9, 0, 20, j * 3.2 + 3.9, 8)
		k.box("light", -17, j * 3.2 + 2.8, 4, 17, j * 3.2 + 2.88, 4.1, false)
		k.box("dark", -20, j * 3.2, 0, 20, j * 3.2 + 2.9, 0.2, j == 0)
		for i in 6:
			k.box("concrete", -20 + i * 7.8, j * 3.2, 7, -19 + i * 7.8, j * 3.2 + 3.2, 8, false)
		if j < 3:
			k.omni(Vector3(-8, j * 3.2 + 2.2, 6), "bcd3cc", 0.8, 9)
			k.omni(Vector3(8, j * 3.2 + 2.2, 6), "bcd3cc", 0.8, 9)
	k.home()
	k.shape(Vector3(-38.3, 0, -30), Vector3(-38, 5, 14))
	for e: Array in [[-46, 22, 46, 22.4], [-46.4, -110, -46, 22], [40, -34, 40.4, 22]]:
		k.shape(Vector3(e[0], 0, e[1]), Vector3(e[2], 6, e[3]))
	for l: Vector2 in [Vector2(-12, 1.5), Vector2(14, -16.5)]:
		_street_lamp(l.x, l.y, 0)
	for i in 6:
		for z: float in [10.5, 1.5, -7.5, -16.5, -28.0]:
			k.point(-25.0 + i * 9.0, z)
	k.root.people = 6


func _poplar(x: float, z: float, h: float) -> void:
	k.post("bark", x, z, 0.16, 0, 2.0, 6, 0.13, true)
	var prev := 0.12
	for i in 11:
		var t := (i + 1) / 11.0
		var r := h * 0.095 * pow(sin(PI * pow(t, 0.6) * 0.97), 0.7) * k.rng.randf_range(0.86, 1.1) + 0.03
		k.post("leaf", x, z, prev, 0.7 + (h - 0.7) * (t - 1 / 11.0), 0.7 + (h - 0.7) * t, 8, r)
		prev = r
	# folhagem solta, para a borda nao ser lisa
	for i in 34:
		var t := k.rng.randf_range(0.08, 0.9)
		var a := k.rng.randf() * TAU
		var r := h * 0.095 * pow(sin(PI * pow(t, 0.6) * 0.97), 0.7)
		k.post("leaf", x + cos(a) * r, z + sin(a) * r, 0.2, 0.7 + (h - 0.7) * t, 1.7 + (h - 0.7) * t, 4, 0.01)


func _willow(x: float, z: float) -> void:
	k.post("bark", x, z, 0.4, 0, 3.6, 7, 0.28, true)
	k.post("leaf", x, z, 1.2, 4.9, 5.7, 9, 2.6)
	k.post("leaf", x, z, 2.6, 5.7, 6.7, 9, 2.1)
	k.post("leaf", x, z, 2.1, 6.7, 7.4, 9, 0.7)
	# ramos que caem ate quase o chao, em cortinas
	for i in 150:
		var a := i * 2.399
		var r := 1.0 + 1.9 * sqrt(i / 150.0)
		var p := Vector3(x + cos(a) * r, 6.6 - r * 0.35, z + sin(a) * r)
		var low := k.rng.randf_range(0.7, 3.0)
		var out := Vector3(cos(a), 0, sin(a))
		var w := Vector3(-sin(a), 0, cos(a)) * 0.13
		var knee := p + out * 0.55 + Vector3.DOWN * 1.1
		var tip := Vector3(knee.x, low, knee.z) + out * 0.15
		for f: float in [1.0, -1.0]:
			k.face("leaf", [p - w, p + w, knee + w * 1.2, knee - w * 1.2], (out + Vector3.UP * 0.4) * f)
			k.face("leaf", [knee - w * 1.2, knee + w * 1.2, tip + w * 0.3, tip - w * 0.3], out * f)


func _brick_house(x: float, z: float, yaw: float, door: bool, lit: bool) -> void:
	k.at(Vector3(x, 0, z), yaw)
	k.box("brick", -4, 0, -5, 4, 2.9, 0)
	k.box("dark", -4.4, 2.9, -5.4, 4.4, 3.1, 0.5)
	k.box("lit" if lit else "pane", 1.0, 1.0, 0, 2.6, 2.2, 0.03, false)
	for f: Array in [[0.94, 0.94, 2.66, 1.0], [0.94, 2.2, 2.66, 2.26], [1.77, 1.0, 1.83, 2.2]]:
		k.box("white", f[0], f[1], 0, f[2], f[3], 0.06, false)
	# erro: uma das casas nao tem porta
	if door:
		_door(-2.0, 0.0, 0.95, 2.1, "wood")
	k.home()


func _vila() -> void:
	# referencia 09: caminho de lajes molhadas, choupos, salgueiro, casas de tijolo, um poste, chuva
	_air("5a6765", 8, 62, "7c8f8c", 0.42)
	_start(-0.6, 9)
	k.root.outdoor = true
	k.root.puffs = true
	k.root.music = {"base": 0.6, "street": 0.4, "home": 0.6}
	k.sun("a9b9b8", 0.5, -50, 30)
	k.box("grass", -26, -0.3, -72, 26, 0, 16)
	for i in 44:
		for c in 3:
			var x := -1.8 + c * 1.2 + (0.3 if i % 2 else 0.0)
			var z := 14.0 - i * 1.95
			k.box("metal" if k.rng.randf() < 0.3 else "concrete", x, 0, z - 1.88, x + 1.13, 0.025 + k.rng.randf() * 0.012, z, false)
	for i in 5:
		_brick_house(6.8, 2.0 - i * 13.0, -90, i != 2, i == 1)
	for i in 9:
		_poplar(-4.6 - (i % 2) * 1.3, 6.0 - i * 7.6, k.rng.randf_range(9.0, 13.0))
	for z: float in [-5.0, -34.0]:
		_willow(5.6, z)
	for i in 8:
		_poplar(-14 - (i % 3) * 3.0, 4 - i * 9.0, k.rng.randf_range(8.0, 12.0))
		_poplar(17 + (i % 2) * 3.0, 0 - i * 9.0, k.rng.randf_range(8.0, 12.0))
	for i in 420:
		var x := k.rng.randf_range(-13, 13)
		if absf(x) < 2.6 or x > 6.0:
			x = k.rng.randf_range(-13, -2.6)
		var z := k.rng.randf_range(-66, 14)
		var h := k.rng.randf_range(0.25, 0.75)
		k.post("leaf", x, z, 0.035, 0, h, 3, 0.002)
	_street_lamp(2.7, 0.5, 0)
	_street_lamp(2.7, -28, 0)
	for e: Array in [[-26, 16, 26, 16.4], [-26, -72.4, 26, -72], [-26.4, -72, -26, 16], [26, -72, 26.4, 16]]:
		k.shape(Vector3(e[0], 0, e[1]), Vector3(e[2], 6, e[3]))
	# chuva: riscos finos em volta de quem anda
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 900
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.visibility_aabb = AABB(Vector3(-16, -12, -16), Vector3(32, 20, 32))
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 0.5, 13)
	p.direction = Vector3(0.12, -1, 0.05)
	p.spread = 1.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 11.0
	rain.process_material = p
	var drop := BoxMesh.new()
	drop.size = Vector3(0.008, 0.38, 0.008)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.83, 0.83, 0.32)
	drop.material = m
	rain.draw_pass_1 = drop
	rain.position = Vector3(0, 8, 0)
	k.root.add_child(rain)
	for i in 9:
		k.point(-0.6 if i % 2 else 0.8, 10 - i * 9.0)
	k.root.people = 4
