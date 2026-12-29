#!/usr/bin/env python3
"""Génère donnees/construction.json : modules de construction, réglages des chantiers, plans tout faits.

Grille : une case fait 2 m x 2 m, un étage 3 m. Un plan fait w x d cases ; la case (i, j) va de i*2 à (i+1)*2 en x
et de j*2 à (j+1)*2 en z (repère du plan, avant rotation). Côtés : c = 0 nord (-z), 1 est (+x), 2 sud (+z), 3 ouest (-x).

Un module : {"t": type, "i", "j", "n": étage, "c"?: côté ou direction, "h"?: [début, milieu, fin], "q"?: demi-case}
- demi-case : q = coin gardé (0 nord-ouest, 1 nord-est, 2 sud-est, 3 sud-ouest) ; le mur en biais est sur le côté
  c = 4 (diagonale nord-ouest / sud-est) ou 5 (nord-est / sud-ouest), avec le même q.
- module « case » (sol, plancher, toit, escalier, échelle) : occupe la case (i, j) ;
- module « bord » (murs, pignons) : sur le côté c de la case (i, j).
Toit : c = direction où il MONTE ; h = hauteurs au-dessus de l'égout, du bord bas vers le bord c (milieu de case au centre).
Pignon : h = hauteurs au-dessus du haut du mur, du premier bout du côté au second (x croissant pour c = 0/2,
z croissant pour c = 1/3).

Lancer : python3 outils/generer_plans.py   (le phase C, l'atelier d'architecte, produira ses plans au même format)
"""
import json, math, os

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, "..", "donnees", "construction.json")

