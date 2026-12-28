extends BaseTest
## Lot 7 : bêtes de ferme (achat, suite, enclos, nourriture, produits, croissance, naissances), montures, attelages, garde.
## Lancer : godot --headless res://tests/test_elevage.tscn

const CHEMIN := "user://test_elevage.json"


func _ready() -> void:
	preparer()
	nom_test = "ELEVAGE"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _achat, _enclos, _soins, _jours, _naissances, _monture, _attelage, _garde, _fin, _sauvegarde]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func act(j: Dictionary, type: String, args: Array) -> void:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)


func refus(j: Dictionary) -> String:
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


func eleveur(ou := Vector2.INF) -> Dictionary:
	var E: Dictionary = Donnees.elevage.eleveuse
	var j := joueur(1, "Aude", Vector2(float(E.x) + 1.0, float(E.z)) if ou == Vector2.INF else ou)
	j.bourse = 100000
	j.inventaire = {}
	return j


func enclos(j: Dictionary, type := "enclos") -> Dictionary:
	var p := point_plat_sec(Vector2(150, 330))
	var s := {"id": 5000 + sim.structures.size(), "type": type, "x": p.x, "z": p.y, "angle": 0.0, "par": j.pseudo, "proprio": j.cle, "contenu": {}}
	sim.structures[s.id] = s
	return s


func jours(n: int) -> void:
	for k in n:
		sim.elevage.nouveau_jour()


func pas(j: Dictionary, dir: Vector2, n: int, course := false) -> void:
	for k in n:
		j.credit = 6.0
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
		sim.temps += Regles.PAS
		sim._appliquer_entrees(j)


func _donnees() -> void:
	titre("Données")
	for e in ["cheval", "ane", "boeuf", "vache", "cochon", "mouton", "chevre", "poule", "dindon", "canard", "oie", "lapin_ferme", "chien", "chat"]:
		ok("Espèce : %s" % e, Donnees.elevage.especes.has(e) and Donnees.elevage.especes[e].forme.has("L"))
	var E: Dictionary = Donnees.elevage.eleveuse
	var p := Vector2(float(E.x), float(E.z))
	ok("L'éleveuse est dehors, dans la ville", sim.batiments.dedans(p.x, p.y).is_empty() and Capitale.dedans(p) and not Capitale.dans_mur(p) and sim.batiments.segment_libre(Vector2(214.75, 266.89), p))


func _achat() -> void:
	titre("Acheter")
	var j := eleveur()
	act(j, "parler", ["eleveuse"])
	ok("L'éleveuse parle", res.dialogue(1).get("choix", []).any(func(c): return c.type == "elv_ouvrir"))
	act(j, "elv_acheter", ["vache", "f"])
	var l := sim.elevage.betes_de(j.cle)
	ok("Une vache, femelle, qui me suit", l.size() == 1 and l[0].ferme.sexe == "f" and int(l[0].ferme.suit) == j.id and int(j.bourse) == 100000 - 220, refus(j))
	ok("Les autres la voient arriver", res.evenements(1, "arrivee").any(func(e): return e.skin == "bete_vache"))
	var v: Dictionary = l[0]
	v.pos = m.position_3d(j.pos.x - 8.0, j.pos.z)
	var d := sim.elevage.penser(v)
	ok("Elle marche vers son maître", d.dir.length() > 0.5)
	for k in 2:
		act(j, "elv_acheter", ["poule", "f"])
	act(j, "elv_acheter", ["poule", "f"])
	ok("Trois bêtes à la fois, pas plus", sim.elevage.betes_de(j.cle).size() == 3 and refus(j).contains("Trois"), refus(j))
	act(j, "elv_acheter", ["boeuf", "f"])
	j.bourse = 0
	placer(j, Vector2(200, 250))
	act(j, "elv_acheter", ["chat", "f"])
	ok("Il faut être chez l'éleveuse", refus(j).contains("éleveuse"), refus(j))
	sim.faune.blesser(j, v, 5.0, "x") if v.has("bete") else null
	ok("On ne l'attaque pas comme du gibier", sim.faune.attaquer(j, int(v.id)) != "")


