#!/usr/bin/env python3
"""Prépare pour le jeu les kits de Quaternius (licence CC0, domaine public) :

  python3 -I outils/kits_quaternius.py "Medieval Village MegaKit[Standard].zip" "Fantasy Props MegaKit[Standard].zip"
  … --pieces : refait seulement pieces.gz, sans toucher aux images

Écrit dans modeles/kits/ :
  matieres.webp   les 16 matières des deux kits, rangées en 4 x 4 : le jeu en fait un seul matériau (kits.gdshader)
  reliefs.webp    les mêmes, en relief (textures normales)
  pieces.gz       toutes les pièces : sommets, normales, dépliage, numéro de matière, couleurs, triangles
Il faut numpy et Pillow. Les kits : https://quaternius.com (Medieval Village MegaKit, Fantasy Props MegaKit).
"""
import gzip, io, json, pathlib, re, struct, sys, zipfile
import numpy as np
from PIL import Image

SORTIE = pathlib.Path(__file__).resolve().parent.parent / "modeles" / "kits"
T, TN = 1024, 512                    # côté d'une matière : couleur, relief
# numéro de la matière -> (nom du matériau dans les kits, couleur, relief) ; 0 : unie, la couleur vient des sommets
MATIERES = {
    1: (["MI_WoodTrim", "MI_WoodTrim_Wear"], "T_WoodTrim"), 2: (["MI_RockTrim"], "T_RockTrim"), 3: (["MI_Brick"], "T_Brick"),
    4: (["MI_RedBrick"], "T_RedBrick"), 5: (["MI_UnevenBrick"], "T_UnevenBrick"), 6: (["MI_Plaster"], "T_Plaster"),
    7: (["MI_RoundTiles"], "T_RoundTiles"), 8: (["MI_MetalOrnaments"], "T_MetalOrnaments"), 9: (["MI_Vine"], "T_VineLeaf_png"),
    12: (["MI_Trim_Furniture"], "T_Trim_Furniture"), 13: (["MI_Trim_Metal", "MI_Trim_Metal_Vertex"], "T_Trim_Metal"),
    14: (["MI_Trim_Cloth", "MI_Banner"], "T_Trim_Cloth"), 15: (["MI_Trim_Props", "MI_Trim_Props_Vertex"], "T_Trim_Props"),
}
PLANCHES, CHAUME = 10, 11            # deux matières composées ici
VERRE = "MI_WindowGlass"             # les vitres restent des trous : on voit au travers, comme avant
SANS = re.compile(r"^Book_Simplified")      # pièces inutiles ici


def lire_zip(chemins):
    f = {}
    for c in chemins:
        z = zipfile.ZipFile(c)
        for i in z.infolist():
            if "/glTF/" in "/" + i.filename and not i.is_dir():
                f[i.filename.rsplit("/", 1)[-1]] = z.read(i)
    return f


def image(F, nom, taille, mode="RGB"):
    return Image.open(io.BytesIO(F[nom])).convert(mode).resize((taille, taille), Image.LANCZOS)


