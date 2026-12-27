class_name TalkPanel
extends VBoxContainer
## Conversa: perguntas numeradas ao lado de quem fala. As perguntas e as respostas vem do morador (citizen.gd),
## do que ele viu, sente e pretende. Teclas 1 a 9; andar para longe, E ou Q encerra.

var who: Citizen
var _keys: Array[String] = []


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	visible = false
	Events.talk_started.connect(open)
	Events.talk_ended.connect(close)


func open(c: Citizen) -> void:
	who = c
	visible = true
	Events.talking = true
	_fill()


func close() -> void:
	if who == null:
		return
	var c := who
	who = null
	visible = false
	Events.talking = false
	if is_instance_valid(c):
		c._telling += 1
		c._thread = []
		c.end_talk()


func _fill() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	reset_size()
	_keys.clear()
	if who.known == 0:
		_line("Alguém que você não conhece", Color("8fa2a4"))
	else:
		_line(who.persona.name, Color("d18f4a"))
	var i := 1
	for t in who.topics():
		_keys.append(t.id)
		_line("%d  %s" % [i, t.text], Color("c6d0d0"))
		i += 1
	_line("E  Até logo.", Color("8fa2a4"))


func count() -> int:
	return _keys.size()


func _line(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.08))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", 19)
	add_child(l)


## Devolve true se a tecla era da conversa.
func key(code: Key) -> bool:
	if who == null:
		return false
	if code in [KEY_E, KEY_Q]:
		close()
		return true
	var i := int(code) - int(KEY_1)
	if i < 0 or i >= _keys.size():
		return false
	if who._talking > 2.6 and not _keys[i].begins_with("d:") and not _keys[i].begins_with("r:"): # ainda pensando na resposta anterior
		return true
	who.ask(_keys[i])
	_fill()
	return true


func _process(_delta: float) -> void:
	if who and (not is_instance_valid(who) or who.global_position.distance_to(who.city.player.global_position) > 3.4 or who.state in Citizen.BUSY):
		close()
