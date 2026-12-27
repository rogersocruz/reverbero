class_name Hands
extends Node3D
## Bracos do jogador. Eles sao do corpo (player.glb): soltos, seguem a animacao e balancam com o passo; para pegar,
## segurar, empurrar ou atacar, sobem ate a pose pedida diante dos olhos. Cada pose diz onde fica o pulso, como ele gira e quanto cada dedo fecha;
## tudo passa de uma pose para outra com mola, entao nenhum gesto comeca ou termina de repente.
## A pegada vem da ETIQUETA do objeto, nunca do item.

const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
## pos: pulso (x positivo = para fora). rot: graus. curl: dedo fechado 0..1, do polegar ao minimo.
const POSES := {
	"rest": {"pos": Vector3(0.2, -0.29, -0.33), "rot": Vector3(20, 8, 24), "curl": [0.05, 0.14, 0.18, 0.24, 0.3]},
	"run": {"pos": Vector3(0.19, -0.26, -0.3), "rot": Vector3(24, 14, 72), "curl": [0.65, 0.8, 0.85, 0.9, 0.9]},
	"crouch": {"pos": Vector3(0.2, -0.27, -0.32), "rot": Vector3(14, 14, 0), "curl": [0.0, 0.08, 0.1, 0.13, 0.18]},
	"tired": {"pos": Vector3(0.19, -0.28, -0.32), "rot": Vector3(8, 16, 14), "curl": [0.12, 0.3, 0.36, 0.42, 0.48]},
	"reach": {"pos": Vector3(0.1, -0.13, -0.4), "rot": Vector3(6, 6, 30), "curl": [0.0, 0.02, 0.04, 0.08, 0.12]},
	"push": {"pos": Vector3(0.08, -0.12, -0.42), "rot": Vector3(8, 6, 12), "curl": [0.55, 0.0, 0.8, 0.9, 0.9]},
	"blade": {"pos": Vector3(0.18, -0.275, -0.345), "rot": Vector3(16, 10, 58), "curl": [0.7, 0.86, 0.9, 0.93, 0.95]},
	"cup": {"pos": Vector3(0.17, -0.27, -0.34), "rot": Vector3(8, 14, 82), "curl": [0.12, 0.5, 0.52, 0.55, 0.6]},
	"object": {"pos": Vector3(0.17, -0.27, -0.34), "rot": Vector3(14, 16, 104), "curl": [0.4, 0.5, 0.52, 0.55, 0.6]},
	"snack": {"pos": Vector3(0.18, -0.235, -0.33), "rot": Vector3(18, 22, 128), "curl": [0.3, 0.5, 0.56, 0.62, 0.68]},
	"pistol": {"pos": Vector3(0.17, -0.2, -0.4), "rot": Vector3(4, 4, 84), "curl": [0.35, 0.62, 0.86, 0.9, 0.93]},
	"sight": {"pos": Vector3(0.05, -0.1, -0.42), "rot": Vector3(4, 4, 84), "curl": [0.35, 0.62, 0.86, 0.9, 0.93]},
	"windup": {"pos": Vector3(0.35, -0.2, -0.36), "rot": Vector3(52, -14, 60), "curl": [0.5, 0.7, 0.75, 0.8, 0.85]},
	"fling": {"pos": Vector3(0.06, -0.06, -0.52), "rot": Vector3(-8, 10, 20), "curl": [0.0, 0.05, 0.05, 0.08, 0.12]},
	"wave": {"pos": Vector3(0.24, 0.0, -0.42), "rot": Vector3(72, 0, 0), "curl": [0.0, 0.03, 0.03, 0.05, 0.08]},
	"wheel": {"pos": Vector3(0.15, -0.27, -0.33), "rot": Vector3(30, 14, 40), "curl": [0.45, 0.8, 0.82, 0.84, 0.86]},
	"shaft": {"pos": Vector3(0.16, -0.3, -0.33), "rot": Vector3(18, 26, 78), "curl": [0.6, 0.8, 0.84, 0.88, 0.9]},
	"mouth": {"pos": Vector3(0.05, -0.15, -0.2), "rot": Vector3(48, 40, 82), "curl": [0.15, 0.5, 0.52, 0.55, 0.6]},
	"back": {"pos": Vector3(0.27, -0.05, -0.16), "rot": Vector3(50, -10, 60), "curl": [0.5, 0.6, 0.62, 0.65, 0.7]},
	"palm": {"pos": Vector3(0.12, -0.17, -0.47), "rot": Vector3(62, 4, 12), "curl": [0.0, 0.06, 0.05, 0.08, 0.14]},
	"palm_back": {"pos": Vector3(0.17, -0.22, -0.2), "rot": Vector3(66, 6, 16), "curl": [0.05, 0.16, 0.15, 0.18, 0.24]},
	"photo": {"pos": Vector3(0.12, -0.2, -0.36), "rot": Vector3(20, 20, 50), "curl": [0.35, 0.55, 0.6, 0.65, 0.7]},
	"study": {"pos": Vector3(0.07, -0.16, -0.14), "rot": Vector3(20, 20, 50), "curl": [0.35, 0.55, 0.6, 0.65, 0.7]},
	"camera": {"pos": Vector3(0.2, -0.24, -0.32), "rot": Vector3(8, 14, 82), "curl": [0.2, 0.45, 0.5, 0.55, 0.6]},
	"eye": {"pos": Vector3(0.1, -0.15, -0.21), "rot": Vector3(8, 14, 82), "curl": [0.2, 0.45, 0.5, 0.55, 0.6]},
	"carry": {"pos": Vector3(0.24, -0.17, -0.42), "rot": Vector3(-10, 6, 60), "curl": [0.6, 0.85, 0.9, 0.92, 0.95]},
	"away": {"pos": Vector3(0.36, 0.06, 0.02), "rot": Vector3(60, 60, 84), "curl": [0.35, 0.62, 0.86, 0.9, 0.93]},
	"self": {"pos": Vector3(0.09, -0.16, -0.4), "rot": Vector3(14, 166, 84), "curl": [0.35, 0.62, 0.86, 0.9, 0.93]},
	"pluck": {"pos": Vector3(-0.05, -0.215, -0.31), "rot": Vector3(24, 34, 34), "curl": [0.35, 0.3, 0.34, 0.5, 0.6]},
	"smoke": {"pos": Vector3(0.16, -0.25, -0.34), "rot": Vector3(34, 20, 40), "curl": [0.3, 0.18, 0.2, 0.55, 0.65]},
	"smoke_mouth": {"pos": Vector3(0.07, -0.17, -0.2), "rot": Vector3(52, 58, 20), "curl": [0.3, 0.16, 0.18, 0.5, 0.6]},
	"flame": {"pos": Vector3(0.07, -0.21, -0.2), "rot": Vector3(40, 30, 88), "curl": [0.35, 0.6, 0.66, 0.7, 0.75]},
	"support": {"pos": Vector3(0.17, -0.27, -0.34), "rot": Vector3(14, 16, 104), "curl": [0.25, 0.3, 0.32, 0.35, 0.4]},
	"chest": {"pos": Vector3(0.1, -0.19, -0.27), "rot": Vector3(28, 62, 20), "curl": [0.15, 0.2, 0.24, 0.28, 0.32]},
}
## rot.z = quanto o polegar sobe (0 = palma para baixo, 90 = aperto de mao).
## Etiqueta -> pose de segurar e como o objeto encaixa na palma (posicao, rotacao em graus no osso da mao).
## Golpes, em sequencia: [fracao do tempo, pulso, giro]. O ultimo trecho volta sozinho para a pose de segurar.
## `sweep` = para onde a lamina corre, no espaco da camera; `turn` = quanto o tronco gira com o braco.
const SWINGS := {
	"slash": {"time": 0.58, "hit": 0.42, "sweep": Vector3(-1, -0.42, 0), "turn": 0.5, "keys": [[0.26, Vector3(0.3, -0.03, -0.2), Vector3(38, -42, 30)], [0.45, Vector3(0.05, -0.15, -0.44), Vector3(6, 14, 18)], [0.6, Vector3(-0.17, -0.3, -0.3), Vector3(-14, 74, 8)]]},
	"backhand": {"time": 0.56, "hit": 0.42, "sweep": Vector3(1, 0.12, 0), "turn": -0.45, "keys": [[0.26, Vector3(-0.13, -0.17, -0.25), Vector3(8, 82, 160)], [0.45, Vector3(0.06, -0.14, -0.45), Vector3(4, 10, 150)], [0.62, Vector3(0.31, -0.12, -0.24), Vector3(10, -52, 130)]]},
	"chop": {"time": 0.86, "hit": 0.5, "sweep": Vector3(-0.15, -1, 0), "turn": 0.35, "keys": [[0.34, Vector3(0.2, 0.12, -0.12), Vector3(78, -6, 66)], [0.52, Vector3(0.06, -0.12, -0.46), Vector3(-8, 6, 66)], [0.66, Vector3(0.03, -0.36, -0.36), Vector3(-46, 10, 66)]]},
	"hew": {"time": 0.84, "hit": 0.47, "sweep": Vector3(-1, -0.25, 0), "turn": 0.75, "keys": [[0.32, Vector3(0.38, 0.0, -0.12), Vector3(34, -64, 24)], [0.5, Vector3(0.06, -0.13, -0.46), Vector3(4, 12, 12)], [0.66, Vector3(-0.2, -0.24, -0.26), Vector3(-10, 84, 6)]]},
	"stab": {"time": 0.66, "hit": 0.4, "sweep": Vector3(0.15, -1, 0), "turn": 0.35, "keys": [[0.26, Vector3(0.23, -0.24, -0.1), Vector3(14, 4, 74)], [0.42, Vector3(0.05, -0.14, -0.5), Vector3(-3, 8, 74)], [0.58, Vector3(0.05, -0.16, -0.46), Vector3(-6, 8, 96)]]},
}
const CHOPS: PackedStringArray = ["chop", "hew"] ## o machado: de cima para baixo, e de lado
const COMBO: PackedStringArray = ["slash", "backhand", "stab"]
## `face`: em vez de `turn`, como o objeto fica diante dos olhos (graus, no espaco da camera).
const GRIPS := {
	"paper": {"pose": "photo", "at": Vector3(-0.03, -0.03, -0.17), "face": Vector3(90, 0, 0), "nudge": Vector3(-0.005, 0.01, 0)},
	"takes_photos": {"pose": "camera", "at": Vector3(0.0, -0.09, -0.1), "face": Vector3(0, 180, 0)},
	"shoots": {"pose": "pistol", "at": Vector3(0.0, -0.055, -0.085), "face": Vector3(0, 0, 0), "nudge": Vector3(-0.012, 0.045, -0.052)},
	"bag": {"pose": "carry", "at": Vector3(0.0, -0.06, -0.085), "face": Vector3(0, 100, 0)},
	"zooms": {"pose": "camera", "at": Vector3(0.0, -0.07, -0.1), "face": Vector3(0, 0, 0)},
	"rings": {"pose": "cup", "at": Vector3(-0.125, -0.06, -0.085), "turn": Vector3(0, 0, -90)},
	"plays_music": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.13), "face": Vector3(18, 25, 0), "nudge": Vector3(-0.03, 0.045, -0.03)},
	"marks": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.16), "face": Vector3(35, 25, 0), "nudge": Vector3(-0.02, 0.02, -0.03)},
	"edible": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(16, 20, 0), "nudge": Vector3(-0.03, 0.024, -0.02)},
	"heals": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(16, 20, 0), "nudge": Vector3(-0.03, 0.024, -0.02)},
	"blows": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.15), "face": Vector3(10, 20, 0), "nudge": Vector3(-0.026, 0.012, -0.02)},
	"smokes": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(20, 25, 0)},
	"lights": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(5, 20, 0)},
	"snorts": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(10, 20, 0)},
	"chops": {"pose": "blade", "at": Vector3(-0.06, -0.066, -0.13), "turn": Vector3(0, -40, 0)},
	"cuts": {"pose": "blade", "at": Vector3(-0.06, -0.066, -0.13), "turn": Vector3(0, -40, 0)},
	"handle": {"pose": "carry", "at": Vector3(0.0, -0.06, -0.085), "face": Vector3(0, 100, 0)},
	"fuel": {"pose": "cup", "at": Vector3(0.018, -0.076, -0.09), "turn": Vector3(0, 0, 90)},
	"holds_liquid": {"pose": "cup", "at": Vector3(0.018, -0.076, -0.09), "turn": Vector3(0, 0, 90)},
	"long": {"pose": "shaft", "at": Vector3(0.0, -0.066, -0.085), "turn": Vector3(0, 0, 90)},
	"cleans": {"pose": "snack", "at": Vector3(0.0, -0.05, -0.14), "face": Vector3(16, 20, 0), "nudge": Vector3(-0.03, 0.018, -0.02)},
	"": {"pose": "object", "at": Vector3(0.0, -0.07, -0.085), "turn": Vector3(0, 0, 90)},
}

