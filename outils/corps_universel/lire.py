"""Lecture des packs de Quaternius (glTF) et de notre premier corps (corps.gz)."""
import json, gzip, struct, os
import numpy as np

QB = os.environ.get("UBC", "/home/claude/qb")      # Universal Base Characters[Standard]
QM = os.environ.get("MCO", "/home/claude/qm")      # Modular Character Outfits - Fantasy[Standard]
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
DIM = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Gltf:
    def __init__(self, f):
        self.g = json.load(open(f))
        self.b = open(f[:-4] + "bin", "rb").read()
        N = self.g["nodes"]
        self.par = {c: i for i, n in enumerate(N) for c in n.get("children", [])}

    def acc(self, i):
        a = self.g["accessors"][i]
        v = self.g["bufferViews"][a["bufferView"]]
        n = DIM[a["type"]]
        return np.frombuffer(self.b, TYPES[a["componentType"]], a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    def local(self, n):
        t = np.eye(4)
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        t[:3, :3] = R * np.array(n.get("scale", [1, 1, 1]))
        t[:3, 3] = n.get("translation", [0, 0, 0])
        return t

    def monde(self, i):
        m = self.local(self.g["nodes"][i])
        return self.monde(self.par[i]) @ m if i in self.par else m

    def os(self):
        """nom -> (place, parent)"""
        N = self.g["nodes"]
        J = self.g["skins"][0]["joints"]
        return {N[j]["name"]: (self.monde(j)[:3, 3], N[self.par[j]]["name"] if self.par.get(j) in J else "") for j in J}

    def pieces(self):
        """[nom, matière, V, N, UV, F, os (indices), poids]"""
        r = []
        for m in self.g["meshes"]:
            for p in m["primitives"]:
                a = p["attributes"]
                w = self.acc(a["WEIGHTS_0"]).astype(float)
                if self.g["accessors"][a["WEIGHTS_0"]]["componentType"] != 5126:
                    w = w / (255 if self.g["accessors"][a["WEIGHTS_0"]]["componentType"] == 5121 else 65535)
                r.append({"nom": m["name"], "mat": self.g["materials"][p["material"]]["name"], "V": self.acc(a["POSITION"]).astype(float), "N": self.acc(a["NORMAL"]).astype(float),
                          "UV": self.acc(a["TEXCOORD_0"]).astype(float), "F": self.acc(p["indices"]).astype(int).reshape(-1, 3), "J": self.acc(a["JOINTS_0"]).astype(int), "W": w / np.maximum(w.sum(1, keepdims=True), 1e-9)})
        return r


class Ancien:
    """Notre corps du 29/12 (MakeHuman, CC0) : pièces, cibles, articulations."""
    def __init__(self, f):
        z = open(f, "rb").read()
        b = gzip.decompress(z[4:])
        n = struct.unpack("<I", b[:4])[0]
        self.E = json.loads(b[4:4 + n])
        self.d = b[4 + n:]

    def a(self, o, t, k=1):
        r = np.frombuffer(self.d[o[0]:o[0] + o[1]], t)
        return r.reshape(-1, k) if k > 1 else r

    def piece(self, nom):
        e = self.E["pieces"][nom]
        p = {"nom": nom, "n": e["n"], "m": self.a(e["m"], "<f4", 3).astype(float), "f": self.a(e["f"], "<f4", 3).astype(float), "os": self.a(e["os"], "<i4", 4), "poids": self.a(e["poids"], "<f4", 4).astype(float),
             "role": self.a(e["role"], "<i4"), "ton": self.a(e["ton"], "<f4"), "couv": self.a(e["couv"], "<i4"), "uv": self.a(e["uv"], "<f4", 2),
             "lods": [(self.a(l[0], "<i4", 3)[:, [0, 2, 1]], self.a(l[1], "<i4") if l[1] else None) for l in e["lods"]]}
        if "masques" in e:
            p["masques"] = self.a(e["masques"], "<f4", 4)
            p["uvb"] = self.a(e["uvb"], "<f4", 2)
        return p

    def cible(self, nom, piece, n):
        """Écart (n, 3) d'une cible sur une pièce, ou None."""
        l = self.E["cibles"][nom]["p"].get(piece)
        if l is None:
            return None
        r = np.zeros((n, 3))
        r[self.a(l[0], "<i4")] = self.a(l[1], "<f4", 3)
        return r


def normales(V, F):
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    n = np.zeros_like(V)
    for k in range(3):
        np.add.at(n, F[:, k], g)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def souder(V, F, pas=1e-5):
    """Réunit les sommets de même place (coutures de texture) : (V, F, renvoi)."""
    k = np.round(V / pas).astype(np.int64)
    _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    F2 = inv[F]
    F2 = F2[(F2[:, 0] != F2[:, 1]) & (F2[:, 1] != F2[:, 2]) & (F2[:, 0] != F2[:, 2])]
    return V[i], F2, inv
