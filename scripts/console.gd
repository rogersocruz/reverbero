class_name Console
extends Control
## Console de administrador. Abre com a tecla a esquerda do 1 ou F2. "ajuda" lista os comandos.

@export var enabled := true
@export var max_speed := 50.0
var city: City
var music: Music
var is_open := false
var _log := RichTextLabel.new()
var _line := LineEdit.new()
var _history: PackedStringArray = []
var _cursor := 0
var _commands := {} ## nome -> {call, help}
var _alias := {}
var menu: GameMenu
var inventory: InventoryPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Color(Color("213530"), 0.92)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_log.scroll_following = true
	_log.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_log.offset_bottom = -46.0
	_log.add_theme_color_override("default_color", Color("b9c4c4"))
	add_child(_log)
	_line.placeholder_text = "ajuda"
	_line.keep_editing_on_text_submit = true
	_line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 8)
	_line.text_submitted.connect(_on_submitted)
	add_child(_line)
	visible = false
	_add("ajuda", ["help"], "lista os comandos", _help)
	_add("voar", ["fly"], "liga/desliga o voo (espaço sobe, C desce, Shift acelera)", _fly)
	_add("atravessar", ["noclip"], "liga/desliga atravessar paredes (já liga o voo)", _noclip)
	_add("velocidade", ["speed"], "velocidade N: multiplica o andar e o voo (1 = normal)", _speed)
	_add("ir", ["tp"], "ir LUGAR, ou ir X Y Z", _go)
	_add("lugares", ["places"], "lista os lugares", func(_a: PackedStringArray) -> String: return _place_names())
	_add("posicao", ["pos"], "mostra onde você está", func(_a: PackedStringArray) -> String: return "%.2f %.2f %.2f" % [city.player.global_position.x, city.player.global_position.y, city.player.global_position.z])
	_add("tempo", ["timescale"], "tempo N: velocidade do mundo (0.1 a 10)", _time)
	_add("congelar", ["freeze"], "para/solta os moradores", _freeze)
	_add("pegar", ["give"], "pegar ITEM: põe na sua mão (sem nome, lista)", _give)
	_add("tensao", ["tension"], "tensao N: 0 a 1", _tension)
	_add("folego", ["breath"], "liga/desliga fôlego infinito", _breath)
	_add("imortal", ["god"], "liga/desliga morrer", func(_a: PackedStringArray) -> String: Vitals.mortal = not Vitals.mortal; return "imortal " + _on_off(not Vitals.mortal))
	_add("vida", ["health"], "vida N: 0 a 1", _life)
	_add("vicio", ["habit"], "vicio cigarro|alcool|cocaina N: dependencia de 0 a 1 (sem nada, zera)", _craving)
	_add("rabisco", ["scribble"], "rabisco N: 0 a 1", _scribble)
	_add("nevoa", ["fog"], "nevoa N: 0 desliga, 1 normal, até 3", _fog)
	_add("hora", ["hour"], "hora dia, tarde ou noite", _hour)
	_add("semente", ["seed"], "semente N: gera outra cidade (sem número, mostra a atual)", _seed)
	_add("esquina", ["corner"], "esquina X Y: vai para uma esquina da cidade", _corner)
	_add("local", ["site"], "local NOME: vai ao mais perto (estatua, piscina, biblioteca...)", _site)
	_add("tempo_faz", ["chuva", "weather"], "chuva seco|garoa|chuva|temporal: o tempo que faz", _sky)
	_add("jornal", ["news"], "abre o jornal de hoje", _news)
	_add("luto", ["grief"], "liga/desliga a trilha de luto, sem matar ninguém", _grief)
	_add("musica", ["music"], "musica N: volume de 0 a 1", _music)
	_add("normal", ["reset"], "desfaz tudo o que o menu e o console mudaram", _reset)
	_add("limpar", ["clear"], "limpa o console", func(_a: PackedStringArray) -> String: _log.clear(); return "")
	_add("sair", ["quit"], "fecha o jogo", func(_a: PackedStringArray) -> String: get_tree().quit(); return "")


func _add(id: String, aliases: Array, help: String, action: Callable) -> void:
	_commands[id] = {"call": action, "help": help, "alias": aliases}
	_alias[id] = id
	for a: String in aliases:
		_alias[a] = id


