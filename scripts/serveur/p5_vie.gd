class_name Vie
extends RefCounted
## PALIER 5 — squelette. Âge, mort selon le mode d'implication, héritier ou réincarnation, liens (mariage, enfants).
## Plan : docs/paliers/palier-5.md · Données : donnees/p5_vie.json

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p5_vie.json")


func age(j: Dictionary, annees_ecoulees: float) -> float:
	return float(j.get("age_creation", 25)) + annees_ecoulees


## Que se passe-t-il à la mort ? Renvoie {"type": ..., "choix": [...]} selon le mode.
func a_la_mort(j: Dictionary) -> Dictionary:
	return D.mort.get(j.get("mode", "securise"), D.mort.securise)


func reincarner(_j: Dictionary) -> String:
	return "À implémenter (palier 5)."


func reprendre_heritier(_j: Dictionary) -> String:
	return "À implémenter (palier 5)."


func proposer_mariage(_a: Dictionary, _b: Dictionary) -> String:
	return "À implémenter (palier 5) : consentement des deux joueurs, cérémonie au temple."
