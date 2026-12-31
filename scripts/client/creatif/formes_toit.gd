class_name FormesToit
extends RefCounted
## Le dessus d'une maison tracée (FormesMaison) : un toit sur n'importe quelle forme (Toits), ou une terrasse et son
## garde-corps. Là où un étage à part est posé (« sur »), le toit s'arrête contre lui et la terrasse le contourne.

const Z0 := FormesMaison.Z0
const Z1 := FormesMaison.Z1
const P := FormesMaison.P
const DEBORD := 0.45                # le toit dépasse des murs
const RIVE := 0.35                  # et des pignons


# ================================================================ ce qui reste à couvrir
## Ce contour sans les étages posés dessus : [{contours: [extérieur, trous…], cotes: [[côté de la maison, ou -1 : mur de l'étage]…]}]
static func pieces(p: PackedVector2Array, sur: Array) -> Array:
	var dehors := [direct(p)]
	var trous := []
	for q in sur:
		var suite := []
		for m in dehors:
			for x in Geometry2D.clip_polygons(m, q):
				if Toits.aire(x) > 0.0:
					suite.append(x)
				else:
					trous.append(x)
		dehors = suite
	var res := []
	for m in dehors:
		m = _net(m)
		var tour := 0.0
		for k in m.size():
			tour += m[k].distance_to(m[(k + 1) % m.size()])
		if m.size() < 3 or 2.0 * Toits.aire(m) / maxf(tour, 0.01) < 0.3:      # un filet le long d'un mur
			continue
		var C := [m]
		for x in trous:
			var h := _net(x)
			if h.size() > 2 and absf(Toits.aire(h)) > 0.1 and Geometry2D.is_point_in_polygon(h[0], m):
				C.append(h)
		res.append({"contours": C, "cotes": C.map(func(c): return _cotes(c, p))})
	return res


## Dans le sens où l'aire est positive.
static func direct(p: PackedVector2Array) -> PackedVector2Array:
	if Toits.aire(p) >= 0.0:
		return p
	var q := p.duplicate()
	q.reverse()
	return q


