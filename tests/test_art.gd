extends BaseTest
## Lot 7 du 29/12 — tableaux, tapis, bas-reliefs : formats et couleurs selon le niveau, pots de couleurs, signature,
## accroche au mur, chevalet, sauvegarde. Doc : docs/art.md. Lancer : godot --headless res://tests/test_art.tscn

var j := {}
var bat := {}


func _ready() -> void:
	preparer()
	nom_test = "ART"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _formes, _peindre, _accrocher, _tapis_et_relief, _chevalet, _sauver]:
		nouvelle_sim()
		_decor()
		await f.call()
	bilan(t0)


## Une maison de 3 x 2 cases (murs de bois, porte au sud, fenêtre à l'est), au joueur.
func _decor() -> void:
	j = joueur(1, "Arthy", Vector2(300, 300))
	var ou := point_plat_sec(Vector2(300, 300))
	var mods := []
	for i in 3:
		for k in 2:
			mods.append({"t": "sol_terre", "i": i, "j": k, "n": 0})
		mods.append({"t": "mur_bois", "i": i, "j": 0, "n": 0, "c": 0})
		mods.append({"t": "mur_bois_porte" if i == 1 else "mur_bois", "i": i, "j": 1, "n": 0, "c": 2})
	for k in 2:
		mods.append({"t": "mur_bois", "i": 0, "j": k, "n": 0, "c": 3})
		mods.append({"t": "mur_bois_fenetre" if k == 0 else "mur_bois", "i": 2, "j": k, "n": 0, "c": 1})
	for md in mods:
		md.f = 999.0
		md.m = true
	bat = {"id": sim.prochaine_structure, "type": "batiment", "nom": "Maison", "plan": "", "x": ou.x, "z": ou.y, "r": 0, "angle": 0.0, "w": 3, "d": 2, "etages": 1, "modules": mods, "par": j.pseudo, "proprio": j.cle, "contenu": {}}
	bat.base_y = Batiments.base_y(m, bat)
	sim.structures[bat.id] = bat
	sim.prochaine_structure += 1
	sim.batiments.maj(bat)
	placer(j, ou)


func _au_poste(type: String) -> void:
	poser(type, Vector2(j.pos.x + 1.0, j.pos.z), j)


func _faire(id: String) -> Dictionary:
	sim.temps += 5.0
	res.vider()
	for o in Donnees.recettes[id].ingredients:
		sim.donner_a(j.inventaire, o, int(Donnees.recettes[id].ingredients[o]))
	sim._fabriquer(j, id)
	var l := Inventaire.exemplaires(j.inventaire, Donnees.recettes[id].produit.keys()[0])
	return l.back() if not l.is_empty() and res.refus(1).is_empty() else {}


func _dessin(w: int, h: int, v: int) -> PackedByteArray:
	var p := Oeuvres.vide(w, h)
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			p[y * w + x] = v
	return p


func _donnees() -> void:
	titre("Formats et palette")
	var F: Array = Donnees.art.genres.tableau.formats
	ok("De 20 × 30 à 120 × 200, comme décidé", int(F[0].w) == 20 and int(F[0].h) == 30 and int(F.back().w) == 120 and int(F.back().h) == 200)
	ok("Le plus petit s'essaie sans talent", int(F[0].niveau) == 0 and not Donnees.recettes.art_tableau_20x30.has("talent"))
	var croit := true
	for k in range(1, F.size()):
		croit = croit and int(F[k].niveau) > int(F[k - 1].niveau)
	ok("Chaque format demande plus de métier que le précédent", croit)
	ok("Dix couleurs au début, trente-deux à la fin", Oeuvres.couleurs(0).size() == 10 and Oeuvres.couleurs(100).size() == Donnees.art.palette.size(), "%d, %d" % [Oeuvres.couleurs(0).size(), Oeuvres.couleurs(100).size()])
	var manque := []
	for id in Donnees.art.recettes:
		for o in Donnees.art.recettes[id].ingredients.keys() + Donnees.art.recettes[id].produit.keys():
			if not Donnees.objets.has(o):
				manque.append(o)
	ok("Tous les objets des recettes existent", manque.is_empty(), str(manque))
	var p := _dessin(120, 200, 3)
	var t := Oeuvres.ecrire(p)
	ok("Un grand tableau voyage en peu de place", t.length() < 4000 and Oeuvres.lire(t, 120, 200) == p, "%d caractères" % t.length())
	ok("Un dessin de la mauvaise taille est refusé", Oeuvres.lire(t, 20, 30).is_empty() and Oeuvres.lire("n'importe quoi", 20, 30).is_empty())


