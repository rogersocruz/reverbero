class_name Sfx
## Sons curtos no mundo: Sfx.play("door", ponto). Arquivos em assets/audio/things/, por tools/make_sfx.py;
## `nome_0`, `nome_1`... sao variacoes. Cada som vai para um canal que o menu regula.

const DIR := "res://assets/audio/things/"
static var _banks := {}


static func bank(id: String) -> Array:
	if not _banks.has(id):
		var out := []
		while ResourceLoader.exists(DIR + "%s_%d.wav" % [id, out.size()]):
			out.append(load(DIR + "%s_%d.wav" % [id, out.size()]))
		_banks[id] = out
	return _banks[id]


static func play(id: String, at: Vector3, volume := 0.0, bus := "Things", pitch := 1.0) -> void:
	var b := bank(id)
	if not b.is_empty():
		play_stream(b[randi() % b.size()], at, volume, bus, pitch)


static func play_stream(s: AudioStream, at: Vector3, volume := 0.0, bus := "Things", pitch := 1.0) -> void:
	var world := Events.world
	if world == null or not world.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = bus
	p.volume_db = volume
	p.unit_size = 3.0
	p.max_distance = 32.0
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	world.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
