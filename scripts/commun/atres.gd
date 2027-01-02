class_name Atres
extends RefCounted
## La cheminée des maisons : un foyer au rez-de-chaussée contre un mur plein, un conduit qui monte le long du mur d'étage en étage, se
## couche sous les combles et sort par la souche, au faîte.
##
## En ville (2 janvier : les toits fumaient, mais il n'y avait pas de feu dessous), chaque maison a la sienne. Rien n'est enregistré :
## la place se déduit du plan, la même au serveur (on s'y cogne, on s'y chauffe, on y cuit) et chez les joueurs.
## Chez les joueurs, elle se bâtit (touche B, « Habitation ») contre le mur qu'on regarde : le bâtiment retient « atre », la case et le
## côté [i, j, c], et la structure « cheminee » tient le feu, comme un fourneau (Lumieres).

const LARGE := 0.80                       # demi-largeur et profondeur du foyer (m)
const PROFOND := 0.62
const LARGE_C := 0.42                     # … et du conduit, aux étages
const PROFOND_C := 0.43
const RETRAIT := 0.10                     # la face du mur, depuis l'axe de la cloison (maisons de la ville)
const COURSE_MAX := 3.9                   # de combien le conduit peut se coucher sous le toit

static var _vus := {}


## La cheminée de ce bâtiment, dans son repère (centre du plan, y au sol fini), ou {} :
## {o: pied du mur, d: vers la pièce, i, j, c, niveaux, ye: haut des murs, yf: haut du faîte, sortie: sous la souche, toit: module}.
static func de(s: Dictionary) -> Dictionary:
	if not s.has("modules"):
		return {}
	var choisi: Variant = s.get("atre")
	if not choisi is Array and (choisi != null or not Capitale.est_ville(s)):
		return {}
	var cle := hash([s.get("plan", ""), s.w, s.d, s.get("x", 0.0), s.get("z", 0.0), s.modules, choisi])
	if not _vus.has(cle):
		if _vus.size() > 600:
			_vus.clear()
		_vus[cle] = _monter(s, _lire(s), int(choisi[0]), int(choisi[1]), int(choisi[2])) if choisi is Array else _chercher(s)
	return _vus[cle]


# ================================================================ chez les joueurs : le mur qu'on regarde
## Ce qu'il faut savoir du plan. murs : [i, j, n, c] -> {aveugle, passage, t} ; sols : cases entières ; gene : escaliers et échelles.
static func _lire(s: Dictionary) -> Dictionary:
	var L := {"murs": {}, "sols": {}, "gene": {}, "toits": []}
	for m in s.modules:
		var dm := Batiments.def(m.t)
		var i := int(m.i)
		var j := int(m.j)
		var n := int(m.n)
		match str(dm.get("famille", "")):
			"mur":
				if int(m.c) < 4:
					L.murs[[i, j, n, int(m.c)]] = {"aveugle": str(dm.get("ouverture", "")) == "" and dm.get("bloque", false), "passage": Batiments.passage(m.t) > 0.0, "t": str(m.t)}
			"sol":
				if not m.has("q") and m.t != "trappe":
					L.sols[[i, j, n]] = true
			"toit":
				L.toits.append(m)
			"acces":
				L.gene[[i, j, n]] = true
				L.gene[[i, j, n + 1]] = true
				if m.t == "escalier":                    # ses premières marches, et l'arrivée
					var d: Vector2 = Batiments.DIRS[int(m.get("c", 0))]
					L.gene[[i - int(d.x), j - int(d.y), n]] = true
					L.gene[[i + int(d.x), j + int(d.y), n + 1]] = true
	return L


static func _cloison(L: Dictionary, i: int, j: int, n: int, c: int) -> Dictionary:
	var d: Vector2 = Batiments.DIRS[c]
	for x in [[i, j, n, c], [i + int(d.x), j + int(d.y), n, (c + 2) % 4]]:
		if L.murs.has(x):
			return L.murs[x]
	return {}


