class_name Dialogue
## As conversas de verdade: assuntos que se abrem em outros, falas em mais de um tempo, e perguntas que a pessoa faz a voce.
## citizen.gd diz quem fala e onde; aqui ficam as frases. O que voce responde fica em `you`, e qualquer um pode saber depois.
## Na voz "a gente". Ninguem explica o mundo: a pessoa conta o que nota, e para antes do porque.
##
## ask = a sua pergunta; say = respostas possiveis, cada uma em tempos; next = o que da para perguntar em seguida;
## trust = confianca minima; back = o que ela pergunta de volta: [pergunta, [[sua resposta, reacao, marca, confianca], ...]]

static var you := {} ## marca -> {"said": o que voce disse, "to": nome de quem ouviu}

const NODES := {
	# ---- a rua
	"rua": {"ask": "Como é morar aqui?", "next": ["rua_sempre", "rua_portas", "rua_vazia"], "say": [
		["É bom. {rua} é comprida, mas a gente nunca se cansa dela.", "De manhã alguém abre a janela, e aí todas já estão abertas."],
		["Aqui na {rua} é tranquilo.", "A gente sabe quem vem pelo jeito do passo. O seu a gente ainda está aprendendo."],
		["Mora-se bem. Tem sombra, tem banco, tem pão.", "Às vezes parece que falta alguma coisa. A gente conta e não falta."]]},
	"rua_sempre": {"ask": "Você sempre morou aqui?", "next": ["lembranca", "rua_antes"], "say": [
		["Sempre. Ou desde que a gente lembra, que dá no mesmo.", "Tem uma casa que a gente conhece por dentro sem nunca ter entrado."],
		["A gente mudou uma vez. Do lado de cá para o lado de lá.", "A cama já estava com o nosso jeito."]]},
	"rua_antes": {"ask": "E antes, como era?", "trust": 0.25, "next": ["eu"], "say": [
		["Antes...", "Tinha mais barulho. Cada um fazia o seu.", "Agora, quando um para, todo mundo para. É mais fácil de dormir."],
		["Não se fala muito de antes.", "Não é proibido. É que, quando um lembra, a gente toda fica com o rosto molhado, e ninguém sabe de quem é."]]},
	"rua_portas": {"ask": "Por que nenhuma porta tranca?", "next": ["rua_medo", "casa"], "say": [
		["Trancar para quem?", "Se alguém entra com fome, a gente já estava com fome antes de ele bater."],
		["Teve tranca. Alguém guardou todas numa gaveta.", "Pesava. Então a gente tirou da gaveta também."]]},
	"rua_medo": {"ask": "E se entrar alguém ruim?", "next": ["voce_ruim"], "say": [
		["Ruim como?", "...", "Ele ia sentir também. Ninguém aguenta muito tempo ser ruim assim."],
		["Já entrou.", "Sentou na cozinha e chorou. Fomos nós que choramos, ele só começou."]]},
	"rua_vazia": {"ask": "Tem tanta casa vazia.", "next": ["casa", "numero"], "say": [
		["Vazia, não. Guardada.", "A gente passa pano, troca a água do copo. Vai que alguém volta com sede."],
		["Sobrou espaço.", "É bom, não é? Espaço. A gente diz que é bom."]]},
	"numero": {"ask": "Quantas pessoas moram aqui?", "trust": 0.15, "next": ["vizinho"], "say": [
		["A gente contou ontem. Deu um número.", "Hoje deu outro. Então a gente parou de contar em voz alta."],
		["Todos.", "É a resposta certa. Alguém ensinou."]]},
	"casa": {"ask": "Como é a sua casa?", "say": [
		["Tem uma mesa e duas cadeiras.", "Uma é da gente. A outra também, mas fica do outro lado."],
		["Clara. De noite a gente deixa uma luz acesa, para o corredor não ficar sozinho."],
		["Igual à sua, só que com as nossas coisas.", "Outro dia a gente entrou na errada, jantou, dormiu. Ninguém reparou. Nem a gente."]],
		"back": ["E a sua? Você já se acostumou com ela?", [
			["Já. É boa.", ["Que bom. Então ela também se acostumou com você."], "casa:gosta da casa", 0.05],
			["Ainda não parece minha.", ["Nunca parece.", "Deixa uma coisa sua fora do lugar. Ajuda."], "casa:não se acostumou com a casa", 0.08],
			["Tem algo errado com ela.", ["...", "Não olha muito para o canto, então. Olha para a janela."], "casa:acha a casa errada", 0.0]]]},
	# ---- trabalho e gosto
	"trabalho": {"ask": "O que você faz da vida?", "next": ["trabalho_porque", "trabalho_dia", "gosto"], "say": [
		["A gente {trabalho}.", "Ninguém mandou. Um dia a mão já sabia."],
		["A gente {trabalho}.", "Alguém tem que fazer. E, se a gente não faz, a mão fica procurando."]]},
	"trabalho_porque": {"ask": "Você gosta?", "next": ["gosto", "trabalho_parar"], "say": [
		["A gente gosta de terminar.", "Aí olha e já dá para começar de novo."],
		["Gosta quem está fazendo. Hoje sou eu. Quer dizer, hoje somos nós aqui."]]},
	"trabalho_dia": {"ask": "Como é um dia seu?", "say": [
		["Acorda. Bebe água. Vai.", "No meio do dia tem uma hora em que todo mundo senta ao mesmo tempo. Já viu? É bonito.", "Depois volta."],
		["Igual ao de ontem, com outra camisa.", "A gente acha isso um descanso."]]},
	"trabalho_parar": {"ask": "E se você parasse?", "trust": 0.2, "say": [
		["Parar...", "Teve um dia em que a gente parou. Ficou em pé, no meio da rua.", "Vieram três e ficaram em pé também. Só para não deixar sozinho."],
		["Alguém ia fazer no lugar.", "É o que assusta um pouco. Não, não assusta. Descansa."]]},
	"gosto": {"ask": "Do que você gosta?", "say": [
		["A gente gosta {gosto}.", "Quando um gosta muito, passa para o vizinho. Teve uma semana em que a rua inteira gostou disso."],
		["{Gosto}? Disso a gente gosta.", "Parece pouco. Experimenta."]],
		"back": ["E você, gosta de quê?", [
			["De silêncio.", ["Então veio ao lugar certo.", "Às vezes ele é tanto que dá para encostar."], "gosto:gosta de silêncio", 0.05],
			["De companhia.", ["Fica, então. Aqui ninguém fica só, nem querendo."], "gosto:gosta de companhia", 0.08],
			["Não sei mais.", ["A gente guarda essa resposta.", "Se lembrarmos por você, a gente avisa."], "gosto:não sabe mais do que gosta", 0.06]]]},
	# ---- dormir
	"sonho": {"ask": "Você sonha?", "next": ["sonho_escada", "sonho_seu", "noite"], "say": [
		["{sonho}"],
		["Sonha. Todo mundo com o mesmo, mais ou menos.", "Cada um acorda num pedaço. De manhã a gente junta."]]},
	"sonho_escada": {"ask": "Como é esse sonho?", "next": ["sonho_fim"], "say": [
		["Tem uma escada. Ela desce.", "Quanto mais desce, mais claro fica. É ao contrário do que devia."],
		["É uma sala com as cadeiras viradas para a parede.", "A gente senta. Alguém, atrás, vai dizer um nome.", "A gente acorda antes."]]},
	"sonho_fim": {"ask": "Alguém já chegou ao fim?", "trust": 0.3, "say": [
		["Uma pessoa disse que sim.", "Contou tudo, no café. A gente ouviu muito bem.", "É engraçado: ninguém lembra uma palavra."],
		["Se alguém chegar, a gente fica sabendo.", "Vai ser de noite. Vai acender tudo."]]},
	"sonho_seu": {"ask": "Já sonhou comigo?", "say": [
		["Já. Você estava de costas.", "A gente chamou por um nome, e você virou. Não era o seu nome, mas você virou."],
		["Antes de você chegar.", "Só que no sonho você já estava indo embora."]],
		"back": ["E você, tem dormido?", [
			["Durmo bem.", ["Que bom. Então é por sua causa que a gente descansou."], "sono:dorme bem", 0.05],
			["Quase nada.", ["A gente sabia.", "Às três horas todo mundo abre o olho e fica olhando o teto. Agora sabemos de onde vem."], "sono:quase não dorme", 0.05],
			["Tenho medo de dormir.", ["Então deita quando a gente deitar.", "Não tem perigo se for tudo junto. É o que dizem."], "sono:tem medo de dormir", 0.08]]]},
	"noite": {"ask": "O que acontece aqui de noite?", "next": ["noite_luz", "sonho"], "say": [
		["Os postes acendem. As pessoas entram.", "E tem uma hora, depois disso, em que não passa ninguém. Nem o vento. A gente espera ela passar."],
		["Nada. A gente ouve a casa.", "Ela estala como quem vai falar."]]},
	"noite_luz": {"ask": "Vi uma luz numa casa vazia.", "trust": 0.1, "say": [
		["É a gente que deixa.", "Quem? A gente. Alguém da gente."],
		["Você viu também?", "Então está acesa mesmo. É bom ter certeza de vez em quando."]]},
	# ---- o mar, a praia, o parque
	"praia": {"ask": "Você vai à praia?", "next": ["praia_longe", "praia_pegadas", "praia_nadar"], "say": [
		["Vai. A gente leva cadeira e fica olhando para lá.", "O mar respira devagar. Depois de um tempo, a gente respira igual."],
		["Quando dá. A areia é fria, mesmo no sol.", "Tem quem deixe a roupa dobrada e entre. Fica tão arrumada, a roupa."]]},
	"praia_longe": {"ask": "O que tem do outro lado do mar?", "next": ["praia_nadar"], "say": [
		["Névoa.", "Depois da névoa, dizem que tem uma praia. Com cadeiras viradas para cá."],
		["Um dia alguém gritou de lá.", "Ou foi daqui, e voltou."]]},
	"praia_pegadas": {"ask": "Tem pegadas que entram na água.", "trust": 0.1, "next": ["praia_voltou"], "say": [
		["Tem.", "A gente vê todo dia de manhã. São novas todo dia de manhã."],
		["São de alguém que foi se molhar.", "...", "O pé é do tamanho do da gente. A gente experimentou."]]},
	"praia_voltou": {"ask": "E quem entrou, voltou?", "trust": 0.25, "say": [
		["Ninguém sentiu frio.", "Se tivesse se afogado, a gente teria tossido. Então está bem. Deve estar bem."],
		["Você está perguntando ou já sabe?"]]},
	"praia_nadar": {"ask": "Dá para nadar até longe?", "say": [
		["Dá para tentar. O mar traz de volta.", "Ele é educado. Põe a pessoa na areia, no mesmo lugar em que ela deixou a toalha."],
		["A gente nadou uma vez até não ver a cidade.", "Durou pouco. O peito de todo mundo apertou, lá na rua, e a gente ouviu daqui... de lá."]],
		"back": ["Você sabe nadar?", [
			["Sei.", ["Que bom. Então todo mundo sabe um pouco."], "nadar:sabe nadar", 0.04],
			["Não.", ["Fica onde dá pé, então.", "Não é só por você."], "nadar:não sabe nadar", 0.04],
			["Já me afoguei uma vez.", ["Foi você?", "A gente acordou com água na boca, uma noite dessas. Faz tempo. Que alívio saber de quem era."], "nadar:já se afogou", 0.1]]]},
	"parque": {"ask": "O que tem no parque?", "next": ["parque_balanco", "bichos", "parque_criancas"], "say": [
		["Pato, árvore, sombra. O coreto.", "Ninguém toca no coreto, mas a gente senta em volta na hora certa. E bate palma."],
		["É o único lugar verde daqui até bem longe.", "A grama não cresce. Também não morre. A gente acha muito educado da parte dela."]]},
	"parque_balanco": {"ask": "Os balanços se mexem sozinhos.", "next": ["parque_criancas"], "say": [
		["Sozinhos, não. Juntos.", "Se você chega perto, eles param. São tímidos."],
		["É o vento.", "Hoje não tem vento. Então é o de ontem."]]},
	"parque_criancas": {"ask": "Não vi nenhuma criança por aqui.", "trust": 0.2, "say": [
		["...", "Que engraçado. A gente ia dizer que elas estão na escola.", "Você viu alguma escola?"],
		["Não?", "O escorrega está gasto no meio. Alguém escorrega."]]},
	# ---- bichos
	"bichos": {"ask": "De quem são os bichos?", "next": ["bichos_sentem", "bichos_pombos", "bichos_nome"], "say": [
		["De ninguém. Eles é que têm a gente.", "O cachorro da {rua} acompanha quem está triste. Quando ele passa reto, é um alívio."],
		["O gato escolhe uma casa por noite.", "De manhã, quem mora nela acorda se espreguiçando."]]},
	"bichos_sentem": {"ask": "Eles também sentem?", "trust": 0.1, "say": [
		["Pisaram no rabo do gato, uma vez.", "Foi uma quarta-feira muito difícil. A gente não tem rabo, e doía justo nele."],
		["Mais do que a gente.", "Repara quando ele fica olhando para um canto. A gente chega lá uma hora depois."]]},
	"bichos_pombos": {"ask": "Os pombos me encararam. Todos.", "say": [
		["Você ficou parado?", "Eles fazem isso quando alguém para. Conferem."],
		["Um viu, os outros souberam.", "Não estranha neles, e estranha na gente. Por quê?"]]},
	"bichos_nome": {"ask": "O cachorro tem nome?", "say": [
		["Tem um para cada um que chama. Ele atende a todos."],
		["Ele tinha uma coleira com um nome escrito.", "A gente leu tanto que gastou."]],
		"back": ["Como você chamaria?", [
			["Alguém.", ["Alguém. Bom nome.", "Quando a gente chamar, vai virar muita gente."], "bicho:chama o cachorro de Alguém", 0.08],
			["Sem nome é melhor.", ["É. Assim ele não precisa vir."], "bicho:prefere o cachorro sem nome", 0.03],
			["Do nome que ele já tinha.", ["...", "A gente também gostaria."], "bicho:perguntou o nome antigo do cachorro", 0.08]]]},
	# ---- gente
	"vizinho": {"ask": "Você conhece {vizinho}?", "next": ["vizinho_briga", "vizinho_igual"], "say": [
		["{vizinho}? Conhece.", "{opiniao}"],
		["Claro. {vizinho} {vizinho_trabalho}.", "{opiniao}"]]},
	"vizinho_briga": {"ask": "Vocês nunca brigam?", "say": [
		["Brigar é cansativo. Você empurra e cai junto.", "Então a gente faz assim: um fica na sala, o outro na cozinha, e os dois ficam bravos com o mesmo peito."],
		["Uma vez, por causa de uma cadeira.", "Os dois queriam ceder."]]},
	"vizinho_igual": {"ask": "Vocês falam todos do mesmo jeito.", "trust": 0.15, "next": ["eu"], "say": [
		["Falamos?", "...", "Falamos. Você também já está começando. Repara, quando for pedir pão."],
		["É que a frase passa de boca em boca. Quando chega aqui, já vem quente."]]},
	"lembranca": {"ask": "Qual é a sua lembrança mais antiga?", "next": ["lembranca_sua", "rua_antes"], "say": [
		["{lembranca}"]]},
	"lembranca_sua": {"ask": "Tem certeza de que é sua?", "trust": 0.2, "next": ["eu"], "say": [
		["...", "A mão, na lembrança, é menor que a da gente. Isso não quer dizer nada. Mão cresce."],
		["{vizinho} conta igual. Com a mesma toalha na mesa.", "A gente combinou de se revezar."]]},
	"medo": {"ask": "Do que você tem medo?", "next": ["medo_so", "noite"], "say": [
		["{medo}"]]},
	"medo_so": {"ask": "E de ficar só?", "trust": 0.1, "say": [
		["Só?", "A gente tentou, um domingo. Fechou a porta, tapou o ouvido.", "Dava para sentir alguém lavando louça."],
		["Não sabemos como é.", "Você sabe. A gente sente isso vindo de você. É como uma porta aberta no inverno."]]},
	# ---- quem ainda e alguem
	"eu": {"ask": "Você nunca diz \"eu\".", "trust": 0.4, "next": ["eu_nome", "eu_ajuda"], "say": [
		["Fala mais baixo.", "Eu...", "Viu? Ficou todo mundo quieto agora. Ouviu?"],
		["Eu dizia. Eu dizia muito.", "A palavra vai ficando sozinha na boca. Aí a gente engole."]]},
	"eu_nome": {"ask": "Quem é você, sem os outros?", "trust": 0.5, "say": [
		["{nome}.", "...", "Tem um pedaço que gosta de chuva e não contou para ninguém. Esse sou eu. Não espalha."],
		["Não sei.", "Eu gostava de assobiar. Se ouvir alguém assobiando, me avisa? Pode ser eu."]]},
	"eu_ajuda": {"ask": "Quer que eu ajude você?", "trust": 0.45, "say": [
		["Ajuda como?", "Se você tirar um, dói em todos. Se deixar, também.", "Só senta aqui um pouco."],
		["Não diz isso.", "Diz de novo."]]},
	"voce_ruim": {"ask": "E se eu for ruim?", "next": ["medo"], "say": [
		["{sobre_voce}"]]},
	"voce": {"ask": "O que falam de mim?", "next": ["voce_ruim", "voce_outros"], "say": [
		["{sobre_voce}"]]},
	"voce_outros": {"ask": "Como você sabe disso?", "say": [
		["Você contou para um. Precisava contar para os outros?"],
		["A gente acordou sabendo.", "Achou que fosse um sonho, mas tinha o seu jeito de falar."]]},
	# ---- o que ha agora
	"chuva": {"ask": "Essa chuva não para?", "next": ["praia", "casa"], "say": [
		["Para. Ela sempre pede licença antes.", "Fica debaixo de alguma coisa. Quando você se molha, a gente espirra."],
		["Deixa chover. Lava o que a gente não viu."]]},
	"dor": {"ask": "Você também sentiu aquilo?", "next": ["dor_quem", "medo"], "say": [
		["Todo mundo sentiu.", "A gente estava com a colher na boca. Caíram todas as colheres da rua."],
		["Senti... sentimos. Aqui, ó.", "Já passou. Passou por todo mundo, e foi ficando pequena."]]},
	"dor_quem": {"ask": "Dá para saber de quem era?", "say": [
		["Dá para saber para que lado.", "A gente vira a cabeça. Repara: vira todo mundo junto."],
		["No começo é da pessoa. Depois é da gente.", "Quando chega no fim da rua, já não tem dono."]]},
	"horror": {"ask": "Você viu o que aconteceu?", "say": [
		["Não.", "...", "A gente fechou os olhos, e viu pelos dos outros."],
		["Vimos.", "Amanhã vai estar limpo. Vai estar tudo limpo, e a gente vai pisar ali sem saber por que está pisando devagar."]]},
	"espelho": {"ask": "Quase não tem espelho na cidade.", "trust": 0.15, "next": ["eu", "lembranca_sua"], "say": [
		["Para quê? A gente pergunta a quem está na frente.", "Ele diz: está tudo no lugar. E a gente diz o mesmo."],
		["Tinha um lá em casa.", "A gente acenou, e a mão do outro lado demorou. Foi só um pouquinho. Mas a gente é gente ocupada."]]},
	"jornal": {"ask": "Você leu o jornal?", "next": ["voce", "rua_sempre"], "say": [
		["Lemos. Saiu o que a gente já sabia, só que em ordem.", "Dá uma tranquilidade, ver impresso."],
		["A gente leu a página de amanhã por engano.", "Brincadeira. Você ficou com uma cara."]]},
}

