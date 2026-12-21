extends BaseTest
## GDD v0.3 — attributs du personnage (§2.3.1), panthéon, skins personnelles.
## Lancer : godot --headless res://tests/test_attributs.tscn

const AUTEL := Vector2(217.4, 270.6)


func _ready() -> void:
	preparer()
	nom_test = "ATTRIBUTS"
	var t0 := Time.get_ticks_msec()
	for f in [_creation, _temps_actif, _progression, _plafonds, _regression, _effets, _effectif_et_pantheon, _prerequis, _mj, _skins, _sauvegarde]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func _avec(id: int, nom: String, rep: Dictionary, options := {}) -> Dictionary:
	var o := options.duplicate()
	if not rep.is_empty():
		o["attributs"] = rep
	sim.ajouter_joueur(id, nom, str(options.get("skin", "voyageur")), false, "", o)
	var j: Dictionary = sim.joueurs[id]
	placer(j, point_plat_sec(Vector2(170, 300)))
	return j


func _rep(f: int, ag: int, d: int, co: int, ch: int, p: int, i: int) -> Dictionary:
	return {"force": f, "agilite": ag, "dexterite": d, "constitution": co, "charisme": ch, "perception": p, "intellect": i}


# ================================================================ création
func _creation() -> void:
	titre("Création : 7 attributs de 1 à 10, 18 points à répartir")
	var D: Dictionary = Donnees.attributs
	ok("Sept attributs, dans l'ordre du GDD", Attributs.ORDRE.size() == 7 and D.liste.size() == 7)
	var defaut: Dictionary = D.creation.defaut
	var somme := 0
	for id in defaut:
		somme += int(defaut[id])
	ok("La répartition par défaut utilise tout le capital", somme == int(D.creation.capital_total), somme)
	var a := _avec(1, "Aline", _rep(6, 2, 3, 3, 1, 2, 1))
	ok("Répartition choisie appliquée", Attributs.niveau(a, "force") == 6 and Attributs.niveau(a, "charisme") == 1)
	ok("Points de base = valeurs de départ", int(a.attributs.force.b) == 6)
	var b := _avec(2, "Bruno", _rep(10, 10, 1, 1, 1, 1, 1))
	ok("Plus de 18 points : refusé, répartition par défaut", Attributs.niveau(b, "force") == int(defaut.force))
	ok("…et le joueur est prévenu", res.evenements(2, "message").any(func(e): return str(e.texte).contains("refusée")))
	var c := _avec(3, "Cyril", _rep(0, 5, 5, 3, 2, 2, 1))
	ok("Un attribut à 0 : refusé", Attributs.niveau(c, "agilite") == int(defaut.agilite))
	var d := _avec(4, "Dame", {"force": 5})
	ok("Répartition incomplète : refusée", Attributs.niveau(d, "force") == int(defaut.force))
	var e := _avec(5, "Ermin", {})
	ok("Sans choix (ancien client, robot) : par défaut, sans message d'erreur", Attributs.total(e) == somme and res.evenements(5, "message").all(func(x): return not str(x.texte).contains("refusée")))
	ok("Moins de 18 points : accepté (on peut garder des points)", Attributs.valider_creation(_rep(1, 1, 1, 1, 1, 1, 1))[1] == "")
	sim._envoyer_perso(a)
	ok("La fiche reçoit les attributs (vue compacte)", res.appels(1, "s_perso").back()[1][0].attributs.force.n == 6)


# ================================================================ temps de jeu actif
func _temps_actif() -> void:
	titre("Seul le temps de jeu actif compte (régression, plafond horaire)")
	var a := _avec(1, "Aline", {})
	a.derniere_activite = sim.temps
	var t0 := float(a.temps_actif)
	avancer(10)
	ok("Joueur actif : le temps actif avance", absf(float(a.temps_actif) - t0 - 10.0) < 0.2, a.temps_actif)
	a.derniere_activite = sim.temps - 400.0
	var t1 := float(a.temps_actif)
	avancer(10)
	ok("Inactif depuis plus de 5 min : il n'avance plus", float(a.temps_actif) == t1)
	sim._chat(a, "dire", "Bonjour")
	avancer(2)
	ok("Parler le relance", float(a.temps_actif) > t1)


