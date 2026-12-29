extends BaseTest
## Lots 5 et 6 du 29/12 — la carte « val » (1 km), sa ville (deux portes, rues, halles, pont), les grottes et les métaux.
## Doc : docs/carte-val.md, docs/mines.md. Lancer : godot --headless res://tests/test_carte.tscn

const PAS := 0.5
var _atteints := {}


func _ready() -> void:
	carte = "val"
	preparer()
	nom_test = "CARTE"
	var t0 := Time.get_ticks_msec()
	for f in [_donnees, _ville, _portes, _rempart, _pont, _grottes, _metaux, _boites, _demenagement, _vie]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func C() -> Dictionary:
	return Donnees.capitale


func v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## Marche vers un point, pas à pas ; rend vrai s'il est atteint.
func aller(j: Dictionary, but: Vector2, n_max := 900) -> bool:
	for i in n_max:
		var ici := Vector2(j.pos.x, j.pos.z)
		if ici.distance_to(but) < 0.35:
			return true
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), (but - ici).normalized(), false)
		sim._appliquer_entrees(j)
	return false


func suivre(j: Dictionary, points: Array) -> bool:
	for p in points:
		if not aller(j, p):
			return false
	return true


func _donnees() -> void:
	titre("Données de la carte")
	ok("Carte « val » : un kilomètre de côté", Donnees.carte == "val" and is_equal_approx(m.taille * m.espacement, 1024.0), "%s, %.0f m" % [Donnees.carte, m.taille * m.espacement])
	var err := ""
	for pid in Donnees.construction.plans:
		if str(pid).begins_with("rue_"):
			var e := Batiments.erreurs_plan(Donnees.construction.plans[pid])
			if not e.is_empty():
				err = "%s : %s" % [pid, e[0]]
	ok("Les plans des maisons de rue sont valables", err == "", err)
	ok("Une vraie ville : plus de 70 bâtiments", C().batiments.size() >= 70, str(C().batiments.size()))
	var gene := 0
	for r in m.ressources:
		if (r.size() < 7 or int(r[6]) >= 0) and Capitale.dedans(Vector2(float(r[2]), float(r[3]))):
			gene += 1
	ok("Ni arbre ni rocher dans la ville", gene == 0, str(gene))
	var manque := []
	for r in m.ressources:
		if not Donnees.types_ressources.has(r[1]):
			manque.append(r[1])
	ok("Toutes les ressources de la carte existent", manque.is_empty(), str(manque.slice(0, 3)))
	var chevauche := 0
	var B: Array = C().batiments
	for a in B.size():
		for b in range(a + 1, B.size()):
			if v2([B[a].x, B[a].z]).distance_to(v2([B[b].x, B[b].z])) < 16.0 and not Geometry2D.intersect_polygons(_emprise(B[a]), _emprise(B[b])).filter(func(p): return absf(Cadastre.aire(p)) > 0.3).is_empty():
				chevauche += 1
	ok("Aucune maison n'en chevauche une autre", chevauche == 0, str(chevauche))


func _emprise(b: Dictionary) -> PackedVector2Array:
	var P: Dictionary = Donnees.construction.plans[b.plan]
	var s := {"x": b.x, "z": b.z, "r": b.r, "a": b.get("a", 0.0), "w": P.w, "d": P.d}
	var c: float = float(Batiments.R().case) * 0.5
	var res := PackedVector2Array()
	for q in [[0, 0], [2, 0], [2, 2], [0, 2]]:
		res.append(Batiments.vers_monde(s, q[0] * P.w * c, q[1] * P.d * c))
	return res


## Remplit tout ce qu'on peut atteindre à pied, au sol, depuis un point (les portes fermées s'ouvrent : clé « * »).
func _inonder(depuis: Vector2, lo: Vector2, hi: Vector2) -> Dictionary:
	var bat: Batiments = sim.batiments
	bat.passant = "*"
	var file := [Vector2i(roundi(depuis.x / PAS), roundi(depuis.y / PAS))]
	var vus := {file[0]: true}
	var k := 0
	while k < file.size():
		var c: Vector2i = file[k]
		k += 1
		var a := Vector2(c) * PAS
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			var b := Vector2(n) * PAS
			if vus.has(n) or b.x < lo.x or b.y < lo.y or b.x > hi.x or b.y > hi.y:
				continue
			if bat.bloque(Vector3(a.x, 0, a.y), b, 0):
				continue
			vus[n] = true
			file.append(n)
	return vus


