extends BaseTest
## PALIER 4 (partie faite) — réputation par faction et foi. Critères : docs/paliers/palier-4.md
## Lancer : godot --headless res://tests/test_palier4.tscn


func _ready() -> void:
	preparer()
	nom_test = "PALIER4"
	var t0 := Time.get_ticks_msec()
	for f in [_factions, _actions, _arbres_du_village, _priere, _offrandes, _voie, _sauvegarde]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func _autel() -> Vector2:
	var l: Dictionary = Donnees.foi.lieux_sacres.autel_village
	return Vector2(float(l.x), float(l.z))


# ================================================================ factions
func _factions() -> void:
	titre("Réputation par faction, avec oppositions")
	var j := joueur(1, "Neutre", point_plat_sec(Vector2(160, 300)))
	var F: Factions = sim.factions
	var t := F.toutes(j)
	ok("Cinq factions ; hors-la-loi méfiants au départ (−10)", t.size() == 5 and t.hors_la_loi == -10.0 and t.village_gue == 0.0, str(t))
	sim.modifier_reputation(j, 12.0)
	ok("La réputation du village reste celle du palier 1 (recrutement, prix)", j.reputation == 12.0 and F.reputation(j, Factions.VILLAGE) == 12.0)
	ok("Titre : visage familier à 12", F.titre(j, Factions.VILLAGE) == "Visage familier")
	F.modifier(j, "hors_la_loi", 20.0)
	ok("Aider les hors-la-loi fâche la cité (−50 %)", F.reputation(j, "cite_mere") == -10.0, str(F.reputation(j, "cite_mere")))
	ok("…et un peu le village (−25 %)", absf(j.reputation - 7.0) < 0.01, str(j.reputation))
	F.modifier(j, "ordre_veilleurs", 35.0)
	ok("Titre d'une faction (estimé à 35)", F.titre(j, "ordre_veilleurs") == "Estimé")
	ok("Le joueur est prévenu quand son titre change", res.evenements(1, "message").any(func(e): return e.texte.contains("estimé")))
	F.modifier(j, "ordre_veilleurs", 500.0)
	ok("Bornée à 100", F.reputation(j, "ordre_veilleurs") == 100.0)
	sim._envoyer_perso(j)
	ok("Le client reçoit toutes les réputations", res.appels(1, "s_perso").back()[1][0].reputations.size() == 5)


func _actions() -> void:
	titre("Ce qui fait bouger les réputations : vol, commandes, commerce")
	var base := point_plat_sec(Vector2(330, 300))
	var proprio := joueur(1, "Volé", base)
	var voleur := joueur(2, "Voleur", base + Vector2(1, 0))
	var reserve := poser("reserve", base + Vector2(2, 0), proprio)
	sim.donner_a(reserve.contenu, "Item_Res_Bois", 5)
	sim._action_ext(voleur, "retirer", [int(reserve.id), Donnees.objets.keys().find("Item_Res_Bois"), 5])
	ok("Voler : le village t'en veut (−5)…", absf(voleur.reputation - (-5.0 - 0.5)) < 0.01, str(voleur.reputation))
	ok("…les hors-la-loi t'apprécient (+2)", sim.factions.reputation(voleur, "hors_la_loi") == -8.0)
	var j := joueur(3, "Livreur", m.point("intendant") + Vector2(1, 0))
	var c: Dictionary = sim.village.commandes[0]
	sim.donner_a(j.inventaire, c.objet, int(c.qte))
	sim.village.livrer(j, 0)
	ok("Livrer une commande : village et guilde marchande", j.reputation > 0.0 and sim.factions.reputation(j, "guilde_marchande") == 0.5)
	j.bourse = 500
	sim.village.acheter(j, "Item_Ali_Pain", 1)
	sim.village.acheter(j, "Item_Ali_Pain", 1)
	ok("Commercer fait connaître de la guilde (une fois toutes les 2 min)", absf(sim.factions.reputation(j, "guilde_marchande") - 0.8) < 0.01, str(sim.factions.reputation(j, "guilde_marchande")))


