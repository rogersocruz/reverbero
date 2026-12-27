extends Node
## Teste automatico: percorre os sistemas, tira fotos e falha se algo quebrar.
## godot --path . -- --smoke --seed=7

var out := OS.get_environment("SHOTS")
var main: Control
var p: Player
var city: City


func _ready() -> void:
	main = get_parent()
	city = main.city
	p = city.player
	run()


func at(pos: Vector3, look_at: Vector3) -> void:
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := look_at - (pos + Vector3(0, p.eye_height, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p._pitch = atan2(d.y, Vector2(d.x, d.z).length())


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(n: String) -> void:
	await wait(0.35)
	await RenderingServer.frame_post_draw
	if out != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("foto ", n)


func check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FALHA ", what)


func console_check() -> void:
	var c: Console = main.console
	c.run("velocidade 4")
	check(p.speed_scale == 4.0, "console: velocidade")
	c.run("Tensão 0,8")
	check(is_equal_approx(BodyAudio.tension, 0.8), "console: acento e virgula")
	BodyAudio.tension = 0.18
	c.run("ir praca")
	await wait(1.2)
	check(p.global_position.distance_to(Places.find("praca").pos) < 0.1, "console: ir")
	c.run("nevoa 0")
	check(not city.fog.environment.fog_enabled, "console: nevoa desliga")
	c.run("nevoa 1")
	check(c.run("xyz").begins_with("comando desconhecido"), "console: comando invalido")
	c.run("ajuda")
	c._on_submitted("ajuda")
	c.run("velocidade 1")


## Casas, portas, objetos, conversa, empurrao, folego e volumes.
func life_checks() -> void:
	for c in city.citizens:
		if c.state != Citizen.State.DEAD:
			c._calm()
			c.trust = 0.4
			c.aware = false
			c.fear = 0.0
	var doors := 0
	city.freeze(true) # ninguem fecha a porta nem para no caminho durante a conta
	for c in city.citizens:
		c.global_position = Vector3(50, 0, 8 + randf() * 6.0)
	await wait(3.5)
	for i in Houses.KINDS.size():
		var h: Node3D = city.get_node("Street/House%d" % i)
		var ways: PackedVector3Array = h.get_meta("ways")
		at(h.global_transform * Vector3(ways[0].x, 0, 0.9), h.global_transform * Vector3(ways[0].x, 1.05, -2.0))
		await wait(0.25)
		var d := p.target() as Fixture
		if d and d.has_tag("door") and not d.on:
			p.interact()
		await wait(1.0)
		await _hold([KEY_W], 1.0)
		doors += int(city.indoors(p.global_position))
		if not city.indoors(p.global_position):
			print("  casa %d: alvo %s, parou em %s" % [i, p.target(), h.to_local(p.global_position)])
			await shot("casa_%d" % i)
	city.freeze(false)
	check(doors == Houses.KINDS.size(), "abriu a porta e entrou em %d casas" % doors)
	# cada ponto de vontade tem de ser alcancado sem atravessar parede
	var bad: Array[String] = []
	for s in city.spots():
		var path := city.route(Vector3(1.45, 0, 7.6), s.pos)
		var from := Vector3(1.45, 0, 7.6)
		for q in path:
			var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 2.25, q + Vector3.UP * 2.25)
			var hit := city.get_world_3d().direct_space_state.intersect_ray(ray)
			# acima da altura das portas so ha parede; a verga da porta (0.12 a 0.24 m) conta como passagem
			if hit and not _through_door(from, q):
				bad.append("%s %s" % [s.kind, s.pos])
				break
			from = q
	check(bad.is_empty(), "caminhos dos moradores: %d pontos, ruins %s" % [city.spots().size(), bad])
	# beber: enche na torneira da casa e bebe
	at(Vector3(3.0, 0, 3.75), Vector3(3.0, 1.05, 2.8))
	var cup: Usable = city.find_child("Cup", true, false)
	p.drop()
	p.pick_up(cup)
	await wait(0.6)
	var t := p.target() as Fixture
	check(t != null and t.has_tag("water"), "torneira na mira")
	if t:
		p.interact()
		await wait(0.3)
		check(cup.full, "copo cheio")
		p.use_held()
		await wait(0.4)
		check(not cup.full, "bebeu")
	p.drop()
	# conversa
	var c: Citizen = city.citizens[4]
	c.global_position = Vector3(8, 0, 11)
	c._calm()
	c._timer = 99
	at(Vector3(6.7, 0, 11), Vector3(8, 1.4, 11))
	await wait(1.2)
	print("  antes: maos ", p.hands.busy(), " falando ", c._talking, " estado ", Citizen.State.keys()[c.state], " alvo e ele ", p.target() == c)
	p.interact()
	print("  depois: ", Citizen.State.keys()[c.state], " painel ", panel_who())
	await wait(2.6)
	var panel: TalkPanel = main.talk
	print("  alvo ", p.target(), " maos ", p.hands.busy(), " estado ", Citizen.State.keys()[c.state], " em ", c.global_position)
	check(panel.who == c and c.state == Citizen.State.TALK and panel.get_child_count() >= 5, "conversa aberta com %d opcoes" % panel.get_child_count())
	await shot("19_conversa")
	var said: Array[String] = []
	var hear := func(x: String, _s: float) -> void: said.append(x)
	Events.spoke.connect(hear)
	for id: String in panel._keys.duplicate(): # conversar abre outro menu: fica para nature_checks
		if id == "d:" or not panel._keys.has(id):
			continue
		for w in 12:
			if c._talking <= 2.6:
				break
			await wait(0.25)
		panel.key((KEY_1 + panel._keys.find(id)) as Key)
		await wait(1.4)
	check(said.size() >= 4, "respostas: %s" % [said])
	Events.spoke.disconnect(hear)
	panel.key(KEY_Q)
	await wait(0.2)
	check(panel.who == null and c.state == Citizen.State.FOLLOW, "aceitou vir junto: %s" % Citizen.State.keys()[c.state])
	at(Vector3(1.0, 0, 11.5), Vector3(-4, 1.4, 11.5))
	await wait(7.0)
	check(c.global_position.distance_to(p.global_position) < 3.2, "acompanha: %.1f m" % c.global_position.distance_to(p.global_position))
	c.remove_meta("following")
	c._calm()
	c._timer = 99
	# empurrar com as maos vazias
	c.global_position = Vector3(8, 0, 11)
	at(Vector3(7.1, 0, 11), Vector3(8, 1.3, 11))
	await wait(0.4)
	var x0 := c.global_position.x
	p.attack()
	await wait(0.25)
	await shot("20_empurrao")
	await wait(0.5)
	check(c.global_position.x > x0 + 0.12, "empurrou: %.2f m" % (c.global_position.x - x0))
	await body_checks(c)
	# jogar um objeto e alguem arrumar
	var ball: Usable = city.find_child("Ball", true, false)
	p.pick_up(ball)
	c.trust = -0.3 # desconfiado nao devolve a bola: ela cai longe
	await wait(1.1)
	p.throw()
	await wait(3.0)
	check(ball.astray() and p.held == null, "bola jogada, a %.1f m de casa" % ball.global_position.distance_to(ball.home.origin))
	at(Vector3(-12, 0, 8.4), Vector3(0, 1.4, 11.5))
	c.traits.order = 1.0
	c.global_position = ball.global_position + Vector3(3, 0, 0)
	c.global_position.y = 0.0
	Engine.time_scale = 4.0
	c._decide()
	for i in 120:
		await wait(1.0)
		if not ball.astray() and not ball.carried:
			break
	Engine.time_scale = 1.0
	print("  bola em ", ball.global_position, " casa ", ball.home.origin, " levada ", ball.carried, " por ", ball.get_meta("wanted").id if ball.has_meta("wanted") else "", " c ", Citizen.State.keys()[c.state], c.global_position)
	check(ball.global_position.distance_to(ball.home.origin) < 0.2, "um morador guardou a bola")
	var breath := SoundMix.volume("Breath")
	var heart := SoundMix.volume("Heart") # o volume e de quem joga: volta como estava
	SoundMix.set_volume("Heart", 0.4)
	check(absf(SoundMix.volume("Heart") - 0.4) < 0.01 and absf(SoundMix.volume("Breath") - breath) < 0.01, "volumes separados")
	SoundMix.set_volume("Heart", heart)


## Rosto, murmurio, partes do corpo e o esbarrao.
func body_checks(c: Citizen) -> void:
	var lib := city.citizens.filter(func(o: Citizen) -> bool: return o.face._at.size() == 14)
	check(lib.size() == city.citizens.size(), "rosto com expressoes em %d moradores" % lib.size())
	c.pause_routine()
	c._timer = 99
	c.global_position = Vector3(8, 0, 11.5)
	c.rotation.y = -PI / 2
	at(Vector3(5.6, 0, 11.5), Vector3(8, 1.4, 11.5))
	await wait(0.6)
	# cada linha de golpe acha a parte certa
	var eye := p.cam.global_position
	var found := []
	for b: String in ["head", "chest", "thigh_l", "fore_r"]:
		var to := c._rig.bone_point(b, Vector3(0, 0.08, 0) if b in ["head", "chest"] else Vector3(0, -0.12, 0))
		found.append(c.hit_body.hit(eye, eye + (to - eye) * 1.3).get("part", "nada"))
	check(found == ["head", "chest", "thigh_l", "fore_r"], "partes do corpo: %s" % [found])
	check(c.hit_body.hit(eye, eye + Vector3(3, 1.2, 0)).is_empty(), "golpe por cima da cabeca passa")
	# fala: murmura e mexe a boca
	c._mutter("A gente dormiu bem. Dormiu, não dormiu?")
	var wide := 0.0
	var heard := false
	var until := Time.get_ticks_msec() + 2400
	while Time.get_ticks_msec() < until: # todo quadro: a boca abre e fecha depressa
		await get_tree().process_frame
		wide = maxf(wide, c.face.value("open"))
		heard = heard or c.voice.playing
	check(heard and wide > 0.15, "murmura e abre a boca: %.2f" % wide)
	await shot("20b_rosto")
	# medo aparece no rosto
	c.fear = 1.0
	await wait(1.0)
	check(c.face.value("wide") > 0.4, "medo no rosto: %.2f" % c.face.value("wide"))
	c.fear = 0.0
	# correr para cima dela
	c._calm()
	c._timer = 99
	for i in 90:
		p.running = true
		p.velocity = Vector3(3.6, 0, 0)
		await get_tree().physics_frame
		if c.state == Citizen.State.DOWN:
			break
	check(c.state == Citizen.State.DOWN, "esbarrar correndo derruba: %s" % Citizen.State.keys()[c.state])
	p.velocity = Vector3.ZERO
	at(Vector3(6.2, 0, 11.5), Vector3(8.6, 0.5, 11.5))
	await wait(1.6)
	var hips := c._rig.bone_point("hips", Vector3.ZERO)
	check(hips.y < 0.3 and c._shape.global_position.y < 0.5, "caiu, e a colisao deitou junto: %.2f" % hips.y)
	await shot("20c_caiu")
	for i in 40:
		await wait(0.25)
		if c.state != Citizen.State.DOWN and c.state != Citizen.State.GET_UP:
			break
	var rose := c._rig.bone_point("hips", Vector3.ZERO).y
	await wait(0.6) # o quadril ainda termina de subir quando o estado muda
	hips = c._rig.bone_point("hips", Vector3.ZERO)
	check(hips.y > 0.7 and c._shape.shape.height > 1.6, "levantou: %s, quadril %.2f -> %.2f, colisao %.2f" % [Citizen.State.keys()[c.state], rose, hips.y, c._shape.shape.height])
	c.pause_routine()
	c._timer = 99


func _torn(c: Citizen) -> float:
	var sum := 0.0
	for w in c.wounds.cuts:
		sum += w.length * w.width
	return sum


func panel_who() -> Citizen:
	return main.talk.who


func _through_door(a: Vector3, b: Vector3) -> bool:
	for d in city._doors:
		var m := d._shut_global() * Vector3(0.44, 0, 0)
		if Geometry3D.get_closest_point_to_segment(m, Vector3(a.x, m.y, a.z), Vector3(b.x, m.y, b.z)).distance_to(m) < 0.35:
			return true
	return false


## Bolsos, mochila, camera e fotos; o arrastar e feito com o mouse de verdade.
func inventory_checks() -> void:
	var inv: InventoryPanel = main.inventory
	var thing := func(n: String) -> Usable: return city.get_node("Kitnet").find_child(n, true, false) if city.get_node("Kitnet").find_child(n, true, false) else city.find_child(n, true, false)
	var bag: Usable = thing.call("Backpack")
	var camera: Usable = thing.call("Polaroid")
	var knife: Usable = thing.call("KitchenKnife")
	var book: Usable = thing.call("Book")
	var apple: Usable = thing.call("Apple")
	at(Vector3(5.9, 0, 5.3), Vector3(6.75, 0.25, 4.76))
	p.drop()
	await wait(1.1)
	check(p.target() == bag, "mochila na mira")
	p.pick_up(knife)
	await wait(1.1)
	p.stash()
	check(p.held == knife, "a faca nao cabe no bolso")
	p.pick_up(apple)
	await wait(1.1)
	check(p.held == apple and knife.get_parent() == city, "sem lugar, a mao troca e a faca vai ao chao")
	p.stash()
	check(p.held == null and apple.get_parent() == p.pockets[0] and not apple.is_visible_in_tree(), "maca no bolso")
	await wait(0.4)
	p.interact()
	await wait(1.1)
	check(p.held == bag, "pegou a mochila")
	p.use_held()
	check(p.bag == bag and p.held == null and p.pouches().size() == 3, "vestiu a mochila")
	await wait(0.4)
	for u: Usable in [knife, book]:
		p.pick_up(u)
		await wait(1.1)
		p.stash()
		await wait(0.4)
	check(bag.pouch.entries.size() == 2, "faca e livro na mochila")
	var broom: Usable = city.find_child("Broom", true, false)
	check(bag.pouch.room_for(broom).is_empty(), "vassoura nao cabe")
	# tres fotos, uma pilha
	p.pick_up(camera)
	at(Vector3(0.86, 0, 0.95), Vector3(0.85, 1.5, 0.0))
	await wait(0.8)
	for i in 3:
		p.use_held()
		await wait(2.3)
	var pile: Array = p.pockets[0].entries[-1].items
	check(pile.size() == 3 and p.pockets[0].entries.size() == 2, "tres fotos numa casa so: %d" % pile.size())
	var image := (pile[0] as Photo).picture.get_image()
	var dark := 0
	for y in range(40, 200, 4):
		for x in range(40, 200, 4):
			dark += int(image.get_pixel(x, y).get_luminance() < 0.06)
	check(image.get_size() == Vector2i(240, 240) and dark > 12, "retrato no espelho, com o rosto riscado: %d" % dark)
	check(p.body.find_children("body*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return m.layers == 1), "o corpo voltou a ser visto")
	# painel
	inv.toggle()
	await wait(0.3)
	check(inv.is_open and p.locked, "inventario abre")
	main.menu.toggle()
	main.console.toggle()
	check(not main.menu.is_open and not main.console.is_open, "um painel de cada vez")
	await shot("25_inventario")
	var left: Rect2 = inv._zones[2].rect
	var right: Rect2 = inv._zones[3].rect
	var pack: Rect2 = inv._zones[4].rect
	var half := Vector2.ONE * inv._cell * 0.5
	await drag(left.position + half + Vector2(0, inv._cell), right.position + half)
	check(p.pockets[1].entries.size() == 1 and pile.size() == 0 and (p.pockets[1].entries[0].items as Array).size() == 3, "arrastou a pilha para o outro bolso")
	var was: Vector2i = bag.pouch.entry_of(knife).at
	await drag(pack.position + (Vector2(was) + Vector2(0.5, 0.5)) * inv._cell, pack.position + Vector2(3.5, 1.5) * inv._cell, true)
	var e := bag.pouch.entry_of(knife)
	check(e.turned, "girou a faca: %s" % e.at)
	await drag(pack.position + (Vector2(e.at) + Vector2(0.5, 0.5)) * inv._cell, right.position + half)
	check(bag.pouch.entry_of(knife) == e, "nao entra onde nao cabe")
	var top: Usable = p.pockets[1].entries[0].items[-1]
	click(right.position + half, MOUSE_BUTTON_WHEEL_DOWN)
	await wait(0.1)
	check(p.pockets[1].entries[0].items[-1] != top, "folheou a pilha")
	top = p.pockets[1].entries[0].items[-1]
	await wait(1.1)
	click(right.position + half, MOUSE_BUTTON_RIGHT)
	await wait(0.8)
	check(p.held == top and camera.get_parent() == bag.pouch, "foto na mao, camera guardada")
	await shot("26_inventario_foto")
	await drag((inv._zones[0].rect as Rect2).get_center(), Vector2(8, 300))
	check(p.held == null and top.get_parent() == city and top.is_visible_in_tree() and top.global_position.y < 1.2, "arrastar para fora larga")
	inv.toggle()
	check(not inv.is_open and not p.locked, "inventario fecha")
	# a mochila larga e volta com o que tem dentro
	await wait(1.1)
	p.equip(bag)
	check(p.bag == null and p.held == bag and p.pouches().size() == 2, "tirou a mochila")
	await wait(1.1)
	p.drop()
	await wait(0.4)
	check(bag.pouch.entries.size() == 3 and bag.collision_layer == Usable.LOOSE, "no chao, com tudo dentro")
	p.pick_up(bag)
	await wait(1.1)
	p.wear()
	# bolsos cheios: a foto cai
	p.equip(camera)
	await wait(1.1)
	var rooms: Array[Vector2i] = []
	for q in p.pouches():
		rooms.append(q.grid)
		q.grid = Vector2i.ZERO
	var piles := []
	for q in p.pouches():
		piles.append(q.entries)
		q.entries = []
	p.use_held()
	await wait(2.3)
	var loose := city.get_children().filter(func(n: Node) -> bool: return n is Photo)
	check(loose.size() == 2, "sem espaco a foto cai no chao")
	for i in 3:
		p.pouches()[i].grid = rooms[i]
		p.pouches()[i].entries = piles[i]
	p.drop()
	await wait(1.1)
	p.equip(bag) # os testes seguintes contam as malhas do corpo
	await wait(1.1)
	p.drop()
	check(p.bag == null and p.held == null, "terminou sem mochila")
	await throw_checks(bag)


## Jogar de cara para a parede, para um movel ou para alguem: o objeto sempre pousa e da para pegar de novo.
func throw_checks(item: Usable) -> void:
	var c: Citizen = city.citizens[5]
	c.pause_routine()
	c._timer = 99
	for spot: Array in [["parede", Vector3(6.95, 0, 5.3), Vector3(9, 1.6, 5.3)], ["canto", Vector3(6.95, 0, 5.6), Vector3(9, 0.6, 8)], ["armario", Vector3(5.0, 0, 3.35), Vector3(5.0, 1.2, 2.0)], ["cama", Vector3(5.95, 0, 4.0), Vector3(6.7, 0.3, 4.0)], ["chao", Vector3(5.5, 0, 5.2), Vector3(5.55, 0, 5.2)], ["alguem", Vector3(8, 0, 11.5), Vector3(8.4, 1.3, 11.5)]]:
		at(spot[1], spot[2])
		if spot[0] == "alguem":
			c.global_position = Vector3(8.45, 0, 11.5)
		await wait(0.3)
		p.pick_up(item)
		await wait(0.7)
		p.throw()
		await wait(3.0)
		check(not item._flying and item.collision_layer == Usable.LOOSE and item.global_position.y > -0.05 and item.global_position.distance_to(p.global_position) < 9.0 and (spot[0] == "alguem" or city.is_inside_home(item.global_position)), "jogou contra %s e pousou: %s" % [spot[0], item.global_position])


## Deixa a rua so para quem o teste usa.
func clear_street(keep: Array) -> void:
	for c in city.citizens:
		if c in keep or c.state == Citizen.State.DEAD:
			continue
		c.pause_routine()
		c._timer = 99
		c.global_position = Vector3(48.0 + randf() * 8.0, 0, 8.0 + randf() * 6.0)


## Quem ainda esta inteiro, da rua: os testes de antes deixam gente ferida, caida ou sem um pedaco.
func whole_people() -> Array[Citizen]:
	return city.citizens.filter(func(o: Citizen) -> bool: return o.cell == null and o.state not in [Citizen.State.DEAD, Citizen.State.DOWN, Citizen.State.GET_UP] and o.hit_body.gone.is_empty() and o._bleed == 0.0 and not o._legless)


func empty_pockets() -> void:
	for h in p.pouches():
		for e: Dictionary in h.entries.duplicate():
			for u: Usable in e.items.duplicate():
				h.take(u)
				u.queue_free()


func calm_at(c: Citizen, pos: Vector3, yaw := 0.0) -> void:
	c.pause_routine()
	c._timer = 99
	c.global_position = pos
	c.rotation.y = yaw
	c.health = 3.0
	c.trust = 0.4
	c.fear = 0.0
	c.aware = false


func new_thing(id: String) -> Usable:
	var u := Things.make(id)
	u.rootless = true
	city.add_child(u)
	u.global_position = p.to_global(Vector3(0.2, 1.0, -0.6))
	return u


func hold_r(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_R
	e.pressed = down
	Input.parse_input_event(e)


## Comer, beber, ver longe, chamar, riscar, limpar, enfaixar, oferecer; e dois moradores conversando de verdade.
func item_checks() -> void:
	city.grieving = false
	p.drop()
	p.locked = false
	var row := func(k: String) -> Array: return main.keys._rows.filter(func(r: Array) -> bool: return r[0] == k)[0]
	var things := city.get_node("Things").get_children()
	check(things.size() >= 40 and things.all(func(u: Usable) -> bool: return u.is_inside_tree()), "objetos novos no mundo: %d" % things.size())
	var a: Citizen = city.citizens[5]
	var b: Citizen = city.citizens[6]
	clear_street([a, b])
	calm_at(a, Vector3(12, 0, 11))
	calm_at(b, Vector3(20, 0, 14))
	at(Vector3(5, 0, 11), Vector3(12, 1.2, 11))
	await wait(0.3)
	check(main.keys.visible and row.call("R")[2] == false and row.call("I")[2], "comandos na tela")
	# comer
	BodyAudio.fed = 0.0
	var pear := new_thing("pear")
	p.pick_up(pear)
	await wait(0.7)
	check(row.call("R")[1] == "comer" and row.call("Q")[2], "a lista diz o que da para fazer: %s" % [row.call("R")])
	for i in 4:
		p.use_held()
		await wait(1.6)
		if i == 1:
			check(pear.left == 2 and p.held == pear, "duas mordidas, ainda na mao")
			await shot("30_pera")
	check(p.held == null and not pear.visible and BodyAudio.fed > 0.3, "comeu a pera toda: sustento %.2f" % BodyAudio.fed)
	# beber
	var milk := new_thing("milk_bottle")
	p.pick_up(milk)
	await wait(0.7)
	for i in 4:
		check(milk.full, "leite, gole %d" % (i + 1))
		p.use_held()
		await wait(1.6)
	check(not milk.full and p.held == milk, "garrafa vazia, continua na mao")
	p.drop()
	await wait(0.5)
	# longe
	var far := new_thing("binoculars")
	p.pick_up(far)
	await wait(0.7)
	p.use_held()
	await wait(0.8)
	check(p.cam.fov < 20.0 and main._lens.visible and not far.visible, "binoculo: %.0f graus" % p.cam.fov)
	await shot("31_binoculo")
	p.use_held()
	await wait(0.8)
	check(p.cam.fov > 60.0 and far.visible, "baixou o binoculo")
	p.use_held()
	await wait(0.6)
	p.drop()
	await wait(0.8)
	check(p.cam.fov > 60.0 and far.visible and not p.scoping, "largar abaixa")
	# chamar
	var bell := new_thing("hand_bell")
	p.pick_up(bell)
	await wait(0.7)
	a.traits.nosy = 1.0
	a.global_position = Vector3(14, 0, 9)
	var d0 := a.global_position.distance_to(p.global_position)
	p.use_held()
	await wait(0.3)
	await shot("32_sino")
	for i in 80:
		await wait(0.25)
		if a._far(p) < 3.0 and a._path.is_empty():
			break
	check(a._far(p) < 3.2, "o sino chamou: %.1f m -> %.1f m" % [d0, a._far(p)])
	await wait(1.0)
	p.drop()
	# giz e pano, na parede do banheiro
	clear_street([a, b])
	calm_at(a, Vector3(12, 0, 11))
	at(Vector3(5.9, 0, 5.2), Vector3(7.2, 1.5, 5.2))
	var chalk := new_thing("chalk")
	p.pick_up(chalk)
	await wait(0.7)
	hold_r(true)
	for i in 40:
		p.look(Vector2(9.0 if i < 20 else -9.0, 7.0 if i % 10 < 5 else -7.0))
		await get_tree().physics_frame
		await get_tree().process_frame
	hold_r(false)
	await wait(0.4)
	var marks := Chalk.of(p).count()
	check(marks > 15, "riscou a parede: %d pedacos" % marks)
	await shot("33_giz")
	p.drop()
	await wait(0.4)
	p.pick_up(new_thing("sponge"))
	await wait(0.7)
	for y: float in [5.2, 5.0, 5.5, 4.7]:
		at(Vector3(5.6, 0, 5.2), Vector3(7.2, 1.5, y))
		await wait(0.1)
		p.use_held()
		await wait(0.6)
	check(Chalk.of(p).count() < marks * 0.4, "a esponja apagou: sobram %d" % Chalk.of(p).count())
	p.drop()
	await wait(0.4)
	# caixa de musica: toca na mao, no chao e guardada
	at(Vector3(5, 0, 11), Vector3(12, 0.9, 11))
	var box := new_thing("music_box")
	p.pick_up(box)
	await wait(0.7)
	p.use_held()
	await wait(0.4)
	check(box.music.on and box.music.playing, "caixa de musica toca")
	p.drop()
	await wait(0.4)
	check(box.music.playing and box.music._at > 0.3, "largada, continua")
	box.music.toggle()
	check(not box.music.playing, "parou a corda")
	# regar
	var can: Usable = city.find_child("WateringCan", true, false)
	p.pick_up(can)
	can.fill(true)
	await wait(1.4)
	at(Vector3(9.2, 0, 7.9), Vector3(9.2, 0.45, 6.6))
	await wait(0.2)
	p.use_held()
	await wait(0.8)
	check(Events.facts.any(func(f: Dictionary) -> bool: return f.did == "regou"), "regou o canteiro")
	p.drop()
	# cuidar de quem se feriu
	calm_at(a, Vector3(6.2, 0, 11), -PI / 2)
	at(Vector3(5, 0, 11), Vector3(6.2, 1.3, 11))
	p.pick_up(new_thing("bandage"))
	await wait(0.7)
	p.use_held()
	check(p.held.left == 3, "sem ferida nao gasta a atadura")
	a.hurt({"weapon": "faca", "cuts": true, "kind": "slash", "part": "chest", "scale": 1.0, "from": p.cam.global_position, "way": Vector3(1, -0.2, 0), "sweep": Vector3(0, 0, 1), "by": p})
	await wait(1.2)
	a._stop_everything()
	a.fear = 0.0 # senao foge de quem o cortou, e com razao
	a.aware = false
	a._calm()
	a._timer = 99
	a.global_position = Vector3(6.2, 0, 11)
	a.rotation.y = -PI / 2
	at(Vector3(5, 0, 11), Vector3(6.2, 1.2, 11))
	await wait(0.4)
	var hp := a.health
	var tr := a.trust
	p.use_held()
	await wait(0.9)
	check(a.health > hp and a.trust > tr and p.held.left == 2, "enfaixou: vida %.1f -> %.1f, confianca %.1f -> %.1f" % [hp, a.health, tr, a.trust])
	await shot("34_atadura")
	p.drop()
	await wait(0.4)
	# oferecer comida numa conversa
	calm_at(b, Vector3(6.3, 0, 11), -PI / 2)
	a.global_position = Vector3(14, 0, 14)
	b.needs.hunger = 0.9
	var bread := new_thing("sandwich")
	p.pick_up(bread)
	await wait(0.7)
	p.interact()
	await wait(2.6)
	check(main.talk.who == b and row.call("E")[1] == "até logo", "conversa aberta, e a lista mudou")
	var n: int = main.talk._keys.find("offer")
	check(n >= 0, "da para oferecer")
	main.talk.key((KEY_1 + maxi(n, 0)) as Key)
	await wait(1.9)
	check(b._meal == bread and p.held == null, "aceitou e come")
	await shot("35_comendo")
	for i in 60:
		await wait(0.25)
		if b._meal == null:
			break
	check(b._meal == null and not bread.visible and b.needs.hunger < 0.4, "comeu tudo: fome %.2f" % b.needs.hunger)
	await wait(3.0)
	n = main.talk._keys.find("food")
	main.talk._fill()
	n = main.talk._keys.find("food")
	if main.talk.who and n >= 0:
		main.talk.key((KEY_1 + n) as Key)
		await wait(1.3)
		check(b._pointing > 0.0, "aponta onde tem comida")
		await shot("36_aponta")
	main.talk.close()
	# dois conversando: as falas se alternam
	clear_street([a, b])
	calm_at(a, Vector3(8.0, 0, 11), PI / 2)
	calm_at(b, Vector3(9.0, 0, 11), -PI / 2)
	at(Vector3(8.5, 0, 13.6), Vector3(8.5, 1.2, 11))
	var heard: Array[String] = []
	var hear := func(x: String, _s: float) -> void: heard.append(x)
	Events.spoke.connect(hear)
	for c: Citizen in [a, b]:
		c._partner = b if c == a else a
		c.state = Citizen.State.CHAT
		c._timer = 30.0
		c._talking = 0.0
	var turns: Array[String] = []
	for i in 60:
		await wait(0.25)
		var who := a.id if a._talking > 0.3 else (b.id if b._talking > 0.3 else "")
		if who != "" and (turns.is_empty() or turns[-1] != who):
			turns.append(who)
		if i == 14:
			await shot("37_dois")
	Events.spoke.disconnect(hear)
	check(heard.size() >= 3 and turns.size() >= 3, "conversa entre dois, %d vezes trocada: %s" % [turns.size(), heard])
	# sentado tambem gesticula
	calm_at(a, Vector3(12.15, 0, 7.02))
	a._seat = {"by": a, "yaw": 0.0}
	a.state = Citizen.State.SIT
	at(Vector3(12.6, 0, 9.0), Vector3(12.15, 0.9, 7.0))
	await wait(1.6)
	a._say(["A gente estava só sentada. Pode falar."], true)
	await wait(1.4)
	check(a._rig._layer.begins_with("talk") and a._rig.clip == "sit", "fala sentado com as maos: %s" % a._rig._layer)
	await shot("38_sentado_fala")
	calm_at(a, Vector3(12, 0, 11))
	calm_at(b, Vector3(20, 0, 14))
	check(p.held == null, "terminou de maos vazias")


func drag(from: Vector2, to: Vector2, turn := false) -> void:
	_mouse(from, MOUSE_BUTTON_LEFT, true)
	await wait(0.05)
	for i in 4:
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, (i + 1) / 4.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)
		await wait(0.03)
	if turn:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_R
		k.pressed = true
		Input.parse_input_event(k)
		k = k.duplicate()
		k.pressed = false
		Input.parse_input_event(k)
		await wait(0.05)
	_mouse(to, MOUSE_BUTTON_LEFT, false)
	await wait(0.4)


func click(pos: Vector2, button: MouseButton) -> void:
	_mouse(pos, button, true)
	_mouse(pos, button, false)


func _mouse(pos: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


## Pulo, corpo visivel, hora do dia, menu e cada lugar.
func new_checks() -> void:
	at(Vector3(-12, 0, 11.5), Vector3(-2, 1.6, 11.5))
	await wait(0.5)
	BodyAudio.air = 1.0
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space)
	var top := 0.0
	for i in 60:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.y)
	space = space.duplicate()
	space.pressed = false
	Input.parse_input_event(space)
	check(top > 0.35 and top < 0.6 and p.is_on_floor(), "pulou %.2f m e voltou" % top)
	at(Vector3(-12, 0, 11.5), Vector3(-11.6, 0.0, 11.5))
	await wait(0.6)
	await shot("21_meu_corpo")
	at(Vector3(-12, 0, 11.5), Vector3(-11.2, 0.0, 11.5))
	await _hold([KEY_W], 0.5)
	await shot("21b_meu_corpo_andando")
	at(Vector3(-12, 0, 11.5), Vector3(-2, 1.4, 11.5))
	var parts := p.body.find_children("*", "MeshInstance3D", true, false)
	check(parts.size() == 2 and p.body.find_children("*", "Skeleton3D", true, false).size() == 1, "corpo unico: um esqueleto, corpo e cabeca")
	var menu: GameMenu = main.menu
	for h: String in ["tarde", "noite", "dia"]:
		city.set_hour(h)
		at(Vector3(1.45, 0, 8.6), Vector3(12, 1.8, 10.5))
		await wait(0.4)
		await shot("22_" + h)
	check(city._lamp_lights.is_empty(), "de dia os postes apagam")
	menu.toggle()
	await shot("23_menu_lugares")
	check(menu.is_open and p.locked, "menu abre e trava o jogador")
	menu._tabs.current_tab = 1
	await shot("24_menu_ajustes")
	menu._tabs.current_tab = 2
	await shot("24b_menu_som")
	menu.toggle()
	check(not menu.is_open and not p.locked, "menu fecha")
	city.grieving = false
	main.music.choice = "Praça"
	check(main.music.situation().get("plaza", 0.0) == 1.0, "musica escolhida no menu")
	p.speed_scale = 5.0
	p.set_flying(true)
	menu.reset()
	check(p.speed_scale == 1.0 and not p.flying and main.music.choice == "", "tudo normal desfaz")
	for e: Dictionary in Places.LIST:
		if not e.has("scene"):
			continue
		await menu.travel(e.id)
		var from := p.global_position
		check(p.is_on_floor() and absf(p.global_position.y - city.place.to_global(city.place.spawn).y) < 0.3, "%s: em pe no chao" % e.id)
		await _hold([KEY_W], 0.8)
		check(p.global_position.distance_to(from) > 0.35, "%s: da para andar" % e.id)
		var ok := city.place.reachable.size()
		check(ok >= ceili(city.place.points.size() * 0.75), "%s: rotas ligadas %d/%d" % [e.id, ok, city.place.points.size()])
	# o corredor sem fim devolve voce ao mesmo lugar
	await menu.travel("azulejos")
	p.global_position = city.place.to_global(Vector3(0, 0, -36.5))
	await wait(0.2)
	check(city.place.to_local(p.global_position).z > -13.0, "corredor de azulejo da a volta")
	await menu.travel("casa")
	check(city.place == null and city.citizens.filter(func(c: Citizen) -> bool: return c.visible).size() >= 13, "de volta a cidade, com os moradores")


## Segura teclas por um tempo; com `photo`, fotografa e confere o agachar antes de soltar.
## Quanto do corpo esta do outro lado de uma parede: 0 = nada.
func _in_wall(c: Citizen) -> int:
	var space := p.get_world_3d().direct_space_state
	var n := 0
	var from := c._safe + Vector3.UP * 0.35
	for b: String in ["head", "chest", "hand_l", "hand_r", "foot_l", "foot_r"]:
		var to := c._rig.bone_point(b, Vector3.ZERO)
		to.y = maxf(to.y, 0.2)
		n += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Usable.WALL)).is_empty())
	return n


