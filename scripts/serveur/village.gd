class_name Village
extends RefCounted
## Le village de départ côté serveur : marchande, intendant et ses commandes, villageois à recruter
## (dialogues, métiers, routine jour/nuit, repas). Toutes les décisions passent par la Simulation.

const ID_PREMIER_VILLAGEOIS := 500

var sim: Simulation
var D: Dictionary               # donnees/village.json
var commandes: Array = []       # [{objet, qte, bronze, reputation}]
var bourse_marchande := 0
var dernier_jour := 0


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.village
	bourse_marchande = int(Donnees.commerce.bourse_marchande_par_jour)
	while commandes.size() < 3:
		_nouvelle_commande()


func creer_villageois() -> void:
	var feu := sim.monde.point("feu_village")
	for i in D.candidats.size():
		var c: Dictionary = D.candidats[i]
		var id: int = ID_PREMIER_VILLAGEOIS + i
		var a: float = TAU * i / D.candidats.size()
		var p := feu + Vector2(cos(a), sin(a)) * 6.0
		sim.joueurs[id] = sim.nouveau_personnage(id, c.nom, c.skin, true, "pnj_%d" % i, p)
		var j: Dictionary = sim.joueurs[id]
		j.pnj = true
		j.niveaux = c.talents.duplicate()
		j.talents = c.talents.keys()      # un villageois est formé à son métier de prédilection
		j.vill = {"index": i, "recrute": false, "maitre": "", "maitre_nom": "", "metier": "", "humeur": float(Donnees.regles.village.humeur_depart),
			"maison": -1, "dernier_repas": 0, "but": Vector2.INF, "but_change": 0.0, "ignores": {}, "cible": -1, "cible_dist": INF, "cible_t": 0.0}
		sim.vie.initialiser(j, float(c.get("age", 30)))


# ================================================================ boucle (appelée chaque seconde)
func chaque_seconde() -> void:
	var j_actuel := Regles.jour(sim.temps, sim.R.duree_jour)
	var h := Regles.heure(sim.temps, sim.R.duree_jour)
	if j_actuel != dernier_jour and h >= 6.0:
		dernier_jour = j_actuel
		_nouveau_jour()


func _nouveau_jour() -> void:
	bourse_marchande = maxi(bourse_marchande, int(Donnees.commerce.bourse_marchande_par_jour))
	# les commandes non livrées tournent une fois par jour
	if commandes.size() > 0:
		commandes.pop_front()
	while commandes.size() < 3:
		_nouvelle_commande()
	sim.agriculture.nouveau_jour(sim.pluie_du_jour)
	for v in villageois():
		var d: Dictionary = v.vill
		if not d.recrute:
			continue
		var maitre := sim.joueur_par_cle(d.maitre)
		if _manger(v):
			d.humeur = minf(100.0, d.humeur + 6.0)
		else:
			d.humeur -= 20.0
			if not maitre.is_empty():
				sim._message(maitre, "%s n'a rien trouvé à manger dans tes réserves ce matin." % v.pseudo, "info")
		if d.humeur <= 0.0:
			_depart(v, "%s est parti, le ventre vide et le cœur lourd." % v.pseudo)
	sim.journal.emit("nouveau jour %d" % dernier_jour)


func _manger(v: Dictionary) -> bool:
	for choix in [["Item_Ali_BaiesGrillees", 1], ["Item_Ali_Pain", 1], ["Item_Ali_Baies", 3]]:
		for s in sim.reserves_de(v.vill.maitre):
			if int(s.contenu.get(choix[0], 0)) >= choix[1]:
				sim.retirer_de(s.contenu, choix[0], choix[1])
				sim.signaler_reserve(s)
				return true
	return false


