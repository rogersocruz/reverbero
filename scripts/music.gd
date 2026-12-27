class_name Music
extends Node
## Trilha por SITUACAO: todas as faixas tocam sincronizadas (mesma duracao, mesmo compasso)
## e aqui so se decide o volume de cada uma. Faixas de tools/make_music.py; mapa em music_session/LEIAME.md.

const DIR := "res://assets/audio/music/"
const LAYERS: PackedStringArray = [
	"base", "home", "tv", "mirror", "street", "plaza", "silent", "edge", "run", "tension",
	"ritual", "grief_base", "grief_home", "grief_street",
]
## Escolhas do menu: tocam sempre, sem olhar a situacao.
const MOODS := {
	"Casa": {"base": 1.0, "home": 1.0}, "Televisão": {"base": 1.0, "tv": 1.0}, "Espelho": {"mirror": 1.0},
	"Rua": {"base": 1.0, "street": 1.0}, "Praça": {"base": 1.0, "plaza": 1.0}, "Silencioso": {"silent": 1.0},
	"Borda": {"base": 0.5, "edge": 1.0}, "Corrida": {"base": 1.0, "run": 1.0}, "Tensão": {"base": 0.6, "tension": 1.0},
	"Acusação": {"ritual": 1.0}, "Luto": {"grief_base": 1.0, "grief_street": 1.0},
}
@export var volume := 0.8
@export var fade_seconds := 5.0 ## troca de lugar ou de humor
@export var quick_seconds := 1.6 ## correr, espelho e acusacao respondem mais rapido
@export var cut_seconds := 0.35 ## quando a cidade para
@export var tension_floor := 0.3 ## abaixo disso a camada de tensao fica muda
@export var mirror_reach := 1.9 ## metros ate o espelho para o canone tomar a casa
var city: City
var choice := "" ## "" = automatica, conforme a situacao
var levels := {} ## camada -> 0..1
var _sync := AudioStreamSynchronized.new()
var _player := AudioStreamPlayer.new()
var _want := {}
var _mirror: Node3D
var _tv: Tv


func _ready() -> void:
	_mirror = city.find_child("Mirror")
	_tv = city.find_child("Tv", true, false)
	_sync.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var s: AudioStreamOggVorbis = load(DIR + LAYERS[i] + ".ogg")
		s.loop = true
		_sync.set_sync_stream(i, s)
		_sync.set_sync_stream_volume(i, -80.0)
		levels[LAYERS[i]] = 0.0
	_player.stream = _sync
	_player.bus = "Music"
	add_child(_player)
	_player.play()


## Quanto cada camada deveria soar agora. O que nao aparece aqui fica mudo.
func situation() -> Dictionary:
	# a cidade parou: silencio total, e depois so as duas notas da acusacao
	if city.mourning:
		return {"ritual": 1.0} if city.accusing else {}
	var p := city.player.global_position
	if choice != "":
		return MOODS[choice]
	var out := {}
	if city.place:
		out = {"grief_base": 1.0, "grief_street": 0.6} if city.grieving else city.place.music.duplicate()
	elif city.is_inside_home(p):
		var mirror := smoothstep(mirror_reach, mirror_reach * 0.6, p.distance_to(Vector3(_mirror.global_position.x, p.y, _mirror.global_position.z)))
		var tv := 1.0 if _tv.topic() != "" else 0.0
		var rest := 1.0 - mirror
		out["mirror"] = mirror
		if city.grieving:
			out["grief_base"] = rest
			out["grief_home"] = rest
		else:
			out["tv"] = rest * tv
			out["home"] = rest * (1.0 - tv)
			out["base"] = rest * lerpf(0.7, 0.25, tv)
	else:
		# ao longo da rua os lugares se misturam aos poucos
		var plaza := smoothstep(-15.0, -25.0, p.x)
		var town := smoothstep(76.0, 90.0, p.x)
		var edge := smoothstep(54.0, 65.0, p.x) * (1.0 - town)
		var silent := smoothstep(23.0, 32.0, p.x) * (1.0 - edge) * (1.0 - town)
		var street := 1.0 - plaza - silent - edge
		out["edge"] = edge
		out["silent"] = silent
		if city.grieving:
			out["grief_base"] = 1.0 - edge
			out["grief_street"] = street + plaza
		else:
			out["street"] = street
			out["plaza"] = plaza
			out["base"] = street * 0.8 + plaza * 0.5 + silent * 0.3
	# o corpo por cima de tudo
	out["run"] = smoothstep(0.25, 0.85, BodyAudio.effort()) if BodyAudio.running or BodyAudio.effort() > 0.5 else 0.0
	out["tension"] = clampf((BodyAudio.tension - tension_floor) / (1.0 - tension_floor), 0.0, 1.0)
	return out


func _process(delta: float) -> void:
	_player.volume_db = linear_to_db(maxf(volume, 0.0001))
	_want = situation()
	for i in LAYERS.size():
		var l := LAYERS[i]
		var seconds := quick_seconds if l in ["run", "mirror", "ritual", "tension"] else fade_seconds
		if city.mourning and l != "ritual":
			seconds = cut_seconds
		levels[l] = move_toward(levels[l], _want.get(l, 0.0), delta / seconds)
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(levels[l], 0.0001)))
