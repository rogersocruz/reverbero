class_name InventoryPanel
extends Control
## Inventario (tecla I): a mao, as costas, os bolsos e a mochila, em casas de 10 cm. O mundo nao para enquanto se procura.
## So desenha e arrasta; quem guarda e o jogador (player.gd) e cada lugar (pouch.gd). Fica fora do filtro, em resolucao nativa.

const AMBER := Color("d18f4a")
const PALE := Color("c6d0d0")
const DIM := Color("8fa2a4")
const ICON := 56 ## pixels por casa no desenho do objeto
const HELP := "arraste para mover  ·  R gira  ·  clique direito leva à mão ou guarda  ·  roda do mouse folheia a pilha  ·  arraste para fora larga  ·  I fecha"
var city: City
var talk: TalkPanel
var filter: ShaderMaterial
var is_open := false
var _cell := 60.0
var _panel := Rect2()
var _zones: Array[Dictionary] = [] ## {kind: hand/back/pouch, title, rect, pouch}
var _side := Rect2() ## onde se olha de perto
var _icons := {} ## objeto -> SubViewport com ele dentro
var _big := TextureRect.new()
var _chosen: Usable
var _press := Vector2.INF
var _drag := {} ## {items, turned, grab (fracao da caixa), moved}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.material = filter
	add_child(_big)


func toggle() -> void:
	var p := city.player
	if not is_open and (p.locked or p.hands.busy() or talk.who):
		return
	is_open = not is_open
	visible = is_open
	p.locked = is_open
	BodyAudio.holding = false
	_drag = {}
	_press = Vector2.INF
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED
	Sfx.play("take", p.global_position + Vector3.UP, -14.0)
	_chosen = p.held if is_open else null
	for v: SubViewport in _icons.values():
		v.queue_free()
	_icons.clear()


func _process(_delta: float) -> void:
	if not is_open:
		return
	_layout()
	var photo := _chosen as Photo
	_big.visible = photo != null
	if photo:
		var w := _side.size.x
		_big.texture = photo.picture
		_big.position = _side.position + Vector2(w * 0.06, w * 0.06)
		_big.size = Vector2.ONE * w * 0.88
		_big.modulate.a = smoothstep(0.05, 0.8, photo.develop)
	queue_redraw()


func _layout() -> void:
	var p := city.player
	var c := floorf(minf(size.x / 17.5, size.y / 9.2))
	_cell = c
	_panel = Rect2(((size - Vector2(16.0, 8.2) * c) / 2.0).floor(), Vector2(16.0, 8.2) * c)
	var o := _panel.position + Vector2(0.6, 1.1) * c
	_zones = [
		{"kind": "hand", "title": "na mão", "rect": Rect2(o, Vector2(3, 2.6) * c)},
		{"kind": "back", "title": "nas costas", "rect": Rect2(o + Vector2(0, 3.4) * c, Vector2(3, 2.6) * c)},
	]
	for i in p.pockets.size():
		_zones.append({"kind": "pouch", "title": p.pockets[i].title, "pouch": p.pockets[i], "rect": Rect2(o + Vector2(3.8, 3.4 * i) * c, Vector2(p.pockets[i].grid) * c)})
	if p.bag:
		_zones.append({"kind": "pouch", "title": p.bag.pouch.title, "pouch": p.bag.pouch, "rect": Rect2(o + Vector2(6.0, 0) * c, Vector2(p.bag.pouch.grid) * c)})
	_side = Rect2(o + Vector2(10.8, 0) * c, Vector2(4.0, 6.0) * c)


# ---------- o que esta sob o mouse

func _zone_at(at: Vector2) -> Dictionary:
	for z in _zones:
		if (z.rect as Rect2).has_point(at):
			return z
	return {}


## Os objetos sob o ponto: uma pilha inteira, ou um so.
func _pile_at(at: Vector2) -> Dictionary:
	var z := _zone_at(at)
	if z.is_empty():
		return {}
	if z.kind == "pouch":
		return (z.pouch as Pouch).entry_at(Vector2i(((at - (z.rect as Rect2).position) / _cell).floor()))
	var one: Usable = city.player.held if z.kind == "hand" else city.player.bag
	return {"items": [one], "at": Vector2i.ZERO, "turned": false} if one else {}


## Leva a mao; se ja esta nela, guarda.
func _quick(item: Usable) -> void:
	if item == city.player.held:
		city.player.stash()
	else:
		city.player.equip(item)


func _release(at: Vector2) -> void:
	var p := city.player
	var items: Array = _drag.items
	var top := items[-1] as Usable
	var z := _zone_at(at)
	if z.is_empty():
		if not _panel.has_point(at):
			for i: Usable in items.duplicate():
				if i == p.held:
					p.drop()
				else:
					p.set_down(i, 0.06 if items.size() > 1 else 0.0)
			Sfx.play("place", p.global_position, -12.0)
			_chosen = null
	elif z.kind == "hand":
		p.equip(top)
	elif z.kind == "back":
		if top.has_tag("bag") and top == p.held:
			p.wear()
	else:
		p.store_at(items, z.pouch, _target_cell(z, at), _drag.turned)