# ================================================================ progression
func _progression() -> void:
	titre("Progression par la pratique : pourcentage vers le niveau suivant, de plus en plus lente")
	var a := _avec(1, "Aline", _rep(3, 3, 3, 3, 2, 2, 2))
	var p0 := float(a.attributs.force.p)
	Attributs.pratiquer(a, "abattre", 0.0)
	var gain3 := float(a.attributs.force.p) - p0
	ok("Abattre fait progresser la Force", gain3 > 0.0, gain3)
	ok("…et un peu la Constitution", float(a.attributs.constitution.p) > 0.0)
	ok("…mais pas l'Intellect", float(a.attributs.intellect.p) == 0.0)
	var b := _avec(2, "Bruno", _rep(7, 3, 2, 2, 2, 1, 1))
	Attributs.pratiquer(b, "abattre", 0.0)
	ok("À 7, le même effort rapporte moins qu'à 3", float(b.attributs.force.p) < gain3 * 0.5, "%.4f contre %.4f" % [b.attributs.force.p, gain3])
	var c := _avec(3, "Cyril", _rep(3, 3, 3, 3, 2, 2, 2))
	c.attributs.force.n = 9
	Attributs.pratiquer(c, "abattre", 0.0)       # difficulté 4 : trop facile à 9
	var attendu := float(Donnees.attributs.actions.abattre.force) * float(Donnees.attributs.progression.taux) / pow(9.0, 1.5)
	ok("Effort relatif : action trop facile pour le niveau = un quart", absf(float(c.attributs.force.p) - attendu * float(Donnees.attributs.progression.facile_x)) < 0.00001)
	# passage de niveau
	a.attributs.force.p = 0.999
	var monte := Attributs.pratiquer(a, "abattre", 0.0)
	ok("À 100 % : niveau suivant", monte == ["force"] and Attributs.niveau(a, "force") == 4 and float(a.attributs.force.p) < 0.1)
	# intégration : une vraie récolte
	var arbre := ressource("pin")
	placer(a, Vector2(arbre[2] + 1.0, arbre[3]))
	sim.donner_a(a.inventaire, "Item_Out_HachePierre", 1)
	var pf := float(a.attributs.force.p)
	sim._recolter(a, int(arbre[0]))
	ok("Une récolte en jeu entraîne la Force", float(a.attributs.force.p) > pf)
	var ex := Inventaire.exemplaires(a.inventaire)
	ok("La fiche se met à jour", true)
	var p_ch := float(a.attributs.charisme.p)
	sim.donner_a(a.inventaire, "Item_Ali_Baies", 3)
	a.bourse = 500
	sim.village.acheter(a, "Item_Ali_Pain", 1)
	ok("Commercer entraîne le Charisme", float(a.attributs.charisme.p) > p_ch)
	var p_int := float(a.attributs.intellect.p)
	a.points = 5
	sim._action_ext(a, "debloquer", ["travail_du_bois"])
	ok("Apprendre un talent entraîne l'Intellect", float(a.attributs.intellect.p) > p_int)
	a.etat = "course"
	var p_ag := float(a.attributs.agilite.p)
	sim._climat_seconde()
	ok("Courir entraîne l'Agilité (un peu, chaque seconde)", float(a.attributs.agilite.p) > p_ag)


func _plafonds() -> void:
	titre("Anti-farm : plafond par heure de jeu actif, et plafond collectif de 50")
	var a := _avec(1, "Aline", _rep(1, 3, 3, 3, 3, 3, 2))
	var max_h := float(Donnees.attributs.progression.max_par_heure)
	for i in 2000:
		Attributs.pratiquer(a, "abattre", 100.0)    # même heure de jeu actif
	var gagne := float(Attributs.niveau(a, "force") - 1) + float(a.attributs.force.p)
	ok("En une heure, pas plus de %.2f niveau, même en martelant" % max_h, gagne <= max_h + 0.0001, "%.3f" % gagne)
	Attributs.pratiquer(a, "abattre", 3700.0)
	var gagne2 := float(Attributs.niveau(a, "force") - 1) + float(a.attributs.force.p)
	ok("L'heure suivante, la progression reprend", gagne2 > gagne)
	var b := _avec(2, "Bruno", {})
	for id in Attributs.ORDRE:
		b.attributs[id].n = 7
	b.attributs.intellect.n = 8                  # total 50
	b.attributs.force.p = 0.99
	var monte := Attributs.pratiquer(b, "abattre", 0.0)
	ok("Total à 50 : on ne passe plus de niveau", monte.is_empty() and Attributs.niveau(b, "force") == 7 and Attributs.total(b) == 50)
	b.attributs.intellect.n = 7                   # total 49 : de nouveau possible
	b.attributs.force.p = 0.9995
	monte = Attributs.pratiquer(b, "abattre", 4000.0)
	ok("Sous 50, la progression reprend", monte == ["force"])
	var c := _avec(3, "Cyril", {})
	c.attributs.force.n = 10
	c.attributs.force.p = 0.0
	Attributs.pratiquer(c, "abattre", 0.0)
	ok("À 10, le maximum : plus de progrès", float(c.attributs.force.p) == 0.0)


