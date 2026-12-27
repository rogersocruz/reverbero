#!/usr/bin/env python3
"""Corpo do jogador, uma malha so: tronco e pernas do corpo "neutra", cabeca do citizen_male e as maos com dedos (make_hands.py)
costurados num esqueleto unico -> assets/models/player.glb. O jogo NAO precisa deste script.
Uso: python3 tools/make_hands.py && python3 tools/make_player.py

Sai em duas pecas com o mesmo esqueleto: "body_mesh" (o jogador ve o proprio corpo) e "head_mesh" (so espelhos e sombras)."""
import json, os, struct
import numpy as np, trimesh
import make_people as mp
from make_people import v3, ss, HERE

K = v3(1.09, 1.035, 1.07)  # da altura da "neutra" (1.70) para a do jogador
WRIST_BACK = .10  # quanto da manga da mao entra por cima da manga do corpo
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; NC = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def skinned(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; return np.frombuffer(B, CT[a["componentType"]], a["count"] * NC[a["type"]], v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], -1)
    nodes = j["nodes"]; js = j["skins"][0]["joints"]; names = [nodes[i]["name"] for i in js]; par = [-1] * len(js); P = np.zeros((len(js), 3))
    for a, i in enumerate(js):
        for c in nodes[i].get("children", []): par[js.index(c)] = a
    def world(a): return v3(*nodes[js[a]].get("translation", [0, 0, 0])) + (world(par[a]) if par[a] >= 0 else 0)
    P = np.array([world(a) for a in range(len(js))]); parts = []
    for p in j["meshes"][0]["primitives"]:
        A = p["attributes"]; V = acc(A["POSITION"]).astype(float); W = np.zeros((len(V), len(js))); np.put_along_axis(W, acc(A["JOINTS_0"]).astype(int), acc(A["WEIGHTS_0"]).astype(float), 1)
        parts.append((j["materials"][p["material"]], V, acc(p["indices"]).reshape(-1, 3).astype(int), W))
    return names, par, P, parts


def hexcolor(m):
    f = lambda c: "%02x" % round(255 * (1.055 * c ** (1 / 2.4) - .055 if c > .0031308 else 12.92 * c)); return "".join(f(c) for c in m["pbrMetallicRoughness"]["baseColorFactor"][:3])


