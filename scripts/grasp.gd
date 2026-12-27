class_name Grasp
## Encaixe da mao na forma do que ela segura. Trabalha no espaco do osso da mao direita: os dedos vao para -z, a palma olha para -y.
## Primeiro o objeto encosta na palma; depois cada dedo fecha ate a propria carne tocar a malha, falange por falange.

const PALM := -0.031 ## altura da pele da palma
const PADS := [0.012, 0.0115, 0.0095] ## do osso a polpa, em cada falange
const STEP := 0.035
const LOOSE_TAGS := ["edible", "heals", "cleans", "marks", "blows", "plays_music", "zooms", "smokes", "snorts", "lights"] ## vao para o meio da mao; os outros ja tem lugar certo
const SMALL := 0.066 ## menor que isto se pega na ponta dos dedos


## Triangulos do objeto, no espaco dele.
static func faces(item: Usable) -> PackedVector3Array:
	var out := PackedVector3Array()
	for m: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or (item.pouch and item.pouch.is_ancestor_of(m)):
			continue
		var t := Transform3D.IDENTITY
		var n: Node3D = m
		while n != item:
			t = n.transform * t
			n = n.get_parent() as Node3D
		out.append_array(t * m.mesh.get_faces())
	return out


## `home`: onde a pegada poria o objeto. Devolve {home, curl: 5 dedos x 3 juntas, wide}.
static func fit(sk: Skeleton3D, item: Usable, home: Transform3D, open: Array) -> Dictionary:
	var cloud := faces(item)
	if cloud.is_empty():
		return {}
	var box := item.extent()
	var free := false
	for t: String in LOOSE_TAGS:
		free = free or item.has_tag(t)
	free = free and not item.has_tag("long")
	var d := box.size
	var pinch := free and maxf(d.x, maxf(d.y, d.z)) < 0.13 and d[_middle_axis(d)] < SMALL
	if free:
		home.origin -= home * box.get_center()
		home.origin += Vector3(-0.022, -0.062, -0.125) if pinch else Vector3(-0.004, PALM - 0.04, -0.09)
	var tri := TriangleMesh.new()
	if not tri.create_from_faces(home * cloud):
		return {}
	if not pinch and not item.has_tag("paper") and not item.has_tag("bag") and not item.has_tag("handle"):
		# sobe (ou desce) ate a pele: o ponto mais alto do objeto sob a palma
		var top := -INF
		for x: float in [-0.03, -0.015, 0.0, 0.015, 0.03]:
			for z: float in [-0.045, -0.06, -0.075, -0.09]:
				var hit := tri.intersect_segment(Vector3(x, 0.3, z), Vector3(x, -0.4, z))
				if not hit.is_empty():
					top = maxf(top, (hit.position as Vector3).y)
		if top > -INF:
			var up := PALM - top
			home.origin.y += up if free else clampf(up, -0.045, 0.045)
			tri.create_from_faces(home * cloud)
	var curl := []
	for i in 5:
		curl.append(_close(sk, tri, i, open[i]))
	return {"home": home, "curl": curl, "wide": d[_middle_axis(d)] > 0.13 and not item.has_tag("handle") and not item.has_tag("shoots") and not item.has_tag("paper") and not item.has_tag("bag") and not item.has_tag("chops") or item.kilos() > 2.5 and not item.has_tag("handle")}


static func _middle_axis(d: Vector3) -> int:
	return 3 - d.max_axis_index() - d.min_axis_index() if d.max_axis_index() != d.min_axis_index() else 1


## Fecha um dedo ate tocar. A falange que toca para, e as da frente continuam.
static func _close(sk: Skeleton3D, tri: TriangleMesh, finger: int, idle: float) -> Array:
	var at := []
	for j in 3:
		at.append(sk.get_bone_rest(sk.find_bone("%s%d_r" % [Hands.FINGERS[finger], j + 1])).origin)
	at.append(Vector3(0, -0.006, -0.021))
	var c := [0.0, 0.0, 0.0]
	var free := 0 ## primeira junta que ainda se move
	var any := false
	while free < 3 and c[2] < 1.12:
		var touched := _touch(tri, at, c, finger)
		if touched >= 0:
			any = true
			free = maxi(free, touched + 1)
			if free >= 3:
				break
		for j in range(free, 3):
			c[j] = float(c[j]) + STEP
	if not any: # nao ha nada ali: o dedo fica como na pose
		return [idle, idle, idle]
	return c


## Qual falange toca a malha agora (a mais distante), ou -1.
static func _touch(tri: TriangleMesh, at: Array, c: Array, finger: int) -> int:
	var t := Transform3D.IDENTITY
	var out := -1
	for j in 3:
		t = t * Transform3D(Basis.from_euler(Hands.bend(finger, j, c[j], 1.0)), at[j])
		var pad: Vector3 = Vector3(0, -PADS[j], 0) if finger > 0 else Vector3(0.55, -0.83, 0) * PADS[j]
		for side: float in [0.0, 0.006, -0.006]:
			var o := pad + Vector3(side, absf(side) * 0.4, 0)
			if not tri.intersect_segment(t * (o + (at[j + 1] as Vector3) * 0.12), t * (o + at[j + 1])).is_empty():
				out = j
				break
	return out
