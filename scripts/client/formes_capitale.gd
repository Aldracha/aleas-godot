class_name FormesCapitale
extends RefCounted
## Modèles de la capitale fortifiée (nuit de Noël), faits par code depuis donnees/capitale.json (scripts/commun/capitale.gd) :
## remparts appareillés, chemin de ronde crénelé, tours, porte (herse, bannières), escaliers de pierre, place pavée.
## La géométrie qui compte pour le jeu (murs qui arrêtent, chemin de ronde où l'on marche) est dans Capitale ; ici, l'habit.

const PIERRE := Color("9d968a")
const JOINT := Color("615c55")
const DALLE := Color("8a847a")
const TOIT := Color("4a3b36")
const BOIS := Color("5a3d26")
const ROUGE := Color("962326")


static var _kit: Kits.Assemblage          # avec les kits : les grands pans de mur y vont, le reste est habillé ensuite


## Tous les modèles de la capitale, en un seul mesh. Avec les kits (Kits.materiau()) : vraies pierres sur les remparts ;
## sans eux, couleurs de sommets (Formes.materiau()).
static func mesh(monde: Monde) -> ArrayMesh:
	_kit = Kits.Assemblage.new() if Kits.disponible() else null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var C: Dictionary = Donnees.capitale
	var ep: float = float(C.epaisseur)
	var sommet: float = float(C.sommet)
	var p := Capitale.sommets()
	var int_ := Capitale.decale(-ep * 0.5)
	var ext := Capitale.decale(ep * 0.5)
	var n := p.size()
	var demi_porte: float = float(C.largeur_porte) * 0.5
	var cotes_porte := Capitale.portes().map(func(q): return q.cote)
	for k in n:
		var a := p[k]
		var b := p[(k + 1) % n]
		var L := a.distance_to(b)
		var t := (b - a) / L
		var bas := minf(monde.hauteur(a.x, a.y), monde.hauteur(b.x, b.y)) - 1.2
		for q in 5:
			var pq := a.lerp(b, q / 4.0)
			bas = minf(bas, monde.hauteur(pq.x, pq.y) - 1.2)
		var pieces := [[0.0, L]]
		var est_porte: bool = k in cotes_porte
		if est_porte:
			pieces = [[0.0, L * 0.5 - demi_porte], [L * 0.5 + demi_porte, L]]
		for pc in pieces:
			_mur(st, a, t, pc[0], pc[1], bas, sommet, ep, Capitale.centre())
		if est_porte:
			_porte(st, a, t, L, bas, sommet, ep, demi_porte, monde, Capitale.centre())
		_parapet(st, ext[k], ext[(k + 1) % n], sommet, Capitale.centre())
	for tr in Capitale.tours():
		_tour(st, tr, monde, sommet)
	var rps := Capitale.rampes()
	for i in rps.size():
		var pl := Capitale.palier(i)
		_rampe(st, rps[i], monde, -1.0 if pl.is_empty() else signf((Capitale.centre() - Vector2(rps[i].centre)).dot(Vector2(-rps[i].axe.y, rps[i].axe.x))))
		if not pl.is_empty():
			_palier(st, pl, monde, sommet)
	if not C.has("voies"):
		_place(st, monde)                   # (sur la carte « val », les pavés sont dans la texture du sol)
	for m in C.get("monuments", []):
		if m.type == "clocher":
			_clocher(st, m, monde)
		else:
			_puits(st, m, monde)
	for q in C.get("ponts", []):
		_pont(st, q, monde)
	for q in C.get("clotures", []):
		_cloture(st, Vector2(float(q.a[0]), float(q.a[1])), Vector2(float(q.b[0]), float(q.b[1])), monde)
	st.generate_normals()
	if _kit != null:
		_kit.forme(Kits.habiller(st.commit_to_arrays()))
		var res := _kit.maillage()
		_kit = null
		return res
	return st.commit()


static func _boite_orientee(st: SurfaceTool, centre: Vector3, taille: Vector3, t: Vector2, c: Color) -> void:
	var ang := atan2(-t.y, t.x)
	Formes._prim(st, Formes._boite(taille), Transform3D(Basis(Vector3.UP, ang), centre), c, 0.0)


