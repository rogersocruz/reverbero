class_name Habit
extends Node
## O que se toma e o que isso cobra. Cada substancia tem o quanto ha no corpo agora (`level`), o quanto o corpo ja se acostumou e pede (`need`),
## e a falta: so aparece em quem ja depende, quando o efeito passa. Quanto mais se toma, menos faz e mais falta.
## As etiquetas dos objetos (smokes, snorts, alcohol) chamam `take()`; os efeitos saem daqui para o andar, as maos, o folego e a tela.

## fade: segundos ate metade sair do corpo. hook: quanto uma dose prende. quit: segundos sem tomar ate esquecer. limit: dai para cima o corpo nao aguenta.
const KINDS := {
	"cigarro": {"fade": 55.0, "hook": 0.09, "quit": 900.0, "limit": 3.0, "harm": 0.004},
	"álcool": {"fade": 95.0, "hook": 0.07, "quit": 1100.0, "limit": 1.7, "harm": 0.012},
	"cocaína": {"fade": 38.0, "hook": 0.19, "quit": 1500.0, "limit": 1.45, "harm": 0.035},
}

var level := {}
var need := {}
var player: Player
var _time := 0.0
var _said := 30.0
var _pang := 0.0


func _ready() -> void:
	player = get_parent()
	for k: String in KINDS:
		level[k] = 0.0
		need[k] = 0.0


func take(kind: String, dose: float, hooks := 1.0, shared := true) -> void:
	var before := lack(kind)
	# o corpo acostumado sente menos
	level[kind] = float(level[kind]) + dose * (1.0 - 0.55 * float(need[kind]))
	need[kind] = minf(1.0, float(need[kind]) + float(KINDS[kind].hook) * hooks * (1.0 - 0.6 * float(need[kind])))
	if before > 0.25: # o alivio
		BodyAudio.tension = maxf(0.0, BodyAudio.tension - 0.45)
	if kind == "cigarro":
		BodyAudio.tension = maxf(0.0, BodyAudio.tension - 0.2)
	elif kind == "cocaína":
		BodyAudio.startle(0.6)
		BodyAudio.air = 1.0
	if shared and Events.world is City:
		(Events.world as City).share_mood(kind)


## A falta de uma delas, 0..1.
func lack(kind: String) -> float:
	return smoothstep(0.12, 0.6, float(need[kind])) * smoothstep(0.3, 0.02, float(level[kind]))


## A pior falta de agora: [nome, 0..1].
func worst() -> Array:
	var out := ["", 0.0]
	for k: String in KINDS:
		var l := lack(k)
		if l > float(out[1]):
			out = [k, l]
	return out


func drunk() -> float:
	return smoothstep(0.15, 1.3, float(level["álcool"]))


func rush() -> float:
	return smoothstep(0.05, 0.9, float(level["cocaína"]))


## Multiplica a velocidade.
func pace() -> float:
	return 1.0 + 0.3 * rush() - 0.14 * drunk() - 0.16 * float(worst()[1])


## Quanto da dor passa.
func numb() -> float:
	return 1.0 - 0.4 * drunk() - 0.25 * rush()


## Tremor das maos, 0..1.
func tremble() -> float:
	return clampf(float(worst()[1]) * 0.9 + 0.35 * rush() + 0.2 * drunk(), 0.0, 1.0)


## O corpo bebado pende para um lado: metros por segundo, no eixo x do jogador.
func stagger() -> float:
	return drunk() * (sin(_time * 0.83) * 0.55 + sin(_time * 1.71 + 1.0) * 0.3)


## Balanco da cabeca: [inclinacao, giro, tombo] em radianos.
func swim() -> Vector3:
	var d := drunk()
	return Vector3(sin(_time * 0.9) * 0.022, sin(_time * 0.61 + 2.0) * 0.03, sin(_time * 0.73) * 0.055) * d


func reset() -> void:
	for k: String in KINDS:
		level[k] = 0.0
		need[k] = 0.0


func _process(delta: float) -> void:
	_time += delta
	var over := 0.0
	for k: String in KINDS:
		var d: Dictionary = KINDS[k]
		level[k] = float(level[k]) * pow(0.5, delta / float(d.fade))
		if float(level[k]) < 0.1: # so esquece quem fica sem
			need[k] = maxf(0.0, float(need[k]) - delta / float(d.quit))
		var extra := float(level[k]) - float(d.limit)
		if extra > 0.0:
			over = maxf(over, extra)
			player.vitals.drain(float(d.harm) * (1.0 + extra * 2.0) * delta, k)
	var short: Array = worst()
	var miss: float = short[1]
	var floor_ := maxf(0.62 * rush(), 0.5 * miss)
	BodyAudio.tension = maxf(BodyAudio.tension, floor_)
	# o cigarro cobra no folego; a cocaina o empresta
	BodyAudio.lungs = 1.0 - 0.35 * smoothstep(0.1, 1.0, float(need["cigarro"])) - 0.2 * miss + 0.9 * rush()
	if miss > 0.45:
		_pang -= delta
		if _pang <= 0.0: # a falta vem em ondas
			_pang = randf_range(9.0, 20.0)
			BodyAudio.startle(0.45 + 0.3 * miss)
			player._kick += Vector3(0.012, randf_range(-0.015, 0.015), 0.0)
		_said -= delta
		if _said <= 0.0 and Events.world is City:
			_said = randf_range(35.0, 60.0)
			(Events.world as City).share_mood("falta")
