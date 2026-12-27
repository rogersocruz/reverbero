#!/usr/bin/env python3
"""Converte captura de movimento real (CMU Graphics Lab, uso livre) para o esqueleto do jogo.
Baixa os .bvh, recorta, fecha os ciclos e grava assets/animations/human.tres (AnimationLibrary). O jogo NAO precisa deste script.
Uso: python3 tools/make_animations.py [pasta_com_bvh] [clipes...]   (com nomes, refaz so esses e guarda os outros)   Precisa de numpy e scipy. Fontes em docs/creditos.md.

Todo ciclo de locomocao comeca com o pe ESQUERDO tocando o chao na frente: assim a mistura andar/correr/agachar fica em fase.
metadata/speed = velocidade real do clipe (m/s); metadata/steps = fases (0..1) em que cada pe toca o chao."""
import json, os, struct, sys, tempfile, urllib.request
import numpy as np
from scipy.signal import find_peaks
from scipy.spatial.transform import Rotation as R

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CACHE = sys.argv[1] if len(sys.argv) > 1 else tempfile.mkdtemp()
URL = "https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/%03d/%s.bvh"
FPS = 30
# nome: (arquivo, inicio s, fim s, tipo, opcoes)
CLIPS = {
    "walk": ("07_01", 0, 9, "cycle", {}),
    "walk_a": ("136_20", 3, 8, "cycle", {}),
    "walk_b": ("104_02", 1, 4.6, "cycle", {}),
    "walk_c": ("82_08", 9.4, 13.6, "cycle", {}),
    "walk_d": ("35_01", 0, 9, "cycle", {}),
    "walk_old": ("142_07", 0, 99, "cycle", {"long": .42}),
    "walk_e": ("142_13", 0, 99, "cycle", {"long": .8}),
    "limp": ("77_20", 2.0, 11.5, "cycle", {"long": .3, "straight": .6}),
    "run": ("09_09", 0, 9, "cycle", {}),
    "run_b": ("35_20", 0, 9, "cycle", {}),
    "run_c": ("16_36", 0, 9, "cycle", {}),
    "run_scared": ("127_03", 1.7, 4.2, "cycle", {}),
    "crouch_walk": ("136_09", 3.2, 9, "cycle", {"lower": .24}),
    "crouch": ("136_09", 1.45, 2.05, "sway", {"lower": .3}),
    "idle_a": ("82_08", .3, 3.6, "sway", {}),
    "idle_b": ("18_08", 5.0, 9.0, "sway", {}),
    "idle_c": ("40_11", .2, 4.6, "sway", {}),
    "talk": ("18_08", 9.4, 14.3, "loop", {}),
    "sit_down": ("143_18", .55, 1.6, "once", {}),
    "sit": ("14_31", 3.0, 6.4, "sway", {}),
    "stand_up": ("143_18", 2.2, 3.05, "once", {}),
    "jump_air": ("16_02", 1.80, 2.33, "once", {}),
    "jump_land": ("16_02", 2.28, 3.05, "once", {}),
    "scared": ("79_73", 1.6, 4.6, "sway", {}),
    "kneel": ("26_09", .5, 2.1, "once", {}),
    "kneeling": ("26_09", 2.05, 2.55, "sway", {}),
    "rise": ("26_09", 2.6, 3.7, "once", {}),
    "drink": ("13_09", .6, 3.9, "once", {}),
    "cook": ("79_12", 1.5, 7.0, "loop", {}),
    "sweep": ("13_23", 6.0, 13.0, "loop", {}),
    "wash": ("13_20", 3.0, 9.0, "loop", {}),
    "wave": ("13_26", 5.6, 7.9, "once", {}),
    "talk_b": ("ual1:Idle_Talking_Loop", 0, 9, "loop", {}),
    "arms_folded": ("ual2:Idle_FoldArms_Loop", 0, 9, "loop", {}),
    "hit_chest": ("ual1:Hit_Chest", 0, 9, "once", {"rate": .7}),
    "hit_head": ("ual1:Hit_Head", 0, 9, "once", {"rate": .75}),
    "stagger": ("22_12", 0, 1.25, "once", {}),
    "eat": ("80_24", 1.7, 7.4, "loop", {}),
    "idle_d": ("139_02", .3, 7.4, "sway", {}),
    "idle_hips": ("137_28", 19.0, 20.4, "sway", {}),
    "stretch": ("143_30", .3, 2.85, "once", {"rate": .75}),
    "shrug": ("141_21", .35, 1.45, "once", {"rate": .75}),
    "talk_c": ("19_08", 10.0, 14.6, "loop", {}),
    "talk_d": ("19_08", .9, 5.0, "loop", {}),
    "walk_sad": ("82_10", 1.9, 4.7, "cycle", {}),
    "cry": ("80_45", 1.7, 9.8, "loop", {}),
    # quedas: comecam de pe na origem; levantar: termina de pe na origem. metadata/start e end dizem onde fica o quadril e para onde aponta a cabeca
    "fall": ("90_18", .45, 1.9, "once", {"body": "start"}),
    "trip": ("140_01", .9, 4.55, "once", {"body": "start", "reverse": True, "rate": 3.0, "ease": 1.35}),
    "die_back": ("ual1:Death01", 0, 1.95, "once", {"body": "start"}),
    "die_front": ("140_01", .9, 4.9, "once", {"body": "start", "reverse": True, "rate": 2.1, "ease": 1.5}),
    "die_side": ("113_08", .75, 4.4, "once", {"body": "start", "rate": 1.9, "ease": 1.15}),
    "get_up_back": ("140_08", 1.9, 5.15, "once", {"body": "end", "rate": 1.35}),
    "get_up_front": ("140_01", 1.1, 4.75, "once", {"body": "end", "rate": 1.5}),
}
MAP = {"hips": "Hips", "chest": "Spine1", "neck": "Neck1", "head": "Head", "arm_l": "LeftArm", "fore_l": "LeftForeArm", "arm_r": "RightArm", "fore_r": "RightForeArm",
       "thigh_l": "LeftUpLeg", "shin_l": "LeftLeg", "foot_l": "LeftFoot", "thigh_r": "RightUpLeg", "shin_r": "RightLeg", "foot_r": "RightFoot"}
