class_name Usable
extends StaticBody3D
## Objeto com PROPRIEDADES. O verbo combina com a propriedade, nunca com o item.
## Ex.: qualquer coisa com a etiqueta "cuts" serve de lamina.
## Etiquetas: shoots, ammo, news, portable, cuts, metal, long, two_hands, holds_liquid, edible, readable, emits_light, cleans, sit,
## emits_sound, breakable, paper (empilha), bag (veste e guarda), takes_photos, waters, heals, zooms, rings, blows, plays_music, marks.
## fuel (derrama e queima), lights (faz chama), chops (corta fundo e racha), smokes, snorts, alcohol.
## O que cada uma faz na mao esta em uses.gd; o catalogo, em things.gd. As que nao se carregam (portas, gavetas, torneiras) estao em fixture.gd.

const WORLD := 1 ## camada do que barra o caminho
const LOOSE := 2 ## do que se carrega, e de quem esta caido: a mira acha, os pes passam
const WALL := 16 ## so paredes: por aqui morador nao passa nunca

@export var item_name := "objeto"
@export var tags: PackedStringArray = []
@export var reach_at := Vector3(0, 0.25, 0) ## onde a mao encosta
@export var room := Vector2i(4, 5) ## casas de 10 cm la dentro (so "bag")
@export var bites := 4 ## mordidas (so "edible")
@export var nourish := 0.12 ## sustento de cada mordida ou gole, 0..1
@export var sips := 1 ## goles, regadas ou curativos ate acabar
@export var full := false ## tem o que beber
@export var drink := "água"
@export var mass := 0.0 ## kg; 0 = calcula pelo tamanho
@export var blade_spin := 13.0 ## rad/s da lamina no ar

var left := 0 ## mordidas ou goles que faltam
var music: MusicBox ## em quem tem "plays_music"
var home: Transform3D ## de onde saiu; os moradores devolvem
var parent_home: Node
var carried := false ## na mao de alguem, ou guardado
var rootless := false ## nasceu durante o jogo: o lugar dele e onde for deixado
var pouch: Pouch ## o que tem dentro, em quem tem a etiqueta "bag"
var _extent := AABB()
var _velocity := Vector3.ZERO
var _flying := false
var _free := Vector3.ZERO ## ultimo ponto do voo fora de qualquer coisa
var _stuck := 0
var _through: Array[RID] = [] ## o que o raio do voo ignora: gente se testa por partes do corpo
var _touched: Array[Citizen] = []
var _by: Player ## quem jogou
var _rolling := Vector3.ZERO
var _shoved := false ## alguem ainda esta empurrando: sem atrito neste quadro
var _spin := Vector3.ZERO
var _afloat: Water ## boiando nesta agua
var loose := false ## ja saiu do lugar de origem: sem apoio embaixo, cai


func _ready() -> void:
	home = global_transform
	parent_home = get_parent()
	set_physics_process(false)
	if has_tag("portable") and collision_layer == WORLD:
		settle()
	if has_tag("bag"):
		pouch = Pouch.new(item_name, room, 0.24)
		add_child(pouch)
	left = bites if has_tag("edible") else sips
	if full:
		drink = item_name
	if has_tag("plays_music"):
		music = MusicBox.new()
		add_child(music)


## Caixa em volta da malha, no espaco do objeto; o que esta guardado dentro nao conta.
func extent() -> AABB:
	if _extent.size == Vector3.ZERO:
		var first := true
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			if pouch and pouch.is_ancestor_of(m):
				continue
			var t := Transform3D.IDENTITY
			var n: Node3D = m
			while n != self:
				t = n.transform * t
				n = n.get_parent() as Node3D
			_extent = t * m.get_aabb() if first else _extent.merge(t * m.get_aabb())
			first = false
	return _extent


func has_tag(t: String) -> bool:
	return tags.has(t)


func touch_point() -> Vector3:
	return to_global(reach_at)


## Fora do lugar, e ninguem segurando.
func astray() -> bool:
	return has_tag("portable") and not carried and not _flying and visible and global_position.distance_to(home.origin) > 0.6


func use(player: Node) -> void:
	if has_tag("portable"):
		player.pick_up(self)
	elif has_tag("sit"):
		player.sit_on(self)


## Acao com o objeto ja na mao.
func use_in_hand(player: Player) -> void:
	Uses.run(self, player)


func lamp() -> Light3D:
	var l := find_children("*", "Light3D", true, false)
	return null if l.is_empty() else l[0] as Light3D