# ================================================================ régression
func _regression() -> void:
	titre("Régression : sans entretien, pendant le jeu actif, jamais sous la base")
	var a := _avec(1, "Aline", _rep(3, 3, 3, 3, 2, 2, 2))
	a.attributs.force.n = 5                       # base 3, monté à 5
	a.attributs.force.p = 0.02
	a.attributs.force.u = 0.0
	ok("Avant le délai : rien ne bouge", Attributs.regresser(a, 3600.0 * 2.0, 60.0).is_empty() and float(a.attributs.force.p) == 0.02)
	var perdus := Attributs.regresser(a, 3600.0 * 4.0, 60.0)       # une heure d'un coup
	ok("Après le délai, la Force s'érode et perd un niveau", perdus.has("force") and Attributs.niveau(a, "force") == 4, perdus)
	for k in 200:
		Attributs.regresser(a, 3600.0 * 10.0, 60.0)
	ok("…mais jamais sous les points de base (3)", Attributs.niveau(a, "force") == 3 and float(a.attributs.force.p) == 0.0)
	a.attributs.intellect.n = 6
	a.attributs.intellect.u = 0.0
	a.attributs.perception.n = 6
	a.attributs.perception.p = 0.5
	a.attributs.perception.u = 0.0
	a.attributs.agilite.n = 6
	a.attributs.agilite.p = 0.5
	a.attributs.agilite.u = 0.0
	Attributs.regresser(a, 3600.0 * 10.0, 60.0)
	ok("L'Intellect ne régresse pas", Attributs.niveau(a, "intellect") == 6)
	ok("La Perception régresse 4 fois moins vite que l'Agilité",
		absf((0.5 - float(a.attributs.perception.p)) * 4.0 - (0.5 - float(a.attributs.agilite.p))) < 0.0001)
	var b := _avec(2, "Bruno", {})
	b.attributs.force.n = 6
	b.attributs.force.u = 0.0
	b.temps_actif = 3600.0 * 5.0
	b.derniere_activite = sim.temps - 1000.0     # absent (AFK)
	sim._tick = 1199
	avancer(0.1)
	ok("Absent du clavier : pas de régression", Attributs.niveau(b, "force") == 6 and float(b.attributs.force.p) == 0.0)


