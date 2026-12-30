#!/usr/bin/env python3
"""Prépare pour le jeu le Stylized Nature MegaKit de Quaternius (licence CC0, domaine public) :

  python3 -I outils/nature_quaternius.py "Stylized Nature MegaKit[Standard].zip"

Écrit dans modeles/nature/ :
  matieres.webp   les matières (écorces, feuilles, fleurs, roches), rangées en 4 x 3, découpe dans la transparence
  pieces.gz       les modèles, chacun en une à trois versions : de près, à mi-distance, de loin
Il faut numpy, Pillow, scipy et meshoptimizer. Le kit : https://quaternius.com

Un sommet : place, normale, dépliage, (souplesse au vent, hasard), couleur + numéro de matière dans la transparence.
La couleur d'une feuille d'arbre n'est pas une couleur : r = clarté (0 au cœur de l'arbre, 1 en haut et dehors), g = hasard ;
la teinte vient du matériau (nature.gdshader), selon l'essence et la saison.
"""
import gzip, io, json, pathlib, re, struct, sys, zipfile
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import meshoptimizer as mo

SORTIE = pathlib.Path(__file__).resolve().parent.parent / "modeles" / "nature"
T = 1024
UNI, MORT, ECORCE, TORDU, PIN, PLANTES, FEUILLU, ROND, FLEURS, CHAMPIGNONS, PAVES, ROCHES = range(12)
MATIERES = {MORT: "Bark_DeadTree", ECORCE: "Bark_NormalTree", TORDU: "Bark_TwistedTree", PIN: "Leaf_Pine_C", PLANTES: "Leaves", FEUILLU: "Leaves_NormalTree_C",
            ROND: "Leaves_TwistedTree_C", FLEURS: "Flowers", CHAMPIGNONS: "Mushrooms", PAVES: "PathRocks_Diffuse", ROCHES: "Rocks_Diffuse"}
NUM = {"Bark_DeadTree": MORT, "Bark_NormalTree": ECORCE, "Bark_TwistedTree": TORDU, "Leaves_Pine": PIN, "Leaves": PLANTES, "Leaves_NormalTree": FEUILLU,
       "Leaves_TwistedTree": ROND, "Flowers": FLEURS, "Mushrooms": CHAMPIGNONS, "PathRocks": PAVES, "Rocks": ROCHES, "Grass": UNI}
FEUILLES = (PIN, FEUILLU, ROND)
# le kit voit les plantes en grand : ramenées à la taille d'un personnage de 1,80 m
TAILLE = [(r"Fern", 0.42), (r"Flower_3", 0.3), (r"Flower_4", 0.3), (r"Clover", 0.2), (r"Grass_Common", 0.38), (r"Grass_Wispy", 0.42), (r"Plant_1$", 0.45),
          (r"Plant_1_Big", 0.42), (r"Plant_7", 0.45), (r"Mushroom_Common", 0.4), (r"Mushroom_Laet", 0.4), (r"Petal", 0.16), (r"Bush", 0.9)]
#          triangles du tronc, part des feuilles gardées : de près, à mi-distance, de loin
NIVEAUX = [(r"CommonTree|Pine", [(1100, 1.0), (240, 0.38), (44, 0.085)]), (r"TwistedTree", [(2400, 1.0), (520, 0.4), (90, 0.09)]),
           (r"DeadTree", [(2400, 1.0), (620, 1.0), (170, 1.0)]), (r"Bush", [(9999, 1.0), (300, 0.34)]), (r"Mushroom_Laet", [(1200, 1.0)]),
           (r"Rock_Medium", [(9999, 1.0), (110, 1.0)])]


