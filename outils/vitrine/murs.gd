extends "res://outils/vitrine/vitrine.gd"
## Les murs, murets, remparts et portes du mode créatif : --jeu murs | rempart | portes | compos
class Pente:
	extends Monde
	func hauteur(x: float, z: float) -> float:
		return 0.4 * sin(x * 0.16) + 0.2 * cos(z * 0.2)


func _mur(e: Dictionary, m: Monde) -> void:
	var t0 := Time.get_ticks_usec()
	var r := FormesMurs.assembler(e, m)
	print(e.style, " ", (Time.get_ticks_usec() - t0) / 1000, " ms ", r.mur.surface_get_array_index_len(0) / 3 if r.mur.get_surface_count() else 0, " triangles")
	for k in ["mur", "battants"]:
		if r[k]:
			var mi := MeshInstance3D.new()
			mi.mesh = r[k]
			mi.material_override = Kits.materiau()
			add_child(mi)


func murs() -> void:
	var m := Pente.new()
	var z := 0.0
	for s in ["muret", "mur_moellons", "mur_pierre", "mur_brique", "mur_enduit", "palissade", "cloture", "claie", "grille", "haie"]:
		var k := int(z / 5.0)
		var x := -13.0 if k % 2 == 0 else 1.0
		_mur({"style": s, "points": [[x, -z], [x + 8, -z], [x + 11, -z - 3]], "ouv": [{"s": 0, "u": 0.35, "t": ["portillon", "porte", "cochere", "arche", "passage"][k % 5]}]}, m)
		z += 5.0
	_vue([0.0, 9.0, 14.0, 0.0, 0.0, -14.0])


func rempart() -> void:
	var m := Monde.new()
	m = FormesCreation.Plat.new()
	_mur({"style": "rempart", "points": [[-14, 0], [14, 0], [20, -16], [-20, -16]], "ferme": true, "alt": 8.0, "tours": {"0": {"r": 2.8}, "1": {"r": 3.0, "cotes": 4, "sup": 2.0}, "2": {"r": 2.6, "cotes": 16, "toit": true, "sup": 1.5}, "3": {"cotes": 4, "toit": true, "r": 2.6}},
		"ouv": [{"s": 0, "u": 0.5, "t": "fortifiee", "ouverte": true}]}, m)
	_vue([-4.0, 11.0, 26.0, 0.0, 4.0, -2.0])


func portes() -> void:
	var m := FormesCreation.Plat.new()
	var k := 0
	for t in ["portillon", "porte", "cochere", "arche", "fortifiee", "passage"]:
		_mur({"style": ["mur_moellons", "mur_enduit", "mur_brique", "mur_pierre", "enceinte", "muret"][k], "points": [[-15 + 10 * (k % 3), -9 * (k / 3)], [-6 + 10 * (k % 3), -9 * (k / 3)]], "haut": [2.4, 2.8, 3.4, 4.2, 6.0, 0.9][k], "ouv": [{"s": 0, "u": 0.5, "t": t, "tours": false, "ouverte": k == 2, "baissee": k == 4}]}, m)
		k += 1
	_vue([-1.0, 5.0, 15.0, 0.0, 1.5, -3.0])


func compos() -> void:
	var x := -22.0
	for c in ["tour", "escalier_rempart", "escalier_pierre", "pilier", "dalle", "clocher", "puits", "pont"]:
		var mi := MeshInstance3D.new()
		mi.mesh = FormesCreation.mesh("compo:" + c)
		mi.material_override = Kits.materiau()
		mi.position = Vector3(x, 0, 0)
		add_child(mi)
		x += 7.0 if c != "puits" else 16.0
	_vue([0.0, 12.0, 34.0, 2.0, 5.0, 0.0])


func _vue(v: Array) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--vue"):
		v = Array(a[a.find("--vue") + 1].split_floats(","))
	cam.position = Vector3(v[0], v[1], v[2])
	cam.look_at(Vector3(v[3], v[4], v[5]))