## Quad vertical (p0, p1 au sol, de y0 à y1), tourné vers `nrm`.
static func _quad_v(st: SurfaceTool, p0: Vector2, p1: Vector2, y0: float, y1: float, nrm: Vector2, c: Color) -> void:
	var a := Vector3(p0.x, y0, p0.y)
	var b := Vector3(p1.x, y0, p1.y)
	var cc := Vector3(p1.x, y1, p1.y)
	var d := Vector3(p0.x, y1, p0.y)
	var face := [a, b, cc, d]
	if (Vector3(p1.x - p0.x, 0, p1.y - p0.y).cross(Vector3.UP)).dot(Vector3(nrm.x, 0, nrm.y)) > 0.0:
		face = [b, a, d, cc]
	st.set_color(c)
	for i in [0, 2, 1, 0, 3, 2]:
		st.add_vertex(face[i])


## Un tronçon de mur, de u0 à u1 le long du côté (a, t) : noyau de mortier, pierres appareillées sur les deux faces.
static func _mur(st: SurfaceTool, a: Vector2, t: Vector2, u0: float, u1: float, bas: float, haut: float, ep: float, centre: Vector2) -> void:
	if u1 - u0 < 0.05:
		return
	var nrm := Vector2(-t.y, t.x)
	if nrm.dot(a + t * (u0 + u1) * 0.5 - centre) < 0.0:
		nrm = -nrm
	var mil := a + t * (u0 + u1) * 0.5
	if _kit != null:
		# les rampes et les tours s'y appuient : même volume, mais des pierres dessinées par la matière
		var tr := Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(mil.x, (bas + haut) * 0.5, mil.y))
		_kit.boite(Vector3(u1 - u0, haut - bas, ep), tr, Kits.APPAREIL if ep > 1.0 else Kits.MOELLONS, Color(1.12, 1.08, 1.02))
		return
	_boite_orientee(st, Vector3(mil.x, (bas + haut) * 0.5, mil.y), Vector3(u1 - u0, haut - bas, ep), t, JOINT)
	# dessus : dallage du chemin de ronde
	_boite_orientee(st, Vector3(mil.x, haut + 0.02, mil.y), Vector3(u1 - u0, 0.04, ep - 0.02), t, DALLE)
	for sg in [-1.0, 1.0]:
		var off: Vector2 = nrm * (ep * 0.5 + 0.015) * sg
		var hp := 0.55
		var rang := 0
		var y := bas
		while y < haut - 0.05:
			var y1 := minf(y + hp, haut)
			var dec := 0.0 if rang % 2 == 0 else 0.6
			var u := u0 - dec
			var blocs := 0
			while u < u1:
				var ua := maxf(u, u0)
				var ub := minf(u + 1.2, u1)
				if ub - ua > 0.12:
					var v := hash(Vector3i(roundi(a.x + u * 3.0), rang, roundi(sg)) ) % 100 / 100.0
					var c := PIERRE.darkened(v * 0.16) if blocs % 3 != 0 else PIERRE.lightened(v * 0.08)
					_quad_v(st, a + t * (ua + 0.035) + off, a + t * (ub - 0.035) + off, y + 0.035, y1 - 0.035, nrm * sg, c)
				u += 1.2
				blocs += 1
			y = y1
			rang += 1