func _input(e: InputEvent) -> void:
	if not enabled or not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k := (e as InputEventKey).physical_keycode
	if k in [KEY_QUOTELEFT, KEY_F2] or (is_open and k == KEY_ESCAPE):
		toggle()
	elif is_open and k in [KEY_UP, KEY_DOWN] and not _history.is_empty():
		_cursor = clampi(_cursor + (-1 if k == KEY_UP else 1), 0, _history.size())
		_line.text = _history[_cursor] if _cursor < _history.size() else ""
		_line.caret_column = _line.text.length()
	else:
		return
	get_viewport().set_input_as_handled()


func toggle() -> void:
	if menu.is_open or inventory.is_open:
		return
	is_open = not is_open
	visible = is_open
	city.player.locked = is_open
	BodyAudio.holding = false
	size.y = get_viewport_rect().size.y * 0.45
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_open else Input.MOUSE_MODE_CAPTURED
	if is_open:
		_line.clear()
		_line.grab_focus()
	else:
		_line.release_focus()


func _on_submitted(text: String) -> void:
	_line.clear()
	if text.strip_edges() == "":
		return
	_history.append(text)
	_cursor = _history.size()
	_log.add_text("> " + text + "\n")
	var out := run(text)
	if out != "":
		_log.add_text(out + "\n")


## Sem acento e sem maiuscula: "tensão" e "tensao" sao o mesmo comando.
func _plain(t: String) -> String:
	t = t.to_lower()
	for pair: String in ["áa", "ãa", "âa", "ée", "êe", "íi", "óo", "ôo", "õo", "úu", "çc"]:
		t = t.replace(pair[0], pair[1])
	return t


func run(text: String) -> String:
	var words := _plain(text).replace(",", ".").split(" ", false)
	if words.is_empty():
		return ""
	if not _alias.has(words[0]):
		return "comando desconhecido: %s (digite ajuda)" % words[0]
	return _commands[_alias[words[0]]]["call"].call(words.slice(1))


## Le um numero entre lo e hi; NAN se nao vier um numero valido.
func _number(a: PackedStringArray, lo: float, hi: float) -> float:
	return clampf(a[0].to_float(), lo, hi) if a.size() > 0 and a[0].is_valid_float() else NAN


func _on_off(b: bool) -> String:
	return "ligado" if b else "desligado"


func _help(_a: PackedStringArray) -> String:
	var out: PackedStringArray = []
	for id: String in _commands:
		out.append("%s (%s): %s" % [id, _commands[id]["alias"][0], _commands[id]["help"]])
	return "\n".join(out)


func _fly(_a: PackedStringArray) -> String:
	city.player.set_flying(not city.player.flying)
	return "voo " + _on_off(city.player.flying)


func _noclip(_a: PackedStringArray) -> String:
	city.player.set_noclip(not city.player.noclip)
	return "atravessar paredes " + _on_off(city.player.noclip)


func _speed(a: PackedStringArray) -> String:
	var n := _number(a, 0.1, max_speed)
	if is_nan(n):
		return "velocidade atual: %.1f. Uso: velocidade 3" % city.player.speed_scale
	city.player.speed_scale = n
	return "velocidade %.1fx" % n


func _place_names() -> String:
	return ", ".join(PackedStringArray(Places.LIST.map(func(p: Dictionary) -> String: return p.id)))


func _go(a: PackedStringArray) -> String:
	if a.size() == 1 and not Places.find(a[0]).is_empty():
		menu.travel(a[0])
		return "ok"
	if a.size() == 3 and a[0].is_valid_float() and a[1].is_valid_float() and a[2].is_valid_float():
		var to := Vector3(a[0].to_float(), a[1].to_float(), a[2].to_float())
		city.player.velocity = Vector3.ZERO
		# dentro de um lugar, as coordenadas sao as dele
		city.player.global_position = city.place.to_global(to) if city.place else to
		return "ok"
	return "uso: ir praca, ou ir 1.5 0 8. Lugares: " + _place_names()


func _life(a: PackedStringArray) -> String:
	var n := _number(a, 0.0, 1.0)
	if is_nan(n):
		return "vida %.2f. Uso: vida 0.5" % city.player.vitals.health
	if n <= 0.0:
		toggle()
		city.player.vitals.die("console")
		return ""
	city.player.vitals.health = n
	city.player.vitals.bleeding = 0.0
	return "vida %.2f" % n


func _craving(a: PackedStringArray) -> String:
	var h := city.player.habit
	if a.is_empty():
		h.reset()
		return "sem dependência"
	for k: String in Habit.KINDS:
		if _plain(k) == a[0]:
			var n := _number(a.slice(1), 0.0, 1.0)
			if is_nan(n):
				return "%s: %.2f" % [k, h.level[k]]
			h.level[k] = n
			return "%s %.2f" % [k, n]
	return "uso: vicio cigarro 0.6"


