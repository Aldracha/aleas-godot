class_name Garnitures
extends RefCounted
## Ce qu'on ajoute à un vêtement taillé (couture, 1er janvier) : bords (galon, volant, dentelle, fourrure, col, franges) et ornements
## (perles, boutons, pierres, breloques, rubans…). Calcul seul, sur un autre fil ; les matières sont dans Etoffes.

const Piece := ToileCorps.Piece


## Un tas de triangles prêt pour une surface.
class Tas:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var os := PackedInt32Array()
	var w := PackedFloat32Array()
	var ix := PackedInt32Array()

	func ajouter(q: ToileCorps.Piece, couleur: Color) -> void:
		var b := v.size()
		v.append_array(q.p)
		n.append_array(q.n)
		uv.append_array(q.uv)
		os.append_array(q.os)
		w.append_array(q.w)
		var l := PackedColorArray()
		l.resize(q.p.size())
		l.fill(couleur)
		c.append_array(l)
		for i in q.tri:
			ix.append(b + i)

	func tableaux() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_BONES] = os
		a[Mesh.ARRAY_WEIGHTS] = w
		a[Mesh.ARRAY_INDEX] = ix
		return a


# ================================================================ le long d'un bord
## Un bord, remis à pas réguliers : [{pts: [{p, n, t (le long), d (vers le dehors), s, a, b, k (deux sommets et la part)}], long, ferme}]
static func suivre(q: ToileCorps.Piece, nom: String, pas: float) -> Array:
	var r := []
	for bo in q.boucles(nom):
		var l: Array = bo[0]
		var ferme: bool = bo[1]
		if ferme:                                          # la couture est derrière, ou dessous
			var d := 0
			for i in l.size():
				if q.p[l[i]].z < q.p[l[d]].z:
					d = i
			l = l.slice(d) + l.slice(0, d)
		var s := PackedFloat32Array([0.0])
		for i in range(1, l.size()):
			s.append(s[i - 1] + q.p[l[i]].distance_to(q.p[l[i - 1]]))
		var long := s[s.size() - 1] + (q.p[l[0]].distance_to(q.p[l[l.size() - 1]]) if ferme else 0.0)
		if long < 0.05:
			continue
		var nb := maxi(6, roundi(long / pas))
		var pts := []
		var k := 0
		for i in nb + 1:
			var x := minf(long * i / nb, long)
			while k < l.size() - 1 and s[k + 1] < x:
				k += 1
			var a: int = l[k]
			var b: int = l[(k + 1) % l.size()] if ferme or k < l.size() - 1 else a
			var lb: float = (s[k + 1] if k < l.size() - 1 else long) - s[k]
			var t := clampf((x - s[k]) / lb, 0.0, 1.0) if lb > 1e-6 else 0.0
			pts.append({"p": q.p[a].lerp(q.p[b], t), "n": q.n[a].lerp(q.n[b], t).normalized(), "s": x, "a": a, "b": b, "k": t})
		for i in pts.size():
			var av: Vector3 = pts[i - 1].p if i > 0 else (pts[pts.size() - 2].p if ferme else pts[0].p)
			var ap: Vector3 = pts[i + 1].p if i < pts.size() - 1 else (pts[1].p if ferme else pts[i].p)
			pts[i].t = (ap - av).normalized()
			pts[i].d = (pts[i].n as Vector3).cross(pts[i].t).normalized()
		r.append({"pts": pts, "long": long, "ferme": ferme})
	return r


static func _sommet(z: ToileCorps.Piece, q: ToileCorps.Piece, e: Dictionary, p: Vector3, n: Vector3, uv: Vector2) -> int:
	z.p.append(p)
	z.n.append(n)
	z.uv.append(uv)
	z.g.append(0.0)
	if float(e.k) < 0.001 or e.a == e.b:
		for k in 4:
			z.os.append(q.os[e.a * 4 + k])
			z.w.append(q.w[e.a * 4 + k])
	else:
		var d := {}
		for k in 4:
			d[q.os[e.a * 4 + k]] = float(d.get(q.os[e.a * 4 + k], 0.0)) + q.w[e.a * 4 + k] * (1.0 - float(e.k))
			d[q.os[e.b * 4 + k]] = float(d.get(q.os[e.b * 4 + k], 0.0)) + q.w[e.b * 4 + k] * float(e.k)
		z._poids(d)
	return z.p.size() - 1


