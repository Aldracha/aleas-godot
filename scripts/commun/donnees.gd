extends Node
## Données du jeu chargées une fois pour toutes (autoload « Donnees »).
## Les fichiers donnees/*.json sont faits pour être remplis depuis des tableurs.

var regles: Dictionary
var objets: Dictionary
var types_ressources: Dictionary
var recettes: Dictionary
var monde: Monde


func _init() -> void:
	regles = lire("res://donnees/regles.json")
	objets = lire("res://donnees/objets.json")
	types_ressources = lire("res://donnees/ressources.json")
	recettes = lire("res://donnees/recettes.json")
	for d in [objets, types_ressources, recettes]:
		d.erase("_note")
	monde = Monde.charger("res://monde/vallee")


static func lire(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	assert(texte != "", "fichier introuvable : " + chemin)
	return JSON.parse_string(texte)


func nom_objet(id: String) -> String:
	return objets.get(id, {}).get("nom", id)
