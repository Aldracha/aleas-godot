class_name FormesMurs
extends RefCounted
## Les murs qu'on trace dans le mode créatif : murets, murs, remparts à chemin de ronde, palissades, clôtures, haies… avec
## leurs tours et leurs ouvertures (portillon, porte cochère, arche, porte fortifiée). Un mur est une ligne de points ; tout
## le reste (raccords d'angle, créneaux, arcs, battants) se déduit d'elle. Styles et réglages : donnees/p26_creation.json.

const PIERRE := Color(1.12, 1.08, 1.02)
const CHAINE := Color(1.2, 1.16, 1.08)            # pierres d'angle et voussoirs, plus claires
const FER := Color(0.74, 0.7, 0.68)
const VERTS := [Color(0.23, 0.36, 0.17), Color(0.27, 0.41, 0.19), Color(0.2, 0.33, 0.16)]


static func style(e: Dictionary) -> Dictionary:
	if MesModeles.est(str(e.get("style", ""))) and not Creation.D().murs.has(str(e.style)):      # le modèle manque sur cet ordinateur
		return Creation.D().murs["cloture" if not e.has("graine") else "maison_bois"]
	return Creation.D().murs.get(str(e.get("style", "muret")), Creation.D().murs.muret)


static func points(e: Dictionary) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in e.points:
		p.append(Vector2(float(q[0]), float(q[1])))
	return p


static func ferme(e: Dictionary) -> bool:
	return bool(e.get("ferme", false)) and (e.points as Array).size() > 2


static func nb_cotes(e: Dictionary) -> int:
	var n: int = (e.points as Array).size()
	return n if ferme(e) else n - 1


static func haut(e: Dictionary) -> float:
	return float(e.get("haut", style(e).haut))


static func ep(e: Dictionary) -> float:
	return float(e.get("ep", style(e).ep))


## Altitude du sommet du mur en ce point.
static func sommet(e: Dictionary, monde: Monde, p: Vector2) -> float:
	if Routes.est(e):
		return Mines.sol_en(e, p) if Routes.dessous(e) else monde.hauteur(p.x, p.y)
	if Eaux.est(e):
		return maxf(monde.hauteur(p.x, p.y), monde.niveau(p.x, p.y))
	if e.get("g", "") == "galerie":
		return Mines.sol_en(e, p)
	if FormesMaison.est(e):
		return FormesMaison.base(e, monde) + FormesMaison.E * FormesMaison.niveaux(e)
	return float(e.alt) if e.has("alt") else monde.hauteur(p.x, p.y) + haut(e)


## +1 ou -1 : le côté de la ligne qui regarde dehors (créneaux, bannières).
static func sens(e: Dictionary) -> float:
	var s := 1.0
	if ferme(e):
		var p := points(e)
		var aire := 0.0
		for k in p.size():
			aire += p[k].cross(p[(k + 1) % p.size()])
		s = -1.0 if aire > 0.0 else 1.0
	return -s if e.get("envers", false) else s


static func _normale(a: Vector2, b: Vector2, sg: float) -> Vector2:
	var t := (b - a).normalized()
	return Vector2(-t.y, t.x) * sg


## Les ouvertures d'un côté, en mètres : [{…ouverture, i (rang dans e.ouv), m (milieu)}], dans l'ordre.
static func ouvertures(e: Dictionary, cote: int) -> Array:
	var p := points(e)
	var L := p[cote].distance_to(p[(cote + 1) % p.size()])
	var res := []
	var l: Array = e.get("ouv", [])
	for i in l.size():
		if int(l[i].s) != cote:
			continue
		var o: Dictionary = (l[i] as Dictionary).duplicate()
		var T: Dictionary = Creation.D().ouvertures.get(str(o.get("t", "passage")), {})
		o.larg = minf(float(o.get("larg", T.get("larg", 2.0))), maxf(0.4, L - 0.2))
		o.haut = float(o.get("haut", T.get("haut", 2.2)))
		o.m = clampf(float(o.u) * L, float(o.larg) * 0.5, maxf(float(o.larg) * 0.5, L - float(o.larg) * 0.5))
		o.i = i
		o.T = T
		res.append(o)
	res.sort_custom(func(a, b): return a.m < b.m)
	return res


## Toutes les tours : aux angles, et de part et d'autre des portes fortifiées. [{c, r, sup, cotes, toit, entrees, k}]
static func tours(e: Dictionary) -> Array:
	var p := points(e)
	var n := p.size()
	var res := []
	var T: Dictionary = e.get("tours", {})
	for cle in T:
		var k := int(cle)
		if k >= n:
			continue
		var t: Dictionary = T[cle]
		var en := []
		if k > 0 or ferme(e):
			en.append((p[(k - 1 + n) % n] - p[k]).normalized())
		if k < n - 1 or ferme(e):
			en.append((p[(k + 1) % n] - p[k]).normalized())
		res.append({"c": p[k], "r": float(t.get("r", 2.8)), "sup": float(t.get("sup", 0.0)), "cotes": int(t.get("cotes", 8)), "toit": bool(t.get("toit", false)), "entrees": en, "k": k})
	for s in nb_cotes(e):
		var a := p[s]
		var d := (p[(s + 1) % n] - a).normalized()
		for o in ouvertures(e, s):
			if o.get("tours", o.T.get("tours", false)):
				var r := float(o.get("tr", 2.58))
				for sg in [-1.0, 1.0]:
					res.append({"c": a + d * (float(o.m) + sg * (float(o.larg) * 0.5 + r - 0.15)), "r": r, "sup": 0.0, "cotes": 8, "toit": true, "entrees": [d, -d], "k": -1})
	return res