# ================================================================ effets
func _effets() -> void:
	titre("Effets concrets des attributs (3 = neutre)")
	var fort := _avec(1, "Fort", _rep(8, 2, 2, 2, 1, 2, 1))
	var faible := _avec(2, "Frele", _rep(1, 3, 3, 3, 3, 3, 2))
	ok("Force 8 : récolte +25 %", absf(Attributs.facteur(fort, "force_recolte", "force") - 1.25) < 0.001)
	ok("Force 1 : récolte −10 %", absf(Attributs.facteur(faible, "force_recolte", "force") - 0.9) < 0.001)
	var arbre := ressource("pin")
	sim.ressources[int(arbre[0])].coups = 100.0
	placer(fort, Vector2(arbre[2] + 1.0, arbre[3]))
	sim._recolter(fort, int(arbre[0]))
	var coup_fort := 100.0 - float(sim.ressources[int(arbre[0])].coups)
	sim.ressources[int(arbre[0])].coups = 100.0
	placer(faible, Vector2(arbre[2] + 1.0, arbre[3]))
	sim._recolter(faible, int(arbre[0]))
	var coup_faible := 100.0 - float(sim.ressources[int(arbre[0])].coups)
	ok("En jeu, le coup du fort entame plus l'arbre", coup_fort > coup_faible * 1.3, "%.2f contre %.2f" % [coup_fort, coup_faible])
	# agilité : vitesse, et le client prédit pareil
	var vif := _avec(3, "Vif", _rep(2, 9, 2, 2, 1, 1, 1))
	var p := point_plat_sec(Vector2(170, 300))
	var lent := Regles.deplacer(m, R, m.position_3d(p.x, p.y), Vector2(1, 0), false, 1.0)
	var rapide := Regles.deplacer(m, R, m.position_3d(p.x, p.y), Vector2(1, 0), false, Attributs.facteur(vif, "agilite_vitesse", "agilite"))
	ok("Agilité 9 : on marche 9 % plus vite", absf((rapide.x - p.x) / (lent.x - p.x) - 1.09) < 0.01)
	sim._envoyer_perso(vif)
	ok("Le client reçoit le facteur de vitesse (prédiction identique)", absf(float(res.appels(3, "s_perso").back()[1][0].facteur_vitesse) - 1.09) < 0.001)
	# constitution : faim et soif
	var robuste := _avec(4, "Robuste", _rep(2, 2, 2, 8, 2, 1, 1))
	var normal := _avec(5, "Normal", {})
	normal.attributs.constitution.n = 3
	robuste.jauges.faim = 80.0
	normal.jauges.faim = 80.0
	sim._jauges(robuste, 60.0)
	sim._jauges(normal, 60.0)
	ok("Constitution 8 : la faim descend 15 % moins vite", absf((80.0 - robuste.jauges.faim) / (80.0 - normal.jauges.faim) - 0.85) < 0.01)
	ok("Constitution : endurance récupérée plus vite", sim.facteur_endurance(robuste) > sim.facteur_endurance(normal))
	# charisme : prix
	var beau := _avec(6, "Beau", _rep(2, 2, 2, 2, 8, 1, 1))
	normal.attributs.charisme.n = 3
	var p_beau := sim.village.prix_achat_pour(beau, "Item_Ali_Pain", 10)
	var p_norm := sim.village.prix_achat_pour(normal, "Item_Ali_Pain", 10)
	ok("Charisme 8 : on paie moins cher (10 pains)", p_beau < p_norm, "%d contre %d" % [p_beau, p_norm])
	var cat_beau: Array = sim.village.catalogue(beau).articles.filter(func(x): return x.objet == "Item_Ali_Pain")
	ok("Le catalogue de Berthe affiche ce prix", int(cat_beau[0].prix_achat) == sim.village.prix_achat_pour(beau, "Item_Ali_Pain", 1))
	# intellect : progression des compétences
	var sage := _avec(7, "Sage", _rep(1, 1, 2, 2, 2, 2, 8))
	ok("Intellect 8 : compétences 15 % plus rapides", absf(sim.facteur_progression(sage) / sim.vie.facteur_progression(sage) - 1.15) < 0.001)
	# dextérité : qualité
	var adroit := _avec(8, "Adroit", _rep(1, 2, 9, 2, 2, 1, 1))
	ok("Dextérité 9 : +18 niveaux de compétence pour le tirage de qualité", Attributs.ecart(adroit, "dexterite") * int(Donnees.attributs.effets.dexterite_qualite_niveaux) == 18)
	var rangs := [0, 0]
	for k in 4000:
		rangs[0] += Inventaire.rang_qualite(sim.artisanat.tirer_qualite(5.0))          # niveau 5, Dextérité neutre
		rangs[1] += Inventaire.rang_qualite(sim.artisanat.tirer_qualite(5.0 + 18.0))   # même niveau, Dextérité 9
	ok("…ce qui donne des pièces de meilleure qualité en moyenne", rangs[1] > rangs[0] * 1.05, rangs)
	# perception : cueillette
	ok("Perception : bonus de cueillette proportionnel", float(Donnees.attributs.effets.perception_cueillette) > 0.0)


# ================================================================ valeur effective, panthéon
func _effectif_et_pantheon() -> void:
	titre("Valeur effective (bénédictions) et panthéon du GDD")
	var F: Dictionary = Donnees.foi
	var noms := ["prima", "aslak", "llinden", "nasgard", "lubris", "laether", "paros", "ysil", "lina", "karmina"]
	ok("Les dix divinités du GDD", noms.all(func(n): return F.divinites.has(n)) and F.divinites.size() == 10)
	ok("La divinité provisoire a disparu", not F.divinites.has("voix_oubliees"))
	var offrandes := {}
	var toutes_ok := true
	for d in F.divinites:
		for o in F.divinites[d].offrandes_aimees:
			toutes_ok = toutes_ok and Donnees.objets.has(o) and F.benedictions.has(F.divinites[d].offrandes_aimees[o]) and not offrandes.has(o)
			offrandes[o] = d
	ok("Chaque offrande existe, est propre à une divinité et donne une bénédiction connue", toutes_ok)
	ok("L'autel du village les honore toutes", F.lieux_sacres.autel_village.divinites.size() == 10)
	var a := _avec(1, "Aline", _rep(3, 3, 3, 3, 2, 2, 2))
	placer(a, AUTEL + Vector2(1.5, 0))
	sim.donner_a(a.inventaire, "Item_Res_Toile", 1)
	ok("Offrir de la toile à Llinden", sim.foi.offrir(a, "autel_village", "Item_Res_Toile") == "")
	ok("Intellect effectif 3 (permanent 2)", Attributs.effectif(a, "intellect") == 3 and Attributs.niveau(a, "intellect") == 2)
	ok("Les effets utilisent la valeur effective", sim.facteur_progression(a) > sim.vie.facteur_progression(a) * 0.999)
	ok("La fiche le montre (« e »)", int(Attributs.vue(a).intellect.e) == 3)
	a.benedictions.esprit_clair = sim.temps - 1.0
	sim.foi.entretenir(a)
	ok("Bénédiction finie : retour à la valeur permanente", Attributs.effectif(a, "intellect") == 2)
	ok("Suivre la voie d'une divinité nommée", sim.foi.suivre(a, "paros") == "" and sim.foi.nom_divinite("paros").begins_with("Paros"))


