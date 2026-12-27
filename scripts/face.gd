class_name Face
extends RefCounted
## O rosto de um morador: humor, piscar, olhar e boca. As formas (MORPHS em tools/people_build.py) so sao escritas
## quando mudam, e de longe o rosto dorme.

## Cada humor e uma mistura de formas. As cores do jogo sao poucas: quem fala e a sobrancelha e a boca.
const MOODS := {
	"calm": {"brow_up": 0.3, "smile": 0.12},
	"kind": {"brow_up": 0.35, "smile": 0.65, "squint": 0.3, "brow_out": 0.15},
	"wary": {"brow_down": 0.4, "press": 0.45, "squint": 0.2},
	"stern": {"brow_down": 0.85, "press": 0.35, "squint": 0.35, "sneer": 0.2},
	"afraid": {"brow_up": 0.95, "brow_out": 0.35, "wide": 0.85, "stretch": 0.55, "open": 0.16},
	"pain": {"brow_down": 0.95, "brow_up": 0.45, "squint": 0.9, "sneer": 0.75, "stretch": 0.75, "open": 0.4, "blink": 0.45},
	"shock": {"brow_up": 0.9, "brow_out": 0.8, "wide": 1.0, "open": 0.62},
	"sad": {"brow_up": 0.95, "frown": 0.8, "blink": 0.2, "press": 0.2},
	"empty": {"brow_up": 0.1}, ## o silencio coletivo
	"dead": {"open": 0.24, "blink": 0.42, "brow_up": 0.12},
}

var mood := "calm"
var strength := 1.0
var _head: MeshInstance3D
var _at := {} ## forma -> indice
var _now := {} ## forma -> valor escrito
var _blink := 0.0
var _next_blink := 1.0
var _mouth := 0.0 ## quanto a boca esta aberta por fala
var _round := 0.0
var _rng := RandomNumberGenerator.new()


func _init(owner: Node3D, s: int) -> void:
	_rng.seed = s
	_head = owner.find_child("head_mesh", true, false) as MeshInstance3D
	if _head == null:
		return
	for i in _head.mesh.get_blend_shape_count():
		var n := String(_head.mesh.get_blend_shape_name(i))
		_at[n] = i
		_now[n] = 0.0
	_next_blink = _rng.randf_range(0.5, 4.0)


## Uma silaba: `open` 0..1 e se a boca arredonda.
func syllable(open: float, rounded: float) -> void:
	_mouth = open
	_round = rounded


func value(shape: String) -> float:
	return _now.get(shape, 0.0)


func tick(delta: float, near: bool) -> void:
	if _head == null:
		return
	_mouth = move_toward(_mouth, 0.0, delta * 5.5)
	_round = move_toward(_round, 0.0, delta * 5.0)
	_next_blink -= delta
	if _next_blink <= 0.0 and mood != "dead":
		_blink = 1.0
		# com medo quase nao se pisca; no silencio, nunca
		_next_blink = _rng.randf_range(1.8, 5.5) * (1.8 if mood == "afraid" else 1.0) if mood != "empty" else 60.0
	_blink = move_toward(_blink, 0.0, delta * 6.5)
	if not near and mood != "dead":
		return
	var want: Dictionary = MOODS[mood]
	var speed := 1.0 - exp(-delta * (14.0 if mood in ["pain", "shock"] else 5.0))
	for n: String in _at:
		var goal: float = want.get(n, 0.0) * strength
		if n == "open":
			goal = maxf(goal, 0.0) + _mouth * 0.55
		elif n == "round":
			goal += _round * 0.6
		var v := lerpf(_now[n], goal, maxf(speed, 0.45 if n in ["open", "round"] and _mouth > 0.0 else 0.0))
		_write(n, v)
	if _blink > 0.0 or _now.blink > 0.0:
		var closed: float = maxf(want.get("blink", 0.0) * strength, sin(_blink * PI))
		_write("blink", closed)


func _write(n: String, v: float) -> void:
	if absf(v - float(_now[n])) < 0.004:
		return
	_now[n] = v
	_head.set_blend_shape_value(_at[n], clampf(v, 0.0, 1.0))
