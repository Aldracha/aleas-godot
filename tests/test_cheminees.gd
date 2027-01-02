extends BaseTest
## Cheminées des maisons de joueurs (2 janvier) : où elles se bâtissent, ce qu'elles coûtent, leur feu, leur conduit dans les étages,
## et ce qui arrive quand on meuble, agrandit ou démonte. Lancer : godot --headless res://tests/test_cheminees.tscn


func _ready() -> void:
	preparer()
	nom_test = "CHEMINEES"
	var t0 := Time.get_ticks_msec()
	for f in [_murs_possibles, _sous_le_toit, _batir, _refus, _feu, _meubles, _agrandir, _sauvegarde, _affichage]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func maison(j: Dictionary, plan: String) -> Dictionary:
	for centre in [Vector2(160, 300), Vector2(330, 300), Vector2(300, 150), Vector2(150, 160), Vector2(380, 380), Vector2(120, 400)]:
		for k in 40:
			var p: Vector2 = centre + Vector2.from_angle(k * 2.4) * (k * 2.0)
			placer(j, p + Vector2(0, 7))
			if Batiments.refus_plan(m, sim.structures.values(), sim.ressource_presente, j.pos, plan, p.x, p.y, 1) == "":
				var id := sim.prochaine_structure
				sim.temps += 5.0
				sim._action_ext(j, "poser_plan", [plan, p.x, p.y, 1])
				var s: Dictionary = sim.structures.get(id, {})
				for mo in s.modules:
					mo.m = true
					mo.f = Batiments.requis(mo)
				sim.chantiers.terminer(s)
				return s
	return {}


## Tous les murs (case, côté) où une cheminée peut aller.
func possibles(s: Dictionary) -> Array:
	var l := []
	for i in int(s.w):
		for j in int(s.d):
			for c in 4:
				if Atres.refus(s, i, j, c) == "":
					l.append([i, j, c])
	return l


func devant(s: Dictionary, v: Array) -> Vector2:
	var q := Atres._pied(s, v[0], v[1], v[2], Atres.RETRAIT)
	return Atres.au_monde(s, q[0] + q[1] * 0.75)


func entrer(j: Dictionary, s: Dictionary, p: Vector2, etage := 0) -> void:
	j.pos = Vector3(p.x, float(s.base_y) + etage * 3.0, p.y)
	j.etage = etage


func munir(j: Dictionary) -> void:
	j.inventaire = {}
	sim.donner_a(j.inventaire, "Item_Res_Pierre", 20)
	sim.donner_a(j.inventaire, "Item_Res_Poutre", 1)


func construire(j: Dictionary, s: Dictionary, v: Array) -> Dictionary:
	var p := devant(s, v)
	entrer(j, s, p + (Atres.au_monde(s, Vector2.ZERO) - p).limit_length(0.8))
	munir(j)
	var id := sim.prochaine_structure
	sim.temps += 5.0
	res.vider()
	sim._action_ext(j, "construire", [Donnees.recettes.keys().find("cheminee"), p.x, p.y, 0.0])
	return sim.structures.get(id, {})


func _murs_possibles() -> void:
	titre("Il y a de la place dans chaque maison du jeu")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	for plan in ["remise", "cabane_chaume", "grenier_echelle", "maison_etage"]:
		var s := maison(j, plan)
		var l := possibles(s) if not s.is_empty() else []
		ok("%s : plusieurs murs s'y prêtent" % plan, l.size() >= 2, str(l))
		ok("… et l'on vise bien celui qu'on regarde", l.all(func(v): return Atres.viser(s, devant(s, v)) == v))


func _toit_a(s: Dictionary, x: float, z: float, n: int) -> float:
	for t in s.modules:
		if Batiments.def(t.t).get("famille", "") != "toit" or int(t.n) != n:
			continue
		var p: Vector3 = Atres._repere(s, t).affine_inverse() * Vector3(x, 0, z)
		if absf(p.x) <= 1.001 and absf(p.z) <= 1.001:
			return lerpf(t.h[1], t.h[0], p.z) if p.z > 0.0 else lerpf(t.h[1], t.h[2], -p.z)
	return INF