## Les escaliers : ceux du kit à leur taille, puis les courts, dans le même style.
func escaliers() -> void:
	var x := -7.0
	for c in ["kit:Stair_Interior_Simple", "kit:Stair_Interior_Solid", "compo:escalier_kit", "compo:escalier_court", "compo:escalier_meunier"]:
		var mi := MeshInstance3D.new()
		mi.mesh = FormesCreation.mesh(c)
		mi.material_override = Kits.materiau()
		mi.position = Vector3(x, 0, 0)
		mi.rotation.y = 0.6
		add_child(mi)
		x += 3.4
	_vue([0.0, 3.0, 11.0, 0.0, 1.4, -1.0])


func maisons() -> void:
	var m := Pente.new()
	_mur({"style": "maison_pierre", "points": [[-14, 0], [-7, 0]], "graine": 5, "pans": {"0:1:0": "porte", "0:2:0": "fenetre"}}, m)
	_mur({"style": "maison_colombage", "points": [[-14, -6], [-9, -6], [-6.5, -9]], "graine": 8, "pans": {"0:0:0": "fenetre"}}, m)
	_mur({"style": "maison_brique", "points": [[-4, 0], [5, 0], [5, -6.5], [-4, -6.5]], "ferme": true, "niveaux": 2, "mat_haut": "colombage", "graine": 1234, "toit": "toit_tuile", "pans": {"0:1:0": "porte", "0:3:0": "fenetre", "0:0:1": "fenetre", "0:2:1": "fenetre", "1:1:0": "vitrine", "1:1:1": "fenetre"}}, m)
	_mur({"style": "maison_rondins", "points": [[8, 0], [15, 0], [15, -5], [8, -5]], "ferme": true, "graine": 77, "toit": "toit_chaume", "pente": 48.0, "pans": {"0:1:0": "porte", "0:2:0": "fenetre"}}, m)
	_vue([1.0, 7.0, 16.0, 0.5, 2.2, -3.0])


## Les modèles du pack nature : --jeu arbres | plantes | niveaux [--saison hiver]
func _nature(nom: String, p: Vector3, niveau := 0, a := 0.4) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Nature.maillage(nom, niveau)
	mi.material_override = Nature.materiau(nom.get_slice("@", 1) if nom.contains("@") else "")
	mi.position = p
	mi.rotation.y = a
	add_child(mi)


func _saison() -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--saison"):
		Nature.regler_saison(a[a.find("--saison") + 1])


func arbres() -> void:
	var z := 0.0
	for g in [["Bush_Common", "Bush_Common_Flowers", "Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"], ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"],
			["TwistedTree_1@vert", "TwistedTree_2@rouge", "TwistedTree_3@dore", "DeadTree_1", "DeadTree_3"]]:
		var pas := 5.6 if z > -20.0 else 11.0
		for k in 5:
			_nature(g[k], Vector3((k - 2) * pas, 0, z), 0, k * 1.3)
		z -= 7.0 if z > -10.0 else 11.0
	_saison()
	_vue([0.0, 8.0, 17.0, 0.0, 4.0, -12.0])


func plantes() -> void:
	var L := Nature.noms().filter(func(n): return not (n.contains("Tree") or n.begins_with("Pine") or n.begins_with("Bush") or n.begins_with("Rock_")))
	var x := -5.6
	var z := 0.0
	for n in L:
		_nature(n, Vector3(x, 0, z), 0, 0.3)
		x += 1.0 if not n.begins_with("RockPath") else 1.9
		if x > 5.6:
			x = -5.6
			z -= 1.5
	_saison()
	_vue([0.0, 3.4, 4.6, 0.0, 0.0, -2.4])


func niveaux() -> void:
	var x := -14.0
	for n in ["CommonTree_1", "Pine_1", "TwistedTree_1"]:
		for k in 3:
			_nature(n, Vector3(x, 0, 0), k, 0.0)
			x += 5.0 if n != "TwistedTree_1" else 12.0
	_vue([4.0, 6.0, 24.0, 4.0, 5.0, 0.0])


