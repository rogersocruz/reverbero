class_name Scribble
extends Control
## Rabisco sobre o rosto refletido. Desenhado em resolucao nativa, FORA do filtro de pixel.

@export var redraw_seconds := 0.11
var mirror: Mirror
var player: Player
var eye: Camera3D ## de quem e a vista; vazio = os olhos do jogador
var view_rect: Rect2
var game_size: Vector2
var _t := 0.0
var _seed := 0
var _center := Vector2.ZERO
var _radius := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t > redraw_seconds:
		_t = 0.0
		_seed += 1
	visible = _update_target()
	if visible:
		queue_redraw()


func _camera() -> Camera3D:
	return eye if eye else player.cam


func _to_screen(p: Vector3) -> Vector2:
	return view_rect.position + _camera().unproject_position(p) / game_size * view_rect.size


func _update_target() -> bool:
	if mirror == null:
		return false
	var cam := _camera()
	var from := mirror.to_local(cam.global_position)
	if from.z < 0.05 or from.length() > 9.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, mirror.to_global(Vector3(0, 0, 0.06)))
	q.exclude = [player.get_rid()]
	if player.get_world_3d().direct_space_state.intersect_ray(q):
		return false
	var lo := Vector2(INF, INF)
	var hi := -lo
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var w := mirror.to_global(Vector3(c.x * mirror.glass.x, c.y * mirror.glass.y, 0) * 0.5)
		if cam.is_position_behind(w):
			return false
		var s := _to_screen(w)
		lo = lo.min(s)
		hi = hi.max(s)
	position = lo
	size = hi - lo
	var face := mirror.reflect_point(player.face())
	if cam.is_position_behind(face):
		return false
	_center = _to_screen(face) - lo
	_radius = (_to_screen(face + cam.global_basis.y * 0.17) - lo).distance_to(_center)
	return true


func _draw() -> void:
	var r := RandomNumberGenerator.new()
	var amount := Events.scribble_amount
	# camada lenta (o grosso do rabisco quase nao muda) + camada viva
	for layer in 2:
		r.seed = 11 + (_seed / 9 if layer == 0 else _seed * 7919)
		var n := int((19.0 if layer == 0 else 9.0) * (0.35 + amount))
		for i in n:
			var pts := PackedVector2Array()
			var focus := Vector2.ZERO
			var pick := r.randf()
			if pick < 0.38:
				focus = Vector2((-0.33 if r.randf() < 0.5 else 0.33), -0.12)
			elif pick < 0.62:
				focus = Vector2(0, 0.45)
			var spread := 0.34 if pick < 0.62 else 0.95
			var a := r.randf() * TAU
			var p := focus + Vector2(r.randfn(0, 0.2), r.randfn(0, 0.22))
			for k in r.randi_range(5, 10):
				a += r.randf_range(1.7, 3.9)
				p = p.lerp(focus + Vector2(cos(a) * 0.82, sin(a)) * spread * r.randf_range(0.5, 1.25), 0.85)
				pts.append(_center + p * _radius)
			draw_polyline(_smooth(pts), Color(0.015, 0.02, 0.02, 0.94), r.randf_range(0.9, 1.7), true)
		# riscos soltos que escapam do rosto
		for i in int(7 * (0.3 + amount)):
			var a := r.randf() * TAU
			var d := Vector2(cos(a), sin(a))
			var t := Vector2(-d.y, d.x) * r.randf_range(-0.9, 0.9)
			draw_polyline(_smooth(PackedVector2Array([_center - (d * 0.5 + t) * _radius, _center + (d * 0.5 - t) * _radius, _center + (d * r.randf_range(1.2, 1.7) - t * 0.4) * _radius, _center + (d * r.randf_range(0.7, 1.1) + t) * _radius])), Color(0.015, 0.02, 0.02, 0.9), r.randf_range(0.9, 1.6), true)


func _smooth(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a := p[maxi(i - 1, 0)]
		var d := p[mini(i + 2, p.size() - 1)]
		for s in 5:
			out.append(p[i].cubic_interpolate(p[i + 1], a, d, s / 5.0))
	return out