func lit() -> bool:
	return lamp() != null and lamp().visible


## Um pedaco a menos. Verdadeiro quando acabou.
func bite() -> bool:
	left -= 1
	if left <= 0:
		return true
	var box := extent()
	var d := box.size
	var long := d.max_axis_index()
	var cross := 0.0
	for i in 3:
		if i != long:
			cross = maxf(cross, d[i])
	var spots := PackedVector4Array()
	for i in bites - left:
		var c := box.get_center()
		var r: float
		if d[long] > cross * 1.35: # comprido: come-se de uma ponta a outra
			var step := d[long] / bites
			r = maxf(step * 0.8, cross * 0.62)
			c[long] = box.end[long] + r - step * (i + 1)
		else: # redondo: em volta, e sobra o miolo
			var a := TAU * i / maxf(bites - 1, 1) + 0.6
			r = cross * 0.36
			c += Vector3(cos(a) * d.x, d.y * (0.1 if i % 2 else -0.08), sin(a) * d.z) * 0.5
		spots.append(Vector4(c.x, c.y, c.z, r))
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(s) as ShaderMaterial
			if mat == null:
				var was := m.mesh.surface_get_material(s) as StandardMaterial3D
				if was == null:
					continue
				mat = ShaderMaterial.new()
				mat.shader = load("res://shaders/bitten.gdshader")
				mat.set_shader_parameter("skin", was.albedo_color)
				mat.set_shader_parameter("pulp", was.albedo_color.lerp(Color("c6c9bd"), 0.6))
				mat.set_shader_parameter("rough", was.roughness)
				m.set_surface_override_material(s, mat)
			var all := spots.duplicate()
			all.resize(8)
			mat.set_shader_parameter("bites", all)
			mat.set_shader_parameter("count", spots.size())
	return false


func sip() -> void:
	left -= 1
	if left <= 0:
		fill(false)


## Leva ao olho, dispara, e a foto sai pela frente. Vai para onde couber; sem espaco, cai.
func take_photo(player: Player) -> void:
	# ja mirando, dispara na hora; senao, leva ao olho primeiro
	var ready := player.zoom > 0.6
	player.hands.aim_camera(0.5 if ready else 1.0)
	await get_tree().create_timer(0.06 if ready else 0.55).timeout
	if player.held != self:
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color("dfe8e6")
	flash.light_energy = 1.0
	flash.omni_range = 7.0
	player.cam.add_child(flash)
	flash.position = Vector3(0, 0.05, -0.35)
	Sfx.play("shutter", global_position, -6.0)
	var seen := player.in_view(14.0)
	var photo: Photo = await Photo.shoot(player)
	flash.queue_free()
	Events.add_fact("você", "fotografou", (seen as Citizen).id if seen is Citizen else ((seen as Usable).item_name if seen is Usable else "o lugar"), player.global_position)
	if seen is Citizen:
		photo.set_meta("of", (seen as Citizen).id)
	add_child(photo)
	photo.collision_layer = 0
	photo.position = Vector3(0, 0.022, 0.0)
	var out := photo.create_tween()
	out.tween_property(photo, "position:z", 0.1, 0.8).set_delay(0.1)
	await get_tree().create_timer(1.15).timeout
	out.kill()
	if not is_instance_valid(photo) or photo.get_parent() != self:
		return
	var where := player.store(photo)
	if where == "":
		player.set_down(photo)
		Events.spoke.emit("Não cabe mais nada. A foto caiu.", 2.6)
	else:
		Events.spoke.emit("Foto: %s." % where, 1.8)


## A superficie da agua e a parte "tela" do copo; o que ja vinha cheio tem a parte "leite".
func fill(on: bool) -> void:
	full = on
	left = sips
	drink = "água" if on else ""
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat and mat.resource_name in ["tela", "leite"]:
				var water := mat.duplicate() as StandardMaterial3D
				water.albedo_color = Color("7d9ea2") if on else Color("7f9293")
				water.roughness = 0.08
				m.set_surface_override_material(s, water if on or mat.resource_name == "leite" else null)


## Quanto pesa, em kg, com o que leva dentro. Decide se o pe empurra ou passa por cima, e ate onde se joga.
func kilos() -> float:
	if mass <= 0.0:
		var b := extent().size
		mass = clampf(b.x * b.y * b.z * 260.0 * (2.6 if has_tag("metal") else 1.0) * (0.25 if has_tag("bag") else 1.0), 0.03, 40.0)
	var sum := mass
	if pouch:
		for e in pouch.entries:
			for i: Usable in e.items:
				sum += i.kilos()
	return sum


