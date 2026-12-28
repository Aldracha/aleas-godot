extends BaseTest
## Retours de test du 28/12 (lot 1) : vue imposée, meubles à l'étage, lit, meubles fixés et abîmés, feux de camp,
## robots, attaque de brigands (MJ), autocomplétion, durées des chantiers. Lancer : godot --headless res://tests/test_retours.tscn


func _ready() -> void:
	preparer()
	nom_test = "RETOURS"
	var t0 := Time.get_ticks_msec()
	for f in [_vue, _meubles, _feux, _robots, _attaque, _completion, _formes]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


## Une maison à étage bâtie, à j.
func maison(j: Dictionary, ou: Vector2) -> Dictionary:
	var P: Dictionary = Donnees.construction.plans.maison_etage
	var s := {"id": 9100, "type": "batiment", "plan": "maison_etage", "nom": "Maison", "x": ou.x, "z": ou.y, "r": 0, "angle": 0.0,
		"w": int(P.w), "d": int(P.d), "etages": 2, "par": j.pseudo, "proprio": j.cle, "contenu": {}, "lits": 0, "modules": []}
	s.base_y = Batiments.base_y(m, s)
	for mo in P.modules:
		var c: Dictionary = mo.duplicate()
		c.f = Batiments.requis(c)
		c.m = true
		s.modules.append(c)
	sim.structures[9100] = s
	sim.batiments.maj(s)
	return s


func _vue() -> void:
	titre("Vue à la première personne imposée")
	ok("Le serveur impose la première personne par défaut", sim.vue_imposee == "fp")
	var j := joueur(1, "Regard", Vector2(150, 300))
	ok("Le client le reçoit dans l'état initial (« vue »)", str(sim._etat_initial(j).get("vue", "")) == "fp")


func _meubles() -> void:
	titre("Meubles : étage, lit, fixés puis abîmés")
	var base := point_plat_sec(Vector2(150, 300))
	var j := joueur(1, "Meublier", base)
	var s := maison(j, base)
	# à l'étage : sur le plancher, à la bonne hauteur
	var q := Batiments.centre_case(s, 2, 2)
	j.etage = 1
	j.pos = Vector3(q.x, sim.batiments.hauteur(q.x, q.y, 1), q.y)
	sim.donner_a(j.inventaire, "Item_Dec_Coffre", 1)
	var uc := int(Inventaire.exemplaires(j.inventaire, "Item_Dec_Coffre")[0].u)
	var err := sim._poser_meuble(j, uc, q.x + 0.5, q.y, 0.0)
	var coffre := {}
	for st in sim.structures.values():
		if st.type == "coffre":
			coffre = st
	ok("On pose un coffre à l'étage", err == "" and not coffre.is_empty(), err)
	ok("Il est à l'étage, à la hauteur du plancher", int(coffre.get("etage", 0)) == 1 and absf(float(coffre.y) - sim.batiments.hauteur(q.x + 0.5, q.y, 1)) < 0.01,
		"y %.2f" % float(coffre.get("y", 0)))
	ok("Et rattaché au bâtiment", int(coffre.get("bat", -1)) == 9100)
	# un lit au rez-de-chaussée
	j.etage = 0
	var q0 := Batiments.centre_case(s, 1, 1)
	j.pos = Vector3(q0.x, sim.batiments.hauteur(q0.x, q0.y, 0), q0.y)
	sim.donner_a(j.inventaire, "Item_Dec_Lit", 1)
	var ul := int(Inventaire.exemplaires(j.inventaire, "Item_Dec_Lit")[0].u)
	ok("On pose un lit au rez-de-chaussée", sim._poser_meuble(j, ul, q0.x, q0.y + 0.6, 1.0) == "")
	var lit := {}
	for st in sim.structures.values():
		if st.type == "lit":
			lit = st
	sim._agir_structure(j, "se_coucher", lit)
	var hanches := Vector2(float(lit.x) + sin(1.0) * Simulation.HANCHES_AU_LIT, float(lit.z) + cos(1.0) * Simulation.HANCHES_AU_LIT)
	ok("Couché DANS le lit : hanches au milieu, dans son axe", Vector2(j.pos.x, j.pos.z).distance_to(hanches) < 0.01 and absf(float(j.angle) - 1.0) < 0.001)
	# reprendre : libre pendant 3 minutes, abîmé ensuite
	j.etat = "repos"
	ok("Reprendre juste après la pose : intact", sim._agir_structure(j, "ramasser", lit) == "" and not Inventaire.exemplaires(j.inventaire, "Item_Dec_Lit")[0].get("abime", false))
	j.etage = 1
	j.pos = Vector3(q.x, sim.batiments.hauteur(q.x, q.y, 1), q.y)
	sim.temps += float(R.village.meuble_reglage_s) + 1.0
	ok("Plus tard : le démonter l'abîme", sim._agir_structure(j, "ramasser", coffre) == "" and Inventaire.exemplaires(j.inventaire, "Item_Dec_Coffre")[0].get("abime", false))
	var ab: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Dec_Coffre")[0]
	ok("Un meuble abîmé ne se repose pas", sim._poser_meuble(j, int(ab.u), q.x + 0.5, q.y, 0.0) != "")
	ok("On le voit dans le sac", Inventaire.decrire(ab).contains("abîmé"))
	sim.donner_a(j.inventaire, "Item_Res_Planche", 20)
	sim.donner_a(j.inventaire, "Item_Res_Poutre", 10)
	sim.donner_a(j.inventaire, "Item_Res_Bois", 20)
	sim.donner_a(j.inventaire, "Item_Res_Corde", 5)
	var etabli: Dictionary = Artisanat.postes_du_village(m).filter(func(x): return x.type == "etabli")[0] if not Artisanat.postes_du_village(m).filter(func(x): return x.type == "etabli").is_empty() else {}
	if not etabli.is_empty():
		j.etage = 0
		placer(j, Vector2(etabli.x + 1.0, etabli.z))
	var rep := sim.artisanat.reparer(j, int(ab.u))
	ok("La réparation le remet en état (à l'établi)", rep == "" and not ab.get("abime", false), rep)


