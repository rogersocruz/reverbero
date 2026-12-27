class_name Speech
## As falas dos moradores, na voz "a gente". citizen.gd diz a situacao; aqui ficam as frases, e quem fala nunca repete as ultimas da cidade.
## Ninguem explica as regras do mundo: a frase diz o que a pessoa nota, nao o porque.

const MEMORY := 26 ## quantas frases recentes ficam de fora
static var _recent: Array[String] = []

const LINES := {
	# ---- cumprimentos
	"hello": ["Bom dia. A gente dormiu bem.", "Oi. A gente estava pensando em você.", "Sua porta estava aberta. Todas estão.", "Ah, você. A gente ouviu os seus passos.", "Oi. Chegou na hora. Aqui sempre é na hora.", "Bom dia. Ou já passou? Tanto faz."],
	"hello_known": ["Olha quem é. A gente estava falando de você.", "Você lembrou da gente. Senta, fala.", "Oi, oi. A gente já ia bater na sua porta. Ela não tranca."],
	"name": ["%s. Quase ninguém pergunta.", "Prazer. A gente se chama %s. Quer dizer, só esta parte.", "%s. Pode chamar de longe, que a gente ouve.", "O nome é %s. É só para diferenciar."],
	"name_late": ["Ah, e o nome é %s.", "A propósito: %s. Já dá para saber.", "%s, se quiser chamar."],
	"name_no": ["Para quê?", "Você não precisa disso.", "Não. Hoje a gente não tem nome."],
	"tapped": ["Ei. Isso é seu?", "Caiu daí?", "Quase não deu para sentir.", "Opa. Toma cuidado com as coisas."],
	"horror_part": ["A gente ainda sente isso. Ainda sente esses dedos.", "Isso é nosso. Isso é de quem?", "Não. Não. Põe de volta. Alguém põe de volta.", "Não olha. Se você olhar, todo mundo vê."],
	"horror_head": ["Ela ainda está olhando. A gente vê daqui.", "Fecha os olhos dela. Fecha os olhos da gente.", "Cadê o resto? Cadê o resto de nós?"],
	"horror_body": ["Está frio. A gente está ficando frio.", "Levanta. Levanta, a gente ajuda. Levanta.", "Tem um pedaço da gente no chão.", "Por que parou de doer?"],
	"horror_yours": ["Isso na sua mão. Isso é alguém.", "Larga. A gente está sentindo você apertar.", "Devolve. Devolve para o corpo."],
	"how_horror": ["Quando a gente fecha o olho, está lá.", "A gente viu uma coisa. Todo mundo viu, agora.", "Não pergunta. Se a gente contar, você sente.", "A gente lavou as mãos. Não foi a gente. Lavou assim mesmo."],
	"feel_you": ["Isso foi em você. Doeu aqui.", "Cuidado. A gente também cai quando você cai.", "Ai. Onde foi? Aqui? Foi aqui.", "O que você fez com a gente?"],
	"beg": ["Não. Se você for, vai um pouco de todo mundo.", "Abaixa isso. A gente está aí dentro também.", "Espera. Espera. A gente fica com você.", "Larga. Por favor. Dói em quem fica."],
	"you_drink": ["A gente ficou tonto. Você bebeu?", "Está quente aqui na garganta. Não é ruim.", "A rua entortou um pouco. É você ou somos nós?"],
	"you_smoke": ["A gente sentiu o gosto. Faz tempo que ninguém fuma.", "O peito da gente encheu. De quê?", "Solta devagar. Assim. A gente solta junto."],
	"you_snort": ["O coração da gente disparou. O que você fez?", "Os dentes. A gente está apertando os dentes.", "Está tudo claro demais. Para. Ou não para."],
	"you_lack": ["A gente está com vontade de uma coisa. Não sabe o nome.", "As mãos estão tremendo. São as suas, não são?", "Falta alguma coisa em você. Está faltando na gente.", "Acha logo. O que quer que seja. A gente não aguenta também."],
	"play": ["Peguei! Toma de volta.", "Boa! Agora você.", "De novo?", "Faz tempo que ninguém joga com a gente."],
	"waved": ["Oi!", "A gente viu você.", "Bom ver você aí."],
	"item_news": ["É o de hoje. Fala da gente.", "Um jornal. Tudo aí é verdade, menos uma coisa.", "A gente lê de trás para a frente. Acaba melhor."],
	"item_shoots": ["Isso faz um barulho só. A gente não gosta do que vem depois.", "Guarda isso. Por favor. Se dispara, dispara em todos."],
	"item_ammo": ["São pequenas. Pesam mais do que parece.", "Parecem botões. Não são."],
	"hello_again": ["Você de novo. Que bom.", "Voltou. A gente nem tinha saído daqui.", "Oi outra vez. Esqueceu alguma coisa?", "A gente ainda está aqui."],
	"hello_kind": ["Que bom ver você. O dia fica mais leve.", "Oi. A gente guardou um lugar para você.", "Chega mais perto. Assim."],
	"hello_evening": ["A tarde demora aqui. É bom.", "Boa tarde. A luz já está indo.", "Oi. A gente estava vendo a sombra andar."],
	"hello_night": ["Boa noite. A gente quase não dorme.", "Já é tarde. Quer ficar?", "Boa noite. Você também não conseguiu?", "Fala baixo. Não é por causa de ninguém. É que é noite."],
	"hello_rain": ["Está molhando você. Está molhando a gente.", "Oi. A chuva chegou primeiro que você.", "Vem para baixo. A gente está com frio, e é o seu."],
	"hello_beach": ["Oi. A gente estava ouvindo o mar respirar.", "Tira o sapato. A gente quer sentir a areia.", "Você veio ver a água? Ela também veio ver você."],
	"hello_park": ["Oi. Fica na sombra, cabe todo mundo.", "Viu os patos? Eles viram você.", "Aqui é onde a gente vem para não fazer nada junto."],
	"hello_wary": ["A gente sabe.", "O que você quer?", "Ainda dói aqui.", "Pode falar daí mesmo.", "A gente escuta. Mas de longe."],
	"hello_blade": ["Você está segurando isso.", "Bom dia. Isso é pesado?", "Oi. Aponta para o chão, por favor."],
	"hello_grief": ["A gente está mais devagar hoje.", "Falta um pouco, não falta?", "Oi. Desculpa. A gente se distraiu com nada."],
	"hello_follow": ["A gente está aqui.", "Para onde agora?", "Pode ir. A gente vai atrás.", "Parou por quê?"],
	"hello_sitting": ["Senta também. Cabe.", "A gente estava só sentada. Pode falar.", "Oi. Daqui dá para ver tudo."],
	"hello_eating": ["Espera, a gente está de boca cheia.", "Oi. Quer um pedaço?"],
	"bye": ["Até logo.", "Vai com calma.", "A gente fica por aqui.", "Passa depois."],
	"bye_kind": ["Volta, sim?", "Até já. A gente vai estar aqui.", "Se cuida. Cuida da gente."],
	"bye_wary": ["Está bem. Vai.", "Tchau.", "Devagar, na saída."],
	"busy": ["Agora não.", "Sai.", "Está doendo.", "Depois. Depois."],
	# ---- como voce esta
	"how_fine": ["Bem. A gente está bem.", "Igual a ontem. Que bom.", "Bem. E você? Não precisa responder.", "A gente acordou e já estava bem.", "Tudo no lugar. A gente também."],
	"how_kind": ["Melhor agora, com você aqui.", "Bem. Hoje a gente quase riu.", "Bem mesmo. Não é só jeito de falar."],
	"how_rest": ["Cansados. Sem ter feito nada.", "As pernas estão pesadas. São as nossas mesmo.", "Com sono. Mas é cedo, não é?"],
	"how_hunger": ["Com fome. Você comeu hoje?", "A barriga está falando. Você ouve?", "Com vontade de pão. Só pão."],
	"how_thirst": ["Com sede. Tem água em toda casa.", "A boca está seca. A gente falou demais?"],
	"how_company": ["Um pouco sozinhos. A gente não devia dizer isso.", "Faz tempo que ninguém para. Você parou."],
	"how_order": ["Tem alguma coisa fora do lugar. A gente sente daqui.", "A gente ia dizer bem, mas alguém mexeu em alguma coisa."],
	"how_air": ["Precisando ver a rua.", "A casa ficou pequena hoje. Ela é do mesmo tamanho."],
	"how_hurt": ["Dói. Em todo mundo dói.", "Está aberto ainda. Olha.", "A gente aguenta em pé. Sentada é pior."],
	"how_ache": ["Dói aqui. Não é daqui.", "Tem uma dor de alguém passando.", "Já vai embora. Ela nunca é só de um."],
	"how_afraid": ["Com medo. Você não sente?", "O peito está rápido. É o seu ou o nosso?", "A gente quer sair. E quer ficar."],
	"how_grief": ["A gente está com um lugar vazio.", "Mais leve. Isso não é bom.", "Põe a mão aqui. Está vendo? Não tem nada."],
	"how_care": ["Está fechando. A faixa ficou boa.", "Melhor, desde que você enrolou isto."],
	"how_self": ["Eu... a gente está bem.", "Cansado. Eu, quero dizer. Não: a gente."],
	"again": ["A gente já disse.", "De novo? Está igual.", "Você perguntou isso agora."],
	# ---- planos
	"plan_follow": ["Ir com você.", "Ir junto. Você decide."],
	"plan_company": ["Achar alguém para conversar. Serve você.", "Procurar gente. Está muito quieto."],
	"plan_seat": ["Sentar um pouco. Tem banco para todo mundo.", "A gente vai sentar. Só isso, e está ótimo."],
	"plan_cook": ["Fazer comida. Sempre dá para mais um.", "Ver o que tem na cozinha. Tem sempre."],
	"plan_drink": ["Beber água. Depois a gente vê.", "Abrir a torneira. A gente gosta do barulho."],
	"plan_sweep": ["Varrer. Não está sujo. É para continuar assim.", "Passar a vassoura. Acalma."],
	"plan_wash": ["Limpar o vidro. Dá para ver melhor lá fora.", "Limpar a janela, até parecer que não tem janela."],
	"plan_look": ["Olhar a rua. Às vezes passa alguém.", "Ficar olhando. A gente não espera nada."],
	# ---- novidades e boatos
	"news": ["Nada. Nunca acontece nada.", "A gente não viu nada. Você viu?", "Um passarinho pousou ali. Depois foi embora.", "Hoje foi igual. A gente conferiu.", "Nada de novo. Isso é bom, não é?"],
	"seen_told": ["Contaram para a gente que você %s.", "A gente ouviu que você %s. É verdade?"],
	"seen_now": ["A gente viu. Você %s agora há pouco.", "Você %s. Estava todo mundo olhando."],
	"seen_old": ["Mais cedo você %s. A gente estava olhando.", "A gente lembra: você %s."],
	"seen_bad": ["Você %s. A gente não esquece rápido.", "A gente viu você. Você %s. Por quê?"],
	# ---- os outros
	"others_hurt": ["Tem gente ferida. A gente sente daqui.", "Alguém está sangrando. Vai ver, você que pode."],
	"others_grief": ["Falta gente. A gente conta e não fecha.", "Estão quietos. A gente também."],
	"others_near": ["Ali perto tem gente. Está %s.", "Todos bem. Quem você vê ali está %s."],
	"others_far": ["Cada um na sua casa. É a mesma casa.", "Estão por aí. Se um deles cair, a gente avisa sem querer."],
	# ---- onde tem comida
	"food_here": ["Aqui mesmo. Tem %s bem perto.", "Olha do lado: %s. Pode pegar."],
	"food_there": ["Para lá. Tem %s. É de quem quiser.", "Ali, naquele lado. A gente viu %s hoje."],
	"food_house": ["Naquela casa. Tem %s. A porta não tem tranca.", "Lá dentro, naquele lado: %s. Entra, é de todos."],
	"food_none": ["Hoje não sobrou nada. Estranho.", "Acho que já comeram tudo. A gente está até cheio."],
	# ---- confianca
	"trust_high": ["Em você, sim. A gente fecha os olhos e tudo.", "Confia. Você cuida das coisas.", "Mais do que ontem."],
	"trust_mid": ["A gente confia em todo mundo. É mais fácil.", "Por enquanto, sim.", "Você ainda anda sozinho. A gente repara."],
	"trust_low": ["A gente tenta.", "Não hoje.", "Fica com as mãos onde a gente vê."],
	# ---- coisas na mao
	"item_none": ["Isso o quê?"],
	"item_cuts": ["Isso corta. Se cortar um, corta a gente.", "É da cozinha. Lá ela não assusta."],
	"item_waters": ["Um regador. As plantas gostam. A gente também.", "Para as plantas. Enche na torneira."],
	"item_drink_full": ["Para beber. Está cheio.", "Tem gosto de casa. Toma."],
	"item_drink_empty": ["Para beber. Mas está vazio. Tem torneira em toda casa.", "Está vazio. Dá para ouvir."],
	"item_edible": ["De comer. Pode, é de todo mundo.", "Ah, isso é bom. Come antes que esfrie. Ou já esfriou.", "É comida. Se você comer, a gente fica um pouco menos com fome."],
	"item_bitten": ["Já morderam isso. Foi você?", "Tem uma mordida aí. Termina."],
	"item_readable": ["Um livro. A gente já sabe o que tem dentro.", "Um livro. Está em branco, mas é bom de segurar."],
	"item_cleans": ["Para limpar. Nunca tem sujeira, mas a gente limpa.", "Isso tira risco. Se alguém riscar."],
	"item_emits_light": ["Uma luz. Para quem sai à noite.", "Isso acende. A gente gosta de ver de longe."],
	"item_heals": ["É para enrolar onde dói. Funciona se for em outra pessoa.", "Uma atadura. Quase nunca se usa. Quase."],
	"item_zooms": ["É para ver longe. Longe é igual a aqui.", "A gente olhou uma vez. Tinha alguém olhando de volta. Era a gente."],
	"item_rings": ["Isso chama. Se tocar, a gente vem.", "Quando toca, todo mundo para um pouco."],
	"item_blows": ["Um apito. É alto. Avisa antes.", "Isso assobia sozinho, se você soprar."],
	"item_plays_music": ["Dá corda. A gente conhece essa.", "Essa música é antiga. A mão da gente lembra."],
	"item_marks": ["Risca e depois sai. Pode riscar, a gente limpa.", "Giz. Fica na mão da gente também, olha."],
	"item_paper": ["Uma foto. Fica parada para sempre, coitada.", "É de papel, mas olha para a gente."],
	"item_takes_photos": ["Isso guarda um pedaço do dia. A gente nunca sabe onde olhar.", "É para tirar foto. Avisa, que a gente para."],
	"item_bag": ["Cabe pouca coisa. A gente nunca precisou levar nada.", "Você vai viajar? Ninguém viaja."],
	"item_bounces": ["Uma bola. Joga, ela volta. Quase sempre.", "É de brincar. Ainda se pode."],
	"item_long": ["É comprido. Cuidado nas portas.", "Isso não cabe em bolso nenhum."],
	"item_other": ["É de alguém. Quer dizer, é da gente.", "A gente não sabe. Mas tem um lugar certo para isso."],
	"take": ["A gente guarda. Cada coisa tem o seu lugar.", "Pode deixar. A gente sabe de onde é.", "Dá aqui. Vai voltar para onde estava."],
	"take_no": ["Deixa no chão.", "Não na mão. No chão."],
	"take_empty": ["Você não tem nada na mão."],
	# ---- comida oferecida
	"offer_yes": ["Para a gente? Obrigado.", "Ah. Dá aqui. Obrigada.", "Você divide. Que bom.", "A gente aceita. Estava com o cheiro na cabeça."],
	"offer_full": ["A gente comeu agora. Mas aceita, para acompanhar.", "Só um pedaço. Obrigado."],
	"offer_no": ["De você, não.", "Come você primeiro."],
	"offer_done": ["Estava bom. Você sentiu também?", "Pronto. A gente está melhor.", "Obrigado. Agora está todo mundo um pouco cheio."],
	# ---- cuidado
	"care": ["Obrigado. Já aperta menos.", "Ai. Isso. Assim. Obrigada.", "Você sabe fazer. Está passando em todo mundo.", "Não precisava. Precisava, sim."],
	# ---- fotos
	"photo_self": ["É a gente. Parada assim, parece uma pessoa só.", "Esse rosto é daqui. A gente conhece."],
	"photo_other": ["Tem alguém aí. A gente sabe quem é, só não sabe dizer.", "Ficou bonito. Ninguém está se mexendo."],
	"photo_place": ["É aqui. Só que quieto.", "Cadê todo mundo? Ah. É só o lugar."],
	# ---- ir junto, pedir desculpa
	"come_yes": ["A gente vai.", "Vamos. Devagar.", "Está bem. A gente nunca foi por ali.", "Vamos. Você na frente."],
	"come_no": ["Não. A gente fica.", "Hoje não.", "Com você, agora não."],
	"stay": ["A gente fica.", "Está bem. Aqui é igual.", "Fica aqui. Entendi. Entendemos."],
	"sorry_yes": ["A gente também sente.", "Já está passando.", "Está bem.", "Está bem. Doeu em você também, não doeu?"],
	"sorry_never": ["Não é para mim que dói só.", "Ainda não."],
	"sorry_no": ["A gente vai lembrar.", "Hoje não dá.", "Você diz isso, e o corpo ainda não ouviu."],
	# ---- soltas, conforme o que acontece
	"blade": ["Por que você anda com isso?", "A gente guarda isso na cozinha.", "Cuidado. Todo mundo sente.", "Isso não precisa sair de casa."],
	"shoved": ["O que foi?", "Não precisa disso.", "A gente sentiu.", "Ei."],
	"fell": ["A gente caiu.", "Você não viu a gente?", "Devagar. Dói em todo mundo.", "Tudo bem. Já passou."],
	"guard": ["Para.", "Chega. A gente está sentindo.", "Solta isso."],
	"flee": ["Não.", "Por favor.", "A gente não fez nada."],
	"tv_off": ["Isso não.", "A gente não assiste isso."],
	"tv_hides": ["Eu... a gente nunca viu esse lugar.", "Foi desligada, da outra vez. Não sei por quem.", "Está frio, não está?"],
	"tv": ["A gente gosta desse.", "Hoje está mais triste que ontem.", "Fica. Já vai passar."],
	"saw_eat": ["Bom proveito.", "Está bom? Parece bom.", "Come devagar. Dá para mais gente."],
	"saw_photo_me": ["A gente saiu bem?", "Avisa, da próxima. A gente arruma o cabelo.", "Ficou claro. Foi um sol pequeno."],
	"saw_photo": ["O que você viu aí?", "A gente não apareceu, não é?"],
	"saw_ring": ["Chamou?", "A gente ouviu. O que foi?", "Pronto, a gente veio.", "É para todo mundo ou só para a gente?"],
	"saw_chalk": ["Bonito. Depois a gente limpa.", "Você riscou. Tudo bem. Sai com pano.", "O que é? Não, não diz."],
	"saw_break": ["Foi sem querer. Não foi?", "A gente recolhe. Cuidado com o pé.", "Quebrou aqui também, por dentro.", "Tinha outro igual. Tem sempre."],
	"fire": ["Está quente. Está quente em todo mundo.", "Apaga. A gente está sentindo daqui.", "Sai de perto. Arde na gente também.", "Isso não pode ficar aceso."],
	"saw_pet": ["Ele gosta. A gente sentiu a sua mão daqui.", "Faz mais. Está bom para todo mundo.", "Ele não é de ninguém. É ele quem escolhe.", "A gente também fechou os olhos."],
	"rain": ["A gente gosta quando molha igual.", "Está chovendo em todo mundo.", "Podia entrar. Também podia ficar.", "O chão estava com sede."],
	"saw_clean": ["Ficou como era. Obrigado.", "Melhor. A gente já ia fazer isso."],
	"saw_water": ["Elas estavam com sede. A gente também acordou assim.", "Que bom. Ninguém lembra delas."],
	"saw_bandage": ["Você cuidou. A gente sentiu daqui.", "Passou. Passou aqui também."],
	"hear_music": ["Ah, essa.", "Deixa tocar até o fim.", "A gente conhece. Não sabe de onde."],
}