MODULES = {
    # ---- sols (rang 0 : en premier à chaque étage)
    "sol_terre": {"nom": "Sol en terre battue", "famille": "sol", "place": "case", "rang": 0,
                  "materiaux": {}, "travail": 4, "talent": ""},
    "plancher": {"nom": "Plancher", "famille": "sol", "place": "case", "rang": 0,
                 "materiaux": {"Item_Res_Planche": 4, "Item_Res_Poutre": 1}, "travail": 8, "talent": "menuiserie"},
    "trappe": {"nom": "Plancher à trappe", "famille": "sol", "place": "case", "rang": 0,
               "materiaux": {"Item_Res_Planche": 3, "Item_Res_Poutre": 1}, "travail": 8, "talent": "menuiserie"},
    # ---- murs (rang 1)
    "mur_clayonnage": {"nom": "Mur de clayonnage", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                       "materiaux": {"Item_Res_Bois": 4, "Item_Res_Fibre": 3}, "travail": 6, "talent": ""},
    "mur_clayonnage_porte": {"nom": "Mur de clayonnage avec porte", "famille": "mur", "place": "bord", "rang": 1,
                             "bloque": True, "ouverture": "porte",
                             "materiaux": {"Item_Res_Bois": 4, "Item_Res_Fibre": 2}, "travail": 6, "talent": ""},
    "mur_bois": {"nom": "Mur de bois", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                 "materiaux": {"Item_Res_Poutre": 2, "Item_Res_Planche": 4}, "travail": 12, "talent": "travail_du_bois"},
    "mur_bois_fenetre": {"nom": "Mur de bois avec fenêtre", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                         "ouverture": "fenetre",
                         "materiaux": {"Item_Res_Poutre": 2, "Item_Res_Planche": 3}, "travail": 14, "talent": "travail_du_bois"},
    "mur_bois_porte": {"nom": "Mur de bois avec porte", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                       "ouverture": "porte",
                       "materiaux": {"Item_Res_Poutre": 2, "Item_Res_Planche": 4}, "travail": 14, "talent": "travail_du_bois"},
    "mur_pierre": {"nom": "Mur de pierre", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                   "materiaux": {"Item_Res_Pierre": 14, "Item_Res_Poutre": 1}, "travail": 18, "talent": "taille_de_pierre"},
    "mur_pierre_fenetre": {"nom": "Mur de pierre avec fenêtre", "famille": "mur", "place": "bord", "rang": 1,
                           "bloque": True, "ouverture": "fenetre",
                           "materiaux": {"Item_Res_Pierre": 12, "Item_Res_Poutre": 1}, "travail": 20, "talent": "taille_de_pierre"},
    "mur_pierre_porte": {"nom": "Mur de pierre avec porte", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                         "ouverture": "porte",
                         "materiaux": {"Item_Res_Pierre": 10, "Item_Res_Poutre": 2}, "travail": 20, "talent": "taille_de_pierre"},
    # ---- nouveaux matériaux (nuit de Noël) : colombage, brique, pierre de taille, rondins
    **{f"mur_{mat}{suf}": {"nom": f"Mur {nom}{' avec ' + o if o else ''}", "famille": "mur", "place": "bord", "rang": 1, "bloque": True,
                           **({"ouverture": ouv} if ouv else {}),
                           "materiaux": mats, "travail": trav + (2 if ouv else 0), "talent": tal}
       for (mat, nom, mats, trav, tal) in [
           ("colombage", "à colombage", {"Item_Res_Poutre": 3, "Item_Res_Pierre": 4, "Item_Res_Fibre": 3}, 14, "travail_du_bois"),
           ("brique", "de briques", {"Item_Res_Brique": 24, "Item_Res_Poutre": 1}, 16, "taille_de_pierre"),
           ("pierre_taille", "de pierre de taille", {"Item_Res_Pierre": 18, "Item_Res_Poutre": 1}, 22, "taille_de_pierre"),
           ("rondins", "de rondins", {"Item_Res_Bois": 10}, 10, ""),
       ]
       for (suf, o, ouv) in [("", "", ""), ("_fenetre", "fenêtre", "fenetre"), ("_porte", "porte", "porte")]},
    "pignon_colombage": {"nom": "Pignon à colombage", "famille": "pignon", "place": "bord", "rang": 4,
                         "materiaux": {"Item_Res_Poutre": 2, "Item_Res_Pierre": 2, "Item_Res_Fibre": 2}, "travail": 8, "talent": "travail_du_bois"},
    "pignon_brique": {"nom": "Pignon de briques", "famille": "pignon", "place": "bord", "rang": 4,
                      "materiaux": {"Item_Res_Brique": 12}, "travail": 8, "talent": "taille_de_pierre"},
    "pignon_pierre": {"nom": "Pignon de pierre", "famille": "pignon", "place": "bord", "rang": 4,
                      "materiaux": {"Item_Res_Pierre": 8}, "travail": 10, "talent": "taille_de_pierre"},
    "pignon_pierre_taille": {"nom": "Pignon de pierre de taille", "famille": "pignon", "place": "bord", "rang": 4,
                             "materiaux": {"Item_Res_Pierre": 10}, "travail": 12, "talent": "taille_de_pierre"},
    "pignon_rondins": {"nom": "Pignon de rondins", "famille": "pignon", "place": "bord", "rang": 4,
                       "materiaux": {"Item_Res_Bois": 5}, "travail": 5, "talent": ""},
    "toit_bardeaux": {"nom": "Toit de bardeaux", "famille": "toit", "place": "case", "rang": 5,
                      "materiaux": {"Item_Res_Poutre": 1, "Item_Res_Planche": 3}, "travail": 9, "talent": "travail_du_bois", "pente_min": 20, "pente": 35},
    "sol_dalles": {"nom": "Dallage de pierre", "famille": "sol", "place": "case", "rang": 0,
                   "materiaux": {"Item_Res_Pierre": 6}, "travail": 8, "talent": "taille_de_pierre"},
    "sol_paves": {"nom": "Sol pavé", "famille": "sol", "place": "case", "rang": 0,
                  "materiaux": {"Item_Res_Pierre": 4}, "travail": 6, "talent": ""},
    # ---- ouvertures larges (29/12, lot 4) : vitrine à croisillons, baie sans porte, comptoir ouvert sur la rue
    **{f"mur_{mat}{suf}": {"nom": f"Mur {nom} {o}", "famille": "mur", "place": "bord", "rang": 1, "bloque": True, "ouverture": ouv,
                           "materiaux": {**mats, **({"Item_Res_Planche": mats.get("Item_Res_Planche", 0) + 3} if ouv != "baie" else {})},
                           "travail": trav + 4, "talent": tal}
       for (mat, nom, mats, trav, tal) in [
           ("clayonnage", "de clayonnage", {"Item_Res_Bois": 4, "Item_Res_Fibre": 2}, 6, ""),
           ("rondins", "de rondins", {"Item_Res_Bois": 8}, 10, ""),
           ("bois", "de bois", {"Item_Res_Poutre": 2, "Item_Res_Planche": 2}, 12, "travail_du_bois"),
           ("colombage", "à colombage", {"Item_Res_Poutre": 3, "Item_Res_Pierre": 2, "Item_Res_Fibre": 2}, 14, "travail_du_bois"),
           ("brique", "de briques", {"Item_Res_Brique": 16, "Item_Res_Poutre": 1}, 16, "taille_de_pierre"),
           ("pierre", "de pierre", {"Item_Res_Pierre": 9, "Item_Res_Poutre": 1}, 18, "taille_de_pierre"),
           ("pierre_taille", "de pierre de taille", {"Item_Res_Pierre": 12, "Item_Res_Poutre": 1}, 22, "taille_de_pierre"),
       ]
       for (suf, o, ouv) in [("_vitrine", "avec vitrine", "vitrine"), ("_baie", "avec grande ouverture", "baie"), ("_comptoir", "avec comptoir sur la rue", "comptoir")]},
    # ---- cloisons de 10 cm : à l'intérieur seulement
    "mur_cloison": {"nom": "Cloison", "famille": "mur", "place": "bord", "rang": 1, "bloque": True, "interieur": True,
                    "materiaux": {"Item_Res_Planche": 3}, "travail": 5, "talent": "menuiserie"},
    "mur_cloison_porte": {"nom": "Cloison avec porte", "famille": "mur", "place": "bord", "rang": 1, "bloque": True, "interieur": True,
                          "ouverture": "porte", "materiaux": {"Item_Res_Planche": 4}, "travail": 6, "talent": "menuiserie"},
    # ---- terrasses, halles, auvents : des poteaux et une poutre, sans mur
    "portique": {"nom": "Poteaux et poutre", "famille": "mur", "place": "bord", "rang": 1, "ouverture": "libre",
                 "materiaux": {"Item_Res_Poutre": 3}, "travail": 6, "talent": ""},
    "portique_garde": {"nom": "Poteaux et garde-corps", "famille": "mur", "place": "bord", "rang": 1, "bloque": True, "ouverture": "garde",
                       "materiaux": {"Item_Res_Poutre": 3, "Item_Res_Planche": 2}, "travail": 8, "talent": ""},
    "garde_corps": {"nom": "Garde-corps", "famille": "mur", "place": "bord", "rang": 1, "bloque": True, "ouverture": "garde",
                    "materiaux": {"Item_Res_Bois": 3, "Item_Res_Planche": 1}, "travail": 4, "talent": ""},
    # ---- accès à l'étage (rang 2 : une fois les murs montés, avant le plancher du dessus)
    "escalier": {"nom": "Escalier", "famille": "acces", "place": "case", "rang": 2,
                 "materiaux": {"Item_Res_Planche": 6, "Item_Res_Poutre": 2}, "travail": 16, "talent": "menuiserie"},
    "echelle": {"nom": "Échelle", "famille": "acces", "place": "case", "rang": 2,
                "materiaux": {"Item_Res_Bois": 3, "Item_Res_Corde": 1}, "travail": 3, "talent": ""},
    # ---- pignons (rang 4) et toits (rang 5) : en dernier
    "pignon_clayonnage": {"nom": "Pignon de clayonnage", "famille": "pignon", "place": "bord", "rang": 4,
                          "materiaux": {"Item_Res_Bois": 2, "Item_Res_Fibre": 2}, "travail": 4, "talent": ""},
    "pignon_bois": {"nom": "Pignon de bois", "famille": "pignon", "place": "bord", "rang": 4,
                    "materiaux": {"Item_Res_Planche": 3, "Item_Res_Poutre": 1}, "travail": 8, "talent": "travail_du_bois"},
    "toit_chaume": {"nom": "Toit de chaume", "famille": "toit", "place": "case", "rang": 5,
                    "materiaux": {"Item_Res_Poutre": 1, "Item_Res_Seigle": 6, "Item_Res_Fibre": 2}, "travail": 6, "talent": "", "pente_min": 40, "pente": 45},
    "toit_tuile": {"nom": "Toit de tuiles", "famille": "toit", "place": "case", "rang": 5,
                   "materiaux": {"Item_Res_Poutre": 1, "Item_Res_Planche": 1, "Item_Res_Tuile": 10}, "travail": 10,
                   "talent": "assemblage_de_charpente", "pente_min": 25, "pente": 32},
}


