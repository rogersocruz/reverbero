class_name GameMenu
extends Control
## Menu do jogo: Tab, M ou Esc abre. Duas abas: "Lugares" (viajar) e "Ajustes" (hora, musica, corpo, imagem).
## Fica fora do filtro, em resolucao nativa. Lugar novo entra por places.gd; ajuste novo, por uma linha em _build_settings().

const COLUMNS := 7
const AMBER := Color("d18f4a")
const PALE := Color("c6d0d0")
@export var card := Vector2(168, 88)
@export var fade_seconds := 0.35
var city: City
var music: Music
var filter: ShaderMaterial
var is_open := false
var travelling := false
var _cards := {}
var _refresh: Array[Callable] = [] ## poe cada controle de acordo com o jogo ao abrir
var _panel := ColorRect.new()
var _tabs := TabContainer.new()
var _black := ColorRect.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = _make_theme()
	_panel.color = Color(Color("1b2b28"), 0.93)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	_tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	_tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	_panel.add_child(_tabs)
	_build_places(_page("Lugares"))
	_build_settings(_page("Ajustes"))
	_build_sound(_page("Som"))
	_black.color = Color(Color("141f1d"), 0.0)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


func _box(color: Color, border: Color, width := 0, pad := 6.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(pad)
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var clear := Color(0, 0, 0, 0)
	for type: String in ["Button", "CheckButton"]:
		t.set_stylebox("normal", type, _box(Color("314a46"), Color("485b5d"), 1))
		t.set_stylebox("hover", type, _box(Color("3d5051"), AMBER, 1))
		t.set_stylebox("pressed", type, _box(Color("485b5d"), AMBER, 2))
		t.set_stylebox("hover_pressed", type, _box(Color("526265"), AMBER, 2))
		t.set_stylebox("focus", type, _box(clear, AMBER, 1))
		for c: String in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(c, type, PALE)
		for c: String in ["font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(c, type, Color("f0d3ae"))
	t.set_stylebox("panel", "TabContainer", _box(clear, clear, 0, 14.0))
	t.set_stylebox("tabbar_background", "TabContainer", _box(clear, clear))
	t.set_stylebox("tab_selected", "TabContainer", _box(Color("314a46"), AMBER, 2, 10.0))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color("213530"), Color("485b5d"), 1, 10.0))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color("3d5051"), AMBER, 1, 10.0))
	t.set_stylebox("tab_focus", "TabContainer", _box(clear, clear))
	t.set_font_size("font_size", "TabContainer", 19)
	t.set_stylebox("slider", "HSlider", _box(Color("485b5d"), clear, 0, 3.0))
	t.set_stylebox("grabber_area", "HSlider", _box(AMBER, clear, 0, 3.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(AMBER, clear, 0, 3.0))
	t.set_color("font_color", "Label", PALE)
	return t


## Aba com rolagem; devolve a coluna onde por as coisas.
func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	center.add_child(rows)
	return rows


func _heading(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color("8fa2a4"))
	l.add_theme_font_size_override("font_size", 15)
	parent.add_child(l)


# ---------- lugares

func _build_places(rows: VBoxContainer) -> void:
	var grid: GridContainer
	var group := ""
	for p: Dictionary in Places.LIST:
		if p.group != group:
			group = p.group
			_heading(rows, group)
			grid = GridContainer.new()
			grid.columns = COLUMNS
			grid.add_theme_constant_override("h_separation", 12)
			grid.add_theme_constant_override("v_separation", 6)
			rows.add_child(grid)
		grid.add_child(_card(p))


func _card(p: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var b := Button.new()
	b.custom_minimum_size = card
	b.clip_contents = true
	var path := Places.THUMBS + (p.id as String) + ".png"
	if ResourceLoader.exists(path):
		b.icon = load(path)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, _box(Color("314a46"), Color("485b5d") if state == "normal" else AMBER, 2, 2.0))
	b.pressed.connect(func() -> void: travel(p.id))
	b.mouse_entered.connect(b.grab_focus)
	box.add_child(b)
	var l := Label.new()
	l.text = p.title
	l.add_theme_font_size_override("font_size", 14)
	box.add_child(l)
	_cards[p.id] = b
	return box


# ---------- ajustes

func _build_settings(rows: VBoxContainer) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	rows.add_child(columns)
	var player := city.player
	var world := _column(columns, "Mundo")
	var hours := {}
	for h: String in Daylight.HOURS:
		hours[h] = Daylight.HOURS[h].title
	_choice(world, "Hora do dia", hours, 3, func() -> String: return city.hour, city.set_hour)
	var skies := {}
	for k: String in Weather.KINDS:
		skies[k] = Weather.KINDS[k].title
	_choice(world, "Tempo", skies, 4, func() -> String: return city.sky.kind, func(k: String) -> void: city.sky.become(k))
	_slider(world, "Névoa", 0.0, 3.0, 0.1, func() -> float: return city.fog.thickness, city.fog.set_thickness)
	_slider(world, "Velocidade do mundo", 0.1, 5.0, 0.1, func() -> float: return Engine.time_scale, func(v: float) -> void: Engine.time_scale = v)
	_toggle(world, "Moradores parados", func() -> bool: return city.frozen, city.freeze)
	_heading(world, "Imagem")
	_toggle(world, "Filtro de época", func() -> bool: return filter.get_shader_parameter("enabled") != false, func(on: bool) -> void: filter.set_shader_parameter("enabled", on))
	_slider(world, "Rabisco no espelho", 0.0, 1.0, 0.05, func() -> float: return Events.scribble_amount, func(v: float) -> void: Events.scribble_amount = v)
	_slider(world, "Sensibilidade do mouse", 0.3, 3.0, 0.1, func() -> float: return player.mouse_sensitivity / 0.0021, func(v: float) -> void: player.mouse_sensitivity = v * 0.0021)
	_heading(world, "Cidade")
	var line_ := HBoxContainer.new()
	world.add_child(line_)
	var seed_ := LineEdit.new()
	seed_.custom_minimum_size.x = 120
	seed_.placeholder_text = "semente"
	line_.add_child(seed_)
	_refresh.append(func() -> void: seed_.text = str(Events.run_seed))
	for q: Array in [["Gerar esta", func() -> void: new_city(seed_.text)], ["Outra qualquer", func() -> void: new_city("")]]:
		var make_ := Button.new()
		make_.text = q[0]
		make_.pressed.connect(q[1])
		line_.add_child(make_)
	var body := _column(columns, "Personagem")
	_toggle(body, "Voar", func() -> bool: return player.flying, player.set_flying)
	_toggle(body, "Atravessar paredes", func() -> bool: return player.noclip, player.set_noclip)
	_slider(body, "Velocidade", 0.5, 10.0, 0.5, func() -> float: return player.speed_scale, func(v: float) -> void: player.speed_scale = v)
	_slider(body, "Altura do pulo (m)", 0.2, 4.0, 0.05, func() -> float: return player.jump_height, func(v: float) -> void: player.jump_height = v)
	_toggle(body, "Fôlego infinito", func() -> bool: return BodyAudio.endless_air, func(on: bool) -> void: BodyAudio.endless_air = on)
	_toggle(body, "Mãos sempre à vista", func() -> bool: return player.hands.always_up, func(on: bool) -> void: player.hands.always_up = on)
	_slider(body, "Tensão", 0.0, 1.0, 0.05, func() -> float: return BodyAudio.tension, func(v: float) -> void: BodyAudio.tension = v)
	var sound := _column(columns, "Música")
	var moods := {"": "Automática"}
	for m: String in Music.MOODS:
		moods[m] = m
	_choice(sound, "O que toca", moods, 2, func() -> String: return music.choice, func(m: String) -> void: music.choice = m)
	_heading(sound, "Jogo")
	var line := HBoxContainer.new()
	sound.add_child(line)
	for b: Array in [["Tudo normal", reset], ["Continuar", toggle], ["Sair", get_tree().quit]]:
		var button := Button.new()
		button.text = b[0]
		button.pressed.connect(func() -> void: (b[1] as Callable).call())
		line.add_child(button)


## Um volume por canal; ficam guardados entre uma partida e outra.
func _build_sound(rows: VBoxContainer) -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 60)
	rows.add_child(columns)
	var parts: Array[VBoxContainer] = [_column(columns, "Tudo"), _column(columns, "Seu corpo"), _column(columns, "O mundo")]
	var where := {"Master": 0, "Music": 0, "Breath": 1, "Heart": 1, "Steps": 1, "People": 2, "Ambience": 2, "Things": 2}
	for id: String in SoundMix.CHANNELS:
		_slider(parts[where[id]], SoundMix.CHANNELS[id], 0.0, 1.5, 0.05, SoundMix.volume.bind(id), func(v: float) -> void: SoundMix.set_volume(id, v), true)
	var b := Button.new()
	b.text = "Volumes de fábrica"
	b.pressed.connect(func() -> void:
		for id: String in SoundMix.CHANNELS:
			SoundMix.set_volume(id, 1.0)
		_update())
	parts[0].add_child(b)