## Casa onde ficaria o canto do que se arrasta.
func _target_cell(z: Dictionary, at: Vector2) -> Vector2i:
	var span := Vector2(Pouch.cells(_drag.items[0], _drag.turned))
	return Vector2i(((at - (z.rect as Rect2).position) / _cell - span * (_drag.grab as Vector2)).round())


func _gui_input(e: InputEvent) -> void:
	if not is_open:
		return
	if e is InputEventMouseMotion and _press != Vector2.INF and not _drag.is_empty():
		if e.position.distance_to(_press) > 6.0:
			_drag.moved = true
	elif e is InputEventMouseButton:
		var pile := _pile_at(e.position)
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			_chosen = pile.items[-1] if not pile.is_empty() else null
			if pile.is_empty() or city.player.hands.busy():
				return
			_press = e.position
			var grab := Vector2(0.5, 0.5)
			var z := _zone_at(e.position)
			if z.kind == "pouch":
				grab = ((e.position - (z.rect as Rect2).position) / _cell - Vector2(pile.at)) / Vector2(Pouch.cells(_chosen, pile.turned))
			_drag = {"items": pile.items, "turned": pile.turned, "grab": grab, "moved": false}
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if not _drag.is_empty() and _drag.moved:
				_release(e.position)
			_drag = {}
			_press = Vector2.INF
		elif not e.pressed or pile.is_empty() or not _drag.is_empty():
			return
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_chosen = pile.items[-1]
			_quick(_chosen)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if (pile.items as Array).size() > 1:
				(_zone_at(e.position).pouch as Pouch).flip(pile, 1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				Sfx.play("page", city.player.global_position + Vector3.UP, -16.0)
			_chosen = pile.items[-1]


func _input(e: InputEvent) -> void:
	if not is_open or not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k := (e as InputEventKey).physical_keycode
	if k == KEY_R and not _drag.is_empty():
		_drag.turned = not _drag.turned
		var g: Vector2 = _drag.grab
		_drag.grab = Vector2(g.y, g.x)
	elif k in [KEY_I, KEY_ESCAPE, KEY_TAB]:
		toggle()
	elif k == KEY_F11:
		return
	get_viewport().set_input_as_handled()


# ---------- desenho

func _draw() -> void:
	draw_rect(_panel, Color(Color("1b2b28"), 0.9))
	draw_rect(_panel, Color("485b5d"), false, 1.0)
	var font := get_theme_default_font()
	var small := int(_cell * 0.24)
	var mouse := get_local_mouse_position()
	var p := city.player
	var dragging: bool = not _drag.is_empty() and _drag.moved
	for z in _zones:
		var r: Rect2 = z.rect
		draw_string(font, r.position + Vector2(0, -_cell * 0.14), z.title, HORIZONTAL_ALIGNMENT_LEFT, -1, small, DIM)
		draw_rect(r, Color("213530"))
		if z.kind == "pouch":
			var pouch: Pouch = z.pouch
			for x in range(1, pouch.grid.x):
				draw_line(r.position + Vector2(x * _cell, 0), r.position + Vector2(x * _cell, r.size.y), Color("314a46"), 1.0)
			for y in range(1, pouch.grid.y):
				draw_line(r.position + Vector2(0, y * _cell), r.position + Vector2(r.size.x, y * _cell), Color("314a46"), 1.0)
			for e in pouch.entries:
				var span := Vector2(Pouch.cells(e.items[0], e.turned)) * _cell
				_tile(Rect2(r.position + Vector2(e.at) * _cell, span), e.items, e.turned, dragging and _drag.items == e.items)
		else:
			var one: Usable = p.held if z.kind == "hand" else p.bag
			if one:
				_tile(r, [one], false, dragging and _drag.items[0] == one)
		draw_rect(r, Color("596b6f"), false, 1.0)
	if p.bag == null:
		draw_string(font, _panel.position + Vector2(6.6, 1.1 - 0.14) * _cell, "sem mochila, só os bolsos", HORIZONTAL_ALIGNMENT_LEFT, -1, small, DIM)
	if dragging:
		_draw_drag(mouse)
	_draw_side(font, small)
	draw_string(font, _panel.position + Vector2(0.6 * _cell, _panel.size.y - _cell * 0.3), HELP, HORIZONTAL_ALIGNMENT_LEFT, _panel.size.x - 1.2 * _cell, int(_cell * 0.21), DIM)


func _draw_drag(mouse: Vector2) -> void:
	var item := _drag.items[-1] as Usable
	var cells := Vector2(Pouch.cells(item, _drag.turned))
	var z := _zone_at(mouse)
	if not z.is_empty() and z.kind == "pouch":
		var at := _target_cell(z, mouse)
		var ok := (z.pouch as Pouch).can_place(_drag.items, at, _drag.turned)
		var r := Rect2((z.rect as Rect2).position + Vector2(at) * _cell, cells * _cell).intersection(z.rect)
		draw_rect(r, Color(AMBER, 0.35) if ok else Color(0.04, 0.06, 0.06, 0.7))
	_icon(Rect2(mouse - cells * _cell * (_drag.grab as Vector2), cells * _cell), item, _drag.turned, 0.85)


## Um objeto na sua casa. Pilha: folhas por baixo e o numero delas.
func _tile(r: Rect2, items: Array, turned: bool, ghost: bool) -> void:
	var top := items[-1] as Usable
	if items.has(_chosen) and _chosen != top:
		_chosen = top
	draw_rect(r.grow(-2.0), Color("3d5051") if top != _chosen else Color("485b5d"))
	if top == _chosen:
		draw_rect(r.grow(-2.0), AMBER, false, 2.0)
	for i in mini(items.size() - 1, 3):
		var k := float(mini(items.size() - 1, 3) - i)
		_icon(Rect2(r.position + Vector2(k, k) * _cell * 0.035, r.size), items[-2 - int(k) + 1], turned, 0.25 if ghost else 0.8)
	_icon(r, top, turned, 0.25 if ghost else 1.0)
	if items.size() > 1:
		var font := get_theme_default_font()
		var s := int(_cell * 0.26)
		var at := r.end - Vector2(_cell * 0.42, _cell * 0.1)
		draw_string_outline(font, at, str(items.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, s, 6, Color("141f1d"))
		draw_string(font, at, str(items.size()), HORIZONTAL_ALIGNMENT_LEFT, -1, s, PALE)


func _icon(r: Rect2, item: Usable, turned: bool, alpha: float) -> void:
	var t := _picture_of(item).get_texture()
	var natural := Vector2(_span(item))
	var box := Vector2(r.size.y, r.size.x) if turned else r.size
	var s := natural * minf(box.x / natural.x, box.y / natural.y)
	draw_set_transform(r.get_center(), PI / 2 if turned else 0.0)
	draw_texture_rect(t, Rect2(-s / 2.0, s), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


## Casas do retrato: a mochila, que nao entra em grade nenhuma, fica em pe.
func _span(item: Usable) -> Vector2i:
	return Pouch.cells(item, item.has_tag("bag"))


func _draw_side(font: Font, small: int) -> void:
	if _chosen == null or not is_instance_valid(_chosen):
		return
	var w := _side.size.x
	var frame := Rect2(_side.position, Vector2(w, w * (1.2 if _chosen is Photo else 1.0)))
	draw_rect(frame, Color("b9beb8") if _chosen is Photo else Color("213530"))
	if _chosen is Photo:
		draw_rect(Rect2(frame.position + Vector2.ONE * w * 0.06, Vector2.ONE * w * 0.88), Color("52615c"))
	else:
		_icon(frame.grow(-_cell * 0.3), _chosen, false, 1.0)
	var c := Pouch.cells(_chosen)
	var y := frame.end.y + _cell * 0.42
	draw_string(font, Vector2(_side.position.x, y), _chosen.item_name, HORIZONTAL_ALIGNMENT_LEFT, w, int(_cell * 0.34), PALE)
	var note := "%d × %d" % [c.x, c.y]
	if _chosen.has_tag("bag"):
		note = "guarda %d × %d" % [_chosen.pouch.grid.x, _chosen.pouch.grid.y]
	draw_string(font, Vector2(_side.position.x, y + _cell * 0.36), note, HORIZONTAL_ALIGNMENT_LEFT, w, small, DIM)


## Retrato do proprio objeto, em escala: o eixo mais comprido deitado, visto pelo lado mais fino.
func _picture_of(item: Usable) -> SubViewport:
	if _icons.has(item):
		return _icons[item]
	var c := _span(item)
	var v := SubViewport.new()
	v.size = c * ICON
	v.own_world_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS # so existem com o painel aberto
	add_child(v)
	_icons[item] = v
	var box := item.extent()
	var d := box.size
	var thin := d.min_axis_index()
	# (direita, cima) no espaco do objeto; o que e quadrado fica em pe, como se ve
	var up := Vector3.FORWARD if thin == Vector3.AXIS_Y and d.y < 0.5 * d[d.max_axis_index()] else Vector3.UP
	var right := Vector3.BACK if thin == Vector3.AXIS_X and up == Vector3.UP else Vector3.RIGHT
	if c.x > c.y and absf(d.dot(up)) > absf(d.dot(right)):
		var was := right
		right = up
		up = -was
	var look := Basis(right, up, right.cross(up)).transposed()
	var holder := Node3D.new()
	var fit := minf(1.0, 0.94 * minf(c.x * Pouch.CELL / absf(d.dot(right)), c.y * Pouch.CELL / absf(d.dot(up))))
	holder.transform = Transform3D(look.scaled(Vector3.ONE * fit), -(look * box.get_center()) * fit)
	v.add_child(holder)
	for n in item.get_children():
		if n is Node3D and not (n is CollisionShape3D or n is Pouch or n is Light3D or n is Usable):
			holder.add_child(n.duplicate())
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = c.y * Pouch.CELL
	cam.position.z = 2.0
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9fb0b0")
	env.ambient_light_energy = 0.65
	cam.environment = env
	v.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color("dfe6e2")
	sun.light_energy = 0.9
	v.add_child(sun)
	return v
