class_name Artisanat
extends RefCounted
## PALIER 2 — squelette (non branché). Maîtres et synergies, qualité des objets, usure et réparation.
## Plan : docs/paliers/palier-2.md · Données : donnees/p2_maitres.json, p2_qualite.json, p2_atelier.json

var sim: Simulation
var maitres: Dictionary
var qualite: Dictionary
var atelier: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	maitres = Donnees.lire("res://donnees/p2_maitres.json")
	qualite = Donnees.lire("res://donnees/p2_qualite.json")
	atelier = Donnees.lire("res://donnees/p2_atelier.json")


## Peut-on commencer l'apprentissage de cette synergie ? "" si oui, sinon la raison.
func refus_apprentissage(j: Dictionary, synergie: String) -> String:
	# À FAIRE : 2 talents possédés, niveau >= maitres.niveau_requis dans chacun, maître qui l'enseigne à portée.
	return "À implémenter (palier 2)."


## Étapes de la quête de maître : apporter -> payer -> épreuve -> synergie acquise.
func avancer_quete(j: Dictionary, maitre: String) -> String:
	# À FAIRE : état de quête stocké dans j.quetes[maitre] = {etape, ...} ; dialogue à choix via Village._dialogue.
	return "À implémenter (palier 2)."


## Tire la qualité d'un objet fabriqué selon le niveau du talent (table p2_qualite.tirage).
func tirer_qualite(niveau: float) -> String:
	var tranches := [9.99, 29.99, 59.99, 89.99, 100.0]
	var t: Array = qualite.tirage[tranches.find(tranches.filter(func(x): return niveau <= x)[0])]
	var r := randf()
	var cumul := 0.0
	for i in t.size():
		cumul += float(t[i])
		if r <= cumul:
			return qualite.niveaux[i]
	return qualite.niveaux[1]


## Usure d'un exemplaire d'outil ; renvoie false s'il casse.
func user(_exemplaire: Dictionary, _quantite := 1) -> bool:
	# À FAIRE : exemplaire = {objet, qualite, usure, usure_max} ; suppression de l'inventaire à 0.
	return true


func reparer(_j: Dictionary, _exemplaire: Dictionary) -> String:
	# À FAIRE : coût = part des ingrédients (qualite.reparation), perte de durabilité max, à l'atelier.
	return "À implémenter (palier 2)."
