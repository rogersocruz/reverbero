"""Etapa 1 dos moradores: roda DENTRO do Blender, com a extensao MPFB (MakeHuman) e os pacotes CC0 dela.
Monta cada adulto (idade, peso, tracos, roupa, cabelo, olhos, dentes), mede as expressoes do rosto em cada peca,
reduz as malhas ao nivel do jogo e guarda tudo em .npz para tools/people_build.py. O jogo NAO precisa deste script.
Uso: blender -b --python tools/people_blender.py -- pasta_das_expressoes pasta_dos_pacotes pasta_de_saida [p00 p01 ...]"""
import json, os, random, sys
import bpy, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.entities.clothes.mhclo import Mhclo

HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from people_cast import CAST, FACE

FACES, ASSETS, OUT, *ONLY = sys.argv[sys.argv.index("--") + 1:]
Y = lambda a: np.c_[a[:, 0], a[:, 2], -a[:, 1]]  # Blender (z para cima) -> jogo (y para cima, +z na frente)
B = lambda a: np.c_[a[:, 0], -a[:, 2], a[:, 1]]
TRIS = dict(skin=2900, suit=1900, shoes=420, hair=1250, brows=200, eyes=400, teeth=260)


def targets(o, name, value):
    p = TargetService.target_full_path(name.split("/")[-1])
    assert p, name
    TargetService.load_target(o, p, weight=value)


def coords(o):
    """Posicao final, com todos os alvos somados."""
    n = len(o.data.vertices); a = np.zeros(n * 3)
    if not o.data.shape_keys: o.data.vertices.foreach_get("co", a); return Y(a.reshape(-1, 3))
    ks = o.data.shape_keys.key_blocks; ks[0].data.foreach_get("co", a); base = a.copy(); tot = a.copy()
    for k in ks[1:]:
        if k.value: k.data.foreach_get("co", a); tot += (a - base) * k.value
    return Y(tot.reshape(-1, 3))


def mesh_of(o):
    """Faces (listas de vertices) e UV por canto."""
    m = o.data; uv = np.zeros(len(m.loops) * 2); m.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    return [(list(p.vertices), uv[list(p.loop_indices)]) for p in m.polygons]


def reduce(V, faces, goal, keep=None):
    """Colapsa arestas ate `goal` triangulos. keep (0..1 por vertice) protege onde o detalhe importa."""
    used = sorted({v for f, _ in faces for v in f}); at = {v: i for i, v in enumerate(used)}
    me = bpy.data.meshes.new("r"); me.from_pydata(B(V[used]).tolist(), [], [[at[v] for v in f] for f, _ in faces]); l = me.uv_layers.new(name="uv")
    l.data.foreach_set("uv", np.concatenate([u for _, u in faces]).astype("f").ravel()); o = bpy.data.objects.new("r", me); bpy.context.collection.objects.link(o)
    t = o.modifiers.new("t", "TRIANGULATE"); n = sum(len(f) - 2 for f, _ in faces)
    if n > goal:
        d = o.modifiers.new("d", "DECIMATE"); d.ratio = goal / n; d.use_collapse_triangulate = True
        if keep is not None:
            g = o.vertex_groups.new(name="k")
            for i, v in enumerate(used): g.add([i], float(1 - keep[v]), "REPLACE")
            d.vertex_group = "k"; d.vertex_group_factor = 1.0
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = e.to_mesh(); W = np.zeros(len(m.vertices) * 3); m.vertices.foreach_get("co", W)
    F = np.array([list(p.vertices) for p in m.polygons]); uv = np.zeros(len(m.loops) * 2); m.uv_layers[0].data.foreach_get("uv", uv); C = uv.reshape(-1, 2)[np.array([list(p.loop_indices) for p in m.polygons])]
    W = Y(W.reshape(-1, 3)); e.to_mesh_clear(); bpy.data.objects.remove(o); return W, F, C


def lookup(V, faces, P):
    """Para cada ponto novo: tres vertices antigos e seus pesos."""
    T = np.array([[f[0], f[i], f[i + 1]] for f, _ in faces for i in range(1, len(f) - 1)]); b = BVHTree.FromPolygons([Vector(v) for v in V], T.tolist()); I, K = [], []
    for p in P:
        q, _, i, _ = b.find_nearest(Vector(p)); t = T[i]; a, c, d = V[t]; e0, e1, e2 = c - a, d - a, np.array(q) - a
        g = np.array([[e0 @ e0, e0 @ e1], [e0 @ e1, e1 @ e1]]); r = np.linalg.lstsq(g, [e0 @ e2, e1 @ e2], rcond=None)[0]; w = np.clip([1 - r.sum(), r[0], r[1]], 0, 1); I.append(t); K.append(w / w.sum())
    return np.array(I), np.array(K)


