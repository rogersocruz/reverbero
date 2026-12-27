#!/usr/bin/env python3
"""Caixa de ferramentas de malha e esqueleto, usada por tools/people_build.py (moradores) e tools/make_player.py (jogador).
NAO se roda sozinho: os moradores antigos, montados de assets_src/, foram trocados pelos de tools/people_blender.py + people_build.py.
Precisa de: numpy scipy trimesh embreex fast-simplification shapely.

Os corpos vem com os bracos abertos, e a pele fica presa NESSA pose (matriz de cada osso); o repouso do esqueleto e o do
citizen_male, porque e nele que as animacoes (human.tres) foram convertidas. O pescoco e modelado aqui (throat): a cabeca termina no queixo e um tubo com
aneis vai da gola ate o cranio, torcendo aos poucos entre peito, pescoco e cabeca. Cada junta tem uma meia-junta ("fore_l_h"): um osso
que gira metade do angulo (body_rig.gd, settle), para a dobra ser uma curva e nao um vinco. As cabecas da folha so tem a frente: a nuca e fechada por codigo."""
import json, os, struct, sys
import numpy as np, trimesh
import fast_simplification as fs
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import cabelo

SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "assets_src")
OUT = os.path.join(HERE, "..", "assets", "models", "people")
CT = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
v3 = lambda *a: np.array(a, float)

# medidas em metros, lado esquerdo (+x). abd = quantos graus os bracos ficam afastados do corpo
BODIES = {
    "senhora": dict(file="elderly-woman-character-reference", h=1.60, hip=.82, neck=1.335, arm=v3(.17, 1.225, -.04), fore=v3(.325, 1.02, -.04), hand=v3(.44, .86, 0), pit=v3(.165, 1.10, 0),
                    thigh=v3(.09, .775, -.01), shin=v3(.115, .42, .0), foot=v3(.145, .085, -.05), cuff=v3(.415, .885, 0), waist=.738, shoe=.085, collar=1.338, top=1.555, nose=.108, neck_r=.050, abd=11, crotch=.70, slope=.13),
    "gordo": dict(file="gray-shirted-man-character-turnaround", h=1.77, hip=.95, neck=1.52, arm=v3(.215, 1.39, -.09), fore=v3(.385, 1.16, -.08), hand=v3(.515, .985, 0), pit=v3(.215, 1.24, 0),
                  thigh=v3(.11, .89, -.05), shin=v3(.145, .47, -.05), foot=v3(.175, .085, -.07), cuff=v3(.468, 1.06, 0), waist=.955, shoe=.062, collar=1.535, top=1.77, nose=.088, neck_r=.066, abd=15, crotch=.76, slope=.2),
    "neutra": dict(file="neutral-character-turnaround", h=1.70, hip=.93, neck=1.45, arm=v3(.14, 1.365, -.04), fore=v3(.24, 1.12, -.045), hand=v3(.335, .925, 0), pit=v3(.128, 1.235, 0),
                   thigh=v3(.09, .885, -.01), shin=v3(.135, .48, -.03), foot=v3(.185, .08, -.06), cuff=v3(.322, .945, 0), waist=1.02, shoe=.036, collar=1.478, top=1.685, nose=.115, neck_r=.043, abd=4, crotch=.86, slope=0.),
}
# corpos derivados: (base, escala x y z, quanto da barriga some)
DERIVED = {"alta": ("neutra", (1.02, 1.055, 1.02), 0), "baixa": ("neutra", (1.06, .935, 1.08), 0), "robusto": ("gordo", (.93, 1.015, .88), .55), "magro": ("gordo", (.80, 1.035, .80), .9),
           "senhora_magra": ("senhora", (.86, 1.02, .84), .3), "senhora_alta": ("senhora", (.95, 1.07, .93), .2)}
for _k, (_base, _s, _slim) in DERIVED.items():
    _b = dict(BODIES[_base]); _s = v3(*_s); _dy = _b["collar"] * (_s[1] - 1); _z = _b["nose"] - .125
    for _n in ("arm", "fore", "hand", "pit", "thigh", "shin", "foot", "cuff"): _b[_n] = _b[_n] * _s
    for _n in ("hip", "neck", "waist", "shoe", "collar", "crotch"): _b[_n] = _b[_n] * _s[1]
    _b.update(top=_b["top"] + _dy, nose=_z * _s[2] + .125, flare=.2 if _base == "gordo" else .06, neck_r=_b["neck_r"] * (.5 + .5 * _s[0]), base=_base, scale=_s, slim=_slim); BODIES[_k] = _b
