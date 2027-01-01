extends BaseTest
## Lot 4 : apparence composée (code, calques, création), vêtements visibles, corpulence, âge, barbière, sauvegarde.
## Lancer : godot --headless res://tests/test_apparence.tscn

const CHEMIN := "user://test_apparence.json"


func _ready() -> void:
	preparer()
	nom_test = "APPARENCE"
	var t0 := Time.get_ticks_msec()
	for f in [_code, _calques, _image, _creation, _tenue, _corpulence, _age, _barbiere, _miroir, _corps, _pnj, _sauvegarde]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func compose(genes := {}) -> Dictionary:
	var a := Apparence.defaut(genes.get("sexe", "m"))
	a.merge(genes, true)
	return a


func arrive(id: int, nom: String, skin: String, options := {}) -> Dictionary:
	sim.ajouter_joueur(id, nom, skin, false, "", options)
	return sim.joueurs[id]


func act(j: Dictionary, type: String, args: Array) -> String:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


func porter(j: Dictionary, objet: String) -> void:
	sim.donner_a(j.inventaire, objet, 1, "correcte")
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, objet)[0].u))


func _code() -> void:
	titre("Le code d'apparence")
	var a := compose({"sexe": "f", "peau": 7, "cheveux": 12, "couleur": 6, "taille": 210, "marque": 5, "marque2": 1, "morpho": 2})
	var c := Apparence.encoder(a, {"gris": 2, "calvitie": 0, "tenue": {"torse": "Item_Arm_Gambison", "dos": "Item_Out_Hotte"}})
	ok("Nom de skin acceptable (%s)" % c, c.length() == Apparence.LONGUEUR and Apparence.est(c))
	var d := Apparence.decoder(c)
	ok("On relit exactement ce qu'on a écrit", Apparence.genes(d) == Apparence.genes(a) and d.gris == 2 and d.tenue == {"torse": "Item_Arm_Gambison", "dos": "Item_Out_Hotte"}, str(d))
	for t in [125, 171, 172, 210]:
		ok("Taille %d cm" % t, Apparence.decoder(Apparence.encoder(compose({"taille": t}))).taille == t)
	for faux in ["app_", "voyageur", c.left(-1), "app_x" + c.substr(5), c.left(5) + "z" + c.substr(6), "app_m000000000zz100000000000"]:
		ok("Code refusé : %s" % faux, not Apparence.est(faux))
	var v := Apparence.valider({"sexe": "f", "barbe": 4, "taille": 999, "peau": -3, "cheveux": "x", "marque": 2, "marque2": 2})
	ok("Un client qui triche retombe dans les bornes", v.barbe == 0 and v.taille == 210 and v.peau == 1 and v.marque2 == 0, str(v))
	for k in 60:
		var h := Apparence.au_hasard()
		if Apparence.valider(h) != h or not Apparence.est(Apparence.encoder(h)):
			ok("Tirage au hasard valide", false, str(h))
			return
	ok("60 tirages au hasard valides", true)


func _calques() -> void:
	titre("Un calque pour chaque choix")
	var D: Dictionary = Donnees.apparence
	var manque := []
	for paire in [["coiffures", "cheveux"], ["barbes", "barbe"], ["marques", "marque"], ["visages", "visage"], ["sourcils", "sourcils"]]:
		for i in range(1, 5 if paire[0] == "visages" else (D[paire[0]] as Array).size()):      # les visages suivants n'existent qu'en relief
			if not ResourceLoader.exists("res://personnages/calques/%s_%d.png" % [paire[1], i]):
				manque.append("%s_%d" % [paire[1], i])
	for p in ["tete", "torse", "jambes", "pieds", "ceinture"]:
		for o in D.vetements[p]:
			if o != "" and not ResourceLoader.exists("res://personnages/calques/vet_%s.png" % str(o).to_lower()):
				manque.append(o)
	ok("Aucun calque ne manque", manque.is_empty(), str(manque))
	var oublies := []
	for o in Donnees.objets:
		var e := str(Donnees.objets[o].get("emplacement", ""))
		if e in Apparence.PLACES and not o in D.vetements[e] and not Donnees.objets[o].has("patron"):      # sur mesure : voir test_couture
			oublies.append(o)
	ok("Tous les vêtements et sacs du jeu se voient", oublies.is_empty(), str(oublies))