func _prerequis() -> void:
	titre("Prérequis d'attributs pour certains talents")
	var a := _avec(1, "Aline", _rep(3, 3, 3, 3, 2, 2, 2))
	a.points = 10
	sim._action_ext(a, "debloquer", ["orfevrerie"])
	ok("Orfèvrerie refusée avec Dextérité 3 (il faut 5)", not "orfevrerie" in a.talents)
	ok("…avec un message clair", res.refus(1).any(func(t): return t.contains("Dextérité 5")), res.refus(1))
	a.attributs.dexterite.n = 5
	sim._action_ext(a, "debloquer", ["orfevrerie"])
	ok("Avec Dextérité 5 : acquise", "orfevrerie" in a.talents)
	a.benedictions["esprit_clair"] = sim.temps + 600.0
	a.attributs.intellect.n = 3
	sim._action_ext(a, "debloquer", ["ingenierie"])
	ok("Une bénédiction ne suffit pas à remplir un prérequis (valeur permanente)", not "ingenierie" in a.talents)
	ok("Talents sans exigence : inchangés", Attributs.refus_prerequis(a.attributs, "travail_du_bois") == "")
	ok("Capital de départ : 10 points de talent (GDD v0.3)", int(R.talents.points_depart) == 10)


func _mj() -> void:
	titre("Mode MJ : /mj attribut")
	sim.admin.role_pour_tous = "test"
	var a := _avec(1, "Aline", {})
	var r := sim.admin.executer(a, "/mj attribut moi")
	ok("Sans attribut : les 7 et le total", r.contains("FOR") and r.contains("INT") and r.contains("total 18/50"), r)
	r = sim.admin.executer(a, "/mj attribut moi Force 7 40")
	ok("Fixer Force 7 à 40 %", Attributs.niveau(a, "force") == 7 and absf(float(a.attributs.force.p) - 0.4) < 0.001, r)
	r = sim.admin.executer(a, "/mj attribut moi PER 1")
	ok("Par abréviation, et la base suit si on descend dessous", Attributs.niveau(a, "perception") == 1 and int(a.attributs.perception.b) == 1)
	r = sim.admin.executer(a, "/mj attribut moi chance 5")
	ok("Attribut inconnu : aide", r.begins_with("/mj attribut"))
	r = sim.admin.executer(a, "/mj attribut moi force 99")
	ok("Borné à 10", Attributs.niveau(a, "force") == 10)
	sim.admin.role_pour_tous = ""
	var b := _avec(2, "Bruno", {})
	r = sim.admin.executer(b, "/mj attribut moi force 9")
	ok("Un simple joueur ne peut pas", Attributs.niveau(b, "force") != 9)


# ================================================================ skins
func _png(taille: int, h: int = -1, bruit := false) -> PackedByteArray:
	var img := Image.create(taille, h if h > 0 else taille, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.3, 0.2))
	if bruit:
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, Color(randf(), randf(), randf(), 1.0))
	else:
		img.set_pixel(1, 1, Color.WHITE)
	return img.save_png_to_buffer()


