class_name NewsPanel
extends Control
## A pagina do jornal aberta diante dos olhos. O que esta escrito vem de gazette.gd; qualquer tecla ou clique fecha.

const PAPER := Color("aeb8b5")
const INK := Color("213530")
var city: City
var is_open := false
var _page := PanelContainer.new()
var _rows := VBoxContainer.new()


static func open(item: Usable) -> void:
	Events.reading.emit(item)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.08, 0.08, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.set_content_margin_all(30)
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 14
	_page.add_theme_stylebox_override("panel", s)
	_page.custom_minimum_size = Vector2(860, 0)
	center.add_child(_page)
	_rows.add_theme_constant_override("separation", 7)
	_page.add_child(_rows)
	Events.reading.connect(_show)


func _show(item: Usable) -> void:
	# a edicao e a do dia em que se abriu pela primeira vez; depois disso o papel nao muda
	if not item.has_meta("page"):
		item.set_meta("page", Gazette.edition(Gazette.number(), city))
	_fill(item.get_meta("page"))
	Sfx.play("page", city.player.global_position + Vector3.UP, -6.0)
	is_open = true
	visible = true
	city.player.locked = true
	Events.add_fact("você", "leu", item.item_name, city.player.global_position)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	city.player.locked = false
	Sfx.play("page", city.player.global_position + Vector3.UP, -10.0)


func _fill(e: Dictionary) -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_text(_rows, Gazette.NAME, 54, true)
	_text(_rows, "%s   ·   edição %d   ·   %s" % [Gazette.MOTTO, e.number, e.sky], 14, true)
	_line(_rows)
	_text(_rows, e.lead[0], 33)
	_text(_rows, e.lead[1], 18)
	_line(_rows)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	_rows.add_child(columns)
	var sides: Array[VBoxContainer] = []
	for i in 2:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size.x = 380
		v.add_theme_constant_override("separation", 5)
		columns.add_child(v)
		sides.append(v)
	var i := 0
	for n: Array in e.notes:
		_text(sides[i % 2], (n[0] as String).to_upper(), 13)
		_text(sides[i % 2], n[1], 16)
		i += 1
	_text(sides[1], e.error, 13)
	_line(_rows)
	_text(_rows, "qualquer tecla fecha", 13, true)


func _text(parent: Control, text: String, size_: int, middle := false) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", INK)
	l.custom_minimum_size.x = 380
	if middle:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)


func _line(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size.y = 2
	parent.add_child(r)
