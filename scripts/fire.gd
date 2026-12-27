class_name Fire
extends Node3D
## Fogo. Pega no que queima (liquido derramado, papel, pano, madeira, cera, gente), gasta o que queima e passa para o que esta perto.
## Agua e chuva apagam. Quem decide se algo queima e o material (Matter) ou o tipo do liquido, nunca o objeto.

const LIQUIDS := {"gasolina": 1.0, "álcool": 0.8, "cachaça": 0.55, "óleo": 0.35} ## quao facil pega, 0..1
const SOLIDS := {"papel": 9.0, "tecido": 16.0, "madeira": 34.0, "cera": 14.0} ## s ate virar cinza
const LIMIT := 46
const LIGHTS := 5 ## o renderer aguenta poucas luzes por malha
static var all: Array[Fire] = []
static var _flame_mat: ParticleProcessMaterial
static var _smoke_mat: ParticleProcessMaterial
var on: Node3D ## o que esta queimando
var size := 0.4 ## m de raio
var fuel := 10.0 ## s que restam
var heat := 0.0 ## 0..1, cresce ao pegar
var _tick := 0.0
var _light: OmniLight3D
var _flames: GPUParticles3D
var _smoke: GPUParticles3D
var _sound: AudioStreamPlayer3D
var _wicks := {} ## vizinho -> quanto ja esquentou


## Uma faisca, brasa ou chama encosta aqui: acende o que houver para queimar a ate `reach` metros. Falso = nada pegou.
static func spark(p: Vector3, reach := 0.3, hot := 1.0) -> bool:
	if Events.world == null or Water.at(p):
		return false
	var got := false
	for f in Fluid.burning_near(p, reach):
		if float(LIQUIDS[f.kind]) >= 0.5 or hot >= 1.0:
			got = light(f) or got
	if hot >= 1.0: # brasa de cigarro acende liquido; movel, so com chama
		for n in _solids_near(p, reach):
			got = light(n) or got
	return got


## Este objeto queima?
static func burns(n: Node) -> bool:
	if not is_instance_valid(n) or n is Fixture or n.has_meta("gone") or n.has_meta("burning"):
		return false
	if n is Fluid:
		return LIQUIDS.has((n as Fluid).kind)
	if n is Usable:
		var u := n as Usable
		return not u.has_tag("bag") and (SOLIDS.has(Matter.of(u)) or (u.has_tag("fuel") and u.full))
	return n is StaticBody3D and n.has_meta("prop") and SOLIDS.has(Matter.of(n))


static func light(n: Node3D) -> bool:
	if not burns(n) or all.size() >= LIMIT:
		return false
	var f := Fire.new()
	f.on = n
	n.set_meta("burning", true)
	if n is Fluid:
		f.size = clampf((n as Fluid).radius * 1.15, 0.12, 1.4)
		f.fuel = 9.0 + 16.0 * f.size
	else:
		var box := Matter._bounds(n)
		f.size = clampf(maxf(box.size.x, box.size.z) * 0.5, 0.08, 1.2)
		f.fuel = float(SOLIDS.get(Matter.of(n), 10.0)) * clampf(0.5 + f.size, 0.5, 1.5)
	Events.world.add_child(f)
	f._follow()
	Sfx.play("ignite", f.global_position, clampf(-12.0 + f.size * 10.0, -12.0, 0.0))
	Events.emit_stimulus("fire", "fogo", f.global_position, 16.0, f)
	return true


