class_name Swings
extends Node3D
## O erro do parque: os balancos vao e vem juntos, sem vento e sem ninguem. Quem encosta perto os faz parar; de longe, recomecam.

@export var swing := 0.42
@export var beat := 1.75
var seats: Array[Node3D] = []
var _much := 1.0
var _t := 0.0


func _process(delta: float) -> void:
	var city := Events.world as City
	if city == null or seats.is_empty() or not is_visible_in_tree():
		return
	var d := city.player.global_position.distance_to(global_position)
	_much = move_toward(_much, 0.0 if d < 4.0 else 1.0, delta * (0.5 if d < 4.0 else 0.12))
	var was := sin(_t)
	_t += delta * beat
	for s in seats:
		s.rotation.x = sin(_t) * swing * _much
	if _much > 0.3 and was < 0.0 and sin(_t) >= 0.0 and d < 25.0:
		Sfx.play("swing", global_position + Vector3.UP * 2.0, -26.0, "Things", 0.6)
