class_name Toits
extends RefCounted
## Un toit sur n'importe quelle forme de maison : chaque mur a son pan, tous de même pente ; un pignon laisse le mur monter
## droit. C'est un « squelette droit » : on fait rentrer les bords tous ensemble, et l'on note où ils se rencontrent.
##
## Calculs en nombres à double précision (deux nombres par point, pas de Vector2) et bords à peine bougés au hasard : deux
## rencontres n'arrivent alors jamais au même instant, et chaque cas se traite tout seul.

const PRES := 1e-9


## contours : des polygones [Vector2…], l'extérieur dans le sens direct (aire > 0), les trous à l'envers.
## pans : un tableau par contour, par côté : {vite: 1.0 (pan) ou 0.0 (pignon, mur voisin), sort: débord vers dehors}.
## Rend {faces: [{c: contour, s: côté, p: [Vector3(x, avancée, z)…]}], aretes: [{a, b, n: [face, face], creux}], plat: [polygones], fin},
## ou {} si la forme ne s'y prête pas.
static func calculer(contours: Array, pans: Array, t_max := INF) -> Dictionary:
	for essai in 6:
		var r := _essayer(contours, pans, t_max, essai)
		if not r.is_empty():
			return r
	return {}


static func aire(p: PackedVector2Array) -> float:
	var s := 0.0
	for k in p.size():
		s += p[k].cross(p[(k + 1) % p.size()])
	return s * 0.5