def relief_de(h, force):
    """Texture normale (Y vers le haut) d'une image de hauteurs qui se répète."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * force
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * force
    n = np.dstack([-dx, -dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8))


def chaume(t):
    """Des rangs de brins de paille qui descendent, plus sombres au ras de chaque rang."""
    r = np.random.default_rng(4)
    h = np.zeros((t, t))
    rangs, y = 4, np.arange(t)
    for k in range(5200):
        x, y0, l = r.integers(0, t), r.integers(0, t), r.integers(t // 14, t // 5)
        ys = (y0 + np.arange(l)) % t
        xs = (x + np.round(np.arange(l) * r.normal(0, 0.05))).astype(int)
        v = r.uniform(0.35, 1.0)
        for e in range(max(1, t // 512)):
            h[ys, (xs + e) % t] = np.maximum(h[ys, (xs + e) % t] * 0.55, v * (0.75 + 0.25 * np.sin(np.pi * np.arange(l) / l)))
    pli = ((y / t * rangs) % 1.0)[:, None]
    ombre = 0.55 + 0.45 * np.clip(pli * 3.2, 0, 1) * (1.0 - 0.25 * pli)
    c = np.array([198, 164, 98])[None, None] * (0.42 + 0.62 * h[..., None]) * ombre[..., None]
    c += r.normal(0, 3, (t, t, 1))
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)), h * 0.6 + 1.6 * ombre


def matieres(F):
    A, N = Image.new("RGB", (4 * T, 4 * T), (255, 255, 255)), Image.new("RGB", (4 * TN, 4 * TN), (128, 128, 255))
    place = lambda im, k, t: ((k % 4) * t, (k // 4) * t)
    for k, (_, base) in MATIERES.items():
        coul = base + ("_BaseColor.png" if base + "_BaseColor.png" in F else ".png")
        if k == 9:                   # feuille de vigne : le découpage est dans la transparence, on le garde en gris
            a = Image.open(io.BytesIO(F[coul])).convert("RGBA").resize((T, T), Image.LANCZOS)
            im = Image.merge("RGB", [a.getchannel("A")] * 3)
        else:
            im = image(F, coul, T)
        A.paste(im, place(im, k, T))
        nor = {"T_RedBrick": "T_Brick"}.get(base, base) + "_Normal.png"
        if nor in F:
            N.paste(image(F, nor, TN), place(None, k, TN))
    # planches : la bande sombre du bois (0,31 à 0,62 du dépliage), répétée trois fois pour couvrir 2 m sans fin
    for im, nom, t in [(A, "T_WoodTrim_BaseColor.png", T), (N, "T_WoodTrim_Normal.png", TN)]:
        b = image(F, nom, 2 * t).crop((0, round(0.312 * 2 * t), 2 * t, round(0.619 * 2 * t)))
        for q in range(3):
            y0, y1 = round(q * t / 3), round((q + 1) * t / 3)
            im.paste(b.resize((t, y1 - y0), Image.LANCZOS), ((PLANCHES % 4) * t, (PLANCHES // 4) * t + y0))
    c, h = chaume(T)
    A.paste(c, place(c, CHAUME, T))
    N.paste(relief_de(np.asarray(Image.fromarray(h.astype(np.float32)).resize((TN, TN), Image.BILINEAR)), 1.4), place(None, CHAUME, TN))
    A.save(SORTIE / "matieres.webp", quality=88, method=6)
    N.save(SORTIE / "reliefs.webp", quality=90, method=6)
    moy = [[255, 255, 255]] * 16
    for k in range(16):
        x, y = place(None, k, T)
        moy[k] = [round(float(v)) for v in np.asarray(A.crop((x, y, x + T, y + T))).reshape(-1, 3).mean(0)]
    return moy


def pieces(F):
    num = {m: k for k, (ms, _) in MATIERES.items() for m in ms}
    tete, blocs = {}, []
    ici = 0

    def ecrire(a, t):
        nonlocal ici
        b = np.ascontiguousarray(a, t).tobytes()
        blocs.append(b)
        d = ici
        ici += len(b)
        return [d, ici]
    for f in sorted(F):
        nom = f[:-5]
        if not f.endswith(".gltf") or SANS.match(nom):
            continue
        d = json.loads(F[f])
        buf = [F[b["uri"]] for b in d["buffers"]]

        def acc(i):
            a = d["accessors"][i]
            v = d["bufferViews"][a["bufferView"]]
            t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[a["componentType"]]
            c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
            x = np.frombuffer(buf[v["buffer"]], t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
            return x / {"u1": 255.0, "<u2": 65535.0}[t] if a.get("normalized") else x
        V, NO, UV, CO, ID, seg = [], [], [], [], [], []
        base = 0
        for nd in d["nodes"]:
            if "mesh" not in nd:
                continue
            q = np.array(nd.get("rotation", [0, 0, 0, 1.0]))
            s, p = np.array(nd.get("scale", [1.0] * 3)), np.array(nd.get("translation", [0.0] * 3))
            x, y, z, w = q
            M = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            for pr in d["meshes"][nd["mesh"]]["primitives"]:
                mat = d["materials"][pr["material"]]["name"]
                if mat == VERRE:
                    continue
                A = pr["attributes"]
                v = acc(A["POSITION"]) * s @ M.T + p
                V.append(v)
                NO.append(acc(A["NORMAL"]) / s @ M.T)
                UV.append(acc(A["TEXCOORD_0"]))
                CO.append(acc(A["COLOR_0"])[:, :3] if "COLOR_0" in A else np.ones((len(v), 3)))
                t = acc(pr["indices"]).ravel().astype(np.int64).reshape(-1, 3)[:, [0, 2, 1]]      # Godot tourne dans l'autre sens
                ID.append(t.ravel() + base)
                seg.append([num.get(mat, 0), base, base + len(v)])
                base += len(v)
        if not V:
            continue
        no = np.vstack(NO)
        no /= np.maximum(np.linalg.norm(no, axis=1, keepdims=True), 1e-9)
        co = np.vstack(CO)
        e = {"v": ecrire(np.vstack(V), "<f4"), "n": ecrire(no, "<f4"), "u": ecrire(np.vstack(UV), "<f4"), "i": ecrire(np.concatenate(ID), "<i4"), "s": seg}
        if co.min() < 0.99:
            e["c"] = ecrire(np.hstack([co, np.ones((len(co), 1))]), "<f4")
        tete[nom] = e
    return tete, b"".join(blocs)


def main():
    SORTIE.mkdir(parents=True, exist_ok=True)
    F = lire_zip([x for x in sys.argv[1:] if x != "--pieces"])
    if "--pieces" in sys.argv:
        b = gzip.decompress((SORTIE / "pieces.gz").read_bytes())
        moy = json.loads(b[4:4 + struct.unpack("<I", b[:4])[0]])["moyennes"]
    else:
        moy = matieres(F)
    P, blocs = pieces(F)
    t = json.dumps({"moyennes": moy, "pieces": P}, separators=(",", ":")).encode()
    with open(SORTIE / "pieces.gz", "wb") as f:
        f.write(gzip.compress(struct.pack("<I", len(t)) + t + blocs, 9, mtime=0))
    print(len(P), "pièces,", len(blocs) // 1024, "ko ;", {x.name: x.stat().st_size // 1024 for x in SORTIE.glob("*.*")})
    print("couleurs moyennes", moy)


if __name__ == "__main__":
    main()
