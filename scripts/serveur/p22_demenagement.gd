class_name Demenagement
extends RefCounted
## Changement de carte (29/12 : de « vallee » à « val », sans aucun ancien bâtiment). Une sauvegarde d'une autre carte est
## mise de côté (copie .<carte>.json à côté d'elle), puis on n'en garde que ce qui n'a pas de lieu : les personnages, leur
## sac, leur bourse, leurs talents, le temps qui passe, les lettres. Les terres achetées sont remboursées, les bâtiments
## au prix de leurs matériaux ; ce que contenaient les coffres et les meubles attendent en consigne chez le greffier ;
## les bêtes de ferme et de compagnie suivent leur maître. Doc : docs/carte-val.md


static func preparer(data: Dictionary, chemin: String, monde: Monde) -> Dictionary:
	var avant := str(data.get("carte", "vallee"))
	var copie := "%s.%s.json" % [chemin.trim_suffix(".json"), avant]
	var f := FileAccess.open(copie, FileAccess.WRITE)
	if f:
		f.store_string(FileAccess.get_file_as_string(chemin))
		f.close()
	var joueurs: Dictionary = data.get("joueurs", {})
	var arrivee := monde.point("apparition")
	var k := 0
	for cle in joueurs:
		var ou := arrivee + Vector2.from_angle(k * 2.4) * (0.6 + 0.25 * (k % 6))
		joueurs[cle].x = ou.x
		joueurs[cle].z = ou.y
		joueurs[cle].etage = 0
		k += 1
	var cad: Dictionary = data.get("cadastre", {})
	var consignes: Dictionary = cad.get("consignes", {})
	var cour: Dictionary = data.get("courrier", {})
	var restante: Dictionary = cour.get("poste_restante", {})
	var rendu := {}
	var verser := func(cle: String, n: int) -> void:
		if joueurs.has(cle) and n > 0:
			joueurs[cle].bourse = int(joueurs[cle].get("bourse", 0)) + n
			rendu[cle] = int(rendu.get(cle, 0)) + n
	for id in cad.get("parcelles", {}):
		var p: Dictionary = cad.parcelles[id]
		if p.get("statut", "") == "vendue":
			verser.call(str(p.get("proprio", "")), int(p.get("prix", 0)))
	for s in data.get("structures", []):
		var cle := str(s.get("proprio", ""))
		for e in s.get("courrier", []):
			if not restante.has(cle):
				restante[cle] = []
			restante[cle].append(e)
		verser.call(cle, int(s.get("caisse", 0)))
		if not joueurs.has(cle):
			continue
		if s.get("type", "") in ["batiment", "chantier"] and s.has("modules"):
			verser.call(cle, Cadastre.valeur_plan({"modules": s.modules.filter(func(m): return Donnees.construction.modules.has(m.t))}))
		if not consignes.has(cle):
			consignes[cle] = {}
		_ranger(consignes[cle], s.get("contenu", {}))
		if s.has("ex"):
			_exemplaire(consignes[cle], s.ex)
		for v in s.get("vente", []):
			if v.has("ex"):
				_exemplaire(consignes[cle], v.ex)
			else:
				consignes[cle][v.o] = int(consignes[cle].get(v.o, 0)) + int(v.n)
		if consignes[cle].is_empty():
			consignes.erase(cle)
	cour.poste_restante = restante
	cour.erase("boites")
	var betes := []
	for b in data.get("elevage", []):
		b.enclos = -1
		b.x = arrivee.x
		b.z = arrivee.y
		betes.append(b)
	var village: Dictionary = data.get("village", {})
	village.erase("villageois")
	village.erase("commandes")
	return {"version": data.get("version", 3), "carte": Donnees.edition_carte(), "temps": data.get("temps", 0.0), "prochain_uid": data.get("prochain_uid", 1),
		"joueurs": joueurs, "courrier": cour, "art": data.get("art", {}), "couture": data.get("couture", {}), "calendrier": data.get("calendrier", {}), "meteo": data.get("meteo", {}), "village": village, "elevage": betes,
		"cadastre": {"parcelles": {}, "effaces": [], "caisse": cad.get("caisse", 0), "journal": cad.get("journal", []), "prevot": cad.get("prevot", ["", ""]),
			"consignes": consignes, "saison": cad.get("saison", -1), "obligatoire": cad.get("obligatoire", true)},
		"demenagement": "nouvelle carte « %s » : %d personnages gardés, %d remboursés ; l'ancien monde est dans %s" % [Donnees.edition_carte(), joueurs.size(), rendu.size(), copie.get_file()]}


static func _ranger(vers: Dictionary, contenu: Dictionary) -> void:
	for o in contenu:
		if str(o) == Inventaire.CLE:
			for e in contenu[o]:
				_exemplaire(vers, e)
		elif typeof(contenu[o]) in [TYPE_INT, TYPE_FLOAT] and int(contenu[o]) > 0 and not Inventaire.est_unique(o):
			vers[o] = int(vers.get(o, 0)) + int(contenu[o])


static func _exemplaire(vers: Dictionary, e: Dictionary) -> void:
	if not vers.has(Inventaire.CLE):
		vers[Inventaire.CLE] = []
	vers[Inventaire.CLE].append(e)
	vers[e.o] = int(vers.get(e.o, 0)) + 1