# rosto e cabelo das cabecas originais: elipse da pele vista de frente (y do centro, rx, ry, z minimo)
BODIES["gordo"]["flare"] = .26
OWN_FACE = {"senhora": (1.445, .066, .085, .015), "neutra": (1.555, .050, .082, .035)}
# nome: (corpo, cabeca 0..15 ou None = a propria, penteado, cor do cabelo)
PEOPLE = {
    "p00": ("senhora", None, None, "b3b6b2"), "p01": ("gordo", None, None, "4a4540"), "p02": ("neutra", None, None, "3a302a"),
    "p03": ("senhora", 8, "coque_baixo", "a9adab"), "p04": ("senhora", 4, "senhora_ondulado", "c2c4c0"), "p05": ("senhora", 0, "chanel_franja", "8d8f8c"),
    "p06": ("gordo", 1, "penteado_tras", "2b2724"), "p07": ("gordo", 5, "calvo_lados", "8a8a86"), "p08": ("gordo", 9, "raspado", "3b3632"), "p09": ("gordo", 13, "curto_lateral", "4d3f33"),
    "p10": ("neutra", 2, "coque_alto", "2a2522"), "p11": ("neutra", 6, "cacheado_cheio", "332a25"), "p12": ("neutra", 11, "medio_solto", "5d4a3a"), "p13": ("neutra", 14, "tigela", "2e2a28"),
    "p14": ("magro", 3, "curto_lateral", "57483b"), "p15": ("robusto", 7, "raspado", "2d2926"), "p16": ("alta", 10, "chanel_reto", "3a2f28"), "p17": ("senhora_magra", 12, "cacheado_curto", "9da09d"),
    "p18": ("baixa", 15, "ondas_viradas", "4b3a2e"), "p19": ("magro", 2, "penteado_tras", "77736d", (.96, 1.04, 1.0)), "p20": ("robusto", 11, "cacheado_curto", "231f1d", (1.05, 1.0, 1.02)),
    "p21": ("alta", 6, "raspado", "2a2522", (1.0, .97, 1.03)), "p22": ("senhora_alta", 0, "coque_alto", "7b7a76", (.95, 1.03, 1.0)), "p23": ("baixa", 14, "chanel_franja", "6a5442", (1.05, .96, 1.0)),
}
COLOR = {"pele": ("c2ada0", .8), "cabelo": ("23211f", .7), "camisa": ("6f7c7e", .9), "calca": ("3f4b4d", .9), "sapato": ("2a3132", .7)}
SKIN = ["c2ada0", "b59c8c", "a88a78", "c9b6aa", "94765f"]
TONE = {"p15": "6d5242", "p18": "8a6a55", "p20": "5c4438", "p21": "77594a"}
NECK = .034  # quanto de pescoco se ve entre a gola e o queixo


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def load(name):
    b = open(os.path.join(SRC, name + ".glb"), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    nd = next(x for x in j["nodes"] if "mesh" in x); p = j["meshes"][0]["primitives"][0]
    def acc(i, c):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = np.dtype(CT[a["componentType"]]); st = v.get("byteStride") or t.itemsize * c
        raw = np.frombuffer(B, "u1", (a["count"] - 1) * st + t.itemsize * c, v.get("byteOffset", 0) + a.get("byteOffset", 0))
        return np.frombuffer(np.lib.stride_tricks.as_strided(raw, (a["count"], t.itemsize * c), (st, 1)).tobytes(), t).reshape(-1, c)
    m = trimesh.Trimesh(acc(p["attributes"]["POSITION"], 3) * np.array(nd["scale"]) + np.array(nd["translation"]), acc(p["indices"], 1).reshape(-1, 3).astype(int), process=False)
    m.merge_vertices(merge_norm=True); return m


def simplify(m, n):
    v, f = fs.simplify(np.array(m.vertices, "f4"), np.array(m.faces), target_count=min(n, len(m.faces) - 1)); r = trimesh.Trimesh(v, f, process=False); r.merge_vertices(); return r


def arc(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); c = np.cross(a, b); s = np.linalg.norm(c)
    return trimesh.transformations.rotation_matrix(np.arctan2(s, a @ b), c)[:3, :3] if s > 1e-8 else np.eye(3)


def male_rest():
    b = open(os.path.join(HERE, "..", "assets", "models", "citizen_male.glb"), "rb").read()
    return {x["name"]: v3(*x["translation"]) for x in json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])["nodes"] if "translation" in x}


REST = male_rest()
_cache = {}


def heads():
    if "heads" not in _cache:
        c = [c for c in load("bald-face-variations").split(only_watertight=False) if len(c.faces) > 5000]
        _cache["heads"] = sorted(c, key=lambda c: (-round(c.centroid[1] / .5 + .5), c.centroid[0]))
    return _cache["heads"]


