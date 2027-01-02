extends Node
## Les graphismes : herbe autour de la caméra, cheminées qui fument, reflet de l'eau, niveaux, et silhouettes lointaines des corps.
##   godot --headless res://tests/test_rendu.tscn
## Les images elles-mêmes ne se vérifient pas ici (pas d'écran) : voir docs/graphismes.md pour les captures.
var total := 0
var bons := 0


func ok(quoi: String, vrai: bool, detail := "") -> void:
	total += 1
	bons += 1 if vrai else 0
	print("  %s %s%s" % ["OK   " if vrai else "ÉCHEC", quoi, "  (%s)" % detail if detail != "" else ""])


func _places(h: Herbe, c: Vector2i) -> Array:
	if not h._carres.has(c):
		h._remplir(c)
	var q: Dictionary = h._carres[c]
	var r := []
	if q.i:
		var b: PackedFloat32Array = q.i.multimesh.buffer
		for k in q.n:
			r.append(Vector3(b[k * 16 + 3], b[k * 16 + 7], b[k * 16 + 11]))
	return r


func _carre(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / Herbe.CASE), floori(z / Herbe.CASE))


func _ready() -> void:
	var avant := [Rendu.niveau, Rendu.herbe]
	Rendu.niveau = Rendu.BEAU
	Rendu.herbe = true
	var m := Donnees.monde
	var v := MondeVisuel.new(m)
	add_child(v)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = Vector3(505, m.hauteur(505, 190) + 1.7, 190)
	await get_tree().process_frame
	var h := v.herbe
	h.regler()
	# rien d'aligné : une touffe par petit carreau laissait des rangs bien visibles (2 janvier)
	var combien := 0
	var vus := {}
	var tailles := []
	var t0 := Time.get_ticks_usec()
	var carres := 0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var c0 := _carre(505, 190) + Vector2i(dx, dz)
			h._remplir(c0)
			carres += 1
	var par_carre := (Time.get_ticks_usec() - t0) / 1000.0 / carres
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var c0 := _carre(505, 190) + Vector2i(dx, dz)
			var q0: Dictionary = h._carres[c0]
			if q0.i == null:
				continue
			for p in _places(h, c0):
				combien += 1
				var k0 := Vector2i(floori(p.x / 0.45), floori(p.z / 0.45))
				vus[k0] = int(vus.get(k0, 0)) + 1
			for k in q0.n:
				tailles.append(q0.i.multimesh.buffer[k * 16 + 5])
	var doubles := vus.values().filter(func(n): return n > 1).size()
	ok("L'herbe ne suit pas de grille : des touffes se serrent, d'autres s'écartent", doubles > vus.size() / 6, "%d touffes, %d carreaux de 45 cm en ont plusieurs" % [combien, doubles])
	tailles.sort()
	ok("… et elles n'ont pas la même hauteur", tailles[int(tailles.size() * 0.95)] > tailles[int(tailles.size() * 0.05)] * 2.0, "de %.2f à %.2f" % [tailles[int(tailles.size() * 0.05)], tailles[int(tailles.size() * 0.95)]])
	ok("Un carré se plante assez vite pour suivre la marche", par_carre < 12.0, "%.1f ms" % par_carre)
	h.vider()

	print("== herbe ==")
	var t := Herbe.touffe(1)
	ok("La touffe lointaine est bien plus légère", t.surface_get_array_index_len(0) * 4 < Herbe.touffe(0).surface_get_array_index_len(0), "%d triangles au lieu de %d" % [t.surface_get_array_index_len(0) / 3, Herbe.touffe(0).surface_get_array_index_len(0) / 3])
	ok("Ses triangles ne citent que des points qui existent", Array(t.surface_get_arrays(0)[Mesh.ARRAY_INDEX]).max() < t.surface_get_array_len(0))
	var pre := _places(h, _carre(505, 190))
	ok("Un pré se remplit", pre.size() > Herbe.CASE * Herbe.CASE * 3.0, "%d touffes sur %d m²" % [pre.size(), int(Herbe.CASE * Herbe.CASE)])
	ok("Chaque touffe touche le sol", pre.all(func(p): return absf(p.y - m.hauteur(p.x, p.z)) < 0.12))
	ok("Rien sur les pavés de la place", _places(h, _carre(430, 520)).is_empty())
	var rive := []
	for k in 30:
		rive.append_array(_places(h, _carre(540 + (k % 5) * 8, 250 + (k / 5) * 8)))
	ok("Ni dans la rivière", not rive.is_empty() and rive.all(func(p): return p.y > m.niveau_eau), "%d touffes sur la rive" % rive.size())
	var sol: Object = v.terrain.get_data()
	ok("Ni sur le sable, la terre ou la roche", rive.all(func(p): return int(sol.get_control_base_id(p)) == 0 or float(sol.get_control_blend(p)) >= 0.6))
	var c := _carre(505, 190)
	var n0 := pre.size()
	h._ou = c
	h.occuper(77, 504.0, 188.0, 2.0)
	var n1 := _places(h, c).size()
	h.liberer(77)
	var n2 := _places(h, c).size()
	ok("Ce qu'on pose chasse l'herbe, et elle repousse", n1 < n0 - 20 and n2 == n0, "%d, %d, %d" % [n0, n1, n2])
	v.regler_saison("hiver")
	ok("L'hiver n'en laisse que quelques brins", _places(h, c).size() < n0 / 3)
	v.regler_saison("ete")
	h._ou = c
	h._ranger(Vector2(505, 190))
	ok("Le cercle est fini", h._file.size() + h._carres.size() < 180, "%d carrés" % (h._file.size() + h._carres.size()))
	Rendu.herbe = false
	h.regler()
	ok("Elle se coupe dans le menu", h.portee == 0.0 and h._carres.is_empty())
	Rendu.herbe = true

	print("== cheminées ==")
	var conduits := 0
	var bas := 0
	for s in Capitale.batiments_ville(m):
		var q := HabitVille.sortie_cheminee(s)
		if q.is_finite():
			conduits += 1
			if q.y < 4.0:
				bas += 1
	ok("Les maisons de la ville ont un conduit, plus haut que leur toit", conduits > 20 and bas == 0, "%d cheminées" % conduits)
	v.ajouter_structure(Capitale.batiments_ville(m).filter(func(s): return HabitVille.sortie_cheminee(s).is_finite())[0])
	ok("Un bâtiment posé fait fumer sa cheminée", v.ambiance.cheminees.size() == 1)
	v.ambiance.saison = "hiver"
	for k in 12:
		v.ambiance.cheminees[1000 + k] = Vector3(505 + k * 3, 30, 200)
	v.ambiance._fumer(cam.global_position)
	var vues: int = v.ambiance._fumees.filter(func(f): return f.visible).size()
	ok("Seules les plus proches fument", vues > 2 and vues <= 7, "%d" % vues)
	v.ambiance.cheminees.clear()
	v.ambiance._fumer(cam.global_position)
	ok("Et elles s'éteignent", v.ambiance._fumees.all(func(f): return not f.visible))

	print("== eau ==")
	var r: Reflet = null
	for x in v.get_children():
		if x is Reflet:
			r = x
	cam.global_position = Vector3(560, m.niveau_eau + 3.0, 905)
	cam.look_at(Vector3(590, m.niveau_eau, 900))
	ok("Le reflet se prépare devant le lac", not is_nan(r._eau_en_vue(cam)))
	cam.look_at(Vector3(560, m.niveau_eau + 60.0, 904))
	cam.global_position = Vector3(505, 60, 190)
	ok("Et se repose quand on regarde ailleurs", is_nan(r._eau_en_vue(cam)))
	ok("L'eau ne se voit pas dans son propre miroir", v.eau.layers & Reflet.COUCHE_CACHEE != 0 and v.eau.layers & ~Reflet.COUCHE_CACHEE == 0)

	print("== sol ==")
	ok("Un autre Terrain3D que le nôtre est laissé tel quel", SolRendu.programme("shader_type spatial; void fragment() {}") == "")

	print("== corps ==")
	CorpsUniversel.composer(Apparence.au_hasard())
	var faux := []
	for nom in CorpsUniversel._D.pieces:
		var p: Dictionary = CorpsUniversel._D.pieces[nom]
		for l in p.lods:
			var ix: PackedInt32Array = l[0]
			if not ix.is_empty() and Array(ix).max() >= int(p.n):
				faux.append(nom)
	ok("Les silhouettes lointaines ne citent que des points qui existent", faux.is_empty(), ", ".join(faux))

	print("== niveaux ==")
	var vu := [0]
	Rendu.suivre(func(): vu[0] += 1)
	var garde := FileAccess.get_file_as_bytes(Rendu.REGLAGES) if FileAccess.file_exists(Rendu.REGLAGES) else PackedByteArray()
	Rendu.choisir(9, true)
	ok("Un niveau trop haut devient le plus haut", Rendu.niveau == Rendu.TRES_BEAU and vu[0] == 1)
	if garde.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Rendu.REGLAGES))
	else:
		var f := FileAccess.open(Rendu.REGLAGES, FileAccess.WRITE)
		f.store_buffer(garde)
		f.close()
	Rendu.niveau = avant[0]
	Rendu.herbe = avant[1]
	print("RENDU %d/%d" % [bons, total])
	get_tree().quit(0 if bons == total else 1)
