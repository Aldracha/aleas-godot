extends Node
## Un vrai client, relié à un vrai serveur (test_reseau_cartes.sh), qui n'a aucune des cartes du serveur : il reçoit celle où il arrive,
## y marche jusqu'au passage, et passe dans le val, dont il reçoit aussi les retouches.
var bons := 0
var tous := 0
var voyages := []


func ok(quoi: String, c: bool, detail := "") -> void:
	tous += 1
	bons += 1 if c else 0
	print("  %s %s%s" % ["OK   " if c else "ÉCHEC", quoi, "" if detail == "" else "  (%s)" % detail])


func attendre(c: Callable, secondes: float) -> bool:
	var fin := Time.get_ticks_msec() + secondes * 1000.0
	while Time.get_ticks_msec() < fin:
		if c.call():
			return true
		await get_tree().process_frame
	return false


func _ready() -> void:
	var vide := ProjectSettings.globalize_path("user://aucune_carte")
	DirAccess.make_dir_recursive_absolute(vide)
	Cartes.dossier_force = vide
	Cartes.oublier()
	for f in DirAccess.get_files_at(Cartes.RECUES) if DirAccess.dir_exists_absolute(Cartes.RECUES) else []:
		DirAccess.remove_absolute(Cartes.RECUES.path_join(f))
	Reseau.voyage.connect(func(i): voyages.append([i.cle, Time.get_ticks_msec()]))
	Reseau.echec.connect(func(r): print("échec : ", r))
	Reseau.rejoindre("ws://127.0.0.1:%d" % Reseau.PORT, "Voyageuse", "robot_1", false, "", {"carte": "exemple-hautes-terres", "depart": [500.0, 45.0]})
	var la := await attendre(func(): return Reseau.etat != null and Reseau.etat.id != 0 and Donnees.carte_active == "exemple-hautes-terres", 40.0)
	ok("Sans la carte, elle arrive quand même sur les Hautes-Terres", la, Donnees.carte_active)
	if not la:
		return _fin()
	var recues := Array(DirAccess.get_files_at(Cartes.RECUES))
	ok("Le serveur lui a envoyé la carte, gardée pour la prochaine fois", recues.size() >= 1, str(recues))
	ok("C'est la même : relief, mine et passage", Donnees.dessinee != null and Donnees.dessinee.passages.size() == 1 and Donnees.dessinee._sols.size() > 2)
	var e := Reseau.etat
	var p: Dictionary = Donnees.dessinee.passages[0]
	var but: Vector2 = Vector2(p.x, p.z) + p.u * 2.0
	print("  de ", e.pos, " à ", but)
	var t0 := Time.get_ticks_msec()
	while Donnees.carte_active == "exemple-hautes-terres" and Time.get_ticks_msec() - t0 < 60000:
		if Reseau.etat and Reseau.etat.id != 0:
			Reseau.entree_dir = (but - Vector2(Reseau.etat.pos.x, Reseau.etat.pos.z)).normalized()
			Reseau.entree_course = true
		await get_tree().process_frame
	Reseau.entree_dir = Vector2.ZERO
	ok("Elle passe la ligne et arrive dans le val", Donnees.carte_active == "val", "après %.1f s de marche" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await attendre(func(): return Reseau.etat.id != 0 and Reseau.etat.pos.length() > 1.0, 10.0)
	var q := Vector2(Reseau.etat.pos.x, Reseau.etat.pos.z)
	ok("Par le Col du Sud", q.distance_to(Vector2(404, 1004)) < 12.0, str(q))
	ok("Elle y voit le col creusé, reçu du serveur", Donnees.dessinee != null and Donnees.dessinee.passages.size() == 1)
	ok("Deux annonces de voyage, pas une de plus", voyages.size() == 2, str(voyages.map(func(v): return v[0])))
	var avant := Reseau.etat.pos
	Reseau.entree_dir = Vector2(0, -1)
	await attendre(func(): return false, 3.0)
	Reseau.entree_dir = Vector2.ZERO
	await attendre(func(): return false, 0.6)
	ok("Et elle y marche, d'accord avec le serveur", Reseau.etat.pos.distance_to(avant) > 4.0, "%.1f m" % Reseau.etat.pos.distance_to(avant))
	_fin()


func _fin() -> void:
	print("RESEAU_CARTES %d/%d" % [bons, tous])
	get_tree().quit(0 if bons == tous and tous > 5 else 1)