## Palier 5 : un villageois arrivé au bout de sa vie s'éteint ; un nouveau venu arrive au village à sa place.
func mort_de_vieillesse(v: Dictionary) -> void:
	var d: Dictionary = v.vill
	var ancien_nom: String = v.pseudo
	var maitre := sim.joueur_par_cle(d.maitre)
	sim.corps.tomber(v, "humain", ancien_nom)
	if d.recrute and not maitre.is_empty():
		sim._message(maitre, "%s s'est éteint paisiblement, à %d ans. Le foyer est en deuil." % [ancien_nom, int(sim.vie.age(v))], "voix")
	d.recrute = false
	d.maitre = ""
	d.maitre_nom = ""
	d.metier = ""
	d.maison = -1
	d.humeur = float(Donnees.regles.village.humeur_depart)
	var pris := villageois().map(func(x): return x.pseudo)
	var libres: Array = D.get("nouveaux_venus", []).filter(func(n): return not n in pris)
	v.pseudo = libres[randi() % libres.size()] if not libres.is_empty() else ancien_nom + " le jeune"
	v.inventaire = {}
	v.niveaux = {}
	v.talents = []
	sim.vie.initialiser(v, randf_range(17.0, 30.0))
	var feu := sim.monde.point("feu_village")
	v.pos = sim.monde.position_3d(feu.x + 3.0, feu.y + 3.0)
	for j in sim.joueurs.values():
		j.get("connus", {}).erase(ancien_nom.to_lower())
	sim.journal.emit("%s meurt de vieillesse ; %s arrive au village" % [ancien_nom, v.pseudo])


func _depart(v: Dictionary, texte: String) -> void:
	var d: Dictionary = v.vill
	var maitre := sim.joueur_par_cle(d.maitre)
	sim.modifier_reputation_cle(d.maitre, float(Donnees.regles.reputation.villageois_parti))
	if not maitre.is_empty():
		sim._message(maitre, texte, "voix")
	d.recrute = false
	d.maitre = ""
	d.maitre_nom = ""
	d.metier = ""
	d.maison = -1
	d.humeur = float(Donnees.regles.village.humeur_depart)


func villageois() -> Array:
	var res := []
	for j in sim.joueurs.values():
		if j.get("pnj", false) and j.has("vill"):
			res.append(j)
	return res


func villageois_de(cle: String) -> Array:
	return villageois().filter(func(v): return v.vill.recrute and v.vill.maitre == cle)


## Lits d'une cabane : ceux de la construction, plus les lits (meubles) posés dedans.
func lits_de(cabane: Dictionary) -> int:
	var n := int(Donnees.recettes.cabane.get("lits", 2))
	var portee := float(Donnees.recettes.cabane.get("emprise", 3.0)) + 1.0
	if cabane.get("type", "") == "batiment":     # construction : les lits du plan, plus les lits posés dedans
		n = int(cabane.get("lits", 0))
		portee = Batiments.rayon(cabane)
	for s in sim.structures.values():
		if s.type == "lit" and s.get("proprio", "") == cabane.get("proprio", "") \
				and Vector2(s.x, s.z).distance_to(Vector2(cabane.x, cabane.z)) <= portee:
			n += 1
	return n


func lits_libres(cle: String) -> Array:
	## [id de cabane] avec au moins un lit libre
	var res := []
	for s in sim.structures.values():
		if (s.type == "cabane" or (s.type == "batiment" and int(s.get("lits", 0)) > 0)) and s.get("proprio", "") == cle:
			var occupes := villageois().filter(func(v): return v.vill.maison == int(s.id)).size()
			if occupes < lits_de(s):
				res.append(int(s.id))
	return res


# ================================================================ dialogues
func parler(j: Dictionary, qui: String) -> void:
	match qui:
		"marchande":
			_dialogue(j, D.pnj.marchande.nom, ["Bienvenue à mon étal ! Je paie comptant, et je vends ce qu'il faut pour survivre.",
				"Plus on t'apprécie au village, meilleurs sont mes prix."], [{"texte": "Voir les marchandises", "type": "commerce", "args": []}])
		"intendant":
			var lignes := ["Le village a toujours besoin de bras. Voici ce que nous attendons :"]
			var n_lettres := sim.courrier.retirer_poste_restante(j)
			if n_lettres > 0:
				lignes.push_front("Ah, %s ! Le relais a laissé %d lettre(s) pour toi. Les voici." % [j.pseudo, n_lettres])
			var choix := []
			for i in commandes.size():
				var c: Dictionary = commandes[i]
				var a := int(j.inventaire.get(c.objet, 0))
				lignes.append("· %d %s — %s et un peu d'estime (tu en as %d)" % [c.qte, Donnees.nom_objet(c.objet).to_lower(), Donnees.monnaie(int(c.bronze)), a])
				if a >= int(c.qte):
					choix.append({"texte": "Livrer %d %s" % [c.qte, Donnees.nom_objet(c.objet).to_lower()], "type": "livrer", "args": [i]})
			if choix.is_empty():
				lignes.append("Reviens quand tu auras de quoi livrer.")
			_dialogue(j, D.pnj.intendant.nom, lignes, choix)