static func _essayer(contours: Array, pans: Array, t_max: float, essai: int) -> Dictionary:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 4177 + essai * 911
	var bouge := 1.2e-5 * (1.0 + essai * 2.0)
	# --- les bords : normale vers dedans (nx, ny), distance c, vitesse
	var B := []
	var origine := Vector2.ZERO
	for q in contours[0]:
		origine += q / contours[0].size()
	var boucles := []                                   # chaque boucle : [sommet…] ; sommet : {g, d (bords), x, y, vx, vy, t, noeud}
	var noeuds := []                                    # [x, y, t]
	for ci in contours.size():
		var P: PackedVector2Array = contours[ci]
		var debut := B.size()
		var n := P.size()
		for s in n:
			var a := P[s] - origine
			var b := P[(s + 1) % n] - origine
			var dx: float = b.x - a.x
			var dy: float = b.y - a.y
			var l := sqrt(dx * dx + dy * dy)
			if l < 1e-4:
				return {}
			var g: float = atan2(dy, dx) + hasard.randf_range(-bouge, bouge)
			var nx := -sin(g)
			var ny := cos(g)
			var mx: float = (a.x + b.x) * 0.5
			var my: float = (a.y + b.y) * 0.5
			var Q: Dictionary = pans[ci][s]
			B.append({"nx": nx, "ny": ny, "c": nx * mx + ny * my - float(Q.sort) + hasard.randf_range(-bouge, bouge), "v": float(Q.vite), "ci": ci, "s": s, "arcs": []})
		var l := []
		for s in n:
			var v := _sommet(B, debut + (s - 1 + n) % n, debut + s, 0.0)
			if v.is_empty():
				return {}
			l.append(v)
		boucles.append(l)
	var depart := []
	for l in boucles:
		var poly := PackedVector2Array()
		for v in l:
			v.noeud = noeuds.size()
			noeuds.append([v.x, v.y, 0.0])
			poly.append(Vector2(v.x, v.y))
		depart.append(poly)
		for k in l.size():                              # le bas de chaque face
			var v: Dictionary = l[k]
			var w: Dictionary = l[(k + 1) % l.size()]
			var d := Vector2(w.x - v.x, w.y - v.y)
			var e: Dictionary = B[v.d]
			if d.x * e.ny - d.y * e.nx <= 0.0:                  # le débord a retourné ce côté
				return {}
			e.arcs.append([v.noeud, w.noeud])
	var total := 0.0
	for p in depart:
		total += aire(p)
	var cadre := Rect2(depart[0][0], Vector2.ZERO)
	for p in depart:
		for q in p:
			cadre = cadre.expand(q)
	cadre = cadre.grow(0.2)
	# --- on avance de rencontre en rencontre
	var t := 0.0
	var aretes := []
	var garde := 0
	while not boucles.is_empty():
		garde += 1
		if garde > 400:
			return {}
		var ev := _prochaine(B, boucles, t)
		if ev.is_empty():
			return {}
		if ev.t >= t_max:
			break
		t = maxf(t, ev.t)
		if ev.quoi == "bord":
			var l: Array = boucles[ev.b]
			var n := l.size()
			var v: Dictionary = l[ev.k]
			var w: Dictionary = l[(ev.k + 1) % n]
			if n == 3:
				var z: Dictionary = l[(ev.k + 2) % n]
				var no := _noeud(noeuds, (_px(v, t) + _px(w, t)) * 0.5, (_py(v, t) + _py(w, t)) * 0.5, t)
				for q in [v, w, z]:
					_finir(B, aretes, q, no)
				boucles.remove_at(ev.b)
				continue
			var m := _sommet(B, v.g, w.d, t)
			var no := _noeud(noeuds, (_px(v, t) + _px(w, t)) * 0.5, (_py(v, t) + _py(w, t)) * 0.5, t)
			_finir(B, aretes, v, no)
			_finir(B, aretes, w, no)
			if m.is_empty():
				return {}
			_recaler(m, noeuds[no], t)
			m.noeud = no
			l[ev.k] = m
			l.remove_at((ev.k + 1) % n)
		else:                                           # un angle rentrant touche un bord : la boucle se coupe, ou deux se rejoignent
			var l: Array = boucles[ev.b]
			var v: Dictionary = l[ev.k]
			var L2: Array = boucles[ev.b2]
			var bord: int = L2[ev.k2].d
			var no := _noeud(noeuds, _px(v, t), _py(v, t), t)
			_finir(B, aretes, v, no)
			var v1 := _sommet(B, v.g, bord, t)
			var v2 := _sommet(B, bord, v.d, t)
			if v1.is_empty() or v2.is_empty():
				return {}
			for q in [v1, v2]:
				_recaler(q, noeuds[no], t)
				q.noeud = no
			if ev.b == ev.b2:
				var un := [v1]                                 # du bord touché jusqu'à l'angle
				var k: int = (ev.k2 + 1) % l.size()
				while k != ev.k:
					un.append(l[k])
					k = (k + 1) % l.size()
				var deux := [v2]
				k = (ev.k + 1) % l.size()
				while k != (ev.k2 + 1) % l.size():
					deux.append(l[k])
					k = (k + 1) % l.size()
				boucles.remove_at(ev.b)
				for q in [un, deux]:
					if q.size() > 2:
						boucles.append(q)
					elif q.size() == 2:
						if Vector2(_px(q[0], t) - _px(q[1], t), _py(q[0], t) - _py(q[1], t)).length() > 0.02:
							return {}
						for w in q:
							_finir(B, aretes, w, no)
			else:
				var un := [v1]
				for q in L2.size():
					un.append(L2[(ev.k2 + 1 + q) % L2.size()])
				un.append(v2)
				for q in l.size() - 1:
					un.append(l[(ev.k + 1 + q) % l.size()])
				var hautes := [ev.b, ev.b2]
				hautes.sort()
				boucles.remove_at(hautes[1])
				boucles.remove_at(hautes[0])
				boucles.append(un)
	# --- arrêté en route : le haut est plat
	var plat := []
	if not boucles.is_empty():
		t = t_max
		for l in boucles:
			var poly := PackedVector2Array()
			for v in l:
				var no := _noeud(noeuds, _px(v, t), _py(v, t), t)
				_finir(B, aretes, v, no)
				v.fin = no
				poly.append(Vector2(noeuds[no][0], noeuds[no][1]) + origine)
			for k in l.size():
				(B[l[k].d].arcs as Array).append([l[k].fin, l[(k + 1) % l.size()].fin])
				aretes.append({"a": l[k].fin, "b": l[(k + 1) % l.size()].fin, "g": l[k].d, "d": -1})
			plat.append(poly)
	for q in noeuds:                                     # un point parti hors de la maison : raté
		if not cadre.has_point(Vector2(q[0], q[1])):
			return {}
	# --- les faces : les arcs de chaque bord mis bout à bout
	var faces := []
	var somme := 0.0
	var rang := {}
	for i in B.size():
		if B[i].v == 0.0:
			continue
		var cycle := _enchainer(B[i].arcs)
		if cycle.is_empty():
			return {}
		var p := []
		for no in cycle:
			var q := Vector3(noeuds[no][0] + origine.x, noeuds[no][2], noeuds[no][1] + origine.y)
			if p.is_empty() or (p.back() as Vector3).distance_to(q) > 0.004:
				p.append(q)
		while p.size() > 1 and (p.back() as Vector3).distance_to(p[0]) < 0.004:
			p.pop_back()
		if p.size() < 3:
			continue
		var a := 0.0
		for k in p.size():
			a += p[k].x * p[(k + 1) % p.size()].z - p[(k + 1) % p.size()].x * p[k].z
		if a < -1e-4:
			return {}
		somme += a * 0.5
		rang[i] = faces.size()
		faces.append({"c": B[i].ci, "s": B[i].s, "p": p, "dedans": Vector2(B[i].nx, B[i].ny)})
	for p in plat:
		somme += aire(p)
	if absf(somme - total) > maxf(0.02, total * 0.004):
		return {}
	var L := []
	for x in aretes:
		var a := Vector3(noeuds[x.a][0] + origine.x, noeuds[x.a][2], noeuds[x.a][1] + origine.y)
		var b := Vector3(noeuds[x.b][0] + origine.x, noeuds[x.b][2], noeuds[x.b][1] + origine.y)
		if a.distance_to(b) < 0.02:
			continue
		var y := {"a": a, "b": b, "f": [rang.get(x.g, -1), rang.get(x.d, -1)], "creux": x.get("creux", false), "plat": x.d == -1}
		for i in [x.g, x.d]:                             # le pignon ou le mur voisin que longe cette arête
			if i >= 0 and B[i].v == 0.0:
				y.bord = [B[i].ci, B[i].s]
		L.append(y)
	return {"faces": faces, "aretes": L, "plat": plat, "fin": t}