func _feux() -> void:
	titre("Feux de camp : combustion, bois, cendres")
	var base := point_plat_sec(Vector2(330, 300))
	var j := joueur(1, "Pyromane", base)
	var f := {"id": 9200, "type": "feu_de_camp", "x": base.x + 1.0, "z": base.y, "angle": 0.0, "par": j.pseudo, "proprio": j.cle}
	sim.structures[9200] = f
	sim._feux()
	ok("Un feu neuf brûle (durée initiale)", f.has("fin") and absf(float(f.fin) - sim.temps - float(R.feu.duree_initiale_s)) < 0.01)
	ok("Il chauffe et sert à cuisiner", sim._structure_proche(j.pos, "feu_de_camp", 6.0) == 9200)
	sim.donner_a(j.inventaire, "Item_Res_Bois", 5)
	var fin0 := float(f.fin)
	ok("Remettre du bois prolonge", sim.feu_bois(j, f) == "" and float(f.fin) > fin0 and int(j.inventaire.Item_Res_Bois) == 4)
	sim.temps = float(f.fin) + 1.0
	sim._feux()
	ok("Il s'éteint", f.get("eteint", false))
	ok("Éteint, il ne chauffe plus", sim._structure_proche(j.pos, "feu_de_camp", 6.0) < 0)
	ok("On le rallume (2 bois)", sim.feu_bois(j, f) == "" and not f.get("eteint", false) and int(j.inventaire.Item_Res_Bois) == 2)
	sim.temps = float(f.fin) + 1.0
	sim._feux()
	sim.temps += float(R.feu.cendres_s) + 1.0
	sim._feux()
	ok("Les cendres disparaissent", not sim.structures.has(9200))
	var f2 := {"id": 9201, "type": "feu_de_camp", "x": base.x + 1.0, "z": base.y, "angle": 0.0, "par": j.pseudo, "proprio": j.cle}
	sim.structures[9201] = f2
	sim._action_ext(j, "feu_disperser", [9201])
	ok("On peut disperser un feu", not sim.structures.has(9201))


