class_name HitBody
extends RefCounted
## O corpo para os golpes: uma capsula por parte, presa aos ossos, com a grossura medida na propria malha.
## Acompanha a animacao: um golpe na altura do braco acerta o braco, e quem esta no chao se acerta no chao.

## parte: [osso de cima, osso de baixo ou deslocamento, quanto do golpe ela sente]
const PARTS := {
	"head": ["head", Vector3(0, 0.13, 0.03), 1.7], "neck": ["neck", "head", 2.0], "chest": ["chest", "neck", 1.0], "hips": ["hips", "chest", 1.0],
	"arm_l": ["arm_l", "fore_l", 0.55], "arm_r": ["arm_r", "fore_r", 0.55], "fore_l": ["fore_l", "hand_l", 0.4], "fore_r": ["fore_r", "hand_r", 0.4],
	"thigh_l": ["thigh_l", "shin_l", 0.75], "thigh_r": ["thigh_r", "shin_r", 0.75], "shin_l": ["shin_l", "foot_l", 0.5], "shin_r": ["shin_r", "foot_r", 0.5],
}
static var _sizes := {} ## malha -> {parte: raio}
var _rig: BodyRig
var _radius := {}
var gone := {} ## partes que ja se soltaram


func _init(owner: Node3D, rig: BodyRig) -> void:
	_rig = rig
	var body := owner.find_child("body_mesh", true, false) as MeshInstance3D
	if not _sizes.has(body.mesh):
		_sizes[body.mesh] = _measure(owner)
	_radius = _sizes[body.mesh]


## Raio de cada parte: distancia tipica da pele ao eixo do osso, na pose em que a malha foi presa.
func _measure(owner: Node3D) -> Dictionary:
	var found := {}
	for p: String in PARTS:
		found[p] = PackedFloat32Array()
	for m: MeshInstance3D in owner.find_children("*_mesh", "MeshInstance3D", true, false):
		if m.name.begins_with("hair"):
			continue
		var bind := {}
		for i in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(i)
			bind[i] = _rig.sk.get_bone_name(b) if b >= 0 else String(m.skin.get_bind_name(i))
		for s in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			for i in range(0, v.size(), 3):
				var best := i * 4
				for k in range(1, 4):
					if weights[i * 4 + k] > weights[best]:
						best = i * 4 + k
				var part: String = bind[bones[best]]
				if not PARTS.has(part):
					continue
				var l := m.skin.get_bind_pose(bones[best]) * v[i] # no espaco do osso
				var end := _tip(part)
				var on := Geometry3D.get_closest_point_to_segment(l, Vector3.ZERO, end)
				(found[part] as PackedFloat32Array).append(l.distance_to(on))
	var out := {}
	for p: String in PARTS:
		var d: PackedFloat32Array = found[p]
		d.sort()
		out[p] = clampf(d[int(d.size() * 0.7)], 0.035, 0.2) if d.size() > 4 else 0.07
	return out


func _tip(part: String) -> Vector3:
	var e: Variant = PARTS[part][1]
	return e if e is Vector3 else _rig.sk.get_bone_rest(_rig.sk.find_bone(e)).origin


## As capsulas de agora, no mundo: [parte, de, ate, raio].
func shapes() -> Array[Array]:
	var out: Array[Array] = []
	var k := _rig.sk.global_basis.get_scale().x
	for p: String in PARTS:
		if gone.has(p):
			continue
		out.append([p, _rig.bone_point(PARTS[p][0], Vector3.ZERO), _rig.bone_point(PARTS[p][0], _tip(p)), float(_radius[p]) * k])
	return out


## Primeira parte que o segmento from -> to toca, com `thick` de folga (a grossura da lamina). Vazio = passou.
func hit(from: Vector3, to: Vector3, thick := 0.03) -> Dictionary:
	var best := {}
	var near := INF
	var length := from.distance_to(to)
	for s in shapes():
		var pair := Geometry3D.get_closest_points_between_segments(from, to, s[1], s[2])
		var gap := pair[0].distance_to(pair[1])
		if gap > float(s[3]) + thick:
			continue
		# recua do ponto mais proximo do eixo ate a pele
		var t := maxf(0.0, from.distance_to(pair[0]) - sqrt(maxf(0.0, pow(float(s[3]), 2.0) - gap * gap)))
		if t < near and t <= length:
			near = t
			best = {"part": s[0], "point": from.lerp(to, t / length), "center": pair[1], "distance": t, "scale": PARTS[s[0]][2]}
	return best
