class_name Factions
extends RefCounted
## PALIER 4 — squelette. Réputation par faction (avec oppositions), lettre d'entrée dans la cité et laissez-passer.
## Plan : docs/paliers/palier-4.md · Données : donnees/p4_factions.json

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p4_factions.json")


## Modifie la réputation d'une faction et répercute les oppositions (ex. aider les hors-la-loi fâche la cité).
func modifier(reputations: Dictionary, faction: String, delta: float) -> void:
	reputations[faction] = clampf(float(reputations.get(faction, D.factions[faction].depart)) + delta, -100.0, 100.0)
	for autre in D.factions[faction].oppositions:
		var f: float = D.factions[faction].oppositions[autre]
		if D.factions.has(autre):
			reputations[autre] = clampf(float(reputations.get(autre, D.factions[autre].depart)) + delta * f, -100.0, 100.0)


func refus_lettre(_j: Dictionary, texte: String) -> String:
	var L: Dictionary = D.lettre
	if texte.strip_edges().length() < int(L.longueur_min):
		return "Ta lettre est trop courte (%d caractères au moins)." % int(L.longueur_min)
	# À FAIRE : réputation village, karma, 3 talents niveau 10 ; stockage pour relecture MJ ; réponse par courrier.
	return "À implémenter (palier 4)."
