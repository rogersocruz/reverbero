class_name Wounds
extends RefCounted
## Cortes na malha de um morador. O golpe e procurado na pele de verdade (nao na capsula), levado para a pose original
## do corpo, e la viram um buraco no tecido (wound_body.gdshader) e uma malha de carne presa aos mesmos ossos.

const MAX := 16 ## igual ao de wound_body.gdshader; dai em diante so os que existem crescem
const GROW := Vector2(1.18, 1.38) ## quanto cada novo golpe no mesmo lugar alonga e alarga
const LARGEST := Vector2(0.17, 0.052)
const FLESH := Color("a5653a") ## o ambar do mundo, por dentro
const DEEP := Color("2a1410")
const BLOOD := Color("241311")
const DEPTH := 0.03
const NU := 17
const NV := 9
const FIBRES := 6

static var _cache := {} ## malha -> {tri, bones, weights}

var cuts: Array[Dictionary] = []
var last := 0 ## o corte do golpe mais recente
var _body: MeshInstance3D ## roupa e bracos; e quem empresta a pele de ossos
var _skins: Array[MeshInstance3D] = [] ## corpo, rosto e cabelo: tudo o que se corta
var _sk: Skeleton3D
var _mats: Array[ShaderMaterial] = []
var _binds: Array[int] = [] ## indice na pele -> osso
var _skin_color := Color("c2ada0")


func _init(owner: Node3D) -> void:
	_sk = owner.find_children("*", "Skeleton3D", true, false)[0]
	_body = _sk.find_child("body_mesh", true, false)
	for m: MeshInstance3D in _sk.find_children("*_mesh", "MeshInstance3D", true, false):
		_skins.append(m)
		if m.has_meta("extras") and (m.get_meta("extras") as Dictionary).has("skin"):
			_skin_color = Color((m.get_meta("extras") as Dictionary).skin)
	var skin := _body.skin
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		_binds.append(b if b >= 0 else _sk.find_bone(skin.get_bind_name(i)))


func _data() -> Dictionary:
	var m := _body.mesh
	if _cache.has(m):
		return _cache[m]
	var faces := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for o in _skins:
		if not o.name.begins_with("hair") and o.visible: # o corte e na pele, nao no cabelo
			_gather(o.mesh, faces, bones, weights)
	var tri := TriangleMesh.new()
	tri.create_from_faces(faces)
	_cache[m] = {"tri": tri, "bones": bones, "weights": weights}
	return _cache[m]