@export var follow := 11.0 ## rapidez para chegar na pose
@export var sway := 0.0011 ## atraso das maos quando a camera gira
@export var pick_time := 0.5
@export var always_up := false ## maos sempre a vista, mesmo vazias
@export var raise_speed := 4.5
@export var elbow := Vector3(0.27, -0.46, 0.02) ## de onde o braco sai quando se estica
signal struck(kind: String) ## o instante em que o golpe encosta
var player: Player
var grip := Node3D.new() ## o objeto segurado e filho daqui
var _rig: BodyRig
var _lift := {"right": 0.0, "left": 0.0} ## 0 = braco solto, 1 = na pose
var _state := {}
var _item: Usable
var _item_from: Transform3D
var _pick := 0.0 ## 1 -> 0 enquanto pega
var _pick_for := 0.5 ## quanto dura esta pegada
var _pick_at := Vector3.ZERO ## onde o objeto estava, no mundo
var _offset := Transform3D.IDENTITY ## do objeto na mao, no instante em que ela o alcanca
var _gripped := false ## os dedos ja fecharam nele
var _fit := {} ## encaixe na forma do objeto (grasp.gd)
var _closed := 0.0 ## 0 aberta, 1 fechada em volta do objeto
var _tall := 0.0 ## quao longe do chao dos olhos ele esta: decide quanto se abaixa
var _let_go := 0.0
var _push := 0.0
var _swing := "" ## golpe em curso
var _swing_time := 0.0
var _swung := false
var _swing_from := Vector3.ZERO
var _swing_from_rot := Vector3.ZERO
var _combo := 0
var _since := 9.0 ## segundos desde o ultimo golpe
var _stick := 0.0 ## a lamina prende um instante na carne
var _use := 0.0 ## levar a boca
var study := false ## papel erguido diante dos olhos
var _shoot := 0.0 ## a camera no olho
var _shaking := 0.0 ## o sino balanca
var _recoil := 0.0
var _fling := 0.0
var _waving := 0.0
var _reload := 0.0
var steer := 0.0 ## -1..1, quanto o volante esta virado
var pain := 0.0 ## a dor de outro: a mao vai ao peito
var _aim := Vector3.ZERO ## alvo do gesto, no espaco da camera
var _look_lag := Vector2.ZERO
var _retract := 0.0
var _time := 0.0
var _left_taken := false