# ================================================================ tout le mur
## {mur: maillage plein, battants: maillage des portes (on les traverse), ou null}
static func assembler(e: Dictionary, monde: Monde) -> Dictionary:
	var S := style(e)
	var a := Kits.Assemblage.new()
	var b := Kits.Assemblage.new()
	var n: int = (e.points as Array).size()
	if n < 2:
		return {"mur": a.maillage(), "battants": null}
	if str(S.genre) == "maison":                       # vignettes et tracé : tous les étages d'un seul tenant
		var r := FormesMaison.assembler(e, monde)
		for k in r.groupes:
			if r.groupes[k].get_surface_count() > 0:
				_ajoute_maillage(a, r.groupes[k])
		for k in r.battants:
			_ajoute_maillage(b, r.battants[k])
	match str(S.genre):
		"plein", "rempart":
			_maconnerie(a, b, e, S, monde)
		"palissade":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _palissade(a, e, monde, p0, p1, u0, u1))
		"lisses":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _lisses(a, e, monde, p0, p1, u0, u1))
		"claie":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _claie(a, e, monde, p0, p1, u0, u1))
		"grille":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _grille(a, e, monde, p0, p1, u0, u1))
		"haie":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _haie(a, e, monde, p0, p1, u0, u1))
		"perso":
			_rangee(b, e, monde, func(p0, p1, u0, u1): _troncons(a, e, monde, p0, p1, u0, u1))
	return {"mur": a.maillage(), "battants": b.maillage() if not b.vide() else null}


## Un tronçon fait par un joueur, répété d'un bout à l'autre : à peine étiré pour tomber juste, penché avec le terrain.
static func _troncons(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var nom := str(style(e).modele)
	var f := MesModeles.forme(nom)
	if f.is_empty():
		_lisses(a, e, monde, p0, p1, u0, u1)
		return
	var b := MesModeles.mesures(nom)
	var l := maxf(0.2, minf(b.size.x, 2.0 * maxf(b.end.x, -b.position.x)))
	var t := (p1 - p0).normalized()
	var sg := sens(e)
	var nb := maxi(1, roundi((u1 - u0) / l))
	var pas := (u1 - u0) / nb
	var ky := haut(e) / maxf(0.1, float(style(e).haut))
	for k in nb:
		var qa := p0 + t * (u0 + pas * k)
		var qb := p0 + t * (u0 + pas * (k + 1))
		var ya := monde.hauteur(qa.x, qa.y)
		var yb := monde.hauteur(qb.x, qb.y)
		var c := (qa + qb) * 0.5
		var x := Vector3(t.x, 0, t.y) * (-sg)               # la face avant (+z du modèle) regarde dehors
		var z := x.cross(Vector3.UP)
		var B := Basis(x * (pas / l) + Vector3.UP * ((yb - ya) / l * (-sg)), Vector3.UP * ky, z)
		var M := Transform3D(B, Vector3(c.x, (ya + yb) * 0.5, c.y))
		a.ajout(f.parts, M)
		for q in f.battants:
			a.ajout(q.parts, M * Transform3D(Basis(), q.pivot))


static func _ajoute_maillage(a: Kits.Assemblage, m: Mesh) -> void:
	for k in m.get_surface_count():
		var t := m.surface_get_arrays(k)
		var mat := m.surface_get_material(k)
		a.ajout([{"mat": mat if mat != Kits.materiau() else null, "f": [t[Mesh.ARRAY_VERTEX], t[Mesh.ARRAY_NORMAL], t[Mesh.ARRAY_TEX_UV], t[Mesh.ARRAY_COLOR], t[Mesh.ARRAY_INDEX]]}])


## Clôtures : chaque côté, moins ses ouvertures. faire(p0, p1, u0, u1) dessine un morceau.
static func _rangee(b: Kits.Assemblage, e: Dictionary, monde: Monde, faire: Callable) -> void:
	var p := points(e)
	for s in nb_cotes(e):
		var p0 := p[s]
		var p1 := p[(s + 1) % p.size()]
		var L := p0.distance_to(p1)
		if L < 0.05:
			continue
		var t := (p1 - p0) / L
		var u := 0.0
		for o in ouvertures(e, s):
			var g: float = float(o.m) - float(o.larg) * 0.5
			var d: float = float(o.m) + float(o.larg) * 0.5
			if g - u > 0.1:
				faire.call(p0, p1, u, g)
			for q in [g, d]:
				var c: Vector2 = p0 + t * float(q)
				var y := monde.hauteur(c.x, c.y)
				var h := maxf(haut(e), float(o.haut)) + 0.15
				b.poutre(Vector3(0.18, h + 0.4, 0.18), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(c.x, y + h * 0.5 - 0.2, c.y)), true)
			_battants(b, e, o, p0, t, monde)
			u = d
		if L - u > 0.1:
			faire.call(p0, p1, u, L)


