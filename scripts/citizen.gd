class_name Citizen
extends AnimatableBody3D
## Morador. Tres camadas:
##   vontades  (fome, sede, cansaco, companhia, ordem, ar) crescem e escolhem o que fazer (_decide);
##   percepcao (_notice): ve num cone, ouve, reconhece perigo pela ETIQUETA do que voce segura, e guarda o que viu;
##   memoria   (seen, trust, memory): decide como reage e o que responde (talk_panel.gd pergunta, ask() responde; as frases estao em speech.gd).
## Ninguem explica o que sente: a pista e o que a pessoa faz e quanto demora.

enum State { WALK, IDLE, SIT, WATCH, TURN_OFF, SILENCE, DEAD, STAND, ACT, CHAT, TALK, FOLLOW, PAIN, FLEE, HIDE, GUARD, TEND, FETCH, DOWN, GET_UP, HORROR }
## O que cada vontade procura no mundo (o "kind" dos pontos em build_world.gd).
const SERVES := {"seat": "rest", "cook": "hunger", "drink": "thirst", "sweep": "order", "wash": "order", "scrub": "order", "look": "air"}
const CLIPS := {"cook": "cook", "drink": "drink", "sweep": "sweep", "wash": "wash"}
const BUSY := [State.DEAD, State.SILENCE, State.PAIN, State.FLEE, State.HIDE, State.GUARD, State.TEND, State.DOWN, State.GET_UP, State.HORROR]
## Quedas: em que instante o corpo bate no chao (s)
const THUD := {"fall": 0.6, "trip": 0.85, "die_back": 1.05, "die_front": 1.35, "die_side": 1.25}
const FACE_DOWN := ["trip", "die_front"]

var city: City
var id := ""
var speed := 1.0
var pace := 1.0 ## segundos que esta pessoa normalmente leva para responder
var nerves := 0.15
var memory := {} ## tema -> "lost" (perdeu alguem) | "hides" (esconde algo)
var state := State.IDLE
var died_in := "" ## cena onde caiu; vazio = cidade
var aware := false ## sabe o que voce fez
var health := 3.0
var trust := 0.2 ## -1..1, em voce
var fear := 0.0 ## 0..1, de voce, agora
var needs := {"rest": 0.0, "hunger": 0.0, "thirst": 0.0, "company": 0.0, "order": 0.0, "air": 0.0}
var traits := {"courage": 0.5, "warmth": 0.5, "order": 0.5, "nosy": 0.5}
var seen: Array[Dictionary] = [] ## fatos que presenciou ou que lhe contaram: o fato + "told"
var wounds: Wounds
@export var sever_after := 5.0 ## cortes no mesmo braco ou perna ate a parte se soltar
@export var sever_neck := 7.0
var _chops := {} ## osso -> cortes ja dados ali
var _bleed := 0.0 ## vida perdida por segundo
var _dripping := 0.0 ## segundos que ainda pinga
var _drop_wait := 0.0
var _pooled := false
var _legless := false ## nao levanta mais
var _broken := {} ## osso -> giro: o membro ficou torto
var _veer := 0.0 ## para que lado contorna o que esta no caminho
var _veer_left := 0.0
var _veer_look := 0.0
var hit_body: HitBody
var face: Face
var voice: Murmur
var _rates := {}
var _rig: BodyRig
var _path: Array[Vector3] = []
var _seat: Dictionary = {} ## ponto ocupado: pos, yaw, kind, by
var _tv: Tv
var _timer := 0.0
var _walk := "walk_a"
var _idle := "idle_a"
var _hand := 0.0 ## mao no peito, 0..1
var _look: Vector2
var _gaze := 0.0
var _eye := 1.58 ## altura dos olhos desta pessoa
var _talking := 0.0
var _rng := RandomNumberGenerator.new()
var _pitch := 1.0 ## tom da voz
var _v := 0.0 ## velocidade agora
var _run := 0.0
var _push := Vector3.ZERO
var _partner: Citizen
var _glance: Node3D ## o que chamou a atencao
var _glance_time := 0.0
var _think := 0.0
var _ache := {} ## dor de agora: bone, amount
var _wave := 0.0
var _met := -99.0 ## quando cumprimentou voce pela ultima vez
var _warned := -99.0
var _shoves := 0
var _guarding: Citizen
var _shove_wait := 0.0
var _reach_out := 0.0
var _item: Usable
var _grip: BoneAttachment3D
var _prop: Node3D ## vassoura
var _noise := 0.0
var _clock := 0.0
var _runs := "run"
var _fall := "fall" ## o clipe da queda de agora
var _landed := true
var _hit_clip := ""
var _hit_way := Vector3.FORWARD
var _lame := false ## perna ferida: manca
var _shock := 0.0
var _shape: CollisionShape3D
var _last_shove := -99.0
var _meal: Usable ## o que esta comendo
var _meal_bite := 0.0
var _own_meal := false ## tirou da propria cozinha
var _talk_clip := "talk"
var _act := "" ## gesto de uma vez so: dar de ombros, espreguicar
var _fidget := 8.0 ## segundos ate o proximo gesto de quem espera
var _point := Vector3.INF ## para onde indica com o braco
var _pointing := 0.0
var _nod := 0.0
var _yaw_was := 0.0
var _exchange := {} ## {lines, i}: a conversa de agora, a mesma para os dois
var _leads := false
var _thread: Array[Dictionary] = [] ## o que da para dizer agora, no meio de um assunto
var _spoken := {} ## assuntos que ja contou a voce
var _reply: Array = [] ## as respostas a pergunta que ela fez
var _telling := 0 ## a fala em curso; outra a interrompe
var _asked := {} ## pergunta -> quando
var _talks := 0 ## quantas vezes voces ja conversaram
var _remarked := -99.0
var _bands := 0
var _quiet := false
var _begged := -99.0
var horror := 0.0 ## 0..1, o que ja viu e nao esquece
var _on_fire := 0.0
var _burn_tick := 0.0
var _flames: GPUParticles3D
var _blamed := {} ## partes que ja viu na sua mao
var _beheld := {} ## cena -> quando a viu
var _scene := Vector3.ZERO ## onde esta o que nao consegue deixar de olhar
var _numb := "" ## como o corpo reage: scared, cry, kneeling
var _screamed := false
var _called := false ## vem porque voce chamou
var cell: Variant = null ## quadra onde mora (Vector2i), se nao e do beco
var number := 0
var persona := {} ## nome e jeito (persona.gd)
var known := 0 ## 0 desconhecido, 1 sabe o nome, 2 sabe quem e
var _questions := 0
var _blocked := 0.0
var _lost := 0 ## vezes seguidas que o caminho nao deu
var _safe := Vector3.ZERO ## ultimo lugar do quadril fora de qualquer parede
var _catch: Usable ## a bola que apanhou
var _catch_time := 0.0
var _trod := -99.0
var _waved := -99.0
var weight := 66.0 ## kg
static var _ball: SphereShape3D
var _allowed: Array[RID] = [] ## o movel onde vai sentar: so ele deixa passar, e so no ultimo passo
var _exit := Vector3.INF ## por onde sair do que o prendeu
var _exit_wait := 0.0
static var _last_remark := -99.0 ## a cidade nao fala toda de uma vez
@export var meal_gap := 2.4 ## segundos entre mordidas
@export var remark_gap := 9.0


func setup(c: City, i: int, s: int) -> void:
	city = c
	id = "morador_%02d" % i
	_rng.seed = s + i * 101
	number = s * 13 + i
	speed = _rng.randf_range(0.85, 1.12)
	pace = _rng.randf_range(0.4, 1.3)
	for t in Tv.TOPICS:
		var x := _rng.randf()
		if x < 0.24:
			memory[t] = "lost"
		elif x < 0.5:
			memory[t] = "hides"
	for n: String in needs:
		needs[n] = _rng.randf_range(0.0, 0.7)
		_rates[n] = 1.0 / _rng.randf_range(70.0, 220.0)
	for t: String in traits:
		traits[t] = _rng.randf()
	trust = _rng.randf_range(0.0, 0.5)
	health = 3.0 + float(_rng.randf() < 0.35)
	weight = _rng.randf_range(52.0, 86.0)
	_rig = BodyRig.new(self)
	hit_body = HitBody.new(self, _rig)
	face = Face.new(self, s + i)
	_shape = find_children("*", "CollisionShape3D", false, false)[0]
	_shape.shape = _shape.shape.duplicate()
	var age: float = _rig.extras.get("age", 0.6)
	_pitch = float(_rig.extras.get("voice", 1.0)) * _rng.randf_range(0.93, 1.07)
	voice = Murmur.new()
	voice.face = face
	voice.woman = _rig.extras.get("woman", false)
	voice.voice = _pitch / (1.2 if voice.woman else 0.86)
	add_child(voice)
	voice.position.y = _rig.head_height()
	_eye = _rig.head_height() + 0.09
	# cada um com o seu andar e o seu jeito de esperar
	_walk = "walk_old" if age > 0.87 else ["walk_a", "walk_b", "walk_c", "walk_d", "walk_e"][i % 5]
	_runs = ["run", "run_b", "run_c"][i % 3]
	_idle = "arms_folded" if traits.warmth < 0.25 else ["idle_a", "idle_b", "idle_c", "idle_d", "idle_hips"][_rng.randi() % 5]
	if age > 0.8:
		speed *= 0.85
	_rig.phase = _rng.randf()
	_think = _rng.randf() * 0.25
	be(Persona.make(number, voice.woman, ""))
	Events.stimulus.connect(_on_stimulus)
	Events.fact_added.connect(_on_fact)


## Vira alguem: o nome, e o jeito puxando o comportamento para o seu lado.
func be(p: Dictionary) -> void:
	persona = p
	var k: Dictionary = Persona.KINDS[p.kind]
	for t: String in k.traits:
		traits[t] = clampf(float(k.traits[t]) + _rng.randf_range(-0.08, 0.08), 0.0, 1.0)
	pace = float(k.pace) * _rng.randf_range(0.85, 1.15)
	trust = clampf(_rng.randf_range(0.0, 0.5) + float(k.get("trust", 0.0)), 0.0, 0.7)
	if state != State.DEAD:
		_idle = "arms_folded" if traits.warmth < 0.3 else ["idle_a", "idle_b", "idle_c", "idle_d", "idle_hips"][_rng.randi() % 5]


func name_street(street: String) -> void:
	persona["street"] = street
	persona.work = (Persona.WORK[absi(number) % Persona.WORK.size()] as String) % street


## Como voce o chama: so tem nome depois de se apresentar.
func called() -> String:
	return persona.first if known > 0 else ""


func _physics_process(delta: float) -> void:
	_clock += delta
	if _on_fire > 0.0:
		_burning(delta)
	if wounds:
		wounds.tick(delta)
		_leak(delta)
	if _push.length_squared() > 0.001:
		_push = _push.move_toward(Vector3.ZERO, delta * 7.0)
		_step(Vector3(_push.x, 0, _push.z) * delta)
	if _catch and state != State.DEAD:
		_play_catch(delta)
	if state == State.DEAD:
		_drop_down(delta)
		_twist()
		_rig.curl = 0.32
		_rig.settle(delta)
		face.tick(delta, true)
		if _rig.done() and _rig.time > 4.0 and (wounds == null or wounds.settled()):
			set_physics_process(false)
		return
	if _legless and state not in [State.DOWN, State.DEAD]:
		_stop_everything()
		state = State.DOWN
	_timer -= delta
	_talking -= delta
	_shove_wait -= delta
	_wave -= delta
	_pointing -= delta
	_nod -= delta
	if _meal:
		_eat(delta)
	for n: String in needs:
		needs[n] = minf(1.0, needs[n] + _rates[n] * delta)
	fear = move_toward(fear, 0.0, delta * (0.015 if aware else 0.06))
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_notice()
	_run = move_toward(_run, float(state == State.FLEE or (state == State.GUARD and _path.size() > 0) or (state == State.FOLLOW and city.player.running)), delta * 2.5)
	var moving := false
	match state:
		State.WALK, State.TURN_OFF, State.FETCH:
			moving = _talking <= 0.0 and _follow(delta)
			if _path.is_empty():
				_arrive()
		State.SIT:
			if _timer <= 0.0:
				state = State.STAND
				_timer = BodyRig.length_of("stand_up")
		State.IDLE, State.STAND:
			_leave_room(delta)
			if _timer <= 0.0:
				_leave_seat()
				_decide()
		State.ACT:
			_work(delta)
		State.CHAT:
			_chat(delta)
		State.TALK:
			_face(city.player.global_position, delta)
			if _timer <= 0.0 or _far(city.player) > 3.6:
				_calm()
		State.FOLLOW:
			moving = _tag_along(delta)
		State.WATCH:
			_face(_tv.global_position, delta)
			if _tv.topic() == "" or _timer <= 0.0:
				_decide()
		State.PAIN:
			if _timer <= 0.0:
				_after_pain()
		State.FLEE:
			moving = _follow(delta)
			if _path.is_empty():
				state = State.HIDE
				_timer = _rng.randf_range(9.0, 20.0)
		State.HIDE:
			_face(city.player.global_position, delta * 0.6)
			if _far(city.player) < 5.0 and _sees(city.player.global_position) and fear > 0.4 and _timer < 8.0:
				_flee()
			elif _timer <= 0.0:
				_calm()
		State.GUARD:
			moving = _guard(delta)
		State.TEND:
			moving = _tend(delta)
		State.HORROR:
			_stare(delta)
		State.DOWN:
			if _timer <= 0.0 and not _legless:
				_get_up()
		State.GET_UP:
			_keep_out_of_walls()
			_lie_shape()
			if _rig.clip.begins_with("get_up") and _rig.done():
				_on_feet()
	_unstick(delta)
	if not moving:
		_v = move_toward(_v, 0.0, delta * 4.0)
	_animate(delta, moving)


func _far(n: Node3D) -> float:
	return global_position.distance_to(n.global_position)


# ---------- corpo