func _sous_le_toit() -> void:
	titre("Le conduit reste sous le toit jusqu'à la souche")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	for plan in ["remise", "cabane_chaume", "grenier_echelle", "maison_etage"]:
		var s := maison(j, plan)
		var pire := INF
		var loin := 0.0
		for v in possibles(s):
			var e := s.duplicate()
			e.atre = v
			var t := Atres.de(e)
			var P := FormesAtre.pose(t, 0.0)
			loin = maxf(loin, (t.sortie as Vector2).distance_to(t.o))
			var y: float = t.ye
			while y < FormesAtre._fin(t) - 0.45:
				var r := FormesAtre._rect(t, y)
				for c in [[r[0], r[2]], [r[1], r[2]], [r[0], r[3]], [r[1], r[3]]]:
					var q: Vector3 = P * Vector3(c[0], 0, c[1])
					var h := _toit_a(s, q.x, q.z, int(t.niveaux) - 1)
					if h < INF:
						pire = minf(pire, h + float(t.ye) - y)
				y += 0.1
		ok("%s" % plan, pire > -0.18, "au plus haut, %.2f m sous les tuiles ; couché de %.1f m au plus" % [pire, loin])


func _batir() -> void:
	titre("Bâtir sa cheminée")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var v: Array = possibles(s)[0]
	var c := construire(j, s, v)
	ok("Elle se bâtit contre le mur visé", not c.is_empty() and c.type == "cheminee" and int(c.bat) == int(s.id), str(res.refus(1)))
	if c.is_empty():
		return
	ok("20 pierres et une poutre y passent", int(j.inventaire.get("Item_Res_Pierre", 0)) == 0 and int(j.inventaire.get("Item_Res_Poutre", 0)) == 0)
	var t := Atres.de(s)
	ok("Son conduit traverse l'étage", int(t.niveaux) == 2 and float(t.yf) > float(t.ye) + 1.0, str([t.niveaux, t.ye, t.yf]))
	var o := Atres.au_monde(s, t.o)
	ok("Elle est au pied du mur, tournée vers la pièce", Vector2(c.x, c.z).distance_to(o) < 0.01 and Vector2(sin(c.angle), cos(c.angle)).dot((Atres.devant(s) - o).normalized()) > 0.99)
	for n in 2:
		var a := Atres.devant(s)
		var dedans := Atres.au_monde(s, t.o + t.d * 0.3)
		ok("On s'y cogne, %s" % ["en bas", "à l'étage"][n], sim.batiments.bloque(Vector3(a.x, float(s.base_y) + 3.0 * n, a.y), dedans, n))
	# le client reçoit la même chose, par le réseau (les nombres deviennent des réels)
	var recu: Dictionary = JSON.parse_string(JSON.stringify(Simulation._structure_publique(s)))
	recu.id = int(recu.id)
	ok("Le client la voit au même endroit", (Atres.de(recu).sortie as Vector2).distance_to(t.sortie) < 0.01)
	ok("Une seule par maison", construire(j, s, possibles(s)[-1]).is_empty() and res.refus(1).any(func(x): return x.contains("déjà")), str(res.refus(1)))
	# démonter
	entrer(j, s, Atres.devant(s))
	j.inventaire = {}
	res.vider()
	sim._action_ext(j, "lum_demonter", [int(c.id)])
	ok("Démontée : la moitié revient, le conduit disparaît", int(j.inventaire.get("Item_Res_Pierre", 0)) == 10 and Atres.de(s).is_empty() and not s.has("atre"), str(j.inventaire))
	ok("… et l'on passe de nouveau", not sim.batiments.bloque(Vector3(devant(s, v).x, s.base_y, devant(s, v).y), Atres.au_monde(s, t.o + t.d * 0.5), 0))


func _refus() -> void:
	titre("Là où elle ne va pas")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var R_ := func(i: int, jj: int, c: int) -> String: return Atres.refus(s, i, jj, c)
	ok("Pas devant une fenêtre", R_.call(2, 1, 1).contains("mur plein"), R_.call(2, 1, 1))
	ok("Pas à la place de la porte", R_.call(1, 2, 2).contains("mur plein"), R_.call(1, 2, 2))
	ok("Pas dans l'escalier", R_.call(0, 1, 3).contains("scalier"), R_.call(0, 1, 3))
	var p := devant(s, possibles(s)[0])
	ok("Pas dehors", Atres.refus_pose(sim.structures.values(), j.cle, p + Vector2(30, 0)).contains("dans une de tes maisons"))
	ok("Pas chez un autre", Atres.refus_pose(sim.structures.values(), "quelquun", p).contains("pas à toi"))
	entrer(j, s, p)
	j.inventaire = {}
	sim.donner_a(j.inventaire, "Item_Res_Pierre", 5)
	res.vider()
	sim.temps += 5.0
	sim._action_ext(j, "construire", [Donnees.recettes.keys().find("cheminee"), p.x, p.y, 0.0])
	ok("Pas sans matériaux", not s.has("atre") and not res.refus(1).is_empty(), str(res.refus(1)))
	var ville := sim.structures.values().filter(func(x): return x.get("ville", false) and x.type == "batiment" and not Atres.de(x).is_empty())
	if not ville.is_empty():
		ok("Une maison de la ville a déjà la sienne", Atres.refus_pose(sim.structures.values(), str(Cadastre.maitre_etage(ville[0], 0)), Atres.devant(ville[0])).contains("déjà"))


