extends Node
## Mode créatif, suite : le relief, l'eau, les mines et les cartes vierges. Tout s'annule, s'enregistre, et la carte du jeu reste intacte.
## Lancer : godot --headless res://tests/test_terrain.tscn
var bons := 0
var total := 0
var sc: Creatif


func ok(nom: String, cond: bool, detail := "") -> void:
	total += 1
	bons += 1 if cond else 0
	print("  %s    %s%s" % ["OK" if cond else "ÉCHEC", nom, "" if detail == "" else "  (%s)" % detail])


func _images(n := 3) -> void:
	for k in n:
		await get_tree().process_frame


func _coup(quoi: String, p: Vector2, larg: float, sec := 1.0, force := 1.0) -> void:
	sc.prendre("relief", quoi)
	sc.ui.pinceau_larg = larg
	sc.ui.pinceau_force = force
	sc.sol.demarrer(Vector3(p.x, sc.monde.hauteur(p.x, p.y), p.y))
	for k in int(sec * 30.0):
		sc.sol.appliquer(p, 1.0 / 30.0)
	sc.sol.finir_coup()
	sc.prendre("choisir")


func _eau(genre: String, pts: Array, boucle := false) -> int:
	sc.prendre("eau", genre)
	sc._trace = pts.duplicate()
	sc.sol.finir_eau(boucle)
	sc.prendre("choisir")
	return sc.creation._prochain - 1


func _galerie(genre: String, pts: Array) -> int:
	sc.prendre("galerie", genre)
	for p: Vector3 in pts:
		sc._trace.append(Vector2(p.x, p.z))
		sc.sol.ys.append(p.y)
	sc.sol.finir_galerie()
	return sc.creation._prochain - 1


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var jeu := Donnees.monde
	var h_jeu := hash(jeu.hauteurs)
	var n_jeu: int = jeu.ressources.size()
	Creatif.projet = Creation.carte_neuve("Essai", "plaine", 7)
	sc = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	var c := sc.creation
	var m := sc.monde
	ok("Une carte vierge : 1 km, sans rien dessus", m.taille == jeu.taille and c.elements.is_empty() and m.base == "", "%d éléments" % c.elements.size())
	ok("Le jeu garde sa carte à part", m != jeu and hash(jeu.hauteurs) == h_jeu)
	await _relief(c, m)
	await _eaux(c, m)
	await _a_la_souris(c, m)
	await _mines(c, m)
	await _garder(c, m)
	sc.queue_free()
	await _images(3)
	ok("En sortant, la carte du jeu est revenue, intacte", Donnees.monde == jeu and hash(jeu.hauteurs) == h_jeu and jeu.ressources.size() == n_jeu and jeu.eaux.is_empty())
	_cartes(jeu)
	print("TERRAIN %d/%d" % [bons, total])
	get_tree().quit(0 if bons == total else 1)


func _souris(ou: Vector2, bouton := 0, bas := false, relatif := Vector2.ZERO, ctrl := false) -> void:
	if bouton == 0:
		var e := InputEventMouseMotion.new()
		e.position = ou
		e.global_position = ou
		e.relative = relatif
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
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



