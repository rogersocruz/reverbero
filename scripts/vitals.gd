class_name Vitals
extends Node
## A vida do jogador. O que o fere aqui se espalha: a cidade inteira sente no mesmo lugar do corpo.
## E o contrario: a dor dos outros tambem cobra. Curar e lento; comer, enfaixar-se e ficar parado ajudam.

signal hurting(amount: float, how: String)
signal died(how: String)

@export var mend := 0.005 ## vida por segundo, depois de um tempo sem se ferir
@export var mend_wait := 9.0
@export var mend_hungry := 0.5 ## sem comer, so volta sozinha ate aqui
@export var bandage := 0.3 ## o que uma atadura devolve
@export var shared := 0.035 ## quanto custa a dor de corpo inteiro de outra pessoa
@export var safe_fall := 5.6 ## m/s; dai para cima a queda machuca
static var mortal := true ## o console e os testes desligam a morte
var health := 1.0
var bleeding := 0.0 ## vida por segundo que ainda se perde
var flash := 0.0 ## 1 -> 0 depois de cada golpe: a tela sente
var dead := false
var player: Player
var _since := 99.0
var _drip := 0.0


func _ready() -> void:
	player = get_parent()


func _process(delta: float) -> void:
	if dead:
		return
	flash = move_toward(flash, 0.0, delta * 1.2)
	_since += delta
	if bleeding > 0.0:
		_lose(bleeding * delta, "sangue")
		bleeding = maxf(0.0, bleeding - delta * 0.0004)
		_drip -= delta
		if _drip <= 0.0 and player.car == null:
			_drip = randf_range(0.5, 1.1)
			Fluid.pour(player.global_position + Vector3(randf_range(-0.15, 0.15), 0.4, randf_range(-0.15, 0.15)), "sangue", randf_range(0.03, 0.06))
	elif _since > mend_wait:
		var limit := lerpf(mend_hungry, 1.0, smoothstep(0.0, 0.25, BodyAudio.fed))
		if health < limit:
			health = minf(limit, health + mend * delta * (1.0 + BodyAudio.fed) * (1.6 if player.seat else 1.0))
	if health < 0.35: # o corpo sabe
		BodyAudio.tension = maxf(BodyAudio.tension, lerpf(0.75, 0.4, health / 0.35))


## Um golpe. `amount` = fracao da vida; `bone` = onde doi, em voce e em todos.
func hurt(amount: float, how: String, bone := "chest", open := false) -> void:
	if dead or amount <= 0.0 or player.flying:
		return
	amount *= player.habit.numb()
	flash = minf(1.0, flash + amount * 3.0 + 0.15)
	_since = 0.0
	if open:
		bleeding = minf(0.012, bleeding + 0.0035)
		Wounds.spray(player.get_parent(), player.global_position + Vector3.UP * 1.1, -player.global_basis.z + Vector3.UP * 0.4, 14)
		Fluid.pour(player.global_position + Vector3.UP * 0.4, "sangue", 0.12)
	player._kick += Vector3(-0.05, randf_range(-0.03, 0.03), randf_range(-0.08, 0.08)) * clampf(amount * 6.0, 0.3, 1.8)
	player.hands.pain = maxf(player.hands.pain, clampf(amount * 5.0, 0.3, 1.0))
	BodyAudio.startle(clampf(0.4 + amount * 2.0, 0.0, 1.0))
	if amount > 0.03 and Events.world is City:
		(Events.world as City).share_yours(bone, clampf(amount * 2.6, 0.15, 1.0))
	_lose(amount, how)


## Sem tranco: afogar, sangrar, passar do ponto.
func _lose(amount: float, how: String) -> void:
	hurting.emit(amount, how)
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		if mortal:
			die(how)
		else:
			health = 0.02


func drain(amount: float, how: String) -> void:
	if dead or player.flying:
		return
	_since = 0.0
	flash = maxf(flash, 0.25)
	_lose(amount, how)


func heal(amount: float) -> void:
	if not dead:
		health = minf(1.0, health + amount)


## Falso se nao havia o que enfaixar.
func bandaged() -> bool:
	if bleeding <= 0.0 and health > 0.95:
		return false
	bleeding = 0.0
	heal(bandage)
	return true


func die(how: String) -> void:
	if dead:
		return
	dead = true
	health = 0.0
	player.locked = true
	player.aiming = false
	player.drop()
	Events.add_fact("você", "morreu", how, player.global_position)
	died.emit(how)


## A aterrissagem: `speed` = velocidade vertical.
func fell(speed: float) -> void:
	if speed > safe_fall:
		hurt((speed - safe_fall) * 0.11, "queda", "shin_l")