func _atteint(p: Vector2, r := 1.0) -> bool:
	for dx in range(-ceili(r / PAS), ceili(r / PAS) + 1):
		for dz in range(-ceili(r / PAS), ceili(r / PAS) + 1):
			var q := Vector2i(roundi(p.x / PAS) + dx, roundi(p.y / PAS) + dz)
			if _atteints.has(q) and (Vector2(q) * PAS).distance_to(p) <= r:
				return true
	return false


func _ville() -> void:
	titre("La ville")
	var ce := Capitale.centre()
	_atteints = _inonder(m.point("feu_village") + Vector2(1.5, 1.5), ce - Vector2(75, 75), ce + Vector2(75, 75))
	var fermees := []
	var sans_porte := []
	for s in sim.structures.values():
		if not Capitale.est_ville(s) or not s.has("modules"):
			continue
		var n := 0
		for md in s.modules:
			if int(md.n) == 0 and Batiments.passage(md.t) > 0.0:
				n += 1
				var pm := Batiments.position_module(s, md)
				if not _atteint(pm, 1.2):
					fermees.append("%s (%.0f, %.0f)" % [s.get("nom", s.plan), pm.x, pm.y])
		if n == 0:
			sans_porte.append(s.get("nom", s.plan))
	ok("On atteint la porte de chaque maison à pied depuis la place", fermees.is_empty(), "%d fermées %s" % [fermees.size(), str(fermees.slice(0, 5))])
	print("  sans porte : ", sans_porte)
	for nom in ["veilleur", "marchande", "intendant", "feu_village", "apparition"]:
		ok("On peut approcher : " + nom, _atteint(m.point(nom), 1.8), str(m.point(nom)))
	for id in Donnees.maitres.maitres:
		if Donnees.maitres.maitres[id].has("pos"):
			ok("On peut approcher : " + id, _atteint(v2(Donnees.maitres.maitres[id].pos), 1.8))
	for l in [["le barbier", Donnees.apparence.barbier], ["le greffier", Donnees.parcelles.registre], ["l'architecte", Donnees.construction.architecte]]:
		ok("On peut approcher : " + l[0], _atteint(v2([l[1].x, l[1].z]), 1.8), "%.1f, %.1f" % [float(l[1].x), float(l[1].z)])
	for p in C().postes:
		ok("On peut approcher : " + p.type, _atteint(v2([p.x, p.z]), 1.9))
	for q in C().portes:
		ok("On sort par la " + q.nom, _atteint(v2(q.exterieur) + (v2(q.exterieur) - ce).normalized() * 4.0, 1.0))
	var sur_rue := 0
	for b in C().batiments:
		if b.plan == "rue_halle":
			continue                                       # la halle du marché est sur la place
		for q in _emprise(b):
			var dv := INF
			for v in C().voies:
				for k in v.points.size() - 1:
					dv = minf(dv, Geometry2D.get_closest_point_to_segment(q, v2(v.points[k]), v2(v.points[k + 1])).distance_to(q) - float(v.largeur) * 0.5)
			if dv < -0.2:
				sur_rue += 1
	ok("Aucun coin de maison sur une rue", sur_rue == 0, str(sur_rue))
	var colles := 0
	var fenetres := 0
	for b in C().batiments:
		colles += 1 if not b.mit.is_empty() else 0
		var s: Dictionary = sim.structures[int(C().id_premier_batiment) + C().batiments.find(b)]
		for md in s.modules:
			if int(md.get("c", -1)) in b.mit.map(func(x): return int(x)) and str(md.t).ends_with("_fenetre") and int(md.i) == (int(s.w) - 1 if int(md.c) == 1 else 0):
				fenetres += 1
	ok("La moitié des maisons au moins sont mitoyennes", colles * 2 >= C().batiments.size(), "%d sur %d" % [colles, C().batiments.size()])
	ok("Aucune fenêtre dans un mur mitoyen", fenetres == 0, str(fenetres))
	# les panneaux « à vendre » : devant la façade de leur maison, jamais dans un mur
	var dans_mur := []
	for p in sim.prevot.cad.parcelles.values():
		if not p.has("bat") or p.statut != "a_vendre":
			continue
		var f := Cadastre.facade(int(p.bat))
		var devant: Vector2 = Vector2.INF if f.is_empty() else f.ou + f.n * (FormesBatiments.epaisseur(f.t) * 0.5 + 0.12)
		var libre: bool = not f.is_empty()
		for sg in [-0.62, 0.0, 0.62]:
			var q: Vector2 = devant + Vector2(-f.n.y, f.n.x) * sg if libre else devant
			for s in sim.structures.values():
				if libre and s.has("modules") and Batiments.distance(s, q.x, q.y) < (0.05 if sg == 0.0 else 0.0):
					libre = false
		if not libre:
			dans_mur.append(p.id)
	ok("Tous les panneaux de vente sont devant leur façade", dans_mur.is_empty(), str(dans_mur))
	var parc: Array = sim.prevot.cad.parcelles.values()
	ok("Des parcelles en ville et des faubourgs", parc.size() >= 100, str(parc.size()))
	var hors := 0
	for b in C().batiments:
		var p := v2([b.x, b.z])
		if str(b.plan) in ["rue_halle", "rue_halle_ateliers", "rue_chapelle", "rue_prevote", "rue_garde", "rue_taverne"]:
			continue
		if sim.prevot.cad.en(p).is_empty():
			hors += 1
	ok("Chaque maison est sur une parcelle du cadastre", hors == 0, str(hors))


