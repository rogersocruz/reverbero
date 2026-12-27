#!/usr/bin/env python3
"""Moveis e objetos das casas e da rua -> assets/models/*.glb. O jogo NAO precisa deste script. Uso: python3 tools/make_items.py [so_estes nomes...]
Usa as pecas de tools/make_assets.py (caixa arredondada, cilindro, tubo, oclusao por vertice), sem refazer os modelos de la."""
import os, sys
ONLY = sys.argv[1:]
HERE = os.path.dirname(os.path.abspath(__file__)); src = open(os.path.join(HERE, "make_assets.py")).read()
part = lambda a, b: src[src.index(a):src.index(b)]
__file__ = os.path.join(HERE, "make_assets.py"); sys.argv = ["x"]
exec(src[:src.index("# ---------- pessoas")]); exec(part("def ss(a,b,x)", "def pessoa")); exec(part("# ---------- objetos", "# banco: arco"))
COR.update({"papel": ("aeb8b5", .95), "fruta": ("7f9a88", .5), "pao": ("958a78", .9), "folha": ("4c6a5c", .9), "terra": ("3d4a48", .95), "vidro": ("9fb3b4", .15), "lona": ("5f7478", .95),
    "pera": ("8b9a78", .5), "banana": ("aca98a", .6), "citrico": ("a59a7c", .6), "raiz": ("a08c78", .7), "uva": ("4d5966", .35), "queijo": ("b5b094", .6), "massa": ("9a9080", .9), "creme": ("c2c4bb", .6), "leite": ("c6cbc6", .3), "cera": ("bcbfb4", .6), "lata": ("8d9a98", .35), "farol": ("c9cdc4", .2), "vidro_carro": ("8fa6a8", .1)})


_simples = simples
def simples(name, *a):
    if not ONLY or name in ONLY: _simples(name, *a)


def lathe(P, n=16, x=0, y=0, z=0):
    """Perfil (raio, altura) girado em volta do eixo."""
    a = np.arange(n) * 2 * np.pi / n; V = np.vstack([np.c_[np.cos(a) * r, np.full(n, h), np.sin(a) * r] for r, h in P]); k = len(P)
    F = [[i * n + j, (i + 1) * n + j, i * n + (j + 1) % n] for i in range(k - 1) for j in range(n)] + [[i * n + (j + 1) % n, (i + 1) * n + j, (i + 1) * n + (j + 1) % n] for i in range(k - 1) for j in range(n)]
    m = trimesh.Trimesh(V + [x, y, z], F, process=False); m.merge_vertices(); m.update_faces(m.nondegenerate_faces())
    if m.volume < 0: m.invert()
    return m


def ball(r, x=0, y=0, z=0, s=(1, 1, 1), n=2):
    m = trimesh.creation.icosphere(n, r); m.apply_scale(s); m.apply_translation([x, y, z]); return m


def move(m, x=0, y=0, z=0, yaw=0, pitch=0):
    m = m.copy(); m.apply_transform(trimesh.transformations.euler_matrix(pitch, yaw, 0)); m.apply_translation([x, y, z]); return m