func parler_villageois(j: Dictionary, v: Dictionary) -> void:
	var d: Dictionary = v.vill
	var c: Dictionary = D.candidats[d.index]
	var presente: bool = not j.connus.has(v.pseudo.to_lower())
	if presente:
		j.connus[v.pseudo.to_lower()] = true
		sim.reseau.vers(j.id, "s_evenement", [{"t": "identite", "id": v.id, "nom": v.pseudo}])
	var lignes := []
	var choix := []
	if not d.recrute:
		lignes.append(("Je m'appelle %s. " % v.pseudo if presente else "") + c.phrase)
		lignes.append("(%s — préfère le métier de %s)" % [c.trait, D.metiers[c.metier_prefere].nom.to_lower()])
		var rep: float = j.reputation
		var seuil: float = Donnees.regles.village.reputation_recrutement
		if rep < seuil:
			lignes.append("Je ne te connais pas assez pour te suivre. Fais-toi un nom au village d'abord. (réputation %d / %d)" % [int(rep), int(seuil)])
		elif lits_libres(j.cle).is_empty():
			lignes.append("Où dormirais-je ? Construis une cabane avec un lit libre, et on en reparle.")
		else:
			lignes.append("Tu as un toit et une bonne réputation… je veux bien te suivre.")
			choix.append({"texte": "Rejoins mon foyer", "type": "recruter", "args": [v.id]})
	elif d.maitre == j.cle:
		var humeur := "heureux" if d.humeur > 70 else ("satisfait" if d.humeur > 40 else ("inquiet" if d.humeur > 15 else "au bord du départ"))
		lignes.append("Oui ? (%s, %s)" % [humeur, ("métier : " + D.metiers[d.metier].nom.to_lower()) if d.metier != "" else "sans métier"])
		if sim.reserves_de(j.cle).is_empty():
			lignes.append("Il me faudrait une réserve pour y ranger le travail… et y trouver à manger.")
		for m in D.metiers:
			if m != d.metier:
				choix.append({"texte": "Deviens %s" % D.metiers[m].nom.to_lower(), "type": "metier", "args": [v.id, m]})
		choix.append({"texte": "Je n'ai plus besoin de toi", "type": "renvoyer", "args": [v.id]})
	else:
		lignes.append("Je travaille pour %s. Merci de ne pas me distraire." % d.maitre_nom)
	_dialogue(j, v.pseudo, lignes, choix)


func _dialogue(j: Dictionary, qui: String, lignes: Array, choix: Array) -> void:
	sim.reseau.vers(j.id, "s_evenement", [{"t": "dialogue", "qui": qui, "lignes": lignes, "choix": choix}])


# ================================================================ recrutement et métiers
func recruter(j: Dictionary, v: Dictionary) -> String:
	var d: Dictionary = v.vill
	if d.recrute:
		return "Cette personne a déjà un foyer."
	if j.reputation < float(Donnees.regles.village.reputation_recrutement):
		return "Ta réputation est trop faible."
	var lits := lits_libres(j.cle)
	if lits.is_empty():
		return "Il te faut une cabane avec un lit libre."
	d.recrute = true
	d.maitre = j.cle
	d.maitre_nom = j.pseudo
	d.maison = lits[0]
	d.metier = D.candidats[d.index].metier_prefere
	d.dernier_repas = Regles.jour(sim.temps, sim.R.duree_jour)
	sim._message(j, "%s rejoint ton foyer et devient %s." % [v.pseudo, D.metiers[d.metier].nom.to_lower()], "info")
	sim.journal.emit("%s recrute %s" % [j.pseudo, v.pseudo])
	return ""


