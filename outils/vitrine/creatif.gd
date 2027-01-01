extends Node
## Photographie le mode créatif : --suite "cam:430,30,560,0,-0.5;photo:/tmp/a.png;rayon:murs;…" [--projet fichier.json | --vide]
var sc: Creatif


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	if a.has("--modeles"):                     # dossier « mes_modeles » d'essai
		MesModeles._dossier = a[a.find("--modeles") + 1]
	if a.has("--neuve"):                       # --neuve plaine|collines|ile|montagnes
		Creatif.projet = Creation.carte_neuve("Essai", a[a.find("--neuve") + 1], 7)
	elif a.has("--vide"):
		Creatif.projet = Creation.vide("Essai")
	elif a.has("--projet"):
		Creatif.projet = Creation.ouvrir(a[a.find("--projet") + 1])
	else:
		Creatif.projet = Creation.copie_capitale(Donnees.monde, "Ma ville")
	print("copie ", Time.get_ticks_msec() - t0, " ms, ", Creatif.projet.elements.size(), " elements")
	sc = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	if a.has("--leger"):                       # rendu logiciel : sans ombres ni lissage
		sc.visuel.ombres = false
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	print("pret en ", Time.get_ticks_msec() - t0, " ms")
	for cmd in a[a.find("--suite") + 1].split(";", false):
		await _faire(cmd.get_slice(":", 0), cmd.substr(cmd.get_slice(":", 0).length() + 1))
	get_tree().quit()


func _trouver(q: String) -> int:
	if q.is_valid_int():
		return int(q)
	for id in sc.creation.elements:
		var e: Dictionary = sc.creation.elements[id]
		if str(e.get("nom", "")).contains(q) or str(e.get("plan", "")) == q or str(e.get("style", "")) == q or str(e.get("c", "")) == q:
			return id
	return 0