func _enclos() -> void:
	titre("Enclos")
	var j := eleveur()
	var s := enclos(j)
	var pl := enclos(j, "poulailler")
	pl.x = float(s.x) + 12.0
	placer(j, Vector2(s.x, s.z) + Vector2(2, 0))
	var vaches := []
	for k in 3:
		vaches.append(sim.elevage.creer("vache", j.cle, Vector2(s.x, s.z), {"suit": j.id, "sexe": "f"}))
	act(j, "examiner", [int(s.id)])
	ok("Le menu de l'enclos propose d'y mettre la bête", res.dialogue(1).get("choix", []).any(func(c): return c.type == "elv_enclos"), refus(j))
	act(j, "elv_enclos", [vaches[0].id, s.id])
	act(j, "elv_enclos", [vaches[1].id, s.id])
	ok("Deux vaches : 6 places sur 8", sim.elevage.occupants(s.id).size() == 2 and absf(sim.elevage.places_libres(s) - 2.0) < 0.01, refus(j))
	act(j, "elv_enclos", [vaches[2].id, s.id])
	ok("La troisième ne tient pas", refus(j).contains("plein"), refus(j))
	act(j, "elv_enclos", [vaches[2].id, pl.id])
	ok("Une vache au poulailler : non", refus(j).contains("volailles"), refus(j))
	var poule := sim.elevage.creer("poule", j.cle, Vector2(s.x, s.z), {"suit": j.id})
	act(j, "elv_enclos", [poule.id, pl.id])
	ok("Une poule, oui", int(poule.ferme.enclos) == int(pl.id), refus(j))
	var v: Dictionary = vaches[0]
	for k in 200:
		sim.temps += 0.5
		var d := sim.elevage.penser(v)
		v.pos = Regles.deplacer(m, R, v.pos, d.dir, false, 1.0, sim.batiments, 0)
	ok("Elle reste dans son enclos", Vector2(v.pos.x, v.pos.z).distance_to(Vector2(s.x, s.z)) < 4.2, "%.1f m" % Vector2(v.pos.x, v.pos.z).distance_to(Vector2(s.x, s.z)))
	act(j, "deposer", [int(s.id), Donnees.objets.keys().find("Item_Res_Fibre"), 5])
	j.inventaire = {"Item_Res_Fibre": 20}
	act(j, "deposer", [int(s.id), Donnees.objets.keys().find("Item_Res_Fibre"), 10])
	ok("On remplit la mangeoire", int(s.contenu.get("Item_Res_Fibre", 0)) == 10, refus(j))


func _soins() -> void:
	titre("S'en occuper")
	var j := eleveur()
	var v := sim.elevage.creer("vache", j.cle, Vector2(j.pos.x + 1, j.pos.z), {"sexe": "f", "prod": 3.0, "affection": 0.0})
	act(j, "elv_examiner", [v.id])
	ok("Son menu : traire, caresser, mener", ["elv_produit", "elv_caresser", "elv_mener"].all(func(t): return res.dialogue(1).choix.any(func(c): return c.type == t)))
	act(j, "elv_produit", [v.id])
	ok("Traire demande un seau", refus(j).contains("seau"), refus(j))
	sim.donner_a(j.inventaire, "Item_Out_Seau", 1)
	act(j, "elv_produit", [v.id])
	ok("Le lait", int(j.inventaire.get("Item_Ali_Lait", 0)) >= 3 and j.geste == "trait", refus(j))
	act(j, "elv_produit", [v.id])
	ok("Pas deux fois le même jour", refus(j) != "")
	act(j, "elv_caresser", [v.id])
	ok("Caresser : elle s'attache", float(v.ferme.affection) > 0.0)
	v.ferme.faim = 10.0
	j.inventaire["Item_Ali_Navet"] = 2
	act(j, "elv_nourrir", [v.id, "Item_Ali_Navet"])
	ok("Nourrir à la main", float(v.ferme.faim) == 35.0 and int(j.inventaire.Item_Ali_Navet) == 1)
	act(j, "elv_nommer", [v.id, "Blanchette"])
	ok("Lui donner un nom", v.pseudo == "Blanchette")
	var b := joueur(2, "Bruno", Vector2(j.pos.x, j.pos.z))
	act(b, "elv_produit", [v.id])
	ok("Un autre ne la trait pas", refus(b) != "")
	var mouton := sim.elevage.creer("mouton", j.cle, Vector2(j.pos.x + 1, j.pos.z), {"sexe": "m", "prod": 9.0})
	sim.donner_a(j.inventaire, "Item_Out_Couteau", 1)
	act(j, "elv_produit", [mouton.id])
	ok("Tondre un mouton", int(j.inventaire.get("Item_Res_Laine", 0)) >= 4, refus(j))


