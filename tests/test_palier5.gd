extends BaseTest
## PALIER 5 (partie faite) — saisons, météo, température, vieillissement. Critères : docs/paliers/palier-5.md
## Lancer : godot --headless res://tests/test_palier5.tscn

const JOUR := 86400.0


func _ready() -> void:
	preparer()
	nom_test = "PALIER5"
	var t0 := Time.get_ticks_msec()
	for f in [_calendrier, _saisons_et_repousse, _meteo, _temperature, _age, _villageois_ages, _sauvegarde]:
		nouvelle_sim()
		sim.unix_force = sim.calendrier_debut      # le monde vient de naître : printemps de l'an 1
		await f.call()
	bilan(t0)


func _jours(n: float) -> void:
	sim.unix_force = sim.calendrier_debut + n * JOUR


# ================================================================ calendrier
func _calendrier() -> void:
	titre("Calendrier réel : 1 saison = 14 jours, 1 an = 56 jours, le même pour tous")
	ok("Un monde neuf commence au printemps de l'an 1", sim.saison_actuelle() == "printemps" and Calendrier.date(sim.jours_calendrier())[0] == 1)
	_jours(13.9)
	ok("13,9 jours plus tard : toujours le printemps", sim.saison_actuelle() == "printemps")
	_jours(14.1)
	ok("14 jours : l'été", sim.saison_actuelle() == "ete")
	_jours(42.5)
	ok("42 jours : l'hiver", sim.saison_actuelle() == "hiver")
	_jours(56.2)
	ok("56 jours : printemps de l'an 2", sim.saison_actuelle() == "printemps" and Calendrier.date(sim.jours_calendrier())[0] == 2)
	_jours(3.0)
	sim.decalage_jours = Calendrier.ecart_vers(sim.jours_calendrier(), "automne")
	ok("Avancer jusqu'à l'automne (outil des MJ)", sim.saison_actuelle() == "automne" and Calendrier.date(sim.jours_calendrier())[3] == 1)
	var a := joueur(1, "Aline", point_plat_sec(Vector2(160, 300)))
	var b := joueur(2, "Bruno", point_plat_sec(Vector2(330, 300)))
	ok("L'état initial donne la saison au client", res.appels(1, "s_bienvenue")[0][1][0].climat.saison == "automne")
	res.vider()
	sim.decalage_jours += Calendrier.duree_saison()
	avancer(1.1)
	ok("Changement de saison : tous les joueurs sont prévenus", [1, 2].all(func(id): return res.evenements(id, "climat").any(func(e): return e.c.saison == "hiver")))
	ok("Texte de la date", Calendrier.texte(sim.jours_calendrier()).begins_with("Hiver"))
	var hiver: Dictionary = Donnees.saisons.saisons.hiver
	var ete: Dictionary = Donnees.saisons.saisons.ete
	ok("Les jours sont plus courts en hiver", float(hiver.coucher) - float(hiver.lever) < float(ete.coucher) - float(ete.lever))
	ok("La nuit, pas de lumière", Calendrier.lumiere(2.0, 8.0, 17.0) == 0.0 and Calendrier.lumiere(12.5, 8.0, 17.0) > 0.9)


# ================================================================ saisons : repousse et semis
func _saisons_et_repousse() -> void:
	titre("Saisons : repousse des ressources, semis selon la saison")
	ok("Au printemps, repousse normale", sim.climat_repousse("pin") == 1.0)
	_jours(43.0)
	ok("En hiver, les baies ne repoussent (presque) plus", sim.climat_repousse("buisson_baies") <= 0.05)
	var r := ressource("buisson_baies")
	var j := joueur(1, "Cueilleur", Vector2(r[2] + 1.0, r[3]))
	sim.temps += 5.0
	sim._action(j, "recolter", int(r[0]))
	var attente: float = float(sim.ressources[int(r[0])].repousse_a) - sim.temps
	ok("Un buisson cueilli en hiver ne repousse pas de la saison", attente > 3000.0, "%d s" % attente)
	var champ := poser("champ", point_plat_sec(Vector2(330, 300)), j)
	sim.donner_a(j.inventaire, "Item_Gra_Seigle", 4)
	ok("Pas de seigle semé en hiver", sim.agriculture.semer(j, champ, "seigle").contains("saison"))
	_jours(1.0)
	ok("Au printemps, oui", sim.agriculture.semer(j, champ, "seigle") == "")


