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
	if FormesMeubles.connait(type):
		FormesMeubles.dessiner(st, type)
	match type if not FormesMeubles.connait(type) else "":
		"":
			pass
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
		"filon_vide":
			for q in [[Vector3(0, 0.4, 0), 0.75, 0.0], [Vector3(0.62, 0.22, 0.28), 0.42, 1.0], [Vector3(-0.55, 0.25, 0.32), 0.46, 2.1], [Vector3(-0.1, 0.95, -0.12), 0.42, 3.3]]:
				_prim(st, _boule(q[1], 6, 3), Transform3D(Basis(Vector3.UP, q[2]), q[0]), Color("76726b").darkened(0.06 * q[2]), 0.26)
		"filon_cuivre", "filon_etain", "filon_fer", "filon_charbon", "filon_argent", "filon_or":
			var F: Dictionary = {"filon_cuivre": [Color("3f9a78"), Color("c0703a")], "filon_etain": [Color("a9adb8"), Color("5d6270")], "filon_fer": [Color("a0502e"), Color("6d3a2a")],
				"filon_charbon": [Color("1d1c20"), Color("2e2c32")], "filon_argent": [Color("dfe6ee"), Color("aab4c2")], "filon_or": [Color("e8b93a"), Color("c08a22")]}
			for k in 13:
				var a := k * 2.4
				var y := 0.15 + 0.095 * k
				var r := 0.82 * sqrt(maxf(0.08, 1.0 - pow(y / 1.45, 2.0)))
				var t := 0.13 + 0.07 * ((k * 7) % 4) / 3.0
				_prim(st, _boite(Vector3(t, t * 1.3, t * 0.9)), Transform3D(Basis(Vector3(0.3, 1, 0.5).normalized(), a * 1.7), Vector3(cos(a) * r, y, sin(a) * r)), F[type][k % 2], 0.05)
			for k in 4:
				# les veines
				var a := k * 1.7 + 0.4
				_prim(st, _boite(Vector3(0.07, 0.75, 0.1)), Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.5 - 0.3 * k), Vector3(cos(a) * 0.68, 0.55, sin(a) * 0.68)), F[type][0], 0.0)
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
		"branche":
			# bois mort : quelques branches cassées, à même le sol
			for q in [[Vector3(0.0, 0.05, 0.0), 0.2, 1.15, 0.045], [Vector3(0.12, 0.10, 0.1), 1.25, 0.8, 0.032], [Vector3(-0.18, 0.06, -0.14), -0.75, 0.62, 0.028]]:
				var b := Basis(Vector3.UP, q[1])
				_prim(st, _cyl(q[3] * 0.55, q[3], q[2], 5), Transform3D(b * Basis(Vector3.BACK, PI * 0.5 - 0.05), q[0]), Color("6e5138"), 0.006)
				_prim(st, _cyl(q[3] * 0.3, q[3] * 0.5, q[2] * 0.3, 4), Transform3D(b * Basis(Vector3.UP, 0.8) * Basis(Vector3.BACK, PI * 0.5 - 0.35), q[0] + b * Vector3(-q[2] * 0.22, 0.05, 0.09)), Color("5f4530"), 0.0)
				_prim(st, _cyl(q[3] * 0.98, q[3] * 0.98, 0.012, 5), Transform3D(b * Basis(Vector3.BACK, PI * 0.5 - 0.05), q[0] + b * Vector3(q[2] * 0.5, -0.02, 0)), Color("cfae80"), 0.0)
		"cailloux":
			for q in [[Vector3(0, 0.07, 0), 0.15, 0.0], [Vector3(0.24, 0.05, 0.08), 0.10, 1.2], [Vector3(-0.15, 0.05, 0.19), 0.11, 2.3], [Vector3(0.05, 0.04, -0.22), 0.085, 3.1], [Vector3(-0.24, 0.035, -0.07), 0.07, 4.4]]:
				_prim(st, _boule(q[1], 7, 4), Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3(1.15, 0.7, 0.95)), q[0]), Color("8f8c86").darkened(0.05 * q[2] * 0.5), q[1] * 0.22)
		"feu_de_camp":
			# un cercle de pierres, et des bûches dressées les unes contre les autres, noircies là où elles se touchent
			for k in 10:
				var a: float = TAU * k / 10.0 + [0.0, 0.07, -0.05, 0.04, -0.08][k % 5]
				var g: float = [0.19, 0.15, 0.21, 0.16, 0.18][k % 5]
				_prim(st, _boule(g, 7, 4), Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3(1.15, 0.78, 0.9)), Vector3(cos(a) * 0.66, g * 0.45, sin(a) * 0.66)), Color("85827a").darkened(0.06 * (k % 3)), g * 0.22)
			for k in 6:
				var a := TAU * k / 6.0 + 0.3 * (k % 2)
				var pied := Vector3(cos(a) * 0.40, 0.03, sin(a) * 0.40)
				var bout := Vector3(-cos(a) * 0.07, 0.50 + 0.05 * (k % 3), -sin(a) * 0.07)
				var axe := (bout - pied).normalized()
				var cote := axe.cross(Vector3.UP).normalized()
				var b := Basis(cote, axe, cote.cross(axe))
				var l := pied.distance_to(bout)
				var r: float = [0.055, 0.045, 0.062][k % 3]
				_prim(st, _cyl(r * 0.95, r, l * 0.45, 6), Transform3D(b, pied + axe * l * 0.225), Color("5a3f2a"), 0.006)
				_prim(st, _cyl(r * 0.72, r * 0.95, l * 0.55, 6), Transform3D(b, pied + axe * l * 0.725), Color("1d1713"), 0.006)
		"cheminee":
			# un foyer de pierre contre le mur (z = 0), sa poutre, sa hotte ; les bûches sont prêtes
			_prim(st, _boite(Vector3(1.6, 0.1, 1.0)), Transform3D(Basis(), Vector3(0, 0.04, 0.44)), Color("85827a"), 0.02)
			_prim(st, _boite(Vector3(1.2, 1.3, 0.14)), Transform3D(Basis(), Vector3(0, 0.66, 0.06)), Color("1b1714"))
			for x in [-1.0, 1.0]:
				_prim(st, _boite(Vector3(0.26, 1.12, 0.56)), Transform3D(Basis(), Vector3(x * 0.65, 0.62, 0.26)), Color("8f8b82"), 0.02)
				_prim(st, _boite(Vector3(0.34, 0.12, 0.66)), Transform3D(Basis(), Vector3(x * 0.65, 1.15, 0.28)), Color("a19d93"), 0.02)
				_prim(st, _boite(Vector3(0.02, 1.0, 0.5)), Transform3D(Basis(), Vector3(x * 0.515, 0.6, 0.25)), Color("241e1a"))
				_prim(st, _boite(Vector3(0.05, 0.2, 0.42)), Transform3D(Basis(), Vector3(x * 0.24, 0.16, 0.30)), Color("26221e"))          # chenets
			_prim(st, _boite(Vector3(1.72, 0.2, 0.68)), Transform3D(Basis(), Vector3(0, 1.30, 0.30)), Color("5a3f2a"))
			_prim(st, _tronc([-0.76, 0.76, 0.0, 0.60], [-0.40, 0.40, 0.0, 0.42], 1.40, 2.30), Transform3D(), Color("8f8b82"))
			_prim(st, _boite(Vector3(0.80, 0.71, 0.42)), Transform3D(Basis(), Vector3(0, 2.645, 0.21)), Color("8f8b82"))
			for q in [[-0.06, 0.24, 0.22, 0.10, 0.07], [0.05, 0.24, 0.38, -0.12, 0.062], [0.0, 0.35, 0.30, 0.5, 0.055]]:
				_prim(st, _cyl(q[4], q[4], 0.74, 7), Transform3D(Basis(Vector3.UP, q[3]) * Basis(Vector3.BACK, PI * 0.5), Vector3(q[0], q[1], q[2])), Color("2a1f18"), 0.006)
		"conduit":
			# le conduit d'une cheminée, sur un étage
			_prim(st, _boite(Vector3(0.80, 3.0, 0.42)), Transform3D(Basis(), Vector3(0, 1.5, 0.21)), Color("8f8b82"))
			_prim(st, _boite(Vector3(0.90, 0.16, 0.47)), Transform3D(Basis(), Vector3(0, 0.08, 0.235)), Color("a19d93"), 0.02)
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
		"chevalet":
			var cb := Color("7a5836")
			for sg in [-1.0, 1.0]:
				_prim(st, _boite(Vector3(0.05, 1.9, 0.05)), Transform3D(Basis(Vector3.BACK, sg * 0.13) * Basis(Vector3.RIGHT, -0.16), Vector3(sg * 0.24, 0.93, 0.0)), cb)
			_prim(st, _boite(Vector3(0.05, 1.8, 0.05)), Transform3D(Basis(Vector3.RIGHT, 0.36), Vector3(0, 0.86, -0.44)), cb.darkened(0.12))
			_prim(st, _boite(Vector3(0.85, 0.05, 0.13)), Transform3D(Basis(), Vector3(0, 0.75, 0.1)), cb.lightened(0.08))
			_prim(st, _boite(Vector3(0.36, 0.05, 0.05)), Transform3D(Basis(), Vector3(0, 1.55, -0.1)), cb)
			_prim(st, _cyl(0.05, 0.05, 0.09, 8), Transform3D(Basis(), Vector3(0.33, 0.82, 0.11)), Color("b8342a"))
			_prim(st, _cyl(0.05, 0.05, 0.09, 8), Transform3D(Basis(), Vector3(-0.33, 0.82, 0.11)), Color("2c4a86"))
		"tableau", "tapis", "relief":
			_prim(st, _boite(Vector3(0.001, 0.001, 0.001)), Transform3D(), Color("5a3d26"))     # le vrai modèle : OeuvresVisuel
		"boite_murale":
			# fixée au mur (dos en z = -0,14), sous un petit toit de planches
			_prim(st, _boite(Vector3(0.34, 0.42, 0.18)), Transform3D(Basis(), Vector3(0, 1.32, -0.03)), Color("7a5636"))
			_prim(st, _boite(Vector3(0.42, 0.04, 0.28)), Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(0, 1.57, -0.01)), Color("4a3b36"))
			_prim(st, _boite(Vector3(0.22, 0.03, 0.02)), Transform3D(Basis(), Vector3(0, 1.42, 0.065)), Color("1f1a15"))
			_prim(st, _boite(Vector3(0.24, 0.1, 0.015)), Transform3D(Basis(), Vector3(0, 1.24, 0.065)), Color("d8c79a"))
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
		"enseigne_barbier":
			# poteau à bandes rouges et blanches, plat à barbe et tablette
			for k in 9:
				_prim(st, _cyl(0.055, 0.055, 0.2, 8), Accessoires._t(0, 0.1 + k * 0.2, 0), Color("b23a34") if k % 2 == 0 else Color("e8e2d4"))
			_prim(st, _boule(0.09, 8, 5), Accessoires._t(0, 1.88, 0), Color("c9a24a"))
			_prim(st, _boite(Vector3(0.7, 0.05, 0.36)), Accessoires._t(0.45, 0.82, 0), Color("8a6440"))
			_prim(st, _boite(Vector3(0.05, 0.8, 0.3)), Accessoires._t(0.77, 0.4, 0), Color("6b4a2c"))
			_prim(st, _cyl(0.15, 0.1, 0.06, 10), Accessoires._t(0.55, 0.875, 0), Color("c9a24a"))
			_prim(st, _boite(Vector3(0.14, 0.012, 0.03)), Accessoires._t(0.28, 0.852, 0.08, Vector3(0, 0.5, 0)), Color("9aa0a6"))
			_prim(st, _boite(Vector3(0.03, 0.26, 0.2)), Accessoires._t(0.2, 0.98, -0.08), Color("9fb4bf"))
		"tabouret":
			_prim(st, _cyl(0.22, 0.22, 0.07, 8), Transform3D(Basis(), Vector3(0, 0.47, 0)), Color("9a7650"))
			for k in 3:
				var a := TAU * k / 3.0
				_prim(st, _cyl(0.03, 0.04, 0.46, 5), Transform3D(Basis(), Vector3(cos(a) * 0.14, 0.23, sin(a) * 0.14)), Color("6b4f38"))
		"os_au_sol":
			for k in 5:
				_prim(st, _cyl(0.018, 0.022, 0.34 - k * 0.03, 5), Transform3D(Basis(Vector3.UP, k * 1.3) * Basis(Vector3.RIGHT, PI / 2), Vector3(sin(k * 2.0) * 0.16, 0.03, cos(k * 2.6) * 0.2)), Color("d8d0bc"))
			_prim(st, _boule(0.09, 7, 5), Transform3D(Basis().scaled(Vector3(0.8, 0.8, 1.3)), Vector3(0.1, 0.08, 0.34)), Color("e0d8c4"), 0.05)
		"tombe":
			_prim(st, _boule(0.55, 9, 4), Transform3D(Basis().scaled(Vector3(0.75, 0.3, 1.6)), Vector3(0, 0.0, 0.1)), Color("5f4a34"), 0.08)
			_prim(st, _boite(Vector3(0.5, 0.75, 0.12)), Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.36, -0.95)), Color("8f897d"), 0.03)
			_prim(st, _cyl(0.25, 0.25, 0.12, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.05), Vector3(0, 0.73, -0.97)), Color("8f897d"))
			_prim(st, _boite(Vector3(0.26, 0.03, 0.14)), Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.6, -0.95)), Color("6a655b"))
		"torche_pied":
			_prim(st, _cyl(0.035, 0.05, 1.6, 6), Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(0, 0.78, 0)), Color("5e4430"))
			_prim(st, _cyl(0.075, 0.05, 0.2, 7), Transform3D(Basis(), Vector3(0, 1.52, 0.02)), Color("2e2620"))
			for k in 3:
				var a := TAU * k / 3.0
				_prim(st, _boule(0.09, 5, 3), Transform3D(Basis(), Vector3(cos(a) * 0.1, 0.05, sin(a) * 0.1)), Color("85827a"), 0.2)
		"lanterne":
			_prim(st, _boite(Vector3(0.1, 2.35, 0.1)), Transform3D(Basis(), Vector3(0, 1.15, 0)), Color("4e3a28"))
			_prim(st, _boite(Vector3(0.46, 0.06, 0.07)), Transform3D(Basis(), Vector3(0.2, 2.26, 0)), Color("4e3a28"))
			_prim(st, _boite(Vector3(0.05, 0.3, 0.05)), Transform3D(Basis(Vector3.BACK, 0.8), Vector3(0.12, 2.14, 0)), Color("4e3a28"))
			_prim(st, _boite(Vector3(0.2, 0.03, 0.2)), Transform3D(Basis(), Vector3(0.32, 1.88, 0)), Color("26221e"))
			_prim(st, _cyl(0.02, 0.16, 0.12, 4), Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0.32, 2.2, 0)), Color("26221e"))
			for x in [-0.085, 0.085]:
				for z in [-0.085, 0.085]:
					_prim(st, _boite(Vector3(0.02, 0.28, 0.02)), Transform3D(Basis(), Vector3(0.32 + x, 2.02, z)), Color("26221e"))
		"brasero":
			_prim(st, _cyl(0.42, 0.26, 0.4, 9), Transform3D(Basis(), Vector3(0, 0.62, 0)), Color("77726a"), 0.05)
			_prim(st, _cyl(0.2, 0.34, 0.45, 9), Transform3D(Basis(), Vector3(0, 0.2, 0)), Color("85807a"), 0.05)
			_prim(st, _cyl(0.36, 0.36, 0.04, 9), Transform3D(Basis(), Vector3(0, 0.82, 0)), Color("2a2320"))
			for k in 3:
				_prim(st, _cyl(0.04, 0.05, 0.55, 5), Transform3D(Basis(Vector3.UP, k * 1.05) * Basis(Vector3.RIGHT, 1.35), Vector3(0, 0.88, 0)), Color("4a3524"))
		"four_pain":
			_prim(st, _boite(Vector3(1.9, 0.55, 1.7)), Transform3D(Basis(), Vector3(0, 0.26, -0.1)), Color("8a857a"), 0.03)
			_prim(st, _boule(0.92, 12, 7), Transform3D(Basis().scaled(Vector3(1, 0.85, 0.95)), Vector3(0, 0.55, -0.12)), Color("a8876a"), 0.03)
			_prim(st, _cyl(0.33, 0.33, 0.5, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.76, 0.6)), Color("7a6a58"))
			_prim(st, _cyl(0.24, 0.24, 0.03, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.76, 0.86)), Color("1c1612"))
			_prim(st, _cyl(0.14, 0.18, 0.7, 7), Transform3D(Basis(), Vector3(0, 1.45, -0.5)), Color("8f8272"), 0.03)
		"fourneau":
			_prim(st, _boite(Vector3(1.25, 0.85, 0.85)), Transform3D(Basis(), Vector3(0, 0.42, 0)), Color("8a857a"), 0.04)
			_prim(st, _boite(Vector3(1.35, 0.08, 0.95)), Transform3D(Basis(), Vector3(0, 0.88, 0)), Color("5c5852"))
			_prim(st, _boite(Vector3(0.46, 0.34, 0.03)), Transform3D(Basis(), Vector3(0, 0.36, 0.43)), Color("1c1612"))
			_prim(st, _cyl(0.17, 0.2, 0.2, 9), Transform3D(Basis(), Vector3(-0.3, 1.02, 0.05)), Color("2e2b28"))
			_prim(st, _boite(Vector3(0.36, 1.5, 0.36)), Transform3D(Basis(), Vector3(0.38, 1.55, -0.24)), Color("80796d"), 0.03)
		"charbonniere":
			_prim(st, _boule(1.25, 12, 6), Transform3D(Basis().scaled(Vector3(1, 0.82, 1)), Vector3(0, 0.25, 0)), Color("4a3d30"), 0.05)
			_prim(st, _boule(0.9, 9, 5), Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), Vector3(0, 0.72, 0)), Color("5c4c39"), 0.07)
			_prim(st, _cyl(0.16, 0.2, 0.2, 7), Transform3D(Basis(), Vector3(0, 1.32, 0)), Color("1b1714"))
			for k in 9:
				var a := TAU * k / 9.0
				_prim(st, _cyl(0.07, 0.08, 0.7, 6), Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), 0.95), Vector3(cos(a) * 1.18, 0.2, sin(a) * 1.18)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.34, 0.3, 0.08)), Transform3D(Basis(), Vector3(0, 0.2, 1.22)), Color("1b1714"))
		"bas_fourneau":
			_prim(st, _cyl(0.42, 0.78, 1.7, 10), Transform3D(Basis(), Vector3(0, 0.85, 0)), Color("8c6a4e"), 0.05)
			_prim(st, _cyl(0.46, 0.44, 0.16, 10), Transform3D(Basis(), Vector3(0, 1.74, 0)), Color("5a4636"))
			_prim(st, _cyl(0.32, 0.32, 0.04, 10), Transform3D(Basis(), Vector3(0, 1.82, 0)), Color("1b1210"))
			_prim(st, _boite(Vector3(0.44, 0.42, 0.2)), Transform3D(Basis(), Vector3(0, 0.24, 0.68)), Color("1b1210"))
			_prim(st, _boite(Vector3(0.5, 0.08, 0.6)), Transform3D(Basis(), Vector3(0, 0.04, 1.0)), Color("3a322c"))
			for sg in [-1.0, 1.0]:
				_prim(st, _boule(0.3, 7, 4), Transform3D(Basis(), Vector3(sg * 0.62, 0.16, 0.42)), Color("7d7a73"), 0.2)
			# le soufflet
			_prim(st, _boite(Vector3(0.5, 0.28, 0.42)), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(-1.05, 0.42, 0)), Color("6b4a2e"))
			_prim(st, _cyl(0.04, 0.09, 0.4, 6), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-0.72, 0.4, 0)), Color("8a8f96"))
		"forge":
			_prim(st, _boite(Vector3(1.3, 0.8, 0.95)), Transform3D(Basis(), Vector3(-0.45, 0.4, -0.35)), Color("857f74"), 0.04)
			_prim(st, _boite(Vector3(1.4, 0.1, 1.05)), Transform3D(Basis(), Vector3(-0.45, 0.84, -0.35)), Color("5c5852"))
			_prim(st, _boite(Vector3(0.7, 0.07, 0.5)), Transform3D(Basis(), Vector3(-0.5, 0.9, -0.3)), Color("1d1a18"))
			for k in 6:
				_prim(st, _boite(Vector3(0.13, 0.1, 0.13)), Transform3D(Basis(Vector3.UP, k), Vector3(-0.72 + 0.1 * k, 0.95, -0.3 + 0.1 * sin(k * 2.0))), Color("e0662a") if k % 2 == 0 else Color("3a2a24"))
			_prim(st, _boite(Vector3(1.25, 0.5, 0.4)), Transform3D(Basis(), Vector3(-0.45, 1.9, -0.68)), Color("76706a"), 0.03)
			_prim(st, _boite(Vector3(0.5, 1.0, 0.36)), Transform3D(Basis(), Vector3(-0.45, 2.55, -0.7)), Color("80796d"), 0.03)
			# enclume sur son billot, marteau
			_prim(st, _cyl(0.26, 0.29, 0.52, 9), Transform3D(Basis(), Vector3(0.75, 0.26, 0.4)), Color("6b4f38"))
			_prim(st, _boite(Vector3(0.24, 0.16, 0.2)), Transform3D(Basis(), Vector3(0.75, 0.6, 0.4)), Color("4a4d54"))
			_prim(st, _boite(Vector3(0.5, 0.13, 0.22)), Transform3D(Basis(), Vector3(0.75, 0.73, 0.4)), Color("5c6068"))
			_prim(st, _cyl(0.01, 0.09, 0.26, 7), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.38, 0.73, 0.4)), Color("5c6068"))
			_prim(st, _cyl(0.3, 0.26, 0.5, 9), Transform3D(Basis(), Vector3(0.65, 0.25, -0.6)), Color("7a5636"))
			_prim(st, _cyl(0.25, 0.25, 0.03, 9), Transform3D(Basis(), Vector3(0.65, 0.47, -0.6)), Color("2f4a58"))
		"outil_torche":
			_prim(st, _cyl(0.022, 0.028, 0.62, 6), Transform3D(Basis(), Vector3(0, 0.12, 0)), Color("5e4430"))
			_prim(st, _cyl(0.05, 0.036, 0.16, 7), Transform3D(Basis(), Vector3(0, 0.44, 0)), Color("2e2620"))
		"outil_pelle":
			_prim(st, _cyl(0.022, 0.024, 1.05, 6), Transform3D(Basis(), Vector3(0, 0.2, 0)), Color("7a5836"))
			_prim(st, _boite(Vector3(0.2, 0.26, 0.025)), Transform3D(Basis(), Vector3(0, 0.82, 0)), Color("8a8f96"))
			_prim(st, _boite(Vector3(0.13, 0.03, 0.03)), Transform3D(Basis(), Vector3(0, -0.33, 0)), Color("7a5836"))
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
		"outil_arc":
			# tenu par le milieu, en travers de la main (il se relève quand on vise : accessoire « arc »)
			for k in 8:
				var a0 := -1.0 + k * 0.25
				var p0 := Vector3(0, a0 * 0.62, 0.16 - a0 * a0 * 0.16)
				var a1 := a0 + 0.25
				var p1 := Vector3(0, a1 * 0.62, 0.16 - a1 * a1 * 0.16)
				Bete._branche(st, p0, p1, 0.02 - 0.008 * absf(a0), 0.02 - 0.008 * absf(a1), Color("7a5232"))
			Bete._branche(st, Vector3(0, -0.62, 0), Vector3(0, 0.62, 0), 0.004, 0.004, Color("e8e0cc"))
			_prim(st, _cyl(0.028, 0.028, 0.14, 6), Transform3D(Basis(), Vector3(0, 0, 0.15)), Color("4a3424"))
		"outil_canne":
			Bete._branche(st, Vector3(0, -0.1, 0), Vector3(0, 1.0, 0.15), 0.022, 0.014, Color("8a6a42"))
			Bete._branche(st, Vector3(0, 1.0, 0.15), Vector3(0, 1.95, 0.5), 0.014, 0.004, Color("a08050"))
			Bete._branche(st, Vector3(0, 1.95, 0.5), Vector3(0, 1.9, 1.5), 0.0025, 0.0025, Color("e8e0cc"))
		"outil_chaine":
			for k in 9:
				_prim(st, _boite(Vector3(0.05, 0.07, 0.02)), Transform3D(Basis(Vector3.UP, k * 1.57), Vector3(0.03 * sin(k), 0.05 - k * 0.055, 0.02)), Color("8a8a90"))
			for x in [-0.05, 0.05]:
				_prim(st, _cyl(0.0, 0.015, 0.4, 5), Transform3D(Basis(Vector3.BACK, x * 3.0), Vector3(x, 0.18, 0)), Color("9a7650"))
		"fleche":
			# plantée : la pointe est au sol, vers +Z
			var df := Basis(Vector3.RIGHT, 0.55)
			_prim(st, _cyl(0.008, 0.008, 0.7, 5), Transform3D(df * Basis(Vector3.RIGHT, PI / 2.0), df * Vector3(0, 0, -0.33)), Color("c8a878"))
			for k in 3:
				_prim(st, _boite(Vector3(0.004, 0.05, 0.12)), Transform3D(df * Basis(Vector3.BACK, k * TAU / 3.0), df * (Basis(Vector3.BACK, k * TAU / 3.0) * Vector3(0, 0.03, 0) + Vector3(0, 0, -0.6))), Color("e8e4dc") if k else Color("c04838"))
		"fleche_vol":
			_prim(st, _cyl(0.008, 0.008, 0.7, 5), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), Color("c8a878"))
			_prim(st, _cyl(0.0, 0.018, 0.06, 4), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.37)), Color("6a6a70"))
			for k in 3:
				_prim(st, _boite(Vector3(0.004, 0.05, 0.12)), Transform3D(Basis(Vector3.BACK, k * TAU / 3.0), Basis(Vector3.BACK, k * TAU / 3.0) * Vector3(0, 0.03, 0) + Vector3(0, 0, -0.28)), Color("e8e4dc") if k else Color("c04838"))
		"collet", "collet_pris":
			_prim(st, _cyl(0.025, 0.03, 0.5, 5), Transform3D(Basis(Vector3.BACK, 0.1), Vector3(-0.2, 0.22, 0)), Color("6b4f38"))
			for k in 10:
				var a := TAU * k / 10.0
				var b := TAU * (k + 1) / 10.0
				Bete._branche(st, Vector3(cos(a) * 0.11, 0.16 + sin(a) * 0.11, 0), Vector3(cos(b) * 0.11, 0.16 + sin(b) * 0.11, 0), 0.006, 0.006, Color("c8b88a"))
			Bete._branche(st, Vector3(-0.1, 0.2, 0), Vector3(-0.2, 0.44, 0), 0.006, 0.006, Color("c8b88a"))
			if type == "collet_pris":
				_prim(st, _boule(0.13, 7, 4), Transform3D(Basis().scaled(Vector3(1.4, 0.8, 0.9)), Vector3(0.02, 0.1, 0.02)), Color("9a8468"), 0.08)
		"cage_piege", "cage_piege_pris":
			for x in [-0.32, 0.32]:
				for z in [-0.42, 0.42]:
					_prim(st, _boite(Vector3(0.06, 0.55, 0.06)), Transform3D(Basis(), Vector3(x, 0.27, z)), Color("6b4f38"))
				for y in [0.06, 0.26, 0.46]:
					_prim(st, _boite(Vector3(0.03, 0.06, 0.86)), Transform3D(Basis(), Vector3(x, y, 0)), Color("8a6440"))
			_prim(st, _boite(Vector3(0.7, 0.04, 0.9)), Transform3D(Basis(), Vector3(0, 0.55, 0)), Color("9a7650"))
			_prim(st, _boite(Vector3(0.66, 0.5, 0.04)), Transform3D(Basis(), Vector3(0, 0.27, -0.42)), Color("8a6440"))
			_prim(st, _boite(Vector3(0.6, 0.5, 0.04)), Transform3D(Basis(), Vector3(0, 0.27 if type == "cage_piege_pris" else 0.78, 0.42)), Color("a07a4c"))
			if type == "cage_piege_pris":
				_prim(st, _boule(0.2, 7, 4), Transform3D(Basis().scaled(Vector3(1.0, 0.8, 1.3)), Vector3(0, 0.18, 0)), Color("7a6248"), 0.08)
		"barque":
			var coque := [[-1.62, 0.08, 0.36, 0.32], [-1.35, 0.05, 0.47, 0.32], [-0.5, 0.0, 0.62, 0.34], [0.5, 0.0, 0.62, 0.34], [1.3, 0.08, 0.4, 0.32], [1.9, 0.24, 0.012, 0.26]]
			for i in coque.size() - 1:
				var a: Array = coque[i]
				var b: Array = coque[i + 1]
				var bois := Color("7a5434").lightened(0.05 * (i % 2))
				for sg in [-1.0, 1.0]:
					var pts := []
					for e in [a, b]:
						pts.append([Vector3(sg * float(e[2]) * 0.55, float(e[1]) - 0.24, e[0]), Vector3(sg * float(e[2]), float(e[1]) + 0.02, e[0]), Vector3(sg * float(e[2]) * 1.06, float(e[1]) + float(e[3]) * 0.8, e[0])])
					for k in 2:
						for q in [pts[0][k], pts[1][k], pts[1][k + 1], pts[0][k], pts[1][k + 1], pts[0][k + 1]]:
							st.set_color(bois if k else bois.darkened(0.12))
							st.add_vertex(q)
						for q in [pts[0][k], pts[1][k + 1], pts[1][k], pts[0][k], pts[0][k + 1], pts[1][k + 1]]:
							st.set_color(bois.darkened(0.25))
							st.add_vertex(q * Vector3(0.985, 1, 1))
				Bete._branche(st, Vector3(float(a[2]) * 1.06, float(a[1]) + float(a[3]) * 0.8, a[0]), Vector3(float(b[2]) * 1.06, float(b[1]) + float(b[3]) * 0.8, b[0]), 0.035, 0.035, Color("9a7048"))
				Bete._branche(st, Vector3(-float(a[2]) * 1.06, float(a[1]) + float(a[3]) * 0.8, a[0]), Vector3(-float(b[2]) * 1.06, float(b[1]) + float(b[3]) * 0.8, b[0]), 0.035, 0.035, Color("9a7048"))
				var fond := (float(a[2]) + float(b[2])) * 0.55
				_prim(st, _boite(Vector3(fond, 0.04, float(b[0]) - float(a[0]))), Transform3D(Basis(), Vector3(0, (float(a[1]) + float(b[1])) * 0.5 + 0.02, (float(a[0]) + float(b[0])) * 0.5)), Color("5e4230"))
			_prim(st, _boite(Vector3(0.7, 0.42, 0.05)), Transform3D(Basis(), Vector3(0, 0.13, -1.61)), Color("6a4a30"))
			for z in [-0.75, 0.35]:
				_prim(st, _boite(Vector3(1.2, 0.05, 0.26)), Transform3D(Basis(), Vector3(0, 0.24, z)), Color("a07a4c"))
			for sg in [-1.0, 1.0]:
				Bete._branche(st, Vector3(sg * 0.35, 0.36, 0.05), Vector3(sg * 1.75, -0.02, 0.35), 0.022, 0.02, Color("b08a5a"))
				_prim(st, _boite(Vector3(0.42, 0.02, 0.13)), Transform3D(Basis(Vector3.BACK, -0.26 * sg), Vector3(sg * 1.85, -0.04, 0.37)), Color("b08a5a"))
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
		"enclos":
			# barrière de perches (entrée au sud), mangeoire et tas de foin
			var r := 3.9
			for k in 16:
				var a := TAU * (k + 0.5) / 16.0
				var b := TAU * (k + 1.5) / 16.0
				var pa := Vector3(cos(a) * r, 0, sin(a) * r)
				var pb := Vector3(cos(b) * r, 0, sin(b) * r)
				_prim(st, _cyl(0.05, 0.07, 1.25, 5), Transform3D(Basis(), pa + Vector3(0, 0.55, 0)), Color("5e4430"))
				if k == 3:
					continue                    # le portail, ouvert
				for y in [0.45, 0.85]:
					Bete._branche(st, pa + Vector3(0, y, 0), pb + Vector3(0, y + 0.03, 0), 0.04, 0.035, Color("8a6844"))
			_prim(st, _boite(Vector3(1.5, 0.3, 0.55)), Transform3D(Basis(), Vector3(0, 0.45, -2.7)), Color("7d5836"))
			_prim(st, _boite(Vector3(1.36, 0.1, 0.42)), Transform3D(Basis(), Vector3(0, 0.6, -2.7)), Color("c9b060"))
			for x in [-0.6, 0.6]:
				_prim(st, _boite(Vector3(0.1, 0.35, 0.5)), Transform3D(Basis(), Vector3(x, 0.17, -2.7)), Color("5e4430"))
			_prim(st, _boule(0.7, 8, 4), Transform3D(Basis().scaled(Vector3(1.2, 0.8, 1.0)), Vector3(-2.2, 0.25, -1.8)), Color("cdb468"), 0.14)
		"poulailler":
			for x in [-0.8, 0.8]:
				for z in [-0.55, 0.55]:
					_prim(st, _cyl(0.05, 0.06, 0.6, 5), Transform3D(Basis(), Vector3(x, 0.3, z - 0.7)), Color("5e4430"))
			_prim(st, _boite(Vector3(1.9, 0.9, 1.35)), Transform3D(Basis(), Vector3(0, 1.0, -0.7)), Color("9a7650"))
			for sg in [-1.0, 1.0]:
				_prim(st, _boite(Vector3(2.15, 0.08, 1.05)), Transform3D(Basis(Vector3.RIGHT, sg * 0.6), Vector3(0, 1.68, -0.7 + sg * 0.42)), Color("a8894e"))
			_prim(st, _boite(Vector3(0.4, 0.5, 0.05)), Transform3D(Basis(), Vector3(-0.45, 0.85, 0.0)), Color("2e2219"))
			_prim(st, _boite(Vector3(0.4, 0.04, 1.1)), Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(-0.45, 0.3, 0.45)), Color("8a6844"))
			for k in 11:
				var a := TAU * (k + 0.5) / 12.0 - PI / 2.0
				var p := Vector3(cos(a) * 2.1, 0.3, sin(a) * 2.1 + 0.1)
				_prim(st, _boite(Vector3(0.95, 0.5, 0.04)), Transform3D(Basis(Vector3.UP, -a + PI / 2.0), p), Color("8a6844"))
			_prim(st, _boite(Vector3(0.7, 0.14, 0.24)), Transform3D(Basis(), Vector3(0.6, 0.08, 0.9)), Color("7d5836"))
		"carriole":
			for z in [-0.75, 0.85]:
				for x in [-0.88, 0.88]:
					_prim(st, _cyl(0.5, 0.5, 0.08, 14), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.5, z)), Color("6e4b2e"))
					_prim(st, _cyl(0.41, 0.41, 0.085, 14), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(x, 0.5, z)), Color("a8845a"))
					for k in 4:
						_prim(st, _boite(Vector3(0.09, 0.9, 0.05)), Transform3D(Basis(Vector3.RIGHT, k * PI / 4.0), Vector3(x, 0.5, z)), Color("6e4b2e"))
				_prim(st, _cyl(0.05, 0.05, 1.8, 6), Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0.5, z)), Color("3a3a3e"))
			_prim(st, _boite(Vector3(1.5, 0.08, 2.7)), Transform3D(Basis(), Vector3(0, 0.82, 0)), Color("956f44"))
			for x in [-0.74, 0.74]:
				for y in [1.0, 1.24]:
					_prim(st, _boite(Vector3(0.05, 0.18, 2.7)), Transform3D(Basis(), Vector3(x, y, 0)), Color("a07a4c"))
			_prim(st, _boite(Vector3(1.5, 0.45, 0.05)), Transform3D(Basis(), Vector3(0, 1.08, -1.33)), Color("8f6a40"))
			_prim(st, _boite(Vector3(1.4, 0.07, 0.4)), Transform3D(Basis(), Vector3(0, 1.32, 1.15)), Color("8f6a40"))
			for x in [-0.42, 0.42]:
				Bete._branche(st, Vector3(x, 0.8, 1.35), Vector3(x * 1.1, 0.95, 3.4), 0.045, 0.035, Color("8a6440"))
		"piquet":
			_prim(st, _cyl(0.035, 0.045, 1.15, 6), Transform3D(Basis(), Vector3(0, 0.5, 0)), Color("8a6440"), 0.02)
			_prim(st, _cyl(0.05, 0.05, 0.1, 6), Transform3D(Basis(), Vector3(0, 1.03, 0)), Color("c9402e"))
			_prim(st, _boite(Vector3(0.24, 0.13, 0.012)), Transform3D(Basis(), Vector3(0.14, 0.94, 0)), Color("c9402e"))
		"borne_pierre":
			_prim(st, _boite(Vector3(0.26, 0.55, 0.26)), Transform3D(Basis(), Vector3(0, 0.2, 0)), Color("a8a49a"))
			_prim(st, _boite(Vector3(0.2, 0.1, 0.2)), Transform3D(Basis(), Vector3(0, 0.5, 0)), Color("c4c0b4"))
			_prim(st, _boite(Vector3(0.27, 0.07, 0.27)), Transform3D(Basis(), Vector3(0, 0.36, 0)), Color("a04a34"))
		"panneau_vente":
			_prim(st, _cyl(0.05, 0.07, 1.7, 5), Transform3D(Basis(), Vector3(0, 0.8, -0.03)), Color("5a4331"))
			_prim(st, _boite(Vector3(1.05, 0.72, 0.05)), Transform3D(Basis(), Vector3(0, 1.24, 0.015)), Color("d8c49a"))
			for y in [0.88, 1.6]:
				_prim(st, _boite(Vector3(1.13, 0.05, 0.08)), Transform3D(Basis(), Vector3(0, y, 0.015)), Color("6e4b2e"))
		"panneau_mural":
			_prim(st, _boite(Vector3(1.2, 0.46, 0.04)), Transform3D(Basis(), Vector3.ZERO), Color("d8c49a"))
			for y in [-0.24, 0.24]:
				_prim(st, _boite(Vector3(1.28, 0.05, 0.075)), Transform3D(Basis(), Vector3(0, y, 0)), Color("6e4b2e"))
			for x in [-0.56, 0.56]:
				_prim(st, _boite(Vector3(0.035, 0.035, 0.06)), Transform3D(Basis(), Vector3(x, 0.17, 0)), Color("3a3a3e"))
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
			_prim(st, _boite(Vector3(1.6, 0.9, 0.9)), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("7d776c"))
			_prim(st, _boite(Vector3(1.8, 0.12, 1.05)), Transform3D(Basis(), Vector3(0, 0.95, 0)), Color("8f887a"))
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


