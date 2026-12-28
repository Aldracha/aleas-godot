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
		"etabli":
			_prim(st, _boite(Vector3(1.8, 0.12, 0.7)), Transform3D(Basis(), Vector3(0, 0.85, 0)), Color("9a7650"))
			for x in [-0.75, 0.75]:
				for z in [-0.25, 0.25]:
					_prim(st, _boite(Vector3(0.1, 0.8, 0.1)), Transform3D(Basis(), Vector3(x, 0.4, z)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.5, 0.06, 0.25)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.4, 0.95, 0.05)), Color("c9a77a"))
			_prim(st, _boite(Vector3(0.06, 0.06, 0.4)), Transform3D(Basis(Vector3.UP, -0.6), Vector3(-0.4, 0.94, 0.0)), Color("707070"))
		"billot":
			_prim(st, _cyl(0.38, 0.42, 0.75, 8), Transform3D(Basis(), Vector3(0, 0.37, 0)), Color("7a5a3c"))
			_prim(st, _cyl(0.36, 0.36, 0.02, 8), Transform3D(Basis(), Vector3(0, 0.76, 0)), Color("c9a77a"))
			for k in 3:
				_prim(st, _boule(0.16, 5, 3), Transform3D(Basis(), Vector3(-0.15 + k * 0.15, 0.82, 0.05 * k)), Color("8a8780"), 0.2)
			_prim(st, _boule(0.3, 6, 3), Transform3D(Basis(), Vector3(0.75, 0.18, 0.2)), Color("8a8780"), 0.25)
		"metier_tisser":
			for x in [-0.8, 0.8]:
				_prim(st, _boite(Vector3(0.1, 1.5, 0.1)), Transform3D(Basis(), Vector3(x, 0.75, -0.3)), Color("6b4f38"))
				_prim(st, _boite(Vector3(0.1, 0.8, 0.1)), Transform3D(Basis(), Vector3(x, 0.4, 0.4)), Color("6b4f38"))
			_prim(st, _boite(Vector3(1.7, 0.1, 0.1)), Transform3D(Basis(), Vector3(0, 1.45, -0.3)), Color("6b4f38"))
			_prim(st, _boite(Vector3(1.7, 0.1, 0.1)), Transform3D(Basis(), Vector3(0, 0.8, 0.4)), Color("6b4f38"))
			_prim(st, _boite(Vector3(1.4, 0.9, 0.02)), Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 1.0, 0.05)), Color("d8cfa8"))
		"lit":
			_prim(st, _boite(Vector3(1.0, 0.3, 2.0)), Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("7a5a3c"))
			_prim(st, _boite(Vector3(0.9, 0.15, 1.85)), Transform3D(Basis(), Vector3(0, 0.37, 0)), Color("c8b070"))
			_prim(st, _boite(Vector3(0.6, 0.12, 0.35)), Transform3D(Basis(), Vector3(0, 0.5, -0.7)), Color("e0d8c0"))
		"boite_aux_lettres":
			_prim(st, _boite(Vector3(0.12, 1.1, 0.12)), Transform3D(Basis(), Vector3(0, 0.55, 0)), Color("5a3d26"))
			_prim(st, _boite(Vector3(0.5, 0.36, 0.34)), Transform3D(Basis(), Vector3(0, 1.25, 0)), Color("7a5636"))
			_prim(st, _boite(Vector3(0.58, 0.05, 0.42)), Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, 1.45, 0)), Color("4a3b36"))
			_prim(st, _boite(Vector3(0.3, 0.03, 0.02)), Transform3D(Basis(), Vector3(0, 1.3, 0.175)), Color("1f1a15"))
			_prim(st, _boite(Vector3(0.03, 0.22, 0.03)), Transform3D(Basis(), Vector3(0.27, 1.38, 0.05)), Color("5a5a5a"))
			_prim(st, _boite(Vector3(0.02, 0.09, 0.14)), Transform3D(Basis(), Vector3(0.28, 1.45, 0.11)), Color("b02a26"))
		"coffre":
			_prim(st, _boite(Vector3(1.0, 0.55, 0.6)), Transform3D(Basis(), Vector3(0, 0.28, 0)), Color("7a5a3c"))
			_prim(st, _boite(Vector3(1.04, 0.14, 0.64)), Transform3D(Basis(), Vector3(0, 0.6, 0)), Color("8a6440"))
			_prim(st, _boite(Vector3(0.14, 0.16, 0.04)), Transform3D(Basis(), Vector3(0, 0.45, 0.31)), Color("5a5a5a"))
		"table":
			_prim(st, _boite(Vector3(1.6, 0.1, 0.9)), Transform3D(Basis(), Vector3(0, 0.8, 0)), Color("9a7650"))
			for x in [-0.7, 0.7]:
				for z in [-0.35, 0.35]:
					_prim(st, _boite(Vector3(0.09, 0.78, 0.09)), Transform3D(Basis(), Vector3(x, 0.39, z)), Color("6b4f38"))
		"tabouret":
			_prim(st, _cyl(0.22, 0.22, 0.07, 8), Transform3D(Basis(), Vector3(0, 0.47, 0)), Color("9a7650"))
			for k in 3:
				var a := TAU * k / 3.0
				_prim(st, _cyl(0.03, 0.04, 0.46, 5), Transform3D(Basis(), Vector3(cos(a) * 0.14, 0.23, sin(a) * 0.14)), Color("6b4f38"))
		"outil_hache":
			_prim(st, _boite(Vector3(0.05, 0.6, 0.05)), Transform3D(Basis(), Vector3(0, 0.3, 0)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.05, 0.16, 0.22)), Transform3D(Basis(), Vector3(0, 0.55, 0.1)), Color("8a8780"))
		"outil_pioche":
			_prim(st, _boite(Vector3(0.05, 0.65, 0.05)), Transform3D(Basis(), Vector3(0, 0.32, 0)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.05, 0.07, 0.5)), Transform3D(Basis(), Vector3(0, 0.62, 0)), Color("8a8780"))
		"outil_faucille":
			_prim(st, _boite(Vector3(0.05, 0.3, 0.05)), Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.03, 0.05, 0.32)), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0.36, 0.12)), Color("a0a0a0"))
		"outil_scie":
			_prim(st, _boite(Vector3(0.05, 0.15, 0.06)), Transform3D(Basis(), Vector3(0, 0.07, 0)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.02, 0.12, 0.55)), Transform3D(Basis(), Vector3(0, 0.12, 0.3)), Color("a8a8a8"))
		"outil_seau":
			_prim(st, _cyl(0.17, 0.14, 0.3, 8), Transform3D(Basis(), Vector3(0, 0.02, 0.08)), Color("8a6440"))
		"outil_gourdin":
			_prim(st, _cyl(0.06, 0.035, 0.7, 6), Transform3D(Basis(), Vector3(0, 0.35, 0)), Color("6e4b2e"))
			_prim(st, _boule(0.08, 6, 3), Transform3D(Basis(), Vector3(0, 0.68, 0)), Color("5e3f27"), 0.2)
		"outil_lance":
			_prim(st, _cyl(0.025, 0.025, 1.7, 6), Transform3D(Basis(), Vector3(0, 0.55, 0)), Color("7a5636"))
			_prim(st, _cyl(0.0, 0.05, 0.25, 4), Transform3D(Basis(), Vector3(0, 1.5, 0)), Color("e8dfcc"))
		"outil_epee":
			_prim(st, _boite(Vector3(0.04, 0.16, 0.04)), Transform3D(Basis(), Vector3(0, 0.08, 0)), Color("4a3424"))
			_prim(st, _boite(Vector3(0.05, 0.04, 0.24)), Transform3D(Basis(), Vector3(0, 0.18, 0)), Color("8a7a50"))
			_prim(st, _boite(Vector3(0.025, 0.7, 0.07)), Transform3D(Basis(), Vector3(0, 0.55, 0)), Color("c8cdd2"))
		"outil_couteau":
			_prim(st, _boite(Vector3(0.04, 0.12, 0.04)), Transform3D(Basis(), Vector3(0, 0.06, 0)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.02, 0.2, 0.05)), Transform3D(Basis(), Vector3(0, 0.22, 0)), Color("b0b0b0"))
		"table_architecte":
			# table à dessin inclinée, parchemin, règle, et un tabouret
			for p in [Vector3(-0.65, 0.45, -0.35), Vector3(0.65, 0.45, -0.35), Vector3(-0.65, 0.55, 0.35), Vector3(0.65, 0.55, 0.35)]:
				_prim(st, _boite(Vector3(0.08, p.y * 2.0, 0.08)), Transform3D(Basis(), p), Color("5e4430"))
			_prim(st, _boite(Vector3(1.5, 0.06, 0.9)), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 1.0, 0)), Color("9a7650"))
			_prim(st, _boite(Vector3(0.9, 0.012, 0.6)), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 1.04, 0)), Color("e8dcc0"))
			_prim(st, _boite(Vector3(0.7, 0.02, 0.04)), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0.1, 1.06, 0.1)), Color("3b2a1d"))
			_prim(st, _cyl(0.2, 0.2, 0.5, 8), Transform3D(Basis(), Vector3(0, 0.25, 0.95)), Color("6b4f38"))
		"borne":
			_prim(st, _boite(Vector3(0.18, 0.9, 0.18)), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("8a7a5a"))
			_prim(st, _boite(Vector3(0.24, 0.1, 0.24)), Transform3D(Basis(), Vector3(0, 0.92, 0)), Color("c8b880"))
		"brouette":
			# roue devant (+Z), poignées derrière (−Z)
			_prim(st, _cyl(0.24, 0.24, 0.07, 12), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.24, 0.62)), Color("6e4b2e"))
			_prim(st, _cyl(0.06, 0.06, 0.12, 6), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.24, 0.62)), Color("3a3a3e"))
			for x in [-0.27, 0.27]:
				_prim(st, _boite(Vector3(0.06, 0.06, 1.75)), Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(x, 0.42, -0.18)), Color("8a6440"))
				_prim(st, _boite(Vector3(0.05, 0.36, 0.05)), Transform3D(Basis(), Vector3(x, 0.18, -0.42)), Color("6e4b2e"))
				_prim(st, _boite(Vector3(0.05, 0.32, 0.95)), Transform3D(Basis(Vector3.BACK, 0.25 * signf(x)), Vector3(x * 1.2, 0.66, 0.05)), Color("a07a4c"))
			_prim(st, _boite(Vector3(0.6, 0.05, 0.9)), Transform3D(Basis(), Vector3(0, 0.5, 0.05)), Color("a07a4c"))
			_prim(st, _boite(Vector3(0.68, 0.36, 0.05)), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.68, 0.55)), Color("956f44"))
		"charrette":
			# caisse sur deux grandes roues ; brancards vers +Z (on la tire)
			for x in [-0.72, 0.72]:
				_prim(st, _cyl(0.48, 0.48, 0.07, 14), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.48, -0.1)), Color("6e4b2e"))
				_prim(st, _cyl(0.4, 0.4, 0.075, 14), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.48, -0.1)), Color("a8845a"))
				for k in 4:
					_prim(st, _boite(Vector3(0.08, 0.86, 0.05)), Transform3D(Basis(Vector3.RIGHT, k * PI / 4.0), Vector3(x, 0.48, -0.1)), Color("6e4b2e"))
				_prim(st, _boite(Vector3(0.05, 0.42, 1.7)), Transform3D(Basis(), Vector3(x * 0.82, 0.86, -0.1)), Color("a07a4c"))
				_prim(st, _boite(Vector3(0.06, 0.06, 1.5)), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x * 0.5, 0.78, 1.4)), Color("8a6440"))
			_prim(st, _boite(Vector3(1.15, 0.06, 1.7)), Transform3D(Basis(), Vector3(0, 0.66, -0.1)), Color("956f44"))
			for z in [-0.95, 0.75]:
				_prim(st, _boite(Vector3(1.18, 0.36, 0.05)), Transform3D(Basis(), Vector3(0, 0.84, z)), Color("8f6a40"))
			_prim(st, _cyl(0.05, 0.05, 1.5, 6), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.48, -0.1)), Color("3a3a3e"))
			_prim(st, _boite(Vector3(0.8, 0.05, 0.05)), Transform3D(Basis(), Vector3(0, 0.88, 2.1)), Color("8a6440"))
		"ballot":
			_prim(st, _boule(0.3, 7, 4), Transform3D(Basis().scaled(Vector3(1.1, 0.75, 1.0)), Vector3(0, 0.2, 0)), Color("b09a72"), 0.12)
			_prim(st, _boule(0.09, 5, 3), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("8a744e"), 0.1)
			_prim(st, _cyl(0.07, 0.07, 0.04, 7), Transform3D(Basis(), Vector3(0, 0.39, 0)), Color("6b4f30"))
		"borne_pierre":
			_prim(st, _boite(Vector3(0.26, 0.55, 0.26)), Transform3D(Basis(), Vector3(0, 0.2, 0)), Color("a8a49a"))
			_prim(st, _boite(Vector3(0.2, 0.1, 0.2)), Transform3D(Basis(), Vector3(0, 0.5, 0)), Color("c4c0b4"))
			_prim(st, _boite(Vector3(0.27, 0.07, 0.27)), Transform3D(Basis(), Vector3(0, 0.36, 0)), Color("a04a34"))
		"panneau_vente":
			_prim(st, _cyl(0.05, 0.07, 1.7, 5), Transform3D(Basis(), Vector3(0, 0.8, -0.03)), Color("5a4331"))
			_prim(st, _boite(Vector3(1.05, 0.72, 0.05)), Transform3D(Basis(), Vector3(0, 1.24, 0.015)), Color("d8c49a"))
			for y in [0.88, 1.6]:
				_prim(st, _boite(Vector3(1.13, 0.05, 0.08)), Transform3D(Basis(), Vector3(0, y, 0.015)), Color("6e4b2e"))
		"enseigne":
			_prim(st, _boite(Vector3(1.35, 0.05, 0.05)), Transform3D(Basis(), Vector3(0, 0.36, 0)), Color("3a3a3e"))
			for x in [-0.4, 0.4]:
				_prim(st, _boite(Vector3(0.02, 0.12, 0.02)), Transform3D(Basis(), Vector3(x, 0.29, 0)), Color("3a3a3e"))
			_prim(st, _boite(Vector3(1.05, 0.46, 0.06)), Transform3D(Basis(), Vector3(0, 0, 0)), Color("5a3a24"))
			_prim(st, _boite(Vector3(0.97, 0.38, 0.075)), Transform3D(Basis(), Vector3(0, 0, 0)), Color("6e2f28"))
		"lutrin_registre":
			_prim(st, _boite(Vector3(0.55, 0.08, 0.45)), Transform3D(Basis(), Vector3(0, 0.04, 0)), Color("5a4331"))
			_prim(st, _cyl(0.06, 0.09, 1.0, 6), Transform3D(Basis(), Vector3(0, 0.55, 0)), Color("6e4b2e"))
			_prim(st, _boite(Vector3(0.75, 0.05, 0.55)), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 1.1, 0)), Color("7d5836"))
			for x in [-0.17, 0.17]:
				_prim(st, _boite(Vector3(0.33, 0.05, 0.44)), Transform3D(Basis(Vector3.RIGHT, 0.45) * Basis(Vector3.BACK, 0.08 * signf(x)), Vector3(x, 1.15, 0.01)), Color("efe6cc"))
				for k in 5:
					_prim(st, _boite(Vector3(0.24, 0.006, 0.012)), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(x, 1.215 - k * 0.028, -0.10 + k * 0.058)), Color("4a3a2a"))
			_prim(st, _boite(Vector3(0.03, 0.03, 0.62)), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 1.16, 0.05)), Color("8a2a2a"))
			# la chaîne qui retient le registre : on ne l'emporte pas
			for k in 6:
				_prim(st, _boite(Vector3(0.03, 0.05, 0.015)), Transform3D(Basis(Vector3.UP, k * 1.2), Vector3(0.38, 1.0 - k * 0.13, 0.1 - k * 0.015)), Color("7a7a80"))
		"comptoir":
			_prim(st, _boite(Vector3(1.9, 0.9, 0.5)), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("7d5836"))
			_prim(st, _boite(Vector3(2.0, 0.08, 0.7)), Transform3D(Basis(), Vector3(0, 0.94, 0)), Color("a07a4c"))
			for x in [-0.63, 0.0, 0.63]:
				_prim(st, _boite(Vector3(0.52, 0.6, 0.04)), Transform3D(Basis(), Vector3(x, 0.45, 0.26)), Color("6b4a2c"))
			_prim(st, _boite(Vector3(0.3, 0.16, 0.22)), Transform3D(Basis(), Vector3(-0.7, 1.05, 0.0)), Color("5a4331"))
			_prim(st, _cyl(0.1, 0.13, 0.18, 8), Transform3D(Basis(), Vector3(0.6, 1.07, 0.05)), Color("b0683c"))
			_prim(st, _boule(0.12, 6, 4), Transform3D(Basis(), Vector3(0.25, 1.06, -0.05)), Color("c9a040"))
		"autel":
			_prim(st, _boite(Vector3(1.6, 0.9, 0.9)), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("9a968c"))
			_prim(st, _boite(Vector3(1.8, 0.12, 1.05)), Transform3D(Basis(), Vector3(0, 0.95, 0)), Color("b0aca0"))
			for x in [-0.6, 0.6]:
				_prim(st, _cyl(0.05, 0.05, 0.22, 6), Transform3D(Basis(), Vector3(x, 1.12, 0.2)), Color("efe6c8"))
			_prim(st, _cyl(0.25, 0.3, 0.12, 8), Transform3D(Basis(), Vector3(0, 1.07, 0)), Color("7a5a3c"))
			for k in 6:
				var a := TAU * k / 6.0
				_prim(st, _boule(0.22, 5, 3), Transform3D(Basis(), Vector3(cos(a) * 1.5, 0.12, sin(a) * 1.2)), Color("85827a"), 0.2)
		_:
			if type.begins_with("champ"):
				_champ(st, type)
			else:
				_prim(st, _boite(Vector3.ONE), Transform3D(), Color.MAGENTA)
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, materiau())
	_cache[type] = m
	return m


