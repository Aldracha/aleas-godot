extends BaseTest
## Personnages à squelette achetés : préparation (modeles.pck) et animation, sur un mannequin fait maison
## (tests/mannequin, fabriqué par faire.py avec les noms d'os de Mixamo et d'Epic). Aucun modèle du commerce ici.
## Lancer : godot --headless res://tests/test_modeles.tscn

const PX := Personnage.PX


func _ready() -> void:
	preparer()
	nom_test = "MODELES"
	var t0 := Time.get_ticks_msec()
	_noms()
	for dossier in ["Mixamo", "UE"]:
		await _paquet(dossier)
	bilan(t0)


func _squelette(noms: Array) -> Skeleton3D:
	var s := Skeleton3D.new()
	for n in noms:
		s.add_bone(n[0])
		if n[1] != "":
			s.set_bone_parent(s.find_bone(n[0]), s.find_bone(n[1]))
	return s


func _noms() -> void:
	print("\n== Noms d'os : Unity et Blender en plus d'Epic et de Mixamo")
	var unity := [["Hips", ""], ["Spine", "Hips"], ["Chest", "Spine"], ["Neck", "Chest"], ["Head", "Neck"], ["HeadTop_End", "Head"]]
	var blender := [["pelvis", ""], ["spine", "pelvis"], ["neck", "spine"], ["head", "neck"]]
	for c in ["Left", "Right"]:
		unity.append_array([[c + "Shoulder", "Chest"], [c + "UpperArm", c + "Shoulder"], [c + "UpperArmTwist", c + "UpperArm"], [c + "LowerArm", c + "UpperArm"], [c + "Hand", c + "LowerArm"],
			[c + "HandIndex1", c + "Hand"], [c + "UpperLeg", "Hips"], [c + "LowerLeg", c + "UpperLeg"], [c + "Foot", c + "LowerLeg"], [c + "Toes", c + "Foot"]])
	for c in ["L", "R"]:
		blender.append_array([["upper_arm." + c, "spine"], ["forearm." + c, "upper_arm." + c], ["hand." + c, "forearm." + c], ["thigh." + c, "pelvis"], ["shin." + c, "thigh." + c], ["foot." + c, "shin." + c]])
	for x in [["Unity", unity], ["Blender", blender]]:
		var s := _squelette(x[1])
		var os := CorpsSquelette.reconnaitre(s)
		ok("%s : tous les os reconnus" % x[0], CorpsSquelette.manquants(os).is_empty(), str(CorpsSquelette.manquants(os)))
		if x[0] == "Unity":
			ok("Ni les os de torsion ni les doigts à la place du bras et de la main", s.get_bone_name(os.bras_g) == "LeftUpperArm" and s.get_bone_name(os.main_d) == "RightHand" and s.get_bone_name(os.tete) == "Head")
		s.free()
	ok("« Female » n'est pas « male »", ModelesPrives.sexe_de("SM_FantasyFemale.fbx") == "f" and ModelesPrives.sexe_de("SM_FantasyMale.fbx") == "m")