## Champ de 6 × 6 m : « champ » (friche), ou « champ_<stade>_<culture> » (0 semé, 1 levée, 2 jeune, 3 mûr).
static func _champ(st: SurfaceTool, type: String) -> void:
	_prim(st, _boite(Vector3(6.2, 0.12, 6.2)), Transform3D(Basis(), Vector3(0, 0.04, 0)), Color("5a4430"))
	for k in 7:
		# billons : une crête de terre arrondie par rang
		_prim(st, _cyl(0.1, 0.24, 0.14, 4), Transform3D(Basis(Vector3.UP, PI / 4.0).scaled(Vector3(1.0, 1.0, 1.0)), Vector3(-2.7 + k * 0.9, 0.13, -2.9)), Color("6a5038"))
		_prim(st, _boite(Vector3(0.44, 0.07, 6.0)), Transform3D(Basis(), Vector3(-2.7 + k * 0.9, 0.11, 0)), Color("644b34"))
		_prim(st, _boite(Vector3(0.24, 0.07, 5.9)), Transform3D(Basis(), Vector3(-2.7 + k * 0.9, 0.17, 0)), Color("6e543b"))
	for x in [-3.15, 3.15]:
		for z in [-3.15, 0.0, 3.15]:
			_prim(st, _cyl(0.05, 0.06, 0.8, 5), Transform3D(Basis(), Vector3(x, 0.4, z)), Color("5a4331"))
	var parts := type.split("_")
	if parts.size() < 3:
		return
	var stade := int(parts[1])
	var culture := parts[2]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(culture) + stade
	var pas := {"seigle": 0.42, "lin": 0.42, "chou": 0.98, "navet": 0.7}.get(culture, 0.8) as float
	for k in 7:
		var z := -2.75
		while z <= 2.8:
			var p := Vector3(-2.7 + k * 0.9 + rnd.randf_range(-0.06, 0.06), 0.2, z + rnd.randf_range(-0.08, 0.08))
			_plant(st, culture, stade, p, rnd)
			z += pas


