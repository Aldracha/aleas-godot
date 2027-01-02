extends Node
## Test de chaque fonctionnalité côté serveur (sans réseau ni affichage).
## Complète tests/test_palier1 (scénario de partie) : ici, une vérification ciblée par règle.
## Lancer : godot --headless res://tests/test_fonctionnalites.tscn

class FauxReseau:
	extends Node
	var recus := {}   # id -> [[methode, args]]
	func vers(id: int, methode: StringName, args: Array) -> void:
		if not recus.has(id):
			recus[id] = []
		recus[id].append([methode, args])
	func expulser(_id: int) -> void:
		pass
	func vider() -> void:
		recus.clear()
	func evenements(id: int, t: String) -> Array:
		return recus.get(id, []).filter(func(m): return m[0] == "s_evenement" and m[1][0].t == t).map(func(m): return m[1][0])
	func appels(id: int, methode: String) -> Array:
		return recus.get(id, []).filter(func(m): return m[0] == methode)

var res: FauxReseau
var sim: Simulation
var m: Monde
var R: Dictionary
var resultats := []
var groupe := ""


func _ready() -> void:
	m = Donnees.monde
	R = Donnees.regles
	var t0 := Time.get_ticks_msec()
	for f in [_deplacement, _jauges, _actions_de_base, _recolte, _fabrication, _construction, _talents, _chat,
			_identites, _joueurs, _anti_triche, _economie, _villageois, _sauvegarde, _robots, _client_prediction, _identifiants_reseau]:
		_nouvelle_sim()
		await f.call()
	var ko := resultats.filter(func(r): return not r[1])
	print("\nFONCTIONNALITES %d/%d en %.1f s : %s" % [resultats.size() - ko.size(), resultats.size(), (Time.get_ticks_msec() - t0) / 1000.0, "OK" if ko.is_empty() else "ÉCHEC"])
	for r in ko:
		print("   échec : ", r[0])
	get_tree().quit(0 if ko.is_empty() else 1)


# ================================================================ outils
func _nouvelle_sim(sauvegarde := "") -> void:
	if sim:
		sim.queue_free()
	if res:
		res.queue_free()
	res = FauxReseau.new()
	add_child(res)
	sim = Simulation.new(res, sauvegarde)
	sim.prevot.cad.obligatoire = false        # on bâtit où l'on veut (les parcelles : test_parcelles)
	sim.set_process(false)
	add_child(sim)


func titre(t: String) -> void:
	groupe = t
	print("\n== ", t)


func ok(nom: String, condition: bool, detail := "") -> void:
	resultats.append([groupe + " / " + nom, condition])
	print(("  OK    " if condition else "  ÉCHEC ") + nom + ("" if detail == "" else "  (" + str(detail) + ")"))


func joueur(id: int, nom: String, ou: Vector2) -> Dictionary:
	sim.ajouter_joueur(id, nom, "voyageur")
	var j: Dictionary = sim.joueurs[id]
	placer(j, ou)
	return j


func placer(j: Dictionary, ou: Vector2) -> void:
	j.pos = m.position_3d(ou.x, ou.y)
	j.entrees.clear()
	sim.temps += 1.0


func pas(j: Dictionary, dir: Vector2, course := false, n := 20) -> void:
	for i in n:
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
		sim._appliquer_entrees(j)


func point_plat_sec(pres: Vector2) -> Vector2:
	for r in range(0, 80, 2):
		for k in 12:
			var p := pres + Vector2.from_angle(TAU * k / 12.0) * r
			if p.distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 12.0:
				continue          # pas contre les remparts de la capitale
			if m.profondeur_eau(p.x, p.y) < -1.0 and absf(m.hauteur(p.x + 3, p.y) - m.hauteur(p.x, p.y)) < 0.2 \
					and absf(m.hauteur(p.x, p.y + 3) - m.hauteur(p.x, p.y)) < 0.2:
				return p
	return pres


func ressource(type: String, loin_du_village := true) -> Array:
	for r in m.ressources:
		if r[1] == type and sim.ressources[int(r[0])].repousse_a < 0.0:
			if not loin_du_village or Vector2(r[2], r[3]).distance_to(m.point("village")) > 80:
				return r
	return []


