extends BaseTest
## Le corps des personnages (29/12) : toutes les pièces, les réglages du visage, les habits qui se cachent l'un l'autre.


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	nom_test = "CORPS_ALEAS"
	preparer()
	for neuf in [false, true]:                    # notre premier corps, puis celui de Quaternius
		CorpsAleas.universel = neuf
		print("\n######## ", "Corps universel (Quaternius)" if neuf else "Premier corps")
		for f in [_paquet, _pieces, _reglages, _codes, _habits, _personnage]:
			f.call()
	_universel()
	bilan(t0)


func forme(sur := {}, etat := {}) -> Dictionary:
	var a := Apparence.defaut(sur.get("sexe", "m"))
	a.merge(sur, true)
	return CorpsAleas.composer(Apparence.decoder(Apparence.encoder(a, etat)))


func sommets(f: Dictionary, quoi := "corps") -> PackedVector3Array:
	return f[quoi].surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if f[quoi].get_surface_count() > 0 else PackedVector3Array()


func triangles(f: Dictionary, quoi := "corps") -> int:
	return f[quoi].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if f[quoi].get_surface_count() > 0 else 0


func _paquet() -> void:
	titre("Le paquet de formes")
	ok("Le corps d'Aléas est celui du jeu", CorpsAleas.disponible() and Personnage.corps_aleas())
	var f := forme()
	ok("Il se compose", not f.is_empty() and triangles(f) > 3000 and triangles(f, "tete") > 500, "%d et %d triangles" % [triangles(f), triangles(f, "tete")])
	ok("Taille humaine", f.haut - f.bas > 1.5 and f.haut - f.bas < 2.0, "%.2f m" % (f.haut - f.bas))
	var w: PackedFloat32Array = f.corps.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
	var faux := 0
	for i in w.size() / 4:
		if absf(w[i * 4] + w[i * 4 + 1] + w[i * 4 + 2] + w[i * 4 + 3] - 1.0) > 0.02:
			faux += 1
	ok("Chaque point suit ses os", faux == 0, str(faux))


func _pieces() -> void:
	titre("Une pièce pour chaque choix")
	var P := _toutes()
	var D: Dictionary = Donnees.apparence
	var manque := []
	for paire in [["coiffures", "cheveux", [0, 9]], ["barbes", "barbe", [0, 3]], ["sourcils", "sourcils", [0]]]:
		for i in (D[paire[0]] as Array).size():
			if not i in paire[2] and not P.has("%s_%d" % [paire[1], i]):
				manque.append("%s_%d" % [paire[1], i])
	for p in ["tete", "torse", "jambes", "pieds", "ceinture"]:
		for o in D.vetements[p]:
			if o != "" and (not P.has(CorpsUniversel.forme_de(o) if CorpsAleas.neuf() else o) or not Donnees.corps3d.habits.has(o)):
				manque.append(o)
	ok("Coiffures, barbes, sourcils, vêtements : rien ne manque", manque.is_empty(), str(manque))
	ok("Autant de visages que de noms", Donnees.corps3d.visages.size() == D.visages.size())
	var vides := []
	for c in (D.coiffures as Array).size():
		for s in ["m", "f"]:
			if forme({"cheveux": c, "sexe": s}).is_empty():
				vides.append(c)
	ok("Toutes les coiffures se composent", vides.is_empty())


func _reglages() -> void:
	titre("Visage et silhouette")
	var base := sommets(forme())
	var sans := []
	for d in Donnees.corps3d.reglages:
		for v in [-1.0, 1.0]:
			for s in ["m", "f"]:
				var ref: PackedVector3Array = base if s == "m" else sommets(forme({"sexe": "f"}))
				var q := sommets(forme({"sexe": s, "reglages": Apparence.ecrire_reglages({d.cle: v})}))
				var e := 0.0
				for i in range(0, mini(q.size(), ref.size()), 3):
					e = maxf(e, q[i].distance_to(ref[i]))
				if e < 0.0015 or e > 0.12:
					sans.append("%s %s %.0f : %.1f mm" % [d.cle, s, v, e * 1000.0])
	ok("Chaque curseur change quelque chose, sans rien déformer", sans.is_empty(), str(sans))
	var larg := func(f: Dictionary) -> float:
		var l := 0.0
		for p in sommets(f):
			if absf(p.y - lerpf(f.bas, f.haut, 0.59)) < 0.05 and absf(p.x) < 0.3:
				l = maxf(l, absf(p.x))
		return l
	ok("Maigre < ordinaire < fort", larg.call(forme({"morpho": 0})) < larg.call(forme()) and larg.call(forme()) < larg.call(forme({"morpho": 2})), "%.3f %.3f %.3f" % [larg.call(forme({"morpho": 0})), larg.call(forme()), larg.call(forme({"morpho": 2}))])
	ok("Calvitie : des mèches en moins", triangles(forme({}, {"calvitie": 3}), "tete") < triangles(forme(), "tete"))