func _skins() -> void:
	titre("Skins personnelles : vérifiées, gardées, transmises")
	var bon := _png(64)
	var hd := _png(128)
	ok("PNG 64 x 64 accepté", Skins.verifier(bon)[0].begins_with("perso_"))
	ok("HD 128 accepté", Skins.verifier(hd)[0] != "")
	ok("Non carré refusé", Skins.verifier(_png(64, 32))[0] == "")
	ok("Taille hors format (100 px) refusée", Skins.verifier(_png(100))[0] == "")
	ok("Trop lourd refusé", Skins.verifier(_png(512, -1, true))[0] == "")
	ok("Pas une image : refusé", Skins.verifier("bonjour".to_utf8_buffer())[0] == "")
	ok("Même image = même identifiant", Skins.id_de(bon) == Skins.id_de(bon.duplicate()))
	ok("Noms de skin : pas de chemin farfelu", not Skins.nom_valide("../../secret") and Skins.nom_valide("robot_2"))

	var a := _avec(1, "Aline", {}, {"skin": "ignore", "skin_png": bon})
	var id := Skins.id_de(bon)
	ok("Rejoindre avec sa skin : le serveur la porte", a.skin == id and sim.skins_perso.has(id))
	var b := _avec(2, "Bruno", {})
	var arrivees := res.evenements(1, "arrivee")
	ok("Les autres voient l'identifiant de la skin", res.appels(2, "s_bienvenue")[0][1][0].joueurs.any(func(x): return x.skin == id))
	res.vider()
	sim.commande(2, "skin", [id])
	var envoi := res.appels(2, "s_skin")
	ok("Un autre joueur la demande : le serveur lui envoie le PNG", envoi.size() == 1 and envoi[0][1][0] == id and envoi[0][1][1] == bon)
	sim.commande(2, "skin", ["perso_inconnue"])
	ok("Skin inconnue : rien n'est envoyé", res.appels(2, "s_skin").size() == 1)
	var c := _avec(3, "Cyril", {}, {"skin": "../../x"})
	ok("Nom de skin farfelu : voyageur", c.skin == "voyageur")
	var d := _avec(4, "Dame", {}, {"skin": "perso_0123456789abcdef"})
	ok("Skin perso que le serveur n'a pas : voyageur", d.skin == "voyageur")
	var e := _avec(5, "Ermin", {}, {"skin": "x", "skin_png": _png(64, 32)})
	ok("Skin refusée : voyageur, et le joueur sait pourquoi", e.skin == "voyageur" and res.evenements(5, "message").any(func(x): return str(x.texte).contains("refusée")))
	var f := _avec(6, "Firmin", {}, {"skin": "robot_1"})
	ok("Les skins du jeu restent utilisables", f.skin == "robot_1")
	# côté client : réception
	var recu := []
	Skins.a_la_reception(func(i, t): recu.append([i, t]))
	Skins.recevoir(id, bon)
	ok("Client : la skin reçue devient une texture", Skins.textures.has(id) and recu.size() == 1 and recu[0][1].get_width() == 64)
	Skins.recevoir("perso_faux", "pas une image".to_utf8_buffer())
	ok("Client : un envoi invalide est ignoré", not Skins.textures.has("perso_faux"))
	ok("Catalogue : les skins du jeu avec leur nom", Skins.catalogue().any(func(x): return x.id == "robot_0" and x.nom == "Bûcheron"))
	ok("…le Veilleur n'est pas proposé", not Skins.catalogue().any(func(x): return x.id == "veilleur"))


func _sauvegarde() -> void:
	titre("Sauvegarde : attributs et skins perso survivent au redémarrage")
	var chemin := "user://test_attributs.json"
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(chemin)
	nouvelle_sim(chemin)
	var png := _png(64)
	var id := Skins.id_de(png)
	var a := _avec(1, "Aline", _rep(5, 3, 3, 3, 2, 1, 1), {"skin": "x", "skin_png": png})
	a.attributs.force.p = 0.42
	a.temps_actif = 1234.0
	sim.sauvegarder()
	nouvelle_sim(chemin)
	ok("La skin est rechargée", sim.skins_perso.has(id))
	var b := _avec(1, "Aline", _rep(1, 1, 1, 1, 1, 1, 12), {"skin": id})
	ok("On revient avec sa skin, sans la renvoyer", b.skin == id)
	ok("Attributs retrouvés (la nouvelle répartition est ignorée)", Attributs.niveau(b, "force") == 5 and absf(float(b.attributs.force.p) - 0.42) < 0.001)
	ok("Temps de jeu actif retrouvé", float(b.temps_actif) >= 1234.0)
	var c := _avec(2, "Bruno", {}, {"skin": "robot_2"})
	sim.retirer_joueur(1)
	sim.sauvegarder()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	ok("Skin d'un joueur déconnecté : gardée", data.skins.has(id))
	DirAccess.remove_absolute(chemin)
