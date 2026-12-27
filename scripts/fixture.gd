class_name Fixture
extends Usable
## O que se usa sem carregar: portas, gavetas, geladeiras, interruptores, torneiras, radios.
## O que acontece vem das etiquetas: opens, door, water, switch, plays. Nenhuma tem tranca.

@export var turn := 0.0 ## graus que gira ao abrir, no eixo vertical
@export var slide := Vector3.ZERO ## metros que corre ao abrir
@export var seconds := 0.7
@export var linked: Array[NodePath] = [] ## luzes do interruptor
@export var song := "" ## faixa de assets/audio/music/, para o que toca
@export var on := false
var _amount := 0.0
var _side := 1.0
var _shut: Transform3D
var _sound: AudioStreamPlayer3D
var _busy := 0.0


func _ready() -> void:
	super()
	_shut = transform
	if has_tag("opens") and on:
		_amount = 1.0
		_physics_process(0.0)
	if has_tag("plays"):
		_sound = AudioStreamPlayer3D.new()
		_sound.bus = "Things"
		_sound.unit_size = 1.6
		_sound.max_distance = 16.0
		_sound.volume_db = -8.0
		var s := load("res://assets/audio/music/%s.ogg" % song).duplicate() as AudioStreamOggVorbis
		s.loop = true
		_sound.stream = s
		add_child(_sound)
		if on:
			_sound.play(randf() * 20.0)
	elif has_tag("water"):
		_sound = AudioStreamPlayer3D.new()
		_sound.bus = "Things"
		_sound.unit_size = 1.5
		_sound.max_distance = 14.0
		var w := load("res://assets/audio/things/water_0.wav").duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = int(w.get_length() * w.mix_rate)
		_sound.stream = w
		add_child(_sound)
		_stream().visible = false


func _stream() -> Node3D:
	return get_node_or_null("Stream") as Node3D


func use(player: Node) -> void:
	var p := player as Player
	if has_tag("opens"):
		_side = 1.0
		if has_tag("door"):
			# abre para longe de quem abre
			_side = 1.0 if (global_transform.affine_inverse() * p.global_position).z > 0.0 else -1.0
		set_open(not on)
	elif has_tag("switch"):
		on = not on
		for l in linked:
			(get_node(l) as Light3D).visible = on
		Sfx.play("click", global_position, -6.0)
	elif has_tag("plays"):
		on = not on
		Sfx.play("click", global_position, -6.0)
		if on:
			_sound.play()
		else:
			_sound.stop()
		Events.add_fact("você", "ligou" if on else "desligou", item_name, global_position)
	elif has_tag("water"):
		_pour(p)


func set_open(open: bool) -> void:
	if open == on:
		return
	on = open
	if has_tag("door"):
		Sfx.play("door_open" if on else "door_close", global_position + Vector3.UP, -7.0)
		Events.emit_stimulus("door", item_name, global_position, 8.0, self)
	else:
		Sfx.play("drawer", global_position, -9.0)
	collision_layer = 2 # em movimento nao empurra ninguem
	set_physics_process(true)


## Morador passando: abre, e a porta se fecha sozinha depois.
func let_through(c: Node3D) -> void:
	if not on:
		_side = 1.0 if (_shut_global().affine_inverse() * c.global_position).z > 0.0 else -1.0
		set_open(true)
	_busy = 2.6
	set_physics_process(true)


func _shut_global() -> Transform3D:
	return (get_parent() as Node3D).global_transform * _shut


func _pour(p: Player) -> void:
	_sound.play()
	_stream().visible = true
	if p.held and p.held.has_tag("holds_liquid"):
		p.held.fill(true)
		Events.add_fact("você", "encheu", p.held.item_name, global_position)
		Sfx.play("pour", global_position, -8.0)
	elif p.held:
		# a agua leva o que estiver na lamina
		p.hands.stain(0.0)
	await get_tree().create_timer(1.6).timeout
	_sound.stop()
	_stream().visible = false


func _physics_process(delta: float) -> void:
	if not has_tag("opens"):
		super(delta)
		return
	if _busy > 0.0:
		_busy -= delta
		if _busy <= 0.0:
			set_open(false)
	_amount = move_toward(_amount, float(on), delta / seconds)
	var k := smoothstep(0.0, 1.0, _amount)
	transform = _shut * Transform3D(Basis(Vector3.UP, deg_to_rad(turn) * _side * k), slide * k)
	if is_equal_approx(_amount, float(on)):
		collision_layer = 1 if not (has_tag("door") and _busy > 0.0) else 2
		if _busy <= 0.0:
			set_physics_process(false)


func hit_by(_item: Usable) -> void:
	Events.emit_stimulus("noise", item_name, global_position, 12.0, self)
