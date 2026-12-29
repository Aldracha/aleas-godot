extends BaseTest
## Lot 4 du 29/12 : demi-cases, toits par partie et pentes, ouvertures larges, cloisons, terrasses, éditeur de plans.
## Lancer : godot --headless res://tests/test_architecte.tscn


func _ready() -> void:
	preparer()
	nom_test = "ARCHITECTE"
	var t0 := Time.get_ticks_msec()
	for f in [_ouvertures, _terrasse, _cloisons, _biais, _toits, _pentes, _marche, _formes, _editeur, _agrandir]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


## Un plan : sols sur les cases « # » d'un dessin, murs `mur` tout autour ; {côté: type} pour les exceptions.
static func plan(dessin: Array, mur := "mur_bois", exceptions := {}) -> Dictionary:
	var P := {"nom": "Essai", "w": str(dessin[0]).length(), "d": dessin.size(), "modules": []}
	var plein := func(i: int, j: int) -> bool: return i >= 0 and j >= 0 and i < int(P.w) and j < int(P.d) and str(dessin[j])[i] != "."
	for j in dessin.size():
		for i in str(dessin[j]).length():
			var c := str(dessin[j])[i]
			if c == ".":
				continue
			var m := {"t": "plancher", "i": i, "j": j, "n": 0}
			var coin := "0123".find(c)
			if coin >= 0:
				m.q = coin
			P.modules.append(m)
			for k in ([0, 1, 2, 3] if coin < 0 else Batiments.COTES_Q[coin]):
				var v := Vector2i(i, j) + Vector2i(Batiments.DIRS[k])
				if not plein.call(v.x, v.y):
					P.modules.append({"t": exceptions.get("%d,%d,%d" % [i, j, k], mur), "i": i, "j": j, "n": 0, "c": k})
			if coin >= 0:
				P.modules.append({"t": exceptions.get("%d,%d,b" % [i, j], mur), "i": i, "j": j, "n": 0, "c": Batiments.DIAG_Q[coin], "q": coin})
	return P


static func couvrir(P: Dictionary, t := "toit_tuile", pente := 0.0) -> Dictionary:
	P.modules.append_array(Batiments.toits(Batiments.parties_toit(P), func(q):
		var r := Batiments.reglage_toit(q, t)
		if pente > 0.0:
			r.pente = pente
		return r, func(q): return "pignon_colombage" if P.modules.any(func(m): return str(m.t).contains("colombage")) else ("pignon_pierre_taille" if P.modules.any(func(m): return str(m.t).contains("pierre_taille")) else "pignon_bois")))
	return P


## Le même, bâti dans le monde.
func bati(P: Dictionary, ou := Vector2(120, 400)) -> Dictionary:
	var s := {"id": 9000, "type": "batiment", "nom": "Essai", "x": ou.x, "z": ou.y, "r": 0, "w": P.w, "d": P.d, "base_y": 20.0, "proprio": "aude", "par": "Aude", "contenu": {}, "etages": 1, "modules": []}
	for m in P.modules:
		var c: Dictionary = m.duplicate()
		c.f = 999.0
		c.m = true
		s.modules.append(c)
	sim.structures[9000] = s
	sim.batiments.maj(s)
	return s