## Une feuille : un losange fin, plié vers le bas au bout.
static func _feuille(st: SurfaceTool, p: Vector3, dir: Vector3, l: float, larg: float, c: Color, pli := 0.35) -> void:
	var cote := dir.cross(Vector3.UP)
	cote = Vector3.RIGHT if cote.length() < 0.01 else cote.normalized()
	var m := p + dir * l * 0.55
	var b := p + dir * l + Vector3(0, -l * pli, 0)
	for f in [1.0, -1.0]:
		st.set_color(c if f > 0 else c.darkened(0.15))
		for v in ([p, m + cote * larg, b, p, b, m - cote * larg] if f > 0 else [p, b, m + cote * larg, p, m - cote * larg, b]):
			st.add_vertex(v)


## Une plante, selon la culture et son stade.
static func _plant(st: SurfaceTool, culture: String, stade: int, p: Vector3, rnd: RandomNumberGenerator) -> void:
	if stade == 0:
		for k in 3:            # les graines dans le sillon
			_prim(st, _boite(Vector3(0.03, 0.02, 0.04)), Transform3D(Basis(Vector3.UP, rnd.randf() * TAU), p + Vector3(rnd.randf_range(-0.05, 0.05), 0.012, rnd.randf_range(-0.12, 0.12))), Color("d8c08a") if culture != "chou" else Color("5a3a28"))
		return
	var h := rnd.randf_range(0.85, 1.12)
	match culture:
		"seigle":
			var vert: Color = [Color("8abf5a"), Color("6a9a40"), Color("c9a94e")][stade - 1]
			var hh: float = [0.16, 0.5, 0.98][stade - 1] * h
			for k in ([2, 4, 4][stade - 1] as int):
				var a := rnd.randf() * TAU
				var d := Vector3(cos(a) * 0.16, 1.0, sin(a) * 0.16).normalized()
				_feuille(st, p, d, hh, 0.016, vert.darkened(rnd.randf() * 0.12), 0.06)
				if stade == 3:
					var b := p + d * hh * 0.96
					var pli := Vector3(cos(a), 0.35, sin(a)).normalized()
					_prim(st, _cyl(0.008, 0.026, 0.17, 4), Transform3D(Basis(Quaternion(Vector3.UP, pli)), b + pli * 0.07), Color("d8b45a"))
					_feuille(st, b + pli * 0.13, (pli + Vector3(0, 0.3, 0)).normalized(), 0.13, 0.004, Color("e8cc80"), 0.0)
			if stade == 2:
				_feuille(st, p + Vector3(0, hh * 0.3, 0), Vector3(rnd.randf_range(-1, 1), 0.6, rnd.randf_range(-1, 1)).normalized(), 0.3, 0.02, vert, 0.5)
		"lin":
			var vert: Color = [Color("8ac08a"), Color("5f9f68"), Color("6fa070")][stade - 1]
			var hh: float = [0.12, 0.38, 0.66][stade - 1] * h
			for k in ([2, 3, 4][stade - 1] as int):
				var a := rnd.randf() * TAU
				var d := Vector3(cos(a) * 0.12, 1.0, sin(a) * 0.12).normalized()
				_feuille(st, p, d, hh, 0.009, vert, 0.0)
				_feuille(st, p + d * hh * 0.5, Vector3(cos(a + 1.5), 0.9, sin(a + 1.5)).normalized(), hh * 0.3, 0.012, vert.lightened(0.08), 0.1)
				if stade == 3:
					var f := p + d * hh
					for q in 5:
						var an := TAU * q / 5.0
						_feuille(st, f, Vector3(cos(an), 0.35, sin(an)).normalized(), 0.05, 0.02, Color("7f9be8").lightened(rnd.randf() * 0.12), 0.0)
					_prim(st, _boule(0.012, 4, 2), Transform3D(Basis(), f + Vector3(0, 0.015, 0)), Color("f0e6a0"))
		"garance", "guede", "gaude":                       # plantes à couleur : feuilles au pied, tiges en fleur
			var vert: Color = {"garance": Color("6f9a4c"), "guede": Color("7fa08a"), "gaude": Color("8fae52")}[culture]
			var hh: float = [0.10, 0.34, {"garance": 0.55, "guede": 0.85, "gaude": 0.95}[culture]][stade - 1] * h
			for k in ([4, 6, 7][stade - 1] as int):
				var an := TAU * k / ([4, 6, 7][stade - 1] as int) + rnd.randf() * 0.4
				_feuille(st, p, Vector3(cos(an), 0.8, sin(an)).normalized(), hh * 0.45 + 0.06, 0.035, vert.darkened(rnd.randf() * 0.15), 0.3)
			if stade >= 2:
				var fleur: Color = {"garance": Color("a8322a"), "guede": Color("f0d83c"), "gaude": Color("e6d060")}[culture]
				for k in 3:
					var an := rnd.randf() * TAU
					var d := Vector3(cos(an) * 0.22, 1.0, sin(an) * 0.22).normalized()
					_feuille(st, p, d, hh, 0.008, vert.lightened(0.1), 0.0)
					if stade == 3:
						for q in (5 if culture == "gaude" else 4):
							var b := p + d * hh * (0.62 + 0.38 * q / 4.0 if culture == "gaude" else 1.0) + (Vector3(rnd.randf_range(-0.05, 0.05), rnd.randf_range(-0.03, 0.04), rnd.randf_range(-0.05, 0.05)) if culture != "gaude" else Vector3.ZERO)
							_prim(st, _boule(0.016 if culture == "garance" else 0.024, 4, 2), Transform3D(Basis(), b), fleur.lightened(rnd.randf() * 0.15))
		"chou":
			var c: Color = [Color("8fbf7a"), Color("6fa582"), Color("7fae92")][stade - 1]
			var r: float = [0.1, 0.24, 0.4][stade - 1] * h
			for k in ([4, 7, 9][stade - 1] as int):
				var an := TAU * k / ([4, 7, 9][stade - 1] as int) + rnd.randf() * 0.2
				_feuille(st, p, Vector3(cos(an), 0.75 if k % 2 else 0.4, sin(an)).normalized(), r, r * 0.42, c.darkened(0.1 * (k % 2)), 0.25)
			if stade == 3:
				_prim(st, _boule(0.17 * h, 8, 5), Transform3D(Basis().scaled(Vector3(1, 0.88, 1)), p + Vector3(0, 0.14, 0)), Color("b4d6a4"), 0.12)
				for k in 4:
					var an := TAU * k / 4.0 + 0.4
					_feuille(st, p + Vector3(cos(an) * 0.1, 0.04, sin(an) * 0.1), Vector3(cos(an) * 0.3, 1.0, sin(an) * 0.3).normalized(), 0.27, 0.12, Color("94c090"), -0.1)
		_:
			var c: Color = [Color("8ac060"), Color("5f9a44"), Color("558c3c")][stade - 1]
			var l: float = [0.09, 0.24, 0.36][stade - 1] * h
			for k in ([3, 5, 7][stade - 1] as int):
				var an := TAU * k / ([3, 5, 7][stade - 1] as int) + rnd.randf() * 0.3
				_feuille(st, p + Vector3(0, 0.06 if stade == 3 else 0.0, 0), Vector3(cos(an) * 0.6, 1.0, sin(an) * 0.6).normalized(), l, l * 0.2, c.lightened(0.07 * (k % 2)), 0.3)
			if stade == 3:
				_prim(st, _boule(0.1 * h, 8, 5), Transform3D(Basis().scaled(Vector3(1, 0.8, 1)), p + Vector3(0, 0.025, 0)), Color("b878a8"))
				_prim(st, _boule(0.092 * h, 8, 4), Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), p + Vector3(0, -0.012, 0)), Color("f0e8dc"))


