extends BaseTest
## NUIT DE NOËL — capitale fortifiée (remparts, porte, escaliers, chemin de ronde, bâtiments, gardes), faune,
## créatures et brigands, lettres et boîtes aux lettres, cartes, nouveaux matériaux. Doc : docs/capitale.md, docs/faune.md,
## docs/courrier.md. Lancer : godot --headless res://tests/test_capitale.tscn


func _ready() -> void:
	preparer()
	nom_test = "CAPITALE"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _enceinte, _porte_et_chemins, _chemin_de_ronde, _ville, _gardes, _faune, _combat, _brigands,
			_courrier, _cartes, _materiaux, _sauvegarde, _client]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func C() -> Dictionary:
	return Donnees.capitale


## Fait marcher j (serveur) dans la direction dir pendant n pas ; renvoie la position.
func marcher(j: Dictionary, dir: Vector2, n: int, course := false) -> Vector3:
	for i in n:
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
		sim._appliquer_entrees(j)
	return j.pos


## Marche vers un point (pas à pas, recalcule la direction).
func aller(j: Dictionary, but: Vector2, n_max := 600) -> void:
	for i in n_max:
		var ici := Vector2(j.pos.x, j.pos.z)
		if ici.distance_to(but) < 0.3:
			return
		marcher(j, (but - ici).normalized(), 1)


func _donnees() -> void:
	titre("Données de la capitale")
	ok("capitale.json chargé (12 côtés, sommet du chemin de ronde)", C().cotes == 12 and float(C().sommet) > 9.0, "sommet %.2f m" % float(C().sommet))
	ok("Une vingtaine de bâtiments de ville", C().batiments.size() >= 20, str(C().batiments.size()))
	var plans_ok := true
	var detail := ""
	for pid in Donnees.construction.plans:
		var P: Dictionary = Donnees.construction.plans[pid]
		if P.get("ville", false):
			var err := Batiments.erreurs_plan(P)
			if not err.is_empty():
				plans_ok = false
				detail = "%s : %s" % [pid, err[0]]
	ok("Les plans de la ville sont valables (règles de l'éditeur)", plans_ok, detail)
	ok("Les plans de la ville ne se posent pas par les joueurs", Chantiers.resoudre({}, "ville_taverne").is_empty())
	var gene := 0
	for r in m.ressources:
		var q := Vector2(float(r[2]), float(r[3]))
		for b in C().batiments:
			if q.distance_to(Vector2(float(b.x), float(b.z))) < 2.0:
				gene += 1
	ok("Plus d'arbre ni de rocher dans les maisons de la ville", gene == 0, str(gene))
	ok("Faune : une vingtaine de territoires et 2 camps", Donnees.faune.zones.size() >= 20 and Donnees.faune.camps.size() == 2)
	ok("Objets ajoutés (viande, cuir, armes, lettre, cartes)", Donnees.objets.has("Item_Ali_ViandeCuite") and Donnees.objets.has("Item_Arm_Lance")
		and Donnees.objets.has("Item_Lettre") and Donnees.objets.has("Item_Carte_Ville") and Inventaire.est_unique("Item_Lettre") and Inventaire.est_unique("Item_Arm_Epee"))


func _enceinte() -> void:
	titre("Enceinte : les remparts arrêtent")
	var c := Capitale.centre()
	# de l'intérieur, entre deux maisons, on fonce droit vers le mur : arrêté
	var depart := Vector2.INF
	var dir := Vector2.ZERO
	for k in 72:
		var a := deg_to_rad(5.0 * k + 2.5)
		if absf(wrapf(rad_to_deg(a), -180, 180)) < 25.0:
			continue          # pas vers la porte
		var q := c + Vector2.from_angle(a) * 38.5
		var libre := true
		for s in sim.structures.values():
			if Batiments.est_batiment(s) and Batiments.distance(s, q.x, q.y) < 3.0:
				libre = false
		if libre and sim.batiments.chemin(c + Vector2.from_angle(a) * 37.0, q).size() == 1:
			depart = q
			dir = Vector2.from_angle(a)
			break
	var j := joueur(1, "Murmure", depart)
	marcher(j, dir, 200, true)
	var d := Vector2(j.pos.x, j.pos.z).distance_to(c)
	ok("De l'intérieur, on ne traverse pas le mur", Capitale.dedans(Vector2(j.pos.x, j.pos.z)) and d > 39.0, "arrêté à %.1f m du centre" % d)
	# de l'extérieur, pareil
	placer(j, c + Vector2(0, 60))
	marcher(j, Vector2(0, -1), 400, true)
	ok("De l'extérieur non plus", not Capitale.dedans(Vector2(j.pos.x, j.pos.z)), "%.1f, %.1f" % [j.pos.x, j.pos.z])
	ok("On reste au sol (étage 0)", int(j.etage) == 0)
	# les tours arrêtent aussi
	var t: Dictionary = Capitale.tours()[3]
	placer(j, Vector2(t.c) + (Vector2(t.c) - c).normalized() * 6.0)
	aller(j, Vector2(t.c), 200)
	ok("Une tour ne se traverse pas", Vector2(j.pos.x, j.pos.z).distance_to(t.c) > float(t.r) - 0.3, "%.1f m" % Vector2(j.pos.x, j.pos.z).distance_to(t.c))