## Comme un vrai joueur : la carte du catalogue, le bouton tenu, le tracé à la souris.
func _a_la_souris(c: Creation, m: Monde) -> void:
	print("À la souris")
	sc.regler_coupe(-1)
	sc.cam.position = Vector3(850, m.hauteur(850, 850) + 30.0, 870)
	sc.lacet = 0.0
	sc.tangage = -1.0
	sc._orienter()
	var milieu := Vector2(640, 240)
	sc.ui.ouvrir_rayon("relief")
	await _images(3)
	var ici: Vector2 = sc.ui._choisies["relief:monter"].get_global_rect().get_center()
	await _souris(ici)
	await _souris(ici, 1, true)
	await _souris(ici, 1, false)
	ok("Cliquer une carte prend le pinceau", sc.outil == "relief" and sc.cle == "monter", sc.outil + " " + sc.cle)
	await _souris(milieu)
	var r := sc.rayon()
	var v := sc.vue.sol(r[0], r[1])
	ok("Le rond suit la souris", sc.sol._rond != null and sc.sol._rond.visible)
	var h0 := m.hauteur(v.x, v.z)
	var nb := c.elements.size()
	Input.parse_input_event(_bouton(milieu, true))
	for k in 40:
		await get_tree().process_frame
	Input.parse_input_event(_bouton(milieu, false))
	await _images(4)
	ok("Bouton tenu, le sol monte ; relâché, c'est fait", m.hauteur(v.x, v.z) > h0 + 0.05 and sc.sol.coup.is_empty() and c.elements.size() > nb, "+%.2f m" % (m.hauteur(v.x, v.z) - h0))
	c.annuler()
	await _images()
	# une rivière d'un trait, bouton tenu
	sc.ui.choisir_article("eau:ruisseau")
	nb = c.elements.size()
	await _souris(Vector2(400, 200))
	Input.parse_input_event(_bouton(Vector2(400, 200), true))
	await _images(2)
	for k in 12:
		var q := Vector2(400 + k * 30, 200 + sin(k * 0.7) * 30.0)
		await _souris(q)
		await _images(2)
	Input.parse_input_event(_bouton(Vector2(730, 200), false))
	await _images(4)
	var eaux := c.elements.values().filter(func(e): return e.g == "eau" and e.genre == "ruisseau")
	ok("Un ruisseau dessiné d'un trait", eaux.size() == 1 and sc._trace.is_empty(), "%d points" % (0 if eaux.is_empty() else (eaux[0].points as Array).size()))
	sc.prendre("choisir")
	await _images()
	# choisir l'eau d'un clic, tirer un de ses points
	var id: int = c.elements.find_key(eaux[0]) if not eaux.is_empty() else 0
	if id != 0:
		sc.choisir([id])
		await _images()
		ok("Son panneau s'ouvre, avec ses poignées", sc._poignees.size() >= (eaux[0].points as Array).size())
		sc.choisir([])
		c.annuler()
	await _images()
	# une galerie, angle par angle
	sc.regler_coupe(-2)
	sc.ui.choisir_article("galerie:galerie")
	sc.vue.mines.y_travail = m.hauteur(850, 850) - 8.0
	nb = c.elements.size()
	for q in [Vector2(420, 200), Vector2(560, 180), Vector2(700, 260)]:
		await _souris(q)
		await _souris(q, 1, true)
		await _souris(q, 1, false)
	ok("Trois clics, trois angles, à la profondeur voulue", sc._trace.size() == 3 and sc.sol.ys.size() == 3 and absf(float(sc.sol.ys[2]) - m.hauteur(850, 850) + 8.0) < 0.3, str(sc.sol.ys))
	sc.finir_mur()
	await _images()
	ok("Clic droit ou Entrée : la galerie est creusée", c.elements.size() == nb + 1 and sc._trace.is_empty() and sc.vue.sous)
	# un chemin dessus, à la souris : il s'accroche au milieu de la galerie et en prend la hauteur
	sc.ui.ouvrir_rayon("mines")
	await _images(2)
	sc.ui.choisir_article("chemin:dalles")
	ok("Prendre un chemin garde la vue sous terre", sc.outil == "chemin" and sc.vue.sous)
	for q in [Vector2(430, 200), Vector2(560, 182), Vector2(690, 254)]:
		await _souris(q)
		await _souris(q, 1, true)
		await _souris(q, 1, false)
	ok("Trois clics sur son sol", sc._trace.size() == 3 and sc.sol.ys.all(func(y): return absf(float(y) - m.hauteur(850, 850) + 8.0) < 0.4), str(sc.sol.ys))
	sc._renoncer()
	await _images()
	var pose: Dictionary = c.elements.get(c._prochain - 1, {})
	ok("Clic droit : le chemin est posé, et se voit", Routes.dessous(pose) and sc.vue.mines._tapis.get(c._prochain - 1, []).size() == 1 and not sc.vue.mines.chemins.has(-1), str(pose))
	sc.cam.position.x -= 200.0
	var avant_y := c.elements.size()
	sc._ajouter_point()
	ok("Loin de toute galerie, rien ne se pose", sc._trace.is_empty() and c.elements.size() == avant_y, str(sc._trace))
	sc.cam.position.x += 200.0
	sc.prendre("choisir")
	c.annuler()
	await _images()
	c.annuler()
	await _images()
	sc.regler_coupe(-1)


