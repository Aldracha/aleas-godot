class_name Mines
extends RefCounted
## La géométrie des mines du mode créatif. Une galerie se trace comme un mur ({g: « galerie »} : points, ys, larg, haut…) ; là où
## deux galeries se touchent, elles se rejoignent toutes seules. Une entrée ({g: « entree »}) est une bouche dans la pente et la
## descente qui la suit : pour le dessin, une galerie de plus.
##
## On mesure, sur une trame de 50 cm, la distance à la paroi (négative dedans), avec un peu de bruit pour que la roche ne soit pas
## droite ; puis on en tire le sol, les parois et la voûte.
##
## Une trame n'a qu'une hauteur par endroit. Quand une galerie passe sous une autre, ou descend en colimaçon, on la partage donc en
## niveaux (couches) : étage -1, -2, -3… Là où l'on passe d'un niveau à l'autre, les deux trames s'arrêtent net sur le même plan, et
## leurs parois se prolongent. Deux galeries qui se touchent à la même hauteur restent au même niveau et communiquent.

const PAS := 0.5
const BORD := 1.6                        # la trame continue un peu dans la roche
const RANGS := [0.0, 0.34, 0.7, 1.0]     # les assises d'une paroi, et leur creux
const CREUX := [0.0, 0.16, 0.12, 0.0]

static var _bruit: FastNoiseLite


static func est(e: Dictionary) -> bool:
	return e.get("g", "") == "galerie"


static func genre(e: Dictionary) -> Dictionary:
	return Creation.D().galeries.get(str(e.get("genre", "galerie")), Creation.D().galeries.galerie)


static func champ(e: Dictionary, k: String) -> float:
	return float(e.get(k, genre(e).get(k, 0.0)))


static func option(e: Dictionary, k: String) -> bool:
	return bool(e.get(k, genre(e).get(k, false)))


static func salle(e: Dictionary) -> bool:
	return FormesMurs.ferme(e) and bool(e.get("plein", false))


static func nom(e: Dictionary) -> String:
	return str(e.get("nom", genre(e).nom if est(e) else "Mine"))


# ================================================================ l'entrée
## Vers l'intérieur de la montagne.
static func dir(e: Dictionary) -> Vector2:
	var a := deg_to_rad(float(e.get("a", 0.0)))
	return Vector2(-sin(a), -cos(a))


static func bouche(e: Dictionary) -> Vector2:
	return Vector2(float(e.x), float(e.z))


static func long(e: Dictionary) -> float:
	return float(e.get("long", 9.0))


## Le sol devant la bouche : celui du terrain, deux pas avant.
static func seuil(e: Dictionary, sol: Callable) -> float:
	var q := bouche(e) - dir(e) * 2.5
	return sol.call(q.x, q.y)


static func pied(e: Dictionary) -> Vector2:
	return bouche(e) + dir(e) * long(e)


## Le côté de la montagne : là où le terrain monte le plus.
static func angle_de_la_pente(q: Vector2, sol: Callable) -> float:
	var g := Vector2.ZERO
	for r in [3.0, 7.0, 12.0]:
		for k in 12:
			var v := Vector2.from_angle(TAU * k / 12.0)
			g += v * (sol.call(q.x + v.x * r, q.y + v.y * r) - sol.call(q.x, q.y)) / r
	return NAN if g.length() < 0.4 else rad_to_deg(atan2(-g.x, -g.y))


# ================================================================ tracés
## [milieu de la galerie, hauteur du sol en chaque point].
static func ligne(e: Dictionary) -> Array:
	var cotes := []
	var l := Routes.ligne(e, cotes)
	var p := FormesMurs.points(e)
	var ys: Array = e.get("ys", [])
	var y := PackedFloat32Array()
	for k in l.size():
		var s: int = cotes[mini(k, cotes.size() - 1)] if not cotes.is_empty() else 0
		var a := p[s]
		var b := p[(s + 1) % p.size()]
		var t := clampf((l[k] - a).dot(b - a) / maxf(0.01, (b - a).length_squared()), 0.0, 1.0)
		y.append(lerpf(float(ys[s]) if s < ys.size() else 0.0, float(ys[(s + 1) % ys.size()]) if not ys.is_empty() else 0.0, t))
	return [l, y]


## La hauteur du sol d'une galerie à cet endroit (au plus près de son milieu).
static func sol_en(e: Dictionary, q: Vector2) -> float:
	var ys: Array = e.get("ys", [])
	if ys.is_empty():
		return 0.0
	if salle(e):
		return float(ys[0])
	var L := ligne(e)
	var court := INF
	var y := float(ys[0])
	for k in L[0].size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(q, L[0][k], L[0][k + 1])
		if c.distance_to(q) < court:
			court = c.distance_to(q)
			y = lerpf(L[1][k], L[1][k + 1], L[0][k].distance_to(c) / maxf(0.01, L[0][k].distance_to(L[0][k + 1])))
	return y


## Distance à la paroi : négative dans la galerie.
static func distance(e: Dictionary, q: Vector2) -> float:
	return Routes.distance(ligne(e)[0], champ(e, "larg") * 0.5, salle(e), q)


# ================================================================ réseaux : ce qui se touche
## Morceaux à creuser : {l, y, demi, haut, mur (hauteur des parois), brut, salle, id}.
static func morceau(id: int, e: Dictionary) -> Dictionary:
	var L := ligne(e)
	var haut := champ(e, "haut")
	return {"id": id, "l": L[0], "y": L[1], "demi": 0.0 if salle(e) else champ(e, "larg") * 0.5, "haut": haut, "mur": haut * (0.82 if option(e, "etais") and not salle(e) else 0.58), "brut": champ(e, "brut"), "salle": salle(e), "e": e}