## Une bande tissée entre des rangs de points : f(point du bord, rang) -> Vector3 ; uv : (mètres, rang / dernier)
static func _bande(q: ToileCorps.Piece, l: Dictionary, rangs: int, f: Callable, metres := false, haut := 1.0) -> ToileCorps.Piece:
	var z := Piece.new()
	var np: int = l.pts.size()
	for r in rangs:
		for e in l.pts:
			_sommet(z, q, e, f.call(e, r), e.n, Vector2(e.s, float(r) / (rangs - 1) * (haut if metres else 1.0)))
	for r in rangs - 1:
		for i in np - 1:
			var a := r * np + i
			z.tri.append_array([a, a + np, a + 1, a + 1, a + np, a + np + 1])
	z.n = ToileCorps.normales(z.p, z.tri)
	if l.ferme:
		for r in rangs:
			var m := (z.n[r * np] + z.n[r * np + np - 1]).normalized()
			z.n[r * np] = m
			z.n[r * np + np - 1] = m
	return z


## L'ourlet : l'étoffe se replie, on en voit l'épaisseur.
static func ourlet(q: ToileCorps.Piece, nom: String, ep: float) -> Array:
	var r := []
	for l in suivre(q, nom, 0.022):
		r.append(_bande(q, l, 4, func(e: Dictionary, k: int) -> Vector3:
			match k:
				0: return e.p
				1: return e.p + e.d * ep * 0.45 - e.n * ep * 0.5
				2: return e.p - e.n * ep * 1.0
			return e.p - e.n * ep * 1.1 - e.d * 0.012, true, 0.02))
	return r


