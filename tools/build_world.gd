extends Node
## Gera scenes/world.tscn. Rode: godot --headless --path . res://tools/build_world.tscn
## Depois de gerada, a cena e editavel no editor. Rodar de novo SOBRESCREVE as edicoes.

var root := City.new()
var mats := {}


func _ready() -> void:
	root.name = "World"
	_materials()
	_environment()
	_kitnet()
	_street()
	_plaza()
	_edge()
	_player()
	if ResourceLoader.exists("res://scenes/things.tscn"): # o que se carrega, por tools/build_things.tscn
		root.add_child(load("res://scenes/things.tscn").instantiate())
	_own(root)
	var ps := PackedScene.new()
	assert(ps.pack(root) == OK)
	print("salvo: ", error_string(ResourceSaver.save(ps, "res://scenes/world.tscn")))
	root.free()
	get_tree().quit()


func _own(n: Node) -> void:
	for c in n.get_children():
		if c.owner == null:
			c.owner = root
			if c.scene_file_path == "":
				_own(c)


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
	mats[n] = m


func _materials() -> void:
	_mat("wall", "plaster", "93a09f", 0.5)
	_mat("floor", "floor", "857d72", 0.55)
	_mat("tile", "tile", "8b9998", 2.5)
	_mat("ceiling", "", "8f9b9a", 1)
	_mat("concrete", "concrete", "82908e", 0.333)
	_mat("ground", "concrete", "6f7d7b", 0.5)
	_mat("band", "concrete", "93a19f", 0.333)
	_mat("inlay", "", "4b5958", 1)
	_mat("pane", "", "1a2526", 1, 0.3)
	_mat("pane_lit", "", "6d7f80", 1)
	_mat("book_a", "", "3d5051", 1)
	_mat("book_b", "", "596b6f", 1)
	_mat("book_c", "", "8b9998", 1)
	_mat("water", "", "6f8f92", 1, 0.08)
	_mat("glass", "", "a9bcbe", 1, 0.05)
	mats.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats.glass.albedo_color.a = 0.16
	mats.pane_lit.emission_enabled = true
	mats.pane_lit.emission = Color("5f7374")


func _box(p: Node, n: String, from: Vector3, to: Vector3, mat: String, solid := true) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var b := BoxMesh.new()
	b.size = (to - from).abs()
	b.material = mats[mat]
	mi.mesh = b
	mi.position = (from + to) / 2
	p.add_child(mi, true)
	if solid:
		var s := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b.size
		c.shape = sh
		s.add_child(c)
		mi.add_child(s)


## Parede ao longo de X (ou Z) com vaos [inicio, fim, base, topo]
func _wall(p: Node, n: String, axis_x: bool, a: float, b: float, at: float, h: float, holes: Array, mat := "wall", thick := 0.12) -> void:
	var v := func(u: float, y: float, s: float) -> Vector3:
		return Vector3(u, y, at + s * thick / 2) if axis_x else Vector3(at + s * thick / 2, y, u)
	var u := a
	for o: Array in holes:
		_box(p, n, v.call(u, 0, -1), v.call(o[0], h, 1), mat)
		if o[2] > 0:
			_box(p, n, v.call(o[0], 0, -1), v.call(o[1], o[2], 1), mat)
		_box(p, n, v.call(o[0], o[3], -1), v.call(o[1], h, 1), mat)
		u = o[1]
	_box(p, n, v.call(u, 0, -1), v.call(b, h, 1), mat)


func _model(p: Node, file: String, pos: Vector3, yaw := 0.0, col := Vector3.ZERO, script: Script = null, props := {}) -> Node3D:
	var b := StaticBody3D.new()
	b.name = file.to_pascal_case()
	if script:
		b.set_script(script)
	for k: String in props:
		b.set(k, props[k])
	b.position = pos
	b.rotation.y = yaw
	p.add_child(b, true)
	b.add_child(load("res://assets/models/%s.glb" % file).instantiate())
	if col != Vector3.ZERO:
		var c := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = col
		c.shape = sh
		c.position.y = col.y / 2
		b.add_child(c)
	return b


