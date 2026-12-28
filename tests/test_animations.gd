extends BaseTest
## Lot 2 (retours du 28/12) : squelette articulé, postures enchaînées, émotes gardées en marchant, gestes de travail.
## Lancer : godot --headless res://tests/test_animations.tscn


func _ready() -> void:
	preparer()
	nom_test = "ANIMATIONS"
	var t0 := Time.get_ticks_msec()
	for f in [_postures, _haut, _gestes, _regard, _codage, _squelette]:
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