# ================================================================ météo
func _meteo() -> void:
	titre("Météo : selon la saison, forçable, la pluie arrose")
	var vus := {}
	for i in 2000:
		vus[sim.meteo.tirer("hiver")] = true
	ok("En hiver : neige ou blizzard, jamais de pluie", vus.has("neige") and not vus.has("pluie"), str(vus.keys()))
	vus.clear()
	for i in 2000:
		vus[sim.meteo.tirer("ete")] = true
	ok("En été : jamais de neige", not vus.has("neige") and vus.has("orage"))
	ok("Forcer une météo inconnue : refus", sim.meteo.forcer("grêle_de_crapauds") != "")
	sim.pluie_du_jour = false
	sim.meteo.forcer("pluie")
	avancer(1.1)
	ok("Forcée : il pleut", sim.meteo.actuelle == "pluie")
	ok("La pluie compte comme arrosage du jour", sim.pluie_du_jour)
	sim.meteo.forcer("auto")
	sim.temps += 10000.0
	avancer(1.1)
	ok("Retour à la météo naturelle", sim.meteo.forcee == "")


# ================================================================ température
func _temperature() -> void:
	titre("Température ressentie : saison, nuit, feu, toit, vêtements ; effets du froid et de la chaleur")
	var base := point_plat_sec(Vector2(330, 300))
	var j := joueur(1, "Frileux", base)
	_jours(43.0)                                       # hiver
	sim.meteo.forcer("nuageux")
	sim.temps = (24.0 * 3 - 8.0 + 2.0) / 24.0 * float(R.duree_jour)    # 2 h du matin
	avancer(1.1)
	var air := sim.meteo.temperature_air(j.pos)
	ok("Nuit d'hiver : il gèle", air < 0.0, "%.1f °C" % air)
	ok("Sans feu ni vêtement : froid", j.temperature[2] in ["froid", "froid_extreme"], str(j.temperature))
	j.jauges.energie = 80.0
	avancer(60.0)
	ok("Le froid fait baisser l'énergie", j.jauges.energie < 79.0, "%.1f" % j.jauges.energie)
	var feu := poser("feu_de_camp", base + Vector2(2, 0), j)
	avancer(1.1)
	ok("Près d'un feu : plus froid", j.temperature[2] == "", str(j.temperature))
	j.jauges.energie = 80.0
	avancer(30.0)
	ok("…et l'énergie ne baisse plus", j.jauges.energie >= 80.0, "%.1f" % j.jauges.energie)
	sim.structures.erase(int(feu.id))
	for o in ["Item_Vet_TuniqueToile", "Item_Vet_Braies", "Item_Vet_Chaperon", "Item_Vet_Sabots"]:
		sim.donner_a(j.inventaire, o, 1)
		sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, o)[0].u))
	avancer(1.1)
	ok("Les vêtements réchauffent (+8 °C)", absf(float(j.temperature[1]) - float(j.temperature[0]) - 8.0) < 0.6, str(j.temperature))
	sim.meteo.forcer("blizzard")
	for p in j.equipement.keys():
		sim.desequiper(j, p)
	j.jauges.vie = 100.0
	avancer(61.0)
	ok("Blizzard sans protection : grand froid, la vie baisse", j.temperature[2] == "froid_extreme" and j.jauges.vie < 99.0, "%s, vie %.1f" % [str(j.temperature), j.jauges.vie])
	ok("Le joueur est prévenu", res.evenements(1, "message").any(func(e): return e.texte.contains("froid")))
	_jours(21.0)                                       # été
	sim.meteo.forcer("beau")
	sim.temps = (24.0 * 4 - 8.0 + 14.0) / 24.0 * float(R.duree_jour)  # 14 h
	sim.meteo.temperature_forcee = 34.0
	j.jauges.soif = 80.0
	var soif0: float = j.jauges.soif
	avancer(60.0)
	var perte_chaud: float = soif0 - j.jauges.soif
	sim.meteo.temperature_forcee = 20.0
	j.jauges.soif = 80.0
	avancer(60.0)
	var perte_normale: float = 80.0 - j.jauges.soif
	ok("La chaleur donne soif plus vite (×1,6)", perte_chaud > perte_normale * 1.4, "%.2f contre %.2f" % [perte_chaud, perte_normale])
	sim._envoyer_perso(j)
	ok("Le client reçoit sa température", res.appels(1, "s_perso").back()[1][0].temperature.size() == 3)