## Parapet crénelé sur le bord extérieur du chemin de ronde.
static func _parapet(st: SurfaceTool, a: Vector2, b: Vector2, sommet: float, centre: Vector2) -> void:
	var L := a.distance_to(b)
	var t := (b - a) / L
	var nrm := Vector2(-t.y, t.x)
	if nrm.dot((a + b) * 0.5 - centre) < 0.0:
		nrm = -nrm
	var e: float = float(Donnees.capitale.parapet)
	# le parapet s'arrête aux tours (qui ont leur propre couronne, ouverte vers le mur)
	var coupes := []
	for tr in Capitale.tours():
		var c: Vector2 = tr.c
		var uc := (c - a).dot(t)
		var dp := absf((c - a).dot(nrm))
		var r := float(tr.r) + 0.05
		if dp < r:
			var demi := sqrt(r * r - dp * dp)
			coupes.append([uc - demi, uc + demi])
	coupes.sort_custom(func(x, y): return x[0] < y[0])
	var morceaux := []
	var u0 := 0.0
	for cp in coupes:
		if cp[0] > u0:
			morceaux.append([u0, minf(cp[0], L)])
		u0 = maxf(u0, cp[1])
	if u0 < L:
		morceaux.append([u0, L])
	for m in morceaux:
		var lg: float = m[1] - m[0]
		if lg < 0.3:
			continue
		var mil: Vector2 = a + t * (m[0] + m[1]) * 0.5 - nrm * e * 0.5
		_boite_orientee(st, Vector3(mil.x, sommet + 0.5, mil.y), Vector3(lg, 1.0, e), t, PIERRE.darkened(0.05))
		var u: float = m[0] + 0.6
		while u < m[1] - 0.6:
			var q: Vector2 = a + t * u - nrm * e * 0.5
			_boite_orientee(st, Vector3(q.x, sommet + 1.35, q.y), Vector3(0.8, 0.7, e), t, PIERRE.darkened(0.02))
			u += 1.6


static func _tour(st: SurfaceTool, tr: Dictionary, monde: Monde, sommet: float) -> void:
	var c: Vector2 = tr.c
	var r: float = float(tr.r)
	var bas := monde.hauteur(c.x, c.y) - 1.5
	for k in 8:
		bas = minf(bas, monde.hauteur(c.x + cos(k * 0.785) * r, c.y + sin(k * 0.785) * r) - 1.5)
	var cotes: int = int(Donnees.capitale.tour_cotes)
	var corps := Formes._cyl(r, r * 1.06, sommet - bas, cotes)
	Formes._prim(st, corps, Transform3D(Basis(Vector3.UP, PI / cotes), Vector3(c.x, (sommet + bas) * 0.5, c.y)), PIERRE.darkened(0.04), 0.0)
	# assises : anneaux de pierre plus sombres
	var y := bas + 1.6
	while y < sommet - 0.3 and _kit == null:          # (avec les kits, les assises sont dans la matière)
		Formes._prim(st, Formes._cyl(r * 1.02 + 0.02, r * 1.02 + 0.02, 0.06, cotes), Transform3D(Basis(Vector3.UP, PI / cotes), Vector3(c.x, y, c.y)), JOINT, 0.0)
		y += 1.1
	Formes._prim(st, Formes._cyl(r - 0.05, r - 0.05, 0.05, cotes), Transform3D(Basis(Vector3.UP, PI / cotes), Vector3(c.x, sommet + 0.02, c.y)), DALLE, 0.0)
	# couronne crénelée : un merlon sur deux côtés ; ouverte là où arrive le chemin de ronde
	for k in cotes:
		var a0 := TAU * k / cotes
		var a1 := TAU * (k + 1) / cotes
		var dir_cote := Vector2.from_angle((a0 + a1) * 0.5)
		var ouvert := false
		for en in tr.get("entrees", []):
			if dir_cote.dot(Vector2(en)) > cos(deg_to_rad(28.0)):
				ouvert = true
		if ouvert:
			continue
		var p0 := c + Vector2.from_angle(a0) * (r + 0.1)
		var p1 := c + Vector2.from_angle(a1) * (r + 0.1)
		var t := (p1 - p0).normalized()
		var mil := (p0 + p1) * 0.5 - (mil_dir(c, p0, p1)) * 0.25
		_boite_orientee(st, Vector3(mil.x, sommet + 0.55, mil.y), Vector3(p0.distance_to(p1), 1.1, 0.5), t, PIERRE.darkened(0.06))
		if k % 2 == 0:
			_boite_orientee(st, Vector3(mil.x, sommet + 1.45, mil.y), Vector3(p0.distance_to(p1) * 0.6, 0.7, 0.5), t, PIERRE.darkened(0.03))
	# meurtrières
	for k in 4:
		var a2 := TAU * k / 4.0 + 0.3
		var pm := c + Vector2.from_angle(a2) * (r * 1.04 + 0.03)
		_boite_orientee(st, Vector3(pm.x, sommet - 2.2, pm.y), Vector3(0.14, 0.9, 0.1), Vector2.from_angle(a2 + PI / 2.0), Color("1f1c1a"))
	if tr.toit:
		# tours de la porte : toit conique sur poteaux (on passe dessous sur le chemin de ronde)
		for k in 4:
			var pp := c + Vector2.from_angle(TAU * k / 4.0 + PI / 4.0) * (r - 0.55)
			Formes._prim(st, Formes._boite(Vector3(0.22, 2.5, 0.22)), Transform3D(Basis(), Vector3(pp.x, sommet + 1.25, pp.y)), BOIS, 0.0)
		if _kit != null:
			# la flèche de tuiles du kit, son épi de faîtage et sa sablière, face à la route
			var dc := c - Capitale.centre()
			var e := (r + 0.35) / 2.72
			_kit.piece("Roof_Tower_RoundTiles", Transform3D(Basis(Vector3.UP, atan2(dc.x, dc.y)).scaled(Vector3(e, 0.95, e)), Vector3(c.x, sommet + 2.75, c.y)), {Kits.TUILES: Color(0.86, 0.8, 0.8), Kits.BOIS: Color(0.8, 0.76, 0.72)})
			return
		Formes._prim(st, Formes._cyl(0.0, r + 0.5, 2.8, cotes), Transform3D(Basis(Vector3.UP, PI / cotes), Vector3(c.x, sommet + 2.5 + 1.4, c.y)), TOIT, 0.0)
		Formes._prim(st, Formes._cyl(0.03, 0.03, 1.4, 4), Transform3D(Basis(), Vector3(c.x, sommet + 5.6, c.y)), BOIS, 0.0)
		Formes._prim(st, Formes._boite(Vector3(0.04, 0.5, 0.8)), Transform3D(Basis(), Vector3(c.x, sommet + 5.9, c.y + 0.42)), ROUGE, 0.0)


