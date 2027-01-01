class_name GrottesVisuel
extends Node3D
## Les grottes (lot 6 du 29/12) : la bouche dans la montagne, et le dedans (sol, parois, plafond, étais, stalactites).
## Dedans, le monde du dehors n'est plus affiché (MondeVisuel.sous_terre) : on n'est éclairé que par sa torche et par le jour
## qui tombe de l'entrée. En vue extérieure, le plafond est caché : on voit la galerie d'en haut.

const TEINTES := {"filon_fer": Color("7a6258"), "filon_cuivre": Color("6c7568"), "filon_etain": Color("6d6f78"), "filon_argent": Color("70748a")}

var monde: Monde
var dedans := Node3D.new()           # ce qu'on ne voit que sous terre
var _plafonds := []
var _lueurs := []


func _init(p_monde: Monde, liste := Grottes.toutes()) -> void:
	monde = p_monde
	name = "Grottes"
	add_child(dedans)
	dedans.visible = false
	for g in liste:
		_bouche(g)
		_interieur(g)


func regler(sous_terre: bool, premiere_personne: bool, jour: float) -> void:
	dedans.visible = sous_terre
	for p in _plafonds:
		p.visible = premiere_personne
	for l in _lueurs:
		l.light_energy = 0.25 + 1.6 * jour


static func _roche(g: Dictionary) -> Color:
	var compte := {}
	for r in Donnees.monde.ressources:
		if r.size() > 6 and Vector2(float(r[2]), float(r[3])).distance_to(Grottes.bouche(g)) < 80.0:
			compte[r[1]] = int(compte.get(r[1], 0)) + 1
	var mieux := "filon_fer"
	for t in compte:
		if TEINTES.has(t) and int(compte[t]) > int(compte.get(mieux, 0)):
			mieux = t
	return TEINTES[mieux]


static func _fin(st: SurfaceTool, deux_faces := false) -> MeshInstance3D:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Formes.materiau()
	if deux_faces:
		mi.material_override = Formes.materiau().duplicate()
		mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mi


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, coul: Color) -> void:
	for p in [a, b, c]:
		st.set_color(coul)
		st.add_vertex(p)


static func _alea(p: Vector2, k := 0) -> float:
	return (hash(Vector3i(roundi(p.x * 7.0), roundi(p.y * 7.0), k)) % 1000) / 1000.0


# ================================================================ dehors : la bouche
func _bouche(g: Dictionary) -> void:
	var u := Grottes.dir(g)
	dessiner_bouche(self, {"nom": str(g.nom), "x": float(g.x), "z": float(g.z), "u": u, "y1": float(g.y1), "larg": float(g.larg), "couleur": _roche(g)}, monde)