func _animate(delta: float, moving: bool) -> void:
	var limp := clampf((3.0 - health) * 0.3, 0.0, 0.6)
	if state == State.DOWN:
		_drop_down(delta)
	elif state == State.GET_UP:
		_rig.play("get_up_front" if _fall in FACE_DOWN else "get_up_back", delta, 0.3)
	elif moving and _v > 0.08:
		var hurried := "run_scared" if state == State.FLEE and fear > 0.6 and not _lame else _runs
		if _rig.move("limp" if _lame or health <= 1.2 else ("walk_sad" if city.grieving and traits.warmth > 0.35 and _walk != "walk_old" else _walk), _v * delta, delta, hurried, _run * (0.45 if _lame else 1.0)) and _far(city.player) < 16.0:
			Sfx.play("footstep", global_position, -15.0 + 7.0 * _run, "People", 0.9 + 0.15 * _pitch)
	elif state == State.SIT:
		var down := _rig.clip == "sit_down" and _rig.time < BodyRig.length_of("sit_down")
		_rig.play("sit_down" if down or _rig.clip not in ["sit_down", "sit"] else "sit", delta, 0.3)
	elif state == State.STAND:
		_rig.play("stand_up", delta, 0.2)
	elif state == State.TEND or (state == State.FETCH and _path.is_empty()) or (state == State.ACT and _seat.get("kind", "") == "scrub"):
		_rig.play("kneeling" if _rig.clip == "kneeling" or (_rig.clip == "kneel" and _rig.time > BodyRig.length_of("kneel")) else "kneel", delta, 0.25)
	elif state == State.HIDE:
		_rig.play("crouch" if traits.courage < 0.35 else "scared", delta, 0.4)
	elif state == State.PAIN and _hit_clip != "":
		_rig.play(_hit_clip, delta, 0.07)
		if _rig.done():
			_hit_clip = ""
	elif state == State.HORROR:
		_rig.play(_numb, delta, 0.35)
	elif state in [State.PAIN, State.GUARD] or (fear > 0.45 and state != State.SILENCE):
		_rig.play("scared", delta, 0.25)
	elif _act != "" and _meal == null:
		_rig.play(_act, delta, 0.35)
		if _rig.done():
			_act = ""
	elif _speaking() and _meal == null and _pointing <= 0.0:
		_rig.play(_talk_clip, delta, 0.5)
	elif state == State.ACT and CLIPS.has(_seat.get("kind", "")):
		_rig.play(CLIPS[_seat.kind], delta, 0.5)
	else:
		_rig.play(_idle, delta, 0.5)
	_over_body(delta, moving)
	var turned := wrapf(rotation.y - _yaw_was, -PI, PI)
	_yaw_was = rotation.y
	if not moving and state not in [State.SIT, State.STAND, State.TEND, State.DOWN, State.GET_UP] and _rig.step_around(turned, delta) and _far(city.player) < 10.0:
		Sfx.play("footstep", global_position, -22.0, "People", 0.9 + 0.15 * _pitch)
	if limp > 0.0 and state not in [State.DOWN, State.GET_UP]:
		_rig.add("chest", 0.38 * limp, 0.0, 0.1 * limp)
	_gestures(delta)
	if state not in [State.DOWN, State.GET_UP]:
		_turn_head(delta)
	_rig.curl = 0.75 if _item or _prop or _meal else (0.6 if not _ache.is_empty() or state in [State.PAIN, State.HIDE] else (0.12 if state == State.GUARD or _wave > 0.0 else 0.3 + 0.25 * _run))
	_twist()
	_rig.settle(delta)
	_shock = maxf(0.0, _shock - delta)
	_feelings()
	face.tick(delta, _far(city.player) < 14.0)


func _speaking() -> bool:
	return _talking > 0.0 and (_talking < 3.0 or state == State.CHAT) and state != State.SILENCE


## So os bracos: comer, falar sentado, acenar andando. O corpo continua o que fazia.
func _over_body(delta: float, moving: bool) -> void:
	var up := ""
	if _meal:
		up = "eat"
	elif state == State.SIT and _rig.clip == "sit":
		up = _act if _act != "" else ((_talk_clip if _talk_clip in ["talk_b", "talk_c"] else "talk_b") if _speaking() and _pointing <= 0.0 else ("wave" if _wave > 0.0 else ""))
	elif _wave > 0.0 and state not in BUSY and (_act == "" or moving):
		up = "wave"
	# na captura do aceno os dois bracos abrem: so o direito interessa
	_rig.layer(up, delta, 0.4, "_r" if up == "wave" or (up == "" and _rig._layer == "wave") else "")
	if state == State.SIT and _act != "" and _rig.layer_done():
		_act = ""
	# quem espera se mexe: espreguica, ou leva a mao ao rosto quando falta alguem
	if state != State.IDLE or _speaking() or _meal or fear > 0.2 or not _ache.is_empty():
		_fidget = maxf(_fidget, 2.0)
		return
	_fidget -= delta
	if _fidget <= 0.0:
		_fidget = _rng.randf_range(9.0, 26.0)
		if city.grieving and _rng.randf() < 0.5:
			_act = "cry"
			_timer = maxf(_timer, BodyRig.length_of("cry"))
		elif needs.rest > 0.45 or city.hour == "noite":
			_act = "stretch"
			_timer = maxf(_timer, BodyRig.length_of("stretch"))


## O que o rosto mostra: a pessoa diz "a gente esta bem", e isto a desmente.
func _feelings() -> void:
	var m := "calm"
	var k := 1.0
	if _shock > 0.0:
		m = "shock"
	elif state == State.SILENCE:
		m = "empty"
	elif state in [State.PAIN, State.DOWN, State.GET_UP]:
		m = "pain"
	elif state == State.HORROR:
		m = "shock" if _numb == "scared" else "sad"
	elif state in [State.FLEE, State.HIDE]:
		m = "afraid"
	elif state == State.GUARD:
		m = "stern"
	elif not _ache.is_empty() and float(_ache.amount) > 0.15:
		m = "pain"
		k = 0.35 + 0.65 * float(_ache.amount)
	elif fear > 0.3:
		m = "afraid"
		k = clampf(fear * 1.2, 0.4, 1.0)
	elif state == State.TEND or city.grieving or (state == State.WATCH and memory.get(_tv.topic(), "") == "lost"):
		m = "sad"
		k = 0.8
	elif trust < -0.3 or (state == State.WATCH and memory.get(_tv.topic(), "") == "hides"):
		m = "wary"
	elif _wave > 0.0 or (state in [State.TALK, State.CHAT, State.FOLLOW] and trust > 0.15):
		m = "kind"
		k = 0.5 + 0.5 * float(traits.warmth)
	face.mood = m
	face.strength = k


func _gestures(delta: float) -> void:
	_hand = move_toward(_hand, float(state == State.SILENCE), delta * 1.8)
	if _hand > 0.0:
		_rig.hand_to_chest(smoothstep(0.0, 1.0, _hand))
	# aperta onde doi: a propria ferida, ou o mesmo lugar do corpo de quem foi ferido
	if not _ache.is_empty():
		_ache.amount = float(_ache.amount) - delta * float(_ache.fade)
		if _ache.amount <= 0.0:
			_ache = {}
		else:
			var at := wounds.where(wounds.last) if _ache.own and wounds and not wounds.cuts.is_empty() else _rig.bone_point(_ache.bone, _ache.offset)
			var side: String = _ache.side
			_ache.lift = move_toward(float(_ache.lift), 1.0, delta * 4.5)
			_rig.touch(side, at, smoothstep(0.0, 1.0, _ache.lift) * smoothstep(0.0, 0.25, _ache.amount))
	if _meal and _rig.layer_time > 0.4:
		# a mao da captura para antes: o resto do caminho ate a boca
		_rig.touch("r", _mouth() + global_basis.z * 0.05, smoothstep(0.5, 0.12, absf(_meal_bite)))
	if _pointing > 0.0 and _point != Vector3.INF and _meal == null and _item == null:
		var to := _point - _rig.bone_point("chest", Vector3(0, 0.2, 0))
		var arm := "l" if global_basis.x.dot(to) > 0.0 else "r"
		_rig.touch(arm, _rig.bone_point("chest", Vector3(0, 0.2, 0)) + to.normalized() * 0.75, smoothstep(0.0, 0.45, _pointing) * smoothstep(2.6, 2.1, _pointing))
	if state == State.ACT and _seat.get("kind", "") == "scrub" and _rig.clip == "kneeling" and is_instance_valid(_seat.get("stain")):
		var rub := Vector3(sin(_clock * 6.5) * 0.12, 0.05, sin(_clock * 3.1) * 0.05)
		_rig.touch("r", (_seat.stain as Node3D).global_position + global_basis * Vector3(-0.08, 0, -0.12) + global_basis * rub, 1.0)
	if _item:
		_rig.touch("r", _rig.bone_point("chest", Vector3(-0.12, 0.02, 0.3)), 1.0)
	_reach_out = move_toward(_reach_out, 0.0, delta * 1.8)
	if _reach_out > 0.0 or state == State.GUARD:
		var k := maxf(_reach_out, 0.55)
		var to := (city.player.global_position - global_position).normalized()
		for s: String in ["l", "r"]:
			var away := to.cross(Vector3.UP) * (0.16 if s == "r" else -0.16)
			_rig.touch(s, global_position + Vector3.UP * (_eye - 0.33) + to * (0.32 + 0.24 * _reach_out) + away, smoothstep(0.0, 0.6, k))


## Olha para o que importa: voce, a tv, quem fala, quem passa. A cabeca nunca vai alem do que o pescoco da.
func _turn_head(delta: float) -> void:
	var player := city.player
	var eye := Vector3.INF
	var limit := 40.0 if city.accusing else (9.0 if aware or fear > 0.2 else 3.2)
	if state == State.SILENCE and city.accusing:
		_face(player.global_position, delta * 0.35)
	if state == State.WATCH and memory.get(_tv.topic(), "") != "hides":
		eye = _tv.global_position + Vector3.UP * 0.5
	elif state == State.CHAT and is_instance_valid(_partner):
		eye = _partner.eyes()
	elif state == State.TEND and is_instance_valid(_guarding):
		eye = _guarding.global_position
	elif _far(player) < limit or state in [State.TALK, State.GUARD] or (_talking > 0.0 and _far(player) < 5.0):
		eye = player.cam.global_position
	elif state not in [State.WATCH, State.ACT]:
		_glance_time -= delta
		if _glance_time < 0.0:
			_glance_time = _rng.randf_range(1.5, 5.0)
			_glance = city.passer_by(self) if _rng.randf() < 0.3 + 0.5 * float(traits.nosy) else null
		if is_instance_valid(_glance):
			eye = _glance.eyes() if _glance is Citizen else _glance.global_position
	var yaw := 0.0
	var pitch := 0.0
	var on := false
	if eye != Vector3.INF:
		var l := to_local(eye) - Vector3(0, _eye, 0)
		# atras das costas ninguem olha: vira o corpo, ou desiste
		on = absf(atan2(l.x, l.z)) < 1.9
		if on:
			yaw = clampf(atan2(l.x, l.z), -1.05, 1.05)
			pitch = clampf(-atan2(l.y, Vector2(l.x, l.z).length()), -0.45, 0.5)
	if _nod > 0.0: # escuta com a cabeca
		pitch += sin(_nod * 8.5) * 0.11 * minf(1.0, _nod * 2.0)
	_look = _look.lerp(Vector2(yaw, pitch), 1.0 - exp(-delta * 3.2))
	# os olhos chegam antes da cabeca; sem alvo, passeiam
	var lead := Vector2(yaw, pitch) - _look if on else Vector2(sin(_clock * 0.7 + _pitch * 9.0) * 0.16, 0.04)
	_rig.gaze = _rig.gaze.lerp(lead.limit_length(0.42), 1.0 - exp(-delta * 16.0))
	# olhando para algo, a cabeca obedece; senao, vale a da captura
	_gaze = move_toward(_gaze, float(on), delta * 2.0)
	_rig.head(_look.x, _look.y, smoothstep(0.0, 1.0, _gaze))


func _mouth() -> Vector3:
	return _rig.bone_point("head", Vector3(0, 0.02, 0.09))


func eyes() -> Vector3:
	return _rig.bone_point("head", Vector3(0, 0.09, 0.05))


# ---------- andar

func go_to(goal: Dictionary) -> void:
	if goal.has("yaw") and goal.kind != "seat" and not goal.has("clear"): # lugar de ficar em pe: encostado no movel, nunca dentro dele
		goal["clear"] = true
		goal.pos = city.free_near(goal.pos, 0.9)
	_seat = goal if goal.has("yaw") else {}
	_path = city.route(global_position, goal.pos)
	_face_the_seat()
	state = State.WALK


## Para sentar, chega pela frente ou pelo lado do assento, e nao pelo encosto.
func _face_the_seat() -> void:
	_allowed.clear()
	if _path.is_empty() or _seat.get("kind", "") != "seat":
		return
	var at: Vector3 = _seat.pos
	_allowed = city.blockers(at)
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2, PI / 2, -PI / 2]:
		var p := at + Vector3.BACK.rotated(Vector3.UP, float(_seat.yaw) + turn) * 0.58
		if city.blockers(p).is_empty() and city._open(at, p):
			_path.insert(_path.size() - 1, Vector3(p.x, _path[-1].y, p.z))
			return


## O ultimo passo ate o assento.
func _sitting_down() -> bool:
	return not _allowed.is_empty() and _path.size() == 1 and _seat.get("kind", "") == "seat"


## Ficou dentro de alguma coisa (levantou da cadeira, foi empurrado, encostaram um movel nele): sai pelo lado mais perto.
func _unstick(delta: float) -> void:
	if state in [State.SIT, State.STAND, State.DOWN, State.GET_UP, State.DEAD] or _sitting_down() or _far(city.player) > 40.0 or _on_stairs():
		_exit = Vector3.INF
		return
	_exit_wait -= delta
	if _exit == Vector3.INF:
		if _exit_wait > 0.0:
			return
		_exit_wait = 0.15
		if city.blockers(global_position).is_empty():
			return
		_exit = city.free_near(global_position, 1.3)
	var to := Vector3(_exit.x - global_position.x, 0, _exit.z - global_position.z)
	var hop := to.limit_length(delta * 1.1)
	global_position += hop
	if to.length() <= hop.length() + 0.001:
		_exit = Vector3.INF


func _on_stairs() -> bool:
	return not _path.is_empty() and absf(_path[0].y - global_position.y) > 0.06 and Shore.ground(global_position) == INF


func _follow(delta: float) -> bool:
	if _path.is_empty():
		return false
	var to := _path[0] - global_position
	to.y = 0
	var last := _path.size() == 1
	if to.length() < (0.12 if last else 0.4):
		_path.pop_front()
		_lost = 0
		return true
	var way := to.normalized()
	# da passagem ao jogador em vez de atravessar
	var p := city.player.global_position - global_position
	p.y = 0
	if p.length() < 0.75 and p.normalized().dot(way) > 0.3 and state != State.FLEE:
		return false
	way = (way + city.crowd(self, way) * 0.9).normalized()
	city.open_doors(self, way)
	way = _around(way, to.length(), delta)
	var top := lerpf(speed, 2.9, _run) * (1.0 - 0.13 * clampf(3.0 - health, 0.0, 2.0))
	# diminui para virar e para chegar
	var ahead := global_basis.z.dot(way)
	top *= clampf(0.35 + 0.65 * ahead, 0.2, 1.0)
	if last:
		top = minf(top, 0.35 + to.length() * 1.8)
	_v = move_toward(_v, top, delta * (6.0 if _run > 0.3 else 2.2))
	_face(global_position + way, delta)
	var want := minf(_v * delta, to.length())
	if _step(way * want) < want * 0.35:
		_blocked += delta
		if _blocked > 0.8:
			_blocked = 0.0
			return _find_way(to.length(), last)
	else:
		_blocked = maxf(0.0, _blocked - delta * 0.5)
	# passo a passo a altura acompanha o caminho (escadas)
	var sand := Shore.ground(global_position)
	global_position.y = sand if sand != INF else move_toward(global_position.y, _path[0].y, delta * 1.2)
	return true