## Sans points doubles, ni ces langues de quelques millimètres que laisse la découpe le long de deux murs presque confondus.
static func _net(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	var k := 0
	var vus := 0
	while q.size() > 2 and vus < q.size():
		k = k % q.size()
		var a := q[(k - 1 + q.size()) % q.size()]
		var v := q[k]
		var b := q[(k + 1) % q.size()]
		var langue := false
		if (v - a).dot(b - v) < 0.0:
			langue = Geometry2D.get_closest_point_to_segment(b, a, v).distance_to(b) < 0.04 or Geometry2D.get_closest_point_to_segment(a, v, b).distance_to(a) < 0.04
		if a.distance_to(v) < 0.04 or langue:
			q.remove_at(k)
			k += q.size() - 1
			vus = 0
		else:
			k += 1
			vus += 1
	return q


## Pour chaque côté de c : le côté de la maison p qu'il longe, ou -1.
static func _cotes(c: PackedVector2Array, p: PackedVector2Array) -> Array:
	var r := []
	for k in c.size():
		var a := c[k]
		var b := c[(k + 1) % c.size()]
		var ici := -1
		var court := 0.05
		for s in p.size():
			var e := p[(s + 1) % p.size()]
			var d := maxf(Geometry2D.get_closest_point_to_segment(a, p[s], e).distance_to(a), Geometry2D.get_closest_point_to_segment(b, p[s], e).distance_to(b))
			if d < court:
				court = d
				ici = s
		r.append(ici)
	return r


## Là où deux bords décalés vers dehors (de `off`) se croisent, au point k.
static func coin(c: PackedVector2Array, k: int, off: float) -> Vector2:
	var n := c.size()
	var t0 := (c[k] - c[(k - 1 + n) % n]).normalized()
	var t1 := (c[(k + 1) % n] - c[k]).normalized()
	var n0 := Vector2(t0.y, -t0.x)
	var n1 := Vector2(t1.y, -t1.x)
	var u := n0 + n1
	if u.length() < 0.3:
		return c[k] + n1 * off
	return c[k] + u.normalized() * off / maxf(0.35, u.normalized().dot(n1))


# ================================================================ toit
## Les côtés en pignon d'une maison (numéros).
static func pignons(e: Dictionary) -> Array:
	return (e.get("pignons", []) as Array).map(func(x): return int(x))


## Rend "" quand tout va, ou ce qui n'a pas pu se faire.
static func toit(a: Kits.Assemblage, e: Dictionary, p: PackedVector2Array, sur: Array, y: float, genre: String, mat: String, T: Dictionary, g: int, bois: Color, vite := false) -> String:
	var pe := deg_to_rad(clampf(float(e.get("pente", 40.0)), 12.0, 65.0))
	var souci := ""
	for m in pieces(p, sur):
		var pig := pignons(e)
		var R := {}
		var debord := DEBORD
		var large := clampf(1.6 * _plus_aigu(m.contours[0]) - Z1, 0.05, DEBORD)      # un angle très pointu ferait un bec : on déborde moins
		for essai in [[pig, large, minf(large, RIVE)], [pig, 0.05, 0.05], [[], large, RIVE], [[], 0.05, 0.05]]:
			debord = essai[1]
			var pans := []
			for i in m.contours.size():
				pans.append(m.cotes[i].map(func(s): return {"vite": 0.0, "sort": 0.0} if s < 0 else ({"vite": 0.0, "sort": Z1 + float(essai[2])} if s in essai[0] else {"vite": 1.0, "sort": Z1 + float(essai[1])})))
			if not pans.any(func(l): return l.any(func(x): return x.vite > 0.0)):
				continue
			R = Toits.calculer(m.contours, pans, debord + float(e.toit_max) / tan(pe) if float(e.get("toit_max", 0.0)) > 0.0 else INF)
			if not R.is_empty():
				if essai[0] != pig:
					souci = "pignon"
				pig = essai[0]
				break
		if R.is_empty():
			souci = "forme"
			_plat(a, m, y + 0.1)
			continue
		_dessiner(a, m, R, pig, y, pe, debord, genre, mat, T, g, bois, vite)
	return souci


static func _dessiner(a: Kits.Assemblage, m: Dictionary, R: Dictionary, pig: Array, y: float, pe: float, debord: float, genre: String, mat: String, T: Dictionary, g: int, bois: Color, vite: bool) -> void:
	var teinte: Color = HabitVille.TOITS[(g / 3) % HabitVille.TOITS.size()] if genre == "toit_tuile" else Color.WHITE
	var haut := y + HabitVille.RELEVE - debord * tan(pe)          # l'altitude au ras du débord
	var alt := func(q: Vector3) -> Vector3: return Vector3(q.x, haut + q.y * tan(pe), q.z)
	var mont := []
	var nor := []
	for f in R.faces:
		var d: Vector2 = f.dedans
		mont.append(Vector3(d.x * cos(pe), sin(pe), d.y * cos(pe)))
		nor.append(Vector3(-d.x * sin(pe), cos(pe), -d.y * sin(pe)))
		_pan(a, f, alt.call(f.p[0]), mont.back(), nor.back(), pe, genre, teinte, bois, vite)
	for x in R.aretes:
		var A: Vector3 = alt.call(x.a)
		var B: Vector3 = alt.call(x.b)
		var L := A.distance_to(B)
		if L < 0.12:
			continue
		var dir := (B - A) / L
		var F: Array = x.f.filter(func(i): return i >= 0)
		if F.is_empty() or x.plat:
			continue
		var up := Vector3.ZERO
		for i in F:
			up += nor[i]
		up = (up - dir * up.dot(dir)).normalized()
		var base := Transform3D(Basis(dir, up, dir.cross(up)), A)
		if F.size() == 1:
			var contre: bool = x.has("bord") and int(m.cotes[x.bord[0]][x.bord[1]]) < 0
			if contre:                                       # contre l'étage du dessus : une baguette
				a.poutre(Vector3(L, 0.12, 0.3), base * Transform3D(Basis(), Vector3(L * 0.5, 0.14, 0)), true, bois)
			else:
				a.poutre(Vector3(L + 0.06, 0.26, 0.09), base * Transform3D(Basis(), Vector3(L * 0.5, 0.0, 0)), false, bois)
			continue
		if x.creux:
			continue
		if genre == "toit_tuile":
			var f := Kits.Assemblage.new()
			HabitVille._faitieres(f, Vector3(0, 0.05, 0), 0.0, L, teinte)
			a.forme(f.en_forme(), base)
		else:
			var gros := genre == "toit_chaume"
			for i in F:
				var w: Vector3 = nor[i].cross(dir)
				var centre := Vector3.ZERO
				for q in R.faces[i].p:
					centre += alt.call(q) / R.faces[i].p.size()
				if w.dot(centre - A) < 0.0:
					w = -w
				var s: Vector3 = w * (0.45 if gros else 0.22) + nor[i] * (0.345 if gros else 0.1)
				var h: Vector3 = up * (0.44 if gros else 0.14)
				var q := [A + h, B + h, B + s, A + s]
				var c := Kits.CHAUME if gros else Kits.PLANCHES
				if (q[2] - q[0]).cross(q[1] - q[0]).dot(up) < 0.0:
					q = [q[1], q[0], q[3], q[2]]
				a.quad(q, [Vector2(0, 0.02), Vector2(L * 0.5, 0.02), Vector2(L * 0.5, 0.24), Vector2(0, 0.24)], c, Color(1.02, 0.94, 0.82) if gros else HabitVille._bardeau(1))
	for q in R.plat:                                      # toit coupé : le haut est plat
		var h := haut + float(R.fin) * tan(pe)
		FormesMaison._sol(a, q, h + 0.16, "dalles" if genre == "toit_tuile" else "plancher", true, [])
		for k in q.size():
			var c0: Vector2 = q[k]
			var c1: Vector2 = q[(k + 1) % q.size()]
			var t := (c1 - c0).normalized()
			a.poutre(Vector3(c0.distance_to(c1) + 0.14, 0.24, 0.2), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3((c0.x + c1.x) * 0.5, h + 0.1, (c0.y + c1.y) * 0.5)), true, bois)
	# le haut des murs : une sablière sous chaque pan, et le mur qui monte sous un pignon
	for i in m.contours.size():
		var c: PackedVector2Array = m.contours[i]
		for k in c.size():
			var s: int = m.cotes[i][k]
			if s < 0:
				continue
			var q0 := c[k]
			var q1 := c[(k + 1) % c.size()]
			var t := (q1 - q0).normalized()
			if s in pig:
				_pignon(a, R, coin(c, k, Z1), coin(c, (k + 1) % c.size(), Z1), coin(c, k, Z0), coin(c, (k + 1) % c.size(), Z0), y, haut, tan(pe), mat, T, bois)
			else:
				var n := Vector2(t.y, -t.x)
				var o := (q0 + q1) * 0.5 + n * (Z0 + Z1) * 0.5
				a.poutre(Vector3(q0.distance_to(q1) + 0.1, 0.17, Z1 - Z0 - 0.04), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(o.x, y + 0.085, o.y)), false, bois)


