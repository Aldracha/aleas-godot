class_name Combat
extends RefCounted
## PALIER 6 — squelette. Règles par mode, attaque validée par le serveur, blocage, duel consenti, blessures.
## Plan : docs/paliers/palier-6.md · Données : donnees/p6_combat.json

var D: Dictionary
var derniers_coups := {}     # id attaquant -> temps du dernier coup (temps de recharge vérifié côté serveur)


func _init() -> void:
	D = Donnees.lire("res://donnees/p6_combat.json")


## Peut-on attaquer cette cible ? "" si oui, sinon la raison.
func refus_attaque(a: Dictionary, cible: Dictionary, arme: String, temps: float) -> String:
	var w: Dictionary = D.armes.get(arme, D.armes.poings)
	if a.pos.distance_to(cible.pos) > float(w.portee) + 0.5:
		return "Trop loin."
	if temps - float(derniers_coups.get(a.id, -1e9)) < float(w.recharge):
		return ""     # trop tôt : ignoré sans message (anti-triche)
	if not cible.get("animal", false):
		var ma: String = a.get("mode", "securise")
		var mc: String = cible.get("mode", "securise")
		if ma == "securise" or mc == "securise":
			return "Le mode Errant ne permet pas d'attaquer un autre joueur."
		if ma == "modere" or mc == "modere":
			return "Entre joueurs du mode Initié, seulement en duel accepté."
	return "À implémenter (palier 6)."