# ---------- cabem na mao: base em y = 0, eixo comprido em x (a mao segura perto da origem)
simples("plate", [("osso", lathe([(0, .004), (.07, .004), (.10, .018), (.105, .018), (.072, 0), (0, 0)], 20))])
simples("bowl", [("osso", lathe([(0, .008), (.035, .01), (.07, .055), (.075, .055), (.04, 0), (0, 0)], 18)), ("tela", cil(.058, .002, y=.042, n=18))])
simples("bottle", [("vidro", lathe([(0, .0), (.034, 0), (.036, .01), (.036, .15), (.014, .19), (.014, .235), (0, .235)], 14)), ("tela", cil(.0145, .02, y=.225, n=12))])
simples("apple", [("fruta", lathe([(0, .008), (.018, 0), (.036, .022), (.038, .042), (.026, .066), (.008, .062), (0, .055)], 14)), ("madeira", cil(.003, .02, y=.058, n=5))])
simples("bread", [("pao", L([ball(.05, x=a, y=.04, s=(1.05, .8, 1.0)) for a in (-.075, -.025, .025, .075)]))])
simples("book", [("tecido", L([cx(.15, .006, .21, y=0, r=.002), cx(.15, .006, .21, y=.028, r=.002), cx(.006, .034, .21, x=-.073, r=.002)])), ("papel", cx(.142, .023, .2, x=.002, y=.005, r=.002))])
simples("radio", [("osso", cx(.24, .15, .09, r=.025, n=3)), ("tela", L([cx(.1, .09, .004, x=-.05, y=.03, z=.046, r=.001)])), ("aco", L([move(cil(.018, .015, n=14), x=.055, y=.05, z=.045, pitch=np.pi / 2), move(cil(.018, .015, n=14), x=.055, y=.1, z=.045, pitch=np.pi / 2), cil(.003, .16, x=.1, y=.14, z=-.02, n=6)]))])
simples("lantern", [("aco", L([cil(.04, .02, n=14), cil(.042, .025, y=.13, n=14), tubo([(-.03, .15, 0), (-.03, .2, 0), (0, .22, 0), (.03, .2, 0), (.03, .15, 0)], .004, 6)])), ("osso", cil(.033, .11, y=.02, n=14))])
simples("broom", [("madeira", move(cil(.013, 1.3, n=8), y=0)), ("tecido", L([cx(.3, .05, .05, y=-.05, r=.015), cx(.32, .12, .045, y=-.17, r=.01)]))])
simples("umbrella", [("lona", lathe([(.004, -.42), (.02, -.36), (.032, .1), (.012, .16), (0, .16)], 9)), ("madeira", tubo([(0, .1, 0), (0, .3, 0), (.0, .36, 0), (.02, .4, 0), (.05, .4, 0), (.06, .37, 0)], .009, 7))])
simples("watering_can", [("aco", L([lathe([(0, 0), (.075, 0), (.07, .16), (.062, .16), (.066, .01), (0, .01)], 16), tubo([(.06, .04, 0), (.14, .12, 0), (.19, .19, 0)], [.014, .011, .009], 8), tubo([(-.066, .14, 0), (-.12, .15, 0), (-.13, .08, 0), (-.072, .03, 0)], .007, 6), lathe([(.009, 0), (.026, .02), (0, .024)], 10, .195, .185)])), ("tela", cil(.062, .002, y=.13, n=16))])
simples("scissors", [("aco", L([move(cx(.15, .004, .016, x=.05, r=.001), yaw=.12), move(cx(.15, .004, .016, x=.05, y=.004, r=.001), yaw=-.12)])), ("osso", L([tubo([(-.03 - .025 * np.cos(a), .004, q * .022 + .02 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 11)], .005, 6) for q in (-1, 1)]))])
simples("spoon", [("aco", L([cx(.13, .004, .008, x=-.01, r=.002), ball(.018, x=.07, y=.003, s=(1.4, .25, 1))]))])
simples("ball", [("lona", ball(.11, y=.11)), ("osso", lathe([(.1095, -.012), (.1118, 0), (.1095, .012)], 24, y=.11))])
simples("pillow", [("lencol", cx(.5, .13, .32, r=.06, n=3))])
simples("folded_cloth", [("lencol", L([cx(.26, .018, .2, y=.019 * i, x=.004 * (i % 2), r=.008) for i in range(4)]))])
simples("wood_box", [("madeira", L([cx(.3, .015, .22, r=.004)] + [cx(.3, .14, .012, z=q * .104, r=.003) for q in (-1, 1)] + [cx(.012, .14, .22, x=q * .144, r=.003) for q in (-1, 1)]))])
simples("pan", [("aco", L([lathe([(0, .004), (.10, .004), (.115, .05), (.12, .05), (.105, 0), (0, 0)], 20), cx(.2, .014, .022, x=-.21, y=.035, r=.006)]))])

