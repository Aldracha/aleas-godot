extends Node
## Plusieurs cartes : une carte dessinée dans le mode créatif devient jouable (sol, eau, murs, étages, ponts, mines, arbres), et l'on
## passe de l'une à l'autre au bout d'un chemin, avec son sac, sa monture et sa charrette. Chaque carte vit de son côté.
## Lancer : godot --headless res://tests/test_voyage.tscn
const DOSSIER := "user://essai_cartes"
const SAUVE := "user://essai_voyage.json"
var MINE := []
var bons := 0
var total := 0


func ok(nom: String, cond: bool, detail := "") -> void:
	total += 1
	bons += 1 if cond else 0
	print("  %s    %s%s" % ["OK" if cond else "ÉCHEC", nom, "" if detail == "" else "  (%s)" % detail])


func _ecrire(nom: String, c: Creation) -> void:
	c.jeu.jouable = true
	var f := FileAccess.open(DOSSIER.path_join(nom + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(c.en_json(), "", false))
	f.close()


func _nettoyer() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOSSIER))
	for f in DirAccess.get_files_at(DOSSIER):
		DirAccess.remove_absolute(DOSSIER.path_join(f))
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("essai_voyage"):
			DirAccess.remove_absolute("user://" + f)


## Deux cartes : des retouches du val avec un passage à l'est, et les Hautes-Terres, avec un peu de tout.
func _dessiner() -> void:
	var v := Creation.new()
	v.nom = "Retouches du val"
	v.terrain = {"calque": "val"}
	v.ajouter({"g": "passage", "nom": "Col de l'Est", "vers": "hautes-terres", "arr": "", "x": 700.0, "z": 505.0, "a": 270.0, "larg": 6.0})
	v.ajouter({"g": "passage", "nom": "Nulle part", "vers": "carte-perdue", "arr": "", "x": 700.0, "z": 600.0, "a": 270.0, "larg": 6.0})
	_ecrire("retouches", v)
	var c := Creation.carte_neuve("Les Hautes-Terres", "plaine", 7)
	c.terrain.biome = "froid"
	c.terrain.bois = 2
	c.ajouter({"g": "passage", "nom": "Vers le val", "vers": "val", "arr": "Col de l'Est", "x": 300.0, "z": 300.0, "a": 90.0, "larg": 6.0})
	c.ajouter({"g": "eau", "genre": "riviere", "points": [[400, 200], [400, 420]], "larg": 6.0, "prof": 1.5, "courbe": false})
	c.ajouter({"g": "mur", "style": "maison_pierre", "points": [[340, 300], [348, 300], [348, 306], [340, 306]], "ferme": true, "niveaux": 2, "graine": 4, "toit": "terrasse", "pans": {"0:1:0": "porte"}})
	c.ajouter({"g": "mur", "style": "mur_pierre", "points": [[340, 330], [360, 330]], "ouv": [{"s": 0, "u": 0.5, "t": "passage"}]})
	c.ajouter({"g": "objet", "c": "nature:Pine_2", "x": 330.0, "z": 290.0, "a": 0.0, "y": 12.0})
	c.ajouter({"g": "batiment", "plan": "ville_maison_colombage", "nom": "Auberge", "x": 330.0, "z": 340.0, "a": 30.0, "habit": "ville"})
	# une mine à deux niveaux : la descente, une salle, un colimaçon qui repasse dessous, et un passage tout au fond
	var sol := CarteNeuve.monde(c.terrain)
	var en := {"g": "entree", "x": 260.0, "z": 420.0, "a": 270.0, "larg": 3.0, "long": 9.0, "nom": "Mine Basse", "roche": "fer"}
	en.y = sol.hauteur(260, 420) - 3.0
	c.ajouter(en)
	MINE.clear()
	var u := Mines.dir(en)
	var n := Vector2(-u.y, u.x)
	for p in [[0.0, 0.0, 0.0], [12.0, 0.0, -1.0], [22.0, 6.0, -3.5], [22.0, 16.0, -6.0], [10.0, 16.0, -8.5], [6.0, 6.0, -10.0], [6.0, -8.0, -10.0]]:
		var q: Vector2 = Mines.pied(en) + u * p[0] + n * p[1]
		MINE.append(Vector3(q.x, float(en.y) + p[2], q.y))
	c.ajouter({"g": "galerie", "genre": "galerie", "points": MINE.map(func(q): return [q.x, q.z]), "ys": MINE.map(func(q): return q.y), "larg": 3.0, "haut": 2.8, "brut": 0.1, "courbe": false})
	c.ajouter({"g": "route", "genre": "pave", "points": MINE.map(func(q): return [q.x, q.z]), "ys": MINE.map(func(q): return q.y), "larg": 2.0, "courbe": false})
	var fin: Vector3 = MINE.back()
	var d := Vector2(fin.x - MINE[5].x, fin.z - MINE[5].z).normalized()
	c.ajouter({"g": "passage", "nom": "Le fond", "vers": "val", "arr": "", "x": fin.x - d.x * 2.0, "z": fin.z - d.y * 2.0, "a": rad_to_deg(atan2(-d.x, -d.y)), "larg": 3.0, "mine": true, "y": fin.y})
	c.ajouter({"g": "objet", "c": "forme:filon_argent", "x": MINE[6].x + 1.2, "y": MINE[6].y, "z": MINE[6].z + 4.0, "a": 0.0, "mine": true})
	_ecrire("hautes-terres", c)


