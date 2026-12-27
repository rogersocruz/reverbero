class_name MusicBox
extends AudioStreamPlayer3D
## O som de quem tem a etiqueta "plays_music". Continua tocando na mao, no chao ou abafado dentro da mochila; quem esta perto se acalma.

@export var turns := 62.0 ## segundos de uma corda
@export var calm_radius := 7.0
var on := false
var _left := 0.0
var _at := 0.0
var _beat := 0.0


func _ready() -> void:
	bus = "Things"
	unit_size = 2.2
	max_distance = 20.0
	var s := (load("res://assets/audio/things/music_box_0.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	stream = s


func toggle() -> void:
	on = not on
	_left = turns
	if not on:
		_at = 0.0
		stop()


func _process(delta: float) -> void:
	if not on:
		return
	# trocar de pai (mao, chao, bolso) para o som: retoma de onde estava
	if not playing:
		play(_at)
	_at = fmod(_at + delta * pitch_scale, stream.get_length())
	_left -= delta
	# a corda acaba devagar
	pitch_scale = clampf(0.72 + _left * 0.05, 0.72, 1.0)
	volume_db = -20.0 if get_parent().get_parent() is Pouch else -5.0
	if _left <= 0.0:
		toggle()
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat = 2.0
		Events.emit_stimulus("music", (get_parent() as Usable).item_name, global_position, calm_radius, get_parent())