TIP = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand", "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot",
       "RightUpLeg": "RightLeg", "RightLeg": "RightFoot", "LeftFoot": "LeftToeBase", "RightFoot": "RightToeBase"}


def read_bvh(clip):
    p = os.path.join(CACHE, clip + ".bvh")
    if not os.path.exists(p):
        urllib.request.urlretrieve(URL % (int(clip.split("_")[0]), clip), p)
    L = open(p).read().split("\n"); names, par, off, st, i = [], [], [], [], 0
    while "MOTION" not in L[i]:
        w = L[i].split()
        if w and w[0] in ("ROOT", "JOINT"): names.append(w[1]); par.append(st[-1] if st else -1); off.append(None); st.append(len(names) - 1)
        elif w and w[0] == "End": st.append(-9)
        elif w and w[0] == "OFFSET" and st[-1] != -9: off[st[-1]] = [float(a) for a in w[1:4]]
        elif w and w[0] == "}": st.pop()
        i += 1
    ft = float(L[i + 2].split()[-1])
    D = np.array([[float(a) for a in l.split()] for l in L[i + 3:] if l.strip()])[1:]  # o 1o quadro e a pose T
    n = len(names); rot = R.from_euler("ZYX", D[:, 3:].reshape(-1, 3), degrees=True).as_matrix().reshape(-1, n, 3, 3)
    G = np.zeros_like(rot); P = np.zeros((len(D), n, 3)); off = np.array(off)
    for j, q in enumerate(par):
        G[:, j] = rot[:, j] if q < 0 else G[:, q] @ rot[:, j]
        P[:, j] = D[:, :3] + off[j] if q < 0 else P[:, q] + G[:, q] @ off[j]
    return {k: i for i, k in enumerate(names)}, G, P, off, ft


