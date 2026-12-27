class_name SoundMix
## Canais de som e os volumes escolhidos no menu, guardados em user://som.cfg.

const FILE := "user://som.cfg"
## canal -> nome no menu
const CHANNELS := {"Master": "Geral", "Music": "Música", "Breath": "Respiração", "Heart": "Batimentos", "Steps": "Seus passos", "People": "Moradores", "Ambience": "Rua e vento", "Things": "Objetos e portas"}


static func setup() -> void:
	for id: String in CHANNELS:
		if AudioServer.get_bus_index(id) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, id)
	var f := ConfigFile.new()
	if f.load(FILE) == OK:
		for id: String in CHANNELS:
			_apply(id, clampf(f.get_value("volumes", id, 1.0), 0.0, 1.5))


static func _apply(id: String, v: float) -> void:
	var b := AudioServer.get_bus_index(id)
	AudioServer.set_bus_volume_db(b, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(b, v < 0.005)


static func volume(id: String) -> float:
	var b := AudioServer.get_bus_index(id)
	return 0.0 if AudioServer.is_bus_mute(b) else db_to_linear(AudioServer.get_bus_volume_db(b))


static func set_volume(id: String, v: float) -> void:
	_apply(id, v)
	var f := ConfigFile.new()
	for c: String in CHANNELS:
		f.set_value("volumes", c, volume(c))
	f.save(FILE)