func _ready() -> void:
	_nettoyer()
	_dessiner()
	Cartes.dossier_force = DOSSIER
	Cartes.oublier()
	print("Les cartes en jeu")
	ok("Les deux projets mis en jeu sont trouvés", Cartes.cles() == ["val", "hautes-terres"] and Cartes.lire().val.calque, str(Cartes.cles()))
	var h0 := hash(Donnees.monde.hauteurs)
	Reseau.demarrer_local("Testeuse", "voyageuse", 0, SAUVE)
	var E := Reseau.etat
	ok("La partie commence sur le val retouché", E.id != 0 and Reseau.simulation.carte == "val" and Donnees.dessinee != null and Donnees.dessinee.calque and not Donnees.capitale.is_empty())
	ok("Le sol du val n'a pas changé là où l'on n'a rien sculpté", hash(E.monde.hauteurs) == h0)
	var val := Reseau.simulation
	var j: Dictionary = val.joueurs[1]
	j.bourse = 777
	val.donner_a(j.inventaire, "Item_Res_Bois", 5)
	_passage_perdu(val, j)
	await _partir(val, j)
	_sur_place()
	await _monture()
	_deux_joueurs()
	await _au_fond()
	_garder()
	Reseau.quitter()
	ok("En quittant, le jeu retrouve le val d'origine", Donnees.carte_active == "val" and Donnees.dessinee == null and hash(Donnees.monde.hauteurs) == h0 and not Donnees.capitale.is_empty())
	_nettoyer()
	print("VOYAGE %d/%d" % [bons, total])
	get_tree().quit(0 if bons == total else 1)


func _tick(s: Simulation, n := 1) -> void:
	Donnees.activer(s.carte)
	for k in n:
		s.tick()
	Donnees.activer(Donnees.carte_au_repos)


func _poser(s: Simulation, j: Dictionary, x: float, z: float) -> void:
	Donnees.activer(s.carte)
	j.pos = s.monde.position_3d(x, z)
	j.etage = 0
	j.credit = 6.0
	j.entrees.clear()
	Donnees.activer(Donnees.carte_au_repos)


## Fait marcher quelqu'un vers un point, comme le ferait son clavier.
func _marcher(s: Simulation, j: Dictionary, but: Vector2, pas := 200) -> void:
	Donnees.activer(s.carte)
	for k in pas:
		if not s.joueurs.has(j.id):
			break
		var d := but - Vector2(j.pos.x, j.pos.z)
		if d.length() < 0.15:
			break
		s._recevoir_entree(j, int(j.dernier_seq) + 1, d.normalized(), false)
		s.tick()
		Donnees.activer(s.carte)
	Donnees.activer(Donnees.carte_au_repos)


