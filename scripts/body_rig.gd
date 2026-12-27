class_name BodyRig
extends RefCounted
## Toca as capturas de movimento (assets/animations/human.tres) no esqueleto e soma gestos por cima:
## olhar, mao no peito, segurar item, peito ofegante. Trocar de clipe funde a partir da pose atual.
## Os ossos nao tem rotacao de repouso: girar em X negativo leva o membro para a frente.

const LIB: AnimationLibrary = preload("res://assets/animations/human.tres")
const MALE_HIP := 0.95 ## as capturas foram gravadas para esta altura de quadril

var sk: Skeleton3D
var phase := 0.0 ## fase do passo, 0..1; o pe esquerdo toca o chao em 0
var clip := ""
var time := 0.0 ## segundos desde que o clipe atual comecou
var _b := {}
var _halves: Array[Array] = [] ## [meia-junta, osso, diferenca de prisao]
var _loose: Array[Array] = [] ## punhos: a captura nao os move, entao voltam ao repouso a cada quadro
var _hip_scale := 1.0
var extras := {} ## o que tools/people_build.py mediu: eixos dos dedos, voz, idade
var curl := 0.3 ## dedos: 0 abertos, 1 punho fechado. So em quem tem dedos presos a "fing_l"
var _curl := 0.3
var gaze := Vector2.ZERO ## giro dos olhos dentro da cabeca
var _jolt := Vector3.ZERO ## solavanco: eixo x angulo, no espaco do corpo
var _jolt_speed := Vector3.ZERO
var _from: Array[Quaternion] = []
var _from_hips: Vector3
var _fade := 0.0
var layer_time := 0.0 ## segundos do clipe de cima
var _layer := "" ## clipe so dos bracos, por cima do que o corpo faz
var _layer_w := 0.0
var _layer_was := {} ## osso -> pose do clipe de cima anterior
var _layer_mix := 0.0
var _legs := 0.0 ## quanto as pernas pisam no lugar, ao girar parado
static var _tracks := {} ## clipe -> {osso: trilha}
const UPPER := {"chest": 0.4, "arm_l": 1.0, "fore_l": 1.0, "arm_r": 1.0, "fore_r": 1.0}
const LEGS: PackedStringArray = ["thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
var _fade_speed := 4.0


func _init(root: Node) -> void:
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
	for n: String in _b:
		if n.ends_with("_h"):
			var c := sk.get_bone_rest(_b[n]).basis.get_rotation_quaternion()
			_halves.append([_b[n], _b[n.trim_suffix("_h")], c * c])
	for n: String in ["hand_l", "hand_r"]:
		if _b.has(n):
			_loose.append([_b[n], sk.get_bone_rest(_b[n]).basis.get_rotation_quaternion()])
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("extras") and (n.get_meta("extras") as Dictionary).has("voice"):
			extras = n.get_meta("extras")
	_hip_scale = sk.get_bone_rest(_b.hips).origin.y / MALE_HIP


static func speed_of(id: String) -> float:
	return LIB.get_animation(id).get_meta("speed")


static func length_of(id: String) -> float:
	return LIB.get_animation(id).length


## Onde o clipe de queda termina (ou o de levantar comeca): quadril (x, z) e para onde aponta a cabeca (z).
static func spot_of(id: String, which: String) -> Vector3:
	var m: Array = LIB.get_animation(id).get_meta(which)
	return Vector3(m[0], m[1], m[2])


## Troca o corpo de lugar sem que a pose se mexa no mundo: `body` vai para `to` e o quadril compensa.
func rebase(body: Node3D, to: Transform3D) -> void:
	var world := sk.global_transform * sk.get_bone_pose(_b.hips)
	body.global_transform = to
	var l := sk.global_transform.affine_inverse() * world
	sk.set_bone_pose_position(_b.hips, l.origin)
	sk.set_bone_pose_rotation(_b.hips, l.basis.get_rotation_quaternion())


func hip_scale() -> float:
	return _hip_scale * sk.global_basis.get_scale().x


func done() -> bool:
	return LIB.has_animation(clip) and time >= LIB.get_animation(clip).length


## Clipe parado ou de uma vez so. Os que repetem dao a volta sozinhos; os outros param no ultimo quadro.
func play(id: String, delta: float, fade := 0.35) -> void:
	_change(id, fade)
	time += delta
	var a := LIB.get_animation(id)
	_write(a, fmod(time, a.length) if a.loop_mode != Animation.LOOP_NONE else minf(time, a.length), null, 0.0, delta)


## Anda `distance` metros. `other` e `mix` misturam dois passos na mesma fase (andar -> correr).
## Devolve true quando um pe toca o chao.
func move(id: String, distance: float, delta: float, other := "", mix := 0.0) -> bool:
	_change("move:" + id, 0.25)
	time += delta
	var a := LIB.get_animation(id)
	var o: Animation = LIB.get_animation(other) if other != "" else null
	var stride: float = speed_of(id) * a.length
	if o:
		stride = lerpf(stride, speed_of(other) * o.length, mix)
	var before := phase
	phase = fposmod(phase + distance / stride, 1.0)
	_write(a, phase * a.length, o, mix, delta)
	return floorf(before * 2.0) != floorf(phase * 2.0)


func _change(id: String, fade: float) -> void:
	if id == clip:
		return
	if clip != "":
		_from.clear()
		for i in sk.get_bone_count():
			_from.append(sk.get_bone_pose_rotation(i))
		_from_hips = sk.get_bone_pose_position(_b.hips)
		_fade = 1.0
		_fade_speed = 1.0 / maxf(fade, 0.01)
	clip = id
	time = 0.0


func _write(a: Animation, t: float, o: Animation, mix: float, delta: float) -> void:
	_fade = move_toward(_fade, 0.0, delta * _fade_speed)
	var w := smoothstep(0.0, 1.0, _fade)
	for h in _loose:
		sk.set_bone_pose_rotation(h[0], h[1])
	for i in a.get_track_count():
		var bone: int = _b[a.track_get_path(i).get_concatenated_subnames()]
		if a.track_get_type(i) == Animation.TYPE_POSITION_3D:
			var p := a.position_track_interpolate(i, t)
			if o:
				p = p.lerp(o.position_track_interpolate(i, phase * o.length), mix)
			p *= _hip_scale
			sk.set_bone_pose_position(bone, p.lerp(_from_hips, w))
		else:
			var q := a.rotation_track_interpolate(i, t)
			if o:
				q = q.slerp(o.rotation_track_interpolate(i, phase * o.length), mix)
			sk.set_bone_pose_rotation(bone, q.slerp(_from[bone], w) if w > 0.0 else q)


static func _track(id: String, bone: String) -> int:
	if not _tracks.has(id):
		var a := LIB.get_animation(id)
		var map := {}
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				map[a.track_get_path(i).get_concatenated_subnames()] = i
		_tracks[id] = map
	return _tracks[id].get(bone, -1)


## Um segundo clipe so do tronco para cima: falar sentado, acenar andando, comer em qualquer lugar. "" solta.
## Chamar todo quadro, depois de play() ou move(). Com `arm`, so o braco daquele lado.
func layer(id: String, delta: float, fade := 0.35, arm := "") -> void:
	if id != "" and id != _layer:
		_layer_was.clear()
		_layer_mix = _layer_w
		if _layer_w > 0.0:
			for b: String in UPPER:
				_layer_was[b] = _layer_pose(b)
		_layer = id
		layer_time = 0.0
	_layer_w = move_toward(_layer_w, float(id != ""), delta / maxf(fade, 0.01))
	_layer_mix = move_toward(_layer_mix, 0.0, delta / maxf(fade, 0.01))
	if _layer == "" or _layer_w <= 0.0:
		_layer = ""
		return
	layer_time += delta
	var w := smoothstep(0.0, 1.0, _layer_w)
	for b: String in UPPER:
		if arm != "" and not b.ends_with(arm):
			continue
		var q := _layer_pose(b)
		if _layer_mix > 0.0 and _layer_was.has(b):
			q = q.slerp(_layer_was[b], smoothstep(0.0, 1.0, _layer_mix))
		var i: int = _b[b]
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(q, w * float(UPPER[b])))