static func mil_dir(c: Vector2, p0: Vector2, p1: Vector2) -> Vector2:
	return ((p0 + p1) * 0.5 - c).normalized()


## La porte : voûte au-dessus du passage, herse relevée, bannières sur la face extérieure.
static func _porte(st: SurfaceTool, a: Vector2, t: Vector2, L: float, bas: float, sommet: float, ep: float, demi: float, monde: Monde, centre: Vector2) -> void:
	var mil := a + t * L * 0.5
	var sol := monde.hauteur(mil.x, mil.y)
	var haut_passage := sol + 4.0
	_mur(st, a, t, L * 0.5 - demi, L * 0.5 + demi, haut_passage, sommet, ep, centre)
	var nrm := Vector2(-t.y, t.x)
	if nrm.dot(mil - centre) < 0.0:
		nrm = -nrm
	# arc : voussoirs
	for k in 9:
		var ang := PI * k / 8.0
		var q := mil + t * cos(ang) * demi
		var yq := haut_passage - 0.9 + sin(ang) * 0.9
		for sg in [-1.0, 1.0]:
			var pq: Vector2 = q + nrm * sg * (ep * 0.5 + 0.03)
			_boite_orientee(st, Vector3(pq.x, yq, pq.y), Vector3(0.45, 0.4, 0.12), t, PIERRE.lightened(0.08))
	# herse relevée (barreaux de bois sous la voûte)
	for k in 7:
		var q2 := mil + t * (-demi + 0.3 + k * (demi * 2.0 - 0.6) / 6.0)
		_boite_orientee(st, Vector3(q2.x, haut_passage - 0.5, q2.y), Vector3(0.09, 1.0, 0.09), t, BOIS.darkened(0.2))
	var q3 := mil
	_boite_orientee(st, Vector3(q3.x, haut_passage - 0.95, q3.y), Vector3(demi * 2.0, 0.1, 0.1), t, BOIS.darkened(0.2))
	# chaussée pavée sous la porte
	_boite_orientee(st, Vector3(mil.x, sol + 0.03, mil.y), Vector3(demi * 2.0, 0.06, ep + 4.0), t, DALLE.darkened(0.05))
	# bannières de la ville (rouge, tour blanche), de part et d'autre, face extérieure
	for sg in [-1.0, 1.0]:
		var pb: Vector2 = mil + t * sg * (demi + 1.0) + nrm * (ep * 0.5 + 0.05)
		_boite_orientee(st, Vector3(pb.x, sommet - 1.8, pb.y), Vector3(1.1, 2.6, 0.05), t, ROUGE)
		_boite_orientee(st, Vector3(pb.x + nrm.x * 0.03, sommet - 1.7, pb.y + nrm.y * 0.03), Vector3(0.4, 0.8, 0.05), t, Color("ece6d6"))
		_boite_orientee(st, Vector3(pb.x, sommet - 0.45, pb.y), Vector3(1.3, 0.1, 0.1), t, BOIS)