## Le sommet entre deux bords, à l'instant t, et sa vitesse.
static func _sommet(B: Array, g: int, d: int, t: float) -> Dictionary:
	var a: Dictionary = B[g]
	var b: Dictionary = B[d]
	var det: float = a.nx * b.ny - a.ny * b.nx
	if absf(det) < 1e-13:
		return {}
	var ca: float = a.c + a.v * t
	var cb: float = b.c + b.v * t
	return {"g": g, "d": d, "t": t, "x": (ca * b.ny - cb * a.ny) / det, "y": (a.nx * cb - b.nx * ca) / det, "vx": (a.v * b.ny - b.v * a.ny) / det, "vy": (a.nx * b.v - b.nx * a.v) / det,
		"creux": det < 0.0}


## Entre deux bords presque parallèles, le croisement calculé est loin : la rencontre qu'on vient de voir fait foi.
static func _recaler(v: Dictionary, no: Array, t: float) -> void:
	v.x = no[0]
	v.y = no[1]
	v.t = t


static func _px(v: Dictionary, t: float) -> float:
	return v.x + v.vx * (t - v.t)


static func _py(v: Dictionary, t: float) -> float:
	return v.y + v.vy * (t - v.t)


static func _noeud(noeuds: Array, x: float, y: float, t: float) -> int:
	noeuds.append([x, y, t])
	return noeuds.size() - 1


static func _finir(B: Array, aretes: Array, v: Dictionary, no: int) -> void:
	B[v.g].arcs.append([v.noeud, no])
	B[v.d].arcs.append([v.noeud, no])
	aretes.append({"a": v.noeud, "b": no, "g": v.g, "d": v.d, "creux": v.creux})