func _lamp(p: Node, pos: Vector3, color: String, energy: float, reach: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(color)
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadow
	p.add_child(l, true)
	return l


func _environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "Environment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("546b69")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8ba0a3")
	e.ambient_light_energy = 0.44
	e.fog_enabled = true
	e.fog_light_color = Color("546b69")
	e.fog_sky_affect = 0.0
	we.environment = e
	root.add_child(we)
	var d := DirectionalLight3D.new()
	d.name = "Overcast"
	d.rotation_degrees = Vector3(-58, 28, 0)
	d.light_color = Color("b4c4c6")
	d.light_energy = 0.62
	d.shadow_enabled = true
	d.shadow_opacity = 0.75
	d.shadow_blur = 2.5
	d.directional_shadow_max_distance = 45
	root.add_child(d)


func _kitnet() -> void:
	var k := Node3D.new()
	k.name = "Kitnet"
	root.add_child(k)
	var h := 2.6
	_box(k, "FloorLiving", Vector3(0, -0.1, 2.5), Vector3(7.2, 0, 6), "floor")
	_box(k, "FloorBath", Vector3(0, -0.1, 0), Vector3(2.3, 0, 2.5), "tile")
	_box(k, "Ceiling", Vector3(-0.1, h, -0.1), Vector3(7.3, h + 0.15, 6), "ceiling")
	_wall(k, "Front", true, -0.13, 7.33, 6, h, [[1.0, 1.9, 0, 2.1], [2.9, 3.4, 0.7, 2.2], [5.3, 5.9, 0.6, 2.2]], "wall", 0.24)
	_wall(k, "Back", true, 2.36, 7.2, 2.44, h, [])
	_wall(k, "BathDoor", true, 0, 2.36, 2.44, h, [[1.2, 2.1, 0, 2.1]])
	_wall(k, "BathBack", true, 0, 2.36, -0.06, h, [], "tile")
	_wall(k, "West", false, 0, 6, -0.06, h, [])
	_wall(k, "BathEast", false, 0, 2.4, 2.36, h, [], "tile")
	_wall(k, "BedDoor", false, 2.5, 6, 4.2, h, [[3.4, 4.3, 0, 2.1]])
	_wall(k, "East", false, 2.4, 6, 7.26, h, [])
	_model(k, "bed", Vector3(6.68, 0, 3.6), 0, Vector3(0.95, 0.5, 2.05))
	_model(k, "wardrobe", Vector3(5.0, 0, 2.78), 0, Vector3(1.22, 2.2, 0.55))
	_model(k, "sofa", Vector3(3.7, 0, 5.05), -PI / 2, Vector3(1.55, 0.5, 0.8), load("res://scripts/usable.gd"), {"item_name": "sofá", "tags": PackedStringArray(["sit"])})
	_model(k, "tv_stand", Vector3(0.28, 0, 4.65), PI / 2, Vector3(1.1, 0.42, 0.5))
	var homes := Houses.new(self)
	homes.tap(_model(k, "kitchenette", Vector3(3.36, 0, 2.82), 0, Vector3(1.5, 0.89, 0.6)), Vector3(-0.35, 1.14, -0.05), 0.24)
	homes.tap(_model(k, "sink", Vector3(0.85, 0, 0.25), 0, Vector3(0.7, 0.9, 0.46)), Vector3(0, 1.04, -0.07), 0.15)
	homes.door(k, Vector3(1.01, 0.01, 6.0), 0.0, true)
	homes.item(k, "apple", "maçã", ["edible"], Vector3(2.75, 0.9, 2.7))
	homes.item(k, "book", "livro", ["readable"], Vector3(6.75, 0.485, 4.3), 0.4)
	homes.item(k, "backpack", "mochila", ["bag"], Vector3(6.75, 0, 4.76))
	homes.item(k, "polaroid", "câmera", ["takes_photos"], Vector3(6.45, 0.485, 4.05), 0.5)
	_model(k, "toilet", Vector3(1.88, 0, 0.34), 0, Vector3(0.38, 0.6, 0.55))
	var use: Script = load("res://scripts/usable.gd")
	_model(k, "kitchen_knife", Vector3(3.45, 0.9, 2.95), 0.2, Vector3(0.34, 0.07, 0.1), use, {"item_name": "faca", "tags": PackedStringArray(["portable", "cuts", "metal"])})
	_model(k, "cup", Vector3(3.95, 0.9, 2.85), 0, Vector3(0.1, 0.1, 0.1), use, {"item_name": "xícara", "tags": PackedStringArray(["portable", "holds_liquid"])})
	# TV
	var tv := _model(k, "tv", Vector3(0.3, 0.42, 4.65), PI / 2, Vector3(0.56, 0.52, 0.42), load("res://scripts/tv.gd"), {"item_name": "tv", "tags": PackedStringArray(["emits_sound", "emits_light", "breakable"])})
	var scr := MeshInstance3D.new()
	scr.name = "Screen"
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.365)
	scr.mesh = q
	scr.position = Vector3(0.004, 0.281, 0.182)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/tv_screen.gdshader")
	scr.material_override = sm
	tv.add_child(scr)
	var tl := _lamp(tv, Vector3(0, 0.35, 0.7), "9fbcc0", 0.7, 4.0)
	tl.name = "Light"
	var au := AudioStreamPlayer3D.new()
	au.name = "Sound"
	au.unit_size = 2.5
	au.volume_db = -4
	tv.add_child(au)
	# espelho
	var mir := Node3D.new()
	mir.set_script(load("res://scripts/mirror.gd"))
	mir.name = "Mirror"
	mir.position = Vector3(0.85, 1.6, 0.035)
	k.add_child(mir)
	_box(mir, "Frame", Vector3(-0.32, -0.42, -0.034), Vector3(0.32, 0.42, -0.004), "ceiling", false)
	var g := MeshInstance3D.new()
	g.name = "Glass"
	var gq := QuadMesh.new()
	gq.size = Vector2(0.6, 0.8)
	g.mesh = gq
	mir.add_child(g)
	_lamp(k, Vector3(2.1, 2.3, 4.4), "a9bcbe", 0.5, 4.5, true).name = "LightLiving"
	_lamp(k, Vector3(5.6, 2.3, 4.6), "a9bcbe", 0.38, 4.0, true).name = "LightBedroom"
	_lamp(k, Vector3(0.95, 2.35, 0.45), "b4c4c6", 0.75, 3.4, true).name = "LightBath"