def chin(V, guess=None):
    """Ponta do queixo (y, z): o ultimo avanco do perfil antes de recuar para a garganta."""
    top = guess if guess else V[:, 1].max() - .197; mid = V[abs(V[:, 0]) < .012]; ys = np.arange(top + .022, max(top - .045, V[:, 1].min() + .005), -.003); z = np.array([mid[abs(mid[:, 1] - y) < .005][:, 2].max(initial=-1) for y in ys])
    for i in range(2, len(ys) - 5):
        if z[i] >= z[i - 2:i + 5].max() - 1e-6 and z[i] - z[i + 1:i + 9].min() > .008: return ys[i], z[i]
    return top, z[len(z) // 2]


def throat(m, b, skin=None, drop=.023, guess=None):
    """Fecha a cabeca logo abaixo do queixo e modela um pescoco novo. Devolve (cabeca, pescoco, y e z do eixo na base e no cranio)."""
    V = np.array(m.vertices); cy, cz = chin(V, guess); axis = b["nose"] - .125; r = b["neck_r"]
    lift = max(0, NECK - (cy - drop - b["collar"])); V[:, 1] += lift; cy += lift
    # plano do queixo a nuca, subindo para tras
    a = v3(0, cy - drop, cz - .012); back = v3(0, cy + .004, axis - .075); t = a - back; n = np.cross(v3(1, 0, 0), t); n /= np.linalg.norm(n); n *= np.sign(n[1])
    d = (V - a) @ n; low = d < 0
    if skin is not None: low &= skin
    c = np.c_[V[:, 0], V[:, 2] - axis]; q = np.hypot(*c.T); want = np.minimum(q, np.maximum(r * .75, q.clip(max=.075) * ss(-.03, 0, d))); f = np.where(low, want / np.maximum(q, 1e-6), 1)
    V[:, 0] *= f; V[:, 2] = axis + c[:, 1] * f; d = (V - a) @ n; V -= np.where(low & (d < 0), d, 0)[:, None] * n * .94
    head_ = trimesh.Trimesh(V, m.faces, process=False)
    y1 = a[1] - (n[2] * (axis - a[2])) / n[1]; y0 = b["collar"] - .05; K, rows = 16, 11; th = np.arange(K) / K * 2 * np.pi; P = []
    for k in range(rows):
        u = k / (rows - 1); y = y0 + (y1 + .035 - y0) * u; w = r * (1 + b.get("flare", .06) * (1 - ss(0, .45, u)) + .06 * ss(.7, 1, u)); z = axis - .012 * (1 - u)
        # dois tendoes e a traqueia: quase nada, mas pega luz
        g = 1 + .035 * np.exp(-((abs(np.angle(np.exp(1j * (th - np.pi / 2)))) - .62) / .22) ** 2); P.append(np.c_[np.cos(th) * w * g, np.full(K, y), z + np.sin(th) * w * 1.06 * g])
    F = [[i * K + j, (i + 1) * K + j, i * K + (j + 1) % K] for i in range(rows - 1) for j in range(K)] + [[i * K + (j + 1) % K, (i + 1) * K + j, (i + 1) * K + (j + 1) % K] for i in range(rows - 1) for j in range(K)]
    tube = trimesh.Trimesh(np.vstack(P), F, process=False)
    if tube.face_normals[0] @ (tube.triangles_center[0] - v3(0, tube.triangles_center[0][1], axis)) < 0: tube.invert()
    return head_, tube, (b["collar"] - .012, axis - .010), (y1 + .004, axis), lift


def neck_weights(y, names, J):
    """Da base ao cranio: peito -> pescoco -> cabeca, com as meias-juntas no meio."""
    W = np.zeros((len(y), len(names))); y0, y1 = J[names.index("neck")][1], J[names.index("head")][1]; lin = lambda a, c: np.clip((y - a) / (c - a), 0, 1); mid = (y0 + y1) / 2
    p, h, c = bend(names, None, None, "neck", lin(y0 - .02, mid + .008)); q, g, e = bend(names, None, None, "head", lin(mid - .008, y1 + .006))
    for n, w in (("chest", p), ("neck_h", h), ("neck", c * q), ("head_h", c * g), ("head", c * e)): W[:, names.index(n)] = w
    return W / W.sum(1, keepdims=True)


def head(i, b):
    """Cabeca i da folha, com a nuca fechada, no tamanho e no lugar do corpo b."""
    m = heads()[i].copy(); lo, hi = m.bounds; V = np.array(m.vertices); V[:, 0] -= (lo[0] + hi[0]) / 2
    flat = V[:, 2] < lo[2] + .012; top = hi[1]; cy = top - .165
    q = V[flat][:, :2] - [0, cy]; ang = np.arctan2(q[:, 0], q[:, 1]); r = np.hypot(*q.T); K = 72
    k = ((ang + np.pi) / (2 * np.pi) * K).astype(int) % K
    rad = np.array([np.percentile(r[k == s], 97) if (k == s).any() else np.nan for s in range(K)]); th = (np.arange(K) + .5) / K * 2 * np.pi - np.pi
    rad = np.where(np.isnan(rad), np.nanmedian(rad), rad)
    # as orelhas saem da silhueta: limita pela largura do cranio acima delas
    wide = np.percentile(abs(V[(abs(V[:, 1] - cy - .06) < .02)][:, 0]), 99); rad = np.minimum(rad, np.where(abs(np.sin(th)) > .35, wide / np.maximum(abs(np.sin(th)), .35), 9))
    rad = np.minimum(rad, np.roll(rad, 1) * 1.15); rad = (np.roll(rad, 1) + 2 * rad + np.roll(rad, -1)) / 4
    F = m.faces[~flat[m.faces].all(1)]
    S = np.sin(np.linspace(0, np.pi / 2, 12))[::-1]; ring = []
    for s in S:
        x, y = np.sin(th) * rad * s, np.cos(th) * rad * s
        g = 1 - .80 * ss(-.015, -.10, y)
        ring.append(np.c_[x, y + cy, lo[2] + .012 - .125 * np.sqrt(max(0, 1 - s * s)) * g])
    n0 = len(V); V = np.vstack([V] + ring); Q = []
    for a in range(len(S) - 1):
        for c in range(K):
            p, q_, u, w = n0 + a * K + c, n0 + a * K + (c + 1) % K, n0 + (a + 1) * K + c, n0 + (a + 1) * K + (c + 1) % K; Q += [[p, u, q_], [q_, u, w]]
    f = trimesh.Trimesh(V, np.vstack([F, Q]), process=False); s = .238 / .315
    f.vertices = (f.vertices - [0, top, hi[2]]) * s + [0, b["top"], b["nose"]]; f.fix_normals(); return f


def cut(m, origin, normal):
    """Divide as faces num plano, para a troca de material sair reta."""
    f = trimesh.intersections.slice_mesh_plane; r = trimesh.util.concatenate([f(m, normal, origin), f(m, -normal, origin)]); r.merge_vertices(merge_norm=True); return r


def region(m, seed, keep):
    """Vertices marcados em `keep` ligados ao vertice `seed`."""
    e = m.edges_unique; e = e[keep[e].all(1)]; n = len(m.vertices)
    _, l = connected_components(coo_matrix((np.ones(len(e)), e.T), (n, n)), directed=False); return keep & (l == l[seed])


def ao(m, V, N, k=40):
    g = np.random.default_rng(3); d = g.normal(size=(k, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True); o = np.zeros(len(V))
    for x in d:
        s = np.sign(N @ x)[:, None]; o += m.ray.intersects_any(V + N * .003, x * np.where(s == 0, 1, s)) * abs(N @ x)
    return np.clip(1 - .85 * o / (abs(N @ d.T).sum(1) + 1e-9), .25, 1)


def bend(names, J, par, child, s):
    """Pesos (pai, meia-junta, filho) de uma junta; s vai de 0 (so pai) a 1 (so filho)."""
    return ss(.5, 0, s), 1 - ss(.5, 0, s) - ss(.5, 1, s), ss(.5, 1, s)


HALF = ("chest", "arm", "fore", "hand", "thigh", "shin", "foot")


def rig(m, b, hand=False):
    """Pesos por regiao na pose original. Devolve nomes, posicoes das juntas, pais e pesos."""
    V = np.array(m.vertices); x, y, z = V.T; names = ["hips", "chest", "neck", "head"]; J = [v3(0, b["hip"], 0), v3(0, b["hip"] + .14, 0), v3(0, *b["neck_at"]), v3(0, *b["head_at"])]
    par = [-1, 0, 1, 2]; W = {}; one = np.ones(len(V)); lin = lambda a, c, t: np.clip((t - a) / (c - a), 0, 1)
    arm_total = np.zeros(len(V)); half_arm = {}
    for s, q in (("_l", 1), ("_r", -1)):
        sh, el, ha, pit = (b[k] * [q, 1, 1] for k in ("arm", "fore", "hand", "pit")); d = (el - sh) / np.linalg.norm(el - sh); d3 = (ha - el) / np.linalg.norm(ha - el)
        t = (V - pit) @ d; tip = int(np.argmax(x * q)); u = np.clip((V - sh) @ d, 0, np.linalg.norm(el - sh)); g = np.maximum((V - el) @ d3, 0)
        axis = np.minimum(np.linalg.norm(V - sh - u[:, None] * d, axis=1), np.linalg.norm(V - el - g[:, None] * d3, axis=1)); inside = region(m, tip, (t > 0) & (axis < .15))
        near = (t <= 0) & (t > -.1) & (axis < .18) & (x * q > pit[0] * q - .1) & (y > pit[1] - .01)  # do tronco, so o que esta acima da axila
        # o ombro comeca a ceder antes da axila: e o deltoide que puxa a camisa
        a = np.where(inside | near, lin(-.085, .085, t), 0.) * np.where(inside, 1, ss(pit[0] * q - .09, pit[0] * q - .01, x * q)); a[y > b["neck"] + .02] = 0
        p, h, c = bend(names, J, par, "arm", a); e = lin(-.075, .075, (V - el) @ (d + d3) / np.linalg.norm(d + d3)); ep, eh, ec = bend(names, J, par, "fore", e)
        i = len(names); names += ["arm" + s, "fore" + s]; J += [sh, el]; par += [1, i]
        W["arm" + s + "_h"] = h * one; W["arm" + s] = c * ep; W["fore" + s + "_h"] = c * eh; f = c * ec
        if hand:
            names.append("hand" + s); J.append(ha); par.append(i + 1); w = lin(-.035, .035, (V - ha) @ d3); wp, wh, wc = bend(names, J, par, "hand", w); W["hand" + s + "_h"] = f * wh; W["hand" + s] = f * wc; f = f * wp
        W["fore" + s] = f; arm_total += h + c
    arm_total = np.clip(arm_total, 0, 1); side = np.where(y < b["crotch"] - .03, (x > 0) * 1., ss(-.04, .04, x))
    # a dobra do quadril sobe da virilha para o lado de fora e desce na nadega
    crease = b["crotch"] + .03 + .55 * np.clip(abs(x), 0, .16) + .35 * np.clip(z, -.12, .10); p, h, c = bend(names, J, par, "thigh", lin(.12, -.12, y - crease)); body = 1 - arm_total
    for s, q in (("_l", 1), ("_r", -1)):
        th, kn, an = (b[k] * [q, 1, 1] for k in ("thigh", "shin", "foot")); w = body * (side if q > 0 else 1 - side)
        kp, kh, kc = bend(names, J, par, "shin", lin(kn[1] + .095, kn[1] - .095, y)); fp, fh, fc = bend(names, J, par, "foot", lin(an[1] + .05, an[1] - .03, y)); i = len(names)
        names += ["thigh" + s, "shin" + s, "foot" + s]; J += [th, kn, an]; par += [0, i, i + 1]
        W["thigh" + s + "_h"] = w * h; W["thigh" + s] = w * c * kp; W["shin" + s + "_h"] = w * c * kh; W["shin" + s] = w * c * kc * fp; W["foot" + s + "_h"] = w * c * kc * fh; W["foot" + s] = w * c * kc * fc
    rest = body * p; # a gola so acompanha um pouco: quem torce e o pescoco
    collar = .30 * ss(b["collar"] - .045, b["collar"], y) * ss(.13, .08, np.hypot(x, z - b["neck_at"][1])) * rest; nk = collar * .25; nh = collar - nk; rest = rest - collar
    cp, ch, cc = bend(names, J, par, "chest", lin(b["hip"] - .02, b["hip"] + .32, y)); W["hips"] = rest * cp; W["chest_h"] = rest * ch; W["chest"] = rest * cc; W["neck"] = nk; W["neck_h"] = nh; W["head"] = 0 * nk; W["head_h"] = 0 * nk
    for n in list(names):
        if n + "_h" in W: names.append(n + "_h"); J.append(J[names.index(n)]); par.append(par[names.index(n)])
    A = np.maximum(np.array([W[n] for n in names]).T, 0); A /= A.sum(1, keepdims=True)
    # alisa pela malha: nenhuma aresta com pesos muito diferentes nas pontas
    e = m.edges_unique; e = np.vstack([e, e[:, ::-1]]); M = coo_matrix((np.ones(len(e)), e.T), (len(V), len(V))).tocsr(); deg = np.maximum(np.asarray(M.sum(1)), 1)
    for _ in range(5): A = .5 * A + .5 * (M @ A) / deg
    return names, np.array(J), par, A / A.sum(1, keepdims=True)


def bind(names, J, par, b):
    """Rotacao de cada osso entre a pose original e o repouso do citizen_male, e onde as juntas ficam no repouso."""
    R = [np.eye(3)] * len(names); P = J.copy(); tip = {"arm": "fore", "thigh": "shin", "shin": "foot"}
    for i, n in enumerate(names):
        if par[i] >= 0: P[i] = P[par[i]] + R[par[i]] @ (J[i] - J[par[i]])
        if n.endswith("_h") or n.startswith("hand"): R[i] = R[par[i]]; continue
        kind, s = (n.split("_") + [""])[:2]; q = 1 if s == "l" else -1
        if kind in tip: d = J[names.index(tip[kind] + "_" + s)] - J[i]; t = REST[tip[kind] + "_" + s]
        elif kind == "fore": d = b["hand"] * [q, 1, 1] - J[i]; t = v3(.03 * q, -.25, .03)
        else: continue
        a = np.radians(b["abd"] * q if kind in ("arm", "fore") else (b["abd"] * .22 * q if kind == "thigh" else 0)); c, s_ = np.cos(a), np.sin(a)
        R[i] = arc(d, np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1]]) @ t)
    return R, P