static func _solids_near(p: Vector3, reach: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = reach
	q.shape = ball
	q.transform.origin = p
	q.collision_mask = Usable.WORLD | Usable.LOOSE
	for h in Events.world.get_world_3d().direct_space_state.intersect_shape(q, 16):
		if burns(h.collider):
			out.append(h.collider)
	return out


## Ha chama neste ponto? Devolve a mais forte, ou null.
static func at(p: Vector3, margin := 0.0) -> Fire:
	for f in all:
		var d := p - f.global_position
		if f.heat > 0.35 and Vector2(d.x, d.z).length() < f.size * 0.85 + margin and d.y > -0.6 and d.y < 0.5 + f.size * 1.4:
			return f
	return null


static func reset() -> void:
	all.clear()


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _ready() -> void:
	name = "Fire"
	_flames = GPUParticles3D.new()
	_flames.amount = clampi(int(18 + size * 60.0), 16, 90)
	_flames.lifetime = 0.75
	_flames.local_coords = false
	_flames.process_material = _flame_process(size)
	_flames.draw_pass_1 = _card(0.24 + size * 0.3, true)
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flames)
	_smoke = GPUParticles3D.new()
	_smoke.amount = clampi(int(10 + size * 22.0), 10, 36)
	_smoke.lifetime = 4.0
	_smoke.local_coords = false
	_smoke.process_material = _smoke_process(size)
	_smoke.draw_pass_1 = _card(0.9 + size * 0.8, false)
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)
	if all.filter(func(f: Fire) -> bool: return f._light != null).size() < LIGHTS:
		_light = OmniLight3D.new()
		_light.light_color = Color("e09a50")
		_light.omni_range = 3.5 + size * 5.0
		_light.position.y = 0.5 + size * 0.4
		add_child(_light)
	_sound = AudioStreamPlayer3D.new()
	var s: AudioStreamWAV = load("res://assets/audio/things/fire_0.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_sound.stream = s
	_sound.bus = "Things"
	_sound.unit_size = 3.0
	_sound.max_distance = 28.0
	_sound.volume_db = -14.0 + 8.0 * size
	_sound.pitch_scale = randf_range(0.9, 1.1)
	add_child(_sound)
	_sound.play(randf() * 2.0)


static func _flame_process(r: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = r * 0.75
	m.emission_shape_scale = Vector3(1, 0.06, 1)
	m.direction = Vector3.UP
	m.spread = 10.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.0 + r * 1.2
	m.gravity = Vector3(0, 0.9, 0)
	m.scale_min = 0.5
	m.scale_max = 1.2
	var thin := Curve.new()
	thin.add_point(Vector2(0, 0.55))
	thin.add_point(Vector2(0.2, 1.0))
	thin.add_point(Vector2(1, 0.1))
	var c := CurveTexture.new()
	c.curve = thin
	m.scale_curve = c
	m.color_ramp = _ramp([[0.0, Color(0.95, 0.6, 0.3, 0.36)], [0.4, Color(0.82, 0.48, 0.2, 0.3)], [1.0, Color(0.6, 0.27, 0.1, 0.0)]])
	return m


static func _smoke_process(r: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = r * 0.5
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.15, 0.25, 0.05)
	m.angle_max = 360.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var c := CurveTexture.new()
	c.curve = grow
	m.scale_curve = c
	m.color_ramp = _ramp([[0.0, Color(0.12, 0.15, 0.15, 0.0)], [0.2, Color(0.12, 0.15, 0.15, 0.34)], [1.0, Color(0.3, 0.36, 0.36, 0.0)]])
	return m


static func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _card(s: float, glow: bool) -> QuadMesh:
	var q := Smoke._quad(s)
	if glow:
		q.size = Vector2(s * 0.62, s * 1.25)
		var m := q.material as StandardMaterial3D
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
	return q


func _follow() -> void:
	if on is Fluid:
		global_position = on.global_position + Vector3.UP * 0.03
	else:
		var b := Matter._bounds(on)
		global_position = Vector3(b.get_center().x, b.position.y + b.size.y * (0.25 if b.size.y < 0.6 else 0.4), b.get_center().z)


func _process(delta: float) -> void:
	if not is_instance_valid(on) or not on.is_inside_tree() or fuel <= 0.0:
		_die_out()
		return
	_follow()
	heat = move_toward(heat, 1.0 if fuel > 3.0 else fuel / 3.0, delta * 0.9)
	_flames.amount_ratio = clampf(heat, 0.05, 1.0)
	_smoke.amount_ratio = clampf(heat, 0.05, 1.0)
	if _light:
		_light.light_energy = heat * (0.35 + size * 0.5) * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.021 + position.x * 7.0) + randf() * 0.08)
	var city := Events.world as City
	var wet := 1.0
	if city and city.sky.falls_on(global_position):
		wet = 1.0 + 7.0 * city.sky.rain * (0.35 if on is Fluid else 1.0)
	if Water.at(global_position):
		wet = 60.0
	fuel -= delta * wet
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.4
		_spread(0.4)


## O que encosta esquenta, e uma hora pega.
func _spread(step: float) -> void:
	if heat < 0.4:
		return
	var p := global_position
	for f in Fluid.burning_near(p, size + 0.12): # liquido corre: quase na hora
		if _warm(f, step * 6.0 * float(LIQUIDS[f.kind])):
			light(f)
	for n in _solids_near(p + Vector3.UP * 0.25, size + 0.22):
		if n != on and _warm(n, step * (0.5 if Matter.of(n) == "madeira" else 1.1)):
			light(n)
	var city := Events.world as City
	if city == null:
		return
	for c in city.citizens:
		if c.visible and c.global_position.distance_to(p) < size + 0.32 and absf(c.global_position.y - p.y) < 1.2:
			c.catch_fire()
	var pl := city.player
	if pl.car == null and at(pl.global_position + Vector3.UP * 0.1, 0.1) == self:
		pl.vitals.hurt(0.045, "fogo", "shin_l")
	for car in city.town.cars:
		if car.global_position.distance_to(p) < size + 2.2 and car.to_local(p).abs().x < 1.0 + size:
			car.damage.scorch(step)
	Haze.puff(city, p + Vector3.UP, 0.25 * size)


func _warm(n: Object, much: float) -> bool:
	var k := n.get_instance_id()
	_wicks[k] = float(_wicks.get(k, 0.0)) + much
	return _wicks[k] >= 1.5


## Acabou o que queimava: sobra fuligem, e do objeto, cinza.
func _die_out() -> void:
	set_process(false)
	var done := fuel <= 0.0
	if is_instance_valid(on):
		on.remove_meta("burning")
		var p := on.global_position if on is Fluid else Matter._bounds(on).get_center()
		if done and on is Fluid:
			var r := (on as Fluid).radius
			(on as Fluid)._fade(9.0)
			Fluid.pour(p + Vector3.UP * 0.1, "fuligem", r * 0.8)
		elif done and not Water.at(p) and (Events.world as City).sky.rain * float((Events.world as City).sky.falls_on(p)) < 0.4:
			Fluid.pour(p + Vector3.UP * 0.1, "fuligem", clampf(size * 0.8, 0.08, 0.7))
			Matter.vanish(on)
	_flames.emitting = false
	_smoke.emitting = false
	var t := create_tween()
	t.tween_property(_sound, "volume_db", -60.0, 1.2)
	if _light:
		t.parallel().tween_property(_light, "light_energy", 0.0, 0.7)
	t.tween_interval(3.5)
	t.tween_callback(queue_free)
