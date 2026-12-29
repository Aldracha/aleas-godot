extends Node3D
## Vitrine d'assets : rend des modèles seuls, sans le monde, et enregistre une image.
## godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --sortie f.png --jeu murs|sols|toits|faune|ville
## Sert aux captures de contrôle (les modèles sont ceux du jeu : FormesBatiments, Formes, etc.).

var sortie := "/tmp/vitrine.png"
var jeu := "murs"
var cam: Camera3D
var attente := 0.0
var _persos: Array = []


func _ready() -> void:
	CorpsAleas.asynchrone = false
	var a := OS.get_cmdline_user_args()
	for k in a.size() - 1:
		if a[k] == "--sortie":
			sortie = a[k + 1]
		elif a[k] == "--jeu":
			jeu = a[k + 1]
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a9c4d8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.8)
	e.ambient_light_energy = 0.4
	env.environment = e
	add_child(env)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	sol.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("6f8f4e")
	sol.material_override = ms
	sol.position.y = -0.31
	add_child(sol)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.85
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	call(jeu)
	for k in int(attente / 0.05):          # laisse les transitions se faire
		for p in _persos:
			p._process(0.05)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(sortie)
	get_tree().quit()


## Mobilier (lot 8 du 29/12) : tous les meubles sur des rangées.
func meubles() -> void:
	cam.position = Vector3(0, 7.2, 11.5)
	cam.look_at(Vector3(0, 0.2, 0.4))
	cam.fov = 42
	var types: Array = ["table", "tabouret", "coffre", "lit"] + Donnees.meubles.types.keys()
	var x := -6.4
	var z := -3.6
	for t in types:
		var m := Formes.mesh(t)
		var b := m.get_aabb()
		var l: float = b.size.x + 0.45
		if x + l > 6.8:
			x = -6.4
			z += 2.15
		var au_mur: bool = Donnees.objets.values().any(func(o): return o.get("meuble", "") == t and o.get("mur", false))
		_poser(m, Transform3D(Basis(Vector3.UP, 0.35), Vector3(x + l * 0.5, -0.3 + (1.0 if au_mur else 0.0), z)))
		x += l


