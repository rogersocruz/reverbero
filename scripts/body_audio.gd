extends Node
## Autoload. Sons do corpo (gravacoes reais, ver docs/creditos.md). Tres controles:
##   tension      0..1  volume e frequencia
##   air          1..0  folego: correr e prender a respiracao gastam; quanto menos, mais ofegante
##   habituation  0..1  sobe quando nada acontece; o cerebro para de ouvir o proprio corpo
## Para trocar as gravacoes, substitua os .wav em assets/audio/body/ mantendo os nomes.

const DIR := "res://assets/audio/body/"
@export var rest_tension := 0.18
@export var tension_decay := 0.035
@export var habituation_seconds := 45.0
@export var hold_seconds := 14.0 ## quanto dura o folego preso
@export var run_seconds := 13.0 ## quanto dura o folego correndo
@export var rest_seconds := 11.0 ## para recuperar tudo parado; andando demora o dobro

var tension := 0.18
var habituation := 0.0
var holding := false
var running := false
var moving := false
var chest := 0.5 ## 0..1, pulmao cheio: move a camera e o peito
var endless_air := false
var air := 1.0
@export var fed_seconds := 260.0 ## quanto dura o sustento cheio
@export var fed_strength := 0.6 ## bem alimentado: o folego rende e volta mais
var lungs := 1.0 ## multiplica o folego: o que se fuma e se cheira (habit.gd) mexe aqui
var swimming := false ## nadando nao se recupera o ar
var fed := 0.0 ## 0..1, sustento do que se comeu
var _breath := AudioStreamPlayer.new()
var _heart := AudioStreamPlayer.new()
var _misc := AudioStreamPlayer.new()
var _step := AudioStreamPlayer.new()
var _inhale: Array[Array] = [] ## calmo, ofegante, exausto
var _exhale: Array[Array] = []
var _steps: Array[AudioStream] = []
var _run_steps: Array[AudioStream] = []
var _swallow: Array[AudioStream] = []
var _was_holding := false
var _next_breath := 1.0
var _breath_seconds := 1.5
var _next_heart := 0.5
var _next_swallow := 14.0
var _is_in := false
var _last := {}


func _ready() -> void:
	SoundMix.setup()
	for p: Array in [[_breath, "Breath"], [_heart, "Heart"], [_misc, "Breath"], [_step, "Steps"]]:
		(p[0] as AudioStreamPlayer).bus = p[1]
		add_child(p[0])
	_inhale = [_bank("inhale_%d.wav"), _bank("pant_in_%d.wav"), _bank("gasp_in_%d.wav")]
	_exhale = [_bank("exhale_%d.wav"), _bank("pant_out_%d.wav"), _bank("gasp_out_%d.wav")]
	_steps = _bank("step_%d.wav")
	_run_steps = _bank("run_step_%d.wav")
	_swallow = _bank("swallow_%d.wav")
	_heart.stream = load(DIR + "heart.wav")


func _bank(pattern: String) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	while ResourceLoader.exists(DIR + pattern % out.size()):
		out.append(load(DIR + pattern % out.size()))
	return out


## Aumento brusco de tensao zera a habituacao.
func startle(to: float) -> void:
	if to > tension + 0.12:
		habituation = 0.0
	tension = clampf(maxf(tension, to), 0.0, 1.0)


func feed(amount: float) -> void:
	fed = minf(1.0, fed + amount)


## Corpo novo, quando o jogo recomeca.
func renew() -> void:
	tension = rest_tension
	habituation = 0.0
	air = 1.0
	fed = 0.0
	lungs = 1.0
	holding = false
	running = false
	swimming = false


## 0 descansado, 1 sem folego nenhum.
func effort() -> float:
	return smoothstep(0.05, 0.95, 1.0 - air)


## 0 calmo, 1 ofegante, 2 exausto
func breath_level() -> int:
	var e := maxf(effort(), tension * 0.6)
	return 0 if e < 0.3 else (1 if e < 0.78 else 2)


func loudness() -> float:
	return clampf(effort() * 0.8 + lerpf(0.55, 0.1, habituation) + tension * 0.75, 0.05, 1.0)


func _process(delta: float) -> void:
	tension = move_toward(tension, rest_tension, tension_decay * delta)
	if tension < 0.35:
		habituation = minf(1.0, habituation + delta / habituation_seconds)
	else:
		habituation = maxf(0.0, habituation - delta * 0.5)
	fed = maxf(0.0, fed - delta / fed_seconds)
	if holding:
		air = 1.0 if endless_air else maxf(0.0, air - delta / hold_seconds)
		startle(0.25 + 0.6 * (1.0 - air))
		if air <= 0.0:
			holding = false
	elif running:
		air = 1.0 if endless_air else maxf(0.0, air - delta / (run_seconds * lungs * (1.0 + fed_strength * fed)))
	elif not swimming:
		air = minf(1.0, air + delta * lungs * (1.0 + fed_strength * fed) / (rest_seconds * (2.0 if moving else 1.0)))
	if _was_holding and not holding:
		# soltou: o ar entra de uma vez
		_is_in = false
		_next_breath = 0.0
	_was_holding = holding
	if holding:
		_breath.stop()
		chest = move_toward(chest, 0.85, delta)
	_next_breath -= delta
	if _next_breath <= 0.0 and not holding:
		_is_in = not _is_in
		var level := breath_level()
		_play(_breath, _inhale[level] if _is_in else _exhale[level], loudness(), 1.0 + tension * 0.08)
		var pause := lerpf(2.1, 0.75, tension) * (1.0 if _is_in else 1.35)
		pause = lerpf(pause, 0.42, effort()) * randf_range(0.92, 1.1)
		# nunca corta uma gravacao no meio
		_next_breath = maxf(pause, _breath.stream.get_length() / _breath.pitch_scale * 0.92)
		_breath_seconds = _next_breath
	if not holding:
		chest = move_toward(chest, 1.0 if _is_in else 0.0, delta / maxf(_breath_seconds * 0.85, 0.1))
	_next_heart -= delta
	if _next_heart <= 0.0:
		_next_heart = lerpf(1.0, 0.45, maxf(tension, effort() * 0.9))
		var v := clampf(maxf((tension - 0.3) * 1.3, (effort() - 0.45) * 0.9), 0.0, 0.9)
		if v > 0.02:
			_heart.volume_db = linear_to_db(v)
			_heart.play()
	_next_swallow -= delta
	if _next_swallow <= 0.0:
		_next_swallow = randf_range(14.0, 38.0) * lerpf(1.0, 0.5, tension)
		# ofegante ninguem engole
		if breath_level() == 0:
			_play(_misc, _swallow, loudness() * 0.6, 1.0)


func step(run: bool, strength: float) -> void:
	_play(_step, _run_steps if run else _steps, 0.3 * strength, 1.0)


func _play(p: AudioStreamPlayer, bank: Array[AudioStream], vol: float, pitch: float) -> void:
	if bank.is_empty():
		return
	var i := randi() % bank.size()
	if bank.size() > 1 and i == _last.get(p, -1):
		i = (i + 1) % bank.size()
	_last[p] = i
	p.stream = bank[i]
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.volume_db = linear_to_db(vol)
	p.play()