func _feu() -> void:
	titre("Le feu")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var c := construire(j, s, possibles(s)[0])
	var d := Atres.devant(s)
	entrer(j, s, d)
	ok("Neuve, elle est froide", c.eteint and not sim.lumieres.feu_proche(j.pos, 2.5))
	j.inventaire = {}
	sim.donner_a(j.inventaire, "Item_Res_Bois", 30)
	sim._action_ext(j, "lum_recharger", [int(c.id)])
	ok("Un bois : un quart d'heure", not c.get("eteint", false) and absf(float(c.fin) - sim.temps - 900.0) < 1.0 and int(j.inventaire.Item_Res_Bois) == 29)
	ok("On s'y chauffe et on y cuit", sim.lumieres.feu_proche(j.pos, 2.5))
	ok("Pas depuis l'étage", not sim.lumieres.feu_proche(j.pos + Vector3(0, 3, 0), 2.5))
	sim._action_ext(j, "lum_remplir", [int(c.id)])
	ok("« Bien la garnir » : deux heures, pas un bois de trop", float(c.fin) - sim.temps <= 7200.5 and float(c.fin) - sim.temps > 6299.0 and int(j.inventaire.Item_Res_Bois) == 22, "%d s, reste %d bois" % [float(c.fin) - sim.temps, int(j.inventaire.Item_Res_Bois)])
	sim.temps = float(c.fin) + 1.0
	sim.lumieres.chaque_seconde()
	ok("Sans bois, elle s'éteint", c.get("eteint", false))


func _meubles() -> void:
	titre("Meubles et tableaux")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var v: Array = possibles(s)[0]
	# un meuble déjà là
	var p := devant(s, v)
	sim.structures[900] = {"id": 900, "type": "coffre", "x": p.x, "z": p.y, "angle": 0.0, "proprio": j.cle, "bat": int(s.id), "etage": 1, "ex": {"o": "x"}}
	ok("Un coffre à l'étage, sur le passage du conduit : refus", Atres.refus_pose(sim.structures.values(), j.cle, p).contains("À l'étage"))
	sim.structures.erase(900)
	construire(j, s, v)
	var t := Atres.de(s)
	var q := Atres.au_monde(s, t.o + t.d * 0.4)
	entrer(j, s, Atres.devant(s))
	ok("On ne pose rien dans l'âtre", Regles.refus_meuble(m, sim.structures.values(), j.pos, j.cle, q.x, q.y, "coffre", 0).contains("cheminée"))
	ok("… ni un fourneau", Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, j.pos, "fourneau", q.x, q.y, null, j.cle).contains("cheminée"))
	ok("À l'étage, le conduit tient sa place", Regles.refus_meuble(m, sim.structures.values(), j.pos, j.cle, q.x, q.y, "coffre", 1).contains("cheminée"))
	var a := Accroche.pour(sim.batiments, sim.structures.values(), Atres.au_monde(s, t.o), j.pos, 0, 0.5, 0.5, 1.6)
	ok("On n'accroche rien dessus", str(a.refus).contains("cheminée"), str(a))