## Un pan : couverture, voliges, chevrons.
static func _pan(a: Kits.Assemblage, f: Dictionary, A: Vector3, mont: Vector3, nor: Vector3, pe: float, genre: String, teinte: Color, bois: Color, vite: bool) -> void:
	var dr := mont.cross(nor)
	var h := Vector2(dr.x, dr.z)
	var x0 := h.dot(Vector2(f.p[0].x, f.p[0].z))
	var poly := PackedVector2Array()                       # le pan à plat : le long du mur, le long de la pente
	var vu := PackedVector2Array()                         # vu de dessus
	for q: Vector3 in f.p:
		poly.append(Vector2(h.dot(Vector2(q.x, q.z)) - x0, q.y / cos(pe)))
		vu.append(Vector2(q.x, q.z))
	var x_min := INF
	var x_max := -INF
	var long := 0.0
	for q in poly:
		x_min = minf(x_min, q.x)
		x_max = maxf(x_max, q.x)
		long = maxf(long, q.y)
	var pt := func(x: float, l: float, n: float) -> Vector3: return A + dr * x + mont * l + nor * n
	# voliges, vues de dessous (et de dessus tant qu'on étire le mur)
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		var t := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]].map(func(q): return pt.call(q.x, q.y, 0.0))
		FormesMurs._face(a, [t[0], t[1], t[2], t[2]], -nor, dr, mont, Kits.PLANCHES, Color(1.15, 1.05, 0.95))
		if vite:
			var d := t.map(func(q): return q + nor * 0.12)
			FormesMurs._face(a, [d[0], d[1], d[2], d[2]], nor, dr, -mont, {"toit_tuile": Kits.TUILES, "toit_chaume": Kits.CHAUME}.get(genre, Kits.PLANCHES), teinte)
	if vite:
		return
	var bx := Basis(dr, nor, dr.cross(nor))
	for k in range(ceili((x_min + 0.15) / 0.8), floori((x_max - 0.15) / 0.8) + 1):
		var l := []
		for j in poly.size():
			var q0 := poly[j]
			var q1 := poly[(j + 1) % poly.size()]
			if (q0.x > k * 0.8) != (q1.x > k * 0.8):
				l.append(lerpf(q0.y, q1.y, (k * 0.8 - q0.x) / (q1.x - q0.x)))
		l.sort()
		for j in range(0, l.size() - 1, 2):
			if l[j + 1] - l[j] > 0.35:
				a.poutre(Vector3(0.1, 0.12, l[j + 1] - l[j] - 0.06), Transform3D(bx, pt.call(k * 0.8, (l[j] + l[j + 1]) * 0.5, -0.07)), false, bois)
	a.poutre(Vector3(poly[0].distance_to(poly[1]) - 0.04, 0.16, 0.05), Transform3D(Basis(dr, Vector3.UP, dr.cross(Vector3.UP)), pt.call((poly[0].x + poly[1].x) * 0.5, 0.03, -0.06)), false, bois)
	# la couverture, taillée au bord du pan
	var r := Kits.Assemblage.new()
	if genre == "toit_chaume":
		HabitVille._chaume(r, pt, x_min - 0.5, x_max + 0.5, long + 0.3, true)
	else:
		var rang_h := 0.62 if genre == "toit_tuile" else 0.38
		var nr := maxi(1, ceili(long / rang_h))
		for k in nr:
			var l0 := k * rang_h
			var l1 := minf(l0 + rang_h, long)
			var g0 := INF
			var g1 := -INF
			for j in poly.size():
				var q0 := poly[j]
				var q1 := poly[(j + 1) % poly.size()]
				for q in [q0] + [l0, l1].filter(func(v): return (q0.y > v) != (q1.y > v)).map(func(v): return q0.lerp(q1, (v - q0.y) / (q1.y - q0.y))):
					if q.y > l0 - 0.01 and q.y < l1 + 0.01:
						g0 = minf(g0, q.x)
						g1 = maxf(g1, q.x)
			if g1 - g0 < 0.02:
				continue
			var ici := func(x: float, l: float, n: float) -> Vector3: return A + dr * x + mont * (l + l0) + nor * n
			if genre == "toit_tuile":
				HabitVille._tuiles(r, ici, floorf(g0 / 0.4) * 0.4, ceilf(g1 / 0.4) * 0.4, rang_h, teinte, k)
			else:
				HabitVille._bardeaux(r, ici, floorf(g0 / 1.38) * 1.38, ceilf(g1 / 0.4) * 0.4, rang_h, k)
	var morceaux := [vu] if convexe(vu) else Geometry2D.decompose_polygon_in_convex(vu)
	for m in morceaux:
		var plans := []
		var sg := signf(Toits.aire(m))
		for k in m.size():
			var q0: Vector2 = m[k]
			var q1: Vector2 = m[(k + 1) % m.size()]
			if q0.distance_to(q1) < 0.01:
				continue
			var t := (q1 - q0).normalized()
			var n := Vector2(t.y, -t.x) * sg
			var egout: bool = absf(n.dot(f.dedans) + 1.0) < 0.001 and absf(n.dot(q0 - vu[0])) < 0.02       # le bas : il déborde un peu
			plans.append(Vector4(n.x, 0, n.y, n.dot(q0) + (0.3 if egout else 0.0)))
		var c := r
		if morceaux.size() > 1:
			c = Kits.Assemblage.new()
			c.forme(r.en_forme())
		for k in range(0, plans.size(), 7):
			c.tailler(plans.slice(k, k + 7))
		if not c.v.is_empty():
			a.forme(c.en_forme())