static func descente(id: int, e: Dictionary, y1: float) -> Dictionary:
	var b := bouche(e)
	var u := dir(e)
	var L := long(e)
	var y0 := float(e.y)
	return {"id": id, "l": PackedVector2Array([b - u * 1.0, b, b + u * L, b + u * (L + 0.8)]), "y": PackedFloat32Array([y1, y1, y0, y0]), "demi": float(e.get("larg", 3.0)) * 0.5, "haut": 2.9, "mur": 2.38, "brut": 0.1, "salle": false, "e": e, "bouche": b,
		"u": u, "y1": y1}


static func _boite(m: Dictionary) -> Rect2:
	return Cadastre.boite(m.l).grow(float(m.demi) + 0.2)


## Rassemble les morceaux qui se touchent.
static func reseaux(l: Array) -> Array:
	var res := []
	for m in l:
		var b := _boite(m)
		var avec := [m]
		var reste := []
		for g in res:
			if g.any(func(x): return b.intersects(_boite(x)) and _se_touchent(m, x)):
				avec.append_array(g)
			else:
				reste.append(g)
		reste.append(avec)
		res = reste
	return res


## En plan, et à la même hauteur : deux galeries l'une au-dessus de l'autre ne se touchent pas.
static func _se_touchent(a: Dictionary, b: Dictionary) -> bool:
	if a.salle or b.salle:
		for i in _nb(a):
			for j in _nb(b):
				var e := _ecart(a, i, b, j)
				if e[0] < a.demi + b.demi + 0.15 and e[1] < MARCHE + 1.2:
					return true
		return false
	for k in a.l.size() - 1:
		for j in b.l.size() - 1:
			var q := Geometry2D.get_closest_points_between_segments(a.l[k], a.l[k + 1], b.l[j], b.l[j + 1])
			if q[0].distance_to(q[1]) < a.demi + b.demi + 0.15 and _ecart(a, k, b, j)[1] < MARCHE + 1.2:
				return true
	return false


# ================================================================ niveaux : ce qui passe l'un sous l'autre
const MARCHE := 1.3                      # deux sols plus éloignés que ça ne communiquent pas
const NIVEAUX := 6                       # étages -1 à -6
const TRONCON := 2.0


## Coupe un morceau en tronçons d'environ 2 m : {a, b (rangs des points), A, B, ya, yb}. Une salle n'en fait qu'un.
static func _affiner(m: Dictionary) -> void:
	if m.salle:
		return
	var l := PackedVector2Array([m.l[0]])
	var y := PackedFloat32Array([m.y[0]])
	for k in m.l.size() - 1:
		var n := maxi(1, roundi(m.l[k].distance_to(m.l[k + 1]) / TRONCON))
		for i in range(1, n + 1):
			l.append(m.l[k].lerp(m.l[k + 1], float(i) / n))
			y.append(lerpf(m.y[k], m.y[k + 1], float(i) / n))
	m.l = l
	m.y = y


## Entre deux tronçons : [distance en plan, écart de hauteur] au plus près.
static func _ecart(a: Dictionary, i: int, b: Dictionary, j: int) -> Array:
	if a.salle or b.salle:
		var s := a if a.salle else b
		var o := b if a.salle else a
		var k := j if a.salle else i
		if o.salle:
			var touche := Geometry2D.is_point_in_polygon(o.l[0], s.l) or Geometry2D.is_point_in_polygon(s.l[0], o.l)
			var d := INF
			for u in s.l.size() - 1:
				for v in o.l.size() - 1:
					var q := Geometry2D.get_closest_points_between_segments(s.l[u], s.l[u + 1], o.l[v], o.l[v + 1])
					d = minf(d, q[0].distance_to(q[1]))
			return [0.0 if touche else d, absf(s.y[0] - o.y[0])]
		var pres := INF
		var y := 0.0
		for t in [0.0, 0.5, 1.0]:
			var q: Vector2 = o.l[k].lerp(o.l[k + 1], t)
			var d := 0.0
			if not Geometry2D.is_point_in_polygon(q, s.l):
				d = INF
				for u in s.l.size() - 1:
					d = minf(d, Geometry2D.get_closest_point_to_segment(q, s.l[u], s.l[u + 1]).distance_to(q))
			var h := lerpf(o.y[k], o.y[k + 1], t)
			if d < pres - 0.01 or (d < pres + 0.01 and absf(h - s.y[0]) < absf(y - s.y[0])):
				pres = d
				y = h
		return [pres, absf(y - s.y[0])]
	var q := Geometry2D.get_closest_points_between_segments(a.l[i], a.l[i + 1], b.l[j], b.l[j + 1])
	var ya := lerpf(a.y[i], a.y[i + 1], a.l[i].distance_to(q[0]) / maxf(0.01, a.l[i].distance_to(a.l[i + 1])))
	var yb := lerpf(b.y[j], b.y[j + 1], b.l[j].distance_to(q[1]) / maxf(0.01, b.l[j].distance_to(b.l[j + 1])))
	return [q[0].distance_to(q[1]), absf(ya - yb)]


static func _nb(m: Dictionary) -> int:
	return 1 if m.salle else m.l.size() - 1


## Ces deux tronçons ne peuvent-ils pas partager une trame ? (ils se recouvrent, à des hauteurs différentes)
static func _gene(a: Dictionary, i: int, b: Dictionary, j: int) -> bool:
	if a.id == b.id:                                # le long d'une même galerie : ses voisins de pente ne la gênent pas
		var chemin := absf(i - j) * TRONCON
		if chemin < a.demi * 2.0 + 5.0:
			return false
	var e := _ecart(a, i, b, j)
	return e[0] < a.demi + b.demi + 1.0 and e[1] > MARCHE + maxf(0.0, e[0] - 0.4) * 0.9


