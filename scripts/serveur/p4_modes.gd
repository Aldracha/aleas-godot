class_name ModesJeu
extends RefCounted
## PALIER 4 — squelette. Modes d'implication (Sécurisé / Modéré / Hardcore, GDD §2.3).
## Plan : docs/paliers/palier-4.md · Données : donnees/p4_modes.json

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p4_modes.json")


## Le mode du personnage permet-il ce droit ? (crime, foi, politique, pvp, maladies, meteo_nefaste)
func permet(j: Dictionary, droit: String) -> bool:
	var m: Dictionary = D.modes.get(j.get("mode", "securise"), D.modes.securise)
	var v = m.get(droit, false)
	return v != false


func multiplicateur_progression(j: Dictionary) -> float:
	return float(D.modes.get(j.get("mode", "securise"), D.modes.securise).progression)


func refus_changement(_j: Dictionary, _nouveau: String) -> String:
	# À FAIRE : 1 changement gratuit, puis délai de D.changement.delai_jours_jeu jours de jeu.
	return "À implémenter (palier 4)."
