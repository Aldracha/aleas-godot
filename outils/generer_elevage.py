"""Élevage (lot 7) : produit donnees/p13_elevage.json (espèces, prix, nourriture, produits, enclos, objets et recettes).
Durées en jours de jeu (1 jour = 20 minutes réelles). Formes des modèles : formes_betes.py."""
import json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from formes_betes import FORMES

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERBE = ["Item_Res_Fibre", "Item_Res_Seigle", "Item_Ali_Navet", "Item_Ali_Chou"]
GRAINS = ["Item_Gra_Seigle", "Item_Gra_Lin", "Item_Res_Seigle", "Item_Gra_Chou", "Item_Gra_Navet"]
RESTES = ["Item_Ali_Navet", "Item_Ali_Chou", "Item_Ali_Baies", "Item_Res_Seigle", "Item_Ali_Pain", "Item_Ali_ViandeCrue"]
CARNE = ["Item_Ali_ViandeCrue", "Item_Ali_ViandeCuite", "Item_Ali_Truite", "Item_Ali_Carpe", "Item_Ali_PoissonGrille"]


def e(nom, article, prix, place, mange, viande, **o):
    return dict(nom=nom, article=article, prix=prix, place=place, mange=mange, viande=viande, **o)


# place : place prise dans l'enclos ; pature : se nourrit seul hors de l'hiver ; croissance, gestation : jours de jeu
ESPECES = {
    "cheval": e("Cheval", "le cheval", 400, 3, HERBE, {"Item_Ali_ViandeCrue": 8, "Item_Res_Cuir": 4, "Item_Res_Os": 2}, pature=True, croissance=60, gestation=40, portee=1,
                monture={"vitesse": 1.75, "selle": 0.7}, trait=1.0, suit=True),
    "ane": e("Âne", "l'âne", 160, 2, HERBE, {"Item_Ali_ViandeCrue": 5, "Item_Res_Cuir": 3, "Item_Res_Os": 1}, pature=True, croissance=45, gestation=36, portee=1,
             monture={"vitesse": 1.3, "selle": 0.27}, trait=0.85, suit=True),
    "boeuf": e("Bœuf", "le bœuf", 260, 3, HERBE, {"Item_Ali_ViandeCrue": 12, "Item_Res_Cuir": 5, "Item_Res_Os": 3}, pature=True, croissance=50, trait=0.9, suit=True, sterile=True),
    "vache": e("Vache", "la vache", 220, 3, HERBE, {"Item_Ali_ViandeCrue": 10, "Item_Res_Cuir": 5, "Item_Res_Os": 3}, pature=True, croissance=50, gestation=36, portee=1, suit=True,
               produit={"objet": "Item_Ali_Lait", "n": 3, "jours": 1, "verbe": "Traire", "outil": "seau", "geste": "trait", "femelle": True}),
    "cochon": e("Cochon", "le cochon", 90, 2, RESTES + HERBE, {"Item_Ali_ViandeCrue": 9, "Item_Res_Cuir": 2, "Item_Res_Os": 2}, croissance=24, gestation=16, portee=4),
    "mouton": e("Mouton", "le mouton", 80, 1, HERBE, {"Item_Ali_ViandeCrue": 4, "Item_Res_Laine": 1, "Item_Res_Os": 1}, pature=True, croissance=24, gestation=20, portee=1,
                produit={"objet": "Item_Res_Laine", "n": 4, "jours": 8, "verbe": "Tondre", "outil": "couteau", "geste": "caresse"}),
    "chevre": e("Chèvre", "la chèvre", 90, 1, HERBE + ["Item_Ali_Baies"], {"Item_Ali_ViandeCrue": 4, "Item_Res_Cuir": 2, "Item_Res_Os": 1}, pature=True, croissance=24, gestation=20, portee=2, suit=True,
                produit={"objet": "Item_Ali_Lait", "n": 2, "jours": 1, "verbe": "Traire", "outil": "seau", "geste": "trait", "femelle": True}),
    "poule": e("Poule", "la poule", 14, 0.4, GRAINS, {"Item_Ali_ViandeCrue": 1, "Item_Res_Plume": 3}, croissance=10, gestation=6, portee=3,
               produit={"objet": "Item_Ali_Oeuf", "n": 1, "jours": 1, "verbe": "Ramasser l'œuf", "geste": "ramasse", "femelle": True}),
    "dindon": e("Dindon", "le dindon", 30, 0.6, GRAINS, {"Item_Ali_ViandeCrue": 3, "Item_Res_Plume": 5}, croissance=16, gestation=10, portee=3),
    "canard": e("Canard", "le canard", 16, 0.4, GRAINS, {"Item_Ali_ViandeCrue": 1, "Item_Res_Plume": 4}, pature=True, croissance=12, gestation=8, portee=4,
                produit={"objet": "Item_Ali_Oeuf", "n": 1, "jours": 2, "verbe": "Ramasser l'œuf", "geste": "ramasse", "femelle": True}),
    "oie": e("Oie", "l'oie", 28, 0.5, GRAINS + ["Item_Res_Fibre"], {"Item_Ali_ViandeCrue": 2, "Item_Res_Plume": 6}, pature=True, croissance=16, gestation=10, portee=3, garde=True,
             produit={"objet": "Item_Res_Plume", "n": 3, "jours": 5, "verbe": "Prendre des plumes", "geste": "caresse"}),
    "lapin_ferme": e("Lapin", "le lapin", 12, 0.3, HERBE, {"Item_Ali_ViandeCrue": 1, "Item_Res_Fourrure": 1}, croissance=8, gestation=6, portee=5),
    "chien": e("Chien", "le chien", 60, 0, CARNE + ["Item_Ali_Pain"], {}, croissance=20, gestation=14, portee=3, suit=True, garde=True, compagnon=True),
    "chat": e("Chat", "le chat", 25, 0, CARNE + ["Item_Ali_Lait"], {}, croissance=14, gestation=12, portee=3, suit=True, compagnon=True),
}
for k in ESPECES:
    ESPECES[k]["forme"] = FORMES[k]