func changer_metier(j: Dictionary, v: Dictionary, metier: String) -> String:
	if not v.vill.recrute or v.vill.maitre != j.cle:
		return "Cette personne ne travaille pas pour toi."
	if not D.metiers.has(metier):
		return "Métier inconnu."
	v.vill.metier = metier
	sim._message(j, "%s sera désormais %s." % [v.pseudo, D.metiers[metier].nom.to_lower()], "info")
	return ""


func renvoyer(j: Dictionary, v: Dictionary) -> String:
	if not v.vill.recrute or v.vill.maitre != j.cle:
		return "Cette personne ne travaille pas pour toi."
	for o in Inventaire.objets(v.inventaire):
		for s in sim.reserves_de(j.cle):
			sim.transferer(v.inventaire, s.contenu, o, int(v.inventaire[o]))
			sim.signaler_reserve(s)
			break
	v.inventaire = {}
	v.vill.recrute = false
	v.vill.maitre = ""
	v.vill.maison = -1
	v.vill.metier = ""
	sim._message(j, "%s retourne au village." % v.pseudo, "info")
	return ""


# ================================================================ commerce et commandes
func prix_achat(objet: String, rep: float) -> int:
	var a: Dictionary = Donnees.commerce.articles.get(objet, {})
	return maxi(1, ceili(float(a.get("prix", 0)) * (1.25 - clampf(rep, -50, 100) * 0.004)))


## Prix pour ce personnage : réputation, puis Charisme (GDD : négociation avec les PNJ ; ±2 % par point autour de 3).
func prix_achat_pour(j: Dictionary, objet: String, qte: int) -> int:
	return maxi(1, roundi(prix_achat(objet, j.reputation) * qte / Attributs.facteur(j, "charisme_prix", "charisme")))


func prix_vente(objet: String, rep: float) -> int:
	var a: Dictionary = Donnees.commerce.articles.get(objet, {})
	return clampi(floori(float(a.get("prix", 0)) * (0.5 + clampf(rep, -50, 100) * 0.003)), 1, maxi(1, prix_achat(objet, rep) - 1))


func catalogue(j: Dictionary) -> Dictionary:
	var arts := []
	for o in Donnees.commerce.articles:
		var a: Dictionary = Donnees.commerce.articles[o]
		arts.append({"objet": o, "vend": a.get("vend", false), "achete": a.get("achete", false),
			"prix_achat": prix_achat_pour(j, o, 1), "prix_vente": maxi(1, roundi(prix_vente(o, j.reputation) * Attributs.facteur(j, "charisme_prix", "charisme")))})
	return {"t": "commerce", "articles": arts, "bourse_marchande": bourse_marchande}


func acheter(j: Dictionary, objet: String, qte: int) -> String:
	var a: Dictionary = Donnees.commerce.articles.get(objet, {})
	if not a.get("vend", false):
		return "Berthe ne vend pas cela."
	var total := prix_achat_pour(j, objet, qte)
	if j.bourse < total:
		return "Il te faut %s." % Donnees.monnaie(total)
	var lourd := sim.charge.refus_objets(j, {objet: qte})
	if lourd != "":
		return lourd
	j.bourse -= total
	bourse_marchande += total
	sim.donner_a(j.inventaire, objet, qte)
	_commerce_fait(j)
	sim.pratiquer(j, "commercer")
	return ""


## Palier 4 : commercer fait connaître auprès de la guilde marchande (pas plus d'une fois toutes les 2 minutes).
func _commerce_fait(j: Dictionary) -> void:
	if sim.temps - float(j.get("_dernier_commerce", -1e9)) >= float(Donnees.factions.get("commerce_pause_s", 120)):
		j._dernier_commerce = sim.temps
		sim.factions.action(j, "commerce")


## Prix de vente d'objets précis (les objets à qualité valent selon leur qualité et leur usure).
func _valeur_vente(j: Dictionary, objet: String, qte: int) -> int:
	var unitaire := prix_vente(objet, j.reputation)
	if not Inventaire.est_unique(objet):
		return unitaire * qte
	var ex := Inventaire.exemplaires(j.inventaire, objet)
	ex.sort_custom(func(a, b): return Inventaire.rang_qualite(a.q) < Inventaire.rang_qualite(b.q) if a.q != b.q else float(a.d) < float(b.d))
	var total := 0
	for e in ex.slice(0, qte):
		total += maxi(1, roundi((unitaire if not e.has("val") else unitaire * float(e.val) / float(Donnees.commerce.articles[objet].prix)) * Inventaire.facteur_prix(e)))
	return total