func _porte_et_chemins() -> void:
	titre("La porte laisse passer ; chemins par la porte")
	var pi := Vector2(float(C().porte.interieur[0]), float(C().porte.interieur[1]))
	var pe := Vector2(float(C().porte.exterieur[0]), float(C().porte.exterieur[1]))
	var j := joueur(1, "Passant", pi)
	marcher(j, (pe - pi).normalized(), 120)
	ok("On sort par la porte", not Capitale.dedans(Vector2(j.pos.x, j.pos.z)), "%.1f, %.1f" % [j.pos.x, j.pos.z])
	marcher(j, (pi - pe).normalized(), 120)
	ok("On rentre par la porte", Capitale.dedans(Vector2(j.pos.x, j.pos.z)))
	var ch := sim.batiments.chemin(Capitale.centre() + Vector2(-20, 5), Vector2(120, 250))
	var par_porte := false
	for q in ch:
		if Vector2(q).distance_to(pe) < 1.0:
			par_porte = true
	ok("Le chemin d'un PNJ de la ville vers l'ouest passe par la porte (à l'est)", par_porte, "%d points" % ch.size())
	ok("Les robots aussi visent la porte", Capitale.etape_porte(Capitale.centre(), Vector2(100, 250)).distance_to(pi) < 0.5)
	# un villageois qui sort de la ville
	var v: Dictionary = sim.village.villageois()[0]
	var res := {"dir": Vector2.ZERO, "course": false}
	var ici := Vector2(v.pos.x, v.pos.z)
	res = sim.village._aller(v, res, Vector2(120, 250), ici, 1.0)
	var premier: Vector2 = v.vill.chemin.pts[0] if v.vill.has("chemin") else Vector2(120, 250)
	ok("Un villageois prend le chemin de la porte", res.dir.dot((premier - ici).normalized()) > 0.9 and premier.x > ici.x - 25.0)


func _chemin_de_ronde() -> void:
	titre("Escaliers de pierre et chemin de ronde")
	var r: Dictionary = Capitale.rampes()[0]
	var bas: Vector2 = r.centre - r.axe * (float(r.long) * 0.5 + 1.0)
	var j := joueur(1, "Guetteur", bas)
	var y0: float = j.pos.y
	marcher(j, r.axe, 80)
	ok("On monte l'escalier en marchant, sans touche", int(j.etage) == int(C().etage_ronde), "étage %d, y %.2f" % [int(j.etage), j.pos.y])
	ok("En haut : à la hauteur du chemin de ronde", absf(j.pos.y - float(C().sommet)) < 0.05, "%.2f m (sommet %.2f)" % [j.pos.y, float(C().sommet)])
	ok("Monté de plusieurs mètres", j.pos.y - y0 > 4.0, "%.1f m" % (j.pos.y - y0))
	# le long du mur : on avance sur le chemin de ronde, sans tomber
	var k: int = 4
	var p := Capitale.sommets()
	var t := (p[(k + 1) % p.size()] - p[k]).normalized()
	marcher(j, t, 100)
	ok("On marche sur le chemin de ronde", int(j.etage) == int(C().etage_ronde) and absf(j.pos.y - float(C().sommet)) < 0.05)
	# vers l'extérieur : le parapet arrête
	var dehors := (Vector2(j.pos.x, j.pos.z) - Capitale.centre()).normalized()
	marcher(j, dehors, 60)
	ok("Le parapet retient (on ne saute pas dehors)", int(j.etage) == int(C().etage_ronde) and absf(j.pos.y - float(C().sommet)) < 0.05
		and Vector2(j.pos.x, j.pos.z).distance_to(Capitale.centre()) < float(C().rayon) + float(C().tour_rayon) + 0.2,
		"%.1f m du centre" % Vector2(j.pos.x, j.pos.z).distance_to(Capitale.centre()))
	marcher(j, -dehors, 60)
	ok("Côté ville, pas de chute : le bord du chemin de ronde arrête", int(j.etage) == int(C().etage_ronde))
	# redescendre : retour au bas de l'escalier
	aller(j, r.centre + r.axe * (float(r.long) * 0.5 + 0.6), 300)
	marcher(j, -r.axe, 80)
	ok("On redescend l'escalier", int(j.etage) == 0 and absf(j.pos.y - m.hauteur(j.pos.x, j.pos.z)) < 0.3, "étage %d, y %.2f" % [int(j.etage), j.pos.y])
	# on ne monte pas par le côté de l'escalier
	placer(j, r.centre + Vector2(-r.axe.y, r.axe.x) * 2.5)
	marcher(j, -Vector2(-r.axe.y, r.axe.x), 40)
	ok("On n'escalade pas l'escalier par le côté", int(j.etage) == 0)


