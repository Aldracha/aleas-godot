extends BaseTest
## Lot 1 du 29/12 : dépouilles (dépecer, fouiller, traîner, enterrer), cimetière ; torches, lumières posées, foyers, gardes.
## Lancer : godot --headless res://tests/test_corps.tscn


func _ready() -> void:
	preparer()
	nom_test = "CORPS"
	var t0 := Time.get_ticks_msec()
	for f in [_depecer, _fouiller, _enterrer, _duree, _torche, _lumieres, _foyers, _gardes, _affichage]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func act(j: Dictionary, type: String, args := []) -> String:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


func corps() -> Array:
	return sim.structures.values().filter(func(s): return s.type == "corps")


func bete(espece: String) -> Dictionary:
	return sim.joueurs.values().filter(func(x): return x.has("bete") and x.bete.espece == espece)[0]


func a_l_heure(h: float) -> void:
	sim.temps += fposmod(h - Regles.heure(sim.temps, float(R.duree_jour)), 24.0) / 24.0 * float(R.duree_jour)
	sim.lumieres.chaque_seconde()


func _depecer() -> void:
	titre("Dépecer")
	var j := joueur(1, "Chasseuse", Vector2(150, 200))
	j.niveaux["chasse"] = 0.0
	var c := bete("cerf")
	c.pos = j.pos + Vector3(1.2, 0, 0)
	sim.corps.tomber(c, "bete", "Le cerf")
	var s: Dictionary = corps()[0]
	ok("Rien n'est donné d'office", int(j.inventaire.get("Item_Ali_ViandeCrue", 0)) == 0)
	ok("Les autres le voient", s.skin.begins_with("bete_cerf") and not Simulation._structure_publique(s).has("contenu"))
	ok("Sans lame : refusé", act(j, "corps_depecer", [s.id]).contains("lame"))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	ok("À la hache, la moitié", act(j, "corps_depecer", [s.id]) == "" and int(j.inventaire.get("Item_Ali_ViandeCrue", 0)) == 2, str(j.inventaire.get("Item_Ali_ViandeCrue", 0)))
	ok("Il ne reste que des os", s.os and act(j, "corps_depecer", [s.id]).contains("os"))
	ok("La chasse progresse", float(j.niveaux.chasse) > 0.0)
	c = bete("cerf") if false else bete("biche")
	c.pos = j.pos + Vector3(-1.2, 0, 0)
	sim.corps.tomber(c, "bete", "La biche")
	var loin := joueur(2, "Lointain", Vector2(170, 200))
	sim.donner_a(loin.inventaire, "Item_Out_Couteau", 1)
	ok("De loin : refusé", act(loin, "corps_depecer", [corps()[1].id]) != "")


func _fouiller() -> void:
	titre("Fouiller, traîner")
	var j := joueur(1, "Pilleur", Vector2(150, 200))
	var b: Dictionary = sim.joueurs.values().filter(func(x): return x.has("bandit"))[0]
	b.pos = j.pos + Vector3(1.0, 0, 0)
	sim.corps.tomber(b, "humain", "Un brigand", {"Item_Res_Cuir": 2}, 17)
	var s: Dictionary = corps()[0]
	var avant := int(j.bourse)
	act(j, "examiner", [s.id])
	ok("E propose fouiller, enterrer, traîner", res.dialogue(1).get("choix", []).size() == 3)
	ok("La bourse passe au premier qui fouille", act(j, "corps_fouiller", [s.id]) == "" and int(j.bourse) == avant + 17)
	ok("Le reste s'affiche comme un sac", not res.evenements(1, "reserve").is_empty())
	ok("On se sert", act(j, "retirer", [s.id, Donnees.objets.keys().find("Item_Res_Cuir"), 2]) == "" and int(j.inventaire.get("Item_Res_Cuir", 0)) == 2)
	sim.donner_a(j.inventaire, "Item_Res_Bois", 3)
	ok("On ne dépose rien sur un mort", act(j, "deposer", [s.id, Donnees.objets.keys().find("Item_Res_Bois"), 1]) != "")
	var karma := float(j.karma)
	ok("Traîner le corps", act(j, "corps_trainer", [s.id]) == "" and int(j.tire) == int(s.id) and float(j.karma) == karma)
	sim.charge.chaque_seconde()
	ok("On va deux fois moins vite", sim.charge.vitesse(j) <= 0.55, "%.2f" % sim.charge.vitesse(j))
	placer(j, Vector2(160, 205))
	sim.charge.chaque_seconde()
	ok("Il suit", Vector2(s.x, s.z).distance_to(Vector2(160, 205)) < 1.5)
	act(j, "vehicule", [s.id])
	sim.charge.lacher_vehicule(j)
	ok("On le lâche", not j.has("tire") and not s.has("tireur"))


