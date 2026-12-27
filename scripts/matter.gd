class_name Matter
## De que as coisas sao feitas, e o que acontece quando batem. O material decide, nunca o objeto: vidro estilhaca, louca parte,
## madeira racha, metal amassa, fruta estoura, cera e giz se quebram, borracha, pano e papel aguentam.

## breaks = velocidade da batida, em m/s, que destroi (0 = nunca); dense = 1 e a agua, menos que isso boia.
const KINDS := {
	"vidro": {"breaks": 3.4, "dense": 2.4, "pieces": 16, "sound": "glass", "dust": "c0cfcf"},
	"louça": {"breaks": 3.8, "dense": 2.2, "pieces": 11, "sound": "glass", "dust": "aeb8b5"},
	"madeira": {"breaks": 8.2, "dense": 0.6, "pieces": 9, "sound": "crack", "dust": "7d7466"},
	"plástico": {"breaks": 8.8, "dense": 0.9, "pieces": 8, "sound": "crack", "dust": "8d9a98"},
	"metal": {"breaks": 0.0, "dense": 7.0, "dents": 3.6, "sound": "clink", "dust": "93a19f"},
	"fruta": {"breaks": 6.6, "dense": 0.9, "pieces": 7, "sound": "splat", "dust": "8b8a68", "leaks": "polpa"},
	"massa": {"breaks": 7.4, "dense": 0.5, "pieces": 8, "sound": "splat", "dust": "a39a82"},
	"cera": {"breaks": 5.6, "dense": 0.9, "pieces": 4, "sound": "crack", "dust": "b4b6ae"},
	"giz": {"breaks": 3.0, "dense": 1.4, "pieces": 6, "sound": "crack", "dust": "c2c4bb"},
	"borracha": {"breaks": 0.0, "dense": 0.3, "sound": "bounce", "dust": ""},
	"tecido": {"breaks": 0.0, "dense": 0.7, "sound": "thud", "dust": ""},
	"papel": {"breaks": 0.0, "dense": 0.8, "sound": "page", "dust": ""},
	"carne": {"breaks": 0.0, "dense": 1.02, "sound": "body", "dust": ""},
	"concreto": {"breaks": 0.0, "dense": 2.4, "sound": "thud", "dust": "8d9896"},
}
## Pelo modelo em assets/models; o que nao esta aqui sai do nome dos materiais da malha.
const MADE := {
	"apple": "fruta", "pear": "fruta", "orange": "fruta", "banana": "fruta", "grapes": "fruta", "egg": "fruta", "carrot": "massa", "cheese": "massa",
	"cake_slice": "massa", "biscuit": "massa", "bread": "massa", "bun": "massa", "sandwich": "massa", "ball": "borracha", "sponge": "borracha",
	"cup": "louça", "bowl": "louça", "plate": "louça", "bottle": "vidro", "milk_bottle": "vidro", "liquor": "vidro", "beer": "vidro", "powder": "vidro", "cigarettes": "papel", "lighter": "metal", "gas_can": "metal", "alcohol": "vidro", "axe": "metal", "folded_cloth": "tecido", "polaroid": "plástico", "radio": "plástico",
	"binoculars": "plástico", "juice_box": "papel", "newspaper": "papel", "book": "papel", "cartridges": "papel", "candle": "cera", "chalk": "giz",
	"soap": "cera", "umbrella": "tecido", "tv": "plástico", "toilet": "louça", "sink": "louça", "bathtub": "metal", "table": "louça", "cafe_table": "metal",
	"stall": "madeira", "bed": "madeira", "sofa": "madeira", "wardrobe": "madeira", "shelf_unit": "madeira",
}
const FROM_NAMES := {"madeira": "madeira", "aco": "metal", "lata": "metal", "vidro": "vidro", "osso": "louça", "concreto": "concreto", "papel": "papel", "tecido": "tecido", "lencol": "tecido", "lona": "tecido"}
## O que esta fixo na rua, e como cede: "fell" tomba, "bend" entorta, "smash" vira pedacos.
const PROPS := {
	"mailbox": "fell", "bicycle": "fell", "cafe_table": "fell", "street_lamp": "bend", "street_tree": "bend", "chair": "smash", "stall": "smash",
	"bed": "smash", "tv": "smash", "tv_stand": "smash", "dining_table": "smash", "table": "smash", "sofa": "smash", "bookshelf": "smash", "wardrobe": "smash",
	"coat_rack": "smash", "shelf_unit": "smash", "workbench": "smash", "wood_box": "smash", "floor_lamp": "fell",
}
const TOUGH := 2.6 ## golpes que um movel de madeira aguenta
static var _two_sided := {}