func vendre(j: Dictionary, objet: String, qte: int) -> String:
	var a: Dictionary = Donnees.commerce.articles.get(objet, {})
	if not a.get("achete", false):
		return "Berthe n'achète pas cela."
	if int(j.inventaire.get(objet, 0)) < qte:
		return "Tu n'en as pas assez."
	var total := roundi(_valeur_vente(j, objet, qte) * Attributs.facteur(j, "charisme_prix", "charisme"))
	if bourse_marchande < total:
		return "Berthe n'a plus assez d'argent aujourd'hui (il lui reste %s)." % Donnees.monnaie(bourse_marchande)
	bourse_marchande -= total
	j.bourse += total
	sim.retirer_de(j.inventaire, objet, qte)
	_commerce_fait(j)
	sim.pratiquer(j, "commercer")
	return ""


func livrer(j: Dictionary, i: int) -> String:
	if i < 0 or i >= commandes.size():
		return "Cette commande n'existe plus."
	var c: Dictionary = commandes[i]
	if int(j.inventaire.get(c.objet, 0)) < int(c.qte):
		return "Il te manque des %s." % Donnees.nom_objet(c.objet).to_lower()
	sim.retirer_de(j.inventaire, c.objet, int(c.qte))
	j.bourse += int(c.bronze)
	sim.modifier_reputation(j, float(c.reputation))
	sim.factions.action(j, "commande")
	sim.modifier_karma(j, float(Donnees.regles.karma.commande))
	sim._message(j, "Aldebert compte la livraison et te remet %s. « Le village s'en souviendra. »" % Donnees.monnaie(int(c.bronze)), "info")
	commandes.remove_at(i)
	_nouvelle_commande()
	return ""


func _nouvelle_commande() -> void:
	var pool: Array = D.commandes.filter(func(c): return not commandes.any(func(x): return x.objet == c.objet))
	if pool.is_empty():
		pool = D.commandes
	commandes.append(pool[randi() % pool.size()].duplicate())


# ================================================================ cerveau des villageois (20 fois par seconde)
func penser(v: Dictionary) -> Dictionary:
	var d: Dictionary = v.vill
	var res := {"dir": Vector2.ZERO, "course": false}
	var t := sim.temps
	var h := Regles.heure(t, sim.R.duree_jour)
	var ici := Vector2(v.pos.x, v.pos.z)
	var feu := sim.monde.point("feu_village")
	if not d.recrute:
		# flâne autour du feu du village ; s'assoit la nuit
		if h >= 21.0 or h < 6.5:
			return _aller_et_asseoir(v, res, feu + Vector2.from_angle(d.index * 1.1) * 4.5, ici)
		if t > d.but_change or d.but == Vector2.INF:
			d.but = feu + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 14.0)
			d.but_change = t + randf_range(15.0, 40.0)
		return _aller(v, res, d.but, ici, 1.0)
	var maison: Dictionary = sim.structures.get(d.maison, {})
	if maison.is_empty():
		_depart(v, "%s n'a plus de toit et retourne au village." % v.pseudo)
		return res
	var pm := Vector2(maison.x, maison.z)
	if h >= 21.0 or h < 6.0:
		return _aller_et_asseoir(v, res, pm + Vector2.from_angle(float(v.id)) * 1.2, ici)
	if h >= 18.0:
		var f := sim.structure_proche_de(Vector3(pm.x, 0, pm.y), "feu_de_camp", 35.0)
		var lieu := Vector2(f.x, f.z) if not f.is_empty() else feu
		if t > d.get("prochaine_replique", 0.0) and ici.distance_to(lieu) < 6.0:
			d.prochaine_replique = t + randf_range(60, 160)
			res.chat = [["dire", "Bonne journée de travail, non ?"], ["emote", "s'étire près du feu."], ["dire", "Demain, je fais mieux."],
				["emote", "raconte une histoire de Veilleurs à voix basse."]][randi() % 4]
		return _aller_et_asseoir(v, res, lieu + Vector2.from_angle(float(v.id) * 0.7) * 2.6, ici)
	return _travailler(v, res, pm, ici)


