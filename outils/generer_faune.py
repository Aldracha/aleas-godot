"""Faune, créatures et bandits (nuit de Noël) : produit donnees/p8_faune.json.

Espèces (comportement, vie, dégâts, butin, forme du modèle procédural), territoires choisis sur le relief (terre ferme,
loin de la capitale, pente douce), camps de bandits dans les bois. Objets et recettes associés (viande, cuir, armes).
Les créatures sont originales (pas de bestiaire existant) ; le lore se fera avec Arthy.
"""
import json, math, os, random, struct, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from formes_betes import FORMES

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
meta = json.load(open(os.path.join(RACINE, "monde/vallee.json"), encoding="utf-8"))
T = meta["taille"]
H = struct.unpack(f"{T*T}f", open(os.path.join(RACINE, "monde/vallee_hauteurs.bin"), "rb").read())
EAU = meta["niveau_eau"]
VILLE = (205.0, 250.0)


def h(x, z):
    x, z = min(max(x, 0), T - 1.001), min(max(z, 0), T - 1.001)
    ix, iz = int(x), int(z)
    tx, tz = x - ix, z - iz
    i = iz * T + ix
    a = H[i] + (H[i + 1] - H[i]) * tx
    b = H[i + T] + (H[i + T + 1] - H[i + T]) * tx
    return a + (b - a) * tz


def terrain_ok(x, z, r):
    """Terre ferme et pente douce sur un disque de rayon r."""
    hs = []
    for k in range(12):
        for rr in (r * 0.4, r):
            px, pz = x + math.cos(k * math.pi / 6) * rr, z + math.sin(k * math.pi / 6) * rr
            if not (8 < px < T - 8 and 8 < pz < T - 8):
                return False
            hh = h(px, pz)
            if hh < EAU + 0.8:
                return False
            hs.append(hh)
    return max(hs) - min(hs) < r * 0.9


arbres = [(r[2], r[3]) for r in meta["ressources"] if r[1] in ("pin", "chene")]


def densite(x, z, r=25):
    return sum(1 for (ax, az) in arbres if (ax - x) ** 2 + (az - z) ** 2 < r * r)


ESPECES = {
    # la forme du modèle vient de formes_betes.py ; « vue » : distance (m) à laquelle l'animal te remarque, « course » : vitesse
    "cerf": {"nom": "Cerf", "comportement": "craintif", "vie": 45, "degats": 0, "vitesse": 0.95, "fuite": 15, "biome": "foret",
             "butin": {"Item_Ali_ViandeCrue": 4, "Item_Res_Cuir": 2, "Item_Res_Os": 1, "Item_Res_Bois_Cerf": 1}},
    "biche": {"nom": "Biche", "comportement": "craintif", "vie": 35, "degats": 0, "vitesse": 0.95, "fuite": 16, "biome": "foret",
              "butin": {"Item_Ali_ViandeCrue": 3, "Item_Res_Cuir": 2, "Item_Res_Os": 1}},
    "lapin": {"nom": "Lapin", "comportement": "craintif", "vie": 6, "degats": 0, "vitesse": 0.8, "fuite": 8, "biome": "prairie",
              "butin": {"Item_Ali_ViandeCrue": 1, "Item_Res_Fourrure": 1}},
    "renard": {"nom": "Renard", "comportement": "craintif", "vie": 14, "degats": 0, "vitesse": 0.9, "fuite": 11, "biome": "prairie",
               "butin": {"Item_Ali_ViandeCrue": 1, "Item_Res_Fourrure": 1}},
    "sanglier": {"nom": "Sanglier", "comportement": "neutre", "vie": 60, "degats": 9, "vitesse": 0.95, "biome": "foret",
                 "butin": {"Item_Ali_ViandeCrue": 4, "Item_Res_Cuir": 2, "Item_Res_Os": 1}},
    "loup": {"nom": "Loup", "comportement": "hostile", "vie": 40, "degats": 7, "vitesse": 1.05, "aggro": 13, "biome": "foret",
             "butin": {"Item_Ali_ViandeCrue": 2, "Item_Res_Fourrure": 2, "Item_Res_Os": 1}},
    "ours": {"nom": "Ours brun", "comportement": "neutre", "vie": 140, "degats": 18, "vitesse": 0.9, "biome": "montagne",
             "butin": {"Item_Ali_ViandeCrue": 6, "Item_Res_Fourrure": 3, "Item_Res_Os": 2}},
    "lievre": {"nom": "Lièvre", "comportement": "craintif", "vie": 8, "degats": 0, "vitesse": 1.05, "fuite": 14, "biome": "prairie",
               "butin": {"Item_Ali_ViandeCrue": 2, "Item_Res_Fourrure": 1}},
    "belette": {"nom": "Belette", "comportement": "craintif", "vie": 5, "degats": 0, "vitesse": 0.95, "fuite": 9, "biome": "foret",
                "butin": {"Item_Res_Fourrure": 1}},
    "blaireau": {"nom": "Blaireau", "comportement": "neutre", "vie": 26, "degats": 5, "vitesse": 0.7, "biome": "foret", "nuit": True,
                 "butin": {"Item_Ali_ViandeCrue": 1, "Item_Res_Fourrure": 1, "Item_Res_Os": 1}},
    "rat": {"nom": "Rat", "comportement": "craintif", "vie": 3, "degats": 0, "vitesse": 0.75, "fuite": 6, "biome": "prairie",
            "butin": {}},
    "raton": {"nom": "Raton laveur", "comportement": "craintif", "vie": 15, "degats": 0, "vitesse": 0.75, "fuite": 9, "biome": "marais", "nuit": True,
              "butin": {"Item_Ali_ViandeCrue": 1, "Item_Res_Fourrure": 1}},
    "herisson": {"nom": "Hérisson", "comportement": "craintif", "vie": 4, "degats": 0, "vitesse": 0.28, "fuite": 4, "biome": "prairie", "nuit": True,
                 "butin": {}, "boule": True},
    # créatures (originales) : à baptiser et à ancrer dans le lore avec Arthy
    "tourbard": {"nom": "Tourbard", "comportement": "hostile", "vie": 120, "degats": 14, "vitesse": 0.85, "aggro": 12, "monstre": True, "biome": "marais",
                 "description": "Bête massive des tourbières, couverte de mousse, aux yeux d'ambre. Dort le jour sous la vase.",
                 "butin": {"Item_Res_Mousse_Tourbard": 2, "Item_Res_Cuir": 3, "Item_Ali_ViandeCrue": 3}},
    "cendrecorne": {"nom": "Cendrecorne", "comportement": "hostile", "vie": 170, "degats": 20, "vitesse": 1.0, "aggro": 15, "monstre": True, "biome": "montagne",
                    "description": "Grand fauve gris cendre, une corne unique et noire au front. On dit qu'il naît des feux de forêt.",
                    "butin": {"Item_Res_Corne_Cendre": 1, "Item_Res_Fourrure": 3, "Item_Res_Os": 2}},
    "brumeloup": {"nom": "Brumeloup", "comportement": "hostile", "vie": 70, "degats": 11, "vitesse": 1.15, "aggro": 16, "monstre": True, "nuit": True, "biome": "foret",
                  "description": "Loup pâle, presque translucide, qui ne chasse qu'à la nuit tombée, en silence.",
                  "butin": {"Item_Res_Fourrure_Brume": 1, "Item_Res_Os": 1}},
}