## Assuntos com que se puxa conversa, do geral; os do momento entram na frente (citizen._subjects).
const OPEN := ["rua", "trabalho", "sonho", "vizinho", "bichos", "praia", "parque", "lembranca", "medo", "noite", "casa", "gosto", "espelho", "jornal", "voce", "eu"]

## O que cada jeito de ser poe nas mesmas perguntas.
const PERSONAL := {
	"tagarela": {"sonho": ["Sonha! Hoje foi com uma fila. A gente conversou com a fila inteira.", "O último da fila era a gente. Foi a melhor conversa."], "medo": ["De ficar sem assunto.", "Já reparou no barulho que faz quando ninguém fala? Então. Por isso a gente fala."], "lembranca": ["A gente falando. A mãe de alguém dizendo: respira.", "Era uma cozinha amarela. Ou o sol é que era."]},
	"calado": {"sonho": ["Sim.", "...", "Com água."], "medo": ["De ser chamado de repente."], "lembranca": ["Uma janela.", "Só isso. Uma janela, e estava bom."]},
	"desconfiado": {"sonho": ["Quem mandou perguntar?", "Sonha. Com uma porta que tem tranca. A gente acorda mais descansado do que devia."], "medo": ["De quem pergunta do que a gente tem medo.", "E do barulho que a colher faz na casa ao lado, igualzinho ao da nossa."], "lembranca": ["Um quintal. Alguém escondido atrás do lençol.", "A gente não sabe se estava procurando ou se escondendo."]},
	"gentil": {"sonho": ["Sonha. Que está servindo a mesa e sempre cabe mais um.", "No fim a mesa não tem fim. A gente acorda com os braços cansados."], "medo": ["De que alguém esteja precisando e a gente confunda com fome.", "Você está bem? Pode falar."], "lembranca": ["Uma mão penteando o cabelo da gente. Sem pressa.", "Às vezes a gente penteia o ar, assim, para ver se ela volta."]},
	"medroso": {"sonho": ["Tenta não. Tentamos.", "Se a gente dorme sentado, o sonho vem mais raso."], "medo": ["Você quer a lista?", "Da hora em que os postes ainda não acenderam. De armário. De alguém dizer o nosso nome sem sotaque nenhum."], "lembranca": ["Correr. Rir e correr.", "A gente não lembra do que fugia. Mas lembra de rir, então está bem. Não está?"]},
	"corajoso": {"sonho": ["Sonha que desce a escada. Todo mundo para no meio. A gente desce mais um degrau por noite.", "Faltam poucos."], "medo": ["De chegar tarde.", "Quando dói, a gente corre. Uma vez correu, e era a gente mesmo quem estava ferido."], "lembranca": ["Um muro alto. A gente em cima.", "Lá embaixo, todos com a mão no peito, esperando a gente pular."]},
	"metódico": {"sonho": ["Das duas às quatro.", "É sempre uma gaveta. A gente arruma, fecha, e ela abre com uma coisa a mais."], "medo": ["De número ímpar em mesa posta.", "Sobra um, ou falta um. Nunca dá para saber qual dos dois."], "lembranca": ["Botões, separados por tamanho.", "Faltava um. A gente ainda procura, sem querer, quando olha para o chão."]},
	"curioso": {"sonho": ["Com o fim da rua! Tem uma porta pequena.", "A gente sempre acorda com a mão na maçaneta. Do nosso quarto."], "medo": ["De já ter visto tudo e ninguém ter avisado.", "Tem uma esquina aqui perto que a gente jura que não estava ontem."], "lembranca": ["Um rádio aberto. As peças todas em cima do pano.", "Montado de volta, ele tocava uma voz. Era alguém contando gente."]},
	"distraído": {"sonho": ["Sonha. Era sobre... tinha uma...", "Você estava nele! Não, era aquela cadeira."], "medo": ["Tinha um. Um grande.", "A gente deixou em algum lugar. Se achar, não abre."], "lembranca": ["Ontem? Não, mais antiga. Um guarda-chuva.", "A gente esqueceu num banco, e quando voltou tinha alguém embaixo dele, esperando."]},
	"resmungão": {"sonho": ["Sonha, e é cansativo. Gente falando a noite inteira.", "De manhã a gente reclama, e todo mundo pede desculpa ao mesmo tempo."], "medo": ["De nada. Medo dá trabalho.", "Bom. Daquele silêncio depois do jantar. Aquele a gente não gosta."], "lembranca": ["Alguém mandando a gente parar de reclamar.", "Boa pessoa. Não lembramos o rosto. Era bom ter com quem."]},
	"sonhador": {"sonho": ["Sonha acordado. É mais barato.", "Agora mesmo tinha um peixe passando atrás de você, bem devagar, na altura da janela."], "medo": ["De acordar e já estar de pé.", "Aconteceu. A gente estava no meio da rua, e todos em volta, dormindo de olho aberto."], "lembranca": ["Neve. Aqui não neva.", "Mas a gente sabe o barulho que ela faz embaixo do pé. Sabe direitinho."]},
}

