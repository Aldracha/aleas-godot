class_name Agriculture
extends RefCounted
## PALIER 2 — squelette (non branché). Champs : semer, arroser, pousser (jours de jeu), récolter.
## Plan : docs/paliers/palier-2.md · Données : donnees/p2_cultures.json

var sim: Simulation
var D: Dictionary
var champs := {}      # id de structure « champ » -> {culture, seme_le, arrosages, stade}


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.lire("res://donnees/p2_cultures.json")


func semer(_j: Dictionary, _champ_id: int, _culture: String) -> String:
	# À FAIRE : graine dans le sac, champ vide et à portée, saison compatible (dès le palier 5).
	return "À implémenter (palier 2)."


func arroser(_j: Dictionary, _champ_id: int) -> String:
	# À FAIRE : seau rempli à la rivière (Monde.eau_proche) ; la pluie (palier 5) arrose aussi.
	return "À implémenter (palier 2)."


## Appelé chaque matin par Village._nouveau_jour : fait avancer les stades (0 semé -> 3 mûr).
func pousser_un_jour() -> void:
	pass


func recolter(_j: Dictionary, _champ_id: int) -> String:
	# À FAIRE : récolte + bonus selon niveau (Progression.efficacite), graines rendues, xp du talent.
	return "À implémenter (palier 2)."


## Fraîcheur des aliments (péremption) : à appliquer aux inventaires et aux réserves chaque jour.
func vieillir_aliments(_inventaire: Dictionary, _en_reserve: bool) -> void:
	pass