func _formes() -> void:
	titre("Modèles")
	var o := {"g": "relief", "w": 20, "h": 30, "px": "", "titre": "", "auteur": "x", "fini": true}
	var p := _dessin(20, 30, 2)
	p[15 * 20 + 10] = 5
	o.px = Oeuvres.ecrire(p)
	var mesh := OeuvresVisuel._plaque(o)
	ok("Le bas-relief est creusé et percé", mesh.get_surface_count() == 1 and mesh.get_aabb().size.x > 0.45, str(mesh.get_aabb().size))
	# une droite à travers le trou ne rencontre rien ; à côté, elle touche la pierre
	var tri := mesh.generate_triangle_mesh()
	var c := 0.025
	var trou := Vector3((10.5 - 10.0) * c, (15.0 - 15.5) * c, 1.0)
	ok("On voit à travers", tri.intersect_ray(trou, Vector3.FORWARD).is_empty())
	ok("… et pas à côté", not tri.intersect_ray(trou + Vector3(3 * c, 0, 0), Vector3.FORWARD).is_empty())
	o.g = "tableau"
	ok("Une image par point", OeuvresVisuel.image(o).get_size() == Vector2i(20, 30))


func _peindre() -> void:
	titre("Peindre")
	ok("Pas de toile sans chevalet", _faire("art_tableau_20x30").is_empty(), str(res.refus(1)))
	_au_poste("chevalet")
	var e := _faire("art_tableau_20x30")
	ok("Une toile de 20 × 30 au chevalet", not e.is_empty() and e.has("oeuvre") and not e.fini, str(e))
	ok("Pas de grand format à un débutant", _faire("art_tableau_48x72").is_empty(), str(res.refus(1)))
	res.vider()
	sim.art.action(j, "art_ouvrir", [int(e.u)])
	ok("L'atelier s'ouvre avec le dessin", res.evenements(1, "art_editer").size() == 1)
	var px := _dessin(20, 30, 0)
	var r := sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(px)])
	ok("Sans pot de couleurs, on ne peint pas", r.contains("pot"), r)
	sim.donner_a(j.inventaire, "Item_Art_Pigments", 3)
	r = sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(px)])
	ok("Avec un pot, si", r == "" and int(j.inventaire.Item_Art_Pigments) == 2, "%s, %d pots" % [r, int(j.inventaire.get("Item_Art_Pigments", 0))])
	ok("On progresse en illustration", float(j.niveaux.get("illustration", 0.0)) > 0.0, str(j.niveaux.get("illustration", 0.0)))
	px[0] = 26
	r = sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(px)])
	ok("Une couleur qu'on ne sait pas préparer est refusée", r != "", r)
	r = sim.art.action(j, "art_finir", [int(e.u), "  "])
	ok("Il faut un titre pour signer", r != "", r)
	r = sim.art.action(j, "art_finir", [int(e.u), "La nuit au val"])
	ok("Signé", r == "" and bool(e.fini) and e.titre == "La nuit au val", Inventaire.decrire(e))
	ok("Une œuvre signée ne se retouche plus", sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(_dessin(20, 30, 2))]) != "")
	var k := joueur(2, "Curieux", Vector2(j.pos.x, j.pos.z))
	res.vider()
	sim.art.action(k, "art_voir", [str(e.oeuvre)])
	ok("Un autre joueur reçoit le dessin quand il le regarde", res.evenements(2, "oeuvre").size() == 1 and Oeuvres.lire(res.evenements(2, "oeuvre")[0].o.px, 20, 30)[2 * 20 + 2] == 0)
	var e2 := _faire("art_tableau_20x30")
	sim.art.action(j, "art_tourner", [int(e2.u)])
	ok("Une toile vierge se tourne en paysage", sim.art.de(e2).w == 30 and sim.art.de(e2).h == 20)
	sim.transferer(j.inventaire, k.inventaire, "Item_Art_Tableau", 1) if false else null
	j.inventaire[Inventaire.CLE].erase(e2)
	j.inventaire.Item_Art_Tableau = int(j.inventaire.Item_Art_Tableau) - 1
	sim.ajouter_exemplaire(k.inventaire, e2)
	sim.admin.role_pour_tous = "test"
	sim.admin.executer(j, "donner moi tableau 64x96")
	var mj: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Art_Tableau").back()
	ok("/mj donner moi tableau 64x96", mj.has("oeuvre") and mj.format == [64, 96], str(mj))
	ok("L'ouvrage d'un autre ne se peint pas", sim.art.action(k, "art_ouvrir", [int(e2.u)]) != "")