## Le pied du foyer contre ce mur, dans le repère du bâtiment : [pied, vers la pièce].
static func _pied(s: Dictionary, i: int, j: int, c: int, retrait: float) -> Array:
	var b := Batiments.bord_plan(i, j, c)
	var dehors: Vector2 = Batiments.DIRS[c]
	return [((b[0] + b[1]) as Vector2) * 0.5 - Vector2(float(s.w), float(s.d)) * float(Batiments.R().case) * 0.5 - dehors * retrait, -dehors]


## Le mur visé depuis la pièce, autour du point p (monde) : [i, j, c] ([] : aucun mur par ici).
static func viser(s: Dictionary, p: Vector2) -> Array:
	var L := _lire(s)
	var mieux := []
	var moins := 2.2
	for cle in L.murs:
		if int(cle[2]) != 0:
			continue
		var dc: Vector2 = Batiments.DIRS[cle[3]]
		for x in [[cle[0], cle[1], cle[3]], [cle[0] + int(dc.x), cle[1] + int(dc.y), (int(cle[3]) + 2) % 4]]:
			if not L.sols.has([x[0], x[1], 0]):
				continue
			var q := _pied(s, x[0], x[1], x[2], RETRAIT)
			var l := au_monde(s, q[0] + q[1] * 0.8).distance_to(p)
			if l < moins - 0.001:
				moins = l
				mieux = x
	return mieux


## Peut-on bâtir une cheminée contre ce mur ? "" : oui.
static func refus(s: Dictionary, i: int, j: int, c: int) -> String:
	var L := _lire(s)
	var m := _cloison(L, i, j, 0, c)
	if m.is_empty() or not m.aveugle:
		return "Il faut un mur plein : ni porte, ni fenêtre."
	if not L.sols.has([i, j, 0]) or L.gene.has([i, j, 0]):
		return "L'escalier est trop près."
	for a in [1, 3]:
		if _cloison(L, i, j, 0, (c + a) % 4).get("passage", false):
			return "Une porte est trop près : on ne passerait plus."
	var n := 1
	while L.sols.has([i, j, n]) or L.gene.has([i, j, n]):
		if L.gene.has([i, j, n]):
			return "À l'étage, l'escalier est sur le passage du conduit."
		var mu := _cloison(L, i, j, n, c)
		if not mu.is_empty() and not mu.aveugle:
			return "À l'étage, une porte ou une fenêtre est sur le passage du conduit."
		n += 1
	return ""


## Bâtir une cheminée ici, par les yeux du client (aperçu) et du serveur (qui tranche). `p` : un point de la pièce, devant le mur.
static func refus_pose(structures: Array, cle: String, p: Vector2) -> String:
	var s := {}
	for x in structures:
		if Batiments.est_batiment(x) and Batiments.distance(x, p.x, p.y) <= 0.01:
			s = x
	if s.is_empty():
		return "Une cheminée se bâtit dans une de tes maisons, contre un mur."
	if Cadastre.maitre_etage(s, 0) != cle:
		return "Ce bâtiment n'est pas à toi."
	if s.type != "batiment":
		return "Termine d'abord la construction."
	if not de(s).is_empty():
		return "Cette maison a déjà sa cheminée."
	var v := viser(s, p)
	if v.is_empty():
		return "Approche-toi d'un mur plein."
	var r := refus(s, v[0], v[1], v[2])
	if r != "":
		return r
	var essai := s.duplicate()
	essai.atre = v
	var a := de(essai)
	for n in range(1, int(a.niveaux)):
		if Cadastre.maitre_etage(s, n) != cle:
			return "Le conduit passerait chez quelqu'un d'autre, à l'étage."
	for o in structures:
		if int(o.get("bat", -1)) == int(s.id) and occupe(essai, Vector2(float(o.x), float(o.z)), int(o.get("etage", 0)), 0.3):
			return "Il y a déjà quelque chose contre ce mur." if int(o.get("etage", 0)) == 0 else "À l'étage, quelque chose est sur le passage du conduit."
	return ""