# ---------- moveis: frente em +z
simples("dining_table", [("madeira", L([cx(1.5, .04, .85, y=.71, r=.015), cx(1.36, .08, .03, y=.63, z=.34, r=.01), cx(1.36, .08, .03, y=.63, z=-.34, r=.01)] + [cx(.06, .71, .06, x=a, z=d, r=.012) for a in (-.66, .66) for d in (-.34, .34)]))])
simples("bookshelf", [("madeira", L([cx(.03, 2.0, .32, x=a, r=.005) for a in (-.6, .6)] + [cx(1.2, .025, .31, y=h, r=.004) for h in (.05, .44, .83, 1.22, 1.61, 1.96)] + [cx(1.2, 1.95, .012, y=.03, z=-.15, r=.002)]))])
simples("shelf_unit", [("osso", L([cx(.04, 1.5, .5, x=a, r=.01) for a in (-.8, .8)] + [cx(1.6, .03, .5, y=h, r=.008) for h in (.12, .55, .98, 1.41)]))])
simples("counter", [("osso", cx(1.6, .88, .6, r=.02)), ("madeira", cx(1.66, .04, .66, y=.88, r=.01))])
simples("workbench", [("madeira", L([cx(1.7, .07, .7, y=.82, r=.01), cx(1.5, .04, .55, y=.22, r=.01)] + [cx(.09, .82, .09, x=a, z=d, r=.01) for a in (-.75, .75) for d in (-.27, .27)])), ("aco", cx(.18, .09, .14, x=.6, y=.89, z=.22, r=.015))])
simples("fridge_body", [("osso", L([cx(.05, 1.65, .6, x=q * .305, r=.02) for q in (-1, 1)] + [cx(.6, .06, .6, y=h, r=.02) for h in (0, 1.59)] + [cx(.6, 1.6, .04, y=.03, z=-.28, r=.01)])), ("vidro", L([cx(.56, .012, .48, y=h, z=-.02, r=.003) for h in (.45, .85, 1.22)]))])
simples("fridge_door", [("osso", cx(.66, 1.63, .06, x=.33, y=.01, z=.03, r=.02)), ("aco", cx(.02, .4, .03, x=.6, y=.75, z=.075, r=.008))])
simples("door_leaf", [("osso", L([cx(.88, 2.06, .045, x=.44, r=.006), cx(.7, .8, .012, x=.44, y=.15, z=.025, r=.004), cx(.7, .85, .012, x=.44, y=1.08, z=.025, r=.004), cx(.7, .8, .012, x=.44, y=.15, z=-.025, r=.004), cx(.7, .85, .012, x=.44, y=1.08, z=-.025, r=.004)])), ("aco", L([L([cx(.12, .02, .02, x=.79, y=1.0, z=q * .055, r=.008), cx(.02, .02, .045, x=.835, y=1.0, z=q * .035, r=.006)]) for q in (-1, 1)]))])
simples("drawer_body", [("madeira", L([cx(.02, .7, .45, x=q * .34, r=.004) for q in (-1, 1)] + [cx(.7, .02, .45, y=h, r=.004) for h in (0, .23, .46, .69)] + [cx(.7, .7, .012, z=-.22, r=.003)]))])
simples("drawer", [("madeira", L([cx(.64, .2, .02, z=.215, y=.01, r=.004), cx(.62, .012, .42, y=.012, r=.002)] + [cx(.012, .13, .42, x=q * .31, y=.012, r=.002) for q in (-1, 1)] + [cx(.62, .13, .012, y=.012, z=-.2, r=.002)])), ("aco", cx(.14, .015, .02, y=.1, z=.235, r=.005))])
simples("bathtub", [("osso", L([cx(.08, .55, .75, x=q * .81, r=.03) for q in (-1, 1)] + [cx(1.7, .55, .08, z=q * .335, r=.03) for q in (-1, 1)] + [cx(1.6, .1, .68, r=.02)])), ("aco", tubo([(-.7, .55, -.3), (-.7, .72, -.3), (-.66, .77, -.26), (-.6, .74, -.2)], .014))])
simples("floor_lamp", [("aco", L([cil(.14, .02, n=18), cil(.01, 1.4, n=8)])), ("lencol", lathe([(.17, 0), (.11, .24), (.105, .24), (.165, 0)], 18, y=1.32))])
simples("rug", [("tecido", cx(2.0, .012, 1.3, r=.005))])
simples("planter", [("concreto", L([cx(1.3, .42, .06, z=q * .3, r=.015) for q in (-1, 1)] + [cx(.06, .42, .66, x=q * .62, r=.015) for q in (-1, 1)])), ("terra", cx(1.2, .34, .56, r=.01)), ("folha", L([ball(.17 + .05 * ((i * 7) % 3) / 2, x=-.42 + .21 * i, y=.47 + .03 * (i % 2), z=.04 * (-1) ** i, s=(1, .75, 1), n=1) for i in range(5)]))])
leaves = [ball(.62, y=2.75, s=(1, .85, 1)), ball(.45, x=.42, y=2.35, z=.15, n=2), ball(.42, x=-.4, y=2.42, z=-.2, n=2), ball(.4, x=.05, y=2.3, z=-.42, n=2), ball(.4, x=-.12, y=2.35, z=.42, n=2)]
simples("street_tree", [("madeira", tubo([(0, 0, 0), (.02, .8, 0), (-.02, 1.6, .02), (0, 2.4, 0)], [.075, .06, .05, .035], 9)), ("folha", L(leaves)), ("concreto", lathe([(.42, 0), (.42, .06), (.34, .06), (.34, .02)], 20)), ("terra", cil(.345, .04, n=20))])
wheel = lambda x: tubo([(x + .33 * np.cos(a), .34 + .33 * np.sin(a), 0) for a in np.linspace(0, 2 * np.pi, 25)], .014, 6)
spokes = lambda x: L([tubo([(x, .34, 0), (x + .32 * np.cos(a), .34 + .32 * np.sin(a), 0.001)], .003, 4) for a in np.arange(8) * np.pi / 4 + .1])
simples("bicycle", [("tela", L([wheel(-.52), wheel(.52)])), ("aco", L([spokes(-.52), spokes(.52), tubo([(.52, .34, 0), (.42, .85, 0), (.4, .98, 0)], .013, 6), tubo([(.4, .98, .22), (.42, 1.0, .08), (.42, 1.0, -.08), (.4, .98, -.22)], .011, 6)])),
    ("lona", L([tubo([(-.52, .34, .0), (-.06, .32, 0.001)], .011, 6), tubo([(-.52, .34, 0), (-.18, .8, 0.001)], .011, 6), tubo([(-.06, .32, 0), (-.2, .9, 0.001)], .015, 7), tubo([(-.06, .32, 0), (.44, .76, 0.001)], .016, 7), tubo([(-.18, .8, 0), (.43, .82, 0.001)], .015, 7)])), ("madeira", cx(.24, .05, .13, x=-.21, y=.9, r=.022))])