func _column(parent: Control, title: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.custom_minimum_size.x = 340
	c.add_theme_constant_override("separation", 9)
	parent.add_child(c)
	_heading(c, title)
	return c


func _toggle(parent: Control, text: String, read: Callable, write: Callable) -> void:
	var b := CheckButton.new()
	b.text = text
	b.toggled.connect(func(on: bool) -> void: write.call(on); _update())
	parent.add_child(b)
	_refresh.append(func() -> void: b.set_pressed_no_signal(read.call()))


func _slider(parent: Control, text: String, lo: float, hi: float, step: float, read: Callable, write: Callable, percent := false) -> void:
	var l := Label.new()
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size.y = 18
	parent.add_child(s)
	var show := func(v: float) -> void: l.text = "%s: %d%%" % [text, roundi(v * 100)] if percent else "%s: %s" % [text, String.num(v, 2)]
	s.value_changed.connect(func(v: float) -> void: write.call(v); show.call(v))
	_refresh.append(func() -> void: s.set_value_no_signal(read.call()); show.call(read.call()))


## Botoes em que so um fica aceso. `options`: id -> texto.
func _choice(parent: Control, text: String, options: Dictionary, columns: int, read: Callable, write: Callable) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	var grid := GridContainer.new()
	grid.columns = columns
	parent.add_child(grid)
	for id: String in options:
		var b := Button.new()
		b.text = options[id]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: write.call(id); _update())
		grid.add_child(b)
		_refresh.append(func() -> void: b.set_pressed_no_signal(read.call() == id))


