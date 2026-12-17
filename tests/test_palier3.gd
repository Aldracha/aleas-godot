extends BaseTest
## PALIER 3 (partie faite) — mode MJ : rôles et commandes /mj. Plan : docs/paliers/palier-3.md
## Lancer : godot --headless res://tests/test_palier3.tscn


func _ready() -> void:
	preparer()
	nom_test = "PALIER3"
	var t0 := Time.get_ticks_msec()
	for f in [_roles, _commandes_mj, _commandes_test, _par_le_chat]:
		nouvelle_sim()
		sim.unix_force = sim.calendrier_debut
		await f.call()
	bilan(t0)


func mj(j: Dictionary, t: String) -> String:
	return sim.admin.executer(j, t)


func _roles() -> void:
	titre("Rôles : joueur, mj, test")
	var joueur_ := joueur(1, "Simple", point_plat_sec(Vector2(160, 300)))
	ok("Un joueur n'a pas accès au mode MJ", mj(joueur_, "/mj saison hiver").contains("réservé") and sim.saison_actuelle() == "printemps")
	sim.admin.configurer("Conteuse, Testeur", false, false)
	var conteuse := joueur(2, "Conteuse", point_plat_sec(Vector2(160, 300)))
	ok("--mj \"Conteuse,…\" : rôle mj", sim.admin.role(conteuse) == "mj")
	ok("Un MJ ne crée pas d'objets (règle du GDD)", mj(conteuse, "/mj donner moi bois 10").contains("test") and not conteuse.inventaire.has("Item_Res_Bois"))
	sim.admin.configurer("Testeur", true, false)
	var testeur := joueur(3, "Testeur", point_plat_sec(Vector2(160, 300)))
	ok("--mj-test : rôle test", sim.admin.role(testeur) == "test")
	ok("Les villageois et les robots ne sont jamais MJ", sim.admin.role(sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]) == "joueur")
	nouvelle_sim()
	sim.admin.configurer("", false, true)
	var quiconque := joueur(1, "Quiconque", point_plat_sec(Vector2(160, 300)))
	ok("--mj-tous (ou le jeu en solo) : tout le monde est test", sim.admin.role(quiconque) == "test")
	sim._envoyer_perso(quiconque)
	ok("Le client connaît son rôle (pour le panneau F10)", res.appels(1, "s_perso").back()[1][0].role == "test")
	ok("Aide : la liste des commandes", mj(quiconque, "/mj aide").contains("/mj saison"))
	ok("Commande inconnue : message clair", mj(quiconque, "/mj volerlalune").contains("inconnue"))
	ok("Chaque commande est journalisée (audit)", sim.admin.audit.size() >= 2)


func _commandes_mj() -> void:
	titre("Commandes du MJ : saison, météo, heure, jour, température, déplacements, annonce")
	sim.admin.configurer("Conteur", false, false)
	var m_ := joueur(1, "Conteur", point_plat_sec(Vector2(160, 300)))
	var autre := joueur(2, "Autre", point_plat_sec(Vector2(330, 300)))
	ok("Saison : hiver", mj(m_, "/mj saison hiver").contains("Hiver") and sim.saison_actuelle() == "hiver")
	ok("Saison inconnue : aide", mj(m_, "/mj saison mousson").contains("printemps|ete"))
	ok("Météo : orage", mj(m_, "/mj meteo orage").contains("orage") and sim.meteo.actuelle == "orage")
	ok("Météo : retour au naturel", mj(m_, "/mj meteo auto").contains("naturelle") and sim.meteo.forcee == "")
	mj(m_, "/mj heure 23")
	ok("Heure : 23 h", absf(Regles.heure(sim.temps, float(R.duree_jour)) - 23.0) < 0.01)
	var jour0 := Regles.jour(sim.temps, float(R.duree_jour))
	mj(m_, "/mj jour 2")
	ok("Jour : deux matins plus tard", Regles.jour(sim.temps, float(R.duree_jour)) == jour0 + 2 and sim.village.dernier_jour == jour0 + 2)
	mj(m_, "/mj temperature -12")
	avancer(1.1)
	ok("Température imposée : −12 °C dans l'air", float(autre.temperature[0]) == -12.0)
	mj(m_, "/mj temperature auto")
	ok("Température naturelle", sim.meteo.temperature_forcee == Meteo.PAS_DE_FORCAGE)
	mj(m_, "/mj tp 300 200")
	ok("Se téléporter à des coordonnées", absf(m_.pos.x - 300.0) < 0.1 and absf(m_.pos.z - 200.0) < 0.1)
	mj(m_, "/mj tp Aut")
	ok("…ou près de quelqu'un (début du nom)", m_.pos.distance_to(autre.pos) < 3.0)
	mj(m_, "/mj tp 160 300")
	mj(m_, "/mj convoquer Autre")
	ok("Convoquer un joueur près de soi", m_.pos.distance_to(autre.pos) < 3.0 and res.appels(2, "s_teleporte").size() >= 1)
	mj(m_, "/mj annonce Une tempête approche du gué.")
	ok("Annonce reçue par tous", res.evenements(2, "message").any(func(e): return e.texte.contains("tempête")))
	ok("Qui est là (avec les villageois et leur âge)", mj(m_, "/mj qui").contains("Gaspard"))