## Paredes, quedas, o que esta no chao, os dois botoes, arremesso por tipo, arma, nomes.
func solid_checks() -> void:
	p.drop()
	p.locked = false
	city.grieving = false
	var alive := city.citizens.filter(func(c: Citizen) -> bool: return c.state != Citizen.State.DEAD and c.cell == null)
	clear_street([])
	# 1. empurrado contra a parede, ninguem passa
	var c: Citizen = alive[0]
	calm_at(c, Vector3(5.2, 0, 7.0))
	await wait(0.2)
	for i in 6:
		c._push = Vector3(0, 0, -4)
		await wait(0.3)
	check(c.global_position.z > 6.2, "empurrado na parede, fica na rua: z %.2f" % c.global_position.z)
	# 2. andando ate o outro lado de uma parede, vai pela porta
	calm_at(c, Vector3(10.0, 0, 7.6))
	var through := 0
	var before := c.global_position
	var h: Node3D = city.get_node("Street/House4")
	c.go_to({"pos": h.global_transform * (h.get_meta("ways") as PackedVector3Array)[4]})
	var goal: Vector3 = c._path[-1] if not c._path.is_empty() else Vector3.INF
	Engine.time_scale = 4.0
	for i in 900:
		await get_tree().physics_frame
		if not p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(before + Vector3.UP * 0.95, c.global_position + Vector3.UP * 0.95, Usable.WALL)).is_empty():
			through += 1
		before = c.global_position
		if c.state != Citizen.State.WALK:
			break
	Engine.time_scale = 1.0
	check(through == 0 and c.global_position.distance_to(goal) < 1.0, "entrou em casa sem atravessar parede: %d vezes, a %.2f m do lugar" % [through, c.global_position.distance_to(goal)])
	# 3. cair encostado na parede, de todos os lados
	var bad := 0
	var n := 0
	for spot: Array in [[Vector3(5.3, 0, 6.5), Vector3(0, 0, -1)], [Vector3(5.3, 0, 6.5), Vector3(1, 0, 0)], [Vector3(-14.0, 0, 16.6), Vector3(0, 0, 1)], [Vector3(6.8, 0, 5.4), Vector3(1, 0, 0)], [Vector3(0.6, 0, 5.4), Vector3(-1, 0, 0.3)]]:
		calm_at(c, spot[0], randf() * TAU)
		await wait(0.1)
		c._go_down(spot[1], 3.0)
		await wait(1.6)
		var inside := _in_wall(c)
		n += 1
		bad += int(inside > 0)
		if inside:
			print("  na parede: ", spot, " partes ", inside)
		await wait(3.0)
	check(bad == 0, "%d quedas junto a parede, %d com o corpo dentro dela" % [n, bad])
	# 4. passar por cima de quem caiu
	calm_at(c, Vector3(9.0, 0, 11.4), PI / 2)
	await wait(0.1)
	c._go_down(Vector3(0, 0, 1), 2.0)
	await wait(1.2)
	c._timer = 30.0
	var mid := c._rig.bone_point("hips", Vector3.ZERO)
	at(Vector3(mid.x - 1.3, 0, mid.z), Vector3(mid.x + 3, 0.6, mid.z))
	var high := 0.0
	_key(KEY_W, true)
	for i in 60:
		await wait(0.05)
		high = maxf(high, p._over)
		if i == 14:
			await shot("40_por_cima")
	_key(KEY_W, false)
	check(p.global_position.x > mid.x + 0.7 and high > 0.15, "passou por cima de quem caiu: subiu %.2f, andou %.1f m" % [high, p.global_position.x - mid.x + 1.3])
	c._timer = 0.5
	# 5. a bola vai com o pe; a caixa pesada, devagar; o prato fica
	await wait(1.5)
	calm_at(c, Vector3(52, 0, 11))
	var ball := CityKit.thing("ball")
	city.add_child(ball)
	ball.global_position = Vector3(8, 0, 11.4)
	var box := _heavy(Vector3(8, 0, 12.6))
	await wait(0.2)
	at(Vector3(7.0, 0, 11.4), Vector3(12, 0.8, 11.4))
	_key(KEY_W, true)
	await wait(1.4)
	_key(KEY_W, false)
	var rolled := ball.global_position.x - 8.0
	at(Vector3(7.0, 0, 12.6), Vector3(12, 0.8, 12.6))
	_key(KEY_W, true)
	await wait(1.6)
	var slow := p.velocity.length()
	_key(KEY_W, false)
	await wait(1.0)
	check(rolled > 0.6, "a bola rola com o pe: %.1f m" % rolled)
	check(box.global_position.x > 8.05 and box.global_position.x < 9.4 and slow < 1.2, "caixa de %.0f kg: andou %.2f m, e eu a %.1f m/s" % [box.kilos(), box.global_position.x - 8.0, slow])
	box.queue_free()
	# 6. bola: apanha e devolve. Sem dor
	var facts := Events.facts.size()
	calm_at(c, Vector3(11.0, 0, 11.4), -PI / 2)
	at(Vector3(7.0, 0, 11.4), Vector3(11, 1.7, 11.4))
	p.pick_up(ball)
	await wait(0.8)
	p.secondary(true)
	await wait(0.4)
	check(p.aiming and p._arc.visible and p._arc.multimesh.visible_instance_count > 3, "botao direito mira a bola, com o caminho a vista")
	await shot("41_mira_bola")
	p.primary()
	p.secondary(false)
	await wait(0.9)
	var caught := c._catch == ball
	await shot("42_apanhou")
	await wait(2.4)
	var did := Events.facts.slice(facts).map(func(f: Dictionary) -> String: return f.did)
	check(caught and p.held == ball and c.health == 3.0 and did.has("jogou bola com"), "apanhou e devolveu a bola: %s" % [did])
	p.drop()
	# 7. faca: reta, crava na pessoa ou na parede
	var knife := _knife()
	at(Vector3(7.0, 0, 11.4), Vector3(11, 1.25, 11.4))
	calm_at(c, Vector3(11.0, 0, 11.4), -PI / 2)
	c.health = 9.0
	p.pick_up(knife)
	await wait(0.8)
	p.secondary(true)
	await wait(0.3)
	p.primary()
	p.secondary(false)
	await wait(0.8)
	check(knife.get_parent() is BoneAttachment3D and c.health < 9.0 and c.wounds.cuts.size() > 0, "faca jogada crava: presa em %s, vida %.1f" % [knife.get_parent().name, c.health])
	at(c.global_position + Vector3(-1.3, 0, 0.5), c.global_position + Vector3(0, 1.2, 0))
	await shot("43_faca_cravada")
	at(c.global_position + Vector3(-0.3, 0, 1.4), knife.global_position)
	await shot("43b_faca")
	knife.reparent(city)
	knife.carried = false
	at(Vector3(5.2, 0, 9.5), Vector3(5.6, 1.7, 6.0))
	calm_at(c, Vector3(52, 0, 11))
	p.pick_up(knife)
	await wait(0.8)
	p.throw_speed(knife)
	p.aiming = true
	p.throw()
	p.aiming = false
	await wait(1.0)
	check(knife.global_position.y > 0.6 and not knife._flying, "faca crava na parede, a %.2f m de altura" % knife.global_position.y)
	await shot("44_faca_parede")
	# 8. camera: mira, vira junto, fotografa
	var cam := CityKit.thing("ball")
	cam.queue_free()
	var polaroid: Usable = city.find_child("Polaroid", true, false)
	p.pick_up(polaroid)
	await wait(0.8)
	p.secondary(true)
	await wait(0.6)
	var yaw := p.rotation.y
	p.look(Vector2(160, 0))
	check(p.zoom > 0.9 and absf(p.rotation.y - yaw) > 0.1 and absf(p.cam.fov - Photo.FOV) < 0.5, "camera no olho, e da para virar")
	await shot("45_visor")
	var shots := Events.facts.filter(func(f: Dictionary) -> bool: return f.did == "fotografou").size()
	p.primary()
	await wait(3.0)
	check(Events.facts.filter(func(f: Dictionary) -> bool: return f.did == "fotografou").size() == shots + 1 and p.aiming, "fotografou mirando")
	p.secondary(false)
	await wait(0.6)
	p.drop()
	# 9. revolver
	var gun := Things.make("revolver")
	city.add_child(gun)
	gun.global_position = p.global_position + Vector3.UP
	var rounds := Things.make("cartridges")
	city.add_child(rounds)
	rounds.global_position = p.global_position + Vector3.UP
	p.store(rounds)
	p.pick_up(gun)
	at(Vector3(7.0, 0, 11.4), Vector3(12, 1.2, 11.4))
	await wait(1.0)
	await shot("46_revolver")
	calm_at(c, Vector3(12.0, 0, 11.4), -PI / 2)
	c.health = 9.0
	var other: Citizen = alive[1]
	calm_at(other, Vector3(13.0, 0, 14.0), -PI / 2)
	p.secondary(true)
	await wait(0.9)
	await shot("47_mira")
	var fear := other.fear
	calm_at(c, Vector3(12.0, 0, 11.4), -PI / 2) # apontar ja assusta: volta para a mira
	c.health = 9.0
	await wait(0.05)
	p.primary()
	await wait(0.05)
	await shot("48_tiro")
	p.secondary(false)
	await wait(0.4)
	check(gun.left == 5 and c.health < 8.0, "tiro acertou: vida %.1f, balas %d" % [c.health, gun.left])
	check(other.fear > fear + 0.4 and other.state in [Citizen.State.FLEE, Citizen.State.PAIN, Citizen.State.HIDE], "quem ouviu fugiu: %s" % Citizen.State.keys()[other.state])
	at(Vector3(5.2, 0, 9.5), Vector3(5.4, 1.5, 6.0))
	await wait(0.6)
	for i in 6:
		p.primary()
		await wait(0.6)
	check(gun.left == 0 and not BulletHole._all.is_empty(), "tambor vazio, marcas na parede: %d" % BulletHole._all.size())
	p.use_held()
	await wait(1.8)
	check(gun.left == 6 and rounds.left == 18, "recarregou: %d no tambor, %d na caixa" % [gun.left, rounds.left])
	p.drop()
	# 10. aceno, nome e jeito: com quem ainda nao sofreu nada
	c = alive[2]
	calm_at(c, Vector3(8.6, 0, 11.4), -PI / 2)
	c.health = 3.0
	c.trust = 0.4
	at(Vector3(7.0, 0, 11.4), Vector3(8.6, 1.5, 11.4))
	p.secondary(true)
	await wait(0.5)
	check(p.hands._waving > 0.0 and c._wave > 0.0, "acenei, e acenaram de volta")
	await shot("49_aceno")
	await wait(0.5)
	await shot("49b_aceno")
	await wait(1.0)
	await shot("49c_parado")
	check(c.called() == "" and main._verb(c) == "E  conversar", "ainda e um desconhecido")
	c.known = 0
	c._talking = 0.0
	c.talk()
	await wait(1.4)
	check(main.talk._keys[0] == "name", "da para perguntar o nome")
	main.talk.key(KEY_1)
	await wait(1.6)
	check(c.known == 1 and main._verb(c).ends_with(c.persona.first) and main.talk._keys[0] == "self", "agora tem nome: %s" % c.persona.name)
	await shot("50_nome")
	main.talk.close()
	var names := {}
	var kinds := {}
	for o in city.citizens:
		names[o.persona.first] = true
		kinds[o.persona.kind] = true
	check(names.size() >= City.PEOPLE - 1 and kinds.size() >= 6, "%d nomes e %d jeitos na cidade" % [names.size(), kinds.size()])
	# 11. jornal
	NewsPanel.open(CityKit.thing("newspaper"))
	await wait(0.4)
	check(main.news.is_open and p.locked, "jornal aberto")
	await shot("51_jornal")
	main.news.close()
	var one := Gazette.edition(3, city)
	check(str(one) == str(Gazette.edition(3, city)) and str(one) != str(Gazette.edition(4, city)), "cada edicao e sempre a mesma, e diferente das outras")
	Events.facts.clear()


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _heavy(pos: Vector3) -> Usable:
	var u := Things.build("tv_stand", ["móvel", [], {"mass": 26.0}])
	city.add_child(u)
	u.global_position = pos
	return u