for esp in ESPECES:
    ESPECES[esp]["forme"] = FORMES[esp]

# ---- territoires : candidats sur une grille, classés par biome
rnd = random.Random(1225)
candidats = []
for z in range(30, T - 30, 12):
    for x in range(30, T - 30, 12):
        d = math.dist((x, z), VILLE)
        if d < 75 or not terrain_ok(x, z, 10):
            continue
        hh = h(x, z)
        dens = densite(x, z)
        eau_proche = any(h(x + math.cos(a) * 18, z + math.sin(a) * 18) < EAU for a in [k * math.pi / 4 for k in range(8)])
        if eau_proche and hh < EAU + 3:
            biome = "marais"
        elif hh > 30:
            biome = "montagne"
        elif dens >= 6:
            biome = "foret"
        else:
            biome = "prairie"
        candidats.append((x, z, biome, d))

PLAN = [  # (espèce, taille de la harde, nombre de territoires)
    ("cerf", 1, 3), ("biche", 3, 3), ("lapin", 3, 4), ("renard", 1, 3), ("sanglier", 2, 3), ("loup", 3, 2), ("ours", 1, 2),
    ("tourbard", 1, 2), ("cendrecorne", 1, 1), ("brumeloup", 2, 1),
]
PETITES = [("lievre", 1, 4), ("blaireau", 1, 2), ("belette", 1, 2), ("raton", 1, 1), ("rat", 2, 2), ("herisson", 1, 4)]    # placées après les camps
zones = []
pris = []


def placer(esp, harde, nb):
    biome = ESPECES[esp]["biome"]
    loin = 140 if ESPECES[esp].get("monstre") else (100 if ESPECES[esp]["comportement"] == "hostile" else 0)
    choix = [c for c in candidats if c[2] == biome and c[3] > loin and all(math.dist(c[:2], p) > 45 for p in pris)]
    if len(choix) < nb:     # pas assez du bon biome : on prend ce qui reste de plus proche par l'esprit
        choix += [c for c in candidats if c[3] > loin and all(math.dist(c[:2], p) > 45 for p in pris) and c not in choix]
    rnd.shuffle(choix)
    for c in choix[:nb]:
        zones.append({"espece": esp, "x": c[0], "z": c[1], "rayon": 26 if ESPECES[esp]["comportement"] != "craintif" else 32, "n": harde})
        pris.append(c[:2])

for e in PLAN:
    placer(*e)

# ---- camps de bandits : en forêt, assez loin de la ville mais pas au bout du monde
camps = []
foret = sorted([c for c in candidats if c[2] == "foret" and 110 < c[3] < 220 and all(math.dist(c[:2], p) > 35 for p in pris)],
               key=lambda c: -densite(c[0], c[1]))