func _arbres_du_village() -> void:
	titre("Arbres du village : un avertissement d'abord, puis la sanction ; « Mal vu » seulement sous −10")
	var arbres := m.ressources.filter(func(r): return r[1] in ["pin", "chene"] and Vector2(r[2], r[3]).distance_to(m.point("village")) < float(R.village.rayon_protege) - 2.0)
	ok("Il y a des arbres entre les bornes", arbres.size() >= 3, str(arbres.size()))
	var j := joueur(1, "Bucheron", Vector2(arbres[0][2] + 1.5, arbres[0][3]))
	sim.donner_a(j.inventaire, "Item_Out_HacheFer", 1)
	var abattre := func(r: Array) -> void:
		placer(j, Vector2(r[2] + 1.5, r[3]))
		for k in 10:
			sim.temps += 1.0
			j.jauges.energie = 100.0
			sim._action(j, "recolter", int(r[0]))
	abattre.call(arbres[0])
	ok("Premier arbre : un villageois prévient, sans sanction", j.reputation == 0.0 and res.evenements(1, "message").any(func(e): return e.texte.contains("Pour cette fois")))
	abattre.call(arbres[1])
	ok("Deuxième : −2", j.reputation == -2.0, str(j.reputation))
	ok("…mais encore « Inconnu », pas « Mal vu »", sim.factions.titre(j, Factions.VILLAGE) == "Inconnu")
	j.reputation = -10.0
	abattre.call(arbres[2])
	ok("Sous −10 : « Mal vu »", sim.factions.titre(j, Factions.VILLAGE) == "Mal vu")


# ================================================================ foi
func _priere() -> void:
	titre("Autel : prier une fois par jour de jeu")
	var j := joueur(1, "Pieux", _autel() + Vector2(2.0, 0))
	ok("L'autel répond (dialogue avec choix)", sim.foi.dialogue(j, "autel_village") == "" and res.dialogue(1).choix.any(func(c): return c.type == "prier_choix"))
	res.vider()
	ok("Prier sans voie ni divinité : on choisit qui prier", sim.foi.prier(j, "autel_village") == "" and res.dialogue(1).choix.size() == 10 and res.dialogue(1).choix[0].type == "prier")
	var loin := joueur(2, "Loin", _autel() + Vector2(20, 0))
	ok("Trop loin : refus", sim.foi.prier(loin, "autel_village") != "")
	var karma0: float = j.karma
	ok("Prier Llinden", sim.foi.prier(j, "autel_village", "llinden") == "")
	ok("…compté pour Llinden (compte exact côté serveur)", sim.foi.devotion(j, "llinden") == 1 and sim.foi.devotion(j, "paros") == 0)
	ok("…le joueur voit un titre, pas un chiffre", sim.foi.publique(j).devotion.llinden == "a déjà prié" and not sim.foi.publique(j).has("devotion_exacte"))
	ok("Divinité absente de l'autel : refus", sim.foi.prier(j, "autel_village", "inconnue") != "")
	ok("…donne un peu de karma et l'estime de l'ordre", j.karma > karma0 and sim.factions.reputation(j, "ordre_veilleurs") == 1.0)
	ok("…une bénédiction (sérénité)", sim.foi.active(j, "serenite"))
	ok("…et l'on s'agenouille, mains jointes", j.emote == "a_genoux" and j.haut == "mains_jointes")
	ok("Une seule prière par jour", sim.foi.prier(j, "autel_village", "paros").contains("déjà"))
	matin_suivant()
	ok("Le lendemain, à nouveau", sim.foi.prier(j, "autel_village", "llinden") == "")
	sim.donner_a(j.inventaire, "Item_Res_Toile", 1)
	sim.foi.offrir(j, "autel_village", "Item_Res_Toile")
	ok("Une offrande compte double (toile → Llinden)", sim.foi.devotion(j, "llinden") == 4, sim.foi.devotion(j, "llinden"))
	var autre := joueur(3, "Tiede", _autel() + Vector2(-2.0, 0))
	sim.foi.prier(autre, "autel_village", "llinden")
	var cl := sim.foi.classement("llinden")
	ok("Classement pour les événements : le plus dévot d'abord", cl.size() == 2 and cl[0][0] == "Pieux" and cl[0][1] == 4)
	sim.admin.role_pour_tous = "test"
	ok("/mj foi llinden donne le classement", sim.admin.executer(j, "/mj foi Llinden").contains("Pieux 4"))
	sim.admin.executer(j, "/mj foi paros moi 20")
	ok("/mj foi paros moi 20 : dévot", sim.foi.publique(j).devotion.paros == "dévot")
	sim.admin.role_pour_tous = ""


