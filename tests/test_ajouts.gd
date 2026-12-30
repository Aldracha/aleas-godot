extends Node
## Mode créatif, modèles 3D ajoutés par les joueurs : copie du jeu vers .glb, relecture, panneaux, clôtures, réglages.
##   godot --headless res://tests/test_ajouts.tscn
const D := "user://essai_modeles"
var total := 0
var bons := 0


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(D))
	for f in DirAccess.get_files_at(D):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(D.path_join(f)))
	MesModeles._dossier = D
	MesModeles.lire()
	var deja := MesModeles.noms().size()
	# --- un objet du jeu, copié pour Blender puis relu
	for c in ["kit:Barrel", "forme:etabli", "compo:puits", "kit:Banner_1", "kit:Chandelier", "kit:BookGroup_Medium_1"]:
		if not FormesCreation.fiche(c).has("nom"):
			ok("%s est au catalogue" % c, false)
			continue
		var nom := MesModeles.copier_du_jeu(c)
		ok("%s : copié" % c, nom != "", nom)
		var a := FormesCreation.boite(c)
		var b := MesModeles.mesures(nom)
		if float(FormesCreation.fiche(c).get("tourne", 0.0)) == 0.0:
			ok("  mêmes dimensions", a.position.distance_to(b.position) < 0.01 and a.size.distance_to(b.size) < 0.01, "%s / %s" % [a, b])
		var f := MesModeles.forme(nom)
		ok("  mêmes triangles, matières du jeu", f.triangles == FormesCreation.mesh(c).get_faces().size() / 3 and f.parts.size() == 1 and f.parts[0].mat == null, "%d" % f.triangles)
		var m0: PackedColorArray = FormesCreation.mesh(c).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var m1: PackedColorArray = MesModeles.maillage(nom).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		ok("  mêmes teintes", _moyenne(m0).is_equal_approx(_moyenne(m1)) or absf(_moyenne(m0).r - _moyenne(m1).r) < 0.03, "%s / %s" % [_moyenne(m0), _moyenne(m1)])
	ok("Les plantes ne se copient pas", MesModeles.copier_du_jeu("nature:Pine_1") == "")
	ok("Le tonneau est au catalogue", FormesCreation.fiche("perso:Tonneau").get("rayon", "") == "perso", str(FormesCreation.fiche("perso:Tonneau")))
	MesModeles.regler("Tonneau", {"remplace": true, "taille": 2.0})
	FormesCreation.oublier("perso:Tonneau")
	ok("Il peut remplacer celui du jeu", FormesCreation.vrai("kit:Barrel") == "perso:Tonneau" and FormesCreation.mesh("kit:Barrel").get_aabb().size.y > 1.4, str(FormesCreation.mesh("kit:Barrel").get_aabb().size))
	MesModeles.regler("Tonneau", {"remplace": false, "taille": 1.0})
	ok("Ses réglages sont écrits à côté", FileAccess.file_exists(D.path_join("Tonneau.json")))
	# --- panneaux
	for m in ["colombage", "pierre", "rondins"]:
		for o in ["", "fenetre", "porte"]:
			var nom := MesModeles.copier_panneau(m, o)
			if nom == "":
				ok("Panneau %s %s" % [m, o], not Donnees.construction.modules.has("mur_" + m + "_" + o))
				continue
			var mauvais := MesModeles.controle(nom).filter(func(x): return not x[0])
			ok("Panneau %s %s : sans reproche" % [m, o], mauvais.is_empty(), str(mauvais))
			ok("  porte qui s'ouvre", (MesModeles.forme(nom).battants.size() == 1) == (o == "porte"))
	ok("Un nouveau style de mur", Creation.D().murs.has("perso:Mur à colombage"))
	MesModeles.regler("Mur à colombage fenêtre", {"famille": "Mur à colombage"})
	MesModeles.regler("Mur à colombage porte", {"famille": "Mur à colombage"})
	var plat := FormesCreation.Plat.new()
	var e := {"g": "mur", "style": "perso:Mur à colombage", "points": [[0, 0], [7, 0], [7, 5], [0, 5]], "ferme": true, "niveaux": 2, "sol": "plancher", "toit": "toit_tuile", "graine": 3, "pans": {"0:1:0": "porte", "0:2:0": "fenetre", "1:0:1": "perso:Mur de moellons"}}
	ok("La porte et la fenêtre de sa famille", FormesMaison.type_panneau(e, 0, 1, 0) == "perso:Mur à colombage porte" and FormesMaison.type_panneau(e, 0, 2, 0) == "perso:Mur à colombage fenêtre")
	ok("Un panneau d'ailleurs, posé seul", FormesMaison.type_panneau(e, 1, 0, 1) == "perso:Mur de moellons")
	var M := FormesMaison.assembler(e, plat)
	ok("Une maison entière", M.groupes.size() == 3 and M.battants.size() == 1, str(M.groupes.keys()))
	var bb: AABB = M.groupes.e0.get_aabb()
	ok("  coupée à sa longueur", bb.size.x < 7.7 and bb.size.x > 7.0 and bb.size.z < 5.7, str(bb.size))
	e.style = "perso:Introuvable"
	ok("Modèle absent : la maison tient quand même", FormesMaison.est(e) and FormesMaison.assembler(e, plat).groupes.e0.get_surface_count() > 0)
	# --- clôture et gabarits
	for g in MesModeles.GENRES:
		var nom := MesModeles.gabarit(g[0], "Gabarit " + str(g[0]))
		ok("Gabarit : %s" % g[1], nom != "" and str(MesModeles.fiche(nom).genre) == g[0] and MesModeles.controle(nom).all(func(x): return x[0]), str(MesModeles.controle(nom)))
	var cl := {"g": "mur", "style": "perso:Gabarit cloture", "points": [[0, 0], [9, 0], [9, 4]], "ouv": [{"s": 0, "u": 0.5, "t": "portillon"}]}
	var r := FormesMurs.assembler(cl, plat)
	ok("Une clôture à soi, avec son portillon", r.mur.get_aabb().size.x > 8.8 and r.mur.get_aabb().size.y > 0.9 and r.battants != null, str(r.mur.get_aabb()))
	ok("Objet tenu : dans la liste des mains", Creation.D().mains.any(func(x): return x[0] == "perso:Gabarit main"))
	var p := Personnage.creer("voyageur", "")
	add_child(p)
	p.tenir("perso:Gabarit main")
	ok("  et dans la main", p._outil != null and p._outil.mesh.get_surface_count() > 0)
	ok("Fichier refusé, avec une explication", MesModeles.recevoir("user://photo.png") == "" and str(MesModeles.erreurs[""]).contains("Blender"))
	# --- deux fichiers enregistrés par Blender 5.3
	var bl := MesModeles.recevoir(ProjectSettings.globalize_path("res://tests/modeles/Mur mixte.glb"))
	ok("Blender : un panneau reconnu tout seul", MesModeles.fiche(bl).genre == "mur" and not MesModeles.fiche(bl).centrer and MesModeles.controle(bl).all(func(x): return x[0]), str(MesModeles.fiche(bl)))
	ok("  la rue du bon côté", MesModeles.mesures(bl).position.z < -0.3 and MesModeles.mesures(bl).end.z < 0.2, str(MesModeles.mesures(bl)))
	bl = MesModeles.recevoir(ProjectSettings.globalize_path("res://tests/modeles/Coffre rouge.glb"))
	ok("Blender : un coffre, sa serrure devant, sa flamme", MesModeles.fiche(bl).flamme is Array and MesModeles.forme(bl).parts.size() == 2 and MesModeles.mesures(bl).end.z > 0.3, str(MesModeles.fiche(bl)))
	ok("Les matières du jeu pour Blender", MesModeles.palette() != "")
	ok("  qui n'encombrent pas le catalogue", not MesModeles.existe("Matieres du jeu"))
	# --- relu quand il change
	var avant := MesModeles.mesures("Tonneau").size
	OS.delay_msec(1100)
	var g := FileAccess.get_file_as_bytes(D.path_join("Établi.glb")) if MesModeles.existe("Établi") else FileAccess.get_file_as_bytes(D.path_join("Puits.glb"))
	var fic := FileAccess.open(D.path_join("Tonneau.glb"), FileAccess.WRITE)
	fic.store_buffer(g)
	fic.close()
	ok("Le fichier changé est relu", MesModeles.lire() == ["Tonneau"] and MesModeles.mesures("Tonneau").size.distance_to(avant) > 0.1, "%s puis %s" % [avant, MesModeles.mesures("Tonneau").size])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(D.path_join("Tonneau.glb")))
	MesModeles.lire()
	ok("Un fichier retiré quitte le catalogue", FormesCreation.fiche("perso:Tonneau").is_empty())
	FormesCreation.oublier("perso:Tonneau")
	ok("  et une caisse grise le remplace dans les projets", FormesCreation.mesh("perso:Tonneau").get_aabb().size.y > 0.5)
	await _dans_le_creatif()
	for f in DirAccess.get_files_at(D):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(D.path_join(f)))
	MesModeles.lire()
	ok("Tout est rangé", MesModeles.noms().size() == deja)
	print("AJOUTS %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)


func _moyenne(c: PackedColorArray) -> Color:
	var s := Color(0, 0, 0, 0)
	for x in c:
		s += x
	return s / maxf(1.0, c.size())


func _dans_le_creatif() -> void:
	get_window().size = Vector2i(1280, 720)
	Creatif.projet = Creation.vide("Essai")
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	# un fichier venu d'ailleurs, lâché sur la fenêtre
	DirAccess.copy_absolute(ProjectSettings.globalize_path(D.path_join("Gabarit objet.glb")), ProjectSettings.globalize_path("user://Ma table.glb"))
	sc.recevoir_fichiers(PackedStringArray(["user://Ma table.glb"]))
	await get_tree().process_frame
	ok("Un fichier lâché sur la fenêtre ouvre sa fiche", sc.ui.fiche_modele != null and sc.ui.fiche_modele.nom == "Ma table")
	for g in MesModeles.GENRES:                         # la fiche sait montrer chaque genre
		sc.ui.fiche_modele._regler({"genre": g[0]})
		await get_tree().process_frame
	ok("La fiche montre chaque genre", sc.ui.fiche_modele._scene.get_child_count() > 0)
	sc.ui.fiche_modele._regler({"genre": "objet", "taille": 1.5, "flamme": [0, 1.2, 0]})
	sc.ui.fiche_modele._finir(true)
	await get_tree().process_frame
	ok("« Poser dans le monde » prend l'outil", sc.outil == "poser" and sc.cle == "perso:Ma table" and sc.ui.fiche_modele == null, "%s %s" % [sc.outil, sc.cle])
	ok("Sa carte est au rayon", sc.ui.articles("perso").any(func(x): return x[0] == "perso:Ma table"))
	sc._place = {"x": 520.0, "y": sc.monde.hauteur(520, 560), "z": 560.0, "a": 0.0, "dans": 0}
	var id: int = sc.poser_ici()[0]
	var n: Node3D = sc.vue.noeuds[id]
	ok("Posé, avec sa flamme et de quoi s'y cogner", n.find_children("*", "StaticBody3D", true, false).size() == 1 and n.get_children().any(func(x): return x is Flamme))
	sc.prendre("choisir")
	sc.choisir([id])
	await get_tree().process_frame
	await get_tree().process_frame
	# son fichier change pendant qu'il est posé
	OS.delay_msec(1100)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(D.path_join("Puits.glb")), ProjectSettings.globalize_path(D.path_join("Ma table.glb")))
	sc.relire_modeles()
	await get_tree().process_frame
	ok("Enregistré de nouveau, il change dans le monde", sc.vue.noeuds[id] != n and (sc.vue.noeuds[id].get_child(0) as MeshInstance3D).mesh.get_aabb().size.y > 3.0)
	# un mur à soi, et ses panneaux
	sc.prendre("mur", "perso:Mur à colombage")
	var e := sc._mur_neuf([Vector2(530, 560), Vector2(538, 560), Vector2(538, 566), Vector2(530, 566)], true)
	var m := sc.creation.ajouter(e)
	ok("Une maison dans ce mur", sc.vue.noeuds[m].get_child_count() >= 2)
	sc.cle = "porte"
	sc.outil = "panneau"
	sc._place = {"id": m, "s": 0, "k": 1, "n": 0, "l": 2.0, "M": Transform3D()}
	sc.changer_panneau()
	ok("L'outil « porte » met la porte de ce mur", FormesMaison.type_panneau(sc.creation.elements[m], 0, 1, 0) == "perso:Mur à colombage porte" and sc.vue.noeuds[m].get_node_or_null("b0") != null)
	sc.choisir([m])
	await get_tree().process_frame
	await get_tree().process_frame
	var cl := sc.creation.ajouter({"g": "mur", "style": "perso:Gabarit cloture", "points": [[520, 570], [527, 571]]})
	ok("Une clôture à soi", sc.vue.noeuds[cl].get_child_count() == 2)
	sc.choisir([cl])
	await get_tree().process_frame
	await get_tree().process_frame
	# refaire un objet du jeu
	sc.ui.refaire_dans_blender("kit:Barrel")
	await get_tree().process_frame
	ok("« Refaire dans Blender » copie l'objet et ouvre sa fiche", sc.ui.fiche_modele != null and str(MesModeles.fiche(sc.ui.fiche_modele.nom).origine) == "kit:Barrel")
	var nom := sc.ui.fiche_modele.nom
	var ton := sc.creation.ajouter({"g": "objet", "c": "kit:Barrel", "x": 522.0, "y": 0.0, "z": 562.0, "a": 0.0})
	sc.ui.fiche_modele._regler({"remplace": true, "taille": 3.0})
	ok("« Remplacer partout » : même les tonneaux déjà posés", (sc.vue.noeuds[ton].get_child(0) as MeshInstance3D).mesh.get_aabb().size.y > 2.0)
	sc.ui.fiche_modele._finir(false)
	await get_tree().process_frame
	MesModeles.supprimer(nom)
	sc.modele_maj(nom)
	sc.ui.ajouter_modele()
	await get_tree().process_frame
	sc.ui._fermer_boite()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://Ma table.glb"))
	sc.creation.sale = false
