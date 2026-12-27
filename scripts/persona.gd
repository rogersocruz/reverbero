class_name Persona
## Quem e quem: nome, jeito de ser e o que a pessoa conta de si, tudo tirado de um numero. O mesmo numero da sempre a mesma pessoa.
## O jeito mexe no comportamento (citizen.traits, ritmo) e nas falas; "eu" so escapa de quem ainda e alguem.

const WOMEN := ["Lúcia", "Marta", "Inês", "Célia", "Dora", "Rute", "Alma", "Noêmia", "Elisa", "Clara", "Teresa", "Olívia", "Iara", "Vera", "Sílvia", "Nair", "Helena", "Aurora", "Benedita", "Cecília", "Dalva", "Ester", "Flora", "Graça", "Ivone", "Jandira", "Leda", "Mirtes", "Odete", "Palmira", "Rosa", "Selma", "Tânia", "Zélia", "Adélia", "Berta", "Conceição", "Eunice"]
const MEN := ["Otávio", "Bento", "Raul", "Davi", "Ivo", "Elias", "Tomás", "Caio", "Nelson", "Artur", "Jorge", "Abel", "Lauro", "Pedro", "Saulo", "Vicente", "Ademir", "Baltazar", "Cícero", "Dimas", "Edgar", "Fausto", "Gil", "Heitor", "Ícaro", "Joel", "Leandro", "Moacir", "Nilo", "Osvaldo", "Paulo", "Rubens", "Silas", "Túlio", "Ulisses", "Valdir", "Anselmo", "Décio"]
const LAST := ["Prado", "Salles", "Moura", "Vidal", "Campos", "Rocha", "Neves", "Farias", "Lemos", "Duarte", "Pires", "Tavares", "Brandão", "Coelho", "Dias", "Esteves", "Fontes", "Guerra", "Horta", "Junqueira", "Leal", "Matos", "Nogueira", "Oliva", "Paiva", "Queirós", "Ramos", "Serra", "Teles", "Uchoa", "Viana", "Xavier", "Barros", "Cardoso", "Reis", "Sampaio", "Torres", "Varela", "Bastos", "Meireles"]

