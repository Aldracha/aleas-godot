class_name PiecesModelees
extends RefCounted
## ESSAI (1er janvier, branche essai-pieces) : une pièce modelée dans Blender, sur le corps d'homme de référence, portée par n'importe
## quel corps. Le générateur taille une pièce simple au même endroit (le « support ») sur le corps de référence et sur celui qui porte :
## chaque point de la pièce modelée garde sa place sur le support (tour, longueur) et son écart ; il prend les os du support.
##  - « manches » : le support est une manche droite, donc la pièce part de la même emmanchure que les autres ;
##  - « col » : le support est le bord de l'encolure.

static var _refs := {}
static var mesures := []                                   # [nom, points, ms]


static func lire(ch: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(ch, etat) != OK:
		return {}
	var s := doc.generate_scene(etat)
	var r := {"parts": []}
	for mi in s.find_children("*", "MeshInstance3D", true, false) + ([s] if s is MeshInstance3D else []):
		var m: Mesh = mi.mesh
		for k in m.get_surface_count():
			var a := m.surface_get_arrays(k)
			var mat := m.surface_get_material(k)
			r.parts.append({"p": a[Mesh.ARRAY_VERTEX], "uv": a[Mesh.ARRAY_TEX_UV], "tri": a[Mesh.ARRAY_INDEX], "t": 1 if mat and mat.resource_name.ends_with("2") else 0})
	s.free()
	return r


static func _reference() -> Dictionary:
	if not _refs.has("_corps"):
		CorpsUniversel._lire()
		var v: PackedVector3Array = CorpsUniversel.piece("corps", "m").m
		_refs._corps = {"v": v, "j": CorpsUniversel._D.joints.m}
	return _refs._corps


static func _support_manche(s: String, v: PackedVector3Array, joints: Array, cote: float, long := 1.0) -> ToileCorps.Piece:
	var pat := {"genre": "haut", "f": {"encolure": "ronde", "manche": "droite", "m_ampl": 0.0, "m_long": long, "long": 0.0, "cintre": 0.6}, "tissus": [{"m": "lin", "c": {}}]}
	var T := Tailleur.tailler(pat, s, v, joints, {})
	for pc in T.pieces:
		if pc.zone == "manches" and float(pc.cote) == cote:
			return pc.p
	return null


const NC := 31

static func _en(q: ToileCorps.Piece, u: float, k: float) -> Array:      # point et deux directions du support
	var nl := q.p.size() / NC
	var u0 := clampi(int(u), 0, NC - 2)
	var k0 := clampi(int(k), 0, nl - 2)
	var a := q.p[k0 * NC + u0]
	var b := q.p[k0 * NC + u0 + 1]
	var c := q.p[(k0 + 1) * NC + u0]
	var d := q.p[(k0 + 1) * NC + u0 + 1]
	var fu := u - u0
	var fk := k - k0
	var n0 := q.n[k0 * NC + u0].lerp(q.n[k0 * NC + u0 + 1], fu).lerp(q.n[(k0 + 1) * NC + u0].lerp(q.n[(k0 + 1) * NC + u0 + 1], fu), fk).normalized()
	return [a.lerp(b, fu).lerp(c.lerp(d, fu), fk), n0, ((c - a).lerp(d - b, fu)), k0 * NC + u0, fu, fk]


## La place de chaque point sur le support de référence : fait une fois pour toutes, à l'ajout de la pièce.
static func _attacher(nom: String, ch: String) -> Dictionary:
	if _refs.has(nom):
		return _refs[nom]
	var R := _reference()
	var t0 := Time.get_ticks_msec()
	var G := lire(ch)
	var S := _support_manche("m", R.v, R.j, 1.0)
	var nl := S.p.size() / NC
	for part in G.parts:
		var att := []
		for p in (part.p as PackedVector3Array):
			var mieux := INF
			var bu := 0
			var bk := 1
			for i in range(NC, S.p.size()):
				var d := S.p[i].distance_squared_to(p)
				if d < mieux:
					mieux = d
					bu = i % NC
					bk = i / NC
			var u := float(bu)
			var k := float(bk)
			for tour in 6:                                 # glisse jusqu'au pied de la perpendiculaire
				var e := _en(S, u, k)
				var dv: Vector3 = p - e[0]
				var l: Vector3 = e[2]
				var w := _en(S, minf(u + 0.5, NC - 1.0), k)[0] - _en(S, maxf(u - 0.5, 0.0), k)[0] as Vector3
				u += clampf(dv.dot(w) / maxf(w.length_squared(), 1e-9), -0.6, 0.6)
				k += clampf(dv.dot(l) / maxf(l.length_squared(), 1e-9), -0.6, 0.6)
				if u < 0.0: u += NC - 1
				if u > NC - 1: u -= NC - 1
				k = clampf(k, 1.0, nl - 1.0)
			var e := _en(S, u, k)
			var l: Vector3 = (e[2] as Vector3).normalized()
			var t := l.cross(e[1]).normalized()
			var dv: Vector3 = p - e[0]
			att.append([u, (k - 1.0) / (nl - 2.0), dv.dot(e[1]), dv.dot(l), dv.dot(t)])
		part.att = att
		part.fus = _meme_place(part.p)
	_refs[nom] = G
	print("attache ", nom, " : ", Time.get_ticks_msec() - t0, " ms")
	return G


static func _meme_place(p: PackedVector3Array) -> PackedInt32Array:
	var vu := {}
	var r := PackedInt32Array()
	for q in p:
		var c := Vector3i((q * 20000.0).round())
		if not vu.has(c):
			vu[c] = vu.size()
		r.append(vu[c])
	return r


static func _normales(q: ToileCorps.Piece, fus: PackedInt32Array) -> void:
	var s := PackedVector3Array()
	s.resize(q.p.size())
	for t in range(0, q.tri.size(), 3):
		var g := (q.p[q.tri[t + 2]] - q.p[q.tri[t]]).cross(q.p[q.tri[t + 1]] - q.p[q.tri[t]])
		for z in 3:
			s[fus[q.tri[t + z]]] += g
	for i in q.p.size():
		q.n[i] = s[fus[i]].normalized()


static func manche(ch: String, s: String, v: PackedVector3Array, joints: Array, cote: float, brut := false, long := 1.0, gros := 1.0) -> Array:
	var G := _attacher("manche:" + ch, ch)
	var S := _support_manche(s, v, joints, cote, long)
	var Sr := _support_manche("m", _reference().v, _reference().j, 1.0) if not _refs.has("sr") else _refs.sr as ToileCorps.Piece
	_refs.sr = Sr
	var t0 := Time.get_ticks_usec()
	var nl := S.p.size() / NC
	var ech := []                                          # grosseur du bras ici, comparée à la référence, rang par rang
	for k in 21:
		var tour := [0.0, 0.0]
		for z in 2:
			var q: ToileCorps.Piece = [S, Sr][z]
			var rang := 1.0 + k / 20.0 * (q.p.size() / NC - 2.0)
			for u in NC - 1:
				tour[z] += (_en(q, u, rang)[0] as Vector3).distance_to(_en(q, u + 1, rang)[0])
		ech.append(clampf(tour[0] / tour[1], 0.8, 1.3))
	var r := []
	for part in G.parts:
		var q := ToileCorps.Piece.new()
		q.uv = part.uv
		var i := 0
		for a in part.att:
			var e := _en(S, a[0], 1.0 + a[1] * (nl - 2.0))
			var l: Vector3 = (e[2] as Vector3).normalized()
			var t := l.cross(e[1]).normalized() * cote
			var f: float = ech[clampi(roundi(a[1] * 20.0), 0, 20)]
			var c_ := smoothstep(0.0, 0.05, a[1])              # le raccord : au bord, la pièce rejoint exactement l'emmanchure
			var p: Vector3 = e[0] + ((e[1] as Vector3) * (a[2] * f * (gros if a[2] > 0.008 else 1.0)) + l * a[3] + t * a[4] * f) * c_
			if brut:
				p = part.p[i] * Vector3(cote, 1, 1)
			q.p.append(p)
			q.n.append(e[1])
			q.g.append(a[1])
			q.par.append(Vector2(-PI + TAU * a[0] / (NC - 1), a[1]))
			var d := {}
			for c in [[0, (1.0 - e[4]) * (1.0 - e[5])], [1, e[4] * (1.0 - e[5])], [NC, (1.0 - e[4]) * e[5]], [NC + 1, e[4] * e[5]]]:
				var b: int = (int(e[3]) + int(c[0])) * 4
				for z in 4:
					d[S.os[b + z]] = float(d.get(S.os[b + z], 0.0)) + S.w[b + z] * float(c[1])
			q._poids(d)
			i += 1
		q.tri = (part.tri as PackedInt32Array).duplicate()
		if cote < 0.0:
			for z in range(0, q.tri.size(), 3):
				var x := q.tri[z]
				q.tri[z] = q.tri[z + 1]
				q.tri[z + 1] = x
		_normales(q, part.fus)
		r.append([q, part.t])
	mesures.append(["manche", G.parts.reduce(func(n, x): return n + x.p.size(), 0), (Time.get_ticks_usec() - t0) / 1000.0])
	return r


# ================================================================ le col : le bord de l'encolure sert de support
static func _bord(q: ToileCorps.Piece) -> Dictionary:
	var l := []
	var c := Vector3.ZERO
	for e in q.bords.get("encolure", []):
		c += q.p[e[0]]
	c /= maxi(1, q.bords.encolure.size())
	for e in q.bords.encolure:
		var v: Vector3 = q.p[e[0]] - c
		l.append([atan2(v.x, v.z), Vector2(v.x, v.z).length(), v.y, e[0]])
	l.sort_custom(func(a, b): return a[0] < b[0])
	l.push_front([l.back()[0] - TAU, l.back()[1], l.back()[2], l.back()[3]])
	l.append([l[1][0] + TAU, l[1][1], l[1][2], l[1][3]])
	return {"c": c, "l": l}


static func _a(l: Array, th: float) -> Array:
	var lo := 0
	var hi := l.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) / 2
		if l[m][0] <= th: lo = m
		else: hi = m
	var f := clampf((th - l[lo][0]) / maxf(l[hi][0] - l[lo][0], 1e-5), 0.0, 1.0)
	return [lerpf(l[lo][1], l[hi][1], f), lerpf(l[lo][2], l[hi][2], f), l[lo][3] if f < 0.5 else l[hi][3]]