func _image() -> void:
	titre("L'image composée")
	var nu := Apparence.composer(Apparence.decoder(Apparence.encoder(compose())))
	ok("256 pixels de côté, tête pleine", nu.get_width() == 256 and nu.get_pixel(48, 48).a > 0.99)
	var peau_claire := nu.get_pixel(88, 116)
	var fonce := Apparence.composer(Apparence.decoder(Apparence.encoder(compose({"peau": 8}))))
	ok("La peau change de couleur", fonce.get_pixel(88, 116).v < peau_claire.v * 0.6)
	var vetu := Apparence.composer(Apparence.decoder(Apparence.encoder(compose(), {"tenue": {"torse": "Item_Vet_TuniqueVeilleur"}})))
	ok("Une tunique couvre le torse", vetu.get_pixel(84, 100).b > vetu.get_pixel(84, 100).r)
	var haut := Vector2i(48, 14)          # sommet du crâne
	var brun := Apparence.composer(Apparence.decoder(Apparence.encoder(compose({"couleur": 0}))))
	var blanc := Apparence.composer(Apparence.decoder(Apparence.encoder(compose({"couleur": 0}), {"gris": 3})))
	var chauve := Apparence.composer(Apparence.decoder(Apparence.encoder(compose({"couleur": 0}), {"calvitie": 3})))
	ok("Des cheveux noirs qui blanchissent", brun.get_pixelv(haut).v < 0.25 and blanc.get_pixelv(haut).v > 0.5, "%s %s" % [brun.get_pixelv(haut), blanc.get_pixelv(haut)])
	ok("Un crâne qui se dégarnit laisse voir la peau", chauve.get_pixelv(haut).v > 0.7 and chauve.get_pixel(112, 44).v < 0.3, str(chauve.get_pixelv(haut)))
	Apparence.texture(Apparence.encoder(compose()))
	Apparence.texture(Apparence.encoder(compose({"cheveux": 4})))
	ok("Calques externes : vides en cheveux courts, dessinés en cheveux longs", Apparence.calques_externes(Apparence.encoder(compose())) == [false, false] and Apparence.calques_externes(Apparence.encoder(compose({"cheveux": 4}))) == [true, true])


func _creation() -> void:
	titre("Création")
	var a := compose({"sexe": "f", "taille": 158, "cheveux": 6, "couleur": 6, "morpho": 0})
	var j := arrive(1, "Aude", Apparence.encoder(a, {"gris": 3, "tenue": {"torse": "Item_Arm_Gambison"}}))
	ok("L'apparence choisie est enregistrée", Apparence.genes(Apparence.decoder(j.skin)) == a and j.apparence == a)
	ok("Le client ne s'offre ni gambison ni cheveux blancs", Apparence.decoder(j.skin).tenue.is_empty() and Apparence.decoder(j.skin).gris == 0, j.skin)
	ok("Maigre au départ : la corpulence suit", j.corpulence < -50)
	ok("Son code lui est donné à l'arrivée", res.appels(1, "s_bienvenue")[0][1][0].skin == j.skin)
	var b := arrive(2, "Bran", "voyageur")
	ok("Plus de skin complète : sans code, on a un corps ordinaire, en sous-vêtements", Apparence.est(b.skin) and b.apparence == Apparence.defaut() and Apparence.decoder(b.skin).tenue.is_empty())
	var c := arrive(3, "Cunégonde", "app_nimportequoi")
	ok("Code malformé : corps ordinaire, pas d'erreur", Apparence.est(c.skin) and c.apparence == Apparence.defaut(), c.skin)