func setup(p: Player) -> void:
	player = p
	_rig = p.rig
	for side: String in ["right", "left"]:
		var rest: Dictionary = POSES.rest
		_state[side] = {"pos": rest.pos + Vector3.DOWN * 0.2, "rot": rest.rot, "bend": 0.0, "curl": (rest.curl as Array).duplicate()}
	var at := BoneAttachment3D.new()
	at.bone_name = "hand_r"
	_rig.sk.add_child(at)
	at.add_child(grip)


func look(rel: Vector2) -> void:
	_look_lag = (_look_lag + rel * sway).limit_length(0.07)


func busy() -> bool:
	return _pick > 0.0 or _swing != "" or _use > 0.0 or _shoot > 0.0 or _shaking > 0.0 or _reload > 0.0


func grip_of(item: Usable) -> Dictionary:
	for tag: String in GRIPS:
		if tag != "" and item.has_tag(tag):
			return GRIPS[tag]
	return GRIPS[""]


## A mao vai ate o objeto, fecha e volta com ele. O item ja e do jogador; so a imagem demora.
func take(item: Usable) -> void:
	_item = item
	_item_from = item.global_transform
	_aim = _local(item.global_position)
	item.reparent(grip)
	study = false
	_pick = 1.0
	_pick_at = _item_from * item.extent().get_center()
	_tall = clampf(player.cam.global_position.y - _pick_at.y - 0.55, 0.0, 0.95)
	# longe, no chao ou pesado: leva mais tempo
	_pick_for = pick_time + 0.4 * _tall + 0.05 * minf(item.kilos(), 6.0)
	_gripped = false
	_closed = 0.0
	_refit()


