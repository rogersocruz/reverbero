class_name Severing
## Uma parte do corpo cortada muitas vezes no mesmo lugar se solta. Os triangulos presos aos ossos dela saem da malha do dono,
## na pose em que estavam, e viram uma coisa solta no mundo; dos dois lados fica a carne a mostra.
## A parte sai como estava: cortes abertos, sangue, atadura, faca cravada e, na cabeca, a expressao do rosto.

const ROOT := {"head": "neck", "neck": "neck", "arm_l": "arm_l", "arm_r": "arm_r", "fore_l": "fore_l", "fore_r": "fore_r", "thigh_l": "thigh_l", "thigh_r": "thigh_r", "shin_l": "shin_l", "shin_r": "shin_r"}
const NAMES := {"neck": "cabeça", "arm": "braço", "fore": "antebraço", "thigh": "perna", "shin": "canela"}
const CUSTOM := 0x7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
const EXTRA := 0xFFF << Mesh.ARRAY_FORMAT_CUSTOM_BASE ## o formato dos CUSTOM: guardam a pose original


static func can(part: String) -> bool:
	return ROOT.has(part)


## Ossos que vao junto, e as partes de HitBody que deixam de existir.
static func bones_under(sk: Skeleton3D, root: String) -> Dictionary:
	var out := {}
	var top := sk.find_bone(root)
	for b in sk.get_bone_count():
		var i := b
		while i >= 0 and i != top:
			i = sk.get_bone_parent(i)
		if i == top:
			out[b] = true
	return out


static func cut_off(c: Citizen, part: String, way: Vector3) -> Usable:
	var root: String = ROOT[part]
	var sk := c._rig.sk
	var gone := bones_under(sk, root)
	var joint := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(root)).origin
	var body := sk.find_child("body_mesh", true, false) as MeshInstance3D
	var limb := ArrayMesh.new()
	var tip := c._rig.bone_point(root, _far_end(sk, root))
	var along := (tip - joint).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var frame := Transform3D(Basis(along, side.cross(along), side), joint.lerp(tip, 0.45))
	if c.wounds:
		c.wounds.freeze(true)
	for m: MeshInstance3D in sk.find_children("*_mesh", "MeshInstance3D", true, false):
		if m.visible and (root == "neck" or m == body):
			_take(m, sk, gone, frame.affine_inverse(), limb, m != body)
	if c.wounds: # a carne de cada corte, a parte dela que esta deste lado
		for cut in c.wounds.cuts:
			_take(cut.mesh, sk, gone, frame.affine_inverse(), limb, false)
		c.wounds.freeze(false)
	if limb.get_surface_count() == 0:
		return null
	_leave(body, sk, gone)
	if root == "neck":
		for m: MeshInstance3D in sk.find_children("*_mesh", "MeshInstance3D", true, false):
			if m != body:
				m.visible = false
	for p: String in HitBody.PARTS:
		if gone.has(sk.find_bone(HitBody.PARTS[p][0])):
			c.hit_body.gone[p] = true
	if c.wounds:
		var edge := sk.get_bone_name(sk.get_bone_parent(sk.find_bone(root)))
		for cut in c.wounds.cuts.duplicate():
			if not _leave(cut.mesh, sk, gone):
				c.wounds.lose(cut)
			elif gone.has(sk.find_bone(cut.bone)): # metade do corte ficou no toco
				cut.bone = edge
	# o que estava preso ali vai junto: atadura, faca cravada. O que a mao segurava cai
	var along_with: Array[Node3D] = []
	for on: Node in sk.get_children():
		if on is BoneAttachment3D and gone.has(sk.find_bone((on as BoneAttachment3D).bone_name)):
			if on == c._grip:
				continue
			for item: Node in on.get_children():
				if item is Node3D:
					along_with.append(item)
	var r := float(c.hit_body._radius.get(root, 0.06))
	var stump := BoneAttachment3D.new()
	stump.bone_name = sk.get_bone_name(sk.get_bone_parent(sk.find_bone(root)))
	sk.add_child(stump)
	var at := sk.get_bone_rest(sk.find_bone(root)).origin
	stump.add_child(_raw(r))
	(stump.get_child(0) as Node3D).position = at
	(stump.get_child(0) as Node3D).basis = _facing(at.normalized())
	var u := _thing(c, root, limb, frame, joint, along, r, way)
	u.extent() # medida sem o que vai preso nela
	for item in along_with:
		item.reparent(u)
	return u