func _tenue() -> void:
	titre("Les vêtements portés se voient")
	var j := arrive(1, "Aude", Apparence.encoder(compose()))
	var b := arrive(2, "Bran", "voyageur")
	b.pos = j.pos + Vector3(400, 0, 0)
	res.vider()
	porter(j, "Item_Vet_TuniqueToile")
	ok("Tunique enfilée : le code change", Apparence.decoder(j.skin).tenue == {"torse": "Item_Vet_TuniqueToile"}, j.skin)
	var vus := res.evenements(2, "apparence")
	ok("Tout le monde l'apprend, même loin", vus.size() == 1 and vus[0].skin == j.skin, str(vus))
	porter(j, "Item_Out_Hotte")
	porter(j, "Item_Vet_Chaperon")
	ok("Hotte et chaperon aussi", Apparence.decoder(j.skin).tenue.size() == 3)
	sim.desequiper(j, "torse")
	ok("Retirée, elle ne se voit plus", not Apparence.decoder(j.skin).tenue.has("torse"))
	sim.user(j, j.equipement.tete, 9999)
	ok("Un vêtement usé jusqu'à la corde disparaît", not Apparence.decoder(j.skin).tenue.has("tete"))


func _corpulence() -> void:
	titre("La corpulence suit l'alimentation")
	var j := arrive(1, "Aude", Apparence.encoder(compose()))
	var jour := float(sim.R.duree_jour)
	j.jauges.faim = 95.0
	for k in 7:
		sim.allure.entretenir(j, jour)
	ok("Une semaine de festins ne suffit pas", j.apparence.morpho == 1, str(j.corpulence))
	for k in 3:
		sim.allure.entretenir(j, jour)
	ok("Dix jours de jeu : ça se voit", j.apparence.morpho == 2 and Apparence.decoder(j.skin).morpho == 2, str(j.corpulence))
	j.jauges.faim = 50.0
	for k in 8:
		sim.allure.entretenir(j, jour)
	ok("Repas normaux : on en revient, lentement", j.apparence.morpho == 2 and j.corpulence < 60.0, str(j.corpulence))
	for k in 10:
		sim.allure.entretenir(j, jour)
	ok("… jusqu'à la silhouette d'avant", j.apparence.morpho == 1, str(j.corpulence))
	j.jauges.faim = 10.0
	for k in 10:
		sim.allure.entretenir(j, jour)
	ok("Dix jours de famine : décharné", j.apparence.morpho == 0, str(j.corpulence))


func _age() -> void:
	titre("L'âge se voit")
	var gris := []
	for a in [20, 30, 48, 58, 70]:
		var j := arrive(100 + a, "Perso%d" % a, Apparence.encoder(compose({"couleur": 0})))
		j.cle = "meme-tirage"
		sim.vie.definir_age(j, a)
		sim.allure.maj(j)
		gris.append(Apparence.decoder(j.skin).gris)
	ok("Les cheveux grisonnent avec les années", gris[0] == 0 and gris[1] == 0 and gris[4] == 3 and gris[2] <= gris[3] and gris[3] <= gris[4] and gris[3] >= 1, str(gris))
	var h := 0
	var f := 0
	for k in 200:
		var j := {"cle": "x%d" % k, "apparence": compose()}
		sim.vie.initialiser(j, 25)
		sim.vie.definir_age(j, 75)
		h += 1 if sim.allure.vieillesse(j)[1] == 3 else 0
		j.apparence = compose({"sexe": "f"})
		f += sim.allure.vieillesse(j)[1]
	ok("Une partie des hommes se dégarnit (%d sur 200), aucune femme" % h, h > 60 and h < 120 and f == 0)
	var j2 := arrive(1, "Vieux", Apparence.encoder(compose()), {"age": 40})
	var t1: Array = sim.allure.vieillesse(j2)
	ok("Le tirage est fixe pour un personnage", t1 == sim.allure.vieillesse(j2))


