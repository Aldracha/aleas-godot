extends Node
## Maisons tracées (mode créatif) : toits sur toutes les formes, pignons, terrasses, garde-corps, étages à part, panneaux ôtés.
##   godot --headless res://tests/test_toits.tscn
var total := 0
var bons := 0
var plat := FormesCreation.Plat.new()
const F := {"rectangle": [[0, 0], [12, 0], [12, 8], [0, 8]], "carré": [[0, 0], [8, 0], [8, 8], [0, 8]], "en L": [[0, 0], [12, 0], [12, 6], [6, 6], [6, 14], [0, 14]], "en T": [[0, 0], [18, 0], [18, 6], [12, 6], [12, 14], [6, 14], [6, 6], [0, 6]],
	"en U": [[0, 0], [18, 0], [18, 14], [12, 14], [12, 6], [6, 6], [6, 14], [0, 14]], "en croix": [[6, 0], [12, 0], [12, 6], [18, 6], [18, 12], [12, 12], [12, 18], [6, 18], [6, 12], [0, 12], [0, 6], [6, 6]], "triangle": [[0, 0], [10, 0], [4, 7]],
	"maison de Cédric": [[394.300018310547, 546.200012207031], [387.900024414063, 552.600036621094], [387.900054931641, 559.900024414063], [391.400054931641, 563.400024414063], [399.600006103516, 563.400024414063], [407.5, 555.5], [406.400024414063, 544.700012207031], [396.900024414063, 544.100036621094]]}
const HAUT := [[394.3, 546.2], [390, 550.4], [390, 557.5], [399.6, 557.5], [404, 553], [406.4, 544.7], [396.9, 544.1]]


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func maison(p: Array, plus := {}) -> Dictionary:
	var e := {"g": "mur", "style": "maison_pierre", "points": p, "ferme": true, "niveaux": 1, "graine": 5, "sol": "plancher", "toit": "toit_tuile"}
	e.merge(plus, true)
	return e