data = {
    "_note": "Fichier généré par outils/generer_elevage.py : modifier le script, pas ce fichier. Lot 7. Durées en jours de jeu (20 min réelles).",
    "reglages": {"id_premier": 200000, "max_par_joueur": 24, "suit_max": 3, "chance_naissance": 0.12, "faim_par_jour": 25, "jeune_taille": [0.5, 0.75, 1.0],
                 "rachat": 0.6, "portee": 2.6, "rayon_garde": 18, "repos_garde_s": 60},
    "eleveuse": {"nom": "Odile l'éleveuse", "skin": "robot_1", "x": 229.6, "z": 270.6},
    "enclos": {"enclos": {"nom": "Enclos", "places": 8, "rayon": 3.6}, "poulailler": {"nom": "Poulailler", "places": 4, "rayon": 2.6, "petits": True}},
    "noms": ["Marguerite", "Brunette", "Noiraud", "Câline", "Roussette", "Grison", "Bijou", "Pâquerette", "Mousse", "Tonnerre", "Noisette", "Perle", "Grelot", "Fauvette", "Sabot", "Ficelle", "Muguet", "Cannelle", "Bougon", "Plume"],
    "especes": ESPECES,
    "objets": {
        "Item_Ali_Lait": {"nom": "Lait", "type": "Alimentation", "stack": 20, "poids": 1.0, "faim": 6, "soif": 14},
        "Item_Ali_Oeuf": {"nom": "Œuf", "type": "Alimentation", "stack": 24, "poids": 0.06, "faim": 5},
        "Item_Ali_Omelette": {"nom": "Omelette", "type": "Alimentation", "stack": 10, "poids": 0.2, "faim": 24},
        "Item_Ali_Fromage": {"nom": "Fromage", "type": "Alimentation", "stack": 20, "poids": 0.5, "faim": 28},
        "Item_Res_Laine": {"nom": "Laine", "type": "Ressource", "stack": 40, "poids": 0.25},
        "Item_Res_Plume": {"nom": "Plumes", "type": "Ressource", "stack": 60, "poids": 0.02},
    },
    "recettes": {
        "enclos": {"nom": "Enclos (8 places)", "place": "enclos", "emprise": 4.2, "ingredients": {"Item_Res_Bois": 14, "Item_Res_Corde": 2}, "xp": "elevage"},
        "poulailler": {"nom": "Poulailler (volailles et lapins)", "place": "poulailler", "emprise": 2.2, "ingredients": {"Item_Res_Planche": 10, "Item_Res_Fibre": 6, "Item_Res_Corde": 1}, "xp": "elevage"},
        "omelette": {"nom": "Omelette", "ingredients": {"Item_Ali_Oeuf": 3}, "produit": {"Item_Ali_Omelette": 1}, "station": "feu_de_camp", "xp": "cuisine"},
        "fromage": {"nom": "Fromage", "ingredients": {"Item_Ali_Lait": 4}, "produit": {"Item_Ali_Fromage": 1}, "station": "feu_de_camp", "xp": "cuisine"},
        "toile_laine": {"nom": "Toile de laine", "ingredients": {"Item_Res_Laine": 3}, "produit": {"Item_Res_Toile": 1}, "poste": "metier_tisser", "xp": "tissage"},
        "fleches_plumes": {"nom": "Flèches empennées", "ingredients": {"Item_Res_Bois": 1, "Item_Res_Pierre": 1, "Item_Res_Plume": 2}, "produit": {"Item_Mun_Fleche": 10}, "xp": "travail_du_bois"},
        "carriole": {"nom": "Carriole", "place": "carriole", "emprise": 1.6, "ingredients": {"Item_Res_Planche": 24, "Item_Res_Poutre": 8, "Item_Res_Corde": 5, "Item_Res_Cuir": 2}, "talent": "menuiserie", "xp": "menuiserie"},
    },
}
json.dump(data, open(os.path.join(RACINE, "donnees/p13_elevage.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
# prix de vente des produits
c = json.load(open(os.path.join(RACINE, "donnees/commerce.json"), encoding="utf-8"))
c["articles"].update({"Item_Ali_Lait": {"prix": 3, "achete": True}, "Item_Ali_Oeuf": {"prix": 2, "achete": True}, "Item_Ali_Fromage": {"prix": 14, "achete": True, "vend": True},
                      "Item_Ali_Omelette": {"prix": 7, "achete": True}, "Item_Res_Laine": {"prix": 4, "achete": True}, "Item_Res_Plume": {"prix": 1, "achete": True}})
json.dump(c, open(os.path.join(RACINE, "donnees/commerce.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(ESPECES), "espèces")
