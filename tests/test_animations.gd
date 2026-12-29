extends BaseTest
## Lot 2 (retours du 28/12) : squelette articulé, postures enchaînées, émotes gardées en marchant, gestes de travail.
## Lancer : godot --headless res://tests/test_animations.tscn


func _ready() -> void:
	preparer()
	nom_test = "ANIMATIONS"
	var t0 := Time.get_ticks_msec()
	for f in [_postures, _haut, _gestes, _regard, _codage, _squelette, _clips]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func emote(j: Dictionary, cle: String) -> void:
	sim.temps += 1.0
	sim._action(j, "emote", Simulation.EMOTES.keys().find(cle))


func pas(j: Dictionary, dir: Vector2, course := false) -> void:
	sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
	sim._appliquer_entrees(j)


func passer(j: Dictionary, s: float) -> void:
	sim.temps += s
	sim._appliquer_entrees(j)


func _postures() -> void:
	titre("S'asseoir, s'allonger, se relever")
	var j := joueur(1, "Posture", point_plat_sec(Vector2(150, 300)))
	emote(j, "allonger")
	passer(j, 0.1)
	ok("Debout, s'allonger commence par s'asseoir", j.etat == "assis", j.etat)
	passer(j, Simulation.DUREE_RELEVER)
	passer(j, 0.05)
	ok("…puis on s'allonge", j.etat == "allonge", j.etat)
	sim._action(j, "se_lever", 0)
	passer(j, 0.1)
	ok("Se relever : d'abord assis", j.etat == "assis", j.etat)
	passer(j, Simulation.DUREE_RELEVER)
	passer(j, 0.05)
	ok("…puis debout", j.etat == "repos", j.etat)
	sim.temps += 1.0
	sim._action(j, "s_asseoir", 0)
	emote(j, "allonger")
	passer(j, 0.1)
	passer(j, 0.05)
	ok("Assis, on s'allonge directement", j.etat == "allonge", j.etat)
	sim.temps += 1.0
	sim._action(j, "s_asseoir", 0)
	passer(j, 0.05)
	ok("Allongé, « s'asseoir » redresse", j.etat == "assis", j.etat)
	sim._action(j, "se_lever", 0)
	passer(j, 0.05)
	ok("Assis -> debout", j.etat == "repos", j.etat)
	emote(j, "agenouiller")
	passer(j, 0.05)
	ok("Un genou à terre", j.etat == "agenouille")
	emote(j, "a_genoux")
	passer(j, 0.05)
	ok("À genoux", j.etat == "a_genoux")


func _haut() -> void:
	titre("Bras croisés, mains jointes : gardés en marchant")
	var j := joueur(1, "Bourru", point_plat_sec(Vector2(150, 300)))
	emote(j, "bras_croises")
	passer(j, 0.05)
	ok("Bras croisés, debout", j.haut == "bras_croises" and j.etat == "repos")
	pas(j, Vector2(1, 0))
	ok("On marche bras croisés", j.haut == "bras_croises" and j.etat == "marche", "%s / %s" % [j.haut, j.etat])
	emote(j, "mains_jointes")
	ok("Mains jointes à la place", j.haut == "mains_jointes")
	pas(j, Vector2(1, 0), true)
	ok("Courir décroise les bras", j.haut == "" and j.etat == "course", j.etat)
	emote(j, "bras_croises")
	emote(j, "bras_croises")
	ok("La même émote une 2e fois : on arrête", j.haut == "")
	j.peur_t = sim.temps + 5.0
	pas(j, Vector2(1, 0), true)
	ok("Attaqué il y a peu, courir devient fuir", j.etat == "fuite")