## Escalier de pierre adossé au mur, côté ville : une marche tous les 50 cm, plein dessous.
static func _rampe(st: SurfaceTool, r: Dictionary, monde: Monde, cote_vide := 1.0) -> void:
	var nb := int(float(r.long) / 0.5)
	var axe: Vector2 = r.axe
	var t := Vector2(-axe.y, axe.x)
	for k in nb:
		var u := -float(r.long) * 0.5 + (k + 0.5) * float(r.long) / nb
		var q: Vector2 = r.centre + axe * u
		var y1 := lerpf(float(r.y0), float(r.y1), float(k + 1) / nb)
		var y0 := monde.hauteur(q.x, q.y) - 0.6
		var c := PIERRE.darkened(0.08 + 0.04 * (k % 2))
		Formes._prim(st, Formes._boite(Vector3(float(r.larg), y1 - y0, float(r.long) / nb + 0.01)),
			Transform3D(Basis(Vector3.UP, atan2(axe.x, axe.y)), Vector3(q.x, (y0 + y1) * 0.5, q.y)), c, 0.0)
	# garde-corps côté vide
	for sg in ([1.0] if cote_vide < -0.5 and Capitale.palier(0).is_empty() else [cote_vide]):
		for k in range(2, nb, 3):
			var u2 := -float(r.long) * 0.5 + (k + 0.5) * float(r.long) / nb
			var q2: Vector2 = r.centre + axe * u2 + t * sg * (float(r.larg) * 0.5 - 0.1)
			var y2 := lerpf(float(r.y0), float(r.y1), float(k + 1) / nb)
			Formes._prim(st, Formes._boite(Vector3(0.18, 0.9, 0.18)), Transform3D(Basis(), Vector3(q2.x, y2 + 0.45, q2.y)), PIERRE.darkened(0.15), 0.0)


## Massif de pierre en haut d'un escalier qui longe le mur.
static func _palier(st: SurfaceTool, pl: PackedVector2Array, monde: Monde, sommet: float) -> void:
	var c := (pl[0] + pl[2]) * 0.5
	var t := (pl[1] - pl[0]).normalized()
	var bas := monde.hauteur(c.x, c.y) - 0.8
	_boite_orientee(st, Vector3(c.x, (bas + sommet) * 0.5, c.y), Vector3(pl[0].distance_to(pl[1]), sommet - bas, pl[1].distance_to(pl[2])), t, PIERRE.darkened(0.1))
	_boite_orientee(st, Vector3(c.x, sommet + 0.03, c.y), Vector3(pl[0].distance_to(pl[1]) - 0.04, 0.05, pl[1].distance_to(pl[2])), t, DALLE)
	# parapet au bout et côté ville
	var bout := (pl[1] + pl[2]) * 0.5
	_boite_orientee(st, Vector3(bout.x, sommet + 0.45, bout.y), Vector3(0.22, 0.9, pl[1].distance_to(pl[2])), t, PIERRE.darkened(0.05))
	var vide := pl[0] if pl[0].distance_to(Capitale.centre()) < pl[3].distance_to(Capitale.centre()) else pl[3]
	var vide2 := pl[1] if pl[1].distance_to(Capitale.centre()) < pl[2].distance_to(Capitale.centre()) else pl[2]
	var mv := (vide + vide2) * 0.5
	_boite_orientee(st, Vector3(mv.x, sommet + 0.45, mv.y), Vector3(vide.distance_to(vide2), 0.9, 0.22), t, PIERRE.darkened(0.05))