## Acertar alguem com isto nao machuca.
func soft() -> bool:
	if has_tag("cuts") or has_tag("metal") or has_tag("holds_liquid"):
		return false
	return has_tag("bounces") or has_tag("paper") or has_tag("edible") or has_tag("cleans") or kilos() < 0.3


## Na mesa ou no chao: a mira encontra, o corpo de quem anda nao tranca.
func settle() -> void:
	collision_layer = LOOSE if has_tag("portable") else WORLD


## Como a coisa fica quando ninguem segura: a base encosta em `p`; o que e alto e fino deita, em vez de ficar em pe sozinho.
func rest_at(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var d := extent().size
	var stands := has_tag("holds_liquid") or has_tag("bag") or has_tag("emits_light")
	if not stands and minf(d.x, d.z) < d.y * 0.45:
		b = b * (Basis(Vector3.BACK, PI / 2) if d.x < d.z else Basis(Vector3.RIGHT, PI / 2))
	global_transform = Transform3D(b, p - Vector3.UP * (Transform3D(b, Vector3.ZERO) * extent()).position.y)
	loose = true


## Ha algo embaixo que segure isto? Sem um meio apoiado nem dois lados, cai.
func supported() -> bool:
	var box := global_transform * extent()
	var from := box.get_center()
	from.y = box.position.y + minf(0.06, box.size.y * 0.5)
	var skip: Array[RID] = [get_rid()]
	if Events.world is City:
		skip.append_array((Events.world as City).bodies())
	var held_by := 0
	for o: Vector2 in [Vector2.ZERO, Vector2(0.4, 0.4), Vector2(-0.4, 0.4), Vector2(0.4, -0.4), Vector2(-0.4, -0.4)]:
		var at := from + Vector3(box.size.x * o.x, 0, box.size.z * o.y)
		var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * (minf(0.06, box.size.y * 0.5) + 0.05), WORLD | LOOSE | WALL)
		q.exclude = skip
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			if o == Vector2.ZERO:
				return true
			held_by += 1
	return held_by >= 2


## Parado, solto e sem apoio (a mesa quebrou, o carro saiu, tiraram o de baixo): cai.
func check_support() -> void:
	if not loose or carried or _flying or _afloat or _rolling != Vector3.ZERO or not visible or collision_layer != LOOSE or supported():
		return
	fly(Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), _middle())


## Voa ate bater; faz barulho, e barulho se ouve. `from`: ponto livre de onde saiu (os olhos de quem jogou).
## Lamina voa reta, de ponta, e crava; bola quica e se apanha; o resto roda e cai.
func fly(v: Vector3, from := global_position, by: Player = null) -> void:
	_velocity = v
	_rolling = Vector3.ZERO
	_free = from
	_stuck = 0
	_by = by
	_touched.clear()
	_through = [get_rid()]
	_afloat = null
	if Events.world is City:
		_through.append_array((Events.world as City).bodies())
	_flying = true
	loose = true
	_spin = Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7))
	if has_tag("cuts"):
		_point_along(v)
	elif has_tag("bounces"):
		_spin = v.cross(Vector3.UP).normalized() * -9.0
	collision_layer = 0
	set_physics_process(true)


## Para que lado do eixo comprido (x) fica a ponta: a mao segura perto da origem.
func _tip() -> float:
	return extent().end.x if extent().end.x > -extent().position.x else extent().position.x


func _point_along(way: Vector3) -> void:
	var x := way.normalized() * signf(_tip())
	var y := x.cross(Vector3.UP).cross(x)
	y = y.normalized() if y.length() > 0.1 else Vector3.RIGHT
	global_basis = Basis(x, y, x.cross(y))


