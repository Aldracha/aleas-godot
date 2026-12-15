class_name Foi
extends RefCounted
## PALIER 4 — squelette. Prière, offrandes, bénédictions temporaires, voies et hérésie (modes Modéré et Hardcore).
## Le contenu (divinités, rites) viendra du lore d'Arche : donnees/p4_foi.json est volontairement vide.

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p4_foi.json")


func prier(_j: Dictionary, _lieu: String) -> String:
	return "À implémenter (palier 4)."


func offrir(_j: Dictionary, _lieu: String, _objet: String) -> String:
	return "À implémenter (palier 4)."


## Bénédictions actives d'un personnage, expirées retirées (appel chaque seconde).
func entretenir(_j: Dictionary, _temps: float) -> void:
	pass
