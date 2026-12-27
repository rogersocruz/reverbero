class_name Weather
extends Node3D
## O tempo: seco, garoa, chuva, temporal. Muda sozinho, devagar, pela semente; o menu e o console tambem mandam.
## A chuva molha o chao, junta pocas, apaga giz e vela, lava manchas e faz o carro escorregar. Debaixo de teto nao chove.

const KINDS := {
	"seco": {"title": "Seco", "rain": 0.0}, "garoa": {"title": "Garoa", "rain": 0.25},
	"chuva": {"title": "Chuva", "rain": 0.62}, "temporal": {"title": "Temporal", "rain": 1.0},
}
const DROPS := 2600
const COVERS := 10 ## igual ao de rain.gdshader
@export var auto := true ## muda sozinho
@export var fill_seconds := 55.0 ## chovendo forte, em quanto tempo o chao encharca
@export var dry_seconds := 150.0

static var _puddle: ShaderMaterial
var city: City
var kind := "seco"
var rain := 0.0 ## 0..1, agora
var wet := 0.0 ## 0..1, o chao
var _next := 0.0
var _rng := RandomNumberGenerator.new()
var _drops := MultiMeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _sound := AudioStreamPlayer.new()
var _tick := 0.0
var _bolt := 9.0
var _flash := 0.0
var _said := 0.0


static func puddle_material() -> ShaderMaterial:
	if _puddle == null:
		_puddle = ShaderMaterial.new()
		_puddle.shader = load("res://shaders/puddle.gdshader")
		_puddle.render_priority = -2 # antes da neblina, senao corta a de baixo numa linha reta
	return _puddle