## Mede o objeto na mao. De novo quando ele muda de forma (uma mordida, um amassado).
func _refit() -> void:
	_fit = Grasp.fit(_rig.sk, _item, _home_of(_item), POSES[grip_of(_item).pose].curl)


## Quanto o corpo se abaixa agora, 0..1: desce, pega, volta.
func stoop() -> float:
	return _tall * smoothstep(1.0, 0.72, _pick) * smoothstep(0.0, 0.5, _pick)


func release(at: Vector3) -> void:
	if _item:
		_item.visible = true
	_item = null
	_fit = {}
	study = false
	_shoot = 0.0
	_shaking = 0.0
	player.scoping = false
	_pick = 0.0
	_let_go = 1.0
	_aim = _local(at)


func push(at: Vector3) -> void:
	_push = 1.0
	_aim = _local(at)


## Com algo na mao, os golpes se encadeiam; de maos vazias, e um empurrao.
func swing(kind := "") -> void:
	if kind == "":
		var set_ := CHOPS if _item and _item.has_tag("chops") else COMBO
		_combo = (_combo + 1) % set_.size() if _since < 1.1 else 0
		kind = set_[_combo]
	_swing = kind
	_swing_time = 0.0
	_swung = false
	_swing_from = _state.right.pos
	_swing_from_rot = _state.right.rot