def pose(V, J, W, R, P):
    return sum(W[:, i:i + 1] * ((V - J[i]) @ R[i].T + P[i]) for i in range(len(J)))


def sqrt_rot(R):
    """Quaternio (x, y, z, w) de metade da rotacao."""
    from scipy.spatial.transform import Rotation
    return Rotation.from_rotvec(Rotation.from_matrix(R).as_rotvec() / 2).as_quat()


def loops(m, b):
    """Aneis de malha em volta de joelhos, cotovelos e cintura: sem eles nao ha o que dobrar."""
    for o in (-.09, -.045, 0, .045, .09): m = cut(m, v3(0, b["shin"][1] + o, 0), v3(0, 1, 0))
    for o in (.02, .09, .16, .23): m = cut(m, v3(0, b["hip"] + o, 0), v3(0, 1, 0))
    for q in (1, -1):
        sh, el, ha, pit = (b[k] * [q, 1, 1] for k in ("arm", "fore", "hand", "pit")); d = (el - sh) / np.linalg.norm(el - sh); d3 = (ha - el) / np.linalg.norm(ha - el); n = d + d3; n /= np.linalg.norm(n)
        V = np.array(m.vertices); far = region(m, int(np.argmax(V[:, 0] * q)), (V - pit) @ d > .02)[m.faces].all(1)
        arm = trimesh.Trimesh(m.vertices, m.faces[far], process=False); rest = trimesh.Trimesh(m.vertices, m.faces[~far], process=False)
        for o in (-.07, -.035, 0, .035, .07): arm = cut(arm, el + n * o, n)
        m = trimesh.util.concatenate([arm, rest]); m.merge_vertices(merge_norm=True); m.remove_unreferenced_vertices()
    return m


