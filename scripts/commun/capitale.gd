class_name Capitale
extends RefCounted
## Capitale fortifiée (nuit de Noël) — géométrie commune au serveur (qui fait foi) et au client (prédiction, affichage).
## Données : donnees/capitale.json (outils/generer_capitale.py). Doc : docs/capitale.md
##
## - Enceinte : polygone (axe du mur) de « cotes » sommets ; mur de « epaisseur » m ; une tour à chaque sommet, deux
##   tours qui encadrent chaque porte. Portes : « portes » [{nom, cote, exterieur, interieur}], ou « porte » (côté 0).
## - Au sol (étage 0), les faces du mur et les tours arrêtent (Batiments.murs_fixes) ; la porte laisse passer.
## - Chemin de ronde : étage « etage_ronde », à « sommet » m ; on y monte par les rampes (escaliers de pierre adossés
##   au mur, côté ville) ; on ne marche que sur le mur et le haut des tours (Batiments.surfaces).
## - Carte « val » (29/12) : les escaliers longent le mur et arrivent sur un palier (« palier ») ; monuments (clocher,
##   puits) ; ponts ; rues (« voies ») ; maisons à angle libre (« a ») avec leur parcelle (« bornes »).
## - Bâtiments de la ville : posés par le serveur au démarrage (identifiants à partir de id_premier_batiment), jamais
##   sauvegardés ; les arbres et rochers qui les gênent sont retirés du monde (ici, à l'identique des deux côtés).

const ID_RAMPE := -10       # identifiant des rampes et surfaces des remparts dans Batiments


static func D() -> Dictionary:
	return Donnees.capitale


static func centre() -> Vector2:
	return Vector2(float(D().centre[0]), float(D().centre[1]))


static func sommets() -> PackedVector2Array:
	var p := PackedVector2Array()
	for s in D().sommets:
		p.append(Vector2(float(s[0]), float(s[1])))
	return p


## Polygone décalé de `d` mètres vers l'extérieur (d < 0 : vers l'intérieur), sommet par sommet (onglets).
static func decale(d: float) -> PackedVector2Array:
	var p := sommets()
	var n := p.size()
	var c := centre()
	var res := PackedVector2Array()
	for k in n:
		var a := p[(k - 1 + n) % n]
		var b := p[k]
		var e := p[(k + 1) % n]
		var n1 := _normale_ext(a, b, c)
		var n2 := _normale_ext(b, e, c)
		var bis := (n1 + n2).normalized()
		res.append(b + bis * (d / bis.dot(n1)))
	return res


