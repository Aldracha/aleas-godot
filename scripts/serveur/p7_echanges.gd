class_name Echanges
extends RefCounted
## PALIER 7 — échange entre deux joueurs : offres, double confirmation, transfert ATOMIQUE (tout ou rien).
## Le cœur (appliquer) est écrit et testé ; le branchement réseau et l'interface restent à faire.

var en_cours := {}      # id d'échange -> {a, b, offre_a, offre_b, ok_a, ok_b, depuis}


func ouvrir(id_a: int, id_b: int, temps: float) -> int:
	var id := hash([id_a, id_b, temps])
	en_cours[id] = {"a": id_a, "b": id_b, "offre_a": {}, "offre_b": {}, "bourse_a": 0, "bourse_b": 0, "ok_a": false, "ok_b": false, "depuis": temps}
	return id


## Toute modification d'une offre annule les deux confirmations (on ne peut pas changer après accord).
func poser(id: int, cote: String, offre: Dictionary, bourse: int) -> void:
	var e: Dictionary = en_cours[id]
	e["offre_" + cote] = offre.duplicate()
	e["bourse_" + cote] = maxi(0, bourse)
	e.ok_a = false
	e.ok_b = false


## Vérifie puis applique l'échange d'un bloc. Renvoie "" si fait, sinon la raison (et RIEN n'a bougé).
static func appliquer(a: Dictionary, b: Dictionary, offre_a: Dictionary, offre_b: Dictionary, bourse_a: int, bourse_b: int) -> String:
	for o in offre_a:
		if int(offre_a[o]) <= 0 or int(a.inventaire.get(o, 0)) < int(offre_a[o]):
			return "%s n'a plus ce qu'il proposait." % a.get("pseudo", "?")
	for o in offre_b:
		if int(offre_b[o]) <= 0 or int(b.inventaire.get(o, 0)) < int(offre_b[o]):
			return "%s n'a plus ce qu'il proposait." % b.get("pseudo", "?")
	if int(a.bourse) < bourse_a or int(b.bourse) < bourse_b or bourse_a < 0 or bourse_b < 0:
		return "Pas assez d'argent."
	# tout est vérifié : on transfère
	for o in offre_a:
		_deplacer(a.inventaire, b.inventaire, o, int(offre_a[o]))
	for o in offre_b:
		_deplacer(b.inventaire, a.inventaire, o, int(offre_b[o]))
	a.bourse = int(a.bourse) - bourse_a + bourse_b
	b.bourse = int(b.bourse) - bourse_b + bourse_a
	return ""


static func _deplacer(de: Dictionary, vers: Dictionary, o: String, n: int) -> void:
	var reste := int(de.get(o, 0)) - n
	if reste <= 0:
		de.erase(o)
	else:
		de[o] = reste
	vers[o] = int(vers.get(o, 0)) + n