func _travailler(v: Dictionary, res: Dictionary, pm: Vector2, ici: Vector2) -> Dictionary:
	var d: Dictionary = v.vill
	var m: Dictionary = D.metiers.get(d.metier, {})
	if m.is_empty():
		return _aller_et_asseoir(v, res, pm, ici)
	if m.has("chantier"):
		return _batir(v, res, pm, ici, m)
	var reserve := sim.reserve_proche_de(d.maitre, Vector3(pm.x, 0, pm.y))
	if m.has("station"):
		# cuisinier : près du feu de la maison, transforme les baies de la réserve en galettes
		var f := sim.structure_proche_de(Vector3(pm.x, 0, pm.y), "feu_de_camp", 35.0)
		if f.is_empty() or reserve.is_empty():
			return _aller_et_asseoir(v, res, pm, ici)
		var lieu := Vector2(f.x, f.z) + Vector2(1.6, 0.8)
		if ici.distance_to(lieu) > 2.0:
			return _aller(v, res, lieu, ici, 1.0)
		if sim.temps > d.get("prochain_plat", 0.0) and int(reserve.contenu.get("Item_Ali_Baies", 0)) >= 4:
			d.prochain_plat = sim.temps + 25.0 / Progression.efficacite(float(v.niveaux.get(m.talent, 0.0)))
			sim.retirer_de(reserve.contenu, "Item_Ali_Baies", 4)
			sim.donner_a(reserve.contenu, "Item_Ali_BaiesGrillees", 1)
			sim.signaler_reserve(reserve)
			Progression.gagner(v.niveaux, [m.talent], m.talent)
			sim.montrer_geste(v, "cuisine")
			v.derniere_action = sim.temps
		return res
	# récolteurs : remplir le sac, puis vider dans la réserve
	if m.get("champs", false):
		return _cultiver(v, res, pm, ici, reserve)
	var charge := 0
	for o in Inventaire.objets(v.inventaire):
		charge += int(v.inventaire[o])
	if charge >= 10 and not reserve.is_empty():
		var pr := Vector2(reserve.x, reserve.z)
		if ici.distance_to(pr) > 2.8:
			return _aller(v, res, pr, ici, 1.0)
		for o in Inventaire.objets(v.inventaire):
			sim.transferer(v.inventaire, reserve.contenu, o, int(v.inventaire[o]))
		v.inventaire = {}
		sim.signaler_reserve(reserve)
		return res
	var proches: Array = sim.vue_ressources_proches(v.pos, m.ressources, 90.0).filter(func(r):
		return d.ignores.get(r[1], -1.0) < sim.temps and Vector2(r[2], r[3]).distance_to(sim.monde.point("village")) > float(Donnees.regles.village.rayon_protege) \
			and sim.prevot.cad.droit_ici(d.maitre, Vector2(r[2], r[3]), "recolter"))
	if proches.is_empty():
		return _aller_et_asseoir(v, res, pm, ici)
	var c: Array = proches[0]
	for r in proches:
		if r[1] == d.cible:
			c = r
			break
	if c[1] != d.cible:
		d.cible = c[1]
		d.cible_dist = c[0]
		d.cible_t = sim.temps
	elif c[0] < d.cible_dist - 1.0 or c[0] < 2.5:
		d.cible_dist = c[0]
		d.cible_t = sim.temps
	elif c[0] >= 2.5 and sim.temps - d.cible_t > 5.0:
		d.ignores[c[1]] = sim.temps + 120.0
		d.cible = -1
		return res
	if c[0] < 2.5:
		# un villageois travaille à son rythme (plus lentement qu'un joueur qui s'acharne)
		if sim.temps >= float(d.get("prochaine_action", 0.0)):
			d.prochaine_action = sim.temps + _cadence(v)
			res.action = ["recolter", c[1]]
		return res
	return _aller(v, res, Vector2(c[2], c[3]), ici, 1.0)