def read_glb(clip):
    """Clipe de biblioteca em glTF ("ual1:Death01"): as mesmas saidas de read_bvh, com a pose de repouso no lugar da pose T."""
    lib, want = clip.split(":"); b = open(os.path.join(CACHE, lib + ".glb"), "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; c = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]; assert a["componentType"] == 5126
        return np.frombuffer(B, "<f4", a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c).astype(float)
    N = j["nodes"]; par = [-1] * len(N); order = []
    for i, x in enumerate(N):
        for c in x.get("children", []): par[c] = i
    def go(i):
        order.append(i)
        for c in N[i].get("children", []): go(c)
    for i in range(len(N)):
        if par[i] < 0: go(i)
    T = {i: np.array(x.get("translation", [0, 0, 0]), float) for i, x in enumerate(N)}; Q = {i: np.array(x.get("rotation", [0, 0, 0, 1]), float) for i, x in enumerate(N)}
    an = next(a for a in j["animations"] if a["name"] == want); end = max(acc(s["input"]).max() for s in an["samplers"]); m = max(2, round(end * 60)); t = np.linspace(0, end, m + 1); ch = {}
    for c in an["channels"]:
        s = an["samplers"][c["sampler"]]; k, v = acc(s["input"])[:, 0], acc(s["output"]); i = np.clip(np.searchsorted(k, t, "right") - 1, 0, max(0, len(k) - 2)); e = np.minimum(i + 1, len(k) - 1); f = np.clip((t - k[i]) / np.maximum(k[e] - k[i], 1e-6), 0, 1)[:, None]; a, z = v[i], v[e]
        if c["target"]["path"] == "rotation": z = np.where((a * z).sum(1, keepdims=True) < 0, -z, z)
        ch[c["target"]["node"], c["target"]["path"]] = a * (1 - f) + z * f
    def fk_(rest):
        G, P = {}, {}
        for i in order:
            q = np.tile(Q[i], (len(t), 1)) if rest else ch.get((i, "rotation"), np.tile(Q[i], (len(t), 1))); o = np.tile(T[i], (len(t), 1)) if rest else ch.get((i, "translation"), np.tile(T[i], (len(t), 1))); g = R.from_quat(q).as_matrix(); p = par[i]
            G[i] = g if p < 0 else G[p] @ g; P[i] = o if p < 0 else P[p] + (G[p] @ o[..., None])[..., 0]
        return G, P
    G0, P0 = fk_(True); G, P = fk_(False); s = {"l": "Left", "r": "Right"}; ix, Gs, Ps, off = {}, [], [], []
    names = {"Hips": ("DEF-hips", "pelvis"), "Spine1": ("DEF-spine.003", "spine_03"), "Neck1": ("DEF-neck", "neck_01"), "Head": ("DEF-head", "Head")}
    for k, w in s.items():
        for o, a, u in (("Arm", "upper_arm", "upperarm"), ("ForeArm", "forearm", "lowerarm"), ("Hand", "hand", "hand"), ("UpLeg", "thigh", "thigh"), ("Leg", "shin", "calf"), ("Foot", "foot", "foot"), ("ToeBase", "toe", "ball")): names[w + o] = ("DEF-%s.%s" % (a, k.upper()), "%s_%s" % (u, k))
    up = {"LeftForeArm": "LeftArm", "LeftHand": "LeftForeArm", "LeftLeg": "LeftUpLeg", "LeftFoot": "LeftLeg", "LeftToeBase": "LeftFoot"}; up.update({a.replace("Left", "Right"): b.replace("Left", "Right") for a, b in list(up.items())}); by = {x.get("name"): i for i, x in enumerate(N)}
    at = {k: next(by[n] for n in v if n in by) for k, v in names.items()}
    for k, i in at.items(): ix[k] = len(ix); Gs.append(G[i] @ np.transpose(G0[i], (0, 2, 1))); Ps.append(P[i]); off.append(P0[i][0] - (P0[at[up[k]]][0] if k in up else 0))
    order_ = sorted(ix, key=lambda k: k != "Hips"); ix = {k: n for n, k in enumerate(order_)}; old = list(at)
    return ix, np.stack([Gs[old.index(k)] for k in order_], 1), np.stack([Ps[old.index(k)] for k in order_], 1), np.array([off[old.index(k)] for k in order_]), end / m


def skeleton():
    b = open(os.path.join(ROOT, "assets", "models", "citizen_male.glb"), "rb").read()
    N = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])["nodes"]; out = {}
    def go(i, p):
        out[N[i]["name"]] = (p, np.array(N[i]["translation"]))
        for c in N[i].get("children", []): go(c, N[i]["name"])
    go(next(i for i, x in enumerate(N) if x["name"] == "hips"), None)
    return out  # pai antes do filho


SK = skeleton()
REST_TIP = {"arm": np.array([.03, -.25, .03]), "foot": np.array([0, -.216, .976])}


def arc(a, b):
    """Menor rotacao que leva a direcao a em b (b pode ser uma serie)."""
    a = np.broadcast_to(a, np.shape(b)) / np.linalg.norm(a, axis=-1, keepdims=True); b = b / np.linalg.norm(b, axis=-1, keepdims=True)
    c = np.cross(a, b); s = np.linalg.norm(c, axis=-1, keepdims=True); ang = np.arctan2(s, (a * b).sum(-1, keepdims=True))
    return R.from_rotvec(c / np.maximum(s, 1e-9) * ang).as_matrix()