## Le sinus du demi-angle le plus pointu d'un contour.
static func _plus_aigu(p: PackedVector2Array) -> float:
	var s := 1.0
	for k in p.size():
		var a := (p[(k - 1 + p.size()) % p.size()] - p[k]).normalized()
		var b := (p[(k + 1) % p.size()] - p[k]).normalized()
		s = minf(s, sin(acos(clampf(a.dot(b), -1.0, 1.0)) * 0.5))
	return s


static func convexe(p: PackedVector2Array) -> bool:
	var s := signf(Toits.aire(p))
	for k in p.size():
		if (p[(k + 1) % p.size()] - p[k]).normalized().cross((p[(k + 2) % p.size()] - p[(k + 1) % p.size()]).normalized()) * s < -0.002:
			return false
	return true


## Le mur continue jusque sous le toit. e0-e1 : son nu extérieur ; i0-i1 : l'intérieur.
static func _pignon(a: Kits.Assemblage, R: Dictionary, e0: Vector2, e1: Vector2, i0: Vector2, i1: Vector2, y: float, haut: float, pente: float, mat: String, T: Dictionary, bois: Color) -> void:
	var co := FormesMaison.couche_de(mat)
	var t := (e1 - e0).normalized()
	var n := Vector3(t.y, 0, -t.x)
	for x in [[e0, e1, n], [i0, i1, -n]]:
		var q0: Vector2 = x[0]
		var q1: Vector2 = x[1]
		var L := q0.distance_to(q1)
		var u := [0.004, 0.996]
		for r in R.aretes:
			var c: Variant = Geometry2D.segment_intersects_segment(q0, q1, Vector2(r.a.x, r.a.z), Vector2(r.b.x, r.b.z))
			if c != null:
				u.append(clampf(q0.distance_to(c) / L, 0.004, 0.996))
		u.sort()
		var pts := []                                         # [place, altitude]
		for v in u:
			if pts.is_empty() or v - pts.back()[0] > 0.004:
				var av := -1.0
				for d in [0.0, 0.002, -0.002]:
					av = maxf(av, Toits.avancee(R, q0.lerp(q1, clampf(v + d, 0.0, 1.0))))
				pts.append([v, haut + av * pente - 0.02 if av >= 0.0 else y])
		for k in pts.size() - 1:
			var A := q0.lerp(q1, pts[k][0] if k > 0 else 0.0)
			var B := q0.lerp(q1, pts[k + 1][0] if k < pts.size() - 2 else 1.0)
			var hA := maxf(y, pts[k][1])
			var hB := maxf(y, pts[k + 1][1])
			if hA - y < 0.01 and hB - y < 0.01:
				continue
			FormesMurs._face(a, [Vector3(A.x, hA, A.y), Vector3(B.x, hB, B.y), Vector3(B.x, y, B.y), Vector3(A.x, y, A.y)], x[2], Vector3(t.x, 0, t.y), Vector3.DOWN, co, T.get(co, Color.WHITE))
			if x[2] == n and co in [Kits.ENDUIT, Kits.PLANCHES]:       # pans de bois
				var o := n * 0.02
				if k > 0 and hA - y > 0.4:
					a.poutre(Vector3(0.18, hA - y, 0.14), Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), Vector3(A.x, (y + hA) * 0.5, A.y) + o), false, bois)
				if A.distance_to(B) > 2.6:
					var M := A.lerp(B, 0.5)
					var hM := (hA + hB) * 0.5
					a.poutre(Vector3(0.15, hM - y, 0.12), Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), Vector3(M.x, (y + hM) * 0.5, M.y) + o), false, bois)
		if x[2] == n and co in [Kits.ENDUIT, Kits.PLANCHES]:
			var M := q0.lerp(q1, 0.5)
			a.poutre(Vector3(L, 0.2, 0.14), Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), Vector3(M.x, y + 0.1, M.y) + n * 0.02), false, bois)