## Encostou em alguem: a mao freia.
func stick() -> void:
	_stick = 0.075


func use_item() -> void:
	_use = 1.0


func shake() -> void:
	_shaking = 1.0


func aim_camera(long := 1.0) -> void:
	_shoot = long


func recoil() -> void:
	_recoil = 1.0


func fling() -> void:
	_fling = 1.0
	_let_go = 0.0


func wave() -> void:
	_waving = 1.0


func reload() -> void:
	_reload = 1.0


## Um pouco de sangue fica na lamina; a agua da pia tira.
func stain(amount: float) -> void:
	if _item == null:
		return
	for m: MeshInstance3D in _item.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null or mat.resource_name != "aco":
				continue
			if amount <= 0.0:
				m.set_surface_override_material(s, null)
				continue
			var wet := mat.duplicate() as StandardMaterial3D
			wet.albedo_color = mat.albedo_color.lerp(Wounds.BLOOD, amount)
			m.set_surface_override_material(s, wet)


func _run_swing(delta: float) -> void:
	_since += delta
	_stick -= delta
	if _swing == "":
		return
	_since = 0.0
	var shove := _swing == "shove"
	_swing_time += delta * (0.12 if _stick > 0.0 else 1.0) / (0.5 if shove else float(SWINGS[_swing].time))
	if not _swung and _swing_time >= (0.36 if shove else float(SWINGS[_swing].hit)):
		_swung = true
		struck.emit(_swing)
	if _swing_time >= 1.0:
		_swing = ""


## Quanto o tronco acompanha o golpe, em radianos.
func torso() -> float:
	if not SWINGS.has(_swing):
		return 0.0
	var t := _swing_time
	var wind := smoothstep(0.0, 0.26, t) * (1.0 - smoothstep(0.26, 0.45, t))
	var follow := smoothstep(0.3, 0.55, t) * (1.0 - smoothstep(0.65, 1.0, t))
	return float(SWINGS[_swing].turn) * (follow - wind * 0.8)


func _swing_pose(home: Dictionary) -> Array:
	var keys: Array = [[0.0, _swing_from, _swing_from_rot]] + (SWINGS[_swing].keys as Array) + [[1.0, home.pos, home.rot]]
	for i in keys.size() - 1:
		if _swing_time <= keys[i + 1][0] or i == keys.size() - 2:
			var t := clampf(inverse_lerp(keys[i][0], keys[i + 1][0], _swing_time), 0.0, 1.0)
			# arma devagar, desce acelerando, volta sem pressa
			t = t * t if i == 1 else (smoothstep(0.0, 1.0, t) if i != 2 else t)
			return [(keys[i][1] as Vector3).lerp(keys[i + 1][1], t), (keys[i][2] as Vector3).lerp(keys[i + 1][2], t)]
	return [home.pos, home.rot]


## Ponto do mundo no espaco da camera, no maximo onde o braco alcanca.
func _local(p: Vector3) -> Vector3:
	var l := to_local(p)
	return l.normalized() * minf(l.length(), 0.62)


func update(delta: float, speed: float, chest: float) -> void:
	_time += delta
	_pick = move_toward(_pick, 0.0, delta / _pick_for)
	if _pick > 0.45: # o corpo se abaixou: o alvo mudou de lugar para a mao
		_aim = _local(_pick_at)
	elif _item and not _gripped:
		_gripped = true
		Sfx.play("take", _pick_at, -14.0)
	_closed = move_toward(_closed, float(_item != null and _pick < 0.56), delta * 5.0)
	_let_go = move_toward(_let_go, 0.0, delta * 3.0)
	_push = move_toward(_push, 0.0, delta * 2.6)
	_use = move_toward(_use, 0.0, delta * 0.7)
	_shoot = move_toward(_shoot, 0.0, delta / 1.9)
	_shaking = move_toward(_shaking, 0.0, delta * 1.3)
	pain = move_toward(pain, 0.0, delta * 0.6)
	_recoil = move_toward(_recoil, 0.0, delta * 4.5)
	_fling = move_toward(_fling, 0.0, delta * 3.2)
	_waving = move_toward(_waving, 0.0, delta / 1.5)
	_reload = move_toward(_reload, 0.0, delta / 1.5)
	_run_swing(delta)
	_look_lag = _look_lag.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	_retract = lerpf(_retract, _wall(), minf(1.0, delta * 10.0))
	var effort := BodyAudio.effort()
	var base := "rest"
	if player.crouching:
		base = "crouch"
	elif player.running and speed > player.walk_speed * 1.2:
		base = "run"
	elif effort > 0.75:
		base = "tired"
	_arm("right", _right_pose(base), delta, speed, chest)
	var left := _left_pose(base)
	_arm("left", left, delta, speed, chest)
	_place_item()
	if player.smoking:
		player.smoking.tick(delta, _left_taken)


