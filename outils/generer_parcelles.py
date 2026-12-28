"""Cadastre (lot 8) : zones, prix, usages et parcelles prédécoupées (faubourgs et campagne).

Produit donnees/p10_parcelles.json (lu à l'identique par le serveur et le client : scripts/commun/cadastre.gd).
- Les lots de la VILLE (un par bâtiment de la capitale) sont calculés par le jeu, pas ici.
- Faubourgs : lots serrés, séparés par des ruelles de 4 m, entre 12 et 120 m des remparts.
- Campagne : grands lots espacés, sur les terrains assez plats.
Un lot évite l'eau et ses rives, les fortes pentes, les gués, la route de la porte et les camps de brigands.

--image f.png : dessine le résultat sur le relief (contrôle à l'œil).
"""
import json, math, os, sys
import numpy as np

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lire = lambda f: json.load(open(os.path.join(RACINE, f), encoding="utf-8"))
meta, cap, faune = lire("monde/vallee.json"), lire("donnees/capitale.json"), lire("donnees/p8_faune.json")
T = meta["taille"]
H = np.fromfile(os.path.join(RACINE, "monde/vallee_hauteurs.bin"), dtype="<f4").reshape(T, T)
EAU = meta["niveau_eau"]
C = np.array(cap["centre"]); RV = cap["rayon"]
GUES = [(g["x"], g["z"]) for g in meta["gues"]]
PORTE = cap["porte"]["exterieur"]

REGLAGES = {
    "obligatoire": True,
    "bornes": {"max": 12, "cote_min": 2, "largeur_min": 5},
    "ville": {"nom": "Ville", "prix_m2": 8, "marge": 1.0, "surface_min": 20, "surface_max": 400},
    "faubourg": {"nom": "Faubourgs", "prix_m2": 3, "surface_min": 60, "surface_max": 600},
    "campagne": {"nom": "Campagne", "prix_m2": 1, "surface_min": 150, "surface_max": 3600},
    "abords_remparts": 10, "faubourg_jusqu_a": 120,
    "bonus_eau": 0.25, "malus_pente": -0.25,
    "facteur_batiment": 1.5, "prix_defaut": {"Item_Res_Poutre": 8},
    "loyer": 0.05, "impot": 0.01, "taxe_vente": 0.05, "rachat_ville": 0.5,
    "saisons_impayees_max": 2,
    "prix_prevot": [-0.2, 0.5],
    "part_pnj": 0.05,
    "abri_jours_reels": 3.0,
    "portee_borne": 1.8, "portee_panneau": 2.2, "portee_affichage": 70,
    "vol_recolte_karma": -1,
}
USAGES = {
    "habitation": {"nom": "Habitation", "min_m2": 9, "taxe_m2": 0.1, "effet": "On y dort et on y loge des villageois."},
    "echoppe": {"nom": "Échoppe", "min_m2": 8, "taxe_m2": 0.3, "effet": "On y pose un comptoir : ta marchandise se vend même en ton absence."},
    "atelier": {"nom": "Atelier", "min_m2": 12, "taxe_m2": 0.2, "effet": "Les objets qu'on y fabrique sont de meilleure qualité.", "bonus_niveau": 8},
    "entrepot": {"nom": "Entrepôt", "min_m2": 8, "taxe_m2": 0.15, "effet": "Les coffres y contiennent deux fois plus.", "facteur_coffre": 2.0},
}
# bâtiments de la capitale (rang dans donnees/capitale.json) : jamais vendus
PUBLICS_PLANS = ["ville_chapelle", "ville_corps_de_garde", "ville_taverne"]
MAISON_PREVOT = 6


def dist_eau(x, z, r=8):
    x0, x1, z0, z1 = int(max(0, x - r)), int(min(T, x + r + 1)), int(max(0, z - r)), int(min(T, z + r + 1))
    zz, xx = np.nonzero(H[z0:z1, x0:x1] < EAU + 0.15)
    return r if len(xx) == 0 else float(np.min(np.hypot(xx + x0 - x, zz + z0 - z)))


