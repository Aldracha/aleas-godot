class_name Atres
extends RefCounted
## La cheminée des maisons de la ville (2 janvier) : leurs toits fumaient, mais il n'y avait pas de feu dessous. Chaque maison a
## maintenant son foyer au rez-de-chaussée, contre un mur aveugle ; le conduit monte le long du mur d'étage en étage, se couche sous
## les combles et sort par la souche, au faîte. Rien n'est enregistré : la place se déduit du plan, la même au serveur (on s'y
## cogne, on s'y chauffe, on y cuit) et chez les joueurs.

const LARGE := 0.80                       # demi-largeur et profondeur du foyer (m)
const PROFOND := 0.62
const LARGE_C := 0.42                     # … et du conduit, aux étages
const PROFOND_C := 0.43
const RETRAIT := 0.10                     # la face du mur, depuis l'axe de la cloison
const COURSE_MAX := 3.9                   # de combien le conduit peut se coucher sous le toit

static var _vus := {}


## La cheminée de ce bâtiment, dans son repère (centre du plan, y au sol fini), ou {} :
## {o: pied du mur, d: vers la pièce, i, j, c, niveaux, ye: haut des murs, yf: haut du faîte, sortie: sous la souche, toit: module}.
static func de(s: Dictionary) -> Dictionary:
	if not s.has("modules") or not Capitale.est_ville(s) or not s.get("atre", true):
		return {}
	var cle := hash([s.get("plan", ""), s.w, s.d, s.get("x", 0.0), s.get("z", 0.0), s.modules])
	if not _vus.has(cle):
		if _vus.size() > 600:
			_vus.clear()
		_vus[cle] = _chercher(s)
	return _vus[cle]


static func _chercher(s: Dictionary) -> Dictionary:
	var plan := str(s.get("plan", ""))
	if plan.contains("chapelle") or plan.contains("halle"):
		return {}
	var murs := {}                                     # [i, j, n, c] -> mur aveugle ?
	var sols := {}
	var toits := []
	var genees := {}                                   # cases d'escalier, de départ et d'arrivée
	var haut_n := 0
	for m in s.modules:
		if not Batiments.bati(m):
			return {}
		var dm := Batiments.def(m.t)
		var i := int(m.i)
		var j := int(m.j)
		var n := int(m.n)
		match str(dm.get("famille", "")):
			"mur":
				if str(m.t).begins_with("portique"):
					return {}
				if int(m.c) < 4:
					murs[[i, j, n, int(m.c)]] = str(dm.get("ouverture", "")) == "" and dm.get("bloque", false)
				haut_n = maxi(haut_n, n)
			"sol":
				if not m.has("q"):
					sols[[i, j, n]] = true
			"toit":
				if m.t == "toit_chaume":
					return {}
				if not m.has("q") and not m.has("r"):
					toits.append(m)
			"acces":
				var d := Batiments.DIRS[int(m.get("c", 0))] as Vector2
				for k in [-1, 0, 1]:
					for e in [0, 1]:
						genees[[i + int(d.x) * k, j + int(d.y) * k, n + e]] = true
	if toits.is_empty() or sols.is_empty():
		return {}
	var faite := 0.0
	for m in toits:
		faite = maxf(faite, (m.h as Array).max())
	var k_ := float(Batiments.R().case)
	var et := float(Batiments.R().etage)
	var mieux := {}
	var moins := INF
	for cle in murs:
		if int(cle[2]) != 0:
			continue
		for cote in 2:                                 # le mur vu de sa case, ou de la case d'en face
			var c: int = cle[3] if cote == 0 else (int(cle[3]) + 2) % 4
			var dc: Vector2 = Batiments.DIRS[cle[3]]
			var i: int = cle[0] + (int(dc.x) if cote == 1 else 0)
			var j: int = cle[1] + (int(dc.y) if cote == 1 else 0)
			var dehors: Vector2 = Batiments.DIRS[c]
			if not sols.has([i, j, 0]) or sols.has([i + int(dehors.x), j + int(dehors.y), 0]):
				continue                               # il faut une pièce devant et la rue (ou la voisine) derrière
			var bon := true
			for n in haut_n + 1:
				if not _mur(murs, i, j, n, c, true) or not sols.has([i, j, n]) or genees.has([i, j, n]):
					bon = false
			for a in [1, 3]:                           # ni porte ni fenêtre juste à côté, dans les murs en retour
				if not _mur(murs, i, j, 0, (c + a) % 4, false):
					bon = false
			if not bon:
				continue
			var b := Batiments.bord_plan(i, j, c)
			var o: Vector2 = ((b[0] + b[1]) as Vector2) * 0.5 - Vector2(float(s.w), float(s.d)) * k_ * 0.5 - dehors * RETRAIT
			var pied := o - dehors * PROFOND_C * 0.5
			for t in toits:
				if absf(float((t.h as Array).max()) - faite) > 0.01:
					continue
				var h: Array = t.h
				var au_milieu: bool = float(h[1]) > float(h[0]) + 0.01 and float(h[1]) > float(h[2]) + 0.01
				var T := _repere(s, t)
				var q: Vector3 = T.affine_inverse() * Vector3(pied.x, 0, pied.y)
				var zs := [-0.58] if not au_milieu else [0.42, -0.42]
				for z in zs:
					var p: Vector3 = T * Vector3(clampf(q.x, -0.5, 0.5), 0, z)
					var l := Vector2(p.x, p.z).distance_to(pied)
					var prix := l + 0.05 * float(absi(hash([i, j, c, roundi(float(s.get("x", 0.0)) * 10.0)])) % 10)
					if l < COURSE_MAX and prix < moins:
						moins = prix
						mieux = {"o": o, "d": -dehors, "i": i, "j": j, "c": c, "niveaux": haut_n + 1, "ye": (int(t.n) + 1) * et, "yf": (int(t.n) + 1) * et + faite, "sortie": Vector2(p.x, p.z), "toit": t}
	return mieux


