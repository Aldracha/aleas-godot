class_name Mines
extends RefCounted
## La géométrie des mines du mode créatif. Une galerie se trace comme un mur ({g: « galerie »} : points, ys, larg, haut…) ; là où
## deux galeries se touchent, elles se rejoignent toutes seules. Une entrée ({g: « entree »}) est une bouche dans la pente et la
## descente qui la suit : pour le dessin, une galerie de plus.
##
## On mesure, sur une trame de 50 cm, la distance à la paroi (négative dedans), avec un peu de bruit pour que la roche ne soit pas
## droite ; puis on en tire le sol, les parois et la voûte. Tout est à un seul étage : deux galeries qui se croisent communiquent.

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


static func _se_touchent(a: Dictionary, b: Dictionary) -> bool:
	for k in a.l.size() - 1:
		for j in b.l.size() - 1:
			var q := Geometry2D.get_closest_points_between_segments(a.l[k], a.l[k + 1], b.l[j], b.l[j + 1])
			if q[0].distance_to(q[1]) < a.demi + b.demi + 0.15:
				return true
	for x in [[a, b], [b, a]]:
		if x[0].salle and Geometry2D.is_point_in_polygon(x[1].l[0], x[0].l):
			return true
	return false


## Deux galeries qui se touchent alors que leurs sols sont loin l'un de l'autre : la marche, en mètres (0 : rien à redire).
static func marche(l: Array) -> float:
	var pire := 0.0
	for i in l.size():
		for j in range(i + 1, l.size()):
			var a: Dictionary = l[i]
			var b: Dictionary = l[j]
			var court := INF
			var d := 0.0
			for k in a.l.size() - 1:
				for m in b.l.size() - 1:
					var q := Geometry2D.get_closest_points_between_segments(a.l[k], a.l[k + 1], b.l[m], b.l[m + 1])
					var x := q[0].distance_to(q[1])
					if x < court and x < a.demi + b.demi + 0.15:
						court = x
						var ya := lerpf(a.y[k], a.y[k + 1], a.l[k].distance_to(q[0]) / maxf(0.01, a.l[k].distance_to(a.l[k + 1])))
						var yb := lerpf(b.y[m], b.y[m + 1], b.l[m].distance_to(q[1]) / maxf(0.01, b.l[m].distance_to(b.l[m + 1])))
						d = absf(ya - yb)
			if court < INF:
				pire = maxf(pire, d)
	return pire


# ================================================================ creuser
## Un réseau entier : {sol (sol et parois), voute, trame}. Couleur des sommets : R jour qui vient de l'entrée, V 1 pour le sol, B hasard.
static func creuser(l: Array) -> Dictionary:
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
					var w := 1.0 / (0.02 + d * d * d * d)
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
					var w := 1.0 / (0.02 + x * x * x * x)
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
	var T := {"o": o, "nx": nx, "nz": nz, "E": E, "Y": Y, "H": H, "M": M, "J": J}
	return _mailler(T, bouches)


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


static func _mailler(T: Dictionary, bouches: Array) -> Dictionary:
	var nx: int = T.nx
	var nz: int = T.nz
	var o: Vector2 = T.o
	var E: PackedFloat32Array = T.E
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
		var e := lerpf(E[c], E[c2], t) if k > 0 else E[c]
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
	var l: PackedVector2Array = m.l
	var fer := Color(0.55, 0.52, 0.5)
	if est(e) and not m.salle and option(e, "rails"):
		_rails(a, l, m.y, fer)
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
		var y := lerpf(m.y[j], m.y[j + 1], s / L)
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
