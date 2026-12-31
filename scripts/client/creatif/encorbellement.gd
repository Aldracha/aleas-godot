class_name Encorbellement
extends RefCounted
## Un étage qui avance sur la rue. Le dessous est celui du kit : un enduit (ou des pierres) qui s'arrondit d'un mur à l'autre,
## avec ses aisseliers courbes. Il est refait ici d'après le profil des pièces « Overhang_… », pour suivre n'importe quel angle et
## n'importe quelle avancée. Devant une porte ou une fenêtre : le plancher à nu, porté par des consoles.

const NAISSANCE := 1.91             # hauteur où le mur commence à s'arrondir
const RANGS := 9


## [avancée, hauteur] de RANGS + 1 points : un quart de rond d'un mètre au plus, puis à plat.
static func profil(d: float) -> Array:
	var r := minf(d, 1.0)
	var l := []
	for j in RANGS:
		var w := PI * 0.5 * j / (RANGS - 1)
		l.append([r * (1.0 - cos(w)), NAISSANCE + sin(w)])
	l.append([d, NAISSANCE + 1.0])
	return l


## Le dessous de l'étage n. c0 : le contour de l'étage d'en dessous ; c1 : le sien ; y : son plancher.
static func dessiner(a: Kits.Assemblage, e: Dictionary, n: int, c0: PackedVector2Array, c1: PackedVector2Array, y: float, mat: String, T: Dictionary, bois: Color) -> void:
	var nb := FormesMurs.nb_cotes(e)
	var clos := FormesMurs.ferme(e)
	var sg := FormesMurs.sens(e)
	var tot := c0.size()
	var haut := FormesMaison.avances(e, n)
	var bas := FormesMaison.avances(e, n - 1)
	var d := []
	for s in nb:
		d.append(maxf(0.0, haut[s] - bas[s]))
	var pied := y - FormesMaison.E
	var co := FormesMaison.couche_de(mat)
	var teinte: Color = T.get(co, Color.WHITE)
	# quels panneaux du dessous s'arrondissent : les pleins (sauf si on a choisi les consoles)
	var ronds := []
	var decoupes := []
	for s in nb:
		var l := FormesMaison.decouper(c0[s].distance_to(c0[(s + 1) % tot]))
		decoupes.append(l)
		ronds.append(range(l.size()).map(func(k): return arrondi(e, s, k, n)))
	var prof := d.map(func(x): return profil(x))
	for s in nb:
		var av := (s - 1 + nb) % nb if clos or s > 0 else -1
		var ap := (s + 1) % nb if clos or s < nb - 1 else -1
		var p0 := c0[s]
		var p1 := c0[(s + 1) % tot]
		var L := p0.distance_to(p1)
		if L < 0.05:
			continue
		var t := (p1 - p0) / L
		var nrm := FormesMurs._normale(p0, p1, sg)
		var N := Vector3(nrm.x, 0, nrm.y)
		var ang := atan2(nrm.x, nrm.y)
		var q0 := c1[s]
		var q1 := c1[(s + 1) % tot]
		# la poutre au bas du mur qui avance, ou de ce qui dépasse d'un mur resté en place
		if d[s] > 0.05:
			_sabliere(a, q0, q1, nrm, y, bois)
		else:
			for x in [[p0, q0, -t], [p1, q1, t]]:
				if (x[1] - x[0]).dot(x[2]) > 0.05:
					_sabliere(a, x[0], x[1], nrm, y, bois)
			continue
		var l: Array = decoupes[s]
		var R: Array = ronds[s]
		# l'arrondi, d'un seul tenant sur les panneaux pleins qui se suivent
		var k := 0
		while k < l.size():
			if not R[k]:
				k += 1
				continue
			var fin := k
			while fin + 1 < l.size() and R[fin + 1]:
				fin += 1
			var u0 := float(l[k].u)
			var u1 := float(l[fin].u) + float(l[fin].l)
			var A := []
			var B := []
			var joue0 := true
			var joue1 := true
			for j in RANGS + 1:
				var f: float = prof[s][j][0]
				var h: float = pied + prof[s][j][1]
				var pa := p0 + t * u0 + nrm * f
				var pb := p0 + t * u1 + nrm * f
				if k == 0 and av >= 0:
					var suit: bool = d[av] > 0.05 and ronds[av][-1]
					pa = FormesMaison.coin_decale(c0, s, prof[av][j][0] if suit else 0.0, f, sg, true, true)
					joue0 = not suit
				if fin == l.size() - 1 and ap >= 0:
					var suit: bool = d[ap] > 0.05 and ronds[ap][0]
					pb = FormesMaison.coin_decale(c0, (s + 1) % tot, f, prof[ap][j][0] if suit else 0.0, sg, true, true)
					joue1 = not suit
				A.append(Vector3(pa.x, h, pa.y))
				B.append(Vector3(pb.x, h, pb.y))
			_nappe(a, A, B, N, Vector3(t.x, 0, t.y), prof[s], co, teinte)
			for x in [[A, joue0, -t], [B, joue1, t]]:
				if x[1]:
					_joue(a, x[0], Vector3(x[2].x, 0, x[2].y), N, co, teinte)
			for i in range(k, fin + 1):
				if float(l[i].l) > 0.85:
					var c := p0 + t * (float(l[i].u) + float(l[i].l) * 0.5)
					PanneauxKit.aisselier(a, Transform3D(Basis(Vector3.UP, ang), Vector3(c.x, pied, c.y)), minf(d[s], 1.0), bois)
			k = fin + 1
		# le reste : consoles entre les panneaux, solives sous le plancher
		for i in l.size():
			if R[i]:
				continue
			var nbs := maxi(1, roundi(float(l[i].l) / 0.6))
			for x in nbs:
				var c: Vector2 = p0 + t * (float(l[i].u) + float(l[i].l) * (x + 0.5) / nbs) + nrm * d[s] * 0.5
				a.poutre(Vector3(0.12, 0.14, d[s]), Transform3D(Basis(Vector3.UP, ang), Vector3(c.x, y - 0.21, c.y)), true, bois)
			for bout in [0, 1]:
				if bout == 0 and i > 0 or bout == 1 and i < l.size() - 1 and R[i + 1]:
					continue                                 # entre deux panneaux, une seule ; contre un arrondi, sa joue suffit
				var u: float = float(l[i].u) + float(l[i].l) * bout + (0.13 if i == 0 and bout == 0 else (-0.13 if i == l.size() - 1 and bout == 1 else 0.0))
				var c: Vector2 = p0 + t * u
				PanneauxKit.console(a, Transform3D(Basis(Vector3.UP, ang), Vector3(c.x, y - 0.12, c.y)), d[s], bois)
	# aux angles où deux murs avancent : une pièce de biais
	for k in tot:
		var s0 := (k - 1 + tot) % tot
		if (not clos and (k == 0 or k == tot - 1)) or k >= nb or s0 >= nb or d[k] < 0.05 or d[s0] < 0.05:
			continue
		var v := c1[k] - c0[k]
		if v.length() < 0.3 or v.dot(FormesMurs._normale(c0[s0], c0[k], sg)) < 0.0 or _collineaires(c0, k):
			continue
		var B := Basis(Vector3.UP, atan2(v.x, v.y))
		if ronds[k][0] and ronds[s0][-1] and d[k] <= 1.05 and d[s0] <= 1.05:
			PanneauxKit.aisselier(a, Transform3D(B, Vector3(c0[k].x, pied, c0[k].y)), v.length(), bois)
		else:
			PanneauxKit.console(a, Transform3D(B, Vector3(c0[k].x, y - 0.12, c0[k].y)), v.length(), bois)