def convient(x0, z0, x1, z1, pente_max):
    if x0 < 14 or z0 < 14 or x1 > T - 14 or z1 > T - 14:
        return None
    bloc = H[int(z0) - 5:int(z1) + 6, int(x0) - 5:int(x1) + 6]
    if bloc.min() < EAU + 0.3:              # l'eau ou sa rive (5 m)
        return None
    b = H[int(z0):int(z1) + 1, int(x0):int(x1) + 1]
    gz, gx = np.gradient(b)
    p = np.hypot(gx, gz)
    if np.percentile(p, 60) > pente_max or np.percentile(p, 95) > pente_max * 3:
        return None
    for gx_, gz_ in GUES:
        if x0 - 12 < gx_ < x1 + 12 and z0 - 12 < gz_ < z1 + 12:
            return None
    # la route de la porte vers le gué, 5 m de part et d'autre
    for k in range(41):
        a = k / 40
        rx, rz = PORTE[0] + (GUES[0][0] - PORTE[0]) * a, PORTE[1] + (GUES[0][1] - PORTE[1]) * a
        if x0 - 5 < rx < x1 + 5 and z0 - 5 < rz < z1 + 5:
            return None
    for c in faune["camps"]:
        if math.hypot((x0 + x1) / 2 - c["x"], (z0 + z1) / 2 - c["z"]) < c["rayon"] + 14:
            return None
    return float(np.median(p))


def d_centre(x0, z0, x1, z1):
    """distances mini et maxi du rectangle au centre de la ville"""
    px, pz = min(max(C[0], x0), x1), min(max(C[1], z0), z1)
    loin = max(math.hypot(x - C[0], z - C[1]) for x in (x0, x1) for z in (z0, z1))
    return math.hypot(px - C[0], pz - C[1]), loin


def grille(larges, ecart, pente, dedans, limite):
    """trame de rues : colonnes et rangées de largeurs variées, séparées par des passages"""
    res, zz, kz = [], 16, 0
    while zz < T - 16:
        prof = larges[(kz * 2 + 1) % len(larges)]
        xx, kx = 16, kz % len(larges)
        while xx < T - 16:
            larg = larges[kx % len(larges)]
            r = (xx, zz, xx + larg, zz + prof)
            if dedans(r):
                p = convient(*r, pente)
                if p is not None:
                    res.append([p, r])
            xx += larg + ecart
            kx += 1
        zz += prof + ecart
        kz += 1
    return res