## Une bouche de grotte ou de mine : g = {nom, x, z, u (vers le dedans), y1 (sol du seuil), larg, couleur}.
static func dessiner_bouche(ou: Node3D, g: Dictionary, monde: Monde) -> void:
	var st := _st()
	var c := Vector2(g.x, g.z)
	var u: Vector2 = g.u
	var n := Vector2(-u.y, u.x)
	var y := float(g.y1)
	var coul: Color = g.couleur
	var b := Basis(Vector3(n.x, 0, n.y), Vector3.UP, Vector3(u.x, 0, u.y))
	var ici := func(lat: float, h: float, av: float) -> Vector3: return Vector3(c.x + n.x * lat + u.x * av, y + h, c.y + n.y * lat + u.y * av)
	var demi := float(g.larg) * 0.5
	# des blocs autour du passage
	for k in 9:
		var a := PI * k / 8.0
		var r := Vector2(cos(a) * (demi + 1.3), 0.5 + sin(a) * 3.5)
		var t := 1.25 + 0.5 * _alea(c, k)
		Formes._prim(st, Formes._boule(t, 7, 4), Transform3D(b * Basis(Vector3.UP, k * 1.7), ici.call(r.x * (1.0 + 0.12 * _alea(c, k + 20)), r.y, 0.9 + 0.5 * _alea(c, k + 9))), coul.lightened(0.08 * _alea(c, k + 40)), 0.22)
	for sg in [-1.0, 1.0]:
		for k in 3:
			Formes._prim(st, Formes._boule(0.55 + 0.4 * _alea(c, k + 60), 6, 3), Transform3D(b, ici.call(sg * (demi + 1.4 + k * 0.8), 0.15, -0.6 - k * 0.7 * _alea(c, k + 70))), coul.darkened(0.1), 0.25)
	# le seuil : de la terre tassée jusqu'à l'entrée
	var pied := c - u * Grottes.SEUIL
	var h0 := monde.hauteur(pied.x, pied.y)
	for k in 4:
		var ta := k / 4.0
		var tb := (k + 1) / 4.0
		var A := pied + u * Grottes.SEUIL * ta
		var B := pied + u * Grottes.SEUIL * tb
		_quad(st, A - n * demi * 1.15, B - n * demi * 1.15, B + n * demi * 1.15, A + n * demi * 1.15, lerpf(h0, y, ta) - 0.02, lerpf(h0, y, tb) - 0.02, lerpf(h0, y, tb) - 0.02,
			lerpf(h0, y, ta) - 0.02, Color("5c4c39").darkened(0.05 * (k % 2)))
	# le noir du dedans
	var noir := _st()
	Formes._prim(noir, Formes._boite(Vector3(demi * 2.0 + 1.2, 3.6, 0.1)), Transform3D(b, ici.call(0.0, 1.5, 1.1)), Color("060505"), 0.0)
	# boisage : deux poteaux, un linteau, une lanterne éteinte
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._boite(Vector3(0.24, 2.7, 0.24)), Transform3D(b * Basis(Vector3.BACK, sg * 0.05), ici.call(sg * (demi - 0.05), 1.3, -0.45)), Color("5a4331"), 0.02)
	Formes._prim(st, Formes._boite(Vector3(demi * 2.0 + 0.7, 0.28, 0.28)), Transform3D(b, ici.call(0.0, 2.72, -0.45)), Color("5a4331"), 0.02)
	Formes._prim(st, Formes._boite(Vector3(1.5, 0.42, 0.07)), Transform3D(b, ici.call(0.0, 3.08, -0.62)), Color("8a6440"), 0.0)
	ou.add_child(_fin(st, true))
	ou.add_child(_fin(noir, true))
	var l := ParcellesVisuel.ecrire(str(g.nom), 26, ici.call(0.0, 3.08, -0.67), 1.4, Color("2a1d10"))
	l.rotation.y = atan2(-u.x, -u.y)
	ou.add_child(l)