func _update() -> void:
	for r in _refresh:
		r.call()


## Desfaz tudo o que os ajustes mudam no jogo; volume e sensibilidade sao gosto, e ficam.
func reset() -> void:
	var p := city.player
	p.set_noclip(false)
	p.set_flying(false)
	p.speed_scale = 1.0
	p.jump_height = 0.45
	p.hands.always_up = false
	Engine.time_scale = 1.0
	BodyAudio.endless_air = false
	music.choice = ""
	city.freeze(false)
	city.fog.set_thickness(1.0)
	city.set_hour("dia")
	city.sky.become("seco")
	_update()


## Recomeca com outra semente: um numero, ou uma palavra. Vazio: qualquer uma.
func new_city(text: String) -> void:
	text = text.strip_edges()
	Events.next_seed = randi() % 100000 if text == "" else (absi(text.to_int()) if text.is_valid_int() else absi(hash(text)) % 100000)
	Engine.time_scale = 1.0
	Events.talking = false
	get_tree().change_scene_to_file.call_deferred(get_tree().current_scene.scene_file_path)


# ---------- abrir e viajar

func toggle() -> void:
	if travelling or (not is_open and city.player.locked):
		return
	is_open = not is_open
	_panel.visible = is_open
	city.player.locked = is_open
	BodyAudio.holding = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED
	if is_open:
		_update()
		if _tabs.current_tab == 0:
			(_cards.get(city.where, _cards.rua) as Button).grab_focus()


## Escurece, troca de lugar, clareia.
func travel(id: String) -> void:
	if travelling or (Places.find(id).is_empty() and not id.begins_with("rua:")):
		return
	if is_open:
		toggle()
	travelling = true
	city.player.locked = true
	var t := create_tween().set_ignore_time_scale()
	t.tween_property(_black, "color:a", 1.0, fade_seconds)
	await t.finished
	await city.go(id)
	t = create_tween().set_ignore_time_scale()
	t.tween_property(_black, "color:a", 0.0, fade_seconds)
	city.player.locked = false
	travelling = false


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if (e as InputEventKey).physical_keycode in [KEY_TAB, KEY_ESCAPE]:
		if is_open or not city.player.locked:
			toggle()
			get_viewport().set_input_as_handled()