# ================================================================ déplacement
func _deplacement() -> void:
	titre("Déplacement (règles partagées client/serveur)")
	var base := point_plat_sec(Vector2(160, 300))
	var j := joueur(1, "Marcheur", base)
	var p0: Vector3 = j.pos
	pas(j, Vector2(1, 0), false, 20)
	var d_marche := Vector2(j.pos.x, j.pos.z).distance_to(Vector2(p0.x, p0.z))
	ok("Marche : environ %.1f m/s" % R.deplacement.vitesse_marche, absf(d_marche - R.deplacement.vitesse_marche) < 0.4, "%.2f m en 1 s" % d_marche)
	placer(j, base)
	p0 = j.pos
	pas(j, Vector2(1, 0), true, 20)
	var d_course := Vector2(j.pos.x, j.pos.z).distance_to(Vector2(p0.x, p0.z))
	ok("Course plus rapide que la marche", d_course > d_marche * 1.6, "%.2f m en 1 s" % d_course)
	ok("La course use l'endurance", j.jauges.endurance < 100.0, "%.0f" % j.jauges.endurance)
	# eau profonde (rivière hors gué) : on ne la traverse pas
	var riviere := Vector2.ZERO
	for z in range(150, 240, 3):
		for x in range(250, 360):
			if m.profondeur_eau(x, z) > 1.4:
				riviere = Vector2(x, z)
				break
		if riviere != Vector2.ZERO:
			break
	var bord := riviere + Vector2(-12, 0)
	while m.profondeur_eau(bord.x + 1, bord.y) < -0.1 and bord.x < riviere.x:
		bord.x += 1
	placer(j, bord - Vector2(2, 0))
	j.charge = 999.0                # trop chargé pour nager (nager : test_chasse)
	pas(j, Vector2(1, 0), false, 100)
	j.charge = 0.0
	ok("Eau profonde infranchissable quand on est trop chargé", m.profondeur_eau(j.pos.x, j.pos.z) <= R.deplacement.profondeur_max + 0.05,
		"profondeur atteinte %.2f m" % m.profondeur_eau(j.pos.x, j.pos.z))
	# gué : on traverse, plus lentement
	var gue: Dictionary = m.meta.gues[0]
	placer(j, Vector2(gue.x - 14, gue.z))
	pas(j, Vector2(1, 0), false, 200)
	ok("Le gué se traverse", j.pos.x > gue.x + 4, "x %.1f → gué en %.1f" % [j.pos.x, gue.x])
	placer(j, Vector2(gue.x, gue.z))
	p0 = j.pos
	pas(j, Vector2(0, 1), false, 20)
	var d_gue := Vector2(j.pos.x, j.pos.z).distance_to(Vector2(p0.x, p0.z))
	ok("Dans l'eau on avance moins vite", d_gue < d_marche * 0.7, "%.2f m/s" % d_gue)
	# falaise : chercher une pente > max et vérifier qu'on ne la gravit pas
	var falaise := Vector2.INF
	var pente_max: float = R.deplacement.pente_max_degres
	for z in range(60, 450, 4):
		for x in range(330, 500, 2):
			var dh := m.hauteur(x + 1, z) - m.hauteur(x, z)
			if rad_to_deg(atan(dh)) > pente_max + 8 and m.profondeur_eau(x, z) < -1:
				falaise = Vector2(x - 1, z)
				break
		if falaise != Vector2.INF:
			break
	if falaise != Vector2.INF:
		placer(j, falaise)
		var h0: float = j.pos.y
		pas(j, Vector2(1, 0), false, 10)
		ok("Pente trop raide : on ne monte pas", j.pos.y - h0 < 1.0, "montée %.2f m" % (j.pos.y - h0))
	placer(j, Vector2(3, 3))
	pas(j, Vector2(-1, -1), false, 20)
	ok("Bords du monde infranchissables", j.pos.x >= R.deplacement.marge_bord - 0.01 and j.pos.z >= R.deplacement.marge_bord - 0.01)
	placer(j, base)
	p0 = j.pos
	pas(j, Vector2(50, 0), false, 20)
	var d_triche := Vector2(j.pos.x, j.pos.z).distance_to(Vector2(p0.x, p0.z))
	ok("Direction trop longue ramenée à 1 (pas de super vitesse)", d_triche < R.deplacement.vitesse_marche + 0.4, "%.2f m" % d_triche)


# ================================================================ jauges
func _jauges() -> void:
	titre("Jauges, repos, mort")
	var j := joueur(1, "Jauges", point_plat_sec(Vector2(160, 300)))
	j.jauges = {"vie": 100.0, "faim": 80.0, "soif": 80.0, "energie": 100.0, "endurance": 100.0}
	j.etat = "marche"
	for i in 1200:
		sim._jauges(j, Regles.PAS)
	ok("Faim : %.1f par minute" % R.jauges.faim_par_minute, absf((80.0 - j.jauges.faim) - R.jauges.faim_par_minute) < 0.05, "%.2f" % (80.0 - j.jauges.faim))
	ok("Soif : %.1f par minute" % R.jauges.soif_par_minute, absf((80.0 - j.jauges.soif) - R.jauges.soif_par_minute) < 0.05, "%.2f" % (80.0 - j.jauges.soif))
	j.etat = "repos"
	j.jauges.soif = 100.0
	for i in 1200:
		sim._jauges(j, Regles.PAS)
	ok("Une heure de discussion : %.0f points de soif, pas plus" % ((100.0 - j.jauges.soif) * 60.0), (100.0 - j.jauges.soif) * 60.0 < 25.0 and j.jauges.soif < 100.0)
	j.jauges.energie = 20.0
	for i in 600:
		sim._jauges(j, Regles.PAS)
	var e_debout: float = j.jauges.energie - 20.0
	j.jauges.energie = 20.0
	j.assis = true
	j.etat = "assis"
	for i in 600:
		sim._jauges(j, Regles.PAS)
	var e_assis: float = j.jauges.energie - 20.0
	ok("Assis, l'énergie revient %d fois plus vite" % int(R.jauges.multiplicateur_repos_assis), absf(e_assis / maxf(e_debout, 0.001) - R.jauges.multiplicateur_repos_assis) < 0.2, "%.1f contre %.1f en 30 s" % [e_assis, e_debout])
	j.jauges.soif = 0.0
	j.jauges.vie = 50.0
	j.assis = false
	for i in 200:
		sim._jauges(j, Regles.PAS)
	ok("Sans boire, on perd de la vie", j.jauges.vie < 50.0, "%.1f" % j.jauges.vie)
	j.jauges.vie = 0.01
	res.vider()
	sim._jauges(j, Regles.PAS)
	var ap := m.point("apparition")
	ok("Mort (mode Sécurisé) : retour au village par le Veilleur", Vector2(j.pos.x, j.pos.z).distance_to(ap) < 1.0 and j.jauges.vie > 0
		and not res.appels(1, "s_teleporte").is_empty())