func _enterrer() -> void:
	titre("Enterrer")
	var j := joueur(1, "Fossoyeuse", Vector2(150, 200))
	var b := sim.joueurs.values().filter(func(x): return x.has("bandit"))
	b[0].pos = j.pos + Vector3(1.0, 0, 0)
	sim.corps.tomber(b[0], "humain", "Un brigand")
	var s: Dictionary = corps()[0]
	ok("Sans pelle : refusé", act(j, "corps_enterrer", [s.id]).contains("pelle"))
	sim.donner_a(j.inventaire, "Item_Out_Pelle", 1)
	var k0 := float(j.karma)
	ok("Sur place, à la pelle", act(j, "corps_enterrer", [s.id]) == "" and corps().is_empty())
	var tombes := func(): return sim.structures.values().filter(func(x): return x.type == "tombe")
	ok("Une tombe à son nom, datée", tombes.call().size() == 1 and tombes.call()[0].nom == "Un brigand" and str(tombes.call()[0].date).contains("an "), str(tombes.call()[0].date))
	ok("Le karma monte", float(j.karma) > k0)
	var C: Dictionary = Donnees.depouilles.cimetiere
	placer(j, Vector2(float(C.x) + 1.0, float(C.z)))
	b[1].pos = j.pos + Vector3(1.0, 0, 0)
	sim.corps.tomber(b[1], "humain", "Un brigand")
	var argent := int(j.bourse)
	var rep := float(j.reputation)
	ok("Au cimetière : une prime et de la réputation", act(j, "corps_enterrer", [corps()[0].id]) == "" and int(j.bourse) == argent + int(Donnees.depouilles.reglages.prime_cimetiere) and float(j.reputation) > rep)
	var places := []
	for k in 6:
		places.append(sim.corps._place_libre())
		sim.structures[90000 + k] = {"id": 90000 + k, "type": "tombe", "x": places[-1].x, "z": places[-1].y, "fin_reelle": 9e12}
	ok("Les tombes se rangent sans se chevaucher", range(6).all(func(a): return range(a).all(func(c): return places[a].distance_to(places[c]) > 1.0)) and places.all(func(p): return Depouilles.au_cimetiere(p)))
	placer(j, Vector2(tombes.call()[1].x + 0.8, tombes.call()[1].z))
	act(j, "examiner", [tombes.call()[1].id])
	ok("On lit la tombe", str(res.dialogue(1).get("lignes", [])).contains("Fossoyeuse"))
	placer(j, Capitale.centre() + Vector2(4, 4))
	b[2].pos = j.pos + Vector3(1.0, 0, 0)
	sim.corps.tomber(b[2], "humain", "Un brigand")
	ok("Jamais entre les murs", act(j, "corps_enterrer", [corps()[0].id]).contains("murs"))
	ok("Personne ne peut acheter le cimetière", Donnees.parcelles.reserves.any(func(r): return r.nom == "cimetière") and not Donnees.parcelles.lots.any(func(l): return Cadastre.distance(l, Vector2(C.x, C.z)) < 8.0))


func _duree() -> void:
	titre("Le temps passe")
	var c := bete("lapin")
	sim.corps.tomber(c, "bete", "Le lapin")
	var b: Dictionary = sim.joueurs.values().filter(func(x): return x.has("bandit"))[0]
	sim.corps.tomber(b, "humain", "Un brigand")
	sim.temps += 3.0 * 3600.0
	sim.corps.chaque_seconde()
	ok("Au bout de trois heures, la bête a disparu, pas l'homme", corps().size() == 1 and corps()[0].genre == "humain")
	sim.temps += 22.0 * 3600.0
	sim.corps.chaque_seconde()
	ok("Au bout d'un jour, l'homme aussi", corps().is_empty())
	for k in 60:
		sim.corps.tomber(b, "humain", "Un brigand")
	ok("Jamais plus de %d corps" % int(Donnees.depouilles.reglages.corps_max), corps().size() <= int(Donnees.depouilles.reglages.corps_max))