# ================================================================ maçonnerie
static func _maconnerie(a: Kits.Assemblage, b: Kits.Assemblage, e: Dictionary, S: Dictionary, monde: Monde) -> void:
	var p := points(e)
	var n := p.size()
	var clos := ferme(e)
	var sg := sens(e)
	var d := ep(e) * 0.5
	var couche := int(e.get("matiere", S.get("matiere", Kits.APPAREIL)))
	var teinte := PIERRE if couche in [Kits.APPAREIL, Kits.MOELLONS] else Color(1.05, 1.02, 0.98)
	var creneaux := bool(e.get("creneaux", S.get("creneaux", false)))
	var chaperon := str(e.get("chaperon", S.get("chaperon", ""))) if not creneaux else ""
	var T := tours(e)
	# raccords d'angle : le point extérieur et le point intérieur de chaque sommet
	var dehors := PackedVector2Array()
	var dedans := PackedVector2Array()
	for k in n:
		var avant := k > 0 or clos
		var apres := k < n - 1 or clos
		var n1 := _normale(p[(k - 1 + n) % n], p[k], sg) if avant else Vector2.ZERO
		var n2 := _normale(p[k], p[(k + 1) % n], sg) if apres else n1
		if not avant:
			n1 = n2
		var bis := (n1 + n2).normalized() if (n1 + n2).length() > 0.05 else n1
		var f := d / maxf(bis.dot(n1), 0.42)
		dehors.append(p[k] + bis * f)
		dedans.append(p[k] - bis * f)
	for s in nb_cotes(e):
		var p0 := p[s]
		var p1 := p[(s + 1) % n]
		var L := p0.distance_to(p1)
		if L < 0.05:
			continue
		var t := (p1 - p0) / L
		var nrm := _normale(p0, p1, sg)
		var bords := func(u: float) -> Array:            # [dehors, dedans] à u mètres du début du côté
			if u <= 0.0:
				return [dehors[s], dedans[s]]
			if u >= L:
				return [dehors[(s + 1) % n], dedans[(s + 1) % n]]
			return [p0 + t * u + nrm * d, p0 + t * u - nrm * d]
		var u := 0.0
		for o in ouvertures(e, s):
			var g: float = float(o.m) - float(o.larg) * 0.5
			var dr: float = float(o.m) + float(o.larg) * 0.5
			_pan(a, e, monde, p0, t, nrm, u, g, bords, couche, teinte, chaperon, s > 0 or clos or u > 0.0, false)
			_ouverture(a, b, e, o, monde, p0, t, nrm, d, couche, teinte, chaperon)
			u = dr
		_pan(a, e, monde, p0, t, nrm, u, L, bords, couche, teinte, chaperon, u <= 0.0 and (s > 0 or clos), s < n - 2 or clos)
		if creneaux:
			_creneaux(a, e, monde, p0, t, nrm, L, d, couche, teinte, T, dehors[s], dehors[(s + 1) % n])
	for x in T:
		var c: Vector2 = x.c
		var bas := monde.hauteur(c.x, c.y)
		for k in 8:
			var q := c + Vector2.from_angle(k * PI / 4.0) * float(x.r)
			bas = minf(bas, monde.hauteur(q.x, q.y))
		tour(a, c, float(x.r), bas - 1.4, sommet(e, monde, c) + float(x.sup), int(x.cotes), bool(x.toit), creneaux or float(x.sup) > 0.5, x.entrees if float(x.sup) < 0.6 else [], couche, teinte, (c - _centre(p)).normalized())


static func _centre(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in p:
		c += q
	return c / maxf(1.0, p.size())


## Un morceau de mur plein, de u0 à u1. De niveau : d'un seul tenant ; sinon il suit le terrain.
static func _pan(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, t: Vector2, nrm: Vector2, u0: float, u1: float, bords: Callable, couche: int, teinte: Color, chaperon: String, joint0 := false, joint1 := false) -> void:
	if u1 - u0 < 0.03:
		return
	var pas := 3.0 if e.has("alt") else 1.5
	var nb := maxi(1, ceili((u1 - u0) / pas))
	var avant: Array = bords.call(u0)
	for k in nb:
		var ua := lerpf(u0, u1, float(k) / nb)
		var ub := lerpf(u0, u1, float(k + 1) / nb)
		var apres: Array = bords.call(ub)
		var qa := p0 + t * ua
		var qb := p0 + t * ub
		var ha := sommet(e, monde, qa)
		var hb := sommet(e, monde, qb)
		var creuse := 1.2 if haut(e) > 3.0 else 0.5
		var ba := _sol_bas(monde, avant) - creuse
		var bb := _sol_bas(monde, apres) - creuse
		_bloc(a, avant[0], avant[1], apres[0], apres[1], ba, bb, ha, hb, t, nrm, couche, teinte, k == 0 and not joint0, k == nb - 1 and not joint1)
		if chaperon != "":
			_chaperon(a, avant, apres, ha, hb, t, nrm, chaperon, k == 0, k == nb - 1)
		avant = apres


static func _sol_bas(monde: Monde, q: Array) -> float:
	return minf(monde.hauteur(q[0].x, q[0].y), monde.hauteur(q[1].x, q[1].y))


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Une face, tournée vers `vers` quel que soit l'ordre de ses points.
static func _face(a: Kits.Assemblage, p: Array, vers: Vector3, axe_u: Vector3, axe_v: Vector3, couche: int, teinte: Color) -> void:
	var nor: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	if nor.length_squared() < 1e-9:
		nor = (p[3] - p[0]).cross(p[2] - p[0])
	if nor.dot(vers) < 0.0:
		p = [p[1], p[0], p[3], p[2]]
	a.pan(p, axe_u, axe_v, couche, teinte)


## Un bloc : quatre points au sol (dehors et dedans, au début et à la fin), un bas et un haut à chaque bout.
static func _bloc(a: Kits.Assemblage, e0: Vector2, i0: Vector2, e1: Vector2, i1: Vector2, b0: float, b1: float, h0: float, h1: float, t: Vector2, nrm: Vector2, couche: int, teinte: Color, bout0 := true, bout1 := true, dessous := false) -> void:
	var T := _v(t, 0.0)
	var N := _v(nrm, 0.0)
	_face(a, [_v(e0, h0), _v(e1, h1), _v(e1, b1), _v(e0, b0)], N, T, Vector3.DOWN, couche, teinte)
	_face(a, [_v(i0, h0), _v(i1, h1), _v(i1, b1), _v(i0, b0)], -N, T, Vector3.DOWN, couche, teinte)
	_face(a, [_v(e0, h0), _v(e1, h1), _v(i1, h1), _v(i0, h0)], Vector3.UP, T, N, couche, teinte)
	if dessous:
		_face(a, [_v(e0, b0), _v(e1, b1), _v(i1, b1), _v(i0, b0)], Vector3.DOWN, T, N, couche, teinte)
	if bout0:
		_face(a, [_v(e0, h0), _v(i0, h0), _v(i0, b0), _v(e0, b0)], -T, N, Vector3.DOWN, couche, teinte)
	if bout1:
		_face(a, [_v(e1, h1), _v(i1, h1), _v(i1, b1), _v(e1, b1)], T, N, Vector3.DOWN, couche, teinte)


## Ce qui couvre un mur : une dalle qui déborde, ou deux petits pans de tuiles.
static func _chaperon(a: Kits.Assemblage, q0: Array, q1: Array, h0: float, h1: float, t: Vector2, nrm: Vector2, genre: String, bout0: bool, bout1: bool) -> void:
	var deb := 0.07 if genre == "dalle" else 0.14
	var x := func(q: Array) -> Array:
		var dir: Vector2 = (q[0] - q[1]).normalized()
		return [q[0] + dir * deb, q[1] - dir * deb]
	var a0: Array = x.call(q0)
	var a1: Array = x.call(q1)
	if genre == "dalle":
		_bloc(a, a0[0], a0[1], a1[0], a1[1], h0 - 0.02, h1 - 0.02, h0 + 0.11, h1 + 0.11, t, nrm, Kits.PIERRE_TAILLEE, CHAINE, bout0, bout1, true)
		return
	var m0: Vector2 = (a0[0] + a0[1]) * 0.5
	var m1: Vector2 = (a1[0] + a1[1]) * 0.5
	var monte: float = a0[0].distance_to(a0[1]) * 0.42 + 0.06
	var T := _v(t, 0.0)
	for k in 2:
		var N := _v(nrm, 0.0) * (1.0 if k == 0 else -1.0)
		var pente: Vector3 = (Vector3.DOWN * monte + N * a0[0].distance_to(a0[1]) * 0.5).normalized()
		_face(a, [_v(m0, h0 + monte), _v(m1, h1 + monte), _v(a1[k], h1 - 0.03), _v(a0[k], h0 - 0.03)], N + Vector3.UP, T, pente, Kits.TUILES, Color(0.94, 0.88, 0.86))
		_face(a, [_v(a0[k], h0 - 0.03), _v(a1[k], h1 - 0.03), _v(q1[k], h1 - 0.03), _v(q0[k], h0 - 0.03)], Vector3.DOWN, T, N, Kits.BOIS, Color(0.7, 0.66, 0.62))
	for c in [[a0, m0, h0, bout0, -T], [a1, m1, h1, bout1, T]]:
		if c[3]:
			_face(a, [_v(c[1], c[2] + monte), _v(c[0][0], c[2] - 0.03), _v(c[0][1], c[2] - 0.03), _v(c[1], c[2] + monte)], c[4], _v(nrm, 0.0), Vector3.DOWN, Kits.MOELLONS, PIERRE)


## Parapet crénelé au bord extérieur ; il s'arrête aux tours, qui ont leur propre couronne.
static func _creneaux(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, t: Vector2, nrm: Vector2, L: float, d: float, couche: int, teinte: Color, T: Array, x0: Vector2, x1: Vector2) -> void:
	var g := minf(0.5, d)                          # épaisseur du parapet
	var bord := d - g * 0.5
	var u_debut := (x0 - p0).dot(t)
	var u_fin := (x1 - p0).dot(t)
	var coupes := []
	for x in T:
		var uc := (Vector2(x.c) - p0).dot(t)
		var dp := absf((Vector2(x.c) - p0).dot(nrm) - bord)
		var r := float(x.r) + 0.05
		if dp < r:
			var demi := sqrt(r * r - dp * dp)
			coupes.append([uc - demi, uc + demi])
	coupes.sort_custom(func(x, y): return x[0] < y[0])
	var libres := []
	var u := u_debut
	for c in coupes:
		if c[0] > u:
			libres.append([u, minf(c[0], u_fin)])
		u = maxf(u, c[1])
	if u < u_fin:
		libres.append([u, u_fin])
	var pierre := teinte * Color(0.97, 0.97, 0.97)
	var muret := 1.0 if d > 0.7 else 0.75
	for m in libres:
		var lg: float = m[1] - m[0]
		if lg < 0.25:
			continue
		var pas := lg if e.has("alt") else 1.6
		var nb := maxi(1, roundi(lg / pas))
		for k in nb:
			var ua := lerpf(m[0], m[1], float(k) / nb)
			var ub := lerpf(m[0], m[1], float(k + 1) / nb)
			var qa := p0 + t * ua
			var qb := p0 + t * ub
			var ha := sommet(e, monde, qa)
			var hb := sommet(e, monde, qb)
			_bloc(a, qa + nrm * d, qa + nrm * (d - g), qb + nrm * d, qb + nrm * (d - g), ha - 0.05, hb - 0.05, ha + muret, hb + muret, t, nrm, couche, pierre, k == 0, k == nb - 1)
		var mer := maxi(1, roundi((lg - 0.4) / 1.6))
		for k in mer:
			var um: float = m[0] + lg * (k + 0.5) / mer
			var q := p0 + t * um + nrm * bord
			var h := sommet(e, monde, q)
			a.boite(Vector3(0.8, 0.75, g), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(q.x, h + muret + 0.36, q.y)), couche, teinte)