## Predio de rua: faixas continuas de concreto, pilastras, janelas recuadas e porta no meio.
## Frente em z = 0 (as faixas avancam ate +0.6), largura 14, centrado em x = 0. Um so desenho para a cidade toda.
const FLOOR := 3.1
const GROUND := 2.75
const STREET_FLOORS := 4 ## andares acima do terreo


func _street_mesh(ground: bool, lit: bool) -> ArrayMesh:
	var m := Massing.new()
	var top := GROUND + STREET_FLOORS * FLOOR
	m.box("concrete", Vector3(-7, 0.0 if ground else GROUND, -10), Vector3(7, top, -0.25))
	for f in range(1, STREET_FLOORS + 1):
		var y := GROUND + (f - 1) * FLOOR
		m.box("band", Vector3(-7.25, y - 0.15, -0.6), Vector3(7.25, y + 1.0, 0.6))
		for w: Array in [[-5.05, 2.1], [-1.8, 2.5], [1.8, 2.5], [5.05, 2.1]]:
			m.window(w[0], w[1], y + 1.0, y + FLOOR - 0.35, -0.25, lit)
		for x: Array in [[-7.0, -6.1], [-4.0, -3.05], [-0.55, 0.55], [3.05, 4.0], [6.1, 7.0]]:
			m.box("concrete", Vector3(x[0], y + 1.0, -0.3), Vector3(x[1], y + FLOOR - 0.15, 0.05))
		m.box("concrete", Vector3(-7, y + FLOOR - 0.35, -0.3), Vector3(7, y + FLOOR - 0.15, 0.0))
	m.box("band", Vector3(-7.05, top - 0.15, -10), Vector3(7.05, top + 1.0, 0.2))
	if ground:
		m.box("inlay", Vector3(-7, 0, -0.3), Vector3(7, 0.32, 0.06))
		for w: Array in [[-5.05, 2.1], [-2.35, 1.3], [2.35, 1.3], [5.05, 2.1]]:
			m.window(w[0], w[1], 1.15, 2.35, -0.25, lit)
			m.box("concrete", Vector3(w[0] - w[1] / 2, 0.32, -0.3), Vector3(w[0] + w[1] / 2, 1.15, -0.06))
		for x: Array in [[-7.0, -6.1], [-4.0, -3.0], [-1.7, -1.05], [1.05, 1.7], [3.0, 4.0], [6.1, 7.0]]:
			m.box("concrete", Vector3(x[0], 0.32, -0.3), Vector3(x[1], 2.6, 0.05))
		m.box("concrete", Vector3(-7, 2.35, -0.3), Vector3(7, 2.6, 0.0))
		# porta: uma folha lisa e uma de vidro, macaneta e nenhuma fechadura
		m.box("band", Vector3(-1.0, 0.32, -0.3), Vector3(0.0, 2.35, -0.18))
		m.box("pane", Vector3(0.05, 0.32, -0.3), Vector3(1.0, 2.35, -0.2))
		m.box("inlay", Vector3(-0.16, 1.28, -0.2), Vector3(-0.1, 1.42, -0.12))
		for s in 2:
			m.box("concrete", Vector3(-1.1, 0, 0.0), Vector3(1.1, 0.32 - s * 0.16, 0.32 + s * 0.3))
	return m.commit(mats)