for c in foret:
    if all(math.dist(c[:2], (k["x"], k["z"])) > 90 for k in camps):
        camps.append({"nom": "Camp de brigands", "x": c[0], "z": c[1], "rayon": 24, "n": 3})
    if len(camps) == 2:
        break
pris += [(c["x"], c["z"]) for c in camps]
for e in PETITES:
    placer(*e)

donnees = {
    "_note": "Fichier généré par outils/generer_faune.py : modifier le script, pas ce fichier. Faune, créatures et bandits "
             "(nuit de Noël). comportement : craintif (fuit), neutre (riposte), hostile (attaque à 'aggro' m). vitesse : × la "
             "marche. Les bêtes réapparaissent dans leur territoire après 'reapparition_s'.",
    "reglages": {"portee_attaque": 2.4, "cadence_joueur_s": 0.8, "cadence_bete_s": 1.4, "laisse": 34, "reapparition_s": 240,
                 "reapparition_monstre_s": 900, "reapparition_bandit_s": 600, "degats_mains_nues": 3, "pas_dans_la_ville": True,
                 "id_premier": 100000},
    "especes": ESPECES,
    "bandit": {"nom": "Brigand", "vie": 55, "degats": 8, "aggro": 14, "vitesse": 1.0, "skins": ["bandit", "bandit_2"],
               "butin": {"Item_Ali_Pain": 1, "Item_Res_Corde": 1}, "bourse": [3, 12],
               "repliques": ["La bourse ou la vie !", "T'aurais pas dû venir par ici.", "Encore un égaré…", "On partage, l'ami ?"]},
    "zones": zones,
    "camps": camps,
    "objets": {
        "Item_Ali_ViandeCrue": {"nom": "Viande crue", "type": "Alimentation", "stack": 20, "poids": 0.5, "faim": 6,
                                "description": "À cuire au feu avant de la manger, c'est plus sûr."},
        "Item_Ali_ViandeCuite": {"nom": "Viande grillée", "type": "Alimentation", "stack": 20, "poids": 0.4, "faim": 30},
        "Item_Res_Cuir": {"nom": "Cuir", "type": "Ressource", "stack": 30, "poids": 0.6},
        "Item_Res_Fourrure": {"nom": "Fourrure", "type": "Ressource", "stack": 30, "poids": 0.5},
        "Item_Res_Os": {"nom": "Os", "type": "Ressource", "stack": 40, "poids": 0.3},
        "Item_Res_Bois_Cerf": {"nom": "Bois de cerf", "type": "Ressource", "stack": 10, "poids": 1.0},
        "Item_Res_Mousse_Tourbard": {"nom": "Mousse de Tourbard", "type": "Ressource", "stack": 10, "poids": 0.2,
                                     "description": "Toujours humide, elle luit faiblement dans le noir."},
        "Item_Res_Corne_Cendre": {"nom": "Corne de Cendrecorne", "type": "Ressource", "stack": 5, "poids": 2.0,
                                  "description": "Noire et tiède, même des jours après."},
        "Item_Res_Fourrure_Brume": {"nom": "Fourrure de Brumeloup", "type": "Ressource", "stack": 10, "poids": 0.3,
                                    "description": "Pâle et légère comme un brouillard du matin."},
        "Item_Arm_Gourdin": {"nom": "Gourdin", "type": "Arme", "stack": 1, "poids": 1.5, "emplacement": "main", "outil": "gourdin",
                             "degats": 7, "durabilite": 90},
        "Item_Arm_Lance": {"nom": "Lance d'os", "type": "Arme", "stack": 1, "poids": 1.8, "emplacement": "main", "outil": "lance",
                           "degats": 12, "durabilite": 120},
        "Item_Arm_Epee": {"nom": "Épée courte", "type": "Arme", "stack": 1, "poids": 2.2, "emplacement": "main", "outil": "epee",
                          "degats": 17, "durabilite": 260},
    },
    "recettes": {
        "viande_grillee": {"nom": "Viande grillée", "ingredients": {"Item_Ali_ViandeCrue": 1}, "produit": {"Item_Ali_ViandeCuite": 1},
                           "station": "feu_de_camp", "xp": "cuisine"},
        "gourdin": {"nom": "Gourdin", "ingredients": {"Item_Res_Bois": 3}, "produit": {"Item_Arm_Gourdin": 1}},
        "lance_os": {"nom": "Lance d'os", "ingredients": {"Item_Res_Bois": 2, "Item_Res_Os": 2, "Item_Res_Corde": 1}, "produit": {"Item_Arm_Lance": 1}},
    },
}
json.dump(donnees, open(os.path.join(RACINE, "donnees/p8_faune.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
from collections import Counter
print("territoires :", len(zones), Counter(z["espece"] for z in zones), "; bêtes :", sum(z["n"] for z in zones), "; camps :", len(camps))
print("biomes candidats :", Counter(c[2] for c in candidats))