## Champ de 6 × 6 m : « champ » (friche), ou « champ_<stade>_<culture> » (stade 1 à 3).
static func _champ(st: SurfaceTool, type: String) -> void:
	_prim(st, _boite(Vector3(6.2, 0.12, 6.2)), Transform3D(Basis(), Vector3(0, 0.04, 0)), Color("5a4430"))
	for k in 7:
		_prim(st, _boite(Vector3(0.35, 0.1, 6.0)), Transform3D(Basis(), Vector3(-2.7 + k * 0.9, 0.12, 0)), Color("6a5038"))
	for x in [-3.15, 3.15]:
		for z in [-3.15, 0.0, 3.15]:
			_prim(st, _cyl(0.05, 0.06, 0.8, 5), Transform3D(Basis(), Vector3(x, 0.4, z)), Color("5a4331"))
	var parts := type.split("_")
	if parts.size() < 3:
		return
	var stade := int(parts[1])
	var culture := parts[2]
	var couleurs := {"seigle": [Color("6a9a40"), Color("c8a848")], "lin": [Color("5a9a58"), Color("7890d8")],
		"chou": [Color("5a8a48"), Color("8ab860")], "navet": [Color("5a9a48"), Color("b070a0")]}
	var c: Array = couleurs.get(culture, [Color("5a9a48"), Color("a0a040")])
	var h: float = [0.0, 0.15, 0.4, 0.75][stade]
	for k in 7:
		for n in 6:
			var p := Vector3(-2.7 + k * 0.9, 0.18 + h * 0.5, -2.5 + n * 1.0)
			if culture in ["chou", "navet"]:
				_prim(st, _boule(0.12 + h * 0.35, 5, 3), Transform3D(Basis(), p), c[1] if stade == 3 else c[0], 0.15)
			else:
				_prim(st, _boite(Vector3(0.25, h + 0.05, 0.25)), Transform3D(Basis(), p), c[1] if stade == 3 else c[0])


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
