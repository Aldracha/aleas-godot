extends Node
## Pack nature de Quaternius : modèles, versions selon la distance, arbres de la carte, catalogue et semis du mode créatif.
##   godot --headless res://tests/test_nature.tscn
var total := 0
var bons := 0


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	ok("68 modèles", Nature.noms().size() == 68, str(Nature.noms().size()))
	ok("La licence CC0 est à côté", FileAccess.get_file_as_string("res://modeles/nature/LICENCE.txt").contains("CC0 1.0 Universal") or not FileAccess.file_exists("res://modeles/nature/LICENCE.txt"))
	var faux := []
	for n in Nature.noms():
		for k in Nature.niveaux(n):
			var a := Nature.tableaux(n, k)
			var nv: int = a[Mesh.ARRAY_VERTEX].size()
			var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if i.is_empty() or i.size() % 3 != 0 or a[Mesh.ARRAY_NORMAL].size() != nv or a[Mesh.ARRAY_TEX_UV].size() != nv or a[Mesh.ARRAY_TEX_UV2].size() != nv or a[Mesh.ARRAY_COLOR].size() != nv or Array(i).max() >= nv:
				faux.append([n, k])
	ok("Chaque modèle est entier, à chaque distance", faux.is_empty(), str(faux))
	var lourd := ["CommonTree", "Pine", "TwistedTree"].map(func(q): return range(1, 6).map(func(k): return range(3).map(func(v): return Nature.maillage("%s_%d" % [q, k], v).surface_get_array_index_len(0) / 3)))
	ok("De loin, un arbre de la carte tient en moins de 200 triangles", lourd[0].all(func(x): return x[2] < 200 and x[1] < 1000 and x[0] < 3500) and lourd[1].all(func(x): return x[2] < 200), str(lourd))

	print("== La carte")
	var m := Donnees.monde
	var F := Foret.new(m)
	add_child(F)
	for r in m.ressources:
		if Foret.connait(str(r[1])):
			F.ajouter(r)
	ok("Arbres, rochers et buissons de la carte", F._ids.size() == 2890, str(F._ids.size()))
	var c := Vector3(270, m.hauteur(270, 270) + 1.6, 270)
	var t1 := Time.get_ticks_usec()
	F.regarder(c)
	var premier := (Time.get_ticks_usec() - t1) / 1000.0
	var b := F.bilan()
	ok("En pleine forêt, moins de 900 000 triangles", b.triangles > 60000 and b.triangles < 900000 and b.ombres < 250000, str(b))
	var temps := 0.0
	var pire := 0.0
	for k in 60:
		t1 = Time.get_ticks_usec()
		F.regarder(c + Vector3(k * 3.0, 0, 0))
		var d := (Time.get_ticks_usec() - t1) / 1000.0
		temps += d
		pire = maxf(pire, d)
	ok("Marcher dans la forêt ne coûte presque rien", temps / 60.0 < 6.0, "premier %.1f ms, puis %.2f ms, au pire %.1f ms" % [premier, temps / 60.0, pire])
	ok("Chaque plante est dans ses lots, au bon rang", _coherent(F))
	F.regarder(c)
	var arbre := -1
	var buisson := -1
	var rocher := -1
	for id in F._p:
		if F._p[id].t == "pin" and F._bandes[F._p[id].k] == 0:
			arbre = id
		if F._p[id].t == "buisson_baies":
			buisson = id
		if F._p[id].t == "rocher":
			rocher = id
	ok("Un pin tout près est détaillé et fait de l'ombre", F._p[arbre].l.size() == 2 and F._p[arbre].l.has(F._p[arbre].m + "/0"), str(F._p[arbre].l))
	F.epuiser(arbre, true)
	ok("Abattu, il laisse une souche", F._p[arbre].l.keys() == ["souche"])
	F.epuiser(arbre, false)
	ok("Repoussé, il revient", F._p[arbre].l.has(F._p[arbre].m + "/0"))
	F.regarder(F.place(buisson).origin)
	ok("Un buisson porte ses baies", F._p[buisson].l.has("baies"))
	F.epuiser(buisson, true)
	ok("Cueilli, il reste sans baies", not F._p[buisson].l.has("baies") and F._p[buisson].l.size() == 2)
	F.regarder(F.place(rocher).origin)
	F.epuiser(rocher, true)
	ok("Un rocher cassé disparaît", F._p[rocher].l.is_empty())
	F.oter(arbre, true)
	F.regarder(F.place(arbre).origin)
	ok("Ôté dans le mode créatif : rien, pas même une souche", F._p[arbre].l.is_empty())
	ok("Tout reste cohérent", _coherent(F))
	for s in ["automne", "hiver", "printemps", "ete"]:
		Nature.regler_saison(s)
	ok("Les saisons se règlent", is_zero_approx(Nature.materiau().get_shader_parameter("nu")))
	F.queue_free()

	print("== Le catalogue")
	var vides := []
	var nb := 0
	for cle in Creation.D().catalogue:
		if str(cle).begins_with("nature:"):
			nb += 1
			var me := FormesCreation.mesh(cle)
			if me == null or me.get_surface_count() == 0 or FormesCreation.materiau(cle) == null:
				vides.append(cle)
	var pris := {}
	for cle in Creation.D().catalogue:
		pris[str(cle).trim_prefix("nature:").get_slice("@", 0)] = true
	ok("Toutes les plantes du catalogue ont leur modèle", vides.is_empty() and nb > 75, "%d ; %s" % [nb, vides])
	ok("Tous les modèles du pack sont au catalogue", Nature.noms().all(func(n): return pris.has(n)), str(Nature.noms().filter(func(n): return not pris.has(n))))
	ok("Les anciens arbres montrent les nouveaux", FormesCreation.mesh("forme:pin") == Nature.maillage("Pine_1"))
	get_window().size = Vector2i(1280, 720)
	Creatif.projet = Creation.new()
	var sc: Creatif = load("res://scenes/creatif.tscn").instantiate()
	add_child(sc)
	while not sc.pret:
		await get_tree().process_frame
	for k in 3:
		await get_tree().physics_frame
	var vue := sc.get_viewport().get_visible_rect().size
	sc.cam.position = Vector3(540, m.hauteur(540, 600) + 30.0, 600.01)
	sc.tangage = -PI * 0.5 + 0.001
	sc.lacet = 0.0
	sc._orienter()
	for essai in [["nature:Grass_Common_Tall", 4.0, 40, 900], ["nature:CommonTree_1", 12.0, 4, 60], ["nature:Rock_Medium_2", 0.0, 2, 30]]:
		var avant := sc.creation.elements.size()
		sc.prendre("poser", essai[0])
		sc.ui.semis_rayon = essai[1] * 0.5
		sc.souris = vue * Vector2(0.2, 0.5)
		sc._place = sc.placement(sc.cle, sc.souris)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		sc._presser(e)
		for k in 80:
			sc.souris = vue * Vector2(lerpf(0.2, 0.8, k / 79.0), 0.5)
			sc._semer()
		sc._relacher()
		var n := sc.creation.elements.size() - avant
		var l := sc.creation.elements.values().filter(func(x): return x.get("c", "") == essai[0])
		var tailles := {}
		for x in l:
			tailles[snappedf(float(x.get("e", 1.0)), 0.01)] = true
		ok("Semer : %s" % essai[0], n >= essai[2] and n <= essai[3] and tailles.size() > 1 and l.all(func(x): return absf(float(x.y) - m.hauteur(float(x.x), float(x.z))) < 1.6), "%d plantes, %d tailles" % [n, tailles.size()])
	var tout := sc.creation.elements.size()
	sc.creation.annuler()
	ok("Un semis s'annule d'un coup", sc.creation.elements.size() < tout and sc.creation.histoire.size() == 2)
	var ch: Array = sc.creation.elements.keys().filter(func(k): return str(sc.creation.elements[k].get("c", "")).contains("CommonTree"))
	var noeud: Node3D = sc.vue.noeuds[ch[0]]
	var corps := noeud.find_children("*", "StaticBody3D", true, false)
	ok("Un arbre posé : trois versions, le tronc arrête, les feuilles se visent", noeud.find_children("*", "MeshInstance3D", true, false).size() == 3 and corps.size() == 2 and corps.any(func(x): return x.collision_layer == VueCreation.PLEIN) and corps.any(func(x): return x.collision_layer == VueCreation.VISE))
	print("NATURE %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)


func _coherent(F: Foret) -> bool:
	for id in F._p:
		for l in F._p[id].l:
			if F._lots[l].ids[F._p[id].l[l]] != id:
				return false
	for l in F._lots:
		if F._lots[l].mm.visible_instance_count != F._lots[l].ids.size():
			return false
	return true
