class_name Fluid
extends MeshInstance3D
## Tudo o que vaza: sangue, agua, leite, suco, oleo. Uma mancha no chao ou na parede, que se espalha, seca e a chuva lava.
## Vazar de novo no mesmo lugar aumenta a mesma mancha.

const LIMIT := 140
const COLORS := {"sangue": Color("241311"), "água": Color("5b7476"), "leite": Color("c3cac6"), "suco": Color("8a7a52"), "óleo": Color("121817"), "polpa": Color("8b8a68"), "chá": Color("4a3f33"), "cachaça": Color("7f8f8a"), "cerveja": Color("8a7a4e"), "gasolina": Color("5a6157"), "álcool": Color("76898a"), "fuligem": Color("131a19")}
static var _all: Array[Fluid] = []
static var _mat: ShaderMaterial
var radius := 0.1 ## m, quando acabar de escorrer
var kind := "água"
var _now := 0.0
var _age := 0.0
var _strength := 1.0
var _born := Time.get_ticks_msec()


## Mancha numa superficie. `n` = para onde ela esta virada. Devolve a mancha (nova ou a que ja estava ali).
static func stain(at: Vector3, n: Vector3, what: String, size: float, on: Node3D = null) -> Fluid:
	if Events.world == null or n.is_zero_approx():
		return null
	for i in range(_all.size() - 1, -1, -1):
		var o: Variant = _all[i]
		if not is_instance_valid(o):
			_all.remove_at(i)
			continue
		var f := o as Fluid
		if f.kind == what and f.is_inside_tree() and f.global_position.distance_to(at) < maxf(0.12, f.radius * 0.7) and f.global_basis.y.dot(n) > 0.8:
			f.radius = minf(1.5, sqrt(f.radius * f.radius + size * size))
			f._age = 0.0
			f._strength = 1.0
			f._born = Time.get_ticks_msec()
			f.set_process(true)
			return f
	var f := Fluid.new()
	f.kind = what
	f.radius = size
	(on if on else Events.world).add_child(f)
	var side := n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP).normalized()
	f.global_transform = Transform3D(Basis(side, n, side.cross(n)), at + n * randf_range(0.004, 0.009))
	_all.append(f)
	if _all.size() > LIMIT:
		var old: Variant = _all.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()
	return f


## No chao debaixo de `p`. Dentro d'agua so tinge um instante.
static func pour(p: Vector3, what: String, size: float) -> Fluid:
	var world := Events.world
	if world == null:
		return null
	var w := Water.at(p)
	if w:
		w.ripple(p, 0.2)
		return null
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.15, p + Vector3.DOWN * 3.5, Usable.WORLD | Usable.WALL)
	if world is City:
		q.exclude = (world as City).bodies()
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	return stain(hit.position, hit.normal, what, size, hit.collider if hit.collider is Car else null)


## Um jato: gotas no ar, e onde elas batem fica marca (parede atras, ou chao).
static func burst(at: Vector3, way: Vector3, what: String, amount: float) -> void:
	var world := Events.world
	if world == null:
		return
	Wounds.spray(world, at, way.normalized(), clampi(int(amount * 26.0), 6, 60), COLORS[what])
	for i in clampi(int(amount * 4.0), 1, 7):
		var d := (way.normalized() + Vector3(randf_range(-0.5, 0.5), randf_range(-0.7, 0.3), randf_range(-0.5, 0.5))).normalized()
		var q := PhysicsRayQueryParameters3D.create(at, at + d * 1.9, Usable.WORLD | Usable.WALL)
		if world is City:
			q.exclude = (world as City).bodies()
		var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			stain(hit.position, hit.normal, what, randf_range(0.05, 0.13) * (0.7 + amount * 0.5))
		else:
			pour(at + d * randf_range(0.3, 1.0), what, randf_range(0.04, 0.1) * (0.7 + amount * 0.5))


## A chuva leva o que esta a ceu aberto.
static func wash(sky: Weather, rain: float) -> void:
	for i in range(_all.size() - 1, -1, -1):
		var o: Variant = _all[i]
		if not is_instance_valid(o):
			_all.remove_at(i)
		elif (o as Fluid).is_inside_tree() and sky.falls_on((o as Fluid).global_position):
			(o as Fluid)._fade(0.012 * rain)


## Um pano, uma esponja. Devolve quantas manchas sairam.
static func wipe(at: Vector3, reach: float) -> int:
	var n := 0
	for o: Variant in _all:
		if is_instance_valid(o) and (o as Fluid).global_position.distance_to(at) < reach + (o as Fluid).radius * 0.5:
			(o as Fluid)._fade(0.4)
			n += 1
	return n


## A mancha mais perto de `p`, ja velha, no chao, que ninguem esta limpando.
static func dirty(p: Vector3, far: float, older: float) -> Fluid:
	var best: Fluid = null
	for o: Variant in _all:
		if not is_instance_valid(o):
			continue
		var f := o as Fluid
		if f._dry() < older or f.has_meta("by") or f.kind not in ["sangue", "polpa", "fuligem"] or not f.is_inside_tree() or f.global_basis.y.y < 0.9 or f.get_parent() is Car:
			continue
		var d := f.global_position.distance_to(p)
		if d < far:
			far = d
			best = f
	return best


## Liquidos que pegam fogo, cuja borda chega a `reach` de `p`, e que ainda nao queimam.
static func burning_near(p: Vector3, reach: float) -> Array[Fluid]:
	var out: Array[Fluid] = []
	for o: Variant in _all:
		if not is_instance_valid(o) or not (o as Fluid).is_inside_tree() or not Fire.LIQUIDS.has((o as Fluid).kind) or (o as Fluid).has_meta("burning"):
			continue
		var f := o as Fluid
		if f.global_position.distance_to(p) < reach + f.radius * 0.95:
			out.append(f)
	return out


static func erase_near(p: Vector3, reach: float) -> void:
	for o: Variant in _all.duplicate():
		if is_instance_valid(o) and (o as Fluid).is_inside_tree() and (o as Fluid).global_position.distance_to(p) < reach:
			(o as Fluid)._fade(9.0)


## Segundos desde que parou de escorrer (o relogio da mancha para quando ela seca).
func _dry() -> float:
	return (Time.get_ticks_msec() - _born) / 1000.0 * Engine.time_scale


static func count(what := "") -> int:
	return _all.filter(func(o: Variant) -> bool: return is_instance_valid(o) and (what == "" or (o as Fluid).kind == what)).size()


func _fade(by: float) -> void:
	_strength -= by
	if _strength <= 0.0:
		_all.erase(self)
		queue_free()
		return
	set_instance_shader_parameter("strength", _strength)


func _ready() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/stain.gdshader")
		_mat.render_priority = -1
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	mesh = p
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_instance_shader_parameter("tint", COLORS.get(kind, COLORS["água"]))
	set_instance_shader_parameter("seed", randf() * 50.0)
	_grow()


func _process(delta: float) -> void:
	_age += delta
	_now = move_toward(_now, radius, delta * (0.04 + radius * 0.5) * (6.0 if radius < 0.14 else 1.0))
	_grow()
	if _age > 25.0 and _now >= radius: # secou
		if kind == "água":
			_fade(delta * 0.05)
		else:
			set_process(false)


func _grow() -> void:
	(mesh as PlaneMesh).size = Vector2.ONE * maxf(_now, 0.02) * 3.0
	set_instance_shader_parameter("spread", 1.0)
	set_instance_shader_parameter("fresh", clampf(1.0 - _age / 40.0, 0.0, 1.0))
