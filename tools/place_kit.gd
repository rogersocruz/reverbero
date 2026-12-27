class_name PlaceKit
extends RefCounted
## Pecas para montar lugares: junta tudo em malhas por material e por pedaco de 12 m
## (o renderizador so aceita 8 luzes por malha) e cria a colisao. `xf` move e gira o que vier depois.

const CELL := 12.0
const NO_SHADOW := ["sky", "light", "glass", "haze", "lamp", "lit", "wet", "wet_tile"] ## luz e vidro nao fazem sombra
var root := Place.new()
var xf := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var mats: Dictionary
var _tools := {} ## celula -> {material -> SurfaceTool}
var _solid := StaticBody3D.new()
var _reflect := false


func _init(id: String, materials: Dictionary) -> void:
	root.name = id.to_pascal_case()
	mats = materials
	rng.seed = hash(id)
	_solid.name = "Solid"
	root.add_child(_solid)


func at(pos: Vector3, yaw := 0.0) -> void:
	xf = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)


func home() -> void:
	xf = Transform3D.IDENTITY


## Poligono convexo; `out` diz para que lado ele olha.
func face(mat: String, pts: Array, out: Vector3) -> void:
	var v: Array[Vector3] = []
	var mid := Vector3.ZERO
	for p: Vector3 in pts:
		v.append(xf * p)
		mid += xf * p / pts.size()
	var cell := Vector3i((mid / CELL).floor())
	if not _tools.has(cell):
		_tools[cell] = {}
	if not _tools[cell].has(mat):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[cell][mat] = s
	var st: SurfaceTool = _tools[cell][mat]
	var n := Vector3.ZERO
	for i in range(1, v.size() - 1):
		n += (v[i + 1] - v[0]).cross(v[i] - v[0])
	if n.dot(xf.basis * out) < 0.0:
		v.reverse()
		n = -n
	n = n.normalized()
	for i in range(1, v.size() - 1):
		for p: Vector3 in [v[0], v[i], v[i + 1]]:
			st.set_normal(n)
			st.add_vertex(p)


func shape(from: Vector3, to: Vector3, tilt := 0.0) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = (to - from).abs().max(Vector3.ONE * 0.02)
	c.shape = b
	c.transform = xf * Transform3D(Basis(Vector3.RIGHT, tilt), (from + to) / 2)
	_solid.add_child(c, true)


func _split(a: float, b: float) -> PackedFloat32Array:
	var n := maxi(1, ceili((b - a) / CELL))
	var out := PackedFloat32Array()
	for i in n + 1:
		out.append(lerpf(a, b, float(i) / n))
	return out


func box(mat: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, solid := true) -> void:
	var a := Vector3(minf(x0, x1), minf(y0, y1), minf(z0, z1))
	var b := Vector3(maxf(x0, x1), maxf(y0, y1), maxf(z0, z1))
	if solid:
		shape(a, b)
	# caras grandes viram pedacos, para cada um ter as suas luzes
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		var us := _split(a[u], b[u])
		var ws := _split(a[w], b[w])
		for side in 2:
			var out := Vector3.ZERO
			out[axis] = 1.0 if side else -1.0
			for i in us.size() - 1:
				for j in ws.size() - 1:
					var pts: Array[Vector3] = []
					for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var p := Vector3.ZERO
						p[axis] = b[axis] if side else a[axis]
						p[u] = us[i + k.x]
						p[w] = ws[j + k.y]
						pts.append(p)
					face(mat, pts, out)


## Chao que reflete: um vidro fosco sobre o mundo de ponta-cabeca, truque da epoca.
func mirror_floor(mat: String, x0: float, z0: float, x1: float, z1: float) -> void:
	_reflect = true
	shape(Vector3(x0, -0.3, z0), Vector3(x1, 0, z1))
	var xs := _split(x0, x1)
	var zs := _split(z0, z1)
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			face(mat, [Vector3(xs[i], 0, zs[j]), Vector3(xs[i + 1], 0, zs[j]), Vector3(xs[i + 1], 0, zs[j + 1]), Vector3(xs[i], 0, zs[j + 1])], Vector3.UP)


