class_name CarDamage
extends RefCounted
## O que as batidas fazem num carro: a lata afunda e amarrota onde bateu, os vidros caem, o motor solta fumaca e vaza oleo,
## o pneu murcha. A malha so e copiada, e dividida em pedacos menores, na primeira batida.

const MAX_PUSH := 0.5 ## m que um ponto pode sair do lugar
var health := 1.0
var flat := {} ## roda -> true
var _car: Car
var _mesh: MeshInstance3D
var _parts: Array[Dictionary] = [] ## {v, home, mat, glass, uv}
var _smoke: CPUParticles3D
var _drops := 0
var _drip := 0.0


func _init(car: Car, body: Node3D) -> void:
	_car = car
	_mesh = body.find_children("*", "MeshInstance3D", true, false)[0]


func dead() -> bool:
	return health <= 0.0


## Triangulos soltos, os grandes divididos ao meio, para a lata ter onde dobrar.
func _open() -> void:
	for s in _mesh.mesh.get_surface_count():
		var a := _mesh.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var id := _mesh.mesh.surface_get_material(s).resource_name
		var out := PackedVector3Array()
		for i in range(0, idx.size() - 2, 3):
			_cut(out, v[idx[i]], v[idx[i + 1]], v[idx[i + 2]], 0.3 if id == "lata" else 9.0, 5)
		_parts.append({"v": out, "home": out.duplicate(), "mat": _mesh.get_active_material(s), "glass": id == "vidro_carro"})
	for s in _mesh.mesh.get_surface_count():
		_mesh.set_surface_override_material(s, null)


## Divide sempre o lado mais comprido, no meio: vizinhos dividem no mesmo ponto, e nao abre fresta.
func _cut(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, limit: float, deep: int) -> void:
	var ab := a.distance_squared_to(b)
	var bc := b.distance_squared_to(c)
	var ca := c.distance_squared_to(a)
	var top := maxf(ab, maxf(bc, ca))
	if deep == 0 or top < limit * limit:
		out.append_array([a, b, c])
	elif top == ab:
		_cut(out, a, (a + b) / 2, c, limit, deep - 1)
		_cut(out, (a + b) / 2, b, c, limit, deep - 1)
	elif top == bc:
		_cut(out, a, b, (b + c) / 2, limit, deep - 1)
		_cut(out, a, (b + c) / 2, c, limit, deep - 1)
	else:
		_cut(out, a, b, (c + a) / 2, limit, deep - 1)
		_cut(out, (c + a) / 2, b, c, limit, deep - 1)


## `at`, `way` no mundo. force em m/s: 2 = tiro ou pancada, 15 = muro de frente.
func hit(at: Vector3, way: Vector3, force: float, shot: bool) -> void:
	if _parts.is_empty():
		_open()
	var inv := _mesh.global_transform.affine_inverse()
	var p := inv * at
	var d := (inv.basis * way).normalized()
	var reach := 0.22 if shot else clampf(0.35 + force * 0.075, 0.35, 1.5)
	var deep := 0.018 if shot else clampf(force * 0.034, 0.015, 0.42)
	var broken: Array[Vector3] = []
	for s in _parts:
		var v: PackedVector3Array = s.v
		var home: PackedVector3Array = s.home
		if s.glass:
			_glass(s, p, 0.55 if shot else reach * 0.95, force, broken)
			continue
		for i in v.size():
			var far := home[i].distance_to(p)
			if far < reach:
				var w := 1.0 - (far / reach) * (far / reach)
				# amarrota: cada ponto cede um pouco diferente, e pontos iguais cedem igual
				var n := home[i] * 9.0
				var crease := Vector3(sin(n.y * 2.1 + n.z), sin(n.x * 1.7 + n.z * 1.3), sin(n.x + n.y * 1.9)) * deep * 0.35
				var moved := v[i] + (d * deep + crease) * w * sqrt(w)
				v[i] = home[i] + (moved - home[i]).limit_length(MAX_PUSH)
		s.v = v
	_build()
	for g in broken:
		Matter._shower(_mesh.global_transform * g, way * 0.4 + Vector3.UP * 0.2, 9, 0.07)
	var front := p.z < -0.6
	var was := health
	health -= (0.05 if shot else maxf(0.0, force - 1.5) * 0.032) * (1.6 if front else 0.7)
	for i in Car.WHEELS.size():
		if not flat.has(i) and ((shot and (Car.WHEELS[i] as Vector3).distance_to(_car.to_local(at)) < 0.42) or (force > 11.0 and front == (i < 2) and randf() < 0.35)):
			flat[i] = true
			Sfx.play("hiss", at, -4.0)
			_sag()
	if was > 0.0 and health <= 0.0 and _car.riding:
		Events.spoke.emit("O motor parou.", 2.0)