## Anda sem atravessar parede: encosta, desliza por ela, e se ja nasceu dentro de uma, sai. Devolve quanto andou.
## Moveis, postes, arvores e carros tambem barram, menos no ultimo passo ate um lugar de sentar ou de usar, que fica encostado neles.
func _step(motion: Vector3) -> float:
	motion.y = 0.0
	if motion.length_squared() < 1e-9:
		return 0.0
	if _ball == null:
		_ball = SphereShape3D.new()
		_ball.radius = 0.19
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var solid := _minds_things()
	q.shape = City.torso() if solid else _ball
	q.collision_mask = Usable.WALL | (Usable.WORLD if solid else 0)
	q.exclude = _ignored() if solid else []
	var up := Vector3.UP * 0.95
	var gone := 0.0
	for turn in 2:
		q.transform.origin = global_position + up
		q.motion = motion
		var free := space.cast_motion(q)
		if free[0] >= 1.0:
			global_position += motion
			return gone + motion.length()
		var part := motion * maxf(0.0, free[0] - 0.02)
		global_position += part
		gone += part.length()
		q.transform.origin += motion * free[1]
		q.motion = Vector3.ZERO
		var info := space.get_rest_info(q)
		if info.is_empty():
			break
		var n: Vector3 = info.normal
		n.y = 0.0
		if n.length() < 0.1:
			break
		n = n.normalized()
		if free[0] <= 0.0:
			global_position += n * 0.02
		motion -= part
		motion -= n * minf(0.0, motion.dot(n))
	return gone


## Vale desviar das coisas agora? Sentado, caido ou numa escada, nao.
func _minds_things() -> bool:
	if state not in [State.WALK, State.FLEE, State.FOLLOW, State.FETCH, State.TURN_OFF, State.TEND, State.GUARD, State.IDLE] and _push.length_squared() < 0.01:
		return false
	return not _on_stairs()


## Gente se desvia de outro jeito (city.crowd), e porta se abre. O que ja o prende nao o segura: assim ele sai. Parede sempre segura.
func _ignored() -> Array[RID]:
	var out := city.bodies()
	if _sitting_down():
		out.append_array(_allowed)
	out.append_array(city.blockers(global_position, true))
	if city.place == null:
		for d in city._doors:
			if d.global_position.distance_squared_to(global_position) < 9.0:
				out.append(d.get_rid())
	return out


## Algo solido a frente: contorna pelo lado que estiver livre, e mantem o lado por um instante para nao tremer.
func _around(way: Vector3, left: float, delta: float) -> Vector3:
	_veer_left -= delta
	_veer_look -= delta
	if _veer_look > 0.0:
		return way.rotated(Vector3.UP, _veer) if _veer_left > 0.0 else way
	_veer_look = 0.12
	if _far(city.player) > 40.0 or not _minds_things():
		_veer_left = 0.0
		return way
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = City.torso()
	q.collision_mask = Usable.WORLD | Usable.WALL
	q.exclude = _ignored()
	q.transform.origin = global_position + Vector3.UP * 0.95
	var space := get_world_3d().direct_space_state
	var reach := minf(1.1, left)
	q.motion = way * reach
	if space.cast_motion(q)[0] >= 1.0:
		if _veer_left > 0.0: # ainda ao lado da coisa: endireita aos poucos
			_veer *= 0.5
		return way.rotated(Vector3.UP, _veer) if _veer_left > 0.0 else way
	var first := signf(_veer) if _veer_left > 0.0 and _veer != 0.0 else (1.0 if int(number) % 2 else -1.0)
	var best := -1.0
	for a: float in [0.45, 0.9, 1.35, 1.8]:
		for s: float in [first, -first]:
			q.motion = way.rotated(Vector3.UP, a * s) * reach
			var free := space.cast_motion(q)[0]
			if free > best + 0.05:
				best = free
				_veer = a * s
			if free >= 1.0:
				_veer_left = 0.7
				return way.rotated(Vector3.UP, _veer)
	_veer_left = 0.4
	return way.rotated(Vector3.UP, _veer)


## Trancou no caminho: chegou perto o bastante, procura outra volta, ou desiste.
func _find_way(left: float, last: bool) -> bool:
	if last and left < 0.7:
		_path.pop_front()
		return true
	if _path.is_empty():
		return false
	var goal: Vector3 = _path[-1]
	_lost += 1
	if _lost < 3:
		_path = city.route(global_position, goal)
		if _lost == 2 and _path.size() > 1: # tenta pular o ponto que nao se alcanca
			_path.pop_front()
		_face_the_seat()
		return true
	_lost = 0
	_path.clear()
	if state in [State.WALK, State.FETCH, State.TURN_OFF]:
		_calm()
	return false


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		var off := wrapf(atan2(d.x, d.z) - rotation.y, -PI, PI)
		rotation.y += clampf(off * minf(1.0, delta * 5.0), -4.2 * delta, 4.2 * delta)


## Quem esta parado se afasta de quem encosta demais.
func _leave_room(delta: float) -> void:
	if state == State.IDLE and _seat.is_empty():
		_step(city.crowd(self, Vector3.ZERO) * delta * 0.5)


func _tag_along(delta: float) -> bool:
	var p := city.player
	if _far(p) < 1.7 or _talking > 0.0:
		_path.clear()
		_face(p.global_position, delta)
		return false
	if _think == 0.25 or _path.is_empty():
		if _clear(p.global_position):
			_path.assign([p.global_position])
		else:
			_path = city.route(global_position, p.global_position)
	return _follow(delta)


# ---------- o que fazer

func _decide() -> void:
	_calm_down()
	if has_meta("following"):
		if trust >= 0.0:
			state = State.FOLLOW
			return
		remove_meta("following")
	var best := {}
	var top := 0.32
	for s in city.spots():
		if s.get("by") != null or not SERVES.has(s.kind) or s.get("cell") != cell:
			continue
		var want: float = needs[SERVES[s.kind]]
		if city.hour == "noite" and s.kind == "seat":
			want += 0.15
		var score := want * want * (0.6 + 0.8 * float(traits.get(SERVES[s.kind], 0.5))) - global_position.distance_to(s.pos) * 0.009 + _rng.randf() * 0.16
		if score > top:
			top = score
			best = s
	var lost := city.astray(self)
	if lost and traits.order > 0.45:
		state = State.FETCH
		_item = null
		_path = city.route(global_position, lost.global_position)
		set_meta("fetch", lost)
		lost.set_meta("wanted", self)
		return
	if needs.company > 0.45 and needs.company * needs.company + _rng.randf() * 0.2 > top:
		var other := city.company_for(self)
		if other:
			_meet(other)
			return
	if best.is_empty():
		go_to(city.goal_for(self, _rng))
	else:
		best["by"] = self
		go_to(best)


func _arrive() -> void:
	if state == State.TURN_OFF:
		if _tv.topic() != "":
			_tv.set_channel(-1)
			Events.add_fact(id, "desligou", "tv", _tv.global_position)
			_say([Speech.pick(_rng, "tv_off")])
		_decide()
	elif state == State.FETCH:
		_fetch()
	elif _tv and _tv.topic() != "" and city.is_inside_home(global_position):
		_start_watching()
	elif _seat.get("kind", "") == "chat":
		_seat = {}
		remove_meta("chat")
		if is_instance_valid(_partner) and _partner.state in [State.IDLE, State.SIT] and _far(_partner) < 1.8 and _partner.state == State.IDLE:
			state = State.CHAT
			_partner.state = State.CHAT
			_partner._partner = self
			_timer = _rng.randf_range(9, 20)
			_partner._timer = _timer + 1.0
			_exchange = {}
			_partner._exchange = {}
			_noise = 0.8
			_partner._noise = 1.4
		else:
			_calm()
	elif not _seat.is_empty():
		if _seat.get("by") == null or _seat.by == self:
			_seat.by = self
			if _seat.get("kind", "seat") == "seat":
				state = State.SIT
				rotation.y = _seat.yaw
				_timer = _rng.randf_range(25, 70)
			else:
				state = State.ACT
				_timer = BodyRig.length_of("drink") if _seat.kind == "drink" else _rng.randf_range(12, 30)
				_noise = 0.6
				if _seat.kind == "sweep":
					_take_broom()
		else:
			_decide()
	else:
		state = State.IDLE
		_timer = _rng.randf_range(2, 9)
		if _called:
			_called = false
			_timer = 6.0
			_fidget = 10.0
			_remark("saw_ring", 1.0)


func _work(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, _seat.yaw, minf(1.0, delta * 5.0))
	if _seat.kind == "scrub":
		_scrub(delta)
	_noise -= delta
	if _noise <= 0.0 and _far(city.player) < 14.0:
		_noise = _rng.randf_range(1.1, 1.7) if _seat.kind == "sweep" else _rng.randf_range(2.5, 6.0)
		if _seat.kind in ["sweep", "wash", "cook"]:
			Sfx.play({"sweep": "sweep", "wash": "sweep", "cook": "pot"}[_seat.kind], global_position + Vector3.UP * 0.6, -14.0)
	needs[SERVES[_seat.kind]] = move_toward(needs[SERVES[_seat.kind]], 0.0, delta * 0.09)
	if _timer <= 0.0:
		needs[SERVES[_seat.kind]] = 0.0
		var cooked: bool = _seat.kind == "cook"
		_leave_seat()
		state = State.IDLE
		_timer = _rng.randf_range(0.5, 2.5)
		if cooked and _meal == null: # fez comida: leva a sua e come
			start_meal(Things.make(["sandwich", "bun", "egg"][_rng.randi() % 3]), true)
			_timer = _rng.randf_range(4.0, 9.0)


## Esta a toa, calmo, e por perto nao ha nada que o faca fugir.
func free_to_clean() -> bool:
	return state in [State.IDLE, State.WALK] and _seat.is_empty() and not has_meta("following") and not has_meta("away") and not has_meta("far") and fear < 0.3 and _clock > 5.0 and _ache.is_empty() and Dread.seen_by(self).is_empty()


## Ajoelha ao lado da mancha e esfrega ate sair.
func clean(f: Fluid) -> void:
	var side := global_position - f.global_position
	side.y = 0.0
	side = side.normalized() if side.length() > 0.1 else Vector3.BACK
	_calm_down()
	f.set_meta("by", self)
	go_to({"pos": f.global_position + side * 0.62, "yaw": atan2(-side.x, -side.z), "kind": "scrub", "by": self, "stain": f})
	var to: Vector3 = _seat.pos
	if city._open(global_position, to): # ali mesmo: sem dar a volta pela calcada
		_path = [Vector3(to.x, 0, to.z)]


## A mao vai e vem sobre a mancha, e ela clareia.
func _scrub(delta: float) -> void:
	var f: Variant = _seat.get("stain")
	if not is_instance_valid(f) or not (f as Fluid).is_inside_tree():
		_timer = 0.0
		return
	_timer = maxf(_timer, 0.5)
	if _rig.clip != "kneeling":
		return
	(f as Fluid)._fade(delta * 0.085)
	_noise -= delta
	if _noise <= 0.0 and _far(city.player) < 14.0:
		_noise = _rng.randf_range(0.7, 1.1)
		Sfx.play("sweep", global_position + Vector3.UP * 0.2, -20.0, "Things", 1.5)


func _take_broom() -> void:
	if _prop:
		return
	_prop = (load("res://assets/models/broom.glb") as PackedScene).instantiate()
	add_child(_prop)
	_prop.position = Vector3(0.05, 0.17, 0.48)
	_prop.rotation = Vector3(-0.32, 0.4, 0.12)


func _leave_seat() -> void:
	if is_instance_valid(_seat.get("stain")):
		(_seat.stain as Node).remove_meta("by")
	if _seat.get("by") == self:
		_seat.by = null
		if state == State.SIT or state == State.STAND:
			needs.rest = 0.0
	_seat = {}
	if _prop:
		_prop.queue_free()
		_prop = null


## A mao direita, onde se prende o que se segura.
func _holder() -> BoneAttachment3D:
	if _grip == null:
		_grip = BoneAttachment3D.new()
		_grip.bone_name = "hand_r"
		_rig.sk.add_child(_grip)
	return _grip


## Come o que recebeu (ou o que tirou da cozinha), mordida por mordida, sem parar o que faz.
func start_meal(food: Usable, own := false) -> void:
	_drop_meal()
	_meal = food
	_own_meal = own
	_meal_bite = meal_gap * 0.6
	city.town.took(food)
	food.carried = true
	food.collision_layer = 0
	food.visible = true
	if food.is_inside_tree():
		food.reparent(_holder())
	else:
		_holder().add_child(food)
	var mid := food.extent().get_center()
	food.transform = Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, -0.09, 0.03)) * Transform3D(Basis.IDENTITY, -mid)


func _eat(delta: float) -> void:
	if not is_instance_valid(_meal):
		_meal = null
		return
	_meal_bite -= delta
	if _meal_bite > -0.25:
		return
	_meal_bite = meal_gap * _rng.randf_range(0.85, 1.2)
	if _far(city.player) < 12.0:
		Sfx.play("bite", _mouth(), -16.0)
	face.syllable(0.5, 0.0)
	needs.hunger = maxf(0.0, needs.hunger - 0.25)
	if _meal.bite():
		var gift := not _own_meal
		_meal.reparent(city)
		_meal.visible = false
		if _own_meal:
			_meal.queue_free()
		_meal = null
		if gift and _far(city.player) < 5.0 and state not in BUSY:
			_say([Speech.pick(_rng, "offer_done")], true)


func _drop_meal() -> void:
	if _meal == null:
		return
	var m := _meal
	_meal = null
	if not is_instance_valid(m):
		return
	m.reparent(city)
	m.rest_at(global_position + global_basis.z * 0.3, rotation.y)
	m.settle()
	m.carried = false
	if _own_meal:
		m.rootless = true
		m.home = m.global_transform