static func of(n: Node) -> String:
	if n.has_meta("made_of"):
		return n.get_meta("made_of")
	var out := ""
	var file := model_of(n)
	if MADE.has(file):
		out = MADE[file]
	else:
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count() if m.mesh else 0:
				var mat := m.mesh.surface_get_material(s)
				if out == "" and mat and FROM_NAMES.has(mat.resource_name):
					out = FROM_NAMES[mat.resource_name]
	if out == "":
		out = "concreto"
	n.set_meta("made_of", out)
	return out


## Nome do .glb que da corpo a isto.
static func model_of(n: Node) -> String:
	for c in n.get_children():
		if c.scene_file_path.ends_with(".glb"):
			return c.scene_file_path.get_file().get_basename()
	return n.get_meta("prop", "")


static func info(n: Node) -> Dictionary:
	return KINDS[of(n)]


static func floats(item: Usable) -> bool:
	return float(info(item).dense) < 1.0 or (item.has_tag("holds_liquid") and not item.full)


# ---------- bater

## Um objeto chegou a esta velocidade contra algo. Verdadeiro se ele acabou ali.
static func land(item: Usable, hit: Dictionary, v: Vector3) -> bool:
	var k := info(item)
	var n: Vector3 = hit.normal
	var into := absf(v.dot(n))
	strike(hit, v.normalized(), item.kilos() * into * (0.35 if item.soft() else 1.0), false)
	if k.has("dents") and into > float(k.dents):
		dent(item, item._middle() + v.normalized() * 0.03, -n, clampf(into * 0.0035, 0.008, 0.05))
		return false
	if float(k.breaks) <= 0.0 or into < float(k.breaks) or item.pouch:
		return false
	shatter(item, hit.position + n * 0.05, v.bounce(n) * 0.3, n)
	return true


## Algo acertou esta superficie com forca. Vidro de janela, louca em cima da mesa, movel, carro: cada um cede do seu jeito.
static func strike(hit: Dictionary, way: Vector3, power: float, shot: bool) -> void:
	var on: Variant = hit.get("collider")
	if not is_instance_valid(on) or not on is Node3D:
		return
	var body := on as Node3D
	if body is Car:
		(body as Car).batter(hit.position, way, 2.2 if shot else power * 0.6, shot)
		return
	if body is Citizen or body is Player:
		return
	if body is Usable:
		blow(body, hit.position, way, 1.0 if shot else power * 0.5, shot)
		return
	if body.get_parent().name.begins_with("Glass") and not body.get_parent().get_parent() is Mirror:
		if shot or power > 0.7:
			_break_glass(body, hit.position, way)
		return
	if body.has_meta("prop"):
		prop(body, hit.position, way, 0.7 if shot else power * 0.5)
	if shot or power > 0.7:
		_break_window(body, hit.position, way, 1.0 if shot else power)


