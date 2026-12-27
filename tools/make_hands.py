#!/usr/bin/env python3
"""Maos do jogador: assets_src/detached-sleeved-hands.glb -> assets_src/hand_{right,left}.glb, com ossos nos dedos.
Depois tools/make_player.py as costura no corpo.
O jogo NAO precisa deste script. Uso: python3 tools/make_hands.py [pasta_das_malhas]

Saida: pulso na origem, dedos para -Z, palma para baixo. Sem rotacao de repouso: girar em X negativo fecha os dedos.
A esquerda e o espelho da direita, para as duas obedecerem as mesmas poses."""
import json, os, struct, sys
import numpy as np, trimesh
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_people as mp
from make_people import v3, ss

SCALE = .30
WRIST = v3(-.56, -.03, .33)
ELBOW = v3(-.52, -.02, -.70)
# juntas vistas de cima (x, z) na malha original; a altura sai da propria malha
FINGERS = {"thumb": [(-.415, .40), (-.350, .50), (-.293, .60), (-.262, .705)], "index": [(-.455, .585), (-.452, .745), (-.450, .845), (-.448, .90)], "middle": [(-.545, .605), (-.542, .770), (-.540, .880), (-.540, .955)],
           "ring": [(-.635, .575), (-.635, .745), (-.635, .845), (-.632, .91)], "pinky": [(-.715, .515), (-.725, .660), (-.730, .745), (-.732, .81)]}
SPLIT = (-.500, -.598, -.690) # vaos entre indicador, medio, anelar e minimo


def shirt():
    b = open(os.path.join(mp.HERE, "..", "assets", "models", "citizen_male.glb"), "rb").read(); m = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])["materials"]
    f = lambda c: "%02x" % round(255 * (1.055 * c ** (1 / 2.4) - .055 if c > .0031308 else 12.92 * c))
    return {x["name"]: "".join(f(c) for c in x["pbrMetallicRoughness"]["baseColorFactor"][:3]) for x in m}


def main():
    full = mp.load("detached-sleeved-hands"); m = max((c for c in full.split(only_watertight=False) if c.centroid[0] < 0), key=lambda c: len(c.faces))
    V0 = np.array(m.vertices); m = mp.simplify(m, 3400); d = v3(-.41 + .735, 0, .31 - .345); n = v3(-d[2], 0, d[0]); n /= np.linalg.norm(n); o = v3(-.735, 0, .347); m = mp.cut(m, o, n)
    V = np.array(m.vertices); x, y, z = V.T; names = ["arm", "hand"]; J = [ELBOW, WRIST]; par = [-1, 0]
    W = np.zeros((len(V), 2 + 3 * len(FINGERS))); h = ss(.24, .36, z); W[:, 0] = 1 - h; W[:, 1] = h
    lane = np.where(x > SPLIT[0], 1, np.where(x > SPLIT[1], 2, np.where(x > SPLIT[2], 3, 4))); lane[(x > -.402) & (z < .74)] = 0
    lane[(z < .50) & (x > -.46) & (x <= -.402)] = 0
    for f, (name, pts) in enumerate(FINGERS.items()):
        P = []
        for a, b in pts:
            q = V0[np.hypot(V0[:, 0] - a, V0[:, 2] - b) < .018]; P.append(v3(a, (q[:, 1].min() + q[:, 1].max()) / 2, b))
        P = np.array(P); i = len(names); names += [name + str(k) for k in (1, 2, 3)]; J += list(P[:3]); par += [1, i, i + 1]; w = (lane == f) * 1.; prev = None
        for k in range(3):
            d = P[k + 1] - P[k]; d = d / np.linalg.norm(d); t = (V - P[k]) @ d; r = (.055, .028, .022)[k]; s = ss(-r, r, t) * w
            if k: W[:, i + k - 1] -= s
            else: W[:, 1] -= s; W[:, 0] *= 1 - s
            W[:, i + k] = s; w = s
    W = np.maximum(W, 0); W /= W.sum(1, keepdims=True); J = np.array(J)
    skin = ((m.triangles_center - o) @ n) > 0; mat = np.where(skin, "pele", "camisa"); colors = shirt()
    for side, q in (("right", 1), ("left", -1)):
        k = SCALE * v3(-q, 1, -1); U = (V - WRIST) * k; P = (J - WRIST) * k; F = m.faces if q > 0 else m.faces[:, ::-1]
        g = trimesh.Trimesh(U, F, process=False); N = np.array(g.vertex_normals); C = mp.ao(g, U, N); C = .35 + .65 * C
        o4 = np.argsort(-W, axis=1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4 /= w4.sum(1, keepdims=True); parts = []
        for name in ("pele", "camisa"):
            u, i = np.unique(F[mat == name], return_inverse=True); parts.append((name, colors[name], U[u], N[u], i.reshape(-1, 3), C[u], o4[u], w4[u]))
        mp.write(os.path.join(mp.HERE, "..", "assets_src", "hand_%s.glb" % side), parts, names, par, P)
    print(len(m.faces), "tri", {a: np.round(b, 3).tolist() for a, b in zip(names, P)}, colors)


if __name__ == "__main__":
    main()