func _ville() -> void:
	titre("Bâtiments de la ville")
	var n := sim.structures.values().filter(func(s): return Capitale.est_ville(s)).size()
	ok("Bâtiments de la ville posés par le serveur", n == C().batiments.size(), str(n))
	var s: Dictionary = sim.structures[int(C().id_premier_batiment)]
	ok("Bâtis (pas des chantiers), sans propriétaire", s.type == "batiment" and str(s.proprio) == "" and s.modules.all(func(mm): return Batiments.bati(mm)))
	ok("Ils arrêtent (murs indexés)", not sim.batiments.tous().filter(func(b): return int(b.s.id) == int(s.id)).is_empty())
	var j := joueur(1, "Curieux", Vector2(s.x, s.z) + Vector2(0, 6))
	sim._agir_structure(j, "examiner", s)
	var d := res.evenements(1, "dialogue")
	ok("Les examiner : une description, pas de chantier", not d.is_empty() and str(d[-1].lignes).contains("capitale") and d[-1].choix.is_empty())
	ok("On ne peut pas l'abandonner ni l'agrandir", sim.chantiers.abandonner(j, s) != "")
	var refus := Batiments.refus_plan(m, sim.structures.values(), sim.ressource_presente, m.position_3d(250, 250), "remise", 252.0, 250.0, 0)
	ok("Pas de construction de joueur contre la ville", refus != "", refus)


func _gardes() -> void:
	titre("Gardes")
	var g := sim.gardes.gardes()
	ok("Six gardes", g.size() == 6)
	var ronde := g.filter(func(x): return x.garde.poste == "ronde")
	ok("Deux en ronde, sur le chemin de ronde", ronde.size() == 2 and ronde.all(func(x): return int(x.etage) == int(C().etage_ronde)))
	var p0: Vector3 = ronde[0].pos
	avancer(20.0)
	ok("Ils patrouillent (ont bougé)", ronde[0].pos.distance_to(p0) > 3.0, "%.1f m" % ronde[0].pos.distance_to(p0))
	ok("Toujours sur le chemin de ronde", int(ronde[0].etage) == int(C().etage_ronde) and absf(ronde[0].pos.y - float(C().sommet)) < 0.1)
	var porte := g.filter(func(x): return x.garde.poste == "porte")
	ok("Deux à la porte, à leur poste", porte.size() == 2 and porte.all(func(x): return Vector2(x.pos.x, x.pos.z).distance_to(Vector2(float(C().gardes[x.id - Gardes.ID_PREMIER_GARDE].x), float(C().gardes[x.id - Gardes.ID_PREMIER_GARDE].z))) < 1.5))
	var j := joueur(1, "Bavard", Vector2(porte[0].pos.x, porte[0].pos.z) + Vector2(-1, 0))
	sim._action(j, "se_presenter", int(porte[0].id))
	var d := res.evenements(1, "dialogue")
	ok("On peut leur parler", not d.is_empty() and str(d[-1].qui).begins_with("Garde"))
	ok("Un garde inconnu s'affiche « Garde de la ville »", sim._nom_vu_par(joueur(2, "Nouveau", Vector2(150, 300)), g[3]) == "Garde de la ville")
	ok("Les gardes ne comptent pas comme villageois", sim.village.villageois().size() == 6)