## titulo [ele, ela], jeito, ritmo da resposta, e falas proprias por situacao
const KINDS := {
	"tagarela": {"title": ["tagarela", "tagarela"], "traits": {"warmth": 0.85, "nosy": 0.8}, "pace": 0.5,
		"how": ["Bem, bem. Quer saber de ontem? Foi igual, mas a gente conta.", "Ótimo. A gente falou com nove pessoas hoje. Com você, dez."],
		"about": "A gente fala muito, já disseram. Disse a mesma pessoa, várias vezes."},
	"calado": {"title": ["calado", "calada"], "traits": {"warmth": 0.35, "nosy": 0.2}, "pace": 1.5,
		"how": ["Bem.", "Hm. Bem."],
		"about": "Não tem muito. É isso."},
	"desconfiado": {"title": ["desconfiado", "desconfiada"], "traits": {"warmth": 0.25, "courage": 0.4, "nosy": 0.7}, "pace": 1.0, "trust": -0.15,
		"how": ["Por que a pergunta?", "Bem. Por enquanto."],
		"about": "Quem quer saber? Está bem. Só isso, e não espalha."},
	"gentil": {"title": ["gentil", "gentil"], "traits": {"warmth": 0.95, "courage": 0.6}, "pace": 0.8, "trust": 0.2,
		"how": ["Bem. E você, comeu? Dormiu?", "Bem, obrigada. Precisa de alguma coisa?"],
		"about": "A gente gosta quando alguém senta perto. Não precisa falar."},
	"medroso": {"title": ["medroso", "medrosa"], "traits": {"courage": 0.1, "nosy": 0.5}, "pace": 0.9,
		"how": ["Bem. Você ouviu isso? Não? Então bem.", "A gente fica perto da porta. Só por ficar."],
		"about": "A gente conta os passos até em casa. São sempre os mesmos. Ainda bem."},
	"corajoso": {"title": ["corajoso", "corajosa"], "traits": {"courage": 0.95, "warmth": 0.6}, "pace": 0.6,
		"how": ["Firme. A gente aguenta.", "Bem. Se alguém cair, a gente segura."],
		"about": "Quando dói em todo mundo, alguém tem que ir ver onde foi. A gente vai."},
	"metódico": {"title": ["metódico", "metódica"], "traits": {"order": 0.95, "warmth": 0.4}, "pace": 1.0,
		"how": ["Bem. Tudo no lugar às oito, ao meio-dia e às seis.", "Bem. Faltava uma colher. Já não falta."],
		"about": "Cada coisa tem um lugar. A gente gosta de saber qual."},
	"curioso": {"title": ["curioso", "curiosa"], "traits": {"nosy": 1.0, "courage": 0.7}, "pace": 0.6,
		"how": ["Bem. O que é que você tem aí?", "Bem. Você veio de onde? Tem coisa lá?"],
		"about": "A gente quer ver o fim da rua. Cada vez que chega, tem mais uma."},
	"distraído": {"title": ["distraído", "distraída"], "traits": {"nosy": 0.3, "order": 0.15, "warmth": 0.7}, "pace": 1.4,
		"how": ["Bem. A gente ia a algum lugar, não ia?", "Hein? Ah. Bem."],
		"about": "A gente guarda as coisas tão bem que depois elas somem."},
	"resmungão": {"title": ["resmungão", "resmungona"], "traits": {"warmth": 0.3, "order": 0.8, "courage": 0.7}, "pace": 0.7, "trust": -0.05,
		"how": ["Bem. Podia estar melhor. Podia estar pior. Está bem, pronto.", "Está quente. Está frio. Está bem."],
		"about": "Ninguém pergunta, e quando pergunta é na hora do café."},
	"sonhador": {"title": ["sonhador", "sonhadora"], "traits": {"warmth": 0.75, "order": 0.3, "nosy": 0.6}, "pace": 1.2,
		"how": ["Bem. A gente sonhou com uma rua sem parede.", "Bem. Olha essa luz. Está vendo?"],
		"about": "Às vezes a gente fecha o olho andando. Dá certo quase sempre."},
}
const WORK := ["cuida das plantas da %s", "dirige táxi à tarde, na %s", "arruma as cadeiras da %s, uma por uma", "conserta relógio que ainda não parou, na %s", "entrega o jornal na %s", "acende os postes da %s", "assa pão para quem mora na %s", "costura botão na %s", "afina o rádio dos vizinhos da %s", "pinta parede que já está pintada, na %s", "leva as cartas da %s. São envelopes vazios, mas bonitos", "lava os vidros da %s", "conta as janelas da %s. O número muda pouco"]
const LIKES := ["de pão ainda quente", "de ficar na sombra das árvores", "de música que não acaba", "de ver carro passar", "de laranja, com casca e tudo", "do barulho da água", "de sentar em banco vazio", "de cheiro de sabonete", "de andar sem destino", "do silêncio depois do almoço", "de quando os postes acendem", "de papel limpo"]


static func make(number: int, woman: bool, street: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 7919 + 17
	var first: String = (WOMEN if woman else MEN)[rng.randi() % (WOMEN if woman else MEN).size()]
	var kind: String = KINDS.keys()[rng.randi() % KINDS.size()]
	return {"first": first, "name": "%s %s" % [first, LAST[rng.randi() % LAST.size()]], "kind": kind, "title": KINDS[kind].title[int(woman)], "work": WORK[rng.randi() % WORK.size()] % street, "likes": LIKES[rng.randi() % LIKES.size()]}


## O que conta de si, quando perguntam.
static func about(p: Dictionary) -> String:
	return "A gente %s. Gosta %s." % [p.work, p.likes]