simples("fountain", [("concreto", L([lathe([(0, 0), (.2, 0), (.16, .06), (.11, .7), (.24, .84), (.26, .9), (.23, .9), (.2, .86), (0, .84)], 18)])), ("tela", cil(.2, .004, y=.865, n=18)), ("aco", tubo([(-.15, .88, 0), (-.15, .98, 0), (-.12, 1.0, 0), (-.08, .97, 0)], .011, 7))])
simples("stall", [("madeira", L([cx(1.8, .05, .8, y=.78, r=.01)] + [cx(.06, 2.2, .06, x=a, z=d, r=.01) for a in (-.86, .86) for d in (-.36, .36)] + [cx(1.8, .1, .03, y=.8, z=.4, r=.008), cx(1.7, .6, .02, y=.18, z=.34, r=.006)])), ("lona", L([move(cx(2.1, .02, .66, r=.005), y=2.24, z=.28, pitch=.28), move(cx(2.1, .02, .66, r=.005), y=2.24, z=-.28, pitch=-.28)]))])
simples("cafe_table", [("osso", L([cil(.36, .025, y=.71, n=26), cil(.025, .7, y=.01, n=10), cil(.2, .02, n=22)]))])
simples("mailbox", [("lona", L([cx(.34, .26, .22, y=.95, r=.05, n=3)])), ("aco", L([cil(.022, .95, n=8), cil(.09, .015, n=14), cx(.24, .012, .01, y=1.12, z=.112, r=.003)]))])
simples("light_switch", [("osso", cx(.08, .12, .012, y=-.06, r=.004)), ("papel", cx(.03, .05, .012, y=-.025, z=.008, r=.003))])
simples("coat_rack", [("madeira", L([cx(.9, .08, .02, y=-.04, r=.005)] + [tubo([(a, 0, .01), (a, -.01, .07), (a, .03, .09)], .008, 6) for a in (-.36, -.12, .12, .36)]))])

# ---------- o que se leva: mochila (as alcas so aparecem vestidas, no espaco do osso do peito do player.glb) e polaroid; frente em +z
simples("backpack", [("lona", L([cx(.29, .42, .15, r=.055, n=3), cx(.21, .17, .05, y=.05, z=.085, r=.022, n=3)])), ("tecido", L([cx(.3, .13, .165, y=.3, z=.004, r=.05, n=3), tubo([(-.035, .41, -.05), (-.03, .45, -.05), (.03, .45, -.05), (.035, .41, -.05)], .007, 6)])), ("aco", L([cx(.03, .022, .008, x=a, y=.29, z=.088, r=.003) for a in (-.07, .07)]))], False)
simples("backpack_straps", [("tecido", L([tubo([(q * x, y - 1.108, z) for x, y, z in ((.09, 1.36, -.13), (.095, 1.44, -.118), (.1, 1.492, -.05), (.102, 1.462, .04), (.105, 1.4, .08), (.11, 1.3, .103), (.12, 1.2, .1), (.14, 1.12, .07), (.15, 1.08, 0), (.13, 1.08, -.09))], .014, 7) for q in (-1, 1)]))])
simples("polaroid", [("osso", L([cx(.14, .05, .12, r=.012), cx(.14, .075, .075, y=.045, z=-.02, r=.014)])), ("lona", L([cx(.1, .004, .05, y=.05, z=.038, r=.001), cx(.108, .008, .004, y=.018, z=.0595, r=.001)])), ("aco", move(cil(.03, .024, n=20), y=.078, z=.014, pitch=np.pi / 2)), ("tela", L([move(cil(.022, .004, n=18), y=.078, z=.037, pitch=np.pi / 2), cx(.022, .018, .004, x=-.048, y=.092, z=.017, r=.001)])), ("vidro", cx(.034, .024, .006, x=.046, y=.088, z=.017, r=.002))])