static func _far_end(sk: Skeleton3D, root: String) -> Vector3:
	var down := {"neck": "head", "arm_l": "fore_l", "arm_r": "fore_r", "fore_l": "hand_l", "fore_r": "hand_r", "thigh_l": "shin_l", "thigh_r": "shin_r", "shin_l": "foot_l", "shin_r": "foot_r"}
	return sk.get_bone_rest(sk.find_bone(down[root])).origin * (1.0 if root.begins_with("fore") or root.begins_with("shin") else 1.9)


static func _binds(m: MeshInstance3D, sk: Skeleton3D) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i)
		out.append(b if b >= 0 else sk.find_bone(m.skin.get_bind_name(i)))
	return out


## O triangulo e desta parte se dois dos tres vertices sao.
static func _ours(a: Array, binds: PackedInt32Array, gone: Dictionary) -> PackedByteArray:
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var count := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	@warning_ignore("integer_division")
	var per := bones.size() / count
	var out := PackedByteArray()
	out.resize(count)
	for i in count:
		var sum := 0.0
		for k in per:
			if gone.has(binds[bones[i * per + k]]):
				sum += weights[i * per + k]
		out[i] = int(sum > 0.5)
	return out


## Os vertices como o rosto esta agora: a malha com as expressoes somadas.
static func _faced(m: MeshInstance3D, s: int, key: int, base: PackedVector3Array) -> PackedVector3Array:
	var mesh := m.mesh as ArrayMesh
	if mesh == null or mesh.get_blend_shape_count() == 0:
		return base
	var out := base.duplicate()
	var shapes := mesh.surface_get_blend_shape_arrays(s)
	var whole := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED # guarda a posicao, nao a diferenca
	for k in shapes.size():
		var f := m.get_blend_shape_value(k)
		if absf(f) < 0.001 or not shapes[k][key]:
			continue
		var to: PackedVector3Array = shapes[k][key]
		for i in out.size():
			out[i] += (to[i] - base[i] if whole else to[i]) * f
	return out


