class_name Artisanat
extends RefCounted
## PALIER 2 — qualité des objets, usure et réparation, postes de travail (y compris ceux du village),
## maîtres et apprentissage des synergies.
## Données : donnees/p2_maitres.json, p2_qualite.json, p2_atelier.json · Plan : docs/paliers/palier-2.md

var sim: Simulation
var D: Dictionary               # p2_maitres.json
var postes_publics: Array = []  # [{type, x, z, maitre}] : établi, billot, métier à tisser du village, en accès libre


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.maitres
	postes_publics = postes_du_village(sim.monde)


## Les postes de travail publics du village, à côté de chaque maître (le client les dessine au même endroit).
static func postes_du_village(monde: Monde) -> Array:
	var res := []
	var centre := monde.point("village")
	for id in Donnees.maitres.maitres:
		var m: Dictionary = Donnees.maitres.maitres[id]
		if not (m.has("pos") and m.has("poste")):
			continue
		var p := Vector2(float(m.pos[0]), float(m.pos[1]))
		var vers := (centre - p).normalized()
		var cote := Vector2(-vers.y, vers.x) * 1.9
		res.append({"type": m.poste, "x": p.x + cote.x, "z": p.y + cote.y, "maitre": id, "angle": atan2(vers.x, vers.y)})
	var A: Dictionary = Donnees.construction.architecte     # construction, phase C : la table d'architecte du village
	res.append({"type": "table_architecte", "x": float(A.x), "z": float(A.z), "maitre": "", "angle": float(A.angle)})
	for p in Donnees.capitale.get("postes", []):           # halle des ateliers (carte « val »)
		res.append({"type": p.type, "x": float(p.x), "z": float(p.z), "maitre": "", "angle": float(p.angle)})
	if Donnees.dessinee:                                  # ceux qu'on a posés sur une carte dessinée
		for s in Donnees.dessinee.batiments():
			if s.type in ["etabli", "billot", "metier_tisser", "table_architecte"]:
				res.append({"type": s.type, "x": s.x, "z": s.z, "maitre": "", "angle": s.angle, "dessine": true})
	return res


# ================================================================ postes de travail
## Un poste de ce type à portée : construit (le sien ou celui d'un autre), un atelier (tous les postes), ou celui du village.
func poste_proche(pos: Vector3, type: String) -> bool:
	var ici := Vector2(pos.x, pos.z)
	var portee: float = float(sim.R.actions.portee_station)
	for s in sim.structures.values():
		if s.type == type or s.type == "atelier":
			if ici.distance_to(Vector2(s.x, s.z)) <= portee + float(Donnees.recettes.get(s.type, {}).get("emprise", 1.0)):
				return true
	for p in postes_publics:
		if p.type == type and ici.distance_to(Vector2(p.x, p.z)) <= portee + 0.5:
			return true
	return false


# ================================================================ qualité
const PALIERS_QUALITE := [10.0, 30.0, 60.0, 90.0]


static func _tirage(niveau: float) -> Array:
	var tranche := 0
	while tranche < PALIERS_QUALITE.size() and niveau >= PALIERS_QUALITE[tranche]:
		tranche += 1
	return Donnees.qualite.tirage[tranche]


## Chances de chaque qualité (0 à 1) à ce niveau : ce que la fiche des talents affiche est la table du serveur.
static func chances_qualite(niveau: float) -> Dictionary:
	var t := _tirage(niveau)
	var res := {}
	for i in t.size():
		res[Donnees.qualite.niveaux[i]] = float(t[i])
	return res


## Tire la qualité d'un objet fabriqué selon le niveau du talent (table p2_qualite.tirage).
func tirer_qualite(niveau: float) -> String:
	var Q: Dictionary = Donnees.qualite
	var t := _tirage(niveau)
	var r := randf()
	var cumul := 0.0
	for i in t.size():
		cumul += float(t[i])
		if r < cumul:
			return Q.niveaux[i]
	return Q.niveaux[1]