## Golpe num objeto parado: o que e fragil quebra logo; madeira aguenta alguns; metal amassa.
static func blow(item: Usable, at: Vector3, way: Vector3, power: float, shot := false) -> void:
	if item is Fixture or item.has_tag("bag") or not item.visible or item.carried:
		return
	var k := info(item)
	if k.has("dents"):
		if power > 0.4:
			dent(item, at, way, 0.012 + 0.012 * minf(power, 2.0))
			Sfx.play("clink", at, -4.0)
	elif float(k.breaks) > 0.0:
		var harm := float(item.get_meta("harm", 0.0)) + power
		item.set_meta("harm", harm)
		var need := 0.25 if float(k.breaks) < 5.0 else (0.7 if item.has_tag("portable") else TOUGH)
		if harm >= need:
			shatter(item, at, way * (2.4 if shot else 1.5), Vector3.UP)
			return
		if of(item) == "madeira":
			Sfx.play("crack", at, -10.0, "Things", 1.3)
			Wounds.spray(Events.world, at, -way, 6, Color(k.dust))
	if item.has_tag("portable") and not item._flying and power > 0.2:
		item.fly(way * minf(2.6, 0.9 / maxf(item.kilos(), 0.15)) + Vector3.UP * 0.8, item._middle() + Vector3.UP * 0.05)