func _jours() -> void:
	titre("Jour après jour")
	var j := eleveur()
	var s := enclos(j)
	var c := sim.elevage.creer("cochon", j.cle, Vector2(s.x, s.z), {"enclos": s.id, "age": 0.0, "faim": 60.0})
	ok("Un petit est plus petit", c.skin == "bete_cochon~50" and not sim.elevage.adulte(c.ferme), c.skin)
	s.contenu = {"Item_Ali_Navet": 40}
	jours(12)
	ok("À mi-croissance, il grandit", c.skin == "bete_cochon~75", c.skin)
	jours(12)
	ok("Adulte", c.skin == "bete_cochon" and sim.elevage.adulte(c.ferme), "%s, %d jours" % [c.skin, c.ferme.age])
	ok("Il a mangé dans la mangeoire", int(s.contenu.Item_Ali_Navet) < 40 and float(c.ferme.faim) > 50.0, str(s.contenu))
	s.contenu = {}
	jours(6)
	var age := float(c.ferme.age)
	jours(5)
	ok("Sans nourriture, il dépérit mais ne meurt pas", sim.joueurs.has(c.id) and float(c.ferme.faim) == 0.0 and float(c.ferme.age) == age)
	var v := sim.elevage.creer("vache", j.cle, Vector2(s.x, s.z), {"enclos": s.id, "sexe": "f"})
	jours(10)
	ok("À la belle saison, la vache broute", float(v.ferme.faim) >= 40.0 and sim.elevage.pret(v.ferme), str(v.ferme.faim))


func _naissances() -> void:
	titre("Naissances")
	var j := eleveur()
	var s := enclos(j)
	s.contenu = {"Item_Gra_Seigle": 400}
	s.type = "poulailler"
	var f := sim.elevage.creer("poule", j.cle, Vector2(s.x, s.z), {"enclos": s.id, "sexe": "f"})
	jours(30)
	ok("Seule, pas de petits", sim.elevage.betes_de(j.cle).size() == 1)
	sim.elevage.creer("poule", j.cle, Vector2(s.x, s.z), {"enclos": s.id, "sexe": "m"})
	jours(60)
	ok("Avec un coq, des poussins", sim.elevage.betes_de(j.cle).size() > 2, "%d bêtes" % sim.elevage.betes_de(j.cle).size())
	ok("…tant qu'il y a de la place", sim.elevage.places_libres(s) >= -0.01, str(sim.elevage.places_libres(s)))
	ok("Les petits restent dans l'enclos de leur mère", sim.elevage.betes_de(j.cle).all(func(b): return int(b.ferme.enclos) == int(f.ferme.enclos)))


func _monture() -> void:
	titre("À cheval")
	var p := point_plat_sec(Vector2(150, 330))
	var j := eleveur(p)
	var ch := sim.elevage.creer("cheval", j.cle, p + Vector2(1, 0), {"suit": 1})
	pas(j, Vector2(1, 0), 20)
	var a_pied: float = Vector2(j.pos.x, j.pos.z).distance_to(p)
	placer(j, p)
	ch.pos = j.pos
	act(j, "elv_monter", [ch.id])
	ok("En selle", int(j.get("monte", 0)) == int(ch.id), refus(j))
	ok("Tout le monde le sait", res.evenements(1, "lien").size() == 1 and int(res.evenements(1, "lien")[0].monte) == int(ch.id))
	p = Vector2(j.pos.x, j.pos.z)
	pas(j, Vector2(1, 0), 20)
	var a_cheval: float = Vector2(j.pos.x, j.pos.z).distance_to(p)
	ok("On va bien plus vite", a_cheval > a_pied * 1.5, "%.1f m contre %.1f m" % [a_cheval, a_pied])
	ok("Le cheval est sous le cavalier", ch.pos.distance_to(j.pos) < 0.01 and j.etat == "monte")
	var end := float(j.jauges.endurance)
	pas(j, Vector2(1, 0), 20, true)
	ok("Au galop, c'est lui qui se fatigue", float(j.jauges.endurance) >= end)
	ok("Un cheval ne nage pas", sim.eau.mode(j) == 0)
	act(j, "elv_descendre", [])
	ok("Descendre", not j.has("monte") and j.pos.distance_to(ch.pos) > 0.8, refus(j))
	var poulain := sim.elevage.creer("cheval", j.cle, Vector2(j.pos.x, j.pos.z), {"age": 5.0})
	act(j, "elv_monter", [poulain.id])
	ok("On ne monte pas un poulain", not j.has("monte"))
	var vache := sim.elevage.creer("vache", j.cle, Vector2(j.pos.x, j.pos.z))
	act(j, "elv_monter", [vache.id])
	ok("Ni une vache", not j.has("monte"))