def write(path, groups, names, par, P, R=None, J=None, Q=None, rest_uv=False):
    """groups: [(nome da malha, partes)] ou so as partes. Pele presa por v -> R (v - J), repouso em P; Q = rotacao de repouso local."""
    if not isinstance(groups[0][1], list): groups = [(os.path.basename(path)[:-4], groups)]
    B = bytearray(); bv, ac = [], []
    def add(a, ct, ty, tg=None, mm=False):
        while len(B) % 4: B.append(0)
        d = {"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes}; B.extend(a.tobytes())
        if tg: d["target"] = tg
        bv.append(d); x = {"bufferView": len(bv) - 1, "componentType": ct, "count": len(a), "type": ty}
        if mm: x["min"] = a.min(0).tolist(); x["max"] = a.max(0).tolist()
        ac.append(x); return len(ac) - 1
    lin = lambda h: [((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)]; meshes, mats = [], []
    for label, parts in groups:
      prim = []; meshes.append({"name": label, "primitives": prim})
      for n, col, V, N, F, C, B4, W in parts:
        at = {"POSITION": add(V.astype("<f4"), 5126, "VEC3", 34962, True), "NORMAL": add(N.astype("<f4"), 5126, "VEC3", 34962), "COLOR_0": add(np.c_[C, C, C, np.ones(len(C))].astype("<f4"), 5126, "VEC4", 34962),
              "JOINTS_0": add(B4.astype("<u2"), 5123, "VEC4", 34962), "WEIGHTS_0": add(W.astype("<f4"), 5126, "VEC4", 34962)}
        # onde cada ponto fica na pose original: e assim que um corte acha a pele, sem se mexer com ela (wound.gdshader)
        if rest_uv: at["TEXCOORD_0"] = add(V[:, :2].astype("<f4"), 5126, "VEC2", 34962); at["TEXCOORD_1"] = add(np.c_[V[:, 2], V[:, 2] * 0].astype("<f4"), 5126, "VEC2", 34962)
        mats.append({"name": n, "pbrMetallicRoughness": {"baseColorFactor": lin(col) + [1], "roughnessFactor": COLOR[n][1], "metallicFactor": 0}, "doubleSided": n == "cabelo"})
        prim.append({"attributes": at, "indices": add(F.astype("<u4").ravel(), 5125, "SCALAR", 34963), "material": len(mats) - 1})
    M = np.tile(np.eye(4), (len(P), 1, 1)); M[:, 3, :3] = -P
    if R is not None:
        G = [None] * len(P)  # rotacao global de repouso
        for i, p in enumerate(par): G[i] = (G[p] if p >= 0 else np.eye(3)) @ (rot3(Q[i]) if Q and i in Q and not names[i].endswith("_h") else np.eye(3))
        for i in range(len(P)): L = G[i].T @ R[i]; M[i, :3, :3] = L.T; M[i, 3, :3] = -L @ J[i]
    ibm = add(M.reshape(-1, 16).astype("<f4"), 5126, "MAT4")
    nodes = [{"name": g_["name"], "mesh": k, "skin": 0} for k, g_ in enumerate(meshes)]; K = len(nodes)
    for i, n in enumerate(names):
        o = P[i] - (P[par[i]] if par[i] >= 0 else 0); o = (G[par[i]].T @ o) if R is not None and par[i] >= 0 else o; nodes.append({"name": n, "translation": o.tolist()})
        if Q and i in Q: nodes[-1]["rotation"] = [float(a) for a in Q[i]]
    for i, p in enumerate(par):
        if p >= 0: nodes[p + K].setdefault("children", []).append(i + K)
    while len(B) % 4: B.append(0)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(K + 1))}], "nodes": nodes, "meshes": meshes, "materials": mats,
         "skins": [{"joints": list(range(K, len(names) + K)), "inverseBindMatrices": ibm}], "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(B)}]}
    t = json.dumps(g, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
    open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(B)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(B), b"BIN\0") + B)