func _torche() -> void:
	titre("Torche en main")
	sim.meteo.forcer("beau")
	sim.meteo.entretenir()
	var j := joueur(1, "Veilleuse", Vector2(150, 200))
	ok("Sans torche : on dit comment en faire", act(j, "torche").contains("fibres"))
	sim.donner_a(j.inventaire, "Item_Out_Torche", 2)
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Out_HachePierre")[0].u))
	ok("L : elle passe dans la main gauche et s'allume", act(j, "torche") == "" and Lumieres.torche_allumee(j))
	ok("La hache reste dans la main droite, les autres voient les deux", sim.objet_en_main(j) == "Item_Out_HachePierre/Item_Out_Torche", sim.objet_en_main(j))
	var d := float(j.equipement.main_g.d)
	for k in 60:
		sim.lumieres.chaque_seconde()
	ok("Elle brûle : une minute de moins", absf(d - float(j.equipement.main_g.d) - 1.0) < 0.05)
	sim.meteo.forcer("pluie")
	sim.meteo.entretenir()
	sim.lumieres.chaque_seconde()
	ok("La pluie l'éteint", not Lumieres.torche_allumee(j) and act(j, "torche").contains("pluie"))
	sim.meteo.forcer("beau")
	sim.meteo.entretenir()
	act(j, "torche")
	j.equipement.main_g.d = 0.01
	sim.lumieres.chaque_seconde()
	ok("Consumée, elle disparaît", not j.equipement.has("main_g"))
	act(j, "torche")
	sim.desequiper(j, "main_g")
	ok("Rangée, elle s'éteint", not Inventaire.exemplaires(j.inventaire, "Item_Out_Torche")[0].get("allume", false))


func _lumieres() -> void:
	titre("Lumières posées")
	a_l_heure(12.0)
	var j := joueur(1, "Bâtisseuse", Vector2(150, 200))
	sim.donner_a(j.inventaire, "Item_Res_Bois", 20)
	sim.donner_a(j.inventaire, "Item_Res_Fibre", 9)
	sim.prevot.cad.obligatoire = true
	ok("Une torche sur pied se plante partout en campagne", construire(j, "torche_pied", Vector2(152, 200)))
	var s: Dictionary = sim.structures.values().filter(func(x): return x.type == "torche_pied")[0]
	ok("Le jour, elle est éteinte", not s.allume and int(s.nuits) == 3)
	a_l_heure(22.0)
	ok("La nuit, elle s'allume seule", s.allume)
	a_l_heure(12.0)
	ok("Au matin : éteinte, une nuit de moins", not s.allume and int(s.nuits) == 2)
	ok("On la recharge", act(j, "lum_recharger", [s.id]) == "" and int(s.nuits) == 5)
	s.nuits = 0
	a_l_heure(22.0)
	ok("Vide, elle reste noire", not s.allume)
	ok("Démontée, elle rend une part", act(j, "lum_demonter", [s.id]) == "" and not sim.structures.has(int(s.id)))


func construire(j: Dictionary, recette: String, p: Vector2) -> bool:
	sim.temps += 5.0
	var n := sim.structures.size()
	res.vider()
	sim._construire(j, recette, p.x, p.y, 0.0)
	if sim.structures.size() == n:
		print("   refus : ", res.refus(j.id))
	return sim.structures.size() > n


func _foyers() -> void:
	titre("Four et fourneau")
	var j := joueur(1, "Boulangère", Vector2(150, 200))
	sim.donner_a(j.inventaire, "Item_Res_Bois", 20)
	sim.donner_a(j.inventaire, "Item_Res_Pierre", 40)
	sim.donner_a(j.inventaire, "Item_Ali_Baies", 12)
	ok("Un fourneau se construit", construire(j, "fourneau", Vector2(152, 200)))
	var s: Dictionary = sim.structures.values().filter(func(x): return x.type == "fourneau")[0]
	sim.temps += 2.0
	sim._fabriquer(j, "galette_baies")
	ok("Froid, on n'y cuit rien", int(j.inventaire.get("Item_Ali_BaiesGrillees", 0)) == 0)
	ok("Du bois, et il chauffe", act(j, "lum_recharger", [s.id]) == "" and not s.get("eteint", false))
	sim.temps += 2.0
	sim._fabriquer(j, "galette_baies")
	ok("On y cuit comme sur un feu de camp", int(j.inventaire.get("Item_Ali_BaiesGrillees", 0)) == 1)
	ok("Et il réchauffe", sim.lumieres.feu_proche(j.pos, 6.0))
	sim.temps += 700.0
	sim.lumieres.chaque_seconde()
	ok("Sans bois, il refroidit, mais il reste", s.eteint and sim.structures.has(int(s.id)))