func _fog(a: PackedStringArray) -> String:
	var n := _number(a, 0.0, 3.0)
	if is_nan(n):
		return "uso: nevoa 1"
	city.fog.set_thickness(n)
	return "névoa %.1f" % n


func _hour(a: PackedStringArray) -> String:
	if a.is_empty() or not Daylight.HOURS.has(a[0]):
		return "agora: %s. Uso: hora noite" % city.hour
	city.set_hour(a[0])
	return "hora: " + a[0]


func _seed(a: PackedStringArray) -> String:
	if a.is_empty():
		return "semente atual: %d. Uso: semente 42" % Events.run_seed
	toggle()
	menu.new_city(a[0])
	return "gerando"


func _corner(a: PackedStringArray) -> String:
	if a.size() < 2:
		return "uso: esquina 2 -1"
	menu.travel("rua:%d:%d" % [a[0].to_int(), a[1].to_int()])
	return "%s, com a %s" % [city.town.street_name(0, clampi(a[0].to_int(), 0, Town.CITY.end.x - 1)), city.town.street_name(1, clampi(a[1].to_int(), Town.CITY.position.y, Town.CITY.end.y - 1))]


func _site(a: PackedStringArray) -> String:
	var here := city.town.cell_of(city.player.global_position) if city.place == null else Vector2i.ZERO
	here = Town.clamped(here)
	var near := city.town.marks.around(here, 12)
	near.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return ((p.cell as Vector2i) - here).length_squared() < ((q.cell as Vector2i) - here).length_squared())
	for e in near:
		if a.size() > 0 and e.kind == a[0]:
			menu.travel("rua:%d:%d" % [e.cell.x, e.cell.y])
			return e.title
	return "uso: local estatua. Há: " + ", ".join(Landmarks.KINDS.keys())


func _sky(a: PackedStringArray) -> String:
	if a.is_empty() or not Weather.KINDS.has(a[0]):
		return "agora: %s. Uso: chuva temporal" % city.sky.kind
	city.sky.become(a[0], true)
	return "tempo: " + a[0]


func _news(_a: PackedStringArray) -> String:
	toggle()
	NewsPanel.open(CityKit.thing("newspaper"))
	return ""


func _time(a: PackedStringArray) -> String:
	var n := _number(a, 0.1, 10.0)
	if is_nan(n):
		return "uso: tempo 2"
	Engine.time_scale = n
	return "tempo %.1fx" % n


func _freeze(_a: PackedStringArray) -> String:
	city.freeze(not city.frozen)
	return "moradores parados" if city.frozen else "moradores soltos"


func _give(a: PackedStringArray) -> String:
	var names: PackedStringArray = []
	for n: Node in city.find_children("*", "", true, false):
		var u := n as Usable
		if u == null or not u.has_tag("portable"):
			continue
		if not u.visible: # ja foi comido
			continue
		if a.size() > 0 and _plain(u.item_name) == " ".join(a):
			if u != city.player.held:
				city.player.pick_up(u)
			return u.item_name + " na mão"
		if not names.has(u.item_name):
			names.append(u.item_name)
	return "itens: " + ", ".join(names)


func _tension(a: PackedStringArray) -> String:
	var n := _number(a, 0.0, 1.0)
	if is_nan(n):
		return "tensão atual: %.2f. Uso: tensao 0.8" % BodyAudio.tension
	BodyAudio.tension = n
	return "tensão %.2f" % n


func _breath(_a: PackedStringArray) -> String:
	BodyAudio.endless_air = not BodyAudio.endless_air
	return "fôlego infinito " + _on_off(BodyAudio.endless_air)


func _scribble(a: PackedStringArray) -> String:
	var n := _number(a, 0.0, 1.0)
	if is_nan(n):
		return "uso: rabisco 0.5"
	Events.scribble_amount = n
	return "rabisco %.2f" % n


func _grief(_a: PackedStringArray) -> String:
	city.grieving = not city.grieving
	return "trilha de luto " + _on_off(city.grieving)


func _music(a: PackedStringArray) -> String:
	var n := _number(a, 0.0, 1.0)
	if is_nan(n):
		return "volume atual: %.2f. Uso: musica 0.5" % music.volume
	music.volume = n
	return "música %.2f" % n


func _reset(_a: PackedStringArray) -> String:
	menu.reset()
	return "tudo normal"
