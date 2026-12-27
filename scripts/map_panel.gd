class_name MapPanel
extends Control
## O mapa. Pequeno, no canto de baixo a direita (N esconde), e aberto na tela toda (M): arrasta-se, a roda aproxima, e um clique
## num local o marca. Ele sabe da cidade inteira, porque pergunta a semente (town.kind_of, landmarks.gd), sem montar quadra nenhuma.

const PALE := Color("c6d0d0")
const DIM := Color("8fa2a4")
const AMBER := Color("d18f4a")
const STREET := Color("3d5051")
const PAPER := Color("1b2b28")
const BLOCK := {"predios": Color("596b6f"), "casas": Color("68797d"), "feira": Color("7f8d8c"), "parque": Color("4f6a58"), "piscina": Color("596b6f")}
const SITE := Color("9fadab") ## quadra que tem um local
const SAND := Color("a9b3a8")
const WATER := Color("7fa0a6")
@export var shown := true ## o pequeno
@export var side := 208.0 ## px
@export var small_scale := 0.62 ## px por metro
var city: City
var is_open := false
var mark: Dictionary = {} ## local marcado: {title, pos}
var _zoom := 1.5
var _middle := Vector2.ZERO ## metros, no meio da tela
var _drag := false
var _moved := 0.0
var _list: Array[Dictionary] = []
var _rows: Array[Rect2] = []
var _hover := -1
var _stale := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_stale -= delta
	visible = is_open or (shown and city.place == null)
	if visible and (is_open or _stale <= 0.0): # o pequeno nao precisa de todo quadro
		_stale = 0.1
		queue_redraw()
	if not mark.is_empty() and city.place == null and city.player.global_position.distance_to(mark.pos) < 30.0:
		Events.spoke.emit(mark.title, 2.0)
		mark = {}


func toggle() -> void:
	if is_open:
		is_open = false
		city.player.locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if city.place:
		Events.spoke.emit("Aqui não tem mapa.", 1.6)
		return
	if city.player.locked:
		return
	is_open = true
	city.player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("page", city.player.global_position + Vector3.UP, -8.0)
	_middle = _flat(city.player.global_position)
	if _middle.x < 71.0: # do beco, a cidade fica toda a direita
		_middle.x += size.x * 0.22 / _zoom
	var here := city.town.cell_of(city.player.global_position)
	here = Town.clamped(here)
	_list = city.town.marks.around(here, 6)
	_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _far(a) < _far(b))
	_list = _list.slice(0, 15)
	_list.append(_beach())
	_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _far(a) < _far(b))


func _far(e: Dictionary) -> float:
	return _site_at(e).distance_to(_flat(city.player.global_position))


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## A praia nao e uma quadra: e uma faixa na costa sul.
func _beach() -> Dictionary:
	return {"kind": "praia", "title": "Praia", "cell": Shore.beach()}


func _strand() -> Rect2:
	return Rect2(_flat(city.town.corner(Shore.beach())) + Vector2(0, Town.ROAD), Vector2(Town.S * Shore.BEACH, 20.0))


func _site_at(e: Dictionary) -> Vector2:
	if e.kind == "praia":
		return _strand().get_center()
	return _flat(city.town.corner(e.cell)) + Vector2.ONE * (Town.ROAD + 25.5)


func mark_site(e: Dictionary) -> void:
	var p := _site_at(e)
	if not mark.is_empty() and (mark.pos as Vector3).is_equal_approx(Vector3(p.x, 0, p.y)):
		mark = {}
	else:
		mark = {"title": e.title, "pos": Vector3(p.x, 0, p.y)}


