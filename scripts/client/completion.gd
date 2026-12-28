class_name Completion
extends RefCounted
## Autocomplétion du chat (Tab) : commandes /mj et leurs arguments, commandes du chat et émotes.
## completer("/mj met", noms) -> {"texte": "/mj meteo ", "choix": ["meteo"]}
## Plusieurs possibilités : on complète la partie commune, et « choix » les liste (affichées au-dessus du chat).

const CHAT := ["/mj", "/ch", "/c", "/me", "/hrp"]


static func completer(texte: String, noms: Array) -> Dictionary:
	if not texte.begins_with("/"):
		return {"texte": texte, "choix": []}
	var fin_espace := texte.ends_with(" ")
	var mots := Array(texte.split(" ", false))
	if mots.is_empty():
		return {"texte": texte, "choix": []}
	# 1) la commande du chat elle-même
	if mots.size() == 1 and not fin_espace:
		var cmds := CHAT.duplicate()
		for e in Hud.EMOTES:
			cmds.append(str(e[1]))
		return _finir(texte, "", str(mots[0]), cmds)
	if str(mots[0]) != "/mj":
		return {"texte": texte, "choix": []}
	# 2) la commande /mj
	if mots.size() == 1 or (mots.size() == 2 and not fin_espace):
		var pre: String = "" if mots.size() == 1 else str(mots[1])
		return _finir(texte, "/mj ", pre, AdminMJ.COMMANDES.keys())
	var cmd: String = str(mots[1]).to_lower()
	var types: Array = AdminMJ.ARGUMENTS.get(cmd, [])
	var position := mots.size() - 2 - (0 if fin_espace else 1)      # indice de l'argument en cours
	if position < 0 or position >= types.size():
		# un objet peut avoir plusieurs mots : tout ce qui suit le nom
		if types.size() > 0 and str(types[-1]) == "objet" and position >= types.size():
			position = types.size() - 1
		else:
			return {"texte": texte, "choix": []}
	var avant := " ".join(mots.slice(0, 2 + position)) + " "
	var pre2: String = "" if fin_espace and mots.size() - 2 == position else " ".join(mots.slice(2 + position))
	return _finir(texte, avant, pre2, _valeurs(types[position], noms))


static func _valeurs(type: Variant, noms: Array) -> Array:
	if typeof(type) == TYPE_ARRAY:
		return type
	match str(type):
		"nom":
			return ["moi"] + noms
		"talent":
			return Donnees.talents.get("talents", {}).keys()
		"attribut":
			return Donnees.attributs.get("liste", [])
		"faction":
			return Donnees.factions.get("factions", {}).keys()
		"divinite":
			return Donnees.foi.get("divinites", {}).keys()
		"objet":
			var res := []
			for o in Donnees.objets:
				res.append(str(Donnees.objets[o].get("nom", o)).to_lower())
			return res
	return []


## Complète `pre` parmi `valeurs` (sans tenir compte des majuscules) ; `avant` est le texte qui précède.
static func _finir(texte: String, avant: String, pre: String, valeurs: Array) -> Dictionary:
	var p := pre.to_lower()
	var ok := []
	for v in valeurs:
		if str(v).to_lower().begins_with(p):
			ok.append(str(v))
	ok.sort()
	if ok.is_empty():
		return {"texte": texte, "choix": []}
	if ok.size() == 1:
		return {"texte": avant + ok[0] + " ", "choix": ok}
	var commun: String = ok[0]
	for v in ok:
		var k := 0
		while k < mini(commun.length(), v.length()) and commun[k].to_lower() == v[k].to_lower():
			k += 1
		commun = commun.left(k)
	return {"texte": avant + (commun if commun.length() > pre.length() else pre), "choix": ok}