static func col(ch: String, corps: ToileCorps.Piece, brut := false) -> Array:
	if not _refs.has("col"):
		var R := _reference()
		var T := Tailleur.tailler({"genre": "haut", "f": {"encolure": "montante", "prof": 0.3, "long": 0.0, "cintre": 0.6, "m_long": 0.0}, "tissus": [{"m": "lin", "c": {}}]}, "m", R.v, R.j, {})
		_refs.col = _bord(T.pieces[0].p)
	if not _refs.has("col:" + ch):
		_refs["col:" + ch] = lire(ch)
	var t0 := Time.get_ticks_usec()
	var A: Dictionary = _refs.col
	var Z := _bord(corps)
	var G: Dictionary = _refs["col:" + ch]
	var r := []
	for part in G.parts:
		var q := ToileCorps.Piece.new()
		q.uv = part.uv
		for p in (part.p as PackedVector3Array):
			var v: Vector3 = p - A.c
			var th := atan2(v.x, v.z)
			var a := _a(A.l, th)
			var z := _a(Z.l, th)
			var rr: float = z[0] + Vector2(v.x, v.z).length() - a[0]
			q.p.append(p if brut else Z.c + Vector3(sin(th) * rr, z[1] + v.y - a[1], cos(th) * rr))
			q.n.append(Vector3.UP)
			q.g.append(0.0)
			q.par.append(Vector2(th, 0.0))
			for k in 4:
				q.os.append(corps.os[int(z[2]) * 4 + k])
				q.w.append(corps.w[int(z[2]) * 4 + k])
		q.tri = part.tri
		if not part.has("fus"):
			part.fus = _meme_place(part.p)
		_normales(q, part.fus)
		r.append([q, part.t])
	mesures.append(["col", G.parts.reduce(func(n, x): return n + x.p.size(), 0), (Time.get_ticks_usec() - t0) / 1000.0])
	return r


## Met les pièces modelées à la place de celles du générateur.
static func remplacer(pat: Dictionary, s: String, v: PackedVector3Array, joints: Array, res: Dictionary) -> void:
	var D: Dictionary = pat._pieces
	var brut: bool = D.get("brut", false)
	if D.has("manches"):
		res.pieces = res.pieces.filter(func(x): return x.zone != "manches")
		for cote in [1.0, -1.0]:
			for q in manche(D.manches, s, v, joints, cote, brut, D.get("long", 1.0), D.get("gros", 1.0)):
				res.pieces.append({"p": q[0], "zone": "manches" if q[1] == 0 else "doublure", "cote": int(cote), "par": q[0].par})
	if D.has("col"):
		for q in col(D.col, res.pieces[0].p, brut):
			res.pieces.append({"p": q[0], "zone": "doublure", "par": q[0].par})
