class_name Enseignes
extends RefCounted
## Enseignes des échoppes et des ateliers (lot 2 du 29/12) : quatre styles, un motif découpé, le nom qu'on veut.
## Repère : l'enseigne regarde vers ±Z ; le mur est du côté -X (sauf le fronton, à plat contre le mur, derrière lui en -Z).
## Choix proposés : donnees/p18_portes.json, « enseignes ».

const FER := Color("33302e")
const OR := Color("e0b95a")

## Motifs : pièces [couleur, points du contour (centimètres, x vers la droite, y vers le haut)].
const MOTIFS := {
	"pain": [["c98d45", [-16, -4, -15, 4, -9, 9, 0, 10, 9, 9, 15, 4, 16, -4, 10, -8, -10, -8]], ["8a5626", [-9, 5, -6, 6, -3, -4, -6, -5]], ["8a5626", [-1, 6, 2, 6, 5, -4, 2, -5]], ["8a5626", [7, 5, 10, 4, 12, -3, 9, -4]]],
	"chope": [["d9b46a", [-10, -12, -11, 8, 7, 8, 6, -12]], ["d9b46a", [6, 5, 14, 5, 14, -8, 6, -8, 6, -5, 11, -5, 11, 2, 6, 2]], ["f4efe2", [-13, 7, -10, 13, -4, 11, 0, 14, 5, 11, 9, 12, 9, 7]]],
	"botte": [["8a5a34", [-7, 15, 4, 15, 4, -3, 14, -7, 15, -13, -8, -13]], ["3a2616", [-9, -13, 16, -13, 16, -16, -9, -16]], ["5e3a20", [-8, 15, 5, 15, 5, 11, -8, 11]]],
	"enclume": [["8d9299", [-17, 6, -8, 9, 14, 9, 14, 3, 5, 1, 4, -5, 10, -9, 10, -13, -10, -13, -10, -9, -4, -5, -5, 1, -10, 3]]],
	"marteau": [["9aa0a6", [-13, 13, 10, 13, 14, 9, 10, 5, -13, 5]], ["8a6440", [-4, 5, 1, 5, 1, -16, -4, -16]]],
	"ciseaux": [["b4bac0", [-3, 16, 1, 15, 3, -2, -1, -2]], ["9aa0a6", [3, 16, -1, 15, -3, -2, 1, -2]], ["b4bac0", [-10, -5, -4, -2, -1, -6, -4, -14, -10, -13]], ["9aa0a6", [10, -5, 4, -2, 1, -6, 4, -14, 10, -13]]],
	"poisson": [["7fa3b4", [-14, 0, -7, 7, 3, 7, 10, 1, 16, 7, 16, -7, 10, -1, 3, -7, -7, -7]], ["1f2a30", [-9, 3, -7, 3, -7, 1, -9, 1]]],
	"epee": [["b9bfc6", [-2, 17, 0, 19, 2, 17, 2, -5, -2, -5]], [OR, [-9, -5, 9, -5, 9, -8, -9, -8]], ["5e3a20", [-1.6, -8, 1.6, -8, 1.6, -15, -1.6, -15]], [OR, [-3, -15, 3, -15, 3, -18, -3, -18]]],
	"livre": [["f0e6cc", [-14, 9, -1, 6, 0, -11, -14, -8]], ["e4d8b8", [14, 9, 1, 6, 0, -11, 14, -8]], ["7c2f2a", [-16, 7, -14, 9, -14, -8, 0, -11, 14, -8, 14, 9, 16, 7, 16, -11, 0, -14, -16, -11]]],
	"fiole": [["8fc7b0", [-3, 5, -11, -9, -8, -13, 8, -13, 11, -9, 3, 5]], ["d7e6e0", [-3, 13, 3, 13, 3, 4, -3, 4]], ["8a6440", [-4, 16, 4, 16, 4, 12, -4, 12]]],
	"bobine": [["8a6440", [-10, 14, 10, 14, 10, 10, -10, 10]], ["8a6440", [-10, -10, 10, -10, 10, -14, -10, -14]], ["b0524a", [-7, 10, 7, 10, 7, -10, -7, -10]], ["8f3e38", [-7, 4, 7, 7, 7, 5, -7, 2]], ["8f3e38", [-7, -4, 7, -1, 7, -3, -7, -6]]]}


