class_name Factions
extends RefCounted
## PALIER 4 — réputation par faction (village du Gué, cité mère, ordre des Veilleurs, guilde marchande, hors-la-loi :
## noms provisoires), avec des oppositions (aider les hors-la-loi fâche la cité). La réputation du village est celle du
## palier 1 (j.reputation) : recrutement et prix de Berthe. Données : donnees/p4_factions.json · Plan : docs/paliers/palier-4.md

const VILLAGE := "village_gue"

var sim: Simulation
var D: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.factions


func existe(f: String) -> bool:
	return D.factions.has(f)


func nom(f: String) -> String:
	return Donnees.village.nom if f == VILLAGE else str(D.factions.get(f, {}).get("nom", f))


func reputation(j: Dictionary, f: String) -> float:
	if f == VILLAGE:
		return float(j.get("reputation", 0.0))
	return float(j.get("reputations", {}).get(f, D.factions.get(f, {}).get("depart", 0)))


func _ecrire(j: Dictionary, f: String, v: float) -> void:
	v = clampf(v, -100.0, 100.0)
	if f == VILLAGE:
		j.reputation = v
	else:
		if not j.has("reputations"):
			j.reputations = {}
		j.reputations[f] = snappedf(v, 0.01)


static func titres(f: String) -> Array:
	return Donnees.regles.reputation.titres if f == VILLAGE else Donnees.factions.titres


func titre(j: Dictionary, f: String) -> String:
	return Donnees.titre_seuil(titres(f), reputation(j, f))


## Change la réputation auprès d'une faction (et, si elle monte, les factions opposées baissent).
func modifier(j: Dictionary, f: String, delta: float, avec_oppositions := true) -> void:
	if not existe(f) or delta == 0.0:
		return
	var avant := titre(j, f)
	_ecrire(j, f, reputation(j, f) + delta)
	var apres := titre(j, f)
	if apres != avant and not j.get("pnj", false):
		if f == VILLAGE:
			sim._message(j, "Au village, on te considère désormais comme : %s." % apres.to_lower(), "voix")
		else:
			sim._message(j, "%s : te voilà %s." % [nom(f), apres.to_lower()], "voix")
	if avec_oppositions and delta > 0.0:
		var opp: Dictionary = D.factions[f].get("oppositions", {})
		for autre in opp:
			modifier(j, autre, delta * float(opp[autre]), false)


## Applique une action nommée de p4_factions.json (« vol », « priere »…), éventuellement multipliée.
func action(j: Dictionary, nom_action: String, facteur := 1.0) -> void:
	var a: Dictionary = D.actions.get(nom_action, {})
	for f in a:
		if f != "_note":
			modifier(j, f, float(a[f]) * facteur)


## Toutes les réputations d'un personnage (pour la fiche).
func toutes(j: Dictionary) -> Dictionary:
	var res := {}
	for f in D.factions:
		res[f] = snappedf(reputation(j, f), 0.1)
	return res
