class_name Uses
## O que o botao esquerdo (ou R) faz com o que esta na mao. O verbo vem da ETIQUETA, nunca do item; vale a primeira da lista que o objeto tiver.
## `label()` e o texto da ajuda na tela; `run()` faz.

const VERBS := {
	"shoots": "recarregar",
	"news": "ler",
	"waters": "regar",
	"fuel": "derramar",
	"smokes": "fumar",
	"snorts": "cheirar",
	"lights": "acender",
	"holds_liquid": "beber",
	"heals": "enfaixar",
	"edible": "comer",
	"emits_light": "acender",
	"readable": "ler",
	"bounces": "jogar",
	"bag": "vestir",
	"takes_photos": "fotografar",
	"zooms": "olhar longe",
	"blows": "soprar",
	"rings": "tocar",
	"plays_music": "dar corda",
	"marks": "riscar (segure)",
	"cleans": "limpar",
	"paper": "olhar",
}
const WIPE := 0.45 ## raio do que se limpa de uma vez, em metros


static func verb_of(item: Usable) -> String:
	for t: String in VERBS:
		if item.has_tag(t):
			return t
	return ""


## O segundo uso, no botao direito: "eye" leva ao olho e mira, "study" ergue diante dos olhos, "throw" mira para jogar.
static func second(item: Usable) -> String:
	if item == null:
		return ""
	if item.has_tag("zooms") or item.has_tag("takes_photos") or item.has_tag("shoots"):
		return "eye"
	if item.has_tag("paper") or item.has_tag("news"):
		return "study"
	return "throw"


static func second_label(item: Usable) -> String:
	match second(item):
		"": return "acenar"
		"study": return "erguer para ver"
		"throw": return "mirar para jogar (segure)"
	return "olhar longe (segure)" if item.has_tag("zooms") else "mirar (segure)"


## O que o botao esquerdo faz.
static func first_label(item: Usable, player: Player) -> String:
	if item == null:
		return "empurrar"
	if player.aiming and second(item) == "throw":
		return "jogar"
	if item.has_tag("shoots") and player.against > 0.02:
		return "atirar em si" if player.against > 0.97 else "..."
	if item.has_tag("shoots"):
		return "atirar (%d)" % item.left
	var u := label(item, player)
	return u if u != "" else "atacar"


static func label(item: Usable, player: Player) -> String:
	if item == null:
		return ""
	var v := verb_of(item)
	match v:
		"":
			return ""
		"shoots" when player.against > 0.02:
			return ""
		"shoots":
			return "recarregar" if item.left < item.sips else "recarregar (cheio)"
		"holds_liquid":
			return "beber" if item.full else "beber (está vazio)"
		"waters":
			return "regar" if item.full else "regar (está vazio)"
		"smokes":
			if player.smoking:
				return player.smoking.verb()
		"lights":
			if player.smoking and not player.smoking.lit():
				return "acender o cigarro"
			if _tinder(player) != Vector3.INF:
				return "pôr fogo"
			return "apagar" if item.lit() else "acender"
		"emits_light":
			return "apagar" if item.lit() else "acender"
		"zooms":
			return "baixar" if player.scoping else "olhar longe"
		"plays_music":
			return "parar" if item.music.on else "dar corda"
		"paper":
			return "abaixar" if player.hands.study else "olhar"
	return VERBS[v]


static func run(item: Usable, player: Player) -> void:
	match verb_of(item):
		"shoots": _reload(item, player)
		"news": NewsPanel.open(item)
		"waters": _water(item, player)
		"fuel": _spill(item, player)
		"smokes": _smoke(item, player)
		"snorts": _snort(item, player)
		"holds_liquid": _drink(item, player)
		"heals": _heal(item, player)
		"edible": _eat(item, player)
		"emits_light": _light(item)
		"lights":
			if player.smoking and not player.smoking.lit():
				player.smoking.act()
			elif _tinder(player) != Vector3.INF:
				_burn(item, player)
			else:
				_light(item)
		"readable": _read(item, player)
		"bounces": player.throw()
		"bag": player.wear()
		"takes_photos": item.take_photo(player)
		"zooms": player.scoping = not player.scoping
		"blows", "rings": _call(item, player)
		"plays_music": _wind(item, player)
		"marks": Chalk.of(player).start(player, item)
		"cleans": _clean(item, player)
		"paper": player.hands.study = not player.hands.study