## Tudo o que acontece com o mapa aberto passa por aqui (main.gd).
func handle(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in [KEY_M, KEY_ESCAPE, KEY_E, KEY_TAB]:
			toggle()
		elif e.physical_keycode == KEY_SPACE:
			_middle = _flat(city.player.global_position)
	elif e is InputEventMouseMotion:
		_hover = _row_at(e.position)
		if _drag:
			_middle -= e.relative / _zoom
			_moved += e.relative.length()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom = minf(5.0, _zoom * 1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom = maxf(0.26, _zoom / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = _row_at(e.position) < 0
				_moved = 0.0
				if not _drag:
					mark_site(_list[_row_at(e.position)])
					_middle = _site_at(_list[_row_at(e.position)])
			else:
				if _drag and _moved < 5.0:
					var p: Vector2 = _middle + (e.position - size / 2.0) / _zoom
					var s := city.town.marks.at(city.town.cell_of(Vector3(p.x, 0, p.y)))
					if _strand().grow(6.0).has_point(p):
						s = _beach()
					if not s.is_empty():
						mark_site(s)
				_drag = false


func _row_at(p: Vector2) -> int:
	for i in _rows.size():
		if _rows[i].has_point(p):
			return i
	return -1


func _draw() -> void:
	if is_open:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		_map(Rect2(Vector2.ZERO, size), _middle, _zoom, true)
		_legend()
	else:
		var r := Rect2(size.x - side - 10.0, size.y - side - 10.0, side, side)
		draw_rect(r, Color(PAPER, 0.88))
		_map(r, _flat(city.player.global_position), small_scale, false)
		draw_rect(r, Color("596b6f"), false, 1.5)
		var font := get_theme_default_font()
		draw_rect(Rect2(r.position.x, r.end.y - 24, r.size.x, 24), Color(PAPER, 0.85))
		_text(font, r.position + Vector2(7, r.size.y - 8), city.town.place_name(city.player.global_position), 13, PALE)


func _map(r: Rect2, middle: Vector2, k: float, big: bool) -> void:
	var to := func(p: Vector2) -> Vector2: return r.get_center() + (p - middle) * k
	var half := r.size / 2.0 / k
	var town := city.town
	var font := get_theme_default_font()
	# o beco e a praca, onde tudo comeca
	_fill(r, to.call(Vector2(-21, 6)), to.call(Vector2(71, 17.4)), STREET)
	var plaza: Vector2 = to.call(_flat(City.PLAZA))
	if r.grow(-23.0 * k).has_point(plaza):
		draw_circle(plaza, 22.0 * k, STREET)
	_fill(r, to.call(Vector2(0, 0)), to.call(Vector2(7.2, 5.9)), AMBER)
	var a := town.cell_of(Vector3(middle.x - half.x, 0, middle.y - half.y))
	var b := town.cell_of(Vector3(middle.x + half.x, 0, middle.y + half.y))
	var sites: Array[Dictionary] = []
	# o mar em volta de tudo
	var land := Rect2(Vector2(Town.X0, Town.Z0 + Town.CITY.position.y * Town.S), Vector2(Town.CITY.size) * Town.S + Vector2.ONE * (Town.ROAD + Shore.DECK))
	_fill(r, to.call(Vector2(Town.X0, land.position.y - 4000.0)), to.call(Vector2(land.end.x + 4000.0, land.end.y + 4000.0)), Color("263c42"))
	_fill(r, to.call(land.position - Vector2(0, Shore.DECK)), to.call(land.end), STREET)
	_fill(r, to.call(_strand().position - Vector2(0, 4)), to.call(_strand().end), SAND)
	sites.append(_beach())
	for x in range(maxi(0, a.x), mini(b.x + 1, Town.CITY.end.x)):
		for y in range(maxi(a.y, Town.CITY.position.y), mini(b.y + 1, Town.CITY.end.y)):
			var c := Vector2i(x, y)
			var o := _flat(town.corner(c))
			_fill(r, to.call(o), to.call(o + Vector2.ONE * Town.S), STREET)
			var site := town.marks.at(c)
			var kind := town.kind_of(c)
			var from := o + Vector2.ONE * Town.ROAD
			_fill(r, to.call(from), to.call(o + Vector2.ONE * Town.S), BLOCK.get(kind, SITE) if site.is_empty() or kind == "parque" else SITE)
			if kind == "predios" or kind == "casas": # o miolo da quadra e vazio
				_fill(r, to.call(from + Vector2.ONE * 11), to.call(o + Vector2.ONE * (Town.S - 11)), Color("485b5d"))
			elif Landmarks.HOLES.has(kind) and kind != "banhos":
				var w: Rect2 = Landmarks.HOLES[kind]
				_fill(r, to.call(o + w.position), to.call(o + w.end), WATER)
			if not site.is_empty():
				sites.append(site)
	if big and k > 0.9:
		for x in range(maxi(0, a.x), mini(b.x, Town.CITY.end.x) + 1):
			var p: Vector2 = to.call(Vector2(Town.X0 + x * Town.S + Town.ROAD / 2, middle.y))
			draw_set_transform(Vector2(p.x + 4, 16), PI / 2)
			_text(font, Vector2.ZERO, town.street_name(0, x), 12, DIM)
			draw_set_transform(Vector2.ZERO)
		for y in range(maxi(a.y, Town.CITY.position.y), mini(b.y, Town.CITY.end.y) + 1):
			var p: Vector2 = to.call(Vector2(middle.x, Town.Z0 + y * Town.S + Town.ROAD / 2))
			_text(font, Vector2(12, p.y + 4), town.street_name(1, y), 12, DIM)
	for s in sites:
		var p: Vector2 = to.call(_site_at(s))
		if not r.grow(-4.0).has_point(p):
			continue
		_icon(s.kind, p, clampf(13.0 * k, 3.5, 22.0))
		if big and (k > 1.1 or p.distance_to(get_local_mouse_position()) < 34.0 * k): # de longe, so o nome do que esta sob o mouse
			var w := font.get_string_size(s.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_text(font, p + Vector2(-w / 2, clampf(13.0 * k, 3.5, 22.0) + 17), s.title, 14, PALE)
	if big:
		var home: Vector2 = to.call(Vector2(3.6, 3.0))
		_text(font, home + Vector2(-14, -8), "casa", 14, AMBER)
	if not mark.is_empty():
		var p: Vector2 = to.call(_flat(mark.pos))
		var inside := r.grow(-9.0)
		if not inside.has_point(p): # fora do quadro: na beira, na direcao dele
			var d := p - r.get_center()
			p = r.get_center() + d * minf(inside.size.x / 2 / maxf(absf(d.x), 0.01), inside.size.y / 2 / maxf(absf(d.y), 0.01))
			draw_circle(p, 5.0, AMBER)
		else:
			draw_arc(p, clampf(17.0 * k, 9.0, 30.0), 0, TAU, 28, AMBER, 2.5)
	# voce: uma seta
	var me: Vector2 = to.call(_flat(city.player.global_position))
	if r.has_point(me):
		var f := city.player.global_basis * Vector3.FORWARD if city.player.car == null else -city.player.car.global_basis.z
		var way := Vector2(f.x, f.z).normalized()
		var s := 9.0 if big else 7.0
		draw_colored_polygon(PackedVector2Array([me + way * s * 1.3, me + way.orthogonal() * s * 0.75 - way * s * 0.7, me - way * s * 0.3, me - way.orthogonal() * s * 0.75 - way * s * 0.7]), Color("eef2f0"))


func _fill(r: Rect2, from: Vector2, to: Vector2, color: Color) -> void:
	var q := Rect2(from, to - from).intersection(r)
	if q.has_area():
		draw_rect(q, color)


## Um desenho por tipo de local, sem letra.
func _icon(kind: String, p: Vector2, s: float) -> void:
	var ink := Color("213530")
	match kind:
		"estatua":
			draw_circle(p - Vector2(0, s * 0.55), s * 0.34, ink)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.3, -s * 0.2), p + Vector2(s * 0.3, -s * 0.2), p + Vector2(s * 0.6, s * 0.8), p + Vector2(-s * 0.6, s * 0.8)]), ink)
		"caixa":
			draw_rect(Rect2(p + Vector2(-s * 0.6, -s * 0.8), Vector2(s * 1.2, s * 0.7)), ink)
			for x: float in [-0.45, 0.0, 0.45]:
				draw_line(p + Vector2(s * x, -s * 0.1), p + Vector2(s * x, s * 0.8), ink, maxf(1.0, s * 0.14))
		"relogio":
			draw_arc(p, s * 0.7, 0, TAU, 20, ink, maxf(1.5, s * 0.16))
			draw_line(p, p - Vector2(0, s * 0.5), ink, maxf(1.0, s * 0.14))
			draw_line(p, p + Vector2(s * 0.35, s * 0.15), ink, maxf(1.0, s * 0.14))
		"biblioteca":
			for i in 3:
				draw_rect(Rect2(p + Vector2(-s * (0.8 - 0.2 * i), -s * 0.7 + s * 0.52 * i), Vector2(s * (1.6 - 0.4 * i), s * 0.36)), ink)
		"auditorio":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.8, -s * 0.7), p + Vector2(s * 0.8, -s * 0.1), p + Vector2(s * 0.8, s * 0.6), p + Vector2(-s * 0.8, s * 0.6)]), ink)
		"estacionamento":
			draw_rect(Rect2(p - Vector2.ONE * s * 0.7, Vector2.ONE * s * 1.4), ink, false, maxf(1.5, s * 0.16))
			draw_line(p + Vector2(-s * 0.7, s * 0.4), p + Vector2(s * 0.7, -s * 0.4), ink, maxf(1.0, s * 0.14))
		"estacao":
			for y: float in [-0.3, 0.3]:
				draw_line(p + Vector2(-s * 0.9, s * y), p + Vector2(s * 0.9, s * y), ink, maxf(1.0, s * 0.14))
			for x: float in [-0.6, -0.2, 0.2, 0.6]:
				draw_line(p + Vector2(s * x, -s * 0.5), p + Vector2(s * x, s * 0.5), ink, maxf(1.0, s * 0.12))
		"praia": # guarda-sol
			draw_rect(Rect2(p + Vector2(-s * 0.9, -s * 0.7), Vector2(s * 1.8, s * 0.32)), ink)
			draw_line(p - Vector2(0, s * 0.5), p + Vector2(0, s * 0.8), ink, maxf(1.5, s * 0.2))
		"banhos", "lago", "canal", "piscina":
			for y: float in [-0.35, 0.05, 0.45]:
				var wave := PackedVector2Array()
				for i in 9:
					wave.append(p + Vector2(s * (-0.8 + 0.2 * i), s * (y + 0.12 * sin(i * PI / 2))))
				draw_polyline(wave, ink, maxf(1.0, s * 0.13))
			if kind == "banhos":
				draw_rect(Rect2(p + Vector2(-s * 0.9, -s * 0.8), Vector2(s * 1.8, s * 0.2)), ink)
		"parque":
			draw_circle(p - Vector2(0, s * 0.25), s * 0.55, ink)
			draw_line(p, p + Vector2(0, s * 0.85), ink, maxf(1.5, s * 0.2))


