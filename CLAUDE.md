# Revérbero
Jogo em primeira pessoa, Godot 4.4+ (renderer Compatibility). Ambientação em construção; história e objetivos ainda não definidos.

## O mundo
- Regra única: **todos podem sentir o que você sente.** A dor não sai de ninguém, só se espalha.
- Utopia limpa, inteira e vazia demais. Nada sujo, nada em ruína. **Um** erro por cena, nunca dois.
- Ninguém explica as regras. As pessoas dizem "a gente"; quem diz "eu" ainda é alguém.
- Portas sem tranca, placas sem texto, quase nenhum espelho.

## Arte
- Modelos nível PS2, mundo em 480x270 com filtro (`shaders/ps2_filter.gdshader`).
- Paleta: #213530 #314a46 #3d5051 #485b5d #526265 #596b6f #68797d. Único quente: #d18f4a.
- **O âmbar e o rabisco do rosto nunca passam pela redução de cores.**

## Arquitetura
- `events.gd` (autoload): ESTÍMULOS (o que se percebe) e FATOS (quem, fez o quê, com o quê, onde, quando).
- `usable.gd`: objeto tem etiquetas (`cuts`, `portable`...). O verbo combina com a etiqueta, NUNCA com o item.
- `things.gd`: catálogo dos objetos novos (modelo, nome, etiquetas, valores). `uses.gd`: o que R faz, uma função por etiqueta, e o texto da ajuda. `tools/build_things.tscn` espalha tudo em `scenes/things.tscn`, que `world.tscn` só inclui. Conferir com `tools/preview_things.tscn`. Comida mordida: `Usable.bite()` + `shaders/bitten.gdshader`. `chalk.gd`: riscos; `music_box.gd`: som de `plays_music`.
- `key_hints.gd`: comandos sempre à vista no canto direito (H esconde), provisório, para testar.
- `citizen.gd`: vontades (fome, sede, companhia...) escolhem o que fazer entre os pontos `Spot*` do mundo; percepção e memória (`seen`, `trust`, `fear`) decidem a reação e as respostas. `hurt()` / `shoved()` recebem o golpe; `feel()`, a dor de outro. `city.gd`: rotas, portas, elenco, `share_pain()`, luto coletivo.
- `talk_panel.gd`: perguntas numeradas; `citizen.topics()` diz o que dá para perguntar e `ask()` responde pelo estado real da pessoa. Todas as frases ficam em `speech.gd`: `LINES` por situação e `TALKS`, conversas entre dois em que cada fala responde à anterior. Fala nova entra ali, na voz "a gente"; nada se repete enquanto está entre as últimas ditas.
- `wounds.gd` + `shaders/wound_*.gdshader`: corte na malha, na pose original (guardada em CUSTOM0 por `people_build.py`), com carne presa aos ossos. Carne em âmbar, sangue quase preto: a paleta não tem vermelho.
- `fixture.gd`: o que se usa sem carregar (porta, gaveta, geladeira, luz, torneira, rádio). Casas e calçada em `tools/houses.gd`; modelos em `tools/make_items.py`. Conferir com `tools/preview_city.tscn`.
- `sfx.gd` (sons no mundo) e `sound_mix.gd` (canais e volumes do menu, em `user://som.cfg`). `breath_bar.gd`: fôlego no canto.
- `body_rig.gd`: toca capturas reais (`assets/animations/human.tres`, gerado por `tools/make_animations.py`), soma gestos por código e soma um segundo clipe só do tronco para cima com `layer()` (falar sentado, acenar andando, comer), pisa no lugar ao girar com `step_around()` e fecha o quadro com `settle()`: cada junta tem uma meia-junta (`fore_l_h`) que gira metade, para a pele não amassar. Conferir com `tools/preview_joints.tscn`. `mirror.gd`: reflexo. `scribble.gd`: rabisco em resolução nativa.
- O jogador é uma malha só (`assets/models/player.glb`, por `tools/make_hands.py` + `tools/make_player.py`): ele se vê, faz sombra e aparece no espelho com o mesmo corpo.
- `hands.gd`: os braços do corpo sobem por IK (`BodyRig.reach`) até a pose; soltos, seguem a animação. Poses por nome; a pegada vem da etiqueta do objeto (`GRIPS`).
- `pouch.gd`: bolso ou mochila, em casas de 10 cm; o tamanho vem da malha (`Usable.extent()`), nunca do item. Guarda o próprio objeto, escondido. Etiquetas: `paper` empilha, `bag` veste e tem `pouch`, `takes_photos` fotografa. `player.gd`: `store()`, `equip()`, `wear()`, `set_down()`. `inventory_panel.gd` (I) só desenha e arrasta. Conferir com `tools/preview_inventory.tscn`.
- `photo.gd`: `Photo.shoot()` fotografa o que se vê; no espelho, o rosto sai riscado também na foto (`Scribble.eye`).
- `fog_drift.gd`: neblina do ambiente + farrapos em partículas em volta do jogador. Não entra em casa.
- `music.gd`: uma faixa por situação, todas sincronizadas; `situation()` decide os volumes. Mapa em `music_session/LEIAME.md`. `console.gd`: comandos de administrador.
- A trilha é gerada por `tools/make_music.py` (SoundCraft); sessões editáveis em `music_session/situacoes/`. Só Bach é citado nota por nota.
- Moradores: `assets/models/people/p00..p23`, em duas etapas: `tools/people_blender.py` (dentro do Blender, com a extensão MPFB) e `tools/people_build.py`; quem é quem em `tools/people_cast.py`. Três malhas (`body_mesh`, `head_mesh` com 14 expressões, `hair_mesh`), dedos, pés e olhos com osso. `make_people.py` é só biblioteca. Conferir com `tools/preview_faces.tscn`.
- `face.gd`: humor vira expressão, pisca, e a boca segue as sílabas de `murmur.gd` (vozes de `tools/make_voices.py`). A luz do rosto (camada 3, em `player.gd`) só alcança cabeça e cabelo.
- `hit_body.gd`: uma cápsula por osso, com o raio medido na malha; `hit()` diz a parte acertada. O golpe varre o arco (`player._in_arc`).
- Quedas: `citizen.bumped()` (esbarrão acima de `bump_speed`), estados DOWN e GET_UP; a colisão deita e levanta com o corpo.
- `assets_src/` e `references/` têm `.gdignore`: a Godot não vê o que está ali.
- Prédios: malhas em `assets/models/buildings/`, por `tools/build_world.gd` + `tools/massing.gd`.
- `surface.gd`: trama e veio nos móveis, pelo nome do material. Texturas de `tools/make_details.sh` (TextureCraft), só materiais limpos.
- Camadas de render: 1 mundo e corpo do jogador, 2 cabeça do jogador (só espelho e sombra), 3 rosto dos moradores (só recebe a luz do rosto).
- Camadas de colisão (`usable.gd`): `WORLD` 1; `LOOSE` 2, o que se carrega e quem está caído (a mira acha, os pés passam); `WALL` 16, só paredes. Morador anda por `citizen._step()`, que não atravessa `WALL`; caído, `_keep_out_of_walls()` tira o corpo da parede. Parede nova precisa da camada (`Town.tag_walls()`).
- Controles: clique é `player.primary()`; botão direito é o segundo uso, `Uses.second()` ("eye", "study", "throw"). `throw_arc.gd` desenha o caminho. O jeito de voar vem da etiqueta (`cuts` crava, `bounces` é pacífica) e do peso, `Usable.kilos()`.
- `town.gd`: cidade procedural depois do beco (x > 71), de 40 x 40 quadras (`CITY`), cercada pelo mar (`shore.gd`), quadras de 66 m montadas e desfeitas em volta de quem anda; `taken` e `people` guardam o que mudou. `city_kit.gd`: materiais e malhas da semente (`Events.run_seed`). Casas onde se entra: `scenes/homes/*.scn`, por `tools/build_homes.tscn`. Conferir com `tools/preview_town.tscn`.
- `landmarks.gd`: locais e estátuas, um de cada por região de 5 x 5 quadras, sorteados pela semente; os altos (`tall`) usam `giant.gdshader`, com névoa própria. `map_panel.gd` (M, N) desenha a partir de `town.kind_of()` e `marks`, sem montar quadra.
- `weather.gd` (`city.sky`): `rain`, `wet`, `falls_on()`, `grip()`; os shaders leem os globais `rain` e `wet`. `water.gd`: água com corpo (`Water.at()`, `depth()`). `fluid.gd`: manchas de tudo o que vaza. Sons por `tools/make_weather_sfx.py`.
- `matter.gd`: de que cada coisa é feita e a que velocidade quebra, amassa ou boia; modelo novo entra em `MADE`. `land()` = o que foi jogado bateu, `strike()` = algo levou um golpe, `shatter()`, `dent()`. `debris.gd`: pedaços soltos, com limite.
- `fire.gd`: `Fire.spark(ponto, alcance, calor)` acende o que queimar ali; brasa (calor < 1) so acende liquido. O que queima vem de `LIQUIDS` e do material (`SOLIDS`), nunca do item. `citizen.catch_fire()`. Etiquetas: `fuel` derrama, `lights` faz chama, `chops` corta fundo e racha.
- Janela de prédio: `Matter._break_window()`, buraco ou vidraça inteira (`_open_pane`); a face é achada na malha, pelo material `pane*`.
- `vitals.gd` (vida do jogador), `life_bar.gd`, `ending.gd` (recomeço), `habit.gd` (dependência: `smokes`, `snorts`, `alcohol`), `cigarette.gd` (o ritual e `flick()`), `smoke.gd` (baforada), `haze.gd` (fumaça presa no cômodo).
- `dread.gd`: cenas que horrorizam quem vê. `tidy.gd`: moradores limpam o sangue e corpos fora de vista viram roupa dobrada. `Dread.on` e `Tidy.on` desligam nos testes.
- `grasp.gd`: encaixa a mão na malha do objeto. Conferir com `tools/preview_grips.tscn`.
- `severing.gd`: solta uma parte do corpo da malha depois de `citizen.sever_after` cortes no mesmo osso. `car_damage.gd`: lata, vidros, óleo, fumaça, pneus.
- Desvio: `citizen._around()` contorna o que é sólido, e `_step()` barra também em `WORLD`, menos ao chegar num lugar de sentar ou usar.
- `car.gd`: parado, no trânsito ou com o jogador; táxi é o mesmo carro (`town.hail()`, `destinations()`, `ride()`).
- `persona.gd`: nome e jeito de cada morador, de um número só (o jeito nunca aparece escrito para o jogador); `citizen.known` vai de 0 (desconhecido) a 2. `gazette.gd` escreve o jornal, `news_panel.gd` mostra.
- `places.gd`: catálogo de lugares. Fora da cidade, cada um é `scenes/places/*.scn` (`place.gd`), gerado por `tools/build_places.gd` + `tools/place_kit.gd`; `city.go(id)` entra e sai. Rodar de novo sobrescreve edições manuais. Miniaturas: `tools/preview_places.tscn`.
- `game_menu.gd`: menu (Tab) com Lugares, Ajustes e Som. `daylight.gd`: dia, tarde e noite.
- `animal.gd`: cachorro, gato, pombo, gaivota, pato. `Animal.put(onde, tipo, área, semente, bando)`; quem mora em cada quadra: `town._fauna()`. Bicho não morre; a dor dele se espalha. Modelos por `tools/make_animals.py`. `Animal.yours`: o cachorro que resolveu ir junto (`_join()`, `_keep_up()`), fora da quadra onde nasceu. `Animal.on` desliga nos testes.
- Praia: `shore.gd` (`beach()`, `sand()`, `ground()` = altura da areia ou INF), na costa sul, lugar pela semente. Parque: `town._park()`, com `swings.gd`. Os dois ficam na cidade (`Places.in_town()`), não em `scenes/places`.
- `dialogue.gd`: conversas que se aprofundam (`NODES`: `ask`, `say`, `next`, `trust`, `back`), respostas por jeito (`PERSONAL`, `OPINIONS`) e o que o jogador contou (`you`), que se espalha. `citizen._converse()` conduz; `{lacunas}` em `citizen._names()`.
- Corpo fora dos objetos: `city.blockers()` diz o que ocupa um lugar, `free_near()` acha o livre mais perto, `citizen._unstick()` tira quem ficou preso.
- `scenes/world.tscn` é gerada por `tools/build_world.tscn`. Rodar de novo sobrescreve edições manuais.

## Regras de trabalho
- GDScript tipado, nomes em inglês, comentários em português, valores ajustáveis em `@export`.
- Arquivos em minúsculas, snake_case, sem acento (o Linux diferencia maiúsculas). Só caminhos `res://`.
- Não inventar conteúdo narrativo. Commits pequenos.
- Antes de entregar: `godot --path . -- --smoke --seed=7` e nenhuma linha FALHA. Só o inventário: `--smoke --inventario`; só os itens e as conversas: `--smoke --itens`; paredes, quedas e armas: `--smoke --corpos`; quadras, carros e táxi: `--smoke --cidade`; quebras, água, chuva, mapa e mutilação: `--smoke --destruicao`; vida, vícios e cigarro: `--smoke --vital`; limpeza: `--smoke --limpeza`; machado, vidraça e fogo: `--smoke --fogo`; praia, parque, bichos, conversas e corpos fora dos móveis: `--smoke --natureza`.