static func materiau() -> StandardMaterial3D:
	if _materiau == null:
		_materiau = StandardMaterial3D.new()
		_materiau.vertex_color_use_as_albedo = true
		_materiau.vertex_color_is_srgb = true
		_materiau.roughness = 0.95
	return _materiau


## Les formes simples sont calculées ici, en tableaux [sommets, indices] : passer par BoxMesh ou CylinderMesh obligerait
## à les envoyer à la carte graphique puis à les relire, ce qui est très lent (et très gourmand) dans un navigateur.
## Même géométrie que les PrimitiveMesh de Godot : vérifié par tests/test_retours (« Formes »).
static func _cyl(haut: float, bas: float, h: float, cotes: int) -> Array:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	_tour(v, idx, cotes, [[haut, h * 0.5], [(haut + bas) * 0.5, 0.0], [bas, -h * 0.5]])
	for bout in [[haut, h * 0.5, 1], [bas, -h * 0.5, 0]]:
		if bout[0] <= 0.0:
			continue
		var c := v.size()
		v.append(Vector3(0, bout[1], 0))
		for i in cotes + 1:
			var a := TAU * i / cotes
			v.append(Vector3(sin(a) * bout[0], bout[1], cos(a) * bout[0]))
			if i > 0:
				idx.append_array([c, c + i + bout[2], c + i + 1 - bout[2]])
	return [v, idx]