func _knife() -> Usable:
	var u := Things.build("kitchen_knife", ["faca", ["cuts", "metal"], {}])
	city.add_child(u)
	u.global_position = p.global_position + Vector3.UP
	return u


## A cidade que nasce andando: sai do beco, quadras, transito, dirigir, taxi, semente.
func town_checks() -> void:
	p.drop()
	p.locked = false
	var town := city.town
	at(Vector3(60, 0, 12.6), Vector3(90, 1.5, 12.6))
	await wait(4.0)
	check(town.cells.has(Vector2i.ZERO), "a primeira quadra nasceu")
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await wait(5.0)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	check(p.global_position.x > 73.0 and absf(p.global_position.y) < 0.05, "saiu do beco andando: %s" % p.global_position)
	at(Vector3(72.3, 0, 13.0), Vector3(90, 1.5, 6))
	await shot("60_avenida")
	# os caminhos: todo ponto da quadra se alcanca, sem parede no meio
	var space := p.get_world_3d().direct_space_state
	for c: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, -1)]:
		p.arrive(town.arrival("rua:%d:%d" % [c.x, c.y]).pos, 0)
		town.settle(p.global_position)
		await wait(0.3)
		var bad := 0
		var links := 0
		for id: int in town.cells[c].points:
			for o in city._astar.get_point_connections(id):
				links += 1
				var ray := PhysicsRayQueryParameters3D.create(city._astar.get_point_position(id) + Vector3.UP * 0.95, city._astar.get_point_position(o) + Vector3.UP * 0.95, Usable.WALL)
				if not space.intersect_ray(ray).is_empty():
					bad += 1
					print("  parede no caminho: ", c, " ", id % 100, " -> ", o % 100)
		check(bad == 0 and links > 30, "quadra %s (%s): %d ligacoes, %d ruins" % [c, town.cells[c].kind, links, bad])
	# o mesmo lugar, duas vezes, e igual
	var a := _print_of(Vector2i(2, -1))
	p.arrive(town.arrival("rua:9:6").pos, 0)
	town.settle(p.global_position)
	await wait(3.0)
	check(not town.cells.has(Vector2i(2, -1)), "a quadra distante se desfez")
	p.arrive(town.arrival("rua:2:-1").pos, 0)
	town.settle(p.global_position)
	await wait(0.4)
	check(_print_of(Vector2i(2, -1)) == a, "voltou igual: %s" % a.substr(0, 60))
	# levar uma coisa: nao renasce
	p.arrive(town.arrival("rua:0:0").pos, 0)
	town.settle(p.global_position)
	await wait(0.4)
	var u: Usable = town.cells[Vector2i.ZERO].things[0]
	var had: int = town.cells[Vector2i.ZERO].things.size()
	p.pick_up(u)
	await wait(0.6)
	p.arrive(town.arrival("rua:9:6").pos, 0)
	town.settle(p.global_position)
	await wait(3.0)
	check(is_instance_valid(u) and p.held == u, "o que se leva vai junto")
	p.consume(u)
	p.arrive(town.arrival("rua:0:0").pos, 0)
	town.settle(p.global_position)
	await wait(0.4)
	check(town.cells[Vector2i.ZERO].things.size() == had - 1, "e nao nasce de novo: %d -> %d" % [had, town.cells[Vector2i.ZERO].things.size()])
	# transito: anda, nao bate, nao passa por cima de quem esta na faixa
	p.arrive(town.arrival("rua:1:0").pos, 0)
	town.settle(p.global_position)
	var moved := {}
	var hits := 0
	for i in 300:
		await wait(0.1)
		var run := town.cars.filter(func(o: Car) -> bool: return o.mode == Car.Mode.TRAFFIC)
		for o: Car in run:
			moved[o] = float(moved.get(o, 0.0)) + absf(o.speed) * 0.1
			for q: Car in town.cars:
				if q != o and q.global_position.distance_to(o.global_position) < 1.9:
					hits += 1
					if o.get_instance_id() < q.get_instance_id() or q.mode != Car.Mode.TRAFFIC:
						print("  encostados: %s (%s %.1f m/s, rumo %d) e %s (%s %.1f m/s, rumo %d)" % [o.global_position, Car.Mode.keys()[o.mode], o.speed, roundi(rad_to_deg(o.rotation.y)), q.global_position, Car.Mode.keys()[q.mode], q.speed, roundi(rad_to_deg(q.rotation.y))])
	var far := moved.values().filter(func(m: float) -> bool: return m > 25.0).size()
	check(far >= 4 and hits < 6, "transito: %d de %d carros andaram, %d encostadas" % [far, moved.size(), hits])
	var car: Car = town.cars.filter(func(o: Car) -> bool: return o.mode == Car.Mode.TRAFFIC)[0]
	town.send(car, Vector2i(1, 0), Vector2i.DOWN, town.cross(Vector2i(1, 0)) + Vector3(-Town.LANE, 0, 14))
	at(town.cross(Vector2i(1, 0)) + Vector3(-Town.LANE, 0, 30), town.cross(Vector2i(1, 0)) + Vector3(-Town.LANE, 1.3, 14))
	await wait(4.0)
	for i in 60: # pode ter parado antes, para outra pessoa
		if car.speed < 0.6 and car.global_position.distance_to(p.global_position) < 9.0:
			break
		await wait(0.1)
	check(car.speed < 0.6 and car.global_position.distance_to(p.global_position) > 2.2 and car.global_position.distance_to(p.global_position) < 9.0, "o carro para para voce: a %.1f m" % car.global_position.distance_to(p.global_position))
	await shot("61_carro_parou")
	# pedir o carro e dirigir
	at(car.to_global(Vector3(-1.7, 0, 0.2)), car.global_position + Vector3.UP * 0.9)
	await wait(0.2)
	check(p.target() == car, "carro na mira: %s" % [p.target()])
	car.use(p) if not car.taxi else car.drive(p)
	await wait(0.6)
	check(p.car == car and car.player_drives(), "ao volante")
	var from := car.global_position
	_key(KEY_W, true)
	await wait(2.0)
	check(car.speed > 4.0 and car.global_position.distance_to(from) > 4.0, "dirigiu: %.1f m/s, %.1f m" % [car.speed, car.global_position.distance_to(from)])
	_key(KEY_A, true)
	await shot("62_dirigindo")
	_key(KEY_W, false)
	await wait(0.5)
	_key(KEY_A, false)
	_key(KEY_SPACE, true)
	await wait(1.6)
	_key(KEY_SPACE, false)
	check(absf(car.speed) < 0.2, "freou")
	# contra a parede
	car.global_position = town.corner(Vector2i(1, 0)) + Vector3(9, 0, 36)
	car.rotation.y = -PI / 2
	_key(KEY_W, true)
	await wait(3.0)
	_key(KEY_W, false)
	check(car.global_position.x < town.corner(Vector2i(1, 0)).x + Town.ROAD - 0.5 or town.cells[Vector2i(1, 0)].kind != "predios", "predio segura o carro")
	await wait(0.4)
	car.speed = 0.0
	p.interact()
	await wait(0.4)
	check(p.car == null and p.global_position.distance_to(car.global_position) < 3.2 and p._can_stand(), "saiu do carro")
	# atropelar
	car.global_position = town.cross(Vector2i(1, 0)) + Vector3(0, 0, 14)
	car.rotation.y = PI
	var v: Citizen = city.citizens.filter(func(o: Citizen) -> bool: return o.state != Citizen.State.DEAD and o.visible)[0]
	calm_at(v, car.global_position + Vector3(0, 0, 9))
	car.drive(p)
	_key(KEY_W, true)
	await wait(2.6)
	_key(KEY_W, false)
	_key(KEY_SPACE, true)
	await wait(1.2)
	_key(KEY_SPACE, false)
	check(v.state in [Citizen.State.DOWN, Citizen.State.GET_UP, Citizen.State.DEAD, Citizen.State.PAIN] and Events.facts.any(func(f: Dictionary) -> bool: return f.what == v.id), "atropelou: %s, vida %.1f" % [Citizen.State.keys()[v.state], v.health])
	car.speed = 0.0
	car.leave()
	# taxi: apito, painel, viagem ate uma rua e ate um lugar, e volta
	p.arrive(town.corner(Vector2i(1, 0)) + Vector3(2.0, 0, 40), -PI / 2)
	town.settle(p.global_position)
	await wait(0.5)
	check(town.hail(p.global_position), "taxi chamado")
	var cab: Car = null
	for i in 200:
		await wait(0.1)
		for o in town.cars:
			if o.taxi and o.mode == Car.Mode.TRAFFIC and o.hailed > 0.0 and o.speed < 0.5 and o.global_position.distance_to(p.global_position) < 9.0:
				cab = o
		if cab:
			break
	check(cab != null, "o taxi veio e encostou")
	if cab == null:
		cab = town.cars.filter(func(o: Car) -> bool: return o.taxi and o.driver != null)[0]
	cab.speed = 0.0
	at(cab.global_position + Vector3(-2.6, 0, 2.4), cab.global_position + Vector3.UP)
	await shot("63_taxi")
	cab.use(p)
	await wait(0.2)
	check(main.taxi.is_open, "painel do taxi")
	main.taxi.choose(0)
	await wait(2.0)
	await shot("64_carona")
	await wait(4.5)
	check(p.car == null and town.cells.has(town.cell_of(p.global_position)) and city.where.begins_with("rua:"), "chegou: %s" % town.place_name(p.global_position))
	await shot("65_chegada")
	var waiting: Car = town.cars.filter(func(o: Car) -> bool: return o.taxi and o.driver != null)[0]
	town.ride(waiting, "vila", main.menu)
	await wait(8.0)
	check(city.place != null and p.car == null and not town.visible, "de taxi ate a vila")
	var there: Array = city.place.get_children().filter(func(o: Node) -> bool: return o is Car)
	check(there.size() == 1, "um taxi espera na vila")
	if not there.is_empty():
		at((there[0] as Car).to_global(Vector3(-2.4, 0, -3.0)), (there[0] as Car).global_position + Vector3.UP)
		await shot("66_vila")
		town.ride(there[0], "rua", main.menu)
		await wait(8.0)
	check(city.place == null and p.car == null and town.visible, "voltou para casa")
	check(town.street_name(0, 3) != town.street_name(1, 3), "ruas com nome: %s, %s" % [town.street_name(0, 0), town.street_name(1, 0)])


