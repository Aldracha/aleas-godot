"""Capitale fortifiée : enceinte, tours, porte, escaliers du chemin de ronde, bâtiments et gardes.

Produit donnees/capitale.json (lu à l'identique par le serveur et le client : scripts/commun/capitale.gd).
Les bâtiments sont placés automatiquement (couronnes autour de la place) et vérifiés : dans l'enceinte, sans
chevauchement, loin des PNJ, de l'autel, des postes, des escaliers des remparts et de la rue de la porte.
"""
import json, math, os, struct

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CENTRE = (205.0, 250.0)
R = 44.0              # rayon de l'enceinte (axe du mur, aux sommets)
COTES = 12
EP = 2.4              # épaisseur du mur
CASE = 2.0

meta = json.load(open(os.path.join(RACINE, "monde/vallee.json"), encoding="utf-8"))
T = meta["taille"]
H = struct.unpack(f"{T*T}f", open(os.path.join(RACINE, "monde/vallee_hauteurs.bin"), "rb").read())
plans = json.load(open(os.path.join(RACINE, "donnees/construction.json"), encoding="utf-8"))["plans"]
maitres = json.load(open(os.path.join(RACINE, "donnees/p2_maitres.json"), encoding="utf-8"))["maitres"]
foi = json.load(open(os.path.join(RACINE, "donnees/p4_foi.json"), encoding="utf-8"))


def h(x, z):
    fx, fz = min(max(x, 0), T - 1.001), min(max(z, 0), T - 1.001)
    ix, iz = int(fx), int(fz)
    tx, tz = fx - ix, fz - iz
    i = iz * T + ix
    a = H[i] + (H[i + 1] - H[i]) * tx
    b = H[i + T] + (H[i + T + 1] - H[i + T]) * tx
    return a + (b - a) * tz


def pol(a, r):
    return (CENTRE[0] + math.cos(a) * r, CENTRE[1] + math.sin(a) * r)