func _barbiere() -> void:
	titre("La barbière")
	var B: Dictionary = Donnees.apparence.barbier
	var j := arrive(1, "Aude", Apparence.encoder(compose({"taille": 180})))
	ok("Trop loin", act(j, "app_ouvrir", []) != "")
	j.pos = sim.monde.position_3d(float(B.x) + 1.0, float(B.z))
	act(j, "parler", ["barbiere"])
	ok("Elle annonce ses prix", res.evenements(1, "dialogue").size() == 1)
	act(j, "app_ouvrir", [])
	ok("Elle tend le miroir", res.evenements(1, "barbier").size() == 1 and not res.evenements(1, "barbier")[0].tout)
	var voulu := compose({"taille": 210, "peau": 8, "cheveux": 4, "barbe": 4})
	j.bourse = 3
	ok("Pas assez d'argent", act(j, "app_changer", [Apparence.encoder(voulu)]).contains("manque"))
	j.bourse = 100
	act(j, "app_changer", [Apparence.encoder(voulu)])
	ok("Coupe et barbe, payées %d" % (int(B.prix.cheveux) + int(B.prix.barbe)), j.apparence.cheveux == 4 and j.apparence.barbe == 4 and j.bourse == 100 - int(B.prix.cheveux) - int(B.prix.barbe), str(j.bourse))
	ok("Mais ni la taille ni la peau", j.apparence.taille == 180 and j.apparence.peau == 1)
	ok("Rien à changer : rien à payer", act(j, "app_changer", [Apparence.encoder(voulu)]) != "" and j.bourse == 90)
	ok("Demande malformée", act(j, "app_changer", ["app_zz"]) != "")
	var pos := Vector2(float(B.x), float(B.z))
	var autour := 0
	for k in 8:
		var q := pos + Vector2.from_angle(k * PI / 4.0) * 1.5
		autour += 0 if sim.batiments.bloque(sim.monde.position_3d(q.x, q.y), pos, 0) else 1
	ok("Elle est dans la rue, pas dans un mur", autour == 8, str(autour))


func _miroir() -> void:
	titre("/mj miroir et /mj corpulence")
	var j := arrive(1, "Aude", "voyageur")
	sim.admin.role_pour_tous = "test"
	res.vider()
	sim.admin.executer(j, "/mj miroir")
	ok("Le miroir s'ouvre, tout s'y règle", Apparence.est(j.skin) and res.evenements(1, "barbier").size() == 1 and res.evenements(1, "barbier")[0].tout)
	act(j, "app_changer", [Apparence.encoder(compose({"sexe": "f", "taille": 140, "peau": 6}))])
	ok("Tout se refait, gratuitement", j.apparence.sexe == "f" and j.apparence.taille == 140 and j.apparence.peau == 6)
	ok("… une seule fois", act(j, "app_changer", [Apparence.encoder(compose({"taille": 200}))]) != "" and j.apparence.taille == 140)
	sim.admin.executer(j, "/mj corpulence moi 80")
	ok("Corpulence forcée", Apparence.decoder(j.skin).morpho == 2)


func _corps() -> void:
	titre("Le corps du personnage")
	var petit := Personnage.creer(Apparence.encoder(compose({"taille": 125})), "Petit")
	var grand := Personnage.creer(Apparence.encoder(compose({"taille": 210})), "Grand")
	add_child(petit)
	add_child(grand)
	ok("1,25 m et 2,10 m", absf(petit.hauteur() - 1.25) < 0.01 and absf(grand.hauteur() - 2.10) < 0.01, "%.2f %.2f" % [petit.hauteur(), grand.hauteur()])
	ok("Les yeux sont à leur hauteur", petit.yeux().y < 1.2 and grand.yeux().y > 1.8, "%.2f %.2f" % [petit.yeux().y, grand.yeux().y])
	ok("L'étiquette garde sa taille", absf(petit.etiquette.global_transform.basis.get_scale().y - 1.0) < 0.01)
	var avant := petit.bras_d.position.x
	petit.changer_skin(Apparence.encoder(compose({"taille": 125, "morpho": 2}), {"tenue": {"dos": "Item_Out_Hotte"}}))
	ok("Il grossit : les épaules s'écartent, la hotte est sur son dos", petit.bras_d.position.x < avant and petit._sac != null)
	petit.changer_skin(Apparence.encoder(compose({"taille": 125})))
	ok("Hotte posée : plus rien sur le dos", petit._sac == null and is_equal_approx(petit.bras_d.position.x, avant))
	var n := 0
	for m in petit.find_children("*", "MeshInstance3D", true, false):
		n += 1 if m.material_override == petit._mat else 0
	ok("Toutes les pièces changent ensemble (%d)" % n, n == 18, str(n))
	for p in [petit, grand]:
		p.queue_free()


