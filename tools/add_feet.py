#!/usr/bin/env python3
"""Acrescenta os ossos foot_l e foot_r aos citizen_*.glb (make_assets.py so cria ate a canela). Rodar uma vez, depois de
make_assets.py; se os ossos ja existem, nao faz nada. Precisa de numpy."""
import glob, json, os, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ANKLE = .085  # altura do tornozelo


def main():
    for f in sorted(glob.glob(os.path.join(HERE, "..", "assets", "models", "citizen_*.glb"))):
        b = open(f, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        j = json.loads(b[20:20 + n]); B = bytearray(b[28 + n:])
        name = {x["name"]: i for i, x in enumerate(j["nodes"])}
        if "foot_l" in name:
            print(os.path.basename(f), "ja tem pes"); continue
        skin = j["skins"][0]; bone = {j["nodes"][k]["name"]: i for i, k in enumerate(skin["joints"])}

        def arr(a):
            v = j["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4"}[a["componentType"]]
            c = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
            return np.frombuffer(bytes(B), t, a["count"] * c, v["byteOffset"] + a.get("byteOffset", 0)).reshape(-1, c), v["byteOffset"] + a.get("byteOffset", 0)

        prims = j["meshes"][0]["primitives"]; A = j["accessors"]
        V = np.concatenate([arr(A[p["attributes"]["POSITION"]])[0] for p in prims])
        glob_ = {}
        def walk(i, o):
            p = np.array(j["nodes"][i].get("translation", [0, 0, 0])) + o; glob_[i] = p
            for c in j["nodes"][i].get("children", []): walk(c, p)
        walk(name["hips"], np.zeros(3))
        ibm = arr(A[skin["inverseBindMatrices"]])[0].copy() if "inverseBindMatrices" in skin else None
        # make_assets.py prende ao braco os vertices mais abertos do sapato: devolve para a canela do mesmo lado
        arms = {bone[a + s]: bone["shin" + s] for a in ("arm", "fore") for s in ("_l", "_r")}
        for p in prims:
            P = arr(A[p["attributes"]["POSITION"]])[0]; J, oj = arr(A[p["attributes"]["JOINTS_0"]]); J = J.copy(); low = P[:, 1] < .55
            for a, shin in arms.items(): J[(J == a) & low[:, None]] = shin
            # e a barra da calca, dividida entre as duas pernas, fica so com a perna do seu lado (senao vira fiapo ao andar)
            for part in ("thigh", "shin"):
                for mine, other, q in (("_l", "_r", 1), ("_r", "_l", -1)):
                    J[(J == bone[part + other]) & (low & (P[:, 0] * q > 0))[:, None]] = bone[part + mine]
            B[oj:oj + J.nbytes] = J.tobytes()
        for s, q in (("_l", 1), ("_r", -1)):
            m = V[(abs(V[:, 1] - ANKLE - .03) < .02) & (V[:, 0] * q > 0)]
            at = np.array([m[:, 0].mean(), ANKLE, m[:, 2].mean()])
            shin = name["shin" + s]
            j["nodes"].append({"name": "foot" + s, "translation": (at - glob_[shin]).tolist()})
            j["nodes"][shin].setdefault("children", []).append(len(j["nodes"]) - 1)
            skin["joints"].append(len(j["nodes"]) - 1)
            M = np.eye(4); M[3, :3] = -at
            if ibm is not None: ibm = np.vstack([ibm, M.reshape(1, 16).astype("f4")])
            new = len(skin["joints"]) - 1; old = bone["shin" + s]
            for p in prims:
                P = arr(A[p["attributes"]["POSITION"]])[0]
                J, oj = arr(A[p["attributes"]["JOINTS_0"]]); W, ow = arr(A[p["attributes"]["WEIGHTS_0"]]); J = J.copy(); W = W.copy()
                t = np.clip((ANKLE + .05 - P[:, 1]) / .07, 0, 1); t = t * t * (3 - 2 * t)
                for k in np.nonzero(t > 0)[0]:
                    c = np.nonzero((J[k] == old) & (W[k] > 0))[0]
                    if len(c) == 0: continue
                    for d in c[1:]: W[k, c[0]] += W[k, d]; W[k, d] = 0
                    c = c[0]; free = int(np.argmin(W[k]))
                    if free == c: continue
                    w = W[k, c]; W[k, c] = w * (1 - t[k]); J[k, free] = new; W[k, free] = w * t[k]; W[k] /= W[k].sum()
                B[oj:oj + J.nbytes] = J.tobytes(); B[ow:ow + W.nbytes] = W.tobytes()
            print(os.path.basename(f), "foot" + s, at.round(3))
        if ibm is not None:
            while len(B) % 4: B.append(0)
            j["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": ibm.nbytes}); B.extend(ibm.tobytes())
            A.append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126, "count": len(ibm), "type": "MAT4"}); skin["inverseBindMatrices"] = len(A) - 1
        while len(B) % 4: B.append(0)
        j["buffers"][0]["byteLength"] = len(B)
        t = json.dumps(j, separators=(",", ":")).encode(); t += b" " * (-len(t) % 4)
        open(f, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(B)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(B), b"BIN\0") + B)


main()
