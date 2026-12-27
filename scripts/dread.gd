class_name Dread
## As cenas que ninguem devia ver: uma parte solta, um corpo. Quem as ve com os proprios olhos nao passa por elas sem reagir (citizen._behold).

static var on := true ## os testes antigos desligam
static var scenes: Array[Dictionary] = [] ## {node, weight, kind}: kind = "parte", "cabeça" ou "corpo"


static func add(node: Node3D, weight: float, kind: String) -> void:
	for s in scenes:
		if is_instance_valid(s.node) and s.node == node:
			s.weight = maxf(float(s.weight), weight)
			return
	scenes.append({"node": node, "weight": weight, "kind": kind})


static func has(node: Node3D) -> bool:
	return scenes.any(func(s: Dictionary) -> bool: return is_instance_valid(s.node) and s.node == node)


## O corpo perdeu uma parte: fica pior de ver.
static func worsen(node: Node3D, by: float) -> void:
	for s in scenes:
		if is_instance_valid(s.node) and s.node == node:
			s.weight = minf(1.6, float(s.weight) + by)


## A pior cena a vista de alguem, ou {}. O que esta guardado na mochila ninguem ve.
static func seen_by(c: Citizen, far := 8.5) -> Dictionary:
	var best := {}
	var top := 0.0
	for i in range(scenes.size() - 1, -1, -1):
		var s := scenes[i]
		if not is_instance_valid(s.node):
			scenes.remove_at(i)
			continue
		var n: Node3D = s.node
		if n == c or not n.is_visible_in_tree():
			continue
		var d := n.global_position.distance_to(c.global_position)
		if d > far:
			continue
		var w := float(s.weight) * (1.0 - 0.6 * d / far)
		if w > top and c._sees(n.global_position):
			top = w
			best = {"node": n, "at": n.global_position, "power": w, "kind": s.kind, "yours": n is Usable and n == c.city.player.held}
	return best
