class_name Gazette
## O jornal: cada edicao sai de um numero e do que aconteceu de verdade. O tom e o da cidade: calmo, exato, e um erro por pagina.
## As ruas e as pessoas citadas existem; o que voce fez sai sem nome.

const NAME := "A GENTE"
const MOTTO := "de todos, para todos"
@warning_ignore("integer_division")
const MINUTES := 4 ## minutos de jogo entre uma edicao e outra

const LEADS := [
	["Nada aconteceu na %s", "Moradores confirmam: nada aconteceu ontem na %s. É o %dº dia seguido. Quem passou por lá descreve o lugar como igual. A gente agradece."],
	["Mais uma rua amanheceu", "Quem mora perto da %s acordou e havia mais uma quadra. As casas já tinham cortina. Ninguém sabe quem mora nelas, mas há %d copos na pia."],
	["%s ganha um banco novo", "O banco fica do lado da sombra. Até a tarde, %d pessoas sentaram nele, uma de cada vez. Todas disseram que é bom."],
	["Todos dormiram bem", "Na %s, como em todas, a gente dormiu bem. Foram contadas %d pessoas. Uma sonhou, e as outras lembram do sonho."],
	["Trânsito calmo na %s", "Passaram %d carros. Todos deram passagem. Um deles parou sem motivo e depois seguiu."],
	["Árvore da %s está maior", "Mede %d palmos. Quem mediu voltou à tarde e mediu de novo."],
]
const NOTES := [
	["Achados", "Está na banca da %s um par de luvas. As duas são da mão esquerda."],
	["Achados", "Uma chave foi achada na %s. Ninguém sabe o que é."],
	["Receita", "Bolo de sempre: farinha, ovo, leite. Mexa até alguém chegar. Serve todos."],
	["Receita", "Sopa: água, cenoura, paciência. Se queimar a língua, avise os vizinhos."],
	["Convite", "%s convida para sentar na calçada, hoje, até escurecer. Leve a sua cadeira."],
	["Aniversário", "%s faz anos. A gente também."],
	["Agradecimento", "%s agradece a quem segurou a porta."],
	["Aviso", "Os postes da %s vão acender à noite."],
	["Aviso", "Quem tropeçou ontem na %s pode avisar: a gente quer saber onde dói."],
	["Esporte", "Jogo de bola na %s: ninguém ganhou. Repetem amanhã."],
	["Procura-se", "Alguém para ouvir rádio junto. Falar com %s."],
	["Mudança", "%s mudou de lado na rua. Diz que é melhor de manhã."],
	["Trânsito", "Os táxis esperam na %s. Basta acenar ou assobiar."],
]
const SKIES := ["Névoa, e depois névoa.", "Claro acima da névoa, dizem.", "Vento fraco, de lugar nenhum.", "Sem chuva. Os guarda-chuvas continuam disponíveis.", "Igual a ontem, um pouco mais cedo."]
## O erro da pagina: um so.
const ERRORS := ["Errata: na edição de amanhã, onde se lê \"todos\", leia-se \"quase todos\".", "Esta edição tem quatro páginas. A gente só encontrou três.", "A palavra cruzada de hoje já vem respondida. A letra é a sua.", "Nota: a foto desta página não foi tirada.", "Errata: o nome de ontem não existe. Desculpe a quem atendeu."]


static func number() -> int:
	@warning_ignore("integer_division")
	return 1200 + Events.run_seed % 900 + int(Time.get_ticks_msec() / 60000) / MINUTES


## A edicao inteira: date, lead [titulo, texto], notes [[secao, texto]], sky, error.
static func edition(n: int, city: City) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = Events.run_seed * 31 + n * 977
	var out := {"number": n, "sky": SKIES[rng.randi() % SKIES.size()], "error": ERRORS[rng.randi() % ERRORS.size()], "notes": []}
	var street := func() -> String: return city.town.street_name(rng.randi() % 2, rng.randi() % 9 - 2)
	var news := _from_facts(city)
	if news.is_empty():
		var l: Array = LEADS[rng.randi() % LEADS.size()]
		var where: String = street.call()
		var few := rng.randi_range(3, 40)
		var title: String = (l[0] as String) % where if (l[0] as String).contains("%s") else l[0]
		var values: Array = []
		if (l[1] as String).contains("%s"):
			values.append(where)
		if (l[1] as String).contains("%d"):
			values.append(few)
		out["lead"] = [title.substr(0, 1).to_upper() + title.substr(1), (l[1] as String) % values]
	else:
		out["lead"] = news.pop_front()
	for f: Array in news.slice(0, 2):
		out.notes.append(["Ontem", f[1]])
	var left := NOTES.duplicate()
	while out.notes.size() < 5:
		var note: Array = left.pop_at(rng.randi() % left.size())
		var text: String = note[1]
		if text.contains("%s"):
			var who: bool = text.begins_with("%s") or note[0] == "Procura-se"
			text = text % (_someone(city, rng) if who else street.call())
		out.notes.append([note[0], text])
	return out


static func _someone(city: City, rng: RandomNumberGenerator) -> String:
	return city.citizens[rng.randi() % city.citizens.size()].persona.name if not city.citizens.is_empty() else "Alguém"


## O que voce fez vira noticia, do mais grave ao mais leve. Nunca diz quem foi: diz que alguem.
static func _from_facts(city: City) -> Array:
	var out := []
	var deaths := 0
	var count := {}
	var where := {}
	for f in Events.facts:
		if f.who != "você":
			continue
		var did: String = (f.did as String).split(" com ")[0]
		if did == "matou":
			deaths += 1
		count[did] = count.get(did, 0) + 1
		where[did] = city.town.place_name(f.where)
	if deaths > 0:
		out.append(["Falta %s" % ("um" if deaths == 1 else str(deaths)), "A gente contou de manhã e contou de novo à noite. Falta %s. Foi perto: %s. Todos sentiram na mesma hora, e ninguém quis dizer onde. As cadeiras continuam postas." % ["um" if deaths == 1 else str(deaths), where["matou"]]])
	for e: Array in [
		["atirou", "Um barulho na rua", "Um estalo foi ouvido (%s). Não era porta. Quem estava longe também levou a mão ao peito."],
		["feriu", "Doeu ontem", "Doeu em todos, no mesmo lugar do corpo. Começou aqui: %s. A gente pede devagar."],
		["derrubou", "Alguém caiu", "Caiu e levantou (%s). A cidade inteira sentiu o joelho."],
		["enfaixou", "Alguém cuidou", "Uma faixa bem posta (%s), e de tarde já doía menos em todo mundo."],
		["dirigiu", "Carro visto com pressa", "Passou um carro que ninguém reconheceu (%s). As portas estavam abertas para ele, como todas."],
		["riscou", "Apareceu um risco", "Há um risco de giz numa parede (%s). A gente foi ver. Parece com alguma coisa."],
		["jogou bola", "Bola na rua", "Jogaram bola (%s). Ninguém marcou os pontos. Foi bom."],
		["regou", "Plantas regadas", "Alguém regou as plantas (%s). Elas não disseram nada, mas estão mais altas."],
		["fotografou", "Alguém está olhando", "Uma câmera foi vista (%s). Se você saiu na foto, fique com ela."],
	]:
		if count.has(e[0]):
			out.append([e[1], (e[2] as String) % where[e[0]]])
	return out
