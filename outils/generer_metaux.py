#!/usr/bin/env python3
"""Métaux (lot 6 du 29/12) : filons, minerais, charbon, lingots, forge, outils de bronze et de fer. Produit donnees/p20_metaux.json.

Chaîne : filon (pioche) -> minerai ; meule (bois) -> charbon ; bas fourneau -> lingot ; forge -> outils, armes, clous, bijoux.
Dureté : une pioche de pierre entame le cuivre, l'étain et le charbon ; le fer, l'argent et l'or demandent une pioche de bronze.
Lancer : python3 outils/generer_metaux.py
"""
import json, os
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FILONS = {   # id : (nom, coups, dureté, minerai, combien, repousse en s, prix du minerai)
    "filon_cuivre": ("Filon de cuivre", 8, 1, "Item_Min_Cuivre", 3, 2400, 4),
    "filon_etain": ("Filon d'étain", 8, 1, "Item_Min_Etain", 3, 2400, 5),
    "filon_charbon": ("Veine de charbon", 6, 1, "Item_Min_Charbon", 4, 1800, 2),
    "filon_fer": ("Filon de fer", 12, 2, "Item_Min_Fer", 3, 3000, 6),
    "filon_argent": ("Filon d'argent", 14, 2, "Item_Min_Argent", 2, 5400, 16),
    "filon_or": ("Filon d'or", 16, 2, "Item_Min_Or", 1, 7200, 45),
}
res = lambda nom, poids, desc, **o: {"nom": nom, "type": "Ressource", "stack": 60, "poids": poids, "description": desc, **o}
outil = lambda nom, genre, force, dur, palier, desc, **o: {"nom": nom, "type": "Outil", "stack": 1, "unique": True, "emplacement": "main", "poids": 2.0, "outil": genre,
                                                         "force": force, "durabilite": dur, "palier": palier, "description": desc, **o}