## O que esta plantado na rua: caixa de correio tomba, poste entorta, barraca se desfaz.
static func prop(body: Node3D, at: Vector3, way: Vector3, power: float) -> void:
	var file := model_of(body)
	var how: String = PROPS.get(file, "")
	var harm := float(body.get_meta("harm", 0.0)) + power
	body.set_meta("harm", harm)
	if how == "" or body.has_meta("fallen"):
		return
	if harm < TOUGH:
		return
	body.set_meta("fallen", true)
	if how == "smash":
		shatter(body, at, way * 2.5, Vector3.UP)
		return
	for c in body.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	dent(body, at, way, 0.05)
	Sfx.play("crash" if of(body) == "metal" else "crack", at, -4.0)
	var flat := Vector3(way.x, 0, way.z).normalized()
	var axis := Vector3.UP.cross(flat).normalized()
	var turn := (PI / 2 - 0.06) if how == "fell" else clampf(harm * 0.12, 0.3, 1.2)
	var from := body.global_basis
	var t := body.create_tween()
	t.tween_method(func(a: float) -> void: body.global_basis = Basis(axis, a) * from, 0.0, turn, 0.55).set_trans(Tween.TRANS_BOUNCE if how == "fell" else Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for l: Light3D in body.find_children("*", "Light3D", true, false):
		l.queue_free()


# ---------- estilhacos

## Parte a propria malha em pedacos e os solta. O que havia dentro vaza; de vidro e louca sobra um caco que corta.
static func shatter(body: Node3D, at: Vector3, v: Vector3, n: Vector3) -> void:
	var world := Events.world as City
	if world == null or body.has_meta("gone"):
		return
	body.set_meta("gone", true)
	var made := of(body)
	var k: Dictionary = KINDS[made]
	var item := body as Usable
	var bits := split(body, k.get("pieces", 6))
	var keep := -1
	if item and made in ["vidro", "louça"] and item.has_tag("portable"):
		var big := 0.0
		for i in bits.size():
			var s := (bits[i][0] as Mesh).get_aabb().size.length()
			if s > big:
				big = s
				keep = i
	for i in bits.size():
		var where: Vector3 = bits[i][1]
		var out := (where - at).normalized() * randf_range(0.4, 1.7) + v * randf_range(0.5, 1.1) + n * randf_range(0.2, 1.1)
		if i == keep:
			_shard(bits[i][0], where, out, made)
		else:
			Debris.toss(bits[i][0], Transform3D(Basis.IDENTITY, where), out)
	Sfx.play(k.sound, at, 1.0)
	if k.dust != "":
		Wounds.spray(world, at, n, 16, Color(k.dust))
	if item:
		if item.full:
			Fluid.burst(at, v + n * 0.5, item.drink if Fluid.COLORS.has(item.drink) else _liquid(item), 1.2)
			Fluid.pour(at + n * 0.1, item.drink if Fluid.COLORS.has(item.drink) else _liquid(item), 0.3)
		if k.has("leaks"):
			Fluid.stain(at - n * 0.04, n, k.leaks, 0.13)
			Fluid.burst(at, n, k.leaks, 0.5)
		Events.add_fact("você", "quebrou", item.item_name, at)
	Events.emit_stimulus("noise", "algo quebrando", at, 14.0 if made in ["vidro", "louça"] else 9.0, body)
	vanish(body)


## Some do mundo como o que acabou na mao, e o que estava em cima cai.
static func vanish(body: Node3D) -> void:
	var world := Events.world as City
	var item := body as Usable
	body.set_meta("gone", true)
	if item:
		world._things.erase(item)
		if item == world.player.held:
			world.player.consume(item)
		item._flying = false
		item._rolling = Vector3.ZERO
		item.set_physics_process(false)
		if item.has_tag("portable"):
			world.town.took(item)
		else:
			for s: Dictionary in world._spots.duplicate():
				if (s.pos as Vector3).distance_to(item.global_position) < 0.5:
					world._spots.erase(s)
			if world.player.seat == item:
				world.player.stand()
		item.carried = true
		item.collision_layer = 0
	else:
		(body as StaticBody3D).collision_layer = 0
	body.visible = false
	world.unsettle(_bounds(body))


## Caixa de tudo o que o corpo desenha, no mundo.
static func _bounds(body: Node3D) -> AABB:
	var out := AABB(body.global_position, Vector3.ZERO)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		out = out.merge(m.global_transform * m.get_aabb())
	return out


static func _liquid(item: Usable) -> String:
	for q: Array in [["leite", "leite"], ["suco", "suco"], ["térmica", "chá"], ["cachaça", "cachaça"], ["cerveja", "cerveja"], ["gasolina", "gasolina"], ["álcool", "álcool"]]:
		if item.item_name.contains(q[0]):
			return q[1]
	return "água"


## O maior caco se pega, e corta.
static func _shard(mesh: Mesh, at: Vector3, v: Vector3, made: String) -> void:
	var u := Usable.new()
	u.name = "Shard"
	u.item_name = "caco de " + made
	u.tags = PackedStringArray(["portable", "cuts"])
	u.mass = 0.05
	u.rootless = true
	u.set_meta("made_of", "metal") # ja quebrou o que tinha de quebrar
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var b := mesh.get_aabb()
	# o lado comprido vira o eixo da lamina
	if b.size.max_axis_index() == 1:
		m.basis = Basis(Vector3.BACK, PI / 2)
	elif b.size.max_axis_index() == 2:
		m.basis = Basis(Vector3.UP, PI / 2)
	m.position = m.basis * -b.get_center() + Vector3(b.size[b.size.max_axis_index()] * 0.3, 0, 0)
	u.add_child(m)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = u.extent().size.max(Vector3.ONE * 0.06)
	c.shape = s
	c.position = u.extent().get_center()
	u.add_child(c)
	u.reach_at = u.extent().get_center()
	Events.world.add_child(u)
	u.global_position = at
	u.fly(v.limit_length(2.5) + Vector3.UP * 0.6, at + Vector3.UP * 0.02)


## [[malha, centro no mundo]]: os triangulos vao para o ponto mais perto entre `n` sorteados. Os grandes se dividem antes.
static func split(root: Node3D, n: int) -> Array[Array]:
	var parts: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		parts.append(root)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.is_visible_in_tree() and m.mesh:
			parts.append(m)
	var tris: Array[Array] = [] ## [a, b, c, material]
	var long := 0.0
	for m in parts:
		long = maxf(long, (m.global_transform * m.get_aabb()).size.length())
	for m in parts:
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			var mat := _both_sides(m.get_active_material(s))
			for i in range(0, idx.size() - 2, 3):
				_halve(tris, m.global_transform * v[idx[i]], m.global_transform * v[idx[i + 1]], m.global_transform * v[idx[i + 2]], mat, long * 0.3, 4)
	if tris.is_empty():
		return []
	var seeds: Array[Vector3] = []
	for i in n:
		var t: Array = tris[randi() % tris.size()]
		seeds.append((t[0] + t[1] + t[2]) / 3.0)
	var groups: Array[Dictionary] = []
	for i in n:
		groups.append({})
	for t in tris:
		var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
		var best := 0
		for i in n:
			if seeds[i].distance_squared_to(mid) < seeds[best].distance_squared_to(mid):
				best = i
		(groups[best].get_or_add(t[3], []) as Array).append(t)
	var out: Array[Array] = []
	for g in groups:
		if g.is_empty():
			continue
		var sum := Vector3.ZERO
		var count := 0
		for mat: Material in g:
			for t: Array in g[mat]:
				sum += t[0] + t[1] + t[2]
				count += 3
		var mid := sum / count
		var mesh := ArrayMesh.new()
		for mat: Material in g:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for t: Array in g[mat]:
				st.set_normal(((t[2] - t[0]) as Vector3).cross(t[1] - t[0]).normalized())
				for q in 3:
					st.add_vertex((t[q] as Vector3) - mid)
			st.set_material(mat)
			st.commit(mesh)
		out.append([mesh, mid])
	return out


static func _halve(out: Array[Array], a: Vector3, b: Vector3, c: Vector3, mat: Material, limit: float, deep: int) -> void:
	var ab := a.distance_to(b)
	var bc := b.distance_to(c)
	var ca := c.distance_to(a)
	var top := maxf(ab, maxf(bc, ca))
	if deep == 0 or top < limit:
		out.append([a, b, c, mat])
	elif top == ab:
		var m := a.lerp(b, randf_range(0.35, 0.65))
		_halve(out, a, m, c, mat, limit, deep - 1)
		_halve(out, m, b, c, mat, limit, deep - 1)
	elif top == bc:
		var m := b.lerp(c, randf_range(0.35, 0.65))
		_halve(out, a, b, m, mat, limit, deep - 1)
		_halve(out, a, m, c, mat, limit, deep - 1)
	else:
		var m := c.lerp(a, randf_range(0.35, 0.65))
		_halve(out, a, b, m, mat, limit, deep - 1)
		_halve(out, m, b, c, mat, limit, deep - 1)


static func _both_sides(m: Material) -> Material:
	if not m is BaseMaterial3D:
		return m
	if not _two_sided.has(m):
		var d := m.duplicate() as BaseMaterial3D
		d.cull_mode = BaseMaterial3D.CULL_DISABLED
		d.uv1_world_triplanar = false
		_two_sided[m] = d
	return _two_sided[m]


# ---------- vidros

static func _shower(at: Vector3, way: Vector3, amount: int, size: float) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.71, 0.71, 0.75)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var side := way.cross(Vector3.UP).normalized()
	for i in amount:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		var turn := randf() * TAU
		for q in 3:
			var a := turn + TAU * q / 3.0 + randf_range(-0.6, 0.6)
			st.add_vertex(Vector3(cos(a), sin(a), 0) * randf_range(0.25, 1.0) * size)
		st.set_material(glass)
		var from := at + side * randf_range(-0.35, 0.35) + Vector3.UP * randf_range(-0.35, 0.35)
		Debris.toss(st.commit(), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), from), way * randf_range(0.2, 2.0) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.8), randf_range(-0.7, 0.7)))
	Sfx.play("glass", at, 3.0)
	Events.emit_stimulus("noise", "vidro quebrando", at, 18.0, null)


