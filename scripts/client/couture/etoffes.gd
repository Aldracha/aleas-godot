class_name Etoffes
extends RefCounted
## Du patron au vêtement visible (couture, 1er janvier) : Tailleur donne les formes, Garnitures les bords et les ornements ; ici on les
## range par matière (une surface par étoffe, par bord, et une pour tous les ornements), on fait leurs niveaux de détail, et on leur
## donne leur matière. `composer` tourne sur un autre fil ; `poser` sur le fil principal.

const DOSSIER := "res://personnages/couture/"
static var _images := {}
static var _mats := {}


## {surfaces: [{a (tableaux), lods, quoi, pat…}], couvert, cache_y}
static func composer(pat: Dictionary, s: String, v: PackedVector3Array, joints: Array, autre := {}) -> Dictionary:
	var F := Patrons.forme(pat)
	var bords: Dictionary = pat.get("bords", {})
	var larg := func(b: Dictionary) -> float:
		var l: Array = Donnees.couture.bords[b.g].larg
		return lerpf(l[0], l[1], float(b.l))
	if bords.has("ourlet") and str(bords.ourlet.g) in ["volant", "dentelle", "franges"]:
		autre = autre.duplicate()
		autre.ourlet = float(larg.call(bords.ourlet))
	var T := Tailleur.tailler(pat, s, v, joints, autre)
	var ep := Tailleur.epaisseur(F)
	var tas := {}                                          # clé -> Tas
	var infos := {}
	var dans := func(cle: String, info: Dictionary) -> Garnitures.Tas:
		if not tas.has(cle):
			tas[cle] = Garnitures.Tas.new()
			infos[cle] = info
		return tas[cle]
	var tissu := func(k: int) -> Garnitures.Tas: return dans.call("t%d" % k, {"quoi": "tissu", "t": k})
	var mi := Patrons.zone(pat, "mi")
	var orne := Garnitures.Tas.new()
	var larges := {}
	# ------------------------------ les bords, sur les formes entières
	for pc in T.pieces:
		var z: int = maxi(0, Patrons.zone(pat, pc.zone))
		for lieu in pc.p.bords:
			if (pc.p.bords[lieu] as Array).is_empty() or lieu in ["emmanchure", "bas", "milieu"]:
				continue
			if lieu == "taille" and T.pieces.any(func(x): return x.zone == "jupe"):
				pass                                       # cousu à la jupe : pas d'épaisseur à montrer
			else:
				for b in Garnitures.ourlet(pc.p, lieu, ep):
					(tissu.call(z) as Garnitures.Tas).ajouter(b, Color(0, 0, 0))
			var nom: String = "ourlet" if lieu == "fente" else lieu
			if lieu == "taille" and not bords.has("taille") and bords.has("ourlet") and not T.pieces.any(func(x): return x.zone == "jupe"):
				nom = "ourlet"                             # un haut qui s'arrête à la taille : son bas, c'est là
			if not bords.has(nom):
				continue
			var b: Dictionary = bords[nom]
			var w: float = larg.call(b)
			var cle := "b:" + nom
			larges[nom] = w
			match str(b.g):
				"galon":
					var l := Garnitures.longer(pc.p, lieu, w, func(u: Vector2) -> float: return 0.0022 + 0.0012 * sin(clampf(u.y, 0, 1) * PI))
					if l:
						(dans.call(cle, {"quoi": "galon", "b": b, "large": w}) as Garnitures.Tas).ajouter(l, Color.WHITE)
				"dentelle":
					if lieu == "encolure":                 # rabattue sur les épaules
						var l := Garnitures.longer(pc.p, lieu, w, func(u: Vector2) -> float: return 0.004 + 0.006 * u.y)
						if l:
							(dans.call(cle, {"quoi": "dentelle", "b": b, "large": w}) as Garnitures.Tas).ajouter(l, Color.WHITE)
					elif lieu != "fente":
						for l in Garnitures.depasser(pc.p, lieu, w, "dentelle", lieu):
							(dans.call(cle, {"quoi": "dentelle", "b": b, "large": w}) as Garnitures.Tas).ajouter(l, Color.WHITE)
				"franges":
					if lieu != "fente":
						for l in Garnitures.depasser(pc.p, lieu, w, "franges", lieu):
							(dans.call(cle, {"quoi": "franges", "b": b, "large": w}) as Garnitures.Tas).ajouter(l, Color.WHITE)
				"volant":
					if lieu == "encolure":
						var l0: Array = Garnitures.suivre(pc.p, lieu, 0.02)
						var nb := maxf(8.0, roundf((float(l0[0].long) if not l0.is_empty() else 0.8) / 0.045))
						var lg: float = l0[0].long if not l0.is_empty() else 0.8
						var l := Garnitures.longer(pc.p, lieu, w, func(u: Vector2) -> float: return 0.006 + u.y * w * 0.16 * (1.0 + sin(TAU * nb * u.x / lg)))
						if l:
							for i in l.uv.size():
								l.uv[i].y *= w
							l.n = ToileCorps.normales(l.p, l.tri)
							(tissu.call(int(b.t)) as Garnitures.Tas).ajouter(l, Color(0, 0, 0))
					elif lieu != "fente":
						for l in Garnitures.depasser(pc.p, lieu, w, "volant", lieu):
							(tissu.call(int(b.t)) as Garnitures.Tas).ajouter(l, Color(0, 0, 0))
				"col":
					for l in Garnitures.depasser(pc.p, lieu, w, "col", lieu):
						(tissu.call(int(b.t)) as Garnitures.Tas).ajouter(l, Color(0, 0, 0))
				"fourrure":
					for l in Garnitures.bourrelet(pc.p, lieu, w):
						(dans.call(cle, {"quoi": "fourrure", "b": b, "large": w * 2.6}) as Garnitures.Tas).ajouter(l, Color.WHITE)
	# ------------------------------ les ornements
	for o in pat.get("orne", []):
		_orner(pat, o, T.pieces, larges, orne)
	if str(F.get("encolure", "")) == "lacee":
		_lacet(T, orne, pat)
	# ------------------------------ les étoffes ; mi-parti : coupé au milieu
	for pc in T.pieces:
		var z: int = maxi(0, Patrons.zone(pat, pc.zone))
		var marque := Color(1, 0, 0) if pc.zone == "corps" and pat.genre == "haut" else Color(0, 0, 0)
		if mi < 0:
			(tissu.call(z) as Garnitures.Tas).ajouter(pc.p, marque)
		elif pc.has("cote"):
			(tissu.call(z if int(pc.cote) > 0 else mi) as Garnitures.Tas).ajouter(pc.p, marque)
		else:
			for c in [1.0, -1.0]:
				var q := Tailleur._copie(pc.p)
				q.bords = {}
				var f := PackedFloat32Array()
				for i in q.p.size():
					f.append(q.p[i].x * c + 0.00003)
				q.couper(f, "milieu")
				q.tasser()
				(tissu.call(z if c > 0.0 else mi) as Garnitures.Tas).ajouter(q, marque)
	var R := {"surfaces": [], "couvert": T.couvert, "cache_y": T.cache_y, "haut_y": T.rep.taille, "P": PackedVector3Array()}
	var R_: Dictionary = T.rep
	for cle in tas:
		if (tas[cle] as Garnitures.Tas).ix.is_empty():
			continue
		var a: Array = (tas[cle] as Garnitures.Tas).tableaux()
		R.surfaces.append({"a": a, "lods": _lods(a) if infos[cle].quoi == "tissu" else {}, "info": infos[cle]})
	if not orne.ix.is_empty():
		R.surfaces.append({"a": orne.tableaux(), "lods": {}, "info": {"quoi": "orne"}})
	R.torse = float((R_.cou as Vector3).y) - float(R_.taille)
	# la largeur de la jupe, tous les 5 cm : les mains passent à côté, pas au travers
	var cotes := PackedFloat32Array()
	cotes.resize(30)
	for pc in T.pieces:
		R.P.append_array(pc.p.p)
		if pc.zone == "jupe":
			R.baleines = pc.p.baleines
			for q in pc.p.p:
				var k := int(q.y / 0.05)
				if k >= 0 and k < 30 and absf(q.z - float(R_.zc)) < 0.12:
					cotes[k] = maxf(cotes[k], absf(q.x))
	R.cotes = cotes
	if pat.has("_e"):
		R.pieces = T.pieces
	if pat.has("_dessus"):                                # ESSAI : un deuxième vêtement par-dessus
		var t1 := Time.get_ticks_msec()
		var dessus := Patrons.valider(pat._dessus)
		var R2 := composer(dessus, s, v, joints, autre.merged({"couche": 0.011, "env": R.P}, true))
		for x in R2.surfaces:
			x.pat = dessus
			R.surfaces.append(x)
		print("par-dessus : ", Time.get_ticks_msec() - t1, " ms")
	return R