func _faire(c: String, v: String) -> void:
	var f := v.split_floats(",")
	match c:
		"cam":
			sc.cam.position = Vector3(f[0], f[1], f[2])
			sc.lacet = f[3]
			sc.tangage = f[4]
			sc._orienter()
		"photo":
			for k in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(v)
		"mesure":                         # temps de quelques images, et ce qu'elles dessinent
			for k in int(v):
				var t0 := Time.get_ticks_msec()
				await RenderingServer.frame_post_draw
				print("image %d ms, %d objets, %d triangles, %d dessins" % [Time.get_ticks_msec() - t0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		"vignettes":                      # toutes les images du rayon sont prêtes
			while not sc.vignettes._file.is_empty() or sc.vignettes._en_cours:
				await get_tree().process_frame
		"attends":
			await get_tree().create_timer(float(v)).timeout
		"rayon": sc.ui.ouvrir_rayon(v)
		"famille":
			sc.ui._famille[sc.ui.rayon] = v
			sc.ui._remplir()
		"gabarit":                        # gabarit:genre,nom — un modèle neuf dans un dossier d'essai
			MesModeles.gabarit(v.get_slice(",", 0), v.get_slice(",", 1))
		"element":
			var x: Dictionary = JSON.parse_string(v)
			if x.g in ["objet", "pnj"] and not x.has("y"):
				x.y = sc.monde.hauteur(x.x, x.z)
			sc.creation.ajouter(x)
		"separer": print("etage ", sc.separer_etage(int(v)))
		"dessus": print("etage ", sc.etage_dessus(int(v)))
		"modif": sc.modifier(int(v.get_slice("|", 0)), JSON.parse_string(v.substr(v.find("|") + 1)))
		"copier": sc.ui.refaire_dans_blender(v)
		"fiche":
			sc.ui.regler_modele(v)
			await get_tree().process_frame
		"fermer":
			if sc.ui.fiche_modele:
				sc.ui.fiche_modele._finir(false)
			sc.ui._fermer_boite()
		"regler": sc.ui.fiche_modele._regler(JSON.parse_string(v))
		"ajouter": sc.ui.ajouter_modele()
		"appel": sc.ui.call(v)               # une fonction de l'interface : mise_en_jeu…
		"relire": sc.relire_modeles()
		"prendre": sc.prendre(v.get_slice(",", 0), v.substr(v.get_slice(",", 0).length() + 1))
		"souris":
			sc.souris = Vector2(f[0], f[1])
			sc._viser_outil()
			await get_tree().physics_frame
		"clic":
			sc.souris = Vector2(f[0], f[1])
			await get_tree().physics_frame
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = sc.souris
			if sc.outil == "poser":
				sc._place = sc.placement(sc.cle, sc.souris)
			elif sc.outil == "ouverture":
				sc._place = sc._sur_un_mur()
			elif sc.outil == "panneau":
				sc._place = sc.panneau_vise()
			sc._presser(e)
			sc._relacher()
		"tour": sc.tour = float(v)
		"dire":
			for id in sc.creation.elements:
				print(" ms ", id, " ", sc.creation.elements[id])
		"ponts": sc.poser_ponts(sc.selection[0])
		"bord": sc.ui.route_bord = v
		"saison": sc.regler_saison(v)
		"foret":
			await get_tree().process_frame
			print(" ms foret ", sc.visuel.foret.bilan())
		"semer":                          # clé;largeur puis x0,y0,x1,y1 à l'écran : clé,largeur,x0,y0,x1,y1
			sc.prendre("poser", v.get_slice(",", 0))
			sc.ui.semis_rayon = f[1] * 0.5
			sc.souris = Vector2(f[2], f[3])
			await get_tree().physics_frame
			sc._place = sc.placement(sc.cle, sc.souris)
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			sc._presser(ev)
			for k in 60:
				sc.souris = Vector2(lerpf(f[2], f[4], k / 59.0), lerpf(f[3], f[5], k / 59.0))
				sc._semer()
			sc._relacher()
			sc.prendre("choisir")
			print(" ms semis ", sc.creation.elements.size())
		"etages": sc.ui.maison_etages = int(v)
		"tracer":                         # genre,x,z,x,z,…[,boucle] : pose une route
			var pts := []
			for k in range(1, f.size() - 1, 2):
				pts.append(Vector2(f[k], f[k + 1]))
			sc.prendre("route", v.get_slice(",", 0))
			sc._trace = pts
			sc.finir_route(v.ends_with("boucle"))
			sc.choisir([])
			sc.prendre("choisir")
		"finir": sc.finir_mur(v == "boucle")
		"pinceau":                        # quoi,x,z,largeur,force,secondes[,x2,z2] : un coup de pinceau (ou de peinture, quoi = numéro du sol)
			var g := v.split(",")
			sc.prendre("peindre" if g[0].is_valid_int() else "relief", g[0])
			sc.ui.pinceau_larg = f[3]
			sc.ui.pinceau_force = f[4]
			sc.sol.demarrer(Vector3(f[1], sc.monde.hauteur(f[1], f[2]), f[2]))
			var a := Vector2(f[1], f[2])
			var b := Vector2(f[6], f[7]) if f.size() > 7 else a
			if g[0] == "rampe":
				sc.sol.coup.fin = Vector3(b.x, sc.monde.hauteur(b.x, b.y), b.y)
			else:
				for k in int(f[5] * 30.0):
					sc.sol.appliquer(a.lerp(b, k / maxf(1.0, f[5] * 30.0 - 1.0)), 1.0 / 30.0)
			sc.sol.finir_coup()
			sc.prendre("choisir")
		"eau", "galerie", "chemin":       # genre,x,z,x,z,…[,boucle] ; galerie : genre,x,y,z,…
			var pts := []
			sc.prendre(c, v.get_slice(",", 0))
			if c == "eau":
				for k in range(1, f.size() - 1, 2):
					pts.append(Vector2(f[k], f[k + 1]))
			else:
				for k in range(1, f.size() - 2, 3):
					pts.append(Vector2(f[k], f[k + 2]))
					sc.sol.ys.append(f[k + 1])
			sc._trace = pts
			if c == "eau":
				sc.sol.finir_eau(v.ends_with("boucle"))
			elif c == "chemin":
				sc.sol.finir_chemin(v.ends_with("boucle"))
			else:
				sc.sol.finir_galerie(v.ends_with("boucle"))
			sc.choisir([])
			sc.prendre("choisir")
		"entree":                         # x,z[,angle] : une entrée de mine, tournée vers la pente
			var q := Vector2(f[0], f[1])
			var an := f[2] if f.size() > 2 else Mines.angle_de_la_pente(q, sc.vue.relief.sol_brut)
			sc.prendre("poser", "entree:mine")
			sc._place = {"x": q.x, "y": sc.monde.hauteur(q.x, q.y), "z": q.y, "a": 0.0 if is_nan(an) else an, "dans": 0}
			print(" ms entree ", sc.poser_ici())
			sc.prendre("choisir")
		"sous": sc.regler_coupe(-2 if v == "1" else -1)
		"choisir": sc.choisir([_trouver(v)] if v != "" else [])
		"poignee":
			sc.poignee = {v.get_slice(",", 0): int(v.get_slice(",", 1))}
			sc._refaire_poignees()
			sc.ui.a_rafraichir()
		"cadrer":
			sc.cadrer(sc.selection)
		"coupe": sc.regler_coupe(int(v))
		"budget":
			Flamme.budget = int(v)
			for k in 6:
				await get_tree().process_frame
			print("lumieres ", Flamme.allumees, " sur ", Flamme.budget)
		"heure": sc.creation.heure = float(v)
		"modele":                         # pose un modèle fourni : rang,x,z,angle
			sc.creation.poser_modele(Creation.modeles_du_jeu()[int(f[0])], Vector3(f[1], sc.monde.hauteur(f[1], f[2]), f[2]), f[3], sc.monde)
			sc.ui.message("")
			await get_tree().process_frame
		"amenager": sc.amenager(_trouver(v))
		"dessiner": sc.dessiner(_trouver(v))
		"pnj": sc.ui.editer_pnj(_trouver(v))
		"page": sc.ui.atelier._pages.current_tab = int(v)
		"apercu": sc.ui._apercu.montrer(v, "Aperçu")
		"grand":
			sc.ui._grand = true
			sc.ui._taille_catalogue()
		"defile": sc.ui._defil.scroll_vertical = int(v)
		"marche":
			sc.basculer_marche()
			await get_tree().create_timer(0.6).timeout
		"parler": sc._parler(_trouver(v))
		"cacher": sc.ui.masquer()
		"tourner": sc.tourner = true
		"menu":
			sc.ui._montrer_aide()
