extends Control
## Monta a tela: mundo em baixa resolucao -> filtro -> rabisco e texto em resolucao nativa.

@export var game_size := Vector2i(480, 270)
var vp := SubViewport.new()
var city: City
var _screen := TextureRect.new()
var _scribble := Scribble.new()
var _text := Label.new()
var _debug := Label.new()
var music := Music.new()
var console := Console.new()
var menu := GameMenu.new()
var inventory := InventoryPanel.new()
var _dot := ColorRect.new()
var talk := TalkPanel.new()
var breath := BreathBar.new()
var life := LifeBar.new()
var ending := Ending.new()
var keys := KeyHints.new()
var news := NewsPanel.new()
var taxi := TaxiPanel.new()
var map := MapPanel.new()
var _lens := ColorRect.new() ## o escuro em volta do binoculo
var _hint := Label.new() ## o que E faz agora
var _mat := ShaderMaterial.new()


func _ready() -> void:
	Events.facts.clear()
	Events.run_seed = Events.next_seed if Events.next_seed >= 0 else randi() % 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed=") and Events.next_seed < 0:
			Events.run_seed = int(a.trim_prefix("--seed="))
	vp.size = game_size
	vp.own_world_3d = true
	vp.audio_listener_enable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	city = load("res://scenes/world.tscn").instantiate()
	vp.add_child(city)
	_mat.shader = load("res://shaders/ps2_filter.gdshader")
	_screen.texture = vp.get_texture()
	_screen.material = _mat
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_screen)
	_scribble.clip_contents = true
	_scribble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scribble.player = city.player
	_scribble.mirror = city.find_child("Mirror")
	_scribble.game_size = game_size
	add_child(_scribble)
	var lens := ShaderMaterial.new()
	lens.shader = load("res://shaders/lens.gdshader")
	_lens.material = lens
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.visible = false
	add_child(_lens)
	_dot.size = Vector2(3, 3)
	add_child(_dot)
	for l: Label in [_text, _debug, _hint]:
		l.add_theme_color_override("font_color", Color("b9c4c4"))
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.08))
		l.add_theme_constant_override("outline_size", 6)
		add_child(l)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 24)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color("8fa2a4"))
	_debug.visible = false
	add_child(talk)
	add_child(breath)
	life.player = city.player
	add_child(life)
	city.player.vitals.died.connect(ending.close)
	Events.spoke.connect(_on_spoke)
	music.city = city
	add_child(music)
	menu.city = city
	menu.music = music
	menu.filter = _mat
	add_child(menu)
	inventory.city = city
	inventory.talk = talk
	inventory.filter = _mat
	add_child(inventory)
	keys.city = city
	keys.talk = talk
	keys.inventory = inventory
	add_child(keys)
	map.city = city
	add_child(map)
	news.city = city
	add_child(news)
	taxi.city = city
	taxi.menu = menu
	add_child(taxi)
	move_child(menu, -1)
	add_child(ending)
	console.city = city
	console.inventory = inventory
	console.menu = menu
	console.music = music
	add_child(console)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--smoke" in OS.get_cmdline_user_args():
		add_child(load("res://tools/smoke.gd").new())


func _process(_d: float) -> void:
	var s := size
	var k := minf(s.x / game_size.x, s.y / game_size.y)
	var r := Rect2((s - Vector2(game_size) * k) / 2.0, Vector2(game_size) * k)
	_screen.position = r.position
	_screen.size = r.size
	_scribble.view_rect = r
	_dot.position = r.get_center() - Vector2(1, 1)
	var t := city.player.target()
	var verb := "" if talk.who or city.player.locked else _verb(t)
	_hint.text = verb
	keys.size = s
	keys.update_rows(verb.trim_prefix("E  ") if verb.begins_with("E") else "")
	var glass := city.player.zoom if city.player.held and not city.player.held.has_tag("shoots") else 0.0
	_lens.visible = glass > 0.01
	_lens.position = r.position
	_lens.size = r.size
	(_lens.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.3, 1.0, glass))
	(_lens.material as ShaderMaterial).set_shader_parameter("frame", city.player.held != null and city.player.held.has_tag("takes_photos"))
	(_lens.material as ShaderMaterial).set_shader_parameter("aspect", r.size.x / maxf(r.size.y, 1.0))
	_hint.position = Vector2(0, r.get_center().y + 26)
	_hint.size = Vector2(s.x, 24)
	talk.position = Vector2(minf(r.position.x + r.size.x * 0.66, s.x - keys.room() - talk.size.x - 24.0), r.get_center().y - 40)
	breath.position = Vector2(r.position.x + 28, r.end.y - 34)
	life.position = breath.position - Vector2(0, 38)
	_sense()
	_dot.color = Color(0.72, 0.77, 0.77, 0.9 if t is Usable or t is Citizen or t is Car or city.player.aiming else 0.22)
	_text.position = Vector2(0, s.y * 0.84)
	_text.size = Vector2(s.x, 40)
	if _debug.visible:
		_debug.text = "seed %d\nfps %d\ntensao %.2f\nhabituacao %.2f\nar %.2f\nrabisco %.2f\n" % [Events.run_seed, Engine.get_frames_per_second(), BodyAudio.tension, BodyAudio.habituation, BodyAudio.air, Events.scribble_amount]
		for f in Events.facts.slice(-6):
			_debug.text += "%s %s %s\n" % [f.who, f.did, f.what]