# ================================================================ ouvertures
static func _ouverture(a: Kits.Assemblage, b: Kits.Assemblage, e: Dictionary, o: Dictionary, monde: Monde, p0: Vector2, t: Vector2, nrm: Vector2, d: float, couche: int, teinte: Color, chaperon: String) -> void:
	var l := float(o.larg)
	var mil: Vector2 = p0 + t * float(o.m)
	var sol := monde.hauteur(mil.x, mil.y)
	var h := float(o.haut)
	var arc := bool(o.get("arc", o.T.get("arc", false)))
	var som := sommet(e, monde, mil)
	var rase := som < sol + h + (0.45 if arc else 0.3)         # le mur est plus bas que la porte : deux piliers, pas de linteau
	var fleche := minf(l * 0.5, h * 0.45) if arc and not rase else 0.0
	var ang := atan2(-t.y, t.x)
	if rase:
		if str(o.get("t", "passage")) != "passage" or chaperon != "" or haut(e) > 1.2:
			for sg in [-1.0, 1.0]:
				var q: Vector2 = mil + t * sg * (l * 0.5 + d + 0.06)
				pilier(a, q, ang, maxf(d * 2.0 + 0.16, 0.42), monde.hauteur(q.x, q.y) - 0.4, maxf(som, sol + (h if str(o.t) != "passage" else 0.0)) + 0.28, couche, teinte)
	else:
		var nb := 14 if arc else 1
		var courbe := func(x: float) -> float: return sol + h - fleche + fleche * sqrt(maxf(0.0, 1.0 - pow(x / (l * 0.5), 2.0)))
		var bords := func(u: float) -> Array: return [mil + t * u + nrm * d, mil + t * u - nrm * d]
		for k in nb:
			var xa := -l * 0.5 * cos(PI * float(k) / nb) if arc else -l * 0.5
			var xb := -l * 0.5 * cos(PI * float(k + 1) / nb) if arc else l * 0.5
			var qa: Array = bords.call(xa)
			var qb: Array = bords.call(xb)
			var ha := sommet(e, monde, mil + t * xa)
			var hb := sommet(e, monde, mil + t * xb)
			_bloc(a, qa[0], qa[1], qb[0], qb[1], courbe.call(xa) if arc else sol + h, courbe.call(xb) if arc else sol + h, ha, hb, t, nrm, couche, teinte, false, false, true)
			if chaperon != "" and (k == 0 or not arc):
				_chaperon(a, bords.call(-l * 0.5), bords.call(l * 0.5), sommet(e, monde, mil - t * l * 0.5), sommet(e, monde, mil + t * l * 0.5), t, nrm, chaperon, false, false)
		_encadrement(a, mil, t, nrm, d, l, h, sol, fleche, ang)
	if bool(o.get("herse", o.T.get("herse", false))) and not rase:
		var baissee := bool(o.get("baissee", false))
		var y0 := sol if baissee else sol + h - fleche - 0.35
		var y1 := sol + h - 0.05
		var q: Vector2 = mil + nrm * d * 0.45
		var nbx := maxi(3, roundi(l / 0.45))
		for k in nbx:
			var x := -l * 0.5 + l * (k + 0.5) / nbx
			var yh := minf(y1, sol + h - fleche + fleche * sqrt(maxf(0.0, 1.0 - pow(x / (l * 0.5), 2.0))))
			(a if baissee else b).poutre(Vector3(0.09, yh - y0, 0.09), Transform3D(Basis(Vector3.UP, ang), Vector3(q.x + t.x * x, (y0 + yh) * 0.5, q.y + t.y * x)), true, Color(0.7, 0.66, 0.62))
		var y := y0 + 0.2
		while y < y1 - fleche * 0.5 - 0.05:
			(a if baissee else b).poutre(Vector3(l - 0.05, 0.08, 0.11), Transform3D(Basis(Vector3.UP, ang), Vector3(q.x, y, q.y)), true, Color(0.7, 0.66, 0.62))
			y += 0.55
	if bool(o.get("bannieres", o.T.get("bannieres", false))) and not rase:
		for sg in [-1.0, 1.0]:
			var q: Vector2 = mil + t * sg * l * 0.24 + nrm * (d + 0.07)
			var yb := som - 0.15
			var larg := clampf(l * 0.24, 0.5, 1.0)
			var hb := clampf(som - sol - h - 0.35, 1.0, 2.6)
			a.piece("Banner_1_Cloth", Transform3D(Basis(Vector3.UP, atan2(nrm.x, nrm.y)).scaled_local(Vector3(larg / 0.82, hb / 2.25, 1.0)), Vector3(q.x, yb, q.y)))
	_battants(b, e, o, p0, t, monde, fleche)


