#!/usr/bin/env python3
"""Etapa 2 dos moradores: junta o que tools/people_blender.py mediu (.npz) ao esqueleto do jogo -> assets/models/people/p00..p23.glb.
O jogo NAO precisa deste script. Uso: python3 tools/people_build.py pasta_npz pasta_dos_pacotes [p00 ...]   Precisa de numpy scipy trimesh embreex pillow.

Cada pessoa sai em tres malhas com o mesmo esqueleto: "body_mesh" (roupa e bracos), "head_mesh" (rosto, com as expressoes em MORPHS) e "hair_mesh".
A pele fica presa na pose dos bracos abertos; onde cada ponto esta nela vai em TEXCOORD_2/3 (CUSTOM0): e assim que um corte acha a pele.
Alem dos ossos das animacoes ha dedos (fing, tips, thumb), ponta do pe (toe) e olhos (eye)."""
import json, os, struct, sys
import numpy as np, trimesh
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); ARGS = sys.argv[1:]; sys.argv = sys.argv[:1]
import make_people as mp
from people_cast import CAST

NPZ, PACK, *ONLY = ARGS; OUT = os.path.join(HERE, "..", "assets", "models", "people"); TEX = os.path.join(OUT, "tex"); v3 = mp.v3
MORPHS = {"blink": {"eyeBlink*": 1}, "squint": {"eyeSquint*": 1, "cheekSquint*": .7}, "wide": {"eyeWide*": 1}, "brow_down": {"browDown*": 1}, "brow_up": {"browInnerUp": 1}, "brow_out": {"browOuterUp*": 1},
          "smile": {"mouthSmile*": 1, "mouthDimple*": .3}, "frown": {"mouthFrown*": 1, "mouthShrugLower": .3}, "open": {"jawOpen": 1}, "round": {"mouthFunnel": .6, "mouthPucker": .5}, "stretch": {"mouthStretch*": 1},
          "press": {"mouthPress*": .8, "mouthRollLower": .5, "mouthRollUpper": .4}, "sneer": {"noseSneer*": 1, "mouthUpperUp*": .6}, "lower": {"mouthLowerDown*": 1}}
# osso do MakeHuman -> nosso
TO = {"Root": "hips", "pelvis": "hips", "spine_02": "chest", "spine_03": "chest", "neck_01": "neck", "head": "head"}
for s in "lr":
    TO.update({"clavicle_" + s: "chest", "upperarm_" + s: "arm_" + s, "lowerarm_" + s: "fore_" + s, "hand_" + s: "hand_" + s, "thigh_" + s: "thigh_" + s, "calf_" + s: "shin_" + s, "foot_" + s: "foot_" + s, "ball_" + s: "toe_" + s, "thumb_01_" + s: "hand_" + s, "thumb_02_" + s: "thumb_" + s, "thumb_03_" + s: "thumb_" + s})
    for f in ("index", "middle", "ring", "pinky"): TO.update({"%s_01_%s" % (f, s): "fing_" + s, "%s_02_%s" % (f, s): "tips_" + s, "%s_03_%s" % (f, s): "tips_" + s})
PAR = {"hips": None, "chest": "hips", "neck": "chest", "head": "neck", "eye_l": "head", "eye_r": "head"}
for s in "lr": PAR.update({"arm_" + s: "chest", "fore_" + s: "arm_" + s, "hand_" + s: "fore_" + s, "fing_" + s: "hand_" + s, "tips_" + s: "fing_" + s, "thumb_" + s: "hand_" + s, "thigh_" + s: "hips", "shin_" + s: "thigh_" + s, "foot_" + s: "shin_" + s, "toe_" + s: "foot_" + s})
HALF = [n for n in PAR if n.split("_")[0] in ("chest", "neck", "head", "arm", "fore", "hand", "thigh", "shin", "foot")]


