class_name Capitale
extends RefCounted
## Capitale fortifiée (nuit de Noël) — géométrie commune au serveur (qui fait foi) et au client (prédiction, affichage).
## Données : donnees/capitale.json (outils/generer_capitale.py). Doc : docs/capitale.md
##
## - Enceinte : polygone (axe du mur) de « cotes » sommets ; mur de « epaisseur » m ; une tour à chaque sommet, deux
##   tours qui encadrent la porte (côté 0, à l'est).
## - Au sol (étage 0), les faces du mur et les tours arrêtent (Batiments.murs_fixes) ; la porte laisse passer.
## - Chemin de ronde : étage « etage_ronde », à « sommet » m ; on y monte par les rampes (escaliers de pierre adossés
##   au mur, côté ville) ; on ne marche que sur le mur et le haut des tours (Batiments.surfaces).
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


## Tours : [{c: Vector2, r}] — une à chaque sommet, deux à la porte.
static func tours() -> Array:
	var res := []
	var r: float = float(D().tour_rayon)
	var p := sommets()
	var n := p.size()
	for k in n:
		# « entrees » : directions par où le chemin de ronde arrive sur la tour (ouvertures du parapet)
		res.append({"c": p[k], "r": r, "toit": false,
			"entrees": [(p[(k - 1 + n) % n] - p[k]).normalized(), (p[(k + 1) % n] - p[k]).normalized()]})
	var milieu := (p[0] + p[1]) * 0.5
	var t := (p[1] - p[0]).normalized()
	var ecart: float = float(D().largeur_porte) * 0.5 + r - 0.15
	for sg in [-1.0, 1.0]:
		res.append({"c": milieu + t * sg * ecart, "r": r * 0.92, "toit": true, "entrees": [t, -t]})
	return res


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


## Installe l'enceinte dans un index de bâtiments (serveur et client) : murs fixes, chemin de ronde, rampes, porte.
static func installer(bat: Batiments) -> void:
	var ep: float = float(D().epaisseur)
	var int_ := decale(-ep * 0.5)
	var ext := decale(ep * 0.5)
	var marche := decale(ep * 0.5 - float(D().parapet))
	var n := int_.size()
	var p := sommets()
	var rps := rampes()
	var segs := []
	var demi_porte: float = float(D().largeur_porte) * 0.5
	for k in n:
		var trous_int := []
		var trous_ext := []
		if k == 0:
			var mi := (int_[0] + int_[1]) * 0.5
			var me := (ext[0] + ext[1]) * 0.5
			trous_int.append([mi, demi_porte])
			trous_ext.append([me, demi_porte])
			var t := (p[1] - p[0]).normalized()
			for sg in [-1.0, 1.0]:
				segs.append([mi + t * sg * demi_porte, me + t * sg * demi_porte])      # jambages de la porte
		for r in rps:
			var haut: Vector2 = r.centre + r.axe * float(r.long) * 0.5
			var q := Geometry2D.get_closest_point_to_segment(haut, int_[k], int_[(k + 1) % n])
			if q.distance_to(haut) < ep:
				trous_int.append([q, float(r.larg) * 0.5])
		segs.append_array(_sans_trous(int_[k], int_[(k + 1) % n], trous_int))
		segs.append_array(_sans_trous(ext[k], ext[(k + 1) % n], trous_ext))
	for t in tours():
		var pt := polygone_tour(t)
		for k in pt.size():
			var a := pt[k]
			var b := pt[(k + 1) % pt.size()]
			# la face intérieure des tours de la porte n'arrête pas : on passe entre elles
			if t.toit and Geometry2D.segment_intersects_segment(a, b, (int_[0] + int_[1]) * 0.5, (ext[0] + ext[1]) * 0.5) != null:
				continue
			segs.append([a, b])
	bat.murs_fixes[0] = segs
	bat.invalider()
	var er: int = int(D().etage_ronde)
	var h: float = float(D().sommet)
	var haut_fixe := func(_x: float, _z: float) -> float: return h
	bat.surfaces = bat.surfaces.filter(func(s): return int(s.id) != ID_RAMPE)
	for k in n:
		var q := PackedVector2Array([int_[k], int_[(k + 1) % n], marche[(k + 1) % n], marche[k]])
		bat.surfaces.append({"poly": q, "etage": er, "hauteur": haut_fixe, "id": ID_RAMPE})
	for t in tours():
		bat.surfaces.append({"poly": polygone_tour(t, 0.45), "etage": er, "hauteur": haut_fixe, "id": ID_RAMPE})
	bat.rampes = bat.rampes.filter(func(r): return int(r.id) != ID_RAMPE)
	bat.rampes.append_array(rps)
	bat.enceinte = sommets()
	bat.portes = [[Vector2(float(D().porte.interieur[0]), float(D().porte.interieur[1])),
		Vector2(float(D().porte.exterieur[0]), float(D().porte.exterieur[1]))]]
	bat.anneau = Vector3(centre().x, centre().y, 0.0)
	var rmin := INF
	var rmax := 0.0
	for s in segs:
		for q in s:
			rmin = minf(rmin, Vector2(q).distance_to(centre()))
			rmax = maxf(rmax, Vector2(q).distance_to(centre()))
	bat.anneau.z = rmax + 1.0
	bat.anneau_min = rmin - 1.0