func _passage_perdu(s: Simulation, j: Dictionary) -> void:
	_poser(s, j, 698.0, 600.0)
	_marcher(s, j, Vector2(704, 600), 40)
	ok("Un passage vers une carte qui n'existe pas ne mène nulle part", s.joueurs.has(1) and j.pos.x < 700.5, "x %.1f" % j.pos.x)


func _partir(s: Simulation, j: Dictionary) -> void:
	print("Le voyage")
	_poser(s, j, 696.0, 505.0)
	_marcher(s, j, Vector2(705, 505), 80)
	await get_tree().process_frame
	var ici := Reseau.simulation
	ok("Passer la ligne mène sur l'autre carte", ici.carte == "hautes-terres" and ici.joueurs.has(1) and not s.joueurs.has(1), ici.carte)
	var k: Dictionary = ici.joueurs.get(1, {})
	ok("Avec sa bourse et son sac", int(k.get("bourse", 0)) == 777 and int(k.get("inventaire", {}).get("Item_Res_Bois", 0)) == 5)
	ok("On arrive devant le passage qui ramène au val", absf(k.pos.x - 304.0) < 1.0 and absf(k.pos.z - 300.0) < 2.5, str(k.pos))
	ok("Le joueur reçoit la nouvelle carte", Reseau.etat.carte.cle == "hautes-terres" and Reseau.etat.monde == ici.monde and Donnees.carte_active == "hautes-terres", str(Reseau.etat.carte))
	ok("Elle n'a ni ville, ni marchande, ni villageois du val", Donnees.capitale.is_empty() and not ici.joueurs.values().any(func(x): return x.has("vill") or x.has("garde")) and ici.structures.values().all(func(x): return x.get("dessine", false)))
	ok("Le val continue de vivre", s.joueurs.size() > 20 and s.structures.size() > 90, "%d habitants et bêtes" % s.joueurs.size())
	var t0 := s.temps
	_tick(s, 20)
	ok("Une seule horloge pour toutes", is_equal_approx(ici.temps, s.temps) and s.temps > t0)


func _sur_place() -> void:
	print("Sur la carte dessinée")
	var s := Reseau.simulation
	var j: Dictionary = s.joueurs[1]
	var m := s.monde
	ok("La rivière est là, et l'on peut y boire", m.profondeur_eau(400, 300) > 0.8 and m.eau_proche(396, 300, 2.5), "%.1f m" % m.profondeur_eau(400, 300))
	ok("Des arbres, des rochers, et le pin qu'on a planté", s.ressources.size() > 300 and s.ressources.get(CarteCreation.RES + 5, {}).get("type", "") == "pin", "%d ressources" % s.ressources.size())
	ok("Des bêtes sauvages du grand froid", s.joueurs.values().any(func(x): return x.has("bete")) and s.joueurs.values().filter(func(x): return x.has("bete")).all(func(x): return x.bete.espece in ["cerf", "biche", "lievre", "renard", "loup", "ours", "brumeloup"]))
	Donnees.activer(s.carte)
	var air := s.meteo.temperature_air(j.pos)
	ok("Il y fait bien plus froid, et l'on y voit la neige", s.climat_public().aspect == "hiver" and air < 8.0, "%.0f °C" % air)
	ok("On peut y bâtir sans parcelle", not s.prevot.cad.obligatoire)
	# murs
	_poser(s, j, 350.0, 328.0)
	_marcher(s, j, Vector2(350, 333), 80)
	ok("Un mur laisse passer par son ouverture", j.pos.z > 332.0, "z %.1f" % j.pos.z)
	_poser(s, j, 344.0, 328.0)
	_marcher(s, j, Vector2(344, 333), 60)
	ok("Et arrête ailleurs", j.pos.z < 330.0, "z %.1f" % j.pos.z)
	# la maison : côté 0 de (340,300) à (348,300), porte au deuxième panneau (x 342 à 344)
	_poser(s, j, 343.0, 297.5)
	_marcher(s, j, Vector2(343, 303), 80)
	var base := FormesMaison.base(Donnees.dessinee.creation.elements[3], m)
	ok("On entre dans une maison tracée par sa porte, sur son plancher", j.pos.z > 302.0 and absf(j.pos.y - base) < 0.1, "z %.1f, y %.2f / %.2f" % [j.pos.z, j.pos.y, base])
	_marcher(s, j, Vector2(343, 309), 60)
	ok("Ses autres murs arrêtent", j.pos.z < 306.0, "z %.1f" % j.pos.z)
	ok("Elle a un étage et une terrasse", absf(s.batiments.hauteur(344, 303, 1) - base - 3.02) < 0.05 and absf(s.batiments.hauteur(344, 303, 2) - base - 6.02) < 0.05)
	ok("Un bâtiment de la ville y est posé, avec ses portes", s.structures.get(CarteCreation.BAT + 6, {}).get("nom", "") == "Auberge")