func _gardes() -> void:
	titre("Les gardes, la nuit")
	a_l_heure(12.0)
	ok("Le jour, pas de torche", sim.gardes.gardes().all(func(g): return not Lumieres.torche_allumee(g)))
	a_l_heure(23.0)
	ok("La nuit, chacun la sienne", sim.gardes.gardes().all(func(g): return Lumieres.torche_allumee(g)))
	sim.temps += 3000.0
	ok("Elle ne s'use pas", sim.gardes.gardes()[0].equipement.main_g.d == 20.0)


func _affichage() -> void:
	titre("À l'écran")
	var p := Personnage.creer("garde", "")
	add_child(p)
	p.tenir("Item_Out_HachePierre/Item_Out_Torche")
	ok("La hache à droite, la torche à gauche", p._outil != null and p._torche != null and p.avant_bras_g.is_ancestor_of(p._torche))
	for k in 30:
		p._animer(0.05)
	ok("Le bras gauche est levé", p.bras_g.rotation.x < -0.7)
	p.tenir("Item_Out_HachePierre")
	ok("Éteinte : elle disparaît", p._torche == null)
	var m2 := Personnage.creer("garde", "")
	add_child(m2)
	m2.coucher_mort()
	ok("Un mort est couché et ne coûte plus rien", m2.corps.rotation.x < -1.4 and not m2.is_processing())
	var cam := Vector3.ZERO
	var fl := []
	for k in 14:
		var f := Flamme.creer()
		add_child(f)
		f.global_position = Vector3(k * 3.0, 0, 0)
		fl.append(f)
	Flamme._t = 0.0
	Flamme.gerer(cam, 0.0, 0.1)
	ok("Quatorze flammes, quatorze lumières", fl.all(func(f): return f.lumiere.visible))
	Flamme.budget = 7
	for k in 40:
		Flamme.gerer(cam, 0.0, 0.1)
	var ici: Array = fl.filter(func(f): return f.lumiere.visible)
	ok("Machine lente : les voisines se partagent une lumière plus forte, rien ne reste noir", ici.size() == 7 and ici.all(func(f): return f.part >= 2.0) and fl.all(func(f): return ici.any(func(g): return g.global_position.distance_to(f.global_position) < 3.5)), str(fl.map(func(f): return [f.lumiere.visible, f.part, f._gain])))
	Flamme.budget = 3
	for k in 40:
		Flamme.gerer(cam, 0.0, 0.1)
	ok("  et s'il en reste trop, les plus proches d'abord", fl.filter(func(f): return f.lumiere.visible).size() == 3 and fl[0].lumiere.visible and not fl[13].lumiere.visible)
	fl[2].eclaire = false
	fl[0].visible = false
	Flamme.budget = -1
	for k in 10:
		Flamme.gerer(cam, 0.0, 0.1)
	ok("Une flamme éteinte s'éteint d'un coup ; la deuxième bougie d'un chandelier n'a pas sa lumière", not fl[0].lumiere.visible and not fl[2].lumiere.visible and fl[13].lumiere.visible)
	var oeil := Camera3D.new()
	add_child(oeil)
	oeil.position = Vector3(20, 0, 0.0)
	oeil.look_at(Vector3(60, 0, 0))                    # le dos aux flammes
	for k in 10:
		Flamme.gerer(oeil.position, 0.0, 0.1, oeil)
	ok("Dans le dos et trop loin pour qu'on voie leur clarté : elles ne coûtent rien", not fl[1].lumiere.visible and fl[7].lumiere.visible and fl[13].lumiere.visible)
	ok("Le moteur accepte autant de lumières que le jeu en allume", int(ProjectSettings.get_setting("rendering/limits/opengl/max_lights_per_object")) >= Flamme.MAX and int(ProjectSettings.get_setting("rendering/limits/opengl/max_renderable_lights")) >= Flamme.MAX)
	oeil.queue_free()
	var L := Flamme.lanternes_ville(m)
	ok("Des lanternes en ville, jamais dans un mur", L.size() >= 10 and L.all(func(q): return not Capitale.batiments_ville(m).any(func(b): return Batiments.distance(b, q.x, q.y) < 0.6)), "%d" % L.size())