## Perfil convexo em (z, y), esticado de x0 a x1.
func prism(mat: String, x0: float, x1: float, profile: Array, solid := false) -> void:
	var c := Vector2.ZERO
	for p: Vector2 in profile:
		c += p / profile.size()
	var ends := [[], []]
	for i in profile.size():
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[(i + 1) % profile.size()]
		var m := (p + q) / 2 - c
		var n := Vector2(q.y - p.y, p.x - q.x)
		if n.dot(m) < 0.0:
			n = -n
		face(mat, [Vector3(x0, p.y, p.x), Vector3(x0, q.y, q.x), Vector3(x1, q.y, q.x), Vector3(x1, p.y, p.x)], Vector3(0, n.y, n.x))
		ends[0].append(Vector3(x0, p.y, p.x))
		ends[1].append(Vector3(x1, p.y, p.x))
	face(mat, ends[0], Vector3(signf(x0 - x1), 0, 0))
	face(mat, ends[1], Vector3(signf(x1 - x0), 0, 0))
	if solid:
		var lo := c
		var hi := c
		for p: Vector2 in profile:
			lo = lo.min(p)
			hi = hi.max(p)
		shape(Vector3(x0, lo.y, lo.x), Vector3(x1, hi.y, hi.x))


## Coluna redonda (ou cone, com r1 diferente).
func post(mat: String, x: float, z: float, r: float, y0: float, y1: float, sides := 8, r1 := -1.0, solid := false) -> void:
	var top := r if r1 < 0.0 else r1
	var lid: Array[Vector3] = []
	var bottom: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := Vector3(cos(a), 0, sin(a))
		var q := Vector3(cos(b), 0, sin(b))
		var o := Vector3(x, 0, z)
		face(mat, [o + p * r + Vector3.UP * y0, o + p * top + Vector3.UP * y1, o + q * top + Vector3.UP * y1, o + q * r + Vector3.UP * y0], p + q)
		lid.append(o + p * top + Vector3.UP * y1)
		bottom.append(o + p * r + Vector3.UP * y0)
	if top > 0.01:
		face(mat, lid, Vector3.UP)
	face(mat, bottom, Vector3.DOWN)
	if solid:
		shape(Vector3(x - r * 0.8, y0, z - r * 0.8), Vector3(x + r * 0.8, y1, z + r * 0.8))


## Bloco que afunila: retangulo `a` embaixo, `b` em cima (x, z, largura, fundo).
func frustum(mat: String, a: Rect2, y0: float, b: Rect2, y1: float) -> void:
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		lo.append(Vector3(a.position.x + a.size.x * k.x, y0, a.position.y + a.size.y * k.y))
		hi.append(Vector3(b.position.x + b.size.x * k.x, y1, b.position.y + b.size.y * k.y))
	var c := (lo[0] + lo[2] + hi[0] + hi[2]) / 4
	for i in 4:
		var j := (i + 1) % 4
		var m := (lo[i] + lo[j] + hi[i] + hi[j]) / 4 - c
		face(mat, [lo[i], hi[i], hi[j], lo[j]], Vector3(m.x, 0, m.z))
	face(mat, lo, Vector3.DOWN)
	face(mat, hi, Vector3.UP)


## Contorno de um vao com cantos cortados (seg = 1) ou redondos (seg maior).
func _outline(r: Rect2, cut: float, seg: int) -> Array:
	var corners := []
	for k: Array in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]:
		var o: Vector2 = k[0]
		var c := o + Vector2(k[1], k[2]) * cut
		var pts := []
		for i in seg + 1:
			var t := PI / 2 * i / seg
			pts.append(c - Vector2(k[1] * cos(t), k[2] * sin(t)) * cut)
		corners.append(pts)
	return corners


## Placa de parede virada para +Z com um vao; a guarnicao entra `depth` e encolhe `shrink`.
func hole(mat: String, wall: Rect2, gap: Rect2, cut: float, z: float, depth: float, shrink := 0.0, seg := 1, inside := "") -> void:
	var inner := gap.grow(-shrink)
	var A := _outline(gap, cut, seg)
	var B := _outline(inner, maxf(cut - shrink * 0.6, 0.02), seg)
	var rim := []
	var back := []
	var order := [[0, false], [1, true], [2, false], [3, true]]
	for o: Array in order:
		var a: Array = (A[o[0]] as Array).duplicate()
		var b: Array = (B[o[0]] as Array).duplicate()
		if o[1]:
			a.reverse()
			b.reverse()
		rim.append_array(a)
		back.append_array(b)
		# canto da parede
		var w: Vector2 = [wall.position, Vector2(wall.end.x, wall.position.y), wall.end, Vector2(wall.position.x, wall.end.y)][o[0]]
		for i in a.size() - 1:
			face(mat, [_v(w, z), _v(a[i], z), _v(a[i + 1], z)], Vector3.BACK)
	var m := gap.get_center()
	var n := rim.size()
	for i in n:
		var p: Vector2 = rim[i]
		var q: Vector2 = rim[(i + 1) % n]
		face(inside if inside != "" else mat, [_v(p, z), _v(q, z), _v(back[(i + 1) % n], z - depth), _v(back[i], z - depth)], _v(m - (p + q) / 2, 0))
		# lados retos: do vao ate a borda da parede
	var per := seg + 1
	for s in 4:
		var p: Vector2 = rim[s * per + per - 1]
		var q: Vector2 = rim[((s + 1) * per) % n]
		var w0: Vector2 = [wall.position, Vector2(wall.end.x, wall.position.y), wall.end, Vector2(wall.position.x, wall.end.y)][s]
		var w1: Vector2 = [wall.position, Vector2(wall.end.x, wall.position.y), wall.end, Vector2(wall.position.x, wall.end.y)][(s + 1) % 4]
		face(mat, [_v(w0, z), _v(p, z), _v(q, z), _v(w1, z)], Vector3.BACK)