# ================================================================ réparation
## Répare un exemplaire (sac ou équipé) au poste où il se fabrique : 40 % des ingrédients, et il perd 10 % de durabilité max.
func reparer(j: Dictionary, uid: int) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty():
		for p in j.equipement:
			if int(j.equipement[p].u) == uid:
				e = j.equipement[p]
	if e.is_empty():
		return "Tu n'as pas cet objet sur toi."
	if e.get("abime", false):
		return _reparer_meuble(j, e)
	if float(e.get("m", 0)) <= 0.0:
		return "Cet objet ne s'use pas."
	if float(e.d) >= float(e.m):
		return "Il est en parfait état."
	if e.has("patron"):
		return sim.couture.repriser(j, e)
	var id_rec := ""
	for r in Donnees.recettes:
		if Donnees.recettes[r].get("produit", {}).has(e.o):
			id_rec = r
	if id_rec == "":
		return "Il faudrait un forgeron pour réparer cela (la cité, plus tard)."
	var rec: Dictionary = Donnees.recettes[id_rec]
	if rec.has("poste") and not poste_proche(j.pos, rec.poste):
		return "Cela se répare à un %s (ou dans un atelier)." % Donnees.atelier.postes[rec.poste].nom.to_lower()
	var Rp: Dictionary = Donnees.qualite.reparation
	var cout := {}
	for o in rec.ingredients:
		cout[o] = maxi(1, ceili(float(rec.ingredients[o]) * float(Rp.cout_part_ingredients)))
	for o in cout:
		if int(j.inventaire.get(o, 0)) < int(cout[o]):
			return "Pour réparer, il te faut : %s." % sim._liste_objets(cout)
	var nouveau_max := roundf(float(e.m) * (1.0 - float(Rp.durabilite_max_perdue)))
	if nouveau_max < 1.0:
		return "Il est trop usé pour être réparé."
	for o in cout:
		sim.retirer_de(j.inventaire, o, int(cout[o]))
	e.m = nouveau_max
	e.d = nouveau_max
	sim._gagner(j, rec.get("xp", ""))
	sim._message(j, "Tu répares %s (%d/%d)." % [Donnees.nom_objet(e.o).to_lower(), int(e.d), int(e.m)], "info")
	return ""


## Un meuble démonté après sa pose est abîmé : on le remet en état au poste de sa recette, pour une part des matériaux.
func _reparer_meuble(j: Dictionary, e: Dictionary) -> String:
	var id_rec := ""
	for r in Donnees.recettes:
		if Donnees.recettes[r].get("produit", {}).has(e.o):
			id_rec = r
	var rec: Dictionary = Donnees.recettes.get(id_rec, {})
	if rec.has("poste") and not poste_proche(j.pos, rec.poste):
		return "Cela se répare à un %s (ou dans un atelier)." % Donnees.atelier.postes[rec.poste].nom.to_lower()
	var cout := {}
	for o in rec.get("ingredients", {}):
		cout[o] = maxi(1, ceili(float(rec.ingredients[o]) * float(Donnees.qualite.reparation.cout_part_ingredients)))
	for o in cout:
		if int(j.inventaire.get(o, 0)) < int(cout[o]):
			return "Pour le remettre en état, il te faut : %s." % sim._liste_objets(cout)
	for o in cout:
		sim.retirer_de(j.inventaire, o, int(cout[o]))
	e.erase("abime")
	sim._gagner(j, rec.get("xp", ""))
	sim._message(j, "Tu remets %s en état." % Donnees.nom_objet(e.o).to_lower(), "info")
	return ""


# ================================================================ maîtres et synergies
func est_maitre(id: String) -> bool:
	return D.maitres.has(id) and D.maitres[id].has("pos")


func position_maitre(id: String) -> Vector2:
	var m: Dictionary = D.maitres[id]
	return Vector2(float(m.pos[0]), float(m.pos[1]))


## Ce qui manque pour commencer l'apprentissage ("" si rien) : les 2 talents, puis le niveau dans chacun.
func refus_apprentissage(j: Dictionary, synergie: String) -> String:
	var t: Dictionary = Donnees.talents.get(synergie, {})
	if t.get("type", "") != "synergie":
		return "Ce n'est pas une synergie."
	if synergie in j.talents:
		return "Tu maîtrises déjà %s." % t.nom.to_lower()
	var deux: Array = t.get("synergie_de", [])
	var manque := deux.filter(func(x): return not x in j.talents)
	if not manque.is_empty():
		return "Pour apprendre %s, il faut d'abord les talents %s." % [t.nom.to_lower(), " et ".join(deux.map(func(x): return Donnees.nom_talent(x).to_lower()))]
	var requis := float(D.niveau_requis)
	var niveaux := deux.map(func(x): return int(float(j.niveaux.get(x, 0.0))))
	if niveaux.any(func(n): return n < requis):
		return "%s demande le niveau %d en %s (tu en es à %s)." % [t.nom, int(requis),
			" et ".join(deux.map(func(x): return Donnees.nom_talent(x).to_lower())), " et ".join(niveaux.map(func(n): return str(n)))]
	return ""


