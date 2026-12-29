class_name OeuvresVisuel
extends RefCounted
## Les œuvres en 3D (lot 7 du 29/12) : un tableau encadré, un tapis à franges, un bas-relief vraiment creusé (et percé).
## Les modèles se gardent en mémoire par œuvre ; ils se refont quand elle change (EtatClient.oeuvre_recue).

static var _textures := {}
static var _reliefs := {}


static func oublier(id: String) -> void:
	_textures.erase(id)
	_reliefs.erase(id)


static func couleur(g: String, v: int) -> Color:
	if v == Oeuvres.NU or g == "relief":
		return Color(str(Donnees.art.genres[g].fond))
	return Color(str(Donnees.art.palette[v].c))


static func image(o: Dictionary) -> Image:
	var w := int(o.w)
	var h := int(o.h)
	var px := Oeuvres.lire(str(o.px), w, h)
	var img := Image.create(w, h, true, Image.FORMAT_RGB8)
	var teintes := []
	for v in 256:
		teintes.append(couleur(o.g, v) if v == Oeuvres.NU or (o.g != "relief" and v < Donnees.art.palette.size()) else Color(str(Donnees.art.genres[o.g].fond)).darkened(minf(0.13 * v, 0.9)))
	var trame := Color(str(Donnees.art.genres[o.g].fond)).darkened(0.05)
	if not px.is_empty():
		for y in h:
			for x in w:
				var v := px[y * w + x]
				img.set_pixel(x, y, trame if v == Oeuvres.NU and (x + y) % 2 == 0 else teintes[v])
	img.generate_mipmaps()
	return img


static func texture(id: String, o: Dictionary) -> ImageTexture:
	if not _textures.has(id):
		_textures[id] = ImageTexture.create_from_image(image(o))
	return _textures[id]