## Range tous les morceaux par niveaux. Rend les ensembles à creuser d'un bloc :
## [{n (étage : -1, -2…), m: [morceaux, coupés aux changements de niveau], coupes: [{p, u (vers dehors), demi}]}], et les joints entre
## niveaux : [{p, t, demi, ea, eb}] — on passe de ea à eb en franchissant p dans le sens t.
static func niveaux(l: Array) -> Dictionary:
	var joints := []
	var couches := {}                                 # niveau -> [morceaux]
	# sans rien l'un sous l'autre (le cas ordinaire), tout tient au premier niveau
	var melange := false
	for m in l:
		_affiner(m)
	for x in l.size():
		if melange:
			break
		for z in range(x, l.size()):
			if melange or (x != z and not _boite(l[x]).grow(1.0).intersects(_boite(l[z]))):
				continue
			for i in _nb(l[x]):
				for j in range(i if x == z else 0, _nb(l[z])):
					if _gene(l[x], i, l[z], j):
						melange = true
						break
				if melange:
					break
	if not melange:
		var tout := []
		for g in reseaux(l):
			tout.append({"n": -1, "m": g, "coupes": []})
		return {"ensembles": tout, "joints": []}
	# de proche en proche, depuis les entrées : chaque tronçon garde le niveau du précédent tant que rien ne le gêne
	var places := []                                  # [morceau, tronçon, niveau] déjà rangés
	var reste := l.duplicate()
	reste.sort_custom(func(a, b): return a.has("bouche") and not b.has("bouche") or (a.has("bouche") == b.has("bouche") and a.id < b.id))
	var niv := {}                                     # rang du morceau dans l -> [niveau de chaque tronçon]
	while not reste.is_empty():
		var m: Dictionary = {}
		var depart := 0
		var ici := 0
		var voisin := []
		for c in reste:                                # celui qui touche ce qui est déjà rangé
			for p in places:
				if not _boite(c).intersects(_boite(p[0])):
					continue
				for i in _nb(c):
					var e := _ecart(c, i, p[0], p[1])
					if e[0] < c.demi + p[0].demi + 0.15 and e[1] < MARCHE:
						m = c
						depart = i
						ici = p[2]
						voisin = p
						break
				if not m.is_empty():
					break
			if not m.is_empty():
				break
		if m.is_empty():
			m = reste[0]
		reste.erase(m)
		var N := PackedInt32Array()
		N.resize(_nb(m))
		N.fill(-1)
		var libre := func(i: int, k: int) -> bool:
			for p in places:
				if p[2] == k and _gene(m, i, p[0], p[1]):
					return false
			for j in N.size():
				if N[j] == k and _gene(m, i, m, j):
					return false
			return true
		if not voisin.is_empty() and not voisin[0].salle and not libre.call(depart, ici):
			ici = _descendre_voisin(l, niv, places, voisin, ici, func(k: int) -> bool: return libre.call(depart, k))
		for sens in [1, -1]:
			var k := ici
			var i := depart if sens == 1 else depart - 1
			while i >= 0 and i < N.size():
				if not libre.call(i, k):
					var mieux := k
					var loin := -1
					for c in NIVEAUX:                      # le niveau où l'on ira le plus loin
						if c == k:
							continue
						var j: int = i
						while j >= 0 and j < N.size() and absi(j - i) < 40 and libre.call(j, c):
							j += sens
						if absi(j - i) > loin:
							loin = absi(j - i)
							mieux = c
					for r in range(1, 3):                  # on change un peu avant : là où les deux niveaux sont encore libres
						var j: int = i - r * sens
						if j != depart and j >= 0 and j < N.size() and N[j] == k and loin > 0 and libre.call(j, mieux):
							N[j] = mieux
						else:
							break
					k = mieux
				N[i] = k
				i += sens
		for i in N.size():
			places.append([m, i, N[i]])
		niv[l.find(m)] = N
	# chaque suite de tronçons au même niveau devient un morceau, prolongé d'un tronçon au-delà de ses coupes si la place est libre
	var place := func(m: Dictionary, i: int, k: int) -> bool:
		if i < 0 or i >= _nb(m):
			return false
		for p in places:
			if p[2] == k and not (p[0].id == m.id and absi(p[1] - i) < 3) and _gene(m, i, p[0], p[1]):
				return false
		return true
	for x in l.size():
		var m: Dictionary = l[x]
		var N: PackedInt32Array = niv[x]
		var i := 0
		while i < N.size():
			var j := i
			while j + 1 < N.size() and N[j + 1] == N[i]:
				j += 1
			var s: Dictionary = m.duplicate()
			s.coupes = []
			if not m.salle:
				var a := i - 1 if place.call(m, i - 1, N[i]) else i
				var b := j + 1 if place.call(m, j + 1, N[i]) else j
				s.g = {"l": m.l.slice(i, j + 2), "y": m.y.slice(i, j + 2)}
				s.l = m.l.slice(a, b + 2)
				s.y = m.y.slice(a, b + 2)
				if i > 0:
					s.erase("bouche")
					var t0 := _sens(m.l, i)
					s.coupes.append({"p": m.l[i], "u": -t0, "demi": m.demi, "ext": PackedVector2Array([m.l[i] + t0, m.l[i]] + ([m.l[a]] if a < i else []))})
				if j < N.size() - 1:
					var t := _sens(m.l, j + 1)
					s.coupes.append({"p": m.l[j + 1], "u": t, "demi": m.demi, "ext": PackedVector2Array([m.l[j + 1] - t, m.l[j + 1]] + ([m.l[b + 1]] if b > j else []))})
					joints.append({"p": m.l[j + 1], "t": t, "demi": m.demi, "ea": -1 - N[j], "eb": -1 - N[j + 1]})
			if not couches.has(N[i]):
				couches[N[i]] = []
			couches[N[i]].append(s)
			i = j + 1
	var tout := []
	for k in couches:
		for g in reseaux(couches[k]):
			var C := []
			for m in g:
				C.append_array(m.coupes)
			tout.append({"n": -1 - int(k), "m": g, "coupes": C})
	return {"ensembles": tout, "joints": joints}