func _pnj() -> void:
	titre("PNJ composés, eux aussi")
	var roles: Dictionary = Donnees.apparence.pnj.roles
	var faux := []
	for r in roles:
		for n in ["Aubin", "Le Veilleur", "Berthe la marchande", "Mahaut"]:
			if not Apparence.est(Apparence.habiller(r, n)):
				faux.append([r, n])
	ok("Chaque rôle donne une apparence valable", faux.is_empty(), str(faux))
	ok("Toujours la même tête pour le même nom", Apparence.habiller("robot_0", "Gaspard") == Apparence.habiller("robot_0", "Gaspard") and Apparence.habiller("robot_0", "Gaspard") != Apparence.habiller("robot_0", "Thibaut"))
	ok("Les gardes portent le tabard", Apparence.decoder(Apparence.habiller("garde", "Renaud")).tenue.torse == "Item_Arm_Tabard")
	ok("Les bêtes ne sont pas habillées", Apparence.habiller("bete_loup", "Loup") == "bete_loup")
	var tous: Array = sim.joueurs.values().filter(func(j): return not str(j.skin).begins_with("bete_"))
	ok("Plus aucun PNJ en skin complète (%d vérifiés)" % tous.size(), tous.size() > 5 and tous.all(func(j): return Apparence.est(j.skin)))
	ok("Les teintures changent la couleur", Apparence.composer(Apparence.decoder(Apparence.encoder(compose(), {"tenue": {"torse": "Item_Vet_TuniqueToile"}, "teintes": [2, 0]}))).get_pixel(92, 100) != Apparence.composer(Apparence.decoder(Apparence.encoder(compose(), {"tenue": {"torse": "Item_Vet_TuniqueToile"}}))).get_pixel(92, 100))


func _sauvegarde() -> void:
	titre("Sauvegarde")
	if FileAccess.file_exists(CHEMIN):
		DirAccess.remove_absolute(CHEMIN)
	nouvelle_sim(CHEMIN)
	var a := compose({"taille": 190, "cheveux": 8, "barbe": 5})
	var j := arrive(1, "Aude", Apparence.encoder(a))
	porter(j, "Item_Vet_Braies")
	j.corpulence = 30.0
	sim.sauvegarder()
	nouvelle_sim(CHEMIN)
	var s2 := sim
	s2.ajouter_joueur(1, "Aude", Apparence.encoder(compose({"sexe": "f", "taille": 130})), false, "", {})
	var k: Dictionary = s2.joueurs[1]
	ok("De retour, on garde son corps (pas celui que l'accueil propose)", k.apparence == a and typeof(k.apparence.taille) == TYPE_INT, str(k.apparence))
	ok("… ses habits et sa corpulence", Apparence.decoder(k.skin).tenue == {"jambes": "Item_Vet_Braies"} and absf(k.corpulence - 30.0) < 0.1)
	s2.retirer_joueur(1)
	s2.ajouter_joueur(1, "Aude", Apparence.encoder(Apparence.defaut()), false, "", {})
	ok("Encore une fois : toujours le même corps", s2.joueurs[1].apparence == a)
	DirAccess.remove_absolute(CHEMIN)