def fk(G, hips):
    P = {}
    for k, (p, o) in SK.items():
        P[k] = hips if p is None else P[p] + G[p] @ o
    return P


def soles(G, P):
    return np.stack([P["foot" + s][:, 1] + (G["foot" + s] @ np.array(q))[:, 1] for s in ("_l", "_r") for q in ((0, -.07, .15), (0, -.08, -.05))], 1).min(1)


def retarget(clip):
    ix, G0, P0, off, ft = read_glb(clip) if ":" in clip else read_bvh(clip)
    leg = np.linalg.norm(off[ix["LeftLeg"]]) + np.linalg.norm(off[ix["LeftFoot"]])
    mine = np.linalg.norm(SK["shin_l"][1]) + np.linalg.norm(SK["foot_l"][1])
    G = {}
    for k, m in MAP.items():
        g = G0[:, ix[m]]
        if m in TIP:  # alinha a direcao de repouso do nosso osso com a do ator
            kind = k[:-2]; side = 1 if k.endswith("_l") else -1
            mine_dir = {"thigh": SK["shin" + k[-2:]][1], "shin": SK["foot" + k[-2:]][1], "arm": SK["fore" + k[-2:]][1], "fore": REST_TIP["arm"] * [side, 1, 1], "foot": REST_TIP["foot"]}[kind]
            g = g @ arc(np.array(mine_dir, float), off[ix[TIP[m]]])
        G[k] = g
    G["neck"] = R.from_matrix(G["chest"]).as_matrix()
    G["neck"] = R.from_rotvec(R.from_matrix(np.transpose(G["chest"], (0, 2, 1)) @ G["head"]).as_rotvec() * .5).as_matrix(); G["neck"] = G["chest"] @ G["neck"]
    # quadril do ator fica no centro da bacia; o nosso tambem
    return G, P0[:, 0] * mine / leg, ft


def turn(G, H, yaw):
    r = R.from_euler("y", yaw).as_matrix()
    return {k: r @ g for k, g in G.items()}, H @ r.T


def legs_ik(G, H, lower, lift={}):
    """Abaixa o quadril mantendo os pes onde estavam (ou `lift` metros acima)."""
    P = fk(G, H); H = H - [0, lower, 0]; P2 = fk(G, H)
    for s in ("_l", "_r"):
        a, b = np.linalg.norm(SK["shin" + s][1]), np.linalg.norm(SK["foot" + s][1])
        hip, ank = P2["thigh" + s], P["foot" + s] + np.multiply.outer(lift.get(s, np.zeros(len(H))), [0, 1, 0]); d = ank - hip; D = np.clip(np.linalg.norm(d, axis=1), .2, (a + b) * .999)[:, None]; u = d / np.linalg.norm(d, axis=1, keepdims=True)
        fwd = G["hips"] @ np.array([.12 if s == "_l" else -.12, 0, 1.]); fwd = fwd - (fwd * u).sum(1, keepdims=True) * u; fwd /= np.linalg.norm(fwd, axis=1, keepdims=True)
        c = (a * a + D * D - b * b) / (2 * a * D); knee = hip + u * a * c + fwd * a * np.sqrt(np.maximum(0, 1 - c * c))
        for bone, tip, new in (("thigh" + s, SK["shin" + s][1], knee - hip), ("shin" + s, SK["foot" + s][1], hip + u * D - knee)):
            G[bone] = arc(G[bone] @ tip, new) @ G[bone]
    return G, H


def to_local(G):
    return {k: R.from_matrix(G[k] if p is None else np.transpose(G[p], (0, 2, 1)) @ G[k]) for k, (p, _) in SK.items()}


def sample(x, t):
    i = np.clip(t, 0, len(x) - 1); a = np.floor(i).astype(int); b = np.minimum(a + 1, len(x) - 1); f = (i - a).reshape(-1, *[1] * (x.ndim - 1))
    y = x[a] * (1 - f) + x[b] * f
    if x.ndim == 3: y = R.from_matrix(y).as_matrix()
    return y