def weights(W, bones):
    """Pesos pintados do MakeHuman -> nossos ossos, com uma meia-junta em cada dobra."""
    own = {n: np.zeros(len(W)) for n in PAR}
    for i, b in enumerate(bones):
        if b == "spine_01": own["hips"] += W[:, i] * .5; own["chest"] += W[:, i] * .5
        else: own[TO[b]] += W[:, i]
    kids = {n: [c for c in PAR if PAR[c] == n] for n in PAR}; tot = {}
    def total(n): tot[n] = own[n] + sum(total(c) for c in kids[n]); return tot[n]
    total("hips"); out = {}
    def go(n, S):
        rest = np.ones(len(W)); parts = []
        for c in kids[n]:
            f = np.clip(tot[c] / np.maximum(tot[n], 1e-9), 0, 1)
            if c in HALF: h, k = 1 - abs(1 - 2 * f), np.maximum(2 * f - 1, 0)
            else: h, k = 0 * f, f
            parts.append((c, h, k)); rest = rest - h - k
        over = np.maximum(1, 1 - rest); out[n] = S * np.maximum(rest, 0) / over
        for c, h, k in parts:
            if c in HALF: out[c + "_h"] = S * h / over
            go(c, S * k / over)
    go("hips", np.ones(len(W))); return out


def skeleton(d):
    at = {b: d["joints"][i].copy() for i, b in enumerate(d["bones"])}; z = at["thigh_l"][2]; low = d["low"]
    for k in at: at[k] -= [0, low, z]
    hip = at["thigh_l"][1] * .95 / .9; k = hip / .95
    J = {"hips": v3(0, hip, 0), "chest": v3(0, hip + .14 * k, -.01), "neck": at["neck_01"], "head": at["head"]}
    for i, s in enumerate("lr"):
        J["eye_" + s] = d["eyes"][i] - [0, low, z]
        for a, b in (("arm", "upperarm"), ("fore", "lowerarm"), ("hand", "hand"), ("fing", "middle_01"), ("tips", "middle_02"), ("thumb", "thumb_02"), ("thigh", "thigh"), ("shin", "calf"), ("foot", "foot"), ("toe", "ball")): J["%s_%s" % (a, s)] = at["%s_%s" % (b, s)]
    names = list(PAR); par = [-1 if PAR[n] is None else names.index(PAR[n]) for n in names]; J = [J[n] for n in names]
    for n in HALF: names.append(n + "_h"); J.append(J[names.index(n)]); par.append(par[names.index(n)])
    return names, np.array(J), par, v3(0, low, z)


def bind(names, J, par, abd):
    """Rotacao de cada osso entre os bracos abertos e o repouso das animacoes; as juntas acompanham."""
    R = [np.eye(3)] * len(names); P = J.copy(); tip = {"arm": "fore", "thigh": "shin", "shin": "foot", "fore": "hand"}
    for i, n in enumerate(names):
        if par[i] >= 0: P[i] = P[par[i]] + R[par[i]] @ (J[i] - J[par[i]])
        kind, s = (n.split("_") + [""])[:2]; q = 1 if s == "l" else -1
        if n.endswith("_h") or kind in ("hand", "fing", "tips", "thumb"): R[i] = R[par[i]]; continue
        if kind not in tip: continue
        d = J[names.index(tip[kind] + "_" + s)] - J[i]; t = v3(.03 * q, -.25, .03) if kind == "fore" else mp.REST[tip[kind] + "_" + s]
        a = np.radians(abd * q if kind in ("arm", "fore") else (abd * .22 * q if kind == "thigh" else 0)); c, k = np.cos(a), np.sin(a)
        R[i] = mp.arc(d, np.array([[c, -k, 0], [k, c, 0], [0, 0, 1]]) @ t)
    return R, P


# ---------------------------------------------------------------- texturas
_tex = {}


def grey(a): return a[..., :3] @ [.3, .59, .11]


def save(name, a, size, alpha=False):
    p = os.path.join(TEX, name + ".png")
    if name not in _tex: Image.fromarray(np.clip(a * 255, 0, 255).astype("u1"), "RGBA" if alpha else "RGB").resize((size, size), Image.LANCZOS).save(p); _tex[name] = 1
    return "tex/" + name + ".png"


