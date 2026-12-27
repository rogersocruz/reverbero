extends Node3D
## Espalha os objetos de scripts/things.gd pela cidade -> scenes/things.tscn, que world.tscn so inclui. Nao mexe no resto do mundo.
## godot --path . res://tools/build_things.tscn     Cada objeto cai do ponto pedido ate a superficie que houver embaixo.

const HOUSE := "Street/House%d"
## [objeto, onde (nome do no pai, ou "" = mundo), ponto (altura de onde cai), giro, parado (fica no ponto: prateleira de vidro nao tem colisao)]
const PLACES := [
	# a sua casa: um pouco de cada coisa, a mao
	["sandwich", "", Vector3(2.92, 1.3, 2.98), 0.3], ["milk_bottle", "", Vector3(4.03, 1.3, 2.66), 0.0], ["banana", "", Vector3(2.72, 1.3, 3.0), 0.8],
	["binoculars", "", Vector3(6.4, 0.9, 3.45), 0.4], ["music_box", "", Vector3(6.9, 0.9, 3.7), -0.3], ["bandage", "", Vector3(6.42, 0.9, 3.75), 0.2],
	["whistle", "", Vector3(6.85, 0.9, 3.45), 0.6], ["chalk", "", Vector3(6.62, 0.9, 3.2), 0.5], ["candle", "", Vector3(0.62, 1.2, 0.2), 0.0], ["soap", "", Vector3(1.08, 1.2, 0.2), 0.3],
	["newspaper", "", Vector3(3.7, 1.3, 2.62), 0.2], ["revolver", "", Vector3(6.85, 0.9, 3.1), 0.9], ["cartridges", "", Vector3(6.45, 0.9, 2.95), 0.3], ["newspaper", "", Vector3(-9.3, 0.9, 16.2), 0.4],
	["cigarettes", "", Vector3(3.12, 1.3, 2.64), 0.5], ["lighter", "", Vector3(3.22, 1.3, 2.72), 0.7], ["alcohol", "", Vector3(3.36, 1.3, 2.58), 0.2], ["axe", "", Vector3(-6.4, 0.6, 6.95), 1.5], ["gas_can", "", Vector3(38.0, 0.3, 16.6), 0.5], ["gas_can", HOUSE % 2, Vector3(4.4, 0.7, -2.6), 0.3], ["liquor", "", Vector3(2.72, 1.3, 2.62), 0.0],
	# banca da rua: o que tem ali e de quem quiser
	["pear", "", Vector3(23.95, 1.2, 13.42), 0.0], ["pear", "", Vector3(24.06, 1.2, 13.4), 1.0], ["orange", "", Vector3(24.18, 1.2, 13.72), 0.0], ["orange", "", Vector3(24.18, 1.2, 13.58), 1.4],
	["banana", "", Vector3(24.62, 1.2, 13.76), 0.2], ["carrot", "", Vector3(24.72, 1.2, 13.68), 0.3], ["carrot", "", Vector3(24.74, 1.2, 13.62), 0.5], ["grapes", "", Vector3(24.95, 1.2, 13.86), 0.0],
	["cheese", "", Vector3(25.12, 1.2, 13.4), 0.4], ["egg", "", Vector3(25.28, 1.2, 13.4), 0.0], ["egg", "", Vector3(25.34, 1.2, 13.42), 1.0], ["juice_box", "", Vector3(24.95, 1.2, 13.44), 0.2],
	# mesas na calcada
	["cake_slice", "", Vector3(15.0, 1.2, 13.42), 0.7], ["biscuit", "", Vector3(18.1, 1.2, 13.4), 0.0], ["biscuit", "", Vector3(18.2, 1.2, 13.4), 0.0], ["thermos", "", Vector3(18.2, 1.2, 13.78), 0.0],
	# casas
	["beer", HOUSE % 0, Vector3(4.45, 1.2, -1.45), 0.0], ["powder", HOUSE % 1, Vector3(5.6, 1.3, -6.66), 0.3], ["cigarettes", HOUSE % 3, Vector3(5.2, 1.3, -6.66), 0.2], ["lighter", HOUSE % 3, Vector3(5.32, 1.3, -6.62), 0.9], ["liquor", HOUSE % 4, Vector3(4.3, 1.3, -1.1), 0.0], ["powder", "", Vector3(18.0, 1.2, 13.72), 0.4], ["beer", "", Vector3(15.15, 1.2, 13.7), 0.0],
	["bun", HOUSE % 0, Vector3(3.5, 1.3, -1.4), 0.0], ["cheese", HOUSE % 0, Vector3(4.85, 1.2, -1.4), 1.0], ["hand_bell", HOUSE % 0, Vector3(4.1, 1.2, -1.4), 0.0],
	["biscuit", HOUSE % 1, Vector3(4.15, 1.3, -3.6), 0.0], ["thermos", HOUSE % 1, Vector3(2.95, 1.3, -3.85), 0.0],
	["milk_bottle", HOUSE % 2, Vector3(6.55, 0.865, -1.22), 0.0, true], ["cake_slice", HOUSE % 2, Vector3(6.5, 0.465, -1.52), 0.4, true], ["egg", HOUSE % 2, Vector3(6.4, 1.235, -1.45), 0.0, true], ["carrot", HOUSE % 2, Vector3(4.6, 1.3, -1.2), 0.2],
	["orange", HOUSE % 3, Vector3(2.95, 1.3, -3.85), 0.0], ["music_box", HOUSE % 3, Vector3(2.6, 1.1, -6.64), 0.2],
	["binoculars", HOUSE % 4, Vector3(4.05, 1.3, -0.95), 0.3], ["chalk", HOUSE % 4, Vector3(3.55, 1.3, -1.05), 0.4], ["candle", HOUSE % 4, Vector3(2.6, 1.1, -6.64), 0.0],
	["pear", HOUSE % 5, Vector3(2.95, 1.3, -3.85), 0.0], ["soap", HOUSE % 5, Vector3(5.2, 1.3, -6.66), 0.4], ["sponge", HOUSE % 5, Vector3(5.62, 1.3, -6.66), 0.2], ["bandage", HOUSE % 5, Vector3(2.6, 1.1, -6.64), 0.2],
]