def rot3(q):
    from scipy.spatial.transform import Rotation
    return Rotation.from_quat(q).as_matrix()


def halves(names, par, R, Q=None):
    """Repouso das meias-juntas: metade da diferenca de prisao entre pai e filho. O jogo eleva ao quadrado para recupera-la."""
    out = dict(Q or {})
    for i, n in enumerate(names):
        if n.endswith("_h"):
            c = names.index(n[:-2]); out[i] = sqrt_rot((rot3(out[c]).T if c in out else np.eye(3)) @ R[c] @ R[par[c]].T)
    return out


def waist_normal(b):
    n = v3(0, 1, b["slope"]); return n / np.linalg.norm(n)


def body(kind):
    if kind in DERIVED and kind not in _cache:
        b = BODIES[kind]; low, _ = body(b["base"]); V = np.array(low.vertices) * b["scale"]; o = BODIES[b["base"]]
        if b["slim"]:  # a barriga e as costas recuam; bracos ficam
            y0, y1 = b["crotch"] + .02, b["collar"] - .10; mid = (y0 + y1) / 2; u = np.clip((V[:, 1] - y0) / (y1 - y0), 0, 1); band = ss(0, .3, u) * ss(1, .72, u) * (abs(V[:, 0]) < b["pit"][0] + .03); lim = (.115 if b["base"] == "gordo" else .10) * np.sqrt(np.clip(1 - (V[:, 0] / (b["pit"][0] + .06)) ** 2, 0, 1))
            V[:, 2] -= band * np.maximum(0, V[:, 2] - lim) * b["slim"]; wide = b["pit"][0] * .86; V[:, 0] -= np.sign(V[:, 0]) * band * np.maximum(0, abs(V[:, 0]) - wide) * b["slim"] * .6
        _cache[kind] = (trimesh.Trimesh(V, low.faces, process=False), None)
    if kind not in _cache:
        b = BODIES[kind]; m = load(b["file"]); lo, hi = m.bounds; s = b["h"] / (hi[1] - lo[1]); m.vertices = (m.vertices - [0, lo[1], 0]) * s
        c = m.triangles_center; up = c[:, 1] > b["collar"]
        own = trimesh.Trimesh(m.vertices, m.faces[up], process=False); own.remove_unreferenced_vertices()
        low = trimesh.Trimesh(m.vertices, m.faces[~up], process=False); low.remove_unreferenced_vertices()
        low = simplify(low, 5400)
        low = cut(low, v3(0, b["waist"], 0), waist_normal(b)); low = cut(low, v3(0, b["shoe"], 0), v3(0, 1, 0))
        for q in (1, -1): d = (b["hand"] - b["fore"]) * [q, 1, 1]; low = cut(low, b["cuff"] * [q, 1, 1], d / np.linalg.norm(d))
        low = loops(low, b)
        _cache[kind] = (low, simplify(own, 2600))
    return _cache[kind]