func _gestes() -> void:
	titre("Gestes de travail")
	var R1: Dictionary = Donnees.recettes
	var planche := ""
	var poutre := ""
	for r in R1:
		if R1[r].get("produit", {}).has("Item_Res_Planche"):
			planche = r
		if R1[r].get("produit", {}).has("Item_Res_Poutre"):
			poutre = r
	ok("Planche : on scie", Gestes.de_recette(R1[planche]) == "scie")
	ok("Poutre : on rabote", Gestes.de_recette(R1[poutre]) == "rabot")
	ok("Viande grillée : on cuisine", Gestes.de_recette(R1.viande_grillee) == "cuisine")
	ok("Arbre : la hache ; rocher : la pioche ; buisson : on cueille", Gestes.de_ressource("hache") == "hache" and Gestes.de_ressource("pioche") == "pioche" and Gestes.de_ressource("") == "cueille")
	ok("Mur de pierre de taille : on taille la pierre ; sol de terre : on creuse", Gestes.de_module("mur_pierre_taille") == "taille_pierre" and Gestes.de_module("sol_terre") == "creuse")
	var j := joueur(1, "Scieur", point_plat_sec(Vector2(150, 300)))
	sim._debut_action(j, j.pos.x + 1.0, j.pos.z, "scie")
	j.derniere_action = sim.temps
	passer(j, 1.5)
	ok("Le geste dure (scie : 3 s)", j.etat == "action" and j.geste == "scie")
	ok("Les autres le reçoivent par son code", Gestes.nom(Gestes.code(j) % 64) == "scie")
	pas(j, Vector2(1, 0))
	ok("Marcher l'interrompt", j.etat == "marche")
	sim._debut_action(j, j.pos.x + 1.0, j.pos.z, "arrose")
	j.derniere_action = sim.temps
	passer(j, 3.0)
	ok("Il s'arrête de lui-même", j.etat == "repos")
	for g in Gestes.LISTE:
		if not Gestes.DUREES.has(g):
			ok("Durée de %s" % g, false)


func _regard() -> void:
	titre("Première personne : le corps suit le regard")
	var j := joueur(1, "Guetteuse", point_plat_sec(Vector2(150, 300)))
	sim.regarder(1, 1.2)
	ok("Tourner la tête tourne le corps, sans marcher", absf(float(j.angle) - 1.2) < 0.001)
	pas(j, Vector2(1, 0))
	ok("Marcher de côté ne retourne pas le corps", absf(float(j.angle) - 1.2) < 0.001)
	sim.temps += 3.0
	pas(j, Vector2(1, 0))
	ok("Sans regard envoyé (3e personne, PNJ) : il se tourne vers sa marche", absf(float(j.angle) - PI / 2.0) < 0.001)
	sim.regarder(1, NAN)
	ok("Une valeur invalide est ignorée", is_finite(float(j.angle)))


func _codage() -> void:
	titre("Codage réseau : état, étage, haut du corps")
	var tout := true
	for e in Gestes.ETATS:
		for et in [0, 1, 2, 4]:
			for h in Gestes.HAUTS:
				var c := Gestes.code({"etat": e, "etage": et, "haut": h, "geste": "frappe"})
				var f := PackedFloat32Array([c])
				var r := int(f[0])
				var attendu: int = Gestes.BASE if e == "action" else Gestes.ETATS[e]
				tout = tout and r % 64 == attendu and (r / 64) % 16 == et and r / 1024 == Gestes.HAUTS[h]
	ok("Chaque état se retrouve intact (étage 4 du chemin de ronde compris)", tout)
	ok("Assez de codes pour les gestes", Gestes.BASE + Gestes.LISTE.size() <= 64, str(Gestes.BASE + Gestes.LISTE.size()))


func _squelette() -> void:
	titre("Squelette articulé")
	var p := Personnage.creer("voyageur", "")
	add_child(p)
	ok("Coudes et genoux", p.avant_bras_d != null and p.avant_bras_g != null and p.tibia_d != null and p.tibia_g != null)
	ok("Un membre garde sa longueur (12 px)", absf(p.tibia_d.position.y + 6.0 * Personnage.PX) < 0.0001)
	p.etat = Personnage.ETAT_ASSIS
	p._process(0.05)
	var h1 := p.corps.position.y
	for k in 60:
		p._process(0.05)
	ok("S'asseoir est un mouvement (on descend peu à peu)", h1 > 9.0 * Personnage.PX and p.corps.position.y < 3.0 * Personnage.PX, "%.2f -> %.2f" % [h1, p.corps.position.y])
	ok("Les yeux descendent avec la posture", p.yeux().y < 1.15 and p.yeux().y > 0.7, "%.2f m" % p.yeux().y)
	# les pieds ne s'enfoncent pas dans le sol, quelle que soit la pose
	var pire := 0.0
	var ou := ""
	for e in range(0, Gestes.BASE + Gestes.LISTE.size()):
		if e in [3, Personnage.ETAT_NAGE, Personnage.ETAT_SAUT, Personnage.ETAT_MONTE, Personnage.ETAT_RAME] or (e > Personnage.ETAT_RAME and e < Gestes.BASE):
			continue
		p.etat = e
		for k in 40:
			p._process(0.05)
			for t in [p.tibia_d, p.tibia_g]:
				var bas: float = (t.global_transform * (Vector3(0, -6, 0) * Personnage.PX)).y
				if bas < pire:
					pire = bas
					ou = "état %d %s" % [e, Gestes.nom(e)]
	ok("Les pieds restent au-dessus du sol (à 8 cm près)", pire > -0.08, "%.3f m (%s)" % [pire, ou])
	for g in Accessoires.DESCRIPTION:
		if not g in Gestes.LISTE:
			ok("Accessoire d'un geste connu : %s" % g, false)
	p.queue_free()