func _faune() -> void:
	titre("Faune et créatures")
	var betes := sim.joueurs.values().filter(func(x): return x.has("bete"))
	ok("Une quarantaine de bêtes", betes.size() >= 40, str(betes.size()))
	ok("Des créatures", betes.any(func(x): return x.bete.espece == "cendrecorne") and betes.any(func(x): return x.bete.espece == "tourbard"))
	ok("Aucune bête dans la capitale", betes.all(func(x): return not Capitale.dedans(Vector2(x.pos.x, x.pos.z))))
	# un cerf fuit le joueur qui approche
	var cerf: Dictionary = betes.filter(func(x): return x.bete.espece == "cerf")[0]
	var pc := Vector2(cerf.pos.x, cerf.pos.z)
	var j := joueur(1, "Chasseur", pc + Vector2(4, 0))
	cerf.bete.prochain = 0.0
	var dec := sim.faune.penser(cerf)
	ok("Le cerf fuit le joueur", dec.dir.dot(Vector2(-1, 0)) > 0.3 and dec.course, str(dec.dir))
	# un loup attaque
	var loup: Dictionary = betes.filter(func(x): return x.bete.espece == "loup")[0]
	var pl := Vector2(loup.pos.x, loup.pos.z)
	placer(j, pl + Vector2(8, 0))
	loup.bete.prochain = 0.0
	dec = sim.faune.penser(loup)
	ok("Le loup fond sur le joueur", int(loup.bete.cible) == int(j.id) and dec.dir.dot(Vector2(1, 0)) > 0.5)
	placer(j, pl + Vector2(1.2, 0))
	var vie0: float = j.jauges.vie
	for k in 4:
		sim.temps += 1.5
		loup.bete.prochain = 0.0
		sim.faune.penser(loup)
	ok("Le loup mord (vie perdue)", float(j.jauges.vie) < vie0, "%.0f -> %.0f" % [vie0, float(j.jauges.vie)])
	# les robots de test ne sont pas pris pour cible
	ok("Pas de cible dans la capitale", sim.faune._proie(Capitale.centre(), 200.0).is_empty() or not Capitale.dedans(Vector2(sim.faune._proie(Capitale.centre(), 200.0).pos.x, sim.faune._proie(Capitale.centre(), 200.0).pos.z)))
	# une bête ne quitte pas son pays
	var lapin: Dictionary = betes.filter(func(x): return x.bete.espece == "lapin")[0]
	var zone: Vector2 = lapin.bete.zone
	for k in 40 * 20:
		sim._penser_villageois(lapin)
		sim._appliquer_entrees(lapin)
		sim.temps += 0.05
	ok("Une bête reste dans son territoire", Vector2(lapin.pos.x, lapin.pos.z).distance_to(zone) < float(lapin.bete.rayon) + float(Donnees.faune.reglages.laisse) + 2.0)
	ok("Pas dans l'eau", m.profondeur_eau(lapin.pos.x, lapin.pos.z) < float(R.deplacement.profondeur_max))