## Copia a parte para `limb`, ja na pose de agora, no espaco `inv`.
static func _take(m: MeshInstance3D, sk: Skeleton3D, gone: Dictionary, inv: Transform3D, limb: ArrayMesh, all: bool) -> void:
	var binds := _binds(m, sk)
	var pose: Array[Transform3D] = []
	for i in binds.size():
		pose.append(inv * sk.global_transform * sk.get_bone_global_pose(binds[i]) * m.skin.get_bind_pose(i))
	for s in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(s)
		var ours := _ours(a, binds, gone)
		var v := _faced(m, s, Mesh.ARRAY_VERTEX, a[Mesh.ARRAY_VERTEX])
		var n := _faced(m, s, Mesh.ARRAY_NORMAL, a[Mesh.ARRAY_NORMAL])
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var per := bones.size() / v.size()
		var idx := _indices(a)
		var rest: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0] if a[Mesh.ARRAY_CUSTOM0] else PackedFloat32Array() # onde o ponto fica na pose original: e la que os cortes vivem
		@warning_ignore("integer_division")
		var wide := rest.size() / v.size()
		var keep := PackedInt32Array()
		var map := {}
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var ou := PackedVector2Array()
		var oc := PackedColorArray()
		var ou2 := PackedVector2Array()
		var orest := PackedFloat32Array()
		for t in range(0, idx.size() - 2, 3):
			if not all and int(ours[idx[t]]) + int(ours[idx[t + 1]]) + int(ours[idx[t + 2]]) < 2:
				continue
			for q in 3:
				var i := idx[t + q]
				if not map.has(i):
					map[i] = ov.size()
					var p := Vector3.ZERO
					var w := Vector3.ZERO
					for k in per:
						var f := weights[i * per + k]
						if f > 0.0:
							p += pose[bones[i * per + k]] * v[i] * f
							w += pose[bones[i * per + k]].basis * n[i] * f
					ov.append(p)
					on.append(w.normalized())
					if a[Mesh.ARRAY_TEX_UV]:
						ou.append((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
					if a[Mesh.ARRAY_COLOR]:
						oc.append((a[Mesh.ARRAY_COLOR] as PackedColorArray)[i])
					if a[Mesh.ARRAY_TEX_UV2]:
						ou2.append((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i])
					for k in wide:
						orest.append(rest[i * wide + k])
				keep.append(map[i])
		if keep.is_empty():
			continue
		out[Mesh.ARRAY_VERTEX] = ov
		out[Mesh.ARRAY_NORMAL] = on
		if not ou.is_empty():
			out[Mesh.ARRAY_TEX_UV] = ou
		if not oc.is_empty():
			out[Mesh.ARRAY_COLOR] = oc
		if not ou2.is_empty():
			out[Mesh.ARRAY_TEX_UV2] = ou2
		if wide > 0:
			out[Mesh.ARRAY_CUSTOM0] = orest
		out[Mesh.ARRAY_INDEX] = keep
		limb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, m.mesh.surface_get_format(s) & CUSTOM if wide > 0 else 0)
		limb.surface_set_material(limb.get_surface_count() - 1, _own_look(m.get_active_material(s)))


static func _indices(a: Array) -> PackedInt32Array:
	return a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


## Uma copia do material como esta agora, com os cortes que ja mostra: o que acontecer ao dono depois nao muda a parte solta.
static func _own_look(m: Material) -> Material:
	var out := m.duplicate() as Material
	if out is BaseMaterial3D:
		(out as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return out


## Refaz a malha do dono sem os triangulos que sairam. As superficies continuam as mesmas, na mesma ordem. Falso se nao sobrou nada.
static func _leave(m: MeshInstance3D, sk: Skeleton3D, gone: Dictionary) -> bool:
	var some := false
	var binds := _binds(m, sk)
	var out := ArrayMesh.new()
	for s in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(s)
		var ours := _ours(a, binds, gone)
		var idx := _indices(a)
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			if int(ours[idx[t]]) + int(ours[idx[t + 1]]) + int(ours[idx[t + 2]]) < 2:
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		if keep.is_empty(): # superficie vazia nao pode: fica um triangulo sem area
			keep = PackedInt32Array([0, 0, 0])
		else:
			some = true
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.mesh.surface_get_format(s) & EXTRA)
		out.surface_set_material(s, m.mesh.surface_get_material(s))
	m.mesh = out
	return some


## O corte visto de frente: pele, carne e o osso no meio.
static func _raw(r: float) -> Node3D:
	var n := Node3D.new()
	for e: Array in [[r * 1.02, 0.030, Wounds.DEEP], [r * 0.93, 0.040, Wounds.FLESH], [r * 0.5, 0.048, Wounds.FLESH.darkened(0.35)], [r * 0.27, 0.07, Color("b9b7a6")]]:
		var m := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = e[0]
		b.height = e[1]
		b.radial_segments = 12
		b.rings = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = e[2]
		mat.roughness = 0.3
		b.material = mat
		m.mesh = b
		n.add_child(m)
	return n


static func _facing(y: Vector3) -> Basis:
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.BACK).normalized()
	return Basis(x, y, x.cross(y))


static func _thing(c: Citizen, root: String, limb: ArrayMesh, frame: Transform3D, joint: Vector3, along: Vector3, r: float, way: Vector3) -> Usable:
	var u := Usable.new()
	u.name = "Part"
	u.item_name = NAMES[root.get_slice("_", 0)]
	u.tags = PackedStringArray(["portable", "flesh"])
	u.rootless = true
	u.mass = 4.5 if root == "neck" else (8.0 if root.begins_with("thigh") else 2.6)
	u.set_meta("made_of", "carne")
	u.set_meta("of", c.id)
	var m := MeshInstance3D.new()
	m.mesh = limb
	u.add_child(m)
	var raw := _raw(r)
	u.add_child(raw)
	raw.transform = Transform3D(_facing(Vector3.LEFT), frame.affine_inverse() * joint)
	var box := limb.get_aabb()
	var k := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = box.size.max(Vector3.ONE * 0.08)
	k.shape = s
	k.position = box.get_center()
	u.add_child(k)
	u.reach_at = box.get_center()
	c.city.add_child(u)
	u.global_transform = frame
	Dread.add(u, 1.5 if root == "neck" else 1.1, "cabeça" if root == "neck" else "parte")
	u.fly(along * 0.5 + way * 0.9 + Vector3.UP * 1.1, frame.origin)
	return u