## Janela de casa: o vidro inteiro sai, e fica o vao.
static func _break_glass(body: Node3D, at: Vector3, way: Vector3) -> void:
	var pane := body.get_parent() as MeshInstance3D
	if pane == null or not pane.visible:
		return
	pane.visible = false
	(body as CollisionObject3D).collision_layer = 0
	_shower(at, way, 26, 0.13)
	Events.add_fact("você", "quebrou", "o vidro", at)


## Janela de predio: o vidro faz parte da fachada. Acha onde o golpe a encontra e abre ali um buraco escuro com rachaduras.
static func _break_window(body: Node3D, at: Vector3, way: Vector3, power := 1.0) -> void:
	var near: Array[Node] = [body.get_parent()]
	near.append_array(body.get_children())
	near.append_array(body.get_parent().get_children())
	for m: Node in near:
		if not m is MeshInstance3D or (m as MeshInstance3D).mesh == null:
			continue
		var mi := m as MeshInstance3D
		var inv := mi.global_transform.affine_inverse()
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat == null or not (mat.resource_name.begins_with("pane") or (mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_color.is_equal_approx(Color("1a2526")))):
				continue
			var hit := _surface_mesh(mi.mesh, s).intersect_segment(inv * (at - way * 0.1), inv * (at + way * 0.6))
			if hit.is_empty():
				continue
			var p: Vector3 = mi.global_transform * (hit.position as Vector3)
			var n := (mi.global_basis * (hit.normal as Vector3)).normalized()
			if n.dot(way) > 0.0:
				n = -n
			# uma pedra abre um buraco; o segundo golpe, ou um forte, leva a vidraca inteira
			var key := Vector3i(((mi.global_position + p) * 1.4).round())
			var weak: Dictionary = body.get_meta("cracked", {})
			var again := false
			for k: Vector3i in weak:
				again = again or (k - key).length_squared() <= 3
			weak[key] = true
			body.set_meta("cracked", weak)
			if power > 1.9 or again:
				_open_pane(mi, s, hit.position, hit.normal, n)
				_shower(p + n * 0.15, n * 0.9 + way * 0.2, 34, 0.12)
			else:
				_hole(mi, p + n * 0.012, n)
				_shower(p + n * 0.15, n * 0.6 + way * 0.3, 14, 0.09)
			Events.add_fact("você", "quebrou", "uma janela", p)
			return