func _right_pose(base: String) -> Dictionary:
	if _swing == "shove":
		return {"pose": "palm_back" if _swing_time < 0.2 else ("palm" if _swing_time < 0.6 else base), "base": base, "fast": 2.6}
	if _swing != "":
		return {"pose": grip_of(_item).pose if _item else "object", "swing": true, "fast": 2.0}
	if player.car and player.car.player_drives():
		return {"pose": "wheel", "fast": 1.6}
	if _fling > 0.25:
		return {"pose": "fling", "fast": 2.6}
	if _waving > 0.12:
		return {"pose": "wave", "fast": 1.2}
	if player.smoking and not player.smoking.pose("right").is_empty():
		return player.smoking.pose("right")
	if _use > 0.25:
		return {"pose": "mouth", "fast": 0.8}
	if _pick > 0.3:
		return {"pose": "reach", "aim": _aim, "fast": 1.8}
	if _let_go > 0.35:
		return {"pose": "reach", "aim": _aim, "fast": 1.5}
	if _push > 0.35:
		return {"pose": "push", "aim": _aim, "fast": 1.7}
	if _item and player.against > 0.02: # volta-se para voce
		return {"pose": "self", "fast": 0.32}
	if _item and _item.has_tag("shoots"):
		return {"pose": "sight" if player.sighting() and _reload <= 0.0 else "pistol", "fast": 1.7}
	if _shoot > 0.4 or player.sighting():
		return {"pose": "eye", "fast": 1.2}
	if _item and player.aiming and Uses.second(_item) == "throw":
		return {"pose": "windup", "fast": 1.4}
	if _item and study:
		return {"pose": "study"}
	if _item:
		return {"pose": grip_of(_item).pose}
	return {"pose": base, "base": base}


## O que a mao esquerda faz; o cigarro so a usa quando nada mais precisa dela.
func _left_pose(base: String) -> Dictionary:
	var want := _left_work(base)
	var free: bool = want.pose == want.get("base", "")
	_left_taken = not free
	if free and player.smoking:
		var s := player.smoking.pose("left")
		if not s.is_empty():
			return s
	return want


func _left_work(base: String) -> Dictionary:
	if _swing == "shove":
		return {"pose": "palm_back" if _swing_time < 0.2 else ("palm" if _swing_time < 0.6 else base), "base": base, "fast": 2.6}
	if player.car and player.car.player_drives():
		return {"pose": "wheel", "fast": 1.6}
	if BodyAudio.holding or pain > 0.25:
		return {"pose": "chest", "base": base}
	if _reload > 0.0:
		return {"pose": "reach", "aim": Vector3(0.1, -0.2, -0.4), "fast": 1.5}
	if (_shoot > 0.4 or (player.sighting() and not _item.has_tag("shoots"))) and pain <= 0.25:
		return {"pose": "eye", "fast": 1.2}
	if _item and _item.has_tag("two_hands") and _item.has_tag("long"):
		return {"pose": "shaft"}
	if _item and _fit.get("wide", false) and _swing == "" and _use <= 0.0:
		return {"pose": "support"}
	return {"pose": base, "base": base}