static func _collineaires(p: PackedVector2Array, k: int) -> bool:
	var n := p.size()
	return absf((p[k] - p[(k - 1 + n) % n]).normalized().cross((p[(k + 1) % n] - p[k]).normalized())) < 0.12


## Le panneau k du côté s, à l'étage n - 1, s'arrondit-il pour porter l'étage n ?
static func arrondi(e: Dictionary, s: int, k: int, n: int) -> bool:
	if n >= FormesMaison.niveaux(e) or not e.has("avance") or float(e.avance.get("%d:%d" % [s, n], 0.0)) < 0.05 or str(e.get("dessous", "")) == "consoles":
		return false
	if n < 1:                                          # un étage à part : on ne voit pas les murs d'en dessous
		return str(e.get("dessous", "")) == "arrondi"
	return _plein(e, s, k, n - 1)


## Un panneau du dessous sans ouverture, et qui est bien là.
static func _plein(e: Dictionary, s: int, k: int, n: int) -> bool:
	return FormesMaison.sans_mur(e, s, k, n) == "" and FormesMaison.ouverture(FormesMaison.type_panneau(e, s, k, n)) == ""


static func _sabliere(a: Kits.Assemblage, q0: Vector2, q1: Vector2, nrm: Vector2, y: float, bois: Color) -> void:
	var c := (q0 + q1) * 0.5 - nrm * 0.11
	a.poutre(Vector3(q0.distance_to(q1) + 0.18, 0.25, 0.42), Transform3D(Basis(Vector3.UP, atan2(nrm.x, nrm.y)), Vector3(c.x, y - 0.005, c.y)), false, bois)


## La surface arrondie entre deux bords (des points de bas en haut), lisse.
static func _nappe(a: Kits.Assemblage, A: Array, B: Array, N: Vector3, t: Vector3, prof: Array, co: int, teinte: Color) -> void:
	var nor := func(j: int) -> Vector3:
		if j >= RANGS - 1:
			return Vector3.DOWN
		var w := PI * 0.5 * j / (RANGS - 1)
		return (N * cos(w) + Vector3.DOWN * sin(w)).normalized()
	var v := 0.0
	for j in A.size() - 1:
		if (A[j] as Vector3).distance_to(A[j + 1]) < 0.002 and (B[j] as Vector3).distance_to(B[j + 1]) < 0.002:
			continue
		var pas := Vector2(prof[j + 1][0] - prof[j][0], prof[j + 1][1] - prof[j][1]).length()
		var p := [A[j + 1], B[j + 1], B[j], A[j]]
		var ns := [nor.call(j + 1), nor.call(j + 1), nor.call(j), nor.call(j)]
		var vs := [v + pas, v + pas, v, v]
		if ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).dot(ns[0] + ns[2]) < 0.0:
			p = [p[1], p[0], p[3], p[2]]
		var uv := []
		for i in 4:
			uv.append(Vector2((p[i] as Vector3).dot(t), -(pas + vs[i])) * 0.5)
		a.quad(p, uv, co, teinte)
		for i in 4:
			a.n[a.n.size() - 4 + i] = ns[i]
		v += pas


## Le côté de l'arrondi, fermé à plat. l : ses points, de bas en haut.
static func _joue(a: Kits.Assemblage, l: Array, vers: Vector3, N: Vector3, co: int, teinte: Color) -> void:
	var K := Vector3(l[0].x, l[-1].y + 0.09, l[0].z)
	var pts := l + [Vector3(l[-1].x, K.y, l[-1].z)]
	for j in pts.size() - 1:
		if (pts[j] as Vector3).distance_to(pts[j + 1]) > 0.002:
			FormesMurs._face(a, [K, pts[j], pts[j + 1], pts[j + 1]], vers, N, Vector3.DOWN, co, teinte)