## Conversas entre dois, uma fala de cada vez. So ganham sentido em volta do que a cidade vive agora.
const TALKS := {
	"any": [
		["A gente dormiu bem.", "Dormiu. O sonho era seu ou meu?", "Tinha uma escada.", "Então era da gente."],
		["Hoje está igual, não está?", "Está. Eu gosto. A gente gosta.", "Você disse eu.", "Disse nada."],
		["Você também sentiu?", "Senti. No ombro.", "Foi longe daqui.", "Já passou."],
		["Ontem foi bom.", "Foi. O que a gente fez ontem?", "Nada.", "Isso. Foi ótimo."],
		["A gente ficou olhando a rua, só isso.", "Passou alguém?", "Você.", "Ah, é."],
		["Fechou a janela?", "Não. Entra só o ar.", "Então deixa."],
		["Sua mão está fria.", "Está? A sua também está, então.", "Está. Vamos andar."],
		["Quantos degraus tem a sua escada?", "Nove. Ontem contei dez.", "Conta de novo amanhã."],
		["Você está com cara de quem ia dizer alguma coisa.", "Ia. Esqueci.", "A gente lembra depois, juntos."],
		["Esse silêncio é bom.", "É.", "É."],
		["Emprestei o casaco para alguém.", "Para quem?", "Não perguntei. Fiquei com calor de repente, e estava bom.", "Fui eu. Obrigado.", "Fica. Eu estou usando."],
		["Você já tentou ficar com raiva?", "Tentei, terça.", "E aí?", "Três pessoas vieram se desculpar. Nenhuma tinha feito nada.", "E você?", "Me desculpei também."],
		["Posso te perguntar uma coisa?", "Já respondi.", "O que você respondeu?", "Que sim. Mas que dói um pouco.", "É. Eu achei isso também."],
		["Tinha um retrato aqui.", "De quem?", "Da família.", "Qual?", "A que estava no retrato.", "Coitada. Deve estar procurando a parede."],
		["Se eu fosse embora, você ia saber?", "Antes de você.", "E ia fazer o quê?", "A sua mala."],
		["Você está rindo de quê?", "Não sou eu.", "Está na sua boca.", "Deixa. Faz tempo que ninguém usava."],
		["Escrevi uma carta.", "O que dizia?", "Que está tudo bem.", "Para quem?", "Para mim. Chegou ontem. Fiquei tão aliviado."],
	],
	"praia": [
		["Você ouviu?", "O mar?", "Não. Entre uma onda e outra.", "Ah. Ouvi. Não responde.", "Não ia responder.", "Ia, sim. A minha boca abriu."],
		["Tem roupa dobrada ali.", "É minha?", "Você está vestido.", "Então é de outro dia."],
		["A água está fria.", "Você entrou?", "Não. Alguém entrou.", "Faz tempo?", "Ainda está frio."],
		["Quantas ondas hoje?", "Todas.", "E ontem?", "As mesmas."],
	],
	"parque": [
		["Está quase na hora.", "De quê?", "Do coreto.", "Não tem ninguém no coreto.", "Por isso. A gente senta e espera não ter."],
		["O balanço parou.", "Alguém chegou perto.", "Você?", "Eu estou aqui.", "Então quem?"],
		["Essa árvore cresceu.", "Não cresce faz anos.", "Então fui eu que encolhi.", "Fomos.", "Tudo bem. Cabe mais gente na sombra."],
		["Contei cinco patos.", "Eram cinco ontem.", "E você contou a água também?", "Contei. Uma."],
	],
	"bicho": [
		["Ele está olhando para lá de novo.", "Não tem nada lá.", "Ele sabe.", "Então por que olha?", "Para continuar não tendo."],
		["O gato dormiu na sua casa?", "Dormiu. Acordei com sede de leite.", "Eu também.", "Eu sei. Fui eu que bebi."],
		["Coçou a sua orelha agora?", "Coçou.", "Olha o cachorro.", "Ah. Bom, coça aí por mim."],
		["Os pombos foram embora juntos.", "Alguém pensou em ir.", "Um pombo?", "Não sei. Eu pensei em ir também."],
	],
	"chuva": [
		["Fechou a janela?", "A minha ou a sua?", "A que está molhando o meu pé.", "Já vou."],
		["Quando chove eu lembro de uma coisa.", "Do quê?", "Não sei. Mas sei que é bom ser lembrado.", "Então fica na chuva mais um pouco. Eu espero."],
	],
	"dia": [
		["Bom dia.", "Bom dia. Já comeu?", "Já. Você não precisa, então.", "Vou comer assim mesmo."],
		["A luz está limpa hoje.", "Todo dia ela está.", "Hoje a gente reparou."],
	],
	"tarde": [
		["O dia está indo.", "Devagar. Ele não tem pressa.", "A gente também não."],
		["Vai para casa?", "Para a sua ou para a minha?", "A que estiver mais perto."],
	],
	"noite": [
		["Não dormiu?", "Alguém não dormiu. Aí ninguém dorme.", "Quem será?", "Não pergunta. Vai passar."],
		["Tem luz naquela casa.", "Não mora ninguém lá.", "Eu sei. A gente sabe.", "Deixa acesa."],
	],
	"hunger": [
		["Está com fome?", "Estou. É a minha ou a sua?", "Vamos comer e ver em quem passa."],
		["Tem pão.", "Sempre tem pão.", "Então vamos."],
	],
	"horror": [
		["Você viu também?", "Vi pelos seus olhos.", "Desculpa.", "Não foi você quem olhou. Fui eu. Foi a gente."],
		["Não passa por ali.", "Já passei.", "Então a gente já passou.", "É. Não adianta mais."],
		["Ainda está lá?", "Está.", "Ninguém tirou?", "Ninguém consegue chegar perto. Dói na mão."],
		["Faltava uma parte.", "Eu contei as minhas.", "E então?", "Estão todas aqui. Mesmo assim falta."],
	],
	"fear": [
		["Você viu?", "Vi. Fala baixo.", "Está todo mundo com o peito rápido.", "Respira comigo. Um. Dois."],
		["Fica perto.", "Estou perto.", "Mais."],
	],
	"grief": [
		["Está sobrando uma cadeira.", "Não senta nela.", "Ninguém ia sentar."],
		["Você dormiu?", "Dormi pela metade.", "É. Falta metade mesmo."],
		["A gente era mais.", "Era.", "Não conta de novo."],
	],
	"gossip": [
		["Alguém %s.", "Onde?", "Aqui perto. A gente viu.", "Depois a gente pergunta por quê."],
		["Você soube? Alguém %s.", "A gente sentiu alguma coisa, sim.", "Era isso."],
	],
}