## Le mur de ce côté de la case : aveugle (`plein`), ou au moins sans ouverture s'il existe.
static func _mur(murs: Dictionary, i: int, j: int, n: int, c: int, plein: bool) -> bool:
	var d: Vector2 = Batiments.DIRS[c]
	for x in [[i, j, n, c], [i + int(d.x), j + int(d.y), n, (c + 2) % 4]]:
		if murs.has(x):
			return murs[x]
	return not plein


## Le repère d'un pan de toit (le même que FormesBatiments.transformation, sans dépendre de l'affichage).
static func _repere(s: Dictionary, m: Dictionary) -> Transform3D:
	var k := float(Batiments.R().case)
	return Transform3D(Basis(Vector3.UP, Batiments.ANGLE_C[int(m.get("c", 0))] if m.has("c") else 0.0),
		Vector3((float(m.i) + 0.5) * k - float(s.w) * k * 0.5, 0, (float(m.j) + 0.5) * k - float(s.d) * k * 0.5))


## Du repère du bâtiment au monde.
static func au_monde(s: Dictionary, p: Vector2) -> Vector2:
	var k := float(Batiments.R().case)
	return Batiments.vers_monde(s, p.x + float(s.w) * k * 0.5, p.y + float(s.d) * k * 0.5)


## Devant le feu, dans le monde (Vector2.INF : pas de cheminée).
static func devant(s: Dictionary) -> Vector2:
	var a := de(s)
	return Vector2.INF if a.is_empty() else au_monde(s, a.o + a.d * (PROFOND + 0.35))


## Ce qui arrête les passants, étage par étage : {n: [[a, b]]} (monde).
static func murs(s: Dictionary) -> Dictionary:
	var a := de(s)
	var res := {}
	if a.is_empty():
		return res
	var t: Vector2 = (a.d as Vector2).orthogonal()
	for n in int(a.niveaux):
		var l := LARGE if n == 0 else LARGE_C
		var p := PROFOND if n == 0 else PROFOND_C
		var q := [a.o - t * l, a.o - t * l + a.d * p, a.o + t * l + a.d * p, a.o + t * l].map(func(x): return au_monde(s, x))
		res[n] = [[q[0], q[1]], [q[1], q[2]], [q[2], q[3]]]
	return res


## Le feu de la maison où l'on est, si l'on en est assez près (serveur : se chauffer, cuire).
static func proche(bat: Batiments, pos: Vector3, rayon: float) -> bool:
	var s := bat.dedans(pos.x, pos.z)
	if s.is_empty() or absf(pos.y - float(s.get("base_y", pos.y))) > 1.5:
		return false
	var d := devant(s)
	return d.is_finite() and d.distance_to(Vector2(pos.x, pos.z)) <= rayon
