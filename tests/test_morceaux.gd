extends Node
## Tous les morceaux du kit dans l'outil de construction (mode créatif) : formes de mur, étages qui avancent, balcons, angles,
## aimant des pièces, lucarnes et cheminées sur un toit.
##   godot --headless res://tests/test_morceaux.tscn
var total := 0
var bons := 0
var plat := FormesCreation.Plat.new()
var _corps: StaticBody3D
const R := [[0, 0], [8, 0], [8, 6], [0, 6]]


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func maison(p: Array, plus := {}) -> Dictionary:
	var e := {"g": "mur", "style": "maison_colombage", "points": p, "ferme": true, "niveaux": 2, "graine": 5, "sol": "plancher", "toit": "toit_tuile"}
	e.merge(plus, true)
	return e


func _toucher(m: Mesh) -> void:
	if _corps:
		_corps.queue_free()
	var s := ConcavePolygonShape3D.new()
	s.set_faces(m.get_faces())
	s.backface_collision = true
	_corps = StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = s
	_corps.add_child(c)
	add_child(_corps)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _rayon(a: Vector3, b: Vector3) -> Dictionary:
	return _corps.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


## Sous l'avancée, rien n'est ouvert : de chaque point du dessous, on touche l'arrondi ou le plancher.
func ferme(e: Dictionary) -> String:
	var r := FormesMaison.assembler(e, plat)
	await _toucher(r.groupes.e1)
	var bas := FormesMaison.contour(e, 0)
	var haut := FormesMaison.contour(e, 1)
	var b := Rect2(haut[0], Vector2.ZERO)
	for q in haut:
		b = b.expand(q)
	var y := FormesMaison.base(e, plat)
	var trous := 0
	var vus := 0
	for i in 40:
		for j in 40:
			var q := b.position + b.size * Vector2((i + 0.5) / 40.0, (j + 0.37) / 40.0)
			if not Geometry2D.is_point_in_polygon(q, haut) or Geometry2D.is_point_in_polygon(q, bas):
				continue
			vus += 1
			var h := _rayon(Vector3(q.x, y + 0.2, q.y), Vector3(q.x, y + 5.0, q.y))
			if h.is_empty() or h.position.y > y + 3.15:
				trous += 1
	return "" if trous == 0 and vus > 10 else "%d trous sur %d points" % [trous, vus]


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_formes()
	await _avancees()
	_pieces()
	await _outil()
	print("MORCEAUX %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)


func _formes() -> void:
	print("== Les formes de mur du kit")
	var K: Dictionary = Creation.D().formes_mur
	var murs := []
	Kits._lire()
	for k in Kits._tete:
		if str(k).begins_with("Wall_") and k != "Wall_BottomCover":
			murs.append(k)
	var pris := {}
	for k in K:
		pris[K[k].e] = true
		if K[k].has("m"):
			pris[K[k].m] = true
	ok("Chaque mur du kit a sa carte", murs.all(func(k): return pris.has(k)), str(murs.filter(func(k): return not pris.has(k))))
	ok("Chaque pièce du kit est au catalogue", Kits._tete.keys().all(func(k): return Creation.D().catalogue.has("kit:" + str(k))), str(Kits._tete.keys().filter(func(k): return not Creation.D().catalogue.has("kit:" + str(k)))))
	var rates := []
	var portes := 0
	for k in K:
		for m in PanneauxKit.MATIERES:
			for v in ["", "sans|"]:
				var e := {"g": "mur", "style": "maison_colombage", "points": [[0, 0], [2, 0]], "graine": 11, "pans": {"0:0:0": PanneauxKit.PREFIXE + str(k) + "|" + m + "|" + v}}
				var r := FormesMaison.assembler(e, plat)
				var b: AABB = r.groupes.e0.get_aabb()
				if b.size.x < 1.9 or b.size.y < 2.9 or b.size.x > 3.6:
					rates.append([k, m, b])
				portes += 1 if r.battants.has("e0") else 0
	ok("Chaque forme se fait dans les cinq matières", rates.is_empty(), str(rates.slice(0, 3)))
	ok("  les portes ont un battant, sauf « sans porte »", portes == 4 * 5, str(portes))
	ok("Écrire puis relire un panneau", PanneauxKit.lire(PanneauxKit.ecrire("porte_ronde", "brique", "2", "pierre")) == {"id": "porte_ronde", "F": K.porte_ronde, "mat": "brique", "a": "2", "b": "pierre"} and PanneauxKit.ecrire("uni") == "kit:uni")
	ok("Une forme inconnue redevient un mur plein", FormesMaison.type_panneau({"style": "maison_pierre", "pans": {"0:0:0": "kit:nimporte"}}, 0, 0, 0) == "mur_pierre")
	# un morceau coupé : l'écharpe se coupe, la porte n'y va pas
	var c := {"g": "mur", "style": "maison_colombage", "points": [[0, 0], [3, 0]], "graine": 11, "pans": {"0:1:0": "kit:echarpe_g"}}
	var bc: AABB = FormesMaison.assembler(c, plat).groupes.e0.get_aabb()
	ok("Une écharpe coupée à 1 m ne dépasse pas", bc.end.x < 3.2 and bc.position.x > -0.2, str(bc))
	c.pans = {"0:1:0": "kit:porte_ronde"}
	ok("Une porte dans un bout de 1 m : rien ne casse, le mur reste plein", not FormesMaison.assembler(c, plat).battants.has("e0"))
	# le trou d'une fenêtre étroite droite
	var a := Kits.Assemblage.new()
	PanneauxKit._troue(a, Transform3D(), "Wall_UnevenBrick_Straight", {}, {}, [0.33, 1.07, 2.43])
	var dedans := 0
	for t in range(0, a.i.size(), 3):
		var m := (a.v[a.i[t]] + a.v[a.i[t + 1]] + a.v[a.i[t + 2]]) / 3.0
		if absf(m.x) < 0.3 and m.y > 1.1 and m.y < 2.4:
			dedans += 1
	ok("La fenêtre étroite droite est percée dans un mur plein", dedans == 0 and a.i.size() > 30, str(dedans))


func _avancees() -> void:
	print("== Étages qui avancent")
	var e := maison(R, {"avance": {"0:1": 1.0}})
	var c := FormesMaison.contour(e, 1)
	ok("Un côté avance d'un mètre, les autres restent", c == PackedVector2Array([Vector2(0, -1), Vector2(8, -1), Vector2(8, 6), Vector2(0, 6)]), str(c))
	ok("  le rez-de-chaussée ne bouge pas", FormesMaison.contour(e, 0) == FormesMurs.points(e))
	e.avance = {"0:1": 1.0, "1:1": 0.5}
	ok("Deux côtés : l'angle suit", FormesMaison.contour(e, 1)[1].is_equal_approx(Vector2(8.5, -1)))
	var h := maison(R, {"niveaux": 3, "avance": {"0:1": 0.5, "0:2": 0.5}})
	ok("L'étage du dessus garde l'avance de celui d'en dessous", is_equal_approx(FormesMaison.contour(h, 2)[0].y, -1.0) and is_equal_approx(FormesMaison.contour(h, 1)[0].y, -0.5))
	ok("Retourné, il avance de l'autre côté", FormesMaison.contour(maison(R, {"avance": {"0:1": 1.0}, "envers": true}), 1)[0].y > 0.9)
	for x in [["un côté, arrondi", {"avance": {"0:1": 1.0}}], ["deux côtés, arrondi", {"avance": {"0:1": 1.0, "1:1": 1.0}}], ["les quatre, consoles", {"avance": {"0:1": 1.0, "1:1": 1.0, "2:1": 1.0, "3:1": 1.0}, "dessous": "consoles"}],
			["2 m et 0,5 m", {"avance": {"0:1": 2.0, "3:1": 0.5}}], ["au-dessus d'une porte et d'une fenêtre", {"avance": {"0:1": 1.0}, "pans": {"0:0:0": "fenetre", "0:2:0": "kit:porte_ronde"}}],
			["une maison à huit côtés", {"points": [[2, 0], [6, 0], [8, 2], [8, 5], [6, 7], [2, 7], [0, 5], [0, 2]], "avance": {"0:1": 0.8, "1:1": 0.8, "2:1": 0.8, "7:1": 0.8}}],
			["une maison en L", {"points": [[0, 0], [12, 0], [12, 6], [6, 6], [6, 14], [0, 14]], "avance": {"2:1": 1.0, "3:1": 1.0, "0:1": 1.0}}]]:
		var souci: String = await ferme(maison(R, x[1]))
		ok("Dessous fermé : " + x[0], souci == "", souci)
	# la joue, au bout de l'arrondi
	await _toucher(FormesMaison.assembler(maison(R, {"avance": {"0:1": 1.0}}), plat).groupes.e1)
	var y := FormesMaison.base(maison(R), plat)
	var j := _rayon(Vector3(-3, y + 2.75, -0.25), Vector3(4, y + 2.75, -0.25))
	ok("Le bout de l'arrondi est fermé", not j.is_empty() and absf(j.position.x) < 0.2, str(j.get("position")))
	var toit := FormesMaison.assembler(maison(R, {"avance": {"0:1": 1.0}}), plat)
	ok("Le toit couvre aussi ce qui avance", toit.groupes.toit.get_aabb().position.z < -1.4 and str(toit.get("souci", "")) == "", str(toit.groupes.toit.get_aabb()))
	ok("  une terrasse aussi", FormesMaison.assembler(maison(R, {"avance": {"0:1": 1.0}, "toit": "terrasse"}), plat).groupes.toit.get_aabb().position.z < -1.0)
	ok("Pas la place : on le sait", not FormesMaison.avance_possible(maison([[0, 0], [8, 0], [8, 6], [4.6, 6], [4.6, 1.5], [3.4, 1.5], [3.4, 6], [0, 6]], {"avance": {"3:1": 1.0, "5:1": 1.0}})) and FormesMaison.avance_possible(e))
	ok("Un côté en deux morceaux avance d'un bloc", FormesMaison.prolonge(maison([[0, 0], [4, 0], [8, 0], [8, 6], [0, 6]]), 0) == [0, 1] and FormesMaison.prolonge(maison(R), 0) == [0])
	var v := FormesMaison.panneau_en(maison(R, {"avance": {"0:1": 1.0}}), plat, Vector3(3.0, y + 4.5, -0.95))
	ok("On vise un panneau là où il est vraiment", v.get("s", -1) == 0 and v.get("n", -1) == 1 and v.get("k", -1) == 1, str(v))
	ok("  et la pièce s'étend jusque-là", FormesMaison.dedans(maison(R, {"avance": {"0:1": 1.0}}), plat, Vector3(3, y + 3.5, -0.6)) and not FormesMaison.dedans(maison(R, {"avance": {"0:1": 1.0}}), plat, Vector3(3, y + 0.5, -0.6)))
	# balcon et angles
	var B := func(p: Dictionary) -> AABB: return FormesMaison.assembler(maison(R, {"pans": p, "toit": ""}), plat).groupes.e1.get_aabb()
	ok("Un balcon dépasse d'un mètre", absf((B.call({"0:1:1": "kit:balcon"}) as AABB).position.z + 1.1) < 0.1, str(B.call({"0:1:1": "kit:balcon"})))
	var n1: int = FormesMaison.assembler(maison(R, {"pans": {"0:0:1": "kit:balcon", "0:2:1": "kit:balcon"}}), plat).groupes.e1.surface_get_array_index_len(0)
	var n2: int = FormesMaison.assembler(maison(R, {"pans": {"0:1:1": "kit:balcon", "0:2:1": "kit:balcon"}}), plat).groupes.e1.surface_get_array_index_len(0)
	ok("Deux balcons voisins n'en font qu'un", n2 < n1, "%d, %d" % [n2, n1])
	for g in ["bois", "bois_large", "pierre", "pierre_large"]:
		var q := Kits.Assemblage.new()
		var l := []
		for k in 4:                                  # quatre angles d'un rectangle : le dehors du kit doit regarder la rue
			q = Kits.Assemblage.new()
			var p := FormesMurs.points(maison(R))
			var a1 := FormesMurs._normale(p[(k + 3) % 4], p[k], FormesMurs.sens(maison(R)))
			var a2 := FormesMurs._normale(p[k], p[(k + 1) % 4], FormesMurs.sens(maison(R)))
			PanneauxKit.angle(q, p[k], 0.0, a1, a2, g, true, Color.WHITE)
			var b := q.boite_englobante()
			var dehors := maxf((Vector2(b.end.x, b.end.z) - p[k]).dot(a1.max(Vector2.ZERO)) + (Vector2(b.position.x, b.position.z) - p[k]).dot(a1.min(Vector2.ZERO)), 0.0)
			l.append(dehors)
		ok("Angle « %s » : pareil aux quatre coins" % g, l.max() - l.min() < 0.12 and l.max() < 0.3, str(l))


func _pieces() -> void:
	print("== Pièces libres")
	var sans := []
	for k in Creation.D().catalogue:
		var F: Dictionary = Creation.D().catalogue[k]
		if F.rayon == "pieces" and str(F.get("famille", "")) == "":
			sans.append(k)
	ok("Chaque pièce de bâtiment a sa famille", sans.is_empty(), str(sans))
	for nom in ["Prop_Chimney", "Prop_Chimney2"]:
		var F: Dictionary = Creation.D().catalogue["kit:" + nom]
		var l := []
		for pente in [22.0, 40.0, 60.0]:
			for az in [0.0, 90.0, 200.0]:
				var bas := Vector2(sin(deg_to_rad(az)), cos(deg_to_rad(az)))
				var n := Vector3(bas.x * sin(deg_to_rad(pente)), cos(deg_to_rad(pente)), bas.y * sin(deg_to_rad(pente)))
				var r := Aimant.sur_le_toit(F.toit, Vector3(5, 10, 5), n, 0.0)
				var M := Transform3D(Basis(Vector3.UP, deg_to_rad(r.a)), Vector3(r.x, r.y, r.z))
				for q in F.toit.bas:                    # chaque point du dessous est sous le plan du toit
					var w := M * Vector3(q[0], q[1], 0)
					l.append((w - Vector3(5, 10, 5)).dot(n))
		ok("%s : pas de jour sous elle, de 22 à 60°" % F.nom, l.max() < 0.0 and l.min() > -1.6, "%.2f à %.2f" % [l.min(), l.max()])


	for pente in [18, 30, 42, 58]:
		var m := FormesCreation.mesh("compo:lucarne", {"pente": pente, "teinte": 2})
		var n := Vector3(0, cos(deg_to_rad(pente)), sin(deg_to_rad(pente)))
		var bas := INF
		var faite := INF
		for v in (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			bas = minf(bas, n.dot(v))
			if v.y > 2.35 and absf(v.x) < 0.3:
				faite = minf(faite, n.dot(v))
		ok("Lucarne sur un toit à %d° : taillée au toit, son faîte y entre" % pente, bas > -0.13 and faite < 0.1, "%.2f, %.2f" % [bas, faite])


func _outil() -> void:
	print("== À la souris")
	MesModeles._dossier = OS.get_user_data_dir() + "/essai_modeles_vide"
	Creatif.projet = Creation.vide("Essai morceaux")
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	var cr: Creation = sc.creation
	var E := cr.elements
	var id := cr.ajouter(maison([[510, 550], [520, 550], [520, 560], [510, 560]]))
	var sol := FormesMaison.base(E[id], sc.monde)
	var vise := func(s: int, k: int, n: int) -> void: sc._place = {"id": id, "s": s, "k": k, "n": n, "l": 2.0, "q": {"u": 2.0 * k, "l": 2.0, "sx": 1.0, "coupe": 0.0}, "M": Transform3D()}
	sc.ui.ouvrir_rayon("maison")
	await get_tree().process_frame
	ok("Les cartes sont rangées par familles", sc.ui._familles.get_child_count() >= 6 and sc.ui.articles("maison").all(func(a): return sc.ui.famille_de("maison", a[0]) != ""))
	sc.ui.choisir_article("pan:kit:porte_ronde")
	sc.ui.kit_mat = "brique"
	sc.ui.kit_cadre = "pierre"
	vise.call(0, 1, 0)
	sc.changer_panneau()
	ok("Une porte ronde en briques, encadrée de pierre", E[id].pans.get("0:1:0", "") == "kit:porte_ronde|brique||pierre", str(E[id].get("pans")))
	sc.ui.kit_mat = ""
	sc.ui.choisir_article("pan:kit:balcon")
	vise.call(0, 2, 0)
	sc.changer_panneau()
	ok("Pas de balcon au rez-de-chaussée", not E[id].pans.has("0:2:0"))
	vise.call(0, 2, 1)
	sc.changer_panneau()
	ok("  à l'étage, oui", str(E[id].pans.get("0:2:1", "")).begins_with("kit:balcon"))
	sc.ui.choisir_article("pan:avance")
	vise.call(0, 2, 0)
	sc.changer_panneau()
	ok("« Étage qui avance » : viser le bas fait avancer l'étage", E[id].get("avance", {}) == {"0:1": 1.0}, str(E[id].get("avance")))
	ok("  son dessin a suivi", (sc.vue.noeuds[id].get_node("e1") as MeshInstance3D).mesh.get_aabb().position.z < 549.2)
	sc.changer_panneau()
	ok("  recliquer le fait reculer", not E[id].has("avance"))
	sc.changer_panneau()
	sc.choisir([id])
	await get_tree().process_frame
	await get_tree().process_frame
	ok("  sa fiche s'affiche", sc.ui._corps_droite.get_child_count() > 8)
	sc._couper_cote(0)
	ok("Ajouter un angle : les deux moitiés avancent", E[id].avance == {"0:1": 1.0, "1:1": 1.0}, str(E[id].avance))
	cr.annuler()
	var sommet := FormesMaison.sommet(E[id])
	var n := sc.separer_etage(id)
	ok("Séparer l'étage : il reste avancé, le bas ne bouge pas", FormesMaison.contour(E[n], 0) == sommet and FormesMurs.points(E[n]) == FormesMurs.points(E[id]) and not E[id].has("avance") and E[n].dessous == "consoles", "%s" % [E[n].get("avance")])
	cr.annuler()
	var k := sc.etage_dessus(id)
	ok("Un étage à part se pose sur le contour du haut", FormesMurs.points(E[k]) == sommet)
	cr.annuler()
	# un bâtiment de la ville
	var bat := cr.ajouter({"g": "batiment", "plan": "rue_taverne", "nom": "Essai", "x": 560.0, "z": 560.0, "a": 0.0, "habit": "ville", "graine": 9})
	var P := Creation.plan_de(E[bat])
	var im := range(P.modules.size()).filter(func(i): return str(P.modules[i].t).begins_with("mur_") and int(P.modules[i].n) == 0 and FormesBatiments.ouverture(P.modules[i].t) == "" and HabitVille.du_kit(P.modules[i].t))[0] as int
	sc.ui.choisir_article("pan:kit:porte_retrait")
	sc._place = {"id": bat, "module": im, "l": 2.0, "M": Transform3D()}
	sc.changer_panneau()
	var m: Dictionary = E[bat].modules[im]
	ok("La taverne reçoit aussi une porte en retrait", m.get("kit", "").begins_with("kit:porte_retrait") and str(m.t).ends_with("_porte"), str(m))
	sc.cle = "plein"
	sc.changer_panneau()
	ok("  « Panneau plein » la referme", not E[bat].modules[im].has("kit") and not str(E[bat].modules[im].t).ends_with("_porte"))
	# --- aimant
	var pose := func(c: String, p: Vector3, tour := 0.0, sur := 0, nor := Vector3.UP) -> Dictionary: return Aimant.place(sc, c, {"id": sur, "p": p, "n": nor}, tour, false)
	var h := sc.monde.hauteur(600, 520)
	var A := cr.ajouter({"g": "objet", "c": "kit:Wall_Plaster_Straight", "x": 600.0, "y": h, "z": 520.0, "a": 30.0})
	var W := Transform3D(Basis(Vector3.UP, deg_to_rad(30)), Vector3(600, h, 520))
	var pres := func(r: Dictionary, l: Vector3, a: float) -> bool: return not r.is_empty() and Vector3(r.x, r.y, r.z).distance_to(W * l) < 0.001 and absf(angle_difference(deg_to_rad(r.a), deg_to_rad(30 + a))) < 0.001
	ok("Un mur se met au bout de l'autre", pres.call(pose.call("kit:Wall_Plaster_Straight", W * Vector3(1.7, 0, 0.3)), Vector3(2, 0, 0), 0.0))
	ok("  ou d'équerre, bord à bord", pres.call(pose.call("kit:Wall_Plaster_Straight", W * Vector3(1.2, 0, -1.3), 90.0), Vector3(1, 0, -1), 90.0))
	ok("  ou par-dessus, si on vise le mur lui-même", pres.call(pose.call("kit:Wall_Plaster_Straight", W * Vector3(0.2, 1.4, 0), 0.0, A, W.basis.z), Vector3(0, 3, 0), 0.0))
	ok("Une fenêtre se met dans le mur visé", pres.call(pose.call("kit:Window_Wide_Flat1", W * Vector3(0.6, 1.9, 0), 0.0, A, W.basis.z), Vector3.ZERO, 0.0))
	ok("Un battant se met sur sa charnière", pres.call(pose.call("kit:Door_1_Flat", W * Vector3(0.4, 1.2, 0), 0.0, A, W.basis.z), Vector3(-Aimant.CHARNIERE, 0, 0), 0.0))
	ok("Un angle au bout du mur", pres.call(pose.call("kit:Corner_Exterior_Wood", W * Vector3(0.8, 0, 0.1)), Vector3(1, 0, 0), 0.0))
	ok("Un plancher derrière le mur", pres.call(pose.call("kit:Floor_WoodDark", W * Vector3(0.3, 0, -0.8)), Vector3(0, 0, -1), 0.0))
	cr.ajouter({"g": "objet", "c": "kit:Overhang_Plaster_Short", "x": 700.0, "y": 50.0, "z": 520.0, "a": 0.0})
	var o := Aimant.place(sc, "kit:Wall_Plaster_Straight", {"id": 0, "p": Vector3(700.1, 53.1, 520.9), "n": Vector3.UP}, 0.0, false)
	ok("Un mur au bord d'un encorbellement, à l'étage", Vector3(o.x, o.y, o.z).distance_to(Vector3(700, 53, 521)) < 0.001, str(o))
	# lucarne posée sur le toit de la maison, là où il descend vers le côté 1 (l'est)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var toucher := sc.vue.viser(Vector3(518.4, sol + 30, 554.3), Vector3.DOWN)
	var pan := Aimant.pan(sc, toucher)
	ok("Le pan de toit est trouvé sous les tuiles", not pan.is_empty() and Vector2(pan.n.x, pan.n.z).length() > 0.5 and absf(absf(pan.n.x) + absf(pan.n.z) - Vector2(pan.n.x, pan.n.z).length()) < 0.001, str(pan))
	ok("Loin de tout : pas d'aimant", Aimant.place(sc, "kit:Wall_Plaster_Straight", {"id": 0, "p": Vector3(640, h, 520), "n": Vector3.UP}, 0.0, false).is_empty())
	ok("Un meuble ne s'aimante pas", Aimant.place(sc, "kit:Barrel", {"id": A, "p": W * Vector3.ZERO, "n": Vector3.UP}, 0.0, false).is_empty())
	var mh := Aimant.place(sc, "kit:Window_Wide_Round1", {"id": id, "p": Vector3(513.2, sol + 4.6, 548.95), "n": Vector3(0, 0, -1)}, 0.0, false)
	ok("Sur une maison tracée : au milieu du panneau, à son étage", not mh.is_empty() and Vector3(mh.x, mh.y, mh.z).distance_to(Vector3(513, sol + 3, 549)) < 0.01, str(mh))
	cr.sale = false
	sc.queue_free()
	await get_tree().process_frame