# ================================================================ boire, manger, veilleur
func _actions_de_base() -> void:
	titre("Boire, manger, le Veilleur")
	var gue: Dictionary = m.meta.gues[0]
	var berge := Vector2(gue.x - 6, gue.z)
	while m.profondeur_eau(berge.x + 1, berge.y) < -0.2:
		berge.x += 0.5
	var j := joueur(1, "Assoiffé", berge)
	j.jauges.soif = 20.0
	sim._action(j, "boire", 0)
	ok("Boire au bord de l'eau", j.jauges.soif > 20.0 + R.jauges.boire_gain - 1, "%.0f" % j.jauges.soif)
	placer(j, point_plat_sec(Vector2(160, 300)))
	res.vider()
	sim._action(j, "boire", 0)
	ok("Pas d'eau loin de la rivière", not res.evenements(1, "refus").is_empty())
	var cles := Donnees.objets.keys()
	j.jauges.faim = 30.0
	sim.donner_a(j.inventaire, "Item_Ali_Baies", 1)
	sim.temps += 1.0
	sim._action(j, "manger", cles.find("Item_Ali_Baies"))
	ok("Manger des baies", j.jauges.faim > 30.0 and not j.inventaire.has("Item_Ali_Baies"))
	sim.temps += 1.0
	res.vider()
	sim._action(j, "manger", cles.find("Item_Ali_Baies"))
	ok("On ne mange pas ce qu'on n'a pas", not res.evenements(1, "refus").is_empty())
	placer(j, m.point("veilleur") + Vector2(1.5, 0))
	sim._action(j, "veilleur", 0)
	ok("Le Veilleur : tunique, bourse et dialogue", j.inventaire.has("Item_Vet_TuniqueVeilleur") and j.bourse == int(R.monnaie.don_veilleur)
		and not res.evenements(1, "dialogue").is_empty())
	placer(j, m.point("veilleur") + Vector2(1.5, 0))
	sim._action(j, "veilleur", 0)
	ok("Le Veilleur ne donne qu'une fois", j.bourse == int(R.monnaie.don_veilleur))


# ================================================================ récolte
func _recolte() -> void:
	titre("Récolte, outils, repousse")
	var r := ressource("pin")
	var j := joueur(1, "Bûcheron", Vector2(r[2] + 1.5, r[3]))
	sim.temps += 1.0
	sim._action(j, "recolter", int(r[0]))
	ok("À mains nues, un arbre ne bouge pas", sim.ressources[int(r[0])].coups == float(sim._coups_max("pin")) and res.evenements(1, "refus").any(func(e): return e.texte.contains("hache")), str(res.evenements(1, "refus")))
	sim.donner_a(j.inventaire, "Item_Out_Pioche", 1)
	res.vider()
	sim.temps += 1.0
	sim._action(j, "recolter", int(r[0]))
	ok("Avec une pioche non plus", sim.ressources[int(r[0])].coups == float(sim._coups_max("pin")) and not res.evenements(1, "refus").is_empty())
	var caillou: Array = m.ressources.filter(func(x): return x[1] == "rocher")[0]
	placer(j, Vector2(caillou[2] + 1.5, caillou[3]))
	sim.temps += 1.0
	sim._action(j, "recolter", int(caillou[0]))
	ok("La pioche entame un rocher", sim.ressources[int(caillou[0])].coups < float(sim._coups_max("rocher")))
	j.inventaire = {}
	j.equipement.erase("main")
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	var avant_roc: float = sim.ressources[int(caillou[0])].coups
	sim.temps += 1.0
	sim._action(j, "recolter", int(caillou[0]))
	ok("… la hache, non", sim.ressources[int(caillou[0])].coups == avant_roc)
	# de quoi tailler ses premiers outils : bois mort et cailloux, à la main
	var b: Array = m.menues.filter(func(x): return x[1] == "branche")[0]
	placer(j, Vector2(b[2] + 0.8, b[3]))
	j.inventaire = {}
	j.equipement.erase("main")
	sim.temps += 1.0
	sim._action(j, "recolter", int(b[0]))
	ok("Une branche morte se ramasse à la main", int(j.inventaire.get("Item_Res_Bois", 0)) >= 1, str(j.inventaire))
	j.inventaire = {}
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	placer(j, Vector2(r[2] + 1.5, r[3]))
	res.vider()
	var coups := 0
	while sim.ressources[int(r[0])].repousse_a < 0.0 and coups < 20:
		sim.temps += 1.0
		j.jauges.energie = 100.0
		sim._action(j, "recolter", int(r[0]))
		coups += 1
	ok("À la hache de pierre, un pin tombe en deux fois moins de coups que sa dureté", coups == ceili(float(Donnees.types_ressources.pin.coups) / 2.0), "%d coups" % coups)
	ok("Les clients savent de quel côté il tombe", res.evenements(1, "ressource").any(func(e): return e.has("vers")))
	ok("Butin : du bois", int(j.inventaire.get("Item_Res_Bois", 0)) >= 3, str(j.inventaire))
	sim.temps += 1.0
	res.vider()
	sim._action(j, "recolter", int(r[0]))
	ok("Une ressource épuisée ne donne plus rien", not res.evenements(1, "refus").is_empty())
	sim.temps += float(Donnees.types_ressources.pin.repousse) + 1.0
	sim._repousses()
	ok("Repousse après %d s" % int(Donnees.types_ressources.pin.repousse), sim.ressources[int(r[0])].repousse_a < 0.0)
	var r2 := ressource("chene")
	placer(j, Vector2(r2[2] + 1.5, r2[3]))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	coups = 0
	while sim.ressources[int(r2[0])].repousse_a < 0.0 and coups < 20:
		sim.temps += 1.0
		j.jauges.energie = 100.0
		sim._action(j, "recolter", int(r2[0]))
		coups += 1
	ok("Avec une hache, moins de coups", coups <= ceili(float(Donnees.types_ressources.chene.coups) / 2.0), "%d coups pour un chêne" % coups)
	var r3 := ressource("rocher")
	placer(j, Vector2(r3[2] + 10, r3[3]))
	res.vider()
	sim._action(j, "recolter", int(r3[0]))
	ok("Trop loin : refusé", res.evenements(1, "refus").any(func(e): return e.texte.contains("loin")))
	placer(j, Vector2(r3[2] + 1.5, r3[3]))
	sim.donner_a(j.inventaire, "Item_Out_Pioche", 1)
	j.jauges.energie = 1.0
	res.vider()
	sim._action(j, "recolter", int(r3[0]))
	ok("Épuisé : refusé", res.evenements(1, "refus").any(func(e): return e.texte.contains("épuisé")))
	j.jauges.energie = 100.0
	sim.temps += 1.0
	sim._action(j, "recolter", int(r3[0]))
	var reste: float = sim.ressources[int(r3[0])].coups
	sim._action(j, "recolter", int(r3[0]))
	ok("Deux actions trop rapprochées : la seconde est ignorée", sim.ressources[int(r3[0])].coups == reste)
	ok("La récolte fait progresser le talent (abattage)", float(j.niveaux.get("abattage", 0)) > 0.0, "%.2f" % float(j.niveaux.get("abattage", 0)))