## Une salle (ou une galerie) ne tient pas au niveau de la galerie qui y mène, parce qu'une autre passe au-dessus : c'est le bout de cette
## galerie qui change de niveau, un peu avant d'arriver. Rend le niveau commun, ou `ici` si rien ne va.
static func _descendre_voisin(l: Array, niv: Dictionary, places: Array, voisin: Array, ici: int, va: Callable) -> int:
	var Q: Dictionary = voisin[0]
	var q: int = voisin[1]
	var nb := _nb(Q)
	var fin := nb - 1 if q >= nb / 2 else 0
	var sens := 1 if fin > 0 else -1
	var x := l.find(Q)
	var bout := range(q, fin + sens, sens)
	for k in NIVEAUX:
		if k == ici or not va.call(k):
			continue
		var libre := func(i: int) -> bool:
			for p in places:
				if p[2] == k and _gene(Q, i, p[0], p[1]):
					return false
			return true
		if not bout.all(libre):
			continue
		# rien d'autre ne doit s'accrocher à ce bout, au niveau d'avant
		if places.any(func(p): return p[0].id != Q.id and p[2] == ici and bout.any(func(i):
				var e := _ecart(Q, i, p[0], p[1])
				return e[0] < Q.demi + p[0].demi + 0.15 and e[1] < MARCHE)):
			continue
		var change := bout.duplicate()
		for r in range(1, 3):                            # le passage se fait un peu avant la salle
			var i: int = q - r * sens
			if i <= 0 or i >= nb - 1 or not libre.call(i) or niv[x][i] != ici:
				break
			change.append(i)
		var N: PackedInt32Array = niv[x]
		for i in change:
			N[i] = k
		niv[x] = N
		for p in places:
			if p[0] == Q and p[1] in change:
				p[2] = k
		return k
	return ici