func _ready() -> void:
	name = "Weather"
	_rng.seed = Events.run_seed + 404
	_next = _rng.randf_range(80.0, 200.0)
	_mat.shader = load("res://shaders/rain.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.42)
	q.material = _mat
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = q
	m.instance_count = DROPS
	for i in DROPS:
		m.set_instance_transform(i, Transform3D.IDENTITY)
	_drops.multimesh = m
	_drops.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.visible = false
	add_child(_drops)
	var s: AudioStreamWAV = load("res://assets/audio/things/rain_0.wav")
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	_sound.stream = s
	_sound.bus = "Ambience"
	_sound.volume_db = -60.0
	add_child(_sound)
	# o chao do beco e da praca tambem molha
	for r: Array in [[Vector3(25, 0.02, 11.7), Vector2(92, 11.4)], [Vector3(-44, 0.02, 11.5), Vector2(46, 46)]]:
		var p := MeshInstance3D.new()
		p.name = "Puddles"
		var plane := PlaneMesh.new()
		plane.size = r[1]
		plane.material = puddle_material()
		p.mesh = plane
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.get_node("Street").add_child(p)
		p.global_position = r[0]
	RenderingServer.global_shader_parameter_set("rain", 0.0)
	RenderingServer.global_shader_parameter_set("wet", 0.0)


## `now`: sem esperar a transicao.
func become(id: String, now := false) -> void:
	if not KINDS.has(id):
		return
	kind = id
	_next = _rng.randf_range(110.0, 260.0)
	if now:
		rain = KINDS[id].rain
		wet = maxf(wet, minf(1.0, rain * 1.1))


## Chove neste ponto?
func falls_on(p: Vector3) -> bool:
	return rain > 0.05 and not _covered(p + Vector3.UP * 0.3)


func _outdoors() -> bool:
	return city.place == null or city.place.outdoor


func _covered(p: Vector3) -> bool:
	if not _outdoors():
		return true
	if city.place:
		return false
	return city.indoors(p) or _roofs().any(func(b: AABB) -> bool: return b.has_point(p))


func _roofs() -> Array[AABB]:
	var out: Array[AABB] = [AABB(Vector3(-0.1, -0.2, -0.1), Vector3(7.4, 3.2, 6.1))]
	if city.place == null:
		out.append_array(city._rooms)
		for c: Dictionary in city.town.cells.values():
			for b: AABB in c.covers:
				out.append(b)
	return out


func _process(delta: float) -> void:
	if auto:
		_next -= delta
		if _next <= 0.0:
			var ids: Array = {"seco": ["garoa", "chuva"], "garoa": ["seco", "chuva", "chuva"], "chuva": ["garoa", "temporal", "seco"], "temporal": ["chuva", "garoa"]}[kind]
			become(ids[_rng.randi() % ids.size()])
	rain = move_toward(rain, float(KINDS[kind].rain), delta * 0.06)
	wet = clampf(wet + delta * (rain / fill_seconds * 1.6 if rain > 0.02 else -1.0 / dry_seconds), 0.0, 1.0)
	var out := _outdoors()
	RenderingServer.global_shader_parameter_set("rain", rain if out else 0.0)
	RenderingServer.global_shader_parameter_set("wet", wet if out else 0.0)
	var eye := city.player.cam.global_position
	var under := _covered(eye)
	_drops.visible = out and rain > 0.01
	if _drops.visible:
		_mat.set_shader_parameter("eye", eye)
		_mat.set_shader_parameter("ground", city.player.global_position.y - 0.05 if city.place else 0.0)
	if rain > 0.01 and not _sound.playing:
		_sound.play()
	var loud := -60.0 if rain < 0.01 or city.mourning else lerpf(-30.0, -10.0, sqrt(rain)) - (13.0 if under else 0.0) - (0.0 if out else 12.0)
	_sound.volume_db = lerpf(_sound.volume_db, loud, minf(1.0, delta * 2.5))
	_storm(delta, out, under)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		_slow_work(out, eye)


## O que nao precisa de todo quadro: tetos por perto, giz, chama, materiais, comentarios.
func _slow_work(out: bool, eye: Vector3) -> void:
	for id: String in ["wall", "concrete", "ground", "asphalt", "band", "inlay"]:
		var m: StandardMaterial3D = city.town.kit.mats[id]
		var dry: Array = m.get_meta("dry")
		m.albedo_color = (dry[0] as Color).darkened(0.26 * wet)
		m.roughness = lerpf(dry[1], 0.42, wet)
	if rain < 0.05 or not out:
		return
	if city.place == null:
		var near := _roofs()
		near.sort_custom(func(a: AABB, b: AABB) -> bool: return a.get_center().distance_squared_to(eye) < b.get_center().distance_squared_to(eye))
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for b in near.slice(0, COVERS):
			low.append(b.position)
			high.append(b.end)
		_mat.set_shader_parameter("covers", low.size())
		low.resize(COVERS)
		high.resize(COVERS)
		_mat.set_shader_parameter("low", low)
		_mat.set_shader_parameter("high", high)
	else:
		_mat.set_shader_parameter("covers", 0)
	var held := city.player.held
	if held and held.lit() and held.has_node("Light/Flame") and falls_on(eye):
		held.lamp().visible = false
		Events.spoke.emit("A chuva apagou.", 1.4)
	var chalk := city.get_node_or_null("Chalk") as Chalk
	if chalk and rain > 0.2:
		chalk.wash(self, int(rain * 14.0))
	Fluid.wash(self, rain)
	_said -= 0.5
	if _said <= 0.0 and rain > 0.15:
		_said = _rng.randf_range(14.0, 30.0)
		for c in city.citizens:
			if c.visible and c._far(city.player) < 5.5 and falls_on(c.global_position):
				c._remark("rain", 1.0)
				break


## No temporal clareia, e o trovao chega depois.
func _storm(delta: float, out: bool, under: bool) -> void:
	_flash = maxf(0.0, _flash - delta * 5.0)
	if kind == "temporal" and rain > 0.8 and out:
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = _rng.randf_range(9.0, 26.0)
			_flash = 1.0
			var late := _rng.randf_range(0.5, 3.2)
			get_tree().create_timer(late).timeout.connect(func() -> void: Sfx.play("thunder", city.player.global_position + Vector3(0, 9, -9), 4.0 - late * 2.5 - (6.0 if under else 0.0), "Ambience"))
	var dim := 1.0 - (0.22 * rain if out else 0.0)
	city.fog.environment.ambient_light_energy = city.day_energy * (dim + _flash * 1.3)


## O chao molhado segura menos: 1 = seco.
func grip() -> float:
	return 1.0 - 0.45 * wet