func _paquet(dossier: String) -> void:
	print("\n== %s : préparer, charger, animer" % dossier)
	var ici := ProjectSettings.globalize_path("user://essai_modeles_%s/" % dossier)
	var src := ProjectSettings.globalize_path("res://tests/mannequin/")
	for d in [dossier, "T_Male_extracted", "T_Female_extracted"]:
		DirAccess.make_dir_recursive_absolute(ici + d)
		for f in DirAccess.get_files_at(src + d):
			DirAccess.copy_absolute(src + d + "/" + f, ici + d + "/" + f)
	var pck := ici + "modeles.pck"
	ok("Le paquet se fabrique", ModelesPrives.preparer(ici, pck))
	ok("Compte rendu écrit à côté", FileAccess.get_file_as_string(ici + "modeles-rapport.txt").contains("tous reconnus"))
	OS.set_environment("ALEAS_MODELES", pck)
	ModelesPrives.recharger()
	ProjectSettings.load_resource_pack(pck, true)
	ok("Les deux personnages sont là", ModelesPrives.a_des_personnages())
	Personnage.externe = true
	CorpsAleas.actif = false
	for sexe in ["m", "f"]:
		var a := Apparence.defaut(sexe)
		var p := Personnage.creer(Apparence.encoder(a, {}), "")
		add_child(p)
		var q := p._sq
		ok("%s : le squelette remplace le corps du jeu" % sexe, q != null and not (p._pieces[0][0] as Node3D).visible)
		var debout := func() -> void:
			for k in 60:
				p._animer(0.05)
		debout.call()
		var lieu := func(os: String) -> Vector3: return q._S * q.sq.get_bone_global_pose(q._os[os]).origin
		var tete: Vector3 = lieu.call("tete")
		ok("%s : à la bonne taille" % sexe, tete.y > 0.80 * Personnage.haut_px() * PX and tete.y < 0.95 * Personnage.haut_px() * PX, "%.2f" % tete.y)
		ok("%s : la droite à droite, il regarde devant" % sexe, lieu.call("main_d").x < -0.1 and lieu.call("main_g").x > 0.1 and q._S.basis * Vector3.ZERO == Vector3.ZERO)
		ok("%s : bras pendants, pieds au sol" % sexe, lieu.call("main_d").y < lieu.call("cuisse_d").y + 0.12 and lieu.call("pied_d").y < 0.2, "%s / %s" % [lieu.call("main_d"), lieu.call("pied_d")])
		p.etat = Personnage.ETAT_SALUE
		debout.call()
		ok("%s : salue, la main au-dessus de l'épaule" % sexe, lieu.call("main_d").y > lieu.call("bras_d").y + 0.15)
		p.etat = Personnage.ETAT_ALLONGE
		debout.call()
		ok("%s : allongé, tout le corps près du sol" % sexe, lieu.call("tete").y < 0.35 and lieu.call("pied_d").y < 0.35, "%s" % lieu.call("tete"))
		p.etat = Personnage.ETAT_REPOS
		debout.call()
		p.tenir("Item_Out_HachePierre")
		debout.call()
		var outil := (p.corps.transform * p.bras_d.transform * p.avant_bras_d.transform * p._outil.transform).origin
		ok("%s : l'outil est dans la main" % sexe, outil.distance_to(lieu.call("main_d")) < 0.2, "%.2f m" % outil.distance_to(lieu.call("main_d")))
		p.montrer_tete(false)
		ok("%s : à la première personne, pas de tête devant les yeux" % sexe, q.sq.get_bone_pose_scale(q._os.tete).x < 0.01)
		if sexe == "m":
			ok("La cape est à part, et suit le corps", q.piece("cape", true) and q.sq.get_node("cape").get_child(0) is MeshInstance3D)
			var mat := (ModelesPrives._maillages(q)[0] as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
			ok("Sa texture est retrouvée d'après le nom du matériau", mat.albedo_texture != null and str(mat.get_meta("couleur")).contains("M_"), str(mat.get_meta("couleur", "")))
			var t := Time.get_ticks_usec()
			for k in 300:
				q.appliquer(p._pose, Vector3(0, 12, 0))
			var cout := (Time.get_ticks_usec() - t) / 300.0
			ok("Trente personnages coûtent moins de 5 ms par image", cout * 30.0 < 5000.0, "%.0f µs chacun" % cout)
		p.queue_free()
	Personnage.externe = false
	var sans := Personnage.creer(Apparence.encoder(Apparence.defaut("m"), {}), "")
	add_child(sans)
	ok("Sans le modèle : le corps du jeu, comme avant", sans._sq == null and (sans._pieces[0][0] as Node3D).visible)
	sans.queue_free()
	CorpsAleas.actif = true
	await get_tree().process_frame
