class_name Aimant
extends RefCounted
## Les pièces du kit s'emboîtent : murs de 2 m sur 3 m, angles, planchers, encorbellements, balcons. Chaque pièce se cale sur le
## quadrillage de ce qu'on vise : une autre pièce, un mur de maison tracé, un bâtiment tout fait.
##
## Le repère d'un quadrillage : le milieu du pied d'un mur de 2 m, son x le long du mur, son z vers la rue. Les murs du même sens
## y ont donc un x pair, les angles un x impair, le plancher d'une case est à un pas derrière ou devant.
## « aimant » dans le catalogue : mur, angle, sol, porte (origine sur la charnière), pignon, libre (au pas d'un mètre).

const LOIN := 3.6
const CHARNIERE := 0.51


static func genre(c: String) -> String:
	return str(FormesCreation.fiche(c).get("aimant", ""))


## Où la pièce c se cale, sous le point touché (hit : {id, p, n}) ; tour : l'angle voulu, en degrés. {x, y, z, a}, ou {} : rien à portée.
static func place(cr: Creatif, c: String, hit: Dictionary, tour: float, absolu: bool, sauf := []) -> Dictionary:
	var G := genre(c)
	if G == "":
		return {}
	var R := repere(cr, hit, sauf)
	if R.is_empty():
		return {}
	var a0: float = R.a
	var q := roundi(((tour - rad_to_deg(a0)) if absolu else tour) / 90.0)
	var a := a0 + q * PI * 0.5
	var p: Vector3 = hit.p
	var l := Basis(Vector3.UP, -a0) * (p - (R.o as Vector3))
	var impair := posmod(q, 2) == 1
	var x := roundf(l.x)
	var z := roundf(l.z)
	match G:
		"mur", "porte":
			if impair:
				z = 2.0 * roundf((l.z - 1.0) * 0.5) + 1.0
			else:
				x = 2.0 * roundf(l.x * 0.5)
		"angle":
			x = 2.0 * roundf((l.x - 1.0) * 0.5) + 1.0
		"sol":
			x = 2.0 * roundf(l.x * 0.5)
			z = 2.0 * roundf((l.z - 1.0) * 0.5) + 1.0
	var haut: bool = (hit.n as Vector3).y > 0.5
	var k := roundi(l.y / 3.0) if haut else floori((l.y + 0.2) / 3.0)
	var F := FormesCreation.fiche(c)
	if G == "mur" and not F.get("mur", false) and str(F.get("famille", "")) in ["Murs", "Encorbellements"]:
		if int(R.get("etages", 0)) > k and is_zero_approx(z) and not haut:            # sur le mur d'une maison : au-dessus d'elle
			k = int(R.etages)
		for essai in 5:
			if not _pris(cr, R, Vector3(x, k * 3.0, z), a, sauf):
				break
			k += 1
	var w: Vector3 = (R.o as Vector3) + Basis(Vector3.UP, a0) * Vector3(x, k * 3.0, z)
	if G == "porte":
		w += Basis(Vector3.UP, a) * Vector3(-CHARNIERE, 0, 0)
	return {"x": w.x, "y": w.y, "z": w.z, "a": fposmod(rad_to_deg(a), 360.0)}


## Un mur du kit est-il déjà là ?
static func _pris(cr: Creatif, R: Dictionary, l: Vector3, a: float, sauf: Array) -> bool:
	var w: Vector3 = (R.o as Vector3) + Basis(Vector3.UP, R.a) * l
	for id in cr.creation.elements:
		var e: Dictionary = cr.creation.elements[id]
		if e.g != "objet" or id in sauf or Vector3(float(e.x), float(e.y), float(e.z)).distance_squared_to(w) > 0.04:
			continue
		if genre(str(e.c)) == "mur" and str(FormesCreation.fiche(str(e.c)).get("famille", "")) in ["Murs", "Encorbellements"] and absf(angle_difference(a, deg_to_rad(float(e.a)))) < 0.1:
			return true
	return false


