class_name Pouch
extends Node3D
## Um lugar onde cabem coisas: bolso ou mochila. Guarda os proprios objetos, escondidos, nao copias.
## O espaco e uma grade de casas de 10 cm; quanto cada coisa ocupa vem da MALHA dela (Usable.extent), nunca do item.
## Papel ("paper") empilha: uma pilha inteira ocupa a mesma casa.

const CELL := 0.1 ## metros por casa
const SLACK := 0.15 ## fracao de casa que se espreme
const STACK := 12 ## folhas numa pilha

var title := ""
var grid := Vector2i(1, 2)
var deep := 0.09 ## espessura maxima, em metros
var entries: Array[Dictionary] = [] ## {items: Array[Usable] (a ultima esta em cima), at: Vector2i, turned: bool}


func _init(name_: String, grid_: Vector2i, deep_: float) -> void:
	title = name_
	grid = grid_
	deep = deep_
	visible = false


## Casas que o objeto ocupa, deitado: comprimento e largura.
static func cells(item: Usable, turned := false) -> Vector2i:
	var d := _sorted(item)
	var c := Vector2i(maxi(1, ceili(d[0] / CELL - SLACK)), maxi(1, ceili(d[1] / CELL - SLACK)))
	return Vector2i(c.y, c.x) if turned else c


## Medidas do maior para o menor.
static func _sorted(item: Usable) -> Array[float]:
	var e := item.extent().size
	var d: Array[float] = [e.x, e.y, e.z]
	d.sort()
	d.reverse()
	return d


func entry_of(item: Usable) -> Dictionary:
	for e in entries:
		if (e.items as Array).has(item):
			return e
	return {}


func entry_at(cell: Vector2i) -> Dictionary:
	for e in entries:
		if Rect2i(e.at, cells(e.items[0], e.turned)).has_point(cell):
			return e
	return {}


## A pilha de papel que recebe estas folhas nesta casa, se houver.
func _stack_at(items: Array, at: Vector2i) -> Dictionary:
	var e := entry_at(at)
	if e.is_empty() or (e.items as Array).has(items[0]) or not (items[0] as Usable).has_tag("paper") or not (e.items[0] as Usable).has_tag("paper"):
		return {}
	return e if (e.items as Array).size() + items.size() <= STACK else {}


func can_place(items: Array, at: Vector2i, turned: bool) -> bool:
	var item := items[0] as Usable
	if item.has_tag("bag") or _sorted(item)[2] > deep:
		return false
	if not _stack_at(items, at).is_empty():
		return true
	var area := Rect2i(at, cells(item, turned))
	if not Rect2i(Vector2i.ZERO, grid).encloses(area):
		return false
	for e in entries:
		if not (e.items as Array).has(item) and area.intersects(Rect2i(e.at, cells(e.items[0], e.turned))):
			return false
	return true


func place(items: Array, at: Vector2i, turned: bool) -> bool:
	if not can_place(items, at, turned):
		return false
	var stack := _stack_at(items, at)
	for i: Usable in items.duplicate():
		if i.get_parent() is Pouch:
			(i.get_parent() as Pouch).take(i)
		if stack.is_empty():
			stack = {"items": [], "at": at, "turned": turned}
			entries.append(stack)
		(stack.items as Array).append(i)
		i.reparent(self)
		i.transform = Transform3D.IDENTITY
		i.collision_layer = 0
		i.carried = true
	return true


## Onde o objeto cabe: primeiro numa pilha, depois em pe ou deitado na primeira casa livre. Vazio = nao cabe.
func room_for(item: Usable) -> Dictionary:
	for e in entries:
		if not _stack_at([item], e.at).is_empty():
			return {"at": e.at, "turned": e.turned}
	for turned: bool in [false, true]:
		for y in grid.y:
			for x in grid.x:
				if can_place([item], Vector2i(x, y), turned):
					return {"at": Vector2i(x, y), "turned": turned}
	return {}


func put(item: Usable) -> bool:
	var r := room_for(item)
	return not r.is_empty() and place([item], r.at, r.turned)


## Sai da grade; quem chama da outro pai ao objeto.
func take(item: Usable) -> void:
	var e := entry_of(item)
	if e.is_empty():
		return
	(e.items as Array).erase(item)
	if (e.items as Array).is_empty():
		entries.erase(e)
	item.carried = false


## Folheia a pilha: a de cima vai para baixo (ou o contrario).
func flip(e: Dictionary, way: int) -> void:
	var a := e.items as Array
	if way > 0:
		a.push_front(a.pop_back())
	else:
		a.push_back(a.pop_front())