func _robots() -> void:
	titre("Robots : un seul feu chacun")
	var id := sim.ajouter_robot()
	var rb: Dictionary = sim.joueurs[id]
	rb.pos = m.position_3d(330, 300)
	var c := {"but": "bois"}
	var fait := 0
	for k in 3:
		rb.inventaire = {"Item_Res_Bois": 10, "Item_Res_Pierre": 10}
		rb.jauges.faim = 90.0
		rb.jauges.soif = 90.0
		rb.jauges.energie = 90.0
		c.but = "bois"
		var d := CerveauRobot.decider(sim, id, c, sim.temps + k)
		if d.get("action", []).size() > 0 and d.action[0] == "fabriquer":
			fait += 1
	ok("Un robot ne pose qu'un feu, même sans feu autour", fait == 1, str(fait))


func _attaque() -> void:
	titre("MJ : attaque de brigands sur la capitale")
	var mj := joueur(1, "Narratrice", Capitale.centre() + Vector2(3, 3))
	sim.admin.roles["narratrice"] = "mj"
	var avant := sim.joueurs.values().filter(func(x): return x.has("bandit")).size()
	var r := sim.admin.executer(mj, "/mj attaque 4")
	var raid := sim.joueurs.values().filter(func(x): return x.has("bandit") and x.bandit.get("raid", false))
	ok("Quatre brigands arrivent", raid.size() == 4, r)
	ok("Devant la porte, dehors", raid.all(func(b): return not Capitale.dedans(Vector2(b.pos.x, b.pos.z))))
	ok("Les joueurs sont prévenus", not res.appels(1, "s_evenement").is_empty())
	# ils marchent sur la ville et y entrent par la porte
	mj.pos = m.position_3d(Capitale.centre().x - 30.0, Capitale.centre().y - 20.0)        # loin de la porte, pour ne pas être pris tout de suite
	var entres := {}
	for k in 40:
		avancer(1.0)
		for b in raid:
			if sim.joueurs.has(int(b.id)) and Capitale.dedans(Vector2(b.pos.x, b.pos.z)):
				entres[int(b.id)] = true
	ok("Ils entrent dans la ville par la porte (ou tombent devant)", entres.size() >= 1 or raid.all(func(b): return not sim.joueurs.has(int(b.id))), "%d entrés" % entres.size())
	var g := sim.gardes.gardes().filter(func(x): return x.garde.poste != "ronde")
	ok("Les gardes au sol les prennent en chasse", g.any(func(x): return int(x.garde.cible) >= 0) or raid.any(func(b): return not sim.joueurs.has(int(b.id))))
	r = sim.admin.executer(mj, "/mj attaque fin")
	ok("/mj attaque fin : ils s'enfuient", sim.joueurs.values().filter(func(x): return x.has("bandit") and x.bandit.get("raid", false)).is_empty(), r)
	ok("Les brigands des camps sont toujours là", sim.joueurs.values().filter(func(x): return x.has("bandit")).size() == avant)
	ok("Réservé aux MJ", sim.admin.executer(joueur(2, "Simple", Vector2(150, 300)), "/mj attaque 3") != "" and sim.joueurs.values().filter(func(x): return x.has("bandit") and x.bandit.get("raid", false)).is_empty())


func _completion() -> void:
	titre("Autocomplétion (Tab)")
	ok("/mj met -> /mj meteo", Completion.completer("/mj met", []).texte == "/mj meteo ")
	ok("/mj meteo pl -> pluie", Completion.completer("/mj meteo pl", []).texte == "/mj meteo pluie ")
	ok("/mj donner Ma -> le nom", Completion.completer("/mj donner Ma", ["Mahaut", "Jehan"]).texte == "/mj donner Mahaut ")
	ok("/mj donner moi hache de -> objet à plusieurs mots", Completion.completer("/mj donner moi hache de p", []).texte.begins_with("/mj donner moi hache de pierre"))
	var r := Completion.completer("/mj a", [])
	ok("Plusieurs choix : on liste (aide, age, annonce, attaque, attribut)", r.choix.size() >= 4 and "attaque" in r.choix, str(r.choix))
	ok("/sa -> /saluer", Completion.completer("/sa", []).texte == "/saluer ")
	ok("Texte normal : rien", Completion.completer("bonjour", []).texte == "bonjour")


