#!/usr/bin/env python3
"""Bichos -> assets/models/animals/*.glb, uma peca por junta (corpo, cabeca, pernas, asas, rabo), que scripts/animal.gd monta e mexe.
A frente e +z; a origem de cada peca e a junta. O jogo NAO precisa deste script. Uso: python3 tools/make_animals.py"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); s = open(os.path.join(HERE, "make_items.py")).read()
__file__ = os.path.join(HERE, "make_items.py"); sys.argv = ["x"]
exec(s[:s.index("# ---------- cabem na mao")])
COR.update({"pelo": ("7b827c", .95), "pelo_claro": ("a9aea6", .95), "pelo_escuro": ("39413f", .95), "bico": ("8d8a78", .5), "olho": ("0c1211", .12), "focinho": ("1c2423", .4), "pena": ("7d8a8d", .8), "pena_clara": ("c3c9c5", .8), "pena_escura": ("3f4b4e", .8), "pena_verde": ("40574f", .5)})
Z = -np.pi / 2


def spine(P, r, n=10, wide=1.0):
    """Tubo ao longo de z: P = [(z, y)], raio em cada ponto; `wide` achata ou alarga."""
    m = move(tubo([(a, b, 0) for a, b in P], r, n), yaw=Z); m.apply_scale([wide, 1, 1]); return m


def out(name, *a): simples("animals/" + name, list(a))


def eyes(x, y, z, r): return ("olho", L([ball(r, q * x, y, z) for q in (-1, 1)]))


def tilt(m, x, y, z, roll=0, pitch=0, yaw=0):
    m = m.copy(); m.apply_transform(trimesh.transformations.euler_matrix(pitch, yaw, roll)); m.apply_translation([x, y, z]); return m


# ---------- cachorro: ombro a 52 cm
out("dog_body", ("pelo", spine([(-.31, .0), (-.27, .02), (-.15, .025), (.0, .005), (.14, -.005), (.25, .02), (.33, .09), (.39, .16)], [.045, .088, .098, .098, .125, .118, .082, .066], 12, .86)), ("pelo_claro", spine([(-.1, -.045), (.06, -.07), (.2, -.075), (.3, -.01)], [.04, .062, .07, .05], 8, .8)))
ear = move(trimesh.creation.cone(.035, .1, sections=6), 0, 0, 0)
ear.apply_transform(trimesh.transformations.rotation_matrix(-np.pi / 2, [1, 0, 0])); ear.apply_scale([1, 1, .45])
out("dog_head", ("pelo", L([ball(.082, y=.03, z=.03, s=(.92, .95, 1.08)), spine([(.07, .01), (.13, -.003), (.19, -.008)], [.052, .04, .031], 9)] + [tilt(ear, q * .058, .085, .0, roll=-q * .5, pitch=-.25) for q in (-1, 1)])), ("focinho", ball(.018, y=.002, z=.194)), eyes(.042, .045, .1, .0105))
out("dog_leg_u", ("pelo", tubo([(0, .03, 0), (0, -.08, 0), (0, -.2, 0), (0, -.235, 0)], [.05, .05, .03, .026], 8)))
out("dog_leg_l", ("pelo", tubo([(0, .012, 0), (0, -.1, 0), (0, -.19, 0)], [.027, .021, .02], 8)), ("pelo_claro", ball(.03, y=-.205, z=.014, s=(.9, .6, 1.35))))
out("dog_tail", ("pelo", spine([(0, 0), (-.07, .03), (-.15, .09), (-.21, .17)], [.024, .023, .019, .008], 8)))
# ---------- gato
out("cat_body", ("pelo_escuro", spine([(-.2, .0), (-.17, .012), (-.08, .012), (.03, .0), (.12, .0), (.19, .035), (.225, .065)], [.03, .056, .062, .06, .062, .046, .038], 11, .84)))
out("cat_head", ("pelo_escuro", L([ball(.05, y=.015, z=.02, s=(1.05, .92, 1)), ball(.022, y=.002, z=.062, s=(1.1, .8, .8))] + [tilt(ear.copy().apply_scale(.55), q * .03, .058, .012, roll=-q * .28) for q in (-1, 1)])), ("focinho", ball(.006, y=.01, z=.081)), eyes(.022, .025, .06, .0085))
out("cat_leg_u", ("pelo_escuro", tubo([(0, .02, 0), (0, -.05, 0), (0, -.125, 0)], [.028, .024, .015], 7)))
out("cat_leg_l", ("pelo_escuro", tubo([(0, .006, 0), (0, -.05, 0), (0, -.108, 0)], [.0155, .012, .0115], 7)), ("pelo_claro", ball(.017, y=-.116, z=.008, s=(.9, .55, 1.3))))
out("cat_tail", ("pelo_escuro", spine([(0, 0), (-.08, .0), (-.16, .03), (-.23, .09), (-.26, .16)], [.014, .014, .013, .012, .007], 7)))


# ---------- aves: corpo, cabeca com pescoco, asa (esticada em +x), pe
def bird(name, k, body, head, tip, beak, neck=.0, bill=1.0):
    out(name + "_body", (body, spine([(-.15 * k, .01 * k), (-.09 * k, .0), (-.02 * k, -.008 * k), (.05 * k, .0), (.09 * k, .025 * k)], [.012 * k, .034 * k, .05 * k, .046 * k, .028 * k], 10, .92)), (tip, tilt(cx(.07 * k, .006 * k, .1 * k, r=.002), 0, .006 * k, -.17 * k, pitch=.08)))
    h = .055 * k + neck
    out(name + "_head", (head, L([tubo([(0, -.01 * k, 0), (0, h * .55, .004 * k), (0, h, .008 * k)], [.027 * k, (.019 if neck < .03 else .013) * k, (.02 if neck < .03 else .014) * k], 8), ball((.026 if neck < .03 else .021) * k, y=h + .006 * k, z=.012 * k, s=(.88, .95, 1.1))])), (beak, spine([(.032 * k, h + .002 * k), (.055 * k * bill, h - .003 * k)], [.0085 * k, .003 * k], 6, 1.0 if bill < 1.3 else 1.8)), eyes(.0175 * k, h + .012 * k, .022 * k, .0048 * k))
    w = trimesh.convex.convex_hull(np.array([(0, .004, .045), (0, .004, -.06), (.13, .003, .05), (.13, .003, -.05), (0, -.004, .04), (.13, -.002, .03)]) * k)
    t = trimesh.convex.convex_hull(np.array([(.13, .003, .05), (.13, .003, -.05), (.27, .0, -.03), (.29, .0, -.045), (.13, -.002, .03)]) * k)
    out(name + "_wing", (body, w), (tip, t))
    out(name + "_foot", (beak, L([tubo([(0, .01 * k, 0), (0, -.045 * k, 0)], .0045 * k, 5), cx(.022 * k, .004 * k, .034 * k, y=-.05 * k, z=.008 * k, r=.001)])))


bird("pigeon", 1.0, "pena", "pena_verde", "pena_escura", "bico")
bird("gull", 1.45, "pena_clara", "pena_clara", "pena_escura", "bico", .015, 1.25)
bird("duck", 1.75, "pena", "pena_verde", "pena_escura", "bico", .035, 1.45)