## Arruma: acha algo fora do lugar, leva de volta de onde saiu.
func _fetch() -> void:
	var lost: Usable = get_meta("fetch") if has_meta("fetch") else null
	if not is_instance_valid(lost) or (lost.carried and _item == null):
		_drop_item()
		_calm()
		return
	if _item == null:
		_face(lost.global_position, 0.03)
		if _rig.clip != "kneeling":
			return
		_item = lost
		city.town.took(lost)
		lost.carried = true
		lost.collision_layer = 0
		lost.reparent(_holder())
		lost.transform = Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, -0.09, 0.02))
		Sfx.play("take", global_position + Vector3.UP * 0.4, -12.0)
		Events.add_fact(id, "guardou", lost.item_name, global_position)
		_path = city.route(global_position, lost.home.origin)
		if _path.size() > 1:
			_path[-1] = _path[-1].move_toward(_path[-2], 0.55)
	else:
		_item.reparent(_item.parent_home if is_instance_valid(_item.parent_home) else city)
		_item.global_transform = _item.home
		_item.loose = false
		_item.settle()
		_item.carried = false
		Sfx.play("place", _item.global_position, -12.0)
		_item = null
		needs.order = 0.0
		state = State.IDLE
		_timer = 1.5


func _drop_item() -> void:
	if has_meta("fetch"):
		var f: Variant = get_meta("fetch")
		if is_instance_valid(f):
			(f as Usable).remove_meta("wanted")
		remove_meta("fetch")
	if _item == null:
		return
	_item.reparent(city)
	_item.rest_at(global_position + global_basis.z * 0.3, rotation.y)
	_item.settle()
	_item.carried = false
	_item = null


# ---------- uns com os outros

func _meet(other: Citizen) -> void:
	_partner = other
	other._partner = self
	other._timer = maxf(other._timer, 12.0)
	var side := (global_position - other.global_position).normalized()
	go_to({"pos": other.global_position + side * 0.95})
	_path = city.route(global_position, other.global_position)
	if not _path.is_empty():
		_path[-1] = other.global_position + ((_path[-2] if _path.size() > 1 else global_position) - other.global_position).normalized() * 0.95
	_seat = {"pos": other.global_position, "yaw": 0.0, "kind": "chat", "by": self}
	state = State.WALK
	set_meta("chat", true)


func _chat(delta: float) -> void:
	if not is_instance_valid(_partner) or _partner.state != State.CHAT or _partner._partner != self:
		_partner = null
		_calm()
		return
	_face(_partner.global_position, delta)
	needs.company = move_toward(needs.company, 0.0, delta * 0.08)
	_noise -= delta
	# um fala, o outro escuta; a conversa e uma so, e cada um tem a sua vez
	if _exchange.is_empty():
		if not _partner._exchange.is_empty():
			_exchange = _partner._exchange
			_leads = false
		else:
			_exchange = {"lines": Speech.exchange(_rng, _moods(), _rumour()), "i": 0}
			_leads = true
			_gossip(_partner)
	var lines: Array = _exchange.lines
	var mine := int(_exchange.i) % 2 == (0 if _leads else 1)
	if mine and _noise <= 0.0 and _talking <= 0.0 and _partner._talking <= 0.4:
		if int(_exchange.i) >= lines.size():
			_exchange = {}
			_partner._exchange = {}
			_noise = _rng.randf_range(2.0, 5.0)
			_partner._noise = _noise
			_timer = minf(_timer, 3.0) if _rng.randf() < 0.5 else _timer
		else:
			var line: String = lines[_exchange.i]
			_exchange.i += 1
			_talking = 1.2 + line.length() * 0.045
			_pick_talk()
			_mutter(line)
			_partner._nod = 0.9
			_partner._noise = _talking + _rng.randf_range(0.3, 0.9) * pace
			_noise = _partner._noise
			if _far(city.player) < 5.0 and not Events.talking:
				Events.spoke.emit(line, _talking + 0.8)
	if _timer <= 0.0 and (_timer < -9.0 or _exchange.is_empty() or int(_exchange.i) in [0, lines.size()]):
		var o := _partner
		_partner = null
		_wave = 1.6 if traits.warmth > 0.5 else 0.0
		needs.company = 0.0
		state = State.IDLE
		_timer = 1.8
		if o:
			o._partner = null
			o.needs.company = 0.0
			o.state = State.IDLE
			o._timer = _rng.randf_range(1.0, 3.0)


## Sobre o que se fala agora, do mais urgente ao mais comum.
func _moods() -> Array[String]:
	var out: Array[String] = []
	if horror > 0.25 or _partner.horror > 0.25:
		out.append("horror")
	if fear > 0.35 or _partner.fear > 0.35:
		out.append("fear")
	if city.grieving:
		out.append("grief")
	if _rng.randf() < 0.5:
		out.append("gossip")
	if needs.hunger > 0.55:
		out.append("hunger")
	if Shore.ground(global_position) != INF:
		out.append("praia")
	elif global_position.x > Town.X0 and city.town.kind_of(city.town.cell_of(global_position)) == "parque":
		out.append("parque")
	if Animal.all.any(func(a: Animal) -> bool: return a.is_visible_in_tree() and a.global_position.distance_to(global_position) < 9.0):
		out.append("bicho")
	if city.sky.rain > 0.2:
		out.append("chuva")
	out.append(city.hour)
	out.append("any")
	return out


## A ultima coisa que viu voce fazer, em palavras; vazio = nada que valha contar.
func _rumour() -> String:
	for i in range(seen.size() - 1, -1, -1):
		if seen[i].did in ["pegou", "empurrou", "derrubou", "jogou", "riscou", "regou", "tocou", "enfaixou", "fotografou"] or (seen[i].did as String).contains(" com "):
			return Speech.act(seen[i])
	return ""


func _pick_talk() -> void:
	_talk_clip = ["talk", "talk_b", "talk_c", "talk_d"][_rng.randi() % (4 if traits.warmth > 0.4 else 2)]


## Conta o que viu. Assim o que voce faz numa ponta da rua chega a outra.
func _gossip(to: Citizen) -> void:
	for f in seen:
		if not to.seen.any(func(g: Dictionary) -> bool: return g.when == f.when and g.did == f.did):
			var told := f.duplicate()
			told["told"] = true
			to._remember(told)
			if f.did.begins_with("feriu") or f.did.begins_with("matou"):
				to.trust = minf(to.trust, -0.3)
				to.aware = true
			return


func _remember(f: Dictionary) -> void:
	seen.append(f)
	if seen.size() > 12:
		seen.pop_front()


# ---------- perceber