func _ready() -> void:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.set_script(null) # so a geometria: sem moradores nem rotas
	var had := world.get_node_or_null("Things")
	if had:
		world.remove_child(had)
		had.free()
	add_child(world)
	for i in 3:
		await get_tree().physics_frame
	var root := Node3D.new()
	root.name = "Things"
	add_child(root)
	var bad := 0
	for e: Array in PLACES:
		var where: Vector3 = e[2]
		var yaw: float = e[3]
		if e[1] != "":
			var h := world.get_node(e[1] as String) as Node3D
			# a planta pode estar espelhada: o caminho da porta diz
			var door: Vector3 = (h.get_meta("ways") as PackedVector3Array)[0]
			if door.x > 3.5:
				where.x = 7.0 - where.x
			where = h.global_transform * where
			yaw += h.global_rotation.y
		var q := PhysicsRayQueryParameters3D.create(where, where + Vector3.DOWN * 1.6)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var u := Things.make(e[0])
		root.add_child(u, true)
		var still: bool = e.size() > 4
		var fell: float = where.y - (hit.position.y if hit else -9.0)
		var on: Node = hit.collider if hit else null
		if not still and fell > 0.75 or (on is Usable and (on as Usable).has_tag("portable")) or (on and root.is_ancestor_of(on)):
			bad += 1
			print("RUIM  %s em %s: caiu %.2f sobre %s" % [e[0], where, fell, on])
		u.rest_at(where if still or not hit else hit.position, yaw)
		u.loose = false
		await get_tree().physics_frame
	_own(root, root)
	var ps := PackedScene.new()
	assert(ps.pack(root) == OK)
	print("%d objetos, %d ruins; salvo: %s" % [root.get_child_count(), bad, error_string(ResourceSaver.save(ps, "res://scenes/things.tscn"))])
	get_tree().quit()


func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		if c is Pouch or c is MusicBox: # nascem no jogo
			c.free()
			continue
		c.owner = root
		if c.scene_file_path == "":
			_own(c, root)
