extends Node
## Données du jeu chargées une fois pour toutes (autoload « Donnees »).
## Les fichiers donnees/*.json sont faits pour être remplis depuis des tableurs.

var regles: Dictionary
var objets: Dictionary
var types_ressources: Dictionary
var recettes: Dictionary
var talents: Dictionary
var commerce: Dictionary
var village: Dictionary
var monde: Monde


func _init() -> void:
	regles = lire("res://donnees/regles.json")
	objets = lire("res://donnees/objets.json")
	types_ressources = lire("res://donnees/ressources.json")
	recettes = lire("res://donnees/recettes.json")
	talents = lire("res://donnees/talents.json").talents
	commerce = lire("res://donnees/commerce.json")
	village = lire("res://donnees/village.json")
	for d in [objets, types_ressources, recettes, commerce, village]:
		d.erase("_note")
	monde = Monde.charger("res://monde/vallee")


static func lire(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	assert(texte != "", "fichier introuvable : " + chemin)
	return JSON.parse_string(texte)


func nom_objet(id: String) -> String:
	return objets.get(id, {}).get("nom", id)


func nom_talent(id: String) -> String:
	return talents.get(id, {}).get("nom", id)


## Montant en pièces de bronze -> « 2 argent 5 bronze »
func monnaie(bronze: int) -> String:
	var m: Dictionary = regles.monnaie
	var par_or: int = int(m.argent_en_bronze) * int(m.or_en_argent)
	var o := bronze / par_or
	var a := (bronze % par_or) / int(m.argent_en_bronze)
	var b := bronze % int(m.argent_en_bronze)
	var parts := []
	if o > 0:
		parts.append("%d or" % o)
	if a > 0:
		parts.append("%d argent" % a)
	if b > 0 or parts.is_empty():
		parts.append("%d bronze" % b)
	return " ".join(parts)


func titre_seuil(liste: Array, valeur: float) -> String:
	var t: String = liste[0][1]
	for s in liste:
		if valeur >= float(s[0]):
			t = s[1]
	return t