## Ouvriers du bâtiment (construction phase A) : manœuvre, charpentier, maçon. Sur les chantiers de leur maître, le
## jour, ils montent les modules de l'étape en cours qui relèvent de leur métier — même si le maître n'est pas là.
func _batir(v: Dictionary, res: Dictionary, pm: Vector2, ici: Vector2, m: Dictionary) -> Dictionary:
	var d: Dictionary = v.vill
	if not sim.chantiers.ouvrier_au_travail(Regles.heure(sim.temps, sim.R.duree_jour)):
		return _aller_et_asseoir(v, res, pm, ici)
	var t: Array = sim.chantiers.pour_ouvrier(v, m) if sim.temps >= float(d.get("chantier_cherche", 0.0)) or d.get("chantier", []).is_empty() else d.chantier
	if t.is_empty():
		d.chantier = []
		d.chantier_cherche = sim.temps + 10.0
		return _aller_et_asseoir(v, res, pm, ici)
	d.chantier = t
	var s: Dictionary = sim.structures.get(int(t[0].id), {})      # toujours le chantier du monde, jamais une copie
	var k: int = int(t[1])
	if s.is_empty() or s.type != "chantier" or k >= s.modules.size() or Batiments.bati(s.modules[k]):
		d.chantier = []
		return res
	var lieu := Batiments.position_module(s, s.modules[k])
	if ici.distance_to(lieu) > 1.6:
		return _aller(v, res, lieu, ici, 1.0)
	if sim.temps >= float(d.get("prochain_coup", 0.0)):
		d.prochain_coup = sim.temps + 1.0
		sim.montrer_geste(v, Gestes.de_module(str(s.modules[k].t)))
		sim.chantiers.seconde_ouvrier(v, s, k, m)
		v.angle = atan2(lieu.x - ici.x, lieu.y - ici.y)
		v.derniere_action = sim.temps
		if Batiments.bati(s.modules[k]):
			d.chantier = []
	return res


## Cultivateur (palier 2) : sur les champs de son maître, récolte ce qui est mûr (dans la réserve), sème avec
## les graines de la réserve, et arrose ce qui ne l'a pas été aujourd'hui.
func _cultiver(v: Dictionary, res: Dictionary, pm: Vector2, ici: Vector2, reserve: Dictionary) -> Dictionary:
	var d: Dictionary = v.vill
	var A: Agriculture = sim.agriculture
	var champs := sim.structures.values().filter(func(s): return s.type == "champ" and s.get("proprio", "") == d.maitre)
	champs.sort_custom(func(a, b): return ici.distance_to(Vector2(a.x, a.z)) < ici.distance_to(Vector2(b.x, b.z)))
	for s in champs:
		var tache := ""
		var culture := ""
		if A.est_mur(s):
			tache = "recolter" if not reserve.is_empty() else ""
		elif s.culture == "":
			if not reserve.is_empty():
				for c in A.D.cultures:
					if int(reserve.contenu.get(A.D.cultures[c].graine, 0)) >= Agriculture.GRAINES_PAR_SEMIS and A.saison_permet(c):
						tache = "semer"
						culture = c
						break
		elif not s.arrose:
			tache = "arroser"
		if tache == "":
			continue
		var lieu := Vector2(s.x, s.z)
		if ici.distance_to(lieu) > 3.0:
			return _aller(v, res, lieu, ici, 2.0)
		if sim.temps < float(d.get("prochaine_action", 0.0)):
			return res
		d.prochaine_action = sim.temps + _cadence(v)
		sim.montrer_geste(v, {"recolter": "recolte", "semer": "seme", "arroser": "arrose"}.get(tache, "creuse"))
		v.derniere_action = sim.temps
		match tache:
			"recolter":
				A.recolter(v, s, reserve.contenu)
				sim.signaler_reserve(reserve)
			"semer":
				sim.transferer(reserve.contenu, v.inventaire, A.D.cultures[culture].graine, Agriculture.GRAINES_PAR_SEMIS)
				var proprio_reel: String = s.proprio
				s.proprio = v.cle            # le villageois sème pour son maître
				A.semer(v, s, culture)
				s.proprio = proprio_reel
				sim.signaler_reserve(reserve)
			"arroser":
				A.arroser(v, s)
		return res
	return _aller_et_asseoir(v, res, pm, ici)