static func _boule(r: float, seg: int, anneaux: int) -> Array:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var rangs := []
	for j in anneaux + 2:
		var a := PI * j / (anneaux + 1)
		rangs.append([r * sin(a), r * cos(a)])
	_tour(v, idx, seg, rangs)
	return [v, idx]


## Surface de révolution : rangs = [[rayon, y], …] de haut en bas.
static func _tour(v: PackedVector3Array, idx: PackedInt32Array, cotes: int, rangs: Array) -> void:
	var n := cotes + 1
	for j in rangs.size():
		for i in n:
			var a := TAU * i / cotes
			v.append(Vector3(sin(a) * rangs[j][0], rangs[j][1], cos(a) * rangs[j][0]))
			if i > 0 and j > 0:
				var k := j * n + i
				idx.append_array([k - n - 1, k - n, k - 1, k - n, k, k - 1])


static func _boite(taille: Vector3) -> Array:
	var d := taille * 0.5
	var v := PackedVector3Array([Vector3(-d.x, d.y, d.z), Vector3(d.x, d.y, d.z), Vector3(d.x, -d.y, d.z), Vector3(-d.x, -d.y, d.z),
		Vector3(-d.x, d.y, -d.z), Vector3(d.x, d.y, -d.z), Vector3(d.x, -d.y, -d.z), Vector3(-d.x, -d.y, -d.z)])
	return [v, _FACES_BOITE]