# ================================================================ dedans
func _interieur(g: Dictionary) -> void:
	var coul := _roche(g)
	var y0 := float(g.y0)
	var H := float(g.haut)
	var c := Grottes.poly(g.contour)
	if Geometry2D.is_polygon_clockwise(c):
		c.reverse()
	var contours := [c]
	for p in g.get("piliers", []):
		var q := Grottes.poly(p)
		if not Geometry2D.is_polygon_clockwise(q):
			q.reverse()
		contours.append(q)
	var u := Grottes.dir(g)
	var n := Vector2(-u.y, u.x)
	var fond := Grottes.bouche(g) + u * float(g.rampe)
	var demi := float(g.larg) * 0.5
	# points : le bord tous les mètres, l'intérieur en trame décalée
	var bords := []
	var pts := PackedVector2Array()
	for q in contours:
		var l := []
		for k in q.size():
			var a: Vector2 = q[k]
			var b: Vector2 = q[(k + 1) % q.size()]
			var m := maxi(1, roundi(a.distance_to(b) / 1.3))
			for i in m:
				l.append(a.lerp(b, float(i) / m))
		bords.append(l)
		for p in l:
			pts.append(p)
	var bb := Cadastre.boite(c)
	var z := bb.position.y + 0.9
	var rang := 0
	while z < bb.end.y:
		var x := bb.position.x + (0.9 if rang % 2 == 0 else 1.8)
		while x < bb.end.x:
			var p := Vector2(x + 0.7 * (_alea(Vector2(x, z)) - 0.5), z + 0.7 * (_alea(Vector2(x, z), 1) - 0.5))
			if Geometry2D.is_point_in_polygon(p, c) and Cadastre.distance_contour(c, p) == 0.0 and _bord(contours, p) > 0.8:
				pts.append(p)
			x += 1.8
		z += 1.6
		rang += 1
	var tris := Geometry2D.triangulate_delaunay(pts)
	var sol := _st()
	var ciel := _st()
	for k in range(0, tris.size(), 3):
		var t := [pts[tris[k]], pts[tris[k + 1]], pts[tris[k + 2]]]
		var mil: Vector2 = (t[0] + t[1] + t[2]) / 3.0
		if not Geometry2D.is_point_in_polygon(mil, c) or contours.slice(1).any(func(q): return Geometry2D.is_point_in_polygon(mil, q)):
			continue
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		var s := t.map(func(p): return Vector3(p.x, y0 - 0.02 + 0.05 * _alea(p, 3), p.y))
		_tri(sol, s[0], s[1], s[2], coul.darkened(0.22 + 0.14 * _alea(mil, 4)))
		var h := t.map(func(p): return Vector3(p.x, y0 + _haut(contours, p, H), p.y))
		_tri(ciel, h[0], h[2], h[1], coul.darkened(0.30 + 0.12 * _alea(mil, 5)))
	dedans.add_child(_fin(sol))
	# parois : quatre assises qui penchent, vues seulement de l'intérieur
	var mur := _st()
	var pil := _st()                     # les piliers se voient de partout
	for q in bords:
		var ici_st := mur if q == bords[0] else pil
		for k in q.size():
			var a: Vector2 = q[k]
			var b: Vector2 = q[(k + 1) % q.size()]
			var m := (a + b) * 0.5
			if absf((m - fond).dot(u)) < 0.9 and absf((m - fond).dot(n)) < demi + 0.2:
				continue                          # le passage de la rampe
			var pa := _assises(a, contours, y0, H)
			var pb := _assises(b, contours, y0, H)
			for i in pa.size() - 1:
				var cc := coul.darkened(0.10 + 0.16 * _alea(m, i)).lerp(coul.lightened(0.12), 0.35 * _alea(m, i + 10))
				_tri(ici_st, pa[i], pb[i], pb[i + 1], cc)
				_tri(ici_st, pa[i], pb[i + 1], pa[i + 1], cc.darkened(0.04))
	dedans.add_child(_fin(mur))
	if bords.size() > 1:
		dedans.add_child(_fin(pil, true))
	var plafond := _fin(ciel)
	_plafonds.append(plafond)
	dedans.add_child(plafond)
	# la rampe : sol, parois, plafond, et le jour au bout
	var rp := _st()
	var y1 := float(g.y1)
	var bouche := Grottes.bouche(g)
	var nb := 8
	for k in nb:
		var ta := float(k) / nb
		var tb := float(k + 1) / nb
		var A := bouche + u * float(g.rampe) * ta
		var B := bouche + u * float(g.rampe) * tb
		var ya := lerpf(y1, y0, ta)
		var yb := lerpf(y1, y0, tb)
		var l2 := demi + 0.05
		_quad(rp, A - n * l2, B - n * l2, B + n * l2, A + n * l2, ya, yb, yb, ya, coul.darkened(0.25 + 0.04 * (k % 2)))
		for sg in [-1.0, 1.0]:
			var a3 := Vector3(A.x + n.x * l2 * sg, ya, A.y + n.y * l2 * sg)
			var b3 := Vector3(B.x + n.x * l2 * sg, yb, B.y + n.y * l2 * sg)
			var up := Vector3(0, 3.0 + 0.3 * _alea(A, k), 0)
			var f := [a3, b3, b3 + up, a3 + up]
			if sg > 0.0:
				f.reverse()
			_tri(rp, f[0], f[1], f[2], coul.darkened(0.12 + 0.1 * _alea(A, k)))
			_tri(rp, f[0], f[2], f[3], coul.darkened(0.16 + 0.1 * _alea(A, k + 3)))
	dedans.add_child(_fin(rp))
	var jour := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(demi * 2.0 + 0.2, 3.1)
	var mj := StandardMaterial3D.new()
	mj.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mj.albedo_color = Color("dfeaf2")
	mj.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = mj
	jour.mesh = qm
	jour.position = Vector3(bouche.x - u.x * 0.05, y1 + 1.5, bouche.y - u.y * 0.05)
	jour.rotation.y = atan2(u.x, u.y)
	dedans.add_child(jour)
	var lum := OmniLight3D.new()
	lum.light_color = Color("cfe0f0")
	lum.omni_range = 15.0
	lum.position = Vector3(bouche.x + u.x * 2.0, y1 + 1.6, bouche.y + u.y * 2.0)
	dedans.add_child(lum)
	_lueurs.append(lum)
	_garnir(g, contours, coul, y0, H)