static func _matiere(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	return m


static func _boites(l: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for b in l:
		Formes._prim(st, Formes._boite(b[0]), Transform3D(Basis(), b[1]), b[2], 0.02)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Formes.materiau()
	return mi


## L'œuvre accrochée : le dos contre le mur en z = 0, la face vers +z, centrée.
static func au_mur(id: String, o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := Oeuvres.taille(o)
	if o.g == "relief":
		n.add_child(relief(id, o))
		return n
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = t
	q.material = _matiere(texture(id, o))
	face.mesh = q
	face.position.z = 0.02 if o.g == "tableau" else 0.015
	n.add_child(face)
	if o.g == "tableau":
		# un cadre, d'autant plus large que la toile est grande
		var c := clampf(0.025 + t.y * 0.028, 0.03, 0.09)
		var bois := Color("5a3d26")
		n.add_child(_boites([[Vector3(t.x + c * 2.0, c, 0.045), Vector3(0, t.y * 0.5 + c * 0.5, 0.012), bois], [Vector3(t.x + c * 2.0, c, 0.045), Vector3(0, -t.y * 0.5 - c * 0.5, 0.012), bois.darkened(0.12)],
			[Vector3(c, t.y, 0.045), Vector3(-t.x * 0.5 - c * 0.5, 0, 0.012), bois.lightened(0.05)], [Vector3(c, t.y, 0.045), Vector3(t.x * 0.5 + c * 0.5, 0, 0.012), bois.lightened(0.05)]]))
	else:
		n.add_child(_boites([[Vector3(t.x + 0.16, 0.035, 0.035), Vector3(0, t.y * 0.5 + 0.015, 0.02), Color("6b4a2e")]]))
		n.add_child(_franges(t, false))
	return n


## Un tapis au sol, à plat.
static func au_sol(id: String, o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var t := Oeuvres.taille(o)
	var face := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = t
	q.material = _matiere(texture(id, o))
	face.mesh = q
	face.rotation.x = -PI / 2.0
	face.position.y = 0.022
	n.add_child(face)
	var f := _franges(t, true)
	f.rotation.x = -PI / 2.0
	f.position.y = 0.012
	n.add_child(f)
	return n


static func _franges(t: Vector2, deux_bouts: bool) -> MeshInstance3D:
	var l := []
	var n := clampi(roundi(t.x / 0.07), 6, 48)
	for k in n:
		var x := -t.x * 0.5 + t.x * (k + 0.5) / n
		l.append([Vector3(0.022, 0.09, 0.006), Vector3(x, -t.y * 0.5 - 0.045, 0.004), Color("d9c9a0")])
		if deux_bouts:
			l.append([Vector3(0.022, 0.09, 0.006), Vector3(x, t.y * 0.5 + 0.045, 0.004), Color("d9c9a0")])
	return _boites(l)


## Une plaque de pierre creusée : chaque point a sa profondeur ; au dernier cran, elle est percée de part en part.
static func relief(id: String, o: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = Formes.materiau()
	if not _reliefs.has(id):
		_reliefs[id] = _plaque(o)
	mi.mesh = _reliefs[id]
	return mi


static func _plaque(o: Dictionary) -> ArrayMesh:
	var G: Dictionary = Donnees.art.genres.relief
	var w := int(o.w)
	var h := int(o.h)
	var c := float(G.cm_par_point) / 100.0
	var cran := float(G.cm_par_cran) / 100.0
	var perce := int(G.percer)
	var ep := cran * perce + 0.01
	var px := Oeuvres.lire(str(o.px), w, h)
	if px.is_empty():
		px = Oeuvres.vide(w, h)
	var fond := Color(str(G.fond))
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var cl := PackedColorArray()
	var quad := func(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, n: Vector3, coul: Color) -> void:
		for q in [a, b, cc, a, cc, d]:
			v.append(q)
			nm.append(n)
			cl.append(coul)
	var prof := func(x: int, y: int) -> int:
		if x < 0 or y < 0 or x >= w or y >= h:
			return perce
		var k := px[y * w + x]
		return 0 if k == Oeuvres.NU else mini(k, perce)
	var X := func(x: int) -> float: return (x - w * 0.5) * c
	var Y := func(y: int) -> float: return (h * 0.5 - y) * c
	var Z := func(d: int) -> float: return 0.0 if d >= perce else ep - d * cran
	for y in h:
		var x := 0
		while x < w:
			# les points voisins de même profondeur se dessinent d'un seul tenant
			var d: int = prof.call(x, y)
			var x1 := x + 1
			while x1 < w and prof.call(x1, y) == d:
				x1 += 1
			if d < perce:
				var z: float = Z.call(d)
				quad.call(Vector3(X.call(x), Y.call(y), z), Vector3(X.call(x1), Y.call(y), z), Vector3(X.call(x1), Y.call(y + 1), z), Vector3(X.call(x), Y.call(y + 1), z), Vector3.BACK,
					fond.darkened(0.07 * d + 0.025 * float((x * 7 + y * 13) % 3)))
			x = x1
	# les flancs : entre deux profondeurs différentes
	for y in h + 1:
		var x := 0
		while x < w:
			var d0: int = prof.call(x, y - 1)
			var d1: int = prof.call(x, y)
			var x1 := x + 1
			while x1 < w and prof.call(x1, y - 1) == d0 and prof.call(x1, y) == d1:
				x1 += 1
			if d0 != d1:
				var za: float = Z.call(mini(d0, d1))
				var zb: float = Z.call(maxi(d0, d1))
				if d0 < d1:          # le dessus est plus haut : sa face regarde vers le bas
					quad.call(Vector3(X.call(x), Y.call(y), za), Vector3(X.call(x1), Y.call(y), za), Vector3(X.call(x1), Y.call(y), zb), Vector3(X.call(x), Y.call(y), zb), Vector3.DOWN, fond.darkened(0.3))
				else:
					quad.call(Vector3(X.call(x), Y.call(y), zb), Vector3(X.call(x1), Y.call(y), zb), Vector3(X.call(x1), Y.call(y), za), Vector3(X.call(x), Y.call(y), za), Vector3.UP, fond.lightened(0.08))
			x = x1
	for x in w + 1:
		var y := 0
		while y < h:
			var d0: int = prof.call(x - 1, y)
			var d1: int = prof.call(x, y)
			var y1 := y + 1
			while y1 < h and prof.call(x - 1, y1) == d0 and prof.call(x, y1) == d1:
				y1 += 1
			if d0 != d1:
				var za: float = Z.call(mini(d0, d1))
				var zb: float = Z.call(maxi(d0, d1))
				if d0 < d1:          # la gauche est plus haute : sa face regarde à droite
					quad.call(Vector3(X.call(x), Y.call(y), za), Vector3(X.call(x), Y.call(y), zb), Vector3(X.call(x), Y.call(y1), zb), Vector3(X.call(x), Y.call(y1), za), Vector3.RIGHT, fond.darkened(0.16))
				else:
					quad.call(Vector3(X.call(x), Y.call(y), zb), Vector3(X.call(x), Y.call(y), za), Vector3(X.call(x), Y.call(y1), za), Vector3(X.call(x), Y.call(y1), zb), Vector3.LEFT, fond.darkened(0.05))
			y = y1
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nm
	a[Mesh.ARRAY_COLOR] = cl
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## La toile posée sur un chevalet.
static func sur_chevalet(id: String, o: Dictionary) -> Node3D:
	var n := au_mur(id, o)
	var t := Oeuvres.taille(o)
	var f := minf(1.0, 1.05 / t.y)
	n.scale = Vector3.ONE * f
	n.rotation.x = -0.16
	n.position = Vector3(0, 0.78 + t.y * f * 0.5, 0.12)
	return n