def rampant(degres):
    """Montée du toit par case de 2 m, pour une pente en degrés."""
    return round(math.tan(math.radians(degres)) * 2.0, 3)


def murs_perimetre(w, d, n, mur, speciaux):
    """Murs sur le pourtour d'un rectangle w x d ; speciaux : {(i, j, c): type}."""
    res = []
    for i in range(w):
        for (j, c) in ((0, 0), (d - 1, 2)):
            res.append({"t": speciaux.get((i, j, c), mur), "i": i, "j": j, "n": n, "c": c})
    for j in range(d):
        for (i, c) in ((0, 3), (w - 1, 1)):
            res.append({"t": speciaux.get((i, j, c), mur), "i": i, "j": j, "n": n, "c": c})
    return res


def toit_deux_pans(w, d, n, toit, pignon, pente):
    """Toit à deux pans, faîtage le long de x (au milieu en z) ; pignons à l'ouest et à l'est."""
    res = []
    hauteurs = []   # profil du toit le long de z, aux bords de cases : 0 à l'égout, monte jusqu'au faîtage
    for k in range(d + 1):
        hauteurs.append(min(k, d - k) * pente)
    for j in range(d):
        a, b = hauteurs[j], hauteurs[j + 1]
        m = (a + b) / 2 if abs(j + 0.5 - d / 2) > 0.01 else max(a, b) + pente / 2   # case du faîtage (d impair)
        for i in range(w):
            est, ouest = (0.3 if i == w - 1 else 0.0), (0.3 if i == 0 else 0.0)              # débords de rive
            if b > a or (b == a and j < d / 2):
                pan = {"t": toit, "i": i, "j": j, "n": n, "c": 2, "h": [a, m, b]}           # monte vers le sud
                rive = [est, ouest]
            else:
                pan = {"t": toit, "i": i, "j": j, "n": n, "c": 0, "h": [b, m, a]}           # monte vers le nord
                rive = [ouest, est]
            if est or ouest:
                pan["b"] = rive
            res.append(pan)
        for (i, c) in ((0, 3), (w - 1, 1)):
            res.append({"t": pignon, "i": i, "j": j, "n": n, "c": c, "h": [a, m, b]})     # z croissant
    return res


