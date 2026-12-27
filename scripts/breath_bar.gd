class_name BreathBar
extends Control
## Folego, no canto, e embaixo dele um fio com o sustento do que se comeu. Um traco que enche e esvazia com o peito; some aos poucos quando esta cheio.

@export var bar := Vector2(190, 7)
var _shown := 1.0
var _smooth := 1.0
var _wait := 4.0


func _process(delta: float) -> void:
	_smooth = lerpf(_smooth, BodyAudio.air, 1.0 - exp(-delta * 8.0))
	_wait = 2.5 if BodyAudio.air < 0.995 or BodyAudio.holding else _wait - delta
	_shown = move_toward(_shown, 1.0 if _wait > 0.0 else 0.35, delta * 1.5)
	queue_redraw()


func _draw() -> void:
	var low := smoothstep(0.35, 0.1, _smooth)
	# o traco respira junto com o corpo
	var h := bar.y * (1.0 + 0.45 * (BodyAudio.chest - 0.5) * (1.0 + 2.0 * BodyAudio.effort()))
	var y := bar.y / 2 - h / 2
	draw_rect(Rect2(Vector2(-3, y - 3), Vector2(bar.x + 6, h + 6)), Color(Color("16211f"), 0.72 * _shown))
	draw_rect(Rect2(Vector2(0, y), Vector2(bar.x, h)), Color(Color("3d5051"), 0.8 * _shown))
	var c := Color("a9bcbe").lerp(Color("d18f4a"), low)
	if low > 0.0:
		c.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
	c.a *= _shown
	draw_rect(Rect2(Vector2(0, y), Vector2(bar.x * _smooth, h)), c)
	# o ponto em que da para voltar a correr depois de esgotar
	draw_rect(Rect2(Vector2(bar.x * 0.3, y), Vector2(1, h)), Color(Color("16211f"), 0.8 * _shown))
	if BodyAudio.fed > 0.01:
		draw_rect(Rect2(Vector2(0, bar.y + 5), Vector2(bar.x * BodyAudio.fed, 2)), Color(Color("8b9a78"), 0.9))
	var font := get_theme_default_font()
	draw_string_outline(font, Vector2(0, -8), "fôlego", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.05, 0.08, 0.08, 0.8 * _shown))
	draw_string(font, Vector2(0, -8), "fôlego", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Color("b9c4c4"), _shown))