def no_crumbs(m, b, tips=None):
    """Tira lascas soltas em volta da gola, sobras do corte da cabeca original."""
    a = m.face_adjacency; n = len(m.faces); _, l = connected_components(coo_matrix((np.ones(len(a)), a.T), (n, n)), directed=False); size = np.bincount(l)[l]
    keep = (size > 150) | (m.triangles_center[:, 1] < b["collar"] - .06); r = trimesh.Trimesh(m.vertices, m.faces[keep], process=False); r.remove_unreferenced_vertices()
    return r, None if tips is None else tips[keep]


def person(name, index):
    kind, h, style, hair_color, *face = PEOPLE[name]; b = dict(BODIES[kind]); low, own = body(kind); base = b.get("base", kind); pieces = []; k_ = b.get("scale", v3(1, 1, 1))
    tips = (low.triangles_center[:, 1] > 1.432 * k_[1]) & (np.hypot(low.triangles_center[:, 0] / k_[0], low.triangles_center[:, 2] / k_[2] + .02) > .075) if base == "neutra" else np.zeros(len(low.faces), bool)
    if h is not None and tips.any():  # pontas do cabelo original que sobram na gola
        low = trimesh.Trimesh(low.vertices, low.faces[~tips], process=False); low.remove_unreferenced_vertices(); tips = tips[~tips]  # (malha, material por face)
    low, tips = no_crumbs(low, b, tips)
    c = low.triangles_center; q = np.where(c[:, 0] > 0, 1, -1); mat = np.full(len(c), "camisa", object); mat[(c - [0, b["waist"], 0]) @ waist_normal(b) < 0] = "calca"; mat[c[:, 1] < b["shoe"]] = "sapato"
    d = b["hand"] - b["fore"]; d = d / np.linalg.norm(d); arm = np.c_[abs(c[:, 0]), c[:, 1:]]; tip = b["pit"][0] + .06
    mat[(arm[:, 0] > tip) & (c[:, 1] > b["shoe"] + .3) & ((arm - b["cuff"]) @ d > 0) & (arm[:, 0] > b["cuff"][0] - .06)] = "pele"
    sleeve = (arm[:, 0] > b["cuff"][0] - .13 * k_[0]) & (c[:, 1] > .6) & (mat == "calca"); mat[sleeve] = "camisa"
    mat[tips] = "cabelo"
    pieces.append((low, mat))
    if h is None:
        c = own.triangles_center; mat = np.full(len(c), "pele", object)
        if kind in OWN_FACE:
            fy, rx, ry, fz = OWN_FACE[kind]; face_ = ((c[:, 0] / rx) ** 2 + ((c[:, 1] - fy) / ry) ** 2 < 1) & (c[:, 2] > fz); neck_ = (c[:, 1] < fy - ry * .75) & (np.hypot(c[:, 0], c[:, 2]) < b["neck_r"] * 1.35)
            mat[~face_ & ~neck_] = "cabelo"
        else: mat[(abs(c[:, 0]) < .052) & (abs(c[:, 1] - 1.598) < .024) & (c[:, 2] > .055)] = "cabelo"  # bigode
        skin = np.zeros(len(own.vertices), bool); skin[own.faces[mat == "pele"]] = True
        f, tube, b["neck_at"], b["head_at"], lift = throat(own, b, skin, .014, guess={"senhora": 1.362, "neutra": 1.476, "gordo": 1.575}[kind]); pieces.append((f, mat))
    else:
        f = head(h, b)
        if face: o = v3(0, b["top"] - .118, b["nose"] - .115); f.vertices = (f.vertices - o) * v3(*face[0]) + o
        f, tube, b["neck_at"], b["head_at"], lift = throat(f, b); center = v3(0, b["top"] - .118 + lift, b["nose"] - .115)
        hair = cabelo.leve(cabelo.constroi(f, center, **cabelo.ESTILOS[style]), 1900 if cabelo.ESTILOS[style].get("curls") else 1100)
        f = simplify(f, 2100); pieces.append((f, np.full(len(f.faces), "pele", object))); pieces.append((hair, np.full(len(hair.faces), "cabelo", object)))
    pieces.append((tube, np.full(len(tube.faces), "pele", object)))
    full = trimesh.util.concatenate([p[0] for p in pieces]); mat = np.concatenate([p[1] for p in pieces])
    names, J, par, W = rig(low, b, True); R, P = bind(names, J, par, b); V = np.array(low.vertices); low_y = pose(V, J, W, R, P)[:, 1].min()
    # cranio e cabelo vao inteiros com a cabeca; so o pescoco torce
    n = len(full.vertices); t = len(tube.vertices); W2 = np.zeros((n - len(low.vertices), len(names))); W2[:, names.index("head")] = 1; W2[-t:] = neck_weights(tube.vertices[:, 1], names, J)
    V = np.array(full.vertices); W = np.vstack([W, W2]); P[:, 1] -= low_y
    m = trimesh.Trimesh(V, full.faces, process=False); N = np.array(m.vertex_normals); C = .3 + .7 * ao(m, V, N)
    o = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, o, 1); w /= w.sum(1, keepdims=True); parts = []
    for n in COLOR:
        F = m.faces[mat == n]
        if len(F) == 0: continue
        u, i = np.unique(F, return_inverse=True); col = hair_color if n == "cabelo" else (TONE.get(name, SKIN[index % len(SKIN)]) if n == "pele" else COLOR[n][0]); parts.append((n, col, V[u], N[u], i.reshape(-1, 3), C[u], o[u], w[u]))
    write(os.path.join(OUT, name + ".glb"), parts, names, par, P, R, J, halves(names, par, R), True)
    print(name, kind, h, style, "%d tri, %.2f m, subiu %.3f, pescoco %.3f..%.3f" % (len(m.faces), V[:, 1].max(), lift, b["neck_at"][0], b["head_at"][0]), flush=True)


if __name__ == "__main__":
    sys.exit("Os moradores agora saem de tools/people_blender.py + tools/people_build.py; este arquivo e so a caixa de ferramentas deles e do jogador.")