func _layer_pose(bone: String) -> Quaternion:
	var a := LIB.get_animation(_layer)
	var t := fmod(layer_time, a.length) if a.loop_mode != Animation.LOOP_NONE else minf(layer_time, a.length)
	return a.rotation_track_interpolate(_track(_layer, bone), t)


func layer_done() -> bool:
	return _layer == "" or layer_time >= LIB.get_animation(_layer).length


## Quem gira parado pisa no lugar, em vez de deslizar sobre os pes. `turned` = radianos deste quadro.
func step_around(turned: float, delta: float) -> bool:
	var rate := absf(turned) / maxf(delta, 0.001)
	_legs = move_toward(_legs, clampf((rate - 0.35) * 0.9, 0.0, 0.65), delta * 3.5)
	if _legs <= 0.0:
		return false
	var before := phase
	phase = fposmod(phase + absf(turned) * 0.42, 1.0)
	var a := LIB.get_animation("walk_c")
	for b in LEGS:
		var i: int = _b[b]
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(a.rotation_track_interpolate(_track("walk_c", b), phase * a.length), _legs))
	return floorf(before * 2.0) != floorf(phase * 2.0)


## Empurrao no tronco vindo de `way` (mundo): o corpo cede e volta, como mola.
func jolt(way: Vector3, strength: float) -> void:
	var l := (sk.global_basis.inverse() * way).normalized()
	_jolt_speed += Vector3.UP.cross(l) * strength * 9.0 + Vector3.UP * l.x * strength * 5.0