## O que se acha do outro, conforme o jeito dele.
const OPINIONS := {
	"tagarela": ["Fala muito. Quando para, a gente vai ver se está tudo bem.", "Já contou a sua vida para a rua inteira. A sua, não a dele. A sua."],
	"calado": ["Não diz nada, e a gente entende tudo.", "Outro dia disse uma palavra. Foi assunto a semana toda."],
	"desconfiado": ["Olha duas vezes antes de sentar. A cadeira é sempre a mesma.", "Acha que alguém entra na casa dele de noite. Somos nós, mas é para fechar a janela."],
	"gentil": ["Se você espirra, já vem com o cobertor.", "Coração bom. A gente usa bastante."],
	"medroso": ["Anda encostado na parede. A gente anda junto, para a parede não assustar.", "Quando ele se assusta, a rua inteira pula."],
	"corajoso": ["Vai na frente. Quando a frente não tem nada, vai do mesmo jeito.", "Já se machucou por todo mundo. Todo mundo já se machucou por ele."],
	"metódico": ["Põe o garfo a dois dedos do prato. A mão da gente aprendeu também.", "Sabe onde está tudo. Pergunta das chaves, um dia. Vê a cara."],
	"curioso": ["Abre gaveta dos outros. Mas fecha.", "Pergunta demais. Uma hora alguém responde."],
	"distraído": ["Sai de casa com a xícara na mão. A gente acha xícara dele em todo canto.", "Esqueceu o próprio nome uma vez, e pediu emprestado."],
	"resmungão": ["Reclama do sol, e a sombra aparece.", "Reclama tanto que a gente já reclama por ele, para adiantar."],
	"sonhador": ["Fica olhando para cima. A gente olha também, e nunca é nada. Quase nunca.", "Contou um sonho tão bonito que a gente dormiu cedo para ver o resto."],
}