func _glass(s: Dictionary, p: Vector3, reach: float, force: float, broken: Array[Vector3]) -> void:
	if force < 2.0:
		return
	var v: PackedVector3Array = s.v
	var out := PackedVector3Array()
	# cada vidro sao dois triangulos seguidos
	for i in range(0, v.size() - 5, 6):
		var mid := (v[i] + v[i + 1] + v[i + 2] + v[i + 3] + v[i + 4] + v[i + 5]) / 6.0
		var near := INF
		for k in [0, 3]:
			near = minf(near, mid.distance_to(p))
			near = minf(near, ((v[i + k] + v[i + k + 1] + v[i + k + 2]) / 3.0).distance_to(p))
		if near < reach:
			broken.append(mid)
		else:
			out.append_array(v.slice(i, i + 6))
	s.v = out


func _build() -> void:
	var m := ArrayMesh.new()
	for s in _parts:
		var v: PackedVector3Array = s.v
		if v.is_empty():
			continue
		var n := PackedVector3Array()
		n.resize(v.size())
		for i in range(0, v.size(), 3):
			var f := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
			n[i] = f
			n[i + 1] = f
			n[i + 2] = f
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, s.mat)
	_mesh.mesh = m


## Pneu murcho: o carro baixa daquele lado.
func _sag() -> void:
	var tilt := Vector2.ZERO
	for i: int in flat:
		var w: Vector3 = Car.WHEELS[i]
		tilt += Vector2(signf(w.z), -signf(w.x)) * 0.022
		_car._wheels[i].get_parent().set("scale", Vector3(1.05, 0.82, 1.0))
		(_car._wheels[i].get_parent() as Node3D).position.y = 0.25
	_mesh.rotation = Vector3(tilt.x, 0, tilt.y)
	_mesh.position.y = -0.03 * flat.size()


## Quanto o carro ainda corre, 0..1.
func pace() -> float:
	return 0.0 if dead() else lerpf(0.45, 1.0, clampf(health / 0.6, 0.0, 1.0)) * (1.0 - 0.14 * flat.size())


## Fogo encostado na lata: o motor cede.
func scorch(step: float) -> void:
	health = maxf(0.0, health - step * 0.035)


func tick(delta: float) -> void:
	if health > 0.62:
		return
	_drip -= delta
	if _drip <= 0.0: # o oleo marca por onde passou
		_drip = 0.5 if absf(_car.speed) > 0.5 else 2.2
		_drops += 1 # motor muito batido: oleo e gasolina, um de cada vez
		var p := _car.to_global(Vector3(randf_range(-0.2, 0.2), 0.25, -1.3))
		Fluid.pour(p, "óleo" if health > 0.42 or _drops % 2 == 1 else "gasolina", 0.07 if absf(_car.speed) > 0.5 else 0.12)
	if health < 0.42 and _smoke == null:
		_smoke = CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = FogDrift.soft()
		q.material = m
		_smoke.mesh = q
		_smoke.amount = 22
		_smoke.lifetime = 2.6
		_smoke.local_coords = false
		_smoke.direction = Vector3.UP
		_smoke.spread = 16.0
		_smoke.gravity = Vector3(0.25, 0.7, 0)
		_smoke.initial_velocity_min = 0.4
		_smoke.initial_velocity_max = 0.9
		_smoke.scale_amount_min = 0.7
		_smoke.scale_amount_max = 2.6
		var g := Gradient.new()
		g.set_color(0, Color(0.2, 0.25, 0.25, 0.42))
		g.set_color(1, Color(0.42, 0.5, 0.5, 0.0))
		_smoke.color_ramp = g
		_smoke.position = Vector3(0, 0.85, -1.5)
		_car.add_child(_smoke)
