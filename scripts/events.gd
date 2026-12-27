extends Node
## Autoload. Tudo no jogo conversa por aqui: ESTIMULOS (o que se percebe) e FATOS (o que aconteceu).

signal stimulus(kind: String, topic: String, pos: Vector3, radius: float, source: Node)
signal fact_added(fact: Dictionary)
signal spoke(text: String, seconds: float)
signal talk_started(who: Citizen)
signal talk_ended()
signal reading(item: Usable) ## abriu um jornal
signal taxi_opened(car: Car) ## escolher para onde
var next_seed := -1 ## semente pedida no menu; vale na proxima cidade
var talking := false ## ha uma conversa aberta com voce

var world: Node3D ## a cidade; os sons soltos sao filhos dela
var facts: Array[Dictionary] = []
var run_seed: int = 0
## Quanto do rosto ja virou rabisco (0 a 1).
var scribble_amount: float = 0.55


func emit_stimulus(kind: String, topic: String, pos: Vector3, radius: float, source: Node) -> void:
	stimulus.emit(kind, topic, pos, radius, source)


## quem, fez o que, com qual objeto, onde, quando
func add_fact(who: String, did: String, what: String, where: Vector3) -> void:
	var fact := {"who": who, "did": did, "what": what, "where": where, "when": Time.get_ticks_msec() / 1000.0}
	facts.append(fact)
	fact_added.emit(fact)