## O que o corpo faz com a vista: a ferida fecha as bordas, a bebida desmancha, a cocaina afia, a falta treme.
func _sense() -> void:
	var p := city.player
	var hurt := smoothstep(0.45, 0.0, p.vitals.health)
	_mat.set_shader_parameter("wound", clampf(hurt + p.vitals.flash * 0.6, 0.0, 1.0))
	_mat.set_shader_parameter("dark", smoothstep(0.0, 1.0, p.against) * 0.45)
	_mat.set_shader_parameter("sway", p.habit.drunk())
	_mat.set_shader_parameter("rush", p.habit.rush())
	_mat.set_shader_parameter("lack", float(p.habit.worst()[1]))
	_mat.set_shader_parameter("beat", BodyAudio.chest)


## O verbo vem da etiqueta do que esta na mira.
func _verb(t: Node) -> String:
	if city.player.car:
		return "E  sair do carro" if city.player.car.player_drives() and absf(city.player.car.speed) < 3.0 else ""
	if t is Car:
		var v := (t as Car).verb()
		return "" if v == "" else "E  " + v
	if t is Animal:
		return "" if (t as Animal).verb() == "" else "E  " + (t as Animal).verb()
	if city.player.seat:
		return "" if t is Citizen else "E  levantar"
	if t is Citizen:
		return "" if (t as Citizen).state in Citizen.BUSY else ("E  conversar" + (" com " + (t as Citizen).called() if (t as Citizen).known > 0 else ""))
	if not t is Usable:
		return _held_verb()
	var u := t as Usable
	for v: Array in [["portable", "pegar "], ["door", "fechar " if u is Fixture and (u as Fixture).on else "abrir "], ["opens", "fechar " if u is Fixture and (u as Fixture).on else "abrir "], ["water", "encher " if city.player.held and city.player.held.has_tag("holds_liquid") else "abrir "], ["sit", "sentar"], ["switch", "luz"], ["plays", "ligar ou desligar "], ["emits_sound", "mudar canal da "]]:
		if u.has_tag(v[0]):
			return "E  " + v[1] + ("" if v[0] in ["sit", "switch"] else (city.player.held.item_name if v[1] == "encher " else u.item_name))
	return ""


## Sem nada na mira, o que R faz com o que esta na mao.
func _held_verb() -> String:
	var p := city.player
	if p.held == null or p.hands.busy() or p.aiming:
		return ""
	if p.held.has_tag("shoots"):
		return "R  recarregar" if p.held.left == 0 else ""
	var u := Uses.label(p.held, p)
	return "" if u == "" else "clique  " + u


func _on_spoke(text: String, seconds: float) -> void:
	_text.text = text
	await get_tree().create_timer(seconds).timeout
	if _text.text == text:
		_text.text = ""


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed: # soltar vale sempre, mesmo com um painel aberto
		if e.button_index == MOUSE_BUTTON_LEFT:
			city.player.using = false
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			city.player.secondary(false)
	if console.is_open or menu.is_open or inventory.is_open:
		return
	if map.is_open:
		map.handle(e)
		get_viewport().set_input_as_handled()
		return
	if news.is_open:
		if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed):
			news.close()
			get_viewport().set_input_as_handled()
		return
	if taxi.is_open:
		if e is InputEventKey and e.pressed and not e.echo:
			taxi.key(e.physical_keycode)
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		city.player.look(e.relative)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			city.player.using = true
			city.player.primary()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		city.player.secondary(true)
	elif e is InputEventKey and e.pressed and not e.echo:
		if talk.key(e.physical_keycode):
			return
		match e.physical_keycode:
			KEY_R: city.player.use_held()
			KEY_SPACE: city.player.jump()
			KEY_E: city.player.interact()
			KEY_Q: city.player.drop()
			KEY_Z:
				if city.player.smoking and not city.player.locked:
					city.player.smoking.act()
			KEY_B: city.player.stash()
			KEY_I: inventory.toggle()
			KEY_M: map.toggle()
			KEY_N: map.shown = not map.shown
			KEY_H: keys.shown = not keys.shown
			KEY_F1: _mat.set_shader_parameter("enabled", _mat.get_shader_parameter("enabled") == false)
			KEY_F3: _debug.visible = not _debug.visible
			KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_T: BodyAudio.startle(BodyAudio.tension + 0.2)
			KEY_G: BodyAudio.tension = maxf(0.0, BodyAudio.tension - 0.2)