func _commandes_test() -> void:
	titre("Commandes de test : âge, talents, objets, réputation, karma, jauges, bourse")
	sim.admin.configurer("Testeur", true, false)
	var t := joueur(1, "Testeur", point_plat_sec(Vector2(160, 300)))
	mj(t, "/mj age moi 58")
	ok("Âge d'un joueur", int(sim.vie.age(t)) == 58)
	mj(t, "/mj age Gaspard 70")
	ok("Âge d'un villageois (par son nom)", roundi(sim.vie.age(sim.joueurs[Village.ID_PREMIER_VILLAGEOIS])) == 70 or sim.joueurs[Village.ID_PREMIER_VILLAGEOIS].pseudo != "Gaspard")
	mj(t, "/mj talent moi musique 25")
	ok("Talent donné, niveau fixé", "musique" in t.talents and float(t.niveaux.musique) == 25.0)
	ok("Talent inconnu : aide", mj(t, "/mj talent moi jonglage 10").contains("/mj talent"))
	mj(t, "/mj donner moi hache de pierre 1 belle")
	var h := Inventaire.exemplaires(t.inventaire, "Item_Out_HachePierre")
	ok("Donner un objet par son nom, avec qualité", h.size() == 1 and h[0].q == "belle")
	mj(t, "/mj donner moi bois 50")
	ok("…ou une quantité", int(t.inventaire.get("Item_Res_Bois", 0)) == 50)
	ok("Objet inconnu : refus", mj(t, "/mj donner moi licorne 1").contains("inconnu"))
	mj(t, "/mj reputation moi guilde_marchande 40")
	ok("Réputation d'une faction", sim.factions.reputation(t, "guilde_marchande") == 40.0)
	mj(t, "/mj reputation moi village_gue 15")
	ok("…dont le village (recrutement)", t.reputation == 15.0)
	mj(t, "/mj karma moi -20")
	ok("Karma", t.karma == -20.0)
	mj(t, "/mj jauge moi faim 5")
	ok("Jauge", t.jauges.faim == 5.0)
	mj(t, "/mj bourse moi 999")
	ok("Bourse", t.bourse == 999)
	mj(t, "/mj points moi 12")
	ok("Points de talent", t.points == 12)
	ok("Personne de ce nom : aide", mj(t, "/mj karma Fantome 3").contains("/mj karma"))


func _par_le_chat() -> void:
	titre("Par le chat : « /mj … » passe par le canal MJ, réponse à l'auteur seulement")
	sim.admin.configurer("", false, true)
	var a := joueur(1, "Auteur", point_plat_sec(Vector2(160, 300)))
	var b := joueur(2, "Voisin", point_plat_sec(Vector2(160, 300)) + Vector2(2, 0))
	sim._chat(a, "mj", "/mj saison automne")
	ok("La commande s'exécute", sim.saison_actuelle() == "automne")
	ok("L'auteur reçoit la réponse (genre « mj »)", res.evenements(1, "message").any(func(e): return e.genre == "mj"))
	ok("Le voisin ne voit rien de la commande", not res.evenements(2, "chat").any(func(e): return e.texte.contains("/mj")))