## La bande d'étoffe qui longe un bord, découpée dans la forme elle-même : elle en épouse tous les creux.
static func longer(q: ToileCorps.Piece, nom: String, large: float, hors: Callable) -> ToileCorps.Piece:
	var L := suivre(q, nom, 0.016)
	if L.is_empty():
		return null
	var z := Piece.new()
	z.p = q.p.duplicate()
	z.n = q.n.duplicate()
	z.uv = q.uv.duplicate()
	z.os = q.os.duplicate()
	z.w = q.w.duplicate()
	z.g.resize(q.p.size())
	z.tri = q.tri.duplicate()
	var n := q.p.size()
	var loin := large + 0.09
	# les points du bord, rangés par cases de 10 cm : chaque sommet ne regarde qu'autour de lui
	var cases := {}
	for li in L.size():
		for i in L[li].pts.size():
			var c := Vector3i((L[li].pts[i].p * 10.0).floor())
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for dz in range(-1, 2):
						var k := c + Vector3i(dx, dy, dz)
						if not cases.has(k):
							cases[k] = []
						cases[k].append([li, i])
	var f := PackedFloat32Array()
	f.resize(n)
	var sur := {}
	for i in n:
		var d := loin * loin
		var ss := 0.0
		var ici := []
		for c in cases.get(Vector3i((q.p[i] * 10.0).floor()), []):
			var e: Dictionary = L[c[0]].pts[c[1]]
			var x: float = q.p[i].distance_squared_to(e.p)
			if x < d:
				d = x
				ss = e.s
				ici = c
		if not ici.is_empty():                                # entre deux points du bord, au plus près
			var pts: Array = L[ici[0]].pts
			for zi in [ici[1] - 1, ici[1]]:
				if zi < 0 or zi >= pts.size() - 1:
					continue
				var ab: Vector3 = pts[zi + 1].p - pts[zi].p
				var u := clampf((q.p[i] - (pts[zi].p as Vector3)).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
				var x: float = q.p[i].distance_squared_to((pts[zi].p as Vector3) + ab * u)
				if x <= d:
					d = x
					ss = lerpf(pts[zi].s, pts[zi + 1].s, u)
		f[i] = large - sqrt(d)
		z.uv[i] = Vector2(ss, sqrt(d))
	for e in q.bords.get(nom, []):
		for i in e:
			sur[i] = true
	for i in sur:
		f[i] = large
		z.uv[i].y = 0.0
	var garde := PackedInt32Array()                       # seulement ce qui peut y toucher
	for t in range(0, z.tri.size(), 3):
		if f[z.tri[t]] > 0.0 or f[z.tri[t + 1]] > 0.0 or f[z.tri[t + 2]] > 0.0:
			garde.append_array([z.tri[t], z.tri[t + 1], z.tri[t + 2]])
	z.tri = garde
	# là où le bord revient à son début, la longueur saute : on ouvre
	var long: float = L[0].long
	var double := {}
	for t in range(0, z.tri.size(), 3):
		var a := z.uv[z.tri[t]].x
		var b := z.uv[z.tri[t + 1]].x
		var c := z.uv[z.tri[t + 2]].x
		if maxf(a, maxf(b, c)) - minf(a, minf(b, c)) < long * 0.5:
			continue
		for k in 3:
			var i := z.tri[t + k]
			if z.uv[i].x < long * 0.5:
				if not double.has(i):
					double[i] = z.ajouter(z.p[i], z.n[i], z.uv[i] + Vector2(long, 0), z.os, z.w, i)
					f.append(f[i])
				z.tri[t + k] = double[i]
	z.couper(f, "fin")
	z.tasser()
	for i in z.p.size():
		z.uv[i].y = clampf(z.uv[i].y / large, 0.0, 1.0)
		z.p[i] += z.n[i] * float(hors.call(z.uv[i]))
	return z


## Un volant, une dentelle, un col : ce qui dépasse du bord.
static func depasser(q: ToileCorps.Piece, nom: String, large: float, genre: String, lieu: String) -> Array:
	var r := []
	for l in suivre(q, nom, 0.011 if genre == "volant" else 0.018):
		var ondes := maxi(4, roundi(float(l.long) / (large * 0.42 + 0.018)))
		r.append(_bande(q, l, 5, func(e: Dictionary, k: int) -> Vector3:
			var h := float(k) / 4.0
			var d: Vector3 = e.d
			var n: Vector3 = e.n
			if genre == "col":
				var hz := Vector3(n.x, 0, n.z).normalized()
				return e.p + (Vector3.UP * 0.95 + hz * 0.20 * h).normalized() * large * h + hz * 0.004
			var onde := sin(TAU * ondes * float(e.s) / float(l.long))
			var ev := 0.24 if lieu != "encolure" else 0.15
			var p: Vector3 = e.p + (d + n * ev * h).normalized() * large * h
			if genre == "volant":
				p += n * onde * large * 0.17 * pow(h, 0.8) + Vector3(e.t) * cos(TAU * ondes * float(e.s) / float(l.long)) * large * 0.05 * h
			elif genre == "dentelle":
				p += n * onde * large * 0.07 * h
			return p + n * 0.0015, genre != "dentelle" and genre != "franges", large))
	return r


## Un bourrelet de fourrure autour du bord.
static func bourrelet(q: ToileCorps.Piece, nom: String, large: float) -> Array:
	var r := []
	var ra := large * 0.5
	for l in suivre(q, nom, 0.013):
		var np: int = l.pts.size()
		r.append(_bande(q, l, 8, func(e: Dictionary, k: int) -> Vector3:
			var a := -TAU * k / 7.0
			var i := (roundi(float(e.s) / float(l.long) * (np - 1)) % (np - 1)) * 7 + k % 7
			var b := 0.80 + 0.38 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
			return e.p - e.d * ra * 0.35 + (e.n * sin(a) * 0.62 + e.d * cos(a)) * ra * b + e.n * ra * 0.30))
	return r


# ================================================================ les ornements
static var _modeles := {}


## Un petit modèle : {v, n, c (rôle : 0 couleur, 1 métal de la monture, 2 sombre), ix}, face vers +z, haut vers +y, taille 1.
static func modele(nom: String) -> Dictionary:
	if _modeles.has(nom):
		return _modeles[nom]
	var m := {"v": PackedVector3Array(), "n": PackedVector3Array(), "r": PackedByteArray(), "ix": PackedInt32Array()}
	match nom:
		"perle", "perle_fine":
			_tourner(m, [[0.0, 1.0], [0.55, 0.84], [0.95, 0.30], [0.86, -0.4]], 8, 0)
		"goutte":
			_boule_en_goutte(m)
		"bouton":
			_tourner(m, [[0.0, 0.22], [0.55, 0.24], [0.72, 0.40], [0.95, 0.34], [1.0, 0.0]], 12, 0)
			for k in 4:
				_tourner(m, [[0.0, 0.27], [0.11, 0.25]], 5, 2, Vector3(cos(k * PI / 2 + 0.78) * 0.26, sin(k * PI / 2 + 0.78) * 0.26, 0))
		"bouton_metal":
			_tourner(m, [[0.0, 0.62], [0.35, 0.52], [0.42, 0.40], [0.80, 0.40], [0.98, 0.2], [0.98, 0.0]], 12, 0)
			for k in 6:
				_tourner(m, [[0.0, 0.52], [0.13, 0.38]], 4, 0, Vector3(cos(k * TAU / 6) * 0.62, sin(k * TAU / 6) * 0.62, 0))
		"pierre":
			_tourner(m, [[0.0, 0.80], [0.48, 0.74], [0.82, 0.34]], 8, 0, Vector3.ZERO, true)
			_tourner(m, [[0.80, 0.30], [0.96, 0.44], [1.14, 0.22], [1.14, 0.0]], 12, 1)
		"grelot":
			_tourner(m, [[0.0, 1.9], [0.55, 1.75], [0.98, 1.15], [0.98, 0.85], [0.55, 0.2], [0.0, 0.05]], 9, 0, Vector3(0, -1.0, 0))
			_plaque(m, [Vector2(-0.10, -1.75), Vector2(0.10, -1.75), Vector2(0.10, -0.9), Vector2(-0.10, -0.9)], 1.92, 0.0, 2)
		"medaille":
			_tourner(m, [[0.0, 0.18], [0.74, 0.18], [0.80, 0.34], [0.96, 0.34], [1.0, 0.0]], 14, 0)
			_plaque(m, _etoile(5, 0.58, 0.24), 0.34, 0.16, 0)
		"etoile":
			_plaque(m, _etoile(5, 1.0, 0.44), 0.30, 0.30, 0, true)
		"lune":
			var l := []
			for k in 13:
				var a := 0.62 + (TAU - 1.24) * k / 12.0
				l.append(Vector2(cos(a), sin(a)))
			for k in 11:
				var a := (TAU - 0.95) - (TAU - 1.9) * k / 10.0
				l.append(Vector2(0.34 + cos(a) * 0.74, sin(a) * 0.74))
			_plaque(m, l, 0.26, 0.26, 0)
		"feuille":
			_plaque(m, [Vector2(0, 1.1), Vector2(0.30, 0.72), Vector2(0.52, 0.25), Vector2(0.50, -0.22), Vector2(0.24, -0.62), Vector2(0.05, -0.74), Vector2(0.05, -1.05), Vector2(-0.05, -1.05), Vector2(-0.05, -0.74), Vector2(-0.24, -0.62), Vector2(-0.50, -0.22), Vector2(-0.52, 0.25), Vector2(-0.30, 0.72)], 0.24, 0.24, 0, true)
		"lys":
			_plaque(m, [Vector2(0, 1.1), Vector2(0.20, 0.72), Vector2(0.27, 0.35), Vector2(0.18, -0.16), Vector2(-0.18, -0.16), Vector2(-0.27, 0.35), Vector2(-0.20, 0.72)], 0.26, 0.26, 0, true)
			for s in [1.0, -1.0]:
				var l := [Vector2(0.22, -0.16), Vector2(0.27, 0.20), Vector2(0.50, 0.52), Vector2(0.76, 0.52), Vector2(0.95, 0.28), Vector2(0.88, 0.0), Vector2(0.72, 0.06), Vector2(0.70, 0.24), Vector2(0.56, 0.20), Vector2(0.44, 0.0), Vector2(0.40, -0.16)]
				_plaque(m, l.map(func(p): return Vector2(p.x * s, p.y)) if s > 0.0 else _envers(l.map(func(p): return Vector2(p.x * s, p.y))), 0.24, 0.24, 0)
			_plaque(m, [Vector2(-0.48, -0.16), Vector2(0.48, -0.16), Vector2(0.48, -0.32), Vector2(-0.48, -0.32)], 0.32, 0.32, 0)
			_plaque(m, [Vector2(-0.16, -0.32), Vector2(0.16, -0.32), Vector2(0.34, -0.70), Vector2(0.10, -0.62), Vector2(0, -0.98), Vector2(-0.10, -0.62), Vector2(-0.34, -0.70)], 0.24, 0.24, 0)
		"noeud":
			for s in [1.0, -1.0]:
				_ruban(m, [Vector3(0, 0, 0.16), Vector3(0.40 * s, 0.24, 0.34), Vector3(0.86 * s, 0.26, 0.26), Vector3(0.98 * s, 0.02, 0.10), Vector3(0.80 * s, -0.16, 0.05), Vector3(0.36 * s, -0.08, 0.06), Vector3(0, 0, 0.06)], [0.16, 0.26, 0.30, 0.28, 0.26, 0.22, 0.14])
				_ruban(m, [Vector3(0, 0, 0.10), Vector3(0.20 * s, -0.38, 0.14), Vector3(0.34 * s, -0.80, 0.05), Vector3(0.52 * s, -1.20, 0.10)], [0.10, 0.17, 0.20, 0.22], true)
			_tourner(m, [[0.0, 0.42], [0.14, 0.36], [0.20, 0.1]], 7, 0)
		"rosette":
			for e in 3:
				var r0: float = [1.0, 0.72, 0.44][e]
				var z: float = [0.04, 0.16, 0.28][e]
				var b: int = m.v.size()
				m.v.append(Vector3(0, 0, z + 0.06))
				m.n.append(Vector3.BACK)
				m.r.append(0)
				for k in 25:
					var a := TAU * k / 24.0
					m.v.append(Vector3(cos(a) * r0, sin(a) * r0, z + (0.12 if k % 2 else -0.02)))
					m.n.append(Vector3(cos(a) * 0.3 + (0.5 if k % 2 else -0.5) * sin(a), sin(a) * 0.3 - (0.5 if k % 2 else -0.5) * cos(a), 1).normalized())
					m.r.append(0)
				for k in 24:
					m.ix.append_array([b, b + k + 2, b + k + 1])
			_tourner(m, [[0.0, 0.52], [0.13, 0.46], [0.18, 0.3]], 7, 1)
		"gland":
			_tourner(m, [[0.0, 0.36], [0.22, 0.28], [0.28, 0.0], [0.20, -0.2]], 8, 1)
			var b: int = m.v.size()
			for k in 11:
				var a := TAU * k / 10.0
				for h in [0.0, 1.0]:
					var q: float = 0.16 + 0.20 * h
					m.v.append(Vector3(cos(a) * q, -0.16 - 1.25 * h - (0.08 if k % 2 else 0.0) * h, 0.14 + sin(a) * q * 0.7))
					m.n.append(Vector3(cos(a), 0.1, sin(a)).normalized())
					m.r.append(0)
			for k in 10:
				var i := b + k * 2
				m.ix.append_array([i, i + 1, i + 2, i + 2, i + 1, i + 3])
		"plume":
			var b: int = m.v.size()
			for k in 9:
				var h := k / 8.0
				var x := 0.20 * h * h
				var l := 0.20 * pow(sin(PI * clampf(h * 0.86 + 0.10, 0, 1)), 0.7) + 0.01
				for s in [-1.0, 0.0, 1.0]:
					m.v.append(Vector3(x + s * l, h * 1.0 - 0.10 + absf(s) * 0.07, 0.10 + 0.22 * sin(h * 2.2) - absf(s) * 0.04))
					m.n.append(Vector3(s * 0.3, 0, 1).normalized())
					m.r.append(2 if s == 0.0 and h < 0.2 else 0)
			for k in 8:
				for s in 2:
					var i := b + k * 3 + s
					m.ix.append_array([i, i + 3, i + 1, i + 1, i + 3, i + 4])
	for t in range(0, m.ix.size(), 3):                     # chaque facette tournée du même côté que ses normales
		var i: int = m.ix[t]
		var j: int = m.ix[t + 1]
		var k: int = m.ix[t + 2]
		if ((m.v[k] - m.v[i]) as Vector3).cross(m.v[j] - m.v[i]).dot(m.n[i] + m.n[j] + m.n[k]) < 0.0:
			m.ix[t + 1] = k
			m.ix[t + 2] = j
	_modeles[nom] = m
	return m


static func _etoile(n: int, r: float, creux: float) -> Array:
	var l := []
	for k in n * 2:
		var a := PI / 2 - k * PI / n
		var q := r if k % 2 == 0 else r * creux
		l.append(Vector2(cos(a) * q, sin(a) * q))
	return l


static func _envers(l: Array) -> Array:
	var r := l.duplicate()
	r.reverse()
	return r


## Un profil [rayon, hauteur] tourné autour de z.
static func _tourner(m: Dictionary, profil: Array, n: int, role: int, ou := Vector3.ZERO, facettes := false) -> void:
	var b: int = m.v.size()
	if facettes:
		for r in profil.size() - 1:
			for k in n:
				var q := []
				for z in [[r, k], [r, k + 1], [r + 1, k], [r + 1, k + 1]]:
					var a: float = TAU * (z[1] + 0.5 * (z[0] % 2)) / n
					q.append(ou + Vector3(cos(a) * profil[z[0]][0], sin(a) * profil[z[0]][0], profil[z[0]][1]))
				for t in [[0, 1, 2], [1, 3, 2]]:
					var g: Vector3 = (q[t[2]] - q[t[0]]).cross(q[t[1]] - q[t[0]])
					if g.length() < 1e-5:
						continue
					if g.z < 0.0:
						g = -g
					for z in t:
						m.ix.append(m.v.size())
						m.v.append(q[z])
						m.n.append(g.normalized())
						m.r.append(role)
		return
	for r in profil.size():
		var av: Array = profil[maxi(r - 1, 0)]
		var ap: Array = profil[mini(r + 1, profil.size() - 1)]
		var nr := Vector2(av[1] - ap[1], ap[0] - av[0]).normalized()
		for k in n + 1:
			var a := TAU * k / n
			m.v.append(ou + Vector3(cos(a) * profil[r][0], sin(a) * profil[r][0], profil[r][1]))
			m.n.append(Vector3(cos(a) * nr.x, sin(a) * nr.x, nr.y).normalized())
			m.r.append(role)
	for r in profil.size() - 1:
		for k in n:
			var i := b + r * (n + 1) + k
			m.ix.append_array([i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1])


static func _boule_en_goutte(m: Dictionary) -> void:
	var b: int = m.v.size()
	var prof := [[0.0, 0.25], [0.18, 0.05], [0.40, -0.45], [0.72, -1.0], [0.80, -1.45], [0.56, -1.95], [0.0, -2.15]]
	for r in prof.size():
		for k in 9:
			var a := TAU * k / 8.0
			m.v.append(Vector3(cos(a) * prof[r][0], prof[r][1], 0.6 + sin(a) * prof[r][0] * 0.8))
			m.n.append(Vector3(cos(a), 0.3 - 0.15 * r, sin(a)).normalized())
			m.r.append(1 if r == 0 else 0)
	for r in prof.size() - 1:
		for k in 8:
			var i := b + r * 9 + k
			m.ix.append_array([i, i + 1, i + 9, i + 1, i + 10, i + 9])


## Une plaquette découpée : contour (sens des aiguilles), épaisseur ; bombee : une arête au milieu.
static func _plaque(m: Dictionary, l: Array, haut: float, ep: float, role: int, bombee := false) -> void:
	var b: int = m.v.size()
	var pts := PackedVector2Array(l)
	if bombee:
		m.v.append(Vector3(0, 0, haut + 0.16))
		m.n.append(Vector3.BACK)
		m.r.append(role)
		for k in pts.size():
			var q := pts[k]
			m.v.append(Vector3(q.x, q.y, haut))
			m.n.append(Vector3(q.x * 0.5, q.y * 0.5, 1).normalized())
			m.r.append(role)
		for k in pts.size():
			m.ix.append_array([b, b + 1 + k, b + 1 + (k + 1) % pts.size()])
	else:
		for q in pts:
			m.v.append(Vector3(q.x, q.y, haut))
			m.n.append(Vector3.BACK)
			m.r.append(role)
		var t := Geometry2D.triangulate_polygon(pts)
		for i in t:
			m.ix.append(b + i)
	if ep <= 0.0:
		return
	var c: int = m.v.size()
	for k in pts.size() + 1:
		var q := pts[k % pts.size()]
		var n := Vector3(q.x, q.y, 0.1).normalized()
		for z in [haut, haut - ep]:
			m.v.append(Vector3(q.x, q.y, z))
			m.n.append(n)
			m.r.append(role)
	for k in pts.size():
		var i := c + k * 2
		m.ix.append_array([i, i + 1, i + 2, i + 2, i + 1, i + 3])


static func _ruban(m: Dictionary, pts: Array, larg: Array, debout := false) -> void:
	var b: int = m.v.size()
	for k in pts.size():
		var t: Vector3 = ((pts[mini(k + 1, pts.size() - 1)] as Vector3) - pts[maxi(k - 1, 0)]).normalized()
		var n := Vector3(-t.z, 0.15, absf(t.x) + 0.25).normalized() if not debout else Vector3(0, 0.1, 1)
		var c := Vector3(t.y, -t.x, 0).normalized() if debout else Vector3.UP
		for s in [-1.0, 1.0]:
			m.v.append(pts[k] + c * s * larg[k])
			m.n.append(n)
			m.r.append(0)
	for k in pts.size() - 1:
		var i := b + k * 2
		m.ix.append_array([i, i + 1, i + 2, i + 2, i + 1, i + 3])


## Pose un modèle : au point p, face vers n, haut vers h. Il tient d'un bloc aux mêmes os que l'endroit où il est cousu.
static func poser(t: Tas, nom: String, p: Vector3, n: Vector3, h: Vector3, taille: float, tour: float, teintes: Array, matiere: Vector2, monture: Vector2, os: Array, w: Array) -> void:
	var m := modele(nom)
	n = n.normalized()
	h = (h - n * h.dot(n)).normalized() if absf(h.normalized().dot(n)) < 0.98 else n.cross(Vector3.RIGHT).normalized()
	var c := h.cross(n)
	var B := Basis(c, h, n)
	if tour != 0.0:
		B = B * Basis(Vector3.BACK, deg_to_rad(tour))
	var b := t.v.size()
	for i in m.v.size():
		t.v.append(p + B * (m.v[i] * taille))
		t.n.append(B * m.n[i])
		var r: int = m.r[i]
		t.c.append(teintes[r])
		t.uv.append(monture if r == 1 else matiere)
		for k in 4:
			t.os.append(os[k])
			t.w.append(w[k])
	for i in m.ix:
		t.ix.append(b + i)


## Un endroit d'une pièce : angle et hauteur → {p, n, os, w} ou {}.
static func endroit(pc: Dictionary, a: float, h: float) -> Dictionary:
	var q: ToileCorps.Piece = pc.p
	var par: PackedVector2Array = pc.par
	if not pc.has("cases"):                                # triangles rangés par hauteur
		var C := []
		C.resize(41)
		for i in 41:
			C[i] = PackedInt32Array()
		for t in range(0, q.tri.size(), 3):
			var y0 := minf(par[q.tri[t]].y, minf(par[q.tri[t + 1]].y, par[q.tri[t + 2]].y))
			var y1 := maxf(par[q.tri[t]].y, maxf(par[q.tri[t + 1]].y, par[q.tri[t + 2]].y))
			for k in range(clampi(int(y0 * 32.0) + 4, 0, 40), clampi(int(y1 * 32.0) + 4, 0, 40) + 1):
				C[k].append(t)
		pc.cases = C
	for t in pc.cases[clampi(int(h * 32.0) + 4, 0, 40)]:
		var A := par[q.tri[t]]
		var B := par[q.tri[t + 1]]
		var D := par[q.tri[t + 2]]
		var tours := [0.0]
		if maxf(A.x, maxf(B.x, D.x)) - minf(A.x, minf(B.x, D.x)) > PI:
			if A.x < 0.0: A.x += TAU
			if B.x < 0.0: B.x += TAU
			if D.x < 0.0: D.x += TAU
		if maxf(A.x, maxf(B.x, D.x)) > PI:
			tours = [0.0, TAU]
		elif minf(A.x, minf(B.x, D.x)) < -PI:
			tours = [0.0, -TAU]
		for to in tours:
			var z := Vector2(a + to, h)
			var det := (B.x - A.x) * (D.y - A.y) - (D.x - A.x) * (B.y - A.y)
			if absf(det) < 1e-10:
				continue
			var u := ((z.x - A.x) * (D.y - A.y) - (D.x - A.x) * (z.y - A.y)) / det
			var v := ((B.x - A.x) * (z.y - A.y) - (z.x - A.x) * (B.y - A.y)) / det
			if u < -0.001 or v < -0.001 or u + v > 1.001:
				continue
			var i := q.tri[t]
			var j := q.tri[t + 1]
			var k := q.tri[t + 2]
			var g := i if u + v < 0.5 else j if u > v else k
			return {"p": q.p[i] * (1.0 - u - v) + q.p[j] * u + q.p[k] * v, "n": (q.n[i] * (1.0 - u - v) + q.n[j] * u + q.n[k] * v).normalized(),
				"os": [q.os[g * 4], q.os[g * 4 + 1], q.os[g * 4 + 2], q.os[g * 4 + 3]], "w": [q.w[g * 4], q.w[g * 4 + 1], q.w[g * 4 + 2], q.w[g * 4 + 3]]}
	return {}
