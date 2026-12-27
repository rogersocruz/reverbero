class_name KeyHints
extends Control
## Os comandos, sempre a vista no canto direito, para testar. O que serve agora fica claro; o resto, apagado. H esconde.

@export var shown := true
const PALE := Color("c6d0d0")
const DIM := Color("6f8285")
const AMBER := Color("d18f4a")
const SIZE := 15
const ROW := 21.0
var city: City
var talk: TalkPanel
var inventory: InventoryPanel
var _rows: Array[Array] = [] ## [tecla, o que faz, serve agora]
var _wide := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Largura que a lista ocupa; 0 quando escondida.
func room() -> float:
	return _wide if visible else 0.0


## `verb`: o que E faz com o que esta na mira.
func update_rows(verb: String) -> void:
	visible = shown
	if inventory.is_open:
		_rows = [["arrastar", "mover", true], ["R", "girar (arrastando)", true], ["clique direito", "levar à mão / guardar", true], ["roda", "folhear a pilha", true], ["para fora", "largar", true], ["I", "fechar", true]]
	elif city.player.car:
		var c := city.player.car
		if c.player_drives():
			_rows = [["W / S", "acelerar / frear e ré", true], ["A / D", "virar", true], ["Espaço", "frear", true], ["mouse", "olhar em volta", true], ["clique", "buzina", true], ["E", "sair do carro", absf(c.speed) < 3.0], ["M / N", "mapa / mapa pequeno", true], ["Tab", "menu", true], ["H", "esconder esta lista", true]]
		else:
			_rows = [["mouse", "olhar em volta", true], ["H", "esconder esta lista", true]]
	elif talk.who:
		_rows = [["1 a %d" % talk.count(), "perguntar", true], ["E", "até logo", true], ["WASD", "sair andando", true]]
	else:
		var p := city.player
		var h := p.held
		var use := Uses.label(h, p)
		_rows = [
			["WASD", "andar", true],
			["Shift", "correr", not p.crouching and p.seat == null],
			["Ctrl", "agachar", p.seat == null],
			["Espaço", "pular", p.seat == null],
			["E", verb if verb != "" else "usar, pegar, conversar", verb != ""],
			["clique", Uses.first_label(h, p), p.seat == null],
			["clique direito", Uses.second_label(h), p.seat == null or Uses.second(h) == "eye"],
			["R", use if use != "" else "usar o que está na mão", use != ""],
			["Q", "jogar o cigarro" if h == null and p.smoking else "largar", h != null or p.smoking != null],
			["X", "contra si (segure)", h != null and h.has_tag("shoots")],
			["Z", p.smoking.verb() if p.smoking and p.smoking.verb() != "" else "tragar", p.smoking != null and p.smoking.verb() != ""],
			["B", "vestir" if h and h.has_tag("bag") else "guardar", h != null],
			["I", "inventário", true],
			["M / N", "mapa / mapa pequeno", true],
			["F", "prender a respiração", true],
			["Tab", "menu", true],
			["F2", "console (pegar pera...)", true],
			["T / G", "tensão + / −", true],
			["F1", "filtro", true],
			["F3", "painel de teste", true],
			["F11", "tela cheia", true],
			["H", "esconder esta lista", true],
		]
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var keys := 0.0
	var texts := 0.0
	for r in _rows:
		keys = maxf(keys, font.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)
		texts = maxf(texts, font.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)
	_wide = keys + texts + 38.0
	var box := Rect2(size.x - _wide - 10.0, 10.0, _wide, _rows.size() * ROW + 14.0)
	draw_rect(box, Color(Color("16211f"), 0.55))
	var y := box.position.y + 7.0 + ROW * 0.74
	for r in _rows:
		var on: bool = r[2]
		var w := font.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
		_text(font, Vector2(box.position.x + 12.0 + keys - w, y), r[0], AMBER if on else DIM)
		_text(font, Vector2(box.position.x + 24.0 + keys, y), r[1], PALE if on else DIM)
		y += ROW


func _text(font: Font, at: Vector2, t: String, color: Color) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 4, Color(0.05, 0.08, 0.08, 0.8))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, color)