func _save_mesh(m: ArrayMesh, n: String) -> ArrayMesh:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/buildings"))
	var path := "res://assets/models/buildings/%s.res" % n
	assert(ResourceSaver.save(m, path) == OK)
	m.take_over_path(path)
	return m


func _put(p: Node, mesh: ArrayMesh, n: String, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	p.add_child(mi, true)
	return mi


## Colisao sem imagem: a forma do predio e bem mais simples que o desenho.
func _solid(p: Node, from: Vector3, to: Vector3, tilt := 0.0) -> void:
	var s := StaticBody3D.new()
	s.name = "Solid"
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = (to - from).abs()
	c.shape = sh
	s.position = (from + to) / 2
	s.rotation.x = tilt
	s.add_child(c)
	p.add_child(s, true)


func _street() -> void:
	var s := Node3D.new()
	s.name = "Street"
	root.add_child(s)
	# em pedacos: cada malha recebe no maximo 8 luzes
	for i in 8:
		var x := -21.0 + 11.5 * i
		_box(s, "Ground%d" % i, Vector3(x, -0.2, 6), Vector3(x + 11.5, 0, 17.4), "ground")
	var homes := Houses.new(self)
	homes.sidewalk(s)
	_box(s, "Inlay", Vector3(-21, 0, 11.3), Vector3(71, 0.006, 11.7), "inlay", false)
	var plain := _save_mesh(_street_mesh(true, false), "street")
	var lit := _save_mesh(_street_mesh(true, true), "street_lit")
	var upper := _save_mesh(_street_mesh(false, false), "street_upper")
	var top := GROUND + STREET_FLOORS * FLOOR
	for k in range(-1, 5):
		var x := 3.5 + 15.0 * k
		var b := Node3D.new()
		b.name = "Block%d" % (k + 2)
		s.add_child(b)
		var mesh := lit if k >= 2 else plain
		if k == 0:
			_box(b, "Left", Vector3(-3.5, 0, -4), Vector3(-0.12, 2.75, 6.1), "concrete")
			_box(b, "Right", Vector3(7.32, 0, -4), Vector3(10.5, 2.75, 6.1), "concrete")
			_box(b, "Behind", Vector3(-0.12, 0, -4), Vector3(7.32, 2.75, -0.13), "concrete")
			_put(b, upper, "Upper", Vector3(x, 0, 6.1))
			_solid(b, Vector3(-3.5, 2.76, -4), Vector3(10.5, top, 6.1))
		elif k == 1:
			_put(b, upper, "North", Vector3(x, 0, 6.1))
			_solid(b, Vector3(x - 7, 2.76, -4), Vector3(x + 7, top, 6.1))
			_box(b, "Behind", Vector3(x - 7, 0, -4), Vector3(x + 7, 2.75, -0.9), "concrete")
			homes.house(s, 4, Vector3(x - 7, 0, 6.1), 0.0, true)
			homes.house(s, 2, Vector3(x, 0, 6.1), 0.0, false)
		else:
			_put(b, mesh, "North", Vector3(x, 0, 6.1))
			_solid(b, Vector3(x - 7, 0, -4), Vector3(x + 7, top, 6.12))
			_solid(b, Vector3(x - 1.1, 0, 6.1), Vector3(x + 1.1, 0.32, 6.72))
		_box(b, "Gap", Vector3(x + 7, 0, -4), Vector3(x + 8, top - 2.0, 5.2), "inlay")
		if k in [-1, 0, 1]:
			_put(b, upper, "South", Vector3(x, 0, 17), PI)
			_solid(b, Vector3(x - 7, 2.76, 17), Vector3(x + 7, top, 27))
			_box(b, "BehindSouth", Vector3(x - 7, 0, 24), Vector3(x + 7, 2.75, 27), "concrete")
			homes.house(s, [5, 0, 3][k + 1], Vector3(x + 7, 0, 17), PI, false)
			if k == -1:
				homes.blank(s, Vector3(x, 0, 17), PI) # aqui atras passa a curva da praca
			else:
				homes.house(s, [1, 6][k], Vector3(x, 0, 17), PI, false)
		else:
			_put(b, mesh, "South", Vector3(x, 0, 17), PI)
			_solid(b, Vector3(x - 7, 0, 16.98), Vector3(x + 7, top, 27))
			_solid(b, Vector3(x - 1.1, 0, 16.38), Vector3(x + 1.1, 0.32, 17))
		_box(b, "GapSouth", Vector3(x + 7, 0, 17.9), Vector3(x + 8, top - 2.0, 27), "inlay")
		if k < 4:
			_model(s, "street_lamp", Vector3(x + 7.5, 0, 9.2), PI / 2 + PI, Vector3(0.15, 3.0, 0.15))
	_model(s, "public_bench", Vector3(12.5, 0, 6.9), 0, Vector3(1.5, 0.46, 0.42)).add_to_group("bench", true)
	_model(s, "public_bench", Vector3(-9.0, 0, 16.2), PI, Vector3(1.5, 0.46, 0.42)).add_to_group("bench", true)
	# bairro silencioso: o unico erro da rua
	_model(s, "chair", Vector3(41.0, 0, 6.75), PI, Vector3(0.45, 0.9, 0.45))


## Praca: arquibancada baixa em volta e, atras, seis andares de varandas em curva.
const PLAZA_R := 24.0
const PLAZA_SIDES := 12
const SEATS := 4
const SEAT_RISE := 0.42
const SEAT_RUN := 0.8
const PLAZA_FLOORS := 6


## Largura de um lado do poligono a `z` metros para dentro (+) ou para fora (-) da fachada.
func _side(z: float) -> float:
	return 2.0 * (PLAZA_R - z) * tan(PI / PLAZA_SIDES)


func _plaza_mesh(stairs: bool, lit: Array, roof: bool) -> ArrayMesh:
	var m := Massing.new()
	var podium := SEATS * SEAT_RISE + 1.3
	for i in SEATS:
		var z := (SEATS - i) * SEAT_RUN
		var w := _side(z) / 2
		m.box("band", Vector3(-w, 0, -0.3), Vector3(w, (i + 1) * SEAT_RISE, z))
	if stairs:
		for i in SEATS * 2 - 1:
			var z := SEATS * SEAT_RUN + 0.4 - i * SEAT_RUN / 2
			m.box("concrete", Vector3(-1.3, 0, 0), Vector3(1.3, (i + 1) * SEAT_RISE / 2, z))
		for x: float in [-1.65, 1.3]:
			var l := SEATS * SEAT_RUN + 0.6
			var h := SEATS * SEAT_RISE
			m.prism("concrete", x, x + 0.35, PackedVector2Array([Vector2(l, 0), Vector2(l, 0.35), Vector2(0, h + 0.55), Vector2(-0.3, h + 0.55), Vector2(-0.3, 0)]))
	# embasamento com vaos escuros
	var wp := _side(-0.3) / 2
	m.box("concrete", Vector3(-wp, 0, -5), Vector3(wp, podium, -0.3))
	for i in 4:
		var x := (i - 1.5) * 3.0
		m.box("pane", Vector3(x - 0.55, SEATS * SEAT_RISE, -0.35), Vector3(x + 0.55, podium - 0.25, -0.28))
	for f in PLAZA_FLOORS:
		var y := podium + f * FLOOR
		var wb := _side(0.0) / 2
		var wi := _side(-2.0) / 2
		m.box("band", Vector3(-wb, y, -2.2), Vector3(wb, y + 1.05, 0.0))
		m.box("concrete", Vector3(-wi, y, -5), Vector3(wi, y + FLOOR, -2.0))
		for i in 6:
			var x := (i - 2.5) * 2.1
			m.window(x, 1.5, y + 1.0, y + FLOOR - 0.5, -2.0, lit.has(Vector2i(i, f)))
		for i in 5:
			var x := (i - 2) * wb / 2.0
			m.box("concrete", Vector3(x - 0.17, y + 1.05, -0.55), Vector3(x + 0.17, y + FLOOR, -0.2))
	var top := podium + PLAZA_FLOORS * FLOOR
	var wt := _side(0.15) / 2
	m.box("band", Vector3(-wt, top, -5), Vector3(wt, top + 0.9, 0.15))
	if roof:
		m.box("concrete", Vector3(-3.2, top + 0.9, -4.2), Vector3(1.4, top + 3.1, -1.4))
	return m.commit(mats)


func _plaza() -> void:
	var p := Node3D.new()
	p.name = "Plaza"
	root.add_child(p)
	var c := City.PLAZA
	_box(p, "Ground", c + Vector3(-27, -0.2, -27), Vector3(-21, 0, c.z + 27), "ground")
	for r: float in [9.0, 16.5]:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = r
		t.outer_radius = r + (0.35 if r < 10.0 else 1.6)
		t.rings = 48
		t.ring_segments = 4
		t.material = mats.inlay
		ring.mesh = t
		ring.name = "Ring"
		# achatado: e um desenho no chao, nao um degrau
		ring.scale.y = 0.02
		ring.position = c + Vector3(0, 0.004, 0)
		p.add_child(ring, true)
	var kinds: Array[ArrayMesh] = [
		_save_mesh(_plaza_mesh(true, [], false), "plaza_stairs"),
		_save_mesh(_plaza_mesh(false, [Vector2i(1, 2), Vector2i(4, 4)], true), "plaza_roof"),
		_save_mesh(_plaza_mesh(false, [Vector2i(3, 1)], false), "plaza_plain"),
	]
	var podium := SEATS * SEAT_RISE + 1.3
	for k in range(1, PLAZA_SIDES):
		var a := TAU * k / PLAZA_SIDES
		var b := _put(p, kinds[[2, 0, 1][k % 3]], "Terrace%d" % k, c + Vector3(cos(a), 0, sin(a)) * PLAZA_R, -a - PI / 2)
		var w := _side(0.0) / 2
		_solid(b, Vector3(-w, 0, -5), Vector3(w, podium + PLAZA_FLOORS * FLOOR, -0.28))
		# a arquibancada e uma rampa para o pe: da para subir andando
		var length := Vector2(SEATS * SEAT_RUN, SEATS * SEAT_RISE).length()
		var slope := atan2(SEAT_RISE, SEAT_RUN)
		var mid := Vector3(0, SEATS * SEAT_RISE / 2, SEATS * SEAT_RUN / 2) - Vector3(0, cos(slope), sin(slope)) * 0.5
		_solid(b, mid - Vector3(w, 0.5, length / 2), mid + Vector3(w, 0.5, length / 2), slope)
	# emenda entre a curva da praca e a rua
	var top := GROUND + STREET_FLOORS * FLOOR
	_box(p, "Corner", Vector3(-20.8, 0, -3), Vector3(-18.4, top, 5.4), "concrete")
	_box(p, "Corner", Vector3(-20.8, 0, 17.6), Vector3(-18.4, top, 26), "concrete")
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		var d := Vector3(cos(a), 0, sin(a))
		_model(p, "public_bench", c + d * 15.0, atan2(-d.x, -d.z), Vector3(1.5, 0.46, 0.42)).add_to_group("bench", true)
	_model(p, "street_lamp", c, 0, Vector3(0.15, 3, 0.15))


func _edge() -> void:
	var e := Node3D.new()
	e.name = "Edge"
	root.add_child(e)
	_model(e, "street_lamp", Vector3(70.3, 0, 11.5), 0, Vector3(0.15, 3, 0.15)).set_meta("lit", true)
	_lamp(e, Vector3(69.45, 4.1, 11.5), "e09a50", 2.2, 9.0).name = "AmberLight"


func _player() -> void:
	var p := Player.new()
	p.name = "Player"
	p.position = Vector3(6.1, 0.02, 5.35)
	p.rotation.y = 0.92
	root.add_child(p)
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.23
	cap.height = 1.72
	c.shape = cap
	c.position.y = 0.87
	p.add_child(c)
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = 62
	cam.near = 0.04
	cam.far = 160
	cam.cull_mask = 1
	cam.position.y = 1.65
	cam.current = true
	p.add_child(cam)
	var b: Node3D = load("res://assets/models/player.glb").instantiate()
	b.name = "Body"
	b.rotation.y = PI
	b.position.z = 0.06
	p.add_child(b)