def picture(folder, pick="diffuse"):
    """A imagem que o .mhmat da peca aponta."""
    m = next(f for f in sorted(os.listdir(folder)) if f.endswith(".mhmat")); f = next(l.split()[1] for l in open(os.path.join(folder, m)) if l.startswith("diffuseTexture"))
    return np.asarray(Image.open(os.path.join(folder, os.path.basename(f))).convert("RGBA")).astype(float) / 255


def skin_tex(c):
    race = ("asian", "caucasian", "african")[int(np.argmax(c["race"]))]; age = "young" if c["age"] < .62 else "middleage" if c["age"] < .78 else "old"; n = "%s_%s_%s" % (age, race, {"m": "male", "f": "female"}[c["sex"]])
    if n in _tex: return "tex/%s.png" % n
    a = picture(os.path.join(PACK, "skins", n))[..., :3]; g = grey(a)[..., None]; a = g + (a - g) * (.42 if race == "african" else .6)  # a paleta e fria: a pele perde cor, nao luz
    return save(n, a ** .8 * 1.05 if race == "african" else a * .93, 512)


def suit_tex(n, C, shirt):
    """So o tecido: sem cor (o jogo tinge) e sem estampa."""
    a = picture(os.path.join(PACK, "clothes", n)); h = a.shape[0]; g = grey(a); m = Image.new("L", (h, h), 0); d = ImageDraw.Draw(m)
    for t, s in zip(C, shirt): d.polygon([(u * h, (1 - v) * h) for u, v in t], fill=1 if s else 2)
    m = np.asarray(m.filter(ImageFilter.MaxFilter(9))); mark = (a[..., 0] > a[..., 2] + .06) & (a[..., 2] > .02) if "casualsuit0" in n and n[-1] in "124" else np.zeros_like(g, bool)
    mark = np.asarray(Image.fromarray((mark * 255).astype("u1")).filter(ImageFilter.MaxFilter(15))) > 0; out = np.ones_like(g)
    for k in (1, 2):
        w = m == k
        if not w.any(): continue
        mid = np.median(g[w & ~mark]); x = g / max(mid, .02)
        if n.startswith(("male_casualsuit02", "male_casualsuit04", "female_casualsuit01", "female_casualsuit02")) and k == 1:
            # onde havia estampa fica a media do tecido em volta
            soft = lambda q: np.asarray(Image.fromarray((np.clip(q, 0, 4) * 60).astype("u1")).filter(ImageFilter.GaussianBlur(40))).astype(float) / 60; bad = mark | (x > 1.35); good = w & ~bad; x = np.where(bad, soft(x * good) / np.maximum(soft(good * 1.), .05), x)
        out[w] = np.clip(.82 * (1 + (x[w] - 1) * .7), .25, 1)
    return save(n, np.repeat(out[..., None], 3, 2), 256)


def hair_tex(n):
    a = picture(os.path.join(PACK, "hair", n)); g = grey(a); w = a[..., 3] > .5; g = np.clip(g / np.percentile(g[w], 80), 0, 1.2) * .8; g[~w] = np.median(g[w])
    return save(n, np.dstack([g, g, g, a[..., 3]]), 256, True)