static func _lods(a: Array) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(25.0, 60.0, [])
	var r := {}
	for l in im.get_surface_lod_count(0):
		r[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
	return r


# ================================================================ ornements
static func _teintes(o: Dictionary) -> Array:
	var O: Dictionary = Donnees.couture.ornements[o.o]
	var c: Color
	var mat := Vector2(0.0, 0.75)
	if typeof(O.couleurs) == TYPE_STRING:
		c = Patrons.couleur("soie", o.c)
		mat = Vector2(0.7, 0.35) if o.c.has("fil") else Vector2(0.0, 0.5)
	else:
		c = Color(str(O.couleurs[int(o.c)][1]))
		if O.get("metal", false):
			mat = Vector2(0.85, 0.32)
		elif O.get("brillant", false):
			mat = Vector2(0.0, 0.12)
	var monture := Color("e6b84a")
	if str(o.o) in ["gland", "rosette"]:
		monture = c.lightened(0.35)
	return [[c, monture, c.darkened(0.7)], mat, Vector2(0.85, 0.32) if str(o.o) in ["pierre", "goutte"] else mat]


static func _orner(pat: Dictionary, o: Dictionary, pieces: Array, larges: Dictionary, t: Garnitures.Tas) -> void:
	var O: Dictionary = Donnees.couture.ornements[o.o]
	var tm := _teintes(o)
	var taille: float = float(O.taille) * float(o.e)
	if o.has("bord"):
		for pc in pieces:
			var lieu := str(o.bord)
			if not pc.p.bords.has(lieu):
				if lieu == "ourlet" and pc.p.bords.has("taille") and not pieces.any(func(x): return x.zone == "jupe"):
					lieu = "taille"
				else:
					continue
			var g: Dictionary = pat.get("bords", {}).get(str(o.bord), {})
			for l in Garnitures.suivre(pc.p, lieu, maxf(float(o.pas), taille * 1.2)):
				var n: int = l.pts.size() - (1 if l.ferme else 0)
				for i in n:
					var e: Dictionary = l.pts[i]
					var d: Vector3 = e.d
					var dedans := taille * 1.3
					if str(g.get("g", "")) == "galon":
						dedans = float(larges.get(o.bord, 0.03)) * 0.5
					elif O.get("pend", false):
						dedans = 0.0
					var p: Vector3 = e.p - d * dedans + e.n * (0.0035 if g.get("g", "") == "galon" else 0.0012)
					var haut := Vector3.UP if O.get("pend", false) or lieu in ["taille", "ceinture"] else -d * signf((-d).y + 0.001)
					var i4: int = (e.a if float(e.k) < 0.5 else e.b) * 4
					Garnitures.poser(t, str(o.o), p, e.n, haut, taille, 0.0, tm[0], tm[1], tm[2], [pc.p.os[i4], pc.p.os[i4 + 1], pc.p.os[i4 + 2], pc.p.os[i4 + 3]], [pc.p.w[i4], pc.p.w[i4 + 1], pc.p.w[i4 + 2], pc.p.w[i4 + 3]])
		return
	for pc in pieces:
		if pc.zone != o.z or (pc.has("cote") and int(pc.cote) != int(o.get("k", 1))):
			continue
		var lieux := []
		if o.has("ligne"):
			var a0 := -1.0
			var a1 := -1.0
			for k in 61:
				var h := k / 60.0
				if not Garnitures.endroit(pc, float(o.a), h).is_empty():
					if a0 < 0.0:
						a0 = h
					a1 = h
			if a0 < 0.0:
				continue
			var marge := (a1 - a0) * 0.5 / int(o.ligne)
			for k in int(o.ligne):
				lieux.append(lerpf(a0 + marge * 0.5, a1 - marge * 0.5, float(k) / (int(o.ligne) - 1)))
		else:
			lieux.append(float(o.h))
		for h in lieux:
			var e := Garnitures.endroit(pc, float(o.a), h)
			if not e.is_empty():
				Garnitures.poser(t, str(o.o), e.p + e.n * (0.0012 + (taille * 0.16 if str(o.o) in ["rosette", "noeud", "plume", "medaille"] else 0.0)), e.n, Vector3.UP, taille, float(o.get("r", 0)), tm[0], tm[1], tm[2], e.os, e.w)


## L'encolure fendue : un lacet qui croise, et ses deux bouts qui pendent.
static func _lacet(T: Dictionary, t: Garnitures.Tas, pat: Dictionary) -> void:
	var pc: Dictionary = T.pieces[0]
	var F := Patrons.forme(pat)
	var cou: Vector3 = T.rep.cou
	var torse := cou.y - float(T.rep.taille)
	var fin := (0.06 + float(F.prof) * 0.24 - 0.012) / torse
	var n := maxi(2, roundi(fin * torse / 0.032))
	var b: Dictionary = pat.tissus[clampi(Patrons.zone(pat, "doublure"), 0, 2)] if Patrons.zone(pat, "doublure") >= 0 else pat.tissus[0]
	var c := Patrons.couleur(str(b.m), b.c).darkened(0.35)
	var av := []
	for k in n + 1:
		var h := lerpf(0.30 * fin, fin, float(k) / n)
		var l := 0.034 * (1.0 - float(k) / n) + 0.012
		var ici := []
		for s in [-1.0, 1.0]:
			var z := 0.09
			ici.append(Garnitures.endroit(pc, atan2(l * s, z), h))
		if ici[0].is_empty() or ici[1].is_empty():
			continue
		for s in 2:
			Garnitures.poser(t, "perle", ici[s].p, ici[s].n, Vector3.UP, 0.0035, 0.0, [c.darkened(0.4), c, c], Vector2(0, 0.6), Vector2(0, 0.6), ici[s].os, ici[s].w)
		if not av.is_empty():
			_corde(t, av[0], ici[1], c)
			_corde(t, av[1], ici[0], c)
		av = ici


static func _corde(t: Garnitures.Tas, a: Dictionary, b: Dictionary, c: Color) -> void:
	var p: Vector3 = a.p + a.n * 0.004
	var q: Vector3 = b.p + b.n * 0.004
	var d := (q - p).normalized()
	var n: Vector3 = (a.n + b.n).normalized()
	var l := d.cross(n).normalized()
	var base := t.v.size()
	for e in [[p, a], [q, b]]:
		for k in 5:
			var an := TAU * k / 4.0
			var r := l * cos(an) + n * sin(an)
			t.v.append(e[0] + r * 0.0022)
			t.n.append(r)
			t.c.append(c)
			t.uv.append(Vector2(0, 0.8))
			for z in 4:
				t.os.append(e[1].os[z])
				t.w.append(e[1].w[z])
	for k in 4:
		var i := base + k
		t.ix.append_array([i, i + 5, i + 1, i + 1, i + 5, i + 6])


# ================================================================ les matières
## Une image d'un motif : fournie avec le jeu, ajoutée par le joueur (Motifs), ou reçue d'un autre.
static func image(nom: String) -> Texture2D:
	if nom.begins_with("p:"):
		return Patrons.motifs_perso.get(nom, {}).get("tex")
	if not _images.has(nom):
		var c := DOSSIER + nom + ".png"
		_images[nom] = load(c) if ResourceLoader.exists(c) else null
	return _images[nom]


static func _fils(l: Array) -> Vector3:
	return Vector3(1.0 if l.size() > 0 and l[0].has("fil") else 0.0, 1.0 if l.size() > 1 and l[1].has("fil") else 0.0, 1.0 if l.size() > 2 and l[2].has("fil") else 0.0)


static func matiere(pat: Dictionary, info: Dictionary, torse: float) -> Material:
	var cle := JSON.stringify([info, pat.tissus, pat.get("embleme", {}), Patrons.zone(pat, "doublure"), Patrons.zone(pat, "corps"), Patrons.zone(pat, "mi"), snappedf(torse, 0.01)]) if info.quoi != "orne" else "orne"
	if _mats.has(cle):
		return _mats[cle]
	if _mats.size() > 300:
		_mats.clear()
	var m := ShaderMaterial.new()
	match str(info.quoi):
		"orne":
			m.shader = load(DOSSIER + "ornement.gdshader")
		"tissu":
			m.shader = load(DOSSIER + "etoffe.gdshader")
			var t: Dictionary = pat.tissus[int(info.t)]
			var M: Dictionary = Donnees.couture.matieres[t.m]
			var fond := Patrons.couleur(str(t.m), t.c)
			m.set_shader_parameter("fond", fond)
			m.set_shader_parameter("etoffe", image("etoffes/" + str(t.m)))
			m.set_shader_parameter("grain", 1.0 / float(M.grain_m))
			m.set_shader_parameter("metal", 1.0 if t.c.has("fil") else 0.0)
			m.set_shader_parameter("lustre", {"velours": 0.75, "laine": 0.18, "soie": 0.25, "fourrure": 0.5}.get(t.m, 0.0))
			m.set_shader_parameter("eclat", {"soie": 0.55, "cuir": 0.45, "brocart": 0.5, "velours": 0.15, "laine": 0.15}.get(t.m, 0.3))
			var d := Patrons.zone(pat, "doublure")
			m.set_shader_parameter("envers", Patrons.couleur(str(pat.tissus[d].m), pat.tissus[d].c).lightened(0.15) if d >= 0 else fond)
			if t.has("motif"):
				var def := Patrons.motif(str(t.motif.id))
				var tex := image(str(t.motif.id) if str(t.motif.id).begins_with("p:") else "motifs/" + str(t.motif.id))
				if tex:
					m.set_shader_parameter("motif", tex)
					m.set_shader_parameter("pose", Vector4(1.0 / (float(def.taille_m) * float(t.motif.t)), deg_to_rad(float(t.motif.rot)), 0, 0))
					m.set_shader_parameter("fil", _fils(t.motif.c))
					for k in (t.motif.c as Array).size():
						m.set_shader_parameter("m%d" % (k + 1), Patrons.couleur(str(t.m), t.motif.c[k]))
			if pat.has("embleme"):
				var e: Dictionary = pat.embleme
				m.set_shader_parameter("embleme", image("motifs/embleme_" + str(e.id)))
				m.set_shader_parameter("eou", Vector2(torse * float(e.h), float(e.e)))
				m.set_shader_parameter("efil", _fils(e.c))
				for k in 3:
					m.set_shader_parameter("e%d" % (k + 1), Patrons.couleur("laine", e.c[k]))
		_:
			m.shader = load(DOSSIER + "bord.gdshader")
			var b: Dictionary = info.b
			var t: Dictionary = pat.tissus[clampi(int(b.t), 0, pat.tissus.size() - 1)]
			m.set_shader_parameter("genre", {"galon": 0, "dentelle": 1, "franges": 2, "fourrure": 3}[info.quoi])
			m.set_shader_parameter("large", float(info.large))
			m.set_shader_parameter("fond", Patrons.couleur(str(t.m), t.c))
			m.set_shader_parameter("metal", 1.0 if t.c.has("fil") else 0.0)
			m.set_shader_parameter("etoffe", image("etoffes/" + ("fourrure" if info.quoi == "fourrure" else "soie")))
			if info.quoi == "galon" and str(b.motif) != "uni":
				m.set_shader_parameter("motif", image("motifs/galon_" + str(b.motif)))
				m.set_shader_parameter("fil", _fils(b.c))
				for k in (b.c as Array).size():
					m.set_shader_parameter("m%d" % (k + 1), Patrons.couleur("soie", b.c[k]))
			elif info.quoi == "dentelle":
				m.set_shader_parameter("motif", image("motifs/dentelle_%d" % int(b.n)))
				m.set_shader_parameter("fond", Patrons.couleur("lin", b.c[0]))
				m.set_shader_parameter("metal", 1.0 if b.c[0].has("fil") else 0.0)
			elif info.quoi == "fourrure":
				m.set_shader_parameter("fond", Patrons.couleur("fourrure", t.c) if t.m == "fourrure" else Color("e4dccb") * Patrons.couleur("laine", t.c))
	_mats[cle] = m
	return m


## Ajoute les surfaces d'un vêtement composé à un maillage.
static func poser(am: ArrayMesh, R: Dictionary, pat: Dictionary) -> void:
	for s in R.surfaces:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.a, [], s.lods)
		am.surface_set_material(am.get_surface_count() - 1, matiere(s.get("pat", pat), s.info, float(R.torse)))