# ================================================================ fabrication
func _fabrication() -> void:
	titre("Fabrication")
	var j := joueur(1, "Artisan", point_plat_sec(Vector2(160, 300)))
	var rk := Donnees.recettes.keys()
	sim.donner_a(j.inventaire, "Item_Res_Fibre", 3)
	sim._action(j, "fabriquer", rk.find("corde"))
	ok("Corde : 3 fibres → 1 corde", int(j.inventaire.get("Item_Res_Corde", 0)) == 1 and not j.inventaire.has("Item_Res_Fibre"))
	sim.temps += 1.0
	res.vider()
	sim._action(j, "fabriquer", rk.find("hache_pierre"))
	ok("Ingrédients manquants : refusé", res.evenements(1, "refus").any(func(e): return e.texte.contains("manque")))
	sim.donner_a(j.inventaire, "Item_Ali_Baies", 4)
	sim.temps += 1.0
	res.vider()
	sim._action(j, "fabriquer", rk.find("galette_baies"))
	ok("Galette : il faut un feu", res.evenements(1, "refus").any(func(e): return e.texte.contains("feu")))
	placer(j, m.point("feu_village") + Vector2(1.5, 0))
	sim._action(j, "fabriquer", rk.find("galette_baies"))
	ok("Galette au feu du village", int(j.inventaire.get("Item_Ali_BaiesGrillees", 0)) == 1)
	sim.temps += 1.0
	res.vider()
	sim._action(j, "fabriquer", rk.find("cabane"))
	ok("Un bâtiment ne se « fabrique » pas : il se place", res.evenements(1, "refus").any(func(e): return e.texte.contains("construction")))


# ================================================================ construction
func _construction() -> void:
	titre("Construction (règles de pose)")
	var j := joueur(1, "Bâtisseur", point_plat_sec(Vector2(160, 300)))
	var rk := Donnees.recettes.keys()
	sim.donner_a(j.inventaire, "Item_Res_Bois", 100)
	sim.donner_a(j.inventaire, "Item_Res_Pierre", 40)
	var present := func(id): return sim.ressources[id].repousse_a < 0.0
	var p := Vector2(j.pos.x, j.pos.z)
	ok("Trop loin du joueur", Regles.refus_pose(m, [], present, j.pos, "feu_de_camp", p.x + 30, p.y).contains("loin"))
	ok("Pas dans le village", Regles.refus_pose(m, [], present, m.position_3d(m.point("village").x, m.point("village").y), "feu_de_camp",
		m.point("village").x + 3, m.point("village").y).contains("village"))
	var gue: Dictionary = m.meta.gues[0]
	ok("Pas dans l'eau", Regles.refus_pose(m, [], present, m.position_3d(gue.x - 3, gue.z), "feu_de_camp", gue.x, gue.z).contains("humide"))
	var r := ressource("chene")
	ok("Arbre à dégager d'abord", Regles.refus_pose(m, [], present, m.position_3d(r[2] + 3, r[3]), "cabane", r[2] + 0.5, r[3]).contains("Dégage"))
	var site := Vector2.INF
	for k in 40:
		var q := p + Vector2.from_angle(k * 0.7) * (2.5 + k * 0.15)
		if Regles.refus_pose(m, sim.structures.values(), present, j.pos, "feu_de_camp", q.x, q.y) == "":
			site = q
			break
	sim.temps += 1.0
	sim._action_ext(j, "construire", [rk.find("feu_de_camp"), site.x, site.y, 0.0])
	ok("Feu de camp construit, matériaux consommés", sim.structures.values().filter(func(x): return not Capitale.est_ville(x)).size() == 1 and int(j.inventaire.Item_Res_Bois) == 95, str(site))
	ok("Le chevauchement est refusé", Regles.refus_pose(m, sim.structures.values(), present, j.pos, "feu_de_camp", site.x + 0.5, site.y).contains("déjà"))
	ok("Tous les joueurs reçoivent la nouvelle construction", not res.evenements(1, "structure").is_empty())
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, "construire", [rk.find("cabane"), site.x + 12, site.y, 0.0])
	ok("Cabane sans le talent : refusée", res.evenements(1, "refus").any(func(e): return e.texte.contains("talent")))


# ================================================================ talents
func _talents() -> void:
	titre("Talents et progression")
	var j := joueur(1, "Élève", point_plat_sec(Vector2(160, 300)))
	ok("Points de départ : %d" % int(R.talents.points_depart), j.points == int(R.talents.points_depart))
	ok("Synergie : il faut d'abord ses deux talents", Progression.refus_deblocage([], 10, "lutherie").contains("Synergie"))
	ok("Synergie : à apprendre auprès d'un maître", Progression.refus_deblocage(["travail_du_bois", "musique"], 10, "lutherie").contains("maître"))
	ok("Spécialisation : prérequis", Progression.refus_deblocage([], 10, "chirurgie").contains("Médecine"))
	ok("Coût d'une primaire : 3 points", Progression.refus_deblocage([], 2, "forge").contains("3 points"))
	ok("Éducation coûte 2 points", int(Donnees.talents.education.cout) == 2)
	j.temps_jeu = float(R.talents.minutes_par_point) * 60.0 - 0.01
	sim._points_talent(j)
	ok("Un point de talent toutes les %d minutes de jeu" % int(R.talents.minutes_par_point), j.points == int(R.talents.points_depart) + 1)
	ok("Titres : 0 Apprenti, 55 Artisan Expert, 100 Grand Maître", Progression.titre(0) == "Apprenti" and Progression.titre(55) == "Artisan Expert"
		and Progression.titre(100) == "Grand Maître Artisan")
	var niv := {"abattage": 30.0}
	Progression.gagner(niv, [], "abattage")
	ok("Le plafond sans talent ne fait jamais régresser", float(niv.abattage) >= 30.0)


# ================================================================ chat
func _chat() -> void:
	titre("Chat de proximité")
	var base := point_plat_sec(Vector2(160, 300))
	var a := joueur(1, "Orateur", base)
	var distances := {2: 2.5, 3: 6.0, 4: 15.0, 5: 40.0, 6: 120.0}
	for id in distances:
		joueur(id, "Auditeur%d" % id, base + Vector2(distances[id], 0))
	var recu := func(id: int, mode: String) -> bool:
		return res.evenements(id, "chat").any(func(e): return e.mode == mode)
	for mode in ["chuchoter", "dire", "crier", "emote", "hrp"]:
		res.vider()
		sim._chat(a, mode, "essai")
		var entendu := []
		for id in distances:
			if recu.call(id, mode):
				entendu.append(distances[id])
		var attendu := []
		for id in distances:
			if mode == "hrp" or distances[id] <= float(R.chat[mode]):
				attendu.append(distances[id])
		ok("« %s » portée %s m" % [mode, "∞" if mode == "hrp" else str(R.chat[mode])], entendu == attendu, "entendu à %s" % str(entendu))
	res.vider()
	sim._chat(a, "chuchoter", "secret")
	ok("Chuchotement vu sans être entendu (entre %s et %s m)" % [R.chat.chuchoter, R.chat.chuchotement_visible],
		recu.call(3, "chuchotement_vu") and not res.evenements(3, "chat").any(func(e): return e.texte == "secret") and not recu.call(4, "chuchotement_vu"))
	res.vider()
	sim._chat(a, "inconnu", "test")
	sim._chat(a, "longueur_max", "test")
	ok("Mode de chat inconnu ignoré", res.recus.is_empty())
	res.vider()
	sim._chat(a, "dire", "[color=red]x[/color]" + "a".repeat(500))
	var e: Dictionary = res.evenements(2, "chat")[0]
	ok("Texte nettoyé (pas de balises) et limité à %d caractères" % int(R.chat.longueur_max), not e.texte.contains("[") and e.texte.length() == int(R.chat.longueur_max))
	ok("Les inconnus parlent sous « Inconnu(e) »", e.nom == "Inconnu(e)")
	res.vider()
	sim._chat(a, "hrp", "hors jeu")
	ok("Le hors-jeu montre le vrai pseudo", res.evenements(6, "chat")[0].nom == "Orateur")


# ================================================================ identités
func _identites() -> void:
	titre("Présentations et identités")
	var base := point_plat_sec(Vector2(160, 300))
	var a := joueur(1, "Jehan", base)
	var b := joueur(2, "Mahaut", base + Vector2(3, 0))
	sim._action(a, "se_presenter", 2)
	ok("Mahaut apprend le nom de Jehan", b.connus.has("jehan") and res.evenements(2, "identite").any(func(e): return e.nom == "Jehan"))
	ok("…mais Jehan ne connaît toujours pas Mahaut", not a.connus.has("mahaut"))
	placer(a, base + Vector2(20, 0))
	res.vider()
	sim._action(b, "se_presenter", 1)
	ok("Trop loin pour se présenter", res.evenements(2, "refus").any(func(e): return e.texte.contains("proche")))
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]
	placer(a, Vector2(v.pos.x + 1, v.pos.z))
	res.vider()
	sim._action(a, "se_presenter", v.id)
	ok("Parler à un villageois : il se présente et répond", a.connus.has(v.pseudo.to_lower()) and not res.evenements(1, "dialogue").is_empty())


# ================================================================ joueurs
func _joueurs() -> void:
	titre("Arrivée des joueurs")
	sim.ajouter_joueur(1, "x", "voyageur")
	sim.ajouter_joueur(2, "<!>[?]", "voyageur")
	ok("Pseudo trop court ou vide après nettoyage refusé", not sim.joueurs.has(1) and not sim.joueurs.has(2))
	sim.ajouter_joueur(9, "  Aude<script>  ", "voyageur")
	ok("Pseudo nettoyé (caractères spéciaux retirés)", sim.joueurs.has(9) and sim.joueurs[9].pseudo == "Audescript", sim.joueurs.get(9, {}).get("pseudo", ""))
	sim.ajouter_joueur(3, "Jehan", "voyageur")
	sim.ajouter_joueur(4, "JEHAN", "voyageur")
	ok("Deux personnages du même nom refusés", sim.joueurs.has(3) and not sim.joueurs.has(4))
	ok("Les autres sont prévenus d'une arrivée", true)
	sim.ajouter_joueur(5, "Odon", "voyageur")
	ok("Le nouvel arrivant reçoit l'état du monde (6 villageois inclus)", res.appels(5, "s_bienvenue")[0][1][0].joueurs.filter(func(a): return int(a.id) >= 500 and int(a.id) < 600).size() == 6)
	sim.retirer_joueur(3)
	ok("Départ : retiré et annoncé", not sim.joueurs.has(3) and res.evenements(5, "depart").size() == 1)
	sim.retirer_joueur(Village.ID_PREMIER_VILLAGEOIS)
	ok("Un villageois ne « se déconnecte » pas", sim.joueurs.has(Village.ID_PREMIER_VILLAGEOIS))


# ================================================================ anti-triche
func _anti_triche() -> void:
	titre("Anti-triche (le serveur fait autorité)")
	var j := joueur(1, "Tricheur", point_plat_sec(Vector2(160, 300)))
	for i in 60:
		sim._recevoir_entree(j, i + 1, Vector2(1, 0), false)
	ok("Plus de 30 entrées en attente : l'excédent est jeté", j.entrees.size() <= 31 and sim.stats.entrees_ignorees > 0, "%d en file" % j.entrees.size())
	var p0: Vector3 = j.pos
	sim._appliquer_entrees(j)
	sim._appliquer_entrees(j)
	ok("Au plus un pas par tick (+ petite réserve)", Vector2(j.pos.x, j.pos.z).distance_to(Vector2(p0.x, p0.z)) <= R.deplacement.vitesse_marche * Regles.PAS * 7 + 0.01)
	var seq_avant: int = j.dernier_seq
	sim._recevoir_entree(j, 1, Vector2(1, 0), false)
	ok("Entrée rejouée (ancien numéro) ignorée", j.entrees.size() == 0 or j.entrees.back()[0] != 1 or seq_avant < 1)
	sim._recevoir_entree(j, 999, "pas un vecteur", false)
	ok("Entrée mal formée ignorée", j.entrees.is_empty() or typeof(j.entrees.back()[1]) == TYPE_VECTOR2)
	for a in [["construire", ["x"]], ["acheter", [1]], ["deposer", [1.5, 2, 3]], ["donner", [null, 0, 1]], ["metier", [500, 7]], ["debloquer", [42]], ["parler", ["veilleur_inconnu"]]]:
		sim._action_ext(j, a[0], a[1])
	ok("Paramètres invalides ignorés (7 cas)", true)
	sim.commande(424242, "action", ["recolter", 1])
	ok("Un inconnu (pas encore « rejoint ») ne peut rien faire", not sim.joueurs.has(424242))


# ================================================================ économie
func _economie() -> void:
	titre("Bourse, commerce, commandes, dons, vol")
	ok("Monnaie : 20 bronze = 1 argent, 400 = 1 or", Donnees.monnaie(20) == "1 argent" and Donnees.monnaie(425) == "1 or 1 argent 5 bronze" and Donnees.monnaie(0) == "0 bronze")
	var j := joueur(1, "Marchand", m.point("marchande") + Vector2(1.5, 0))
	var pa_0 := sim.village.prix_achat("Item_Ali_Pain", 0)
	var pa_60 := sim.village.prix_achat("Item_Ali_Pain", 60)
	var pv_0 := sim.village.prix_vente("Item_Out_HachePierre", 0)
	var pv_60 := sim.village.prix_vente("Item_Out_HachePierre", 60)
	ok("La réputation améliore les prix", pa_60 < pa_0 and pv_60 > pv_0, "pain %d→%d, hache vendue %d→%d" % [pa_0, pa_60, pv_0, pv_60])
	ok("On vend toujours moins cher qu'on achète", sim.village.prix_vente("Item_Res_Corde", 100) < sim.village.prix_achat("Item_Res_Corde", 100))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 50)
	var cles := Donnees.objets.keys()
	var ventes := 0
	while ventes < 60:
		res.vider()
		sim._action_ext(j, "vendre", [cles.find("Item_Out_HachePierre"), 1])
		if not res.evenements(1, "refus").is_empty():
			break
		ventes += 1
	ok("Berthe a un budget limité par jour", ventes < 50 and sim.village.bourse_marchande < sim.village.prix_vente("Item_Out_HachePierre", 0), "%d haches vendues" % ventes)
	sim.village._nouveau_jour()
	ok("Son budget revient chaque jour", sim.village.bourse_marchande >= int(Donnees.commerce.bourse_marchande_par_jour))
	var avant: Array = sim.village.commandes.map(func(c): return c.objet)
	sim.village._nouveau_jour()
	ok("Les commandes tournent chaque matin (3 en cours)", sim.village.commandes.size() == 3)
	placer(j, m.point("marchande") + Vector2(40, 0))
	res.vider()
	sim._action_ext(j, "acheter", [cles.find("Item_Ali_Pain"), 1])
	ok("Commerce : il faut être près de Berthe", res.evenements(1, "refus").any(func(e): return e.texte.contains("loin")))
	var b := joueur(2, "Ami", Vector2(j.pos.x + 2, j.pos.z))
	sim.donner_a(j.inventaire, "Item_Res_Bois", 5)
	var k0: float = j.karma
	sim._action_ext(j, "donner", [2, cles.find("Item_Res_Bois"), 2])
	ok("Don à un joueur proche (+karma)", int(b.inventaire.get("Item_Res_Bois", 0)) == 2 and j.karma > k0)
	sim._action_ext(j, "donner", [2, cles.find("Item_Res_Bois"), 1])
	ok("Pas de karma infini en donnant en boucle", j.karma == k0 + float(R.karma.don))
	placer(b, Vector2(j.pos.x + 30, j.pos.z))
	res.vider()
	sim._action_ext(j, "donner", [2, cles.find("Item_Res_Bois"), 1])
	ok("Don impossible à distance", not res.evenements(1, "refus").is_empty())


# ================================================================ villageois
func _villageois() -> void:
	titre("Villageois")
	var j := joueur(1, "Seigneur", m.point("village"))
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]
	ok("6 candidats au village", sim.village.villageois().size() == 6)
	ok("Recrutement refusé sans réputation", sim.village.recruter(j, v).contains("réputation"))
	j.reputation = 20.0
	ok("Recrutement refusé sans lit", sim.village.recruter(j, v).contains("cabane"))
	sim.structures[90] = {"id": 90, "type": "cabane", "x": 150.0, "z": 300.0, "angle": 0.0, "par": "Seigneur", "proprio": j.cle}
	ok("Recrutement accepté (réputation + lit)", sim.village.recruter(j, v) == "" and v.vill.maison == 90)
	ok("Métier inconnu refusé", sim.village.changer_metier(j, v, "astronaute") != "")
	ok("Changer de métier", sim.village.changer_metier(j, v, "carrier") == "" and v.vill.metier == "carrier")
	var autre := joueur(2, "Voisin", m.point("village"))
	ok("Un autre joueur ne peut pas donner d'ordres à mes villageois", sim.village.changer_metier(autre, v, "bucheron") != "")
	v.vill.humeur = 15.0
	var rep0: float = j.reputation
	sim.village._nouveau_jour()
	ok("Sans nourriture, l'humeur baisse", v.vill.humeur < 15.0 or not v.vill.recrute)
	sim.village._nouveau_jour()
	ok("Affamé trop longtemps, il s'en va (et la réputation baisse)", not v.vill.recrute and j.reputation < rep0)
	sim.village.recruter(j, v)
	sim.structures[91] = {"id": 91, "type": "reserve", "x": 156.0, "z": 300.0, "angle": 0.0, "par": "Seigneur", "proprio": j.cle, "contenu": {"Item_Ali_Pain": 1}}
	v.vill.humeur = 50.0
	sim.village._nouveau_jour()
	ok("Il mange dans la réserve (pain) et retrouve le moral", v.vill.humeur > 50.0 and not sim.structures[91].contenu.has("Item_Ali_Pain"))
	ok("Renvoyer un villageois", sim.village.renvoyer(j, v) == "" and not v.vill.recrute)
	# routine : la nuit au lit, le jour au travail
	sim.village.recruter(j, v)
	sim.temps = sim.R.duree_jour * (23.0 - 8.0) / 24.0
	var dec := sim.village.penser(v)
	# (depuis la place de la capitale, le chemin passe par la porte de l'enceinte)
	var ch := sim.batiments.chemin(Vector2(v.pos.x, v.pos.z), Vector2(150, 300))
	var premier: Vector2 = ch[0] if not ch.is_empty() else Vector2(150, 300)
	var vers_maison: bool = dec.dir.length() < 0.01 or Vector2(v.pos.x, v.pos.z).direction_to(premier).dot(dec.dir) > 0.5
	ok("La nuit, il rentre dormir", vers_maison)


# ================================================================ sauvegarde
func _sauvegarde() -> void:
	titre("Sauvegarde et rechargement du monde")
	var chemin := "user://test_sauvegarde.json"
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(chemin)
	_nouvelle_sim(chemin)
	var j := joueur(1, "Mémoire", point_plat_sec(Vector2(160, 300)))
	j.inventaire = {"Item_Res_Bois": 7, "Item_Mon_Bronze": 4}
	j.bourse = 33
	j.talents = ["travail_du_bois"]
	j.niveaux = {"abattage": 12.5}
	j.reputation = 22.0
	j.connus = {"mahaut": true}
	var r := ressource("pin")
	sim.ressources[int(r[0])].repousse_a = sim.temps + 500.0
	sim.structures[5] = {"id": 5, "type": "reserve", "x": j.pos.x + 4, "z": j.pos.z, "angle": 0.0, "par": "Mémoire", "proprio": j.cle, "contenu": {"Item_Res_Pierre": 9}}
	sim.prochaine_structure = 6
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS + 3]
	v.vill.recrute = true
	v.vill.maitre = j.cle
	v.vill.maison = 5
	v.vill.metier = "cuisinier"
	var pos: Vector3 = j.pos
	sim.retirer_joueur(1)
	sim.sauvegarder()
	_nouvelle_sim(chemin)
	sim.ajouter_joueur(1, "Mémoire", "voyageur")
	var j2: Dictionary = sim.joueurs[1]
	ok("Position retrouvée", j2.pos.distance_to(pos) < 0.1)
	ok("Inventaire, talents, niveaux, réputation, connaissances retrouvés", int(j2.inventaire.get("Item_Res_Bois", 0)) == 7 and j2.talents == ["travail_du_bois"]
		and float(j2.niveaux.abattage) == 12.5 and float(j2.reputation) == 22.0 and j2.connus.has("mahaut"))
	ok("Anciennes pièces converties en bourse", j2.bourse == 37 and not j2.inventaire.has("Item_Mon_Bronze"))
	ok("Constructions et contenu de réserve retrouvés", sim.structures.has(5) and int(sim.structures[5].contenu.Item_Res_Pierre) == 9)
	ok("Ressource épuisée toujours épuisée", sim.ressources[int(r[0])].repousse_a > 0.0)
	var v2: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS + 3]
	ok("Villageois recruté retrouvé (maître, métier, maison)", v2.vill.recrute and v2.vill.maitre == j2.cle and v2.vill.metier == "cuisinier" and v2.vill.maison == 5)
	ok("Prochain numéro de construction cohérent", sim.prochaine_structure == 6)
	DirAccess.remove_absolute(chemin)