func _monture() -> void:
	print("Avec son cheval et ses affaires")
	var s := Reseau.simulation
	var j: Dictionary = s.joueurs[1]
	Donnees.activer(s.carte)
	_poser(s, j, 306.0, 300.0)
	Donnees.activer(s.carte)
	var b: Dictionary = s.elevage.creer("cheval", j.cle, Vector2(306, 301), {"nom": "Bayard", "sexe": "m"})
	b.ferme.suit = 1
	s.elevage.monter(j, int(b.id))
	Donnees.activer(Donnees.carte_au_repos)
	ok("En selle", int(j.get("monte", 0)) == int(b.id))
	_marcher(s, j, Vector2(295, 300), 80)
	await get_tree().process_frame
	var v := Reseau.simulation
	var k: Dictionary = v.joueurs.get(1, {})
	ok("Retour au val, au passage d'où l'on était parti", v.carte == "val" and absf(k.pos.x - 696.0) < 1.5 and absf(k.pos.z - 505.0) < 2.5, str(k.get("pos")))
	var c: Dictionary = v.joueurs.get(int(k.get("monte", 0)), {})
	ok("Toujours en selle, sur le même cheval", c.get("ferme", {}).get("nom", "") == "Bayard" and not s.joueurs.values().any(func(x): return x.has("ferme")))
	ok("Le val a toujours ses gens et sa ville", not Donnees.capitale.is_empty() and v.joueurs.values().any(func(x): return x.has("garde")))


func _deux_joueurs() -> void:
	print("Chacun sa carte")
	var v := Reseau.principale
	var h: Simulation = Reseau.mondes["hautes-terres"]
	# un deuxième joueur sur l'autre carte, sans passer par le réseau
	h.ajouter_joueur(1500, "Ailleurs", "robot_1", true)
	ok("On ne se voit pas d'une carte à l'autre", not Reseau.etat.autres.has(1500) and h.joueurs.has(1500) and not v.joueurs.has(1500))
	ok("Mais un nom reste unique", v._tous_les_gens().any(func(x): return x.id == 1500))
	var n := v.prochain_uid
	h.prochain_uid += 1
	ok("Les objets gardent un numéro unique partout", v.prochain_uid == n + 1)
	h.retirer_joueur(1500)