const DOING := {"seat": "sentado, quieto", "cook": "fazendo comida", "drink": "bebendo água", "sweep": "varrendo", "wash": "limpando o vidro", "look": "olhando a rua"}
const MASCULINE := ["guarda-chuva"]
const FEMININE := ["colher", "tv", "praia"]


## Uma frase da situacao, que nao tenha sido dita ha pouco por ninguem.
static func fresh(rng: RandomNumberGenerator, lines: Array) -> String:
	return _fresh(rng, lines)


static func pick(rng: RandomNumberGenerator, key: String, with := "") -> String:
	return _fresh(rng, LINES[key], with)


static func _fresh(rng: RandomNumberGenerator, lines: Array, with := "") -> String:
	var left := lines.filter(func(l: String) -> bool: return not _recent.has(l))
	if left.is_empty():
		left = lines
	var line: String = left[rng.randi() % left.size()]
	_recent.append(line)
	if _recent.size() > MEMORY:
		_recent.pop_front()
	return line % with if line.contains("%s") else line


## Uma conversa inteira entre dois. `moods`: do mais urgente ao mais comum.
static func exchange(rng: RandomNumberGenerator, moods: Array[String], gossip := "") -> Array[String]:
	var pool: Array = []
	for m in moods:
		if m == "gossip" and gossip == "":
			continue
		pool = TALKS[m]
		if m in ["horror", "fear", "grief", "gossip"] or rng.randf() < 0.45:
			break
	var left := pool.filter(func(t: Array) -> bool: return not _recent.has(t[0]))
	if left.is_empty():
		left = TALKS.any
	var t: Array = left[rng.randi() % left.size()]
	_recent.append(t[0])
	var out: Array[String] = []
	for l: String in t:
		out.append(l % gossip if l.contains("%s") else l)
	return out