func _clear(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * _eye, p + Vector3.UP * (1.2 if p.y < global_position.y + 0.7 else 0.0))
	q.exclude = [get_rid(), city.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider is Citizen


func _sees(p: Vector3) -> bool:
	var d := p - global_position
	if d.length() > 15.0:
		return false
	return (d.length() < 1.6 or global_basis.z.dot(d.normalized()) > 0.15) and _clear(p)


func _notice() -> void:
	if state in [State.DEAD, State.SILENCE, State.PAIN, State.DOWN, State.GET_UP]:
		return
	if Dread.on and _behold():
		return
	var p := city.player
	var d := _far(p)
	if d > 15.0 or not _sees(p.global_position):
		return
	var gun := p.held != null and p.held.has_tag("shoots")
	var blade := p.held != null and (p.held.has_tag("cuts") or gun)
	# apontar para alguem e uma ameaca por si so
	if gun and p.aiming and d < 12.0 and (-p.cam.global_basis.z).dot((global_position + Vector3.UP * 1.2 - p.cam.global_position).normalized()) > 0.97:
		fear = minf(1.0, fear + 0.3)
		trust = maxf(-1.0, trust - 0.08)
		if fear > 0.8 and state not in [State.FLEE, State.HIDE, State.GUARD, State.TEND]:
			aware = true
			_flee()
			return
	if blade and d < 6.5:
		fear = minf(1.0, fear + (0.16 if aware else 0.035) * (1.3 - traits.courage) * (2.0 if d < 2.5 else 1.0))
	if p.running and d < 3.0:
		fear = minf(1.0, fear + 0.05 * (1.2 - traits.courage))
	if state in [State.FLEE, State.HIDE, State.GUARD, State.TEND]:
		return
	if aware and trust < -0.4 and d < 7.0 and blade and fear > 0.5:
		_flee()
	elif aware and trust < -0.6 and d < 3.2 and state != State.TALK:
		_flee()
	elif blade and d < 4.0 and fear > 0.3 and _clock - _warned > 45.0 and state != State.TALK:
		_warned = _clock
		_say([Speech.pick(_rng, "blade")])
	elif d < 5.0 and d > 1.6 and trust > 0.1 and not blade and state in [State.IDLE, State.WALK] and _clock - _met > 120.0 and traits.warmth > 0.35:
		_met = _clock
		_wave = 1.9


## Uma cena que ninguem devia ver. Verdadeiro se ela tomou conta da pessoa agora.
func _behold() -> bool:
	horror = move_toward(horror, 0.0, 0.0012)
	var held := city.player.held # na sua mao: vale mesmo para quem ja esta paralisado, ou olhando coisa pior
	if held and not _blamed.has(held.get_instance_id()) and Dread.has(held) and _far(held) < 8.5 and _sees(held.global_position):
		_blamed[held.get_instance_id()] = true
		aware = true
		trust = maxf(-1.0, trust - 0.5)
	var s := Dread.seen_by(self)
	if s.is_empty():
		return false
	var power: float = s.power
	horror = minf(1.0, horror + 0.07 * power)
	fear = maxf(fear, minf(0.75, 0.55 * power))
	nerves = maxf(nerves, 0.6 * power)
	var key: int = (s.node as Node).get_instance_id()
	if state in [State.HORROR, State.FLEE, State.TALK] and state != State.TALK:
		_scene = s.at
		return false
	if _clock - float(_beheld.get(key, -999.0)) < (14.0 if s.yours else 50.0):
		return false
	var again := _beheld.has(key)
	_beheld[key] = _clock
	_stop_everything()
	_guarding = null
	state = State.HORROR
	_scene = s.at
	_shock = 0.9
	_screamed = again
	_numb = "scared"
	_timer = _rng.randf_range(1.6, 3.2)
	set_meta("scene", {"kind": s.kind, "yours": s.yours, "node": s.node})
	return true


## Parado diante daquilo: o grito, a frase, e depois cada um cede do seu jeito.
func _stare(delta: float) -> void:
	_face(_scene, delta)
	var s: Dictionary = get_meta("scene", {})
	if not _screamed and _timer < 1.4:
		_screamed = true
		_cry()
		Events.emit_stimulus("noise", "um grito", global_position, 12.0, self)
		if _far(city.player) < 9.0 or _rng.randf() < 0.4:
			_say([Speech.pick(_rng, "horror_yours" if s.get("yours", false) else {"cabeça": "horror_head", "corpo": "horror_body"}.get(s.get("kind", ""), "horror_part"))], true)
	if _timer > 0.0:
		return
	if _numb != "scared": # ja cedeu: levanta e vai embora
		_leave_scene()
		return
	var way := _rng.randf()
	if s.get("yours", false) or traits.courage < 0.35:
		_leave_scene()
	elif way < 0.2: # as pernas falham
		_shock = 0.0
		_go_down(global_position - _scene, 0.6)
		_timer += _rng.randf_range(2.0, 5.0)
	elif way < 0.42: # o estomago tambem
		_numb = "kneeling"
		_timer = 3.4
		Sfx.play("retch", global_position + Vector3.UP * 0.6, -2.0, "People", _pitch)
		get_tree().create_timer(0.9).timeout.connect(func() -> void:
			if state == State.HORROR:
				Fluid.pour(global_position + global_basis.z * 0.55 + Vector3.UP * 0.3, "polpa", 0.2))
	elif traits.warmth > 0.45:
		_numb = "cry"
		_timer = _rng.randf_range(4.0, 8.0)
	else:
		_leave_scene()


func _leave_scene() -> void:
	_stop_everything()
	state = State.FLEE
	fear = maxf(fear, 0.62)
	var s: Dictionary = get_meta("scene", {})
	_path = city.escape(self, city.player.global_position if s.get("yours", false) else _scene)


func _on_fact(f: Dictionary) -> void:
	if state == State.DEAD or f.who != "você" or not visible:
		return
	if f.where.distance_to(global_position) < 15.0 and _sees(f.where):
		_remember(f.duplicate())
		if f.did == "pegou" and not (f.what in ["xícara"]):
			nerves = minf(1.0, nerves + 0.05)
		match f.did:
			"comeu": _remark("saw_eat", 0.5)
			"fotografou": _remark("saw_photo_me" if f.what == id else "saw_photo", 0.9 if f.what == id else 0.35)
			"riscou": _remark("saw_chalk", 0.7)
			"limpou":
				trust = minf(1.0, trust + 0.05)
				_remark("saw_clean", 0.8)
			"regou":
				trust = minf(1.0, trust + 0.05)
				_remark("saw_water", 0.8)
			"fez carinho no", "deu comida ao":
				trust = minf(1.0, trust + 0.04)
				_remark("saw_pet", 0.7)
			"machucou": trust = maxf(-1.0, trust - 0.4)
			"quebrou": _remark("saw_break", 0.7)
			"enfaixou":
				if f.what != id:
					trust = minf(1.0, trust + 0.2)
					_remark("saw_bandage", 0.6)


## Um comentario solto sobre o que acabou de acontecer, se ninguem falou ha pouco.
func _remark(key: String, chance: float) -> void:
	if state not in [State.IDLE, State.WALK, State.SIT, State.FOLLOW] or Events.talking or _talking > 0.0 or _meal:
		return
	if _far(city.player) > 5.5 or _clock - _remarked < 25.0 or Time.get_ticks_msec() / 1000.0 - _last_remark < remark_gap or _rng.randf() > chance:
		return
	_remarked = _clock
	_last_remark = Time.get_ticks_msec() / 1000.0
	_say([Speech.pick(_rng, key)], true)


func _on_stimulus(kind: String, topic: String, pos: Vector3, radius: float, source: Node) -> void:
	if not visible or state in BUSY or global_position.distance_to(pos) > radius:
		return
	if kind == "tv" and topic != "":
		_tv = source as Tv
		if state == State.WATCH:
			_start_watching()
			return
		if state in [State.TALK, State.FOLLOW]:
			return
		var spot := city.claim_tv_spot(self)
		if spot != Vector3.INF:
			_part()
			_leave_seat()
			_drop_item()
			go_to({"pos": spot})
	elif kind == "call":
		_glance = source as Node3D
		_glance_time = 6.0
		if state in [State.IDLE, State.WALK, State.CHAT] and fear < 0.3 and trust > -0.3 and _far(source as Node3D) < 6.0 + 18.0 * float(traits.nosy):
			_part()
			_leave_seat()
			_drop_item()
			var from := (source as Node3D).global_position
			_path = city.route(global_position, from)
			if not _path.is_empty():
				# para antes, cada um no seu lado
				_path[-1] = from + (global_position - from).normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(1.6, 2.4)
			state = State.WALK
			_called = true
	elif kind == "music":
		fear = maxf(0.0, fear - 0.12)
		nerves = maxf(0.0, nerves - 0.06)
		_glance = source as Node3D
		_glance_time = 2.5
		if state in [State.IDLE, State.WALK] and _far(source as Node3D) < 4.5 and traits.warmth > 0.3:
			_path.clear()
			_seat = {} if _seat.get("by") != self else _seat
			state = State.IDLE
			_timer = maxf(_timer, 2.6)
			_nod = maxf(_nod, 0.8)
			_remark("hear_music", 0.25)
	elif kind == "shot":
		_rig.jolt(global_position - pos, 0.4)
		_shock = 0.6
		nerves = 1.0
		fear = 1.0
		if _sees(pos):
			aware = true
			trust = minf(trust, -0.5)
		if global_position.distance_to(pos) < 45.0:
			_flee()
	elif kind == "fire":
		nerves = 1.0
		_glance = source as Node3D
		_glance_time = 5.0
		if global_position.distance_to(pos) < 9.0:
			fear = maxf(fear, 0.7)
			_stop_everything()
			state = State.FLEE
			_path = city.escape(self, pos)
			_say([Speech.pick(_rng, "fire")], true)
	elif kind == "noise":
		nerves = minf(1.0, nerves + 0.4)
		_glance = source as Node3D
		_glance_time = 3.0
		_rig.jolt(global_position - pos, 0.12)
		if state == State.IDLE and traits.nosy > 0.5:
			go_to({"pos": pos.move_toward(global_position, 1.4)})


# ---------- tv

func _start_watching() -> void:
	state = State.WATCH
	_timer = _rng.randf_range(30, 60)
	match memory.get(_tv.topic(), ""):
		"lost":
			nerves = 0.8
			await get_tree().create_timer(pace * _rng.randf_range(1.5, 3.0)).timeout
			if state == State.WATCH and _tv.topic() != "":
				_path = [_tv.global_position + _tv.global_basis.z * 0.75]
				state = State.TURN_OFF
		"hides":
			nerves = 0.7


# ---------- violencia

## O golpe chega. `hit`: weapon, cuts, kind, from, way, sweep, by.
func hurt(hit: Dictionary) -> void:
	var way: Vector3 = hit.way
	if wounds == null:
		wounds = Wounds.new(self)
	# acha a pele na linha do golpe; se a lamina passou rente, procura no meio do tronco
	var spot := {}
	for off: float in [0.0, 0.12, -0.12, 0.25, -0.25, 0.4]:
		spot = wounds.probe(hit.from, (way + Vector3.DOWN * off).normalized(), 3.0)
		if not spot.is_empty():
			break
	if spot.is_empty():
		var c := _rig.bone_point("chest", Vector3.ZERO)
		spot = wounds.probe(hit.from, (c - hit.from).normalized(), 3.0)
	var stab: bool = hit.kind == "stab"
	# a parte atingida decide quanto custa e o que a pessoa faz com isso
	var part: String = hit.get("part", "")
	var scale_: float = hit.get("scale", 1.0)
	if part == "":
		var found := hit_body.hit(hit.from, (hit.from as Vector3) + way.normalized() * 3.0, 0.12)
		part = found.get("part", "chest")
		scale_ = found.get("scale", 1.0)
	_hit_way = way
	hit["part"] = part
	if state == State.DEAD:
		# o corpo ainda se abre, mas ali ja nao ha dor para espalhar
		if hit.cuts:
			_open_skin(hit, spot, stab)
		else:
			Sfx.play("thud", global_position + Vector3.UP * 0.2, 0.0)
		_rig.jolt(way, 0.25)
		_rig.time = minf(_rig.time, 5.0)
		set_physics_process(true)
		return
	var on_floor := state in [State.DOWN, State.GET_UP]
	_push = Vector3(way.x, 0, way.z).normalized() * (0.2 if on_floor else (1.5 if hit.cuts else 1.9))
	_rig.jolt(way + (hit.sweep as Vector3) * 0.5, 1.15 if hit.cuts else 0.8)
	aware = true
	trust = -1.0 if hit.cuts else trust - 0.4
	fear = 1.0 if hit.cuts else minf(1.0, fear + 0.5)
	_stop_everything()
	if hit.cuts:
		health -= float(hit.damage) if hit.has("damage") else (2.0 if stab else 1.0) * scale_ * float(hit.get("deep", 1.0))
		_open_skin(hit, spot, stab)
		if hit.by:
			Events.add_fact("você", "feriu com " + (hit.weapon as String), id, global_position)
		_hold_wound(spot.get("bone", "chest"), true, 30.0)
		city.share_pain(self, spot.get("bone", "chest"), 1.0)
	else:
		_crush(part, float(hit.damage) if hit.has("damage") else 0.34 * scale_, hit.kind == "car")
		health -= float(hit.damage) if hit.has("damage") else 0.34 * scale_
		Sfx.play("thud", global_position + Vector3.UP * 1.2, 0.0)
		if hit.by:
			Events.add_fact("você", "bateu com " + (hit.weapon as String), id, global_position)
		_hold_wound(spot.get("bone", "chest"), false, 2.0)
		city.share_pain(self, spot.get("bone", "chest"), 0.45)
	if health <= 0.0:
		die(hit.weapon, hit.by != null)
		return
	_cry()
	if _legless:
		return
	var leg := part.begins_with("thigh") or part.begins_with("shin")
	_lame = _lame or (leg and hit.cuts)
	if on_floor:
		state = State.DOWN
		_timer = maxf(_timer, 1.8)
		return
	if leg and hit.cuts and _rng.randf() < 0.45: # a perna cede
		_go_down(way, 1.0)
		return
	_hit_clip = "hit_head" if part in ["head", "neck"] else "hit_chest"
	state = State.PAIN
	_timer = 0.95


func _open_skin(hit: Dictionary, spot: Dictionary, stab: bool) -> void:
	var shot: bool = hit.kind == "shot"
	if not spot.is_empty():
		wounds.cut(spot, hit.sweep, 0.017 if shot else (0.034 if stab else 0.095) * (1.35 if hit.get("deep", 1.0) > 1.5 else 1.0), (0.014 if shot else (0.017 if stab else 0.021)) * (1.5 if hit.get("deep", 1.0) > 1.5 else 1.0))
		Fluid.burst(spot.world, hit.way * 0.7 + Vector3.UP * 0.2, "sangue", 1.0 if stab or shot else 0.7)
		_dripping = minf(60.0, _dripping + (16.0 if stab or shot else 9.0))
		Wounds.spray(city, spot.world, (hit.sweep * 0.8 - hit.way * 0.6 + Vector3.UP * 0.5).normalized(), 26 if stab else 18)
	Sfx.play("stab" if stab else "cut", spot.get("world", global_position), 2.0)
	_chop(hit.part, (0.4 if shot else (0.6 if stab else 1.0)) * float(hit.get("deep", 1.0)), hit.way)


## Cortar sempre no mesmo lugar: a carne cede, o osso cede, e a parte se solta.
func _chop(part: String, amount: float, way: Vector3) -> void:
	if not Severing.can(part) or hit_body.gone.has(part):
		return
	var root: String = Severing.ROOT[part]
	_chops[root] = float(_chops.get(root, 0.0)) + amount
	if _chops[root] < (sever_neck if root == "neck" else sever_after):
		return
	var joint := _rig.bone_point(root, Vector3.ZERO)
	var loose := Severing.cut_off(self, part, way)
	if loose == null:
		return
	Sfx.play("splat", joint, 2.0)
	Fluid.burst(joint, way + Vector3.UP * 0.6, "sangue", 2.0)
	_dripping = 60.0
	_drop_item()
	Dread.worsen(self, 0.4)
	Events.add_fact("você", "cortou", loose.item_name, joint)
	if state == State.DEAD:
		return
	city.share_pain(self, "chest", 1.0)
	if root == "neck":
		health = 0.0
		return
	health -= 1.2
	_bleed = 0.16
	if root.begins_with("thigh") or root.begins_with("shin"):
		_legless = true
		if state not in [State.DOWN, State.GET_UP]:
			_go_down(way, 1.0)


## Pinga por onde passa; deitado, junta poca. Quem perdeu um pedaco esvazia, se ninguem enfaixar.
func _leak(delta: float) -> void:
	if state == State.DEAD or state == State.DOWN:
		if _landed and not _pooled and not wounds.cuts.is_empty() or _bleed > 0.0 and _landed and not _pooled:
			_pooled = true
			Fluid.pour(wound_point(), "sangue", clampf(0.16 + 0.07 * wounds.cuts.size() + _bleed * 1.5, 0.2, 0.75))
	else:
		_pooled = false
	if _dripping > 0.0:
		_dripping -= delta
		_drop_wait -= delta * (2.5 if _bleed > 0.0 else 1.0)
		if _drop_wait <= 0.0 and state != State.DEAD:
			_drop_wait = randf_range(0.5, 1.1)
			Fluid.pour(wound_point() + Vector3(randf_range(-0.06, 0.06), 0, randf_range(-0.06, 0.06)), "sangue", randf_range(0.025, 0.06))
	if _bleed > 0.0 and state != State.DEAD:
		health -= _bleed * delta
		if health <= 0.0:
			die("o corte")


## Pancada forte entorta o membro, e ele fica torto.
func _crush(part: String, damage: float, by_car: bool) -> void:
	if by_car and damage > 0.5:
		Fluid.burst(global_position + Vector3.UP * 0.8, Vector3.UP + _hit_way, "sangue", minf(damage, 1.6))
		_dripping = maxf(_dripping, 12.0)
		part = ["shin_l", "shin_r", "fore_l", "fore_r", "thigh_r", "arm_l"][_rng.randi() % 6]
	if damage < 0.65 or not HitBody.PARTS.has(part) or part in ["head", "neck", "chest", "hips"]:
		return
	_broken[part] = Vector3(_rng.randf_range(-0.3, 0.3), 0, (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.45, 0.9))
	Sfx.play("crack", _rig.bone_point(part, Vector3.ZERO), -4.0, "Things", 0.8)
	if part.begins_with("shin") or part.begins_with("thigh"):
		_lame = true


func _twist() -> void:
	for b: String in _broken:
		var r: Vector3 = _broken[b]
		_rig.add(b, r.x, r.y, r.z)


## Um carro bateu: de leve derruba, com forca machuca. A dor corre a cidade do mesmo jeito.
func run_over(way: Vector3, force: float, by: Player) -> void:
	if state == State.DEAD or _clock - _trod < 1.5:
		return
	_trod = _clock
	if by == null: # o transito freia antes: no maximo derruba
		force = minf(force, 2.9)
	if force > 3.0:
		hurt({"weapon": "carro", "cuts": false, "kind": "car", "damage": (force - 2.5) * 0.32, "from": eyes() - way * 1.5 - Vector3.UP * 0.6, "way": way, "part": "hips", "scale": 1.0, "sweep": Vector3.UP, "by": by})
	if state != State.DEAD and state not in [State.DOWN, State.GET_UP]:
		if by and force <= 3.0:
			Events.add_fact("você", "derrubou", id, global_position)
		_go_down(way, minf(force, 7.0))
	_push = way * minf(force * 0.6, 5.0)


## Pisaram em quem esta no chao: o corpo cede um pouco, conforme o peso dos dois.
func stepped_on(way: Vector3, other_kg: float) -> void:
	if _clock - _trod < 0.7:
		return
	_trod = _clock
	_push = way * 0.5 * other_kg / weight
	_rig.jolt(Vector3.UP, 0.3)
	Sfx.play("thud", global_position + Vector3.UP * 0.2, -14.0)
	if state == State.DEAD:
		set_physics_process(true)
		_rig.time = minf(_rig.time, 5.0)
		return
	trust = maxf(-1.0, trust - 0.05)
	if state == State.DOWN:
		_timer = maxf(_timer, 0.8)


## Algo leve encostou, sem machucar: olha, talvez comente.
func tapped(way: Vector3) -> void:
	if state in [State.DEAD, State.DOWN, State.GET_UP]:
		return
	_rig.jolt(way, 0.3)
	_glance = city.player
	_glance_time = 3.0
	if state not in BUSY and _talking <= 0.0 and not Events.talking:
		_say([Speech.pick(_rng, "tapped")], true)


## A lamina ficou: presa ao osso, anda com a pessoa ate alguem tirar.
func impale(item: Usable, part: String, at: Vector3, way: Vector3) -> void:
	var on := BoneAttachment3D.new()
	on.bone_name = part
	_rig.sk.add_child(on)
	# o anexo so acha o osso no quadro seguinte: ja nasce no lugar, para a faca nao pular
	on.global_transform = _rig.sk.global_transform * _rig.sk.get_bone_global_pose(_rig.sk.find_bone(part))
	city.town.took(item)
	item.carried = true
	item.reparent(on)
	item.global_position = at - way
	item.settle()


# ---------- brincar

## Apanha a bola, se ve quem jogou e nao tem medo; um instante depois, devolve.
func catch_ball(item: Usable) -> bool:
	if state not in [State.IDLE, State.WALK, State.CHAT, State.TALK, State.FOLLOW] or _catch or _item or _meal or fear > 0.3 or trust < -0.2 or not _sees(city.player.global_position):
		return false
	_part()
	_leave_seat()
	_path.clear()
	if state == State.WALK or state == State.CHAT:
		state = State.IDLE
	_timer = maxf(_timer, 6.0)
	_catch = item
	_catch_time = 1.5
	city.town.took(item)
	item.carried = true
	item.reparent(_holder())
	item.transform = Transform3D(Basis.IDENTITY, Vector3(0, -0.12, 0.05) - item.extent().get_center())
	Sfx.play("take", global_position + Vector3.UP * 1.2, -6.0)
	trust = minf(1.0, trust + 0.08)
	needs.company = maxf(0.0, needs.company - 0.3)
	Events.add_fact("você", "jogou bola com", id, global_position)
	if _rng.randf() < 0.55 and not Events.talking:
		_say([Speech.pick(_rng, "play")], true)
	return true


func _play_catch(delta: float) -> void:
	_catch_time -= delta
	var p := city.player
	_face(p.global_position, delta)
	if _catch_time > 0.0:
		return
	var b := _catch
	_catch = null
	b.carried = false
	b.reparent(city)
	var from := _rig.bone_point("chest", Vector3(0, 0.25, 0.4))
	b.global_position = from
	b.rootless = true
	var to := p.cam.global_position - Vector3.UP * 0.25
	var time := clampf(from.distance_to(to) / 6.5, 0.35, 1.3)
	b.fly((to - from) / time + Vector3.UP * 4.9 * time, from)
	_rig.jolt(global_basis.z, 0.3)
	Sfx.play("swing", from, -14.0)


## Voce acenou: quem gosta de voce responde.
func waved_at() -> void:
	if state not in [State.IDLE, State.WALK, State.SIT, State.CHAT, State.FOLLOW] or not _sees(city.player.global_position):
		return
	_glance = city.player
	_glance_time = 3.0
	if trust < -0.2 or fear > 0.4:
		return
	_wave = _rng.randf_range(1.4, 2.0)
	if _clock - _waved > 40.0:
		_waved = _clock
		trust = minf(1.0, trust + 0.05)
		_remark("waved", 0.5)


func shoved(way: Vector3, strength: float) -> void:
	if state in [State.DEAD, State.DOWN, State.GET_UP]:
		return
	# o segundo empurrao seguido, ou um dado na corrida, tira do lugar
	if (_clock - _last_shove < 2.5 or strength > 3.5) and state != State.SIT:
		bumped(way, strength)
		return
	_last_shove = _clock
	_push = Vector3(way.x, 0, way.z).normalized() * strength
	_rig.jolt(way, 0.9)
	Sfx.play("thud", global_position + Vector3.UP * 1.2, -4.0)
	Events.add_fact("você", "empurrou", id, global_position)
	if state == State.SILENCE:
		return
	_shoves += 1
	trust = maxf(-1.0, trust - 0.25)
	fear = minf(1.0, fear + 0.3)
	_stop_everything()
	state = State.PAIN
	_timer = 0.7
	if _shoves < 3:
		_say([Speech.pick(_rng, "shoved")], true)


## Alguem veio correndo e bateu: perde o equilibrio e cai para o lado que o choque manda. Falso se ja estava no chao.
func bumped(way: Vector3, force: float) -> bool:
	if state in [State.DEAD, State.DOWN, State.GET_UP, State.SIT]:
		return false
	Sfx.play("thud", global_position + Vector3.UP * 1.1, 0.0)
	Events.add_fact("você", "derrubou", id, global_position)
	trust = maxf(-1.0, trust - 0.2)
	fear = minf(1.0, fear + 0.2)
	_shoves += 1
	_go_down(way, force)
	_cry()
	city.share_pain(self, "hips", 0.25)
	return true


func _go_down(way: Vector3, force: float) -> void:
	_stop_everything()
	state = State.DOWN
	_shock = 0.45
	_push = Vector3(way.x, 0, way.z).normalized() * force * 0.4
	_topple(way, "fall", "trip")
	# os mais velhos demoram mais no chao
	_timer = BodyRig.length_of(_fall) + _rng.randf_range(0.5, 1.4) + 1.6 * maxf(0.0, float(_rig.extras.get("age", 0.6)) - 0.7)


## Escolhe para onde cair, virando o corpo para isso: de frente para o golpe cai de costas; pelas costas, cai de bruços.
## Um corpo precisa de quase dois metros: vale o lado mais perto do golpe em que ele cabe inteiro, ou o mais folgado.
func _topple(way: Vector3, back: String, front: String) -> void:
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else -global_basis.z
	var faced := way.dot(global_basis.z) < 0.0
	_safe = global_position
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.24
	var best := -1.0
	var pick := way
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 2.6, -2.6, PI]:
		var d := way.rotated(Vector3.UP, turn)
		var room := 1.0
		for h: float in [0.32, 0.95]:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform.origin = global_position + Vector3.UP * h
			q.motion = d * 1.85
			q.collision_mask = Usable.WORLD | Usable.WALL
			q.exclude = city.bodies()
			room = minf(room, space.cast_motion(q)[0])
		if room > best + 0.02:
			best = room
			pick = d
		if room >= 1.0:
			break
	way = pick
	_fall = back if faced else front
	_landed = false
	var look := -way if faced else way
	_rig.rebase(self, Transform3D(Basis(Vector3.UP, atan2(look.x, look.z)), global_position))


