class_name Massing
extends RefCounted
## Junta caixas e prismas numa malha so, uma superficie por material. Usado pelo build_world.gd.

const FRAME := 0.06 ## largura do caixilho

var _tools := {}


func _quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if not _tools.has(mat):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = s
	var st: SurfaceTool = _tools[mat]
	st.set_normal((c - a).cross(b - a).normalized())
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


func box(mat: String, from: Vector3, to: Vector3) -> void:
	prism(mat, from.x, to.x, PackedVector2Array([Vector2(from.z, from.y), Vector2(to.z, from.y), Vector2(to.z, to.y), Vector2(from.z, to.y)]))


## Perfil convexo no plano (z, y), em qualquer sentido, esticado de x0 a x1.
func prism(mat: String, x0: float, x1: float, profile: PackedVector2Array) -> void:
	var p := profile.duplicate()
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var n := p.size()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		_quad(mat, Vector3(x0, a.y, a.x), Vector3(x0, b.y, b.x), Vector3(x1, b.y, b.x), Vector3(x1, a.y, a.x))
	for i in range(1, n - 1):
		var a := p[0]
		var b := p[i]
		var c := p[i + 1]
		for side: Array in [[x1, a, b, c], [x0, a, c, b]]:
			var v: Array[Vector3] = []
			for k in 3:
				var q: Vector2 = side[k + 1]
				v.append(Vector3(side[0], q.y, q.x))
			_triangle(mat, v[0], v[1], v[2])


func _triangle(mat: String, a: Vector3, b: Vector3, c: Vector3) -> void:
	var st: SurfaceTool = _tools[mat]
	st.set_normal((c - a).cross(b - a).normalized())
	for v: Vector3 in [a, b, c]:
		st.add_vertex(v)


## Quadrilatero virado para o lado de `out`.
func face(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	if (c - a).cross(b - a).dot(out) >= 0.0:
		_quad(mat, a, b, c, d)
	else:
		_quad(mat, a, d, c, b)


## Viga de `a` ate `b`, em qualquer direcao, que afina: `wa` e `wb` sao as meias larguras nas pontas. `sides` 4 = quadrada, 8 = chanfrada.
func beam(mat: String, a: Vector3, b: Vector3, wa: Vector2, wb: Vector2, sides := 4) -> void:
	var y := (b - a).normalized()
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK)
	x = (x - y * x.dot(y)).normalized()
	var z := x.cross(y)
	var ring: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	if sides == 8:
		ring = [Vector2(1, 0.45), Vector2(0.45, 1), Vector2(-0.45, 1), Vector2(-1, 0.45), Vector2(-1, -0.45), Vector2(-0.45, -1), Vector2(0.45, -1), Vector2(1, -0.45)]
	var n := ring.size()
	var low: Array[Vector3] = []
	var top: Array[Vector3] = []
	for r in ring:
		low.append(a + x * r.x * wa.x + z * r.y * wa.y)
		top.append(b + x * r.x * wb.x + z * r.y * wb.y)
	for i in n:
		var j := (i + 1) % n
		face(mat, low[i], low[j], top[j], top[i], (low[i] + low[j]) / 2.0 - a)
	for i in range(1, n - 1, 2):
		face(mat, top[0], top[i], top[i + 1], top[(i + 2) % n], y)
		face(mat, low[0], low[i], low[i + 1], low[(i + 2) % n], -y)


## Vidro recuado com caixilho e dois montantes finos. `z` e o plano da parede.
func window(x: float, w: float, y0: float, y1: float, z: float, lit: bool) -> void:
	box("pane_lit" if lit else "pane", Vector3(x - w / 2, y0, z - 0.05), Vector3(x + w / 2, y1, z + 0.02))
	for u: float in [-w / 2, -w / 6 - FRAME / 2, w / 6 - FRAME / 2, w / 2 - FRAME]:
		box("inlay", Vector3(x + u, y0, z), Vector3(x + u + FRAME, y1, z + 0.07))
	box("inlay", Vector3(x - w / 2, y1 - FRAME, z), Vector3(x + w / 2, y1, z + 0.07))


func commit(mats: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	for k: String in _tools:
		var st: SurfaceTool = _tools[k]
		st.set_material(mats[k])
		st.commit(m)
	return m