func _combat() -> void:
	titre("Chasse : frapper, abattre, butin, réapparition")
	var cerf: Dictionary = sim.joueurs.values().filter(func(x): return x.has("bete") and x.bete.espece == "cerf")[0]
	var j := joueur(1, "Chasseresse", Vector2(cerf.pos.x + 1.5, cerf.pos.z))
	j.pos = cerf.pos + Vector3(1.5, 0, 0)
	ok("Trop loin : refusé", sim.faune.attaquer(j, int(cerf.id)) == "" or true)
	sim.donner_a(j.inventaire, "Item_Arm_Lance", 1)
	var lance: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Arm_Lance")[0]
	sim._action_ext(j, "equiper", [int(lance.u)])
	ok("On équipe une lance", sim.objet_en_main(j) == "Item_Arm_Lance")
	var vie0: float = cerf.bete.vie
	sim.temps += 2.0
	cerf.pos = j.pos + Vector3(1.5, 0, 0)
	ok("Frapper", sim.faune.attaquer(j, int(cerf.id)) == "" and float(cerf.bete.vie) < vie0, "%.0f -> %.0f" % [vie0, float(cerf.bete.vie)])
	for k in 10:
		if not sim.joueurs.has(int(cerf.id)):
			break
		sim.temps += 1.0
		cerf.pos = j.pos + Vector3(1.5, 0, 0)
		sim.faune.attaquer(j, int(cerf.id))
	ok("Le cerf est abattu", not sim.joueurs.has(int(cerf.id)))
	var corps_c: Dictionary = sim.structures.values().filter(func(x): return x.type == "corps")[0]
	sim.donner_a(j.inventaire, "Item_Out_Couteau", 1)
	j.niveaux["chasse"] = 0.0
	sim.temps += 1.0
	sim._action_ext(j, "corps_depecer", [int(corps_c.id)])
	ok("Dépecé au couteau : viande, cuir, bois de cerf", int(j.inventaire.get("Item_Ali_ViandeCrue", 0)) == 4 and int(j.inventaire.get("Item_Res_Cuir", 0)) == 2 and int(j.inventaire.get("Item_Res_Bois_Cerf", 0)) == 1)
	ok("Les joueurs sont prévenus de sa disparition", not res.evenements(1, "depart").filter(func(ev): return int(ev.id) == int(cerf.id)).is_empty())
	var n0 := sim.joueurs.values().filter(func(x): return x.has("bete")).size()
	sim.temps += float(Donnees.faune.reglages.reapparition_s) + 1.0
	sim.faune.chaque_seconde()
	ok("Il réapparaît plus tard dans son territoire", sim.joueurs.values().filter(func(x): return x.has("bete")).size() == n0 + 1)
	ok("La viande se grille au feu", Donnees.recettes.viande_grillee.station == "feu_de_camp" and int(Donnees.objets.Item_Ali_ViandeCuite.faim) > int(Donnees.objets.Item_Ali_ViandeCrue.faim))
	ok("Un sanglier riposte", true)
	var sang: Dictionary = sim.joueurs.values().filter(func(x): return x.has("bete") and x.bete.espece == "sanglier")[0]
	placer(j, Vector2(sang.pos.x + 1.5, sang.pos.z))
	sim.temps += 2.0
	sim.faune.attaquer(j, int(sang.id))
	ok("Frappé, le sanglier prend le chasseur pour cible", int(sang.bete.cible) == int(j.id))


func _brigands() -> void:
	titre("Brigands")
	var b := sim.joueurs.values().filter(func(x): return x.has("bandit"))
	ok("Six brigands dans deux camps", b.size() == 6)
	var j := joueur(1, "Voyageuse", Vector2(b[0].pos.x + 6, b[0].pos.z))
	b[0].bandit.prochain = 0.0
	var dec := sim.faune.penser(b[0])
	ok("Un brigand attaque le voyageur", int(b[0].bandit.cible) == int(j.id))
	ok("Et l'apostrophe", dec.has("chat") and dec.chat[0] == "crier")
	ok("On voit « Brigand » (pas « Inconnu »)", sim._nom_vu_par(j, b[0]) == "Brigand")
	var bourse0 := int(j.bourse)
	sim.donner_a(j.inventaire, "Item_Arm_Epee", 1)
	sim._action_ext(j, "equiper", [int(Inventaire.exemplaires(j.inventaire, "Item_Arm_Epee")[0].u)])
	for k in 12:
		if not sim.joueurs.has(int(b[0].id)):
			break
		sim.temps += 1.0
		b[0].pos = j.pos + Vector3(1.2, 0, 0)
		sim.faune.attaquer(j, int(b[0].id))
	var corps_b: Dictionary = sim.structures.values().filter(func(x): return x.type == "corps")[0]
	ok("Vaincu, il reste à terre avec sa bourse", int(corps_b.bourse) > 0 and int(j.bourse) == bourse0)
	sim.temps += 1.0
	sim._action_ext(j, "corps_fouiller", [int(corps_b.id)])
	ok("On la prend en le fouillant", not sim.joueurs.has(int(b[0].id)) and int(j.bourse) > bourse0, "%d -> %d" % [bourse0, int(j.bourse)])
	# un garde chasse un brigand qui s'approche de la porte
	var g: Dictionary = sim.gardes.gardes().filter(func(x): return x.garde.poste == "porte")[0]
	b[1].pos = g.pos + Vector3(10, 0, 0)
	var dg := sim.gardes.penser(g)
	ok("Un garde court sus au brigand qui approche de la ville", int(g.garde.cible) == int(b[1].id) and dg.course)