## Rythme de travail d'un villageois (un ancien travaille un peu plus lentement).
func _cadence(v: Dictionary) -> float:
	var c := float(Donnees.regles.village.cadence_villageois_s)
	return c * float(Donnees.vie.effets_age.ancien.cadence_villageois_x) if sim.vie.est_ancien(v) else c


func _aller(v: Dictionary, res: Dictionary, cible: Vector2, ici: Vector2, tolerance: float) -> Dictionary:
	if ici.distance_to(cible) <= tolerance:
		return res
	var d: Dictionary = v.get("vill", {})
	if not sim.batiments.segment_libre(ici, cible):
		# un bâtiment barre la route : chemin qui le contourne et passe par les portes (refait toutes les 4 s)
		var ch: Dictionary = d.get("chemin", {})
		if ch.is_empty() or Vector2(ch.but).distance_to(cible) > 1.0 or sim.temps > float(ch.t) + 4.0:
			ch = {"but": cible, "pts": sim.batiments.chemin(ici, cible), "t": sim.temps}
			d.chemin = ch
		var pts: Array = ch.pts
		# on coupe au plus court, mais seulement si le point d'après est en vue : sinon on resterait collé au mur
		while pts.size() > 1 and (ici.distance_to(pts[0]) < 0.12 or (ici.distance_to(pts[0]) < 0.6 and sim.batiments.segment_libre(ici, pts[1]))):
			pts.pop_front()
		if not pts.is_empty():
			res.dir = (Vector2(pts[0]) - ici).normalized()
			return res
	elif d.has("chemin"):
		d.erase("chemin")
	var vise := CerveauRobot._etape(ici, cible)
	res.dir = (vise - ici).normalized()
	res.course = ici.distance_to(cible) > 40.0 and v.jauges.endurance > 50.0
	return res


func _aller_et_asseoir(v: Dictionary, res: Dictionary, cible: Vector2, ici: Vector2) -> Dictionary:
	if ici.distance_to(cible) > 1.2:
		v.assis = false
		return _aller(v, res, cible, ici, 1.0)
	if not v.assis:
		v.assis = true
		v.etat = "assis"
	return res


# ================================================================ sauvegarde
func exporter() -> Dictionary:
	var vs := {}
	for v in villageois():
		var d: Dictionary = v.vill.duplicate()
		d.erase("chemin")
		d.erase("chantier")
		for transitoire in ["but", "ignores", "cible", "cible_dist", "cible_t"]:
			d.erase(transitoire)    # état de travail du moment (et INF ne s'écrit pas proprement en JSON)
		vs[str(d.index)] = {"vill": d, "x": v.pos.x, "z": v.pos.z, "inventaire": v.inventaire, "niveaux": v.niveaux, "pseudo": v.pseudo,
			"age_creation": v.get("age_creation", 30.0), "cree_jour": v.get("cree_jour", 0.0), "esperance": v.get("esperance", 70.0)}
	return {"commandes": commandes, "bourse_marchande": bourse_marchande, "dernier_jour": dernier_jour, "villageois": vs}


func importer(data: Dictionary) -> void:
	if data.is_empty():
		return
	commandes = data.get("commandes", commandes)
	bourse_marchande = int(data.get("bourse_marchande", bourse_marchande))
	dernier_jour = int(data.get("dernier_jour", 0))
	for v in villageois():
		var s: Dictionary = data.get("villageois", {}).get(str(v.vill.index), {})
		if s.is_empty():
			continue
		for k in s.vill:
			v.vill[k] = s.vill[k]
		v.vill.maison = int(v.vill.maison)
		v.vill.but = Vector2.INF
		v.vill.ignores = {}
		v.vill.cible = -1
		v.vill.cible_dist = INF
		v.vill.cible_t = 0.0
		v.pos = sim.monde.position_3d(float(s.x), float(s.z))
		v.inventaire = s.inventaire
		v.niveaux = s.niveaux
		v.pseudo = str(s.get("pseudo", v.pseudo))
		for k in ["age_creation", "cree_jour", "esperance"]:
			if s.has(k):
				v[k] = float(s[k])
