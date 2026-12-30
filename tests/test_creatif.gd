extends Node
## Mode créatif : le projet (annuler, enregistrer, modèles), la copie de la capitale, les murs, puis la scène elle-même.
## Lancer : godot --headless res://tests/test_creatif.tscn
var bons := 0
var total := 0


func ok(nom: String, cond: bool, detail := "") -> void:
	total += 1
	bons += 1 if cond else 0
	print("  %s    %s%s" % ["OK" if cond else "ÉCHEC", nom, "" if detail == "" else "  (%s)" % detail])


func _souris(ou: Vector2, bouton := 0, bas := false, relatif := Vector2.ZERO, ctrl := false) -> void:
	if bouton == 0:
		var e := InputEventMouseMotion.new()
		e.position = ou
		e.global_position = ou
		e.relative = relatif
		get_viewport().push_input(e)
	else:
		var e := InputEventMouseButton.new()
		e.position = ou
		e.global_position = ou
		e.button_index = bouton
		e.pressed = bas
		e.ctrl_pressed = ctrl
		get_viewport().push_input(e)
	await get_tree().process_frame
	await get_tree().physics_frame


## Comme un vrai joueur : cliquer une carte, poser, choisir, faire glisser, tirer une flèche, annuler.
func _a_la_souris(sc: Creatif, c: Creation) -> void:
	var m := Donnees.monde
	sc.choisir([])
	sc.regler_coupe(-1)
	sc.cam.position = Vector3(470, m.hauteur(470, 560) + 14.0, 572)
	sc.lacet = 0.0
	sc.tangage = -0.9
	sc._orienter()
	var milieu := Vector2(640, 260)
	sc.ui.ouvrir_rayon("rue")
	await get_tree().process_frame
	await get_tree().process_frame
	var carte: Button = sc.ui._choisies["kit:Barrel"]
	var ici := carte.get_global_rect().get_center()
	await _souris(ici)
	ok("La souris sur le catalogue ne vise pas le monde", sc.ui.survolee())
	await _souris(ici, 1, true)
	await _souris(ici, 1, false)
	ok("Cliquer une carte prend l'objet", sc.outil == "poser" and sc.cle == "kit:Barrel", "%s %s" % [sc.outil, sc.cle])
	var avant := c.elements.size()
	await _souris(milieu)
	ok("Le fantôme suit la souris", sc._fantome != null and sc._fantome.visible and not sc._place.is_empty())
	await _souris(milieu, 1, true)
	await _souris(milieu, 1, false)
	var id: int = c.elements.keys().max()
	ok("Cliquer le sol le pose", c.elements.size() == avant + 1 and c.elements[id].c == "kit:Barrel" and absf(float(c.elements[id].y) - m.hauteur(c.elements[id].x, c.elements[id].z)) < 0.1, str(c.elements[id]))
	await _souris(milieu, 4, true)
	ok("La molette tourne ce qu'on pose", is_equal_approx(sc.tour, 15.0), str(sc.tour))
	await _souris(milieu, 2, true)
	await _souris(milieu, 2, false)
	ok("Un clic droit bref range l'outil", sc.outil == "choisir")
	await _souris(milieu, 2, true)
	var l0 := sc.lacet
	await _souris(milieu, 0, false, Vector2(100, 0))
	await _souris(milieu, 2, false)
	ok("Bouton droit tenu : on regarde autour", not is_equal_approx(sc.lacet, l0))
	sc.lacet = 0.0
	sc._orienter()
	await get_tree().physics_frame
	var sur := sc.cam.unproject_position(Vector3(c.elements[id].x, float(c.elements[id].y) + 0.4, c.elements[id].z))
	await _souris(sur, 1, true)
	await _souris(sur, 1, false)
	ok("Cliquer le tonneau le choisit", sc.selection == [id], str(sc.selection))
	var x0 := float(c.elements[id].x)
	var h0 := c.histoire.size()
	await _souris(sur + Vector2(14, 6), 1, true)
	for k in 6:
		await _souris(sur + Vector2(14 + 20 * k, 6))
	await _souris(sur + Vector2(114, 6), 1, false)
	ok("Le faire glisser le déplace, en un seul geste", float(c.elements[id].x) > x0 + 1.0 and c.histoire.size() == h0 + 1, "%.2f -> %.2f, %d gestes" % [x0, c.elements[id].x, c.histoire.size() - h0])
	await get_tree().process_frame
	var o := sc.centre_selection()
	var e0: Dictionary = c.elements[id]
	var fl := sc.cam.unproject_position(o + Vector3.UP * sc._echelle(o) * 0.8)
	await _souris(fl, 1, true)
	for k in 5:
		await _souris(fl - Vector2(0, 12 * k))
	await _souris(fl - Vector2(0, 48), 1, false)
	ok("La flèche verte le lève, tout droit", float(c.elements[id].y) > float(e0.y) + 0.3 and is_equal_approx(float(c.elements[id].x), float(e0.x)), "%.2f -> %.2f" % [e0.y, c.elements[id].y])
	sc.tourner = true
	await get_tree().process_frame
	o = sc.centre_selection()
	var r0 := sc.cam.unproject_position(o + Vector3(sin(0.5), 0, cos(0.5)) * sc._echelle(o) * 0.95)
	var r1 := sc.cam.unproject_position(o + Vector3(sin(2.07), 0, cos(2.07)) * sc._echelle(o) * 0.95)
	await _souris(r0, 1, true)
	await _souris(r0.lerp(r1, 0.5))
	await _souris(r1)
	await _souris(r1, 1, false)
	ok("L'anneau le tourne d'un quart de tour", absf(angle_difference(deg_to_rad(float(c.elements[id].a)), deg_to_rad(float(e0.a) + 90.0))) < 0.3, "%.0f -> %.0f" % [e0.a, c.elements[id].a])
	sc.tourner = false
	for k in 4:
		if c.elements.has(id):
			sc.ui._ctrl(KEY_Z)
	ok("Quatre annulations : plus de tonneau", not c.elements.has(id))
	sc.prendre("choisir")


