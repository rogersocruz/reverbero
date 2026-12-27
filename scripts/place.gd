class_name Place
extends Node3D
## Um lugar fora da cidade. Gerado por tools/build_places.gd; a cidade (city.gd) entra e sai dele.
## Guarda o clima, a musica e por onde as pessoas andam. Tudo em coordenadas locais.

@export var spawn := Vector3(0, 0, 0)
@export var spawn_yaw := 0.0 ## graus; 0 olha para -Z
@export var spawns := {} ## entradas alternativas: nome -> [posicao, graus]
@export_group("Clima")
@export var air := Color("546b69") ## cor da neblina e do fundo
@export var fog_begin := 3.0
@export var fog_end := 60.0
@export var puffs := false ## farrapos de nevoa
@export var ambient := Color("8ba0a3")
@export var ambient_energy := 0.4
@export var outdoor := false
@export_group("Vida")
@export var music := {} ## camada -> 0..1, como em music.gd
@export var people := 0
@export var points := PackedVector3Array() ## por onde se anda; as ligacoes sao descobertas sozinhas
@export var links: Array[Vector2i] = [] ## ligacoes forcadas entre pontos, para escadas
@export var seats: Array[Vector4] = [] ## x, y, z, graus
@export var still: Array[Vector4] = [] ## gente sentada que nao se levanta
@export_group("Infinito")
@export var loop_at := 0.0 ## ao passar deste z (negativo), volta `loop_length` metros sem se notar
@export var loop_length := 0.0

var reachable := PackedVector3Array() ## pontos ligados a entrada, no mundo
var _astar := AStar3D.new()
var _goals: Array[Dictionary] = []


## Liga os pontos que se enxergam. Chamar com a fisica ja pronta.
func prepare(people: Array[RID]) -> void:
	var space := get_world_3d().direct_space_state
	for i in points.size():
		_astar.add_point(i, to_global(points[i]))
	for i in points.size():
		for j in range(i + 1, points.size()):
			var a := to_global(points[i])
			var b := to_global(points[j])
			if absf(a.y - b.y) > 0.1 or a.distance_to(b) > 16.0:
				continue
			var side := (b - a).normalized().cross(Vector3.UP) * 0.26
			var free := true
			for s: Vector3 in [side + Vector3.UP * 0.35, Vector3.UP * 0.35, Vector3.UP * 1.45, -side + Vector3.UP * 0.35]:
				var q := PhysicsRayQueryParameters3D.create(a + s, b + s, 1)
				q.exclude = people
				free = free and space.intersect_ray(q).is_empty()
			if free:
				_astar.connect_points(i, j)
	for l in links:
		_astar.connect_points(l.x, l.y)
	# so vale o que se alcanca a partir da entrada; canto fechado fica vazio
	var root := _astar.get_closest_point(to_global(spawn)) if points.size() > 0 else -1
	for i in points.size():
		if i == root or not _astar.get_point_path(root, i).is_empty():
			reachable.append(to_global(points[i]))
			_goals.append({"pos": to_global(points[i])})
		else:
			_astar.set_point_disabled(i)
	for s in seats:
		_goals.append({"pos": to_global(Vector3(s.x, s.y, s.z)), "yaw": rotation.y + deg_to_rad(s.w), "by": null})


func random_goal(rng: RandomNumberGenerator, from: Vector3) -> Dictionary:
	return _goals[rng.randi() % _goals.size()] if not _goals.is_empty() else {"pos": from}


func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _astar.get_point_count() == 0:
		return out
	var path := _astar.get_point_path(_astar.get_closest_point(from), _astar.get_closest_point(to))
	if path.is_empty():
		return out
	out.assign(path)
	out.append(to)
	return out


## A chuva anda com quem anda.
func follow(p: Vector3) -> void:
	var rain := get_node_or_null("Rain") as Node3D
	if rain:
		rain.global_position = Vector3(p.x, 8.0, p.z)


## Corredor sem fim: os modulos sao iguais, entao recuar um numero inteiro deles nao aparece.
func wrap_player(p: Player) -> void:
	if loop_length > 0.0 and to_local(p.global_position).z < loop_at:
		p.global_position.z += loop_length