def plan_remise():
    w, d = 2, 2
    m = [{"t": "sol_terre", "i": i, "j": j, "n": 0} for i in range(w) for j in range(d)]
    m += murs_perimetre(w, d, 0, "mur_clayonnage", {(0, 1, 2): "mur_clayonnage_porte"})
    m += toit_deux_pans(w, d, 0, "toit_chaume", "pignon_clayonnage", rampant(45))
    return {"nom": "Remise en clayonnage", "description": "Petite remise de 4 x 4 m, sol en terre, toit de chaume. Se bâtit sans compétence.",
            "w": w, "d": d, "etages": 1, "lits": 0, "modules": m}


def plan_cabane():
    w, d = 3, 2
    m = [{"t": "sol_terre", "i": i, "j": j, "n": 0} for i in range(w) for j in range(d)]
    m += murs_perimetre(w, d, 0, "mur_bois", {(1, 1, 2): "mur_bois_porte", (1, 0, 0): "mur_bois_fenetre",
                                              (2, 0, 1): "mur_bois_fenetre"})
    m += toit_deux_pans(w, d, 0, "toit_chaume", "pignon_bois", rampant(45))
    return {"nom": "Cabane en chaume", "description": "Cabane de 6 x 4 m, murs de bois, toit de chaume, deux fenêtres. Deux lits.",
            "w": w, "d": d, "etages": 1, "lits": 2, "modules": m}


def plan_maison():
    w, d = 3, 3
    m = [{"t": "sol_terre", "i": i, "j": j, "n": 0} for i in range(w) for j in range(d) if (i, j) != (0, 1)]
    m.append({"t": "escalier", "i": 0, "j": 1, "n": 0, "c": 0})        # première marche côté (0, 2), on arrive en (0, 0)
    m += murs_perimetre(w, d, 0, "mur_pierre", {(1, 2, 2): "mur_pierre_porte", (2, 1, 1): "mur_pierre_fenetre",
                                                (1, 0, 0): "mur_pierre_fenetre"})
    m += [{"t": "plancher", "i": i, "j": j, "n": 1} for i in range(w) for j in range(d) if (i, j) != (0, 1)]
    m += murs_perimetre(w, d, 1, "mur_bois", {(1, 0, 0): "mur_bois_fenetre", (1, 2, 2): "mur_bois_fenetre",
                                              (2, 1, 1): "mur_bois_fenetre", (0, 1, 3): "mur_bois_fenetre"})
    m += toit_deux_pans(w, d, 1, "toit_tuile", "pignon_bois", rampant(32))
    return {"nom": "Maison à étage", "description": "Maison de 6 x 6 m : rez-de-chaussée de pierre, étage de bois, escalier, toit de tuiles. Quatre lits.",
            "w": w, "d": d, "etages": 2, "lits": 4, "modules": m}