func _au_fond() -> void:
	print("Au fond de la mine")
	var v := Reseau.principale
	Donnees.activer("val")
	v.elevage.descendre(v.joueurs[1])
	_poser(v, v.joueurs[1], 696.0, 505.0)
	_marcher(v, v.joueurs[1], Vector2(705, 505), 80)
	await get_tree().process_frame
	var h := Reseau.simulation
	var j: Dictionary = h.joueurs[1]
	var M := Donnees.dessinee if h.carte == "hautes-terres" else null
	ok("Un filon se range au niveau où il est", M != null and int(h.ressources.values().filter(func(r): return str(r.type).contains("argent")).map(func(r): return r.get("etage", 0)).min()) == -2, str(h.ressources.values().filter(func(r): return str(r.type).contains("argent"))))
	var en: Dictionary = M.creation.elements.values().filter(func(e): return e.g == "entree")[0]
	var devant := Mines.bouche(en) - Mines.dir(en) * 3.0
	_poser(h, j, devant.x, devant.y)
	var vus := {}
	var bas := INF
	for q: Vector3 in MINE.slice(0, 6):
		_marcher(h, j, Vector2(q.x, q.z), 300)
		vus[int(j.etage)] = true
		bas = minf(bas, j.pos.y)
	ok("On descend à pied par la bouche jusqu'au second niveau", vus.has(-1) and vus.has(-2) and absf(j.pos.y - MINE[5].y) < 0.4, "étages %s, y %.1f / %.1f" % [vus.keys(), j.pos.y, MINE[5].y])
	_marcher(h, j, Vector2(MINE[6].x, MINE[6].z), 200)
	await get_tree().process_frame
	ok("Un passage posé au fond de la mine mène sur l'autre carte", Reseau.simulation.carte == "val" and Reseau.simulation.joueurs.has(1) and int(Reseau.simulation.joueurs[1].etage) == 0, "%s %s" % [Reseau.simulation.carte, j.pos])


func _garder() -> void:
	print("Garder et reprendre")
	var v := Reseau.principale
	var j: Dictionary = v.joueurs[1]
	Donnees.activer("val")
	v.elevage.descendre(j)
	ok("Un MJ voit la liste des cartes", v.admin._faire(j, "carte", []).contains("Les Hautes-Terres"), v.admin._faire(j, "carte", []))
	v.admin._faire(j, "carte", ["hautes"])
	_tick(v, 2)
	ok("Et s'y rend d'une commande", Reseau.simulation.carte == "hautes-terres" and Reseau.simulation.joueurs.has(1))
	var h := Reseau.simulation
	ok("De nouveau aux Hautes-Terres", h.carte == "hautes-terres")
	Donnees.activer(h.carte)
	var s := {"id": h.prochaine_structure, "type": "coffre", "x": 320.0, "z": 320.0, "angle": 0.0, "par": "Testeuse", "proprio": "testeuse", "contenu": {"Item_Res_Pierre": 3}}
	h.structures[int(s.id)] = s
	Donnees.activer(Donnees.carte_au_repos)
	Reseau.quitter()
	ok("Une sauvegarde par carte", FileAccess.file_exists(SAUVE) and FileAccess.file_exists("user://essai_voyage-hautes-terres.json"))
	Reseau.demarrer_local("Testeuse", "voyageuse", 0, SAUVE)
	var k := Reseau.simulation
	ok("On reprend sur la carte où l'on s'était arrêté", k.carte == "hautes-terres" and k.joueurs.has(1) and absf(k.joueurs[1].pos.x - 304.0) < 2.0 and int(k.joueurs[1].bourse) == 777, "%s %s" % [k.carte, k.joueurs.get(1, {}).get("pos")])
	ok("Le coffre qu'on y avait posé est là, avec ce qu'il contient", k.structures.values().any(func(x): return x.type == "coffre" and int(x.contenu.get("Item_Res_Pierre", 0)) == 3))
	Reseau.quitter()
	DirAccess.remove_absolute(DOSSIER.path_join("hautes-terres.json"))
	Cartes.oublier()
	Reseau.demarrer_local("Testeuse", "voyageuse", 0, SAUVE)
	ok("Si la carte a disparu, on se réveille au val", Reseau.simulation.carte == "val" and Reseau.etat.id != 0 and int(Reseau.simulation.joueurs[1].bourse) == 777)