## Le quadrillage de ce qu'on vise : {o, a, etages}. L'objet touché d'abord, sinon le plus proche.
static func repere(cr: Creatif, hit: Dictionary, sauf := []) -> Dictionary:
	var E: Dictionary = cr.creation.elements
	var p: Vector3 = hit.p
	if hit.id != 0 and E.has(hit.id):
		var r := _de(cr, int(hit.id), p)
		if not r.is_empty():
			return r
	var res := {}
	var court := LOIN
	for id in E:
		var e: Dictionary = E[id]
		if id in sauf or not e.g in ["objet", "mur", "batiment"]:
			continue
		if e.g == "objet" and (genre(str(e.c)) in ["", "libre"] or absf(float(e.y) - p.y) > 6.5):
			continue
		if e.g == "batiment" and Vector2(float(e.x) - p.x, float(e.z) - p.z).length() > 26.0:
			continue
		var r := _de(cr, id, p)
		if r.is_empty():
			continue
		var d := Vector2(r.pres.x - p.x, r.pres.y - p.z).length()
		if d < court:
			court = d
			res = r
	return res


## pres : le point de cet élément le plus proche, vu de dessus.
static func _de(cr: Creatif, id: int, p: Vector3) -> Dictionary:
	var e: Dictionary = cr.creation.elements[id]
	var q := Vector2(p.x, p.z)
	match str(e.g):
		"objet":
			var G := genre(str(e.c))
			if G == "" or not is_equal_approx(float(e.get("e", 1.0)), 1.0) or e.has("rx") or e.has("rz"):
				return {}
			var a := deg_to_rad(float(e.a))
			var o := Vector3(float(e.x), float(e.y), float(e.z)) + Basis(Vector3.UP, a) * Vector3({"angle": -1.0, "porte": CHARNIERE}.get(G, 0.0), 0, {"sol": 1.0}.get(G, 0.0))
			return {"o": o, "a": a, "pres": Vector2(float(e.x), float(e.z))}
		"mur":
			if not FormesMaison.est(e) or e.has("dans"):
				return {}
			var y := FormesMaison.base(e, cr.monde)
			var N := FormesMaison.niveaux(e)
			var pts := FormesMaison.contour(e, clampi(floori((p.y - y + 0.2) / 3.0), 0, N - 1))
			var res := {}
			var court := INF
			for s in FormesMurs.nb_cotes(e):
				var a := pts[s]
				var b := pts[(s + 1) % pts.size()]
				var c := Geometry2D.get_closest_point_to_segment(q, a, b)
				if c.distance_to(q) >= court or a.distance_to(b) < 0.3:
					continue
				court = c.distance_to(q)
				var n := FormesMurs._normale(a, b, FormesMurs.sens(e))
				var u := a.distance_to(c)
				var ici := (a + b) * 0.5
				for d in FormesMaison.decouper(a.distance_to(b)):
					if u >= float(d.u) - 0.001 and d.coupe == 0.0:
						ici = a + (b - a).normalized() * (float(d.u) + float(d.l) * 0.5)
				res = {"o": Vector3(ici.x, y, ici.y), "a": atan2(n.x, n.y), "etages": N, "pres": c}
			return res
		"batiment":
			var s := Creation.emprise(e)
			var l := Batiments.vers_plan(s, p.x, p.z)
			var W := float(s.w) * 2.0
			var D := float(s.d) * 2.0
			var dans := l.clamp(Vector2.ZERO, Vector2(W, D))
			var o := Batiments.vers_monde(s, 1.0, 0.0)
			return {"o": Vector3(o.x, Creation.base_y(e, cr.monde), o.y), "a": float(s.a), "etages": int(Creation.plan_de(e).get("etages", 1)) if str(e.get("habit", "ville")) == "ville" else 1, "pres": Batiments.vers_monde(s, dans.x, dans.y)}
	return {}