## Triangles d'une forme, chacun commençant par son plus petit sommet (le sens est gardé), puis triés.
func triangles(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var r := []
	for k in range(0, idx.size(), 3):
		var t := []
		for e in 3:
			t.append(v[idx[k + e]].snapped(Vector3.ONE * 0.0005) + Vector3.ZERO)
		var p := 0
		for e in 3:
			if t[e] < t[p]:
				p = e
		r.append(str([t[p], t[(p + 1) % 3], t[(p + 2) % 3]]).replace("-0.0,", "0.0,").replace("-0.0)", "0.0)"))
	r.sort()
	return r


## Les formes calculées par le jeu (sans passer par la carte graphique) sont celles de Godot.
func _formes() -> void:
	titre("Formes simples : mêmes triangles que Godot")
	var paires := []
	for t in [Vector3.ONE, Vector3(0.3, 2.0, 0.07)]:
		var b := BoxMesh.new()
		b.size = t
		paires.append(["Boîte %s" % t, Formes._boite(t), b])
	for c in [[0.2, 0.3, 1.2, 8], [0.0, 1.1, 2.0, 7], [0.5, 0.0, 0.4, 5], [4.0, 4.2, 9.0, 12]]:
		var g := CylinderMesh.new()
		g.top_radius = c[0]
		g.bottom_radius = c[1]
		g.height = c[2]
		g.radial_segments = c[3]
		g.rings = 1
		paires.append(["Cylindre %s" % str(c), Formes._cyl(c[0], c[1], c[2], c[3]), g])
	for c in [[0.22, 5, 3], [1.4, 9, 6]]:
		var g := SphereMesh.new()
		g.radius = c[0]
		g.height = c[0] * 2.0
		g.radial_segments = c[1]
		g.rings = c[2]
		paires.append(["Boule %s" % str(c), Formes._boule(c[0], c[1], c[2]), g])
	for p in paires:
		var a: Array = (p[2] as PrimitiveMesh).get_mesh_arrays()
		var attendu := triangles(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
		var eu := triangles(p[1][0], p[1][1])
		ok(p[0], not attendu.is_empty() and eu == attendu, "%d triangles, %d attendus" % [eu.size(), attendu.size()])
	var P: Dictionary = Donnees.construction.plans.maison_etage
	var s := {"x": 0.0, "z": 0.0, "base_y": 0.0, "r": 0, "w": int(P.w), "d": int(P.d)}
	var st := SurfaceTool.new()
	for mo in P.modules:
		st.append_from(FormesBatiments.mesh(mo), 0, FormesBatiments.transformation(s, mo))
	var avant: Array = st.commit().surface_get_arrays(0)
	var apres: Array = FormesBatiments.assembler(s, P.modules, false).surface_get_arrays(0)
	var V: PackedVector3Array = apres[Mesh.ARRAY_VERTEX]
	var ecart := [0.0, 0.0, 0.0]
	for k in avant[Mesh.ARRAY_VERTEX].size():
		ecart[0] = maxf(ecart[0], avant[Mesh.ARRAY_VERTEX][k].distance_to(V[k]))
		var d: Color = avant[Mesh.ARRAY_COLOR][k] - apres[Mesh.ARRAY_COLOR][k]
		ecart[1] = maxf(ecart[1], maxf(absf(d.r), maxf(absf(d.g), absf(d.b))))
		var t: int = k - k % 3          # la normale est celle du triangle (relue de la carte graphique, elle peut être fausse)
		var n := (V[t + 2] - V[t]).cross(V[t + 1] - V[t])
		if n.length() > 0.000001:
			ecart[2] = maxf(ecart[2], n.normalized().distance_to(apres[Mesh.ARRAY_NORMAL][k]))
	ok("Une maison assemblée en mémoire est la même, bien éclairée", V.size() > 1000 and avant[Mesh.ARRAY_VERTEX].size() == V.size() and ecart[0] < 0.001 and ecart[1] < 0.01 and ecart[2] < 0.05, "%d sommets, écarts %s" % [V.size(), str(ecart)])
