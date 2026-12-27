class_name Cigarette
extends Node3D
## Um cigarro em uso. Sai do maco pela mao esquerda, vai a boca, e so acende se houver isqueiro (na mao, no bolso ou na mochila).
## Aceso, fica entre os dedos; cada tragada leva a mao a boca, a brasa clareia, ele encurta, e a fumaca sai depois.
## Se a mao esquerda faz falta, ele espera na boca.

enum Step { PULL, LIPS, UNLIT, STRIKE, HELD, DRAG, OUT }
const LONG := 0.084
const FILTER := 0.024
const THICK := 0.0044
const MOUTH := Transform3D(Basis(), Vector3(0.012, -0.078, -0.085)) ## o filtro, diante dos olhos
@export var drags := 9 ## tragadas num cigarro
@export var idle_burn := 300.0 ## s para queimar sozinho
var step := Step.PULL
var burn := 1.0 ## quanto ainda ha para queimar
var left_strikes := true ## qual mao segura o isqueiro
var _t := 0.0
var _at_mouth := 0.0 ## 0 nos dedos, 1 nos labios
var _glow := 0.0
var _lit := false
var _clicked := false
var _pulled := false
var _said := false
var _player: Player
var _hands: Hands
var _paper := MeshInstance3D.new()
var _ash := MeshInstance3D.new()
var _ember := MeshInstance3D.new()
var _coal := StandardMaterial3D.new()
var _wisp: GPUParticles3D
var _lighter: Node3D
var _fire: OmniLight3D


func _init(p: Player) -> void:
	_player = p
	_hands = p.hands


func _ready() -> void:
	name = "Cigarette"
	var filter := MeshInstance3D.new()
	_tube(filter, FILTER, THICK, Color("7d7462"))
	filter.position.z = -FILTER / 2.0
	add_child(filter)
	_tube(_paper, 1.0, THICK * 0.97, Color("c3cac6"))
	_tube(_ash, 0.006, THICK * 0.9, Color("596b6f"))
	_tube(_ember, 0.004, THICK * 1.02, Color("596b6f"))
	_coal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coal.albedo_color = Color("d18f4a")
	add_child(_paper)
	add_child(_ash)
	add_child(_ember)
	_wisp = Smoke.wisp()
	add_child(_wisp)
	visible = false


