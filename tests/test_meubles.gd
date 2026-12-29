extends BaseTest
## Lot 8 du 29/12 — mobilier et décor : recettes, pose, sièges, rangements, lits, lampes, objets muraux ; murs et toits en
## deux finesses. Doc : docs/meubles.md. Lancer : godot --headless res://tests/test_meubles.tscn

var j := {}
var bat := {}


func _ready() -> void:
	preparer()
	nom_test = "MEUBLES"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _modeles, _usages, _murs]:
		nouvelle_sim()
		_decor()
		await f.call()
	bilan(t0)


func _decor() -> void:
	j = joueur(1, "Cédric", Vector2(300, 300))
	var ou := point_plat_sec(Vector2(300, 300))
	var mods := []
	for i in 4:
		for k in 3:
			mods.append({"t": "sol_terre", "i": i, "j": k, "n": 0})
		mods.append({"t": "mur_pierre", "i": i, "j": 0, "n": 0, "c": 0})
		mods.append({"t": "mur_pierre", "i": i, "j": 2, "n": 0, "c": 2})
	for md in mods:
		md.f = 999.0
		md.m = true
	bat = {"id": sim.prochaine_structure, "type": "batiment", "nom": "Maison", "plan": "", "x": ou.x, "z": ou.y, "r": 0, "angle": 0.0, "w": 4, "d": 3, "etages": 1, "modules": mods, "par": j.pseudo, "proprio": j.cle, "contenu": {}}
	bat.base_y = Batiments.base_y(m, bat)
	sim.structures[bat.id] = bat
	sim.prochaine_structure += 1
	sim.batiments.maj(bat)
	placer(j, ou)


func _objet(type: String) -> String:
	for o in Donnees.meubles.objets:
		if Donnees.meubles.objets[o].meuble == type:
			return o
	return ""


func _installer(type: String, dx: float, dz: float, angle := 0.0) -> Dictionary:
	sim.donner_a(j.inventaire, _objet(type), 1)
	var u := int(Inventaire.exemplaires(j.inventaire, _objet(type)).back().u)
	var r: String = sim._poser_meuble(j, u, float(bat.x) + dx, float(bat.z) + dz, angle)
	if r != "":
		print("    refus ", type, " : ", r)
	return sim.structures.values().filter(func(s): return s.type == type).back() if r == "" else {}


func _donnees() -> void:
	titre("Recettes")
	ok("Plus de vingt-cinq meubles", Donnees.meubles.types.size() >= 25, str(Donnees.meubles.types.size()))
	var manque := []
	for id in Donnees.meubles.recettes:
		var r: Dictionary = Donnees.meubles.recettes[id]
		for o in r.ingredients.keys() + r.produit.keys():
			if not Donnees.objets.has(o):
				manque.append(o)
		if not Donnees.atelier.postes.has(r.poste) or not Donnees.talents.has(r.xp):
			manque.append(id)
	ok("Objets, postes et talents existent", manque.is_empty(), str(manque))


func _modeles() -> void:
	titre("Modèles")
	var mal := []
	for t in Donnees.meubles.types:
		var b := Formes.mesh(t).get_aabb()
		if b.size.length() < 0.15 or b.size.x > 3.0 or b.size.y > 2.3:
			mal.append("%s %s" % [t, str(b.size)])
		var mur: bool = Donnees.objets[_objet(t)].get("mur", false)
		if mur and b.position.z < -0.02:
			mal.append(t + " entre dans le mur")
		if not mur and (b.position.y < -0.05 or b.position.y > 0.06):
			mal.append("%s ne touche pas le sol (%.2f)" % [t, b.position.y])
	ok("Tous ont un modèle, à la bonne taille, posé au sol ou au mur", mal.is_empty(), str(mal))
	var plein := FormesBatiments.assembler(bat, bat.modules)
	var leger := FormesBatiments.assembler(bat, bat.modules, false, true)
	ok("De loin, un mur de pierre pèse dix fois moins", plein.surface_get_array_len(0) > leger.surface_get_array_len(0) * 6, "%d et %d sommets" % [plein.surface_get_array_len(0), leger.surface_get_array_len(0)])
	ok("… et garde la même forme", plein.get_aabb().size.distance_to(leger.get_aabb().size) < 0.3)


