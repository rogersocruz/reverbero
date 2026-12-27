class_name Murmur
extends AudioStreamPlayer3D
## A voz de um morador: um murmurio por silaba do que ele diz, sem palavra nenhuma. O que se entende e a legenda;
## daqui vem o tom, o ritmo e a boca. Silabas em assets/audio/voice/, por tools/make_voices.py.

const DIR := "res://assets/audio/voice/"
static var _banks := {}
var voice := 1.0 ## tom desta pessoa
var woman := false
var face: Face
var _left: Array[Dictionary] = [] ## silabas por dizer
var _wait := 0.0


func _ready() -> void:
	bus = "People"
	unit_size = 2.6
	max_distance = 18.0
	max_polyphony = 3
	volume_db = -3.0


static func bank(kind: String) -> Array:
	if not _banks.has(kind):
		var out := []
		while ResourceLoader.exists(DIR + "%s_%d.wav" % [kind, out.size()]):
			out.append(load(DIR + "%s_%d.wav" % [kind, out.size()]))
		_banks[kind] = out
	return _banks[kind]


## Quebra a frase em silabas: uma por grupo de vogais. Virgula e ponto viram pausa; pergunta sobe no fim.
static func syllables(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inside := false
	for ch in line.to_lower():
		var vowel := "aeiouáàâãéêíóôõúü".contains(ch)
		if vowel and not inside:
			out.append({"round": 1.0 if "oôõóuú".contains(ch) else 0.0, "open": 1.0 if "aáàâã".contains(ch) else 0.6, "pause": 0.0, "lift": 0.0})
		inside = vowel
		if out.size() > 0 and ".,?!".contains(ch):
			out[-1].pause = 0.16 if ch == "," else 0.34
			out[-1].lift = 0.22 if ch == "?" else -0.12
	return out


## `mood` muda o jeito: com medo sai mais agudo e corrido; no luto, baixo e lento.
func say(line: String, pitch := 1.0, pace := 1.0) -> void:
	_left = syllables(line)
	for s in _left:
		s["pitch"] = pitch
		s["pace"] = pace
	_wait = 0.0


func hush() -> void:
	_left.clear()
	stop()


func speaking() -> bool:
	return not _left.is_empty()


func _process(delta: float) -> void:
	if _left.is_empty():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var s: Dictionary = _left.pop_front()
	var b := bank("f" if woman else "m")
	if not b.is_empty():
		stream = b[randi() % b.size()]
		pitch_scale = clampf(voice * float(s.pitch) * (1.0 + float(s.lift)) * randf_range(0.95, 1.07), 0.5, 2.2)
		play()
	if face:
		face.syllable(float(s.open) * randf_range(0.7, 1.0), s.round)
	_wait = randf_range(0.13, 0.19) * float(s.pace) + float(s.pause)