def plan_grenier():
    w, d = 2, 2
    m = [{"t": "sol_terre", "i": i, "j": j, "n": 0} for i in range(w) for j in range(d) if (i, j) != (1, 0)]
    m.append({"t": "echelle", "i": 1, "j": 0, "n": 0, "c": 0})
    m += murs_perimetre(w, d, 0, "mur_bois", {(0, 1, 2): "mur_bois_porte"})
    m += [{"t": "plancher", "i": i, "j": j, "n": 1} for i in range(w) for j in range(d) if (i, j) != (1, 0)]
    m.append({"t": "trappe", "i": 1, "j": 0, "n": 1})
    m += murs_perimetre(w, d, 1, "mur_bois", {(0, 0, 0): "mur_bois_fenetre"})
    m += toit_deux_pans(w, d, 1, "toit_chaume", "pignon_bois", rampant(45))
    return {"nom": "Grenier à échelle", "description": "Bâtiment de 4 x 4 m sur deux niveaux, échelle et trappe, toit de chaume.",
            "w": w, "d": d, "etages": 2, "lits": 1, "modules": m}


# ---- bâtiments de la capitale (posés par le serveur ; « ville » : ne figurent pas dans la liste des joueurs)
def maison_ville(nom, desc, w, d, rdc, haut, toit, pignon, fenetres_rdc, fenetres_haut, sol="sol_dalles", pente=rampant(35)):
    """Maison de ville à deux niveaux : escalier en (0, 1) vers le nord, porte au sud au milieu."""
    m = [{"t": sol, "i": i, "j": j, "n": 0} for i in range(w) for j in range(d) if (i, j) != (0, 1)]
    m.append({"t": "escalier", "i": 0, "j": 1, "n": 0, "c": 0})
    sp = {(w // 2, d - 1, 2): f"mur_{rdc}_porte"}
    sp.update({k: f"mur_{rdc}_fenetre" for k in fenetres_rdc})
    m += murs_perimetre(w, d, 0, f"mur_{rdc}", sp)
    m += [{"t": "plancher", "i": i, "j": j, "n": 1} for i in range(w) for j in range(d) if (i, j) != (0, 1)]
    m += murs_perimetre(w, d, 1, f"mur_{haut}", {k: f"mur_{haut}_fenetre" for k in fenetres_haut})
    m += toit_deux_pans(w, d, 1, toit, pignon, pente)
    return {"nom": nom, "description": desc, "w": w, "d": d, "etages": 2, "lits": 0, "ville": True, "modules": m}


def plain_pied_ville(nom, desc, w, d, mur, toit, pignon, porte, fenetres, sol="sol_dalles", pente=rampant(38)):
    m = [{"t": sol, "i": i, "j": j, "n": 0} for i in range(w) for j in range(d)]
    sp = {porte: f"mur_{mur}_porte"}
    sp.update({k: f"mur_{mur}_fenetre" for k in fenetres})
    m += murs_perimetre(w, d, 0, f"mur_{mur}", sp)
    m += toit_deux_pans(w, d, 0, toit, pignon, pente)
    return {"nom": nom, "description": desc, "w": w, "d": d, "etages": 1, "lits": 0, "ville": True, "modules": m}


def plans_ville():
    return {
        "ville_maison_colombage": maison_ville(
            "Maison à colombage", "Maison de ville : rez-de-chaussée de pierre, étage à colombage, toit de tuiles.", 3, 3,
            "pierre", "colombage", "toit_tuile", "pignon_colombage", [(2, 1, 1)], [(1, 0, 0), (1, 2, 2), (2, 1, 1)]),
        "ville_maison_brique": maison_ville(
            "Maison de briques", "Maison de ville en briques, toit de tuiles.", 3, 3,
            "brique", "brique", "toit_tuile", "pignon_brique", [(0, 2, 2), (2, 2, 2)], [(0, 2, 2), (2, 2, 2), (1, 0, 0)]),
        "ville_maison_bourgeoise": maison_ville(
            "Maison bourgeoise", "Grande maison de pierre de taille, étage à colombage, toit de bardeaux.", 4, 3,
            "pierre_taille", "colombage", "toit_bardeaux", "pignon_colombage", [(0, 2, 2), (3, 2, 2)],
            [(0, 2, 2), (1, 2, 2), (3, 2, 2), (2, 0, 0)], pente=rampant(38)),
        "ville_taverne": maison_ville(
            "Taverne", "La taverne de la capitale : grande salle en pierre, chambres à l'étage.", 4, 3,
            "pierre", "colombage", "toit_tuile", "pignon_colombage", [(0, 2, 2), (3, 2, 2), (3, 1, 1)],
            [(0, 2, 2), (1, 2, 2), (3, 2, 2), (3, 1, 1), (2, 0, 0)], sol="plancher"),
        "ville_chapelle": plain_pied_ville(
            "Chapelle", "Chapelle de pierre de taille.", 4, 2, "pierre_taille", "toit_tuile", "pignon_pierre", (0, 1, 3),
            [(1, 0, 0), (2, 0, 0), (1, 1, 2), (2, 1, 2)], pente=rampant(45)),
        "ville_corps_de_garde": plain_pied_ville(
            "Corps de garde", "Poste des gardes de la ville.", 3, 2, "pierre", "toit_bardeaux", "pignon_pierre", (1, 1, 2),
            [(0, 0, 0), (2, 0, 0)]),
        "ville_echoppe": plain_pied_ville(
            "Échoppe", "Petite boutique de bois.", 2, 2, "bois", "toit_bardeaux", "pignon_bois", (0, 1, 2), [(1, 1, 2)], sol="plancher"),
        "ville_grange": plain_pied_ville(
            "Grange", "Grange de rondins.", 3, 2, "rondins", "toit_chaume", "pignon_rondins", (1, 1, 2), [], sol="sol_terre", pente=rampant(45)),
    }


def main():
    donnees = {
        "_note": "Construction, phase A (21/12). Fichier généré par outils/generer_plans.py : modifier le script, pas ce fichier. "
                 "Grille de 2 m, étage de 3 m. Durées : 'travail' en heures de travail (jeu) par module, multipliées par "
                 "reglages.facteur_duree. Un ouvrier PNJ travaille de 'debut_journee' à 'fin_journee' (heures de jeu), même "
                 "quand son maître n'est pas connecté. 'talent' vide = sans compétence (terre, chaume, clayonnage, échelle).",
        "reglages": {
            "case": 2.0, "etage": 3.0,
            "facteur_duree": 0.7,
            "debut_journee": 6.0, "fin_journee": 18.0,
            "energie_par_seconde": 0.07,
            "portee_travail": 3.0,
            "pente_max": 1.6,
            "rehausse": 0.15,
            "rayon_joueur": 0.3,
            "pente_max_toit": 55,
        },
        "objets": {
            "Item_Res_Tuile": {"nom": "Tuile", "type": "Ressource", "stack": 60, "poids": 1.0},
            "Item_Res_Brique": {"nom": "Brique", "type": "Ressource", "stack": 100, "poids": 1.2},
            "Item_Plan": {"nom": "Plan", "type": "Plan", "stack": 1, "poids": 0.1,
                          "description": "Plan dessiné à la table d'architecte : se pose comme chantier, se donne, se vend."},
        },
        "architecte": {
            "_note": "Table d'architecte publique du village (phase C). Dessiner un plan coûte 'cout' ; sans le talent "
                     "Architecture, seulement des plans simples (un niveau, 6 cases au plus).",
            "x": 218.0, "z": 237.0, "angle": 2.4, "portee": 3.0,
            "cout": {"Item_Res_Toile": 1}, "talent": "architecture",
        },
        "modules": MODULES,
        "plans": {
            "remise": plan_remise(),
            "cabane_chaume": plan_cabane(),
            "grenier_echelle": plan_grenier(),
            "maison_etage": plan_maison(),
            **plans_ville(),
        },
    }
    # bilan des matériaux et du travail de chaque plan (pour l'affichage et la doc)
    for p in donnees["plans"].values():
        mats, travail = {}, 0.0
        for m in p["modules"]:
            d = MODULES[m["t"]]
            travail += d["travail"]
            for o, q in d["materiaux"].items():
                mats[o] = mats.get(o, 0) + q
        p["materiaux"] = dict(sorted(mats.items()))
        p["travail"] = travail
    with open(SORTIE, "w", encoding="utf-8") as f:
        json.dump(donnees, f, ensure_ascii=False, indent=1)
    for k, p in donnees["plans"].items():
        print(f"{k:16s} {len(p['modules']):3d} modules, {p['travail']:.0f} h de travail, {p['materiaux']}")


if __name__ == "__main__":
    main()