# ================================================================ terrasse
static func _plat(a: Kits.Assemblage, m: Dictionary, y: float) -> void:
	for q in sans_trou(m.contours):
		FormesMaison._sol(a, q, y, "plancher", true, [])


## Un contour et ses trous en morceaux pleins : on coupe à travers chaque trou.
static func sans_trou(contours: Array) -> Array:
	var res := [contours[0]]
	for k in range(1, contours.size()):
		var h: PackedVector2Array = contours[k]
		var c := Vector2.ZERO
		for q in h:
			c += q / h.size()
		var G := 300.0
		var suite := []
		for z in [PackedVector2Array([c + Vector2(-G, -G), c + Vector2(0, -G), c + Vector2(0, G), c + Vector2(-G, G)]), PackedVector2Array([c + Vector2(0, -G), c + Vector2(G, -G), c + Vector2(G, G), c + Vector2(0, G)])]:
			for m in res:
				for x in Geometry2D.intersect_polygons(m, z):
					for w in Geometry2D.clip_polygons(x, h):
						if Toits.aire(w) > 0.0:
							suite.append(w)
		res = suite
	return res


## Le sol de la terrasse jusqu'au nu des murs, et un garde-corps au bord, sauf contre l'étage du dessus.
static func terrasse(a: Kits.Assemblage, e: Dictionary, p: PackedVector2Array, sur: Array, y: float, mat: String, T: Dictionary, bois: Color, trous: Array) -> void:
	var c := direct(p)
	var large := PackedVector2Array()
	for k in c.size():
		large.append(coin(c, k, Z1 + 0.03))
	var genre := str(e.get("sol_haut", "dalles" if mat in ["pierre", "pierre_taille", "brique"] else "plancher"))
	for m in pieces(large, sur):
		for q in sans_trou(m.contours):
			FormesMaison._sol(a, q, y + 0.02, genre, true, trous)
	var pierre := genre != "plancher"
	for k in large.size():                                 # la rive : un bandeau de pierre ou une poutre
		var q0 := large[k]
		var q1 := large[(k + 1) % large.size()]
		var t := (q1 - q0).normalized()
		var M := Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3((q0.x + q1.x) * 0.5, y - 0.07, (q0.y + q1.y) * 0.5))
		if pierre:
			a.boite(Vector3(q0.distance_to(q1) + 0.08, 0.17, 0.1), M, Kits.APPAREIL, Color(1.15, 1.1, 1.04), true)
		else:
			a.poutre(Vector3(q0.distance_to(q1) + 0.08, 0.18, 0.1), M, true, bois)
	for x in gardes(e, p, sur):
		x.M.origin.y = y + 0.02
		garde(a, x.M, x.l, x.genre, mat, T, bois)