func _gather(m: Mesh, faces: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	for s in m.get_surface_count():
		if m.surface_get_material(s).resource_name in ["olho", "dente", "sobrancelha"]:
			continue
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var per := b.size() / v.size()
		for i in idx:
			faces.append(v[i])
			for k in 4:
				bones.append(b[i * per + k])
				weights.append(w[i * per + k])


func _to_rest(bind: int) -> Transform3D:
	return (_sk.global_transform * _sk.get_bone_global_pose(_binds[bind]) * _body.skin.get_bind_pose(bind)).affine_inverse()


## Onde um raio do mundo encosta na pele. Vazio se passa ao lado.
func probe(from: Vector3, dir: Vector3, length: float) -> Dictionary:
	var d := _data()
	var best := {}
	var near := length
	for b in _binds.size():
		var m := _to_rest(b)
		var hit: Dictionary = (d.tri as TriangleMesh).intersect_ray(m * from, (m.basis * dir).normalized())
		if hit.is_empty():
			continue
		var f: int = hit.face_index
		if _main_bone(d, f) != b:
			continue
		var world: Vector3 = m.affine_inverse() * (hit.position as Vector3)
		var t := (world - from).dot(dir)
		if t > 0.0 and t < near:
			near = t
			best = {"bind": b, "bone": _sk.get_bone_name(_binds[b]), "at": hit.position, "normal": hit.normal, "face": f, "world": world, "dir": (m.basis * dir).normalized()}
	return best


func _main_bone(d: Dictionary, face: int) -> int:
	var bones: PackedInt32Array = d.bones
	var weights: PackedFloat32Array = d.weights
	var at := face * 12
	var best := at
	for k in 4:
		if weights[at + k] > weights[best]:
			best = at + k
	return bones[best]


## Abre um corte onde `hit` (de probe) encostou. `sweep` = direcao da lamina no mundo.
func cut(hit: Dictionary, sweep: Vector3, half_length: float, half_width: float) -> void:
	var old := _same_place(hit)
	if old >= 0:
		_widen(old, hit)
		return
	var out: Vector3 = hit.normal
	if out.dot(hit.dir) > 0.0:
		out = -out
	var along := (_to_rest(hit.bind).basis * sweep).normalized()
	along = (along - out * along.dot(out)).normalized()
	if not along.is_finite() or along.length() < 0.5:
		along = out.cross(Vector3.RIGHT).normalized()
	var c := {"at": hit.at, "along": along, "across": out.cross(along).normalized(), "out": out, "bone": hit.bone, "length": half_length, "width": half_width, "open": 0.0, "run": -1.0, "age": 0.0, "since": 0.0, "from": 0.0, "depth": DEPTH, "seed": randf() * 40.0}
	# braco, perna e pescoco sao finos: o corte acompanha
	if _thin(hit.bone):
		c.length *= 0.55
		c.width *= 0.7
	if _mats.is_empty():
		_wear()
	c["flesh"] = _flesh(c, hit)
	last = cuts.size()
	cuts.append(c)
	_send()


## Os cortes como ficam depois de abertos, para quem vai copia-los; `false` volta ao instante de cada um.
func freeze(on: bool) -> void:
	if not on:
		tick(0.0)
		return
	for c in cuts:
		c["bled"] = c.age
		c.open = 1.0
		c.run = 1.05
		c.age = maxf(c.age, 2.5)
	_send()
	for c in cuts:
		c.age = c.bled


## Este corte foi embora inteiro com a parte que se soltou.
func lose(cut_: Dictionary) -> void:
	(cut_.mesh as Node).queue_free()
	cuts.erase(cut_)
	last = maxi(0, cuts.size() - 1)
	_send()


func _thin(bone: String) -> bool:
	return not ["chest", "hips", "spine"].has(bone.trim_suffix("_h"))


## O corte que este golpe reabre: o que esta debaixo da lamina ou, sem lugar para mais um, o mais perto. -1 = pele inteira.
func _same_place(hit: Dictionary) -> int:
	var best := -1
	var near := INF
	for i in cuts.size():
		var c := cuts[i]
		var d: Vector3 = (hit.at as Vector3) - c.at
		var over: bool = absf(d.dot(c.along)) < c.length * 1.05 and absf(d.dot(c.across)) < c.width + 0.025 and absf(d.dot(c.out)) < 0.06
		if (over or cuts.size() >= MAX) and d.length() < near:
			near = d.length()
			best = i
	return best


## Golpe em cima de um corte: mais comprido, mais largo, mais fundo, e as fibras que sobraram arrebentam.
func _widen(i: int, hit: Dictionary) -> void:
	var c := cuts[i]
	var limit := LARGEST * (Vector2(0.45, 0.5) if _thin(c.bone) else Vector2.ONE)
	var before: float = c.width * c.open
	c.length = maxf(c.length, minf(limit.x, c.length * GROW.x))
	c.width = maxf(c.width, minf(limit.y, c.width * GROW.y))
	c.depth = minf(0.04 if _thin(c.bone) else 0.06, c.depth + 0.008)
	c.from = clampf(before / c.width, 0.0, 1.0)
	c.since = 0.0
	c.run = 1.05
	c.seed += 0.37
	var old: MeshInstance3D = c.mesh
	c.flesh = _flesh(c, {"face": _surface(c, 0.0, 0.0, hit.face)[1]})
	old.queue_free()
	last = i
	tick(0.0)


## Nada mais se mexe: ja da para parar de calcular.
func settled() -> bool:
	return cuts.all(func(c: Dictionary) -> bool: return c.since > 12.0)


## Troca os materiais por versoes que sabem abrir. So quem foi ferido paga por isso.
func _wear() -> void:
	for o in _skins:
		for s in o.mesh.get_surface_count():
			var old := o.get_active_material(s) as StandardMaterial3D
			if o.mesh.surface_get_material(s).resource_name in ["olho", "dente", "sobrancelha"]:
				continue
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/wound_body.gdshader")
			m.set_shader_parameter("albedo", old.albedo_color)
			m.set_shader_parameter("cloth", old.albedo_texture)
			m.set_shader_parameter("cutout", old.alpha_scissor_threshold if old.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
			m.set_shader_parameter("rough", old.roughness)
			m.set_shader_parameter("blood", BLOOD)
			o.set_surface_override_material(s, m)
			_mats.append(m)


## Passa o tempo: o corte corre com a lamina, abre e sangra.
func tick(delta: float) -> void:
	if cuts.is_empty():
		return
	for c in cuts:
		c.age += delta
		c.since += delta
		c.run = minf(1.05, c.run + delta * 13.0)
		# abre num tranco, passa um pouco do ponto e assenta
		var t: float = clampf(c.since / 0.5, 0.0, 1.0)
		c.open = lerpf(c.from, 1.0, t * t * (3.0 - 2.0 * t)) + 0.22 * sin(minf(c.since * 7.0, PI * 2.0)) * exp(-c.since * 3.0)
	_send()


func _send() -> void:
	var at := PackedVector3Array()
	var along := PackedVector3Array()
	var across := PackedVector3Array()
	var out := PackedVector3Array()
	var size := PackedVector4Array()
	var age := PackedFloat32Array()
	for c in cuts:
		at.append(c.at)
		along.append(c.along)
		across.append(c.across)
		out.append(c.out)
		size.append(Vector4(c.length, c.width * maxf(0.0, c.open), c.run, c.seed))
		age.append(c.age)
		var m: ShaderMaterial = c.flesh
		m.set_shader_parameter("open_", c.open)
		m.set_shader_parameter("run", c.run)
	while at.size() < MAX:
		at.append(Vector3.ZERO)
		along.append(Vector3.RIGHT)
		across.append(Vector3.UP)
		out.append(Vector3.BACK)
		size.append(Vector4.ONE)
		age.append(0.0)
	for m in _mats:
		for p: Array in [["count", cuts.size()], ["at", at], ["along", along], ["across", across], ["out_way", out], ["size", size], ["age", age]]:
			m.set_shader_parameter(p[0], p[1])


## Ponto da pele sob (u, v) do corte: [posicao, face].
func _surface(c: Dictionary, u: float, v: float, fallback: int) -> Array:
	# onde o corpo acaba (a curva do tronco, a beira do braco) o ponto recua ate achar pele de novo
	for k in 9:
		var p: Vector3 = c.at + c.along * u * c.length + c.across * v * c.width
		var hit: Dictionary = (_data().tri as TriangleMesh).intersect_ray(p + c.out * (0.03 + 0.2 * c.length), -c.out)
		if not hit.is_empty() and (hit.position as Vector3).distance_to(p) < 0.025 + 0.2 * c.length:
			return [hit.position, hit.face_index]
		u *= 0.78
		v *= 0.9
	return [c.at, fallback]


func _flesh(c: Dictionary, hit: Dictionary) -> ShaderMaterial:
	var d := _data()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[Array] = []
	for i in NU:
		var row := []
		for j in NV:
			var u := lerpf(-1.12, 1.12, i / (NU - 1.0))
			var v := lerpf(-1.45, 1.45, j / (NV - 1.0))
			var s := _surface(c, u, v, hit.face)
			# cava no meio e volta rente a pele na beira, sempre um fio abaixo dela
			var hollow := maxf(0.0, 1.0 - u * u) * maxf(0.0, 1.0 - v * v)
			var bump := 0.0035 * sin(u * 31.0 + v * 7.0 + c.seed)
			row.append([(s[0] as Vector3) - (c.out as Vector3) * (0.0035 + (float(c.depth) + bump) * sqrt(hollow)), Vector2(u, v), s[1]])
		grid.append(row)
	_even(grid, c)
	for i in NU - 1:
		for j in NV - 1:
			for k: Array in [[i, j], [i + 1, j], [i, j + 1], [i, j + 1], [i + 1, j], [i + 1, j + 1]]:
				_vertex(st, d, grid[k[0]][k[1]], 0.0)
	# fibras que ligam as duas beiras
	for f in FIBRES:
		var u := lerpf(-0.72, 0.72, (f + 0.5) / FIBRES) + 0.05 * sin(c.seed + f * 2.0)
		var snap := 1.4 if f % 4 == 1 else lerpf(0.3, 0.85, fposmod(c.seed * 3.7 + f * 0.37, 1.0))
		var w := 0.018 + 0.02 * fposmod(c.seed + f * 0.61, 1.0)
		var a := []
		for j in 7:
			var v := lerpf(-1.0, 1.0, j / 6.0)
			var side := []
			for q: float in [-1.0, 1.0]:
				var s := _surface(c, u + 0.09 * v + q * w * (0.4 + 0.6 * v * v), v, hit.face)
				side.append([(s[0] as Vector3) - (c.out as Vector3) * (0.004 + 0.009 * (1.0 - v * v)), Vector2(u, v), s[1]])
			a.append(side)
		for j in 6:
			for k: Array in [[j, 0], [j + 1, 0], [j, 1], [j, 1], [j + 1, 0], [j + 1, 1]]:
				_vertex(st, d, a[k[0]][k[1]], snap)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Wound"
	mi.mesh = st.commit()
	mi.skin = _body.skin
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wound_flesh.gdshader")
	m.set_shader_parameter("skin", _skin_color)
	m.set_shader_parameter("flesh", FLESH)
	m.set_shader_parameter("deep", DEEP)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.get_parent().add_child(mi)
	mi.skeleton = mi.get_path_to(_sk)
	c["mesh"] = mi
	return m


## Onde duas pecas de roupa se sobrepoem a pele procurada pula de uma para outra: a carne desce para a de baixo, sem degraus.
func _even(grid: Array[Array], c: Dictionary) -> void:
	for pass_ in 3:
		var h: Array[PackedFloat32Array] = []
		for row in grid:
			var line := PackedFloat32Array()
			for e: Array in row:
				line.append(((e[0] as Vector3) - (c.at as Vector3)).dot(c.out))
			h.append(line)
		for i in NU:
			for j in NV:
				var low := 0.0
				var n := 0
				for a: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var x := i + a.x
					var y := j + a.y
					if x >= 0 and y >= 0 and x < NU and y < NV:
						low += h[x][y]
						n += 1
				var drop := h[i][j] - low / n
				if drop > 0.004:
					grid[i][j][0] = (grid[i][j][0] as Vector3) - (c.out as Vector3) * (drop - 0.002)


func _vertex(st: SurfaceTool, d: Dictionary, p: Array, snap: float) -> void:
	var at: int = p[2] * 12
	st.set_uv(p[1])
	st.set_uv2(Vector2(snap, 0))
	st.set_bones((d.bones as PackedInt32Array).slice(at, at + 4))
	st.set_weights((d.weights as PackedFloat32Array).slice(at, at + 4))
	st.add_vertex(p[0])


## Onde fica agora, no mundo, o corte de indice `i` (a mao vai la).
func where(i: int) -> Vector3:
	var c := cuts[i]
	var b := _sk.find_bone(c.bone)
	return _sk.global_transform * _sk.get_bone_global_pose(b) * _body.skin.get_bind_pose(_binds.find(b)) * (c.at as Vector3)


## Gotas no ar, um instante.
static func spray(parent: Node, at: Vector3, way: Vector3, amount: int, color := BLOOD) -> void:
	var p := CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.012, 0.012, 0.03)
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.3
	b.material = m
	p.mesh = b
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.75
	p.direction = way
	p.spread = 24.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	p.particle_flag_align_y = true
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