## Chaînes de pierre de chaque côté, et les voussoirs de l'arc, un peu en saillie.
static func _encadrement(a: Kits.Assemblage, mil: Vector2, t: Vector2, nrm: Vector2, d: float, l: float, h: float, sol: float, fleche: float, ang: float) -> void:
	var naissance := sol + h - fleche
	for face in [1.0, -1.0]:
		var N: Vector2 = nrm * face
		for sg in [-1.0, 1.0]:
			var y := sol - 0.1
			var k := 0
			while y < naissance - 0.06:
				var hy := minf(0.36, naissance - y)
				var lx := 0.4 if k % 2 == 0 else 0.26
				var q: Vector2 = mil + t * sg * (l * 0.5 + lx * 0.5 - 0.02) + N * (d - 0.06)
				a.boite(Vector3(lx, hy - 0.025, 0.2), Transform3D(Basis(Vector3.UP, ang), Vector3(q.x, y + hy * 0.5, q.y)), Kits.PIERRE_TAILLEE, CHAINE, true)
				y += hy
				k += 1
		var nb := maxi(7, roundi(l * 2.6)) | 1
		if fleche <= 0.0:
			var q := mil + N * (d - 0.06)
			a.boite(Vector3(l + 0.7, 0.32, 0.2), Transform3D(Basis(Vector3.UP, ang), Vector3(q.x, sol + h + 0.14, q.y)), Kits.PIERRE_TAILLEE, CHAINE, true)
			continue
		for k in nb:
			var g0 := PI * (k + 0.03) / nb
			var g1 := PI * (k + 0.97) / nb
			var ep_v := 0.36 if k != nb / 2 else 0.46
			var pt := func(g: float, plus: float, prof: float) -> Vector3:
				var q := mil - t * cos(g) * (l * 0.5 + plus) + N * (d + prof)
				return Vector3(q.x, naissance + sin(g) * (fleche + plus), q.y)
			var T := _v(t, 0.0)
			_face(a, [pt.call(g0, ep_v, 0.04), pt.call(g1, ep_v, 0.04), pt.call(g1, -0.02, 0.04), pt.call(g0, -0.02, 0.04)], _v(N, 0.0), T, Vector3.DOWN, Kits.PIERRE_TAILLEE, CHAINE)
			var gm := (g0 + g1) * 0.5
			var R := (-T * cos(gm) + Vector3.UP * sin(gm))
			_face(a, [pt.call(g0, ep_v, 0.04), pt.call(g1, ep_v, 0.04), pt.call(g1, ep_v, -0.1), pt.call(g0, ep_v, -0.1)], R, T, _v(N, 0.0), Kits.PIERRE_TAILLEE, CHAINE)
			_face(a, [pt.call(g0, -0.02, 0.04), pt.call(g1, -0.02, 0.04), pt.call(g1, -0.02, -0.1), pt.call(g0, -0.02, -0.1)], -R, T, _v(N, 0.0), Kits.PIERRE_TAILLEE, CHAINE)