func _codes() -> void:
	titre("Le code d'apparence")
	var a := Apparence.defaut()
	ok("Au milieu, rien ne s'ajoute au code", Apparence.encoder(a).length() == Apparence.LONGUEUR)
	a.reglages = Apparence.ecrire_reglages({"nez_long": 0.7, "cou": -1.0})
	var c := Apparence.encoder(a)
	var l := Apparence.lire_reglages(Apparence.decoder(c))
	ok("On relit les réglages", l.size() == 2 and is_equal_approx(l.nez_long, 0.7) and is_equal_approx(l.cou, -1.0), str(l))
	ok("Trop long ou hors bornes : refusé", not Apparence.est(c + "zz") and not Apparence.est(Apparence.encoder(Apparence.defaut()) + "z"))
	var v := Apparence.valider({"reglages": "zz!!" + "i".repeat(80)})
	ok("Un client qui triche retombe dans les bornes", Apparence.est(Apparence.encoder(v)), v.reglages)
	var h1 := Apparence.habiller("voyageur", "Aubin")
	ok("Un PNJ garde toujours la même tête", h1 == Apparence.habiller("voyageur", "Aubin") and h1 != Apparence.habiller("voyageur", "Gautier"))


func _habits() -> void:
	titre("Les habits")
	var nu := triangles(forme())
	var T := {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes"}
	var vetu := forme({}, {"tenue": T})
	# le même habillé, sans rien cacher
	var tout := nu
	for o in T.values():
		tout += (_toutes()[o].lods[0][0] as PackedInt32Array).size() / 3
	ok("Ce qui est sous l'habit n'est pas dessiné", triangles(vetu) < tout - 1200, "%d au lieu de %d" % [triangles(vetu), tout])
	var lourd := 0
	for t in Donnees.apparence.vetements.torse:
		for te in Donnees.apparence.vetements.tete:
			var f := forme({"cheveux": 6, "barbe": 5}, {"tenue": T.merged({"torse": t, "tete": te, "ceinture": "Item_Out_Ceinture"}, true)})
			lourd = maxi(lourd, triangles(f) + triangles(f, "tete"))
	var plafond := 19000 if CorpsAleas.neuf() else 15000
	ok("Jamais plus de %d triangles, habillé" % plafond, lourd < plafond, str(lourd))
	ok("Une capuche cache la coiffure", triangles(forme({"cheveux": 4}, {"tenue": {"tete": "Item_Vet_CapucheVeilleur"}}), "tete") < triangles(forme({"cheveux": 4}), "tete"))
	var c1: PackedColorArray = forme({}, {"tenue": T, "teintes": [1, 0]}).corps.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var c2: PackedColorArray = vetu.corps.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	ok("La teinture change la couleur", c1.size() == c2.size() and c1 != c2)


## Les pièces de l'homme, par nom.
func _toutes() -> Dictionary:
	if not CorpsAleas.neuf():
		CorpsAleas._lire()
		return CorpsAleas._D.pieces
	CorpsUniversel._lire()
	var r := {}
	for k in CorpsUniversel._D.pieces:
		if not str(k).ends_with("|f"):
			r[str(k).trim_suffix("|m")] = CorpsUniversel._D.pieces[k]
	return r


func _universel() -> void:
	titre("Propre au corps universel")
	var manque := []
	for p in ["tete", "torse", "jambes", "pieds", "ceinture"]:
		for o in Donnees.apparence.vetements[p]:
			for s in ["m", "f"]:
				if o != "" and CorpsUniversel.piece(CorpsUniversel.forme_de(o), s).is_empty():
					manque.append([o, s])
	ok("Chaque habit existe pour les deux sexes", manque.is_empty(), str(manque))
	# le corps du pack est celui d'un super-héros : le nôtre est plus étroit, et on choisit entre deux bâtis
	var ep := func(r: Dictionary) -> float:
		var j: Array = CorpsUniversel._calculer(Apparence.decoder(Apparence.encoder(Apparence.defaut("m").merged({"reglages": Apparence.ecrire_reglages(r)}, true)))).joints
		return 2.0 * (j[CorpsUniversel._D.os.find("upperarm_l")] as Vector3).x
	var pack := 2.0 * (CorpsUniversel._D.joints.m[CorpsUniversel._D.os.find("upperarm_l")] as Vector3).x
	var B := Apparence.batis("m")
	ok("Deux bâtis d'homme : solide, élancé", B.size() == 2 and ep.call(B[0].reglages) < pack - 0.02 and ep.call(B[1].reglages) < ep.call(B[0].reglages) - 0.01, "%.3f au lieu de %.3f, et %.3f" % [ep.call(B[0].reglages), pack, ep.call(B[1].reglages)])
	ok("Un curseur ramène la carrure d'avant", ep.call({"carrure": 0.5}) > pack - 0.005, "%.3f" % ep.call({"carrure": 0.5}))
	var larges := {}
	for i in 60:
		var h := Apparence.decoder(Apparence.habiller("villageois", "Essai %d" % i))
		if h.sexe == "m":
			larges["solide" if float(Apparence.lire_reglages(h).get("carrure", 0.0)) > -0.3 else "élancé"] = int(larges.get("solide" if float(Apparence.lire_reglages(h).get("carrure", 0.0)) > -0.3 else "élancé", 0)) + 1
	ok("Les habitants ont l'un ou l'autre", larges.size() == 2 and larges.values().min() > 10, str(larges))
	ok("Le squelette est celui des animations de Quaternius", ["pelvis", "spine_01", "upperarm_l", "thigh_r", "Head"].all(func(n): return n in CorpsUniversel._D.os))
	var couches := {}
	for c in forme().corps.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		couches[roundi(c.a * 255.0 / 16.0)] = true
	ok("Homme nu : sa peau et son visage", couches.keys().all(func(k): return k in [0, 2]) and couches.size() == 2, str(couches.keys()))
	# la peau ne traverse pas la poitrine ni les épaules des tenues du kit
	var trous := []
	for t in ["Item_Vet_TuniqueToile", "Item_Vet_Pourpoint", "Item_Vet_TuniqueVeilleur"]:
		for s in ["m", "f"]:
			var p := CorpsUniversel.piece("corps", s)
			var bit: int = 1 << CorpsUniversel._D.habits.find(t)
			var n := 0
			var vus := 0
			for i in p.n:
				var q: Vector3 = p[s][i]
				if q.y > 1.12 and q.y < 1.34 and absf(q.x) < 0.14:
					n += 1
					vus += 1 if (int(p.couv[i]) & bit) == 0 else 0
			if vus > n / 20 or n < 100:
				trous.append([t, s, vus, n])
	ok("Le buste est bien caché sous les tenues", trous.is_empty(), str(trous))
	var chauve := Apparence.defaut("m")
	chauve.cheveux = 1
	chauve.calvitie = 3
	ok("Un crâne dégarni garde une couronne", CorpsUniversel._pieces(chauve).any(func(x): return x[0] == "cheveux_10"))


func _personnage() -> void:
	titre("Le personnage")
	var p := Personnage.creer(Apparence.encoder(Apparence.defaut("f"), {}), "Aude")
	add_child(p)
	ok("Le squelette du jeu l'anime", p._sq != null and p._sq.aleas and not (p._pieces[0][0] as Node3D).visible)
	var avant := p._sq
	p.changer_skin(Apparence.encoder(Apparence.defaut("f"), {"tenue": {"torse": "Item_Vet_Robe"}}))
	ok("S'habiller ne refait pas le squelette", p._sq == avant)
	for k in 40:
		p._animer(0.05)
	var tete: Vector3 = p._sq._S * p._sq.sq.get_bone_global_pose(p._sq._os.tete).origin
	var pied: Vector3 = p._sq._S * p._sq.sq.get_bone_global_pose(p._sq._os.pied_d).origin
	ok("Debout, la tête en haut", tete.y > 1.3 and pied.y < 0.25, "%.2f, %.2f" % [tete.y, pied.y])
	p.montrer_tete(false)
	ok("Vu par ses yeux, pas de cheveux devant", (p._sq.sq.get_node("tete") as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	p.queue_free()
	var t := Time.get_ticks_usec()
	for k in 10:
		CorpsAleas.composer(Apparence.decoder(Apparence.habiller("voyageur", "Essai %d" % k)))
	var ms := (Time.get_ticks_usec() - t) / 10000.0
	ok("Un corps se compose en moins de 150 ms", ms < 150.0, "%.0f ms" % ms)
