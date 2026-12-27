# Revérbero
Abra a Godot 4.4 ou mais nova, importe `project.godot` e aperte F5.

| Tecla | Ação |
|---|---|
| WASD / mouse | andar / olhar |
| Shift | correr (gasta o fôlego; esbarrar em alguém derruba a pessoa) |
| Ctrl ou C | agachar |
| E | usar, pegar, abrir, sentar, conversar, entrar no carro (na TV, troca o canal) |
| 1 a 9 | escolher a pergunta numa conversa (E ou Q encerra) |
| Clique | usar o que está na mão: comer, beber, ler, atirar, atacar; de mãos vazias, empurrar |
| Botão direito | mirar, ou o segundo uso do objeto (veja "Mirar e jogar") |
| R | usar o que está na mão; com o revólver, recarregar |
| Q | largar; de mãos vazias e fumando, joga o cigarro longe, ainda aceso |
| X (segure) | com o revólver, vira a arma contra si; só o clique dispara, e o jogo recomeça |
| Z | tragar o cigarro aceso |
| B | guardar o que está na mão (a mochila, vestir) |
| I | inventário |
| Espaço | pular (gasta um pouco de fôlego); na água, subir e sair pela beira |
| F | prender a respiração (gasta o fôlego) |
| M / N | abrir o mapa / mostrar ou esconder o mapa pequeno |
| Tab ou Esc | menu: lugares e ajustes |
| H | mostrar / esconder a lista de comandos, no canto direito |
| T / G | subir / descer a tensão (teste) |
| F1 / F3 / F11 | filtro / painel de teste / tela cheia |
| tecla à esquerda do 1, ou F2 | console de administrador |

## Inventário
Cabe pouco: dois bolsos (1 × 2 casas) e, se você vestir a mochila, mais 4 × 5. Cada casa tem 10 cm, e cada objeto ocupa o tamanho que tem. Vassoura e guarda-chuva só na mão. O mundo não para enquanto você procura.

No painel: arraste para mover, **R** gira, clique direito leva à mão (ou guarda), arrastar para fora larga. Pegar outra coisa com a mão ocupada guarda a primeira, se couber; senão, ela vai ao chão. A mochila fica ao pé da sua cama; largada, continua com o que tem dentro.

A câmera está em cima da cama. Com o botão direito você olha pelo visor e pode virar à vontade; o clique fotografa, e a foto vai para onde couber; sem espaço, cai no chão. Fotos são papel: até 12 ocupam uma casa só, e a roda do mouse folheia a pilha. Com uma foto na mão, **R** ou o botão direito ergue para olhar.

## Itens
A lista de comandos, à direita, diz o que o clique, o botão direito e **R** fazem com o que está na mão.

| Classe | O que tem | Clique ou R |
|---|---|---|
| de comer | maçã, pera, laranja, banana, cenoura, uvas, queijo, bolo, biscoito, ovo, sanduíche, pão, pãozinho | uma mordida por vez; dá sustento, e com ele o fôlego dura e volta mais |
| de beber | leite, suco, garrafa térmica, xícara, garrafa, tigela | um gole; vazios, enchem em qualquer torneira |
| de ver | binóculo | olha longe; R de novo abaixa |
| de chamar | sino, apito | quem ouve olha, e os curiosos vêm |
| de ouvir | caixa de música | dá corda; toca na mão, no chão ou dentro da mochila, e acalma quem está perto |
| de cuidar | atadura (3 usos) | enfaixa alguém ferido na mira |
| de riscar / limpar | giz / esponja, sabonete, pano, toalha, vassoura | segure R e mova a mira para desenhar / apaga o giz |
| de regar | regador (3 regadas) | molha canteiros e árvores |
| de luz | vela, lanterna | acende e apaga |
| de ler | jornal, livro | abre a página |
| de fogo | isqueiro; galão de gasolina, garrafa de álcool | acende (apontado para algo que queima, põe fogo) / derrama |
| de vício | maço de cigarros (precisa de isqueiro), pó, cachaça, cerveja | faz efeito, cria dependência, e a falta cobra |
| de cortar | faca, cacos, machado (corta mais fundo, solta um braço em menos golpes, racha madeira e abre a vidraça inteira) | golpeia |
| arma de fogo | revólver (6 tiros), caixa de cartuchos (24) | o clique atira, R recarrega |

Há um pouco de tudo na sua casa (cozinha, cama e pia do banheiro), na banca da rua e nas outras casas. Comida também se oferece: segure, converse e escolha "Quer? É para você.". O fio verde embaixo do fôlego é o sustento.

## Mirar e jogar
Segure o botão direito. A câmera vai ao olho, o revólver à mira, o binóculo aproxima, foto e jornal se erguem. De mãos vazias, você acena. O resto mostra o caminho que vai fazer no ar, e o clique joga:

- **bola**: vai em arco, quica e não machuca; quem confia em você apanha e devolve.
- **faca**: vai reta e girando, crava em gente e em parede, e dá para pegar de volta.
- **coisa leve ou macia**: só encosta. **Coisa dura**: machuca.
- **coisa frágil**: quebra (veja "Destruição").

Andando, você chuta o que é leve, empurra devagar o que é pesado e passa por cima do que é baixo, inclusive de quem está caído.

## Cidade
No fim do beco, a rua continua. A cidade tem 40 × 40 quadras e acaba no mar. As quadras nascem conforme você anda (quase tudo prédio, algumas casas e feiras) e somem quando ficam longe; voltando, estão iguais. Tudo sai da semente: troque em Tab > Ajustes > Cidade, ou com `semente 42` no console.

**Locais**: biblioteca, auditório, estacionamento, estação, piscina, banhos, lago, canal, parque, caixa-d'água, relógio e uma estátua enorme em cada região de 5 × 5 quadras. A semente sorteia onde fica cada um. Os mais altos se veem de longe, na névoa.