func _shake(delta: float) -> void:
	if _jolt.length_squared() < 1e-6 and _jolt_speed.length_squared() < 1e-6:
		return
	delta = minf(delta, 0.033)
	_jolt_speed += (-_jolt * 95.0 - _jolt_speed * 9.0) * delta
	_jolt = (_jolt + _jolt_speed * delta).limit_length(0.9)
	add("hips", _jolt.x * 0.25, _jolt.y * 0.2, _jolt.z * 0.25)
	add("chest", _jolt.x * 0.65, _jolt.y * 0.8, _jolt.z * 0.65)
	# a cabeca fica para tras e os bracos voam
	add("neck", -_jolt.x * 0.55, -_jolt.y * 0.4, -_jolt.z * 0.5)
	for s: String in ["l", "r"]:
		add("arm_" + s, _jolt.x * 0.7, 0.0, _jolt.z * 0.5 + (0.35 if s == "l" else -0.35) * _jolt.length())
		add("fore_" + s, -_jolt.length() * 0.8)


## Fecha o quadro: cada meia-junta gira metade do que a junta girou, e a pele dobra em curva.
## Chamar por ultimo, depois de todos os gestos.
func settle(delta := 0.0) -> void:
	if delta > 0.0:
		_shake(delta)
	_small_bones(delta)
	for h in _halves:
		var q: Quaternion = sk.get_bone_pose_rotation(h[1]) * (h[2] as Quaternion)
		sk.set_bone_pose_rotation(h[0], Quaternion.IDENTITY.slerp(q if q.w >= 0.0 else -q, 0.5))


## Dedos, ponta dos pes e olhos: ossos que as capturas nao mexem.
func _small_bones(delta: float) -> void:
	if not extras.has("curl_l"):
		return
	_curl = lerpf(_curl, curl, 1.0 - exp(-delta * 7.0))
	for s: String in ["l", "r"]:
		var k: Array = extras["curl_" + s]
		var t: Array = extras["thumb_" + s]
		var axis := Vector3(k[0], k[1], k[2])
		sk.set_bone_pose_rotation(_b["fing_" + s], Quaternion(axis, _curl * 1.25))
		sk.set_bone_pose_rotation(_b["tips_" + s], Quaternion(axis, _curl * 1.45))
		sk.set_bone_pose_rotation(_b["thumb_" + s], Quaternion(Vector3(t[0], t[1], t[2]).normalized(), _curl * 0.6))
		# com o calcanhar no ar, os dedos do pe continuam no chao
		var foot := sk.get_bone_global_pose(_b["foot_" + s])
		var down := asin(clampf(-(foot.basis * Vector3(0, 0, 1)).y, -1.0, 1.0))
		sk.set_bone_pose_rotation(_b["toe_" + s], Quaternion(Vector3.RIGHT, -clampf(down, 0.0, 0.75) * smoothstep(0.42, 0.2, foot.origin.y)))
		sk.set_bone_pose_rotation(_b["eye_" + s], Quaternion.from_euler(Vector3(gaze.y, gaze.x, 0)))