static func _normale_ext(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var t := (b - a).normalized()
	var nrm := Vector2(-t.y, t.x)
	return nrm if nrm.dot((a + b) * 0.5 - c) > 0.0 else -nrm


## Les portes de la ville : [{nom, cote, i: point à l'intérieur, e: point à l'extérieur}].
static func portes() -> Array:
	var l: Array = D().get("portes", [])
	if l.is_empty():
		l = [{"nom": "Porte", "cote": 0, "interieur": D().porte.interieur, "exterieur": D().porte.exterieur}]
	return l.map(func(p): return {"nom": p.nom, "cote": int(p.cote), "i": Vector2(float(p.interieur[0]), float(p.interieur[1])), "e": Vector2(float(p.exterieur[0]), float(p.exterieur[1]))})


## La porte la plus proche.
static func porte_proche(p: Vector2) -> Dictionary:
	var l := portes()
	l.sort_custom(func(a, b): return p.distance_to(a.e) < p.distance_to(b.e))
	return l[0]


## Tours : [{c: Vector2, r}] — une à chaque sommet, deux à chaque porte.
static func tours() -> Array:
	var res := []
	var r: float = float(D().tour_rayon)
	var p := sommets()
	var n := p.size()
	for k in n:
		# « entrees » : directions par où le chemin de ronde arrive sur la tour (ouvertures du parapet)
		res.append({"c": p[k], "r": r, "toit": false,
			"entrees": [(p[(k - 1 + n) % n] - p[k]).normalized(), (p[(k + 1) % n] - p[k]).normalized()]})
	var ecart: float = float(D().largeur_porte) * 0.5 + r - 0.15
	for q in portes():
		var a: Vector2 = p[q.cote]
		var b: Vector2 = p[(q.cote + 1) % n]
		var t := (b - a).normalized()
		for sg in [-1.0, 1.0]:
			res.append({"c": (a + b) * 0.5 + t * sg * ecart, "r": r * 0.92, "toit": true, "entrees": [t, -t], "porte": q.cote})
	return res


## Palier en haut d'un escalier qui longe le mur (polygone), ou vide.
static func palier(k: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in D().rampes[k].get("palier", []):
		p.append(Vector2(float(q[0]), float(q[1])))
	return p


static func polygone_tour(t: Dictionary, retrait := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	var n: int = int(D().tour_cotes)
	for k in n:
		p.append(Vector2(t.c) + Vector2.from_angle(TAU * (k + 0.5) / n) * (float(t.r) - retrait))
	return p


## Les rampes (escaliers des remparts), au format de Batiments.rampes.
static func rampes() -> Array:
	var res := []
	for r in D().rampes:
		res.append({"centre": Vector2(float(r.centre[0]), float(r.centre[1])), "axe": Vector2(float(r.axe[0]), float(r.axe[1])),
			"long": float(r.long), "larg": float(r.larg), "y0": float(r.y0), "y1": float(D().sommet),
			"e0": 0, "e1": int(D().etage_ronde), "id": ID_RAMPE})
	return res


## Morceaux d'une face [a, b] privée des intervalles `trous` ([[centre, demi-largeur]] le long de la face).
static func _sans_trous(a: Vector2, b: Vector2, trous: Array) -> Array:
	var L := a.distance_to(b)
	var t := (b - a) / L
	var coupes := []
	for tr in trous:
		var u := (Vector2(tr[0]) - a).dot(t)
		coupes.append([u - float(tr[1]), u + float(tr[1])])
	coupes.sort_custom(func(x, y): return x[0] < y[0])
	var res := []
	var u0 := 0.0
	for c in coupes:
		if c[0] > u0:
			res.append([a + t * u0, a + t * minf(c[0], L)])
		u0 = maxf(u0, c[1])
	if u0 < L:
		res.append([a + t * u0, b])
	return res


## Installe l'enceinte dans un index de bâtiments (serveur et client) : murs fixes, chemin de ronde, rampes, portes,
## monuments et ponts, puis les grottes de la carte.
static func installer(bat: Batiments, monde: Monde = null) -> void:
	if D().is_empty():                     # une carte dessinée, sans ville
		bat.murs_fixes = {}
		bat.enceinte = PackedVector2Array()
		bat.portes = []
		Grottes.installer(bat)
		if Donnees.dessinee:
			Donnees.dessinee.installer(bat)
		bat.invalider()
		return
	var ep: float = float(D().epaisseur)
	var int_ := decale(-ep * 0.5)
	var ext := decale(ep * 0.5)
	var marche := decale(ep * 0.5 - float(D().parapet))
	var n := int_.size()
	var p := sommets()
	var rps := rampes()
	var segs := []
	var demi_porte: float = float(D().largeur_porte) * 0.5
	var cotes_porte := portes().map(func(q): return q.cote)
	for k in n:
		var trous_int := []
		var trous_ext := []
		if k in cotes_porte:
			var mi := (int_[k] + int_[(k + 1) % n]) * 0.5
			var me := (ext[k] + ext[(k + 1) % n]) * 0.5
			trous_int.append([mi, demi_porte])
			trous_ext.append([me, demi_porte])
			var t := (p[(k + 1) % n] - p[k]).normalized()
			for sg in [-1.0, 1.0]:
				segs.append([mi + t * sg * demi_porte, me + t * sg * demi_porte])      # jambages de la porte
		for i in rps.size():
			if not palier(i).is_empty():
				continue                      # l'escalier longe le mur : il ne le perce pas
			var r: Dictionary = rps[i]
			var haut: Vector2 = r.centre + r.axe * float(r.long) * 0.5
			var q := Geometry2D.get_closest_point_to_segment(haut, int_[k], int_[(k + 1) % n])
			if q.distance_to(haut) < ep:
				trous_int.append([q, float(r.larg) * 0.5])
		segs.append_array(_sans_trous(int_[k], int_[(k + 1) % n], trous_int))
		segs.append_array(_sans_trous(ext[k], ext[(k + 1) % n], trous_ext))
	for t in tours():
		var pt := polygone_tour(t)
		var k_p: int = t.get("porte", -1)
		for k in pt.size():
			var a := pt[k]
			var b := pt[(k + 1) % pt.size()]
			# la face intérieure des tours d'une porte n'arrête pas : on passe entre elles
			if k_p >= 0 and Geometry2D.segment_intersects_segment(a, b, (int_[k_p] + int_[(k_p + 1) % n]) * 0.5, (ext[k_p] + ext[(k_p + 1) % n]) * 0.5) != null:
				continue
			segs.append([a, b])
	for m in D().get("monuments", []):
		var c := Vector2(float(m.x), float(m.z))
		var cotes := 4 if m.type == "clocher" else 8
		var r: float = float(m.get("cote", 0.0)) * 0.5 * sqrt(2.0) if m.type == "clocher" else 0.95
		for k in cotes:
			segs.append([c + Vector2.from_angle(TAU * k / cotes + PI / cotes) * r, c + Vector2.from_angle(TAU * (k + 1) / cotes + PI / cotes) * r])
	for q in D().get("clotures", []):
		segs.append([Vector2(float(q.a[0]), float(q.a[1])), Vector2(float(q.b[0]), float(q.b[1]))])
	bat.surfaces = bat.surfaces.filter(func(s): return int(s.id) != ID_RAMPE)
	for q in D().get("ponts", []):
		var P: Dictionary = q
		var c := Vector2(float(P.x), float(P.z))
		var lo := float(P.long) * 0.5
		var la := float(P.larg) * 0.5
		bat.surfaces.append({"poly": PackedVector2Array([c + Vector2(-lo, -la), c + Vector2(lo, -la), c + Vector2(lo, la), c + Vector2(-lo, la)]), "etage": 0, "id": ID_RAMPE,
			"hauteur": func(x: float, _z: float) -> float: return hauteur_pont(P, x)})
		for sg in [-1.0, 1.0]:
			segs.append([c + Vector2(-lo, la * sg), c + Vector2(lo, la * sg)])
	var er: int = int(D().etage_ronde)
	var h: float = float(D().sommet)
	var haut_fixe := func(_x: float, _z: float) -> float: return h
	for k in n:
		var q := PackedVector2Array([int_[k], int_[(k + 1) % n], marche[(k + 1) % n], marche[k]])
		bat.surfaces.append({"poly": q, "etage": er, "hauteur": haut_fixe, "id": ID_RAMPE})
	for t in tours():
		bat.surfaces.append({"poly": polygone_tour(t, 0.45), "etage": er, "hauteur": haut_fixe, "id": ID_RAMPE})
	for i in rps.size():
		var pl := palier(i)
		if not pl.is_empty():
			bat.surfaces.append({"poly": pl, "etage": er, "hauteur": haut_fixe, "id": ID_RAMPE})
			var arrivee := Vector2(rps[i].centre) + Vector2(rps[i].axe) * float(rps[i].long) * 0.5
			for k in pl.size():
				if ((pl[k] + pl[(k + 1) % pl.size()]) * 0.5).distance_to(arrivee) > 0.7:
					segs.append([pl[k], pl[(k + 1) % pl.size()]])      # au sol, c'est un massif de pierre
	if monde != null:
		segs.append_array(DecorVille.obstacles(monde))       # étals, charrettes, réserves des cours
	bat.murs_fixes[0] = segs
	bat.rampes = bat.rampes.filter(func(r): return int(r.id) != ID_RAMPE)
	bat.rampes.append_array(rps)
	bat.enceinte = sommets()
	bat.portes = portes().map(func(q): return [q.i, q.e])
	Grottes.installer(bat)
	if Donnees.dessinee:                   # des retouches du val (mode créatif)
		Donnees.dessinee.installer(bat)
	bat.invalider()


## Tablier d'un pont en dos d'âne.
static func hauteur_pont(P: Dictionary, x: float) -> float:
	var u := clampf((x - float(P.x)) / (float(P.long) * 0.5), -1.0, 1.0)
	return float(P.y0) + float(P.fleche) * (1.0 - u * u)


## Sol fini en ville : dans une halle, on marche sur son pavé (un peu au-dessus de la rue).
static func sol(monde: Monde, x: float, z: float) -> float:
	if D().is_empty():
		return monde.hauteur(x, z)
	for b in D().batiments:
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var s := {"x": b.x, "z": b.z, "r": b.r, "a": b.get("a", 0.0), "w": P.w, "d": P.d}
		if Vector2(x - float(b.x), z - float(b.z)).length() < 12.0 and Batiments.distance(s, x, z) <= 0.0:
			return Batiments.base_y(monde, s)
	return monde.hauteur(x, z)


## Les arbres, rochers et buissons qui gênent la ville (mur, rampes, bâtiments) : retirés du monde au chargement.
static func filtrer_ressources(monde: Monde) -> void:
	var c := centre()
	var R: float = float(D().rayon)
	var ep: float = float(D().epaisseur)
	var p := sommets()
	var zones := []        # emprises des bâtiments
	for b in D().batiments:
		var P: Dictionary = Donnees.construction.plans[b.plan]
		zones.append({"x": b.x, "z": b.z, "r": b.r, "a": b.get("a", 0.0), "w": P.w, "d": P.d})
	var garde := []
	for r in monde.ressources:
		var q := Vector2(float(r[2]), float(r[3]))
		var d := q.distance_to(c)
		var gene := false
		if d < R + 8.0:
			for k in p.size():
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, p[k], p[(k + 1) % p.size()])) < ep + 3.5:
					gene = true
					break
			for z in zones:
				if Batiments.distance(z, q.x, q.y) < 1.5:
					gene = true
			for rp in rampes():
				var uv := Batiments.sur_rampe(rp, q)
				if absf(uv.x) < float(rp.long) * 0.5 + 4.0 and absf(uv.y) < float(rp.larg) * 0.5 + 2.0:
					gene = true
			for pt in portes():
				if q.distance_to(pt.e) < 6.0:
					gene = true
		if not gene:
			garde.append(r)
	monde.ressources = garde


## Les bâtiments de la ville, prêts à mettre dans les structures du serveur (modules bâtis, sans propriétaire).
static func batiments_ville(monde: Monde) -> Array:
	var res := Donnees.dessinee.batiments() if Donnees.dessinee else []
	if D().is_empty():
		return res
	var id: int = int(D().id_premier_batiment)
	for b in D().batiments:
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var r := int(b.r)
		var s := {"id": id, "type": "batiment", "plan": b.plan, "nom": b.nom, "x": float(b.x), "z": float(b.z), "r": r, "a": float(b.get("a", 0.0)),
			"angle": float(r) * PI * 0.5 + float(b.get("a", 0.0)), "w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)),
			"par": "la Capitale", "proprio": "", "contenu": {}, "lits": 0, "ville": true, "modules": []}
		s.base_y = Batiments.base_y(monde, s)
		for m in P.modules:
			var c := mitoyen(m, P, b.get("mit", []))
			c.f = Batiments.requis(c)
			c.m = true
			s.modules.append(c)
		res.append(s)
		id += 1
	return res


## Un module d'une maison collée à ses voisines par les côtés `cotes` (1 est, 3 ouest) : pas de fenêtre dans le mur
## mitoyen, et le toit s'arrête au mur (ni débord de rive, ni égout chez le voisin).
static func mitoyen(m: Dictionary, P: Dictionary, cotes: Array) -> Dictionary:
	var c: Dictionary = m.duplicate()
	if cotes.is_empty():
		return c
	var dm := Batiments.def(m.t)
	for x in cotes:
		var k := int(x)
		var au_bord: bool = int(m.i) == (int(P.w) - 1 if k == 1 else 0)
		if not au_bord:
			continue
		if dm.get("famille", "") == "mur" and int(m.get("c", -1)) == k and str(dm.get("ouverture", "")) == "fenetre":
			c.t = str(m.t).trim_suffix("_fenetre")
		elif dm.get("famille", "") == "toit":
			if (int(m.c) + 2) % 4 == k:
				c.e = 0                              # égout coupé au nu du mur
			elif c.has("b"):
				# rives : [gauche, droite] vues depuis l'égout
				var bords: Array = (c.b as Array).duplicate()
				bords[0 if [3, 0, 1, 2][int(m.c)] == k else 1] = 0.0
				c.b = bords
	return c


static func est_ville(s: Dictionary) -> bool:
	return s.get("ville", false) or int(s.get("id", 0)) >= int(D().get("id_premier_batiment", CarteCreation.BAT))


## Dans l'enceinte ?
static func dedans(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, sommets())


## Dans l'épaisseur du rempart ou d'une tour (avec la place d'un corps) : on n'y tombe pas.
static func dans_mur(p: Vector2) -> bool:
	if D().is_empty() or absf(p.distance_to(centre()) - float(D().rayon)) > 9.0:
		return false
	var ep: float = float(D().epaisseur)
	if Geometry2D.is_point_in_polygon(p, decale(ep * 0.5 + 0.4)) and not Geometry2D.is_point_in_polygon(p, decale(-ep * 0.5 - 0.4)):
		return true
	for t in tours():
		if p.distance_to(t.c) < float(t.r) + 0.4:
			return true
	return false


## Pour aller de `ici` à `cible` à pied : passer d'abord par la porte si l'enceinte les sépare (robots, villageois).
static func etape_porte(ici: Vector2, cible: Vector2) -> Vector2:
	if Donnees.capitale.is_empty():
		return cible
	var di := dedans(ici)
	if di == dedans(cible):
		return cible
	# la porte qui fait le trajet le plus court
	var mieux := {}
	var court := INF
	for q in portes():
		var l: float = ici.distance_to(q.i if di else q.e) + cible.distance_to(q.e if di else q.i)
		if l < court:
			court = l
			mieux = q
	var proche: Vector2 = mieux.i if di else mieux.e
	var loin: Vector2 = mieux.e if di else mieux.i
	# déjà devant la porte, de son côté : on la franchit (en restant dans l'axe)
	if ici.distance_to(proche) < 1.2 or (ici.distance_to(loin) < proche.distance_to(loin) + 0.3 and _dans_porte(ici)):
		return loin
	return proche


static func _dans_porte(p: Vector2) -> bool:
	for q in portes():
		if Geometry2D.get_closest_point_to_segment(p, q.i, q.e).distance_to(p) < float(D().largeur_porte) * 0.5 - 0.4:
			return true
	return false