# ---------------------------------------------------------------- glTF
def write(path, groups, mats, names, par, P, R, J, Q, extras):
    B = bytearray(); bv, ac = [], []
    def add(a, ct, ty, tg=None, mm=False):
        while len(B) % 4: B.append(0)
        d = {"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes}; B.extend(a.tobytes())
        if tg: d["target"] = tg
        bv.append(d); x = {"bufferView": len(bv) - 1, "componentType": ct, "count": len(a), "type": ty}
        if mm: x["min"] = a.min(0).tolist(); x["max"] = a.max(0).tolist()
        ac.append(x); return len(ac) - 1
    f3 = lambda a, mm=False: add(a.astype("<f4"), 5126, "VEC3", 34962, mm); f2 = lambda a: add(a.astype("<f4"), 5126, "VEC2", 34962); meshes, M_, images = [], [], []
    for label, parts in groups:
        prim = []; me = {"name": label, "primitives": prim}; meshes.append(me)
        for p in parts:
            at = {"POSITION": f3(p["v"], True), "NORMAL": f3(p["n"]), "TEXCOORD_0": f2(p["uv"]), "TEXCOORD_2": f2(p["v"][:, :2]), "TEXCOORD_3": f2(np.c_[p["v"][:, 2], p["v"][:, 2] * 0]), "COLOR_0": add(np.c_[p["c"], np.ones(len(p["c"]))].astype("<f4"), 5126, "VEC4", 34962),
                  "JOINTS_0": add(p["j"].astype("<u2"), 5123, "VEC4", 34962), "WEIGHTS_0": add(p["w"].astype("<f4"), 5126, "VEC4", 34962)}
            tex, color, rough, cut = mats[p["m"]]; pbr = {"baseColorFactor": [((int(color[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)] + [1], "roughnessFactor": rough, "metallicFactor": 0}
            if tex:
                if tex not in images: images.append(tex)
                pbr["baseColorTexture"] = {"index": images.index(tex)}
            m = {"name": p["m"], "pbrMetallicRoughness": pbr, "doubleSided": p["m"] in ("cabelo", "camisa", "calca")}
            if cut: m.update(alphaMode="MASK", alphaCutoff=cut)
            M_.append(m); g = {"attributes": at, "indices": add(p["f"].astype("<u4").ravel(), 5125, "SCALAR", 34963), "material": len(M_) - 1}
            if "mv" in p: g["targets"] = [{"POSITION": f3(a, True), "NORMAL": f3(b)} for a, b in zip(p["mv"], p["mn"])]; me["weights"] = [0.] * len(MORPHS); me["extras"] = {"targetNames": list(MORPHS)}
            prim.append(g)
    I = np.tile(np.eye(4), (len(P), 1, 1)); G = [None] * len(P)
    for i, p in enumerate(par): G[i] = (G[p] if p >= 0 else np.eye(3)) @ (mp.rot3(Q[i]) if i in Q and not names[i].endswith("_h") else np.eye(3))
    for i in range(len(P)): L = G[i].T @ R[i]; I[i, :3, :3] = L.T; I[i, 3, :3] = -L @ J[i]
    ibm = add(I.reshape(-1, 16).astype("<f4"), 5126, "MAT4"); nodes = [{"name": g["name"], "mesh": k, "skin": 0} for k, g in enumerate(meshes)]; K = len(nodes); nodes[0]["extras"] = extras
    for i, n in enumerate(names):
        o = P[i] - (P[par[i]] if par[i] >= 0 else 0); nodes.append({"name": n, "translation": (G[par[i]].T @ o if par[i] >= 0 else o).tolist()})
        if i in Q: nodes[-1]["rotation"] = [float(a) for a in Q[i]]
    for i, p in enumerate(par):
        if p >= 0: nodes[p + K].setdefault("children", []).append(i + K)
    while len(B) % 4: B.append(0)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(K + 1))}], "nodes": nodes, "meshes": meshes, "materials": M_, "images": [{"uri": u} for u in images], "textures": [{"source": i} for i in range(len(images))],
         "skins": [{"joints": list(range(K, len(names) + K)), "inverseBindMatrices": ibm}], "accessors": ac, "bufferViews": bv, "buffers": [{"byteLength": len(B)}]}
    t = json.dumps(g, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
    open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(B)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(B), b"BIN\0") + B)


def fringe(V, eye):
    """Cabelo que cai sobre os olhos sobe ate a linha das sobrancelhas: vira franja, e o rosto aparece."""
    line = eye[1] + .030 - .012 * np.clip(abs(V[:, 0]) / .06, 0, 1) ** 2; front = mp.ss(eye[2] - .035, eye[2] - .015, V[:, 2]) * mp.ss(.078, .058, abs(V[:, 0])); low = np.maximum(0, line - V[:, 1])
    V = V.copy(); V[:, 1] += low * front * .97; return V


def normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V)
    for k in range(3): np.add.at(N, F[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


def person(name):
    c = CAST[name]; d = dict(np.load(os.path.join(NPZ, name + ".npz"))); size = (1.30 + .72 * c["height"] + (.04 if c["sex"] == "m" else 0)) / (d["height"] - d["low"])
    for k in d:  # altura pedida no elenco
        if k in ("joints", "tails", "eyes", "height", "low") or k[-2:] in ("_v", "_u"): d[k] = d[k] * size
    names, J, par, off = skeleton(d); fat = max(0, c["weight"] - .5); R, P = bind(names, J, par, 5 + 16 * fat); units = list(d["units"]); keys = [k for k in ("skin", "suit", "shoes", "hair", "brows", "eyes", "teeth") if k + "_v" in d]
    def morph(U):
        out = []
        for spec in MORPHS.values(): out.append(sum(w * sum(U[units.index(n)] for n in ([u.replace("*", "Left"), u.replace("*", "Right")] if "*" in u else [u])) for u, w in spec.items()))
        return np.array(out)
    # luz de oclusao com o corpo inteiro montado
    solid = [k for k in keys if k not in ("brows", "eyes", "teeth")]; Vs = [d[k + "_v"] - off for k in solid]; at = np.cumsum([0] + [len(v) for v in Vs]); full = trimesh.Trimesh(np.vstack(Vs), np.vstack([d[k + "_f"] + at[i] for i, k in enumerate(solid)]), process=False); shade = {}
    Ns = np.vstack([normals(v, d[k + "_f"]) for v, k in zip(Vs, solid)]); A = .45 + .55 * mp.ao(full, np.vstack(Vs), Ns)
    for i, k in enumerate(solid): shade[k] = A[at[i]:at[i + 1]]
    groups = {"body": [], "head": [], "hair": []}; mats = {"pele": (skin_tex(c), "ffffff", .8, 0), "camisa": (None, "6f7c7e", .9, 0), "calca": (None, "3f4b4d", .9, 0), "sapato": (save(c["shoes"], np.repeat((.75 * grey(picture(os.path.join(PACK, "clothes", c["shoes"]))) ** .8 + .12)[..., None], 3, 2), 128), "6b7475", .7, 0),
        "sobrancelha": (save("brow%02d" % c["brows"], np.dstack([np.ones((*(b := picture(os.path.join(PACK, "eyebrows", "eyebrow%03d" % c["brows"]))).shape[:2], 3)), np.clip(b[..., 3] * 1.6, 0, 1)]), 128, True), c["color"], .9, .35), "dente": (None, "8b8d86", .5, 0)}
    e = np.asarray(Image.open(os.path.join(PACK, "eyes", "materials", c["eye"] + "_eye.png")).convert("RGB")).astype(float) / 255; g = grey(e)[..., None]; mats["olho"] = (save("eye_" + c["eye"], (g + (e - g) * .6) * .86, 128), "ffffff", .25, 0)
    if "hair" in keys: mats["cabelo"] = (hair_tex(c["hair"]), c["color"], .7, .45)
    tris = 0
    for k in keys:
        V = d[k + "_v"] - off; F = d[k + "_f"]; C = d[k + "_uv"]; V = V - [0, 0, .004] if k == "teeth" else fringe(V, J[names.index("eye_l")]) if k == "hair" else V; W = weights(d[k + "_w"], list(d["bones"])); tris += len(F); N = normals(V, F); W = np.array([W.get(n, np.zeros(len(V))) for n in names]).T
        if k == "eyes": W[:] = 0; W[V[:, 0] > 0, names.index("eye_l")] = 1; W[V[:, 0] <= 0, names.index("eye_r")] = 1
        o = np.argsort(-W, axis=1)[:, :4]; w = np.take_along_axis(W, o, 1); w /= w.sum(1, keepdims=True); col = np.repeat(shade.get(k, np.full(len(V), .95 if k != "teeth" else .8))[:, None], 3, 1)
        if k == "skin":
            top = V[:, 1].max(); scalp = d["skin_scalp"].copy()
            if c.get("bald"): scalp *= mp.ss(top - .05, top - .085, V[:, 1])
            tone = np.array([(int(c["color"][i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]) / {0: .52, 1: .55, 2: .13}[int(np.argmax(c["race"]))]; col *= 1 + (np.clip(tone, .05, 1) - 1) * (scalp * (.78 if c["hair"] is None else .9))[:, None]
            up = W[:, [names.index(n) for n in ("neck", "neck_h", "head", "head_h", "eye_l", "eye_r")]].sum(1) > .3; is_head = up[F].any(1); sets = [("head", "pele", is_head), ("body", "pele", ~is_head)]
        elif k == "suit":
            g = trimesh.graph.connected_component_labels(np.vstack([F[:, [0, 1]], F[:, [1, 2]]]), node_count=len(V)); mid = np.array([np.median(V[g == i, 1]) if (g == i).any() else 0 for i in range(g.max() + 1)]); shirt = mid[g][F[:, 0]] > J[0][1] + .02
            for m in ("camisa", "calca"): mats[m] = (suit_tex(c["suit"], C, shirt), mats[m][1], .9, 0)
            sets = [("body", "camisa", shirt), ("body", "calca", ~shirt)]
        else: g, m = {"shoes": ("body", "sapato"), "hair": ("hair", "cabelo"), "brows": ("head", "sobrancelha"), "eyes": ("head", "olho"), "teeth": ("head", "dente")}[k]; sets = [(g, m, np.ones(len(F), bool))]
        mv = morph(d[k + "_u"]) if any(s[0] == "head" for s in sets) else None
        if mv is not None: mn = np.array([normals(V + a, F) - N for a in mv])
        for g, m, take in sets:
            f = F[take]
            if not len(f): continue
            corner = np.c_[f.reshape(-1, 1), np.round(C[take].reshape(-1, 2) * 8192)]; u, first, inv = np.unique(corner, axis=0, return_index=True, return_inverse=True); i = f.ravel()[first]; uv = C[take].reshape(-1, 2)[first] * [1, -1] + [0, 1]
            p = dict(m=m, v=V[i], n=N[i], uv=uv, c=col[i], j=o[i], w=w[i], f=inv.reshape(-1, 3))
            if g == "head": p.update(mv=mv[:, i], mn=mn[:, i])
            groups[g].append(p)
    # eixos em que os dedos dobram, no repouso (osso sem rotacao): a palma e o lado para onde o polegar aponta
    at = {b: d["joints"][i] for i, b in enumerate(d["bones"])}; more = {}
    for s in "lr":
        r = R[names.index("hand_" + s)]; k = r @ (at["pinky_01_" + s] - at["index_01_" + s]); f = r @ (at["middle_02_" + s] - at["middle_01_" + s]); t = r @ (d["tails"][list(d["bones"]).index("thumb_03_" + s)] - at["middle_01_" + s]); k /= np.linalg.norm(k); f /= np.linalg.norm(f)
        if np.cross(k, f) @ t < 0: k = -k
        t0 = r @ (at["thumb_03_" + s] - at["thumb_02_" + s]); w = np.cross(t0, r @ (at["pinky_01_" + s] - at["thumb_02_" + s])); w /= np.linalg.norm(w); more["curl_" + s] = [round(float(a), 4) for a in k]; more["thumb_" + s] = [round(float(a), 4) for a in w]
    face = np.asarray(Image.open(os.path.join(OUT, mats["pele"][0]))).reshape(-1, 3); more["skin"] = "%02x%02x%02x" % tuple(int(a) for a in np.median(face, 0))
    write(os.path.join(OUT, name + ".glb"), [(g + "_mesh", p) for g, p in groups.items() if p], mats, names, par, P, R, J, mp.halves(names, par, R), {"voice": round((.86 if c["sex"] == "m" else 1.2) - (c["age"] - .7) * .25, 3), "age": c["age"], "woman": c["sex"] == "f", **more})
    print(name, tris, "tri", "%.2f m" % (d["height"] - d["low"]), "quadril %.2f" % J[0][1], flush=True)


os.makedirs(TEX, exist_ok=True)
for n in ONLY or CAST: person(n)