## Leva a mao ate `target` (espaco do esqueleto) dobrando ombro e cotovelo; `pole` diz para onde o cotovelo aponta.
## `amount` 0 = fica a animacao, 1 = alcanca. O giro da mao se reparte entre antebraco e pulso, como no braco de verdade.
## `wrist` = quanto o punho pode dobrar em relacao ao antebraco (radianos); negativo = mao reta, sem olhar o giro do alvo.
func reach(side: String, target: Transform3D, pole: Vector3, amount: float, wrist := 0.4) -> void:
	var arm: int = _b["arm_" + side]
	var fore: int = _b["fore_" + side]
	var hand: int = _b["hand_" + side]
	var up := sk.get_bone_rest(fore).origin
	var low := sk.get_bone_rest(hand).origin
	var chest := sk.get_bone_global_pose(_b.chest)
	var shoulder := chest * sk.get_bone_rest(arm).origin
	var a := up.length()
	var b := low.length()
	var to := target.origin - shoulder
	var d := clampf(to.length(), absf(a - b) + 0.05, (a + b) * 0.995)
	var dir := to.normalized()
	var side_way := (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a + d * d - b * b) / (2.0 * d)
	var elbow := dir * along + side_way * sqrt(maxf(0.0, a * a - along * along))
	var base := chest.basis.get_rotation_quaternion()
	var q_arm := Quaternion((base * up).normalized(), elbow.normalized()) * base
	var lower := (dir * d - elbow).normalized()
	var q_fore := Quaternion((q_arm * low).normalized(), lower) * q_arm
	var straight := q_fore * sk.get_bone_rest(hand).basis.get_rotation_quaternion()
	var q_hand := target.basis.get_rotation_quaternion()
	if wrist < 0.0:
		q_hand = straight
	else:
		# ninguem dobra o punho a noventa graus: o que passa do limite volta para a linha do braco
		var axis := q_hand * Vector3.FORWARD
		var bend := axis.angle_to(lower)
		if bend > wrist:
			q_hand = Quaternion(axis, axis.slerp(lower, (bend - wrist) / bend)) * q_hand
	var off := q_hand * (q_fore * sk.get_bone_rest(hand).basis.get_rotation_quaternion()).inverse()
	var twist := wrapf(2.0 * atan2(Vector3(off.x, off.y, off.z).dot(lower), off.w), -PI, PI)
	q_fore = Quaternion(lower, twist * 0.6) * q_fore
	for e: Array in [[arm, base.inverse() * q_arm], [fore, q_arm.inverse() * q_fore], [hand, q_fore.inverse() * q_hand.normalized()]]:
		sk.set_bone_pose_rotation(e[0], sk.get_bone_pose_rotation(e[0]).slerp((e[1] as Quaternion).normalized(), amount))


## Mao a um ponto do mundo, com o punho reto: apertar uma ferida, segurar o braco de alguem.
func touch(side: String, at: Vector3, amount: float) -> void:
	var q := 1.0 if side == "l" else -1.0
	var p := sk.global_transform.affine_inverse() * at
	# o pulso para um palmo antes, e do lado de fora do corpo
	var out := Vector3(p.x, 0, p.z)
	out = out.normalized() if out.length() > 0.02 else Vector3.BACK
	reach(side, Transform3D(Basis.IDENTITY, p + out * 0.05 + Vector3(q * 0.09, -0.02, 0.05)), Vector3(q * 0.9, -0.7, -0.35), amount, -1.0)


## Fica num ponto do clipe, 0..1 (o pulo segue a velocidade de subida, nao o relogio).
func hold_at(id: String, t: float, delta: float, fade := 0.12) -> void:
	_change(id, fade)
	time += delta
	var a := LIB.get_animation(id)
	_write(a, clampf(t, 0.0, 1.0) * a.length, null, 0.0, delta)


## Os gestos abaixo valem so para este quadro: chamar depois de play() ou move().
func rot(bone: String, x: float, y := 0.0, z := 0.0, blend := 1.0) -> void:
	var q := Quaternion.from_euler(Vector3(x, y, z))
	sk.set_bone_pose_rotation(_b[bone], sk.get_bone_pose_rotation(_b[bone]).slerp(q, blend))


func add(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	sk.set_bone_pose_rotation(_b[bone], sk.get_bone_pose_rotation(_b[bone]) * Quaternion.from_euler(Vector3(x, y, z)))


func hand_to_chest(amount: float) -> void:
	rot("arm_r", -0.45, 0.0, -0.05, amount)
	rot("fore_r", -1.35, 1.15, 0.0, amount)


## `amount` = quanto o olhar substitui o movimento de cabeca da captura.
func head(yaw: float, pitch: float, amount := 1.0) -> void:
	add("chest", 0.0, yaw * 0.16 * amount)
	rot("neck", pitch * 0.4, yaw * 0.38, 0, amount)
	rot("head", pitch * 0.6, yaw * 0.46, 0, amount)


## Peito sobe e desce com o folego curto. `chest` 0..1 = pulmao cheio.
func breathe(chest: float, effort: float) -> void:
	add("chest", (0.16 - chest * 0.13) * effort)
	for s: float in [1.0, -1.0]:
		add("arm_l" if s > 0.0 else "arm_r", 0.0, 0.0, s * chest * effort * 0.09)


## Altura da base da cabeca em repouso, em metros.
func head_height() -> float:
	return sk.get_bone_global_rest(_b.head).origin.y


func bone_point(bone: String, offset: Vector3) -> Vector3:
	return sk.global_transform * (sk.get_bone_global_pose(_b[bone]) * offset)