## Mur de clôture entre deux rangées de maisons : pierre, et un chaperon de tuiles.
static func _cloture(st: SurfaceTool, a: Vector2, b: Vector2, monde: Monde) -> void:
	var L := a.distance_to(b)
	var t := (b - a) / L
	var sol := minf(monde.hauteur(a.x, a.y), monde.hauteur(b.x, b.y))
	_mur(st, a, t, -0.1, L + 0.1, sol - 0.4, sol + 2.35, 0.34, Capitale.centre())
	var mil := (a + b) * 0.5
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._boite(Vector3(L + 0.2, 0.06, 0.34)), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)) * Basis(Vector3.RIGHT, sg * 0.5), Vector3(mil.x, sol + 2.44, mil.y) + Vector3(-t.y, 0, t.x) * sg * 0.14),
			(FormesBatiments.COULEURS.tuile as Color).darkened(0.06), 0.0)


## Le clocher : tour carrée, chambre des cloches ouverte, flèche de bardeaux.
static func _clocher(st: SurfaceTool, m: Dictionary, monde: Monde) -> void:
	var y := monde.hauteur(float(m.x), float(m.z))
	var c := Vector3(float(m.x), y, float(m.z))
	var l := float(m.cote)
	var H := float(m.haut)
	var bloc := func(t: Vector3, p: Vector3, col: Color) -> void: Formes._prim(st, Formes._boite(t), Transform3D(Basis(), c + p), col, 0.0)
	bloc.call(Vector3(l, H * 0.72 + 1.0, l), Vector3(0, H * 0.36 - 0.5, 0), PIERRE)
	# assises, chaînes d'angle, bandeaux
	var k := 0
	var yy := 0.35
	while yy < H * 0.72:
		bloc.call(Vector3(l + 0.03, 0.05, l + 0.03), Vector3(0, yy, 0), JOINT)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var g := 0.62 if k % 2 == 0 else 0.42
				bloc.call(Vector3(g, 0.5, 1.04 - g), Vector3(sx * (l * 0.5 - g * 0.5 + 0.04), yy + 0.3, sz * (l * 0.5 - (1.04 - g) * 0.5 + 0.04)), PIERRE.lightened(0.1))
		yy += 0.62
		k += 1
	for h in [0.0, H * 0.4, H * 0.72]:
		bloc.call(Vector3(l + 0.34, 0.3, l + 0.34), Vector3(0, h + 0.1, 0), PIERRE.darkened(0.12))
	# porte basse, fenêtres étroites
	for q in 4:
		var d := Vector2.from_angle(q * PI / 2)
		var t := Vector3(0.1 if absf(d.x) > 0.5 else 0.5, 1.6, 0.1 if absf(d.y) > 0.5 else 0.5)
		bloc.call(t, Vector3(d.x * l * 0.505, H * 0.52, d.y * l * 0.505), Color("1f1c1a"))
	bloc.call(Vector3(1.0, 2.1, 0.12), Vector3(0, 1.05, l * 0.5 + 0.02), BOIS)
	bloc.call(Vector3(1.3, 0.25, 0.2), Vector3(0, 2.22, l * 0.5 + 0.04), PIERRE.lightened(0.08))
	# chambre des cloches : quatre piles, abat-sons, la cloche de bronze
	var y1 := H * 0.72 + 0.25
	var hc := H * 0.28
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bloc.call(Vector3(0.75, hc, 0.75), Vector3(sx * (l * 0.5 - 0.38), y1 + hc * 0.5, sz * (l * 0.5 - 0.38)), PIERRE)
	bloc.call(Vector3(l - 0.1, 0.16, l - 0.1), Vector3(0, y1, 0), DALLE)
	bloc.call(Vector3(l + 0.2, 0.36, l + 0.2), Vector3(0, y1 + hc + 0.1, 0), PIERRE.darkened(0.1))
	bloc.call(Vector3(l - 1.2, 0.16, 0.16), Vector3(0, y1 + hc - 0.5, 0), BOIS)
	var bronze := Color("a07a34")
	Formes._prim(st, Formes._cyl(0.34, 0.5, 0.75, 12), Transform3D(Basis(), c + Vector3(0, y1 + hc - 1.05, 0)), bronze, 0.0)
	Formes._prim(st, Formes._cyl(0.5, 0.72, 0.32, 12), Transform3D(Basis(), c + Vector3(0, y1 + hc - 1.55, 0)), bronze.darkened(0.08), 0.0)
	Formes._prim(st, Formes._cyl(0.12, 0.34, 0.2, 10), Transform3D(Basis(), c + Vector3(0, y1 + hc - 0.6, 0)), bronze, 0.0)
	# la flèche
	if _kit != null:
		var e := (l + 0.7) / 5.45
		_kit.piece("Roof_Tower_RoundTiles", Transform3D(Basis().scaled(Vector3(e, 1.35, e)), c + Vector3(0, y1 + hc + 0.9, 0)), {Kits.TUILES: Color(0.62, 0.72, 0.86), Kits.BOIS: Color(0.8, 0.76, 0.72)})
		return
	var r := (l + 0.7) * 0.5 * sqrt(2.0)
	Formes._prim(st, Formes._cyl(r * 0.62, r, 1.1, 4), Transform3D(Basis(Vector3.UP, PI / 4), c + Vector3(0, y1 + hc + 0.8, 0)), TOIT, 0.0)
	Formes._prim(st, Formes._cyl(0.02, r * 0.63, 6.6, 4), Transform3D(Basis(Vector3.UP, PI / 4), c + Vector3(0, y1 + hc + 4.6, 0)), TOIT.lightened(0.05), 0.0)
	bloc.call(Vector3(0.07, 1.3, 0.07), Vector3(0, y1 + hc + 8.3, 0), Color("2f2b28"))
	bloc.call(Vector3(0.62, 0.36, 0.05), Vector3(0.3, y1 + hc + 8.6, 0), Color("c9a240"))