# ================================================================ âge
func _age() -> void:
	titre("Âge : choisi à la création, avance avec le calendrier, effets doux, mort de vieillesse")
	sim.ajouter_joueur(1, "Jeunot", "voyageur", false, "", {"age": 17})
	var j: Dictionary = sim.joueurs[1]
	ok("Âge choisi à la création", int(sim.vie.age(j)) == 17)
	sim.ajouter_joueur(2, "Bambin", "voyageur", false, "", {"age": 3})
	ok("Âge minimum 15 ans", int(sim.vie.age(sim.joueurs[2])) == 15)
	sim.ajouter_joueur(3, "Sansage", "voyageur")
	ok("Sans choix : 25 ans", int(sim.vie.age(sim.joueurs[3])) == 25)
	_jours(56.0 * 2 + 1)
	ok("Deux ans (16 semaines réelles) plus tard : 19 ans", int(sim.vie.age(j)) == 19, "%.2f" % sim.vie.age(j))
	ok("Jeune : apprend 10 % plus vite", sim.vie.facteur_progression(j) == 1.1 and sim.vie.facteur_progression(sim.joueurs[3]) == 1.0)
	sim.vie.definir_age(j, 58.0)
	ok("Fixer l'âge (MJ)", int(sim.vie.age(j)) == 58)
	ok("Ancien : un peu moins d'endurance", sim.vie.facteur_endurance(j) == 0.85)
	j.jauges.endurance = 10.0
	j.etat = "repos"
	sim._jauges(j, 1.0)
	ok("…qui se recharge moins vite", absf(j.jauges.endurance - (10.0 + 14.0 * 0.85)) < 0.01, "%.2f" % j.jauges.endurance)
	j.esperance = 60.0
	sim.vie.definir_age(j, 60.5)
	sim.vie.verifier(j)
	ok("Mort de vieillesse : le Veilleur ramène l'âme dans un corps de 18 ans", int(sim.vie.age(j)) == 18 and float(j.esperance) >= 60.0)
	ok("Avec un dialogue d'explication", not res.dialogue(1).is_empty())
	sim._envoyer_perso(sim.joueurs[3])
	ok("Le client reçoit l'âge", int(res.appels(3, "s_perso").back()[1][0].age) == 25 + 2)


func _villageois_ages() -> void:
	titre("Villageois : âge, rythme des anciens, mort de vieillesse et nouveau venu")
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]
	ok("Les villageois ont l'âge prévu (Gaspard, 34 ans)", roundi(sim.vie.age(v)) == 34, "%.2f" % sim.vie.age(v))
	sim.vie.definir_age(v, 62.0)
	ok("Un ancien travaille un peu plus lentement", sim.village._cadence(v) > float(R.village.cadence_villageois_s))
	var base := point_plat_sec(Vector2(330, 300))
	var j := joueur(1, "Maitre", base)
	j.reputation = 20.0
	poser("cabane", base + Vector2(-8, 0), j)
	sim.village.recruter(j, v)
	v.esperance = 61.0
	sim.vie.verifier(v)
	ok("À sa mort, le maître est prévenu", res.evenements(1, "message").any(func(e): return e.texte.contains("éteint")))
	ok("Un nouveau venu, jeune, le remplace au village", v.pseudo != "Gaspard" and sim.vie.age(v) < 31 and not v.vill.recrute, v.pseudo)


func _sauvegarde() -> void:
	titre("Sauvegarde : calendrier, météo forcée et âges conservés")
	var chemin := "user://test_palier5.json"
	nouvelle_sim(chemin)
	sim.unix_force = sim.calendrier_debut
	sim.decalage_jours = 30.0
	sim.meteo.forcer("brouillard")
	sim.ajouter_joueur(1, "Durable", "voyageur", false, "", {"age": 40})
	var debut := sim.calendrier_debut
	sim.retirer_joueur(1)
	sim.sauvegarder()
	nouvelle_sim(chemin)
	sim.unix_force = debut
	ok("Même date du monde après redémarrage", absf(sim.calendrier_debut - debut) < 1.0 and sim.decalage_jours == 30.0)
	ok("Météo forcée conservée", sim.meteo.forcee == "brouillard")
	sim.ajouter_joueur(1, "Durable", "voyageur", false, "", {"age": 20})
	ok("L'âge du personnage est conservé (le choix ne compte qu'à la création)", roundi(sim.vie.age(sim.joueurs[1])) == 40, "%.2f" % sim.vie.age(sim.joueurs[1]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