## La direction de la galerie à ce point.
static func _sens(l: PackedVector2Array, k: int) -> Vector2:
	return (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()


## Ce qui ne va pas, par galerie : {numéro: texte}. Des sols trop proches pour passer l'un sous l'autre, trop loin pour communiquer.
static func serres(l: Array) -> Dictionary:
	var res := {}
	for x in l.size():
		for z in range(x, l.size()):
			if x != z and not _boite(l[x]).intersects(_boite(l[z])):
				continue
			for i in _nb(l[x]):
				for j in range(i if x == z else 0, _nb(l[z])):
					if not _gene(l[x], i, l[z], j):
						continue
					var e := _ecart(l[x], i, l[z], j)
					if e[0] > l[x].demi + l[z].demi:
						continue
					var bas: Dictionary = l[x] if l[x].y[mini(i, l[x].y.size() - 1)] < l[z].y[mini(j, l[z].y.size() - 1)] else l[z]
					var manque: float = float(bas.haut) + 0.5 - e[1]
					if manque > 0.05:
						for m in [l[x], l[z]]:
							if not res.has(m.id) or res[m.id] < manque:
								res[m.id] = manque
	return res


# ================================================================ creuser
## Un réseau entier : {sol (sol et parois), voute, trame}. Couleur des sommets : R jour qui vient de l'entrée, V 1 pour le sol, B hasard.
static func creuser(l: Array, coupes := []) -> Dictionary:
	if _bruit == null:
		_bruit = FastNoiseLite.new()
		_bruit.seed = 31
		_bruit.frequency = 0.22
		_bruit.fractal_octaves = 3
	var bb := _boite(l[0])
	for m in l:
		bb = bb.merge(_boite(m))
	bb = bb.grow(BORD + 1.0)
	var o := (bb.position / PAS).floor() * PAS
	var nx := ceili((bb.end.x - o.x) / PAS) + 1
	var nz := ceili((bb.end.y - o.y) / PAS) + 1
	var n := nx * nz
	var E := PackedFloat32Array()          # distance à la paroi
	var P := PackedFloat32Array()          # poids
	var Y := PackedFloat32Array()
	var H := PackedFloat32Array()
	var M := PackedFloat32Array()
	var B := PackedFloat32Array()
	for a: PackedFloat32Array in [E, P, Y, H, M, B]:
		a.resize(n)
	E.fill(1e9)
	for m: Dictionary in l:
		var demi: float = m.demi
		var r := demi + BORD
		var ligne_m: PackedVector2Array = m.l
		var ym: PackedFloat32Array = m.y
		if m.salle:
			var b2 := Cadastre.boite(ligne_m).grow(r)
			for j in range(maxi(0, int((b2.position.y - o.y) / PAS)), mini(nz - 1, ceili((b2.end.y - o.y) / PAS)) + 1):
				for i in range(maxi(0, int((b2.position.x - o.x) / PAS)), mini(nx - 1, ceili((b2.end.x - o.x) / PAS)) + 1):
					var q := Vector2(o.x + i * PAS, o.y + j * PAS)
					var e := INF
					for k in ligne_m.size() - 1:
						e = minf(e, Geometry2D.get_closest_point_to_segment(q, ligne_m[k], ligne_m[k + 1]).distance_squared_to(q))
					e = sqrt(e)
					if Geometry2D.is_point_in_polygon(q, ligne_m):
						e = -e
					if e > r:
						continue
					var c := j * nx + i
					var d := maxf(0.0, e)
					var pr := 1.0 - d * d / (r * r)                 # s'efface au bord : la galerie d'à côté n'y change pas le sol
					var w := (pr * pr + 1e-6) / (0.02 + d * d * d * d)
					P[c] += w
					Y[c] += w * ym[0]
					H[c] += w * float(m.haut)
					M[c] += w * float(m.mur)
					if e < E[c]:
						E[c] = e
						B[c] = m.brut
			continue
		for k in ligne_m.size() - 1:
			var a := ligne_m[k]
			var b := ligne_m[k + 1]
			var d := b - a
			var L2 := maxf(d.length_squared(), 0.0001)
			for j in range(maxi(0, int((minf(a.y, b.y) - r - o.y) / PAS)), mini(nz - 1, ceili((maxf(a.y, b.y) + r - o.y) / PAS)) + 1):
				for i in range(maxi(0, int((minf(a.x, b.x) - r - o.x) / PAS)), mini(nx - 1, ceili((maxf(a.x, b.x) + r - o.x) / PAS)) + 1):
					var q := Vector2(o.x + i * PAS, o.y + j * PAS)
					var t := clampf((q - a).dot(d) / L2, 0.0, 1.0)
					var x := q.distance_to(a + d * t)
					if x > r:
						continue
					var c := j * nx + i
					var pr := 1.0 - x * x / (r * r)
					var w := (pr * pr + 1e-6) / (0.02 + x * x * x * x)
					P[c] += w
					Y[c] += w * lerpf(ym[k], ym[k + 1], t)
					H[c] += w * float(m.haut)
					M[c] += w * float(m.mur)
					if x - demi < E[c]:
						E[c] = x - demi
						B[c] = m.brut
	# la roche n'est pas droite ; devant une bouche, tout s'arrête net
	var bouches := l.filter(func(m): return m.has("bouche"))
	var J := PackedFloat32Array()
	J.resize(n)
	for c in n:
		if E[c] > 1e8:
			continue
		var q := Vector2(o.x + (c % nx) * PAS, o.y + (c / nx) * PAS)
		if P[c] > 0.0:
			Y[c] /= P[c]
			H[c] /= P[c]
			M[c] /= P[c]
		var br := _bruit.get_noise_2d(q.x, q.y) * B[c] * 2.0
		for m in bouches:
			var v: Vector2 = q - m.bouche
			var s: float = v.dot(m.u)
			J[c] = maxf(J[c], exp(-maxf(0.0, v.length() - 1.0) / 8.0))
			if s < 2.0 and s > -4.0 and absf(v.dot(Vector2(-m.u.y, m.u.x))) < m.demi + BORD + 0.5:
				br *= clampf(s * 0.5, 0.0, 1.0)
				E[c] = maxf(E[c], -s)
		E[c] += br
	var E0 := E.duplicate()                          # avant les coupes : de quoi garder la voûte haute jusqu'au plan
	var W := E.duplicate()                           # là où l'on marche : un peu au-delà du plan
	for m in coupes:
		for c in n:
			if E0[c] > 1e8:
				continue
			var q := Vector2(o.x + (c % nx) * PAS, o.y + (c / nx) * PAS)
			var v: Vector2 = q - m.p
			var s: float = v.dot(m.u)
			if s < -2.0 or absf(v.x) > 9.0 or absf(v.y) > 9.0:
				continue
			var ext: PackedVector2Array = m.ext              # seulement le bout de cette galerie, pas une autre qui passe devant
			var d := INF
			for k in ext.size() - 1:
				d = minf(d, Geometry2D.get_closest_point_to_segment(q, ext[k], ext[k + 1]).distance_to(q))
			if d < float(m.demi) + 0.98:
				E[c] = maxf(E[c], s)
				W[c] = maxf(W[c], s - 0.7)
	var T := {"o": o, "nx": nx, "nz": nz, "E": E, "E0": E0, "W": W, "Y": Y, "H": H, "M": M, "J": J}
	return _mailler(T, bouches, coupes)


class Amas:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func sommet(p: Vector3, coul: Color) -> int:
		v.append(p)
		n.append(Vector3.ZERO)
		c.append(coul)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		var x := (v[d] - v[a]).cross(v[b] - v[a])
		n[a] += x
		n[b] += x
		n[d] += x
		i.append(a)
		i.append(b)
		i.append(d)

	func maillage() -> ArrayMesh:
		if i.is_empty():
			return null
		for k in n.size():
			n[k] = n[k].normalized()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


static func _mailler(T: Dictionary, bouches: Array, coupes := []) -> Dictionary:
	var nx: int = T.nx
	var nz: int = T.nz
	var o: Vector2 = T.o
	var E: PackedFloat32Array = T.E
	var E0: PackedFloat32Array = T.E0
	var Y: PackedFloat32Array = T.Y
	var H: PackedFloat32Array = T.H
	var M: PackedFloat32Array = T.M
	var J: PackedFloat32Array = T.J
	var sol := Amas.new()
	var mur := Amas.new()
	var ciel := Amas.new()
	var rang := PackedInt32Array()           # sommets déjà faits : points de la trame, puis milieux de ses arêtes (vers x, vers z)
	rang.resize(nx * nz * 3)
	rang.fill(-1)
	var pied_mur := {}                       # sommet du bord -> ses assises
	var bord := []                           # sommet -> [x, z, sol, hauteur du mur, jour, normale], pour les bords
	# un sommet du sol et celui de la voûte juste au-dessus portent le même numéro
	var pose := func(c: int, k: int, t: float) -> int:          # entre le point c et son voisin (k : 0 lui-même, 1 vers x, 2 vers z)
		var cle := nx * nz * k + c
		if rang[cle] >= 0:
			return rang[cle]
		var c2 := c + (1 if k == 1 else nx if k == 2 else 0)
		var x := o.x + (c % nx + (t if k == 1 else 0.0)) * PAS
		var z := o.y + (c / nx + (t if k == 2 else 0.0)) * PAS
		var e := minf(0.0, lerpf(E0[c], E0[c2], t)) if k > 0 else E0[c]
		var y := lerpf(Y[c], Y[c2], t)
		var h := lerpf(H[c], H[c2], t)
		var m := lerpf(M[c], M[c2], t)
		var j := lerpf(J[c], J[c2], t)
		var b := _bruit.get_noise_2d(x * 3.1 + 50.0, z * 3.1)
		var dedans := clampf(-e / 1.25, 0.0, 1.0)
		var bas := y + 0.10 * (1.0 - clampf(-e / 0.45, 0.0, 1.0)) + b * 0.06
		var i := sol.sommet(Vector3(x, bas, z), Color(j, 1.0, 0.5 + b * 0.5))
		ciel.sommet(Vector3(x, y + lerpf(m, h, sin(dedans * PI * 0.5)) + b * 0.22 * dedans, z), Color(j, 0.0, 0.5 + b * 0.5))
		rang[cle] = i
		if k > 0:
			var gx := E[mini(c + 1, nx * nz - 1)] - E[maxi(c - 1, 0)]
			var gz := E[mini(c + nx, nx * nz - 1)] - E[maxi(c - nx, 0)]
			pied_mur[i] = [Vector3(x, bas, z), y + m, j, Vector2(gx, gz).normalized()]
		return i
	var assises := {}
	var monter := func(i: int) -> Array:
		if not assises.has(i):
			var q: Array = pied_mur[i]
			var l := []
			var p: Vector3 = q[0]
			for r in RANGS.size():
				var b := _bruit.get_noise_3d(p.x * 2.3, p.y * 2.3 + r * 2.0, p.z * 2.3)
				var d: float = CREUX[r] * (1.0 + b * 1.6)
				l.append(mur.sommet(Vector3(p.x + q[3].x * d, lerpf(p.y, q[1], RANGS[r]), p.z + q[3].y * d), Color(q[2], 0.0, 0.5 + b * 0.5)))
			assises[i] = l
		return assises[i]
	for j in nz - 1:
		for i in nx - 1:
			var c := j * nx + i
			var cs := [c, c + 1, c + nx + 1, c + nx]
			var s := [E[cs[0]] < 0.0, E[cs[1]] < 0.0, E[cs[2]] < 0.0, E[cs[3]] < 0.0]
			if not (s[0] or s[1] or s[2] or s[3]):
				continue
			var poly := []
			var sorties := []
			var entrees := []
			for k in 4:
				var a: int = cs[k]
				var b: int = cs[(k + 1) % 4]
				if s[k]:
					poly.append(pose.call(a, 0, 0.0))
				if s[k] != s[(k + 1) % 4]:
					var bas := mini(a, b)
					var t := E[bas] / (E[bas] - E[maxi(a, b)])
					var x: int = pose.call(bas, 1 if k % 2 == 0 else 2, clampf(t, 0.02, 0.98))
					poly.append(x)
					if s[k]:
						sorties.append(x)
					else:
						entrees.append(x)
			for k in range(1, poly.size() - 1):
				sol.tri(poly[0], poly[k], poly[k + 1])
				ciel.tri(poly[0], poly[k + 1], poly[k])
			for k in sorties.size():
				# la paroi va d'une sortie à l'entrée suivante
				var a: int = sorties[k]
				var b: int = entrees[k] if entrees.size() == 1 else entrees[(k + (0 if s[0] else 1)) % entrees.size()]
				var ma: Vector3 = (pied_mur[a][0] + pied_mur[b][0]) * 0.5
				if bouches.any(func(m):
						var v: Vector2 = Vector2(ma.x, ma.z) - m.bouche
						return absf(v.dot(m.u)) < 0.25 and absf(v.dot(Vector2(-m.u.y, m.u.x))) < m.demi + 0.4):
					continue                         # la bouche reste ouverte
				if coupes.any(func(m):
						var v: Vector2 = Vector2(ma.x, ma.z) - m.p
						return absf(v.dot(m.u)) < 0.3 and absf(v.dot(Vector2(-m.u.y, m.u.x))) < float(m.demi) + 0.7):
					continue                         # et le raccord avec le niveau d'à côté
				var A: Array = monter.call(a)
				var C: Array = monter.call(b)
				for r in RANGS.size() - 1:
					mur.tri(A[r], A[r + 1], C[r + 1])
					mur.tri(A[r], C[r + 1], C[r])
	# sol et parois dans un même maillage, sans arrondir l'angle entre eux
	var base := sol.v.size()
	sol.v.append_array(mur.v)
	sol.n.append_array(mur.n)
	sol.c.append_array(mur.c)
	for x in mur.i:
		sol.i.append(x + base)
	return {"sol": sol.maillage(), "voute": ciel.maillage(), "trame": T}


## Distance à la paroi, lue sur la trame d'un réseau (1 m de roche en dehors).
static func lire(T: Dictionary, quoi: String, q: Vector2) -> float:
	var f: Vector2 = (q - T.o) / PAS
	var i := int(f.x)
	var j := int(f.y)
	if f.x < 0.0 or f.y < 0.0 or i >= T.nx - 1 or j >= T.nz - 1:
		return 1.0
	var A: PackedFloat32Array = T[quoi]
	var c: int = j * T.nx + i
	return lerpf(lerpf(A[c], A[c + 1], f.x - i), lerpf(A[c + T.nx], A[c + T.nx + 1], f.x - i), f.y - j)


# ================================================================ boiser
## Étais, rails et places des lanternes d'une galerie : [maillage, [places]].
static func garnir(m: Dictionary, T: Dictionary) -> Array:
	var e: Dictionary = m.e
	var a := Kits.Assemblage.new()
	var feux := []
	var l: PackedVector2Array = m.g.l if m.has("g") else m.l
	var my: PackedFloat32Array = m.g.y if m.has("g") else m.y
	var fer := Color(0.55, 0.52, 0.5)
	if est(e) and not m.salle and option(e, "rails"):
		_rails(a, l, my, fer)
	var descend := m.has("bouche")
	if m.salle or not (descend or option(e, "etais") or option(e, "lanternes")):
		return [a.maillage() if option(e, "rails") else null, feux]
	var total := 0.0
	for k in l.size() - 1:
		total += l[k].distance_to(l[k + 1])
	var nb := maxi(1, roundi((total - 1.0) / 3.6))
	var rang := 0
	for k in nb:
		var s := (k + 0.5) * total / nb
		var j := 0
		while j < l.size() - 2 and s > l[j].distance_to(l[j + 1]):
			s -= l[j].distance_to(l[j + 1])
			j += 1
		var L := maxf(0.01, l[j].distance_to(l[j + 1]))
		var t := (l[j + 1] - l[j]) / L
		var q := l[j] + t * s
		var n := Vector2(-t.y, t.x)
		var y := lerpf(my[j], my[j + 1], s / L)
		var cotes := []
		for sg in [-1.0, 1.0]:                                    # jusqu'à la paroi, de chaque côté
			var d := 0.4
			while d < m.demi + 1.2 and lire(T, "E", q + n * sg * (d + 0.12)) < 0.0:
				d += 0.08
			cotes.append(d)
		if cotes[0] > m.demi + 0.75 or cotes[1] > m.demi + 0.75 or cotes[0] + cotes[1] < 0.9:
			continue                                              # un croisement, une salle : pas d'étai en travers
		rang += 1
		var hp := lire(T, "M", q) - 0.05
		var b := Basis(Vector3(n.x, 0, n.y), Vector3.UP, Vector3(-t.x, 0, -t.y) if Vector3(n.x, 0, n.y).cross(Vector3.UP).dot(Vector3(-t.x, 0, -t.y)) > 0.0 else Vector3(t.x, 0, t.y))
		if descend or option(e, "etais"):
			for c in 2:
				var sg := -1.0 if c == 0 else 1.0
				var x: float = sg * (cotes[c] - 0.07)
				a.poutre(Vector3(0.2, hp + 0.1, 0.2), Transform3D(b * Basis(Vector3.BACK, sg * 0.03), Vector3(q.x, y, q.y) + b * Vector3(x, hp * 0.5 - 0.05, 0)), true, Color.WHITE, 0.3 * k)
				a.poutre(Vector3(0.62, 0.12, 0.12), Transform3D(b * Basis(Vector3.BACK, sg * 0.8), Vector3(q.x, y, q.y) + b * Vector3(x - sg * 0.24, hp - 0.34, 0)))
			var w: float = cotes[0] + cotes[1] + 0.25
			a.poutre(Vector3(w, 0.22, 0.24), Transform3D(b, Vector3(q.x, y, q.y) + b * Vector3((cotes[1] - cotes[0]) * 0.5, hp - 0.06, 0)), true, Color.WHITE, 0.2 * k)
		if (descend or option(e, "lanternes")) and rang % 2 == 1:
			var c := (rang / 2) % 2
			var sg := -1.0 if c == 0 else 1.0
			var ou := Vector3(q.x, y, q.y) + b * Vector3(sg * (cotes[c] - 0.2), minf(1.75, hp - 0.35), 0)
			# accrochée au poteau, tournée vers le milieu
			feux.append(Transform3D(Basis(Vector3.UP, atan2(-sg * n.x, -sg * n.y)), ou))
	return [a.maillage(), feux]


static func _rails(a: Kits.Assemblage, l: PackedVector2Array, y: PackedFloat32Array, fer: Color) -> void:
	var reste := 0.3
	for k in l.size() - 1:
		var L := l[k].distance_to(l[k + 1])
		if L < 0.02:
			continue
		var t := (l[k + 1] - l[k]) / L
		var n := Vector2(-t.y, t.x)
		var b := Basis(Vector3.UP, atan2(-t.y, t.x)) * Basis(Vector3.BACK, atan2(y[k + 1] - y[k], L))
		var m := (l[k] + l[k + 1]) * 0.5
		for sg in [-0.38, 0.38]:
			a.boite(Vector3(L + 0.04, 0.09, 0.07), Transform3D(b, Vector3(m.x + n.x * sg, (y[k] + y[k + 1]) * 0.5 + 0.2, m.y + n.y * sg)), Kits.FERRONNERIE, fer)
		while reste < L:
			var q := l[k] + t * reste
			a.poutre(Vector3(0.18, 0.12, 1.15), Transform3D(b, Vector3(q.x, lerpf(y[k], y[k + 1], reste / L) + 0.11, q.y)), true, Color(0.85, 0.82, 0.8), reste)
			reste += 0.75
		reste -= L


## La galerie qu'on est en train de tracer : son sol et le contour de ses parois.
static func apercu(e: Dictionary) -> ArrayMesh:
	var L := ligne(e)
	var l: PackedVector2Array = L[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if salle(e):
		var poly := l.slice(0, l.size() - 1)
		for i in Geometry2D.triangulate_polygon(poly):
			st.add_vertex(Vector3(poly[i].x, L[1][0] + 0.06, poly[i].y))
		return st.commit()
	var demi := champ(e, "larg") * 0.5
	var avant := []
	for k in l.size():
		var t := (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()
		var n := Vector2(-t.y, t.x) * demi
		var y: float = L[1][k] + 0.06
		var ici := [Vector3(l[k].x - n.x, y, l[k].y - n.y), Vector3(l[k].x + n.x, y, l[k].y + n.y)]
		if k > 0:
			for v in [avant[0], avant[1], ici[1], avant[0], ici[1], ici[0]]:
				st.add_vertex(v)
			for c in 2:                                        # une paroi basse de chaque côté
				var h := Vector3.UP * 0.6
				for v in [avant[c], ici[c], ici[c] + h, avant[c], ici[c] + h, avant[c] + h]:
					st.add_vertex(v)
		avant = ici
	return st.commit()


# ================================================================ chemins posés au sol
## Le chemin `e` là où il passe sur le sol de cet ensemble : il en reprend la trame, sans marche ni trou. null s'il n'y passe pas.
static func tapis(e: Dictionary, T: Dictionary) -> ArrayMesh:
	var L := ligne(e)
	var l: PackedVector2Array = L[0]
	var demi := Routes.larg(e) * 0.5
	var plein := Routes.plein(e)
	var nx: int = T.nx
	var nz: int = T.nz
	var o: Vector2 = T.o
	var d := {}                                      # point de la trame -> [distance au bord du chemin, hauteur voulue]
	var r := demi + 0.9
	for k in l.size() - 1:
		var b := Rect2(l[k], Vector2.ZERO).expand(l[k + 1]).grow(r)
		for j in range(maxi(0, int((b.position.y - o.y) / PAS)), mini(nz - 1, ceili((b.end.y - o.y) / PAS)) + 1):
			for i in range(maxi(0, int((b.position.x - o.x) / PAS)), mini(nx - 1, ceili((b.end.x - o.x) / PAS)) + 1):
				var q := Vector2(o.x + i * PAS, o.y + j * PAS)
				var p := Geometry2D.get_closest_point_to_segment(q, l[k], l[k + 1])
				var x := p.distance_to(q) - (0.0 if plein else demi)
				var c := j * nx + i
				if x < 0.9 and (not d.has(c) or x < d[c][0]):
					d[c] = [x, lerpf(L[1][k], L[1][k + 1], l[k].distance_to(p) / maxf(0.01, l[k].distance_to(l[k + 1])))]
	if plein:                                        # une place : tout le dedans
		var b := Cadastre.boite(l)
		for j in range(maxi(0, int((b.position.y - o.y) / PAS)), mini(nz - 1, ceili((b.end.y - o.y) / PAS)) + 1):
			for i in range(maxi(0, int((b.position.x - o.x) / PAS)), mini(nx - 1, ceili((b.end.x - o.x) / PAS)) + 1):
				var c := j * nx + i
				if Geometry2D.is_point_in_polygon(Vector2(o.x + i * PAS, o.y + j * PAS), l):
					d[c] = [-d[c][0] if d.has(c) else -0.9, d[c][1] if d.has(c) else sol_en(e, l[0])]
	var E: PackedFloat32Array = T.E
	var E0: PackedFloat32Array = T.E0
	var Y: PackedFloat32Array = T.Y
	var J: PackedFloat32Array = T.J
	for c in d.keys():                               # une galerie qui passe au-dessus ou au-dessous n'est pas concernée
		if E[c] > 1e8 or absf(Y[c] - d[c][1]) > (2.2 if plein else 1.5):
			d.erase(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rang := {}
	var idx := []
	for c: int in d:
		if c % nx == nx - 1 or not (d.has(c + 1) and d.has(c + nx) and d.has(c + nx + 1)):
			continue
		var s := [c, c + 1, c + nx + 1, c + nx]
		if s.all(func(x): return E[x] >= 0.0) or s.all(func(x): return d[x][0] > 0.55):
			continue
		for x: int in s:
			if rang.has(x):
				continue
			var q := Vector2(o.x + (x % nx) * PAS, o.y + (x / nx) * PAS)
			rang[x] = rang.size()
			st.set_uv2(Vector2(d[x][0], minf(E[x], 1.0)))
			st.set_color(Color(J[x], 0.0, 0.0))
			st.add_vertex(Vector3(q.x, Y[x] + 0.10 * (1.0 - clampf(-E0[x] / 0.45, 0.0, 1.0)) + _bruit.get_noise_2d(q.x * 3.1 + 50.0, q.y * 3.1) * 0.06 + 0.02, q.y))
		idx.append_array([rang[s[0]], rang[s[1]], rang[s[2]], rang[s[0]], rang[s[2]], rang[s[3]]])
	if idx.is_empty():
		return null
	for x in idx:
		st.add_index(x)
	st.generate_normals()
	return st.commit()


## Le sol d'une mine, pour ce qui se pose le long d'un chemin (bordures) : la trame la plus proche de la hauteur du chemin.
class Sol:
	extends Monde
	var trames := []
	var e: Dictionary

	func _init(l: Array, p_e: Dictionary) -> void:
		trames = l
		e = p_e

	func niveau(_x: float, _z: float) -> float:
		return -INF

	## Hauteur du sol, ou NAN dans la roche.
	func lu(q: Vector2, y: float) -> float:
		var h := NAN
		for T in trames:
			if Mines.lire(T, "E", q) < -0.05:
				var v := Mines.lire(T, "Y", q)
				if absf(v - y) < 1.8 and (is_nan(h) or absf(v - y) < absf(h - y)):
					h = v
		return h

	func hauteur(x: float, z: float) -> float:
		var y := Mines.sol_en(e, Vector2(x, z))
		var h := lu(Vector2(x, z), y)
		return y if is_nan(h) else h