func _tableau_signe(v := 0) -> Dictionary:
	if not sim.structures.values().any(func(s): return s.type == "chevalet"):
		_au_poste("chevalet")
	var e := _faire("art_tableau_20x30")
	sim.donner_a(j.inventaire, "Item_Art_Pigments", 2)
	sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(_dessin(20, 30, v))])
	sim.art.action(j, "art_finir", [int(e.u), "Essai %d" % v])
	return e


func _accrocher() -> void:
	titre("Accrocher au mur")
	var e := _tableau_signe()
	var c := Vector2(float(bat.x), float(bat.z))
	placer(j, c + Vector2(-1.0, -0.6))
	# mur du nord (z = -2), plein sur ses trois cases
	var r := sim.art.accrocher(j, int(e.u), c + Vector2(-1.0, -1.8), 1.55)
	var s: Array = sim.structures.values().filter(func(x): return x.type == "tableau")
	ok("Le tableau est au mur du nord, face à la pièce", r == "" and s.size() == 1 and absf(float(s[0].z) - (c.y - 2.0 + 0.1 + Accroche.ECART)) < 0.02 and cos(float(s[0].angle)) > 0.99, "%s %s" % [r, str(s)])
	ok("À hauteur des yeux", absf(float(s[0].y) - float(bat.base_y) - 1.55) < 0.01)
	var pub: Dictionary = sim._structure_publique(s[0])
	ok("Les autres savent quelle œuvre demander", pub.get("oeuvre", "") == e.oeuvre and not pub.has("ex"))
	var e2 := _tableau_signe(2)
	r = sim.art.accrocher(j, int(e2.u), c + Vector2(-1.0, -1.8), 1.55)
	ok("Pas deux au même endroit", r != "", r)
	r = sim.art.accrocher(j, int(e2.u), c + Vector2(-0.3, -1.8), 1.55)
	ok("À côté, si", r == "", r)
	var e3 := _tableau_signe(4)
	placer(j, c + Vector2(1.0, 0.6))
	r = sim.art.accrocher(j, int(e3.u), c + Vector2(0.0, 1.8), 1.55)
	var s3: Array = sim.structures.values().filter(func(x): return x.type == "tableau")
	var sur_porte: bool = r == "" and absf(float(s3.back().x) - c.x) < 1.0
	ok("Jamais sur la porte", not sur_porte, "%s x %.2f" % [r, float(s3.back().x) - c.x])
	var k := joueur(2, "Voisin", c + Vector2(0.5, 0))
	placer(k, c + Vector2(0.5, -0.5))
	sim.ajouter_exemplaire(k.inventaire, _copie(e3) if r != "" else Inventaire.nouvel(9000, "Item_Art_Tableau"))
	k.inventaire[Inventaire.CLE][0].oeuvre = e.oeuvre
	r = sim.art.accrocher(k, int(k.inventaire[Inventaire.CLE][0].u), c + Vector2(1.6, -1.8), 1.55)
	ok("Pas chez les autres", r.contains("pas à toi"), r)
	# dehors, sur la façade
	placer(j, c + Vector2(-2.0, -3.2))
	var e4 := _tableau_signe(5) if false else {}
	res.vider()
	placer(j, c + Vector2(-1.0, -0.6))
	sim.temps += 400.0
	var err: String = sim._agir_structure(j, "ramasser", s[0])
	ok("On le décroche sans l'abîmer", err == "" and not Inventaire.trouver(j.inventaire, int(e.u)).get("abime", false), err)
	ok("… et le dessin suit", Inventaire.trouver(j.inventaire, int(e.u)).get("oeuvre", "") == e.oeuvre and e4.is_empty())


func _copie(e: Dictionary) -> Dictionary:
	var c := e.duplicate()
	c.u = 9001
	return c