objets = {
    "Item_Min_Cuivre": res("Minerai de cuivre", 1.4, "Une pierre verdie. On la fond au bas fourneau."),
    "Item_Min_Etain": res("Minerai d'étain", 1.4, "Gris et lourd. Avec le cuivre, il donne le bronze."),
    "Item_Min_Fer": res("Minerai de fer", 1.6, "Rouille et noir. Il demande beaucoup de charbon."),
    "Item_Min_Argent": res("Minerai d'argent", 1.4, "Des filets clairs dans la roche."),
    "Item_Min_Or": res("Minerai d'or", 1.4, "Quelques paillettes dans le quartz."),
    "Item_Min_Charbon": res("Charbon de terre", 0.8, "Il se trie à la meule, et brûle comme le charbon de bois."),
    "Item_Res_Charbon": res("Charbon", 0.3, "Il chauffe assez pour fondre les métaux."),
    "Item_Lin_Cuivre": res("Lingot de cuivre", 1.6, "Rouge et tendre."),
    "Item_Lin_Etain": res("Lingot d'étain", 1.5, "Blanc et mou."),
    "Item_Lin_Bronze": res("Lingot de bronze", 1.6, "Trois parts de cuivre, une d'étain."),
    "Item_Lin_Fer": res("Lingot de fer", 1.8, "Une loupe martelée jusqu'à ce qu'elle soit nette."),
    "Item_Lin_Argent": res("Lingot d'argent", 1.8, "Pour les bijoux et les belles pièces."),
    "Item_Lin_Or": res("Lingot d'or", 2.2, "On ne le laisse pas traîner."),
    "Item_Res_Clou": {**res("Clous", 0.02, "Pour les charpentes et les coffres."), "stack": 200},
    "Item_Out_PiocheBronze": outil("Pioche de bronze", "pioche", 3, 260, 2, "Elle entame le fer, l'argent et l'or."),
    "Item_Out_PiocheFer": outil("Pioche de fer", "pioche", 5, 480, 3, "La meilleure pioche."),
    "Item_Out_HacheBronze": outil("Hache de bronze", "hache", 3, 200, 2, "Plus solide que la pierre."),
    "Item_Out_ScieFer": outil("Scie de fer", "scie", 3, 360, 3, "Des dents qui ne s'usent guère.", poids=1.2),
    "Item_Out_FaucilleFer": outil("Faucille de fer", "faucille", 3, 340, 3, "La moisson va plus vite.", poids=0.9),
    "Item_Out_CouteauFer": outil("Couteau de fer", "couteau", 2, 380, 3, "Pour dépecer et sculpter.", poids=0.4),
    "Item_Arm_EpeeBronze": {"nom": "Épée de bronze", "type": "Arme", "stack": 1, "unique": True, "emplacement": "main", "poids": 1.6, "outil": "epee", "degats": 15, "durabilite": 200,
                            "description": "Courte et lourde."},
    "Item_Arm_EpeeFer": {"nom": "Épée de fer", "type": "Arme", "stack": 1, "unique": True, "emplacement": "main", "poids": 1.5, "outil": "epee", "degats": 21, "durabilite": 360,
                         "description": "Forgée, trempée, affûtée."},
    "Item_Arm_LanceFer": {"nom": "Lance à pointe de fer", "type": "Arme", "stack": 1, "unique": True, "emplacement": "main", "poids": 2.0, "outil": "lance", "degats": 17, "durabilite": 260,
                          "description": "De quoi tenir un loup à distance."},
    "Item_Bij_AnneauArgent": {"nom": "Anneau d'argent", "type": "Bijou", "stack": 5, "poids": 0.02, "description": "Fin et poli."},
    "Item_Bij_AnneauOr": {"nom": "Anneau d'or", "type": "Bijou", "stack": 5, "poids": 0.03, "description": "Un bijou de bourgeois."},
}
B, P, C = "Item_Res_Bois", "Item_Res_Pierre", "Item_Res_Charbon"
r = lambda nom, poste, ing, prod, xp, **o: {"nom": nom, "poste": poste, "ingredients": ing, "produit": prod, "xp": xp, **o}
L = lambda m: "Item_Lin_" + m
recettes = {
    "charbonniere": {"nom": "Meule à charbon", "ingredients": {B: 8, P: 4}, "place": "charbonniere", "emprise": 1.3, "xp": "abattage"},
    "bas_fourneau": {"nom": "Bas fourneau", "ingredients": {P: 22, B: 6}, "place": "bas_fourneau", "emprise": 1.0, "xp": "taille_de_pierre"},
    "forge": {"nom": "Forge", "ingredients": {P: 16, "Item_Res_Poutre": 2, L("Cuivre"): 3}, "place": "forge", "emprise": 1.3, "xp": "forge"},
    "charbon": r("Charbon de bois", "charbonniere", {B: 4}, {C: 3}, "abattage"),
    "charbon_terre": r("Trier du charbon de terre", "charbonniere", {"Item_Min_Charbon": 2}, {C: 3}, "minage"),
    "lingot_cuivre": r("Lingot de cuivre", "bas_fourneau", {"Item_Min_Cuivre": 3, C: 1}, {L("Cuivre"): 1}, "forge"),
    "lingot_etain": r("Lingot d'étain", "bas_fourneau", {"Item_Min_Etain": 3, C: 1}, {L("Etain"): 1}, "forge"),
    "lingot_bronze": r("Bronze (quatre lingots)", "bas_fourneau", {L("Cuivre"): 3, L("Etain"): 1, C: 1}, {L("Bronze"): 4}, "forge"),
    "lingot_fer": r("Lingot de fer", "bas_fourneau", {"Item_Min_Fer": 4, C: 3}, {L("Fer"): 1}, "forge", talent="forge"),
    "lingot_argent": r("Lingot d'argent", "bas_fourneau", {"Item_Min_Argent": 3, C: 2}, {L("Argent"): 1}, "forge", talent="forge"),
    "lingot_or": r("Lingot d'or", "bas_fourneau", {"Item_Min_Or": 3, C: 2}, {L("Or"): 1}, "forge", talent="forge"),
    "pioche_bronze": r("Pioche de bronze", "forge", {L("Bronze"): 2, B: 2}, {"Item_Out_PiocheBronze": 1}, "forge", qualite=True),
    "hache_bronze": r("Hache de bronze", "forge", {L("Bronze"): 2, B: 2}, {"Item_Out_HacheBronze": 1}, "forge", qualite=True),
    "epee_bronze": r("Épée de bronze", "forge", {L("Bronze"): 3, "Item_Res_Cuir": 1}, {"Item_Arm_EpeeBronze": 1}, "forge", qualite=True, talent="forge"),
    "clous": r("Clous (trente)", "forge", {L("Fer"): 1}, {"Item_Res_Clou": 30}, "forge", talent="forge"),
    "pioche_fer": r("Pioche de fer", "forge", {L("Fer"): 2, B: 2}, {"Item_Out_PiocheFer": 1}, "forge", qualite=True, talent="forge"),
    "hache_fer": r("Hache de fer", "forge", {L("Fer"): 2, B: 2}, {"Item_Out_HacheFer": 1}, "forge", qualite=True, talent="forge"),
    "scie_fer": r("Scie de fer", "forge", {L("Fer"): 1, "Item_Res_Planche": 1}, {"Item_Out_ScieFer": 1}, "forge", qualite=True, talent="forge"),
    "faucille_fer": r("Faucille de fer", "forge", {L("Fer"): 1, B: 1}, {"Item_Out_FaucilleFer": 1}, "forge", qualite=True, talent="forge"),
    "couteau_fer": r("Couteau de fer", "forge", {L("Fer"): 1, B: 1}, {"Item_Out_CouteauFer": 1}, "forge", qualite=True, talent="forge"),
    "epee_fer": r("Épée de fer", "forge", {L("Fer"): 3, "Item_Res_Cuir": 1}, {"Item_Arm_EpeeFer": 1}, "forge", qualite=True, talent="forge"),
    "lance_fer": r("Lance à pointe de fer", "forge", {L("Fer"): 1, B: 3, "Item_Res_Cuir": 1}, {"Item_Arm_LanceFer": 1}, "forge", qualite=True, talent="forge"),
    "anneau_argent": r("Anneaux d'argent (deux)", "forge", {L("Argent"): 1, C: 1}, {"Item_Bij_AnneauArgent": 2}, "orfevrerie", talent="orfevrerie"),
    "anneau_or": r("Anneaux d'or (deux)", "forge", {L("Or"): 1, C: 1}, {"Item_Bij_AnneauOr": 2}, "orfevrerie", talent="orfevrerie"),
}
articles = {f[3]: {"prix": f[6], "achete": True} for f in FILONS.values()}
articles.update({C: {"prix": 3, "achete": True, "vend": True}, L("Cuivre"): {"prix": 16, "achete": True}, L("Etain"): {"prix": 19, "achete": True}, L("Bronze"): {"prix": 20, "achete": True},
                 L("Fer"): {"prix": 38, "achete": True}, L("Argent"): {"prix": 60, "achete": True}, L("Or"): {"prix": 160, "achete": True},
                 "Item_Bij_AnneauArgent": {"prix": 46, "achete": True}, "Item_Bij_AnneauOr": {"prix": 120, "achete": True}})
data = {
    "_note": "Fichier généré par outils/generer_metaux.py : modifier le script, pas ce fichier. coups : à multiplier par la force de la pioche ; durete : palier de pioche minimal (1 pierre, 2 bronze, 3 fer) ; repousse en secondes.",
    "types": {k: {"nom": f[0], "coups": f[1], "durete": f[2], "outil": "pioche", "butin": {f[3]: f[4]}, "repousse": f[5], "talent": "minage"} for k, f in FILONS.items()},
    "postes": {"charbonniere": {"nom": "Meule à charbon", "talent": "abattage"}, "bas_fourneau": {"nom": "Bas fourneau", "talent": "forge"}, "forge": {"nom": "Forge", "talent": "forge"}},
    "objets": objets, "recettes": recettes, "articles": articles,
}
json.dump(data, open(os.path.join(RACINE, "donnees/p20_metaux.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(objets), "objets,", len(recettes), "recettes")