static func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, ya: float, yb: float, yc: float, yd: float, coul: Color) -> void:
	var p := [Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(c.x, yc, c.y), Vector3(d.x, yd, d.y)]
	if (b - a).cross(d - a) < 0.0:
		p.reverse()
	_tri(st, p[0], p[1], p[2], coul)
	_tri(st, p[0], p[2], p[3], coul)


## Distance d'un point au bord le plus proche.
static func _bord(contours: Array, p: Vector2) -> float:
	var d := INF
	for q in contours:
		for k in q.size():
			d = minf(d, Geometry2D.get_closest_point_to_segment(p, q[k], q[(k + 1) % q.size()]).distance_to(p))
	return d


## Le plafond monte loin des parois.
static func _haut(contours: Array, p: Vector2, H: float) -> float:
	return H * 0.72 + minf(_bord(contours, p), 5.0) * 0.45 + 0.5 * _alea(p, 6)


static func _assises(p: Vector2, contours: Array, y0: float, H: float) -> Array:
	var res := []
	var hauts := [-0.1, 1.1, 2.4, H * 0.72 + 0.5 * _alea(p, 6)]
	for i in 4:
		var d: float = [0.0, 0.32, 0.22, 0.0][i] * (0.4 + 0.9 * _alea(p, i + 30))
		# on pousse la paroi vers l'extérieur : le contour reste la limite où l'on marche
		var v := Vector2.from_angle(_alea(p, i + 50) * TAU) * d * 0.5
		res.append(Vector3(p.x + v.x, y0 + hauts[i], p.y + v.y))
	return res


## Étais dans les passages étroits, stalagmites, gravats.
func _garnir(g: Dictionary, contours: Array, coul: Color, y0: float, H: float) -> void:
	var st := _st()
	var c: PackedVector2Array = contours[0]
	var bb := Cadastre.boite(c)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(str(g.nom))
	var filons := []
	for r in monde.ressources:
		if r.size() > 6:
			filons.append(Vector2(float(r[2]), float(r[3])))
	for k in 260:
		var p := Vector2(rnd.randf_range(bb.position.x, bb.end.x), rnd.randf_range(bb.position.y, bb.end.y))
		if not Geometry2D.is_point_in_polygon(p, c) or filons.any(func(f): return f.distance_to(p) < 1.6):
			continue
		var d := _bord(contours, p)
		if d < 0.8:
			var h := rnd.randf_range(0.25, 1.0)
			if rnd.randf() < 0.5:
				Formes._prim(st, Formes._cyl(0.02, 0.2 * h + 0.06, h, 5), Transform3D(Basis(Vector3.RIGHT, rnd.randf_range(-0.12, 0.12)), Vector3(p.x, y0 + h * 0.5, p.y)), coul.lightened(0.1), 0.05)
			else:
				Formes._prim(st, Formes._boule(0.12 + h * 0.22, 5, 3), Transform3D(Basis(Vector3.UP, rnd.randf() * 6.0), Vector3(p.x, y0 + 0.08, p.y)), coul.darkened(0.12), 0.3)
	dedans.add_child(_fin(st))
	# stalactites : avec le plafond
	var sc := _st()
	for k in 90:
		var p := Vector2(rnd.randf_range(bb.position.x, bb.end.x), rnd.randf_range(bb.position.y, bb.end.y))
		if Geometry2D.is_point_in_polygon(p, c) and _bord(contours, p) > 0.5:
			var h := rnd.randf_range(0.3, 1.3)
			Formes._prim(sc, Formes._cyl(0.17 * h + 0.04, 0.015, h, 5), Transform3D(Basis(), Vector3(p.x, y0 + _haut(contours, p, H) - h * 0.5 + 0.12, p.y)), coul.darkened(0.12), 0.05)
	var mc := _fin(sc)
	_plafonds.append(mc)
	dedans.add_child(mc)