static func _puits(st: SurfaceTool, m: Dictionary, monde: Monde) -> void:
	var c := monde.position_3d(float(m.x), float(m.z))
	for k in 10:
		var a := TAU * k / 10.0
		for h in 2:
			var a2 := a + 0.31 * h
			Formes._prim(st, Formes._boite(Vector3(0.6, 0.44, 0.3)), Transform3D(Basis(Vector3.UP, -a2 + PI / 2), c + Vector3(cos(a2) * 0.82, 0.18 + 0.43 * h, sin(a2) * 0.82)), PIERRE.darkened(0.12 * ((k + h) % 3) / 2.0), 0.03)
	Formes._prim(st, Formes._cyl(0.7, 0.7, 0.1, 12), Transform3D(Basis(), c + Vector3(0, 0.3, 0)), Color("20303a"), 0.0)
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._boite(Vector3(0.14, 2.3, 0.14)), Transform3D(Basis(), c + Vector3(sg * 0.95, 1.2, 0)), BOIS, 0.0)
	Formes._prim(st, Formes._cyl(0.09, 0.09, 1.9, 8), Transform3D(Basis(Vector3.BACK, PI / 2), c + Vector3(0, 1.85, 0)), BOIS.lightened(0.15), 0.0)
	Formes._prim(st, Formes._cyl(0.02, 0.02, 0.7, 4), Transform3D(Basis(), c + Vector3(0, 1.5, 0)), Color("b09a70"), 0.0)
	Formes._prim(st, Formes._cyl(0.17, 0.13, 0.28, 8), Transform3D(Basis(), c + Vector3(0, 1.05, 0)), BOIS.lightened(0.25), 0.0)
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._boite(Vector3(2.5, 0.09, 1.05)), Transform3D(Basis(Vector3.RIGHT, sg * 0.68), c + Vector3(0, 2.62, sg * 0.4)), TOIT, 0.0)


