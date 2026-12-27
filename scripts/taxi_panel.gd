class_name TaxiPanel
extends Control
## Para onde o taxi vai: os lugares do menu e algumas esquinas da cidade. Numeros ou mouse; E ou Esc desce do carro.

var city: City
var menu: GameMenu
var is_open := false
var _car: Car
var _rows := VBoxContainer.new()
var _all: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = menu.theme
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var page := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(Color("1b2b28"), 0.92)
	s.set_content_margin_all(24)
	page.add_theme_stylebox_override("panel", s)
	center.add_child(page)
	_rows.add_theme_constant_override("separation", 8)
	page.add_child(_rows)
	Events.taxi_opened.connect(open)


func open(car: Car) -> void:
	if is_open or menu.travelling:
		return
	_car = car
	is_open = true
	visible = true
	city.player.locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_all = city.town.destinations()
	for p: Dictionary in Places.LIST:
		if p.id != city.where or city.town.reaches(city.player.global_position):
			_all.append({"id": p.id, "title": p.title, "group": p.group})
	_fill()


func _fill() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var l := Label.new()
	l.text = "Para onde?"
	l.add_theme_font_size_override("font_size", 24)
	_rows.add_child(l)
	var group := ""
	var grid: GridContainer
	for i in _all.size():
		var d := _all[i]
		if d.group != group:
			group = d.group
			var h := Label.new()
			h.text = group
			h.add_theme_color_override("font_color", Color("8fa2a4"))
			_rows.add_child(h)
			grid = GridContainer.new()
			grid.columns = 3 if group == "Ruas" else 6
			grid.add_theme_constant_override("h_separation", 8)
			_rows.add_child(grid)
		var b := Button.new()
		b.text = ("%d  %s" % [i + 1, d.title]) if i < 9 else d.title
		b.pressed.connect(choose.bind(i))
		grid.add_child(b)
	var out := Button.new()
	out.text = "E  Deixa, vou a pé"
	out.pressed.connect(close)
	_rows.add_child(out)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	city.player.locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(_car):
		_car.hailed = 1.0


func choose(i: int) -> void:
	if i < 0 or i >= _all.size() or not is_instance_valid(_car):
		return
	var to := _all[i]
	var car := _car
	close()
	car.hailed = 0.0
	city.town.ride(car, to.id, menu)


func key(code: Key) -> void:
	if code in [KEY_E, KEY_ESCAPE, KEY_Q, KEY_TAB]:
		close()
	elif code >= KEY_1 and code <= KEY_9:
		choose(int(code) - int(KEY_1))