# ---- enceinte : sommets aux angles 15° + 30° k ; la porte au milieu du côté qui regarde l'est (angle 0)
sommets = [pol(math.radians(15 + 30 * k - 30 * (COTES // 2 - 0)), R) for k in range(COTES)]
sommets = [pol(math.radians(-15 + 360 * k / COTES), R) for k in range(COTES)]   # côté 0 : de -15° à +15° (la porte)
# sommet du chemin de ronde : constant, au-dessus du point le plus haut du pied du mur
pied = []
for k in range(COTES):
    a, b = sommets[k], sommets[(k + 1) % COTES]
    for t in range(11):
        pied.append(h(a[0] + (b[0] - a[0]) * t / 10, a[1] + (b[1] - a[1]) * t / 10))
sommet = round(max(pied) + 5.0, 2)

rampes = [{"angle": 120.0}, {"angle": 240.0}]
LONG_RAMPE, LARG_RAMPE = 10.0, 1.8
r_face_int = R * math.cos(math.radians(15)) - EP / 2
for rp in rampes:
    a = math.radians(rp["angle"])
    haut = r_face_int + 1.0           # le haut de la rampe entre d'1 m dans le mur
    rp["centre"] = [round(v, 3) for v in pol(a, haut - LONG_RAMPE / 2)]
    rp["axe"] = [round(math.cos(a), 5), round(math.sin(a), 5)]
    rp["long"] = LONG_RAMPE
    rp["larg"] = LARG_RAMPE
    bas = pol(a, haut - LONG_RAMPE)
    rp["y0"] = round(h(*bas), 3)

# ---- points à garder libres
libres = [(float(meta[k]["x"]), float(meta[k]["z"]), 3.5) for k in ("veilleur", "marchande", "intendant", "feu_village", "apparition")]
for m in maitres.values():
    if "pos" in m:
        libres.append((m["pos"][0], m["pos"][1], 5.0))
A = json.load(open(os.path.join(RACINE, "donnees/construction.json"), encoding="utf-8"))["architecte"]
libres.append((A["x"], A["z"], 4.0))
for l in foi.get("lieux", {}).values() if isinstance(foi.get("lieux"), dict) else []:
    if "x" in l:
        libres.append((l["x"], l["z"], 5.0))
libres.append((217.4, 270.6, 5.0))     # autel du village


def coins(x, z, r, w, d, marge=0.0):
    ex, ez = w * CASE / 2 + marge, d * CASE / 2 + marge
    if r % 2:
        ex, ez = ez, ex
    return [(x - ex, z - ez), (x + ex, z - ez), (x + ex, z + ez), (x - ex, z + ez)]


def dans_poly(p, poly):
    c = False
    for k in range(len(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
    return c


interieur = [pol(math.radians(-15 + 360 * k / COTES), (R * math.cos(math.radians(15)) - EP / 2 - 3.2) / math.cos(math.radians(15)))
             for k in range(COTES)]


def rect_chevauche(a, b):
    ax0, az0 = min(p[0] for p in a), min(p[1] for p in a)
    ax1, az1 = max(p[0] for p in a), max(p[1] for p in a)
    bx0, bz0 = min(p[0] for p in b), min(p[1] for p in b)
    bx1, bz1 = max(p[0] for p in b), max(p[1] for p in b)
    return ax0 < bx1 and bx0 < ax1 and az0 < bz1 and bz0 < az1


def zone_rampe(rp):
    a = math.radians(rp["angle"])
    pts = []
    for u in (-LONG_RAMPE / 2 - 3.0, LONG_RAMPE / 2):
        for v in (-LARG_RAMPE / 2 - 1.5, LARG_RAMPE / 2 + 1.5):
            pts.append((rp["centre"][0] + math.cos(a) * u - math.sin(a) * v, rp["centre"][1] + math.sin(a) * u + math.cos(a) * v))
    return pts


refus = {}


def valide(x, z, r, p, poses):
    P = plans[p]
    c = coins(x, z, r, P["w"], P["d"])
    cm = coins(x, z, r, P["w"], P["d"], 1.6)   # rue de 3 m entre deux maisons
    if not all(dans_poly(q, interieur) for q in c):
        return "rempart"
    if any(math.dist(q, CENTRE) < 15.5 for q in c) or math.dist((x, z), CENTRE) < 18:
        return "place"
    # rue de la porte (est) : bande de 8 m de large
    if any(q[0] > CENTRE[0] + 8 and abs(q[1] - CENTRE[1]) < 4.5 for q in c) or (x > CENTRE[0] and abs(z - CENTRE[1]) < 4.5 + P["d"]):
        if any(q[0] > CENTRE[0] + 8 and abs(q[1] - CENTRE[1]) < 4.5 for q in c):
            return "rue"
    for (lx, lz, lr) in libres:
        cx = min(max(lx, min(q[0] for q in c)), max(q[0] for q in c))
        cz = min(max(lz, min(q[1] for q in c)), max(q[1] for q in c))
        if math.dist((cx, cz), (lx, lz)) < lr:
            return "pnj"
    for rp in rampes:
        if rect_chevauche(cm, zone_rampe(rp)):
            return "escalier"
    for o in poses:
        if rect_chevauche(cm, coins(o["x"], o["z"], o["r"], plans[o["plan"]]["w"], plans[o["plan"]]["d"])):
            return "voisin"
    hs = [h(*q) for q in c] + [h(x, z)]
    if max(hs) - min(hs) > 1.4:
        return "pente"
    return ""


def orient(x, z):
    """Quart de tour qui tourne la porte (côté sud du plan, +z) vers la place."""
    dx, dz = CENTRE[0] - x, CENTRE[1] - z
    dirs = [(0, 1), (1, 0), (0, -1), (-1, 0)]     # +z tourné de r quarts de tour (Basis(UP, r·π/2))
    return max(range(4), key=lambda r: dirs[r][0] * dx + dirs[r][1] * dz)


cycle_int = ["ville_taverne", "ville_maison_colombage", "ville_echoppe", "ville_maison_brique", "ville_maison_bourgeoise",
             "ville_maison_colombage", "ville_echoppe", "ville_maison_brique"]
cycle_ext = ["ville_maison_colombage", "ville_grange", "ville_maison_brique", "ville_corps_de_garde", "ville_maison_colombage",
             "ville_echoppe", "ville_maison_bourgeoise", "ville_maison_brique", "ville_grange"]
poses = []
speciaux = [("ville_chapelle", 205.0 - 26.0, 250.0 + 2.0, None), ("ville_corps_de_garde", 205.0 + 30.0, 250.0 - 9.0, 0)]
for (p, x, z, r) in speciaux:
    rr = orient(x, z) if r is None else r
    e = valide(x, z, rr, p, poses)
    if e == "":
        poses.append({"plan": p, "x": x, "z": z, "r": rr})
    else:
        print("refusé", p, e)
for (rayon, pas, cycle) in ((24.5, 15, cycle_int), (33.5, 11, cycle_ext)):
    k = 0
    a = 0.0
    while a < 360:
        p = cycle[k % len(cycle)]
        ok = False
        for da in (0, 3, -3, 6):
            x, z = pol(math.radians(a + da), rayon)
            x, z = round(x * 2) / 2, round(z * 2) / 2
            r = orient(x, z)
            e = valide(x, z, r, p, poses)
            if e == "":
                poses.append({"plan": p, "x": x, "z": z, "r": r})
                ok = True
                break
            refus[e] = refus.get(e, 0) + 1
        if ok:
            k += 1
        a += pas
print("bâtiments :", len(poses), "refus :", refus)

noms = {"ville_taverne": ["Au Sanglier d'Or", "La Chope Fêlée"], "ville_chapelle": ["Chapelle de la Capitale"],
        "ville_corps_de_garde": ["Corps de garde", "Poste de la porte", "Poste du nord"]}
deja = {}
for i, b in enumerate(poses):
    n = noms.get(b["plan"])
    k = deja.get(b["plan"], 0)
    deja[b["plan"]] = k + 1
    b["nom"] = n[k % len(n)] if n else plans[b["plan"]]["nom"]

# ---- gardes : deux à la porte, deux en ronde sur le chemin de ronde, deux dans les rues
porte_ext = pol(0, R * math.cos(math.radians(15)) + EP / 2 + 2.0)
porte_int = pol(0, R * math.cos(math.radians(15)) - EP / 2 - 2.0)
r_ronde = R - 0.25 / math.cos(math.radians(15))       # au milieu de la partie où l'on marche
ronde = [list(map(lambda v: round(v, 2), pol(math.radians(-15 + 360 * k / COTES), r_ronde))) for k in range(COTES)]
rues = [list(map(lambda v: round(v, 2), pol(math.radians(a), 19.5))) for a in range(0, 360, 30)]
gardes = [
    {"nom": "Garde Aubert", "poste": "porte", "x": round(porte_ext[0], 2), "z": round(porte_ext[1] - 2.6, 2)},
    {"nom": "Garde Ysolde", "poste": "porte", "x": round(porte_ext[0], 2), "z": round(porte_ext[1] + 2.6, 2)},
    {"nom": "Garde Thibault", "poste": "ronde", "depart": 0},
    {"nom": "Garde Mahé", "poste": "ronde", "depart": 6},
    {"nom": "Garde Enguerrand", "poste": "rues", "depart": 0},
    {"nom": "Garde Clémence", "poste": "rues", "depart": 6},
]

sortie = {
    "_note": "Fichier généré par outils/generer_capitale.py : modifier le script, pas ce fichier. Capitale fortifiée (nuit de Noël). "
             "Enceinte : polygone de 'cotes' sommets (axe du mur) ; côté 0 = la porte (est, vers le gué). Le chemin de ronde est à "
             "'sommet' m (constant) et se parcourt à l'étage 'etage_ronde' ; on y monte par les 'rampes' (escaliers de pierre).",
    "centre": list(CENTRE), "rayon": R, "cotes": COTES, "epaisseur": EP, "parapet": 0.5, "sommet": sommet,
    "etage_ronde": 4, "largeur_porte": 3.6, "tour_rayon": 2.8, "tour_hauteur": 3.2, "tour_cotes": 8,
    "sommets": [[round(a, 3), round(b, 3)] for a, b in sommets],
    "porte": {"exterieur": [round(v, 2) for v in porte_ext], "interieur": [round(v, 2) for v in porte_int]},
    "rampes": rampes,
    "batiments": poses,
    "gardes": gardes, "ronde": ronde, "rues": rues,
    "id_premier_batiment": 900000,
}
json.dump(sortie, open(os.path.join(RACINE, "donnees/capitale.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("sommet du chemin de ronde :", sommet, "m ; pied du mur de", round(min(pied), 2), "à", round(max(pied), 2))