## Pont de pierre en dos d'âne : tablier, parapets, piles et becs.
static func _pont(st: SurfaceTool, P: Dictionary, monde: Monde) -> void:
	var n := 18
	var lo := float(P.long)
	var la := float(P.larg)
	for k in n:
		var x0 := float(P.x) - lo * 0.5 + lo * k / n
		var x1 := x0 + lo / n
		var y0 := Capitale.hauteur_pont(P, x0)
		var y1 := Capitale.hauteur_pont(P, x1)
		var mil := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, float(P.z))
		var b := Basis(Vector3.BACK, atan2(y1 - y0, x1 - x0))
		var long := Vector2(x1 - x0, y1 - y0).length() + 0.02
		Formes._prim(st, Formes._boite(Vector3(long, 0.12, la)), Transform3D(b, mil + Vector3(0, -0.05, 0)), DALLE.darkened(0.2 + 0.06 * (k % 2)), 0.0)
		# le corps du pont, ajouré par deux arches
		var u := ((x0 + x1) * 0.5 - float(P.x)) / (lo * 0.5)
		var arche := maxf(0.0, 1.0 - pow((absf(u) - 0.34) / 0.27, 2.0))
		var bas := lerpf(monde.niveau_eau - 2.2, mil.y - 0.75, sqrt(arche))
		Formes._prim(st, Formes._boite(Vector3(long, mil.y - 0.1 - bas, la - 0.1)), Transform3D(Basis(), Vector3(mil.x, (mil.y - 0.1 + bas) * 0.5, mil.z)), PIERRE.darkened(0.05 * (k % 3)), 0.0)
		for sg in [-1.0, 1.0]:
			Formes._prim(st, Formes._boite(Vector3(long, 0.95, 0.34)), Transform3D(b, mil + Vector3(0, 0.42, sg * (la * 0.5 + 0.12))), PIERRE.darkened(0.04 * (k % 2)), 0.0)
			Formes._prim(st, Formes._boite(Vector3(long, 0.12, 0.46)), Transform3D(b, mil + Vector3(0, 0.94, sg * (la * 0.5 + 0.12))), PIERRE.lightened(0.08), 0.0)
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._cyl(0.9, 1.0, 4.4, 6), Transform3D(Basis(), Vector3(float(P.x), monde.niveau_eau - 0.2, float(P.z) + sg * la * 0.5)), PIERRE.darkened(0.1), 0.0)


## Ce point est-il pavé ? (place et rues)
static func pave(q: Vector2) -> bool:
	var C: Dictionary = Donnees.capitale
	if C.has("voies"):
		if Geometry2D.is_point_in_polygon(q, Cadastre.poly(C.place)):
			return true
		for v in C.voies:
			for k in v.points.size() - 1:
				var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
				var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
				if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < float(v.largeur) * 0.5:
					return true
		return false
	var c := Capitale.centre()
	var pe := Vector2(float(C.porte.interieur[0]), float(C.porte.interieur[1]))
	return q.distance_to(c) < 15.0 or Geometry2D.get_closest_point_to_segment(q, c, pe).distance_to(q) < 2.6


## Place pavée au centre et rue vers la porte : quadrillage de pavés posé sur le relief.
static func _place(st: SurfaceTool, monde: Monde) -> void:
	var c := Capitale.centre()
	var pas := 1.0
	for i in range(-48, 49):
		for j in range(-48, 49):
			var q := c + Vector2(i, j) * pas
			if not pave(q):
				continue
			var v := (hash(Vector2i(i, j)) % 100) / 100.0
			var col := Color("77706a").darkened(v * 0.2)
			var y00 := monde.hauteur(q.x - 0.45, q.y - 0.45) + 0.05
			var y10 := monde.hauteur(q.x + 0.45, q.y - 0.45) + 0.05
			var y11 := monde.hauteur(q.x + 0.45, q.y + 0.45) + 0.05
			var y01 := monde.hauteur(q.x - 0.45, q.y + 0.45) + 0.05
			var pts := [Vector3(q.x - 0.45, y00, q.y - 0.45), Vector3(q.x + 0.45, y10, q.y - 0.45), Vector3(q.x + 0.45, y11, q.y + 0.45), Vector3(q.x - 0.45, y01, q.y + 0.45)]
			st.set_color(col)
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(pts[k])