## Caindo ou no chao, nenhuma parte do corpo fica dentro da parede: o corpo inteiro escorrega para fora dela.
func _keep_out_of_walls() -> void:
	var space := get_world_3d().direct_space_state
	var from := Vector3(_safe.x, global_position.y + 0.35, _safe.z)
	var skip := city.bodies()
	var out := _push_out(space, from, Usable.WALL, skip)
	# o movel tambem empurra, mas nunca para dentro de uma parede: ela sempre vence
	if out == Vector3.ZERO:
		var aside := _push_out(space, from, Usable.WALL | Usable.WORLD, skip).limit_length(0.12)
		if aside != Vector3.ZERO and _push_out(space, from, Usable.WALL, skip, aside) == Vector3.ZERO:
			out = aside
	if out != Vector3.ZERO:
		global_position += out.limit_length(0.12)
	var hips := _rig.bone_point("hips", Vector3.ZERO)
	var to := Vector3(hips.x, from.y, hips.z)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Usable.WALL)).is_empty():
		_safe = to


## Quanto o corpo caido, deslocado de `moved`, precisa sair do que ha em `mask`.
func _push_out(space: PhysicsDirectSpaceState3D, from: Vector3, mask: int, skip: Array[RID], moved := Vector3.ZERO) -> Vector3:
	var out := Vector3.ZERO
	for b: String in ["hips", "head", "chest", "hand_l", "hand_r", "foot_l", "foot_r"]:
		var p := _rig.bone_point(b, Vector3.ZERO) + moved
		p.y = maxf(p.y, global_position.y + 0.2)
		var way := p - from
		if way.length() < 0.05:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, p + way.normalized() * 0.13, mask)
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n := Vector3(hit.normal.x, 0, hit.normal.z)
		if n.length() < 0.3:
			continue
		n = n.normalized()
		var deep := maxf(0.0, (hit.position - q.to).dot(n))
		# cada parede conta uma vez, pela parte que entrou mais fundo
		out += n * maxf(0.0, deep - out.dot(n))
	return out


## A queda corre: a colisao deita junto com o corpo e o baque vem na hora em que ele chega ao chao.
func _drop_down(delta: float) -> void:
	_rig.play(_fall, delta, 0.14)
	_keep_out_of_walls()
	_lie_shape()
	if not _landed and _rig.time > float(THUD[_fall]):
		_landed = true
		Sfx.play("body", global_position, 0.0 if state == State.DEAD else -6.0)
		_rig.jolt(Vector3.UP, 0.25)


func _lie_shape() -> void:
	var a := _rig.bone_point("head", Vector3(0, 0.1, 0))
	var b := (_rig.bone_point("shin_l", Vector3(0, -0.2, 0)) + _rig.bone_point("shin_r", Vector3(0, -0.2, 0))) * 0.5
	var up := (a - b).normalized()
	var side := up.cross(global_basis.z if absf(up.dot(global_basis.z)) < 0.9 else Vector3.UP).normalized()
	var cap := _shape.shape as CapsuleShape3D
	collision_layer = Usable.LOOSE # quem anda passa por cima
	cap.radius = 0.17
	cap.height = maxf(0.4, a.distance_to(b) + 0.3)
	_shape.global_transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


func _stand_shape() -> void:
	var cap := _shape.shape as CapsuleShape3D
	collision_layer = Usable.WORLD
	cap.radius = 0.24
	cap.height = 1.7
	_shape.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.87, 0))


## Levanta de onde caiu: o corpo passa para debaixo do quadril e o clipe parte dessa mesma pose.
func _get_up() -> void:
	var up := "get_up_front" if _fall in FACE_DOWN else "get_up_back"
	var hips := _rig.bone_point("hips", Vector3.ZERO)
	var lies := BodyRig.spot_of(_fall, "end")
	var rises := BodyRig.spot_of(up, "start")
	var turn := Basis(Vector3.UP, rotation.y + lies.z - rises.z)
	var at := hips - turn * Vector3(rises.x, 0, rises.y) * _rig.hip_scale()
	at.y = global_position.y
	state = State.GET_UP
	_rig.rebase(self, Transform3D(turn, at))


func _on_feet() -> void:
	_stand_shape()
	if city.mourning:
		state = State.SILENCE
		return
	state = State.IDLE
	_timer = _rng.randf_range(1.5, 3.0)
	if health < 3.0 and trust < -0.5 or fear > 0.75:
		_flee()
	else:
		_say([Speech.pick(_rng, "fell")], true)


func _cry() -> void:
	_shock = maxf(_shock, 0.25)
	face.syllable(1.0, 0.0)
	var b: Array = BodyAudio._inhale[2]
	Sfx.play_stream(b[_rng.randi() % b.size()], global_position + Vector3.UP * 1.5, 4.0, "People", _pitch * 1.1)


## `fade` em segundos.
func _hold_wound(bone: String, own: bool, seconds: float) -> void:
	bone = bone.trim_suffix("_h")
	# a mao do outro lado alcanca; braco ferido e segurado pela outra mao
	var side := "r" if bone.ends_with("_l") or (not bone.ends_with("_r") and _rng.randf() < 0.5) else "l"
	var off := {"chest": Vector3(0.03, 0.1, 0.13), "hips": Vector3(0.05, 0.05, 0.14), "neck": Vector3(0, 0.03, 0.06), "head": Vector3(0.03, 0.06, 0.1)}
	if bone.begins_with("shin") or bone.begins_with("foot"):
		bone = "thigh_" + bone.right(1)
	_ache = {"bone": bone, "own": own, "amount": 1.0, "fade": 1.0 / seconds, "side": side, "lift": 0.0, "offset": off.get(bone, Vector3(0, -0.12, 0.06))}


## A dor de outro. Doi no mesmo lugar.
func feel(bone: String, amount: float, who: Citizen) -> void:
	if state in [State.DEAD, State.SILENCE]:
		return
	nerves = minf(1.0, nerves + 0.4 * amount)
	_rig.jolt(global_position - who.global_position, 0.35 * amount)
	_hold_wound(bone, false, 2.0 + 2.5 * amount)
	if amount > 0.6 and state != State.DOWN and _far(city.player) < 12.0:
		_cry()
	# uma queda se sente como um tranco; so ferida faz todo mundo parar
	if amount < 0.3 or state in [State.FLEE, State.HIDE, State.GUARD, State.TEND, State.DOWN, State.GET_UP]:
		return
	_stop_everything()
	_guarding = who
	if _sees(city.player.global_position):
		aware = true
		trust = minf(trust, -0.5 * amount)
		fear = minf(1.0, fear + 0.6 * amount)
	state = State.PAIN
	_timer = 1.0 + 0.8 * amount * _rng.randf()


## A dor e sua, e chega aqui.
func feel_you(bone: String, amount: float) -> void:
	if state in [State.DEAD, State.SILENCE]:
		return
	nerves = minf(1.0, nerves + 0.3 * amount)
	_rig.jolt(global_position - city.player.global_position, 0.3 * amount)
	_hold_wound(bone, false, 1.6 + 2.0 * amount)
	if amount > 0.55 and state != State.DOWN and _far(city.player) < 12.0:
		_cry()
	if amount < 0.35 or state in BUSY or state in [State.DOWN, State.GET_UP]:
		return
	_stop_everything()
	_guarding = null
	state = State.PAIN
	_timer = 0.9 + 0.7 * amount * _rng.randf()
	_remarked = -99.0
	if _far(city.player) < 7.0 and _rng.randf() < 0.6:
		_say([Speech.pick(_rng, "feel_you")], true)


## O que voce tomou, ou lhe falta, passa um pouco para ca.
func catch_mood(kind: String) -> void:
	match kind:
		"álcool":
			nerves = maxf(0.0, nerves - 0.25)
			_rig.jolt(global_basis.x * (1.0 if _rng.randf() < 0.5 else -1.0), 0.25)
		"cigarro":
			nerves = maxf(0.0, nerves - 0.15)
		"cocaína":
			nerves = minf(1.0, nerves + 0.35)
			_shock = maxf(_shock, 0.3)
		"falta":
			nerves = minf(1.0, nerves + 0.2)


func remark_mood(kind: String) -> void:
	_remark({"álcool": "you_drink", "cigarro": "you_smoke", "cocaína": "you_snort"}.get(kind, "you_lack"), 0.85)


## Voce com a arma contra si, a vista.
func beg() -> void:
	if state in [State.DEAD, State.SILENCE, State.DOWN, State.GET_UP] or not _sees(city.player.global_position):
		return
	_shock = maxf(_shock, 0.3)
	if _clock - _begged < 12.0:
		return
	_begged = _clock
	if state not in BUSY:
		_stop_everything()
		state = State.PAIN
		_timer = 2.4
		_reach_out = 1.0
	_say([Speech.pick(_rng, "beg")], true)


func _after_pain() -> void:
	var hurt_self := health < 3.0 and trust < -0.5
	var near := _far(city.player) < 9.0 and (aware or fear > 0.5)
	if hurt_self:
		_flee()
	elif near and is_instance_valid(_guarding) and _guarding != self and traits.courage > 0.62:
		state = State.GUARD
		_timer = 14.0
		_say([Speech.pick(_rng, "guard")], true)
	elif near and fear > 0.4:
		_flee()
	elif is_instance_valid(_guarding) and _guarding != self and traits.warmth > 0.5 and _far(_guarding) < 25.0:
		state = State.TEND
		_timer = 16.0
		_path = city.route(global_position, _guarding.global_position)
	else:
		_calm()


## Pegou fogo: corre sem rumo, e a cidade inteira arde junto. Agua apaga; sozinho, leva uns segundos.
func catch_fire() -> void:
	if state == State.DEAD or _on_fire > 0.0:
		return
	_on_fire = 7.0
	_burn_tick = 0.0
	aware = true
	_flames = GPUParticles3D.new()
	_flames.amount = 34
	_flames.lifetime = 0.7
	_flames.local_coords = false
	_flames.process_material = Fire._flame_process(0.24)
	_flames.draw_pass_1 = Fire._card(0.3, true)
	_flames.position.y = 0.8
	add_child(_flames)
	_cry()
	_flee()


func _burning(delta: float) -> void:
	_on_fire -= delta
	_burn_tick -= delta
	var wet := Water.depth(global_position) > 0.4 or (city.sky.falls_on(global_position) and city.sky.rain > 0.5)
	if _on_fire <= 0.0 or wet or state == State.DEAD:
		_on_fire = 0.0
		if is_instance_valid(_flames):
			_flames.emitting = false
			get_tree().create_timer(1.0).timeout.connect(_flames.queue_free)
		return
	if _burn_tick > 0.0:
		return
	_burn_tick = 1.0
	health -= 0.34
	fear = 1.0
	city.share_pain(self, "chest", 0.55)
	Fire.spark(global_position + Vector3.UP * 0.05, 0.25)
	if health <= 0.0:
		die("fogo", false)
	elif state not in [State.DOWN, State.GET_UP, State.FLEE]:
		_cry()
		_flee()


func _flee() -> void:
	_stop_everything()
	state = State.FLEE
	fear = maxf(fear, 0.7)
	_path = city.escape(self, city.player.global_position)
	if traits.courage < 0.4 and _far(city.player) < 7.0:
		_say([Speech.pick(_rng, "flee")], true)