func _tube(m: MeshInstance3D, long: float, r: float, color: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = long
	c.radial_segments = 8
	c.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	c.material = mat
	m.mesh = c
	m.rotation.x = PI / 2.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func lit() -> bool:
	return _lit


## O que o comando faz agora, para a ajuda na tela. "" = nada, espere.
func verb() -> String:
	return "tragar" if step == Step.HELD else ("acender o cigarro" if step == Step.UNLIT else "")


## R, clique com o maco, ou Z: acende se ainda nao, ou traga.
func act() -> void:
	if step == Step.UNLIT:
		strike()
	elif step == Step.HELD:
		_go(Step.DRAG)


func strike() -> void:
	var fire := _player.carrying("lights")
	if fire == null:
		Events.spoke.emit("Falta fogo. Um isqueiro serve.", 2.2)
		return
	left_strikes = fire != _player.held
	if left_strikes:
		_lighter = (load("res://assets/models/lighter.glb") as PackedScene).instantiate()
		add_child(_lighter)
		_lighter.top_level = true
		_lighter.visible = false
	_fire = OmniLight3D.new()
	_fire.light_color = Color("e09a50")
	_fire.light_energy = 0.1
	_fire.omni_attenuation = 0.5
	_fire.light_specular = 0.0
	_fire.omni_range = 2.2
	_fire.visible = false
	var flame := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.0048
	s.height = 0.024
	s.radial_segments = 8
	s.rings = 4
	s.material = _coal
	flame.mesh = s
	_fire.add_child(flame)
	add_child(_fire)
	_fire.top_level = true
	_clicked = false
	_go(Step.STRIKE)


func _go(to: Step) -> void:
	step = to
	_t = 0.0


## A pose que cada mao faz por causa dele; {} = nenhuma.
func pose(side: String) -> Dictionary:
	if step == Step.STRIKE:
		if side == ("left" if left_strikes else "right") and _t > 0.35 and _t < 2.0:
			return {"pose": "flame", "fast": 0.9}
		return {}
	if side == "right":
		return {}
	match step:
		Step.PULL:
			if _t < 0.75 and _player.held:
				return {"pose": "pluck", "fast": 0.8}
			return {"pose": "smoke"}
		Step.LIPS:
			return {"pose": "smoke_mouth", "fast": 0.75} if _t < 0.85 else {}
		Step.HELD:
			return {"pose": "smoke", "fast": 0.6}
		Step.DRAG:
			return {"pose": "smoke_mouth" if _t < 1.75 else "smoke", "fast": 0.75}
	return {}


## Chamado por hands.gd depois de os bracos chegarem na pose. `taken`: a mao esquerda esta ocupada com outra coisa.
func tick(delta: float, taken: bool) -> void:
	_t += delta
	var mouth := 0.0
	match step:
		Step.PULL:
			if _t > 0.7 and not _pulled:
				_pulled = true
				visible = true
				Sfx.play("take", _player.cam.global_position, -20.0, "Things", 1.5)
			if _t > 1.15:
				_go(Step.LIPS)
		Step.LIPS:
			mouth = 1.0 if _t > 0.6 else 0.0
			if _t > 1.2:
				_go(Step.UNLIT)
				if _player.carrying("lights"):
					strike()
				elif not _said:
					_said = true
					Events.spoke.emit("Falta fogo. Um isqueiro serve.", 2.4)
		Step.UNLIT:
			mouth = 1.0
		Step.STRIKE:
			mouth = 1.0
			_strike_now()
		Step.HELD:
			if _t < 0.9 and burn > 0.99: # acabou de acender: a primeira tragada ainda na boca
				mouth = 1.0
			burn -= delta / idle_burn
			if burn <= 0.03:
				_finish()
		Step.DRAG:
			mouth = 1.0 if _t > 0.42 and _t < 1.75 else 0.0
			var pull := smoothstep(0.55, 0.8, _t) * smoothstep(1.75, 1.45, _t)
			_glow = maxf(_glow, pull)
			burn = maxf(0.0, burn - pull * delta / (0.85 * drags))
			if _t > 0.55 and not _clicked:
				_clicked = true
				Sfx.play("puff", _player.cam.global_position, -8.0)
			if _t > 2.15:
				_clicked = false
				_breathe_out(1.0)
				_go(Step.HELD)
	if taken:
		mouth = 1.0
	_at_mouth = move_toward(_at_mouth, mouth, delta * 6.0)
	_glow = move_toward(_glow, 0.0, delta * 1.6)
	if _lit and Water.depth(_player.cam.global_position - Vector3.UP * 0.12) > 0.0:
		_lit = false
		Events.spoke.emit("A água apagou.", 1.4)
		_finish()
	_place()


func _strike_now() -> void:
	if left_strikes and is_instance_valid(_lighter):
		_lighter.visible = _t > 0.3 and _t < 2.1
	if _t > 0.95 and not _clicked:
		_clicked = true
		Sfx.play("lighter", _player.cam.global_position, -6.0)
	if is_instance_valid(_fire):
		_fire.visible = _t > 1.05 and _t < 1.95
		_fire.light_energy = 0.1 + 0.02 * sin(_t * 41.0)
	if _t > 1.35:
		_lit = true
		_glow = maxf(_glow, smoothstep(1.35, 1.7, _t))
	if _t > 2.3:
		if is_instance_valid(_lighter):
			_lighter.queue_free()
		if is_instance_valid(_fire):
			_fire.queue_free()
		_clicked = false
		Events.add_fact("você", "acendeu", "um cigarro", _player.global_position)
		_breathe_out(0.6)
		_go(Step.HELD)


func _breathe_out(much: float) -> void:
	Smoke.breath(_player, much)
	_player.habit.take("cigarro", 0.62 / drags * much, 1.4 / drags * much, burn > 0.8)
	if Events.world is City:
		Haze.puff(Events.world, _player.cam.global_position, much)


## Entre os dedos: atravessado no meio do indicador e do medio, a brasa para fora.
func _fingers() -> Transform3D:
	var sk := _hands._rig.sk
	var at := func(bone: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin
	var a: Vector3 = at.call("index2_l")
	var b: Vector3 = at.call("middle2_l")
	var tip: Vector3 = at.call("index3_l")
	var along := (tip - a).normalized()
	var out := along.cross(b - a).normalized()
	var cam := _player.cam.global_basis
	if out.dot(-cam.z + cam.y * 0.3) < 0.0:
		out = -out
	var mid := (a + b) / 2.0 + along * 0.014
	return Transform3D(Basis.looking_at(out, cam.y), mid - out * 0.018)


func _place() -> void:
	var lips := _hands.global_transform.orthonormalized() * MOUTH * Transform3D(Basis.from_euler(Vector3(0.12, -0.1, 0)), Vector3.ZERO)
	var hand := _fingers()
	global_transform = hand.interpolate_with(lips, smoothstep(0.0, 1.0, _at_mouth))
	var paper := maxf(0.004, (LONG - FILTER) * clampf(burn, 0.0, 1.0))
	_paper.scale = Vector3(1, paper, 1)
	_paper.position.z = -FILTER - paper / 2.0
	_ember.position.z = -FILTER - paper - 0.001
	_ash.position.z = _ember.position.z - 0.004
	_ash.visible = _lit
	_ember.visible = _lit
	_coal.albedo_color = Color("9a6433").lerp(Color("f0b060"), clampf(_glow, 0.0, 1.0))
	_ember.material_override = _coal
	_wisp.position.z = _ash.position.z
	_wisp.emitting = _lit and visible
	if step == Step.STRIKE:
		var end := global_transform * Vector3(0, 0, _ember.position.z)
		var up := _player.cam.global_basis.y
		if is_instance_valid(_fire):
			_fire.global_position = end + up * 0.009 - _player.cam.global_basis.z * 0.012
		if is_instance_valid(_lighter):
			var rise := smoothstep(0.35, 0.9, _t) * smoothstep(2.1, 1.9, _t)
			_lighter.global_transform = Transform3D(_player.cam.global_basis.orthonormalized() * Basis.from_euler(Vector3(0, 0.5, 0.1)), end - _player.cam.global_basis.z * 0.014 - up * (0.052 + 0.2 * (1.0 - rise)))


## Joga longe: gira no ar, e se ainda esta aceso acende o liquido onde cair.
func flick() -> void:
	if step == Step.OUT:
		return
	Sfx.play("swing", _player.cam.global_position, -18.0, "Things", 1.5)
	_leave()
	var v := -_player.cam.global_basis.z * 5.5 + Vector3.UP * 1.3
	var p := _player.cam.global_position - _player.cam.global_basis.z * 0.3 - Vector3.UP * 0.05
	for i in 240:
		var d := get_physics_process_delta_time()
		v.y -= 9.8 * d
		var q := PhysicsRayQueryParameters3D.create(p, p + v * d * 1.2, Usable.WORLD | Usable.WALL | Usable.LOOSE)
		q.exclude = [_player.get_rid()] + (Events.world as City).bodies()
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if Water.at(p):
			break
		if hit:
			p = hit.position + hit.normal * THICK
			if hit.normal.y > 0.6:
				break
			v = v.bounce(hit.normal) * 0.25
		else:
			p += v * d
		global_position = p
		rotation += Vector3(9, 4, 0) * d
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	global_position = p
	rotation = Vector3(0, randf() * TAU, 0)
	_rest()


## No chao: brasa acesa encosta no que houver.
func _rest() -> void:
	if _lit and not Water.at(global_position):
		Fire.spark(global_position, 0.12, 0.6)
	await get_tree().create_timer(2.5).timeout
	_wisp.emitting = false
	_ember.visible = false
	await get_tree().create_timer(38.0).timeout
	queue_free()


## Sai da mao ou da boca e passa a ser do mundo.
func _leave() -> void:
	step = Step.OUT
	_player.smoking = null
	for n: Variant in [_lighter, _fire]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	var world := _player.get_parent()
	var was := global_transform
	get_parent().remove_child(self)
	world.add_child(self)
	global_transform = was


## Acabou: a ponta cai no chao e fica um tempo. Alguem limpa.
func _finish() -> void:
	_leave()
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, Usable.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var floor_: Vector3 = hit.position if hit else from + Vector3.DOWN * 1.6
	var t := create_tween()
	t.tween_property(self, "global_position", floor_ + Vector3.UP * THICK - _player.global_basis.z * 0.2, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(self, "rotation", Vector3(0, randf() * TAU, 0), 0.45)
	t.tween_callback(_rest)


func drop() -> void:
	if step != Step.OUT:
		_finish()