static func _pause(player: Player, seconds: float) -> void:
	await player.get_tree().create_timer(seconds).timeout


## Seis balas de cada vez, de qualquer caixa que esteja com voce.
static func _reload(item: Usable, player: Player) -> void:
	if item.left >= item.sips:
		return
	var box: Usable = null
	for p in player.pouches():
		for e in p.entries:
			for u: Usable in e.items:
				if u.has_tag("ammo") and u.left > 0:
					box = u
	if box == null:
		Events.spoke.emit("Sem cartuchos com você.", 1.8)
		return
	player.hands.reload()
	Sfx.play("reload", item.global_position, -4.0)
	await _pause(player, 1.3)
	if player.held != item:
		return
	var n := mini(item.sips - item.left, box.left)
	item.left += n
	box.left -= n


## Uma mordida por vez; a comida diminui na mao ate acabar.
static func _eat(item: Usable, player: Player) -> void:
	player.hands.use_item()
	if item.left == item.bites:
		Events.add_fact("você", "comeu", item.item_name, player.global_position)
	await _pause(player, 0.42)
	if player.held != item:
		return
	Sfx.play("bite", player.cam.global_position, -6.0)
	player.chew()
	BodyAudio.feed(item.nourish)
	if not item.bite():
		return
	await _pause(player, 0.35)
	if player.held == item:
		player.consume(item)


static func _drink(item: Usable, player: Player) -> void:
	if not item.full:
		Events.spoke.emit("Vazio.", 1.6)
		return
	player.hands.use_item()
	Sfx.play("gulp", player.cam.global_position, -6.0)
	BodyAudio.air = minf(1.0, BodyAudio.air + 0.35)
	if item.drink != "água":
		BodyAudio.feed(item.nourish)
	if item.has_tag("alcohol"):
		player.habit.take("álcool", 0.34 if item.sips > 5 else 0.17)
	Events.add_fact("você", "bebeu", item.item_name, item.global_position)
	item.sip()


## Um por vez: acende, puxa, e a fumaca sai na frente dos olhos.
static func _smoke(item: Usable, player: Player) -> void:
	if player.smoking: # ja tem um: acende ou traga
		player.smoking.act()
		return
	player.smoking = Cigarette.new(player)
	player.hands.add_child(player.smoking)
	Events.add_fact("você", "tirou um cigarro de", item.item_name, player.global_position)
	await _pause(player, 1.0)
	if player.held == item:
		await _spend(item, player)


static func _snort(item: Usable, player: Player) -> void:
	player.hands.use_item()
	await _pause(player, 0.45)
	if player.held != item:
		return
	Sfx.play("sniff", player.cam.global_position, -4.0)
	player.habit.take("cocaína", 0.6)
	Events.add_fact("você", "cheirou", item.item_name, player.global_position)
	await _spend(item, player)


## Uma dose a menos; a ultima leva a embalagem.
static func _spend(item: Usable, player: Player) -> void:
	item.left -= 1
	if item.left <= 0:
		await _pause(player, 0.5)
		if player.held == item:
			player.consume(item)


static func _light(item: Usable) -> void:
	var l := item.lamp()
	if l:
		l.visible = not l.visible
		Sfx.play("click", item.global_position, -8.0)


static func _read(item: Usable, player: Player) -> void:
	player.hands.use_item()
	Sfx.play("page", item.global_position, -8.0)
	Events.spoke.emit("As páginas estão em branco.", 2.6)


## Quem ouve olha; quem e curioso vem ver.
static func _call(item: Usable, player: Player) -> void:
	var mouth := item.has_tag("blows")
	if mouth:
		player.hands.use_item()
		await _pause(player, 0.4)
		if player.held != item:
			return
	else:
		player.hands.shake()
	Sfx.play("whistle" if mouth else "bell", item.global_position, 0.0)
	Events.emit_stimulus("call", item.item_name, player.global_position, 24.0, player)
	Events.add_fact("você", "soprou" if mouth else "tocou", item.item_name, player.global_position)