## A vidraca toda: acha a face inteira em volta do golpe, escurece o vao e deixa dentes de vidro presos no caixilho.
static func _open_pane(mi: MeshInstance3D, s: int, at: Vector3, face: Vector3, n: Vector3) -> void:
	var v := _surface_mesh(mi.mesh, s).get_faces()
	var hit := -1
	for i in range(0, v.size(), 3):
		if absf(Plane(v[i], v[i + 1], v[i + 2]).distance_to(at)) < 0.01:
			var a := (v[i + 1] - v[i]).cross(at - v[i]).dot(face)
			var b := (v[i + 2] - v[i + 1]).cross(at - v[i + 1]).dot(face)
			var c := (v[i] - v[i + 2]).cross(at - v[i + 2]).dot(face)
			if (a >= -0.0001 and b >= -0.0001 and c >= -0.0001) or (a <= 0.0001 and b <= 0.0001 and c <= 0.0001):
				hit = i
				break
	if hit < 0:
		_hole(mi, mi.global_transform * at + n * 0.012, n)
		return
	var side := Vector3.UP.cross(face).normalized() if absf(face.y) < 0.9 else Vector3.RIGHT
	var up := face.cross(side)
	var box := Rect2(side.dot(v[hit]), up.dot(v[hit]), 0, 0)
	for i in range(0, v.size(), 3): # os dois triangulos da mesma face
		var shared := 0
		for a in 3:
			for b in 3:
				shared += int(v[i + a].is_equal_approx(v[hit + b]))
		if shared >= 2 and absf(Plane(v[hit], v[hit + 1], v[hit + 2]).distance_to(v[i]) + Plane(v[hit], v[hit + 1], v[hit + 2]).distance_to(v[i + 1]) + Plane(v[hit], v[hit + 1], v[hit + 2]).distance_to(v[i + 2])) < 0.02:
			for a in 3:
				box = box.expand(Vector2(side.dot(v[i + a]), up.dot(v[i + a])))
	# fachada de vidro muito larga: so o pedaco em volta do golpe
	var mid := Vector2(side.dot(at), up.dot(at))
	box = box.intersection(Rect2(mid - Vector2(1.3, 1.6), Vector2(2.6, 3.2)))
	var put := func(p: Vector2, out: float) -> Vector3: return side * p.x + up * p.y + face * (face.dot(at) + out)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.set_normal(face)
	var q := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		dark.add_vertex(put.call(q[i], 0.006))
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("0b1110")
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.set_material(black)
	var mesh := dark.commit()
	var teeth := SurfaceTool.new()
	teeth.begin(Mesh.PRIMITIVE_TRIANGLES)
	teeth.set_normal(face)
	var heart := box.get_center()
	for e in 4:
		var a: Vector2 = q[e]
		var b: Vector2 = q[(e + 1) % 4]
		var long := a.distance_to(b)
		var t := 0.0
		while t < long:
			var w := randf_range(0.05, 0.2)
			var p0 := a.move_toward(b, t)
			var p1 := a.move_toward(b, t + w)
			if randf() < 0.8:
				var deep := randf_range(0.03, 0.2) * minf(1.0, minf(box.size.x, box.size.y))
				var tip := p0.lerp(p1, randf_range(0.2, 0.8))
				tip = tip.move_toward(heart, deep)
				for p: Vector2 in [p0, p1, tip]:
					teeth.add_vertex(put.call(p, 0.012))
			t += w
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("5c7072")
	pale.roughness = 0.15
	pale.cull_mode = BaseMaterial3D.CULL_DISABLED
	teeth.set_material(pale)
	teeth.commit(mesh)
	var m := MeshInstance3D.new()
	m.name = "Broken"
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(m)