## Ce point (monde) est-il pris par la cheminée, à `marge` près ?
static func occupe(s: Dictionary, p: Vector2, etage: int, marge: float) -> bool:
	var a := de(s)
	if a.is_empty() or etage < 0 or etage >= int(a.niveaux):
		return false
	var k := float(Batiments.R().case)
	var q := Batiments.vers_plan(s, p.x, p.y) - Vector2(float(s.w), float(s.d)) * k * 0.5 - (a.o as Vector2)
	var u := absf(q.dot((a.d as Vector2).orthogonal()))
	var v := q.dot(a.d)
	return u < (LARGE if etage == 0 else LARGE_C) + marge and v > -0.15 and v < (PROFOND if etage == 0 else PROFOND_C) + marge


## La cheminée contre ce mur : ses étages, et par où sort le conduit.
static func _monter(s: Dictionary, L: Dictionary, i: int, j: int, c: int) -> Dictionary:
	var m := _cloison(L, i, j, 0, c)
	if m.is_empty():
		return {}
	var q := _pied(s, i, j, c, maxf(0.06, Accroche._epaisseur(m.t) * 0.5 - 0.02))
	var et := float(Batiments.R().etage)
	var niveaux := 1
	while L.sols.has([i, j, niveaux]):
		niveaux += 1
	var pied: Vector2 = q[0] + q[1] * PROFOND_C * 0.5
	var res := {"o": q[0], "d": q[1], "i": i, "j": j, "c": c, "niveaux": niveaux, "ye": niveaux * et, "yf": niveaux * et + 0.5, "sortie": pied, "toit": {}}
	var meme: Array = L.toits.filter(func(t): return int(t.n) == niveaux - 1)
	var moins := COURSE_MAX
	for t in meme:
		var h: Array = t.h
		var haut: float = h.max()
		if int(t.i) == i and int(t.j) == j and res.toit.is_empty():
			res.yf = res.ye + haut                       # faute de faîte à portée, il sort tout droit
		if t.has("q") or t.has("r"):
			continue
		var T := _repere(s, t)
		var au_milieu: bool = float(h[1]) > float(h[0]) + 0.01 and float(h[1]) > float(h[2]) + 0.01
		if not au_milieu:
			# son bord du haut est-il un faîte, ou le pan continue-t-il à monter dans la case suivante ?
			var v := T.basis * Vector3(0, 0, -1)
			var suite: Array = meme.filter(func(x): return int(x.i) == int(t.i) + roundi(v.x) and int(x.j) == int(t.j) + roundi(v.z) and (x.h as Array).max() > haut + 0.01)
			if not suite.is_empty() or haut <= (h as Array).min() + 0.01:
				continue
		var ici: Vector3 = T.affine_inverse() * Vector3(pied.x, 0, pied.y)
		for z in ([0.42, -0.42] if au_milieu else [-0.58]):
			var p: Vector3 = T * Vector3(clampf(ici.x, -0.5, 0.5), 0, z)
			var l := Vector2(p.x, p.z).distance_to(pied)
			if l < moins:
				moins = l
				res.sortie = Vector2(p.x, p.z)
				res.yf = res.ye + haut
				res.toit = t
	return res


# ================================================================ en ville : la place se déduit du plan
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


## Vers où regarde le foyer, dans le monde (rotation autour de la verticale).
static func angle(s: Dictionary) -> float:
	var a := de(s)
	return 0.0 if a.is_empty() else Batiments.theta(s) + atan2(a.d.x, a.d.y)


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


## Le feu de la maison de ville où l'on est, si l'on en est assez près (serveur : se chauffer, cuire).
static func proche(bat: Batiments, pos: Vector3, rayon: float) -> bool:
	var s := bat.dedans(pos.x, pos.z)
	if s.is_empty() or s.get("atre") is Array or absf(pos.y - float(s.get("base_y", pos.y))) > 1.5:          # celle d'un joueur : Lumieres sait si elle brûle
		return false
	var d := devant(s)
	return d.is_finite() and d.distance_to(Vector2(pos.x, pos.z)) <= rayon