## Les morceaux de garde-corps : [{s, k, l, M, genre}]. Un morceau ôté est « vide » dans pans, à l'étage du dessus.
static func gardes(e: Dictionary, p: PackedVector2Array, sur: Array) -> Array:
	var res := []
	var style := str(e.get("garde", "bois"))
	var N := FormesMaison.niveaux(e)
	var sg := FormesMurs.sens(e)
	var gros := []
	for q in sur:
		gros.append_array(Geometry2D.offset_polygon(q, 0.3))
	for s in p.size():
		var p0 := p[s]
		var p1 := p[(s + 1) % p.size()]
		var L := p0.distance_to(p1)
		if L < 0.05:
			continue
		var t := (p1 - p0) / L
		var n := FormesMurs._normale(p0, p1, sg)
		var l := FormesMaison.decouper(L)
		for k in l.size():
			var quoi := str(e.get("pans", {}).get("%d:%d:%d" % [s, k, N], ""))
			var ici := style if not quoi in ["vide", "garde"] else ("" if quoi == "vide" else (style if style != "" else "bois"))
			if ici == "":
				continue
			var bouts := [PackedVector2Array([p0 + t * float(l[k].u), p0 + t * (float(l[k].u) + float(l[k].l))])]
			for q in gros:
				var suite := []
				for b in bouts:
					suite.append_array(Geometry2D.clip_polyline_with_polygon(b, q))
				bouts = suite
			for b in bouts:
				var lg: float = b[0].distance_to(b[-1])
				if lg < 0.25:
					continue
				var c: Vector2 = (b[0] + b[-1]) * 0.5
				res.append({"s": s, "k": k, "l": lg, "genre": ici, "M": Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Vector3(c.x, 0, c.y))})
	return res