## Quem fala concorda consigo: "obrigado" ou "obrigada". O que concorda com "a gente" nao muda.
static func fit(line: String, woman: bool) -> String:
	for w: String in ["Obrigad", "obrigad", "Cansad"]:
		line = line.replace(w + ("o." if woman else "a."), w + ("a." if woman else "o."))
	return line


## "faca" -> "a faca". O que ja vem com artigo fica como esta.
static func the(what: String) -> String:
	var first := what.split(" ")[0]
	if first in ["o", "a", "os", "as", "alguém"]:
		return what
	if first in FEMININE or (not first in MASCULINE and (first.ends_with("a") or first.ends_with("ã"))):
		return "a " + what
	return "o " + what


## O fato em palavras: "feriu com faca" + "morador_03" -> "feriu alguém com a faca".
static func act(f: Dictionary) -> String:
	var what: String = f.what
	if what.begins_with("morador"):
		what = (Events.world as City).known_name(what) if Events.world is City else ""
		if what == "":
			what = "alguém"
	elif not what in ["todos", "um carro", "um táxi"]:
		what = the(what)
	var did: String = f.did
	if did.contains(" com "):
		var p := did.split(" com ")
		return "%s %s com %s" % [p[0], what, the(p[1])]
	if did in ["fez carinho no", "deu comida ao"]:
		return "%s %s" % [did.replace(" ao", " à") if f.what == "gaivota" else did, f.what]
	if did == "deu corda em":
		return "deu corda na " + (f.what as String)
	return "%s %s" % [did, what]