## Les animaux : --jeu betes [--allure 0|1|2]
func betes() -> void:
	_sol_a_zero()
	var a := OS.get_cmdline_user_args()
	var allure := int(a[a.find("--allure") + 1]) if a.has("--allure") else 0
	var x := -9.0
	var z := 0.0
	for s in ["cheval", "cheval_blanc", "ane", "vache", "boeuf", "alpaga", "cerf", "biche", "renard", "loup", "brumeloup", "husky", "shiba", "cochon", "mouton"]:
		var p := Personnage.creer("bete_" + s, s)
		p.position = Vector3(x, 0, z)
		p.rotation.y = 0.9
		add_child(p)
		p.set_process(false)
		for k in 40:
			p.etat = [Personnage.ETAT_REPOS, Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE][allure]
			p._animer_bete(0.033)
		x += 2.6
		if x > 9.0:
			x = -9.0
			z += 3.2
	_vue([0.0, 3.2, 11.0, 0.0, 0.7, 1.0])


## Cavaliers et bêtes mortes : --jeu cavaliers
func cavaliers() -> void:
	_sol_a_zero()
	var x := -3.0
	for s in ["cheval", "ane"]:
		for allure in [0, 2]:
			var p := Personnage.creer("bete_" + s, "")
			p.position = Vector3(x, 0, 0)
			p.rotation.y = 1.2
			add_child(p)
			p.set_process(false)
			for k in 40:
				p.etat = [Personnage.ETAT_REPOS, Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE][allure]
				p._animer_bete(0.033)
			var c := Personnage.creer("voyageur", "")
			c.position = p.position + Vector3.UP * float(Donnees.elevage.especes[s].monture.selle)
			c.rotation.y = p.rotation.y
			add_child(c)
			c.etat = Personnage.ETAT_MONTE
			x += 2.4
	x = -3.5
	for s in ["loup", "cerf", "renard", "vache", "biche"]:
		var p := Personnage.creer("bete_" + s, "")
		p.position = Vector3(x, 0, 3)
		p.rotation.y = 0.9
		add_child(p)
		p.coucher_mort()
		x += 1.8
	_vue([0.5, 2.4, 8.5, 0.3, 0.9, 0.0])


func _sol_a_zero() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).mesh is PlaneMesh:
			(m as MeshInstance3D).position.y = 0.0


## Toits sur toutes les formes : --jeu toits [--genre toit_tuile]
func toits() -> void:
	var a := OS.get_cmdline_user_args()
	var g := a[a.find("--genre") + 1] if a.has("--genre") else "toit_tuile"
	var plat := FormesCreation.Plat.new()
	var L := [
		{"points": [[0, 0], [10, 0], [10, 7], [0, 7]], "pignons": []},
		{"points": [[0, 0], [12, 0], [12, 6], [6, 6], [6, 12], [0, 12]], "pignons": [1, 4], "mat_haut": "colombage"},
		{"points": [[0, 0], [16, 0], [16, 6], [11, 6], [11, 12], [5, 12], [5, 6], [0, 6]], "pignons": [1, 4, 7], "mat_haut": "colombage"},
		{"points": [[394.3 - 388, 546.2 - 544], [0, 552.6 - 544], [0, 559.9 - 544], [3.4, 19.4], [11.6, 19.4], [19.5, 11.5], [18.4, 0.7], [8.9, 0.1]], "pente": 28},
		{"points": [[0, 0], [9, 0], [9, 9], [0, 9]], "pignons": [], "toit_max": 1.6, "pente": 45},
		{"points": [[0, 0], [8, 0], [8, 6], [0, 6]], "pignons": [1, 2, 3], "pente": 22},
	]
	var x := -40.0
	for k in L.size():
		var e := {"g": "mur", "style": "maison_pierre", "ferme": true, "niveaux": 1, "graine": 77 + k * 31, "sol": "plancher", "toit": g, "mat_haut": "pierre"}
		e.merge(L[k], true)
		e.points = (e.points as Array).map(func(q): return [x + (k % 3) * 24.0 + 6 + q[0], (k / 3) * 26.0 - 14 + q[1]])
		if k in [1, 2]:
			e.niveaux = 2
		_mur(e, plat)
	_vue([-9.0, 30.0, 46.0, -9.0, 0.0, 0.0])