const BEGIN := ["Conversa. Sobre o quê?", "Senta. O que você quer saber?", "A gente tem tempo. É o que mais tem.", "Pode perguntar. Se a gente souber, você já vai saber também.", "Fala."]
const BEGIN_COLD := ["Rápido, então.", "O que é?", "Pode falar. De onde você está."]
const TIRED := ["A gente já contou essa. Você estava lá.", "Isso a gente já disse. Quer que diga igual?", "De novo? Está bem guardado, fica tranquilo."]
const NOT_YET := ["...", "Isso não.", "Pergunta outra coisa.", "A gente ouviu. Só não vai responder."]
const DONE := ["Acho que era só isso.", "Foi bom. A gente falou bastante, não falou?", "Agora a gente vai ficar pensando nisso. Todo mundo."]
## Alguem com quem voce nunca falou sabe o que voce respondeu a outro.
const KNOWN_OF_YOU := ["Você {disse}. Foi para {quem} que você contou, mas a gente ouviu.", "Dizem que você {disse}.", "Ah, é você que {disse}."]
const NOTHING_OF_YOU := ["Falam que você anda olhando muito para as janelas.", "Que você ainda faz barulho quando pisa.", "Pouco. Você não contou nada para ninguém. Isso também se sente."]
const BAD_OF_YOU := ["Que a sua mão pesa.", "A gente não fala. A gente passa a mão no lugar e fica quieto.", "Que seria bom você dormir um pouco. Bem longe. Desculpa. Perto. Perto, para a gente ver."]
const GOOD_OF_YOU := ["Que você cuida. A gente anda mais leve desde então.", "Coisa boa. A gente sorriu ontem sem motivo, e era você."]


static func remember(mark: String, who: String) -> void:
	var p := mark.split(":")
	you[p[0]] = {"said": p[1], "to": who}


## Uma das coisas que voce contou a alguem que nao e `me`; vazio = nada.
static func rumour(rng: RandomNumberGenerator, me: String) -> String:
	var known: Array = you.values().filter(func(y: Dictionary) -> bool: return y.to != me)
	if known.is_empty():
		return ""
	var y: Dictionary = known[rng.randi() % known.size()]
	return (KNOWN_OF_YOU[rng.randi() % KNOWN_OF_YOU.size()] as String).format({"disse": y.said, "quem": y.to})