func _attelage() -> void:
	titre("Carriole")
	var p := point_plat_sec(Vector2(150, 330))
	var j := eleveur(p)
	var c := {"id": 6000, "type": "carriole", "x": p.x + 1.0, "z": p.y, "angle": 0.0, "par": "Aude", "proprio": j.cle, "contenu": {}}
	sim.structures[6000] = c
	act(j, "vehicule", [6000])
	ok("Sans bête de trait, on ne la bouge pas", not j.has("tire") and refus(j).contains("trait"), refus(j))
	var b := sim.elevage.creer("boeuf", j.cle, p + Vector2(1, 1), {"suit": 1})
	act(j, "vehicule", [6000])
	ok("Avec un bœuf qui suit : attelée", int(j.get("tire", 0)) == 6000 and int(j.get("attele", 0)) == int(b.id), refus(j))
	sim.charge.maj(j)
	ok("Elle porte 500 kg et roule presque au pas de marche", sim.charge.contenance(c) == 500.0 and float(j.vitesse_charge) > 0.9, str(j.vitesse_charge))
	pas(j, Vector2(1, 0), 40)
	sim.charge.chaque_seconde()
	sim.elevage.chaque_seconde()
	ok("Le bœuf marche entre les brancards", b.pos.distance_to(j.pos) < 2.6 and Vector2(c.x, c.z).distance_to(Vector2(j.pos.x, j.pos.z)) > 3.0)
	act(j, "vehicule", [6000])
	ok("Dételer", not j.has("attele") and not j.has("tire"))


func _garde() -> void:
	titre("Chien de garde")
	var j := eleveur(point_plat_sec(Vector2(150, 330)))
	var c := sim.elevage.creer("chien", j.cle, Vector2(j.pos.x, j.pos.z), {"x": j.pos.x, "z": j.pos.z})
	var loup := {}
	for x in sim.joueurs.values():
		if x.has("bete") and x.bete.espece == "loup":
			loup = x
	res.vider()
	sim.elevage.chaque_seconde()
	ok("Tout est calme : silence", res.evenements(1, "chat").is_empty())
	loup.pos = c.pos + Vector3(6, 0, 0)
	sim.elevage.chaque_seconde()
	ok("Un loup rôde : il aboie", res.evenements(1, "chat").any(func(e): return e.texte.contains("Ouaf")))
	res.vider()
	sim.elevage.chaque_seconde()
	ok("…sans aboyer sans arrêt", res.evenements(1, "chat").is_empty())


func _fin() -> void:
	titre("Vendre, abattre")
	var j := eleveur()
	var v := sim.elevage.creer("cochon", j.cle, Vector2(j.pos.x, j.pos.z), {"suit": 1})
	var avant := int(j.bourse)
	act(j, "elv_vendre", [v.id])
	ok("L'éleveuse la reprend (60 % du prix au plus)", not sim.joueurs.has(v.id) and int(j.bourse) > avant and int(j.bourse) <= avant + 54, refus(j))
	v = sim.elevage.creer("cochon", j.cle, Vector2(j.pos.x, j.pos.z))
	act(j, "elv_abattre", [v.id])
	ok("Abattre demande un couteau", sim.joueurs.has(v.id), refus(j))
	sim.donner_a(j.inventaire, "Item_Out_Couteau", 1)
	act(j, "elv_abattre", [v.id])
	ok("Viande et cuir", not sim.joueurs.has(v.id) and int(j.inventaire.get("Item_Ali_ViandeCrue", 0)) >= 6, str(j.inventaire))
	var ch := sim.elevage.creer("chien", j.cle, Vector2(j.pos.x, j.pos.z))
	act(j, "elv_abattre", [ch.id])
	ok("Pas son chien", sim.joueurs.has(ch.id))


func _sauvegarde() -> void:
	titre("Sauvegarde")
	if FileAccess.file_exists(CHEMIN):
		DirAccess.remove_absolute(CHEMIN)
	nouvelle_sim(CHEMIN)
	var j := eleveur(point_plat_sec(Vector2(150, 330)))
	var s := enclos(j)
	sim.elevage.creer("vache", j.cle, Vector2(s.x, s.z), {"enclos": s.id, "nom": "Blanchette", "sexe": "f", "gestation": 5.0})
	sim.elevage.creer("chat", j.cle, Vector2(j.pos.x, j.pos.z), {"suit": 1, "nom": "Mistigri"})
	sim.sauvegarder()
	nouvelle_sim(CHEMIN)
	var l := sim.elevage.betes_de(j.cle)
	ok("Les bêtes sont là, avec leur nom", l.size() == 2 and l.any(func(b): return b.pseudo == "Blanchette"), str(l.map(func(b): return b.pseudo)))
	var v: Dictionary = l.filter(func(b): return b.pseudo == "Blanchette")[0]
	ok("…dans leur enclos, la gestation continue", int(v.ferme.enclos) == int(s.id) and float(v.ferme.gestation) == 5.0)
	ok("Le chat attend là où on l'a laissé", l.any(func(b): return b.pseudo == "Mistigri" and int(b.ferme.suit) == 0))
	DirAccess.remove_absolute(CHEMIN)