func _portes() -> void:
	titre("Les deux portes")
	var j := joueur(10, "Marcheur", m.point("feu_village") + Vector2(2, 2))
	for q in C().portes:
		placer(j, m.point("feu_village") + Vector2(2, 2))
		var dehors := v2(q.exterieur) + (v2(q.exterieur) - Capitale.centre()).normalized() * 6.0
		sim.batiments.passant = "*"
		var ch: Array = sim.batiments.chemin(Vector2(j.pos.x, j.pos.z), dehors)
		ok("Un chemin mène dehors par la " + q.nom, not ch.is_empty() and suivre(j, ch), "%d étapes, arrivé en %s" % [ch.size(), str(j.pos.snapped(Vector3.ONE * 0.1))])
	# un PNJ dehors, à l'ouest, rentre par la porte de l'ouest
	var et := Capitale.etape_porte(Vector2(330, 520), Capitale.centre())
	ok("Venant de l'ouest, on vise la porte de l'ouest", et.x < 400.0, str(et))
	et = Capitale.etape_porte(Vector2(530, 520), Capitale.centre())
	ok("Venant de l'est, on vise la porte de l'est", et.x > 460.0, str(et))


func _rempart() -> void:
	titre("Les remparts")
	var j := joueur(11, "Grimpeur", m.point("feu_village"))
	var n := 0
	var detail := ""
	for k in C().rampes.size():
		var r: Dictionary = C().rampes[k]
		var ax := v2(r.axe)
		var bas := v2(r.centre) - ax * (float(r.long) * 0.5 + 0.8)
		var haut := v2(r.centre) + ax * (float(r.long) * 0.5 + 0.7)
		placer(j, bas)
		j.etage = 0
		var libre := _atteints.is_empty() or _atteint(bas, 1.0)
		aller(j, haut)
		var pal := Capitale.palier(k)
		var c := Vector2.ZERO
		for q in Capitale.sommets().size():
			var a := Capitale.sommets()[q]
			var b := Capitale.sommets()[(q + 1) % Capitale.sommets().size()]
			var pr := Geometry2D.get_closest_point_to_segment(haut, a, b)
			if c == Vector2.ZERO or pr.distance_to(haut) < c.distance_to(haut):
				c = pr
		var monte := aller(j, c, 200)
		if monte and int(j.etage) == int(C().etage_ronde if C().has("etage_ronde") else 2) and absf(j.pos.y - float(C().sommet)) < 0.2 and libre:
			n += 1
		else:
			detail += " %d: étage %s, y %.1f, libre %s, palier %d" % [k, str(j.etage), j.pos.y, str(libre), pal.size()]
		var mur := 99.0
		for q in Capitale.sommets().size():
			mur = minf(mur, Geometry2D.get_closest_point_to_segment(v2(r.centre), Capitale.sommets()[q], Capitale.sommets()[(q + 1) % 12]).distance_to(v2(r.centre)))
		if mur > 3.2:
			detail += " %d loin du mur (%.1f m)" % [k, mur]
	ok("Les quatre escaliers longent le mur et mènent au chemin de ronde", n == C().rampes.size() and detail == "", "%d / %d%s" % [n, C().rampes.size(), detail])