## Un morceau de garde-corps de l mètres, au milieu de son repère (z vers dehors).
static func garde(a: Kits.Assemblage, M: Transform3D, l: float, genre: String, mat: String, T: Dictionary, bois: Color) -> void:
	var z := (Z0 + Z1) * 0.5
	var co := FormesMaison.couche_de(mat)
	if co in [Kits.ENDUIT, Kits.PLANCHES] and genre != "bois":
		co = Kits.MOELLONS
	match genre:
		"muret", "creneaux":
			var h := 0.9 if genre == "muret" else 0.75
			a.boite(Vector3(l, h, 0.36), M * Transform3D(Basis(), Vector3(0, h * 0.5, z)), co, T.get(co, Color.WHITE))
			if genre == "muret":
				a.boite(Vector3(l + 0.02, 0.1, 0.46), M * Transform3D(Basis(), Vector3(0, h + 0.05, z)), Kits.APPAREIL, Color(1.2, 1.15, 1.08), true)
			else:
				var nb := maxi(1, roundi(l / 1.0))
				for k in nb:
					if k % 2 == 0 or nb == 1:
						var w := l / nb
						a.boite(Vector3(w, 0.65, 0.36), M * Transform3D(Basis(), Vector3(-l * 0.5 + w * (k + 0.5), h + 0.325, z)), co, T.get(co, Color.WHITE))
						a.boite(Vector3(w + 0.06, 0.08, 0.44), M * Transform3D(Basis(), Vector3(-l * 0.5 + w * (k + 0.5), h + 0.69, z)), Kits.APPAREIL, Color(1.2, 1.15, 1.08), true)
		_:
			for x in [-1.0, 1.0]:
				a.poutre(Vector3(0.12, 1.06, 0.12), M * Transform3D(Basis(), Vector3(x * (l * 0.5 - 0.02), 0.53, z)), true, bois)
			a.poutre(Vector3(l, 0.08, 0.14), M * Transform3D(Basis(), Vector3(0, 1.0, z)), true, bois)
			a.poutre(Vector3(l, 0.07, 0.08), M * Transform3D(Basis(), Vector3(0, 0.16, z)), true, bois)
			var nb := maxi(1, roundi(l / 0.24))
			for k in range(1, nb):
				a.poutre(Vector3(0.05, 0.8, 0.05), M * Transform3D(Basis(), Vector3(-l * 0.5 + l * k / nb, 0.58, z)), false, bois)
