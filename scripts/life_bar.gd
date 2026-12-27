class_name LifeBar
extends Control
## Vida, acima do folego. Cheia, quase some; ferida, fica. Embaixo, o que o corpo pede: um risco ambar por dependencia, que acende na falta.

@export var bar := Vector2(190, 7)
var player: Player
var _smooth := 1.0
var _ghost := 1.0 ## o que acabou de ser perdido, que some depois
var _shown := 0.35


func _process(delta: float) -> void:
	var h := player.vitals.health
	_smooth = lerpf(_smooth, h, 1.0 - exp(-delta * 10.0))
	_ghost = maxf(_smooth, move_toward(_ghost, _smooth, delta * 0.25))
	_shown = move_toward(_shown, 1.0 if h < 0.98 or player.vitals.bleeding > 0.0 else 0.4, delta * 1.5)
	queue_redraw()


func _draw() -> void:
	var low := smoothstep(0.4, 0.12, _smooth)
	draw_rect(Rect2(Vector2(-3, -3), bar + Vector2(6, 6)), Color(Color("16211f"), 0.72 * _shown))
	draw_rect(Rect2(Vector2.ZERO, bar), Color(Color("3d5051"), 0.8 * _shown))
	draw_rect(Rect2(Vector2.ZERO, Vector2(bar.x * _ghost, bar.y)), Color(Color("d18f4a"), 0.55 * _shown))
	var c := Color("c6d0d0").lerp(Color("d18f4a"), low)
	c.a = _shown * (1.0 if low <= 0.0 else 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.009))
	draw_rect(Rect2(Vector2.ZERO, Vector2(bar.x * _smooth, bar.y)), c)
	var font := get_theme_default_font()
	var word := "vida" if player.vitals.bleeding <= 0.0 else "vida  ·  sangrando"
	_say(font, Vector2(0, -8), word, Color(Color("b9c4c4"), _shown))
	var x := 0.0
	for k: String in Habit.KINDS:
		var n: float = player.habit.need[k]
		if n < 0.12:
			continue
		var l := player.habit.lack(k)
		var w := font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_say(font, Vector2(x, -30), k, Color("6f8285").lerp(Color("d18f4a"), l), 13)
		draw_rect(Rect2(x, -26, w * n, 2), Color("6f8285").lerp(Color("d18f4a"), l))
		x += w + 14.0


func _say(font: Font, at: Vector2, t: String, c: Color, s := 15) -> void:
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 5, Color(0.05, 0.08, 0.08, 0.8 * c.a))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