func _physics_process(delta: float) -> void:
	if _rolling != Vector3.ZERO:
		_roll(delta)
		return
	if _afloat:
		_float(delta)
		return
	if not _flying:
		set_physics_process(false)
		return
	var pool := Water.at(global_position)
	if pool:
		_enter_water(pool)
		return
	_velocity.y -= 9.8 * delta * (0.4 if has_tag("paper") else (0.75 if has_tag("cuts") else 1.0))
	if has_tag("paper"):
		_velocity *= 1.0 - 1.6 * delta
	var to := global_position + _velocity * delta * 1.2
	if _meet_someone(to):
		return
	var q := PhysicsRayQueryParameters3D.create(global_position, to)
	q.exclude = _through
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_free = global_position
		global_position += _velocity * delta
		if has_tag("cuts"): # vira de ponta a ponta, sem sair do plano do voo
			var axis := _velocity.cross(Vector3.UP)
			global_basis = Basis(axis.normalized() if axis.length() > 0.01 else Vector3.RIGHT, -blade_spin * delta) * global_basis
		else:
			global_basis = Basis.from_euler(_spin * delta) * global_basis
		if global_position.y < -20.0:
			global_transform = home
			_land()
		return
	if (hit.normal as Vector3).is_zero_approx():
		_unstick(hit)
		return
	var speed := _velocity.length()
	if Matter.land(self, hit, _velocity):
		return
	if _sticks_in(hit, speed):
		return
	global_position = hit.position + hit.normal * 0.04
	if speed > 1.2:
		Sfx.play("bounce" if has_tag("bounces") else ("clink" if has_tag("metal") or has_tag("holds_liquid") else "thud"), global_position, -4.0)
		Events.emit_stimulus("noise", item_name, global_position, 4.0 if soft() else 9.0, self)
	_velocity = _velocity.bounce(hit.normal) * (0.62 if has_tag("bounces") else 0.28)
	if hit.normal.y > 0.7 and absf(_velocity.y) < 1.1:
		_land()


## A ponta entra em parede, madeira ou chao, se chegou de frente e com forca. Vidro, metal e porta recusam.
func _sticks_in(hit: Dictionary, speed: float) -> bool:
	var way := _velocity.normalized()
	var on := hit.collider as Node
	if not has_tag("cuts") or speed < 5.0 or -way.dot(hit.normal) < 0.4 or on is Usable or on is CharacterBody3D or on.get_parent().name.begins_with("Glass"):
		return false
	_point_along(way)
	global_position = hit.position - way * (absf(_tip()) - 0.03)
	loose = false # cravada: quem segura e a parede
	Sfx.play("stab", hit.position, -4.0)
	Events.emit_stimulus("noise", item_name, global_position, 9.0, self)
	_rest()
	return true


## O voo passa por alguem: testa as partes do corpo, nao a caixa em volta. Verdadeiro se o voo acabou ali.
func _meet_someone(to: Vector3) -> bool:
	var world := Events.world as City
	if world == null:
		return false
	# devolvida para voce: as maos vazias a apanham
	var p := world.player
	if _by == null and p.held == null and not p.hands.busy() and has_tag("bounces") and p.to_local(global_position).z < 0.1 and global_position.distance_to(p.cam.global_position) < 1.1:
		_flying = false
		set_physics_process(false)
		p.pick_up(self)
		return true
	for c in world.citizens:
		if not c.visible or _touched.has(c) or c.global_position.distance_to(global_position) > 2.6:
			continue
		var hit := c.hit_body.hit(global_position, to, 0.11 if has_tag("bounces") else 0.05)
		if hit.is_empty():
			continue
		_touched.append(c)
		var way := _velocity.normalized()
		var speed := _velocity.length()
		if has_tag("cuts") and speed > 4.0:
			c.hurt({"weapon": item_name, "cuts": true, "kind": "stab", "from": hit.point - way * 0.6, "way": way, "part": hit.part, "scale": hit.scale, "sweep": Vector3.UP, "by": _by})
			_point_along(way)
			_flying = false
			set_physics_process(false)
			c.impale(self, hit.part, hit.center, way * (absf(_tip()) - 0.07))
			return true
		if has_tag("bounces") and c.catch_ball(self):
			_flying = false
			set_physics_process(false)
			return true
		if soft():
			c.tapped(way)
			Sfx.play("bounce" if has_tag("bounces") else "take", global_position, -8.0)
		else:
			c.hurt({"weapon": item_name, "cuts": false, "kind": "throw", "from": global_position - way, "way": way, "part": hit.part, "scale": float(hit.scale) * clampf(kilos() * speed / 5.0, 0.6, 2.4), "sweep": Vector3.UP, "by": _by})
		_velocity = -_velocity * 0.22 + Vector3.UP * 0.6
		return false
	return false


## O raio nasceu dentro de algo, e dali nao ha para onde quicar: volta e cai.
func _unstick(hit: Dictionary) -> void:
	_stuck += 1
	if hit.collider is CharacterBody3D or hit.collider is AnimatableBody3D:
		_through.append(hit.rid)
		return
	global_position = _free
	_velocity = Vector3.ZERO
	if _stuck > 5:
		_land()


