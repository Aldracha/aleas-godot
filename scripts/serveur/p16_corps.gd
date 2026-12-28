class_name Depouilles
extends RefCounted
## Ce qui reste des morts (lot 1 du 29/12). Une bête abattue se dépèce (E, avec un couteau de préférence) ; un brigand se
## fouille, puis s'enterre à la pelle — sur place, ou mieux, au cimetière, où la ville verse une prime : c'est le métier de
## fossoyeur. Un corps est une structure « corps » : tout le monde le voit, il se traîne comme une charrette, et il finit par
## disparaître. Données : donnees/p16_corps.json. Tests : tests/test_corps.gd

var sim: Simulation


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.depouilles


static func R() -> Dictionary:
	return Donnees.depouilles.reglages


static func est_corps(s: Dictionary) -> bool:
	return s.get("type", "") == "corps"


static func au_cimetiere(p: Vector2) -> bool:
	var C: Dictionary = D().cimetiere
	return p.distance_to(Vector2(float(C.x), float(C.z))) <= float(C.r)


# ================================================================ quelqu'un tombe
## Le corps de v reste là où il est mort. genre : « bete » ou « humain ».
func tomber(v: Dictionary, genre: String, nom: String, contenu := {}, bourse := 0) -> Dictionary:
	var corps := sim.structures.values().filter(func(s): return est_corps(s))
	if corps.size() >= int(R().corps_max):
		corps.sort_custom(func(a, b): return float(a.fin) < float(b.fin))
		sim.retirer_structure(corps[0])
	var h := float(R().bete_h if genre == "bete" else R().humain_h)
	var s := {"id": sim.prochaine_structure, "type": "corps", "genre": genre, "nom": nom, "skin": str(v.skin), "x": float(v.pos.x), "z": float(v.pos.z),
		"y": float(v.pos.y), "angle": float(v.get("angle", 0.0)), "etage": int(v.get("etage", 0)), "proprio": "", "par": "", "fin": sim.temps + h * 3600.0,
		"contenu": contenu, "bourse": bourse, "plein": bourse > 0 or not contenu.is_empty()}
	if v.has("bete"):
		s.espece = str(v.bete.espece)
	sim.prochaine_structure += 1
	sim.structures[int(s.id)] = s
	sim.maj_structure(s)
	return s


func _pres(j: Dictionary, id: int) -> Dictionary:
	var s: Dictionary = sim.structures.get(id, {})
	if not est_corps(s) or int(s.get("etage", 0)) != int(j.get("etage", 0)):
		return {}
	return s if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) <= float(R().portee) + 0.6 else {}


func dialogue(j: Dictionary, s: Dictionary) -> void:
	var id := int(s.id)
	var reste := (float(s.fin) - sim.temps) / 3600.0
	var temps_ := "encore %d h" % ceili(reste) if reste > 1.0 else "bientôt plus rien"
	if s.genre == "bete":
		if s.get("os", false):
			sim._dialogue(j, "Des os", ["Il ne reste rien à prendre. Les corbeaux ont fait leur part."], [])
			return
		var outil := _lame(j)
		sim._dialogue(j, s.nom, ["%s, mort depuis peu (%s)." % [s.nom, temps_], "Avec un couteau, rien ne se perd. Avec une autre lame, on en gâche la moitié."],
			[{"texte": "Dépecer (%s)" % outil if outil != "" else "Dépecer (il te faut une lame)", "type": "corps_depecer", "args": [id]}])
		return
	var choix := []
	if s.get("plein", false):
		choix.append({"texte": "Fouiller", "type": "corps_fouiller", "args": [id]})
	choix.append({"texte": "Enterrer ici (pelle)" if not au_cimetiere(Vector2(float(s.x), float(s.z))) else "Enterrer au cimetière (pelle)", "type": "corps_enterrer", "args": [id]})
	choix.append({"texte": "Traîner le corps", "type": "corps_trainer", "args": [id]})
	sim._dialogue(j, s.nom, ["%s gît là (%s)." % [s.nom, temps_],
		"Le cimetière est au sud-est de la ville, hors des murs : la chapelle donne %s à qui y conduit un mort." % Donnees.monnaie(int(R().prime_cimetiere))], choix)