**Mapa**: o pequeno fica embaixo, à direita. Aberto (M), arraste para mover, use a roda para aproximar e clique num local para marcá-lo; a marca âmbar aparece também no pequeno.

**Tempo**: seco, garoa, chuva e temporal se alternam sozinhos; escolha em Tab > Ajustes > Tempo. A chuva junta poças, apaga giz e vela, lava manchas e faz o carro escorregar. Na piscina, no lago, no canal, nos banhos e no mar, o que é leve boia, o que é pesado afunda e você nada.

**Carros**: E entra e sai; W e S aceleram e freiam, A e D viram, Espaço freia, o clique buzina. O estacionado é de quem entrar; com motorista, ele passa para o lado e vai junto. **Táxi** (letreiro âmbar): E abre os destinos. O apito chama o mais próximo.

**Pessoas**: cada uma tem nome e jeito próprios, e é um desconhecido até vocês se apresentarem ou conversarem um pouco.

**Jornal**: em casa, nos bancos e nas bancas. Sai uma edição nova a cada 4 minutos, com notícias da cidade e do que aconteceu de verdade, inclusive por sua causa.

**Praia e parque**: a praia fica na costa sul, num trecho que muda com a semente: areia, trapiche, torre, guarda-sóis de concreto, mar para nadar. O parque tem lago com patos, parquinho, coreto, mesas e cerca viva. Os dois estão no menu (Tab), no táxi e no mapa.

**Bichos**: cachorros, gatos, pombos, gaivotas e patos. E faz carinho, ou dá a comida que está na mão. O cachorro que confia em você busca a bola e, com carinho ou comida bastante, passa a ir junto pela cidade; se ficar para trás, acha o caminho. O bando inteiro voa quando um se assusta. O que você faz a um bicho, todos sentem.

**Conversas**: "Queria conversar um pouco" abre os assuntos; cada um leva a outros, e alguns só com confiança. Às vezes é a pessoa que pergunta. O que você responder, outros vão saber.

## Destruição
O material decide. Vidro, louça e giz quebram fácil; fruta estoura; madeira, plástico, cera e pão aguentam mais; metal amassa; borracha, pano e papel não quebram. O líquido de dentro vaza, e de vidro e louça sobra um caco que corta. Janelas, móveis e coisas da rua também cedem a golpes, tiros e batidas. Na janela dos prédios, um golpe fraco abre um buraco; o segundo, ou um do machado, leva a vidraça inteira.

**Fogo**: gasolina, álcool, cachaça e óleo queimam; papel, pano, madeira e cera também. Acendem com o isqueiro, com uma vela jogada ou, no caso dos líquidos, com a bituca acesa e com um tiro. O fogo corre pela poça, passa para o que está perto, pega em gente e em você, e vira fuligem. Chuva e água apagam.

**Vida**: a barra fica acima do fôlego. O que fere você, os outros sentem; o que fere os outros também cobra de você.

**Carros** amassam onde bateram, perdem vidros, vazam óleo e, muito batidos, gasolina, soltam fumaça, murcham pneus e, no fim, param.

**Corpos** sangram, pingam por onde andam e deixam poças. Cortar muitas vezes o mesmo braço, perna ou pescoço solta aquela parte. Sem uma perna, a pessoa não levanta mais; a atadura estanca o sangue. Pancada forte entorta o membro.

Pano, esponja e vassoura limpam manchas.

## Menu
**Lugares**: clique numa miniatura para viajar. **Ajustes**: hora do dia (dia, tarde, noite), névoa, velocidade do mundo, voar, atravessar paredes, velocidade e pulo do personagem, música (automática ou escolhida), filtro, rabisco e sensibilidade do mouse. "Tudo normal" desfaz. **Som**: um volume para cada coisa (geral, música, respiração, batimentos, seus passos, moradores, rua e vento, objetos e portas); ficam guardados.

A hora do dia vale para a cidade e os exteriores; em interiores, só muda o sol que entra por claraboias.

## Console
Digite `ajuda` para ver tudo. Os principais:

| Comando | O que faz |
|---|---|
| `voar` | liga/desliga o voo: espaço sobe, C desce, Shift acelera |
| `atravessar` | voa atravessando paredes |
| `velocidade 3` | multiplica a velocidade (1 = normal) |
| `ir praca` / `ir garagem` / `ir 1.5 0 8` | viaja (`lugares` lista os nomes) |
| `hora noite` | dia, tarde ou noite |
| `pegar pera`, `pegar caixa de música` | põe o item na mão (sem nome, lista todos) |
| `semente 42` / `esquina 2 1` / `jornal` | gera outra cidade / vai a uma esquina / abre o jornal |
| `chuva temporal` / `local estatua` | muda o tempo (seco, garoa, chuva, temporal) / vai ao local mais próximo |
| `tempo 2` / `congelar` | velocidade do mundo / para os moradores |
| `tensao 0.8` / `folego` | tensão / fôlego infinito |
| `nevoa 0.5` | espessura da névoa: 0 desliga, 1 normal, até 3 |
| `luto` / `musica 0.5` | ouve a trilha de luto / volume da trilha |
| `imortal` / `vida 0.5` / `vicio nome 0.5` | não morre / muda a vida / muda uma dependência |
| `normal` | desfaz tudo |

Repetir uma run: `godot --path . -- --seed=42`
A trilha muda conforme o lugar e a situação: veja `music_session/LEIAME.md`.
Sons do corpo e animações são gravações reais de uso livre: veja `docs/creditos.md`. Para trocar os sons, substitua os .wav de `assets/audio/body/`, com os mesmos nomes.