# ================================================================ sur un toit
## Le pan de toit sous ce point : {p (sur le pan), n (sa vraie pente, pas celle d'une tuile)}, ou {}.
static func pan(cr: Creatif, hit: Dictionary, sauf := []) -> Dictionary:
	var e: Dictionary = cr.creation.elements.get(hit.id, {})
	if not e.get("g", "") in ["mur", "batiment"] or (e.g == "mur" and not FormesMaison.est(e)):
		return {}
	var p: Vector3 = hit.p
	var l := []
	for i in range(-3, 4):
		for j in range(-3, 4):
			var h := cr.vue.viser(p + Vector3(i * 0.21, 2.5, j * 0.21), Vector3.DOWN, sauf, VueCreation.PLEIN, 5.0)
			if not h.is_empty() and h.id == hit.id:
				l.append((h.p as Vector3) - p)
	if l.size() < 12:
		return {}
	var g := _pente(l)
	l = l.filter(func(q): return absf(q.y - g.x * q.x - g.y * q.z - g.z) < 0.35)          # l'autre côté du faîte ne compte pas
	if l.size() < 8:
		return {}
	g = _pente(l)
	var bas := -Vector2(g.x, g.y)
	if bas.length() < 0.17:
		return {}
	var tg := bas.length()
	var dirs := []
	if e.g == "mur":
		var q := FormesMaison.sommet(e)
		for s in q.size():
			dirs.append(FormesMurs._normale(q[s], q[(s + 1) % q.size()], FormesMurs.sens(e)))
		tg = tan(deg_to_rad(clampf(float(e.get("pente", 40.0)), 15.0, 60.0)))
	else:
		for k in 4:
			dirs.append(Vector2.from_angle(PI * 0.5 * k - deg_to_rad(float(e.get("a", 0.0)))))
	var d := bas.normalized()
	var mieux := 0.9
	for x: Vector2 in dirs:                                # la pente descend vers un des murs : lequel ?
		if x.dot(bas.normalized()) > mieux:
			mieux = x.dot(bas.normalized())
			d = x
	return {"p": Vector3(p.x, p.y + g.z, p.z), "n": Vector3(d.x * tg, 1.0, d.y * tg).normalized()}


## Le plan y = a x + b z + c au plus près de ces points : (a, b, c).
static func _pente(l: Array) -> Vector3:
	var A := Basis()
	A.x = Vector3.ZERO
	A.y = Vector3.ZERO
	A.z = Vector3.ZERO
	var v := Vector3.ZERO
	for q: Vector3 in l:
		var u := Vector3(q.x, q.z, 1.0)
		A.x += u * u.x
		A.y += u * u.y
		A.z += u * u.z
		v += u * q.y
	return A.inverse() * v if absf(A.determinant()) > 1e-6 else Vector3.ZERO


## Une lucarne, une cheminée : elle regarde le bas de la pente, et son pied entre assez dans le toit pour ne laisser aucun jour.
## T, dans le catalogue : tourne (degrés), bas (points du dessous, [x, y]) ; pente : le modèle se taille à celle du toit.
static func sur_le_toit(T: Dictionary, p: Vector3, n: Vector3, tour: float) -> Dictionary:
	var bas := Vector2(n.x, n.z).normalized()
	var pente := Vector2(n.x, n.z).length() / maxf(0.05, n.y)
	var a := rad_to_deg(atan2(bas.x, bas.y)) + float(T.get("tourne", 0.0))
	var res := {"x": p.x, "y": p.y, "z": p.z, "a": fposmod(a + tour, 360.0)}
	if T.has("bas"):
		var sens := Vector2(cos(deg_to_rad(a)), -sin(deg_to_rad(a))).dot(bas)          # l'axe x de la pièce descend-il ?
		var enfonce := INF
		for q in T.bas:
			enfonce = minf(enfonce, -float(q[0]) * sens * pente - float(q[1]))
		res.y += enfonce - 0.03
	if T.get("pente", false):
		res.p = {"pente": roundf(rad_to_deg(atan(pente)))}
	return res