# ---------- de comer: o que tem casca de um material so mostra a polpa nas mordidas (shaders/bitten.gdshader)
bend = lambda L_, R_, n: [(R_ * np.sin(a), R_ - R_ * np.cos(a) + .018, 0) for a in np.linspace(-L_ / R_ / 2, L_ / R_ / 2, n)]
simples("pear", [("pera", lathe([(0, .006), (.02, 0), (.037, .02), (.039, .038), (.03, .06), (.019, .08), (.012, .092), (0, .094)], 14)), ("madeira", cil(.0025, .02, y=.09, n=5))])
simples("orange", [("citrico", ball(.039, y=.038)), ("folha", ball(.006, y=.076, s=(1, .4, 1), n=1))])
simples("banana", [("banana", tubo(bend(.17, .13, 11), [.005, .011, .016, .018, .019, .019, .019, .018, .016, .01, .005], 7)), ("madeira", ball(.006, *bend(.18, .13, 2)[1], n=1))])
simples("carrot", [("raiz", move(lathe([(0, -.08), (.005, -.078), (.012, -.03), (.018, .04), (.02, .07), (.012, .078), (0, .078)], 10), y=.02, pitch=np.pi / 2, yaw=np.pi / 2)), ("folha", L([tubo([(.076, .02, 0), (.1, .024 + .008 * i, .012 * (i - 1)), (.125, .02 + .012 * i, .02 * (i - 1))], .0035, 5) for i in range(3)]))])
simples("grapes", [("uva", L([ball(.0135, x=x, y=y, z=z, n=1) for x, y, z in [(-.045, .014, 0), (-.026, .014, .013), (-.026, .014, -.013), (-.004, .014, .024), (-.004, .014, 0), (-.004, .014, -.024), (.02, .014, .014), (.02, .014, -.014), (-.014, .034, .012), (-.014, .034, -.012), (.008, .036, 0), (.03, .032, 0), (.043, .014, 0)]])), ("madeira", tubo([(.02, .04, 0), (.045, .045, 0), (.062, .038, .004)], .0028, 5))])
wedge = lambda r, h, a, y=0: trimesh.creation.extrude_triangulation(np.array([[0, 0]] + [[r * np.cos(q), r * np.sin(q)] for q in np.linspace(-a / 2, a / 2, 7)]), np.array([[0, i, i + 1] for i in range(1, 7)]), h)
def lay(m, x=0, y=0, z=0):
    """Extrusao em z -> em pe em y."""
    m = m.copy(); m.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0])); m.apply_translation([x, y, z]); return m
simples("cheese", [("queijo", lay(wedge(.12, .045, .62), -.06))])
simples("cake_slice", [("massa", L([lay(wedge(.12, .026, .55), -.06), lay(wedge(.12, .026, .55), -.06, .032)])), ("creme", L([lay(wedge(.121, .006, .55), -.06, .026), lay(wedge(.121, .008, .55), -.06, .058)]))])
simples("biscuit", [("massa", L([cil(.032, .009, n=18), cil(.026, .003, y=.009, n=18)]))])
simples("egg", [("creme", move(lathe([(0, -.03), (.014, -.026), (.021, -.01), (.0215, .002), (.016, .019), (.007, .027), (0, .029)], 12), y=.021, pitch=np.pi / 2, yaw=np.pi / 2))])
simples("sandwich", [("massa", L([cx(.115, .017, .1, r=.007), cx(.115, .017, .1, y=.031, r=.007)])), ("queijo", cx(.112, .006, .104, y=.0175, r=.002)), ("folha", cx(.12, .006, .108, y=.024, r=.002))])
simples("bun", [("pao", ball(.042, y=.026, s=(1.05, .72, 1)))])

