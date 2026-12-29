#!/usr/bin/env python3
"""Art (lot 7 du 29/12) : tableaux, tapis et bas-reliefs dessinés point par point. Produit donnees/p23_art.json.

Tout ce qui se règle est ici : formats par niveau (décision de Cédric : de 20 x 30 à 120 x 200), palette (Arthy peut la
changer librement : l'ordre des couleurs ne doit plus bouger une fois que des œuvres existent, on ajoute à la fin).
Lancer : python3 outils/generer_art.py
"""
import json, os
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# (nom, teinte, niveau à partir duquel on sait la préparer)
PALETTE = [
    ("Noir d'os", "1b1714", 0), ("Gris de cendre", "4a4744", 10), ("Gris de pierre", "807b73", 0), ("Gris clair", "b5afa3", 10), ("Blanc de craie", "efe8d8", 0),
    ("Brun de noyer", "3a2518", 0), ("Terre brûlée", "6a3f22", 0), ("Terre de Sienne", "9a5f2e", 10), ("Ocre", "c48a3a", 0), ("Ocre clair", "e2b96a", 10), ("Sable", "f0dcaa", 20),
    ("Garance", "7a1f22", 0), ("Vermillon", "b8342a", 10), ("Corail", "dc6a4a", 25), ("Rose thé", "e8a58c", 25),
    ("Orangé", "d8792a", 20), ("Jaune d'or", "eac03c", 0), ("Jaune pâle", "f5e58a", 20),
    ("Vert sombre", "22402c", 10), ("Vert mousse", "3f6a35", 0), ("Vert pré", "6c9a3f", 10), ("Vert tendre", "a8c46a", 20),
    ("Bleu de nuit", "1c2a48", 10), ("Bleu d'outremer", "2c4a86", 0), ("Azur", "4c82b8", 20), ("Bleu ciel", "8fbfd8", 25), ("Glace", "cfe4e8", 35),
    ("Violet", "4a2c56", 25), ("Lilas", "85588c", 35), ("Mauve", "b994b8", 35),
    ("Chair claire", "e9bf98", 20), ("Chair mate", "b57a52", 20),
]
TOILE, BOIS, FIBRE, LAINE, PIERRE = "Item_Res_Toile", "Item_Res_Bois", "Item_Res_Fibre", "Item_Res_Laine", "Item_Res_Pierre"
GENRES = {
    "tableau": {"nom": "Tableau", "objet": "Item_Art_Tableau", "poste": "chevalet", "talent": "illustration", "verbe": "Peindre", "cm_par_point": 1.25, "fond": "e8dcc0",
                "formats": [(20, 30, 0), (32, 48, 10), (48, 72, 25), (64, 96, 40), (90, 135, 60), (120, 200, 80)]},
    "tapis": {"nom": "Tapis", "objet": "Item_Art_Tapis", "poste": "metier_tisser", "talent": "tissage", "verbe": "Tisser", "cm_par_point": 3.5, "fond": "b59c74",
              "formats": [(20, 30, 0), (30, 50, 15), (40, 70, 30), (60, 90, 50), (80, 120, 75)]},
    "relief": {"nom": "Bas-relief", "objet": "Item_Art_Relief", "poste": "billot", "talent": "sculpture", "verbe": "Sculpter", "cm_par_point": 2.5, "fond": "b8b0a0",
               "formats": [(20, 30, 0), (32, 48, 20), (48, 72, 45), (60, 90, 70)],
               "profondeurs": [2, 3, 4, 5], "niveaux_profondeur": [0, 15, 30, 45], "percer": 5, "cm_par_cran": 1.4},
}
def ingredients(g, w, h):
    aire = w * h * (GENRES[g]["cm_par_point"] / 100) ** 2          # m²
    if g == "tableau":
        return {TOILE: max(1, round(aire * 1.6)), BOIS: max(1, round((w + h) * 0.0125 * 1.6))}
    if g == "tapis":
        return {LAINE: max(2, round(aire * 1.8)), FIBRE: max(4, round(aire * 5))}
    return {PIERRE: max(4, round(aire * 16))}

objets = {
    "Item_Art_Pigments": {"nom": "Pots de couleurs", "type": "Ressource", "stack": 40, "poids": 0.2, "description": "Terres, os brûlé, garance et un peu d'œuf. Un pot couvre 800 points d'un tableau ou teint 800 points d'un tapis."},
    "Item_Dec_Chevalet": {"nom": "Chevalet", "type": "Meuble", "stack": 1, "poids": 5, "meuble": "chevalet", "description": "On y peint, ou on y expose une toile."},
}
for g, G in GENRES.items():
    objets[G["objet"]] = {"nom": G["nom"], "type": "Meuble", "stack": 1, "poids": {"tableau": 2.0, "tapis": 5.0, "relief": 14.0}[g], "meuble": g, "mur": True, "art": g,
                          "description": {"tableau": "S'accroche au mur, chez soi.", "tapis": "Se pose au sol, ou s'accroche au mur comme une tapisserie.", "relief": "S'accroche au mur. Percé, il laisse voir à travers."}[g]}
recettes = {
    "pigments": {"nom": "Pots de couleurs (deux)", "poste": "billot", "ingredients": {"Item_Ali_Baies": 4, PIERRE: 1, FIBRE: 1}, "produit": {"Item_Art_Pigments": 2}, "xp": "illustration"},
    "chevalet": {"nom": "Chevalet", "poste": "etabli", "ingredients": {BOIS: 5, "Item_Res_Corde": 1}, "produit": {"Item_Dec_Chevalet": 1}, "xp": "travail_du_bois"},
}
for g, G in GENRES.items():
    for w, h, n in G["formats"]:
        r = {"nom": "%s %d × %d" % ({"tableau": "Toile", "tapis": "Tapis", "relief": "Plaque à sculpter"}[g], w, h), "poste": G["poste"], "ingredients": ingredients(g, w, h),
             "produit": {G["objet"]: 1}, "xp": G["talent"], "art": {"genre": g, "w": w, "h": h}}
        if n:
            r["niveau"] = n
        recettes["art_%s_%dx%d" % (g, w, h)] = r
data = {
    "_note": "Fichier généré par outils/generer_art.py : modifier le script, pas ce fichier. niveau : niveau du talent à partir duquel le format, la couleur ou la profondeur est permis.",
    "palette": [{"nom": n, "c": c, "niveau": v} for n, c, v in PALETTE],
    "genres": {g: {**{k: v for k, v in G.items() if k != "formats"}, "formats": [{"w": w, "h": h, "niveau": n} for w, h, n in G["formats"]]} for g, G in GENRES.items()},
    "reglages": {"points_par_pot": 800, "points_par_progres": 150, "progres_max": 12, "titre_max": 40, "accroche_portee": 2.4, "hauteur_centre": 1.55},
    "postes": {"chevalet": {"nom": "Chevalet", "talent": "illustration"}},
    "objets": objets, "recettes": recettes,
    "articles": {"Item_Art_Pigments": {"prix": 6, "achete": True, "vend": True}},
}
json.dump(data, open(os.path.join(RACINE, "donnees/p23_art.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(recettes), "recettes,", len(PALETTE), "couleurs")
for k, r in recettes.items():
    print(" ", k, r["ingredients"], r.get("niveau", 0))
