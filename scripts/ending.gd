class_name Ending
extends ColorRect
## O fim de quem joga: escurece, cala, e o jogo recomeca em outra cidade. Pela arma, corta de uma vez; o resto apaga devagar.

@export var fade := 2.6
@export var hold := 2.4 ## segundos de silencio no escuro
var _bus_was := 0.0


func _ready() -> void:
	color = Color(0.02, 0.03, 0.03, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func close(how: String) -> void:
	var master := AudioServer.get_bus_index("Master")
	_bus_was = AudioServer.get_bus_volume_db(master)
	var t := create_tween()
	if how == "arma":
		color.a = 1.0
		t.tween_interval(0.35)
		t.tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(master, v), _bus_was, -60.0, 1.1)
	else:
		t.tween_property(self, "color:a", 1.0, fade)
		t.parallel().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(master, v), _bus_was, -60.0, fade + 0.6)
	t.tween_interval(hold)
	t.tween_callback(_again)


func _again() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), _bus_was)
	BodyAudio.renew()
	Events.next_seed = randi() % 100000
	Events.talking = false
	Events.scribble_amount = 0.55
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(get_tree().current_scene.scene_file_path)
