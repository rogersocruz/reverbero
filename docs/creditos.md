# Créditos

Tudo abaixo é de uso livre, inclusive comercial. Só a edição do Mutopia pede crédito; o resto fica registrado por respeito e para conferência.

## Animações
[CMU Graphics Lab Motion Capture Database](http://mocap.cs.cmu.edu), uso livre (não pode ser revendida como banco de movimentos). Conversão BVH de Bruce Hahne, [espelho no GitHub](https://github.com/una-dinosauria/cmu-mocap). Convertidas por `tools/make_animations.py`.

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

| No jogo | Captura |
|---|---|
| walk, walk_a, walk_b, walk_c, walk_d, walk_e, walk_old | 07_01, 136_20, 104_02, 82_08, 35_01, 142_13, 142_07 |
| jump_air, jump_land | 16_02 |
| run, run_b, run_c, run_scared | 09_09, 35_20, 16_36, 127_03 |
| limp, stagger | 77_20, 22_12 |
| crouch, crouch_walk | 136_09 (quadril abaixado por código) |
| idle_a, idle_b, idle_c | 82_08, 18_08, 40_11 |
| talk | 18_08 |
| sit_down, sit, stand_up | 143_18, 14_31, 143_18 |
| fall, trip | 90_18, 140_01 (ao contrário) |
| die_front, die_side | 140_01 (ao contrário), 113_08 |
| get_up_back, get_up_front | 140_08, 140_01 |
| scared, kneel, kneeling, rise | 79_73, 26_09 |
| drink, cook, sweep, wash, wave | 13_09, 79_12, 13_23, 13_20, 13_26 |
| eat, stretch, shrug, cry | 80_24, 143_30, 141_21, 80_45 |
| talk_c, talk_d, idle_d, idle_hips, walk_sad | 19_08, 19_08, 139_02, 137_28, 82_10 |

[Universal Animation Library](https://opengameart.org/content/universal-animation-library) e [Universal Animation Library 2](https://opengameart.org/content/universal-animation-library-2), de Quaternius, licença CC0.

| No jogo | Animação |
|---|---|
| talk_b, hit_chest, hit_head, die_back | Idle_Talking_Loop, Hit_Chest, Hit_Head, Death01 |
| arms_folded | Idle_FoldArms_Loop (biblioteca 2) |

## Moradores
Corpos, roupas, cabelos, olhos e peles: [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html), licença CC0. Expressões do rosto: pacote faceunits01, de Mika Suominen, licença CC0. Montados no Blender com a extensão [MPFB](https://extensions.blender.org/add-ons/mpfb/) (GPL, só a ferramenta; não vai no jogo). As vozes são geradas por `tools/make_voices.py`.

## Música
J. S. Bach, domínio público: Ária das Variações Goldberg (BWV 988), a partir da edição do [Mutopia](https://www.mutopiaproject.org/ftp/BachJS/BWV988/bwv-988-aria/) (CC BY-SA 3.0); Cânone Caranguejo (BWV 1079), transcrição de [Nate Eldredge](https://github.com/captbaritone/crab_canon). A caixa de música toca o começo do Prelúdio em dó maior (BWV 846), sintetizado por `tools/make_sfx.py`. O resto é original.

## Sons do corpo
Freesound, licença CC0 (domínio público), versão de prévia em MP3. Recortados por `tools/make_body_sounds.py`.

| No jogo | Gravação | Autor |
|---|---|---|
| inhale, exhale | [Deep Inhales and Exhales](https://freesound.org/s/471080/) | Sheyvan |
| pant_in, pant_out | [Heavy Breathing](https://freesound.org/s/514224/) | skyfarmer |
| gasp_in, gasp_out | [Human Breathing Exhausted Panicked](https://freesound.org/s/831389/) | Sheyvan |
| heart | [SLOW HEARTBEAT](https://freesound.org/s/249716/) (os dois sons aproximados) | daandraait |
| swallow_0, 1, 2 | [gulp (male)](https://freesound.org/s/189566/), [heavy_swallow](https://freesound.org/s/368711/), [Nervous Male Gulp](https://freesound.org/s/150442/) | brookmorgan, Mikes-MultiMedia, SpliceSound |
| step | [Footsteps on concrete](https://freesound.org/s/459964/) | florianreichelt |
| run_step | [Running on concrete](https://freesound.org/s/418545/) | 14FPanskaBubik_Lukas |

## Chuva, água e quebras
Chuva, trovão, água, vidro, madeira e coisas moles: sintetizados por `tools/make_weather_sfx.py`.

## Sons das coisas
OpenGameArt, licença CC0 (domínio público). Recortados e somados por `tools/make_sfx.py` em `assets/audio/things/` (vento, câmera, sino, apito, giz, atadura e caixa de música são gerados pelo próprio script).

| Pacote | Autor |
|---|---|
| [50 RPG sound effects](https://opengameart.org/content/50-rpg-sound-effects) | Kenney |
| [100 CC0 SFX #2](https://opengameart.org/content/100-cc0-sfx-2) | rubberduck |
| [80 CC0 RPG SFX](https://opengameart.org/content/80-cc0-rpg-sfx) | rubberduck |
| [40 CC0 water / splash / slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) | rubberduck |

Chuva, trovão, água, ondas, bichos (latido, miado, ronrom, pombo, gaivota, pato), vidro, madeira, isqueiro e fogo são sintetizados por `tools/make_weather_sfx.py`, sem gravação de terceiros.