func _offrandes() -> void:
	titre("Offrandes et bénédictions (effets mécaniques, noms provisoires)")
	var j := joueur(1, "Donateur", _autel() + Vector2(2.0, 0))
	ok("Offrande qui ne convient pas : refus", sim.foi.offrir(j, "autel_village", "Item_Res_Bois") != "")
	ok("Sans l'objet : refus", sim.foi.offrir(j, "autel_village", "Item_Ali_Pain").contains("pas"))
	sim.donner_a(j.inventaire, "Item_Ali_Pain", 1)
	sim.donner_a(j.inventaire, "Item_Ali_BaiesGrillees", 1)
	sim.donner_a(j.inventaire, "Item_Ali_Chou", 1)
	ok("Offrir du pain : vigueur", sim.foi.offrir(j, "autel_village", "Item_Ali_Pain") == "" and sim.foi.active(j, "vigueur") and not j.inventaire.has("Item_Ali_Pain"))
	ok("Vigueur : l'énergie revient 50 % plus vite", sim.foi.facteur_repos(j) == 1.5)
	var air := sim.meteo.temperature_air(j.pos)
	sim.foi.offrir(j, "autel_village", "Item_Ali_BaiesGrillees")
	sim.meteo.appliquer(j)
	ok("Chaleur du foyer : +4 °C ressentis", absf(float(j.temperature[1]) - air - 4.0) < 0.2, str(j.temperature))
	sim.foi.offrir(j, "autel_village", "Item_Ali_Chou")
	var r := ressource("pin")
	placer(j, Vector2(r[2] + 1.5, r[3]))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	sim.temps += 1.0
	sim._action(j, "recolter", int(r[0]))
	var coups: float = float(sim._coups_max("pin")) - float(sim.ressources[int(r[0])].coups)
	ok("Main sûre : récolte 20 % plus efficace", absf(coups - 2.4) < 0.1, "%.2f" % coups)
	sim.temps += 16.0 * 60.0
	sim.foi.entretenir(j)
	ok("Au bout de 15 min, les bénédictions s'estompent", j.benedictions.is_empty())
	ok("…et le joueur le sait", res.evenements(1, "message").any(func(e): return e.texte.contains("s'estompe")))


func _voie() -> void:
	titre("Suivre une voie : la ferveur allonge les bénédictions ; renoncer = hérésie")
	var j := joueur(1, "Fidele", _autel() + Vector2(2.0, 0))
	ok("Suivre la voie (Prima)", sim.foi.suivre(j, "prima") == "" and j.foi.voie == "prima")
	ok("Une seule voie à la fois", sim.foi.suivre(j, "prima") != "")
	ok("Voie inconnue : refus", sim.foi.suivre(j, "_note") != "")
	for k in 10:
		sim.donner_a(j.inventaire, "Item_Ali_Pain", 1)
		sim.foi.offrir(j, "autel_village", "Item_Ali_Pain")
	ok("Chaque offrande d'un fidèle ajoute de la ferveur", int(j.foi.ferveur) == 10)
	var reste: float = float(j.benedictions.vigueur) - sim.temps
	ok("Ferveur 10 : la bénédiction dure 20 % de plus (18 min)", absf(reste - 15.0 * 60.0 * 1.2) < 1.0, "%d s" % reste)
	var karma0: float = j.karma
	var ordre0 := sim.factions.reputation(j, "ordre_veilleurs")
	ok("Renoncer", sim.foi.renoncer(j) == "")
	ok("Hérésie : karma −5, ordre −20, bénédictions perdues", absf(j.karma - (karma0 - 5.0)) < 0.01 and absf(sim.factions.reputation(j, "ordre_veilleurs") - (ordre0 - 20.0)) < 0.01 and j.benedictions.is_empty())


func _sauvegarde() -> void:
	titre("Sauvegarde : réputations, foi, bénédictions et avertissements conservés")
	var chemin := "user://test_palier4.json"
	nouvelle_sim(chemin)
	sim.ajouter_joueur(1, "Memoire", "voyageur")
	var j: Dictionary = sim.joueurs[1]
	sim.factions.modifier(j, "guilde_marchande", 15.0)
	sim.foi.suivre(j, "prima")
	sim.foi.benir(j, "chaleur")
	j.avertissements.abattage = true
	sim.retirer_joueur(1)
	sim.sauvegarder()
	nouvelle_sim(chemin)
	sim.ajouter_joueur(1, "Memoire", "voyageur")
	j = sim.joueurs[1]
	ok("Réputation de la guilde", sim.factions.reputation(j, "guilde_marchande") == 15.0)
	ok("Voie suivie", j.foi.voie == "prima")
	ok("Bénédiction en cours", sim.foi.active(j, "chaleur"))
	ok("L'avertissement des arbres n'est donné qu'une fois", j.avertissements.get("abattage", false))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