func _ready() -> void:
	var m := Donnees.monde
	print("== Le catalogue")
	var vides := []
	for c in Creation.D().catalogue:
		var x := FormesCreation.mesh(c)
		if x == null or x.get_surface_count() == 0:
			vides.append(c)
	ok("Chaque objet du catalogue a son modèle", vides.is_empty(), "%d objets %s" % [Creation.D().catalogue.size(), str(vides)])
	var genres := {}
	for p in Creation.D().postures:
		if str(p[0]).begins_with("g:"):
			genres[p[0]] = Gestes.LISTE.has(str(p[0]).substr(2))
		elif not p[0] in ["debout", "mains_jointes", "assis_siege"]:
			genres[p[0]] = Gestes.ETATS.has(p[0])
	ok("Chaque posture existe", not genres.values().has(false), str(genres))

	print("== Copie de la capitale")
	var avant := JSON.stringify(Donnees.capitale)
	var c := Creation.copie_capitale(m, "Essai")
	var n := {}
	for e in c.elements.values():
		n[e.g] = int(n.get(e.g, 0)) + 1
	ok("Toutes les maisons sont là", n.batiment == Donnees.capitale.batiments.size(), str(n))
	ok("L'enceinte garde ses douze angles, ses tours et ses deux portes", c.elements.values().any(func(e): return e.g == "mur" and e.style == "rempart" and e.points.size() == 12 and e.tours.size() == 12 and e.ouv.size() == 2))
	ok("Les habitants ont suivi", n.pnj >= 12, str(n.pnj))
	ok("La vraie ville n'a pas bougé", JSON.stringify(Donnees.capitale) == avant)
	var inconnus := c.elements.values().filter(func(e): return e.g == "objet" and FormesCreation.mesh(e.c, e.get("p", {})) == null)
	ok("Tout ce qui est copié se dessine", inconnus.is_empty(), str(inconnus.size()))

	print("== Annuler, rétablir")
	var id := c.ajouter({"g": "objet", "c": "kit:Barrel", "x": 430.0, "y": 5.0, "z": 520.0, "a": 0.0})
	c.modifier(id, {"x": 431.0})
	c.annuler()
	ok("Annuler rend la place d'avant", is_equal_approx(c.elements[id].x, 430.0))
	c.annuler()
	ok("Annuler encore retire l'objet", not c.elements.has(id))
	c.retablir()
	c.retablir()
	ok("Rétablir le remet, déplacé", c.elements.has(id) and is_equal_approx(c.elements[id].x, 431.0))
	c.commencer("Un geste")
	for k in 5:
		c.modifier(id, {"z": 520.0 + k})
	c.finir()
	c.annuler()
	ok("Un glissement s'annule d'un coup", is_equal_approx(c.elements[id].z, 520.0))

	print("== Bâtiments et contenu")
	var b := c.ajouter({"g": "batiment", "plan": "rue_taverne", "nom": "Test", "x": 520.0, "z": 600.0, "a": 30.0, "habit": "ville", "graine": 5})
	var y := Creation.base_y(c.elements[b], m)
	var t := c.ajouter({"g": "objet", "c": "forme:table", "x": 521.0, "y": y, "z": 600.5, "a": 30.0, "dans": b})
	ok("Un point dans la maison la retrouve", c.batiment_en(Vector3(521, y + 0.5, 600.5), m) == b)
	ok("Le contenu part avec la maison", c.avec_contenu([b]).size() == 2)
	var M := c.modele([b], "Taverne d'essai", m)
	ok("Un modèle emporte la maison et ses meubles", M.genre == "batiment" and M.elements.size() == 2)
	var neufs := c.poser_modele(M, Vector3(560, 0, 640), 120.0, m)
	var tb: Dictionary = c.elements[neufs[0]]
	var tt: Dictionary = c.elements[neufs[1]]
	var l0 := Batiments.vers_plan(Creation.emprise(c.elements[b]), 521.0, 600.5)
	var l1 := Batiments.vers_plan(Creation.emprise(tb), float(tt.x), float(tt.z))
	ok("Reposé et tourné, le meuble garde sa place dans la maison", l0.distance_to(l1) < 0.02 and int(tt.dans) == neufs[0] and absf(float(tt.y) - Creation.base_y(tb, m)) < 0.02, "%s %s" % [l0, l1])
	var s := Creation.structure(b, c.elements[b], m)
	ok("La maison donne une structure que le jeu connaît", Batiments.est_batiment(s) and s.modules.all(func(x): return Batiments.bati(x)))
	ok("Murs et sols se visent", VueCreation.faces(s, s.modules).size() > 600)

	ok("Les modèles fournis se posent, meubles compris", Creation.modeles_du_jeu().size() >= 7 and Creation.modeles_du_jeu().all(func(x): return c.poser_modele(x, Vector3(600, m.hauteur(600, 600), 600), 0.0, m).size() == x.elements.size()))

	print("== Fichier")
	c.nom = "Essai du test"
	c.fichier = ""
	ok("Enregistré", c.enregistrer() and FileAccess.file_exists(c.fichier), c.fichier)
	var d := Creation.ouvrir(c.fichier)
	ok("Relu à l'identique", d.elements.size() == c.elements.size() and JSON.stringify(d.elements[b]) == JSON.stringify(JSON.parse_string(JSON.stringify(c.elements[b]))))
	ok("Les numéros continuent après relecture", d.ajouter({"g": "objet", "c": "kit:Bag", "x": 1.0, "y": 0.0, "z": 1.0, "a": 0.0}) > c.elements.keys().max())
	ok("Le projet est dans la liste", Creation.liste().any(func(x): return x.nom == "Essai du test"))
	Creation.effacer(c.fichier)
	ok("Effacé", not FileAccess.file_exists(c.fichier))

	print("== Murs de maison : panneaux de 2 m, reste coupé")
	ok("7 m : trois panneaux et un de 1 m", FormesMaison.decouper(7.0).map(func(q): return q.l) == [2.0, 2.0, 2.0, 1.0] and FormesMaison.decouper(7.0)[3].coupe == 1.0, FormesMaison.compte(7.0))
	ok("6,2 m : trois panneaux un peu étirés, rien à couper", FormesMaison.decouper(6.2).size() == 3 and FormesMaison.decouper(6.2).all(func(q): return q.coupe == 0.0 and q.sx < 1.12))
	ok("5,9 m : trois panneaux un peu resserrés", FormesMaison.decouper(5.9).size() == 3 and FormesMaison.decouper(5.9).all(func(q): return q.sx > 0.95))
	ok("1,2 m : un seul morceau", FormesMaison.decouper(1.2).size() == 1)
	var somme := true
	for k in range(4, 400):
		var L := k * 0.05
		var l := FormesMaison.decouper(L)
		var fin := 0.0
		for q in l:
			somme = somme and absf(q.u - fin) < 0.002
			fin = q.u + q.l
		somme = somme and absf(fin - L) < 0.002
	ok("De 0,2 à 20 m, les morceaux remplissent exactement la longueur", somme)
	var pl := FormesCreation.Plat.new()
	for st in Creation.D().murs:
		if Creation.D().murs[st].genre != "maison":
			continue
		var e := {"g": "mur", "style": st, "points": [[0, 0], [7, 0], [7, 5], [0, 5]], "ferme": true, "niveaux": 2, "toit": "toit_tuile", "pans": {"0:1:0": "porte"}}
		var MM := FormesMaison.assembler(e, pl)
		var b0: AABB = MM.groupes.e0.get_aabb()
		ok("%s : deux étages, un toit, une porte" % Creation.D().murs[st].nom, MM.groupes.has("e1") and MM.groupes.has("toit") and MM.battants.has("e0") and b0.size.x > 7.0 and b0.size.x < 8.0, "%s" % b0)
	var droit := FormesMaison.assembler({"g": "mur", "style": "maison_pierre", "points": [[0, 0], [7, 0]]}, pl)
	var bd: AABB = droit.groupes.e0.get_aabb()
	ok("Un mur de 7 m fait 7 m", bd.position.x > -0.35 and bd.end.x < 7.35 and bd.end.x > 6.98, str(bd))
	var trou := FormesMaison.percer(PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(8, 6), Vector2(0, 6)]), [PackedVector2Array([Vector2(2, 2), Vector2(4, 2), Vector2(4, 5), Vector2(2, 5)])])
	var aire := 0.0
	for q in trou:
		for k in q.size():
			aire += q[k].cross(q[(k + 1) % q.size()]) * 0.5
	ok("Le plancher percé pour un escalier", absf(absf(aire) - 42.0) < 0.01, "%.2f" % aire)

	print("== Murs")
	var plat := FormesCreation.Plat.new()
	for st in Creation.D().murs:
		if Creation.D().murs[st].genre == "maison":
			continue
		var r := FormesMurs.assembler({"style": st, "points": [[0, 0], [10, 0], [10, 8]], "ouv": [{"s": 0, "u": 0.5, "t": "porte"}]}, plat)
		var bo: AABB = r.mur.get_aabb()
		ok("%s : un mur, une porte" % Creation.D().murs[st].nom, r.mur.get_surface_count() == 1 and r.battants != null and bo.size.x > 9.5 and bo.size.y > float(Creation.D().murs[st].haut) - 0.2, "%.1f x %.1f x %.1f" % [bo.size.x, bo.size.y, bo.size.z])
	var R := {"style": "rempart", "points": [[0, 0], [20, 0], [20, 20], [0, 20]], "ferme": true, "alt": 8.0, "ouv": [{"s": 0, "u": 0.5, "t": "fortifiee"}]}
	ok("Fermé, un rempart a quatre côtés et regarde dehors", FormesMurs.nb_cotes(R) == 4 and FormesMurs._normale(Vector2(0, 0), Vector2(20, 0), FormesMurs.sens(R)).y < 0.0)
	ok("Une porte fortifiée apporte ses deux tours", FormesMurs.tours(R).size() == 2)

	print("== La scène")
	get_window().size = Vector2i(1280, 720)
	print("  fenêtre ", get_viewport().get_visible_rect().size)
	var petit := Creation.vide("Scène")
	petit.ajouter({"g": "batiment", "plan": "rue_echoppe", "nom": "Échoppe", "x": 430.0, "z": 520.0, "a": 0.0, "habit": "ville", "graine": 3})
	petit.ajouter({"g": "mur", "style": "muret", "points": [[440, 520], [450, 520]], "ferme": false})
	petit.ajouter({"g": "pnj", "nom": "Aubin", "skin": Apparence.habiller("voyageur", "Aubin"), "x": 436.0, "y": m.hauteur(436, 526), "z": 526.0, "a": 0.0, "posture": "debout"})
	Creatif.projet = petit
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok("Chaque élément a son nœud", sc.vue.noeuds.size() == 3)
	var haut := Creation.base_y(petit.elements[1], m)
	var vise := sc.vue.viser(Vector3(430, haut + 2.0, 540), Vector3.FORWARD)
	ok("On vise le mur de la maison", vise.get("id", 0) == 1, str(vise))
	vise = sc.vue.viser(Vector3(430.3, haut + 2.5, 520.3), Vector3.DOWN)
	ok("On vise son plancher", vise.get("id", 0) == 1 and absf(vise.p.y - haut) < 0.03, str(vise))
	vise = sc.vue.viser(Vector3(480, 40, 560), Vector3.DOWN)
	ok("On vise le sol", vise.get("id", -1) == 0 and absf(vise.p.y - m.hauteur(480, 560)) < 0.05)
	sc.regler_coupe(9)
	await get_tree().physics_frame
	await get_tree().physics_frame
	vise = sc.vue.viser(Vector3(430.3, haut + 30.0, 520.3), Vector3.DOWN)
	ok("Sans les toits, le regard descend à l'étage", vise.get("id", 0) == 1 and vise.p.y < haut + 3.2, str(vise))
	sc.regler_coupe(0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	vise = sc.vue.viser(Vector3(430.3, haut + 30.0, 520.3), Vector3.DOWN)
	ok("Au rez-de-chaussée, il descend jusqu'au sol de la pièce", vise.get("id", 0) == 1 and absf(vise.p.y - haut) < 0.03, str(vise))
	# poser une table, sous le regard
	sc.cam.position = Vector3(430.3, haut + 9.0, 520.5)
	sc.lacet = 0.0
	sc.tangage = -PI * 0.5 + 0.001
	sc._orienter()
	sc.prendre("poser", "forme:table")
	sc._place = sc.placement("forme:table", sc.get_viewport().get_visible_rect().size * 0.5)
	var ids := sc.poser_ici()
	ok("Un meuble posé dans la maison lui appartient", ids.size() == 1 and int(petit.elements[ids[0]].get("dans", 0)) == 1, str(petit.elements.get(ids[0] if ids.size() else 0, {})))
	sc.prendre("choisir")
	petit.modifier(ids[0], {"a": 30.0})
	sc.choisir([ids[0]])
	sc.dupliquer()
	var ou_table := Vector2(float(petit.elements[ids[0]].x), float(petit.elements[ids[0]].z))
	sc._place = sc.placement("copie", sc.get_viewport().get_visible_rect().size * 0.5 + Vector2(0, 75))
	var dup := sc.poser_ici()
	ok("Dupliquer garde l'orientation", dup.size() == 1 and is_equal_approx(float(petit.elements[dup[0]].a), 30.0) and petit.elements[dup[0]].c == "forme:table", str(petit.elements.get(dup[0] if dup.size() else 0, {})))
	petit.annuler()
	petit.annuler()
	sc.prendre("choisir")
	sc.choisir([1])
	sc.pousser(Vector3(3, 0, 1))
	ok("Pousser la maison pousse la table", is_equal_approx(float(petit.elements[ids[0]].x), ou_table.x + 3.0) and is_equal_approx(float(petit.elements[1].x), 433.0))
	sc.pivoter(90.0)
	var tl := Batiments.vers_plan(Creation.emprise(petit.elements[1]), petit.elements[ids[0]].x, petit.elements[ids[0]].z)
	ok("Tourner la maison tourne la table avec elle", tl.x > 0.0 and tl.y > 0.0 and tl.x < 4.0 and tl.y < 6.0 and is_equal_approx(float(petit.elements[ids[0]].a), 90.0), str(tl))
	var ecart := float(petit.elements[ids[0]].y) - Creation.base_y(petit.elements[1], m)
	sc.pousser(Vector3(70, 0, 60))
	ok("Sur un autre terrain, la table reste posée sur le plancher", absf(float(petit.elements[ids[0]].y) - Creation.base_y(petit.elements[1], m) - ecart) < 0.001 and absf(Creation.base_y(petit.elements[1], m) - haut) > 0.05, "%.2f -> %.2f" % [haut, Creation.base_y(petit.elements[1], m)])
	petit.annuler()
	petit.annuler()
	petit.annuler()
	ok("Tout s'annule", is_equal_approx(float(petit.elements[1].x), 430.0) and is_equal_approx(float(petit.elements[1].a), 0.0))
	await _a_la_souris(sc, petit)
	# un mur tracé
	sc.prendre("mur", "rempart")
	sc._trace = [Vector2(470, 500), Vector2(490, 500), Vector2(490, 515)]
	sc.finir_mur(true)
	var mur: int = petit.elements.keys().max()
	ok("Un rempart tracé se ferme et prend ses tours", petit.elements[mur].ferme and petit.elements[mur].tours.size() == 3 and petit.elements[mur].has("alt"))
	sc.prendre("choisir")
	sc.choisir([mur])
	ok("Ses poignées : trois angles, trois milieux", sc._poignees.size() == 6, str(sc._poignees.size()))
	sc._couper_cote(0)
	ok("Un angle de plus, les tours suivent", petit.elements[mur].points.size() == 4 and petit.elements[mur].tours.keys().all(func(k): return int(k) in [0, 2, 3]), str(petit.elements[mur].tours.keys()))
	petit.modifier(mur, {"ouv": [{"s": 1, "u": 0.5, "t": "fortifiee", "larg": 3.6, "haut": 4.2}]})
	sc.poignee = {"point": 1}
	sc.selection = [mur]
	sc.supprimer()
	ok("Un angle de moins, la porte reste", petit.elements[mur].points.size() == 3 and petit.elements[mur].ouv.size() == 1 and int(petit.elements[mur].ouv[0].s) == 0, str(petit.elements[mur].ouv))
	await _maisons(sc, petit, m)
	# matières, arbres
	sc.matiere_batiment(1, "bas", "brique")
	ok("Le bas passe en briques, portes et fenêtres comprises", petit.elements[1].modules.filter(func(x): return int(x.n) == 0 and str(x.t).begins_with("mur_")).all(func(x): return str(x.t).begins_with("mur_brique")))
	var arbre: Array = m.ressources[0]
	var na := petit.ajouter({"g": "coupe", "res": int(arbre[0])})
	ok("Un arbre ôté est retenu", sc.vue.noeuds.has(na))
	petit.annuler()
	ok("Et revient si on annule", not sc.vue.noeuds.has(na) and not petit.elements.has(na))
	# l'inspecteur et le catalogue se construisent pour tout
	for x in [[1], [2], [3], [ids[0]], [1, 2], [mur]]:
		sc.choisir(x)
		await get_tree().process_frame
		await get_tree().process_frame
	sc.poignee = {"ouv": 0}
	sc.ui.a_rafraichir()
	await get_tree().process_frame
	await get_tree().process_frame
	var cartes := 0
	for r in Creation.D().rayons:
		sc.ui.ouvrir_rayon(r[0])
		cartes += sc.ui.articles(r[0]).size()
	ok("Catalogue et réglages s'ouvrent pour tout", cartes > 380, "%d cartes" % cartes)
	# la table d'architecte
	sc.dessiner(1)
	var ar: Architecte = sc.get_children().filter(func(x): return x is Architecte)[0]
	ar._etendre(-1, 0)
	var x0 := Batiments.vers_monde(Creation.emprise(petit.elements[1]), 0, 0)
	for j in int(ar.plan.d):
		ar.etage = 0
		ar.poser_ici(0, j, -1, "plancher")
	ar.entourer()
	ar.valider()
	ok("Agrandi à l'ouest, le reste de la maison ne bouge pas", ar.erreurs.is_empty() and Batiments.vers_monde(Creation.emprise(petit.elements[1]), 2, 0).distance_to(x0) < 0.02, "%s %s" % [ar.erreurs, petit.elements[1].x])
	# un personnage
	sc.ui.editer_pnj(3)
	var at: AtelierPnj = sc.ui.atelier
	at._nom.text = "Aubin le Bref"
	at._passant.text = "Il fait froid.\n\n Tiens, un étranger. "
	at.d = {"debut": "r1", "revoir": "", "repliques": [{"id": "r1", "texte": "Salut.", "reponses": [{"texte": "Salut.", "vers": ""}]}]}
	at.valider()
	var pn: Dictionary = petit.elements[3]
	ok("L'atelier rend le personnage complété", pn.nom == "Aubin le Bref" and pn.passant == ["Il fait froid.", "Tiens, un étranger."] and pn.dialogue.repliques.size() == 1 and sc.ui.atelier == null, str(pn.passant))
	# promenade
	sc.cam.position = Vector3(436, m.hauteur(436, 530) + 5.0, 530)
	await get_tree().physics_frame
	sc.basculer_marche()
	for k in 20:
		await get_tree().physics_frame
	ok("À pied, on est au sol", absf(sc._pieton.position.y - m.hauteur(sc._pieton.position.x, sc._pieton.position.z)) < 0.12, str(sc._pieton.position))
	sc.lacet = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	ok("Devant quelqu'un, on peut lui parler", sc._parle_a == 0 or sc._parle_a == 3)
	sc._parler(3)
	ok("Il répond", sc.ui.dialogue_ouvert())
	sc.ui.fin_dialogue()
	sc.basculer_marche()
	ok("On reprend le vol", not sc.marche)
	print("CREATIF %d/%d" % [bons, total])
	get_tree().quit(0 if bons == total else 1)


## Maisons tracées, panneaux qu'on change, escaliers qui ouvrent le plancher et qu'on monte à pied.
func _maisons(sc: Creatif, c: Creation, m: Monde) -> void:
	print("== Maisons tracées et escaliers")
	sc.ui.maison_etages = 2
	sc.prendre("mur", "maison_pierre")
	sc._trace = [Vector2(500, 540), Vector2(509, 540), Vector2(509, 547), Vector2(500, 547)]
	sc.finir_mur(true)
	var id: int = c.elements.keys().max()
	var e: Dictionary = c.elements[id]
	ok("Une maison de 9 m sur 7, deux étages, colombage en haut, un toit", e.g == "mur" and e.ferme and e.niveaux == 2 and e.mat_haut == "colombage" and e.toit == "toit_tuile", str(e))
	for k in 3:
		await get_tree().physics_frame
	var sol := FormesMaison.base(e, m)
	ok("On y est à l'intérieur", c.batiment_en(Vector3(504, sol + 0.1, 543), m) == id and c.batiment_en(Vector3(504, sol + 0.1, 549), m) == 0)
	sc._trace = [Vector2(500, 560), Vector2(508, 560.0), Vector2(508, 566)]
	sc.finir_mur(true)
	var tri: Dictionary = c.elements[c.elements.keys().max()]
	sc._trace = [Vector2(500, 560), Vector2(508, 560.0), Vector2(508, 566), Vector2(502.5, 566)]
	sc.finir_mur(true)
	var biais: Dictionary = c.elements[c.elements.keys().max()]
	ok("Trois points suffisent pour un rectangle, et le dernier angle se met d'équerre", tri.points.size() == 4 and is_equal_approx(tri.points[3][0], 500.0) and tri.has("toit") and is_equal_approx(biais.points[3][0], 500.0) and biais.has("toit"), "%s %s" % [tri.points, biais.points])
	c.annuler()
	c.annuler()
	# un panneau devient porte, un autre fenêtre à l'étage
	sc.prendre("panneau", "porte")
	_regarder(sc, Vector3(505, sol + 1.5, 556), Vector3(505, sol + 1.5, 547))
	sc._place = sc.panneau_vise(sc.get_viewport().get_visible_rect().size * 0.5)
	sc.changer_panneau()
	sc.prendre("panneau", "fenetre")
	_regarder(sc, Vector3(505, sol + 4.5, 556), Vector3(505, sol + 4.5, 547))
	for k in 2:
		await get_tree().physics_frame
	sc._place = sc.panneau_vise(sc.get_viewport().get_visible_rect().size * 0.5)
	sc.changer_panneau()
	ok("Un clic fait une porte, un autre une fenêtre à l'étage", c.elements[id].pans.values() == ["porte", "fenetre"] and str(c.elements[id].pans.keys()[0]).ends_with(":0") and str(c.elements[id].pans.keys()[1]).ends_with(":1"), str(c.elements[id].pans))
	# un escalier posé dedans
	sc.regler_coupe(0)
	for k in 3:
		await get_tree().physics_frame
	sc.prendre("poser", "compo:escalier_court")
	_regarder(sc, Vector3(503, sol + 9.0, 545.01), Vector3(503, sol, 545))
	sc._place = sc.placement("compo:escalier_court", sc.get_viewport().get_visible_rect().size * 0.5)
	var es := sc.poser_ici()
	ok("L'escalier posé ouvre l'étage", es.size() == 1 and c.elements[id].get("trous", []).size() == 1 and int(c.elements[id].trous[0].n) == 1, str(c.elements[id].get("trous")))
	sc.regler_coupe(-1)
	var x: Dictionary = c.elements[es[0]]
	for k in 3:
		await get_tree().physics_frame
	var haut := await _monter(sc, Vector3(float(x.x), sol + 0.3, float(x.z) + 1.0), 0.0, 2.6)
	ok("À pied, on monte à l'étage", absf(haut - sol - 3.0) < 0.12, "%.2f m" % (haut - sol))
	c.annuler()
	ok("Annuler l'escalier referme l'étage", not c.elements.has(es[0]) and c.elements[id].get("trous", []).is_empty())
	c.retablir()
	sc.choisir([es[0]])
	sc.supprimer()
	ok("Le supprimer aussi", c.elements[id].get("trous", []).is_empty())
	# une cloison tracée à l'intérieur suit la maison
	sc.regler_coupe(0)
	for k in 3:
		await get_tree().physics_frame
	sc.prendre("mur", "maison_cloison")
	sc._trace_dans = id
	sc._trace_y = sol
	sc._trace = [Vector2(505, 540.3), Vector2(505, 546.7)]
	sc.finir_mur(false)
	var cl: int = c.elements.keys().max()
	ok("Une cloison appartient à la maison", int(c.elements[cl].get("dans", 0)) == id and is_equal_approx(float(c.elements[cl].y), sol))
	sc.prendre("choisir")
	sc.choisir([id])
	sc.pousser(Vector3(12, 0, 0))
	ok("Pousser la maison pousse sa cloison", is_equal_approx(float(c.elements[cl].points[0][0]), 517.0) and is_equal_approx(float(c.elements[id].points[0][0]), 512.0))
	sc.dupliquer()
	ok("La copie prend la maison et sa cloison", sc.copie.get("elements", []).size() == 2)
	sc.prendre("choisir")

	# dans un bâtiment fait de modules
	var l := []
	for i in 3:
		for j in 4:
			for n in 2:
				l.append({"t": "plancher", "i": i, "j": j, "n": n})
	for i in 3:
		for n in 2:
			l.append({"t": "mur_bois", "i": i, "j": 0, "n": n, "c": 0})
			l.append({"t": "mur_bois_porte" if i == 1 and n == 0 else "mur_bois", "i": i, "j": 3, "n": n, "c": 2})
	for j in 4:
		for n in 2:
			l.append({"t": "mur_bois", "i": 0, "j": j, "n": n, "c": 3})
			l.append({"t": "mur_bois", "i": 2, "j": j, "n": n, "c": 1})
	var b := c.ajouter({"g": "batiment", "plan": "", "nom": "Grange", "x": 540.0, "z": 545.0, "a": 30.0, "habit": "ville", "graine": 5, "modules": l, "w": 3, "d": 4, "etages": 2, "toits": {}})
	sc.regler_coupe(0)
	for k in 3:
		await get_tree().physics_frame
	var s := Creation.emprise(c.elements[b])
	var y := Creation.base_y(c.elements[b], m)
	for genre in ["escalier_kit", "escalier_court"]:
		sc.prendre("poser", "compo:" + genre)
		var vis := Batiments.vers_monde(s, 1.3, 6.2)
		_regarder(sc, Vector3(vis.x, y + 9.0, vis.y + 0.01), Vector3(vis.x, y, vis.y))
		sc._place = sc.placement("compo:" + genre, sc.get_viewport().get_visible_rect().size * 0.5)
		es = sc.poser_ici()
		var tr: Array = c.elements[b].modules.filter(func(q): return q.t == "tremie")
		x = c.elements[es[0]]
		var pied := Batiments.vers_plan(s, float(x.x), float(x.z))
		ok("%s : au milieu d'une case, l'étage ouvert au-dessus" % genre, tr.size() == (2 if genre == "escalier_kit" else 1) and tr.all(func(q): return int(q.n) == 1 and int(q.i) == 0) and absf(pied.x - 1.0) < 0.01 and absf(fposmod(float(x.a) - 30.0 + 180.0, 360.0) - 180.0) < 0.01, "%s %s a=%s" % [tr, pied, x.a])
		sc.regler_coupe(-1)
		for k in 3:
			await get_tree().physics_frame
		var dv := Batiments.vers_monde(s, pied.x, pied.y + 0.35)
		haut = await _monter(sc, Vector3(dv.x, y + 0.3, dv.y), deg_to_rad(30.0), FormesCreation.montee("compo:" + genre, {})[0] / 1.6 + 0.8)
		ok("%s : on arrive à l'étage" % genre, absf(haut - y - 3.0) < 0.12, "%.2f m" % (haut - y))
		sc.choisir(es)
		sc.supprimer()
		ok("%s ôté, le plancher revient" % genre, c.elements[b].modules.filter(func(q): return q.t == "tremie").is_empty() and c.elements[b].modules.filter(func(q): return q.t == "plancher").size() == 24)
		sc.regler_coupe(0)
		for k in 3:
			await get_tree().physics_frame
	# un panneau d'un bâtiment
	sc.regler_coupe(-1)
	sc.prendre("panneau", "fenetre")
	var dehors := Batiments.vers_monde(s, 1.0, 14.0)
	var mur := Batiments.vers_monde(s, 1.0, 8.0)
	for k in 3:
		await get_tree().physics_frame
	_regarder(sc, Vector3(dehors.x, y + 1.5, dehors.y), Vector3(mur.x, y + 1.5, mur.y))
	sc._place = sc.panneau_vise(sc.get_viewport().get_visible_rect().size * 0.5)
	sc.changer_panneau()
	ok("Dans un bâtiment aussi, un clic change le panneau", c.elements[b].modules.any(func(q): return q.t == "mur_bois_fenetre" and int(q.i) == 0 and int(q.j) == 3 and int(q.c) == 2 and int(q.n) == 0))
	sc.prendre("choisir")
	c.retirer([b, id])


func _regarder(sc: Creatif, d: Vector3, vers: Vector3) -> void:
	var v := (vers - d).normalized()
	sc.cam.position = d
	sc.lacet = atan2(-v.x, -v.z)
	sc.tangage = clampf(asin(v.y), -PI * 0.5 + 0.001, PI * 0.5 - 0.001)
	sc._orienter()


## Marche tout droit pendant ce temps ; rend la hauteur où l'on arrive.
func _monter(sc: Creatif, d: Vector3, lacet: float, duree: float) -> float:
	sc.cam.position = d
	sc.basculer_marche()
	sc.lacet = lacet
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	var t := 0.0
	while t < duree:
		await get_tree().process_frame
		t += get_process_delta_time()
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	for k in 10:
		await get_tree().physics_frame
	var h := sc._pieton.position.y
	sc.basculer_marche()
	return h