func _enter_water(w: Water) -> void:
	w.splash(global_position, clampf(_velocity.length() * 0.35 + kilos() * 0.3, 0.4, 4.0))
	_flying = false
	_afloat = w
	_velocity *= 0.3
	settle()
	if lit() and has_node("Light/Flame"):
		lamp().visible = false


## O leve sobe e balanca com as ondas; o pesado desce devagar e fica no fundo.
func _float(delta: float) -> void:
	if carried or collision_layer == 0 or not is_instance_valid(_afloat):
		_afloat = null
		return
	var top := _afloat.surface()
	var light := Matter.floats(self)
	if light:
		var bob := 0.012 * sin(Time.get_ticks_msec() * 0.0017 + global_position.x * 3.0)
		_velocity.y += ((top - extent().size.y * 0.35 + bob) - global_position.y) * 22.0 * delta
	else:
		_velocity.y -= 3.2 * delta
	_velocity *= 1.0 - minf(1.0, 2.4 * delta)
	var move := _velocity * delta
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.05, global_position + move + move.normalized() * 0.08, WORLD | WALL)
	q.exclude = _through
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_velocity = _velocity.slide(hit.normal) * 0.6
		if not light and (hit.normal as Vector3).y > 0.6:
			rest_at(hit.position, global_rotation.y)
			_afloat = null
			_rest()
		return
	global_position += move
	global_basis = global_basis.slerp(Basis(Vector3.UP, global_rotation.y + 0.1 * delta), minf(1.0, delta * 2.0)).orthonormalized()


func _rest() -> void:
	_flying = false
	_rolling = Vector3.ZERO
	settle()
	set_physics_process(false)
	if rootless:
		home = global_transform
		parent_home = get_parent()


func _land() -> void:
	if lit() and has_node("Light/Flame"): # caiu aceso
		Fire.spark(global_position, 0.3)
	var along := Vector3(_velocity.x, 0, _velocity.z)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 2.0)
	q.exclude = _through
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not has_tag("bounces"):
		var f := global_basis.z
		rest_at(hit.position if hit else global_position, atan2(f.x, f.z))
	elif hit:
		global_position += Vector3.UP * (hit.position.y + _radius() - _middle().y)
	_rest()
	if has_tag("bounces") and along.length() > 0.25:
		nudge(along)


func _middle() -> Vector3:
	return to_global(extent().get_center())


func _radius() -> float:
	return extent().size.y * 0.5


## Um pe encostou: corre pelo chao ate o atrito parar. Bola rola longe.
func nudge(v: Vector3) -> void:
	if _flying or _afloat or not is_inside_tree():
		return
	_rolling = Vector3(v.x, 0, v.z)
	if _rolling == Vector3.ZERO:
		return
	_shoved = true
	set_physics_process(true)


func _roll(delta: float) -> void:
	var ball := has_tag("bounces")
	if _shoved:
		_shoved = false
	else:
		_rolling = _rolling.move_toward(Vector3.ZERO, delta * (0.8 if ball else 5.0 + kilos() * 0.6))
	if _rolling.length() < 0.05:
		_rest()
		return
	var mid := _middle()
	var way := _rolling.normalized()
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(mid, mid + way * (_rolling.length() * delta + _radius() + 0.03), WORLD | WALL)
	q.exclude = _through
	var wall := space.intersect_ray(q)
	if wall:
		if _rolling.length() > 1.2:
			Sfx.play("bounce" if ball else "thud", mid, -14.0)
		if (wall.normal as Vector3).is_zero_approx():
			_rest()
			return
		_rolling = _rolling.bounce(wall.normal) * (0.6 if ball else 0.25)
		_rolling.y = 0.0
		return
	var move := _rolling * delta
	if ball:
		var turn := Basis(Vector3.UP.cross(way).normalized(), move.length() / _radius())
		global_transform = Transform3D(turn, mid - turn * mid) * global_transform
	global_position += move
	q = PhysicsRayQueryParameters3D.create(mid + move, mid + move + Vector3.DOWN * 0.6, WORLD | WALL)
	q.exclude = _through
	var ground := space.intersect_ray(q)
	if ground.is_empty(): # acabou a mesa, ou o degrau
		fly(_rolling, mid)
		return
	global_position.y += (ground.position.y + _radius() - _middle().y) if ball else (ground.position.y - (global_transform * extent()).position.y)