## Les arbres, rochers et buissons qui gênent la ville (mur, rampes, bâtiments) : retirés du monde au chargement.
static func filtrer_ressources(monde: Monde) -> void:
	var c := centre()
	var R: float = float(D().rayon)
	var ep: float = float(D().epaisseur)
	var p := sommets()
	var zones := []        # rectangles [centre, demi-taille] des bâtiments (avec une marge)
	var cs: float = float(Donnees.construction.reglages.case)
	for b in D().batiments:
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var e := Vector2(float(P.w) * cs, float(P.d) * cs) * 0.5 + Vector2(1.5, 1.5)
		if int(b.r) % 2 == 1:
			e = Vector2(e.y, e.x)
		zones.append([Vector2(float(b.x), float(b.z)), e])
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
				if absf(q.x - z[0].x) < z[1].x and absf(q.y - z[0].y) < z[1].y:
					gene = true
			for rp in rampes():
				var uv := Batiments.sur_rampe(rp, q)
				if absf(uv.x) < float(rp.long) * 0.5 + 4.0 and absf(uv.y) < float(rp.larg) * 0.5 + 2.0:
					gene = true
			var pe := Vector2(float(D().porte.exterieur[0]), float(D().porte.exterieur[1]))
			if q.distance_to(pe) < 6.0:
				gene = true
		if not gene:
			garde.append(r)
	monde.ressources = garde


## Les bâtiments de la ville, prêts à mettre dans les structures du serveur (modules bâtis, sans propriétaire).
static func batiments_ville(monde: Monde) -> Array:
	var res := []
	var id: int = int(D().id_premier_batiment)
	for b in D().batiments:
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var r := int(b.r)
		var s := {"id": id, "type": "batiment", "plan": b.plan, "nom": b.nom, "x": float(b.x), "z": float(b.z), "r": r,
			"angle": float(r) * PI * 0.5, "w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)),
			"par": "la Capitale", "proprio": "", "contenu": {}, "lits": 0, "ville": true, "modules": []}
		s.base_y = Batiments.base_y(monde, s)
		for m in P.modules:
			var c: Dictionary = m.duplicate()
			c.f = Batiments.requis(c)
			c.m = true
			s.modules.append(c)
		res.append(s)
		id += 1
	return res


static func est_ville(s: Dictionary) -> bool:
	return s.get("ville", false) or int(s.get("id", 0)) >= int(D().id_premier_batiment)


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
	var pi := Vector2(float(D().porte.interieur[0]), float(D().porte.interieur[1]))
	var pe := Vector2(float(D().porte.exterieur[0]), float(D().porte.exterieur[1]))
	var proche := pi if di else pe
	var loin := pe if di else pi
	# déjà devant la porte, de son côté : on la franchit (en restant dans l'axe)
	if ici.distance_to(proche) < 1.2 or (ici.distance_to(loin) < proche.distance_to(loin) + 0.3 and _dans_porte(ici)):
		return loin
	return proche


static func _dans_porte(p: Vector2) -> bool:
	var pi := Vector2(float(D().porte.interieur[0]), float(D().porte.interieur[1]))
	var pe := Vector2(float(D().porte.exterieur[0]), float(D().porte.exterieur[1]))
	var q := Geometry2D.get_closest_point_to_segment(p, pi, pe)
	return q.distance_to(p) < float(D().largeur_porte) * 0.5 - 0.4