func _clips() -> void:
	titre("Animations de Quaternius sur le corps universel")
	ok("Le fichier se lit", Clips.disponible() and Clips.L.size() > 20 and Clips.os.size() == 22, "%d animations, %d os" % [Clips.L.size(), Clips.os.size()])
	ok("Au pas : cadence du pas ; à 6 m/s : le trot", Clips.allure(1.2).y < 0.01 and Clips.allure(6.2).y > 0.9 and Clips.allure(3.4).x < 1.3, "%s %s %s" % [Clips.allure(1.2), Clips.allure(3.4), Clips.allure(6.2)])
	var p := Personnage.creer(Apparence.encoder(Apparence.defaut("m"), {}), "")
	add_child(p)
	ok("Ce corps sait les jouer", p._sq != null and p._sq.sait_mimer())
	var pied := func(c: String) -> Vector3: return p._sq._S * p._sq.sq.get_bone_global_pose(p._sq.sq.find_bone("ball_" + c)).origin
	# en marchant à 1,4 m/s, le pied posé ne glisse presque pas sur le sol
	p.etat = Personnage.ETAT_MARCHE
	for k in 60:
		p.position.z += 1.4 * 0.02
		p._process(0.02)
	ok("L'animation remplace la pose du jeu", not p._plan.is_empty() and p._plan[0][0] == "marche", str(p._plan))
	var glisse := 0.0
	var pose := 0
	var avant := {"l": pied.call("l") + p.position, "r": pied.call("r") + p.position}
	for k in 100:
		p.position.z += 1.4 * 0.02
		p._process(0.02)
		var bas := "l" if (pied.call("l") as Vector3).y < (pied.call("r") as Vector3).y else "r"
		for c in ["l", "r"]:
			var ici: Vector3 = pied.call(c) + p.position
			if c == bas and ici.y < 0.05:
				glisse += absf(ici.z - avant[c].z)
				pose += 1
			avant[c] = ici
	ok("Le pied posé ne glisse pas (moins de 40 % du chemin)", pose > 40 and glisse / (pose * 1.4 * 0.02) < 0.4, "%.0f %%" % (100.0 * glisse / maxf(pose * 1.4 * 0.02, 0.001)))
	# aucune secousse en passant d'un mouvement à l'autre
	var pire := 0.0
	var main := func() -> Vector3: return p._sq._S * p._sq.sq.get_bone_global_pose(p._sq._os.main_d).origin
	for e in [Personnage.ETAT_REPOS, Personnage.ETAT_ASSIS, Personnage.ETAT_REPOS, Personnage.ETAT_DANSE, Personnage.ETAT_ALLONGE, Personnage.ETAT_REPOS, Gestes.BASE + 2, Personnage.ETAT_REPOS]:
		p.etat = e
		for k in 40:
			var q: Vector3 = main.call()
			p._process(0.02)
			pire = maxf(pire, q.distance_to(main.call()))
	ok("Pas de saut d'une posture à l'autre", pire < 0.35, "%.0f cm au plus en 1/50 s" % (pire * 100.0))
	p.tenir("Item_Out_HachePierre")
	p.etat = Gestes.BASE + 2
	for k in 40:
		p._process(0.02)
	var outil: Vector3 = p.global_transform.affine_inverse() * p._outil.global_position
	ok("La hache reste dans la main", outil.distance_to(main.call()) < 0.22, "%.0f cm" % (outil.distance_to(main.call()) * 100.0))
	var t := Time.get_ticks_usec()
	p.etat = Personnage.ETAT_MARCHE
	for k in 200:
		p.position.z += 0.05
		p._process(0.02)
	var us := (Time.get_ticks_usec() - t) / 200.0
	ok("Moins d'un demi-millième de seconde par personnage", us < 500.0, "%.0f millionièmes" % us)
	p.queue_free()
	CorpsAleas.universel = false
	var vieux := Personnage.creer(Apparence.encoder(Apparence.defaut("f"), {}), "")
	add_child(vieux)
	vieux._process(0.05)
	ok("Le premier corps garde nos poses", vieux._sq != null and not vieux._sq.sait_mimer())
	CorpsAleas.universel = true
	vieux.queue_free()