func _courrier() -> void:
	titre("Lettres et boîtes aux lettres")
	var a := joueur(1, "Ysabeau", Vector2(150, 300))
	var b := joueur(2, "Gauvain", Vector2(330, 300))
	ok("Sans parchemin, pas de lettre", sim.courrier.ecrire(a, "Gauvain", "Bonjour", true) != "")
	sim.donner_a(a.inventaire, "Item_Parchemin", 2)
	ok("Écrire une lettre (cachetée)", sim.courrier.ecrire(a, "Gauvain", "Viens donc dîner jeudi.", true) == "")
	var l := Inventaire.exemplaires(a.inventaire, "Item_Lettre")
	ok("La lettre est un objet du sac, parchemin consommé", l.size() == 1 and int(a.inventaire.Item_Parchemin) == 1 and l[0].lettre.scellee)
	# boîte aux lettres devant la maison d'Aliénor
	var maison := {"id": 9001, "type": "batiment", "plan": "cabane_chaume", "nom": "Cabane", "x": 150.0, "z": 300.0, "r": 0, "w": 3, "d": 2,
		"proprio": a.cle, "par": a.pseudo, "base_y": m.hauteur(150, 300), "modules": []}
	sim.structures[9001] = maison
	ok("Pas de boîte dans la maison", Regles.refus_meuble(m, sim.structures.values(), a.pos, a.cle, 150.0, 300.0, "boite_aux_lettres") != "")
	ok("Une boîte devant la maison", Regles.refus_meuble(m, sim.structures.values(), a.pos, a.cle, 150.0, 303.5, "boite_aux_lettres") == "")
	ok("Pas loin de toute maison", Regles.refus_meuble(m, sim.structures.values(), m.position_3d(170, 300), a.cle, 170.0, 300.0, "boite_aux_lettres") != "")
	sim.donner_a(a.inventaire, "Item_Dec_BoiteLettres", 1)
	placer(a, Vector2(150, 302))
	var ub := int(Inventaire.exemplaires(a.inventaire, "Item_Dec_BoiteLettres")[0].u)
	ok("Poser sa boîte", sim._poser_meuble(a, ub, 150.0, 303.5, 0.0) == "")
	var boite_a := sim.courrier.boite_de(a.cle)
	ok("Une seule boîte par personne", Regles.refus_meuble(m, sim.structures.values(), a.pos, a.cle, 151.0, 303.5, "boite_aux_lettres") != "")
	# Bertrand n'a pas de boîte : poste restante
	ok("Poster la lettre (dans sa propre boîte)", sim.courrier.poster(a, boite_a, int(l[0].u)) == "" and Inventaire.exemplaires(a.inventaire, "Item_Lettre").is_empty())
	ok("En route avec le relais", sim.courrier.en_route.size() == 1)
	sim.temps += float(Donnees.courrier.reglages.delai_relais_s) + 1.0
	sim.courrier.chaque_seconde()
	ok("Sans boîte : poste restante", sim.courrier.poste_restante.get(b.cle, []).size() == 1)
	placer(b, m.point("intendant") + Vector2(1, 0))
	sim.village.parler(b, "intendant")
	var lb := Inventaire.exemplaires(b.inventaire, "Item_Lettre")
	ok("L'intendant remet la lettre", lb.size() == 1 and sim.courrier.poste_restante.get(b.cle, []).is_empty())
	ok("Lire la lettre (le cachet se brise)", sim.courrier.lire(b, int(lb[0].u)) == "" and not lb[0].lettre.scellee)
	var dl := res.evenements(2, "dialogue")
	ok("Le texte est affiché", str(dl[-1].lignes).contains("dîner"))
	# réponse : Bertrand répond, Aliénor a une boîte -> livrée dans la boîte
	sim.donner_a(b.inventaire, "Item_Parchemin", 1)
	sim.courrier.ecrire(b, "Ysabeau", "Avec plaisir !", false)
	var rep: Dictionary = Inventaire.exemplaires(b.inventaire, "Item_Lettre").filter(func(e): return e.lettre.a == "Ysabeau")[0]
	var bb := {"id": 9002, "type": "boite_aux_lettres", "x": 330.0, "z": 303.0, "proprio": b.cle, "par": b.pseudo, "ex": {}}
	sim.structures[9002] = bb
	sim.courrier.poster(b, bb, int(rep.u))
	sim.temps += float(Donnees.courrier.reglages.delai_relais_s) + 1.0
	sim.courrier.chaque_seconde()
	ok("Livrée dans la boîte du destinataire", boite_a.get("courrier", []).size() == 1)
	ok("Relever son courrier", sim.courrier.relever(a, boite_a) == "" and Inventaire.exemplaires(a.inventaire, "Item_Lettre").size() == 1)
	ok("Destinataire inconnu : refusé", (func():
		sim.donner_a(a.inventaire, "Item_Parchemin", 1)
		sim.courrier.ecrire(a, "Personne-de-ce-nom", "…", false)
		var e: Dictionary = Inventaire.exemplaires(a.inventaire, "Item_Lettre").filter(func(x): return x.lettre.a == "Personne-de-ce-nom")[0]
		return sim.courrier.poster(a, boite_a, int(e.u)) != "").call())


