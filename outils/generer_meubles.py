#!/usr/bin/env python3
"""Mobilier et décor (lot 8 du 29/12). Produit donnees/p24_meubles.json. Les modèles : scripts/client/formes_meubles.gd.

Un meuble : usage « assise », « rangement » (contenance en kg), « lit » (couchage), « lumiere », ou « decor » ;
mur = [largeur, hauteur, hauteur du centre] pour ce qui s'accroche ; dehors : se pose aussi dehors, sur sa parcelle.
Lancer : python3 outils/generer_meubles.py
"""
import json, os
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B, PL, PO, C, T, F, L, CU, P, CL = ("Item_Res_Bois", "Item_Res_Planche", "Item_Res_Poutre", "Item_Res_Corde", "Item_Res_Toile", "Item_Res_Fibre", "Item_Res_Laine", "Item_Res_Cuir",
                                    "Item_Res_Pierre", "Item_Res_Clou")
FER, BRZ, ET = "Item_Lin_Fer", "Item_Lin_Bronze", "Item_Lin_Etain"
# type : (nom, poids, ingrédients, poste, talent d'exercice, talent requis ?, options)
M = {
    "chaise": ("Chaise", 4, {PL: 3}, "etabli", "menuiserie", False, {"usage": "assise"}),
    "banc": ("Banc", 6, {PL: 4}, "etabli", "menuiserie", False, {"usage": "assise", "dehors": True, "places": 2}),
    "fauteuil": ("Fauteuil", 9, {PL: 4, CU: 1, L: 2}, "etabli", "menuiserie", True, {"usage": "assise"}),
    "table_longue": ("Grande table", 18, {PL: 10, PO: 2}, "etabli", "menuiserie", True, {"usage": "decor"}),
    "gueridon": ("Guéridon", 5, {PL: 3}, "etabli", "menuiserie", False, {"usage": "decor"}),
    "armoire": ("Armoire", 22, {PL: 14, C: 1}, "etabli", "menuiserie", True, {"usage": "rangement", "kg": 140}),
    "commode": ("Commode", 14, {PL: 9}, "etabli", "menuiserie", True, {"usage": "rangement", "kg": 80}),
    "etagere": ("Étagère", 10, {PL: 7}, "etabli", "menuiserie", False, {"usage": "rangement", "kg": 60}),
    "tonneau": ("Tonneau", 9, {PL: 5, C: 1}, "etabli", "menuiserie", False, {"usage": "rangement", "kg": 70, "dehors": True}),
    "caisse": ("Caisse", 5, {PL: 4}, "etabli", "travail_du_bois", False, {"usage": "rangement", "kg": 50, "dehors": True}),
    "panier": ("Panier", 1.5, {F: 10}, "metier_tisser", "tissage", False, {"usage": "rangement", "kg": 18}),
    "lit_bois": ("Lit de bois", 20, {PL: 10, T: 2, L: 4}, "etabli", "menuiserie", True, {"usage": "lit", "lits": 1}),
    "grand_lit": ("Grand lit", 32, {PL: 16, PO: 2, T: 4, L: 8}, "etabli", "menuiserie", True, {"usage": "lit", "lits": 2}),
    "berceau": ("Berceau", 6, {PL: 4, T: 1}, "etabli", "menuiserie", True, {"usage": "decor"}),
    "paravent": ("Paravent", 6, {PL: 3, T: 3}, "etabli", "menuiserie", False, {"usage": "decor"}),
    "pot_fleurs": ("Pot de fleurs", 3, {P: 2, F: 3}, "billot", "taille_de_pierre", False, {"usage": "decor", "dehors": True}),
    "jardiniere": ("Jardinière", 6, {PL: 3, F: 4}, "etabli", "travail_du_bois", False, {"usage": "decor", "dehors": True}),
    "livres": ("Pile de livres", 2, {"Item_Parchemin": 4, CU: 1}, "etabli", "illustration", False, {"usage": "decor"}),
    "tonnelet": ("Tonnelet sur chevalet", 8, {PL: 4, B: 3, C: 1}, "etabli", "menuiserie", False, {"usage": "decor", "dehors": True}),
    "ratelier": ("Râtelier", 8, {PL: 4, B: 2}, "etabli", "menuiserie", False, {"usage": "decor"}),
    "chandelier": ("Chandelier sur pied", 5, {FER: 1, F: 2}, "forge", "forge", True, {"usage": "lumiere", "lum": ["Item_Res_Bois", 1, 6, 18, [0, 1.52, 0], 7.0]}),
    "bougeoir": ("Bougeoir", 0.8, {BRZ: 1, F: 1}, "forge", "forge", False, {"usage": "lumiere", "lum": ["Item_Res_Fibre", 2, 5, 15, [0, 0.27, 0], 4.5]}),
    "lanterne_murale": ("Lanterne murale", 2, {PL: 1, C: 1, T: 1}, "etabli", "travail_du_bois", False, {"usage": "lumiere", "mur": [0.36, 0.55, 1.9], "lum": ["Item_Res_Bois", 1, 5, 20, [0, -0.08, 0.24], 7.0]}),
    "etagere_murale": ("Étagère murale", 3, {PL: 2}, "etabli", "menuiserie", False, {"usage": "rangement", "kg": 15, "mur": [1.1, 0.5, 1.5]}),
    "portemanteau": ("Portemanteau", 2, {PL: 1, B: 1}, "etabli", "menuiserie", False, {"usage": "decor", "mur": [0.9, 0.35, 1.7]}),
    "miroir": ("Miroir d'étain", 3, {PL: 1, ET: 1}, "forge", "forge", False, {"usage": "decor", "mur": [0.5, 0.8, 1.5]}),
    "blason": ("Écu mural", 4, {PL: 2, BRZ: 1}, "forge", "forge", False, {"usage": "decor", "mur": [0.6, 0.7, 1.8]}),
}
DESC = {"assise": "On s'y assied (E).", "rangement": "On y range jusqu'à %d kg.", "lit": "On y dort bien mieux que par terre.", "lumiere": "S'allume seul à la tombée du jour, tant qu'il reste de quoi brûler.", "decor": "Pour se sentir chez soi."}
objets, recettes, types, lumieres, contenants = {}, {}, {}, {}, {}
for t, (nom, poids, ing, poste, xp, requis, o) in M.items():
    oid = "Item_Meu_" + "".join(x.capitalize() for x in t.split("_"))
    d = DESC[o["usage"]]
    ob = {"nom": nom, "type": "Meuble", "stack": 1, "poids": poids, "meuble": t, "description": d % o["kg"] if "%d" in d else d}
    if "lits" in o: ob["lits"] = o["lits"]
    if "mur" in o: ob.update({"mur": True, "taille_mur": o["mur"][:2], "hauteur_mur": o["mur"][2]})
    if o["usage"] == "rangement":
        ob["rangement"] = True; contenants[t] = o["kg"]
    objets[oid] = ob
    r = {"nom": nom, "poste": poste, "ingredients": ing, "produit": {oid: 1}, "xp": xp, "qualite": True}
    if requis: r["talent"] = xp
    recettes["meuble_" + t] = r
    types[t] = {k: v for k, v in {"nom": nom, "usage": o["usage"], "dehors": o.get("dehors"), "places": o.get("places")}.items() if v is not None}
    if "lum" in o:
        q = o["lum"]
        lumieres[t] = {"nom": nom, "nuits_max": q[3], "nuits_depart": 4, "recharge": q[:3], "flamme": q[4], "portee": q[5]}
data = {"_note": "Fichier généré par outils/generer_meubles.py : modifier le script, pas ce fichier.", "types": types, "lumieres": lumieres, "contenants": contenants, "objets": objets, "recettes": recettes}
json.dump(data, open(os.path.join(RACINE, "donnees/p24_meubles.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(types), "meubles")