def main():
    lim_f = RV + REGLAGES["faubourg_jusqu_a"]
    faub = grille([14, 10, 18, 12, 24, 16], 4, 0.16,
                  lambda r: d_centre(*r)[0] > RV + REGLAGES["abords_remparts"] + 4 and d_centre(*r)[1] < lim_f, None)
    # au plus 48 lots, les plus proches de la ville d'abord
    faub.sort(key=lambda e: d_centre(*e[1])[0] + e[0] * 60)
    faub = faub[:48]
    camp = grille([32, 24, 40, 20, 36, 28], 10, 0.36, lambda r: d_centre(*r)[0] > lim_f + 4, None)
    choisis = []
    for p, r in sorted(camp, key=lambda e: e[0]):
        cx, cz = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
        voisins = sum(1 for _, q in choisis if math.hypot((q[0] + q[2]) / 2 - cx, (q[1] + q[3]) / 2 - cz) < 75)
        if voisins < 3:
            choisis.append([p, r])
        if len(choisis) >= 40:
            break
    lots = []
    for zone, lettre, liste in (("faubourg", "F", faub), ("campagne", "C", choisis)):
        liste.sort(key=lambda e: math.atan2((e[1][1] + e[1][3]) / 2 - C[1], (e[1][0] + e[1][2]) / 2 - C[0]))
        for n, (p, r) in enumerate(liste, 1):
            cx, cz = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
            bord = min(dist_eau(x, z, 14) for x in (r[0], cx, r[2]) for z in (r[1], cz, r[3]))
            f = 1.0 + (REGLAGES["bonus_eau"] if bord < 12 else 0) + (REGLAGES["malus_pente"] if p > 0.12 else 0)
            surface = (r[2] - r[0]) * (r[3] - r[1])
            lots.append({"id": f"{lettre}{n:02d}", "zone": zone, "bornes": [[r[0], r[1]], [r[2], r[1]], [r[2], r[3]], [r[0], r[3]]], "prix": int(round(surface * REGLAGES[zone]["prix_m2"] * f))})
    data = {
        "_note": "Fichier généré par outils/generer_parcelles.py : modifier le script, pas ce fichier. Prix en pièces de bronze ; loyer, impôt : part du prix, par saison ; taxe_m2 : par saison et par m² de plancher, selon l'usage.",
        "reglages": REGLAGES, "usages": USAGES,
        "ville": {"publics_plans": PUBLICS_PLANS, "maison_prevot": MAISON_PREVOT},
        "prevot": {"nom": "Maître Anselme, le greffier", "skin": "robot_2", "x": 186.4, "z": 238.8},
        "registre": {"x": 186.6, "z": 236.7},
        "reserves": [{"nom": "gué", "x": round(x, 1), "z": round(z, 1), "r": 14} for x, z in GUES] + [{"nom": "porte de la capitale", "x": PORTE[0], "z": PORTE[1], "r": 12}, {"nom": "cimetière", "x": 246, "z": 304, "r": 11}]
        + [{"nom": "camp de brigands", "x": c["x"], "z": c["z"], "r": c["rayon"]} for c in faune["camps"]],
        "lots": lots,
        "objets": {
            "Item_Out_Chaine": {"nom": "Chaîne d'arpenteur", "type": "Outil", "poids": 1.5, "stack": 1, "unique": True, "emplacement": "main",
                                "description": "Sert à borner les terrains : le prévôt les inscrit aussitôt au registre, un architecte les lui propose."},
            "Item_Registre_Prevot": {"nom": "Registre du prévôt", "type": "Registre", "poids": 0.8, "stack": 1,
                                     "description": "La copie personnelle du prévôt : le registre, les impayés et ses propres notes."},
            "Item_Dec_Comptoir": {"nom": "Comptoir", "type": "Meuble", "poids": 8, "stack": 1, "unique": True, "meuble": "comptoir",
                                  "description": "Se pose dans une échoppe : on y met sa marchandise, avec son prix."},
        },
        "recettes": {"comptoir": {"nom": "Comptoir", "ingredients": {"Item_Res_Planche": 6, "Item_Res_Poutre": 2}, "produit": {"Item_Dec_Comptoir": 1}, "xp": "menuiserie", "poste": "etabli", "qualite": True}},
    }
    json.dump(data, open(os.path.join(RACINE, "donnees/p10_parcelles.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    sf = [l for l in lots if l["zone"] == "faubourg"]; sc = [l for l in lots if l["zone"] == "campagne"]
    for nom, s in (("faubourgs", sf), ("campagne", sc)):
        print(nom, len(s), "lots, prix", min(l["prix"] for l in s), "à", max(l["prix"] for l in s))
    if "--image" in sys.argv:
        from PIL import Image, ImageDraw
        g = np.clip((H - EAU) / 60, 0, 1)
        gz, gx = np.gradient(H)
        omb = np.clip(0.75 - (gx + gz) * 0.35, 0.3, 1.2)
        img = np.stack([(150 - 40 * g) * omb, (175 - 60 * g) * omb, (110 - 20 * g) * omb], -1)
        img[H < EAU] = (70, 120, 170)
        im = Image.fromarray(np.clip(img, 0, 255).astype("uint8")).resize((T * 3, T * 3))
        d = ImageDraw.Draw(im)
        d.polygon([(x * 3, z * 3) for x, z in cap["sommets"]], outline=(40, 30, 30), width=5)
        for l in lots:
            x0, z0 = [v * 3 for v in l["bornes"][0]]
            d.polygon([(x * 3, z * 3) for x, z in l["bornes"]], outline=(255, 220, 60) if l["zone"] == "faubourg" else (255, 140, 60), width=2)
            d.text((x0 + 3, z0 + 2), l["id"], fill=(20, 20, 20))
        im.save(sys.argv[sys.argv.index("--image") + 1])


main()
