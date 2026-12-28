#!/usr/bin/env python3
"""Convertit le tableur « Arbre des talents - Compétences ALEAS » (export .xlsx) en donnees/talents.json.

Usage : python3 outils/importer_talents.py chemin/vers/arbre.xlsx

Règles reprises du tableur (onglet « Arbre des talents ») :
  primaire = 3 points, secondaire = 2, tertiaire = 1, Éducation = 2 ;
  « Spécialisation : posséder la compétence précédente » = prérequis ;
  synergie = posséder les 2 compétences citées, puis apprentissage auprès d'un PNJ maître (0 point).
"""
import json
import pathlib
import re
import sys
import unicodedata

import openpyxl

RACINE = pathlib.Path(__file__).resolve().parent.parent
BRANCHES = {"Artisanat": "artisanat", "Environnement": "environnement", "Scientifique": "scientifique",
            "Physique": "physique", "Art": "art"}
# accents manquants dans le tableur
ACCENTS = {"Maraichage": "Maraîchage", "Elevage": "Élevage", "Peche": "Pêche", "Education": "Éducation", "Emaillage": "Émaillage",
           "Equitation": "Équitation", "Orfevrerie": "Orfèvrerie"}
COUTS = {"Primaire": 3, "Secondaire": 2, "Tertiaire": 1, "Synergie": 0}


def slug(t):
    t = re.sub(r"\(.*?\)", "", t)
    t = unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode()
    return re.sub(r"[^a-z0-9]+", "_", t.lower()).strip("_")


def nom_court(t):
    return re.sub(r"\s*\(.*?\)\s*", " ", t).strip()


def main(chemin):
    wb = openpyxl.load_workbook(chemin, data_only=True)
    talents = {}
    index_nom = {}
    for feuille, branche in BRANCHES.items():
        ws = wb[feuille]
        primaire = ""
        for row in ws.iter_rows(values_only=True):
            nom, type_ = (row[1] or "").strip(), (row[2] or "").strip()
            if not nom or nom == "Compétence" or type_ not in COUTS:
                continue
            ident = slug(nom)
            cond = (row[3] or "").replace("\n", " ")
            t = {"nom": ACCENTS.get(nom_court(nom), nom_court(nom)), "nom_complet": ACCENTS.get(nom, nom), "branche": branche, "type": type_.lower(),
                 "cout": COUTS[type_], "definition": (row[4] or "").strip(), "batiment": (row[6] or "").strip(),
                 "outils": (row[7] or "").strip(), "prerequis": [], "synergie_de": []}
            if type_ == "Primaire":
                primaire = ident
            t["groupe"] = primaire if type_ != "Primaire" else ident
            if ident == "education":
                t["cout"] = 2
            talents[ident] = t
            index_nom[slug(nom_court(nom))] = ident
            t["_cond"] = cond
    # prérequis et synergies (les noms cités dans « Conditions d'acquisition »)
    for ident, t in talents.items():
        cond = t.pop("_cond")
        cites = [slug(c.strip()) for c in re.findall(r"-\s*([^-]+)", cond)]
        cites = [index_nom.get(c, c) for c in cites]
        if cond.lower().startswith("synergie"):
            t["synergie_de"] = [c for c in cites if c in talents]
        elif cond.lower().startswith("sp"):
            t["prerequis"] = [c for c in cites if c in talents]
    sortie = RACINE / "donnees" / "talents.json"
    sortie.write_text(json.dumps({"_note": "Généré par outils/importer_talents.py depuis le tableur de l'arbre des talents. Ne pas modifier à la main.",
                                  "talents": talents}, ensure_ascii=False, indent=1), encoding="utf-8")
    par_type = {}
    for t in talents.values():
        par_type[t["type"]] = par_type.get(t["type"], 0) + 1
    print(f"{len(talents)} compétences → {sortie.relative_to(RACINE)} : {par_type}")
    for i, t in talents.items():
        if t["prerequis"] or t["synergie_de"]:
            print("  ", i, "prérequis", t["prerequis"], "synergie de", t["synergie_de"])


if __name__ == "__main__":
    main(sys.argv[1])
