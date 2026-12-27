class_name Tidy
extends Node
## A cidade nao fica suja. Quem esta calmo e ve sangue no chao ajoelha e esfrega ate sair. E o corpo, a parte solta, somem quando
## ninguem os olha: no lugar do corpo fica a roupa, dobrada, e em cima dela o que estava cravado nele, limpo. Ninguem comenta.

static var on := true ## os testes antigos desligam
@export var near := 16.0 ## m: de quao longe alguem vem limpar
@export var dries := 14.0 ## s: antes disto ninguem encosta
@export var body_wait := 75.0 ## s ate um corpo poder sumir
@export var part_wait := 50.0
@export var unseen := 9.0 ## s seguidos sem voce olhar
@export var apart := 7.0 ## m entre voce e o que some
var city: City
var _wait := 0.0
var _age := {} ## id -> segundos desde que esta ali
var _alone := {} ## id -> segundos sem ser visto
const EVERY := 0.5


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not on or city.mourning:
		return
	_wait = EVERY
	_send_someone()
	_clear_away()


func _send_someone() -> void:
	var f := Fluid.dirty(city.player.global_position, 26.0, dries)
	if f == null:
		return
	var best: Citizen = null
	var top := near
	for c in city.citizens:
		if c.visible and c.free_to_clean() and absf(c.global_position.y - f.global_position.y) < 0.6:
			var d := c.global_position.distance_to(f.global_position) * (1.6 - float(c.traits.order))
			if d < top:
				top = d
				best = c
	if best:
		best.clean(f)


func _clear_away() -> void:
	for i in range(Dread.scenes.size() - 1, -1, -1):
		var s := Dread.scenes[i]
		if not is_instance_valid(s.node):
			continue
		var n: Node3D = s.node
		if n is Usable and ((n as Usable).carried or not n.is_visible_in_tree()): # na sua mao, ou guardado
			_age.erase(n.get_instance_id())
			continue
		var id := n.get_instance_id()
		_age[id] = float(_age.get(id, 0.0)) + EVERY
		_alone[id] = 0.0 if _watched(n) else float(_alone.get(id, 0.0)) + EVERY
		if _age[id] > (body_wait if n is Citizen else part_wait) and _alone[id] > unseen:
			_age.erase(id)
			_alone.erase(id)
			Dread.scenes.remove_at(i)
			take(n)


## Voce esta vendo isto?
func _watched(n: Node3D) -> bool:
	var cam := city.player.cam
	var at := n.global_position + Vector3.UP * 0.2
	var d := cam.global_position.distance_to(at)
	if d < apart:
		return true
	if d > 48.0 or not n.is_visible_in_tree() or not cam.is_position_in_frustum(at):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, at, Usable.WALL)
	return city.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func take(n: Node3D) -> void:
	var at := n.global_position
	if not n is Citizen:
		n.queue_free()
		return
	var who := n as Citizen
	var pile: Array[Usable] = []
	for u: Node in who.find_children("*", "Usable", true, false): # o que ficou cravado
		pile.append(u)
	who.set_meta("gone", true)
	who.set_meta("away", true)
	who.show_up(false)
	Fluid.erase_near(at, 0.8)
	if not n.is_inside_tree() or Water.at(at):
		return
	var cloth := CityKit.thing("folded_cloth")
	city.add_child(cloth, true)
	city._things.append(cloth)
	cloth.rootless = true
	cloth.parent_home = city
	cloth.rest_at(at, who.rotation.y)
	for u in pile:
		u.reparent(city)
		u.carried = false
		u.rest_at(cloth.global_position + Vector3.UP * cloth.extent().size.y, who.rotation.y + 0.4)