func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Escada subindo para -Z a partir de z0; anda-se por uma rampa invisivel.
func stairs(mat: String, x0: float, x1: float, y0: float, z0: float, steps: int, rise := 0.17, run := 0.3, open_below := false) -> void:
	for i in steps:
		var z := z0 - i * run
		box(mat, x0, y0 + (i * rise - 0.12 if open_below else 0.0), z - run - (0.04 if open_below else 0.0), x1, y0 + (i + 1) * rise, z, false)
	ramp(x0, x1, y0, z0, y0 + steps * rise, z0 - steps * run)


func ramp(x0: float, x1: float, y0: float, z0: float, y1: float, z1: float) -> void:
	var slope := atan2(y1 - y0, z0 - z1)
	var length := Vector2(y1 - y0, z0 - z1).length()
	var mid := Vector3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) - Vector3(0, cos(slope), sin(slope)) * 0.1
	shape(mid - Vector3((x1 - x0) / 2, 0.1, length / 2), mid + Vector3((x1 - x0) / 2, 0.1, length / 2), slope)


func omni(pos: Vector3, color: String, energy: float, reach: float, shadow := false) -> void:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = xf * pos
	l.light_color = Color(color)
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = shadow
	l.distance_fade_enabled = true
	l.distance_fade_begin = 34.0
	l.distance_fade_length = 10.0
	root.add_child(l, true)


func sun(color: String, energy: float, pitch: float, yaw: float, shadow := true) -> void:
	var l := DirectionalLight3D.new()
	l.name = "Sun"
	l.rotation_degrees = Vector3(pitch, yaw, 0)
	l.light_color = Color(color)
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.shadow_blur = 1.5
	l.directional_shadow_max_distance = 60
	root.add_child(l)


func model(file: String, pos: Vector3, yaw := 0.0, col := Vector3.ZERO) -> void:
	var m: Node3D = load("res://assets/models/%s.glb" % file).instantiate()
	m.transform = xf * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)
	root.add_child(m, true)
	if col != Vector3.ZERO:
		var keep := xf
		xf = m.transform
		shape(Vector3(-col.x / 2, 0, -col.z / 2), Vector3(col.x / 2, col.y, col.z / 2))
		xf = keep


func point(x: float, z: float, y := 0.0) -> void:
	root.points.append(xf * Vector3(x, y, z))


func seat(x: float, z: float, yaw: float, y := 0.0) -> void:
	var p := xf * Vector3(x, y, z)
	root.seats.append(Vector4(p.x, p.y, p.z, yaw + rad_to_deg(xf.basis.get_euler().y)))


func save(id: String) -> void:
	var under: Node3D
	if _reflect:
		under = Node3D.new()
		under.name = "Reflection"
		under.scale.y = -1.0
		root.add_child(under)
	for cell: Vector3i in _tools:
		var m := ArrayMesh.new()
		var clear := ArrayMesh.new()
		var r := ArrayMesh.new()
		for k: String in _tools[cell]:
			var st: SurfaceTool = _tools[cell][k]
			st.index()
			st.set_material(mats[k])
			st.commit(clear if k in NO_SHADOW else m)
			if _reflect and not k.begins_with("wet"):
				st.commit(r)
		for part: ArrayMesh in [m, clear]:
			if part.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Part"
			mi.mesh = part
			if part == clear:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi, true)
		if _reflect and r.get_surface_count() > 0:
			var ri := MeshInstance3D.new()
			ri.name = "Part"
			ri.mesh = r
			ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			under.add_child(ri, true)
	_own(root)
	var ps := PackedScene.new()
	assert(ps.pack(root) == OK)
	var path := "res://scenes/places/%s.scn" % id
	var e := ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)
	print("%-16s %s, %d KB" % [id, error_string(e), FileAccess.get_file_as_bytes(path).size() / 1024])
	root.free()


func _own(n: Node) -> void:
	for c in n.get_children():
		if c.owner == null:
			c.owner = root
			if c.scene_file_path == "":
				_own(c)