def main():
    b = dict(mp.BODIES["neutra"]); low, _ = mp.body("neutra"); c = low.triangles_center
    hair = (c[:, 1] > 1.432) & (np.hypot(c[:, 0], c[:, 2] + .02) > .075); low = trimesh.Trimesh(low.vertices, low.faces[~hair], process=False); low.remove_unreferenced_vertices(); low, _ = mp.no_crumbs(low, b)
    # tudo o que e medida cresce junto com a malha
    for k in ("arm", "fore", "hand", "pit", "thigh", "shin", "foot", "cuff"): b[k] = b[k] * K
    for k in ("hip", "neck", "waist", "shoe", "collar", "crotch"): b[k] = b[k] * K[1]
    V = np.array(low.vertices) * K; f = V[:, 2] > .02
    band = ss(1.10, 1.20, V[:, 1]) * ss(1.44, 1.33, V[:, 1]) * f * (abs(V[:, 0]) < .19); lim = .088 * np.sqrt(np.clip(1 - (V[:, 0] / .2) ** 2, 0, 1)); over = np.maximum(0, V[:, 2] - lim); V[:, 2] -= band * over * .8
    low = trimesh.Trimesh(V, low.faces, process=False)
    # tira a mao original e o fim da manga
    d = {}; keep = np.ones(len(low.faces), bool); C = low.triangles_center
    for s, q in (("_l", 1), ("_r", -1)):
        el, ha = b["fore"] * [q, 1, 1], b["hand"] * [q, 1, 1]; d[s] = (ha - el) / np.linalg.norm(ha - el); U = np.array(low.vertices); gone = mp.region(low, int(np.argmax(np.where(U[:, 1] > .5, U[:, 0] * q, -9))), ((U - ha) @ d[s] > -WRIST_BACK * .6) & (U[:, 1] > .5)); keep &= ~gone[low.faces].any(1)
    low = trimesh.Trimesh(low.vertices, low.faces[keep], process=False); low.remove_unreferenced_vertices()
    # cabeca do rosto antigo, com o pescoco novo de make_people.py
    mnames, mpar, mP, mparts = skinned(os.path.join(HERE, "..", "assets", "models", "citizen_male.glb")); colors = {m["name"]: hexcolor(m) for m, *_ in mparts}
    b["neck_r"] = .046; axis = b["nose"] - .125; old = {m["name"]: (Vm.copy(), Fm) for m, Vm, Fm, _ in mparts}; Vs, Fs = old["pele"]; Fs = Fs[(Vs[Fs][:, :, 1].max(1) > 1.50) & (abs(Vs[Fs][:, :, 0]).max(1) < .16)]
    move = v3(0, b["collar"] - 1.505, axis - .002); face = trimesh.Trimesh(Vs + move, Fs, process=False); face.remove_unreferenced_vertices(); face.merge_vertices(merge_norm=True)
    face, tube, b["neck_at"], b["head_at"], lift = mp.throat(face, b, drop=.016); move = move + v3(0, lift, 0); print("cabeca subiu %.3f, pescoco %s..%s" % (lift, b["neck_at"], b["head_at"]))
    names, J, par, W = mp.rig(low, b, True); R, P = mp.bind(names, J, par, b); V = np.array(low.vertices); drop = mp.pose(V, J, W, R, P)[:, 1].min(); P[:, 1] -= drop
    c = low.triangles_center; mat = np.full(len(c), "camisa", object); mat[(c - [0, b["waist"], 0]) @ mp.waist_normal(b) < 0] = "calca"; mat[c[:, 1] < b["shoe"]] = "sapato"
    arm = (abs(c[:, 0]) > b["pit"][0] + .05) & (c[:, 1] > b["shoe"] + .3) & (c[:, 1] > b["hand"][1] - .1) & (np.abs((abs(c[:, 0]) - b["cuff"][0])) < .14); mat[arm & (abs(c[:, 0]) > .22 * K[0])] = "camisa"
    pieces = [(V, low.faces, mat, W, False)]; Q = {}; J = list(J); P = list(P); R = list(R)
    # maos: o osso do pulso repousa girado, para as poses de hands.gd valerem sem conversao
    for s, q, side in (("_r", -1, "right"), ("_l", 1, "left")):
        hn, hp, hP, parts = skinned(os.path.join(HERE, "..", "assets_src", "hand_%s.glb" % side)); hand = names.index("hand" + s); fore = names.index("fore" + s)
        B0 = np.column_stack([v3(0, 0, q), v3(q, 0, 0), v3(0, 1, 0)])  # X, Y, Z da mao na pose de bracos caidos
        rest_dir = R[fore] @ d[s]; G = mp.arc(-B0[:, 2], rest_dir) @ B0; Q[hand] = quat(G); O = R[fore].T @ G  # O: mao -> pose original
        fingers = {}
        for i, n in enumerate(hn):
            if n in ("arm", "hand"): continue
            fingers[i] = len(names); names.append(n + s); par.append(hand if hn[hp[i]] == "hand" else fingers[hp[i]]); J.append(O @ hP[i] + J[hand]); P.append(G @ hP[i] + P[hand]); R.append(R[fore])
        for m, Vh, Fh, Wh in parts:
            # a boca da manga termina reta e um pouco mais justa
            keep = (-Vh[:, 2])[Fh].max(1) > -WRIST_BACK; Vh = Vh.copy(); past = -Vh[:, 2] < -WRIST_BACK; Vh[past, 2] = WRIST_BACK
            tight = ss(.04, WRIST_BACK, Vh[:, 2]) * .22; mid = Vh[past].mean(0) if past.any() else np.zeros(3); Vh[:, :2] += (mid[:2] - Vh[:, :2]) * tight[:, None]
            Vo = Vh @ O.T + J[hand]; w = np.zeros((len(Vo), 200)); t = -Vh[:, 2]
            for i in fingers: w[:, fingers[i]] = Wh[:, i]
            palm = 1 - sum(Wh[:, i] for i in fingers); u = np.clip((t + .035) / .07, 0, 1); w[:, hand] = palm * ss(.5, 1, u); w[:, fore] = palm * ss(.5, 0, u); w[:, names.index("hand" + s + "_h")] = palm * (1 - ss(.5, 1, u) - ss(.5, 0, u))
            pieces.append((Vo, Fh[keep], np.full(keep.sum(), m["name"], object), w, False))
    # cabelo: so o que esta acima da nuca
    Vh, Fh = old["cabelo"]; Fh = Fh[Vh[Fh][:, :, 1].min(1) > 1.555]; Vh = Vh + move; h = names.index("head")
    for v, f, m in ((np.array(face.vertices), face.faces, "pele"), (Vh, Fh, "cabelo"), (np.array(tube.vertices), tube.faces, "pele")):
        w = np.zeros((len(v), 200)); w[:, h] = 1
        if v.shape == tube.vertices.shape and m == "pele": w[:, :len(names)] = mp.neck_weights(v[:, 1], names, np.array(J))
        pieces.append((v, f, np.full(len(f), m, object), w, True))
    N = len(names); V = []; F = []; W = []; M = []; H = []; k = 0
    for v, f, m, w, h in pieces:
        w = np.pad(w, ((0, 0), (0, max(0, N - w.shape[1]))))[:, :N]; V.append(v); F.append(f + k); W.append(w); M.append(m); H.append(np.full(len(f), h)); k += len(v)
    V, F, W, M, H = map(np.concatenate, (V, F, W, M, H)); full = trimesh.Trimesh(V, F, process=False); n = np.array(full.vertex_normals); C = .35 + .65 * mp.ao(full, V, n)
    C = np.where((abs(V[:, 1] - b["collar"]) < .11) & (abs(V[:, 0]) < .13), np.maximum(C, .8), C)  # a gola encosta no pescoco: sem isto fica uma mancha
    o = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, o, 1); w /= np.maximum(w.sum(1, keepdims=True), 1e-9); groups = []
    for label, h in (("body_mesh", False), ("head_mesh", True)):
        parts = []
        for name in mp.COLOR:
            f = F[(M == name) & (H == h)]
            if len(f): u, i = np.unique(f, return_inverse=True); parts.append((name, colors.get(name, mp.COLOR[name][0]), V[u], n[u], i.reshape(-1, 3), C[u], o[u], w[u]))
        groups.append((label, parts))
    J, P = np.array(J), np.array(P); mp.write(os.path.join(HERE, "..", "assets", "models", "player.glb"), groups, names, par, P, R, J, mp.halves(names, par, R, Q))
    print("player %d tri, %d ossos, pescoco %.2f, ombro %s, cotovelo %s, pulso %s" % (len(F), N, P[names.index("neck")][1], *[np.round(P[names.index(x)], 3) for x in ("arm_r", "fore_r", "hand_r")]))


def quat(R):
    from scipy.spatial.transform import Rotation
    return Rotation.from_matrix(R).as_quat()


main()
