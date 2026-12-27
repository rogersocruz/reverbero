class_name Tv
extends Usable
## Emite um tema enquanto esta ligada. Quem esta perto cruza o tema com a propria memoria.

const TOPICS: PackedStringArray = ["rain", "sea", "breath"]
const SOUNDS: PackedStringArray = ["tv_rain", "tv_sea", "tv_hum"]
@export var hearing_radius := 16.0
var channel := -1
var broken := false
@onready var _screen: MeshInstance3D = $Screen
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	super()
	_sound.bus = "Things"
	set_channel(-1)


func topic() -> String:
	return "" if channel < 0 or broken else TOPICS[channel]


func use(_player: Node) -> void:
	set_channel(channel + 1 if channel < TOPICS.size() - 1 else -1)
	Events.add_fact("você", "ligou" if channel >= 0 else "desligou", "tv", global_position)


func set_channel(c: int) -> void:
	channel = -1 if broken else c
	(_screen.material_override as ShaderMaterial).set_shader_parameter("channel", channel)
	(_screen.material_override as ShaderMaterial).set_shader_parameter("broken", broken)
	_light.visible = channel >= 0
	if channel >= 0:
		var s: AudioStreamWAV = load("res://assets/audio/ambience/%s.wav" % SOUNDS[channel])
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_sound.stream = s
		_sound.play()
	else:
		_sound.stop()
	Events.emit_stimulus("tv", topic(), global_position, hearing_radius, self)


func hit_by(_item: Usable) -> void:
	if broken:
		return
	broken = true
	set_channel(-1)
	Events.add_fact("você", "quebrou", "tv", global_position)
	Events.emit_stimulus("noise", "break", global_position, 20.0, self)
	BodyAudio.startle(0.6)


func _process(_d: float) -> void:
	if _light.visible:
		_light.light_energy = 0.7 + 0.12 * sin(Time.get_ticks_msec() * 0.004)