## Deux triangles par face, dans le sens des aiguilles d'une montre vus de l'extérieur (convention de Godot).
const _FACES_BOITE: PackedInt32Array = [0, 1, 3, 1, 2, 3, 5, 4, 6, 4, 7, 6, 1, 5, 2, 5, 6, 2, 4, 0, 7, 0, 3, 7, 4, 5, 0, 5, 1, 0, 3, 2, 7, 2, 6, 7]


## Un volume entre deux rectangles [x0, x1, z0, z1], celui du bas à y0 et celui du haut à y1 (hotte, conduit qui se couche).
static func _tronc(bas: Array, haut: Array, y0: float, y1: float) -> Array:
	var v := PackedVector3Array()
	for z in [3, 2]:
		v.append_array([Vector3(haut[0], y1, haut[z]), Vector3(haut[1], y1, haut[z]), Vector3(bas[1], y0, bas[z]), Vector3(bas[0], y0, bas[z])])
	return [v, _FACES_BOITE]


## Ajoute une forme (avec déformation optionnelle, fonction de la position : pas de trous entre facettes).
static func _prim(st: SurfaceTool, forme: Array, tr: Transform3D, couleur: Color, bosses := 0.0) -> void:
	var v: PackedVector3Array = forme[0]
	var idx: PackedInt32Array = forme[1]
	for i in idx:
		var p: Vector3 = v[i]
		if bosses > 0.0:
			var n := sin(p.x * 5.1 + p.y * 3.3) * cos(p.z * 4.7 - p.y * 2.1)
			p *= 1.0 + n * bosses
		var c := couleur.darkened(0.12 * (0.5 + 0.5 * sin(p.y * 9.0 + p.x * 3.0)))
		st.set_color(c)
		st.add_vertex(tr * p)