func parler(j: Dictionary, maitre: String) -> String:
	if Vector2(j.pos.x, j.pos.z).distance_to(position_maitre(maitre)) > float(sim.R.actions.portee_veilleur) + 1.0:
		return "C'est trop loin."
	var m: Dictionary = D.maitres[maitre]
	var lignes := []
	var choix := []
	var q: Dictionary = m.quete
	for syn in m.enseigne:
		var nom_syn := Donnees.nom_talent(syn)
		var refus := refus_apprentissage(j, syn)
		if refus != "":
			lignes.append(refus)
			continue
		match str(j.quetes.get(syn, "")):
			"":
				lignes.append("Je veux bien t'enseigner %s. Apporte-moi %s, et mon écot : %s." % [nom_syn.to_lower(), sim._liste_objets(q.apporter), Donnees.monnaie(int(q.ecot_bronze))])
				choix.append({"texte": "Remettre les matériaux et l'écot (%s)" % nom_syn.to_lower(), "type": "apprendre", "args": [maitre, syn]})
			"epreuve":
				var objet := _objet_epreuve(q)
				lignes.append("Montre-moi d'abord ce que valent tes mains : %s de qualité « %s » au moins, fait par toi." % [Donnees.nom_objet(objet).to_lower(), Donnees.nom_qualite(q.epreuve.qualite_min).to_lower()])
				choix.append({"texte": "Présenter mon ouvrage", "type": "apprendre", "args": [maitre, syn]})
	if lignes.is_empty():
		lignes.append("Tu as appris tout ce que je pouvais t'enseigner.")
	lignes.push_front("Je suis %s. J'enseigne : %s." % [m.nom, ", ".join(m.enseigne.map(func(x): return Donnees.nom_talent(x).to_lower()))])
	sim._dialogue(j, m.nom, lignes, choix)
	return ""


func _objet_epreuve(q: Dictionary) -> String:
	var rec: Dictionary = Donnees.recettes.get(q.epreuve.fabriquer, {})
	return rec.get("produit", {}).keys()[0] if not rec.is_empty() else ""


## Étape suivante de la quête de maître : apporter et payer -> épreuve -> synergie apprise.
func apprendre(j: Dictionary, maitre: String, syn: String) -> String:
	if not est_maitre(maitre) or not syn in D.maitres[maitre].enseigne:
		return "Ce maître n'enseigne pas cela."
	if Vector2(j.pos.x, j.pos.z).distance_to(position_maitre(maitre)) > float(sim.R.actions.portee_veilleur) + 1.0:
		return "C'est trop loin."
	var refus := refus_apprentissage(j, syn)
	if refus != "":
		return refus
	var m: Dictionary = D.maitres[maitre]
	var q: Dictionary = m.quete
	match str(j.quetes.get(syn, "")):
		"":
			for o in q.apporter:
				if int(j.inventaire.get(o, 0)) < int(q.apporter[o]):
					return "Il te manque : %s." % sim._liste_objets(q.apporter)
			if j.bourse < int(q.ecot_bronze):
				return "Mon écot est de %s." % Donnees.monnaie(int(q.ecot_bronze))
			for o in q.apporter:
				sim.retirer_de(j.inventaire, o, int(q.apporter[o]))
			j.bourse -= int(q.ecot_bronze)
			j.quetes[syn] = "epreuve"
			var objet := _objet_epreuve(q)
			sim._dialogue(j, m.nom, ["Bien. Maintenant, l'épreuve : fabrique %s de qualité « %s » au moins, et reviens me le montrer." % [
				Donnees.nom_objet(objet).to_lower(), Donnees.nom_qualite(q.epreuve.qualite_min).to_lower()]], [])
		"epreuve":
			var objet := _objet_epreuve(q)
			var min_rang := Inventaire.rang_qualite(q.epreuve.qualite_min)
			var ouvrage := Inventaire.exemplaires(j.inventaire, objet).filter(func(e): return Inventaire.rang_qualite(e.q) >= min_rang and e.get("f", "") == j.cle)
			if ouvrage.is_empty():
				return "Il me faut %s de qualité « %s » au moins, fait de tes mains (dans ton sac)." % [Donnees.nom_objet(objet).to_lower(), Donnees.nom_qualite(q.epreuve.qualite_min).to_lower()]
			j.quetes[syn] = "faite"
			j.talents.append(syn)
			sim.modifier_karma(j, 1.0)
			sim.factions.action(j, "synergie")
			sim._dialogue(j, m.nom, ["%s… Oui. Tu as la main. Je t'enseigne ce que je sais de %s." % [Inventaire.decrire(ouvrage[0]), Donnees.nom_talent(syn).to_lower()],
				"(Synergie acquise : %s.)" % Donnees.nom_talent(syn)], [])
			sim.journal.emit("%s apprend la synergie %s auprès de %s" % [j.pseudo, syn, m.nom])
		_:
			return "Tu maîtrises déjà cela."
	return ""
