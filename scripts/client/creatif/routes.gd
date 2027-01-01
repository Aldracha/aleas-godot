class_name Routes
extends RefCounted
## Les routes du mode créatif : rues, chemins, sentiers et places. Un élément {g: « route »} : genre (donnees/p26_creation.json,
## « routes »), points, larg, courbe (tracé souple ; sinon des bouts droits aux angles arrondis), ferme (en boucle), plein (la
## boucle est remplie : une place), bord (bordure), rang (au-dessus des autres). SolCreation les peint sur le terrain.

const ECHELLES := [0.12, 0.08, 0.15, 0.15, 0.58, 0.3, 0.5, 0.17]             # grandeur des matières du sol, comme dans MondeVisuel
const MATIERES := ["herbe", "roche", "terre", "sable", "pave", "dalles", "gravier", "boue"]

static var _mats := {}


static func est(e: Dictionary) -> bool:
	return e.get("g", "") == "route"


static func genre(e: Dictionary) -> Dictionary:
	return Creation.D().routes.get(str(e.get("genre", "terre")), Creation.D().routes.terre)


## Ce qui se trace comme une route et se retouche comme elle : routes, eaux, galeries.
static func trace(e: Dictionary) -> bool:
	return e.get("g", "") in ["route", "eau", "galerie"]


## Un chemin posé sous terre, sur le sol d'une galerie : chaque point a sa hauteur, comme ceux des galeries.
static func dessous(e: Dictionary) -> bool:
	return est(e) and e.has("ys")


static func larg(e: Dictionary) -> float:
	return float(e.get("larg", genre(e).larg))


static func plein(e: Dictionary) -> bool:
	return FormesMurs.ferme(e) and e.get("plein", false)


static func nom(e: Dictionary) -> String:
	return str(e.get("nom", "Place" if plein(e) else str(genre(e).nom)))


# ================================================================ tracé
## Le milieu de la route, un point tous les deux mètres environ. `cotes`, s'il est donné, reçoit le côté de chaque bout.
static func ligne(e: Dictionary, cotes := []) -> PackedVector2Array:
	var p := FormesMurs.points(e)
	var clos := FormesMurs.ferme(e)
	var n := p.size()
	var r := PackedVector2Array()
	if n < 2:
		return p
	if e.get("courbe", true) and n > 2:
		for s in (n if clos else n - 1):
			var a := p[(s - 1 + n) % n] if clos or s > 0 else p[0] * 2.0 - p[1]
			var b := p[s]
			var c := p[(s + 1) % n]
			var d := p[(s + 2) % n] if clos or s < n - 2 else c * 2.0 - b
			var nb := maxi(1, roundi(b.distance_to(c) / 2.0))
			for k in nb:
				r.append(_souple(a, b, c, d, float(k) / nb))
				cotes.append(s)
	else:
		for s in (n if clos else n - 1):
			var b := p[s]
			var c := p[(s + 1) % n]
			var L := b.distance_to(c)
			if L < 0.01:
				continue
			var ra := _rayon(p, s, clos, larg(e)) / L
			var rc := _rayon(p, (s + 1) % n, clos, larg(e)) / L
			if is_zero_approx(ra):
				r.append(b)
				cotes.append(s)
			else:                                         # l'angle, arrondi : de l'arrivée du côté d'avant au départ de celui-ci
				var a := p[(s - 1 + n) % n]
				var q0 := b + (a - b).normalized() * ra * L
				var q1 := b.lerp(c, ra)
				for k in 5:
					var t := k / 4.0
					r.append(q0.lerp(b, t).lerp(b.lerp(q1, t), t))
					cotes.append(s if k > 1 else (s - 1 + n) % n)
			var nb := maxi(1, roundi(L * (1.0 - ra - rc) / 4.0))
			for k in range(1, nb):
				r.append(b.lerp(c, lerpf(ra, 1.0 - rc, float(k) / nb)))
				cotes.append(s)
	if r.is_empty():                                # tous les points au même endroit
		return PackedVector2Array([p[0], p[0]])
	r.append(r[0] if clos else p[n - 1])
	return r