static func pilier(a: Kits.Assemblage, q: Vector2, ang: float, l: float, y0: float, y1: float, couche: int, teinte: Color, boule := false) -> void:
	var b := Basis(Vector3.UP, ang)
	a.boite(Vector3(l, y1 - y0, l), Transform3D(b, Vector3(q.x, (y0 + y1) * 0.5, q.y)), couche, teinte)
	a.boite(Vector3(l + 0.14, 0.12, l + 0.14), Transform3D(b, Vector3(q.x, y1 + 0.05, q.y)), Kits.PIERRE_TAILLEE, CHAINE, true)
	var p := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
	var o := Vector3(q.x, y1 + 0.11, q.y)
	for k in 4:
		var A: Vector3 = o + b * (p[k] * (l + 0.06))
		var B: Vector3 = o + b * (p[(k + 1) % 4] * (l + 0.06))
		var H := o + Vector3.UP * l * 0.32
		_face(a, [H, A, B, H], (A + B) * 0.5 - o + Vector3.UP * 0.2, (B - A).normalized(), Vector3.DOWN, Kits.PIERRE_TAILLEE, CHAINE)
	if boule:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Formes._prim(st, Formes._boule(l * 0.3, 10, 7), Transform3D(Basis(), o + Vector3.UP * l * 0.5), FormesCapitale.PIERRE.lightened(0.1), 0.0)
		st.generate_normals()
		a.forme(Kits.habiller(st.commit_to_arrays()))


## Battants de planches ferrées, ouverts ou fermés ; leur haut suit l'arc.
static func _battants(b: Kits.Assemblage, e: Dictionary, o: Dictionary, p0: Vector2, t: Vector2, monde: Monde, fleche := 0.0) -> void:
	var nb := int(o.get("battants", o.T.get("battants", 0)))
	if nb == 0:
		return
	var l := float(o.larg)
	var mil := p0 + t * float(o.m)
	var sol := monde.hauteur(mil.x, mil.y) + 0.05
	var h := float(o.haut) - 0.08
	var ang := atan2(-t.y, t.x)
	var leger := str(style(e).genre) in ["lisses", "claie", "palissade", "haie"]
	var w := l / nb - 0.03
	var recul := -sens(e) * maxf(0.0, ep(e) * 0.5 - 0.15) if not leger else 0.0
	for k in nb:
		var cote := 1.0 if k == 0 else -1.0                 # la charnière : à gauche, puis à droite
		var ch := mil - t * cote * (l * 0.5 - 0.015) + Vector2(-t.y, t.x) * recul
		var ouvre := (1.75 if o.get("ouverte", false) else 0.0) * cote * sens(e)
		var M := Transform3D(Basis(Vector3.UP, ang + ouvre), Vector3(ch.x, sol, ch.y))
		var np := maxi(3, roundi(w / 0.2))
		var haut_en := func(x: float) -> float:                 # hauteur du battant à x mètres de sa charnière
			var xm := -l * 0.5 + x
			return h - fleche + fleche * sqrt(maxf(0.0, 1.0 - pow(xm / (l * 0.5), 2.0)))
		for i in np:
			var x := w * (i + 0.5) / np
			var hi: float = haut_en.call(x)
			if leger and i % 2 == 1 and h < 1.6:
				continue
			b.poutre(Vector3(w / np - 0.012, hi, 0.05), M * Transform3D(Basis(), Vector3(x * cote, hi * 0.5, 0.0)), false, Color(0.86, 0.8, 0.74) if (i * 7 + k) % 3 else Color(0.74, 0.69, 0.64), i * 0.31)
		var bas_arc := h - fleche
		var traverses := [0.16, 0.84] if h < 1.6 else [0.12, 0.5, 0.88]
		for f in traverses:
			b.poutre(Vector3(w - 0.04, 0.14, 0.05), M * Transform3D(Basis(), Vector3(w * 0.5 * cote, maxf(0.2, bas_arc * f), -0.05)), true, Color(0.9, 0.86, 0.82))
			if not leger:
				b.boite(Vector3(w * 0.8, 0.07, 0.02), M * Transform3D(Basis(), Vector3(w * 0.42 * cote, maxf(0.2, bas_arc * f), 0.035)), Kits.FERRONNERIE, FER, true)
		if not leger:
			for sg in [-1.0, 1.0]:
				b.boite(Vector3(0.05, 0.2, 0.06), M * Transform3D(Basis(), Vector3((w - 0.14) * cote, bas_arc * 0.46, 0.05 * sg)), Kits.FERRONNERIE, FER, true)