func _tapis_et_relief() -> void:
	titre("Tapis et bas-reliefs")
	_au_poste("metier_tisser")
	var e := _faire("art_tapis_20x30")
	ok("Un tapis au métier à tisser", not e.is_empty(), str(res.refus(1)))
	sim.donner_a(j.inventaire, "Item_Art_Pigments", 2)
	ok("On le tisse", sim.art.action(j, "art_enregistrer", [int(e.u), Oeuvres.ecrire(_dessin(20, 30, 11))]) == "")
	ok("Signé", sim.art.action(j, "art_finir", [int(e.u), "Laine rouge"]) == "")
	var c := Vector2(float(bat.x), float(bat.z))
	placer(j, c)
	var r: String = sim._poser_meuble(j, int(e.u), c.x - 0.5, c.y - 0.5, 0.0)
	ok("Posé au sol", r == "", r)
	sim.donner_a(j.inventaire, "Item_Dec_Table", 1)
	r = sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, "Item_Dec_Table")[0].u), c.x - 0.5, c.y - 0.5, 0.0)
	ok("Une table se pose sur le tapis", r == "", r)
	_au_poste("billot")
	var p := _faire("art_relief_20x30")
	ok("Une plaque au billot", not p.is_empty(), str(res.refus(1)))
	ok("Un débutant ne perce pas", sim.art.action(j, "art_enregistrer", [int(p.u), Oeuvres.ecrire(_dessin(20, 30, 5))]) != "")
	ok("Il creuse un peu", sim.art.action(j, "art_enregistrer", [int(p.u), Oeuvres.ecrire(_dessin(20, 30, 2))]) == "")
	j.niveaux.sculpture = 50.0
	ok("Un sculpteur confirmé perce la plaque", sim.art.action(j, "art_enregistrer", [int(p.u), Oeuvres.ecrire(_dessin(20, 30, 5))]) == "")
	sim.art.action(j, "art_finir", [int(p.u), "La fenêtre"])
	r = sim._poser_meuble(j, int(p.u), c.x + 1.0, c.y, 0.0)
	ok("Un bas-relief ne se pose pas au sol", r != "", r)
	r = sim.art.accrocher(j, int(p.u), c + Vector2(-1.0, -1.7), 1.55)
	ok("Il s'accroche", r == "", r)


func _chevalet() -> void:
	titre("Le chevalet")
	sim.donner_a(j.inventaire, "Item_Dec_Chevalet", 1)
	var c := Vector2(float(bat.x), float(bat.z))
	placer(j, c)
	var r: String = sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, "Item_Dec_Chevalet")[0].u), c.x - 1.0, c.y, 0.0)
	ok("Un chevalet chez soi", r == "", r)
	var s: Dictionary = sim.structures.values().filter(func(x): return x.type == "chevalet")[0]
	var e := _faire("art_tableau_20x30")
	ok("Il sert de poste", not e.is_empty(), str(res.refus(1)))
	res.vider()
	sim._agir_structure(j, "examiner", s)
	var ch: Array = res.dialogue(1).get("choix", []).map(func(x): return x.type)
	ok("E : peindre, exposer, préparer une toile", "art_ouvrir" in ch and "art_exposer" in ch and "ouvrir_poste" in ch, str(ch))
	r = sim.art.action(j, "art_exposer", [int(s.id), int(e.u)])
	ok("On y expose la toile", r == "" and s.has("expose") and sim._structure_publique(s).oeuvre == e.oeuvre, r)
	ok("On ne reprend pas un chevalet chargé", sim._agir_structure(j, "ramasser", s) != "")
	r = sim.art.action(j, "art_retirer", [int(s.id)])
	ok("On reprend la toile", r == "" and not s.has("expose") and not Inventaire.trouver(j.inventaire, int(e.u)).is_empty(), r)


func _sauver() -> void:
	titre("Sauvegarde")
	var chemin := "user://test_art_monde.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	var e := _tableau_signe(6)
	var c := Vector2(float(bat.x), float(bat.z))
	placer(j, c + Vector2(-1.0, -0.6))
	sim.art.accrocher(j, int(e.u), c + Vector2(-1.0, -1.8), 1.4)
	sim.chemin_sauvegarde = chemin
	sim.sauvegarder()
	nouvelle_sim(chemin)
	var s: Array = sim.structures.values().filter(func(x): return x.type == "tableau")
	ok("Le tableau est toujours au mur, avec son dessin", s.size() == 1 and Oeuvres.lire(sim.art.de(s[0].ex).px, 20, 30)[2 * 20 + 2] == 6, str(s))