func _poser(m: Mesh, tr: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Formes.materiau()
	mi.transform = tr
	add_child(mi)


func _texte(t: String, p: Vector3) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 40
	l.pixel_size = 0.006
	l.position = p
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 8
	add_child(l)


func murs() -> void:
	var mats := ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille"]
	for k in mats.size():
		for j in 3:
			var t: String = "mur_%s%s" % [mats[k], ["", "_fenetre", "_porte"][j]]
			if not Donnees.construction.modules.has(t):
				continue
			_poser(FormesBatiments.mesh({"t": t}), Transform3D(Basis(), Vector3((k - 3) * 2.6, 0, -j * 3.2)))
		_texte(mats[k], Vector3((k - 3) * 2.6, 3.6, 0.3))
	cam.position = Vector3(0, 6, 14)
	cam.look_at(Vector3(0, 1.0, -3.2))


func sols() -> void:
	var sols := ["sol_terre", "sol_paves", "sol_dalles", "plancher", "trappe"]
	for k in sols.size():
		_poser(FormesBatiments.mesh({"t": sols[k]}), Transform3D(Basis(), Vector3((k - 2) * 2.4, 0.3, 0)))
		_texte(sols[k], Vector3((k - 2) * 2.4, 0.9, 0))
	var toits := ["toit_chaume", "toit_tuile", "toit_bardeaux"]
	var pig := ["pignon_clayonnage", "pignon_brique", "pignon_colombage", "pignon_pierre", "pignon_rondins", "pignon_bois"]
	for k in toits.size():
		for c in [0, 2]:
			_poser(FormesBatiments.mesh({"t": toits[k], "h": [0.0, 0.7, 1.4]}),
				Transform3D(Basis(Vector3.UP, c * PI / 2.0), Vector3((k - 1) * 4.6 + (1.0 if c == 0 else -1.0), 0, -5)))
		_texte(toits[k], Vector3((k - 1) * 4.6, 2.2, -5))
	for k in pig.size():
		_poser(FormesBatiments.mesh({"t": pig[k], "h": [0.0, 1.0, 0.0]}), Transform3D(Basis(), Vector3((k - 2.5) * 2.3, 0, -9)))
	cam.position = Vector3(0, 7, 9)
	cam.look_at(Vector3(0, 0, -4))


func _perso(skin: String, etat: int, nom: String, p: Vector3, angle: float, haut := 0, objet := "") -> Personnage:
	var q := Personnage.creer(skin, "")
	q.etat = etat
	q.haut = haut
	q.position = p
	q.rotation.y = angle
	add_child(q)
	q.tenir(objet)
	_persos.append(q)
	_texte(nom, p + Vector3(0, 2.25, 0))
	return q


func poses() -> void:
	attente = 1.4
	var l := [["repos", 0, 0], ["marche", 1, 0], ["course", 2, 0], ["fuite", 13, 0], ["assis", 4, 0], ["allongé", 8, 0],
		["salue", 5, 0], ["s'incline", 6, 0], ["genou à terre", 7, 0], ["à genoux", 12, 2], ["danse", 11, 0], ["montre", 10, 0],
		["bras croisés", 0, 1], ["croisés + marche", 1, 1], ["mains jointes", 0, 2], ["nage", 14, 0], ["saut", 15, 0], ["à cheval", 16, 0]]
	for k in l.size():
		_perso("voyageuse" if k % 2 else "voyageur", l[k][1], l[k][0], Vector3((k % 6 - 2.5) * 1.75, -0.3, -float(k / 6) * 3.0), 0.55, l[k][2])
	cam.position = Vector3(0, 5.2, 8.6)
	cam.look_at(Vector3(0, 0.4, -2.6))


func gestes() -> void:
	attente = 1.25
	var k := 0
	for g in Gestes.LISTE:
		var objet: String = {"hache": "Item_Out_HachePierre", "pioche": "Item_Out_PiochePierre"}.get(g, "")
		_perso("voyageuse" if k % 2 else "voyageur", Gestes.BASE + k, g, Vector3((k % 7 - 3) * 1.9, -0.3, -float(k / 7) * 3.2), 0.75, 0, objet)
		k += 1
	cam.position = Vector3(0, 5.6, 9.4)
	cam.look_at(Vector3(0, 0.3, -3.0))


func details() -> void:
	attente = 1.4
	var l := [["genou à terre", 7, 0], ["à genoux, mains jointes", 12, 2], ["bras croisés", 0, 1], ["salue", 5, 0], ["s'incline", 6, 0],
		["creuse", Gestes.BASE + 15, 0], ["arc", Gestes.BASE + 16, 0], ["assis", 4, 0]]
	for k in l.size():
		_perso("voyageuse" if k % 2 else "voyageur", l[k][1], l[k][0], Vector3((k % 4 - 1.5) * 1.7, -0.3, -float(k / 4) * 2.6), 0.9, l[k][2])
	cam.position = Vector3(0, 3.0, 5.4)
	cam.look_at(Vector3(0, 0.6, -1.2))


## Des modèles de Formes, par leur nom : --jeu formes --liste brouette,charrette,coffre
func formes() -> void:
	var a := OS.get_cmdline_user_args()
	var liste: Array = ["brouette", "charrette", "ballot", "comptoir", "lutrin_registre", "panneau_vente", "borne_pierre", "enseigne"]
	if a.find("--liste") >= 0:
		liste = Array(a[a.find("--liste") + 1].split(","))
	var par_rang := 4 if liste.size() <= 8 else 6
	for i in liste.size():
		var p := Vector3((i % par_rang - (par_rang - 1) * 0.5) * 2.7, -0.3, -float(i / par_rang) * 3.2)
		_poser(Formes.mesh(liste[i]), Transform3D(Basis(Vector3.UP, 0.7), p))
		_texte(liste[i], p + Vector3(0, 2.1, 0))
	var rangs := ceili(liste.size() / float(par_rang))
	cam.position = Vector3(0, 3.2 + rangs * 0.7, 7.4 + rangs * 1.3)
	cam.look_at(Vector3(0, 0.6, -float(rangs - 1) * 1.6))


## Les animaux : --jeu betes [--liste cerf,loup] (par défaut toutes les espèces sauvages et de ferme)
func betes() -> void:
	var a := OS.get_cmdline_user_args()
	var F := {}
	for src in [Donnees.faune.get("especes", {}), Donnees.get("elevage").get("especes", {}) if Donnees.get("elevage") != null else {}]:
		for e in src:
			F[e] = src[e].forme
	var liste: Array = F.keys()
	if a.find("--liste") >= 0:
		liste = Array(a[a.find("--liste") + 1].split(","))
	var allure := int(a[a.find("--allure") + 1]) if a.find("--allure") >= 0 else 0
	var x := 0.0
	var z := 0.0
	var larg := 0.0
	var rang := 0
	for e in liste:
		var b := Bete.creer(F[e])
		var l := float(F[e].L)
		var ech := 1.0 if l > 0.6 else 0.9 / l            # les petits sont agrandis pour être vus
		b.scale = Vector3.ONE * ech
		var place := maxf(1.7, l * ech * 1.5)
		x += place * 0.5
		b.position = Vector3(x, -0.3, z)
		x += place * 0.5
		b.rotation.y = 0.95
		add_child(b)
		b._t = 7.0
		for k in 14:
			b.animer(0.05, allure)
		_texte("%s%s" % [e, "" if ech == 1.0 else " (x%.1f)" % ech], b.position + Vector3(0, b.hauteur * ech + 0.45, 0))
		larg = maxf(larg, x)
		if x > 11.0:
			x = 0.0
			z -= 3.4
			rang += 1
	cam.position = Vector3(larg * 0.5, 1.4 + rang * 3.4 + larg * 0.1, larg * 0.55 + 1.6 + rang * 2.2)
	cam.look_at(Vector3(larg * 0.5, 0.4, z * 0.5))


## Les cultures à leurs quatre stades : --jeu cultures
func cultures() -> void:
	var x := 0
	for c in ["seigle", "lin", "chou", "navet"]:
		for stade in 4:
			_poser(Formes.mesh("champ_%d_%s" % [stade, c]), Transform3D(Basis(), Vector3(stade * 7.0 - 10.5, -0.3, -x * 7.2)))
		_texte(c, Vector3(-15.0, 0.8, -x * 7.2))
		x += 1
	cam.position = Vector3(0, 7.5, 12.5)
	cam.look_at(Vector3(0, 0, -7.0))


## L'apparence composée (lot 4) : --jeu apparences (corps, coiffures, barbes) ; --jeu tenues (vêtements, âge, tailles)
func _compo(a: Dictionary, etat: Dictionary, nom: String, p: Vector3, angle := 0.35) -> void:
	var d := Apparence.defaut(a.get("sexe", "m"))
	d.merge(a, true)
	_perso(Apparence.encoder(d, etat), 0, nom, p, angle)


func apparences() -> void:
	attente = 0.3
	var D: Dictionary = Donnees.apparence
	var k := 0
	for c in range(0, D.coiffures.size()):
		_compo({"sexe": "f" if c in [4, 5, 6, 7, 11, 12] else "m", "cheveux": c, "couleur": c % 8, "peau": c % 9, "yeux": c % 7, "visage": c % 5, "sourcils": 1 + c % 4}, {}, D.coiffures[c], Vector3((k % 7 - 3) * 1.25, -0.3, -float(k / 7) * 2.6))
		k += 1
	for b in range(1, D.barbes.size()):
		_compo({"cheveux": 1, "barbe": b, "couleur": (b * 3) % 8, "marque": b, "peau": 1 + b % 3}, {}, "%s, %s" % [D.barbes[b], D.marques[b]], Vector3((k % 7 - 3) * 1.25, -0.3, -float(k / 7) * 2.6))
		k += 1
	cam.fov = 34
	cam.position = Vector3(0, 4.6, 8.4)
	cam.look_at(Vector3(0, 0.6, -2.4))


func tenues() -> void:
	attente = 0.3
	var T := {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Sabots"}
	var l := [
		[{}, {}, "sous-vêtements"], [{"sexe": "f"}, {}, "sous-vêtements"],
		[{}, {"tenue": T}, "toile"], [{"sexe": "f"}, {"tenue": T.merged({"tete": "Item_Vet_Chaperon", "dos": "Item_Out_Besace"})}, "chaperon, besace"],
		[{}, {"tenue": T.merged({"torse": "Item_Arm_Gambison", "ceinture": "Item_Out_Ceinture", "dos": "Item_Out_SacCuir"}, true)}, "gambison, sac"],
		[{}, {"tenue": T.merged({"torse": "Item_Vet_TuniqueVeilleur", "dos": "Item_Out_Hotte"}, true)}, "Veilleur, hotte"],
		[{"morpho": 0}, {"tenue": T}, "maigre"], [{"morpho": 2}, {"tenue": T}, "fort"], [{"morpho": 2, "sexe": "f"}, {}, "forte"],
		[{"taille": 125}, {"tenue": T}, "1,25 m"], [{"taille": 210}, {"tenue": T}, "2,10 m"],
		[{"barbe": 4}, {"gris": 1, "calvitie": 1, "tenue": T}, "45 ans"], [{"barbe": 4}, {"gris": 2, "calvitie": 2, "tenue": T}, "55 ans"], [{"barbe": 5}, {"gris": 3, "calvitie": 3, "tenue": T}, "65 ans"]]
	for k in l.size():
		_compo(l[k][0], l[k][1], l[k][2], Vector3((k % 7 - 3) * 1.3, -0.3, -float(k / 7) * 3.0), 0.5 if not l[k][1].get("tenue", {}).has("dos") else 2.4)
	cam.fov = 34
	cam.position = Vector3(0, 3.4, 8.6)
	cam.look_at(Vector3(0, 0.7, -1.4))


## Le même personnage en pavés puis modelé : --jeu volumes
func volumes() -> void:
	attente = 0.4
	var T := {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "ceinture": "Item_Out_Ceinture"}
	var l := [[{}, {}], [{"sexe": "f", "cheveux": 6, "couleur": 6}, {}], [{"barbe": 4, "peau": 3}, {"tenue": T}],
		[{"sexe": "f", "cheveux": 4, "couleur": 4}, {"tenue": {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Bottes"}}],
		[{"barbe": 1}, {"tenue": {"torse": "Item_Arm_Tabard", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes"}}]]
	for k in l.size() * 2:
		Personnage.modele = k >= l.size()
		var q := k % l.size()
		_compo(l[q][0], l[q][1], "", Vector3((k - 4.5) * 0.95, -0.3, 0), 0.45)
	cam.fov = 26
	cam.position = Vector3(0, 1.35, 11.4)
	cam.look_at(Vector3(0, 0.62, 0))


## Bâtiments d'essai du lot 4 : --jeu architecture (biais, ailes, vitrines, terrasses)
func architecture() -> void:
	attente = 0.4
	var T := load("res://tests/test_architecte.gd")
	var x := -13.5
	for d in [[["###", "###", "##0"], "mur_colombage", {"0,2,2": "mur_colombage_vitrine", "1,2,2": "mur_colombage_porte", "2,2,b": "mur_colombage_fenetre", "2,0,1": "mur_colombage_fenetre", "2,1,1": "mur_colombage_fenetre"}, "toit_tuile", 40.0],
			[["####", "####", "##..", "##.."], "mur_pierre_taille", {"2,1,2": "mur_pierre_taille_comptoir", "3,1,2": "mur_pierre_taille_comptoir", "0,3,2": "mur_pierre_taille_porte", "1,3,2": "mur_pierre_taille_fenetre", "3,0,1": "mur_pierre_taille_fenetre"}, "toit_bardeaux", 38.0],
			[["####", "####"], "portique", {"0,1,2": "portique_garde", "3,1,2": "portique_garde", "3,0,1": "portique_garde", "3,1,1": "portique_garde"}, "toit_chaume", 45.0]]:
		var P: Dictionary = T.plan(d[0], d[1], d[2])
		if d[0].size() == 3:
			for q in [[0, 0], [1, 0], [0, 1], [1, 1]]:
				P.modules.append({"t": "plancher", "i": q[0], "j": q[1], "n": 1})
			for q in [[0, 0, 0], [1, 0, 0], [0, 0, 3], [0, 1, 3], [1, 0, 1], [1, 1, 1], [0, 1, 2], [1, 1, 2]]:
				P.modules.append({"t": "mur_colombage_fenetre" if q[2] == 2 else "mur_colombage", "i": q[0], "j": q[1], "n": 1, "c": q[2]})
		T.couvrir(P, d[3], d[4])
		var mi := MeshInstance3D.new()
		mi.mesh = FormesBatiments.assembler({"w": P.w, "d": P.d}, P.modules)
		mi.material_override = Formes.materiau()
		var f := MeshInstance3D.new()
		f.mesh = FormesBatiments.fondation(P, 0.4)
		f.material_override = Formes.materiau()
		mi.add_child(f)
		mi.position = Vector3(x + float(P.w), 0.7, 0)
		mi.rotation.y = 0.35
		add_child(mi)
		x += float(P.w) * 2.0 + 2.8
	cam.fov = 38
	cam.position = Vector3(0, 10.5, 24.0)
	cam.look_at(Vector3(0, 1.6, 0))


## Styles, motifs et couleurs d'enseignes : --jeu enseignes
func enseignes() -> void:
	attente = 0.4
	var noms := ["Au Bon Pain", "Au Cerf Blanc", "Chez Aude", "Forge", "Charpentier", "L'Aiguille Fine", "Poissonnerie", "Armes", "Écrivain public", "Potions", "Fil et Laine", "Arthy"]
	var motifs: Array = Donnees.portes_.enseignes.motifs.keys().filter(func(x): return x != "") + [""]
	var styles: Array = Donnees.portes_.enseignes.styles.keys()
	var couleurs: Array = Donnees.portes_.enseignes.couleurs.keys()
	for k in 12:
		var style: String = styles[k / 3] if k < 12 else "planche"
		var n := Enseignes.creer({"texte": noms[k] if k != 8 else "Écrivain public", "style": style, "motif": motifs[k], "couleur": couleurs[k % 6]})
		n.position = Vector3((k % 4 - 1.5) * 2.3, 2.6 - 1.35 * (k / 4), 0)
		add_child(n)
	cam.fov = 26
	cam.position = Vector3(0, 1.35, 9.6)
	cam.look_at(Vector3(0, 1.25, 0))


## Le modèle 3D installé (modeles.pck, ou ALEAS_MODELES=…) dans les poses du jeu : --jeu squelette
func squelette() -> void:
	attente = 1.2
	Personnage.externe = true
	var P := Personnage
	var l := [[P.ETAT_REPOS, "", "m"], [P.ETAT_MARCHE, "", "f"], [P.ETAT_COURSE, "", "m"], [P.ETAT_ASSIS, "", "f"], [P.ETAT_AGENOUILLE, "", "m"], [P.ETAT_ALLONGE, "", "f"],
		[Gestes.BASE + 2, "Item_Out_HachePierre", "m"], [Gestes.BASE + 5, "", "f"], [Gestes.BASE + 9, "", "m"], [P.ETAT_BRAS_CROISES, "", "f"], [P.ETAT_SALUE, "", "m"], [P.ETAT_INCLINE, "", "f"]]
	for k in l.size():
		_compo({"sexe": l[k][2]}, {"teintes": [k % 9, 0], "tenue": {"tete": "Item_Vet_Chaperon" if k == 0 else ""}}, "", Vector3((k % 6 - 2.5) * 1.5, 0.0, 0.5 - 2.6 * (k / 6)), 2.6 if k == 0 else 0.5)
		var p := get_children().filter(func(x): return x is Personnage)[-1] as Personnage
		p.etat = l[k][0]
		p.tenir(l[k][1])
	cam.fov = 28
	cam.position = Vector3(0, 4.2, 12.4)
	cam.look_at(Vector3(0, 0.9, -0.8))


func gros_plan() -> void:
	volumes()
	cam.fov = 13
	cam.position = Vector3(2.3, 1.25, 11.4)
	cam.look_at(Vector3(2.3, 0.62, 0))


## Corps d'Aléas (29/12) : visages tirés au hasard, de près.
func visages() -> void:
	seed(12)
	cam.position = Vector3(0, 1.62, 3.4)
	cam.look_at(Vector3(0, 1.52, 0))
	cam.fov = 38
	for k in 12:
		var a := Apparence.au_hasard("m" if k % 2 == 0 else "f")
		a.taille = 176 if k < 6 else 172
		_compo(a, {"tenue": {"torse": ["Item_Vet_TuniqueToile", "Item_Vet_Robe", "Item_Vet_Pourpoint"][k % 3]}, "teintes": [k % 9, 0]}, "", Vector3((k % 6 - 2.5) * 0.62, 0.0 if k < 6 else 0.62, 0.0 if k < 6 else -0.9))


func un_visage() -> void:
	cam.position = Vector3(0, 1.66, 1.25)
	cam.look_at(Vector3(0, 1.60, 0))
	cam.fov = 40
	var t := Time.get_ticks_usec()
	for k in 3:
		var a := Apparence.defaut("f" if k == 1 else "m")
		a.merge([{"cheveux": 1, "barbe": 4, "marque": 1}, {"cheveux": 4, "couleur": 6, "marque": 3, "sourcils": 4}, {"cheveux": 3, "barbe": 5, "couleur": 4, "peau": 5, "marque": 4}][k], true)
		a.taille = 176
		_compo(a, {"tenue": {"torse": "Item_Vet_TuniqueToile"}, "teintes": [k + 1, 0]}, "", Vector3((k - 1) * 0.48, 0, 0))
	print("trois corps composés en ", (Time.get_ticks_usec() - t) / 1000.0, " ms")



## Silhouettes : maigre, ordinaire, forte, musclée, frêle ; et de l'âge.
func silhouettes() -> void:
	cam.position = Vector3(0, 1.25, 5.4)
	cam.look_at(Vector3(0, 0.85, 0))
	cam.fov = 38
	var l := [{"morpho": 0}, {}, {"morpho": 2}, {"reglages": Apparence.ecrire_reglages({"muscles": 1.0, "carrure": 0.8, "cou": 0.6})}, {"reglages": Apparence.ecrire_reglages({"muscles": -1.0, "carrure": -0.8})}]
	for k in 10:
		var a: Dictionary = l[k % 5].duplicate()
		a.sexe = "m" if k < 5 else "f"
		a.taille = 176 if k < 5 else 168
		a.cheveux = 1 if k < 5 else 11
		_compo(a, {"tenue": {"jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "torse": "Item_Vet_TuniqueToile"} if k % 2 else {}, "teintes": [k % 9, 0]}, "", Vector3((k - 4.5) * 0.62, 0, 0), 0.4)


## Tous les habits, sur l'homme puis sur la femme, de face ou de dos (--dos).
func garde_robe() -> void:
	attente = 0.1
	var T := {"jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes"}
	var l := ["Item_Vet_TuniqueToile", "Item_Vet_Pourpoint", "Item_Vet_Robe", "Item_Vet_Tablier", "Item_Arm_Gambison", "Item_Arm_Tabard", "Item_Vet_TuniqueVeilleur"]
	var tetes := ["", "", "Item_Vet_Coiffe", "Item_Vet_Capuche", "Item_Vet_Chaperon", "", "Item_Vet_CapucheVeilleur"]
	var dos := "--dos" in OS.get_cmdline_user_args()
	for k in l.size():
		for s in 2:
			var t := T.duplicate()
			t.torse = l[k]
			if tetes[k] != "":
				t.tete = tetes[k]
			if k in [1, 2, 4]:
				t.ceinture = "Item_Out_Ceinture"
			if k in [2, 3]:
				t.pieds = "Item_Vet_Sabots"
			_compo({"sexe": "mf"[s], "taille": 175, "cheveux": [1, 11][s] if k != 5 else [3, 7][s], "barbe": 0, "couleur": (k + s * 3) % 8, "peau": 1 + (k + s) % 3}, {"tenue": t, "teintes": [[0, 2, 4, 3, 0, 0, 0][k], [0, 0, 0, 0, 6, 9, 9][k]]},
				"", Vector3((k * 2 + s - 6.5) * 0.92, -0.3, 0), 0.3 + (PI if dos else 0.0))
	var x := 3.25 if "--droite" in OS.get_cmdline_user_args() else -3.25
	cam.fov = 5.4
	cam.position = Vector3(x, 1.5, 21)
	cam.look_at(Vector3(x, 0.60, 0))


## Une allure image par image : --allure marche|trot|course|hache|… (--vitesse en m/s)
func pellicule() -> void:
	var A := OS.get_cmdline_user_args()
	var quoi := A[A.find("--allure") + 1] if "--allure" in A else "marche"
	var v := float(A[A.find("--vitesse") + 1]) if "--vitesse" in A else 1.5
	var e: int = {"marche": 1, "course": 2, "fuite": 13, "nage": 14, "danse": 11}.get(quoi, Gestes.BASE + maxi(Gestes.LISTE.find(quoi), 0))
	var outil: String = {"hache": "Item_Out_HachePierre", "pioche": "Item_Out_Pioche", "torche": "Item_Out_HachePierre/Item_Out_Torche"}.get(quoi, "")
	for k in 10:
		var a := Apparence.defaut("m" if k < 5 else "f")
		a.taille = 176
		var p := Personnage.creer(Apparence.encoder(a, {"tenue": {"jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "torse": "Item_Vet_TuniqueToile"}}), "")
		p.etat = 1 if quoi == "torche" else e
		add_child(p)
		p.tenir(outil)
		p.rotation.y = 1.15
		var duree := 1.6 + k * 0.1 if e < Gestes.BASE or quoi in ["hache", "pioche"] else 0.06 + k * 0.14
		for i in int(duree / 0.02):
			p.position = Vector3(i * 0.02 * v, -0.3, 0) if e < Gestes.BASE else p.position
			p._process(0.02)
		p.position = Vector3((k % 5 - 2) * 1.35, -0.3, -float(k / 5) * 2.4)
		p.set_process(false)
	cam.position = Vector3(0, 2.2, 9.0)
	cam.look_at(Vector3(0, 0.85, -1.0))
	cam.fov = 21