# ================================================================ tours
## Tour à `cotes` pans, au sommet crénelé (ouvert là où arrive le chemin de ronde) ; toit : flèche de tuiles sur poteaux.
static func tour(a: Kits.Assemblage, c: Vector2, r: float, bas: float, som: float, cotes: int, toit: bool, creneaux: bool, entrees: Array, couche: int, teinte: Color, face := Vector2(0, 1)) -> void:
	var R := r * 1.18 if cotes == 4 else r
	var decal := face.angle() + PI / cotes if cotes == 4 and face.length() > 0.5 else PI / cotes
	var pt := func(k: int, rr: float) -> Vector2: return c + Vector2.from_angle(TAU * k / cotes + decal) * rr
	for k in cotes:
		var p0: Vector2 = pt.call(k, R * 1.06)
		var p1: Vector2 = pt.call(k + 1, R * 1.06)
		var h0: Vector2 = pt.call(k, R)
		var h1: Vector2 = pt.call(k + 1, R)
		var t := (p1 - p0).normalized()
		var dir := ((p0 + p1) * 0.5 - c).normalized()
		_face(a, [_v(h0, som), _v(h1, som), _v(p1, bas), _v(p0, bas)], _v(dir, 0.0), _v(t, 0.0), Vector3.DOWN, couche, teinte)
		_face(a, [_v(c, som), _v(h0, som), _v(h1, som), _v(c, som)], Vector3.UP, Vector3.RIGHT, Vector3.BACK, Kits.PIERRE_TAILLEE, PIERRE)
		var L := h0.distance_to(h1)
		if k % maxi(1, cotes / 4) == 0 and som - bas > 5.0:
			for y in [som - 2.4, som - 6.4]:
				if y > bas + 3.4:
					var q: Vector2 = (h0 + h1) * 0.5 + dir * 0.03 + ((p0 - h0) * clampf((som - y) / (som - bas), 0.0, 1.0))
					a.boite(Vector3(0.16, 0.95, 0.12), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), _v(q, y)), Kits.UNI, Color(0.1, 0.09, 0.08), true)
		if not creneaux:
			continue
		var ouvert := false
		for en in entrees:
			if dir.dot(Vector2(en)) > cos(maxf(PI / cotes, 0.4) + 0.09):
				ouvert = true
		if ouvert:
			continue
		var e0: Vector2 = pt.call(k, R + 0.12)
		var e1: Vector2 = pt.call(k + 1, R + 0.12)
		var i0: Vector2 = pt.call(k, R - 0.36)
		var i1: Vector2 = pt.call(k + 1, R - 0.36)
		_bloc(a, e0, i0, e1, i1, som - 0.18, som - 0.18, som + 1.05, som + 1.05, t, dir, couche, teinte * Color(0.96, 0.96, 0.96), true, true, true)
		var mer := maxi(1, roundi(L / 1.7))
		for m in mer:
			var q := e0.lerp(e1, (m + 0.5) / mer) - dir * 0.23
			if mer == 1 and k % 2 == 1 and L < 1.5:
				continue
			a.boite(Vector3(minf(0.85, L / mer * 0.55), 0.75, 0.46), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), _v(q, som + 1.4)), couche, teinte)
	if not toit:
		return
	for k in 4:
		var q: Vector2 = c + Vector2.from_angle(TAU * k / 4.0 + PI / 4.0 + (decal - PI / 4.0 if cotes == 4 else 0.0)) * (R - 0.55)
		a.poutre(Vector3(0.22, 2.6, 0.22), Transform3D(Basis(Vector3.UP, 0.6), _v(q, som + 1.3)), true)
	if cotes == 4:
		var pointe := _v(c, som + 2.6 + R * 1.25)
		for k in 4:
			var q0: Vector2 = pt.call(k, R + 0.75)
			var q1: Vector2 = pt.call(k + 1, R + 0.75)
			var t := (q1 - q0).normalized()
			var dir := ((q0 + q1) * 0.5 - c).normalized()
			var mil := _v((q0 + q1) * 0.5, som + 2.45)
			_face(a, [pointe, _v(q0, som + 2.45), _v(q1, som + 2.45), pointe], _v(dir, 0.6), _v(t, 0.0), (mil - pointe).normalized(), Kits.TUILES, Color(0.86, 0.8, 0.8))
			_face(a, [_v(c, som + 2.6), _v(q0, som + 2.44), _v(q1, som + 2.44), _v(c, som + 2.6)], Vector3.DOWN, _v(t, 0.0), _v(dir, 0.0), Kits.BOIS, Color(0.7, 0.66, 0.62))
		a.boite(Vector3(0.07, 1.1, 0.07), Transform3D(Basis(), pointe + Vector3.UP * 0.45), Kits.FERRONNERIE, FER)
		return
	var e := (R + 0.35) / 2.72
	a.piece("Roof_Tower_RoundTiles", Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)).scaled_local(Vector3(e, 0.95, e)), _v(c, som + 2.75)), {Kits.TUILES: Color(0.86, 0.8, 0.8), Kits.BOIS: Color(0.8, 0.76, 0.72)})


# ================================================================ clôtures
static func _palissade(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var t := (p1 - p0).normalized()
	var nb := maxi(1, roundi((u1 - u0) / 0.25))
	var r := ep(e) * 0.55
	for k in nb:
		var q := p0 + t * lerpf(u0, u1, (k + 0.5) / nb)
		var h := hash(Vector2i(roundi(q.x * 20.0), roundi(q.y * 20.0)))
		var y0 := monde.hauteur(q.x, q.y) - 0.4
		var y1 := sommet(e, monde, q) + ((h % 100) / 100.0 - 0.5) * 0.16
		var teinte: Color = [Color(0.84, 0.78, 0.72), Color(0.72, 0.67, 0.62), Color(0.95, 0.88, 0.8)][absi(h / 100) % 3]
		for j in 6:
			var g0 := TAU * j / 6.0
			var g1 := TAU * (j + 1) / 6.0
			var v0 := Vector3(cos(g0) * r, 0, sin(g0) * r) + _v(q, 0.0)
			var v1 := Vector3(cos(g1) * r, 0, sin(g1) * r) + _v(q, 0.0)
			var dir := Vector3(cos((g0 + g1) * 0.5), 0, sin((g0 + g1) * 0.5))
			var uv0 := 0.03 + 0.04 * j
			var bl := [v0 + Vector3.UP * (y1 - 0.28), v1 + Vector3.UP * (y1 - 0.28), v1 + Vector3.UP * y0, v0 + Vector3.UP * y0]
			var uv := [Vector2((y1 - 0.28) * 0.5, uv0), Vector2((y1 - 0.28) * 0.5, uv0 + 0.04), Vector2(y0 * 0.5, uv0 + 0.04), Vector2(y0 * 0.5, uv0)]
			if (bl[2] - bl[0]).cross(bl[1] - bl[0]).dot(dir) < 0.0:
				bl = [bl[1], bl[0], bl[3], bl[2]]
				uv = [uv[1], uv[0], uv[3], uv[2]]
			a.quad(bl, uv, Kits.BOIS, teinte)
			var pointe := _v(q, y1)
			_face(a, [pointe, v0 + Vector3.UP * (y1 - 0.28), v1 + Vector3.UP * (y1 - 0.28), pointe], dir + Vector3.UP * 0.4, dir.cross(Vector3.UP), Vector3.DOWN * 0.1, Kits.BOIS, Color(1.3, 1.2, 1.05))
	for f in [0.3, 0.74]:
		_traverse(a, e, monde, p0, t, u0, u1, haut(e) * f, Vector3(0.0, 0.13, 0.09), Vector2(-t.y, t.x) * -sens(e) * (r + 0.03), Color(0.7, 0.65, 0.6))


## Une pièce de bois qui suit le terrain, à `h` du sol ; taille : hauteur et épaisseur.
static func _traverse(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, t: Vector2, u0: float, u1: float, h: float, taille: Vector3, decal := Vector2.ZERO, teinte := Color.WHITE, pas := 2.0) -> void:
	var nb := maxi(1, roundi((u1 - u0) / pas))
	for k in nb:
		var qa := p0 + t * lerpf(u0, u1, float(k) / nb) + decal
		var qb := p0 + t * lerpf(u0, u1, float(k + 1) / nb) + decal
		var A := _v(qa, sommet(e, monde, qa) - haut(e) + h)
		var B := _v(qb, sommet(e, monde, qb) - haut(e) + h)
		var x := (B - A).normalized()
		var z := x.cross(Vector3.UP).normalized()
		a.poutre(Vector3(A.distance_to(B) + 0.03, taille.y, taille.z), Transform3D(Basis(x, z.cross(x), z), (A + B) * 0.5), false, teinte, k * 0.37)


static func _lisses(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var t := (p1 - p0).normalized()
	var nb := maxi(1, roundi((u1 - u0) / 2.0))
	for k in nb + 1:
		var q := p0 + t * lerpf(u0, u1, float(k) / nb)
		var y := monde.hauteur(q.x, q.y)
		var h := sommet(e, monde, q) - y + 0.08
		a.poutre(Vector3(0.13, h + 0.4, 0.13), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x) + (k % 3) * 0.05), _v(q, y + h * 0.5 - 0.2)), true)
	for f in ([0.42, 0.86] if haut(e) < 1.3 else [0.25, 0.55, 0.88]):
		_traverse(a, e, monde, p0, t, u0, u1, haut(e) * f, Vector3(0, 0.12, 0.06), Vector2(-t.y, t.x) * 0.07, Color(0.92, 0.86, 0.8), (u1 - u0) / nb)