# ---------- de beber
simples("milk_bottle", [("vidro", lathe([(0, 0), (.036, 0), (.038, .01), (.038, .13), (.02, .17), (.02, .2), (0, .2)], 14)), ("leite", lathe([(0, .008), (.0385, .009), (.0385, .118), (0, .118)], 14)), ("osso", cil(.022, .012, y=.198, n=14))])
simples("juice_box", [("lona", cx(.065, .115, .045, r=.004)), ("citrico", cx(.0665, .035, .0465, y=.045, r=.002)), ("osso", tubo([(.015, .11, 0), (.015, .14, 0), (.03, .155, 0)], .003, 6))])
simples("thermos", [("aco", lathe([(0, 0), (.036, 0), (.038, .01), (.038, .17), (.03, .185), (0, .185)], 16)), ("lona", L([cil(.0385, .05, y=.05, n=16), lathe([(.032, .18), (.031, .235), (.026, .242), (0, .242)], 16)]))])

# ---------- de usar
simples("binoculars", [("tela", L([move(lathe([(0, -.06), (.026, -.06), (.027, -.02), (.02, .015), (.019, .06), (0, .06)], 14), x=q * .034, y=.03, pitch=-np.pi / 2) for q in (-1, 1)] + [cx(.04, .02, .05, y=.022, r=.005)])), ("vidro", L([move(cil(.022, .003, n=14), x=q * .034, y=.03, z=-.0605, pitch=-np.pi / 2) for q in (-1, 1)]))])
simples("hand_bell", [("aco", L([lathe([(.036, 0), (.034, .008), (.024, .03), (.018, .05), (.008, .058), (0, .058), (0, .054), (.015, .046), (.021, .028), (.031, .004)], 18), ball(.006, y=.008, n=1)])), ("madeira", lathe([(.006, .056), (.009, .07), (.007, .1), (.011, .125), (.006, .134), (0, .135)], 10))])
simples("whistle", [("aco", L([move(cil(.012, .018, n=14), y=.012, z=-.009, pitch=np.pi / 2), cx(.034, .011, .014, x=.022, y=.0125, r=.002), tubo([(-.012 - .008 * np.cos(a), .02 + .008 * np.sin(a), 0) for a in np.linspace(0, 2 * np.pi, 11)], .0015, 5)]))])
simples("music_box", [("madeira", L([cx(.12, .05, .085, r=.004), cx(.124, .01, .089, y=.052, r=.004)])), ("aco", L([tubo([(.06, .028, 0), (.082, .028, 0), (.082, .045, 0)], .0035, 6), ball(.007, x=.082, y=.05, n=1), cil(.018, .003, y=.062, n=16)]))])
simples("bandage", [("lencol", L([move(lathe([(.008, 0), (.026, 0), (.026, .055), (.008, .055)], 16), y=.026, z=-.0275, pitch=np.pi / 2), cx(.034, .003, .055, x=.03, r=.001)]))])
simples("chalk", [("creme", move(cil(.006, .075, n=8), y=.006, z=-.0375, pitch=np.pi / 2, yaw=0))])
simples("soap", [("creme", cx(.085, .026, .055, r=.011, n=3))])
simples("sponge", [("queijo", cx(.11, .028, .07, r=.006)), ("lona", cx(.11, .012, .07, y=.027, r=.004))])
simples("candle", [("cera", L([cil(.018, .11, y=.012, n=14)])), ("aco", L([lathe([(0, 0), (.042, 0), (.046, .012), (.04, .012), (.038, .004), (0, .004)], 18), tubo([(.044, .008, 0), (.066, .018, 0), (.06, .034, 0), (.044, .012, 0)], .0035, 6)])), ("tela", cil(.0015, .012, y=.121, n=5))])