func _ouvertures() -> void:
	titre("Vitrine, comptoir, grande ouverture")
	for mat in ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille"]:
		ok("Trois ouvertures larges : %s" % mat, ["vitrine", "baie", "comptoir"].all(func(o): return Donnees.construction.modules.has("mur_%s_%s" % [mat, o])))
	var s := bati(plan(["##"], "mur_bois", {"0,0,2": "mur_bois_baie", "1,0,2": "mur_bois_comptoir", "1,0,0": "mur_bois_vitrine"}))
	var b := sim.batiments
	var traverse := func(i: int, dz: float) -> bool:
		var c := Batiments.centre_case(s, i, 0)
		return not b.bloque(Vector3(c.x, 20, c.y + dz * 1.2), c + Vector2(0, dz * 0.8), 0) and not b.bloque(Vector3(c.x, 20, c.y + dz * 1.4), c + Vector2(0, dz * 0.6), 0)
	ok("On passe par la grande ouverture", traverse.call(0, 1.0))
	ok("Pas par le comptoir", not traverse.call(1, 1.0))
	ok("Ni par la vitrine", not traverse.call(1, -1.0))
	ok("Une grande ouverture suffit pour entrer (pas de porte)", Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", {"0,0,2": "mur_bois_baie"}))).is_empty())
	ok("Un comptoir ne suffit pas", Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", {"0,0,2": "mur_bois_comptoir"}))).any(func(e): return str(e).contains("porte")))


func _terrasse() -> void:
	titre("Terrasses et halles")
	var P := couvrir(plan(["###", "###"], "portique"))
	ok("Une halle sur poteaux, sans mur ni porte", Batiments.erreurs_plan(P).is_empty(), str(Batiments.erreurs_plan(P)))
	var s := bati(P)
	var c := Batiments.centre_case(s, 1, 1)
	ok("On y entre de partout", not sim.batiments.bloque(Vector3(c.x, 20, c.y + 1.2), c + Vector2(0, 0.8), 0))
	s = bati(plan(["##"], "portique", {"0,0,2": "garde_corps"}))
	c = Batiments.centre_case(s, 0, 0)
	ok("Un garde-corps arrête", sim.batiments.bloque(Vector3(c.x, 20, c.y + 1.2), c + Vector2(0, 0.8), 0))
	ok("Un plancher sans toit ni mur est permis (terrasse)", Batiments.erreurs_plan({"w": 2, "d": 1, "modules": plan(["##"], "portique").modules}).is_empty())


func _cloisons() -> void:
	titre("Cloisons")
	var P := couvrir(plan(["##"], "mur_bois", {"0,0,2": "mur_bois_porte"}))
	P.modules.append({"t": "mur_cloison_porte", "i": 0, "j": 0, "n": 0, "c": 1})
	ok("Une cloison entre deux pièces", Batiments.erreurs_plan(P).is_empty(), str(Batiments.erreurs_plan(P)))
	ok("Elle fait 10 cm", FormesBatiments.epaisseur("mur_cloison") == 0.1)
	P = couvrir(plan(["##"], "mur_bois", {"0,0,2": "mur_bois_porte", "1,0,1": "mur_cloison"}))
	ok("Pas en façade", Batiments.erreurs_plan(P).any(func(e): return str(e).contains("intérieur")))


func _biais() -> void:
	titre("Demi-cases")
	for q in 4:
		var d := ["###", "###", "###"]
		var ou: Array = [[2, 2], [0, 2], [0, 0], [2, 0]][q]       # le coin gardé regarde le centre
		d[ou[1]] = str(d[ou[1]]).left(ou[0]) + str(q) + str(d[ou[1]]).substr(ou[0] + 1)
		var P := couvrir(plan(d, "mur_bois", {"1,1,9": "", "1,2,2": "mur_bois_porte"}))
		ok("Angle coupé, coin %d" % q, Batiments.erreurs_plan(P).is_empty(), str(Batiments.erreurs_plan(P)))
	var P2 := plan(["#2"], "mur_bois", {"0,0,2": "mur_bois_porte"})
	ok("Un mur sur un côté coupé est refusé", Batiments.erreurs_plan({"w": 2, "d": 1, "modules": plan(["#0"], "mur_bois", {"0,0,2": "mur_bois_porte"}).modules + [{"t": "mur_bois", "i": 1, "j": 0, "n": 0, "c": 1}]}).any(func(e): return str(e).contains("borde")))
	ok("Les biais demandent un architecte", Batiments.plan_complexe(P2))
	ok("Une demi-case compte pour moitié", Cadastre.surface_etage({"modules": P2.modules, "w": 2, "d": 1}, 0) == 6.0)
	ok("Un seul biais par case", Batiments.emplacement({"t": "mur_bois", "i": 0, "j": 0, "n": 0, "c": 4}) == Batiments.emplacement({"t": "mur_pierre", "i": 0, "j": 0, "n": 0, "c": 5}))
	var propre := Batiments.plan_propre(P2)
	ok("Le coin gardé survit au nettoyage du plan", propre.modules.any(func(m): return m.get("q", -1) == 2))


func _toits() -> void:
	titre("Un toit par partie")
	var P := plan(["####", "####", "##..", "##.."])
	var parts := Batiments.parties_toit(P)
	ok("Une maison en L : deux toits", parts.size() == 2 and parts.map(func(q): return int(q.w) * int(q.d)).reduce(func(a, b): return a + b) == 12, str(parts))
	ok("L'aile a son faîtage perpendiculaire", parts[1].voisin.size() == 2 and Batiments.reglage_toit(parts[0], "toit_tuile").c % 2 != Batiments.reglage_toit(parts[1], "toit_tuile").c % 2, str(parts[1]))
	var tous := Batiments.toits(parts, func(q): return Batiments.reglage_toit(q, "toit_tuile"), func(_q): return "pignon_bois")
	ok("Et se raccorde au versant du corps principal", tous.filter(func(m): return m.has("r")).size() == 2 and not tous.any(func(m): return m.t == "pignon_bois" and int(m.j) == 2 and int(m.c) == 0))
	ok("Les rives débordent dehors", tous.any(func(m): return m.has("b")))
	ok("Autre découpe possible", Batiments.parties_toit(P, "z").size() == 2)
	# un corps à étage et une aile basse
	P = plan(["###", "###"])
	for i in 2:
		for j in 2:
			P.modules.append({"t": "plancher", "i": i, "j": j, "n": 1})
	parts = Batiments.parties_toit(P)
	var aile: Dictionary = parts.filter(func(q): return int(q.n) == 0)[0]
	ok("L'aile basse a son toit, contre le corps plus haut", parts.size() == 2 and int(aile.contre) == 3 and int(aile.w) == 1, str(parts))
	var r := Batiments.reglage_toit(aile, "toit_tuile")
	ok("Par défaut un seul pan, qui monte vers lui", r.forme == "un" and r.c == 3)
	var pans := Batiments.toit_sur(aile, r, "pignon_bois").filter(func(m): return m.t == "toit_tuile")
	ok("Ses pans montent tous du même côté", pans.size() == 2 and pans.all(func(m): return m.c == 3 and m.h[2] > m.h[0]))
	var carre: Dictionary = Batiments.parties_toit(plan(["###", "###", "###"]))[0]
	var deux := Batiments.toit_sur(carre, {"t": "toit_tuile", "forme": "deux", "c": 2, "pente": 45.0}, "pignon_bois")
	ok("Neuf pans et six pignons pour 3 × 3", deux.filter(func(m): return m.t == "toit_tuile").size() == 9 and deux.filter(func(m): return m.t == "pignon_bois").size() == 6, str(deux.size()))
	ok("Le faîtage est au milieu, à la bonne hauteur", absf(deux.map(func(m): return maxf(m.h[0], maxf(m.h[1], m.h[2]))).max() - 3.0) < 0.01)
	ok("Pas de toit : rien", Batiments.toit_sur(carre, {"t": "", "forme": "deux", "c": 2, "pente": 45.0}, "pignon_bois").is_empty())


func _pentes() -> void:
	titre("Pentes")
	var porte := {"0,0,2": "mur_bois_porte"}
	ok("Le chaume demande 40°", Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", porte), "toit_chaume", 33.0)).any(func(e): return str(e).contains("40")))
	ok("À 42°, c'est bon", Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", porte), "toit_chaume", 42.0)).is_empty())
	ok("La tuile demande 25°", not Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", porte), "toit_tuile", 20.0)).is_empty())
	ok("Au plus 55°", not Batiments.erreurs_plan(couvrir(plan(["##"], "mur_bois", porte), "toit_tuile", 62.0)).is_empty())
	ok("Tous les plans tout faits respectent les pentes", Donnees.construction.plans.values().all(func(p): return Batiments.erreurs_plan(p).is_empty()))
	ok("La pente se relit sur un module", absf(Batiments.pente_module({"h": [0.0, 1.0, 2.0]}) - 45.0) < 0.1)


func _marche() -> void:
	titre("Marcher dans un angle coupé")
	var P := plan(["##", "#0"], "mur_bois")
	var s := bati(P)
	var c := Batiments.centre_case(s, 1, 1)
	ok("Du sol dans la moitié gardée", not is_nan(sim.batiments.hauteur(c.x - 0.5, c.y - 0.5, 0)))
	ok("Rien dans l'autre moitié", is_nan(sim.batiments.hauteur(c.x + 0.5, c.y + 0.5, 0)))
	ok("Le mur en biais arrête", sim.batiments.bloque(Vector3(c.x - 0.5, 20, c.y - 0.5), c + Vector2(0.5, 0.5), 0))
	s = bati(plan(["##", "#0"], "mur_bois", {"1,1,b": "mur_bois_porte"}))
	sim.batiments.passant = "*"
	ok("Une porte en biais laisse passer", not sim.batiments.bloque(Vector3(c.x - 0.2, 20, c.y - 0.2), c + Vector2(0.2, 0.2), 0))


func _formes() -> void:
	titre("Modèles")
	var vus := {}
	for t in Donnees.construction.modules:
		for q in [-1, 0, 2]:
			var m := {"t": t, "i": 0, "j": 0, "n": 0, "c": 0, "h": [0.0, 1.0, 2.0]}
			var dm := Batiments.def(t)
			if q >= 0:
				if dm.place == "bord":
					m.c = 5
				elif dm.famille == "acces" or t == "trappe":
					continue
				m.q = q
			var a := FormesBatiments.mesh(m)
			if a == null or a.get_surface_count() == 0 or a.surface_get_array_len(0) == 0:
				vus[t] = q
	ok("Chaque module a sa forme, entier et en biais", vus.is_empty(), str(vus))
	var entier := FormesBatiments.mesh({"t": "toit_tuile", "c": 0, "h": [0.0, 1.0, 2.0]}).get_aabb()
	var moitie := FormesBatiments.mesh({"t": "sol_dalles", "q": 0}).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	ok("Un sol coupé reste dans son triangle", Array(moitie).all(func(v): return v.x + v.z < 0.01), "")
	ok("Le toit garde sa taille", entier.size.x > 1.9)
	var mur := FormesBatiments.mesh({"t": "mur_bois", "c": 4, "q": 1}).get_aabb()
	ok("Un mur en biais fait 2,83 m", mur.size.x > 2.8 and mur.size.x < 3.2)


func _editeur() -> void:
	titre("Éditeur")
	var etat := EtatClient.new()
	etat.talents = ["architecture"]
	Architecte.brouillon = {}
	var A := Architecte.new()
	add_child(A)
	A.ouvrir_dessin(etat)
	await get_tree().process_frame
	ok("Il ouvre un plan de 3 × 2 avec son toit", A.parties.size() == 1 and A.plan.modules.any(func(m): return m.t == "toit_chaume"))
	A._choisir("mur_bois")
	A.entourer()
	ok("Murs tout autour : dix côtés", A.plan.modules.filter(func(m): return m.t == "mur_bois").size() == 10)
	A.poser_ici(1, 1, 2, "mur_bois_porte")
	ok("Une porte : bâtissable", A.erreurs.is_empty(), str(A.erreurs))
	A.demi = true
	A.orient = 3
	A.poser_ici(2, 0, -1, "sol_terre")
	A.demi = false
	A.plan.modules = A.plan.modules.filter(func(m): return m.t != "mur_bois")
	A._choisir("mur_bois")
	A.entourer()
	ok("Angle coupé : le biais reçoit son mur", A.plan.modules.any(func(m): return m.t == "mur_bois" and int(m.c) == 4 and int(m.q) == 3) and A.erreurs.is_empty(), str(A.erreurs))
	A._regler("t", "toit_tuile")
	A._regler("pente", 50.0)
	ok("Matière et pente du toit au choix", A.plan.modules.any(func(m): return m.t == "toit_tuile" and Batiments.pente_module(m) > 49.0) and not A.plan.modules.any(func(m): return m.t == "toit_chaume"))
	A._regler("t", "toit_chaume")
	ok("Passer au chaume garde une pente permise", A.erreurs.is_empty(), str(A.erreurs))
	A._regler("forme", "un")
	ok("Un seul pan", A.plan.modules.filter(func(m): return m.t == "toit_chaume").map(func(m): return m.c).reduce(func(a, b): return a if a == b else -1) != -1)
	A.fermer_editeur()
	await get_tree().process_frame


func _agrandir() -> void:
	titre("Agrandir garde les réglages de toit")
	var a := joueur(1, "Aude", Vector2(120, 404))
	a.talents = ["architecture"]
	var P := plan(["##"], "mur_bois", {"0,0,2": "mur_bois_porte"})
	var q: Dictionary = Batiments.parties_toit(P)[0]
	var r := {"t": "toit_tuile", "forme": "deux", "c": 2, "pente": 48.0}
	P.modules.append_array(Batiments.toit_sur(q, r, "pignon_bois"))
	P.toits = {q.cle: r}
	var propre := Batiments.plan_propre(P)
	ok("Les réglages survivent au nettoyage", propre.toits[q.cle].pente == 48.0)
	ok("Un réglage douteux est écarté", not Batiments.plan_propre({"modules": [], "toits": {"x": {"t": "plancher"}}}).has("toits"))
	ok("Deux signatures pareilles à un arrondi près", Chantiers._signature({"t": "toit_tuile", "i": 0, "j": 0, "n": 0, "c": 1, "h": [0.0, 1.0001, 2.0]}) == Chantiers._signature({"t": "toit_tuile", "i": 0, "j": 0, "n": 0, "c": 1, "h": [0, 1, 2]}))
	ok("Aude a son talent", "architecture" in a.talents)
