extends Node
## Dessine les deux cartes d'exemple (cartes/) comme le ferait un joueur dans le mode créatif : un col au sud du val, et les
## Hautes-Terres, un pays de neige avec rivière, lac, hameau et mine.
## Lancer : godot --headless res://outils/exemple_cartes.tscn
var sc: Creatif
var c: Creation
var m: Monde


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	await _ouvrir(Creation.retouches("Le col du Sud (exemple)"))
	await _col()
	await _ranger("exemple-col-du-sud")
	var h := Creation.carte_neuve("Les Hautes-Terres", "collines", 41)
	h.terrain.biome = "froid"
	h.terrain.bois = 2
	await _ouvrir(h)
	await _hautes_terres()
	await _ranger("exemple-hautes-terres")
	get_tree().quit()


func _ouvrir(p: Creation) -> void:
	Creatif.projet = p
	sc = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	c = sc.creation
	m = sc.monde


func _ranger(nom: String) -> void:
	c.jeu.jouable = true
	c.camera = []
	for k in 5:
		await get_tree().process_frame
	c.fichier = "res://cartes/%s.json" % nom
	DirAccess.make_dir_recursive_absolute("res://cartes")
	var f := FileAccess.open(c.fichier, FileAccess.WRITE)
	f.store_string(JSON.stringify(c.en_json(), "", false))
	f.close()
	print(nom, " : ", c.elements.size(), " éléments, ", FileAccess.get_file_as_bytes(c.fichier).size() / 1024, " Ko")
	sc.pret = false
	c.sale = false
	sc.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _rampe(a: Vector2, b: Vector2, ya: float, yb: float, larg: float, bord := 0.5) -> void:
	sc.prendre("relief", "rampe")
	sc.ui.pinceau_larg = larg
	sc.ui.pinceau_dur = bord
	sc.sol.demarrer(Vector3(a.x, ya, a.y))
	sc.sol.coup.fin = Vector3(b.x, yb, b.y)
	sc.sol.finir_coup()
	sc.prendre("choisir")


func _coup(quoi: String, p: Vector2, larg: float, sec: float, force := 1.0) -> void:
	sc.prendre("relief", quoi)
	sc.ui.pinceau_larg = larg
	sc.ui.pinceau_dur = 0.25
	sc.ui.pinceau_force = force
	sc.sol.demarrer(Vector3(p.x, m.hauteur(p.x, p.y), p.y))
	for k in int(sec * 30.0):
		sc.sol.appliquer(p, 1.0 / 30.0)
	sc.sol.finir_coup()
	sc.ui.pinceau_force = 1.0
	sc.prendre("choisir")


func _route(genre: String, pts: Array, larg := 0.0) -> void:
	sc.prendre("route", genre)
	sc.ui.route_larg = larg
	sc._trace = pts.duplicate()
	sc.finir_route()
	sc.choisir([])
	sc.prendre("choisir")


func _poser(cle: String, x: float, z: float, a: float) -> int:
	sc.prendre("poser", cle)
	sc._place = {"x": x, "y": m.hauteur(x, z), "z": z, "a": a, "dans": 0}
	var id: int = sc.poser_ici()[0]
	sc.choisir([])
	sc.prendre("choisir")
	return id


## Un chemin part du cimetière, descend vers le sud, et franchit la crête par une entaille.
func _col() -> void:
	_rampe(Vector2(404, 975), Vector2(404, 1020), m.hauteur(404, 975), m.hauteur(404, 975) + 5.0, 20.0, 0.55)
	_route("terre", [Vector2(380, 622), Vector2(372, 690), Vector2(388, 770), Vector2(376, 850), Vector2(398, 930), Vector2(404, 980), Vector2(404, 1012)], 3.4)
	var id := _poser("passage:chemin", 404.0, 1004.0, 180.0)
	c.modifier(id, {"nom": "Col du Sud", "vers": "exemple-hautes-terres"})