# ---------- do que se depende: maco aberto, frasco com po, garrafas
simples("cigarettes", [("osso", L([cx(.056, .066, .023, r=.002), move(cx(.056, .022, .023, r=.002), y=.066, z=-.017, pitch=-.9)])), ("lona", cx(.0568, .026, .0236, y=.012, r=.002)), ("creme", L([cil(.0037, .016, x=-.021 + .0084 * i, y=.062, z=.0045 * (-1) ** j, n=7) for i in range(6) for j in range(2)])), ("raiz", L([cil(.0037, .012, x=.0126, y=.077, z=.0045, n=7)]))])
simples("lighter", [("aco", L([cx(.036, .03, .012, y=.0, r=.002), cx(.014, .036, .0115, x=.0255, y=.02, r=.002)])), ("tela", L([cx(.022, .012, .009, y=.03, r=.001), move(cil(.004, .006, n=10), x=.004, y=.042, z=-.003, pitch=np.pi / 2)]))])
simples("axe", [("madeira", tubo([(.13, .0, 0), (-.02, .004, 0), (-.2, .0, 0), (-.45, .002, 0)], [.015, .0125, .0125, .014], 8)), ("aco", L([cx(.05, .034, .03, x=-.425, y=-.017, r=.003), move(trimesh.convex.convex_hull(np.array([(-.022, 0, .011), (.022, 0, .011), (-.022, 0, -.011), (.022, 0, -.011), (-.05, -.115, .0012), (.05, -.115, .0012), (-.05, -.115, -.0012), (.05, -.115, -.0012)], float)), x=-.425, y=-.012), cx(.036, .02, .02, x=-.425, y=.014, r=.003)]))])
simples("gas_can", [("tela", L([cx(.24, .3, .14, r=.02, n=2), tubo([(-.07, .3, 0), (-.06, .345, 0), (.03, .345, 0), (.05, .3, 0)], .011, 7)])), ("aco", L([tubo([(.085, .29, 0), (.115, .34, 0), (.15, .37, 0)], [.018, .015, .012], 9), cil(.02, .012, x=.085, y=.294, n=12)])), ("osso", cx(.15, .07, .1415, y=.12, r=.003))])
simples("alcohol", [("vidro", lathe([(0, 0), (.033, 0), (.035, .008), (.035, .14), (.028, .162), (.013, .176), (.013, .2), (0, .2)], 14)), ("osso", lathe([(.0356, .035), (.0356, .11)], 14)), ("tela", cil(.015, .02, y=.196, n=12))])
simples("powder", [("vidro", lathe([(0, 0), (.0135, 0), (.0145, .003), (.0145, .04), (.009, .046), (.009, .05), (0, .05)], 14)), ("leite", cil(.0125, .024, y=.002, n=12)), ("tela", cil(.0115, .012, y=.049, n=12))])
simples("liquor", [("vidro", lathe([(0, 0), (.036, 0), (.038, .01), (.038, .165), (.03, .19), (.0145, .215), (.0135, .275), (0, .275)], 14)), ("osso", lathe([(.0386, .045), (.0386, .125)], 14)), ("folha", lathe([(.0389, .07), (.0389, .1)], 14)), ("tela", cil(.0155, .024, y=.268, n=12))])
simples("beer", [("vidro_carro", lathe([(0, 0), (.029, 0), (.0305, .008), (.0305, .125), (.013, .172), (.0125, .22), (0, .22)], 14)), ("osso", lathe([(.031, .05), (.031, .095)], 14)), ("lata", cil(.0145, .008, y=.216, n=14))])

# ---------- arma de fogo, municao e jornal: o cano aponta para -z, a mao segura perto da origem
rod = lambda r, z0, z1, y, n=14, x=0: move(cil(r, abs(z1 - z0), n=n), x=x, y=y, z=max(z0, z1), pitch=-np.pi / 2)
simples("revolver", [("aco", L([rod(.0085, -.055, -.17, .072), cx(.012, .012, .115, y=.075, z=-.11, r=.002), rod(.0205, -.012, -.056, .066, 12), cx(.016, .05, .02, y=.045, z=-.002, r=.004), cx(.014, .012, .07, y=.036, z=-.035, r=.003), cx(.014, .01, .07, y=.088, z=-.03, r=.003),
    tubo([(0, .042, -.052), (0, .018, -.046), (0, .014, -.026), (0, .034, -.008)], .003, 6), tubo([(0, .036, -.03), (0, .024, -.028)], .0025, 5), cx(.007, .022, .014, y=.08, z=.012, r=.002), cx(.003, .008, .012, y=.086, z=-.162, r=.001)])),
    ("tela", L([rod(.0055, -.17, -.1705, .072, 10)])), ("madeira", move(cx(.024, .085, .036, r=.009, n=3), y=-.035, z=.022, pitch=-.32))])
simples("cartridges", [("lona", cx(.075, .04, .05, r=.003)), ("osso", cx(.0765, .014, .0515, y=.014, r=.002)), ("aco", L([cil(.0045, .012, x=-.024 + .012 * i, y=.036, z=-.012 + .012 * j, n=8) for i in range(5) for j in range(3)]))])
simples("newspaper", [("papel", L([cx(.29, .005, .2, y=.0055 * i, r=.002) for i in range(3)])), ("tela", L([cx(.24, .0006, .018, y=.0162, z=-.078, r=.0002), cx(.12, .0006, .07, x=-.065, y=.0162, z=-.01, r=.0002)] + [cx(.11, .0006, .0035, x=.065, y=.0162, z=-.045 + .0085 * i, r=.0002) for i in range(15)] + [cx(.12, .0006, .0035, x=-.065, y=.0162, z=.035 + .0085 * i, r=.0002) for i in range(6)]))])