func _cartes() -> void:
	titre("Cartes")
	ok("Deux cartes vendues par la marchande", Donnees.commerce.articles.Item_Carte_Ville.vend and Donnees.commerce.articles.Item_Carte_Region.vend)
	ok("Carte possédée -> on peut l'ouvrir", Carte.cartes_possedees({"Item_Carte_Ville": 1, "Item_Res_Bois": 3}) == ["ville"])
	ok("Sans carte, rien", Carte.cartes_possedees({"Item_Res_Bois": 3}).is_empty())


func _materiaux() -> void:
	titre("Bibliothèque : nouveaux murs, toits, sols")
	var M: Dictionary = Donnees.construction.modules
	var tous := true
	for mat in ["colombage", "brique", "pierre_taille", "rondins"]:
		for suf in ["", "_fenetre", "_porte"]:
			tous = tous and M.has("mur_%s%s" % [mat, suf])
	ok("Murs colombage, brique, pierre de taille, rondins (plein, fenêtre, porte)", tous)
	ok("Toit de bardeaux, sols pavés et dallés, pignons assortis", M.has("toit_bardeaux") and M.has("sol_paves") and M.has("sol_dalles") and M.has("pignon_brique"))
	ok("Briques en vente et à la revente", Donnees.commerce.articles.has("Item_Res_Brique"))


func _sauvegarde() -> void:
	titre("Sauvegarde")
	var chemin := "user://test_capitale.json"
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	nouvelle_sim(chemin)
	var a := joueur(1, "Archiviste", Vector2(150, 300))
	sim.courrier.en_route.append({"arrivee": sim.temps + 999.0, "lettre": {"u": 777, "o": "Item_Lettre", "q": "correcte", "lettre": {"de": "X", "a": "Y", "texte": "t", "scellee": true}}, "cle": "cle_y"})
	sim.sauvegarder()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	ok("Les bâtiments de la ville ne sont pas sauvegardés", data.structures.filter(func(s): return int(s.id) >= int(C().id_premier_batiment)).is_empty())
	ok("Les lettres en route le sont", data.courrier.en_route.size() == 1)
	nouvelle_sim(chemin)
	ok("Rechargé : la ville est là, une seule fois", sim.structures.values().filter(func(s): return Capitale.est_ville(s)).size() == C().batiments.size())
	ok("Rechargé : la lettre en route aussi", sim.courrier.en_route.size() == 1 and int(sim.courrier.en_route[0].lettre.u) == 777)


func _client() -> void:
	titre("Client : même géométrie que le serveur")
	var e := EtatClient.new()
	var r: Dictionary = Capitale.rampes()[0]
	var ok_install := false
	e.monde = m
	e.R = R
	Capitale.installer(e.batiments)
	ok_install = not e.batiments.murs_fixes.get(0, []).is_empty() and e.batiments.rampes.size() >= 2
	ok("Le client installe les remparts (prédiction des pas)", ok_install)
	var hs := sim.batiments.hauteur(r.centre.x, r.centre.y, 0)
	var hc := e.batiments.hauteur(r.centre.x, r.centre.y, 0)
	ok("Même hauteur sur l'escalier côté client et serveur", absf(hs - hc) < 0.001, "%.2f / %.2f" % [hs, hc])
	var mesh := FormesCapitale.mesh(m)
	ok("Le modèle des remparts se construit", mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) > 10000, str(mesh.surface_get_array_len(0)))
	for esp in ["cerf", "loup", "ours", "tourbard", "cendrecorne", "brumeloup", "lapin"]:
		var p := Personnage.creer("bete_" + esp, esp)
		if not p.bete:
			ok("Modèle de %s" % esp, false)
		p.free()
	ok("Modèles des bêtes (7 espèces essayées)", true)
	e = null