func _arm(side: String, want: Dictionary, delta: float, speed: float, chest: float) -> void:
	var s: Dictionary = _state[side]
	var q := 1.0 if side == "right" else -1.0
	var pose: Dictionary = POSES[want.pose]
	var pos: Vector3 = pose.pos
	if want.has("aim"):
		# o pulso para antes do alvo: quem encosta sao os dedos
		var a: Vector3 = want.aim
		pos = a - a.normalized() * 0.17 + Vector3(0.02, 0.015, 0)
		pos.z = minf(pos.z, -0.16)
	# bracos alternam com as pernas: a fase do passo e a mesma do corpo
	var turn := player.step_phase() * TAU
	if want.pose == "support": # do outro lado do objeto, espelhando a direita
		pos = _other_side()
	var walk := clampf(speed / player.walk_speed, 0.0, 1.0)
	var run := clampf((speed - player.walk_speed) / (player.run_speed - player.walk_speed), 0.0, 1.0)
	var carry := 0.35 if side == "right" and _item else 1.0
	var arc := sin(turn) * q * carry
	var bounce := pow(cos(turn), 2.0)
	pos += Vector3(0.0, arc * lerpf(0.012, 0.05, run) - bounce * lerpf(0.006, 0.02, run), -arc * lerpf(0.035, 0.09, run)) * walk
	# respiracao e um tremor lento de quem esta vivo; cansado, treme mais
	var effort := BodyAudio.effort()
	pos.y += (chest - 0.5) * lerpf(0.006, 0.024, effort)
	pos += Vector3(sin(_time * 0.9 + q), sin(_time * 1.3 + q * 2.0), 0.0) * lerpf(0.0018, 0.004, effort)
	pos += Vector3(sin(_time * 31.0 + q), sin(_time * 37.0 + q * 2.0), sin(_time * 29.0)) * 0.0042 * player.habit.tremble()
	pos += Vector3(0.0, -0.06, 0.13) * _retract
	if side == "right":
		pos += Vector3(0.0, 0.035, 0.075) * _recoil * _recoil
		pos.y -= 0.07 * sin(_reload * PI)
	if want.pose == "eye" and _item and _item.has_tag("takes_photos"): # os dedos nao entram no visor
		pos.y -= 0.2 * smoothstep(0.3, 0.9, player.zoom)
	if want.pose == "wave":
		pos.x += sin(_time * 11.0) * 0.045
	if side == "right" and _shaking > 0.0:
		pos += Vector3(sin(_shaking * 34.0) * 0.045, 0.04, 0.0) * sin(_shaking * PI)
	var k := 1.0 - exp(-delta * follow * float(want.get("fast", 1.0)))
	var rot: Vector3 = pose.rot
	if want.has("swing"):
		var a := _swing_pose(pose)
		pos = a[0]
		rot = a[1]
		k = 1.0
	s.pos = (s.pos as Vector3).lerp(pos, k)
	var bend := 0.0
	if want.has("aim"):
		# esticado, o antebraco aponta do cotovelo para o pulso, e a mao dobra de volta para o alvo
		var d := (pos - elbow).normalized()
		rot = Vector3(rad_to_deg(asin(d.y)), rad_to_deg(atan2(-d.x, -d.z)), rot.z)
		bend = -rot.x * 0.75
	s.rot = (s.rot as Vector3).lerp(rot, k)
	s.bend = lerpf(s.bend, bend, k)
	var curl: Array = s.curl
	for i in 5:
		curl[i] = lerpf(curl[i], pose.curl[i], k)
	var r: Vector3 = s.rot * (PI / 180.0)
	var at := Vector3((s.pos as Vector3).x * (q if not want.has("aim") else 1.0), (s.pos as Vector3).y, (s.pos as Vector3).z) + Vector3(-_look_lag.x, _look_lag.y, 0.0)
	# dobra no pulso em torno do eixo horizontal da camera, descontando o giro da mao
	var axis := Vector3.RIGHT.rotated(Vector3.BACK, r.z * q)
	var turned := Basis.from_euler(Vector3(r.x, r.y * q, -r.z * q)) * Basis(axis, deg_to_rad(s.bend))
	var up: bool = always_up or want.pose != want.get("base", "") or want.has("aim")
	_lift[side] = move_toward(_lift[side], float(up), delta * raise_speed * float(want.get("fast", 1.0)))
	var lift := smoothstep(0.0, 1.0, _lift[side])
	if lift > 0.0:
		var sk := _rig.sk
		var world := global_transform * Transform3D(turned, at)
		if want.pose == "wheel": # presas ao aro, nao ao olhar
			var rim := player.car._column.global_transform.orthonormalized()
			rim.basis = rim.basis * Basis(Vector3.BACK, -player.car._column.rotation.z)
			var a := clampf(player.car._column.rotation.z, -0.8, 0.8) + (0.5 if q > 0.0 else PI - 0.5)
			var on := Vector3(cos(a), sin(a), 0.0) * 0.17
			world = Transform3D(player.car.global_basis.orthonormalized() * turned, rim * on + player.car.global_basis * Vector3(0.012 * q, -0.045, 0.085))
		var target := sk.global_transform.affine_inverse() * world
		var pole := sk.global_basis.inverse() * (player.global_basis * Vector3(0.55 * q, -1.0, 0.45))
		_rig.reach("r" if side == "right" else "l", target, pole, lift, 2.2 if want.pose == "self" else (0.95 if want.has("swing") or want.pose.begins_with("palm") else 0.42))
	_fingers(side, curl, q)


