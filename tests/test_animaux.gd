extends Node
## Animaux animés de Quaternius : modèles, tailles, allures, mort, mode créatif.
##   godot --headless res://tests/test_animaux.tscn
var total := 0
var bons := 0


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	ok("Douze modèles", Donnees.animaux.modeles.size() == 12)
	for s in BeteModele.MODELES:
		var p := Personnage.creer("bete_" + s, "")
		add_child(p)
		var b := p._bete as BeteModele
		var A := b._ap.get_animation_list() if b else PackedStringArray()
		ok("%s : modèle animé" % s, b != null and ["repos", "broute", "marche", "galop", "coup", "mort"].all(func(a): return a in A), str(A))
		if b == null:
			continue
		# le garrot du modèle, mesuré, est celui de l'espèce
		var mi: MeshInstance3D = b.find_children("*", "MeshInstance3D", true, false)[0]
		var h: float = mi.mesh.get_aabb().size.y * b._echelle * mi.get_parent().scale.y if mi.mesh.get_aabb().size.y > 1.0 else 0.0
		ok("%s : à sa taille" % s, h > float(b.forme.H) * 0.9 and h < float(b.forme.H) * 2.0, "garrot %.2f m, en tout %.2f m" % [b.forme.H, h])
		p.queue_free()
	var c := Personnage.creer("bete_cheval~50", "")
	add_child(c)
	ok("Un poulain est deux fois plus petit", is_equal_approx(c._bete.scale.x, 0.5) and c._haut_bete < 1.2, "%.2f" % c._haut_bete)
	ok("Les bêtes sans modèle gardent le leur", not Personnage.creer("bete_cochon", "")._bete is BeteModele and not Personnage.creer("bete_ours", "")._bete is BeteModele)
	var q := Personnage.creer("bete_cheval~60~cheval_blanc", "Neige")
	ok("Un poulain blanc", (q._bete as BeteModele).modele == "cheval_blanc" and is_equal_approx(q._bete.scale.x, 0.6))
	q.free()
	# les pattes suivent le chemin
	var l := Personnage.creer("bete_loup", "Loup")
	add_child(l)
	l.set_process(false)
	var b := l._bete as BeteModele
	l.etat = Personnage.ETAT_MARCHE
	for k in 40:
		l.position.x += 1.0 * 0.033
		l._animer_bete(0.033)
	ok("Au pas, il marche", b._joue == "marche" and absf(b._v - 1.0) < 0.1, "%s à %.2f m/s" % [b._joue, b._v])
	for k in 40:
		l.position.x += 5.0 * 0.033
		l._animer_bete(0.033)
	ok("À 5 m/s, il galope", b._joue == "galop", "%s à %.2f m/s" % [b._joue, b._v])
	l.etat = Personnage.ETAT_REPOS
	for k in 40:
		l._animer_bete(0.033)
	ok("Arrêté, il se repose", b._joue in ["repos", "repos2", "broute"], b._joue)
	l.etat = Gestes.BASE
	l._animer_bete(0.033)
	l.etat = Personnage.ETAT_REPOS
	l._animer_bete(0.033)
	ok("Il mord, jusqu'au bout du geste", b._joue == "coup")
	for k in 60:
		l._animer_bete(0.033)
	ok("Puis reprend", b._joue != "coup", b._joue)
	l.coucher_mort()
	ok("Mort, il reste couché", b._mort and b._ap.current_animation == "mort" or b._ap.assigned_animation == "mort")
	# mode créatif
	var cr := Creation.new()
	cr.ajouter({"g": "pnj", "nom": "Marguerite", "skin": "bete_vache", "posture": "debout", "x": 520.0, "y": Donnees.monde.hauteur(520, 560), "z": 560.0, "a": 0.0, "rayon": 6.0})
	Creatif.projet = cr
	get_window().size = Vector2i(1280, 720)
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	var cartes := sc.ui.articles("animaux")
	ok("Le rayon Animaux", cartes.size() > 28 and cartes.all(func(x): return Vignettes.contenu(x[0]) != null), "%d bêtes" % cartes.size())
	sc.choisir([1])
	await get_tree().process_frame
	await get_tree().process_frame
	ok("Une vache posée, à son nom", (sc.vue.noeuds[1].get_node("perso") as Personnage).bete and (sc.vue.noeuds[1].get_node("perso") as Personnage).etiquette.text == "Marguerite")
	sc.cam.position = Vector3(524, Donnees.monde.hauteur(524, 566) + 2.0, 566)
	sc.basculer_marche()
	var d0: Vector3 = sc.vue.noeuds[1].position
	for k in 400:
		sc._animer_habitants(0.05)
	ok("Elle va et vient, et on ne lui parle pas", sc.vue.noeuds[1].position.distance_to(d0) > 0.3 or sc._passants[1].has("but"), "%.1f m" % sc.vue.noeuds[1].position.distance_to(d0))
	ok("Pas de dialogue avec une vache", sc._parle_a == 0)
	sc.basculer_marche()
	print("ANIMAUX %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)