func _hautes_terres() -> void:
	# l'arrivée, au nord : on vient du val par le sud de l'un, on entre par le nord de l'autre
	_rampe(Vector2(500, 60), Vector2(500, 8), m.hauteur(500, 60), m.hauteur(500, 60) + 4.0, 22.0, 0.55)
	# une montagne à l'ouest, avec la mine à son pied, et la rivière qui en descend jusqu'au lac
	_coup("monter", Vector2(330, 420), 200.0, 5.0, 2.0)
	_coup("monter", Vector2(300, 380), 110.0, 4.0, 2.0)
	_coup("bosseler", Vector2(320, 400), 190.0, 3.0, 1.6)
	sc.prendre("eau", "lac")
	sc._trace = [Vector2(600, 470), Vector2(690, 455), Vector2(725, 520), Vector2(660, 575), Vector2(590, 540)]
	sc.sol.finir_eau()
	sc.prendre("eau", "riviere")
	sc._trace = [Vector2(372, 372), Vector2(425, 385), Vector2(470, 420), Vector2(530, 455), Vector2(612, 500)]
	sc.sol.finir_eau()
	sc.choisir([])
	sc.prendre("choisir")
	# le hameau, sur un replat
	sc.ui.pinceau_cible_fixe = true
	sc.ui.pinceau_cible = m.hauteur(505, 300)
	_coup("aplanir", Vector2(505, 300), 90.0, 3.0, 3.0)
	sc.ui.pinceau_cible_fixe = false
	_route("terre", [Vector2(500, 10), Vector2(500, 70), Vector2(488, 150), Vector2(505, 230), Vector2(503, 300), Vector2(520, 380), Vector2(522, 430), Vector2(545, 500)], 3.4)
	_route("terre", [Vector2(503, 300), Vector2(460, 318), Vector2(420, 330)], 2.6)
	for x in [["ville_maison_colombage", 488.0, 286.0, 90.0, "Auberge du Col"], ["cabane_chaume", 520.0, 284.0, 270.0, "Cabane du trappeur"], ["maison_etage", 521.0, 308.0, 270.0, "Maison du mineur"]]:
		var id := _poser("bat:" + x[0], x[1], x[2], x[3])
		c.modifier(id, {"nom": x[4]})
	_poser("compo:puits", 509.5, 296.0, 0.0)
	_poser("forme:feu_de_camp", 498.0, 305.0, 0.0)
	for x in [[496.3, 304.0, 60.0], [499.6, 306.6, 220.0]]:
		_poser("forme:tabouret", x[0], x[1], x[2])
	for x in [["Aubry", "Aubergiste", "robot_2", 495.2, 288.0, 90.0, 5.0, ["Entrez, entrez ! Le vent descend du glacier, ce soir."]], ["Hilde", "Mineuse", "robot_1", 500.0, 302.6, 20.0, 0.0, ["La mine est à l'ouest, au pied de la montagne. Prends une lanterne."]]]:
		sc.creation.commencer("Habitant")
		c.ajouter({"g": "pnj", "nom": x[0], "metier": x[1], "skin": Apparence.habiller(x[2], x[0]), "x": x[3], "y": m.hauteur(x[3], x[4]), "z": x[4], "a": x[5], "rayon": x[6], "posture": "debout", "passant": x[7],
			"dialogue": {"debut": "r1", "revoir": "", "repliques": [{"id": "r1", "texte": x[7][0], "reponses": [{"texte": "Merci.", "vers": ""}]}]}})
		sc.creation.finir()
	# le pont, là où le chemin passe la rivière
	for id in c.elements.keys():
		if c.elements[id].g == "route" and not Routes.passages_d_eau(c.elements[id], m).is_empty():
			sc.choisir([id])
			sc.poser_ponts(id)
	sc.choisir([])
	# la mine
	var q := Vector2(418, 330)
	var an := Mines.angle_de_la_pente(q, sc.vue.relief.sol_brut)
	var en := _poser("entree:mine", q.x, q.y, an)
	c.modifier(en, {"nom": "Mine du Glacier", "roche": "cuivre"})
	var e: Dictionary = c.elements[en]
	var pied := Mines.pied(e)
	var u := Mines.dir(e)
	var n := Vector2(-u.y, u.x)
	var y := float(e.y)
	for g in [["rails", [[0.0, 0.0, 0.0], [14.0, 2.0, -1.0], [24.0, 0.0, -2.0]]], ["galerie", [[14.0, 2.0, -1.0], [20.0, 12.0, -1.5]]], ["boyau", [[24.0, 0.0, -2.0], [30.0, -9.0, -2.6], [33.0, -16.0, -3.0]]],
			["salle", [[24.0, -3.0, -2.0], [36.0, -4.0, -2.0], [39.0, 5.0, -2.0], [25.0, 6.0, -2.0]]],
			# un second niveau : une galerie en colimaçon descend dans une caverne, juste sous la salle
			["galerie", [[37.0, 1.0, -2.0], [47.0, 1.0, -4.4], [53.0, 9.0, -6.9], [47.0, 17.0, -9.3], [36.0, 15.0, -11.5]]],
			["caverne", [[21.0, -5.0, -11.5], [34.0, -6.0, -11.5], [39.0, 3.0, -11.5], [37.0, 15.0, -11.5], [25.0, 14.0, -11.5], [19.0, 5.0, -11.5]]]]:
		sc.prendre("galerie", g[0])
		for p in g[1]:
			sc._trace.append(pied + u * p[0] + n * p[1])
			sc.sol.ys.append(y + p[2])
		if g[0] == "caverne":
			sc.ui.mine_haut = 6.0
		sc.sol.finir_galerie()
		sc.ui.mine_haut = 0.0
	sc.choisir([])
	# des chemins sous terre : pavés dans la descente, gravier jusqu'en bas, une petite place de dalles dans la caverne
	sc.sol.paver_galerie(en, "pave")
	for ch in [["gravier", 1.7, [[37.0, 1.0, -2.0], [47.0, 1.0, -4.4], [53.0, 9.0, -6.9], [47.0, 17.0, -9.3], [36.0, 15.0, -11.5], [30.0, 7.0, -11.5]]],
			["dalles", 1.0, [[26.0, 1.0, -11.5], [33.0, 0.0, -11.5], [34.0, 6.0, -11.5], [27.0, 7.0, -11.5], [26.0, 1.0, -11.5]]]]:
		sc.prendre("chemin", ch[0])
		sc.ui.chemin_larg = ch[1]
		for p in ch[2]:
			sc._trace.append(pied + u * p[0] + n * p[1])
			sc.sol.ys.append(y + p[2])
		if ch[0] == "dalles":
			sc._trace.pop_back()
			sc.sol.ys.pop_back()
		sc.ui.route_place = true
		sc.sol.finir_chemin(ch[0] == "dalles")
	sc.choisir([])
	sc.creation.commencer("Filons")
	for b in [[30.5, 3.5, -11.5], [22.5, 6.0, -11.5], [36.0, 10.5, -11.5]]:      # de quoi y voir, dans la caverne
		var q3: Vector2 = pied + u * b[0] + n * b[1]
		c.ajouter({"g": "objet", "c": "forme:brasero", "x": q3.x, "y": y + b[2], "z": q3.y, "a": 0.0, "mine": true})
	for f in [["cuivre", 31.0, 4.4, -2.0], ["cuivre", 36.5, 2.0, -2.0], ["fer", 35.0, -2.6, -2.0], ["charbon", 19.5, 11.2, -1.45], ["argent", 32.6, -15.0, -2.95], ["argent", 22.5, 11.0, -11.5], ["or", 20.6, 1.0, -11.5], ["fer", 36.4, -2.0, -11.5]]:
		var p: Vector2 = pied + u * f[1] + n * f[2]
		c.ajouter({"g": "objet", "c": "forme:filon_" + f[0], "x": p.x, "y": y + f[3], "z": p.y, "a": randf() * 360.0, "mine": true})
	sc.creation.finir()
	sc.regler_coupe(-1)
	var id := _poser("passage:chemin", 500.0, 22.0, 0.0)
	c.modifier(id, {"nom": "Porte du val", "vers": "val", "arr": "Col du Sud"})