## Pulso esquerdo para segurar pelo lado oposto: a direita, espelhada em torno do meio do objeto. Com x positivo para fora.
func _other_side() -> Vector3:
	var r: Vector3 = POSES[grip_of(_item).pose].pos
	var mid := to_local(grip.global_transform * ((_fit.home as Transform3D) * _item.extent().get_center()))
	return Vector3(clampf(r.x - 2.0 * mid.x, 0.02, 0.32), r.y, r.z)


## Giro de uma junta de dedo. O polegar cruza a palma em vez de dobrar para baixo.
static func bend(finger: int, j: int, c: float, q: float) -> Vector3:
	if finger == 0:
		return Vector3([-0.55, -0.25, -0.2][j], [-0.35, -0.55, -0.7][j] * q, [0.5, 0.0, 0.0][j] * q) * c
	# aberta, a mao separa os dedos; fechada, eles se juntam
	return Vector3([-1.25, -1.6, -0.95][j] * c, (finger - 2.4) * -0.05 * q * (1.0 - c) if j == 0 else 0.0, 0.0)


func _fingers(side: String, curl: Array, q: float) -> void:
	var sk := _rig.sk
	var tail := "_r" if side == "right" else "_l"
	for i in 5:
		var c: float = curl[i] + sin(_time * 0.7 + i * 1.3 + q) * 0.012
		for j in 3:
			var k := c
			if side == "right" and _item and _fit.has("curl"):
				# a caminho, a mao abre mais do que o objeto; ao chegar, fecha nele
				var held: float = _fit.curl[i][j]
				k = lerpf(maxf(0.0, held - 0.3) if _pick > 0.0 else c, held, _closed)
			var e := bend(i, j, k, q)
			sk.set_bone_pose_rotation(sk.find_bone("%s%d%s" % [FINGERS[i], j + 1, tail]), Quaternion.from_euler(e))


func _place_item() -> void:
	if _item == null:
		return
	var g := grip_of(_item)
	var home: Transform3D = _fit.home if _fit.has("home") else _home_of(_item)
	_item.transform = home
	if study and g.has("face"):
		# diante dos olhos o papel fica reto, mesmo com o pulso torto; gira em torno de onde e segurado
		var hold := grip.global_transform * (g.at as Vector3)
		var flat := global_basis.orthonormalized() * Basis.from_euler((g.face as Vector3) * (PI / 180.0))
		_item.global_transform = Transform3D(flat, hold + global_basis * Vector3(0.012, -0.018, 0.0) - flat * _item.extent().get_center())
	# colado no olho, o binoculo nao se ve: ve-se por ele
	_item.visible = player.car == null and (player.zoom < 0.5 or not (_item.has_tag("zooms") or _item.has_tag("takes_photos")))
	if _pick > 0.0:
		# ate a mao chegar o objeto fica onde estava; dali em diante e da mao, e se ajeita nela enquanto os dedos fecham
		if _pick > 0.45:
			_item.global_transform = _item_from
			_offset = grip.global_transform.affine_inverse() * _item_from
		else:
			_item.transform = _offset.orthonormalized().interpolate_with(home, smoothstep(0.45, 0.24, _pick))


## Lugar do objeto no osso da mao, antes de encaixar pela forma.
func _home_of(item: Usable) -> Transform3D:
	var g := grip_of(item)
	var home := Transform3D(_turn_of(g), g.at)
	if g.has("face"):
		# o que fica na palma e o meio do objeto (na mochila, a alca), nao a base
		var box := item.extent()
		home.origin -= home.basis * (Vector3(0, box.end.y, 0) if item.has_tag("bag") or item.has_tag("handle") else box.get_center())
		home.origin += _turn_of(g) * Basis.from_euler((g.face as Vector3) * (PI / 180.0)).inverse() * (g.get("nudge", Vector3.ZERO) as Vector3)
	return home


## Giro do objeto no osso da mao.
func _turn_of(g: Dictionary) -> Basis:
	if not g.has("face"):
		return Basis.from_euler((g.turn as Vector3) * (PI / 180.0))
	var r: Vector3 = (POSES[g.pose].rot as Vector3) * (PI / 180.0)
	return Basis.from_euler(Vector3(r.x, r.y, -r.z)).inverse() * Basis.from_euler((g.face as Vector3) * (PI / 180.0))


## 0 = livre, 1 = parede na cara: recolhe os bracos para nao atravessar.
func _wall() -> float:
	var from := global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * 0.75)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 0.0 if hit.is_empty() else clampf(1.0 - (from.distance_to(hit.position) - 0.3) / 0.45, 0.0, 1.0)