## Materiais, vidro, agua, chuva, mapa, membros que se soltam, carros que amassam, gente que desvia: -- --smoke --destruicao
func wreck_checks() -> void:
	p.drop()
	p.locked = false
	city.grieving = false
	var c: Citizen = city.citizens.filter(func(o: Citizen) -> bool: return o.state != Citizen.State.DEAD and o.cell == null)[0]
	clear_street([])
	# 1. cada material, a sua velocidade
	at(Vector3(7.0, 0, 9.0), Vector3(12, 0.0, 9.0))
	var broke := {}
	for q: Array in [["bottle", 7.0, true], ["cup", 7.0, true], ["apple", 9.0, true], ["ball", 10.0, false], ["book", 9.0, false], ["bottle", 1.6, false], ["egg", 9.0, true], ["chalk", 6.0, true]]:
		var u := CityKit.thing(q[0])
		city.add_child(u)
		u.global_position = Vector3(9.5, 0.6 if q[2] else 0.25, 9.0)
		u.fly(Vector3(0, -float(q[1]), 0), u.global_position)
		await wait(0.7)
		var gone := not u.visible
		broke["%s a %.1f" % [q[0], q[1]]] = gone == q[2]
		if not gone:
			u.queue_free()
	check(broke.values().all(func(o: bool) -> bool: return o), "cada material quebra na sua hora: %s" % [broke])
	check(Debris.count() > 25 and Fluid.count() > 0, "%d pedacos no chao, %d manchas" % [Debris.count(), Fluid.count()])
	var shard := city.get_children().filter(func(n: Node) -> bool: return n is Usable and (n as Usable).item_name.begins_with("caco"))
	check(not shard.is_empty() and (shard[0] as Usable).has_tag("cuts"), "sobrou caco que corta: %d" % shard.size())
	at(Vector3(8.2, 0, 9.0), Vector3(9.7, 0.0, 9.0))
	await wait(0.3)
	await shot("70_cacos")
	# metal amassa
	var bell := CityKit.thing("hand_bell")
	city.add_child(bell)
	bell.set_meta("made_of", "metal")
	bell.global_position = Vector3(9.5, 1.0, 9.0)
	var metal := bell.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var old := metal.mesh
	bell.fly(Vector3(0, -8, 0), bell.global_position)
	await wait(0.8)
	check(bell.visible and metal.mesh != old, "metal amassa e fica")
	bell.queue_free()
	# 2. janela de casa
	var pane: MeshInstance3D = null
	for g: Node in city.get_node("Street").find_children("Glass*", "MeshInstance3D", true, false):
		if (g as MeshInstance3D).visible and g.get_child_count() > 0:
			pane = g
			break
	if pane:
		var body := pane.get_child(0) as Node3D
		Matter.strike({"collider": body, "position": pane.global_position, "normal": Vector3.BACK}, Vector3.FORWARD, 2.0, false)
		check(not pane.visible, "janela quebrou")
	else:
		check(false, "janela de casa encontrada")
	# 3. chuva
	city.sky.become("temporal", true)
	at(Vector3(9, 0, 12), Vector3(30, 1.7, 12))
	await wait(1.5)
	check(city.sky.falls_on(Vector3(9, 1, 12)) and not city.sky.falls_on(Vector3(3.5, 1, 3)), "chove na rua, nao em casa")
	check(city.sky.wet > 0.5 and city.sky.grip() < 0.8, "chao molhado: %.2f" % city.sky.wet)
	await shot("71_temporal")
	city.sky.become("seco", true)
	city.sky.wet = 0.0
	# 4. o mapa
	main.map.toggle()
	await wait(0.2)
	check(main.map.is_open and p.locked and main.map._list.size() >= 5, "mapa aberto: %d locais" % main.map._list.size())
	main.map.mark_site(main.map._list[2])
	await shot("72_mapa")
	main.map.toggle()
	check(not main.map.is_open and not p.locked, "mapa fechado")
	main.keys.shown = false
	at(Vector3(9, 0, 12), Vector3(30, 1.7, 12))
	await shot("73_mapa_pequeno")
	main.map.shown = false
	await wait(0.1)
	check(not main.map.visible, "mapa pequeno escondido")
	main.map.shown = true
	main.map.mark = {}
	main.keys.shown = true
	# outra semente, outros lugares
	var here := city.town.marks.region(Vector2i.ZERO).keys()
	var seed_ := Events.run_seed
	Events.run_seed = seed_ + 1
	var there := Landmarks.new(city.town.kit.mats).region(Vector2i.ZERO).keys()
	Events.run_seed = seed_
	check(here != there and here.size() == Landmarks.KINDS.size() - 2, "outra semente muda os locais")
	# 5. gente contorna o que esta no caminho
	calm_at(c, Vector3(10.0, 0, 11.4), PI / 2)
	var box := _heavy(Vector3(13.0, 0, 11.4))
	box.collision_layer = Usable.WORLD
	await wait(0.2)
	c._path = [Vector3(17.0, 0, 11.4)] as Array[Vector3]
	c._seat = {}
	c.state = Citizen.State.WALK
	var inside := 0
	for i in 420:
		await get_tree().physics_frame
		if box.global_position.distance_to(Vector3(c.global_position.x, box.global_position.y, c.global_position.z)) < 0.36:
			inside += 1
		if c.state != Citizen.State.WALK:
			break
	check(inside == 0 and c.global_position.x > 14.5, "contornou a caixa: %d quadros dentro, chegou a x %.1f" % [inside, c.global_position.x])
	box.queue_free()
	# 6. cortar sempre no mesmo braco
	calm_at(c, Vector3(11.0, 0, 11.4), -PI / 2)
	c.health = 60.0
	at(Vector3(9.4, 0, 11.4), Vector3(11, 1.2, 11.4))
	await wait(0.2)
	var cut := 0
	var elbow := c._rig.bone_point("fore_r", Vector3.ZERO)
	var wrist := c._rig.bone_point("fore_r", Vector3(0, 0.17, 0))
	c.hurt({"weapon": "faca", "cuts": true, "kind": "slash", "from": wrist - Vector3(0.6, 0, 0), "way": Vector3(1, 0, 0), "sweep": Vector3(0, -1, 0), "part": "chest", "scale": 0.3, "by": p})
	c._wrap("fore_r", c._rig.bone_point("fore_r", Vector3(0, 0.1, 0)))
	c.health = 60.0
	while cut < 9 and not c.hit_body.gone.has("fore_r"):
		elbow = c._rig.bone_point("fore_r", Vector3(0, 0.05, 0))
		c.hurt({"weapon": "faca", "cuts": true, "kind": "slash", "from": elbow - Vector3(0.6, 0, 0), "way": Vector3(1, 0, 0), "sweep": Vector3(0, -1, 0), "part": "fore_r", "scale": 0.5, "by": p})
		cut += 1
		await wait(0.15)
	var parts := city.get_children().filter(func(n: Node) -> bool: return n is Usable and (n as Usable).has_tag("flesh"))
	if not parts.is_empty(): # sai como estava: pele cortada e a carne de cada corte
		var limb := (parts[0] as Node).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var open_skin := 0
		var flesh := 0
		var rest := 0
		for s in limb.mesh.get_surface_count():
			var look := limb.mesh.surface_get_material(s) as ShaderMaterial
			if look and look.shader.resource_path.ends_with("wound_flesh.gdshader"):
				flesh += 1
			elif look and int(look.get_shader_parameter("count")) > 0:
				open_skin += 1
				rest += int((limb.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0)
		check(open_skin > 0 and flesh > 0 and rest == open_skin, "a parte solta guarda os cortes: %d peles cortadas, %d carnes" % [open_skin, flesh])
		check((parts[0] as Node).get_children().any(func(n: Node) -> bool: return n.name.begins_with("Bandagem")), "e a atadura foi junto")
	check(c.hit_body.gone.has("fore_r") and parts.size() == 1 and cut >= 5, "o antebraco se soltou no corte %d: %s" % [cut, parts.map(func(u: Usable) -> String: return u.item_name)])
	check(Fluid.count("sangue") > 2 and c._bleed > 0.0, "sangue no chao: %d manchas" % Fluid.count("sangue"))
	await wait(0.6)
	at(c.global_position + Vector3(-1.7, 0, 0.6), c.global_position + Vector3(0, 0.9, 0))
	await shot("74_sem_antebraco")
	if not parts.is_empty():
		var part: Usable = parts[0]
		at(part.global_position + Vector3(-0.9, 0, 0.5), part.global_position)
		await shot("75_antebraco")
		p.pick_up(part)
		await wait(0.8)
		check(p.held == part, "da para levar")
		p.drop()
	c.bandaged()
	check(c._bleed == 0.0, "atadura estanca")
	c.health = 60.0
	# com a faca na mao, golpe a golpe, no mesmo lugar
	var blade := _knife()
	p.pick_up(blade)
	await wait(0.8)
	var other: Citizen = city.citizens.filter(func(o: Citizen) -> bool: return o != c and o.state != Citizen.State.DEAD and o.cell == null)[0]
	var hits := 0
	while hits < 16 and other.hit_body.gone.is_empty():
		calm_at(other, Vector3(16.0, 0, 11.4), -PI / 2)
		other.health = 60.0
		other.fear = 0.0
		await wait(0.15)
		var arm := other._rig.bone_point("fore_l", Vector3(0, 0.08, 0))
		at(Vector3(arm.x - 1.0, 0, arm.z), arm)
		p.attack()
		hits += 1
		await wait(0.9)
	check(not other.hit_body.gone.is_empty(), "faca na mao: algo se soltou em %d golpes: %s, contagem %s" % [hits, other.hit_body.gone.keys(), other._chops])
	calm_at(other, Vector3(52, 0, 11))
	other.bandaged()
	p.drop()
	# 7. perna: nao levanta mais
	cut = 0
	while cut < 9 and not c._legless:
		var knee := c._rig.bone_point("shin_l", Vector3(0, 0.05, 0))
		c.hurt({"weapon": "faca", "cuts": true, "kind": "slash", "from": knee - Vector3(0.6, 0, 0), "way": Vector3(1, 0, 0), "sweep": Vector3(0, -1, 0), "part": "shin_l", "scale": 0.5, "by": p})
		cut += 1
		await wait(0.15)
	await wait(6.0)
	check(c._legless and c.state == Citizen.State.DOWN, "sem a perna, fica no chao: %s" % Citizen.State.keys()[c.state])
	at(c.global_position + Vector3(-2.0, 0, 1.0), c.global_position + Vector3(0, 0.3, 0))
	await shot("76_no_chao")
	# 8. carro
	var town := city.town
	p.arrive(town.arrival("rua:1:0").pos, 0)
	town.settle(p.global_position)
	await wait(0.5)
	var car := town._add_car(false, RandomNumberGenerator.new())
	car.global_position = town.corner(Vector2i(1, 0)) + Vector3(9.2, 0, 36)
	await wait(0.2)
	var body := car.damage._mesh
	var size_ := body.mesh.get_aabb().size
	var nose := car.to_global(Vector3(0.3, 0.6, -2.0))
	car.batter(nose, car.global_basis.z, 14.0)
	check(body.mesh.get_aabb().size.z < size_.z - 0.02 and car.damage.health < 0.7, "a frente afundou: %.2f -> %.2f m, motor %.2f" % [size_.z, body.mesh.get_aabb().size.z, car.damage.health])
	at(car.to_global(Vector3(-2.4, 0, -3.4)), car.global_position + Vector3.UP * 0.6)
	await wait(0.3)
	await shot("77_carro_batido")
	for i in 6:
		car.batter(car.to_global(Vector3(-0.8, 0.8, 0.3 * i - 0.8)), car.global_basis.x, 8.0)
	await wait(4.5)
	check(car.damage.pace() < 0.9 and Fluid.count("óleo") > 0 and Fluid.count("gasolina") > 0, "vaza oleo e gasolina, corre menos: %.2f" % car.damage.pace())
	await shot("78_carro_fumaca")
	# 9. a piscina
	var pool: Dictionary = town.marks.region(Vector2i.ZERO).values().filter(func(e: Dictionary) -> bool: return e.kind == "piscina")[0]
	p.arrive(town.arrival("rua:%d:%d" % [pool.cell.x, pool.cell.y]).pos, 0)
	town.settle(p.global_position)
	await wait(0.5)
	var o := town.corner(pool.cell)
	var mid := o + Vector3(Landmarks.POOL.get_center().x, 0, Landmarks.POOL.get_center().y)
	at(mid + Vector3(0, 0.0, 11.5), mid)
	await wait(0.4)
	await shot("79_piscina")
	var light := CityKit.thing("ball")
	var weight := _knife()
	for u: Usable in [light, weight]:
		if not u.is_inside_tree():
			city.add_child(u)
		u.global_position = mid + Vector3(1.0 if u == light else -1.0, 0.8, 0)
		u.carried = false
		u.fly(Vector3(0, -1, 0), u.global_position)
	await wait(5.0)
	check(light.global_position.y > float(Landmarks.DEPTHS.piscina[0]) - 0.3 and weight.global_position.y < -1.0, "bola boia (%.2f), metal afunda (%.2f)" % [light.global_position.y, weight.global_position.y])
	p.global_position = mid + Vector3(0, -0.5, 0)
	p.velocity = Vector3.ZERO
	await wait(3.0)
	check(Water.depth(p.global_position) > 1.2 and p.cam.global_position.y > float(Landmarks.DEPTHS.piscina[0]) - 0.05, "boiando com os olhos de fora: agua %.2f, olhos %.2f" % [Water.depth(p.global_position), p.cam.global_position.y])
	await shot("80_nadando")
	_key(KEY_W, true)
	_key(KEY_SPACE, true)
	p.rotation.y = 0.0
	await wait(16.0)
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	check(p.global_position.y > -0.1, "saiu da piscina: %s" % (p.global_position - mid))
	await swim_checks()
	# 10. as estatuas e os outros locais, de perto e de longe
	for e: Dictionary in town.marks.region(Vector2i.ZERO).values():
		p.arrive(town.arrival("rua:%d:%d" % [e.cell.x, e.cell.y]).pos, 0)
		town.settle(p.global_position)
		var mid2 := town.corner(e.cell) + Vector3(40, 0, 40)
		at(town.corner(e.cell) + Vector3(4.0, 0, 4.0), mid2 + Vector3.UP * (14 if e.get("tall", false) else 4))
		await wait(0.6)
		await shot("81_%s" % e.kind)
	var tall: Dictionary = town.marks.region(Vector2i.ZERO).values().filter(func(e: Dictionary) -> bool: return e.kind == "estatua")[0]
	at(town.corner(tall.cell) + Vector3(4.0, 0, -80.0), town.corner(tall.cell) + Vector3(40, 18, 40))
	await wait(1.5)
	await shot("82_estatua_longe")


func _print_of(c: Vector2i) -> String:
	var out: PackedStringArray = [city.town.cells[c].kind]
	for n: Node3D in (city.town.cells[c].root as Node3D).find_children("*", "StaticBody3D", true, false):
		if not n is Usable or not (n as Usable).has_tag("portable"):
			out.append("%s%.1f,%.1f" % [n.name.left(3), n.global_position.x, n.global_position.z])
	return " ".join(out)


func _hold(keys: Array, seconds: float, photo := "") -> void:
	for down: bool in [true, false]:
		for k: Key in keys:
			var e := InputEventKey.new()
			e.physical_keycode = k
			e.pressed = down
			Input.parse_input_event(e)
		if down:
			await wait(seconds)
			if photo != "":
				check(p.crouching and p.cam.position.y < 1.1 and p._shape.shape.height < 1.2, "agachou")
				await shot(photo)
	await wait(0.6)


## A cidade acaba no mar; as aguas onde se nada tem fundo, superficie e por onde sair.
func swim_checks() -> void:
	var town := city.town
	check(town.kind_of(Vector2i(40, 0)) == "mar" and town.kind_of(Vector2i(3, 18)) == "mar" and town.kind_of(Vector2i(3, -23)) == "mar" and not Town.exists(Vector2i(41, 0)), "o mar cerca a cidade")
	for q: Array in [[Vector2i(39, -3), Vector3(84, 0.1, 30), -PI / 2], [Vector2i(8, 17), Vector3(30, 0.1, 84), PI], [Vector2i(8, -22), Vector3(30, 0.1, -3), 0.0]]:
		var o := town.corner(q[0])
		p.arrive(o + q[1], q[2])
		town.settle(p.global_position)
		await wait(0.4)
		check(p.is_on_floor() and Shore.out(p.global_position).length() < Shore.DECK, "o passeio segura os pes: %.2f" % p.global_position.y)
		var out := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
		p.global_position += out * 48.0
		p.global_position.y = -1.5
		p.velocity = Vector3.ZERO
		var from := Shore.out(p.global_position).length()
		await wait(4.0)
		check(Water.depth(p.global_position) > 1.2 and Shore.out(p.global_position).length() < from - 2.0, "o mar traz de volta: %.1f -> %.1f m" % [from, Shore.out(p.global_position).length()])
	for kind: String in Landmarks.WET:
		var found: Array[Dictionary] = []
		for x in 8:
			for y in 8:
				for e: Dictionary in town.marks.region(Vector2i(x, y - 4)).values():
					if e.kind == kind:
						found.append(e)
		check(not found.is_empty(), "ha %s na cidade: %d" % [kind, found.size()])
		if found.is_empty():
			continue
		var o := town.corner(found[0].cell)
		var hole: Rect2 = Landmarks.HOLES[kind]
		p.arrive(o + Vector3(12, 0.1, 40), 0)
		town.settle(p.global_position)
		p.global_position = o + Vector3(hole.position.x + hole.size.x * 0.3, -1.0, hole.position.y + hole.size.y * 0.72)
		p.velocity = Vector3.ZERO
		await wait(2.5)
		check(Water.depth(p.global_position) > 1.2, "da para nadar em %s: agua %.2f" % [kind, Water.depth(p.global_position)])
		BodyAudio.air = 1.0
	BodyAudio.air = 1.0


## A cidade se limpa: alguem esfrega o sangue, e o corpo some quando ninguem olha.
func tidy_checks() -> void:
	Dread.on = false
	Dread.scenes.clear()
	city.mourning = false
	for i in range(Fluid._all.size() - 1, -1, -1):
		Fluid.erase_near(p.global_position, 60.0)
	var sound := whole_people()
	var c := sound[0]
	c.show_up(true)
	clear_street([c])
	at(Vector3(6, 0, 11.5), Vector3(12, 1.0, 11.5))
	calm_at(c, Vector3(11.0, 0, 12.4), -PI / 2)
	c._clock = 60.0
	c.fear = 0.0
	c.horror = 0.0
	c._ache = {}
	var f := Fluid.stain(Vector3(8.6, 0.0, 11.2), Vector3.UP, "sangue", 0.3)
	f._born -= 60000
	c._seat = {}
	c.state = Citizen.State.IDLE
	c._timer = 5.0
	Tidy.on = true
	await wait(7.0)
	check(c.state == Citizen.State.ACT and c._seat.get("kind", "") == "scrub", "alguem ajoelha para limpar: estado %d" % c.state)
	await shot("95_limpando")
	await wait(14.0)
	check(not is_instance_valid(f), "a mancha saiu")
	# o corpo
	var dead := sound[1]
	dead.show_up(true)
	calm_at(dead, Vector3(16.0, 0, 11.5), 0.0)
	Dread.on = true
	dead.die("teste", false)
	city.mourning = false
	var tidy: Tidy = city.find_children("*", "Tidy", false, false)[0]
	tidy.body_wait = 3.0
	tidy.unseen = 2.0
	await wait(1.0)
	at(Vector3(6, 0, 11.5), dead.global_position + Vector3.UP * 0.2)
	city.mourning = false
	await wait(5.0)
	check(dead.visible, "olhando, o corpo fica")
	at(Vector3(6, 0, 11.5), Vector3(-10, 1.6, 11.5))
	city.mourning = false
	await wait(5.0)
	var cloth: Array = city._things.filter(func(u: Variant) -> bool: return is_instance_valid(u) and u.item_name == "roupa dobrada")
	check(not dead.visible and not cloth.is_empty(), "sem ninguem olhar, some e fica a roupa")
	if not cloth.is_empty():
		at((cloth[0] as Node3D).global_position + Vector3(-1.6, 0, 0.4), (cloth[0] as Node3D).global_position)
		await shot("96_roupa")
	tidy.body_wait = 75.0
	tidy.unseen = 9.0
	Tidy.on = false
	Dread.on = false


## O cigarro: sem fogo nao acende; com isqueiro no bolso, sim; cada tragada o encurta e engrossa o ar de um comodo fechado.
func smoke_checks(pack: Usable) -> void:
	await wait(1.6)
	check(p.smoking != null and not p.smoking.lit() and pack.left == pack.sips - 1, "sem isqueiro, espera na boca")
	var fire := CityKit.thing("lighter")
	city.add_child(fire)
	check(p.store(fire) != "", "isqueiro no bolso")
	var stood := p.global_transform
	at(Vector3(1.6, 0, 4.9), Vector3(6, 1.4, 2.0))
	p.use_held()
	await wait(3.4)
	check(p.smoking != null and p.smoking.lit(), "acendeu")
	var long := p.smoking.burn
	for i in 3:
		p.smoking.act()
		await wait(3.2)
	await shot("81_fumaca")
	check(p.smoking.burn < long - 0.25, "encurtou: %.2f -> %.2f" % [long, p.smoking.burn])
	var thick := Haze.at(p.cam.global_position)
	check(thick > 0.25, "a fumaca fica no comodo: %.2f" % thick)
	p.global_transform = stood
	await wait(0.5)
	check(Haze.at(p.cam.global_position) == 0.0, "na rua, nao")
	p.smoking.drop()
	check(p.smoking == null, "a ponta cai")
	for h in p.pouches():
		h.take(fire)
	fire.queue_free()


## Corpos fora dos objetos, conversas, bichos, parque e praia: -- --smoke --natureza
func nature_checks() -> void:
	p.drop()
	p.locked = false
	city.grieving = false
	city.mourning = false
	p.vitals.health = 1.0
	at(Vector3(8, 0, 11.5), Vector3(20, 1.6, 11.5))
	# 1. ninguem de pe dentro de um movel
	var folk := whole_people()
	for c in folk:
		c.show_up(true)
		c._timer = 0.0
		c.fear = 0.0
	Engine.time_scale = 4.0
	var seen := 0
	var inside := 0
	for i in 240:
		for k in 6:
			await get_tree().physics_frame
		for c in folk:
			if c.visible and c._far(p) < 38.0 and c.state in [Citizen.State.WALK, Citizen.State.IDLE, Citizen.State.CHAT, Citizen.State.ACT, Citizen.State.TALK] and not c._sitting_down():
				seen += 1
				inside += int(not city.blockers(c.global_position).is_empty())
	Engine.time_scale = 1.0
	check(seen > 1500 and inside < seen * 0.004, "de pe dentro de objeto: %d em %d" % [inside, seen])
	check(folk.filter(func(c: Citizen) -> bool: return c.state == Citizen.State.SIT).size() > 1, "e ainda se sentam")
	# 2. conversa que se aprofunda, com pergunta de volta, e que outro fica sabendo
	Dialogue.you.clear()
	var c := folk[0]
	clear_street([c])
	calm_at(c, Vector3(9.6, 0, 11.5), -PI / 2)
	c._talking = 0.0
	c.talk()
	await wait(1.0)
	var n: int = main.talk._keys.find("d:")
	check(n >= 0 and main.talk.count() <= 9, "da para puxar conversa")
	main.talk.key(KEY_1 + n)
	await wait(0.5)
	check(main.talk.count() >= 4, "assuntos: %s" % [main.talk._keys])
	await shot("99_assuntos")
	c._converse("casa")
	main.talk._fill()
	check(main.talk._keys.has("r:0"), "ela pergunta de volta: %s" % [main.talk._keys])
	await shot("99b_pergunta")
	main.talk.key(KEY_3)
	await wait(0.4)
	check(Dialogue.you.has("casa") and Dialogue.rumour(RandomNumberGenerator.new(), "outro") != "", "e a cidade fica sabendo: %s" % Dialogue.rumour(RandomNumberGenerator.new(), "outro"))
	main.talk.close()
	var bad := []
	for k: String in Dialogue.NODES:
		var d: Dictionary = Dialogue.NODES[k]
		for q: String in d.get("next", []):
			if not Dialogue.NODES.has(q):
				bad.append(q)
		for says: Array in d.say:
			for l: String in says:
				for o in folk.slice(0, 4):
					for r: String in o._fill_in(l):
						if r.contains("{") or r.strip_edges() == "":
							bad.append(l)
	check(bad.is_empty(), "%d assuntos, todas as falas completas %s" % [Dialogue.NODES.size(), bad])
	# 3. bichos
	Animal.on = true
	clear_street([])
	at(Vector3(6, 0, 11.5), Vector3(12, 0.4, 11.5))
	var dog := Animal.put(city, "dog", Rect2(4, 9, 16, 5), 3)
	dog.global_position = Vector3(7.4, 0, 11.5)
	dog.doing = Animal.Do.REST
	dog._timer = 5.0
	await wait(0.3)
	dog.pet(p)
	dog.pet(p)
	check(dog.trust > 0.3 and dog.doing == Animal.Do.SIT and dog._follow > 0.0, "carinho: confia %.1f" % dog.trust)
	await wait(1.0)
	await shot("99c_cachorro")
	at(Vector3(15, 0, 11.5), Vector3(20, 1.6, 11.5))
	await wait(5.0)
	check(dog.global_position.distance_to(p.global_position) < 3.0, "vem atras: a %.1f m" % dog.global_position.distance_to(p.global_position))
	var bun := CityKit.thing("apple")
	city.add_child(bun)
	city._things.append(bun)
	p.pick_up(bun)
	await wait(1.2)
	dog.pet(p)
	await wait(12.0)
	check(not is_instance_valid(bun) or not bun.visible or bun.left < bun.bites, "comeu o que dei")
	# vai junto: sai da quadra dele, atravessa a cidade e acha o caminho se ficar para tras
	p.drop()
	dog.trust = 0.7
	dog.pet(p)
	check(Animal.yours == dog and dog.get_parent() == city, "o cachorro resolveu ir junto")
	check(Animal.put(city, "dog", dog.home, dog.born) == dog, "e nao nasce outro igual")
	at(Vector3(60, 0, 11.5), Vector3(70, 1.6, 11.5))
	await wait(9.0)
	check(dog.global_position.distance_to(p.global_position) < 4.0, "ficou para tras e me achou: a %.1f m" % dog.global_position.distance_to(p.global_position))
	dog.hurt(Vector3.RIGHT, 0.6)
	await wait(0.1)
	check(dog.doing == Animal.Do.SCARED and dog.trust < 0.0 and Animal.yours == null, "ferido, foge e nao vem mais")
	dog.queue_free()
	var doves := []
	for i in 6:
		Animal.put(city, "pigeon", Rect2(10, 9, 14, 5), 20 + i, doves)
	await wait(0.4)
	at(Vector3((doves[0] as Animal).global_position.x - 1.2, 0, 11.5), Vector3(30, 1, 11.5))
	p.velocity = Vector3(2, 0, 0)
	p.global_position = (doves[0] as Animal).global_position + Vector3(0.5, 0.02, 0)
	await wait(0.5)
	check(doves.all(func(a: Animal) -> bool: return a.doing == Animal.Do.FLY), "um se assusta, o bando voa")
	await wait(9.0)
	check(doves.filter(func(a: Animal) -> bool: return a.doing != Animal.Do.FLY and a.global_position.y < 0.5).size() >= 4, "e pousa")
	for a: Animal in doves:
		a.queue_free()
	# 4. parque e praia
	await city.go("parque")
	await wait(2.0)
	var here := city.town.cell_of(p.global_position)
	var o := city.town.corner(here)
	check(city.town.kind_of(here) == "parque" and Animal.all.filter(func(a: Animal) -> bool: return a.kind == "duck" and a._wet).size() >= 4, "parque, com patos na agua")
	var pond := Landmarks.HOLES.parque as Rect2
	check(Water.depth(o + Vector3(pond.get_center().x, -0.6, pond.get_center().y)) > 0.3, "o lago tem agua")
	await city.go("praia")
	await wait(2.0)
	var b := city.town.corner(Shore.beach()) + Vector3(66 + 20, 0, 15)
	var gap := 0.0
	for d: float in [3.0, 8.0, 13.0, 18.0]:
		p.global_position = b + Vector3(0, 0.4, d)
		p.velocity = Vector3.ZERO
		await wait(0.7)
		gap = maxf(gap, absf(p.global_position.y - Shore.ground(p.global_position)))
	check(gap < 0.12, "a areia segura os pes: %.2f m" % gap)
	check(Water.depth(b + Vector3(0, -2.5, 30)) > 1.2, "e o mar da para nadar")
	var bathers := city.citizens.filter(func(q: Citizen) -> bool: return q.visible and Shore.is_beach(city.town.cell_of(q.global_position)))
	check(bathers.size() >= 2 and bathers.all(func(q: Citizen) -> bool: var g := Shore.ground(q.global_position); return g == INF or absf(g - q.global_position.y) < 0.1), "gente na praia, com os pes na areia: %d" % bathers.size())
	await city.go("rua")
	Animal.on = false


## Machado, vidracas e fogo: -- --smoke --fogo
func fire_checks() -> void:
	p.drop()
	if p.smoking:
		p.smoking.drop()
	p.locked = false
	city.mourning = false
	for i in 40:
		Fluid.erase_near(p.global_position, 80.0)
	var town := city.town
	var o := town.corner(Vector2i(1, 0))
	p.arrive(o + Vector3(13.6, 0.05, 30), -PI / 2)
	town.settle(p.global_position)
	await wait(0.6)
	# 1. o machado quebra vidro com a mao, e so onde ha vidro
	var axe := CityKit.thing("axe")
	city.add_child(axe)
	p.pick_up(axe)
	await wait(1.5)
	var broke := 0
	for k in 34:
		p.global_position = o + Vector3(14.0, 0.05, 18.0 + 1.3 * k)
		p.rotation.y = -PI / 2
		p._pitch = 0.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		var n := Debris.count()
		p.hands._item = axe
		p._strike("chop")
		broke += int(Debris.count() != n)
	check(broke > 2, "machado quebra janelas da rua: %d" % broke)
	await shot("97_vidraca")
	# 2. corta mais fundo que a faca
	var hits := {}
	for id: String in ["faca", "machado"]:
		var c: Citizen = city.citizens.filter(func(q: Citizen) -> bool: return q.visible and q.state != Citizen.State.DEAD and not q.has_meta("tested"))[0]
		c.set_meta("tested", true)
		calm_at(c, Vector3(6, 0, 11.5))
		c.health = 50.0
		var n := 0
		while n < 9 and c.hit_body.gone.is_empty():
			n += 1
			c.hurt({"weapon": id, "cuts": true, "deep": 2.3 if id == "machado" else 1.0, "kind": "slash", "from": c.global_position + Vector3(0, 1.2, 1.5), "way": Vector3(0, 0, -1), "part": "fore_l", "scale": 1.0, "sweep": Vector3.DOWN, "by": p})
			await get_tree().physics_frame
		hits[id] = n
		c.health = 3.0
		c.show_up(false)
	check(hits.machado < hits.faca, "golpes ate soltar um braco: %s" % hits)
	p.consume(axe)
	# 3. gasolina no chao: a bituca acesa pega fogo, e o fogo anda pela poca
	at(Vector3(9.0, 0, 11.5), Vector3(5.0, 0.0, 11.5))
	clear_street([])
	await wait(0.4)
	for i in 4:
		Fluid.pour(Vector3(6.4 - 0.55 * i, 0.3, 11.5), "gasolina", 0.34)
	Fluid.pour(Vector3(6.0, 0.3, 14.5), "água", 0.3)
	var book := CityKit.thing("book")
	city.add_child(book)
	book.rest_at(Vector3(4.6, 0, 11.75), 0.0)
	book.settle()
	await wait(1.0)
	p.smoking = Cigarette.new(p)
	p.hands.add_child(p.smoking)
	p.smoking.step = Cigarette.Step.HELD
	p.smoking._pulled = true
	p.smoking.visible = true
	p.smoking._lit = true
	await wait(0.6)
	check(Fire.all.is_empty(), "nada queima ainda")
	p._pitch = -0.42
	p.smoking.flick()
	await wait(2.6)
	var lit := Fire.all.size()
	check(p.smoking == null and lit > 0, "a bituca na gasolina pega fogo: %d" % lit)
	await wait(3.0)
	await shot("98_fogo")
	check(Fire.all.size() >= 4, "o fogo corre pela poca: %d" % Fire.all.size())
	var life := p.vitals.health
	p.global_position = Vector3(5.8, 0.02, 11.5)
	await wait(1.0)
	check(p.vitals.health < life, "queima: vida %.2f -> %.2f" % [life, p.vitals.health])
	p.global_position = Vector3(10.0, 0.02, 11.5)
	await wait(26.0)
	check(not book.visible and Fluid.count("fuligem") > 0, "o livro virou cinza, ficou fuligem")
	check(Fire.all.filter(func(f: Fire) -> bool: return f.is_processing()).is_empty(), "e o fogo acaba sozinho")
	# 4. agua nao pega; garrafa quebrada espalha alcool, e a chama do isqueiro acende
	check(not Fire.spark(Vector3(6.0, 0.0, 14.5), 0.3), "agua nao queima")
	var bottle := CityKit.thing("alcohol")
	city.add_child(bottle)
	bottle.global_position = Vector3(6.5, 1.2, 9.0)
	bottle.carried = false
	bottle.fly(Vector3(0, -7, 0), bottle.global_position)
	await wait(1.2)
	check(Fluid.count("álcool") > 0, "a garrafa quebra e o alcool se espalha")
	check(Fire.spark(Vector3(6.5, 0.0, 9.0), 0.4), "e pega fogo")
	await wait(1.0)
	var c2: Citizen = city.citizens.filter(func(q: Citizen) -> bool: return q.cell == null and q.state != Citizen.State.DEAD)[0]
	c2.show_up(true)
	calm_at(c2, Vector3(6.6, 0, 9.0))
	await wait(1.2)
	check(c2._on_fire > 0.0 and c2.health < 3.0, "quem encosta pega fogo e corre")
	c2._on_fire = 0.01
	city.sky.rain = 1.0
	await wait(3.0)
	city.sky.rain = 0.0
	check(p.vitals.health > 0.0, "voce segue vivo")
	p.vitals.health = 1.0


## Vida, dano, vicios, horror, pegada e apoio: -- --smoke --vital
func vital_checks() -> void:
	p.drop()
	p.locked = false
	city.grieving = false
	var v := p.vitals
	var h := p.habit
	v.health = 1.0
	h.reset()
	empty_pockets()
	var sound := whole_people()
	print("inteiros: ", sound.size())
	var c := sound[0]
	c.show_up(true)
	clear_street([c])
	at(Vector3(6, 0, 11.5), Vector3(12, 1.4, 11.5))
	calm_at(c, Vector3(10.0, 0, 11.5), -PI / 2)
	await wait(0.4)
	# 1. apoio: a mesa some, o que estava nela cai; o que se larga encosta no chao
	var box := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1, 0.8, 1)
	box.add_child(shape)
	city.add_child(box)
	box.global_position = Vector3(7.4, 0.4, 13.2)
	var up_there := CityKit.thing("book")
	city.add_child(up_there)
	up_there.rest_at(Vector3(7.4, 0.8, 13.2), 0.3)
	up_there.settle()
	await wait(0.8)
	var stayed := absf(up_there.global_position.y - 0.8) < 0.02
	box.queue_free()
	await wait(1.6)
	check(stayed and up_there.global_position.y < 0.1, "sem apoio, cai: %.2f" % up_there.global_position.y)
	var gap := []
	for id: String in ["umbrella", "revolver", "hand_bell", "banana", "liquor"]:
		var u := CityKit.thing(id)
		city.add_child(u)
		p.pick_up(u)
		await wait(1.2)
		var fit: Dictionary = p.hands._fit
		var closed: float = maxf(fit.curl[2][0], maxf(fit.curl[2][1], fit.curl[2][2]))
		p.drop()
		await wait(0.1)
		var low: float = (u.global_transform * u.extent()).position.y
		gap.append([id, snappedf(low, 0.001), snappedf(closed, 0.01)])
		u.queue_free()
		await wait(0.5)
	check(gap.all(func(g: Array) -> bool: return absf(g[1]) < 0.03 and g[2] > 0.0), "largado encosta no chao, e os dedos fecharam: %s" % [gap])
	# 2. pegar do chao abaixa o corpo
	var fruit := CityKit.thing("apple")
	city.add_child(fruit)
	fruit.rest_at(Vector3(6.7, 0, 11.5), 0)
	fruit.settle()
	var eye := p.cam.position.y
	p.pick_up(fruit)
	await wait(0.42)
	var bent := eye - p.cam.position.y
	await wait(1.0)
	check(bent > 0.3 and absf(p.cam.position.y - eye) < 0.08, "abaixou %.2f m para pegar e voltou" % bent)
	p.consume(fruit)
	# 3. dano
	v.hurt(0.2, "teste", "arm_l", true)
	check(v.health < 0.85 and v.bleeding > 0.0, "dano e sangue: %.2f" % v.health)
	await wait(1.2)
	check(not c._ache.is_empty(), "o morador sentiu a sua dor no mesmo lugar: %s" % c._ache.get("bone", "-"))
	await shot("80_ferido")
	var roll := CityKit.thing("bandage")
	city.add_child(roll)
	p.pick_up(roll)
	await wait(1.2)
	at(Vector3(6, 0, 11.5), Vector3(6, 3, 30))
	await wait(0.2)
	var was := v.health
	p.use_held()
	await wait(0.3)
	check(v.bleeding == 0.0 and v.health > was + 0.2, "enfaixou-se: %.2f -> %.2f" % [was, v.health])
	p.consume(roll)
	v.health = 1.0
	p.arrive(Vector3(9, 6.5, 12), 0)
	await wait(2.0)
	check(v.health < 0.9 and v.health > 0.2, "queda de 6 m machuca: %.2f" % v.health)
	v.health = 1.0
	c.hurt({"weapon": "faca", "cuts": true, "kind": "slash", "from": c.global_position + Vector3(-1, 1.3, 0), "way": Vector3.RIGHT, "part": "arm_l", "scale": 0.3, "sweep": Vector3.UP, "by": p})
	check(v.health < 0.99, "ferir alguem custa: %.3f (%s)" % [v.health, Citizen.State.keys()[c.state]])
	# 4. o que vicia
	for k: Array in [["cigarettes", "cigarro"], ["powder", "cocaína"], ["liquor", "álcool"]]:
		var u := CityKit.thing(k[0])
		city.add_child(u)
		p.pick_up(u)
		await wait(1.3)
		p.use_held()
		await wait(1.6)
		if k[0] == "cigarettes":
			await smoke_checks(u)
		check(float(h.level[k[1]]) > 0.1 and float(h.need[k[1]]) > 0.0, "%s: no corpo %.2f, prende %.2f" % [k[1], h.level[k[1]], h.need[k[1]]])
		await shot("81_" + (k[0] as String))
		p.consume(u)
		await wait(0.4)
	h.reset()
	h.level["álcool"] = 1.2
	await wait(0.6)
	at(Vector3(6, 0, 11.5), Vector3(12, 1.4, 11.5))
	await shot("82_bebado")
	check(h.pace() < 0.95 and h.numb() < 0.75, "bebado anda torto e sente menos")
	h.reset()
	h.level["cocaína"] = 0.9
	await wait(0.4)
	await shot("83_pressa")
	check(h.pace() > 1.15, "a cocaina apressa: %.2f" % h.pace())
	h.level["cocaína"] = 2.4
	v.health = 1.0
	await wait(1.0)
	check(v.health < 0.97, "demais mata aos poucos: %.2f" % v.health)
	h.reset()
	h.need["cocaína"] = 0.8
	await wait(0.6)
	check(h.lack("cocaína") > 0.8 and BodyAudio.tension > 0.35 and h.tremble() > 0.5, "a falta aperta: %.2f" % h.lack("cocaína"))
	await shot("84_falta")
	h.take("cocaína", 0.6)
	check(h.lack("cocaína") < 0.3, "e passa quando se toma")
	h.reset()
	v.health = 1.0
	# 5. horror: uma parte solta na rua, e quem passa ve
	var others := whole_people().filter(func(o: Citizen) -> bool: return o != c)
	var d: Citizen = others[0]
	var e: Citizen = others[1]
	c._chops["fore_l"] = 99.0
	c._chop("fore_l", 1.0, Vector3.RIGHT)
	c._bleed = 0.0
	c.health = 3.0
	await wait(3.5)
	var limb: Usable = null
	for s in Dread.scenes:
		if is_instance_valid(s.node) and s.node is Usable:
			limb = s.node
	check(limb != null, "a parte solta e uma cena")
	if limb:
		limb.rest_at(Vector3(11.0, 0, 11.5), 0.6)
		limb.settle()
		c.show_up(false)
		Dread.on = true
		for o: Citizen in [d, e]:
			o.show_up(true)
		calm_at(d, limb.global_position + Vector3(-3.0, 0, 0.5), PI / 2)
		calm_at(e, limb.global_position + Vector3(3.5, 0, -0.5), -PI / 2)
		at(limb.global_position + Vector3(-1.5, 0, -3.0), limb.global_position + Vector3(0, 1.0, 0))
		await wait(1.2)
		var struck: Array = [d.state, e.state]
		await shot("85_horror")
		check(d.horror > 0.0 and struck.has(Citizen.State.HORROR), "quem ve a parte solta paralisa: %s" % [struck])
		await wait(4.0)
		await shot("86_depois")
		check(d.state in [Citizen.State.FLEE, Citizen.State.HORROR, Citizen.State.DOWN, Citizen.State.GET_UP, Citizen.State.HIDE, Citizen.State.IDLE], "e depois cede: %d, %d" % [d.state, e.state])
		p.pick_up(limb)
		await wait(1.2)
		calm_at(d, p.global_position - p.global_basis.z * 3.0, p.rotation.y)
		d._beheld.clear()
		d._blamed.clear()
		var worse := Node3D.new() # ha coisa pior ali perto: nem por isso a sua mao passa em branco
		city.add_child(worse)
		worse.global_position = d.global_position.lerp(p.global_position, 0.3) + Vector3.UP * 0.5
		Dread.add(worse, 3.0, "corpo")
		await wait(0.8)
		worse.queue_free()
		check(d.trust < 0.1, "com ela na mao, desconfiam de voce: %.2f (%s, vida %.1f, a %.1f m)" % [d.trust, Citizen.State.keys()[d.state], d.health, d.global_position.distance_to(p.global_position)])
		await shot("87_na_mao")
		p.drop()
		Dread.on = false
	# 6. a arma contra si: soltar desiste; ate o fim, acaba
	var ended := []
	v.died.disconnect(main.ending.close)
	var got := func(how: String) -> void: ended.append(how)
	v.died.connect(got)
	var gun := CityKit.thing("revolver")
	city.add_child(gun)
	p.pick_up(gun)
	await wait(1.5)
	calm_at(d, p.global_position - p.global_basis.z * 2.5, p.rotation.y)
	_key(KEY_X, true)
	await wait(1.0)
	var half := p.against
	await shot("88_contra_si")
	_key(KEY_X, false)
	await wait(1.0)
	check(half > 0.2 and p.against == 0.0 and ended.is_empty(), "soltar desiste (%.2f)" % half)
	check(d._begged > 0.0, "quem ve pede que nao")
	_key(KEY_X, true)
	await wait(3.6)
	check(ended.is_empty() and p.against > 0.97, "virada, a arma espera")
	await shot("89_espera")
	p.primary()
	await wait(0.1)
	_key(KEY_X, false)
	check(ended == ["arma"], "so o tiro acaba: %s" % [ended])
	v.died.disconnect(got)
	v.died.connect(main.ending.close)
	p.drop()
	v.health = 1.0
	h.reset()