def person(name):
    c = CAST[name]; r = random.Random(name); bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
    ph = dict(gender=1. if c["sex"] == "m" else 0., age=c["age"], muscle=c.get("muscle", .5), weight=c["weight"], height=c["height"], proportions=c.get("prop", .5), cupsize=.45, firmness=.5,
              race=dict(zip(("asian", "caucasian", "african"), c["race"])))
    o = HumanService.create_human(mask_helpers=False, macro_detail_dict=ph)
    for t, v in c.get("face", {}).items():
        for s in (("l-", "r-") if "*" in t else ("",)): targets(o, t.replace("*", s), v)
    for t in r.sample(FACE, 7):
        v = r.uniform(.2, .55)
        for s in (("l-", "r-") if "*" in t else ("",)): targets(o, t.replace("*", s), v * (.8 if s == "r-" else 1))
    V = coords(o); faces = mesh_of(o); b_ = o.vertex_groups["body"].index; body = {v.index for v in o.data.vertices if any(g.group == b_ for g in v.groups)}
    # pecas presas ao corpo
    kit = {"suit": ("clothes", c["suit"]), "shoes": ("clothes", c["shoes"]), "hair": ("hair", c.get("hair")), "brows": ("eyebrows", "eyebrow%03d" % c["brows"]), "eyes": ("eyes", "low-poly"), "teeth": ("teeth", "teeth_base")}
    parts, gone = {}, set()
    for k, (sub, n) in kit.items():
        if not n: continue
        path = os.path.join(ASSETS, sub, n, n + ".mhclo")
        a = HumanService.add_mhclo_asset(path, o, asset_type=sub.capitalize(), subdiv_levels=0, material_type="NONE", set_up_rigging=False, interpolate_weights=False, import_subrig=False, import_weights=False)
        h = Mhclo(); h.load(path); parts[k] = (coords(a) + Y(np.array([a.location]))[0], mesh_of(a), np.array([h.verts[i]["verts"] for i in range(len(h.verts))]), np.array([h.verts[i]["weights"] for i in range(len(h.verts))]))
        if k in ("suit", "shoes"): gone |= {i for i, d in enumerate(h.delverts) if d} if len(h.delverts) and isinstance(h.delverts[0], bool) else set(h.delverts)
    rig = HumanService.add_builtin_rig(o, "game_engine"); bones = [b.name for b in rig.data.bones]; joints = Y(np.array([list(b.head_local) for b in rig.data.bones])); tails = Y(np.array([list(b.tail_local) for b in rig.data.bones]))
    ids = {g.index: bones.index(g.name) for g in o.vertex_groups if g.name in bones}; W = np.zeros((len(V), len(bones)))
    for v in o.data.vertices:
        for g in v.groups:
            if g.group in ids: W[v.index, ids[g.group]] = g.weight
    units = {}
    for f in sorted(os.listdir(FACES)):
        if f.endswith(".target"):
            D = np.zeros_like(V)
            for line in open(os.path.join(FACES, f)):
                w = line.split()
                if len(w) == 4 and w[0].isdigit(): D[int(w[0])] = [float(a) * .1 for a in w[1:]]
            units[f[:-7]] = D
    inside = lambda n: [v.index for v in o.data.vertices if any(g.group == o.vertex_groups[n].index for g in v.groups)]
    eye = [V[inside("joint-%s-eye" % s)].mean(0) for s in "lr"]
    names = sorted(units); U = np.array([units[n] for n in names]); out = {}
    skin = [(f, u) for f, u in faces if all(v in body for v in f) and not all(v in gone for v in f)]
    moved = np.linalg.norm(U, axis=2).max(0); keep = np.clip(moved / .008, 0, .85) * (V[:, 1] > V[:, 1].max() * .8)
    h = Mhclo(); h.load(os.path.join(ASSETS, "hair", "short01", "short01.mhclo")); hairy = {i for x in h.verts.values() for i in x["verts"]}  # onde nasce cabelo, tenha ou nao
    def store(k, P0, fs, bind, bw, goal, keep=None):
        take = lambda D: D if bind is None else (D[bind] * bw[..., None]).sum(1)
        # a boca se abre antes de reduzir: assim o labio de cima nao se confunde com o de baixo
        ajar = P0 + take(units["jawOpen"]) * .6; P, F, C = reduce(ajar, fs, goal, keep); I, K = lookup(ajar, fs, P); mix = lambda X: (X[I] * K[..., None]).sum(1)
        out[k + "_v"] = mix(P0); out[k + "_f"] = F; out[k + "_uv"] = C; out[k + "_w"] = mix(take(W)); out[k + "_u"] = np.array([mix(take(D)) for D in U]).astype("f4"); return mix
    mix = store("skin", V, skin, None, None, TRIS["skin"] + (0 if "hair" in parts else 700), keep if "hair" in parts else np.maximum(keep, [.45 * (i in hairy) for i in range(len(V))]))
    out["skin_scalp"] = mix(np.array([[float(i in hairy)] for i in range(len(V))]))[:, 0]
    for k, (P0, fs, bind, bw) in parts.items():
        if k == "suit":  # camisa e calca sao pecas soltas na malha original
            up = {v: v for f, _ in fs for v in f}
            def root(v):
                while up[v] != v: up[v] = up[up[v]]; v = up[v]
                return v
            for f, _ in fs:
                for v in f[1:]: up[root(v)] = root(f[0])
            lab = np.array([root(v) if v in up else -1 for v in range(len(P0))])
        m = store(k, P0, fs, bind, bw, TRIS[k])
    out.update(joints=joints, tails=tails, bones=np.array(bones), units=np.array(names), eyes=np.array(eye), height=V[sorted(body), 1].max(), low=min(P[:, 1].min() for P in (parts["shoes"][0],)))
    np.savez_compressed(os.path.join(OUT, name + ".npz"), **out); print("PESSOA", name, {k: len(out[k + "_f"]) for k in list(parts) + ["skin"]}, "%.2f m" % out["height"], flush=True)


os.makedirs(OUT, exist_ok=True)
for n in ONLY or CAST: person(n)