# ================================================================ dépecer
## La meilleure lame qu'on a : "" si on n'en a pas.
func _lame(j: Dictionary) -> String:
	for type in ["couteau", "faucille", "hache"]:
		var m: Dictionary = j.equipement.get("main", {})
		if not m.is_empty() and Donnees.objets.get(m.o, {}).get("outil", "") == type:
			return Donnees.nom_objet(m.o).to_lower()
		for e in Inventaire.exemplaires(j.inventaire):
			if Donnees.objets.get(e.o, {}).get("outil", "") == type:
				return Donnees.nom_objet(e.o).to_lower()
	return ""


func depecer(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or s.genre != "bete":
		return "Il n'y a rien à dépecer ici."
	if s.get("os", false):
		return "Il ne reste que des os."
	var part := 1.0
	var lame := sim.outil_en_main(j, "couteau")
	if lame.is_empty():
		part = float(R().sans_couteau)
		for type in ["faucille", "hache"]:
			if lame.is_empty():
				lame = sim.outil_en_main(j, type)
	if lame.is_empty():
		return "Il te faut une lame : un couteau, ou à défaut une hache."
	var lourd := sim.charge.refus_objets(j, Donnees.faune.especes.get(str(s.espece), {}).get("butin", {}))
	if lourd != "":
		return lourd
	sim.montrer_geste(j, "mains")
	var niveau := float(j.niveaux.get("chasse", 0.0))
	var gains := {}
	var E: Dictionary = Donnees.faune.especes.get(str(s.espece), {})
	for o in E.get("butin", {}):
		var n := int(E.butin[o])
		if n <= 0:
			continue
		n = maxi(1, ceili(n * part)) if part < 1.0 else n
		if randf() < niveau * float(R().chance_chasse):
			n += 1                      # un bon chasseur ne laisse rien
		sim.donner_a(j.inventaire, o, n)
		gains[o] = n
	sim.user(j, lame)
	sim._gagner(j, "chasse")
	s.os = true
	s.fin = sim.temps + float(R().restes_min) * 60.0
	sim.maj_structure(s)
	sim._message(j, "Tu récupères : %s.%s" % [sim._liste_objets(gains) if not gains.is_empty() else "rien d'utile", " Sans couteau, tu en gâches la moitié." if part < 1.0 else ""], "info")
	return ""


# ================================================================ fouiller
func fouiller(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or s.genre != "humain":
		return "Il n'y a personne à fouiller."
	if int(s.get("tireur", 0)) != 0:
		return "Quelqu'un emporte le corps."
	sim.montrer_geste(j, "mains")
	if int(s.bourse) > 0:
		j.bourse = int(j.bourse) + int(s.bourse)
		sim._message(j, "Dans sa bourse : %s." % Donnees.monnaie(int(s.bourse)), "info")
		s.bourse = 0
	s.plein = not Inventaire.objets(s.contenu).is_empty()
	sim.maj_structure(s)
	if s.plein:
		sim.reseau.vers(j.id, "s_evenement", [{"t": "reserve", "id": s.id, "contenu": s.contenu, "proprio": "", "a_moi": true, "max": 0.0}])
	else:
		sim._message(j, "Il n'a plus rien sur lui.", "info")
	return ""


# ================================================================ enterrer
func trainer(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or s.genre != "humain":
		return "Il n'y a rien à traîner."
	return sim.charge.prendre(j, s)


func enterrer(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or s.genre != "humain":
		return "Il n'y a personne à enterrer."
	if int(s.get("tireur", 0)) != 0 and int(s.tireur) != int(j.id):
		return "Quelqu'un emporte le corps."
	var ici := Vector2(float(s.x), float(s.z))
	var beni := au_cimetiere(ici)
	if not beni:
		if Capitale.dedans(ici):
			return "Pas entre les murs. Le cimetière est au sud-est, hors de la ville."
		if sim.monde.profondeur_eau(ici.x, ici.y) > -0.4:
			return "Le sol est gorgé d'eau : la fosse se remplirait."
		var pa: Dictionary = sim.prevot.cad.en(ici)
		if not pa.is_empty() and pa.proprio != "" and pa.proprio != j.cle:
			return "Cette terre est à quelqu'un."
	var pelle := sim.outil_en_main(j, "pelle")
	if pelle.is_empty():
		return "Il te faut une pelle."
	if int(j.get("tire", 0)) == int(s.id):
		sim.charge.lacher_vehicule(j)
	sim.montrer_geste(j, "creuse")
	sim.user(j, pelle, 2.0)
	var ou := _place_libre() if beni else ici
	var t := {"id": sim.prochaine_structure, "type": "tombe", "x": ou.x, "z": ou.y, "y": sim.monde.hauteur(ou.x, ou.y), "angle": 0.0 if beni else float(s.angle), "etage": 0,
		"proprio": "", "par": j.pseudo, "nom": str(s.nom), "date": _date(), "fin_reelle": sim.unix_now() + float(R().tombe_jours) * 86400.0}
	sim.prochaine_structure += 1
	sim.structures[int(t.id)] = t
	sim.retirer_structure(s)
	sim.maj_structure(t)
	sim.pratiquer(j, "casser")
	sim.modifier_karma(j, float(R().karma_cimetiere if beni else R().karma_enterrer))
	if beni:
		j.bourse = int(j.bourse) + int(R().prime_cimetiere)
		j.reputation = clampf(float(j.reputation) + float(R().reputation_cimetiere), -100.0, 100.0)
		sim._message(j, "%s repose au cimetière. La chapelle te remet %s." % [s.nom, Donnees.monnaie(int(R().prime_cimetiere))], "info")
	else:
		sim._message(j, "Tu refermes la fosse. %s repose ici." % s.nom, "info")
	var tombes := sim.structures.values().filter(func(x): return x.type == "tombe")
	if tombes.size() > int(R().tombes_max):
		tombes.sort_custom(func(a, b): return float(a.fin_reelle) < float(b.fin_reelle))
		sim.retirer_structure(tombes[0])
	return ""


## Prochaine place, rangée par rangée, dans l'enclos du cimetière.
func _place_libre() -> Vector2:
	var C: Dictionary = D().cimetiere
	var prises := sim.structures.values().filter(func(s): return s.type == "tombe").map(func(s): return Vector2(float(s.x), float(s.z)))
	var c := Vector2(float(C.x), float(C.z))
	var n := int(float(C.r) / float(C.rang))
	for i in range(-n, n + 1):
		for k in range(-n, n + 1):
			var p := c + Vector2(k * float(C.rang) * 0.75, i * float(C.rang))
			if p.distance_to(c) < float(C.r) - 1.0 and absf(p.x - c.x) > 0.8 and not prises.any(func(q): return q.distance_to(p) < 1.0):
				return p
	return c


func _date() -> String:
	var c := sim.climat_public()
	return "%s de l'an %d" % [str(Donnees.saisons.saisons.get(str(c.get("saison", "")), {}).get("nom", "une saison")).to_lower(), int(c.get("annee", 1))]


func lire_tombe(j: Dictionary, s: Dictionary) -> void:
	sim._dialogue(j, "Une tombe", ["« %s »" % s.nom, "Enterré par %s, %s." % [s.par, s.get("date", "")]], [])


func chaque_seconde() -> void:
	for s in sim.structures.values():
		if est_corps(s) and sim.temps > float(s.fin) and int(s.get("tireur", 0)) == 0:
			sim.retirer_structure(s)
		elif s.type == "tombe" and sim.unix_now() > float(s.fin_reelle):
			sim.retirer_structure(s)