## A lista dos locais, do mais perto ao mais longe.
func _legend() -> void:
	var font := get_theme_default_font()
	var w := 290.0
	var box := Rect2(size.x - w - 16, 16, w, 62 + _list.size() * 25.0)
	draw_rect(box, Color("213530"))
	_text(font, box.position + Vector2(14, 27), "Locais", 20, PALE)
	_rows.clear()
	for i in _list.size():
		var e := _list[i]
		var r := Rect2(box.position + Vector2(6, 38 + i * 25.0), Vector2(w - 12, 24))
		_rows.append(r)
		var p := _site_at(e)
		var on: bool = not mark.is_empty() and (mark.pos as Vector3).is_equal_approx(Vector3(p.x, 0, p.y))
		if i == _hover:
			draw_rect(r, Color("314a46"))
		_text(font, r.position + Vector2(8, 17), e.title, 15, AMBER if on else PALE)
		var far := "%d m" % int(_far(e))
		_text(font, r.position + Vector2(r.size.x - 8 - font.get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 17), far, 14, DIM)
	_text(font, Vector2(16, size.y - 16), "arrastar: mover     roda: aproximar     clique num local: marcar     Espaço: onde estou     M: fechar", 14, DIM)


func _text(font: Font, at: Vector2, t: String, px: int, color: Color) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0.05, 0.08, 0.08, 0.85))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
