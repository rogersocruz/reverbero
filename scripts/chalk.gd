class_name Chalk
extends Node3D
## Riscos de giz: enquanto o botao esquerdo (ou R) estiver apertado, a ponta segue a mira e deixa um traco na superficie. O que limpa ("cleans") apaga.

const LIMIT := 900 ## pedacos de traco no mundo; os mais velhos somem primeiro
const STEP := 0.02 ## metros entre um pedaco e outro
static var _mat: StandardMaterial3D
var _player: Player
var _item: Usable
var _last := Vector3.INF
var _on: Object
var _sound := 0.0
var _bits: Array[Node3D] = []


static func of(player: Player) -> Chalk:
	var world := player.get_parent()
	var c := world.get_node_or_null("Chalk") as Chalk
	if c == null:
		c = Chalk.new()
		c.name = "Chalk"
		world.add_child(c)
	return c


func start(player: Player, item: Usable) -> void:
	_player = player
	_item = item
	_last = Vector3.INF
	set_process(true)


func _process(delta: float) -> void:
	if _player == null or _player.held != _item or _player.locked or not (_player.using or Input.is_physical_key_pressed(KEY_R)):
		if _last != Vector3.INF:
			Events.add_fact("você", "riscou", "a parede" if _bits.is_empty() or absf(_bits[-1].global_basis.z.y) < 0.7 else "o chão", _last)
		_player = null
		set_process(false)
		return
	var hit := _player.aim(_player.reach)
	# so no que nao anda: gente e coisas de carregar nao se riscam
	if hit.is_empty() or hit.collider is Citizen or (hit.collider is Usable and (hit.collider as Usable).has_tag("portable")):
		_last = Vector3.INF
		return
	var p: Vector3 = hit.position + hit.normal * 0.004
	_player.hands.push(hit.position)
	_sound -= delta
	if _last == Vector3.INF or _on != hit.collider or _last.distance_to(p) > 0.6:
		_last = p
		_on = hit.collider
		return
	if _last.distance_to(p) < STEP:
		return
	if _sound <= 0.0:
		_sound = 0.26
		Sfx.play("chalk", p, -14.0)
	_draw_bit(_last, p, hit.normal, hit.collider)
	_last = p


func _draw_bit(a: Vector3, b: Vector3, normal: Vector3, on: Node) -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color("c2c4bb")
		_mat.roughness = 1.0
	var along := (b - a).normalized()
	var side := normal.cross(along)
	if side.length() < 0.2:
		return
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(a.distance_to(b) + 0.006, 0.013 + randf() * 0.003)
	q.material = _mat
	m.mesh = q
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m) # numa porta, o risco abre junto com ela
	m.global_transform = Transform3D(Basis(along, side.normalized(), normal).orthonormalized(), (a + b) / 2.0)
	_bits.append(m)
	if _bits.size() > LIMIT:
		var old: Variant = _bits.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## Apaga o que estiver perto do ponto e diz quantos pedacos eram.
func wipe(at: Vector3, radius: float) -> int:
	var n := 0
	for i in range(_bits.size() - 1, -1, -1):
		var b: Variant = _bits[i]
		if not is_instance_valid(b):
			_bits.remove_at(i)
		elif (b as Node3D).global_position.distance_to(at) < radius:
			(b as Node).queue_free()
			_bits.remove_at(i)
			n += 1
	return n


## A chuva leva uns pedacos por vez, so do que esta a ceu aberto.
func wash(sky: Weather, amount: int) -> void:
	for k in mini(amount, _bits.size()):
		var i := randi() % _bits.size()
		var b: Variant = _bits[i]
		if is_instance_valid(b):
			if not sky.falls_on((b as Node3D).global_position):
				continue
			(b as Node).queue_free()
		_bits.remove_at(i)
		if _bits.is_empty():
			return


func count() -> int:
	return _bits.size()