func _usages() -> void:
	titre("Usages")
	var ch := _installer("chaise", -2.0, 0.0, PI / 2.0)
	ok("On s'assied sur une chaise, tourné comme elle", sim._agir_structure(j, "s_asseoir_meuble", ch) == "" and j.assis and absf(angle_difference(j.angle, PI / 2.0)) < 0.01)
	var banc := _installer("banc", 0.0, -1.4)
	var k := joueur(2, "Arthy", Vector2(float(bat.x), float(bat.z)))
	placer(k, Vector2(float(bat.x) + 0.3, float(bat.z) - 0.8))
	placer(j, Vector2(float(bat.x) + 0.3, float(bat.z) - 0.8))
	sim._agir_structure(j, "s_asseoir_meuble", banc)
	sim._agir_structure(k, "s_asseoir_meuble", banc)
	ok("Deux sur un banc, côte à côte", j.pos.distance_to(k.pos) > 0.6 and j.assis and k.assis, "%.2f m" % j.pos.distance_to(k.pos))
	placer(j, Vector2(float(bat.x) + 2.0, float(bat.z) + 0.4))
	var arm := _installer("armoire", 2.6, 1.0)
	ok("Une armoire a un contenu", arm.has("contenu") and sim.charge.contenance(arm) == 140.0, str(sim.charge.contenance(arm)))
	sim.donner_a(j.inventaire, "Item_Res_Bois", 5)
	res.vider()
	sim._action_ext(j, "ouvrir_reserve", [int(arm.id)])
	ok("On l'ouvre", res.evenements(1, "reserve").size() == 1, str(res.refus(1)))
	sim._action_ext(j, "deposer", [int(arm.id), Donnees.objets.keys().find("Item_Res_Bois"), 3])
	ok("On y range", int(arm.contenu.get("Item_Res_Bois", 0)) == 3)
	placer(k, Vector2(float(bat.x) + 2.0, float(bat.z) + 0.4))
	res.vider()
	sim._action_ext(k, "ouvrir_reserve", [int(arm.id)])
	ok("Pas les autres", res.refus(2).size() == 1, str(res.refus(2)))
	ok("Pleine, elle ne se reprend pas", sim._agir_structure(j, "ramasser", arm) != "")
	var lit := _installer("grand_lit", -2.4, 1.2)
	ok("On se couche dans un grand lit", not lit.is_empty() and sim._agir_structure(j, "se_coucher", lit) == "")
	placer(j, Vector2(float(bat.x), float(bat.z)))
	var cha := _installer("chandelier", 0.6, 1.2)
	ok("Un chandelier est une lumière", Lumieres.est_lumiere(cha) and int(cha.nuits) == 4)
	res.vider()
	sim._agir_structure(j, "examiner", cha)
	ok("On le recharge ou on le reprend", res.dialogue(1).choix.map(func(c): return c.type) == ["lum_recharger", "ramasser"], str(res.dialogue(1).get("choix", [])))
	sim.temps += 400.0
	sim._agir_structure(j, "ramasser", cha)
	ok("Repris", Inventaire.exemplaires(j.inventaire, _objet("chandelier")).size() == 1)


func _murs() -> void:
	titre("Au mur")
	var c := Vector2(float(bat.x), float(bat.z))
	placer(j, c + Vector2(0, -1.4))
	sim.donner_a(j.inventaire, _objet("etagere_murale"), 1)
	var r: String = sim.art.accrocher(j, int(Inventaire.exemplaires(j.inventaire, _objet("etagere_murale"))[0].u), c + Vector2(0, -2.8), 1.5)
	var e: Array = sim.structures.values().filter(func(s): return s.type == "etagere_murale")
	ok("Une étagère murale, où l'on range", r == "" and e.size() == 1 and e[0].has("contenu") and sim.charge.contenance(e[0]) == 15.0, r)
	sim.donner_a(j.inventaire, _objet("lanterne_murale"), 1)
	r = sim.art.accrocher(j, int(Inventaire.exemplaires(j.inventaire, _objet("lanterne_murale"))[0].u), c + Vector2(2.0, -2.8), 1.9)
	var l: Array = sim.structures.values().filter(func(s): return s.type == "lanterne_murale")
	ok("Une lanterne murale, qui éclaire", r == "" and int(l[0].nuits) == 4, r)
	r = sim._poser_meuble(j, 999, c.x, c.y, 0.0)
	sim.donner_a(j.inventaire, _objet("miroir"), 1)
	r = sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, _objet("miroir"))[0].u), c.x, c.y, 0.0)
	ok("Un miroir ne se pose pas au sol", r != "", r)
	# dehors, sur sa parcelle
	var parc: Dictionary = sim.prevot.cad.parcelles.values().filter(func(p): return p.zone != "ville" and p.statut == "a_vendre")[0]
	sim.prevot._attribuer(parc, j.cle, j.pseudo, "vendue")
	var q := Cadastre.dedans(parc)
	placer(j, q)
	sim.donner_a(j.inventaire, _objet("jardiniere"), 1)
	r = sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, _objet("jardiniere"))[0].u), q.x + 0.5, q.y, 0.0)
	ok("Une jardinière se pose dehors, sur sa parcelle", r == "", r)
	sim.donner_a(j.inventaire, _objet("armoire"), 1)
	r = sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, _objet("armoire"))[0].u), q.x - 0.7, q.y, 0.0)
	ok("Pas une armoire", r != "", r)