func run() -> void:
	city.sky.auto = false
	Vitals.mortal = false
	Dread.on = false
	Tidy.on = false
	Animal.on = false
	for a: Animal in Animal.all.duplicate():
		a.queue_free()
	await wait(1.0)
	main._text.text = ""
	if OS.get_cmdline_user_args().has("--natureza"):
		await nature_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--fogo"):
		await fire_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--limpeza"):
		await tidy_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--vital"):
		await vital_checks()
		get_tree().quit()
		return
	# so as casas, a conversa e os objetos: -- --smoke --vida
	if OS.get_cmdline_user_args().has("--inventario"):
		await inventory_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--itens"):
		await item_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--corpos"):
		await solid_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--destruicao"):
		await wreck_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--cidade"):
		await town_checks()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("--vida"):
		await life_checks()
		get_tree().quit()
		return
	await shot("01_quarto")
	# andar de verdade: tecla W, da sala ate a rua, passando pela porta
	at(Vector3(1.45, 0, 4.3), Vector3(1.45, 1.6, 9.0))
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await wait(2.6)
	k = k.duplicate()
	k.pressed = false
	Input.parse_input_event(k)
	check(p.global_position.z > 6.8 and absf(p.global_position.y) < 0.05, "saiu andando pela porta: %s" % p.global_position)
	at(Vector3(1.45, 0, 8.6), Vector3(12, 1.6, 10.5))
	await shot("00_maos")
	at(Vector3(5.0, 0, 5.6), Vector3(6.6, 0.4, 3.2))
	await shot("02_cama")
	at(Vector3(3.6, 0, 3.7), Vector3(0.5, 0.8, 4.8))
	await shot("03_sala")
	at(Vector3(2.2, 0, 3.9), Vector3(3.7, 0.4, 5.05))
	await shot("03b_sofa")
	at(Vector3(0.86, 0, 0.78), Vector3(0.85, 1.58, 0.0))
	await shot("04_espelho")
	if OS.get_environment("SHOTS") != "":
		main._scribble.modulate.a = 0.0
		await shot("04b_sem_rabisco")
		main._scribble.modulate.a = 1.0
	check(main._scribble.visible, "rabisco visivel no espelho")
	at(Vector3(1.6, 0, 1.9), Vector3(0.85, 1.5, 0.0))
	await shot("05_espelho_lado")
	at(Vector3(5.0, 0, 5.0), Vector3(5.0, 1.6, 2.6))
	await wait(0.1)
	check(not main._scribble.visible, "rabisco some fora do espelho")
	# console e voo
	await console_check()
	at(Vector3(1.45, 0, 8.6), Vector3(12, 1.6, 10.5))
	main.console.run("voar")
	var up := InputEventKey.new()
	up.physical_keycode = KEY_SPACE
	up.pressed = true
	Input.parse_input_event(up)
	await wait(1.0)
	up = up.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	check(p.global_position.y > 2.0, "voa: altura %.1f" % p.global_position.y)
	main.console.run("noclip")
	await wait(0.1)
	check(p._shape.disabled, "atravessa paredes")
	main.console.run("normal")
	await wait(0.1)
	check(not p.flying and not p.noclip and not p._shape.disabled, "voltou ao normal")
	main.console.toggle()
	await shot("05b_console")
	check(p.locked and main.console.visible, "console abre e trava o jogador")
	main.console.toggle()
	at(Vector3(3.0, 0, 3.4), Vector3(1.2, 1.1, 5.4))
	await wait(5.5)
	check(main.music._player.playing and main.music.levels["home"] > 0.9 and main.music.levels["street"] < 0.1, "trilha de casa: %s" % main.music.levels)
	# cada lugar tem a sua musica
	for place: Array in [[Vector3(1.0, 0, 1.0), "mirror"], [Vector3(-44, 0, 14.0), "plaza"], [Vector3(40, 0, 11.0), "silent"], [Vector3(67, 0, 11.5), "edge"], [Vector3(5, 0, 11.0), "street"]]:
		p.global_position = place[0]
		await get_tree().physics_frame
		await get_tree().process_frame
		var want: Dictionary = main.music.situation()
		check(want.get(place[1], 0.0) > 0.9, "musica do lugar: %s" % place[1])
	# correr, folego e agachar
	at(Vector3(-12, 0, 11.5), Vector3(-2, 1.6, 11.5))
	p.velocity = Vector3.ZERO
	await _hold([KEY_W, KEY_SHIFT], 1.6)
	check(p.global_position.x > -8.6, "correu: %.1f m" % (p.global_position.x + 12.0))
	check(BodyAudio.air < 0.95, "correr gasta folego: %.2f" % BodyAudio.air)
	BodyAudio.air = 0.02
	at(Vector3(-12, 0, 11.5), Vector3(-2, 1.6, 11.5))
	await _hold([KEY_W, KEY_SHIFT], 1.2)
	check(not p.running and BodyAudio.breath_level() == 2, "sem folego: para de correr e fica exausto")
	BodyAudio.air = 0.5
	check(BodyAudio.breath_level() == 1, "folego pela metade: ofegante")
	BodyAudio.air = 1.0
	await _hold([KEY_CTRL], 0.8, "05c_agachado")
	check(p._shape.shape.height > 1.7, "levantou")
	# faca
	at(Vector3(3.4, 0, 3.75), Vector3(3.45, 0.93, 2.95))
	await wait(0.2)
	p.interact()
	check(p.held != null and p.held.has_tag("cuts"), "pegou a faca")
	check(p.held.get_parent() == p.hands.grip, "a faca esta na mao")
	await shot("06a_pegando")
	await wait(0.6)
	await shot("06_faca")
	# tv: vizinhos entram
	at(Vector3(1.5, 0, 4.65), Vector3(0.3, 0.7, 4.65))
	await wait(0.2)
	p.interact()
	var tv: Tv = city.find_child("Tv", true, false)
	check(tv.topic() == "rain", "tv ligada")
	at(Vector3(3.0, 0, 3.4), Vector3(1.2, 1.1, 5.4))
	Engine.time_scale = 4.0
	for i in 40:
		await wait(1.0)
		if city.citizens.filter(func(c: Citizen) -> bool: return c.state == Citizen.State.WATCH and city.is_inside_home(c.global_position)).size() > 0 or tv.topic() == "":
			break
	Engine.time_scale = 1.0
	var w := city.citizens.filter(func(c: Citizen) -> bool: return city.is_inside_home(c.global_position))
	check(w.size() > 0, "vizinhos entraram: %d" % w.size())
	await shot("07_visitas")
	if w.size() > 0:
		var said: Array[String] = []
		Events.spoke.connect(func(t: String, _s: float) -> void: said.append(t))
		(w[0] as Citizen).talk()
		for i in 16:
			await wait(0.5)
			if not said.is_empty():
				break
		check(not said.is_empty(), "morador respondeu: %s" % [said])
	at(Vector3(1.45, 0, 8.6), Vector3(12, 1.6, 10.5))
	await shot("08_rua")
	at(Vector3(-27, 0, 11.5), Vector3(-44, 3.2, 11.5))
	await shot("09_praca")
	at(Vector3(-44, 0, 16.0), Vector3(-62, 5.0, 20.0))
	await shot("09b_praca_lado")
	main.console.run("nevoa 0")
	await shot("09c_praca_sem_nevoa")
	at(Vector3(1.45, 0, 8.6), Vector3(-10, 4.0, 14.5))
	await shot("08b_rua_sem_nevoa")
	main.console.run("nevoa 1")
	# a arquibancada se sobe andando
	at(Vector3(-63.6, 0, 11.5), Vector3(-70, 1.6, 11.5))
	await _hold([KEY_W], 3.2)
	check(p.global_position.y > 0.9, "sobe a arquibancada: %.2f m" % p.global_position.y)
	at(Vector3(37.5, 0, 9.0), Vector3(43, 1.3, 7.2))
	await shot("10_silencioso")
	at(Vector3(60, 0, 12.5), Vector3(71, 2.0, 11.4))
	await shot("11_borda")
	# corpos de perto
	var a: Citizen = city.citizens[1]
	var b2: Citizen = city.citizens[2]
	a._leave_seat()
	b2._leave_seat()
	a.global_position = Vector3(3.6, 0, 8.6)
	a._path.assign([Vector3(9, 0, 8.6)])
	a.state = Citizen.State.WALK
	b2.global_position = Vector3(3.6, 0, 10.0)
	b2._path.assign([Vector3(9, 0, 10.0)])
	b2.state = Citizen.State.WALK
	at(Vector3(6.3, 0, 12.6), Vector3(5.4, 0.95, 9.0))
	await wait(1.6)
	await shot("16_andar_a")
	await shot("17_andar_b")
	a.global_position = Vector3(12.15, 0, 7.02)
	a._seat = {"by": a, "yaw": 0.0}
	a.rotation.y = 0
	a.state = Citizen.State.SIT
	a._timer = 99
	at(Vector3(10.6, 0, 9.0), Vector3(12.3, 0.75, 7.0))
	await wait(1.2)
	await shot("18_sentar")
	# matar
	var v: Citizen = city.citizens[0]
	v.global_position = Vector3(4, 0, 9)
	v._path.clear()
	v.state = Citizen.State.IDLE
	v._timer = 99
	for i in range(1, 7):
		var c := city.citizens[i]
		c._leave_seat()
		c.global_position = Vector3(6.0 + (i % 3) * 1.6, 0, 7.6 + i * 1.1)
		c._path.clear()
		c.state = Citizen.State.IDLE
		c._timer = 99
	at(Vector3(2.8, 0, 9.0), Vector3(4, 1.4, 9))
	await wait(0.6)
	await shot("12_antes")
	v.health = 3.0
	p.attack()
	await shot("12b_golpe")
	await wait(0.4)
	check(v.state != Citizen.State.DEAD and v.wounds != null and v.wounds.cuts.size() == 1, "o corte abre e a pessoa reage")
	check(v.state in [Citizen.State.PAIN, Citizen.State.FLEE, Citizen.State.DOWN], "ferido: %s" % Citizen.State.keys()[v.state])
	await wait(0.8)
	var felt := city.citizens.filter(func(c: Citizen) -> bool: return c.nerves > 0.4 and c != v)
	check(felt.size() > 12, "a dor chegou a todos: %d" % felt.size())
	var doing := {}
	for i in 5:
		for c in city.citizens:
			doing[Citizen.State.keys()[c.state]] = true
		await wait(0.4)
	check(doing.size() >= 3, "cada um reage do seu jeito: %s" % [doing.keys()])
	await shot("12c_reacao")
	for i in 6:
		if v.state == Citizen.State.DEAD:
			break
		v.global_position = Vector3(4, 0, 9)
		v._path.clear()
		v.state = Citizen.State.IDLE
		v._timer = 99
		v.aware = false
		v.fear = 0.0
		v._think = 1.0
		# sem ninguem entre os dois: quem protege tem a sua propria foto
		for c in city.citizens:
			if c != v:
				c._calm()
				c.global_position = Vector3(20.0 + randf() * 8.0, 0, 8.0 + randf() * 6.0)
		at(Vector3(2.8, 0, 9.0), Vector3(4, 1.4, 9))
		await wait(0.4)
		p.attack()
		await wait(0.9)
	check(v.state == Citizen.State.DEAD, "faca mata, com %d cortes" % v.wounds.cuts.size())
	await wait(2.5)
	# quem caiu continua se abrindo sob a faca
	var body := v._rig.bone_point("chest", Vector3.ZERO)
	at(Vector3(body.x, 0, body.z - 0.6), body)
	var before := _torn(v)
	var facts := Events.facts.size()
	for i in 5:
		p.attack()
		await wait(1.0)
	check(_torn(v) > before * 1.3, "golpes no corpo abrem mais: %.4f -> %.4f, %d cortes" % [before, _torn(v), v.wounds.cuts.size()])
	check(Events.facts.size() == facts, "no corpo, nenhuma dor nova")
	await shot("12d_corpo")
	at(Vector3(2.0, 0, 9.6), Vector3(6.5, 1.0, 9.4))
	await shot("13_silencio")
	check(city.citizens[3].state == Citizen.State.SILENCE, "cidade parou")
	check(main.music.levels.values().max() == 0.0, "trilha calou")
	await wait(9.0)
	check(main.music.levels["ritual"] > 0.9, "acusacao: duas notas")
	await shot("14_acusacao")
	Engine.time_scale = 5.0
	await wait(16.0)
	Engine.time_scale = 1.0
	check(city.citizens[3].aware and city.citizens[3].state != Citizen.State.SILENCE, "rotina voltou, e lembram")
	check(main.music.levels["grief_base"] > 0.9 and main.music.levels["base"] == 0.0, "trilha de luto")
	p.drop()
	check(p.held == null, "largou a faca")
	at(Vector3(1.0, 0, 1.0), Vector3(0.85, 1.58, 0.0))
	await shot("15_espelho_depois")
	await life_checks()
	await inventory_checks()
	await item_checks()
	await new_checks()
	await solid_checks()
	await town_checks()
	await wreck_checks()
	await vital_checks()
	await tidy_checks()
	await fire_checks()
	await nature_checks()
	for f in Events.facts:
		print("  fato %.1fs: %s %s %s" % [f.when, f.who, f.did, f.what])
	print("fatos: ", Events.facts.size(), "  fps: ", Engine.get_frames_per_second(), "  fisica: %.2f ms" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0))
	get_tree().quit()