## Une plaque découpée, d'épaisseur ep, centrée en z = 0.
static func plaque(st: SurfaceTool, contour: PackedVector2Array, ep: float, c: Color, ou := Vector3.ZERO) -> void:
	if Geometry2D.is_polygon_clockwise(contour):
		contour.reverse()
	var tri := Geometry2D.triangulate_polygon(contour)
	st.set_color(c)
	for z in [ep / 2.0, -ep / 2.0]:
		for k in range(0, tri.size(), 3):
			var o := [tri[k], tri[k + 1], tri[k + 2]] if z < 0.0 else [tri[k], tri[k + 2], tri[k + 1]]
			for i in o:
				st.add_vertex(ou + Vector3(contour[i].x, contour[i].y, z))
	st.set_color(c.darkened(0.25))
	for k in contour.size():
		var a := contour[k]
		var b := contour[(k + 1) % contour.size()]
		var p := [Vector3(a.x, a.y, ep / 2.0), Vector3(b.x, b.y, ep / 2.0), Vector3(b.x, b.y, -ep / 2.0), Vector3(a.x, a.y, -ep / 2.0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(ou + p[i])


static func motif(st: SurfaceTool, nom: String, ou: Vector3, echelle: float, ep: float) -> void:
	var k := 0
	for x in MOTIFS.get(nom, []):
		var c := PackedVector2Array()
		for i in range(0, x[1].size(), 2):
			c.append(Vector2(float(x[1][i]), float(x[1][i + 1])) * 0.01 * echelle)
		plaque(st, c, ep + k * 0.006, x[0] if x[0] is Color else Color(str(x[0])), ou)
		k += 1


static func _rond(r: float, n := 20) -> PackedVector2Array:
	var c := PackedVector2Array()
	for k in n:
		c.append(Vector2.from_angle(TAU * k / n) * r)
	return c


static func _ecu(l: float, h: float) -> PackedVector2Array:
	var c := PackedVector2Array([Vector2(-l, h), Vector2(l, h), Vector2(l, 0.0)])
	for k in range(1, 8):
		var a := PI * k / 8.0
		c.append(Vector2(cos(a) * l, -sin(a) * h * 1.05))
	c.append(Vector2(-l, 0.0))
	return c


## L'enseigne complète. E : {texte, style, motif, couleur}.
static func creer(E: Dictionary) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fond := Color(str(Donnees.portes_.enseignes.couleurs.get(str(E.get("couleur", "garance")), "7c2f2a")))
	var bord := Color("4a3323")
	var texte := str(E.get("texte", ""))
	var m := str(E.get("motif", ""))
	var lignes := []                      # [texte, taille, y, largeur, couleur]
	var z_texte := 0.05
	var style := str(E.get("style", "planche"))
	if style != "fronton":
		Formes._prim(st, Formes._boite(Vector3(1.35, 0.045, 0.045)), Transform3D(Basis(), Vector3(0, 0.42, 0)), FER)
		Formes._prim(st, Formes._boite(Vector3(0.6, 0.03, 0.03)), Transform3D(Basis(Vector3.BACK, 0.75), Vector3(-0.42, 0.62, 0)), FER)
		for x in [-0.34, 0.34]:
			Formes._prim(st, Formes._boite(Vector3(0.02, 0.14, 0.02)), Transform3D(Basis(), Vector3(x, 0.35, 0)), FER)
	match style:
		"ecu":
			plaque(st, _ecu(0.42, 0.34), 0.05, bord)
			plaque(st, _ecu(0.375, 0.3), 0.066, fond)
			motif(st, m, Vector3(0, 0.04 if texte != "" else -0.02, 0), 1.25 if texte != "" else 1.6, 0.085)
			if texte != "":
				Formes._prim(st, Formes._boite(Vector3(1.05, 0.17, 0.09)), Transform3D(Basis(), Vector3(0, -0.36, 0)), Color("e8dcc0"))
				lignes.append([texte, 24, -0.36, 0.98, Color("3a2616")])
				z_texte = 0.048
		"medaillon":
			plaque(st, _rond(0.4), 0.04, FER)
			plaque(st, _rond(0.35), 0.056, fond)
			plaque(st, _rond(0.3), 0.062, fond.lightened(0.1))
			motif(st, m, Vector3(0, 0.02, 0), 1.45, 0.08)
			if texte != "":
				Formes._prim(st, Formes._boite(Vector3(1.0, 0.16, 0.05)), Transform3D(Basis(), Vector3(0, -0.5, 0)), FER)
				lignes.append([texte, 24, -0.5, 0.92, OR])
				z_texte = 0.028
		"fronton":
			Formes._prim(st, Formes._boite(Vector3(2.1, 0.5, 0.07)), Transform3D(), bord)
			Formes._prim(st, Formes._boite(Vector3(2.0, 0.4, 0.09)), Transform3D(), fond)
			if m != "":
				motif(st, m, Vector3(-0.78, 0, 0.02), 1.0, 0.1)
				if texte != "":
					motif(st, m, Vector3(0.78, 0, 0.02), 1.0, 0.1)
			lignes.append([texte, 40, 0.0, 1.2 if m != "" else 1.85, Color("f4e4b8")])
			z_texte = 0.05
		_:
			Formes._prim(st, Formes._boite(Vector3(1.1, 0.56, 0.055)), Transform3D(), bord)
			Formes._prim(st, Formes._boite(Vector3(1.02, 0.48, 0.07)), Transform3D(), fond)
			motif(st, m, Vector3(-0.32 if texte != "" else 0.0, 0, 0), 1.05 if texte != "" else 1.35, 0.09)
			if texte != "":
				var mots := texte.split(" ")
				if m != "" and mots.size() > 1 and texte.length() > 9:
					var moitie := ceili(mots.size() / 2.0)
					lignes.append([" ".join(mots.slice(0, moitie)), 26, 0.1, 0.62, Color("f4e4b8")])
					lignes.append([" ".join(mots.slice(moitie)), 26, -0.1, 0.62, Color("f4e4b8")])
				else:
					lignes.append([texte, 30, 0.0, 0.62 if m != "" else 0.94, Color("f4e4b8")])
			z_texte = 0.038
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _materiau()
	n.add_child(mi)
	var decale := 0.17 if style == "planche" and m != "" else 0.0
	for l in lignes:
		for cote in ([1.0] if style == "fronton" else [1.0, -1.0]):
			var t := ParcellesVisuel.ecrire(l[0], l[1], Vector3(decale * cote if style != "fronton" else 0.0, l[2], z_texte * cote), l[3], l[4])
			t.rotation.y = 0.0 if cote > 0 else PI
			n.add_child(t)
	if decale != 0.0 and mi:
		pass
	return n


static var _mat: StandardMaterial3D


static func _materiau() -> StandardMaterial3D:
	if _mat == null:
		_mat = (Formes.materiau() as StandardMaterial3D).duplicate()
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat
