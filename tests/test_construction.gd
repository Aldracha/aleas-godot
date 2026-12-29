extends BaseTest
## CONSTRUCTION, phase A — plans, chantiers, étapes, matériaux, ouvriers PNJ (même maître absent), murs qui
## arrêtent, porte qui laisse passer, étages par escalier et échelle, sauvegarde, /mj chantier. Doc : docs/construction.md
## Lancer : godot --headless res://tests/test_construction.tscn


func _ready() -> void:
	preparer()
	nom_test = "CONSTRUCTION"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _pose, _etapes_et_materiaux, _competences, _ouvriers, _murs_et_porte, _etages, _reseau_etage,
			_logement_et_meubles, _abandon, _sauvegarde, _mj, _chemins, _regles_plans, _table_architecte, _agrandir]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


## Cherche un endroit où le plan se pose, en déplaçant le joueur à côté. Renvoie [x, z] ou [].
func place_pour(j: Dictionary, plan: String, r := 0) -> Array:
	for centre in [Vector2(160, 300), Vector2(330, 300), Vector2(300, 150), Vector2(150, 160), Vector2(380, 380), Vector2(120, 400)]:
		for k in 40:
			var p: Vector2 = centre + Vector2.from_angle(k * 2.4) * (k * 2.0)
			placer(j, p + Vector2(0, 7))
			var refus := Batiments.refus_plan(m, sim.structures.values(), sim.ressource_presente, j.pos, plan, p.x, p.y, r)
			if refus == "":
				return [p.x, p.y]
	return []


func _poser(j: Dictionary, plan: String, r := 0) -> Dictionary:
	var p := place_pour(j, plan, r)
	if p.is_empty():
		return {}
	var id_attendu := sim.prochaine_structure
	sim._action_ext(j, "poser_plan", [plan, p[0], p[1], r])
	return sim.structures.get(id_attendu, {})


func _tout_finir(s: Dictionary) -> void:
	for mo in s.modules:
		mo.m = true
		mo.f = Batiments.requis(mo)
	sim.chantiers.terminer(s)


# ================================================================ données
func _donnees() -> void:
	titre("Données : modules et plans")
	var C: Dictionary = Donnees.construction
	ok("Quatre plans tout faits pour les joueurs (+ ceux de la capitale)", C.plans.values().filter(func(P): return not P.get("ville", false)).size() == 4 and C.plans.has("remise") and C.plans.has("maison_etage"))
	var types_ok := true
	var mats_ok := true
	for p in C.plans.values():
		for mo in p.modules:
			types_ok = types_ok and C.modules.has(mo.t)
	for t in C.modules:
		for o in C.modules[t].materiaux:
			mats_ok = mats_ok and Donnees.objets.has(o)
	ok("Chaque module des plans existe", types_ok)
	ok("Chaque matériau existe (tuile ajoutée, vendue par Berthe)", mats_ok and Donnees.commerce.articles.has("Item_Res_Tuile"))
	var demandes := ["mur_bois", "mur_bois_fenetre", "mur_bois_porte", "mur_pierre", "mur_pierre_fenetre", "mur_pierre_porte",
		"toit_chaume", "toit_tuile", "sol_terre", "plancher", "escalier", "echelle"]
	ok("Les modules demandés : murs (fenêtre, porte), chaume, tuile, terre, plancher, escalier, échelle", demandes.all(func(t): return C.modules.has(t)))
	ok("Chaume et terre : sans compétence", C.modules.toit_chaume.talent == "" and C.modules.sol_terre.talent == "")
	var h_cabane: float = float(C.plans.cabane_chaume.travail) * float(C.reglages.facteur_duree)
	var jours_reels := h_cabane / (float(C.reglages.fin_journee) - float(C.reglages.debut_journee)) * float(R.duree_jour) / 86400.0
	ok("Une cabane : environ 4 h réelles pour un ouvrier (%.1f h)" % (jours_reels * 24.0), jours_reels * 24.0 > 2.5 and jours_reels * 24.0 < 6.0)


# ================================================================ pose
func _pose() -> void:
	titre("Poser un plan (fantôme) : règles partagées client / serveur")
	var j := joueur(1, "Batisseur", Vector2(170, 300))
	var village: Vector2 = m.point("village")
	placer(j, village + Vector2(2, 0))
	ok("Pas dans le village", Batiments.refus_plan(m, [], sim.ressource_presente, j.pos, "remise", village.x, village.y, 0).contains("village"))
	ok("Pas trop loin de soi", Batiments.refus_plan(m, [], sim.ressource_presente, j.pos, "remise", village.x + 80, village.y, 0).contains("loin"))
	ok("Plan inconnu", Batiments.refus_plan(m, [], sim.ressource_presente, j.pos, "chateau", 0, 0, 0) != "")
	var s := _poser(j, "cabane_chaume", 1)
	ok("Chantier posé", not s.is_empty() and s.type == "chantier" and s.modules.size() == Donnees.construction.plans.cabane_chaume.modules.size())
	if s.is_empty():
		return
	var t := Batiments.releve_terrain(m, s)
	ok("Sol fini au niveau du point le plus haut", absf(float(s.base_y) - float(t[1]) - float(Donnees.construction.reglages.rehausse)) < 0.001)
	ok("Tourné d'un quart de tour : 4 m sur 6 au sol", Batiments.emprise(s).is_equal_approx(Vector2(4, 6)))
	ok("Les autres joueurs le voient (événement structure)", res.evenements(1, "structure").any(func(e): return e.s.get("type", "") == "chantier"))
	var p2 := Vector2(float(s.x), float(s.z))
	ok("On ne pose pas un plan sur un autre", Batiments.refus_plan(m, sim.structures.values(), sim.ressource_presente, j.pos, "remise", p2.x + 1, p2.y, 0) != "")
	var tourne := {"x": p2.x, "z": p2.y, "r": 1, "a": PI / 6.0, "w": 3, "d": 2}
	ok("Un plan se pose aussi de biais : ses coins tournent avec lui", Batiments.contour(tourne)[0].distance_to(Batiments.contour({"x": p2.x, "z": p2.y, "r": 1, "w": 3, "d": 2})[0]) > 1.5
		and Batiments.vers_plan(tourne, Batiments.contour(tourne)[2].x, Batiments.contour(tourne)[2].y).distance_to(Vector2(6, 4)) < 0.01)
	ok("Ni un feu dans le chantier", Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, j.pos, "feu_de_camp", p2.x, p2.y) != "")
	var c := Batiments.case_de(s, p2.x, p2.y)
	ok("Repère du plan : le centre tombe dans une case", c.x >= 0)
	var w := Batiments.vers_monde(s, 1.0, 1.0)
	var retour := Batiments.vers_plan(s, w.x, w.y)
	ok("Aller-retour plan -> monde -> plan", retour.is_equal_approx(Vector2(1, 1)))


# ================================================================ étapes, matériaux, travail
func _etapes_et_materiaux() -> void:
	titre("Étapes, matériaux, travail continu")
	var j := joueur(1, "Batisseur", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		ok("Place trouvée", false)
		return
	var etape := Chantiers.etape_en_cours(s)
	ok("Première étape : les sols (4 en terre)", etape.size() == 4 and etape.all(func(k): return s.modules[k].t == "sol_terre"))
	ok("La terre ne demande pas de matériaux", Chantiers.manquants(s).is_empty())
	placer(j, Batiments.centre_case(s, 0, 0))
	ok("Se mettre au travail (sans compétence pour la terre)", sim.chantiers.commencer(j, s) == "" and j.has("chantier"))
	var k := int(j.chantier.k)
	sim.chantiers.seconde_joueur(j)
	ok("Une seconde de travail fait avancer le module", float(s.modules[k].f) > 0.0)
	var e0 := float(j.jauges.energie)
	sim.chantiers.seconde_joueur(j)
	ok("…et fatigue un peu", float(j.jauges.energie) < e0)
	sim._recevoir_entree(j, j.dernier_seq + 1, Vector2(1, 0), false)
	sim._appliquer_entrees(j)
	ok("Bouger arrête le travail", not j.has("chantier"))
	for kk in etape:
		sim.chantiers.avancer(s, kk, 1000.0)
	etape = Chantiers.etape_en_cours(s)
	ok("Sols finis : place aux murs", not etape.is_empty() and etape.all(func(kk): return Batiments.def(s.modules[kk].t).famille == "mur"))
	var man := Chantiers.manquants(s)
	ok("Les murs attendent bois et fibres", man.has("Item_Res_Bois") and man.has("Item_Res_Fibre"), man)
	var raison := []
	ok("Sans matériaux, personne ne peut monter un mur", sim.chantiers.choisir(s, 99, func(t): return true, raison) == -1 and str(raison[0]).contains("manque"))
	sim.donner_a(j.inventaire, "Item_Res_Bois", 200)
	sim.donner_a(j.inventaire, "Item_Res_Fibre", 200)
	var idb := Donnees.objets.keys().find("Item_Res_Bois")
	var idf := Donnees.objets.keys().find("Item_Res_Fibre")
	sim._action_ext(j, "deposer", [int(s.id), idb, 40])
	sim.temps += 1.0
	sim._action_ext(j, "deposer", [int(s.id), idf, 30])
	ok("Déposer les matériaux dans le chantier", int(s.contenu.get("Item_Res_Bois", 0)) == 40 and int(s.contenu.get("Item_Res_Fibre", 0)) == 30)
	ok("Plus rien ne manque pour les murs", Chantiers.manquants(s).is_empty())
	var kmur := sim.chantiers.choisir(s, 99, func(t): return true)
	ok("Commencer un mur prend ses matériaux", kmur >= 0 and s.modules[kmur].m and int(s.contenu.Item_Res_Bois) == 36)
	ok("Deux travailleurs ne prennent pas le même module", sim.chantiers.choisir(s, 98, func(t): return true) != kmur)
	ok("Le toit attend que les murs soient finis", not Chantiers.etape_en_cours(s).any(func(kk): return s.modules[kk].t == "toit_chaume"))
	var avant := Chantiers.avancement(s)
	sim.chantiers.avancer(s, kmur, 1000.0)
	ok("Avancement en %", Chantiers.avancement(s) > avant)
	res.vider()
	sim.chantiers.dialogue(j, s)
	var dlg := res.dialogue(1)
	ok("Dialogue : avancement, étape, choix", not dlg.is_empty() and str(dlg.lignes[0]).contains("%") and dlg.choix.any(func(c): return c.type == "travailler_chantier"))


func _competences() -> void:
	titre("Compétences : murs de bois avec Travail du bois")
	var j := joueur(1, "Novice", Vector2(170, 300))
	var s := _poser(j, "cabane_chaume")
	if s.is_empty():
		return
	for k in Chantiers.etape_en_cours(s):
		sim.chantiers.avancer(s, k, 1000.0)
	for o in ["Item_Res_Poutre", "Item_Res_Planche"]:
		sim.donner_a(s.contenu, o, 100)
	placer(j, Batiments.centre_case(s, 1, 0))
	var refus := sim.chantiers.commencer(j, s)
	ok("Sans Travail du bois : refus clair", refus.contains("Travail du bois"), refus)
	j.talents.append("travail_du_bois")
	ok("Avec : au travail", sim.chantiers.commencer(j, s) == "")
	var k := int(j.chantier.k)
	var f0 := float(s.modules[k].f)
	sim.chantiers.seconde_joueur(j)
	var gain0 := float(s.modules[k].f) - f0
	j.niveaux["travail_du_bois"] = 80.0
	sim.chantiers.seconde_joueur(j)
	var gain80 := float(s.modules[k].f) - f0 - gain0
	ok("Plus on est habile, plus ça avance (niveau 80 : ×3)", absf(gain80 / gain0 - 3.0) < 0.01, "%.4f / %.4f" % [gain80, gain0])


func _ouvriers() -> void:
	titre("Ouvriers PNJ : manœuvre, charpentier, maçon — même maître absent")
	var j := joueur(1, "Maitre", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	var cab := poser("cabane", Vector2(float(s.x) + 14, float(s.z)), j)
	var v: Dictionary = sim.village.villageois()[0]
	v.vill.recrute = true
	v.vill.maitre = j.cle
	v.vill.maison = int(cab.id)
	v.vill.metier = "manoeuvre"
	var lieu := Batiments.centre_case(s, 0, 0)
	v.pos = m.position_3d(lieu.x + 0.5, lieu.y)
	ok("Trois métiers du bâtiment", ["manoeuvre", "charpentier", "macon"].all(func(x): return Donnees.village.metiers.has(x)))
	sim.retirer_joueur(1)
	ok("Le maître est parti", not sim.joueurs.has(1))
	# 10 h du matin
	var D: float = float(R.duree_jour)
	sim.temps = (Regles.jour(sim.temps, D) * 24.0 - 8.0 + 10.0) / 24.0 * D
	var f0 := 0.0
	for mo in s.modules:
		f0 += float(mo.f)
	avancer(20)
	var f1 := 0.0
	for mo in s.modules:
		f1 += float(mo.f)
	ok("Le manœuvre a travaillé (sol de terre) sans son maître", f1 > f0, "%.2f h" % (f1 - f0))
	for k in Chantiers.etape_en_cours(s):
		sim.chantiers.avancer(s, k, 1000.0)
	sim.donner_a(s.contenu, "Item_Res_Bois", 100)
	sim.donner_a(s.contenu, "Item_Res_Fibre", 100)
	avancer(5)
	var commence: bool = s.modules.any(func(mo): return mo.t.begins_with("mur") and float(mo.f) > 0.0)
	ok("Il monte aussi les murs de clayonnage (sans compétence)", commence)
	var s2 := _poser(joueur(2, "Autre", Vector2(300, 150)), "cabane_chaume")
	if not s2.is_empty():
		var peut_bois := sim.chantiers.choisir(s2, 7, func(t): return t in Donnees.village.metiers.manoeuvre.chantier) >= 0
		for k in Chantiers.etape_en_cours(s2):
			sim.chantiers.avancer(s2, k, 1000.0)
		sim.donner_a(s2.contenu, "Item_Res_Poutre", 100)
		sim.donner_a(s2.contenu, "Item_Res_Planche", 100)
		ok("Un manœuvre ne monte pas un mur de bois", sim.chantiers.choisir(s2, 7, func(t): return t in Donnees.village.metiers.manoeuvre.chantier) == -1 and peut_bois)
		ok("Un charpentier, si", sim.chantiers.choisir(s2, 8, func(t): return t in Donnees.village.metiers.charpentier.chantier) >= 0)
	sim.temps = (Regles.jour(sim.temps, D) * 24.0 - 8.0 + 22.0) / 24.0 * D
	var f2 := 0.0
	for mo in s.modules:
		f2 += float(mo.f)
	avancer(5)
	var f3 := 0.0
	for mo in s.modules:
		f3 += float(mo.f)
	ok("La nuit, les ouvriers se reposent", absf(f3 - f2) < 0.0001)


# ================================================================ murs, porte
func _murs_et_porte() -> void:
	titre("Bâtiment fini : les murs arrêtent, la porte laisse passer")
	var j := joueur(1, "Batisseur", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	_tout_finir(s)
	ok("Chantier terminé : c'est un bâtiment", s.type == "batiment")
	ok("Le propriétaire est prévenu", res.evenements(1, "message").any(func(e): return str(e.texte).contains("terminé")))
	# porte : (0, 1) côté sud. Point au milieu du bord, devant et derrière.
	var b := Batiments.bord_plan(0, 1, 2)
	var mil: Vector2 = (b[0] + b[1]) * 0.5
	var dehors := Batiments.vers_monde(s, mil.x, mil.y + 1.2)
	var dedans := Batiments.vers_monde(s, mil.x, mil.y - 1.2)
	var bat := sim.batiments
	var y := Regles._poser(m, dehors.x, dehors.y, bat, 0)
	ok("On entre par la porte", not bat.bloque(y, dedans, 0))
	var b2 := Batiments.bord_plan(1, 1, 2)
	var mil2: Vector2 = (b2[0] + b2[1]) * 0.5
	var dehors2 := Batiments.vers_monde(s, mil2.x, mil2.y + 1.0)
	var dedans2 := Batiments.vers_monde(s, mil2.x, mil2.y - 1.0)
	ok("Pas à travers le mur", bat.bloque(Regles._poser(m, dehors2.x, dehors2.y, bat, 0), dedans2, 0))
	# en marchant vraiment : le serveur et la prédiction du client font pareil
	j.pos = Regles._poser(m, dehors2.x, dehors2.y, bat, 0)
	var dir := (dedans2 - dehors2).normalized()
	for k in 30:
		j.pos = Regles.deplacer(m, R, j.pos, dir, false, 1.0, bat, 0)
	ok("Marcher vers le mur : on reste dehors", Batiments.case_de(s, j.pos.x, j.pos.z).x < 0)
	j.pos = Regles._poser(m, dehors.x, dehors.y, bat, 0)
	var dir2 := (dedans - dehors).normalized()
	for k in 30:
		j.pos = Regles.deplacer(m, R, j.pos, dir2, false, 1.0, bat, 0)
	ok("Marcher vers la porte : on entre", Batiments.case_de(s, j.pos.x, j.pos.z).x >= 0)
	ok("Dedans, on marche sur le sol fini", absf(j.pos.y - float(s.base_y)) < 0.001)
	var client := Batiments.new()
	client.reconstruire(sim.structures)
	ok("Le client calcule les mêmes murs", client.bloque(Regles._poser(m, dehors2.x, dehors2.y, client, 0), dedans2, 0))
	var chantier := _poser(j, "remise")
	ok("Un chantier ne bloque pas (murs pas encore montés)", not chantier.is_empty() and sim.batiments.tous().any(func(x): return x.s.id == chantier.id and x.segments.is_empty()))
	j.pos = Regles._poser(m, dedans.x, dedans.y, sim.batiments, 0)
	sim._tick = 0
	sim._jauges(j, Regles.PAS)
	ok("Dans un bâtiment fini, on est à l'abri (froid, repos)", j.get("_pres_abri", false))


# ================================================================ étages
func _etages() -> void:
	titre("Étages : échelle et escalier")
	var j := joueur(1, "Grimpeur", Vector2(170, 300))
	var s := _poser(j, "grenier_echelle")
	if s.is_empty():
		return
	_tout_finir(s)
	var k := -1
	for i in s.modules.size():
		if s.modules[i].t == "echelle":
			k = i
	var bas := Batiments.centre_case(s, int(s.modules[k].i), int(s.modules[k].j))
	j.pos = Regles._poser(m, bas.x + 0.5, bas.y, sim.batiments, 0)
	res.vider()
	ok("Monter à l'échelle", sim.chantiers.acces(j, s, k) == "" and j.etage == 1)
	ok("…on est 3 m plus haut", absf(j.pos.y - (float(s.base_y) + 3.0)) < 0.001)
	ok("…et le client le sait (téléportation avec l'étage)", res.appels(1, "s_teleporte").any(func(a): return int(a[1][2]) == 1))
	var autre := Batiments.centre_case(s, 0, 1)
	var dir := (autre - Vector2(j.pos.x, j.pos.z)).normalized()
	for n in 20:
		j.pos = Regles.deplacer(m, R, j.pos, dir, false, 1.0, sim.batiments, 1)
	ok("À l'étage, on marche sur le plancher", Batiments.case_de(s, j.pos.x, j.pos.z).x >= 0 and absf(j.pos.y - (float(s.base_y) + 3.0)) < 0.001)
	var dehors := Batiments.vers_monde(s, -3.0, 2.0)
	var dir2 := (dehors - Vector2(j.pos.x, j.pos.z)).normalized()
	for n in 40:
		j.pos = Regles.deplacer(m, R, j.pos, dir2, false, 1.0, sim.batiments, 1)
	ok("…sans pouvoir marcher dans le vide", Batiments.case_de(s, j.pos.x, j.pos.z).x >= 0)
	j.pos = Regles._poser(m, bas.x, bas.y, sim.batiments, 1)
	ok("Redescendre", sim.chantiers.acces(j, s, k) == "" and j.etage == 0 and absf(j.pos.y - float(s.base_y)) < 0.001)
	j.pos = Regles._poser(m, bas.x + 40, bas.y, sim.batiments, 0)
	ok("Loin de l'échelle : refus", sim.chantiers.acces(j, s, k) != "")
	# escalier de la maison
	var j2 := joueur(2, "Maitre", Vector2(300, 150))
	var mai := _poser(j2, "maison_etage")
	if mai.is_empty():
		ok("Maison posée", false)
		return
	var ke := -1
	for i in mai.modules.size():
		if mai.modules[i].t == "escalier":
			ke = i
	var c := Batiments.centre_case(mai, int(mai.modules[ke].i), int(mai.modules[ke].j))
	j2.pos = Regles._poser(m, c.x, c.y, sim.batiments, 0)
	ok("Pas d'étage tant que la maison n'est pas bâtie", sim.chantiers.acces(j2, mai, ke) != "")
	_tout_finir(mai)
	ok("Escalier : on arrive sur la case suivante, au premier", sim.chantiers.acces(j2, mai, ke) == "" and j2.etage == 1
		and Batiments.case_de(mai, j2.pos.x, j2.pos.z) == Batiments.arrivee_haut(mai.modules[ke]))
	# escalier praticable : on marche droit devant, on monte ; on fait demi-tour, on redescend (sans touche)
	j2.etage = 0
	var esc: Dictionary = mai.modules[ke]
	var dv: Vector2 = Batiments.DIRS[int(esc.c)]
	var dir3 := Basis(Vector3.UP, Batiments.theta(mai)) * Vector3(dv.x, 0, dv.y)
	var dir_e := Vector2(dir3.x, dir3.z).normalized()
	var bas2 := Batiments.centre_case(mai, int(esc.i) - int(dv.x), int(esc.j) - int(dv.y))
	j2.pos = Regles._poser(m, bas2.x, bas2.y, sim.batiments, 0)
	var hmax := -INF
	for n in 60:
		var av := Vector2(j2.pos.x, j2.pos.z)
		j2.pos = Regles.deplacer(m, R, j2.pos, dir_e, false, 1.0, sim.batiments, j2.etage)
		j2.etage = sim.batiments.etage_apres(av, Vector2(j2.pos.x, j2.pos.z), j2.etage)
		hmax = maxf(hmax, j2.pos.y)
	ok("Escalier : on monte en marchant, sans touche", j2.etage == 1 and absf(j2.pos.y - float(mai.base_y) - 3.0) < 0.01, "étage %d, %.2f m" % [j2.etage, j2.pos.y - float(mai.base_y)])
	ok("…en montant peu à peu (pas de saut)", hmax <= float(mai.base_y) + 3.0 + 0.01)
	var ys := []
	for n in 60:
		var av := Vector2(j2.pos.x, j2.pos.z)
		j2.pos = Regles.deplacer(m, R, j2.pos, -dir_e, false, 1.0, sim.batiments, j2.etage)
		j2.etage = sim.batiments.etage_apres(av, Vector2(j2.pos.x, j2.pos.z), j2.etage)
		ys.append(j2.pos.y)
	ok("Demi-tour : on redescend par l'escalier jusqu'en bas", j2.etage == 0 and absf(j2.pos.y - float(mai.base_y)) < 0.01, "étage %d" % j2.etage)
	var saut := 0.0
	for q in range(1, ys.size()):
		saut = maxf(saut, absf(ys[q] - ys[q - 1]))
	ok("…marche après marche (au plus 40 cm par pas)", saut < 0.4, "%.2f" % saut)
	# par le côté de l'escalier, on ne monte pas
	var cote := Batiments.centre_case(mai, int(esc.i) + 1, int(esc.j))
	j2.pos = Regles._poser(m, cote.x, cote.y, sim.batiments, 0)
	j2.etage = 0
	var vers_esc := (Batiments.centre_case(mai, int(esc.i), int(esc.j)) - cote).normalized()
	for n in 30:
		var av := Vector2(j2.pos.x, j2.pos.z)
		j2.pos = Regles.deplacer(m, R, j2.pos, vers_esc, false, 1.0, sim.batiments, j2.etage)
		j2.etage = sim.batiments.etage_apres(av, Vector2(j2.pos.x, j2.pos.z), j2.etage)
	ok("On n'entre pas dans l'escalier par le côté (rampe)", j2.etage == 0 and absf(j2.pos.y - float(mai.base_y)) < 0.01)
	sim.batiments.retirer(int(mai.id))
	sim.chantiers.verifier_etage(j2)
	ok("Plancher disparu : on redescend au sol", j2.etage == 0)


func _reseau_etage() -> void:
	titre("Réseau : les autres voient à quel étage on est")
	var a := joueur(1, "Haut", Vector2(170, 300))
	var b := joueur(2, "Bas", Vector2(171, 301))
	a.etage = 1
	res.vider()
	sim._envoyer_instantanes()
	var data: PackedFloat32Array = res.appels(2, "s_instantane")[0][1][0]
	var i := EtatClient.ENTETE_INSTANTANE
	var trouve := false
	while i + EtatClient.TAILLE_AUTRE <= data.size():
		if ((int(data[i]) << 16) | int(data[i + 1])) == 1:
			trouve = (int(data[i + 5]) / 64) % 16 == 1 and int(data[i + 5]) % 64 == Gestes.code(a) % 64
		i += EtatClient.TAILLE_AUTRE
	ok("État + 16 x étage dans l'instantané", trouve)


func _logement_et_meubles() -> void:
	titre("Une cabane bâtie loge des villageois et reçoit des meubles")
	var j := joueur(1, "Hote", Vector2(170, 300))
	var s := _poser(j, "cabane_chaume")
	if s.is_empty():
		return
	ok("Chantier : pas encore de lits", not int(s.id) in sim.village.lits_libres(j.cle))
	_tout_finir(s)
	ok("Bâtie : deux lits pour des villageois", int(s.id) in sim.village.lits_libres(j.cle) and sim.village.lits_de(s) == 2)
	var c := Batiments.centre_case(s, 1, 0)
	j.pos = Regles._poser(m, c.x, c.y, sim.batiments, 0)
	ok("Un meuble se pose dedans", Regles.refus_meuble(m, sim.structures.values(), j.pos, j.cle, c.x, c.y) == "")
	ok("Pas dans le bâtiment d'un autre", Regles.refus_meuble(m, sim.structures.values(), j.pos, "quelquun", c.x, c.y) != "")


func _abandon() -> void:
	titre("Abandonner un chantier : les matériaux reviennent")
	var j := joueur(1, "Hesitant", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	sim.donner_a(s.contenu, "Item_Res_Bois", 12)
	var autre := joueur(2, "Voisin", Vector2(float(s.x) + 1, float(s.z) + 4))
	ok("Un voisin ne peut pas l'abandonner", sim.chantiers.abandonner(autre, s) != "")
	var avant := int(j.inventaire.get("Item_Res_Bois", 0))
	ok("Le propriétaire, si", sim.chantiers.abandonner(j, s) == "" and not sim.structures.has(int(s.id)))
	ok("…et récupère le bois déposé", int(j.inventaire.get("Item_Res_Bois", 0)) == avant + 12)


func _sauvegarde() -> void:
	titre("Sauvegarde : chantiers et bâtiments survivent au redémarrage")
	var chemin := "user://test_construction.json"
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(chemin)
	nouvelle_sim(chemin)
	var j := joueur(1, "Batisseur", Vector2(170, 300))
	var s := _poser(j, "remise")
	var s2 := _poser(j, "grenier_echelle")
	if s.is_empty() or s2.is_empty():
		ok("Places trouvées", false)
		return
	for k in Chantiers.etape_en_cours(s):
		sim.chantiers.avancer(s, k, 1000.0)
	sim.donner_a(s.contenu, "Item_Res_Bois", 9)
	_tout_finir(s2)
	var id1 := int(s.id)
	var id2 := int(s2.id)
	var pct := Chantiers.avancement(s)
	sim.sauvegarder()
	nouvelle_sim(chemin)
	var r1: Dictionary = sim.structures.get(id1, {})
	ok("Le chantier est retrouvé, avec son avancement", not r1.is_empty() and r1.type == "chantier" and absf(Chantiers.avancement(r1) - pct) < 0.0001)
	ok("…et ses matériaux", int(r1.get("contenu", {}).get("Item_Res_Bois", 0)) == 9)
	ok("Les murs du bâtiment arrêtent encore", sim.batiments.tous().any(func(x): return int(x.s.id) == id2 and not x.segments.is_empty()))
	DirAccess.remove_absolute(chemin)


func _mj() -> void:
	titre("Mode MJ : /mj chantier")
	sim.admin.role_pour_tous = "test"
	var j := joueur(1, "Mj", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	ok("État du chantier", sim.admin.executer(j, "/mj chantier").contains("%"))
	sim.admin.executer(j, "/mj chantier avancer 1000")
	ok("Avancer d'une étape", Chantiers.etape_en_cours(s).all(func(k): return Batiments.def(s.modules[k].t).famille == "mur"))
	sim.admin.executer(j, "/mj chantier materiaux")
	ok("Déposer les matériaux qui manquent", Chantiers.manquants(s).is_empty())
	sim.admin.executer(j, "/mj chantier finir")
	ok("Finir", s.type == "batiment")
	sim.admin.role_pour_tous = ""


# ================================================================ chemins des villageois
func _chemins() -> void:
	titre("Villageois : ils contournent les murs et passent par la porte")
	var j := joueur(1, "Maitre", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	_tout_finir(s)
	var derriere := Batiments.vers_monde(s, 2.0, -2.5)        # au nord : la porte est au sud
	var dedans := Batiments.centre_case(s, 1, 0)
	ok("La ligne droite est barrée", not sim.batiments.segment_libre(derriere, dedans))
	var ch := sim.batiments.chemin(derriere, dedans)
	ok("Un chemin existe (par la porte)", ch.size() >= 2, ch.size())
	var v: Dictionary = sim.village.villageois()[0]
	v.pos = m.position_3d(derriere.x, derriere.y)
	v.entrees.clear()
	var arrive := false
	for k in 600:
		var ici := Vector2(v.pos.x, v.pos.z)
		if ici.distance_to(dedans) < 0.8:
			arrive = true
			break
		var r := sim.village._aller(v, {"dir": Vector2.ZERO, "course": false}, dedans, ici, 0.5)
		v.pos = Regles.deplacer(m, R, v.pos, r.dir, false, 1.0, sim.batiments, 0)
	ok("En marchant, il fait le tour et entre", arrive)
	var dehors_loin := Batiments.vers_monde(s, 2.0, 30.0)
	ok("Sans obstacle : tout droit", sim.batiments.chemin(Batiments.vers_monde(s, 2.0, 6.0), dehors_loin).size() == 1)
	v.vill.chantier = [s, 0]
	v.vill.chemin = {"but": dedans, "pts": [], "t": 0.0}
	var ex: Dictionary = sim.village.exporter()
	var vd: Dictionary = ex.villageois[str(v.vill.index)].vill
	ok("Ni chemin ni chantier dans la sauvegarde (pas de copie du chantier)", not vd.has("chemin") and not vd.has("chantier"))


# ================================================================ phase C : plans dessinés
## Une petite maison dessinée : w x d cases de terre, murs de clayonnage, une porte au sud, toit de chaume automatique.
func _plan_simple(w := 2, d := 2) -> Dictionary:
	var mods := []
	for i in w:
		for j in d:
			mods.append({"t": "sol_terre", "i": i, "j": j, "n": 0})
	for i in w:
		mods.append({"t": "mur_clayonnage", "i": i, "j": 0, "n": 0, "c": 0})
		mods.append({"t": "mur_clayonnage_porte" if i == 0 else "mur_clayonnage", "i": i, "j": d - 1, "n": 0, "c": 2})
	for j in d:
		mods.append({"t": "mur_clayonnage", "i": 0, "j": j, "n": 0, "c": 3})
		mods.append({"t": "mur_clayonnage", "i": w - 1, "j": j, "n": 0, "c": 1})
	var q: Dictionary = Batiments.parties_toit({"modules": mods})[0]
	mods.append_array(Batiments.toit_sur(q, Batiments.reglage_toit(q, "toit_chaume"), "pignon_clayonnage"))
	return {"nom": "Ma hutte", "w": w, "d": d, "modules": mods}


func _regles_plans() -> void:
	titre("Plans dessinés : règles partagées (éditeur et serveur)")
	var P := _plan_simple()
	ok("Un plan simple et complet est bâtissable", Batiments.erreurs_plan(P).is_empty(), Batiments.erreurs_plan(P))
	ok("Le toit automatique y est pour quelque chose", P.modules.any(func(m): return m.t == "toit_chaume") and P.modules.any(func(m): return m.t == "pignon_clayonnage"))
	ok("Plan vide : refusé", not Batiments.erreurs_plan({"w": 2, "d": 2, "modules": []}).is_empty())
	ok("Trop grand : refusé", not Batiments.erreurs_plan({"w": 9, "d": 2, "modules": P.modules}).is_empty())
	var sans_porte := P.duplicate(true)
	sans_porte.modules = sans_porte.modules.map(func(m): return m if m.t != "mur_clayonnage_porte" else {"t": "mur_clayonnage", "i": m.i, "j": m.j, "n": 0, "c": m.c})
	ok("Sans porte : refusé", Batiments.erreurs_plan(sans_porte).any(func(e): return str(e).contains("porte")))
	var doublon := P.duplicate(true)
	doublon.modules.append({"t": "mur_bois", "i": 0, "j": 0, "n": 0, "c": 1})
	doublon.modules.append({"t": "mur_bois", "i": 1, "j": 0, "n": 0, "c": 3})     # = le côté est de (0, 0)
	ok("Deux murs sur le même côté (partagé entre deux cases) : refusé", Batiments.erreurs_plan(doublon).any(func(e): return str(e).contains("même endroit")))
	var mur_dans_le_vide := P.duplicate(true)
	mur_dans_le_vide.w = 4
	mur_dans_le_vide.modules.append({"t": "mur_bois", "i": 3, "j": 0, "n": 0, "c": 0})
	ok("Un mur qui ne borde aucun sol : refusé", Batiments.erreurs_plan(mur_dans_le_vide).any(func(e): return str(e).contains("ne borde")))
	var etage := _plan_simple()
	etage.modules = etage.modules.filter(func(m): return not Batiments.def(m.t).famille in ["toit", "pignon"])
	etage.modules.append({"t": "echelle", "i": 1, "j": 0, "n": 0, "c": 0})
	etage.modules = etage.modules.filter(func(m): return not (m.t == "sol_terre" and m.i == 1 and m.j == 0))
	for i in 2:
		for j in 2:
			etage.modules.append({"t": "plancher", "i": i, "j": j, "n": 1})
	ok("Échelle sous un plancher sans trappe : refusé", Batiments.erreurs_plan(etage).any(func(e): return str(e).contains("trappe")))
	etage.modules = etage.modules.map(func(m): return m if not (m.t == "plancher" and m.i == 1 and m.j == 0) else {"t": "trappe", "i": 1, "j": 0, "n": 1})
	ok("Avec une trappe au-dessus : bon", not Batiments.erreurs_plan(etage).any(func(e): return str(e).contains("trappe")), Batiments.erreurs_plan(etage))
	ok("Deux niveaux : il faut le talent Architecture", Batiments.plan_complexe(etage))
	ok("Un niveau de 6 cases : simple", not Batiments.plan_complexe(_plan_simple(3, 2)))
	ok("9 cases : complexe", Batiments.plan_complexe(_plan_simple(3, 3)))
	var sale := {"nom": "x".repeat(80), "w": 2, "d": 2, "modules": [{"t": "sol_terre", "i": "0", "j": 0, "n": 0, "pirate": true}, "n'importe quoi"]}
	var propre := Batiments.plan_propre(sale)
	ok("Un plan venu d'un client est nettoyé", propre.nom.length() == 40 and propre.modules.size() == 1 and not propre.modules[0].has("pirate"))


func _table_architecte() -> void:
	titre("Table d'architecte : dessiner un objet Plan, le poser")
	var j := joueur(1, "Architecte", Vector2(170, 300))
	var A: Dictionary = Donnees.construction.architecte
	ok("Loin de la table : refus", sim.chantiers.dessiner(j, _plan_simple()).contains("table"))
	placer(j, Vector2(float(A.x) + 1.0, float(A.z)))
	ok("Sans toile : refus", sim.chantiers.dessiner(j, _plan_simple()).contains("toile"))
	sim.donner_a(j.inventaire, "Item_Res_Toile", 3)
	ok("Plan complexe sans Architecture : refus", sim.chantiers.dessiner(j, _plan_simple(3, 3)).contains("Architecture"))
	ok("Plan simple : dessiné", sim.chantiers.dessiner(j, _plan_simple()) == "")
	var plans := Inventaire.exemplaires(j.inventaire, "Item_Plan")
	ok("Un objet Plan dans le sac, la toile dépensée", plans.size() == 1 and int(j.inventaire.Item_Res_Toile) == 2)
	ok("Le plan garde son contenu, son auteur et son bilan", plans[0].plan.nom == "Ma hutte" and plans[0].plan.auteur == "Architecte" and plans[0].plan.travail > 0)
	ok("La description le dit", Inventaire.decrire(plans[0]).begins_with("Plan : Ma hutte"))
	j.talents.append("architecture")
	ok("Avec Architecture : plan complexe dessiné", sim.chantiers.dessiner(j, _plan_simple(3, 3)) == "")
	var autre := joueur(2, "Ami", Vector2(float(A.x) - 1.0, float(A.z)))
	var uid := int(plans[0].u)
	sim._action_ext(j, "donner", [2, Donnees.objets.keys().find("Item_Plan"), 1])
	var ref := "u:%d" % int(Inventaire.exemplaires(autre.inventaire, "Item_Plan")[0].u) if not Inventaire.exemplaires(autre.inventaire, "Item_Plan").is_empty() else ""
	ok("Un plan se donne", ref != "")
	if ref == "":
		return
	var p := place_pour(autre, "remise")
	var id_attendu := sim.prochaine_structure
	sim._action_ext(autre, "poser_plan", [ref, p[0], p[1], 2])
	var s: Dictionary = sim.structures.get(id_attendu, {})
	ok("Poser le plan du sac : un chantier du plan dessiné", not s.is_empty() and s.plan == "perso" and s.nom == "Ma hutte" and s.modules.size() == _plan_simple().modules.size())
	ok("Ses lits sont estimés d'après la surface", int(s.get("lits", 0)) >= 1)
	_tout_finir(s)
	ok("Il se bâtit comme les autres", s.type == "batiment" and sim.batiments.tous().any(func(b): return int(b.s.id) == int(s.id) and not b.segments.is_empty()))


func _agrandir() -> void:
	titre("Agrandir un bâtiment (phase B) : on garde le bâti, on ajoute, on démolit")
	var j := joueur(1, "Proprio", Vector2(170, 300))
	var s := _poser(j, "remise")
	if s.is_empty():
		return
	_tout_finir(s)
	# le plan actuel, vu par l'éditeur
	var mods := []
	for m in s.modules:
		var c: Dictionary = {"t": m.t, "i": int(m.i), "j": int(m.j), "n": int(m.n)}
		if m.has("c"):
			c.c = int(m.c)
		if m.has("h"):
			c.h = m.h.duplicate()
		mods.append(c)
	var mur_nord_avant := Batiments.position_module(s, s.modules.filter(func(m): return m.t == "mur_clayonnage" and int(m.c) == 0)[0])
	placer(j, Vector2(float(s.x), float(s.z) + 5))
	var P := {}
	var refus := ""
	var di := 0
	for cote in ["ouest", "est"]:
		di = 1 if cote == "ouest" else 0
		P = _plan_agrandi(mods, cote)
		refus = sim.chantiers.agrandir(j, s, P, di, 0) if Batiments.erreurs_plan(P).is_empty() else "plan"
		if refus == "":
			break
	ok("Le plan agrandi est bâtissable", Batiments.erreurs_plan(P).is_empty(), Batiments.erreurs_plan(P))
	var autre := joueur(2, "Voisin", Vector2(float(s.x) + 1, float(s.z) + 5))
	ok("Pas le bâtiment d'un autre", sim.chantiers.agrandir(autre, s, P, di, 0) != "")
	ok("Agrandir d'une colonne (%s)" % ("ouest" if di == 1 else "est"), refus == "", refus)
	if refus != "":
		return
	ok("Le bâtiment repasse en chantier pour la nouveauté", s.type == "chantier" and int(s.w) == 3)
	var gardes: int = s.modules.filter(func(m): return Batiments.bati(m)).size()
	ok("Ce qui reste est gardé bâti : 4 sols, 6 murs, 4 pans de toit et 2 pignons inchangés", gardes == 16, gardes)
	var mur_nord_apres := Batiments.position_module(s, s.modules.filter(func(m): return m.t == "mur_clayonnage" and int(m.c) == 0 and Batiments.bati(m))[0])
	ok("Le bâti n'a pas bougé dans le monde", mur_nord_avant.distance_to(mur_nord_apres) < 0.01 or mur_nord_avant.distance_to(mur_nord_apres) > 1.99, "%s / %s" % [mur_nord_avant, mur_nord_apres])
	var b0 := sim.batiments.tous().filter(func(b): return int(b.s.id) == int(s.id))
	ok("Les murs bâtis gardés arrêtent toujours", not b0.is_empty() and not b0[0].segments.is_empty())
	ok("Seule la partie neuve du toit est à bâtir (2 pans, 2 pignons)", s.modules.filter(func(m): return Batiments.def(m.t).famille in ["toit", "pignon"] and not Batiments.bati(m)).size() == 4)
	ok("Le mur qui séparait d'avant a disparu (démoli)", s.modules.filter(func(m): return Batiments.def(m.t).famille == "mur").size() == 10)
	ok("Rien n'a changé : refus", sim.chantiers.agrandir(j, s, P, 0, 0).contains("changé"))
	sim.admin.role_pour_tous = "test"
	sim.admin.executer(j, "/mj chantier finir")
	sim.admin.role_pour_tous = ""
	ok("Fini : un bâtiment de 6 x 4 m", s.type == "batiment" and Batiments.emprise(s).is_equal_approx(Vector2(6, 4)))
	res.vider()
	sim.chantiers.dialogue(j, s)
	ok("Le dialogue d'un bâtiment fini propose « Agrandir ou modifier… »", res.dialogue(1).choix.any(func(c): return c.type == "ouvrir_architecte"))
	sim._action_ext(j, "ouvrir_architecte", [int(s.id)])
	ok("…qui ouvre l'éditeur chez le client", res.evenements(1, "architecte").size() == 1)


## La remise (2 x 2) agrandie d'une colonne à l'ouest ou à l'est : le mur de ce côté disparaît, une pièce s'ajoute.
func _plan_agrandi(mods: Array, cote: String) -> Dictionary:
	var P := {"nom": "Remise", "w": 3, "d": 2, "modules": []}
	var decal := 1 if cote == "ouest" else 0
	var c_ouvert := 3 if cote == "ouest" else 1
	var i_neuf := 0 if cote == "ouest" else 2
	for m in mods:
		if Batiments.def(m.t).famille in ["toit", "pignon"]:
			continue
		if Batiments.def(m.t).famille == "mur" and int(m.c) == c_ouvert:
			continue
		var n: Dictionary = m.duplicate()
		n.i = int(m.i) + decal
		P.modules.append(n)
	for jj in 2:
		P.modules.append({"t": "sol_terre", "i": i_neuf, "j": jj, "n": 0})
		P.modules.append({"t": "mur_clayonnage", "i": i_neuf, "j": jj, "n": 0, "c": c_ouvert})
	P.modules.append({"t": "mur_clayonnage", "i": i_neuf, "j": 0, "n": 0, "c": 0})
	P.modules.append({"t": "mur_clayonnage", "i": i_neuf, "j": 1, "n": 0, "c": 2})
	var qt: Dictionary = Batiments.parties_toit(P)[0]
	P.modules.append_array(Batiments.toit_sur(qt, Batiments.reglage_toit(qt, "toit_chaume"), "pignon_clayonnage"))
	return P
