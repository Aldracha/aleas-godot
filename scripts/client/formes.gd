class_name Formes
extends RefCounted
## Modèles low-poly provisoires, fabriqués par code (arbres, rochers, buissons, feu, abri, huttes).
## Ils seront remplacés par les modèles Blender ; seul le nom (le « type ») compte pour le reste du jeu.

static var _cache := {}
static var _materiau: StandardMaterial3D


static func mesh(type: String) -> Mesh:
	if _cache.has(type):
		return _cache[type]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)          # facettes nettes (style low-poly)
	match type:
		"pin":
			_prim(st, _cyl(0.18, 0.28, 2.6, 6), Transform3D(Basis(), Vector3(0, 1.3, 0)), Color("5b4030"))
			for k in 4:
				var h := 2.2 + k * 1.55
				var r := 2.0 - k * 0.42
				_prim(st, _cyl(0.0, r, 2.3, 7), Transform3D(Basis(Vector3.UP, k * 0.5), Vector3(0, h + 1.0, 0)),
					Color("2f5a33").lightened(k * 0.05))
		"chene":
			_prim(st, _cyl(0.28, 0.42, 3.0, 6), Transform3D(Basis(), Vector3(0, 1.5, 0)), Color("5e4632"))
			for b in [[Vector3(0, 4.4, 0), 2.3], [Vector3(1.1, 3.9, 0.4), 1.6], [Vector3(-1.0, 4.0, -0.5), 1.7], [Vector3(0.2, 5.3, -0.3), 1.5]]:
				_prim(st, _boule(b[1], 7, 4), Transform3D(Basis(), b[0]), Color("4a7a36").darkened(randf() * 0.08), 0.18)
		"rocher":
			_prim(st, _boule(1.0, 7, 4), Transform3D(Basis().scaled(Vector3(1.3, 0.8, 1.0)), Vector3(0, 0.45, 0)), Color("8a8780"), 0.28)
			_prim(st, _boule(0.55, 6, 3), Transform3D(Basis(), Vector3(0.9, 0.25, 0.5)), Color("7d7a73"), 0.2)
		"buisson_baies":
			for b in [[Vector3(0, 0.55, 0), 0.75], [Vector3(0.5, 0.4, 0.3), 0.55], [Vector3(-0.45, 0.45, -0.2), 0.6]]:
				_prim(st, _boule(b[1], 6, 3), Transform3D(Basis(), b[0]), Color("3d6b30"), 0.12)
		"baies":
			for k in 9:
				var a := k * 2.1
				var p := Vector3(cos(a) * (0.45 + 0.2 * (k % 3)), 0.55 + 0.25 * sin(k * 1.7), sin(a) * (0.45 + 0.2 * (k % 3)))
				_prim(st, _boite(Vector3.ONE * 0.13), Transform3D(Basis(), p), Color("b3203f"))
		"souche":
			_prim(st, _cyl(0.32, 0.4, 0.5, 6), Transform3D(Basis(), Vector3(0, 0.25, 0)), Color("6b4f38"))
			_prim(st, _cyl(0.3, 0.3, 0.02, 6), Transform3D(Basis(), Vector3(0, 0.51, 0)), Color("c9a77a"))
		"feu_de_camp":
			for k in 8:
				var a := TAU * k / 8.0
				_prim(st, _boule(0.2, 5, 3), Transform3D(Basis(), Vector3(cos(a) * 0.7, 0.1, sin(a) * 0.7)), Color("85827a"), 0.2)
			for k in 4:
				_prim(st, _cyl(0.06, 0.08, 1.1, 5), Transform3D(Basis(Vector3.UP, k * 0.8) * Basis(Vector3.RIGHT, 1.1), Vector3(0, 0.25, 0)), Color("4a3524"))
		"abri":
			# appentis de branches : deux montants, une poutre, un toit incliné
			for x in [-1.4, 1.4]:
				_prim(st, _cyl(0.07, 0.09, 2.0, 5), Transform3D(Basis(), Vector3(x, 1.0, 0.9)), Color("5a4331"))
			_prim(st, _cyl(0.07, 0.07, 3.0, 5), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0, 1.95, 0.9)), Color("5a4331"))
			_prim(st, _boite(Vector3(3.2, 0.12, 2.4)), Transform3D(Basis(Vector3.RIGHT, -0.62), Vector3(0, 1.25, -0.05)), Color("6f6a3c"))
			_prim(st, _boite(Vector3(2.6, 0.05, 1.6)), Transform3D(Basis(), Vector3(0, 0.03, 0.2)), Color("8a7a4a"))
		"hutte":
			_prim(st, _cyl(2.2, 2.4, 2.0, 8), Transform3D(Basis(), Vector3(0, 1.0, 0)), Color("8c7458"))
			_prim(st, _cyl(0.0, 3.1, 2.4, 8), Transform3D(Basis(), Vector3(0, 3.2, 0)), Color("b59a5a"))
			_prim(st, _boite(Vector3(0.9, 1.5, 0.2)), Transform3D(Basis(), Vector3(0, 0.75, 2.3)), Color("3b2a1d"))
		"cabane":
			# cabane en rondins : murs, toit à deux pans, porte, cheminée de pierre
			for z in [-2.2, 2.2]:
				_prim(st, _boite(Vector3(5.2, 2.3, 0.35)), Transform3D(Basis(), Vector3(0, 1.15, z)), Color("7a5a3c"))
			for x in [-2.45, 2.45]:
				_prim(st, _boite(Vector3(0.35, 2.3, 4.6)), Transform3D(Basis(), Vector3(x, 1.15, 0)), Color("74553a"))
			for k in 2:
				var sgn := 1.0 if k == 0 else -1.0
				_prim(st, _boite(Vector3(5.8, 0.18, 3.3)), Transform3D(Basis(Vector3.RIGHT, sgn * 0.62), Vector3(0, 3.05, sgn * 1.25)), Color("8a6a42"))
			_prim(st, _boite(Vector3(4.6, 1.3, 0.3)), Transform3D(Basis(), Vector3(0, 2.75, 2.2)), Color("74553a"))
			_prim(st, _boite(Vector3(4.6, 1.3, 0.3)), Transform3D(Basis(), Vector3(0, 2.75, -2.2)), Color("74553a"))
			_prim(st, _boite(Vector3(1.0, 1.7, 0.1)), Transform3D(Basis(), Vector3(0, 0.85, 2.4)), Color("3b2a1d"))
			_prim(st, _boite(Vector3(0.8, 4.2, 0.8)), Transform3D(Basis(), Vector3(-2.0, 2.1, -1.4)), Color("8d8a82"))
		"atelier":
			for p in [Vector3(-2.1, 1.3, -1.6), Vector3(2.1, 1.3, -1.6), Vector3(-2.1, 1.3, 1.6), Vector3(2.1, 1.3, 1.6)]:
				_prim(st, _cyl(0.12, 0.14, 2.6, 6), Transform3D(Basis(), p), Color("5a4331"))
			_prim(st, _boite(Vector3(5.0, 0.15, 4.0)), Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 2.65, 0)), Color("8a7a4a"))
			_prim(st, _boite(Vector3(2.4, 0.12, 0.9)), Transform3D(Basis(), Vector3(0, 0.9, -0.8)), Color("9a7650"))
			for x in [-1.0, 1.0]:
				_prim(st, _boite(Vector3(0.12, 0.85, 0.8)), Transform3D(Basis(), Vector3(x, 0.43, -0.8)), Color("6b4f38"))
			_prim(st, _cyl(0.35, 0.35, 0.5, 8), Transform3D(Basis(), Vector3(1.5, 0.25, 0.9)), Color("6b4f38"))
		"reserve":
			_prim(st, _boite(Vector3(2.2, 1.6, 1.6)), Transform3D(Basis(), Vector3(0, 0.8, 0)), Color("7a5a3c"))
			_prim(st, _boite(Vector3(2.5, 0.12, 2.0)), Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.72, 0)), Color("6f6a3c"))
			_prim(st, _boite(Vector3(0.9, 1.2, 0.08)), Transform3D(Basis(), Vector3(0, 0.6, 0.82)), Color("3b2a1d"))
			for x in [-1.6, 1.6]:
				_prim(st, _cyl(0.32, 0.36, 0.8, 8), Transform3D(Basis(), Vector3(x, 0.4, 0.3)), Color("8a6440"))
		"etal":
			for p in [Vector3(-1.3, 1.1, -0.7), Vector3(1.3, 1.1, -0.7), Vector3(-1.3, 1.1, 0.7), Vector3(1.3, 1.1, 0.7)]:
				_prim(st, _cyl(0.07, 0.08, 2.2, 5), Transform3D(Basis(), p), Color("5a4331"))
			_prim(st, _boite(Vector3(3.0, 0.1, 1.8)), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 2.25, 0)), Color("b04a3a"))
			_prim(st, _boite(Vector3(2.8, 0.8, 0.9)), Transform3D(Basis(), Vector3(0, 0.4, 0.5)), Color("8a6440"))
			for k in 5:
				_prim(st, _boule(0.18, 5, 3), Transform3D(Basis(), Vector3(-1.0 + k * 0.5, 0.9, 0.5)), [Color("b3203f"), Color("c9a040"), Color("6a8a3a")][k % 3])
		"panneau":
			for x in [-0.8, 0.8]:
				_prim(st, _cyl(0.07, 0.08, 2.0, 5), Transform3D(Basis(), Vector3(x, 1.0, 0)), Color("5a4331"))
			_prim(st, _boite(Vector3(1.9, 1.1, 0.08)), Transform3D(Basis(), Vector3(0, 1.45, 0)), Color("9a7650"))
			for k in 3:
				_prim(st, _boite(Vector3(0.45, 0.55, 0.02)), Transform3D(Basis(), Vector3(-0.55 + k * 0.55, 1.45, 0.05)), Color("e8e0c8"))
		_:
			_prim(st, _boite(Vector3.ONE), Transform3D(), Color.MAGENTA)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, materiau())
	_cache[type] = m
	return m