## Rayon de l'arrondi à cet angle (0 aux bouts).
static func _rayon(p: PackedVector2Array, k: int, clos: bool, l: float) -> float:
	var n := p.size()
	if not clos and (k == 0 or k == n - 1):
		return 0.0
	return minf(maxf(2.6, l * 0.6), minf(p[k].distance_to(p[(k - 1 + n) % n]), p[k].distance_to(p[(k + 1) % n])) * 0.45)


## Catmull-Rom « centripète » : passe par tous les points, sans boucle ni bosse quand ils sont inégalement espacés.
static func _souple(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var ta := 0.0
	var tb := ta + maxf(0.01, sqrt(a.distance_to(b)))
	var tc := tb + maxf(0.01, sqrt(b.distance_to(c)))
	var td := tc + maxf(0.01, sqrt(c.distance_to(d)))
	var x := lerpf(tb, tc, t)
	var a1 := a * ((tb - x) / (tb - ta)) + b * ((x - ta) / (tb - ta))
	var a2 := b * ((tc - x) / (tc - tb)) + c * ((x - tb) / (tc - tb))
	var a3 := c * ((td - x) / (td - tc)) + d * ((x - tc) / (td - tc))
	var b1 := a1 * ((tc - x) / (tc - ta)) + a2 * ((x - ta) / (tc - ta))
	var b2 := a2 * ((td - x) / (td - tb)) + a3 * ((x - tb) / (td - tb))
	return b1 * ((tc - x) / (tc - tb)) + b2 * ((x - tb) / (tc - tb))


## Au milieu du côté s, sur la route elle-même (là où se met la poignée blanche).
static func milieu(e: Dictionary, s: int) -> Vector2:
	var cotes := []
	var l := ligne(e, cotes)
	var ici := PackedVector2Array()
	for k in cotes.size():
		if cotes[k] == s:
			ici.append(l[k])
			ici.append(l[k + 1])
	if ici.is_empty():
		var p := FormesMurs.points(e)
		return p[s].lerp(p[(s + 1) % p.size()], 0.5)
	return ici[ici.size() / 2]


## Garde les points utiles d'un tracé fait à main levée (Douglas-Peucker).
static func simplifier(p: PackedVector2Array, ecart: float) -> PackedVector2Array:
	if p.size() < 3:
		return p
	var loin := 0.0
	var k := 0
	for i in range(1, p.size() - 1):
		var d := Geometry2D.get_closest_point_to_segment(p[i], p[0], p[p.size() - 1]).distance_to(p[i])
		if d > loin:
			loin = d
			k = i
	if loin <= ecart:
		return PackedVector2Array([p[0], p[p.size() - 1]])
	var a := simplifier(p.slice(0, k + 1), ecart)
	a.append_array(simplifier(p.slice(k), ecart).slice(1))
	return a


## Distance de q au bord de la route : négative dedans.
static func distance(l: PackedVector2Array, demi: float, remplie: bool, q: Vector2) -> float:
	var d := INF
	for k in l.size() - 1:
		d = minf(d, Geometry2D.get_closest_point_to_segment(q, l[k], l[k + 1]).distance_squared_to(q))
	d = sqrt(d)
	if remplie:
		return -d if Geometry2D.is_point_in_polygon(q, l) else d
	return d - demi


# ================================================================ bordures
## Pierres, cailloux ou rondins de chaque côté ; `libre` (Callable) dit si l'on peut en poser un ici (pas en travers d'une autre route).
static func bordure(e: Dictionary, monde: Monde, libre := Callable()) -> Mesh:
	var a := Kits.Assemblage.new()
	var l := ligne(e)
	var bord := str(e.get("bord", ""))
	var pas: float = {"pierres": 0.62, "cailloux": 0.55, "rondins": 1.9}.get(bord, 1.0)
	var alea := RandomNumberGenerator.new()
	alea.seed = 7
	for sg in ([0.0] if plein(e) else [-1.0, 1.0]):
		var c := PackedVector2Array()                         # la ligne du bord
		for k in l.size():
			var t := (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()
			if k in [0, l.size() - 1] and FormesMurs.ferme(e):
				t = ((l[1] - l[0]).normalized() + (l[l.size() - 1] - l[l.size() - 2]).normalized()).normalized()
			c.append(l[k] + Vector2(-t.y, t.x) * sg * (larg(e) * 0.5 + 0.06))
		var reste := pas * 0.5
		for k in c.size() - 1:
			var L := c[k].distance_to(c[k + 1])
			var t := (c[k + 1] - c[k]) / maxf(L, 0.001)
			while reste < L:
				var q := c[k] + t * reste
				reste += pas
				if libre.is_valid() and not libre.call(q):
					continue
				var h := monde.hauteur(q.x, q.y)
				if h < monde.niveau(q.x, q.y) and not monde is FormesCreation.Plat:
					continue                               # rien dans l'eau
				var pente := atan2(monde.hauteur(q.x + t.x * 0.4, q.y + t.y * 0.4) - monde.hauteur(q.x - t.x * 0.4, q.y - t.y * 0.4), 0.8)
				var b := Basis(Vector3.UP, atan2(-t.y, t.x)) * Basis(Vector3.BACK, pente)
				match bord:
					"pierres":
						a.boite(Vector3(pas - 0.03, 0.34, 0.24), Transform3D(b * Basis(Vector3.UP, alea.randf_range(-0.04, 0.04)), Vector3(q.x, h - 0.05 + alea.randf_range(-0.02, 0.02), q.y)), Kits.APPAREIL, Color(1.12, 1.08, 1.02).darkened(alea.randf() * 0.16))
					"cailloux":
						if alea.randf() < 0.78:
							var g := alea.randf_range(0.16, 0.34)
							var n: Vector2 = Vector2(-t.y, t.x) * alea.randf_range(-0.12, 0.22) * (sg if sg != 0.0 else 1.0)
							a.boite(Vector3(g, g * 0.75, g * 0.85), Transform3D(Basis.from_euler(Vector3(alea.randf_range(-0.4, 0.4), alea.randf() * TAU, alea.randf_range(-0.4, 0.4))), Vector3(q.x + n.x, h + g * 0.12, q.y + n.y)), Kits.APPAREIL, Color(1.0, 0.97, 0.92).darkened(alea.randf() * 0.25))
					"rondins":
						a.poutre(Vector3(pas - 0.06, 0.2, 0.2), Transform3D(b * Basis(Vector3.RIGHT, 0.4), Vector3(q.x, h + 0.04, q.y)), alea.randf() < 0.5, Color.WHITE, alea.randf())
			reste -= L
	return a.maillage()


# ================================================================ dessin à part (vignettes, aperçu d'une copie)
static func matiere(sol: int) -> StandardMaterial3D:
	if not _mats.has(sol):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://monde/textures/%s.png" % MATIERES[sol])
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[sol] = m
	return _mats[sol]


## Un ruban posé un peu au-dessus du sol.
static func ruban(e: Dictionary, monde: Monde, plus := 0.05) -> Mesh:
	var l := ligne(e)
	var k_uv: float = ECHELLES[int(genre(e).sol)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(q: Vector2) -> void:
		st.set_normal(Vector3.UP)
		st.set_uv(q * k_uv)
		st.add_vertex(Vector3(q.x, monde.hauteur(q.x, q.y) + plus, q.y))
	if plein(e):
		var poly := l.slice(0, l.size() - 1)
		for i in Geometry2D.triangulate_polygon(poly):
			pt.call(poly[i])
	else:
		var demi := larg(e) * 0.5
		var bords := []
		for k in l.size():
			var t := (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()
			bords.append([l[k] + Vector2(t.y, -t.x) * demi, l[k] + Vector2(-t.y, t.x) * demi])
		for k in l.size() - 1:
			for i in 2:                                   # deux bandes : le ruban suit mieux un sol bombé
				var a: Vector2 = bords[k][0].lerp(bords[k][1], i * 0.5)
				var b: Vector2 = bords[k][0].lerp(bords[k][1], (i + 1) * 0.5)
				var c: Vector2 = bords[k + 1][0].lerp(bords[k + 1][1], (i + 1) * 0.5)
				var d: Vector2 = bords[k + 1][0].lerp(bords[k + 1][1], i * 0.5)
				for q in [a, d, c, a, c, b]:
					pt.call(q)
	return st.commit()


# ================================================================ passer l'eau
## Là où la route traverse l'eau : [{x, z, y, a (degrés), long}], de quoi y poser un pont dans l'axe.
static func passages_d_eau(e: Dictionary, monde: Monde) -> Array:
	if dessous(e):
		return []
	if plein(e):
		return []
	var l := ligne(e)
	var pts := []
	for k in l.size() - 1:
		var nb := maxi(1, ceili(l[k].distance_to(l[k + 1]) / 0.5))
		for i in nb:
			pts.append(l[k].lerp(l[k + 1], float(i) / nb))
	pts.append(l[l.size() - 1])
	var res := []
	var debut := -1
	var fin := -1
	for k in pts.size() + 1:
		var mouille: bool = k < pts.size() and monde.profondeur_eau(pts[k].x, pts[k].y) > 0.1
		if mouille:
			if debut < 0:
				debut = k
			fin = k
		elif debut >= 0 and (k == pts.size() or k - fin > 10):          # 5 m de terre ferme : une autre traversée
			if debut > 0 and fin < pts.size() - 1:
				# on recule sur chaque rive jusqu'à un sol franchement au-dessus de l'eau
				var i := debut
				var j := fin
				var eau := monde.niveau(pts[(debut + fin) / 2].x, pts[(debut + fin) / 2].y)
				var sec := -0.9 if eau < monde.niveau_eau + 0.01 else -0.1        # une rivière creusée a des berges nettes : un pont court suffit
				for n in 14:
					if i > 0 and (n < 3 or eau - monde.hauteur(pts[i].x, pts[i].y) > sec):
						i -= 1
					if j < pts.size() - 1 and (n < 3 or eau - monde.hauteur(pts[j].x, pts[j].y) > sec):
						j += 1
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[j]
				res.append({"x": (a.x + b.x) * 0.5, "z": (a.y + b.y) * 0.5, "y": maxf(maxf(monde.hauteur(a.x, a.y), monde.hauteur(b.x, b.y)), eau + (0.7 if sec < -0.5 else 0.3)) + 0.02,
					"a": fposmod(rad_to_deg(atan2(-(b - a).y, (b - a).x)), 360.0), "long": a.distance_to(b)})
			debut = -1
	return res


## Les angles d'une rue dont les coins sont déjà arrondis : là où ses bouts droits se croiseraient.
static func _angles(p: PackedVector2Array) -> PackedVector2Array:
	var r := PackedVector2Array([p[0]])
	var k := 1
	while k < p.size() - 1:
		if k < p.size() - 2 and p[k].distance_to(p[k + 1]) < 5.4:
			var x: Variant = Geometry2D.line_intersects_line(p[k - 1], p[k] - p[k - 1], p[k + 1], p[k + 2] - p[k + 1])
			if x != null and (x as Vector2).distance_to((p[k] + p[k + 1]) * 0.5) < 3.0:
				r.append(x)
				k += 2
				continue
		r.append(p[k])
		k += 1
	r.append(p[p.size() - 1])
	return r


# ================================================================ les rues et les chemins du jeu
## Ceux de la carte, comme éléments d'un projet : d'abord les chemins, puis les rues, puis la place.
static func du_jeu() -> Array:
	var res := []
	var V: Array = Donnees.parcelles.get("voies", [])
	var en_ville: int = Donnees.capitale.get("voies", []).size()
	for k in V.size():
		var i := (k + en_ville) % V.size()                      # les chemins passent sous les rues
		var ville := i < en_ville
		var pts := PackedVector2Array()
		for q in V[i].points:
			pts.append(Vector2(float(q[0]), float(q[1])))
		res.append({"g": "route", "genre": "pave" if ville else "terre", "nom": str(V[i].nom), "larg": float(V[i].largeur), "courbe": not ville,
			"points": Array(_angles(simplifier(pts, 0.35)) if ville else simplifier(pts, 0.8)).map(func(q): return [q.x, q.y])})
	if Donnees.capitale.has("place"):
		res.append({"g": "route", "genre": "pave", "nom": "Place du marché", "ferme": true, "plein": true, "courbe": false,
			"points": (Donnees.capitale.place as Array).map(func(q): return [float(q[0]), float(q[1])])})
	return res