def make(name):
    clip, t0, t1, kind, o = CLIPS[name]
    G, H, ft = retarget(clip); a, b = int(t0 / ft), min(int(t1 / ft), len(H) - 1); meta = {}
    if o.get("long"):  # captura comprida, com voltas: procura nela o passo mais reto e mais igual ao seguinte
        P = fk(G, H); f = G["hips"] @ np.array([0, 0, 1.]); f[:, 1] = 0; f /= np.linalg.norm(f, axis=1, keepdims=True); s = ((P["foot_l"] - P["foot_r"]) * f).sum(1)
        pk = [p for p in find_peaks(s, distance=int(.5 / ft), prominence=.12)[0] if a <= p <= b]; best = None
        rel = np.concatenate([np.transpose(G["hips"], (0, 2, 1)) @ (P[k] - H)[..., None] for k in P], 1)[..., 0]
        for p, q in zip(pk, pk[1:]):
            d = (H[q] - H[p]) * [1, 0, 1]; n = np.linalg.norm(d)
            if n < o["long"] or (q - p) * ft > 2.4 or min(f[p] @ d, f[q] @ d, f[(p + q) // 2] @ d) < o.get("straight", .9) * n: continue
            c = np.abs(rel[p] - rel[q]).mean()
            if best is None or c < best[0]: best = (c, p, q)
        assert best, name
        a, b = best[1:]
    if o.get("reverse") or "body" in o:
        G = {k: g[a:b + 1][::-1 if o.get("reverse") else 1] for k, g in G.items()}; H = H[a:b + 1][::-1 if o.get("reverse") else 1]; a, b = 0, len(H) - 1
    seg = H[a:b]
    if o.get("body") == "end": f = (G["hips"][b - 10:b] @ np.array([0, 0, 1.])).mean(0); yaw = -np.arctan2(f[0], f[2])
    elif kind == "cycle":
        d = seg[-1] - seg[0]; yaw = -np.arctan2(d[0], d[2])
    else:
        f = (G["hips"][a:b if kind != "once" else a + 10] @ np.array([0, 0, 1.])).mean(0); yaw = -np.arctan2(f[0], f[2])
    G, H = turn(G, H, yaw)
    if kind == "cycle":
        P = fk(G, H); s = P["foot_l"][:, 2] - P["foot_r"][:, 2]
    if kind == "cycle" and not o.get("long"):
        pk = [p for p in find_peaks(s, distance=int(.4 / ft), prominence=.2)[0] if a <= p <= b]
        assert len(pk) > 1, name
        rel = np.concatenate([P[k] - H for k in P], 1); vel = np.gradient(rel, axis=0) * .08 / ft
        cost = [np.abs(rel[p] - rel[q]).mean() + np.abs(vel[p] - vel[q]).mean() for p, q in zip(pk, pk[1:])]
        i = int(np.argmin(cost)); a, b = pk[i], pk[i + 1]
    if kind == "cycle":
        meta["speed"] = float((H[b, 2] - H[a, 2]) / ((b - a) * ft)); meta["steps"] = [0.0, float(np.argmin(s[a:b]) / (b - a))]
    T = (b - a) * ft / o.get("rate", 1); n = max(8, round(T * FPS)); t = a + (np.arange(n + 1) / n) ** o.get("ease", 1) * (b - a)
    G = {k: sample(g, t) for k, g in G.items()}; H = sample(H, t); u = np.arange(n + 1) / n
    if kind == "cycle":
        H[:, 2] -= H[0, 2] + (H[-1, 2] - H[0, 2]) * u; H[:, 2] -= H[:, 2].mean()
        H[:, 0] -= H[0, 0] + (H[-1, 0] - H[0, 0]) * u; H[:, 0] -= H[:, 0].mean()
    elif "body" in o: H[:, [0, 2]] -= H[0 if o["body"] == "start" else -1, [0, 2]]
    else: H[:, [0, 2]] -= H[:, [0, 2]].mean(0) if kind != "once" else H[:, [0, 2]]
    # chao: o piso do estudio pode estar torto; tira a rampa e encosta a sola
    low = soles(G, fk(G, H))
    if kind == "cycle":
        H[:, 1] -= (H[-1, 1] - H[0, 1]) * u; low = soles(G, fk(G, H))
        if name.startswith("run"): H[:, 1] -= low.min()  # correndo ha voo: so o ponto mais baixo toca
        else: H[:, 1] -= np.convolve(np.r_[low[-4:-1], low, low[1:4]], np.ones(7) / 7, "valid")
    elif "body" in o:
        H[:, 1] -= low[0 if o["body"] == "start" else -1]
        for _ in range(3):
            P = fk(G, H); r = {"hips": .1, "chest": .12, "head": .1, "foot_l": .07, "foot_r": .07, "shin_l": .06, "shin_r": .06, "fore_l": .05, "fore_r": .05}
            gap = np.min([P[k][:, 1] - r[k] for k in r], 0); down = np.clip((.5 - H[:, 1]) / .2, 0, 1)  # de pe so nao afunda; deitado, encosta
            H[:, 1] -= np.convolve(np.pad(np.where(gap < 0, gap, gap * down), 2, "edge"), np.ones(5) / 5, "valid")
        P = fk(G, H)
        for w, i in (("start", 0), ("end", -1)): d = P["head"][i] - H[i]; meta[w] = [float(H[i, 0]), float(H[i, 2]), float(np.arctan2(d[0], d[2]))]
    else: H[:, 1] -= np.convolve(np.pad(low, 4, "edge"), np.ones(9) / 9, "valid")
    if "lower" in o:
        G, H = legs_ik(G, H, o["lower"])
        P = fk(G, H); G, H = legs_ik(G, H, 0, {s: np.maximum(0, -np.min([P["foot" + s][:, 1] + (G["foot" + s] @ np.array(q))[:, 1] for q in ((0, -.07, .15), (0, -.08, -.05))], 0)) for s in ("_l", "_r")})
    Q = to_local(G)
    if kind == "sway":  # vai e volta: respiracao e balanco sem emenda
        w = (1 - np.cos(np.linspace(0, 2 * np.pi, 2 * n + 1))) / 2 * n
        H = sample(H, w); Q = {k: R.from_matrix(sample(q.as_matrix(), w)) for k, q in Q.items()}; n *= 2; T *= 2.2; u = np.arange(n + 1) / n
    elif kind in ("cycle", "loop"):  # espalha a diferenca entre fim e comeco pelo ciclo todo
        k_ = u if kind == "cycle" else np.clip((u - .8) / .2, 0, 1) ** 2 * (3 - 2 * np.clip((u - .8) / .2, 0, 1))
        H = H + (H[0] - H[-1]) * k_[:, None]
        for k, q in Q.items(): Q[k] = q * R.from_rotvec((q[-1].inv() * q[0]).as_rotvec()[None] * k_[:, None])
    return T, H, Q, kind in ("cycle", "loop", "sway"), meta


def main():
    out, data = [], []; path = os.path.join(ROOT, "assets", "animations", "human.tres"); only = sys.argv[2:]; old = {}
    if only:
        for b in open(path).read().split("[sub_resource ")[1:]: old[b.split('id="')[1].split('"')[0]] = "[sub_resource " + b.split("\n[resource]")[0].rstrip()
    fmt = lambda v: ", ".join("%.5g" % x for x in np.ravel(v))
    for name in CLIPS:
        if only and name not in only:
            out.append(old[name]); data.append('&"%s": SubResource("%s")' % (name, name)); continue
        T, H, Q, loop, meta = make(name); times = np.linspace(0, T, len(H)); one = np.ones(len(H))
        s = ['[sub_resource type="Animation" id="%s"]' % name, 'resource_name = "%s"' % name, "length = %.5f" % T, "loop_mode = %d" % loop, "step = %.5f" % (1 / FPS)]
        tracks = [("position_3d", "hips", H - SK["hips"][1])] + [("rotation_3d", k, q.as_quat()) for k, q in Q.items()]
        for i, (ty, bone, v) in enumerate(tracks):
            if ty == "position_3d": v = v + SK["hips"][1]
            else:
                v = v.copy()
                for m in range(1, len(v)):
                    if v[m] @ v[m - 1] < 0: v[m] = -v[m]
            s += ['tracks/%d/type = "%s"' % (i, ty), "tracks/%d/imported = false" % i, "tracks/%d/enabled = true" % i, 'tracks/%d/path = NodePath("Skeleton3D:%s")' % (i, bone),
                  "tracks/%d/interp = 1" % i, "tracks/%d/loop_wrap = true" % i, "tracks/%d/keys = PackedFloat32Array(%s)" % (i, fmt(np.c_[times, one, v]))]
        s += ["metadata/%s = %s" % (k, json.dumps(v)) for k, v in meta.items()]
        out.append("\n".join(s)); data.append('&"%s": SubResource("%s")' % (name, name))
        print("%-12s %5.2fs  quadril %.2f..%.2f  %s" % (name, T, H[:, 1].min(), H[:, 1].max(), meta))
    os.makedirs(os.path.join(ROOT, "assets", "animations"), exist_ok=True)
    with open(path, "w") as f:
        f.write('[gd_resource type="AnimationLibrary" load_steps=%d format=3]\n\n' % (len(out) + 1) + "\n\n".join(out) + "\n\n[resource]\n_data = {\n" + ",\n".join(data) + "\n}\n")


if __name__ == "__main__":
    main()