static func materiau() -> StandardMaterial3D:
	if _materiau == null:
		_materiau = StandardMaterial3D.new()
		_materiau.vertex_color_use_as_albedo = true
		_materiau.vertex_color_is_srgb = true
		_materiau.roughness = 0.95
	return _materiau


static func _cyl(haut: float, bas: float, h: float, cotes: int) -> PrimitiveMesh:
	var c := CylinderMesh.new()
	c.top_radius = haut
	c.bottom_radius = bas
	c.height = h
	c.radial_segments = cotes
	c.rings = 1
	return c


static func _boule(r: float, seg: int, anneaux: int) -> PrimitiveMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = anneaux
	return s


static func _boite(taille: Vector3) -> PrimitiveMesh:
	var b := BoxMesh.new()
	b.size = taille
	return b


## Ajoute une primitive (avec déformation optionnelle, fonction de la position : pas de trous entre facettes).
static func _prim(st: SurfaceTool, prim: PrimitiveMesh, tr: Transform3D, couleur: Color, bosses := 0.0) -> void:
	var a := prim.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in idx:
		var p: Vector3 = v[i]
		if bosses > 0.0:
			var n := sin(p.x * 5.1 + p.y * 3.3) * cos(p.z * 4.7 - p.y * 2.1)
			p *= 1.0 + n * bosses
		var c := couleur.darkened(0.12 * (0.5 + 0.5 * sin(p.y * 9.0 + p.x * 3.0)))
		st.set_color(c)
		st.add_vertex(tr * p)