func _bouton(ou: Vector2, bas: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = ou
	e.global_position = ou
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = bas
	return e


func _relief(c: Creation, m: Monde) -> void:
	print("Relief")
	var p := Vector2(300, 300)
	c.commencer("Essai")
	var tonneau := c.ajouter({"g": "objet", "c": "kit:Barrel", "x": 302.0, "z": 300.0, "y": m.hauteur(302, 300), "a": 0.0})
	var maison := c.ajouter({"g": "batiment", "plan": "maison_etage", "nom": "Maison", "x": 330.0, "z": 300.0, "a": 0.0, "graine": 3})
	c.finir()
	await _images()
	var h0 := m.hauteur(p.x, p.y)
	var avant := m.hauteurs.duplicate()
	var loin := m.hauteur(340, 340)
	_coup("monter", p, 20.0)
	await _images()
	var h1 := m.hauteur(p.x, p.y)
	ok("« Monter » fait une butte", h1 > h0 + 2.0, "%.1f → %.1f m" % [h0, h1])
	ok("Elle s'arrête au bord du pinceau", is_equal_approx(m.hauteur(312, 300), _h(avant, m, 312, 300)) and is_equal_approx(m.hauteur(340, 340), loin))
	ok("Un tonneau posé là monte avec le sol", absf(float(c.elements[tonneau].y) - m.hauteur(302, 300)) < 0.02, "%.2f / %.2f" % [float(c.elements[tonneau].y), m.hauteur(302, 300)])
	var dt: float = sc.visuel.terrain.get_data().get_height(Vector3(300, 0, 300))
	ok("Le terrain affiché est bien celui-là", absf(dt - h1) < 0.02, "%.2f" % dt)
	c.annuler()
	await _images()
	ok("Ctrl+Z remet le sol, et le tonneau", absf(m.hauteur(p.x, p.y) - h0) < 0.02 and absf(float(c.elements[tonneau].y) - m.hauteur(302, 300)) < 0.02, "%.2f" % m.hauteur(p.x, p.y))
	c.retablir()
	await _images()
	ok("Ctrl+Y la refait", absf(m.hauteur(p.x, p.y) - h1) < 0.02)
	_coup("creuser", Vector2(260, 300), 16.0)
	ok("« Creuser » fait un trou", m.hauteur(260, 300) < _h(avant, m, 260, 300) - 1.5)
	sc.ui.pinceau_cible_fixe = true
	sc.ui.pinceau_cible = 20.0
	_coup("aplanir", Vector2(330, 300), 40.0, 3.0, 4.0)
	sc.ui.pinceau_cible_fixe = false
	await _images()
	ok("« Aplanir » met de niveau, à la hauteur voulue", absf(m.hauteur(330, 300) - 20.0) < 0.1 and absf(m.hauteur(334, 304) - 20.0) < 0.1, "%.2f" % m.hauteur(330, 300))
	ok("La maison est montée avec le sol", absf(Creation.sol_de(c.elements[maison], m) - 20.0) < 0.3)
	var a := Vector2(360, 380)
	var b := Vector2(420, 380)
	sc.prendre("relief", "rampe")
	sc.ui.pinceau_larg = 10.0
	sc.sol.demarrer(Vector3(a.x, 15.0, a.y))
	sc.sol.coup.fin = Vector3(b.x, 27.0, b.y)
	sc.sol.finir_coup()
	ok("« Pente » relie deux hauteurs, régulièrement", absf(m.hauteur(390, 380) - 21.0) < 0.2 and absf(m.hauteur(375, 380) - 18.0) < 0.2, "%.1f %.1f" % [m.hauteur(375, 380), m.hauteur(390, 380)])
	_coup("retablir", p, 30.0, 4.0, 4.0)
	ok("« Rendre le sol d'origine » efface ce qu'on a sculpté", absf(m.hauteur(p.x, p.y) - _h(avant, m, p.x, p.y)) < 0.06, "%.2f / %.2f" % [m.hauteur(p.x, p.y), _h(avant, m, p.x, p.y)])
	sc.prendre("peindre", str(int(Creation.D().sols[1][0])))
	sc.ui.pinceau_larg = 12.0
	sc.sol.demarrer(Vector3(500, m.hauteur(500, 500), 500))
	for k in 10:
		sc.sol.appliquer(Vector2(500, 500), 0.03)
	sc.sol.finir_coup()
	var i := 500 * m.taille + 500
	ok("« Peindre » change la matière du sol", sc.vue.relief.peint[i] == int(Creation.D().sols[1][0]) and sc.vue.relief.dose[i] > 200)
	c.annuler()
	await _images()
	ok("Et s'annule", sc.vue.relief.peint[i] == 255)
	sc.prendre("choisir")


static func _ecart(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var d := 0.0
	for i in a.size():
		d = maxf(d, absf(a[i] - b[i]))
	return d


static func _h(h: PackedFloat32Array, m: Monde, x: float, z: float) -> float:
	return h[int(z) * m.taille + int(x)]


func _eaux(c: Creation, m: Monde) -> void:
	print("Rivières, lacs, douves")
	# une pente de 30 m vers 12 m
	sc.prendre("relief", "rampe")
	sc.ui.pinceau_larg = 110.0
	sc.sol.demarrer(Vector3(600, 30.0, 300))
	sc.sol.coup.fin = Vector3(600, 12.0, 520)
	sc.sol.finir_coup()
	var avant := m.hauteurs.duplicate()
	c.commencer("Essai")
	var banc := c.ajouter({"g": "objet", "c": "kit:Barrel", "x": 608.0, "z": 400.0, "y": m.hauteur(608, 400), "a": 0.0})
	c.finir()
	var r := _eau("riviere", [Vector2(600, 310), Vector2(612, 360), Vector2(592, 420), Vector2(600, 510)])
	await _images()
	var R: Dictionary = sc.vue.relief.profils[r]
	var descend := true
	for k in R.niv.size() - 1:
		descend = descend and R.niv[k + 1] <= R.niv[k] + 0.001
	ok("Une rivière descend d'un bout à l'autre, sans jamais remonter", descend and R.chute > 12.0, "de %.1f à %.1f m" % [R.haut, R.bas])
	var fond := true
	for k in range(4, R.l.size() - 4):
		fond = fond and m.profondeur_eau(R.l[k].x, R.l[k].y) > 0.6
	ok("Elle creuse son lit, et il y a de l'eau partout dedans", fond)
	ok("À côté, c'est sec", m.profondeur_eau(640, 400) <= 0.0 and m.niveau(640, 400) < m.hauteur(640, 400))
	ok("La surface se dessine, et suit la pente", not sc.vue._nappes.is_empty() and _nappe_penche())
	ok("Cliquer l'eau la choisit", sc.vue.sous_le_clic(Vector3(R.l[10].x, R.niv[10], R.l[10].y)) == r)
	ok("Ce qui était sur la rive suit la berge", absf(float(c.elements[banc].y) - m.hauteur(608, 400)) < 0.05, "%.2f / %.2f" % [float(c.elements[banc].y), m.hauteur(608, 400)])
	var n := _eau("ruisseau", [Vector2(600, 510), Vector2(640, 440)])
	var N: Dictionary = sc.vue.relief.profils[n]
	ok("Tracé de bas en haut, le ruisseau descend quand même, et rejoint la rivière", N.sens == -1 and absf(N.niv[0] - R.niv[R.niv.size() - 1]) < 0.25, "%.2f / %.2f" % [N.niv[0], R.niv[R.niv.size() - 1]])
	c.annuler()
	c.annuler()
	await _images()
	ok("Annuler rend le sol d'avant la rivière", _ecart(m.hauteurs, avant) < 0.011 and m.profondeur_eau(R.l[10].x, R.l[10].y) <= 0.0)
	c.retablir()
	await _images()
	# un lac en haut, avec une île
	var l := _eau("lac", [Vector2(180, 180), Vector2(230, 175), Vector2(245, 220), Vector2(210, 245), Vector2(170, 225)])
	await _images()
	var L: Dictionary = sc.vue.relief.profils[l]
	ok("Un lac est de niveau, et profond au milieu", L.chute == 0.0 and m.profondeur_eau(205, 210) > 2.0, "%.1f m de fond" % m.profondeur_eau(205, 210))
	sc.ui.pinceau_cible_fixe = true
	sc.ui.pinceau_cible = L.haut + 1.5
	_coup("aplanir", Vector2(205, 210), 16.0, 3.0, 4.0)
	sc.ui.pinceau_cible_fixe = false
	await _images()
	ok("On peut y faire une île", m.hauteur(205, 210) > L.haut + 1.0 and m.profondeur_eau(222, 205) > 1.0)
	c.modifier(l, {"dn": -1.0})
	await _images()
	ok("Baisser le lac : la surface baisse, l'île reste", absf(float(sc.vue.relief.profils[l].haut) - L.haut + 1.0) < 0.05 and m.hauteur(205, 210) > L.haut, "%.1f" % m.hauteur(205, 210))
	var d := _eau("douves", [Vector2(700, 700), Vector2(740, 700), Vector2(740, 740), Vector2(700, 740)])
	await _images()
	ok("Des douves font le tour, le milieu reste sec", m.profondeur_eau(720, 700) > 1.0 and m.profondeur_eau(700, 720) > 1.0 and m.profondeur_eau(720, 720) <= 0.0 and sc.vue.relief.profils[d].chute == 0.0)
	c.commencer("Route")
	var route := c.ajouter({"g": "route", "genre": "terre", "points": [[560, 400], [650, 400]], "larg": 4.0, "courbe": false})
	c.finir()
	await _images()
	ok("Une route qui croise la rivière sait qu'il faut un pont", Routes.passages_d_eau(c.elements[route], m).size() == 1, str(Routes.passages_d_eau(c.elements[route], m)))


func _nappe_penche() -> bool:
	var haut := -INF
	var bas := INF
	for k in sc.vue._nappes:
		var b: AABB = sc.vue._nappes[k].mesh.get_aabb()
		haut = maxf(haut, b.end.y)
		bas = minf(bas, b.position.y)
	return haut - bas > 12.0


func _mines(c: Creation, m: Monde) -> void:
	print("Mines")
	_coup("monter", Vector2(450, 650), 90.0, 4.0, 2.0)
	var q := Vector2(450, 690)
	var an := Mines.angle_de_la_pente(q, sc.vue.relief.sol_brut)
	ok("L'entrée se tourne vers la montagne", Mines.dir({"a": an}).dot(Vector2(0, -1)) > 0.95, "%.0f°" % an)
	sc.prendre("poser", "entree:mine")
	sc._place = {"x": q.x, "y": m.hauteur(q.x, q.y), "z": q.y, "a": an, "dans": 0}
	var id: int = sc.poser_ici()[0]
	ok("Poser l'entrée fait passer sous terre, galerie en main", sc.vue.sous and sc.outil == "galerie")
	var e: Dictionary = c.elements[id]
	var pied := Mines.pied(e)
	var y := float(e.y)
	ok("Au pied de la descente, il y a de la roche au-dessus", m.hauteur(pied.x, pied.y) > y + 3.5, "%.1f m" % (m.hauteur(pied.x, pied.y) - y))
	var a := sc.vue.mines.accroche(pied + Vector2(0.8, 0.6))
	ok("La première galerie s'accroche au bas de la descente", not a.is_empty() and a[0].distance_to(pied) < 0.01 and is_equal_approx(a[1], y))
	var g := _galerie("galerie", [Vector3(pied.x, y, pied.y), Vector3(450, y - 1.0, 665), Vector3(470, y - 1.0, 655)])
	var s := _galerie("salle", [Vector3(470, y - 1.0, 648), Vector3(482, y - 1.0, 650), Vector3(480, y - 1.0, 662), Vector3(469, y - 1.0, 660)])
	sc.vue.mines.refaire()
	ok("Galerie, salle et descente se rejoignent toutes seules", sc.vue.mines.reseaux.size() == 1 and sc.vue.mines.reseaux[0].m.size() == 3, "%d réseau(x)" % sc.vue.mines.reseaux.size())
	ok("Rien à redire", sc.vue.mines.souci(g) == "" and sc.vue.mines.souci(s) == "", sc.vue.mines.souci(g) + sc.vue.mines.souci(s))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var manque := 0
	for v: Vector3 in [Vector3(pied.x, y, pied.y), Vector3(450, y - 1.0, 665), Vector3(460, y - 1.0, 660), Vector3(475, y - 1.0, 655)]:
		var h := sc.vue.viser(v + Vector3.UP * 1.5, Vector3.DOWN, [], VueCreation.PLEIN, 4.0)
		if h.is_empty() or absf(h.p.y - v.y) > 0.25:
			manque += 1
	ok("On marche partout dessus", manque == 0, "%d trou(s)" % manque)
	var mur := sc.vue.viser(Vector3(460, y + 0.3, 660), Vector3(0.45, 0, 1).normalized(), [], VueCreation.PLEIN, 6.0)
	ok("Les parois arrêtent", not mur.is_empty() and mur.p.distance_to(Vector3(460, y + 0.3, 660)) < 3.5)
	# une galerie qui descend, tourne, et passe sous la première
	var y2 := y - 1.0
	var g2 := _galerie("galerie", [Vector3(450, y2, 665), Vector3(432, y2 - 6.0, 662), Vector3(430, y2 - 7.5, 674), Vector3(450, y2 - 8.0, 676), Vector3(452, y2 - 8.0, 660), Vector3(470, y2 - 8.0, 645)])
	sc.vue.mines.refaire()
	ok("Une galerie descend et passe sous une autre : deux niveaux", sc.vue.mines.profondeur_max() == 2, "%d niveau(x), %d ensembles" % [sc.vue.mines.profondeur_max(), sc.vue.mines.reseaux.size()])
	ok("Tout reste relié à l'entrée, et rien n'est trop serré", sc.vue.mines.souci(g2) == "" and sc.vue.mines.souci(g) == "", sc.vue.mines.souci(g2) + sc.vue.mines.souci(g))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var L: Array = Mines.ligne(c.elements[g2])
	manque = 0
	for k in L[0].size():
		var h := sc.vue.viser(Vector3(L[0][k].x, L[1][k] + 1.4, L[0][k].y), Vector3.DOWN, [], VueCreation.PLEIN, 3.0)
		if h.is_empty() or absf(h.p.y - L[1][k]) > 0.45:
			manque += 1
	ok("Son sol est continu d'un niveau à l'autre", manque == 0, "%d trou(s) sur %d" % [manque, L[0].size()])
	_sur_deux_niveaux(c, L)
	# une caverne au bout, juste sous la première galerie : c'est le bout de la galerie qui change de niveau pour la rejoindre
	var fin: Vector3 = Vector3(470, y2 - 8.0, 645)
	var cav := _galerie("caverne", [fin + Vector3(-2, 0, 2), fin + Vector3(6, 0, 4), fin + Vector3(8, 0, -8), fin + Vector3(-4, 0, -6)])
	sc.vue.mines.refaire()
	ok("Une salle au bout d'un tunnel est bien reliée", sc.vue.mines.souci(cav) == "", sc.vue.mines.souci(cav))
	c.annuler()
	# un chemin posé dans la galerie : il suit son sol d'un niveau à l'autre
	var ch := sc.sol.paver_galerie(g2, "pave")
	await _images()
	sc.vue.mines.refaire()
	var poses: Array = sc.vue.mines._tapis.get(ch, [])
	ok("Un chemin se pose sur les deux niveaux où passe la galerie", poses.size() == 2, "%d morceau(x)" % poses.size())
	var pire := 0.0
	var nb := 0
	for mi: MeshInstance3D in poses:
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var u: PackedVector2Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		for k in range(0, v.size(), 7):
			if u[k].y > -0.15:
				continue
			var h := sc.vue.viser(v[k] + Vector3.UP * 1.2, Vector3.DOWN, [], VueCreation.PLEIN, 3.0)
			if not h.is_empty():
				pire = maxf(pire, absf(h.p.y - v[k].y))
				nb += 1
	ok("Il est posé à même le sol, sans flotter ni s'enfoncer", nb > 30 and pire < 0.06, "%d points, écart %.3f m" % [nb, pire])
	var mi_ch: Vector2 = L[0][L[0].size() / 2]
	var y_ch: float = L[1][L[1].size() / 2]
	ok("Un clic choisit le chemin, un second la galerie", sc.vue.sous_le_clic(Vector3(mi_ch.x, y_ch, mi_ch.y)) == ch and sc.vue.sous_le_clic(Vector3(mi_ch.x, y_ch, mi_ch.y), ch) == g2)
	var surface := sc.monde.hauteur(450, 665)
	ok("Rien ne change au jour : ni sol repeint, ni arbre coupé", not sc.vue.voirie.routes.has(ch) and absf(sc.monde.hauteur(450, 665) - surface) < 0.001 and c.elements[ch].has("ys"))
	c.modifier(ch, {"bord": "pierres", "larg": 1.2})
	await _images()
	ok("On change sa largeur et sa bordure", sc.vue.mines._tapis.get(ch, []).size() == 4, "%d morceau(x)" % sc.vue.mines._tapis.get(ch, []).size())
	sc.choisir([ch])
	await _images()
	ok("Ses points se voient à leur profondeur", sc._poignees.size() > 3 and absf(sc._poignees[0].n.position.y - float(c.elements[g2].ys[0])) < 1.0)
	sc.choisir([])
	c.annuler()
	c.annuler()
	await _images()
	ok("Annuler l'enlève", not sc.vue.mines._tapis.has(ch) and not c.elements.has(ch))
	sc.choisir([])
	c.annuler()
	await _images()
	sc.vue.mines.refaire()
	# un objet sous terre
	c.commencer("Poser")
	var t := c.ajouter({"g": "objet", "c": "kit:Barrel", "x": 475.0, "y": y - 1.0, "z": 655.0, "a": 0.0, "mine": true})
	c.finir()
	await _images()
	ok("Un tonneau au fond se voit d'en bas, pas du dehors", sc.vue.noeuds[t].visible and not _dehors(t))
	# changer la profondeur d'un point
	sc.choisir([g])
	sc.modifier(g, {"ys": [y, y - 1.0, y - 9.0]}, "Plus bas")
	sc.vue.mines.refaire()
	ok("Trop de dénivelé contre la salle : c'est signalé", sc.vue.mines.souci(s) != "", sc.vue.mines.souci(s))
	c.annuler()
	await _images()
	# à pied
	sc.regler_coupe(-1)
	ok("On revient au jour", not sc.vue.sous)
	var b := Mines.bouche(e)
	var u := Mines.dir(e)
	sc.cam.position = Vector3(b.x - u.x * 3.0, m.hauteur(b.x - u.x * 3.0, b.y - u.y * 3.0) + 2.0, b.y - u.y * 3.0)
	sc.basculer_marche()
	sc.lacet = atan2(-u.x, -u.y)
	sc.tangage = 0.0
	sc._orienter()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_W
	ev.pressed = true
	Input.parse_input_event(ev)
	var entre := false
	for k in 900:
		await get_tree().physics_frame
		if sc.vue.sous:
			entre = true
		var p2 := Vector2(sc._pieton.position.x, sc._pieton.position.z)
		if entre and (p2 - b).dot(u) > 8.0:
			break
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	var p := sc._pieton.position
	ok("À pied, on entre dans la mine et on descend", entre and absf(p.y - y) < 0.7, "y %.2f, fond %.2f, avancé de %.1f m" % [p.y, y, (Vector2(p.x, p.z) - b).dot(u)])
	# et l'on ressort en marchant
	sc.lacet = atan2(u.x, u.y)
	ev = ev.duplicate()
	ev.pressed = true
	Input.parse_input_event(ev)
	for k in 900:
		await get_tree().physics_frame
		if not sc.vue.sous and (Vector2(sc._pieton.position.x, sc._pieton.position.z) - b).dot(u) < -2.0:
			break
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	p = sc._pieton.position
	ok("Et l'on ressort au jour en remontant", not sc.vue.sous and absf(p.y - m.hauteur(p.x, p.z)) < 0.5, "y %.2f, sol %.2f" % [p.y, m.hauteur(p.x, p.z)])
	sc.basculer_marche()
	sc.regler_coupe(-1)


## Ce qu'en fait le jeu : on suit toute la galerie en marchant, d'un étage de mine à l'autre, et l'on revient.
func _sur_deux_niveaux(c: Creation, L: Array) -> void:
	var M := CarteCreation.new("essai", c.en_json())
	M.monde = sc.monde
	M._sol_brut = sc.vue.relief.sol_brut
	M._construire()
	var bat := Batiments.new()
	M.installer(bat)
	var e := M.niveau_de(L[0][1], L[1][1])
	var p := Vector3(L[0][1].x, bat.hauteur(L[0][1].x, L[0][1].y, e), L[0][1].y)
	var vus := {e: true}
	var suite := range(1, L[0].size() - 1)
	var bloque := 0
	for k in suite + _a_l_envers(suite):
		for pas in 60:
			var d: Vector2 = L[0][k] - Vector2(p.x, p.z)
			if d.length() < 0.25:
				break
			var q := Regles.deplacer(sc.monde, Donnees.regles, p, d.normalized(), false, 1.0, bat, e)
			e = bat.etage_apres(Vector2(p.x, p.z), Vector2(q.x, q.z), e)
			if q.distance_to(p) < 0.001:
				bloque += 1
			p = q
		vus[e] = true
		if absf(p.y - L[1][k]) > 0.5 or Vector2(p.x, p.z).distance_to(L[0][k]) > 0.6:
			ok("En jeu, on la parcourt d'un bout à l'autre", false, "arrêté au point %d : %s, sol voulu %.1f, étage %d" % [k, p, L[1][k], e])
			return
	ok("En jeu, on la parcourt d'un bout à l'autre, et l'on revient", vus.has(-1) and vus.has(-2) and e == M.niveau_de(L[0][1], L[1][1]), "étages %s, %d pas arrêtés" % [vus.keys(), bloque])


static func _a_l_envers(l: Array) -> Array:
	var r := l.duplicate()
	r.reverse()
	return r


func _dehors(id: int) -> bool:
	sc.regler_coupe(-1)
	var v: bool = sc.vue.noeuds[id].visible
	sc.regler_coupe(-2)
	return v


func _garder(c: Creation, m: Monde) -> void:
	print("Garder")
	c.nom = "essai-terrain"
	var h := m.hauteurs.duplicate()
	var w := m.eaux.duplicate()
	c.enregistrer()
	var f := c.fichier
	var c2 := Creation.ouvrir(f)
	ok("Le projet s'enregistre et se relit, carte vierge comprise", c2 != null and c2.elements.size() == c.elements.size() and str(c2.terrain.get("forme", "")) == "plaine", "%d Ko" % (FileAccess.get_file_as_bytes(f).size() / 1024))
	var m2 := CarteNeuve.monde(c2.terrain)
	var R := ReliefCreation.new(m2, sc.visuel.terrain)
	for id in c2.elements:
		var e: Dictionary = c2.elements[id]
		match e.g:
			"relief": R.carre(id, e)
			"eau": R.eau(id, e)
			"entree": R.entree(id, e)
	R.composer()
	var pire := 0.0
	var eau := 0
	for i in h.size():
		pire = maxf(pire, absf(h[i] - m2.hauteurs[i]))
		if (w[i] > -900.0) != (m2.eaux[i] > -900.0):
			eau += 1
	ok("Rouvert, le sol est le même au centimètre, l'eau aussi", pire < 0.011 and eau == 0, "écart %.3f m, %d cases d'eau" % [pire, eau])
	DirAccess.remove_absolute(f)


func _cartes(jeu: Monde) -> void:
	print("Cartes vierges")
	var bas := {}
	for f in CarteNeuve.FORMES:
		var w := CarteNeuve.monde({"forme": f[0], "graine": 3})
		var haut := -INF
		var petit := INF
		for h in w.hauteurs:
			haut = maxf(haut, h)
			petit = minf(petit, h)
		bas[f[0]] = [petit, haut]
		ok("%s : %.0f à %.0f m" % [f[1], petit, haut], w.taille == jeu.taille and haut < 320.0 and petit > -60.0)
	ok("Les montagnes sont plus hautes que la plaine, l'île est entourée d'eau", bas.montagnes[1] > bas.plaine[1] + 30.0 and bas.ile[0] < 0.0)