## Fica entre voce e quem foi ferido, e empurra se voce chega perto. Bater ninguem bate: doeria nos dois.
func _guard(delta: float) -> bool:
	var p := city.player
	_face(p.global_position, delta)
	if _timer <= 0.0 or _far(p) > 11.0 or not is_instance_valid(_guarding):
		_calm()
		return false
	if _far(p) < 1.25:
		_path.clear()
		if _shove_wait <= 0.0:
			_shove_wait = _rng.randf_range(1.6, 2.6)
			_reach_out = 1.0
			p.shoved(p.global_position - global_position, 2.6)
			Events.add_fact(id, "empurrou", "você", global_position)
		return false
	if _far(p) > 1.15 and _far(p) < 6.0:
		_path = [p.global_position]
		return _follow(delta)
	return false


func _tend(delta: float) -> bool:
	if not is_instance_valid(_guarding) or _timer <= 0.0:
		_calm()
		return false
	if _far(_guarding) > 1.1 and not _path.is_empty():
		if _path.size() <= 1:
			_path = [_guarding.global_position]
		return _follow(delta)
	_path.clear()
	_face(_guarding.global_position, delta)
	return false


func _part() -> void:
	_exchange = {}
	if is_instance_valid(_partner) and _partner._partner == self:
		_partner._partner = null
	_partner = null


func _stop_everything(keep_meal := false) -> void:
	_part()
	_leave_seat()
	_drop_item()
	if not keep_meal:
		_drop_meal()
	if _catch:
		var b := _catch
		_catch = null
		b.carried = false
		b.reparent(city)
		b.fly(global_basis.z * 0.6, b.global_position)
	_path.clear()
	_talking = 0.0
	_wave = 0.0
	_act = ""
	_pointing = 0.0
	if state == State.TALK:
		_quiet = true # interrompida: ninguem se despede
		Events.talk_ended.emit()
		_quiet = false


func _calm_down() -> void:
	_part()
	_leave_seat()
	_drop_item()
	_guarding = null


func _calm() -> void:
	if state == State.TALK:
		_quiet = true # interrompida: ninguem se despede
		Events.talk_ended.emit()
		_quiet = false
	_calm_down()
	_path.clear()
	state = State.IDLE
	_timer = _rng.randf_range(0.6, 3.0)


# ---------- conversa

## Voce puxa assunto: para, vira para voce e espera as perguntas (talk.gd).
func talk() -> void:
	if state in BUSY:
		if state != State.DEAD and state != State.SILENCE and _talking <= 0.0:
			_say([Speech.pick(_rng, "busy")], true)
		return
	if state == State.TALK or _talking > 0.0:
		return
	var watching := state == State.WATCH
	var follows := state == State.FOLLOW
	if watching:
		_say(_tv_lines())
		return
	var was := _seat
	if state == State.SIT:
		_timer = maxf(_timer, 30.0)
	else:
		_stop_everything(true)
		state = State.TALK
		_timer = 40.0
	set_meta("plan", was)
	_say([_greeting(follows)], true)
	Events.talk_started.emit(self)


func _greeting(follows: bool) -> String:
	_talks += 1
	_asked.clear()
	_thread = []
	_reply = []
	var heard := Dialogue.rumour(_rng, persona.first)
	if heard != "" and not aware and not follows and city.player.held == null and _rng.randf() < 0.3:
		return heard
	var key := "hello"
	if follows:
		key = "hello_follow"
	elif aware and trust < -0.3:
		key = "hello_wary"
	elif city.player.held and (city.player.held.has_tag("cuts") or city.player.held.has_tag("shoots")):
		key = "hello_blade"
	elif _meal:
		key = "hello_eating"
	elif city.grieving:
		key = "hello_grief"
	elif state == State.SIT:
		key = "hello_sitting"
	elif _talks > 1 and _rng.randf() < 0.6:
		key = "hello_again"
	elif city.sky.falls_on(global_position) and city.sky.rain > 0.2 and _rng.randf() < 0.6:
		key = "hello_rain"
	elif Shore.ground(global_position) != INF and _rng.randf() < 0.7:
		key = "hello_beach"
	elif global_position.x > Town.X0 and city.town.kind_of(city.town.cell_of(global_position)) == "parque" and _rng.randf() < 0.7:
		key = "hello_park"
	elif trust > 0.55:
		key = "hello_kind"
	elif city.hour != "dia":
		key = "hello_night" if city.hour == "noite" else "hello_evening"
	if known > 0 and key in ["hello_again", "hello_kind"] and _rng.randf() < 0.4:
		return Speech.pick(_rng, "hello_known")
	return Speech.pick(_rng, key)


func _tv_lines() -> Array:
	return Speech.LINES["tv_hides" if memory.get(_tv.topic(), "") == "hides" else "tv"]


## O que da para perguntar agora. Depende do que aconteceu, do que voce segura e do que a pessoa sabe.
func topics() -> Array[Dictionary]:
	if not _thread.is_empty():
		return _thread
	var out: Array[Dictionary] = [{"id": "how", "text": "Como você está?"}, {"id": "plan", "text": "O que você vai fazer agora?"}]
	if not seen.is_empty():
		out.append({"id": "seen", "text": "Você viu alguma coisa?"})
	else:
		out.append({"id": "news", "text": "Aconteceu alguma coisa por aqui?"})
	var held := city.player.held
	if held:
		if held.has_tag("heals") and needs_care():
			out.append({"id": "care", "text": "Deixa eu cuidar disso."})
		elif held.has_tag("edible"):
			out.append({"id": "offer", "text": "Quer? É para você."})
		elif held is Photo:
			out.append({"id": "photo", "text": "Olha esta foto."})
		out.append({"id": "item", "text": "O que é isto? (%s)" % held.item_name})
		if not (held.has_tag("cuts") or held.has_tag("shoots")) or trust > 0.0:
			out.append({"id": "give", "text": "Pode guardar isto para mim?"})
	else:
		out.append({"id": "food", "text": "Onde tem comida?"})
		out.append({"id": "others", "text": "E os outros?"})
		out.append({"id": "trust", "text": "Você confia em mim?"})
	if known == 0:
		out.push_front({"id": "name", "text": "Muito prazer. Qual é o seu nome?"})
	else:
		out.push_front({"id": "self", "text": "Me conta de você."})
	if has_meta("following"):
		out.append({"id": "stay", "text": "Pode ficar por aqui."})
	else:
		out.append({"id": "come", "text": "Vem comigo?"})
	if aware or _shoves > 0:
		out.append({"id": "sorry", "text": "Desculpa."})
	out.insert(1, {"id": "d:", "text": "Queria conversar um pouco."})
	for spare: String in ["plan", "others", "trust", "news"]: # as teclas vao ate 9
		if out.size() > 9:
			out = out.filter(func(t: Dictionary) -> bool: return t.id != spare)
	return out


## A resposta sai do estado real da pessoa: vontades, plano, memoria, confianca.
func ask(what: String) -> void:
	_timer = maxf(_timer, 25.0)
	if what.begins_with("d:"):
		_converse(what.substr(2))
		return
	if what.begins_with("r:"):
		_answered(what.substr(2).to_int())
		return
	var line := ""
	var before := float(_asked.get(what, -99.0))
	_asked[what] = _clock
	if what in ["how", "plan", "news", "trust", "others"] and _clock - before < 30.0:
		_say([Speech.pick(_rng, "again")], true)
		_act = "shrug"
		return
	_questions += 1
	match what:
		"name":
			if trust < -0.3 or fear > 0.6:
				line = Speech.pick(_rng, "name_no")
			else:
				line = Speech.pick(_rng, "name", persona.name)
				_meet_you()
		"self":
			known = 2
			line = Persona.about(persona)
		"how":
			line = _how()
		"plan":
			line = _plan_text()
		"seen":
			line = _seen_text()
		"news":
			line = Speech.pick(_rng, "news")
			_act = "shrug"
		"food":
			line = _food_text()
		"others":
			line = _others_text()
		"trust":
			line = Speech.pick(_rng, "trust_high" if trust > 0.5 else ("trust_mid" if trust > 0.0 else "trust_low"))
		"item":
			line = _item_text(city.player.held)
		"photo":
			var of: String = city.player.held.get_meta("of", "") if city.player.held else ""
			line = Speech.pick(_rng, "photo_self" if of == id else ("photo_other" if of.begins_with("morador") else "photo_place"))
		"offer":
			line = _take_food()
		"care":
			city.player.use_held() # quem agradece e bandaged()
			return
		"give":
			line = _take_from_player()
		"come":
			if trust < 0.0 or fear > 0.3:
				line = Speech.pick(_rng, "come_no")
			else:
				line = Speech.pick(_rng, "come_yes")
				set_meta("following", true)
		"stay":
			remove_meta("following")
			line = Speech.pick(_rng, "stay")
		"sorry":
			var was := trust
			trust = minf(0.3, trust + (0.35 if traits.warmth > 0.5 else 0.12))
			fear = maxf(0.0, fear - 0.3)
			_shoves = 0
			line = Speech.pick(_rng, "sorry_yes" if trust > -0.3 else ("sorry_never" if was < -0.5 else "sorry_no"))
	# quem ja conversou um pouco se apresenta sozinho
	if known == 0 and _questions >= 3 and trust > -0.1 and fear < 0.4 and what in ["how", "plan", "news", "others", "food", "item"]:
		line += " " + Speech.pick(_rng, "name_late", persona.first)
		_meet_you()
	_say([line], true)


# ---------- conversar (as frases estao em dialogue.gd)

## Um assunto, ou "" para abrir a conversa, ou "-" para voltar as perguntas de sempre.
func _converse(id_: String) -> void:
	_reply = []
	if id_ == "-":
		_thread = []
		return
	if id_ == "":
		_thread = _menu(_subjects())
		_tell([Speech.fresh(_rng, Dialogue.BEGIN_COLD if trust < 0.0 else Dialogue.BEGIN)])
		return
	var n: Dictionary = Dialogue.NODES[id_]
	if trust < float(n.get("trust", -0.6)):
		_thread = _menu(_subjects())
		_act = "shrug"
		_tell([Speech.fresh(_rng, Dialogue.NOT_YET)])
		return
	needs.company = maxf(0.0, needs.company - 0.2)
	trust = minf(1.0, trust + 0.03)
	var times: int = _spoken.get(id_, 0)
	_spoken[id_] = times + 1
	var all: Array = n.say
	if times >= all.size():
		_thread = _menu(_subjects())
		_tell([Speech.fresh(_rng, Dialogue.TIRED)])
		return
	var lines: Array[String] = []
	for l: String in all[(times + absi(number)) % all.size()]:
		lines.append_array(_fill_in(l))
	if n.has("back") and times == 0:
		lines.append(n.back[0])
		_reply = n.back[1]
		_thread = []
		for i in _reply.size():
			_thread.append({"id": "r:%d" % i, "text": "\"%s\"" % _reply[i][0]})
	else:
		var next: Array[String] = []
		for k: String in n.get("next", []):
			if not _spoken.has(k) and trust >= float(Dialogue.NODES[k].get("trust", -1.0)) - 0.15:
				next.append(k)
		if next.is_empty():
			next = _subjects()
			if next.is_empty():
				lines.append(Speech.fresh(_rng, Dialogue.DONE))
		_thread = _menu(next)
	_tell(lines)
	if known == 0 and _spoken.size() >= 3 and trust > -0.1:
		_meet_you()


## O que voce respondeu fica com ela; e, com o tempo, com todos.
func _answered(i: int) -> void:
	if i >= _reply.size():
		return
	var r: Array = _reply[i]
	_reply = []
	trust = clampf(trust + float(r[3]), -1.0, 1.0)
	Dialogue.remember(r[2], persona.first)
	var lines: Array[String] = []
	lines.assign(r[1])
	_thread = _menu(_subjects())
	_nod = 0.8
	_tell(lines)