## Le toit couvre-t-il chaque point de la maison, sans rien au-delà du débord ? On regarde d'en haut.
func couvre(e: Dictionary, r: Dictionary, sauf := PackedVector2Array()) -> String:
	if not r.groupes.has("toit") or r.groupes.toit.get_surface_count() == 0:
		return "pas de toit"
	var p := FormesMurs.points(e)
	var b := Rect2(p[0], Vector2.ZERO)
	for q in p:
		b = b.expand(q)
	var a: AABB = r.groupes.toit.get_aabb()
	if not b.grow(1.9).encloses(Rect2(a.position.x, a.position.z, a.size.x, a.size.z)):
		return "déborde : %s" % a
	var s := ConcavePolygonShape3D.new()
	s.set_faces(r.groupes.toit.get_faces())
	s.backface_collision = true
	var corps := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = s
	corps.add_child(c)
	add_child(corps)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var espace: PhysicsDirectSpaceState3D = corps.get_world_3d().direct_space_state
	var trous := 0
	var vus := 0
	for i in 26:
		for j in 26:
			var q := b.position + b.size * Vector2((i + 0.5) / 26.0, (j + 0.37) / 26.0)
			if not Geometry2D.is_point_in_polygon(q, p) or (sauf.size() > 2 and Geometry2D.is_point_in_polygon(q, sauf)):
				continue
			vus += 1
			if espace.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 60, q.y), Vector3(q.x, 2.9, q.y))).is_empty():
				trous += 1
	corps.queue_free()
	return "" if trous == 0 and vus > 20 else "%d trous sur %d points" % [trous, vus]


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	for k in F:
		for g in ["toit_tuile", "toit_chaume", "toit_bardeaux"]:
			if g != "toit_tuile" and not k in ["en L", "maison de Cédric"]:
				continue
			var e := maison(F[k], {"toit": g, "pignons": []})
			var r := FormesMaison.assembler(e, plat)
			var c: String = await couvre(e, r)
			ok("Toit %s, un pan par mur (%s)" % [k, g.trim_prefix("toit_")], c == "" and r.souci == "", c + str(r.souci))
	for x in [["en L", [1, 4]], ["en T", [1, 4, 7]], ["en U", [2, 6]], ["en croix", [0, 3, 6, 9]], ["rectangle", [1, 2, 3]], ["maison de Cédric", [0, 4]], ["triangle", [0]]]:
		var e := maison(F[x[0]], {"pignons": x[1]})
		var r := FormesMaison.assembler(e, plat)
		var c: String = await couvre(e, r)
		ok("Pignons : %s %s" % x, c == "" and r.souci == "", c + str(r.souci))
	var e := maison(F["rectangle"])
	ok("Un rectangle garde ses deux pans", FormesMaison.deux_pans(e, FormesMurs.points(e)) and FormesMaison.pignons_vus(e) == [1, 3])
	var r := FormesMaison.assembler(maison(F["maison de Cédric"], {"toit_max": 2.0, "pente": 45}), plat)
	ok("Un toit coupé à plat", r.groupes.toit.get_aabb().end.y < 5.8, str(r.groupes.toit.get_aabb().end.y))
	ok("  et entier, il monte plus haut", FormesMaison.assembler(maison(F["maison de Cédric"], {"pente": 45}), plat).groupes.toit.get_aabb().end.y > 9.0)
	# --- un étage à part au-dessus
	var h := PackedVector2Array(HAUT.map(func(q): return Vector2(q[0], q[1])))
	for g in ["toit_tuile", "terrasse"]:
		e = maison(F["maison de Cédric"], {"toit": g, "pente": 25})
		var t := Time.get_ticks_msec()
		r = FormesMaison.assembler(e, plat, [h])
		var c: String = await couvre(e, r, h)
		ok("%s au pied de l'étage" % g, c == "" and Time.get_ticks_msec() - t < 3000, c)
		ok("  et rien dessous l'étage", _vide_en(r.groupes.toit, Vector2(398, 551)))
	var trou := PackedVector2Array([Vector2(394, 551), Vector2(401, 551), Vector2(401, 557), Vector2(394, 557)])
	for g in ["toit_tuile", "terrasse"]:
		e = maison(F["maison de Cédric"], {"toit": g, "pente": 30})
		r = FormesMaison.assembler(e, plat, [trou])
		var c: String = await couvre(e, r, trou)
		ok("%s tout autour d'une tour" % g, c == "", c)
	# --- des centaines de formes au hasard, avec des étages presque confondus avec les murs : ni boucle sans fin, ni toit géant
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var rates := 0
	var pires := 0
	var N := 160
	for i in N:
		var n := rng.randi_range(3, 11)
		var P := []
		for k in n:
			var a := TAU * (k + rng.randf_range(-0.25, 0.25)) / n
			var ra := rng.randf_range(5.0, 12.0)
			P.append([snappedf(400 + ra * cos(a), 0.1), snappedf(550 + ra * sin(a), 0.1)])
		var H := PackedVector2Array()
		for q in P:                                      # l'étage : mêmes murs à un cheveu près, ou en retrait
			var v := Vector2(q[0], q[1])
			H.append(v.lerp(Vector2(400, 550), rng.randf_range(0.2, 0.5)) if rng.randf() < 0.5 else v + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * [0.0, 0.00003, 0.002, 0.03][i % 4])
		e = maison(P, {"pente": 30, "pignons": range(n).filter(func(_s): return rng.randf() < 0.15), "toit": "toit_bardeaux"})
		var t := Time.get_ticks_msec()
		r = FormesMaison.assembler(e, plat, [H] if i % 3 else [], true)
		pires = maxi(pires, Time.get_ticks_msec() - t)
		var a: AABB = r.groupes.toit.get_aabb() if r.groupes.toit.get_surface_count() else AABB()
		if a.size.x > 28.0 or a.size.z > 28.0 or a.size.y > 12.0:
			rates += 1
			print("      ", a, " ", P, " ", e.pignons)
	ok("%d formes au hasard, avec un étage dessus" % N, rates == 0 and pires < 1500, "%d ratées, au pire %d ms" % [rates, pires])
	# --- garde-corps, panneaux ôtés
	e = maison(F["rectangle"], {"toit": "terrasse"})
	ok("Garde-corps tout autour", FormesToit.gardes(e, FormesMurs.points(e), []).size() == 20)
	e.pans = {"0:0:1": "vide", "0:1:1": "vide"}
	ok("  deux morceaux ôtés", FormesToit.gardes(e, FormesMurs.points(e), []).size() == 18)
	var retrait := PackedVector2Array([Vector2(0, 0), Vector2(12, 0), Vector2(12, 4), Vector2(0, 4)])
	e.erase("pans")
	ok("  aucun contre l'étage du dessus", FormesToit.gardes(e, FormesMurs.points(e), [retrait]).all(func(x): return x.M.origin.z > 3.9 or x.M.origin.z > 4.0 - x.l), str(FormesToit.gardes(e, FormesMurs.points(e), [retrait]).size()))
	for g in ["bois", "muret", "creneaux", ""]:
		e.garde = g
		var m: ArrayMesh = FormesMaison.assembler(e, plat).groupes.toit
		ok("  « %s »" % g, (m.get_aabb().end.y > 3.7) == (g != ""), "%.2f" % m.get_aabb().end.y)
	e = maison(F["rectangle"], {"pans": {"0:1:0": "vide", "0:2:0": "vide", "0:3:0": "garde"}})
	var plein: ArrayMesh = FormesMaison.assembler(maison(F["rectangle"]), plat).groupes.e0
	r = FormesMaison.assembler(e, plat)
	ok("Un mur ôté laisse passer", not _touche(r.groupes.e0, Vector3(3, 1.5, -3), Vector3(3, 1.5, 3)) and _touche(plein, Vector3(3, 1.5, -3), Vector3(3, 1.5, 3)))
	ok("  un garde-corps arrête, et on voit au-dessus", _touche(r.groupes.e0, Vector3(7, 1.0, -3), Vector3(7, 1.0, 3)) and not _touche(r.groupes.e0, Vector3(7, 1.7, -3), Vector3(7, 1.7, 3)))
	await _dans_le_creatif()
	print("TOITS %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)


func _touche(m: Mesh, a: Vector3, b: Vector3) -> bool:
	return m.generate_triangle_mesh().intersect_segment(a, b).size() > 0


func _vide_en(m: Mesh, q: Vector2) -> bool:
	return not _touche(m, Vector3(q.x, 40, q.y), Vector3(q.x, 1, q.y))


func _dans_le_creatif() -> void:
	get_window().size = Vector2i(1280, 720)
	Creatif.projet = Creation.vide("Essai")
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	var cr := sc.creation
	var id := cr.ajouter(maison([[510, 550], [522, 550], [522, 560], [510, 560]], {"niveaux": 2, "mat_haut": "colombage", "pans": {"0:1:0": "porte", "0:1:1": "fenetre", "0:2:1": "fenetre"}}))
	var sol := Creation.sol_de(cr.elements[id], sc.monde)
	var lit := cr.ajouter({"g": "objet", "c": "kit:Bed_Twin1", "x": 512.0, "y": sol + 3.0, "z": 552.0, "a": 0.0, "dans": id})
	var bas := cr.ajouter({"g": "objet", "c": "kit:Barrel", "x": 512.0, "y": sol, "z": 552.0, "a": 0.0, "dans": id})
	var n := sc.separer_etage(id)
	var h: Dictionary = cr.elements[n]
	ok("Séparer l'étage : une maison à lui, dessus", h.sur == id and h.niveaux == 1 and h.style == "maison_colombage" and absf(h.y - sol - 3.0) < 0.001 and h.pans == {"0:1:0": "fenetre", "0:2:0": "fenetre"}, str(h))
	ok("  celle du dessous devient terrasse", cr.elements[id].niveaux == 1 and cr.elements[id].toit == "terrasse" and cr.elements[id].pans == {"0:1:0": "porte"})
	ok("  le lit monte avec l'étage, le tonneau reste", cr.elements[lit].dans == n and cr.elements[bas].dans == id)
	sc.choisir([n])
	await get_tree().process_frame
	await get_tree().process_frame
	ok("  sa fiche s'affiche", sc.ui._corps_droite.get_child_count() > 6)
	sc.modifier(n, {"points": [[510, 550], [516, 550], [516, 560], [510, 560]]})
	await get_tree().process_frame
	ok("Étage en retrait : la terrasse apparaît dessous", _touche((sc.vue.noeuds[id].get_node("toit") as MeshInstance3D).mesh, Vector3(519, sol + 8, 555), Vector3(519, sol + 2.5, 555)) and _vide_en((sc.vue.noeuds[id].get_node("toit") as MeshInstance3D).mesh, Vector2(513, 555)))
	ok("  on y marche, et l'étage est au-dessus d'elle", cr.batiment_en(Vector3(519, sol + 3.05, 555), sc.monde) == id and cr.batiment_en(Vector3(513, sol + 3.05, 555), sc.monde) == n)
	# la hauteur suit
	sc.modifier(id, {"niveaux": 2})
	ok("Un étage de plus dessous : tout monte de 3 m", absf(cr.elements[n].y - sol - 6.0) < 0.001 and absf(cr.elements[lit].y - sol - 6.0) < 0.001 and absf(cr.elements[bas].y - sol) < 0.001)
	cr.annuler()
	ok("  et l'annulation remet tout", absf(cr.elements[n].y - sol - 3.0) < 0.001 and absf(cr.elements[lit].y - sol - 3.0) < 0.001)
	sc.choisir([id])
	sc.pousser(Vector3(2, 0.5, 0))
	ok("Pousser la maison emmène l'étage et son lit", absf(cr.elements[n].points[0][0] - 512.0) < 0.01 and absf(cr.elements[n].y - sol - 3.5) < 0.6 and absf(cr.elements[n].y - FormesMaison.dessus(cr.elements[id], sc.monde)) < 0.001 and absf(cr.elements[lit].x - 514.0) < 0.01 and absf(cr.elements[lit].y - cr.elements[n].y) < 0.001)
	cr.annuler()
	# vue en coupe
	sc.regler_coupe(0)
	ok("Vue du rez-de-chaussée : l'étage à part est caché", not (sc.vue.noeuds[n].get_node("e0") as Node3D).visible and not sc.vue.noeuds[lit].visible and not (sc.vue.noeuds[id].get_node("toit") as Node3D).visible and (sc.vue.noeuds[id].get_node("e0") as Node3D).visible)
	sc.regler_coupe(1)
	ok("Vue du 1er étage : lui et la terrasse, sans son toit", (sc.vue.noeuds[n].get_node("e0") as Node3D).visible and sc.vue.noeuds[lit].visible and not (sc.vue.noeuds[n].get_node("toit") as Node3D).visible and (sc.vue.noeuds[id].get_node("toit") as Node3D).visible)
	sc.regler_coupe(-1)
	# escalier vers l'étage à part
	var esc := cr.ajouter({"g": "objet", "c": "compo:escalier_court", "x": 514.0, "y": sol, "z": 557.0, "a": 90.0, "dans": id})
	sc._ouvrir_planchers(id)
	ok("Un escalier ouvre le sol de l'étage à part", cr.elements[n].get("trous", []).size() == 1 and int(cr.elements[n].trous[0].n) == 0, str(cr.elements[n].get("trous")))
	# enregistrer, copier
	var M := cr.modele([id], "essai", sc.monde)
	ok("Le modèle contient tout", M.elements.size() == 5)
	var pose := cr.poser_modele(M, Vector3(560, sc.monde.hauteur(560, 520), 520), 0.0, sc.monde)
	var h2: Dictionary = cr.elements[pose.filter(func(i): return cr.elements[i].has("sur"))[0]]
	ok("  et se pose ailleurs, étage compris", cr.elements.has(h2.sur) and h2.sur != id and absf(h2.y - FormesMaison.dessus(cr.elements[h2.sur], sc.monde)) < 0.001, "%s / %s" % [h2.y, FormesMaison.dessus(cr.elements[h2.sur], sc.monde)])
	# un étage neuf, au-dessus
	var k := sc.etage_dessus(n)
	ok("Ajouter un étage à part : il monte sur l'autre", cr.elements[k].sur == n and cr.rang_etage(k) == 2 and cr.elements[k].toit == "toit_tuile" and cr.elements[n].toit == "terrasse" and cr.pile(k) == [id, n, k], str(cr.pile(k)))
	# tracer sur la terrasse
	sc.prendre("mur", "maison_bois")
	sc._trace_dans = id
	sc._trace_y = sol + 3.0
	var neuf := sc._mur_neuf([Vector2(518, 552), Vector2(521, 552), Vector2(521, 556), Vector2(518, 556)], true)
	ok("Une maison tracée sur une terrasse est un étage à part", neuf.get("sur", 0) == id and neuf.toit == "toit_tuile" and not neuf.has("dans"), str(neuf))
	# pignon, panneaux
	sc.cle = "pignon"
	sc.outil = "panneau"
	sc._place = {"id": k, "s": 0, "k": 0, "n": 0, "l": 2.0, "M": Transform3D()}
	var avant := FormesMaison.pignons_vus(cr.elements[k]).duplicate()
	sc.changer_panneau()
	ok("Un pignon d'un clic", FormesMaison.pignons_vus(cr.elements[k]).has(0) != avant.has(0), "%s puis %s" % [avant, FormesMaison.pignons_vus(cr.elements[k])])
	sc.cle = "vide"
	sc._place = {"id": k, "s": 1, "k": 0, "n": 0, "l": 2.0, "M": Transform3D()}
	sc.changer_panneau()
	ok("« Sans mur » ôte un panneau", cr.elements[k].pans.get("1:0:0", "") == "vide")
	var q := FormesMurs.points(cr.elements[k])
	var c := q[1].lerp(q[2], 1.0 / q[1].distance_to(q[2]))
	var nrm := FormesMurs._normale(q[1], q[2], FormesMurs.sens(cr.elements[k]))
	var o := Vector3(c.x + nrm.x * 6.0, float(cr.elements[k].y) + 1.5, c.y + nrm.y * 6.0)
	ok("  sa place se vise encore, pour le remettre", sc._panneau_ote(o, Vector3(-nrm.x, 0, -nrm.y), 100.0).get("k", -1) == 0)
	cr.retirer([id])
	ok("Supprimer la maison emporte ses étages", not cr.elements.has(n) and not cr.elements.has(k) and not cr.elements.has(lit) and not cr.elements.has(esc))
	cr.sale = false