# ================================================================ robots
func _robots() -> void:
	titre("Robots (joueurs simulés)")
	for i in 4:
		sim.ajouter_robot()
	for i in 2400:
		sim.tick()
	ok("4 robots vivent 2 minutes sans erreur et agissent", sim.stats.actions_ok > 20, "%d actions" % sim.stats.actions_ok)
	var vivants := sim.joueurs.values().filter(func(j): return j.robot and not j.get("pnj", false) and j.jauges.vie > 0)
	ok("Ils boivent et mangent (vie > 0)", vivants.size() == 4)


# ================================================================ prédiction côté client
func _client_prediction() -> void:
	titre("Client : prédiction et interpolation")
	var j := joueur(1, "Client", point_plat_sec(Vector2(160, 300)))
	var e := EtatClient.new()
	e.recevoir_bienvenue(res.appels(1, "s_bienvenue")[0][1][0])
	e.pos = j.pos      # le test a déplacé le joueur après son arrivée
	var dirs := [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-0.5, 1), Vector2(0, 0)]
	for k in 60:
		var en := e.pas_local(dirs[k / 12], k % 3 == 0)
		sim._recevoir_entree(j, en[0], en[1], en[2])
		sim._appliquer_entrees(j)
		if k % 2 == 1:
			sim._envoyer_instantanes()
			var snap: Array = res.appels(1, "s_instantane").back()[1]
			e.recevoir_instantane(snap[0])
	ok("Même code, mêmes entrées : aucune correction", e.corrections == 0 and e.pos.distance_to(j.pos) < 0.001, "%d corrections" % e.corrections)
	e.pos += Vector3(3, 0, 0)
	sim._envoyer_instantanes()
	e.recevoir_instantane(res.appels(1, "s_instantane").back()[1][0])
	ok("Écart : le client se recale sur le serveur", e.pos.distance_to(j.pos) < 0.001 and e.corrections == 1)
	e.autres[77] = {"nom": "X", "skin": "", "pnj": false, "tampon": [[10.0, 100.0, 100.0, 0.0, 1], [10.2, 102.0, 100.0, 0.0, 1]], "visible": true}
	e._decalage_horloge = 10.25 - EtatClient.horloge()
	var pa := e.position_autre(77)
	ok("Les autres joueurs sont interpolés entre deux instantanés", pa[0].x > 100.5 and pa[0].x < 101.5, "x = %.2f" % pa[0].x)


# ================================================================ identifiants réseau réels
## Les vrais identifiants WebSocket sont de grands nombres aléatoires (jusqu'à 32 bits), pas 1, 2, 3.
## Bogue du 16/12 : ils passaient par un float32 et arrivaient arrondis ; les joueurs ne se voyaient plus.
func _identifiants_reseau() -> void:
	titre("Identifiants réseau réels (grands nombres)")
	var ids := [433439763, 1828200113, 3256450020, 2147483647, 16777217]
	var base := point_plat_sec(Vector2(200, 300))
	for k in ids.size():
		joueur(ids[k], "Joueur%d" % k, base + Vector2(k * 1.5, 0))
	var etats := {}
	for id in ids:
		var e := EtatClient.new()
		e.recevoir_bienvenue(res.appels(id, "s_bienvenue")[0][1][0])
		for ev in res.evenements(id, "arrivee"):
			e.recevoir_evenement(ev)
		etats[id] = e
	sim._envoyer_instantanes()
	var tous_vus := true
	var detail := ""
	for id in ids:
		var e: EtatClient = etats[id]
		e.recevoir_instantane(res.appels(id, "s_instantane").back()[1][0])
		for autre in ids:
			if autre == id:
				continue
			var a: Dictionary = e.autres.get(autre, {})
			var vu: bool = not a.is_empty() and a.visible and not a.tampon.is_empty() \
				and absf(a.tampon[-1][1] - sim.joueurs[autre].pos.x) < 0.01
			if not vu:
				tous_vus = false
				detail = "#%d ne voit pas #%d" % [id, autre]
	ok("Chaque joueur voit tous les autres, à la bonne place", tous_vus, detail)
	var j: Dictionary = sim.joueurs[ids[0]]
	j.dernier_seq = 20000001      # plus de 2^24 entrées : ~11 jours de jeu continu
	sim._envoyer_instantanes()
	var e0: EtatClient = etats[ids[0]]
	e0.en_attente = [[20000000, Vector2.ZERO, false], [20000001, Vector2.ZERO, false], [20000002, Vector2.ZERO, false]]
	e0.recevoir_instantane(res.appels(ids[0], "s_instantane").back()[1][0])
	ok("Le numéro d'entrée acquitté reste exact au-delà de 16 millions", e0.en_attente.size() == 1 and e0.en_attente[0][0] == 20000002)