static func _surface_mesh(m: Mesh, s: int) -> TriangleMesh:
	var key := "tri%d" % s
	if not m.has_meta(key):
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_INDEX]:
			var f := PackedVector3Array()
			for i: int in a[Mesh.ARRAY_INDEX]:
				f.append(v[i])
			v = f
		var t := TriangleMesh.new()
		t.create_from_faces(v)
		m.set_meta(key, t)
	return m.get_meta(key)


static func _hole(on: Node3D, at: Vector3, n: Vector3) -> void:
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.set_normal(Vector3.BACK)
	var count := 11
	var rim: Array[Vector3] = []
	for i in count:
		var a := TAU * i / count + randf_range(-0.15, 0.15)
		rim.append(Vector3(cos(a), sin(a), 0) * (randf_range(0.2, 0.34) if i % 2 else randf_range(0.09, 0.17)))
	for i in count:
		for v: Vector3 in [Vector3.ZERO, rim[(i + 1) % count], rim[i]]:
			dark.add_vertex(v)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("0b1110")
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.set_material(black)
	var mesh := dark.commit()
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.set_normal(Vector3.BACK)
	for i in count:
		var a := rim[i]
		var b := a.normalized() * (a.length() + randf_range(0.08, 0.4))
		var w := a.normalized().cross(Vector3.BACK) * 0.004
		for v: Vector3 in [a - w, a + w, b]:
			lines.add_vertex(v + Vector3.BACK * 0.002)
	var pale := StandardMaterial3D.new()
	pale.albedo_color = Color("93a5a5")
	pale.cull_mode = BaseMaterial3D.CULL_DISABLED
	lines.set_material(pale)
	lines.commit(mesh)
	var m := MeshInstance3D.new()
	m.name = "Broken"
	m.mesh = mesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)
	var side := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
	m.global_transform = Transform3D(Basis(side, n.cross(side), n), at)


# ---------- amassar

## Empurra os vertices perto de `at` (mundo) na direcao `way`. A malha passa a ser so deste objeto.
static func dent(body: Node3D, at: Vector3, way: Vector3, depth: float) -> void:
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var inv := m.global_transform.affine_inverse()
		var p := inv * at
		var box := m.mesh.get_aabb()
		p = p.clamp(box.position, box.end)
		var r := maxf(box.size.length() * 0.28, depth * 2.0)
		m.mesh = press(m.mesh, p, (inv.basis * way).normalized(), depth, r)
	if body is Usable:
		(body as Usable)._extent = AABB()


static func press(mesh: Mesh, p: Vector3, way: Vector3, depth: float, r: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var d := v[i].distance_to(p)
			if d < r:
				var w := 1.0 - (d / r) * (d / r)
				v[i] += way * depth * w * w
		a[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out