func _menu(ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in ids.slice(0, 6):
		out.append({"id": "d:" + k, "text": (Dialogue.NODES[k].ask as String).format(_names())})
	out.append({"id": "d:-", "text": "Queria perguntar outra coisa."})
	return out


## Do que se pode falar com esta pessoa agora: o que esta acontecendo primeiro, depois o que ela ainda nao contou.
func _subjects() -> Array[String]:
	var out: Array[String] = []
	var here := city.town.place_name(global_position)
	if horror > 0.25:
		out.append("horror")
	if not _ache.is_empty() or city.grieving:
		out.append("dor")
	if city.sky.rain > 0.2:
		out.append("chuva")
	if here in ["praia", "mar", "beira-mar"]:
		out.append_array(["praia", "praia_pegadas"])
	elif city.town.kind_of(city.town.cell_of(global_position)) == "parque" and global_position.x > Town.X0:
		out.append_array(["parque", "parque_balanco"])
	if Animal.all.any(func(a: Animal) -> bool: return a.global_position.distance_to(global_position) < 12.0):
		out.append("bichos")
	if city.hour == "noite":
		out.append("noite")
	# o resto em ordem propria de cada um, para duas conversas nao serem iguais
	var rest := Dialogue.OPEN.duplicate()
	for i in rest.size():
		var k: String = rest[(i * 7 + absi(number)) % rest.size()]
		if not out.has(k) and (k != "eu" or trust > 0.35):
			out.append(k)
	var left: Array[String] = []
	left.assign(out.filter(func(k: String) -> bool: return not _spoken.has(k)))
	return left.slice(0, 5)


## De quem fala quando fala de um vizinho: sempre a mesma pessoa.
func _neighbour() -> Citizen:
	var all := city.citizens.filter(func(c: Citizen) -> bool: return c != self and c.state != State.DEAD and not c.has_meta("gone") and c.persona.first != persona.first)
	return null if all.is_empty() else all[absi(number * 31) % all.size()]


func _names() -> Dictionary:
	var n := _neighbour()
	var street: String = persona.get("street", "rua")
	return {"rua": street, "nome": persona.first, "trabalho": persona.work, "gosto": persona.likes, "Gosto": (persona.likes as String).left(1).to_upper() + (persona.likes as String).substr(1),
		"vizinho": n.persona.first if n else "alguém", "vizinho_trabalho": n.persona.work if n else "", "opiniao": Dialogue.OPINIONS[n.persona.kind][absi(number) % 2] if n else "A gente conhece todo mundo."}


## Uma frase com lacunas vira uma ou mais falas prontas.
func _fill_in(line: String) -> Array[String]:
	var out: Array[String] = []
	var key := line.trim_prefix("{").trim_suffix("}")
	if key in ["sonho", "medo", "lembranca"]:
		out.assign(Dialogue.PERSONAL[persona.kind][key])
	elif key == "sobre_voce":
		var heard := Dialogue.rumour(_rng, persona.first)
		if trust < -0.2 or Events.facts.any(func(f: Dictionary) -> bool: return f.who == "você" and ((f.did as String).begins_with("matou") or (f.did as String).begins_with("feriu"))):
			out.append(Speech.fresh(_rng, Dialogue.BAD_OF_YOU))
		elif heard != "":
			out.append(heard)
		else:
			out.append(Speech.fresh(_rng, Dialogue.GOOD_OF_YOU if trust > 0.5 else Dialogue.NOTHING_OF_YOU))
	else:
		out.append(line.format(_names()))
	return out


## Fala em mais de um tempo, com pausa entre eles. Outra pergunta, ou ir embora, interrompe.
func _tell(lines: Array[String]) -> void:
	_telling += 1
	var mine := _telling
	var wait := minf(pace * (1.0 + nerves) * 0.4, 0.9)
	for i in lines.size():
		var line := Speech.fit(lines[i], voice.woman)
		var long := 1.3 + line.length() * 0.052
		_talking = wait + long + 0.4
		_pick_talk()
		await get_tree().create_timer(wait).timeout
		if not is_inside_tree() or mine != _telling or state in BUSY or not visible:
			return
		Events.spoke.emit(line, long + (0.5 if i < lines.size() - 1 else 2.0))
		if line != "...":
			_mutter(line)
		await get_tree().create_timer(long).timeout
		if not is_inside_tree() or mine != _telling or state in BUSY:
			return
		wait = 0.35 + 0.35 * pace


func _meet_you() -> void:
	known = maxi(known, 1)
	trust = minf(1.0, trust + 0.08)
	Events.add_fact("você", "conheceu", id, global_position)


func _how() -> String:
	if health < 3.0:
		return Speech.pick(_rng, "how_care" if _bands > 0 else "how_hurt")
	if not _ache.is_empty():
		return Speech.pick(_rng, "how_ache")
	if horror > 0.3 and _rng.randf() < 0.75:
		return Speech.pick(_rng, "how_horror")
	if fear > 0.4:
		return Speech.pick(_rng, "how_afraid")
	if city.grieving:
		return Speech.pick(_rng, "how_grief")
	var top := "rest"
	for n: String in needs:
		if needs[n] > needs[top]:
			top = n
	if needs[top] < 0.35:
		# quem ainda diz "eu" so diz a quem confia
		if trust > 0.45 and traits.courage > 0.6 and _rng.randf() < 0.3:
			return Speech.pick(_rng, "how_self")
		if _rng.randf() < 0.55:
			return Speech.fresh(_rng, Persona.KINDS[persona.kind].how)
		return Speech.pick(_rng, "how_kind" if trust > 0.5 else "how_fine")
	return Speech.pick(_rng, "how_" + top)


func _plan_text() -> String:
	if has_meta("following"):
		return Speech.pick(_rng, "plan_follow")
	var top := ""
	for k: String in SERVES:
		if top == "" or needs[SERVES[k]] > needs[SERVES[top]]:
			top = k
	if needs.company > needs[SERVES[top]]:
		return Speech.pick(_rng, "plan_company")
	return Speech.pick(_rng, "plan_" + top)


func _seen_text() -> String:
	var f := seen[-1]
	var bad := false
	for g in seen:
		if (g.did as String).begins_with("matou") or (g.did as String).begins_with("feriu"):
			f = g
			bad = true
	var act := Speech.act(f)
	if f.get("told", false):
		return Speech.pick(_rng, "seen_told", act)
	if bad:
		return Speech.pick(_rng, "seen_bad", act)
	return Speech.pick(_rng, "seen_now" if Time.get_ticks_msec() / 1000.0 - f.when < 90.0 else "seen_old", act)


## A comida de verdade mais perto, e aponta para ela.
func _food_text() -> String:
	var food := city.nearest_food(self)
	if food == null:
		_act = "shrug"
		return Speech.pick(_rng, "food_none")
	_point_at(food.global_position)
	var what := ("uma " if Speech.the(food.item_name).begins_with("a ") else "um ") + food.item_name
	if _far(food) < 3.5:
		return Speech.pick(_rng, "food_here", what)
	return Speech.pick(_rng, "food_house" if city.indoors(food.global_position) else "food_there", what)


func _point_at(p: Vector3) -> void:
	_point = Vector3(p.x, maxf(p.y, global_position.y + 0.9), p.z)
	_pointing = 3.4


## Quem esta ferido, quem falta, ou o que o vizinho mais perto faz agora.
func _others_text() -> String:
	var near: Citizen = null
	for c in city.citizens:
		if c == self or not c.visible or c.state == State.DEAD:
			continue
		if c.health < 3.0:
			_point_at(c.global_position)
			return Speech.pick(_rng, "others_hurt")
		if c.state in [State.SIT, State.ACT] and _far(c) < 18.0 and (near == null or _far(c) < _far(near)):
			near = c
	if city.grieving:
		return Speech.pick(_rng, "others_grief")
	var doing: String = Speech.DOING.get("seat" if near and near.state == State.SIT else (near._seat.get("kind", "") if near else ""), "")
	if doing == "":
		return Speech.pick(_rng, "others_far")
	_point_at(near.global_position)
	return Speech.pick(_rng, "others_near", doing)


func _item_text(item: Usable) -> String:
	if item == null:
		return Speech.pick(_rng, "item_none")
	if item.has_tag("cuts"):
		return Speech.pick(_rng, "item_cuts")
	var v := Uses.verb_of(item)
	if v == "holds_liquid":
		return Speech.pick(_rng, "item_drink_full" if item.full else "item_drink_empty")
	if v == "edible" and item.left < item.bites:
		return Speech.pick(_rng, "item_bitten")
	if v == "" and item.has_tag("long"):
		v = "long"
	return Speech.pick(_rng, "item_" + v if Speech.LINES.has("item_" + v) else "item_other")


func _take_food() -> String:
	var food := city.player.held
	if food == null or not food.has_tag("edible"):
		return Speech.pick(_rng, "take_empty")
	if trust < -0.35 or fear > 0.5:
		return Speech.pick(_rng, "offer_no")
	var hungry: bool = needs.hunger > 0.3
	Events.add_fact("você", "deu", food.item_name, global_position)
	start_meal(city.player.hand_over())
	trust = minf(1.0, trust + (0.3 if hungry else 0.18))
	return Speech.pick(_rng, "offer_yes" if hungry else "offer_full")


# ---------- cuidado

func needs_care() -> bool:
	return state != State.DEAD and (health < 3.0 or _lame)


func wound_point() -> Vector3:
	return wounds.where(wounds.last) if wounds and not wounds.cuts.is_empty() else _rig.bone_point("chest", Vector3(0, 0.05, 0.12))


## Alguem enrolou uma faixa no lugar do corte: doi menos nele, e em todo mundo.
func bandaged() -> void:
	_bleed = 0.0
	_dripping = 0.0
	health = minf(3.0, health + 1.0)
	_lame = false
	_ache = {}
	_bands += 1
	trust = minf(1.0, trust + 0.4)
	fear = maxf(0.0, fear - 0.5)
	aware = aware and health < 3.0
	if wounds and not wounds.cuts.is_empty():
		_wrap(wounds.cuts[wounds.last].bone, wound_point())
	for c in city.citizens:
		if c != self and not c._ache.is_empty() and not c._ache.own:
			c._ache.amount = minf(float(c._ache.amount), 0.2)
	if state in [State.PAIN, State.HIDE, State.FLEE]:
		_path.clear()
		state = State.IDLE
		_timer = 4.0
	if state not in [State.DOWN, State.GET_UP]:
		_say([Speech.pick(_rng, "care")], true)


## A faixa: um anel moldado na pele em volta do osso, um dedo acima do corpo.
func _wrap(bone: String, at: Vector3) -> void:
	bone = bone.trim_suffix("_h")
	var trunk := bone in ["chest", "hips"]
	var frame := _rig.sk.global_transform * _rig.sk.get_bone_global_pose(_rig.sk.find_bone(bone))
	var mid := (frame.affine_inverse() * at).y
	var half := 0.055 if trunk else 0.045
	var far := 0.26 if trunk else 0.13
	const AROUND := 20
	const ROWS := 3
	var rings: Array[PackedFloat32Array] = []
	for r in ROWS:
		var y := mid + lerpf(-half, half, r / float(ROWS - 1))
		var ring := PackedFloat32Array()
		for k in AROUND:
			ring.append(_skin_radius(frame, bone, trunk, y, TAU * k / AROUND, far))
		rings.append(_close_ring(ring, 0.15 if trunk else 0.06))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ROWS - 1:
		for k in AROUND:
			var quad: Array[Vector3] = []
			for c: Vector2i in [Vector2i(r, k), Vector2i(r + 1, k), Vector2i(r + 1, k + 1), Vector2i(r, k + 1)]:
				var ang := TAU * (c.y % AROUND) / AROUND
				var rad := rings[c.x][c.y % AROUND] + 0.012
				quad.append(Vector3(cos(ang) * rad, mid + lerpf(-half, half, c.x / float(ROWS - 1)), sin(ang) * rad))
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[v])
	st.index()
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("b4bab4")
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := MeshInstance3D.new()
	m.name = "Bandagem"
	m.mesh = st.commit()
	m.material_override = mat
	var on := BoneAttachment3D.new()
	on.bone_name = bone
	_rig.sk.add_child(on)
	on.add_child(m)


## Distancia do eixo do osso ate a pele naquele angulo; -1 = nao achou (um braco na frente, por exemplo).
func _skin_radius(frame: Transform3D, bone: String, trunk: bool, y: float, angle: float, far: float) -> float:
	var out := Vector3(cos(angle), 0, sin(angle))
	var axis := Vector3(0, y, 0)
	for reach: float in [far, far * 0.8, far * 0.62]:
		var dir := (frame.basis * -out).normalized()
		var hit := wounds.probe(frame * (axis + out * reach), dir, reach)
		if hit.is_empty():
			continue
		var on: String = hit.bone
		if on.begins_with(bone) or (trunk and not (on.begins_with("arm") or on.begins_with("fore") or on.begins_with("hand"))):
			var p := frame.affine_inverse() * (hit.world as Vector3)
			return Vector2(p.x, p.z).length()
	return -1.0


## Fecha as falhas do anel com os vizinhos achados.
func _close_ring(ring: PackedFloat32Array, fallback: float) -> PackedFloat32Array:
	var n := ring.size()
	var out := ring.duplicate()
	for k in n:
		if ring[k] >= 0.0:
			continue
		var a := 1
		while a < n and ring[(k - a + n) % n] < 0.0:
			a += 1
		var b := 1
		while b < n and ring[(k + b) % n] < 0.0:
			b += 1
		out[k] = fallback if a >= n else lerpf(ring[(k - a + n) % n], ring[(k + b) % n], a / float(a + b))
	return out


func _take_from_player() -> String:
	var item := city.player.held
	if item == null:
		return Speech.pick(_rng, "take_empty")
	if trust < -0.2:
		return Speech.pick(_rng, "take_no")
	city.player.drop()
	set_meta("fetch", item)
	item.set_meta("wanted", self)
	trust = minf(1.0, trust + 0.15)
	return Speech.pick(_rng, "take")


## Fim da conversa: volta ao que ia fazer, ou vai com voce, ou guarda o que recebeu.
func end_talk() -> void:
	if not _quiet and not has_meta("following") and not has_meta("fetch") and state not in BUSY and _far(city.player) < 5.0:
		_wave = 1.4 if trust > 0.4 and _meal == null else 0.0
		_say([Speech.pick(_rng, "bye_wary" if trust < 0.0 else ("bye_kind" if trust > 0.5 else "bye"))], true)
	if state == State.SIT and has_meta("following"):
		_timer = 0.0
	if state != State.TALK:
		return
	if has_meta("fetch") and is_instance_valid(get_meta("fetch")):
		state = State.FETCH
		_item = null
		_path = city.route(global_position, (get_meta("fetch") as Node3D).global_position)
	elif has_meta("following"):
		state = State.FOLLOW
	else:
		state = State.IDLE
		_timer = _rng.randf_range(0.5, 2.0)


## Demora = ritmo da pessoa x nervosismo x acaso
func _say(lines: Array, quick := false) -> void:
	var wait := pace * (1.0 + 1.6 * nerves) * _rng.randf_range(0.85, 1.2)
	if quick:
		wait = minf(wait * 0.4, 0.9)
	_talking = wait + 3.0
	_pick_talk()
	await get_tree().create_timer(wait).timeout
	if not is_inside_tree():
		return
	if state != State.DEAD and visible:
		var line := Speech.fit(lines[_rng.randi() % lines.size()], voice.woman)
		Events.spoke.emit(line, 3.4)
		_mutter(line)


## O som da fala: murmurio, uma silaba por vez, e a boca junto. O medo aperta e acelera; o luto arrasta.
func _mutter(line: String) -> void:
	var tight := clampf(fear + 0.4 * float(state == State.PAIN), 0.0, 1.0)
	voice.say(line, 1.0 + 0.16 * tight - (0.08 if city.grieving else 0.0), 1.0 - 0.25 * tight + (0.25 if city.grieving else 0.0))


# ---------- a cidade manda

## Aparece ou some de cena, com a colisao junto.
func show_up(on: bool) -> void:
	visible = on
	set_physics_process(on)
	_shape.disabled = not on
	if not on:
		voice.hush()


## Troca de lugar: larga o que fazia. Se a cidade esta parada, continua parado.
func pause_routine() -> void:
	if state in [State.DOWN, State.GET_UP]:
		state = State.IDLE
		_stand_shape()
	_stop_everything()
	remove_meta("following")
	_ache = {}
	if state != State.SILENCE:
		state = State.IDLE
	_timer = _rng.randf_range(0.5, 6.0)


func sit_still(yaw: float) -> void:
	rotation.y = yaw
	if state != State.SILENCE:
		state = State.SIT
		_timer = INF


func silence(on: bool) -> void:
	if state == State.DEAD:
		return
	if state in [State.DOWN, State.GET_UP]: # cai no silencio quando ficar de pe (_on_feet)
		aware = true
		return
	if on:
		_stop_everything()
		_ache = {}
		state = State.SILENCE
	else:
		aware = true
		trust = minf(trust, -0.2)
		nerves = 0.6
		_calm()


func die(weapon: String, by_you := true) -> void:
	if state == State.DEAD:
		return
	var on_floor := state == State.DOWN
	_stop_everything()
	voice.hush()
	state = State.DEAD
	face.mood = "dead"
	face.strength = 1.0
	died_in = city._here()
	Dread.add(self, 0.8 + 0.3 * hit_body.gone.size(), "corpo")
	if by_you:
		Events.add_fact("você", "matou com " + weapon, id, global_position)
	if not on_floor:
		# de frente: dobra as pernas e vai de costas, ou se encolhe de lado; pelas costas: joelhos e rosto no chao
		_topple(_hit_way, ["die_back", "die_side", "die_back", "fall"][_rng.randi() % 4], ["die_front", "die_front", "die_side"][_rng.randi() % 3])
	city.mourn(self)