## La prochaine rencontre après t : un bord réduit à rien, ou un angle rentrant qui touche un bord.
static func _prochaine(B: Array, boucles: Array, t: float) -> Dictionary:
	var mieux := {}
	var tot := INF
	for b in boucles.size():
		var l: Array = boucles[b]
		var n := l.size()
		for k in n:
			var v: Dictionary = l[k]
			var w: Dictionary = l[(k + 1) % n]
			var e: Dictionary = B[v.d]
			var ex: float = e.ny                             # le long du bord
			var ey: float = -e.nx
			var l1: float = (w.vx - v.vx) * ex + (w.vy - v.vy) * ey
			if l1 < -PRES:
				var l0: float = (_px(w, t) - _px(v, t)) * ex + (_py(w, t) - _py(v, t)) * ey
				var x := t + maxf(0.0, l0) / -l1
				if x < tot:
					tot = x
					mieux = {"quoi": "bord", "b": b, "k": k, "t": x}
	for b in boucles.size():
		var l: Array = boucles[b]
		for k in l.size():
			var v: Dictionary = l[k]
			if not v.creux:
				continue
			for b2 in boucles.size():
				var L2: Array = boucles[b2]
				for k2 in L2.size():
					var i: int = L2[k2].d
					if i == v.g or i == v.d:
						continue
					var e: Dictionary = B[i]
					var approche: float = e.nx * v.vx + e.ny * v.vy - e.v
					if approche > -PRES:
						continue
					var dist: float = e.nx * _px(v, t) + e.ny * _py(v, t) - e.c - e.v * t
					if dist < -1e-6:
						continue
					var x := t + maxf(0.0, dist) / -approche
					if x >= tot:
						continue
					var w: Dictionary = L2[(k2 + 1) % L2.size()]
					var u: float = (_px(v, x) - _px(L2[k2], x)) * e.ny - (_py(v, x) - _py(L2[k2], x)) * e.nx
					var lg: float = (_px(w, x) - _px(L2[k2], x)) * e.ny - (_py(w, x) - _py(L2[k2], x)) * e.nx
					if u < -1e-7 or u > lg + 1e-7:
						continue
					tot = x
					mieux = {"quoi": "coupe", "b": b, "k": k, "b2": b2, "k2": k2, "t": x}
	return mieux


## Des segments [noeud, noeud] en une seule boucle ; [] s'ils n'en font pas une.
static func _enchainer(arcs: Array) -> Array:
	var de := {}
	for k in arcs.size():
		if arcs[k][0] == arcs[k][1]:
			continue
		for q in 2:
			if not de.has(arcs[k][q]):
				de[arcs[k][q]] = []
			de[arcs[k][q]].append(k)
	for no in de:
		if de[no].size() != 2:
			return []
	var res := [arcs[0][0]]
	var k := 0
	var ici: int = arcs[0][1]
	while ici != arcs[0][0]:
		res.append(ici)
		var suite: Array = de[ici]
		k = suite[1] if suite[0] == k else suite[0]
		ici = arcs[k][1] if arcs[k][0] == ici else arcs[k][0]
		if res.size() > arcs.size() + 1:
			return []
	return res if res.size() == arcs.filter(func(x): return x[0] != x[1]).size() else []


# ================================================================ hauteur en un point
## L'avancée (à multiplier par la pente) du toit au-dessus de ce point ; -1 s'il est hors du toit.
static func avancee(R: Dictionary, q: Vector2) -> float:
	var mieux := -1.0
	for f in R.faces:
		var p: Array = f.p
		var dedans := false
		var j := p.size() - 1
		for i in p.size():
			if (p[i].z > q.y) != (p[j].z > q.y) and q.x < (p[j].x - p[i].x) * (q.y - p[i].z) / (p[j].z - p[i].z) + p[i].x:
				dedans = not dedans
			j = i
		if dedans:
			mieux = maxf(mieux, avancee_face(f, q))
	return mieux


## Sur le plan de cette face (même hors d'elle).
static func avancee_face(f: Dictionary, q: Vector2) -> float:
	var a: Vector3 = f.p[0]
	return a.y + (q - Vector2(a.x, a.z)).dot(f.dedans)