static func _wind(item: Usable, player: Player) -> void:
	item.music.toggle()
	Sfx.play("click", item.global_position, -8.0)
	Events.add_fact("você", "deu corda em" if item.music.on else "parou", item.item_name, player.global_position)


static func _heal(item: Usable, player: Player) -> void:
	var c := player.target() as Citizen
	if c == null and player.vitals.bandaged(): # em si mesmo, se a ferida e sua
		player.hands.push(player.cam.global_position + player.cam.global_basis * Vector3(-0.1, -0.35, -0.3))
		Sfx.play("wrap", player.global_position + Vector3.UP, -4.0)
		Events.add_fact("você", "enfaixou", "você", player.global_position)
		await _spend(item, player)
		return
	if c == null or not c.needs_care():
		Events.spoke.emit("Ninguém ferido aqui." if c == null else "Não há ferida aqui.", 1.8)
		return
	player.hands.push(c.wound_point())
	Sfx.play("wrap", c.global_position + Vector3.UP, -4.0)
	c.bandaged()
	Events.add_fact("você", "enfaixou", c.id, c.global_position)
	item.left -= 1
	if item.left <= 0:
		await _pause(player, 0.4)
		if player.held == item:
			player.consume(item)


## O que a agua alcanca: canteiro, arvore ou o chao.
static func _water(item: Usable, player: Player) -> void:
	if not item.full:
		Events.spoke.emit("Vazio.", 1.6)
		return
	var hit := player.aim(player.reach)
	var at: Vector3 = hit.position if hit else player.to_global(Vector3(0, 0.05, -0.9))
	player.hands.push(at + Vector3.UP * 0.35)
	Sfx.play("pour", at, -6.0)
	Wounds.spray(player.get_parent(), at + Vector3.UP * 0.4, Vector3.DOWN, 24, Color("a9c0c2"))
	Fluid.pour(at, "água", 0.22)
	var plant := hit and ((hit.collider as Node).name.begins_with("Planter") or (hit.collider as Node).name.begins_with("StreetTree"))
	Events.add_fact("você", "regou" if plant else "molhou", "as plantas" if plant else "o chão", at)
	item.sip()


## Derrama onde se aponta. Cada vez alarga a poca, e uma poca encostada na outra leva o fogo.
static func _spill(item: Usable, player: Player) -> void:
	if not item.full:
		Events.spoke.emit("Vazio.", 1.6)
		return
	var hit := player.aim(player.reach)
	var at: Vector3 = hit.position if hit else player.to_global(Vector3(0, 0.05, -0.9))
	player.hands.push(at + Vector3.UP * 0.35)
	Sfx.play("pour", at, -6.0)
	Fluid.pour(at + Vector3.UP * 0.1, Matter._liquid(item), 0.34 if item.sips > 5 else 0.26)
	Events.add_fact("você", "derramou", Matter._liquid(item), at)
	if Fire.at(at, 0.3): # derramou em cima do fogo
		Fire.spark(at, 0.5)
	item.sip()


## O que queima na mira, ao alcance da mao: o ponto, ou INF.
static func _tinder(player: Player) -> Vector3:
	var hit := player.aim(player.reach)
	if hit.is_empty():
		return Vector3.INF
	if Fire.burns(hit.collider) or not Fluid.burning_near(hit.position, 0.12).is_empty():
		return hit.position
	return Vector3.INF


static func _burn(item: Usable, player: Player) -> void:
	var at := _tinder(player)
	player.hands.push(at)
	Sfx.play("lighter", player.cam.global_position, -6.0)
	await _pause(player, 0.55)
	if player.held == item and Fire.spark(at, 0.2):
		Events.add_fact("você", "pôs fogo", "ali", at)


## Apaga giz de qualquer superficie na mira. A esponja com cabo alcanca mais.
static func _clean(item: Usable, player: Player) -> void:
	var hit := player.aim(player.reach * (1.3 if item.has_tag("long") else 1.0))
	if hit.is_empty():
		return
	player.hands.push(hit.position)
	Sfx.play("sweep", hit.position, -8.0)
	if Fluid.wipe(hit.position, WIPE) > 0:
		Events.add_fact("você", "limpou", "a mancha", hit.position)
	if Chalk.of(player).wipe(hit.position, WIPE) > 0:
		Events.add_fact("você", "limpou", "o risco", hit.position)