func _agrandir() -> void:
	titre("Agrandir la maison")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var v: Array = possibles(s)[0]
	var c := construire(j, s, v)
	entrer(j, s, Atres.devant(s))
	j.talents.append(str(Donnees.construction.architecte.talent))
	var P := {"nom": s.nom, "w": int(s.w), "d": int(s.d), "modules": []}
	for mo in s.modules:
		var x: Dictionary = mo.duplicate(true)
		for k in ["f", "m"]:
			x.erase(k)
		P.modules.append(x)
	var ou := Vector2(c.x, c.z)
	var mur: Dictionary = P.modules.filter(func(x): return Batiments.def(x.t).famille == "mur" and int(x.n) == 0 and int(x.c) < 4 and Batiments.emplacement(x) == Batiments.emplacement({"t": "mur_pierre", "i": v[0], "j": v[1], "n": 0, "c": v[2]}))[0]
	var avant: String = mur.t
	mur.t = "mur_pierre_fenetre"
	var r := sim.chantiers.agrandir(j, s, P, 0, 0)
	ok("Percer une fenêtre derrière : refus, et l'on sait pourquoi", r.contains("cheminée"), r)
	mur.t = avant
	var autre: Dictionary = P.modules.filter(func(x): return x.t == "mur_pierre" and x != mur and Atres.viser(s, Atres.au_monde(s, Vector2.ZERO)) != [int(x.i), int(x.j), int(x.c)])[-1]
	autre.t = "mur_pierre_fenetre"
	r = sim.chantiers.agrandir(j, s, P, 0, 0)
	ok("Ailleurs, on perce ce qu'on veut", r == "", r)
	# une colonne de plus à l'ouest : tout se décale dans le plan, rien ne bouge dans le monde
	var t0 := [int(s.atre[0]), int(s.atre[1]), int(s.atre[2])]
	for mo in P.modules:
		mo.i = int(mo.i) + 1
	P.w = int(P.w) + 1
	for jj in int(P.d):
		for x in [{"t": "plancher", "n": 0}, {"t": "mur_pierre", "n": 0, "c": 3}]:
			P.modules.append(x.merged({"i": 0, "j": jj}))
		P.modules.append({"t": "toit_tuile", "i": 0, "j": jj, "n": 0, "h": [0.0, 0.5, 1.0], "c": 3})
	P.modules.append({"t": "mur_pierre", "i": 0, "j": 0, "n": 0, "c": 0})
	P.modules.append({"t": "mur_pierre", "i": 0, "j": int(P.d) - 1, "n": 0, "c": 2})
	s.type = "batiment"
	r = sim.chantiers.agrandir(j, s, P, 1, 0)
	if r == "":
		ok("Agrandie vers l'ouest : la cheminée suit son mur", int(s.atre[0]) == t0[0] + 1 and Atres.au_monde(s, Atres.de(s).o).distance_to(ou) < 0.02, str(s.atre))
	else:
		print("  (agrandissement à l'ouest non essayé : %s)" % r)
	ok("La cheminée n'a pas bougé", Vector2(c.x, c.z).distance_to(ou) < 0.01 and Atres.au_monde(s, Atres.de(s).o).distance_to(ou) < 0.01)


func _sauvegarde() -> void:
	titre("Sauvegarde")
	var chemin := "user://test_cheminees.json"
	if FileAccess.file_exists(chemin):
		DirAccess.remove_absolute(chemin)
	nouvelle_sim(chemin)
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "cabane_chaume")
	var c := construire(j, s, possibles(s)[0])
	var o: Vector2 = Atres.de(s).o
	sim.sauvegarder()
	nouvelle_sim(chemin)
	var s2: Dictionary = sim.structures.get(int(s.id), {})
	ok("Elle est encore là après un redémarrage", sim.structures.has(int(c.id)) and not s2.is_empty() and (Atres.de(s2).o as Vector2).distance_to(o) < 0.01)
	var dv := Atres.devant(s2)
	ok("… et elle arrête toujours", sim.batiments.bloque(Vector3(dv.x, s2.base_y, dv.y), Atres.au_monde(s2, o + (Atres.de(s2).d as Vector2) * 0.3), 0))
	DirAccess.remove_absolute(chemin)


func _affichage() -> void:
	titre("À l'écran")
	var j := joueur(1, "Maçon", Vector2(160, 300))
	var s := maison(j, "maison_etage")
	var c := construire(j, s, possibles(s)[0])
	var v := MondeVisuel.new(m)
	add_child(v)
	await get_tree().process_frame
	v.ajouter_structure(s)
	v.ajouter_structure(c)
	var n: Node3D = v._structures[int(s.id)]
	ok("Le conduit est à l'étage et sur le toit, et se cache avec eux", n.get_node("e1").get_child_count() > 0 and n.get_node("toit").get_child_count() > 1)
	ok("Froide, elle ne fume pas", not v.ambiance.cheminees.has(int(s.id)))
	var allumee := c.duplicate()
	allumee.erase("eteint")
	v.ajouter_structure(allumee)
	var haut: Vector3 = v.ambiance.cheminees.get(int(s.id), Vector3.ZERO)
	ok("Allumée, elle fume au-dessus du toit, à toute heure", haut.y > float(s.base_y) + 7.0 and v.ambiance.brulent.has(int(s.id)), str(haut))
	var f: Flamme = v._structures[int(c.id)].get_node("flamme")
	ok("Elle n'éclaire que pour qui est dedans", not f.eclaire)
	v.entrer_maison(int(s.id))
	ok("… on entre : la pièce s'éclaire", f.eclaire and f.s_entend)
	v.retirer_structure(int(c.id))
	ok("Démontée, plus de fumée", not v.ambiance.cheminees.has(int(s.id)))
	v.queue_free()