def matieres(F):
    A = Image.new("RGBA", (4 * T, 3 * T), (255, 255, 255, 255))
    for k, nom in MATIERES.items():
        im = Image.open(io.BytesIO(F[nom + ".png"])).convert("RGBA")
        if k in FEUILLES:                                     # seule la découpe sert
            im = Image.merge("RGBA", [Image.new("L", im.size, 255)] * 3 + [im.getchannel("A")])
        elif k in (PLANTES, FLEURS):                          # la couleur déborde sous la découpe : pas de liseré sombre
            a = np.asarray(im).copy()
            i = ndimage.distance_transform_edt(a[..., 3] < 200, return_distances=False, return_indices=True)
            a[..., :3] = a[i[0], i[1], :3]
            im = Image.fromarray(a, "RGBA")
        A.paste(im.resize((T, T), Image.LANCZOS), ((k % 4) * T, (k // 4) * T))
    A.save(SORTIE / "matieres.webp", quality=88, method=6, exact=True)


def lire(F, nom):
    d = json.loads(F[nom + ".gltf"])
    buf = [F[b["uri"]] for b in d["buffers"]]

    def acc(i):
        a = d["accessors"][i]
        v = d["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        x = np.frombuffer(buf[v["buffer"]], t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
        return x / {"u1": 255.0, "<u2": 65535.0}[t] if a.get("normalized") else x
    res = []
    for m in d["meshes"]:
        for p in m["primitives"]:
            A = p["attributes"]
            v = acc(A["POSITION"]).astype(np.float64)
            c = np.clip(acc(A["COLOR_0"])[:, 0], 0, 1) if "COLOR_0" in A else np.ones(len(v))
            tri = acc(p["indices"]).ravel().astype(np.uint32).reshape(-1, 3)
            res.append({"mat": NUM[d["materials"][p["material"]]["name"]], "v": v, "n": acc(A["NORMAL"]).astype(np.float64), "u": acc(A["TEXCOORD_0"]).astype(np.float64), "g": c, "i": tri})
    return res


def reduire(p, cible):
    """Moins de triangles, mêmes sommets (la matière reste en place)."""
    n = len(p["i"])
    if n <= cible:
        return p
    v = p["v"].astype(np.float32)
    src = p["i"].ravel().astype(np.uint32)
    for f in (mo.simplify, mo.simplify_sloppy):
        dst = np.zeros(len(src), np.uint32)
        k = f(dst, src, np.ascontiguousarray(v), target_index_count=cible * 3, target_error=0.9 if f is mo.simplify else 1.0)
        if 0 < k <= cible * 3 * 1.6:
            break
    i = dst[:k].reshape(-1, 3)
    garde, inv = np.unique(i, return_inverse=True)
    return {**p, "v": p["v"][garde], "n": p["n"][garde], "u": p["u"][garde], "g": p["g"][garde], "i": inv.reshape(-1, 3), **({"s": p["s"][garde]} if "s" in p else {})}


def feuilles(p, part, graine):
    """Garde une part des touffes de feuilles, agrandies pour remplir la même place."""
    nv = len(p["v"])
    i = p["i"]
    _, qui = connected_components(coo_matrix((np.ones(len(i) * 2), (np.r_[i[:, 0], i[:, 1]], np.r_[i[:, 1], i[:, 2]])), (nv, nv)), directed=False)
    nb = qui.max() + 1
    r = np.random.default_rng(graine)
    hasard = r.random(nb)
    centre = np.stack([np.bincount(qui, p["v"][:, k], nb) for k in range(3)], 1) / np.bincount(qui, minlength=nb)[:, None]
    if part < 1.0:
        # réparties dans tout le houppier : on trie par hauteur puis par angle, et on en prend une sur k
        c = centre - centre.mean(0)
        ordre = np.lexsort((np.arctan2(c[:, 2], c[:, 0]), np.floor(c[:, 1] / (np.ptp(c[:, 1]) + 1e-6) * 6)))
        pris = np.zeros(nb, bool)
        pris[ordre[np.unique(np.linspace(0, nb - 1, max(6, round(nb * part))).round().astype(int))]] = True
        grand = min(3.0, (1.0 / part) ** 0.5 * 0.94)
        v = centre[qui] + (p["v"] - centre[qui]) * grand
        tri = i[pris[qui[i[:, 0]]]]
        garde, inv = np.unique(tri, return_inverse=True)
        return {**p, "v": v[garde], "n": p["n"][garde], "u": p["u"][garde], "g": p["g"][garde], "i": inv.reshape(-1, 3), "h": hasard[qui[garde]]}
    return {**p, "h": hasard[qui]}


def etages_de_sapin(p, graine):
    """Un sapin vu de loin : des cônes en étoile, aux rayons du vrai feuillage."""
    v = p["v"]
    lo, hi = np.percentile(v[:, 1], 1), v[:, 1].max()
    axe = np.array([v[:, 0].mean(), 0, v[:, 2].mean()])
    r = np.hypot(v[:, 0] - axe[0], v[:, 2] - axe[2])
    E, N = 5, 10
    V, NO, I = [], [], []
    for k in range(E):
        y0, y1 = lo + (hi - lo) * k / E, lo + (hi - lo) * min(1.0, (k + 1.75) / E)
        ici = (v[:, 1] > y0 - 0.1) & (v[:, 1] < y0 + (hi - lo) / E)
        ray = np.percentile(r[ici], 88) * 1.12
        b = len(V)
        V.append(axe + [0, y1, 0])
        NO.append([0, 1.0, 0])
        for j in range(N):
            a = (j + 0.5 * (k % 2)) * 2 * np.pi / N
            q = ray * (1.0 if j % 2 == 0 else 0.68)
            V.append(axe + [np.cos(a) * q, y0 - (0.0 if j % 2 else 0.12 * ray), np.sin(a) * q])
            NO.append([np.cos(a), 0.55, np.sin(a)])
            I.append([b, b + 1 + (j + 1) % N, b + 1 + j])
    V, n = np.array(V, float), len(V)
    return {"mat": PIN, "v": V, "n": np.array(NO, float), "u": np.full((n, 2), 0.5), "g": np.ones(n), "i": np.array(I), "h": np.random.default_rng(graine).random(n) * 0.5 + 0.25}


def assembler(prims, nom, tronc, part, mesure):
    V, N, U, S, C, I = [], [], [], [], [], []
    base = 0
    H, c0, r0 = mesure
    for k, p in enumerate(prims):
        m = p["mat"]
        if m in FEUILLES:
            p = etages_de_sapin(p, 7 + k) if m == PIN and part < 0.2 else feuilles(p, part, 7 + k)
        else:
            p = reduire(p, tronc)
        v, nn = p["v"], p["n"]
        h = p.get("h", np.zeros(len(v)))
        y = np.clip(v[:, 1] / H, 0, 1)
        arbre = any(q["mat"] in (MORT, ECORCE, TORDU) for q in prims)
        if m in FEUILLES:
            d = (v - c0) / r0
            loin = np.linalg.norm(d, axis=1)
            haut = np.clip(d[:, 1] * 0.5 + 0.5, 0, 1)
            clair = np.clip(0.62 * haut + 0.5 * np.clip(loin - 0.35, 0, 1), 0, 1)
            dehors = d / np.maximum(loin, 1e-6)[:, None] + np.array([0, 0.25, 0])
            nn = nn * 0.35 + dehors / np.linalg.norm(dehors, axis=1, keepdims=True)          # la boule du feuillage prend la lumière d'un bloc
            col = np.stack([clair, h, np.zeros(len(v))], 1)
            souple = (0.3 * y ** 2 + 0.22 + 0.2 * h) if arbre else 0.25 + 0.3 * y
        elif m in (MORT, ECORCE, TORDU):
            col = np.repeat((0.62 + 0.38 * np.clip(v[:, 1] / 1.4, 0, 1))[:, None], 3, 1)     # plus sombre au pied
            if m == ECORCE:                                   # le kit la fait très rousse
                col = col * np.array([0.80, 0.89, 0.92])
            souple = 0.3 * y ** 2
        elif m == UNI:                                        # herbe : la couleur du kit, portée par les sommets
            col = p["c"] * (0.45 + 0.55 * p["g"][:, None])
            souple = 0.75 * p["g"]
        elif m == PLANTES:
            col = np.repeat((0.6 + 0.4 * np.clip(p["g"] * 1.4, 0, 1))[:, None], 3, 1)
            souple = 0.45 * np.clip(p["g"], 0, 1) * np.clip(v[:, 1] / 0.4, 0, 1)
        elif m == FLEURS:
            col, souple = np.ones((len(v), 3)), np.full(len(v), 0.45) * np.clip(v[:, 1] / 0.4, 0, 1)
        else:
            col, souple = np.ones((len(v), 3)), np.zeros(len(v))
        nn = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
        V.append(v)
        N.append(nn)
        U.append(p["u"])
        S.append(np.stack([souple, h], 1))
        C.append(np.hstack([col, np.full((len(v), 1), m * 16 / 255.0)]))
        I.append(p["i"][:, [0, 2, 1]].ravel() + base)         # Godot tourne dans l'autre sens
        base += len(v)
    return [np.vstack(V), np.vstack(N), np.vstack(U), np.vstack(S), np.vstack(C), np.concatenate(I)]


def main():
    SORTIE.mkdir(parents=True, exist_ok=True)
    z = zipfile.ZipFile(sys.argv[1])
    F = {i.filename.rsplit("/", 1)[-1]: z.read(i) for i in z.infolist() if i.filename.startswith("glTF/") and not i.is_dir()}
    licence = z.read("License_Standard.txt").decode("utf-8", "replace")
    assert "CC0 1.0" in licence
    (SORTIE / "LICENCE.txt").write_text(licence, encoding="utf-8")
    matieres(F)
    herbe = np.asarray(Image.open(io.BytesIO(F["Grass.png"])).convert("RGB"), float) / 255.0
    tete, blocs, ici = {}, [], 0
    for f in sorted(F):
        if not f.endswith(".gltf"):
            continue
        nom = f[:-5]
        t = next((e for r, e in TAILLE if re.match(r, nom)), 1.0)
        prims = lire(F, nom)
        for p in prims:
            p["v"] = p["v"] * t
            if p["mat"] == UNI:
                x = np.clip((p["u"] % 1.0) * herbe.shape[1], 0, herbe.shape[1] - 1).astype(int)
                p["c"] = herbe[x[:, 1], x[:, 0]] ** 1.0
        tout = np.vstack([p["v"] for p in prims])
        H = max(0.05, tout[:, 1].max())
        fe = [p["v"] for p in prims if p["mat"] in FEUILLES]
        mesure = (H, None, None)
        if fe:
            fe = np.vstack(fe)
            lo, hi = np.percentile(fe, 1, axis=0), np.percentile(fe, 99, axis=0)
            mesure = (H, (lo + hi) / 2, np.maximum((hi - lo) / 2, 0.1))
        e = []
        for tronc, part in next((n for r, n in NIVEAUX if re.match(r, nom)), [(9999, 1.0)]):
            a = assembler(prims, nom, tronc, part, mesure)
            q = {}
            for cle, x, pas in zip("vnuscit", a, [2048, 64, 2048, 64, 255, 0]):
                b = (np.round(x * pas) / pas).astype("<f4").tobytes() if pas else x.astype("<i4").tobytes()
                q[cle] = [ici, ici + len(b)]
                blocs.append(b)
                ici += len(b)
            e.append(q)
        tete[nom] = e
        print("%-24s" % nom, "%.2f x %.2f x %.2f m" % tuple(np.ptp(tout, axis=0)[[0, 1, 2]]), "triangles :", [(q["i"][1] - q["i"][0]) // 12 for q in e])
    t = json.dumps(tete, separators=(",", ":")).encode()
    with open(SORTIE / "pieces.gz", "wb") as f:
        f.write(gzip.compress(struct.pack("<I", len(t)) + t + b"".join(blocs), 9, mtime=0))
    print(len(tete), "modèles ;", {x.name: x.stat().st_size // 1024 for x in SORTIE.glob("*.*")})


if __name__ == "__main__":
    main()