# ---------- carro: frente em -z, chao em y = 0, volante do lado esquerdo. As partes que se mexem sao modelos a parte
pane = lambda *p: trimesh.Trimesh(np.array(p, float), [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]], process=False)
G = [[(-.72, .85, -.82), (.72, .85, -.82), (.6, 1.38, -.33), (-.6, 1.38, -.33)], [(-.72, .85, 1.3), (.72, .85, 1.3), (.6, 1.38, .98), (-.6, 1.38, .98)]]
G += [[(q * .79, .84, -.8), (q * .79, .84, 1.28), (q * .635, 1.38, .98), (q * .635, 1.38, -.33)] for q in (-1, 1)]
post = lambda a, b, r=.028: tubo([a, tuple((np.array(a) + b) / 2), b], r, 7)
simples("car", [("lata", L([cx(1.66, .3, 1.2, y=.52, z=-1.38, r=.09, n=3), cx(1.66, .32, .78, y=.52, z=1.6, r=.09, n=3), cx(1.3, .05, 1.42, y=1.365, z=.32, r=.024)] + [cx(.07, .52, 2.12, x=q * .795, y=.33, z=.24, r=.03) for q in (-1, 1)]
    + [cx(.06, .34, .34, x=q * .8, y=.42, z=z, r=.03) for q in (-1, 1) for z in (-1.86, 1.86)]
    + [post((q * .76, .82, -.83), (q * .63, 1.385, -.33)) for q in (-1, 1)] + [post((q * .79, .82, .42), (q * .64, 1.385, .4)) for q in (-1, 1)] + [post((q * .77, .82, 1.3), (q * .63, 1.385, .98), .04) for q in (-1, 1)])),
    ("tela", L([cx(1.56, .06, 3.8, y=.24, r=.02), cx(1.5, .26, .06, y=.28, z=-1.9, r=.02), cx(1.5, .24, .34, y=.62, z=-.76, r=.06, n=3), cx(1.5, .3, .06, y=.27, z=-.82, r=.02), cx(1.5, .5, .05, y=.3, z=1.22, r=.02)])),
    ("osso", L([cx(1.72, .13, .16, y=.32, z=-1.97, r=.05, n=3), cx(1.72, .13, .16, y=.32, z=1.97, r=.05, n=3)] + [cx(.05, .025, .16, x=q * .845, y=.72, z=z, r=.008) for q in (-1, 1) for z in (.2, 1.0)])),
    ("tecido", L([cx(.5, .15, .5, x=q * .37, y=.29, z=.13, r=.05, n=3) for q in (-1, 1)] + [move(cx(.48, .6, .12, r=.05, n=3), x=q * .37, y=.38, z=.42, pitch=.16) for q in (-1, 1)] + [cx(1.3, .16, .4, y=.29, z=.9, r=.05, n=3), move(cx(1.3, .5, .12, r=.05, n=3), y=.4, z=1.1, pitch=.16)])),
    ("vidro_carro", L([pane(*g) for g in G])), ("farol", L([cx(.3, .11, .05, x=q * .6, y=.6, z=-1.965, r=.02) for q in (-1, 1)])), ("ambar", L([cx(.24, .1, .04, x=q * .64, y=.62, z=1.985, r=.015) for q in (-1, 1)]))], False)
simples("car_wheel", [("tela", move(lathe([(.17, -.09), (.27, -.09), (.3, -.06), (.3, .06), (.27, .09), (.17, .09)], 22), pitch=0)), ("aco", L([lathe([(0, -.05), (.17, -.075), (.18, 0), (.17, .075), (0, .05)], 14)] + [move(cx(.05, .02, .3, r=.006), y=q * .055, yaw=a) for q in (-1, 1) for a in (0, np.pi / 3, 2 * np.pi / 3)]))], False)
simples("car_steering", [("tela", L([tubo([(.17 * np.cos(a), .17 * np.sin(a), 0) for a in np.linspace(0, 2 * np.pi, 25)], .013, 7), cx(.3, .035, .02, y=-.02, r=.008), cx(.03, .15, .02, y=-.16, r=.008), cil(.04, .03, y=-.015, n=12)]))], False)
simples("taxi_sign", [("ambar", cx(.42, .13, .16, y=.02, r=.03, n=3)), ("tela", cx(.46, .025, .2, r=.008))], False)