static func _claie(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var t := (p1 - p0).normalized()
	var nb := maxi(1, roundi((u1 - u0) / 0.6))
	for k in nb + 1:
		var q := p0 + t * lerpf(u0, u1, float(k) / nb)
		var y := monde.hauteur(q.x, q.y)
		var h := sommet(e, monde, q) - y + 0.12
		a.poutre(Vector3(0.07, h + 0.3, 0.07), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), _v(q, y + h * 0.5 - 0.15)), true)
	var rangs := maxi(3, roundi(haut(e) / 0.13))
	for r in rangs:
		for k in nb:
			var sg := 1.0 if (k + r) % 2 == 0 else -1.0
			_traverse(a, e, monde, p0, t, lerpf(u0, u1, float(k) / nb), lerpf(u0, u1, float(k + 1) / nb), 0.07 + 0.13 * r, Vector3(0, 0.115, 0.035), Vector2(-t.y, t.x) * 0.035 * sg, Color(0.98, 0.86, 0.7) if r % 2 else Color(0.86, 0.75, 0.6), 1.0)


static func _grille(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var t := (p1 - p0).normalized()
	var nrm := Vector2(-t.y, t.x)
	var d := ep(e) * 0.5
	var nb := maxi(1, roundi((u1 - u0) / 1.95))
	var pas := (u1 - u0) / nb
	var bas := minf(0.6, haut(e) * 0.35)
	for k in nb:
		var qa := p0 + t * (u0 + pas * k)
		var qb := qa + t * pas
		var ha := sommet(e, monde, qa) - haut(e) + bas
		var hb := sommet(e, monde, qb) - haut(e) + bas
		_bloc(a, qa + nrm * d, qa - nrm * d, qb + nrm * d, qb - nrm * d, monde.hauteur(qa.x, qa.y) - 0.5, monde.hauteur(qb.x, qb.y) - 0.5, ha, hb, t, nrm, int(e.get("matiere", Kits.APPAREIL)), PIERRE, k == 0, k == nb - 1)
		var m := (qa + qb) * 0.5
		var pente := Transform3D(Basis(_v(t, (hb - ha) / pas), Vector3.UP, _v(nrm, 0.0) * (1.0 if t.cross(nrm) > 0.0 else -1.0)), _v(m, (ha + hb) * 0.5 - 0.02))
		a.piece("Prop_MetalFence_Simple", pente * Transform3D(Basis().scaled(Vector3(pas / 1.95, (haut(e) - bas) / 2.87, 0.7)), Vector3.ZERO), {Kits.FERRONNERIE: FER})


static func _haie(a: Kits.Assemblage, e: Dictionary, monde: Monde, p0: Vector2, p1: Vector2, u0: float, u1: float) -> void:
	var t := (p1 - p0).normalized()
	var nrm := Vector2(-t.y, t.x)
	var nb := maxi(1, roundi((u1 - u0) / 0.55))
	var d := ep(e) * 0.5
	for k in nb:
		var ua := lerpf(u0, u1, float(k) / nb) - 0.04
		var ub := lerpf(u0, u1, float(k + 1) / nb) + 0.04
		var qa := p0 + t * ua
		var qb := p0 + t * ub
		var h := absi(hash(Vector2i(roundi(qa.x * 9.0), roundi(qa.y * 9.0))))
		var g := d * (0.92 + (h % 17) / 100.0)
		var gg := d * (0.92 + (h / 17 % 17) / 100.0)
		var pl := ((h / 300) % 13) / 100.0 - 0.06
		var col: Color = VERTS[h % 3]
		var ya := monde.hauteur(qa.x, qa.y) - 0.2
		var yb := monde.hauteur(qb.x, qb.y) - 0.2
		var ha := sommet(e, monde, qa) + pl
		var hb := sommet(e, monde, qb) + pl
		var ch := 0.14                 # les arêtes du haut sont arrondies
		_bloc(a, qa + nrm * g, qa - nrm * gg, qb + nrm * g, qb - nrm * gg, ya, yb, ha - ch, hb - ch, t, nrm, Kits.UNI, col)
		_bloc(a, qa + nrm * (g - ch) + t * 0.03, qa - nrm * (gg - ch) + t * 0.03, qb + nrm * (g - ch) - t * 0.03, qb - nrm * (gg - ch) - t * 0.03, ha - ch - 0.01, hb - ch - 0.01, ha, hb, t, nrm, Kits.UNI, col.lightened(0.07))