func _pont() -> void:
	titre("Le pont")
	var P: Dictionary = C().ponts[0]
	var j := joueur(12, "Passant", Vector2(float(P.x) - float(P.long) * 0.5 - 3.0, float(P.z)))
	var y := []
	var passe := true
	for k in 12:
		passe = passe and aller(j, Vector2(float(P.x) - float(P.long) * 0.5 - 3.0 + (float(P.long) + 6.0) * k / 11.0, float(P.z)))
		y.append(snappedf(j.pos.y, 0.1))
	ok("On traverse la rivière à pied sec", passe and y.min() > m.niveau_eau, "%s, eau à %.1f" % [str(y), m.niveau_eau])


func _grottes() -> void:
	titre("Les grottes")
	ok("Quatre grottes", Grottes.toutes().size() == 4)
	var j := joueur(13, "Mineur", Vector2(400, 520))
	for g in Grottes.toutes():
		var u := Grottes.dir(g)
		placer(j, Grottes.bouche(g) - u * 5.0)
		j.etage = 0
		var fond := Grottes.bouche(g) + u * (float(g.rampe) + 2.0)
		var entre := aller(j, fond, 400)
		ok("On entre à pied : " + g.nom, entre and int(j.etage) == -1 and absf(j.pos.y - float(g.y0)) < 0.2, "étage %s, y %.1f, sol %.1f" % [str(j.etage), j.pos.y, float(g.y0)])
		# tous les filons de la grotte s'atteignent depuis l'entrée
		var bat: Batiments = sim.batiments
		var file := [Vector2i(roundi(fond.x / PAS), roundi(fond.y / PAS))]
		var vus := {file[0]: true}
		var k := 0
		while k < file.size():
			var c: Vector2i = file[k]
			k += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not vus.has(c + d) and not bat.bloque(Vector3(c.x * PAS, 0, c.y * PAS), Vector2(c + d) * PAS, -1):
					vus[c + d] = true
					file.append(c + d)
		var loin := []
		var nb := 0
		for r in m.ressources:
			if r.size() > 6 and int(r[6]) < 0 and v2([r[2], r[3]]).distance_to(Grottes.bouche(g)) < 100.0:
				nb += 1
				var p := v2([r[2], r[3]])
				if not vus.keys().any(func(q): return (Vector2(q) * PAS).distance_to(p) < float(R.actions.portee_recolte) - 0.2):
					loin.append(r[1])
		ok("Tous ses filons s'atteignent (%d)" % nb, nb > 5 and loin.is_empty(), "%s ; %d m²" % [str(loin), int(vus.size() * PAS * PAS)])
		var sort := aller(j, Grottes.bouche(g) - u * 5.0, 400)
		ok("On en ressort", sort and int(j.etage) == 0)
	# s'éclairer sous terre
	var gl: Dictionary = Grottes.toutes()[0]
	var ul := Grottes.dir(gl)
	var fl := Grottes.bouche(gl) + ul * (float(gl.rampe) + 6.0)
	j.pos = Vector3(fl.x, float(gl.y0), fl.y)
	j.etage = -1
	sim._decouvertes()
	ok("La grotte visitée s'inscrit sur sa carte", gl.nom in j.get("grottes", []), str(j.get("grottes", [])))
	j.inventaire = {}
	for rec in ["feu_de_camp", "torche_pied", "cabane"]:
		for o in Donnees.recettes[rec].ingredients:
			sim.donner_a(j.inventaire, o, int(Donnees.recettes[rec].ingredients[o]))
	j.talents.append("assemblage_de_charpente")
	sim.temps += 5.0
	sim._construire(j, "feu_de_camp", fl.x + ul.x * 1.6, fl.y + ul.y * 1.6, 0.0)
	var feux: Array = sim.structures.values().filter(func(s): return s.type == "feu_de_camp" and int(s.get("etage", 0)) == -1)
	ok("On allume un feu dans la grotte", feux.size() == 1 and absf(float(feux[0].y) - float(gl.y0)) < 0.01, str(res.refus(13)))
	res.vider()
	sim._construire(j, "cabane", fl.x + ul.x * 1.6, fl.y + ul.y * 1.6, 0.0)
	ok("Mais on n'y bâtit pas", res.refus(13).size() == 1, str(res.refus(13)))
	# depuis la montagne au-dessus, on ne mine pas à travers la roche
	var g0: Dictionary = Grottes.toutes()[0]
	var f0: Array = m.ressources.filter(func(r): return r.size() > 6 and int(r[6]) < 0 and v2([r[2], r[3]]).distance_to(Grottes.bouche(g0)) < 100.0)[0]
	placer(j, v2([f0[2], f0[3]]) + Vector2(1.0, 0))
	j.etage = 0
	res.vider()
	sim._recolter(j, int(f0[0]))
	ok("On ne mine pas à travers la roche, depuis la montagne", res.refus(13).size() == 1, str(res.refus(13)))


func _metaux() -> void:
	titre("Les métaux")
	var j := joueur(14, "Forgeron", Vector2(400, 520))
	var filon := func(t: String) -> Array: return m.ressources.filter(func(r): return r[1] == t)[0]
	var aupres := func(r: Array) -> void:
		var g := Grottes.toutes().filter(func(q): return Grottes.bouche(q).distance_to(v2([r[2], r[3]])) < 100.0)[0] as Dictionary
		j.pos = Vector3(float(r[2]) + 0.9, float(g.y0), float(r[3]))
		j.etage = -1
	var miner := func(t: String) -> bool:
		var r: Array = filon.call(t)
		aupres.call(r)
		res.vider()
		for k in 40:
			j.jauges.energie = 100.0
			sim.temps += 3.0
			if not sim._recolter(j, int(r[0])):
				return sim.ressources[int(r[0])].repousse_a >= 0.0
			if sim.ressources[int(r[0])].repousse_a >= 0.0:
				return true
		return false
	ok("Sans pioche, un filon ne cède pas", not miner.call("filon_cuivre"), str(res.refus(14)))
	sim.donner_a(j.inventaire, "Item_Out_Pioche", 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Out_Pioche").back().u))
	ok("La pioche de pierre entame le cuivre", miner.call("filon_cuivre") and int(j.inventaire.get("Item_Min_Cuivre", 0)) >= 3, str(j.inventaire.get("Item_Min_Cuivre", 0)))
	ok("… l'étain", miner.call("filon_etain") and int(j.inventaire.get("Item_Min_Etain", 0)) >= 3)
	ok("… le charbon de terre", miner.call("filon_charbon") and int(j.inventaire.get("Item_Min_Charbon", 0)) >= 3)
	ok("Pas le fer", not miner.call("filon_fer"), str(res.refus(14)))
	# de la meule à la forge, dans la halle des ateliers
	for o in [["Item_Min_Cuivre", 9], ["Item_Min_Etain", 3], ["Item_Res_Bois", 40], ["Item_Res_Cuir", 4]]:
		sim.retirer_de(j.inventaire, o[0], int(j.inventaire.get(o[0], 0)))
		sim.donner_a(j.inventaire, o[0], o[1])
	var poste := func(t: String) -> void:
		var p: Dictionary = C().postes.filter(func(q): return q.type == t)[0]
		j.pos = m.position_3d(float(p.x) + 0.8, float(p.z))
		j.etage = 0
	var faire := func(id: String) -> bool:
		sim.temps += 5.0
		res.vider()
		sim._fabriquer(j, id)
		if not res.refus(14).is_empty():
			print("    refus ", id, " : ", res.refus(14))
		return res.refus(14).is_empty()
	poste.call("charbonniere")
	ok("Du bois au charbon", faire.call("charbon") and faire.call("charbon"), str(j.inventaire.get("Item_Res_Charbon", 0)))
	poste.call("bas_fourneau")
	ok("Cuivre et étain fondus", faire.call("lingot_cuivre") and faire.call("lingot_cuivre") and faire.call("lingot_cuivre") and faire.call("lingot_etain"))
	ok("Bronze", faire.call("lingot_bronze") and int(j.inventaire.get("Item_Lin_Bronze", 0)) == 4)
	poste.call("forge")
	ok("Une pioche de bronze", faire.call("pioche_bronze"))
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Out_PiocheBronze").back().u))
	sim.retirer_de(j.inventaire, "Item_Res_Bois", int(j.inventaire.get("Item_Res_Bois", 0)))     # une pleine charge de bois et de minerai ne se porte pas
	ok("Elle entame le fer", miner.call("filon_fer") and int(j.inventaire.get("Item_Min_Fer", 0)) >= 3, str(res.refus(14)))
	ok("… l'argent", miner.call("filon_argent"))
	ok("… et l'or", miner.call("filon_or"))
	poste.call("bas_fourneau")
	sim.donner_a(j.inventaire, "Item_Min_Fer", 9)
	sim.donner_a(j.inventaire, "Item_Res_Charbon", 9)
	res.vider()
	sim._fabriquer(j, "lingot_fer")
	ok("Fondre le fer demande le talent", res.refus(14).size() == 1, str(res.refus(14)))
	j.talents.append("forge")
	ok("Avec le talent, un lingot de fer", faire.call("lingot_fer") and faire.call("lingot_fer") and faire.call("lingot_fer"))
	poste.call("forge")
	ok("Une épée de fer", faire.call("epee_fer"))
	var cr := {}
	for rid in Donnees.metaux.recettes:
		var rec: Dictionary = Donnees.metaux.recettes[rid]
		for o in rec.ingredients:
			if not Donnees.objets.has(o):
				cr[o] = rid
		for o in rec.get("produit", {}):
			if not Donnees.objets.has(o):
				cr[o] = rid
	ok("Tous les objets des recettes existent", cr.is_empty(), str(cr))


func _boites() -> void:
	titre("Boîtes aux lettres de la ville")
	var boites: Array = sim.structures.values().filter(func(s): return Boites.fixe(s))
	ok("Une boîte au mur par maison", boites.size() >= 65, str(boites.size()))
	var mal := 0
	for s in boites:
		var b: Dictionary = sim.structures[int(s.bat_rue)]
		if Batiments.distance(b, float(s.x), float(s.z)) > 0.4 or Batiments.distance(b, float(s.x), float(s.z)) <= 0.0:
			mal += 1
	ok("Toutes au mur, côté rue", mal == 0, str(mal))
	var j := joueur(20, "Proprio", m.point("feu_village"))
	var k := joueur(21, "Locataire", m.point("feu_village") + Vector2(1, 0))
	var p: Dictionary = sim.prevot.cad.parcelles.values().filter(func(q): return q.statut == "a_vendre" and q.has("bat") and int(Donnees.construction.plans[C().batiments[int(q.bat)].plan].get("etages", 1)) > 1)[0]
	var bat: Dictionary = sim.prevot.batiment_ville(p)
	var a_lui: Dictionary = boites.filter(func(s): return int(s.bat_rue) == int(bat.id))[0]
	ok("Logement libre : pas de nom", a_lui.proprio == "" and a_lui.par == "")
	sim.prevot._attribuer(p, j.cle, j.pseudo, "vendue")
	ok("Maison achetée : la boîte porte son nom", a_lui.proprio == j.cle and a_lui.par == "Proprio", str(a_lui.par))
	bat.a_louer = {"1": 20}
	k.bourse = 500
	placer(k, Vector2(float(bat.x), float(bat.z)))
	sim.prevot.logis.louer(k, int(bat.id), 1)
	var sienne: Dictionary = sim.courrier.boite_de(k.cle)
	ok("Le locataire de l'étage a la sienne", not sienne.is_empty() and sienne.par == "Locataire" and int(sienne.bat_rue) == int(bat.id), str(sienne.get("par", "")))
	sim.courrier.officielle(k.cle, k.pseudo, "Le prévôt", "Bonjour")
	avancer(8.0)
	ok("Le relais y dépose le courrier", sienne.courrier.size() == 1, str(sienne.courrier.size()))
	var chemin := "user://test_carte_monde.json"
	for f in ["user://test_carte_monde.json", "user://test_carte_monde.vallee.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	sim.chemin_sauvegarde = chemin
	sim.sauvegarder()
	nouvelle_sim(chemin)
	sienne = sim.courrier.boite_de("locataire")
	ok("Après un redémarrage : même nom, même courrier", not sienne.is_empty() and sienne.par == "Locataire" and sienne.courrier.size() == 1, str(sienne))
	bat = sim.structures[int(sienne.bat_rue)]
	sim.prevot.logis._partir(bat, 1)
	ok("Il part : sa boîte disparaît, son courrier l'attend en poste restante", sim.courrier.boite_de("locataire").is_empty() and sim.courrier.poste_restante.get("locataire", []).size() >= 1,
		str(sim.courrier.poste_restante.keys()))


func _demenagement() -> void:
	titre("Une sauvegarde de l'ancienne carte")
	var chemin := "user://test_carte_monde.json"
	var hache := {"u": 41, "o": "Item_Out_Hache", "q": "bonne", "d": 10.0, "m": 84.0}
	var ancien := {"version": 3, "temps": 5000.0, "prochain_uid": 60, "ressources": {"3": [0, 900.0]},
		"joueurs": {"ancien": {"x": 210.0, "z": 240.0, "etage": 2, "pseudo": "Ancien", "bourse": 30, "inventaire": {"Item_Res_Bois": 4}, "equipement": {}, "talents": ["minage"], "niveaux": {}}},
		"structures": [{"id": 7, "type": "coffre", "x": 200.0, "z": 200.0, "proprio": "ancien", "contenu": {"Item_Res_Pierre": 12, "Item_Out_Hache": 1, "_ex": [hache]},
			"ex": {"u": 42, "o": "Item_Meu_Coffre", "q": "correcte", "d": 0, "m": 0}}],
		"cadastre": {"parcelles": {"V03": {"id": "V03", "proprio": "ancien", "nom": "Ancien", "statut": "vendue", "prix": 400, "bat": 2, "bornes": [[0, 0], [5, 0], [5, 5]]}}, "caisse": 77, "prevot": ["ancien", "Ancien"]},
		"courrier": {"en_route": [], "poste_restante": {}}, "elevage": [], "village": {"bourse_marchande": 90}}
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	f.store_string(JSON.stringify(ancien))
	f.close()
	nouvelle_sim(chemin)
	var g: Dictionary = sim._sauvegardes.get("ancien", {})
	ok("Le personnage est gardé, avec son sac et ses talents", int(g.get("inventaire", {}).get("Item_Res_Bois", 0)) == 4 and "minage" in g.get("talents", []))
	ok("Il arrive sur la place de la nouvelle ville", Vector2(float(g.x), float(g.z)).distance_to(m.point("apparition")) < 3.0 and int(g.etage) == 0)
	ok("Sa parcelle est remboursée", int(g.bourse) == 430, str(g.bourse))
	ok("Son coffre et ce qu'il contenait l'attendent en consigne", int(sim.prevot.consignes.ancien.get("Item_Res_Pierre", 0)) == 12 and Inventaire.exemplaires(sim.prevot.consignes.ancien).size() == 2, str(sim.prevot.consignes.get("ancien", {})))
	ok("La terre V03 de la nouvelle ville est libre", sim.prevot.cad.parcelles.V03.proprio == "")
	ok("La caisse de la ville et le prévôt restent", sim.prevot.caisse == 77 and sim.prevot.prevot_nom == "Ancien")
	ok("L'ancien monde est mis de côté", FileAccess.file_exists("user://test_carte_monde.vallee.json"))
	ok("Aucun ancien bâtiment", not sim.structures.values().any(func(s): return s.type == "coffre"))
	sim.sauvegarder()
	nouvelle_sim(chemin)
	ok("Au démarrage suivant, on ne déménage plus", int(sim._sauvegardes.ancien.bourse) == 430)
	nouvelle_sim()


func _vie() -> void:
	titre("Une journée au val")
	var j := joueur(15, "Témoin", m.point("feu_village") + Vector2(2, 0))
	var t0 := Time.get_ticks_usec()
	avancer(60.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 1200.0
	ok("Le serveur suit (moins de 8 ms par pas)", ms < 8.0, "%.2f ms ; %d êtres, %d structures" % [ms, sim.joueurs.size(), sim.structures.size()])
	var coinces := []
	for p in sim.joueurs.values():
		if p.has("garde") or p.has("bete") or p.has("bandit"):
			if m.profondeur_eau(p.pos.x, p.pos.z) > 1.2 and not p.has("barque"):
				coinces.append(p.pseudo)
	ok("Ni bête ni garde au fond de l'eau", coinces.is_empty(), str(coinces.slice(0, 5)))
	var betes: int = sim.joueurs.values().filter(func(x): return x.has("bete") and Capitale.dedans(Vector2(x.pos.x, x.pos.z)) and not x.bete.espece in ["rat", "chat", "chien", "poule", "pigeon"]).size()
	ok("Pas de bête sauvage en ville", betes == 0, str(betes))
	var loin := sim.joueurs.values().filter(func(x): return x.has("bete") and x.get("dort_loin", false))
	ok("Les bêtes loin de tous dorment, les proches non", loin.size() > 60 and not loin.any(func(x): return x.pos.distance_to(j.pos) < 125.0), "%d endormies" % loin.size())
	ok("Le joueur est toujours en vie", j.jauges.vie > 0.0)
