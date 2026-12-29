class_name FormesMeubles
extends RefCounted
## Mobilier et décor (lot 8 du 29/12) : modèles faits à la main par le code, dans un style rond et un peu de travers
## (pieds évasés, planches épaisses, angles adoucis), en accord avec les murs de la ville. Un meuble regarde vers +z ;
## ce qui s'accroche a le dos en z = 0 et son centre à l'origine. Données : donnees/p24_meubles.json.

const BOIS := Color("8d6240")
const SOMBRE := Color("5e4029")
const CLAIR := Color("b58a5b")
const FER := Color("3b3d42")
const BRONZE := Color("b0803a")
const LAINE := Color("a84436")
const DRAP := Color("e9dfc8")


static func connait(t: String) -> bool:
	return Donnees.meubles.get("types", {}).has(t) or t in ["table", "tabouret", "coffre", "lit"]


# ---------------------------------------------------------------- pièces
## Planche aux arêtes abattues : une boîte et son liseré.
static func _pl(st: SurfaceTool, t: Vector3, ou: Vector3, c: Color, rot := Vector3.ZERO, jeu := 0.012) -> void:
	var b := Basis.from_euler(rot)
	var a := minf(minf(t.x, t.y), t.z) * 0.22
	Formes._prim(st, Formes._boite(Vector3(t.x - a * 2.0, t.y, t.z - a * 2.0)), Transform3D(b, ou), c, jeu * 0.4)
	Formes._prim(st, Formes._boite(Vector3(t.x, t.y - a * 2.0, t.z)), Transform3D(b, ou), c.darkened(0.05), jeu * 0.4)


## Pied tourné, plus large en haut, un peu écarté.
static func _pied(st: SurfaceTool, x: float, z: float, h: float, r := 0.045, c := SOMBRE, ecart := 0.1) -> void:
	var b := Basis.from_euler(Vector3(signf(z) * -ecart, 0, signf(x) * ecart))
	Formes._prim(st, Formes._cyl(r * 1.15, r * 0.75, h, 7), Transform3D(b, Vector3(x + signf(x) * ecart * h * 0.4, h * 0.5, z + signf(z) * ecart * h * 0.4)), c, 0.0)


static func _pieds(st: SurfaceTool, lx: float, lz: float, h: float, r := 0.045, c := SOMBRE, ecart := 0.1) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_pied(st, sx * lx, sz * lz, h, r, c, ecart)


## Plateau fait de planches de tons différents.
static func _plateau(st: SurfaceTool, lx: float, lz: float, ep: float, y: float, n: int, c: Color, z0 := 0.0) -> void:
	for k in n:
		var z := -lz * 0.5 + lz * (k + 0.5) / n + z0
		_pl(st, Vector3(lx + 0.03 * ((k * 7) % 3 - 1), ep, lz / n - 0.008), Vector3(0.01 * ((k * 5) % 3 - 1), y, z), c.lightened(0.05 * ((k * 3) % 3)).darkened(0.04 * ((k * 5) % 2)))


static func _coussin(st: SurfaceTool, t: Vector3, ou: Vector3, c: Color) -> void:
	Formes._prim(st, Formes._boule(0.5, 10, 6), Transform3D(Basis().scaled(Vector3(t.x, t.y, t.z) * 1.12), ou), c, 0.0)


static func _porte(st: SurfaceTool, t: Vector2, ou: Vector3, c: Color) -> void:
	_pl(st, Vector3(t.x, t.y, 0.04), ou, c)
	_pl(st, Vector3(t.x * 0.68, t.y * 0.36, 0.03), ou + Vector3(0, t.y * 0.23, 0.02), c.lightened(0.09))
	_pl(st, Vector3(t.x * 0.68, t.y * 0.36, 0.03), ou + Vector3(0, -t.y * 0.23, 0.02), c.lightened(0.09))


static func _tonneau(st: SurfaceTool, r: float, h: float, tr: Transform3D) -> void:
	Formes._prim(st, Formes._cyl(r * 1.14, r * 0.92, h * 0.5, 12), tr * Transform3D(Basis(), Vector3(0, -h * 0.25, 0)), BOIS, 0.0)
	Formes._prim(st, Formes._cyl(r * 0.92, r * 1.14, h * 0.5, 12), tr * Transform3D(Basis(), Vector3(0, h * 0.25, 0)), BOIS.lightened(0.05), 0.0)
	for y in [-0.36, -0.13, 0.13, 0.36]:
		Formes._prim(st, Formes._cyl(r * (1.17 if absf(y) < 0.2 else 1.05), r * (1.17 if absf(y) < 0.2 else 1.05), h * 0.055, 12), tr * Transform3D(Basis(), Vector3(0, h * y, 0)), FER, 0.0)
	Formes._prim(st, Formes._cyl(r * 0.84, r * 0.84, 0.012, 12), tr * Transform3D(Basis(), Vector3(0, h * 0.5 + 0.002, 0)), SOMBRE, 0.0)


static func _fleurs(st: SurfaceTool, ou: Vector3, n: int, larg: Vector2, h: float, graine: int) -> void:
	var tons := [Color("d9553f"), Color("e9bf3f"), Color("eee4d0"), Color("9a6fae"), Color("e58fa0")]
	for k in n:
		var a := float((k * 73 + graine * 31) % 100) / 100.0
		var b := float((k * 41 + graine * 17) % 100) / 100.0
		var p := ou + Vector3((a - 0.5) * larg.x, 0, (b - 0.5) * larg.y)
		var hh := h * (0.7 + 0.5 * float((k * 29) % 10) / 10.0)
		Formes._prim(st, Formes._cyl(0.012, 0.016, hh, 4), Transform3D(Basis.from_euler(Vector3((b - 0.5) * 0.5, 0, (0.5 - a) * 0.5)), p + Vector3(0, hh * 0.5, 0)), Color("4f7f3a"), 0.0)
		Formes._prim(st, Formes._boule(0.045 + 0.02 * a, 6, 4), Transform3D(Basis(), p + Vector3((a - 0.5) * hh * 0.5, hh + 0.02, (b - 0.5) * hh * 0.5)), tons[(k + graine) % tons.size()], 0.15)
	for k in n:
		var a := TAU * k / n
		Formes._prim(st, Formes._boule(0.08, 5, 3), Transform3D(Basis().scaled(Vector3(1.2, 0.6, 1.2)), ou + Vector3(cos(a) * larg.x * 0.4, 0.05, sin(a) * larg.y * 0.4)), Color("5f9243").darkened(0.06 * (k % 3)), 0.2)


# ================================================================ meubles
static func dessiner(st: SurfaceTool, t: String) -> void:
	match t:
		"chaise":
			_pieds(st, 0.17, 0.16, 0.44, 0.032)
			_plateau(st, 0.46, 0.42, 0.055, 0.46, 3, CLAIR)
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.055, 0.62, 0.05), Vector3(sx * 0.18, 0.78, -0.205), SOMBRE, Vector3(-0.1, 0, sx * -0.03))
			_pl(st, Vector3(0.44, 0.16, 0.035), Vector3(0, 0.98, -0.235), BOIS, Vector3(-0.1, 0, 0.02))
			_pl(st, Vector3(0.38, 0.08, 0.03), Vector3(0, 0.74, -0.21), BOIS.lightened(0.06), Vector3(-0.1, 0, -0.02))
		"banc":
			for sx in [-0.58, 0.58]:
				_pl(st, Vector3(0.08, 0.42, 0.34), Vector3(sx, 0.21, 0), SOMBRE, Vector3(0, 0, signf(sx) * 0.09))
			_pl(st, Vector3(1.2, 0.07, 0.05), Vector3(0, 0.24, 0), SOMBRE.lightened(0.06))
			_plateau(st, 1.56, 0.4, 0.07, 0.45, 2, CLAIR)
		"fauteuil":
			_pieds(st, 0.27, 0.24, 0.24, 0.05)
			_pl(st, Vector3(0.72, 0.16, 0.66), Vector3(0, 0.3, 0), SOMBRE)
			_coussin(st, Vector3(0.58, 0.2, 0.56), Vector3(0, 0.42, 0.03), LAINE)
			_pl(st, Vector3(0.7, 0.86, 0.09), Vector3(0, 0.78, -0.31), BOIS, Vector3(-0.13, 0, 0))
			_coussin(st, Vector3(0.54, 0.62, 0.16), Vector3(0, 0.76, -0.24), LAINE.lightened(0.06))
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.1, 0.07, 0.6), Vector3(sx * 0.35, 0.64, -0.02), CLAIR)
				_pl(st, Vector3(0.07, 0.3, 0.07), Vector3(sx * 0.35, 0.48, 0.22), SOMBRE)
		"table_longue":
			for sx in [-0.88, 0.88]:
				_pl(st, Vector3(0.12, 0.7, 0.16), Vector3(sx, 0.38, 0), SOMBRE)
				_pl(st, Vector3(0.14, 0.09, 0.74), Vector3(sx, 0.06, 0), SOMBRE)
				_pl(st, Vector3(0.14, 0.09, 0.7), Vector3(sx, 0.7, 0), SOMBRE)
			_pl(st, Vector3(1.8, 0.09, 0.08), Vector3(0, 0.3, 0), BOIS)
			_plateau(st, 2.5, 0.95, 0.085, 0.79, 4, CLAIR)
		"table":
			_pieds(st, 0.62, 0.3, 0.76, 0.06, SOMBRE, 0.06)
			_pl(st, Vector3(1.3, 0.09, 0.05), Vector3(0, 0.68, 0.33), SOMBRE)
			_pl(st, Vector3(1.3, 0.09, 0.05), Vector3(0, 0.68, -0.33), SOMBRE)
			_plateau(st, 1.6, 0.9, 0.075, 0.8, 4, CLAIR)
		"tabouret":
			for k in 3:
				var a := TAU * k / 3.0 + 0.5
				Formes._prim(st, Formes._cyl(0.034, 0.026, 0.46, 6), Transform3D(Basis.from_euler(Vector3(sin(a) * 0.17, 0, -cos(a) * 0.17)), Vector3(cos(a) * 0.15, 0.22, sin(a) * 0.15)), SOMBRE, 0.0)
			Formes._prim(st, Formes._cyl(0.22, 0.2, 0.07, 12), Transform3D(Basis(), Vector3(0, 0.46, 0)), CLAIR, 0.0)
			Formes._prim(st, Formes._cyl(0.19, 0.22, 0.02, 12), Transform3D(Basis(), Vector3(0, 0.505, 0)), CLAIR.lightened(0.07), 0.0)
		"coffre":
			_pl(st, Vector3(1.0, 0.46, 0.58), Vector3(0, 0.26, 0), BOIS)
			for k in 5:
				var a := PI * (k + 0.5) / 5.0
				_pl(st, Vector3(1.03, 0.05, 0.2), Vector3(0, 0.49 + sin(a) * 0.17, cos(a) * 0.255), CLAIR.darkened(0.03 * (k % 2)), Vector3(PI / 2.0 - a, 0, 0))
			for sx in [-0.38, 0.0, 0.38]:
				_pl(st, Vector3(0.075, 0.5, 0.02), Vector3(sx, 0.26, 0.295), FER)
				for k in 5:
					var a := PI * (k + 0.5) / 5.0
					_pl(st, Vector3(0.08, 0.02, 0.2), Vector3(sx, 0.52 + sin(a) * 0.18, cos(a) * 0.27), FER, Vector3(PI / 2.0 - a, 0, 0))
			_pl(st, Vector3(0.17, 0.18, 0.045), Vector3(0, 0.44, 0.315), BRONZE)
			Formes._prim(st, Formes._cyl(0.02, 0.02, 0.06, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.44, 0.33)), Color("1b1714"), 0.0)
		"lit":
			for sz in [-1.0, 1.0]:
				_pl(st, Vector3(1.04, 0.26 if sz > 0.0 else 0.42, 0.09), Vector3(0, 0.14 if sz > 0.0 else 0.22, sz * 0.99), SOMBRE)
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.09, 0.2, 1.96), Vector3(sx * 0.48, 0.14, 0), BOIS)
			_pl(st, Vector3(0.9, 0.2, 1.88), Vector3(0, 0.24, 0), Color("cdb06a"), Vector3.ZERO, 0.05)
			for k in 9:
				_pl(st, Vector3(0.3, 0.025, 0.03), Vector3(-0.3 + 0.28 * (k % 3), 0.35, -0.7 + 0.19 * k), Color("dfc583"), Vector3(0, k * 1.3, 0.05))
			_pl(st, Vector3(0.94, 0.05, 1.05), Vector3(0, 0.355, 0.38), Color("8a7a5c"), Vector3.ZERO, 0.0)
			_coussin(st, Vector3(0.56, 0.13, 0.32), Vector3(0, 0.38, -0.7), DRAP)
		"gueridon":
			for k in 3:
				var a := TAU * k / 3.0 + 0.4
				_pl(st, Vector3(0.36, 0.06, 0.07), Vector3(cos(a) * 0.17, 0.06, sin(a) * 0.17), SOMBRE, Vector3(0, -a, 0.12))
			Formes._prim(st, Formes._cyl(0.045, 0.07, 0.66, 8), Transform3D(Basis(), Vector3(0, 0.38, 0)), BOIS, 0.0)
			Formes._prim(st, Formes._cyl(0.38, 0.4, 0.06, 14), Transform3D(Basis(), Vector3(0, 0.73, 0)), CLAIR, 0.0)
			Formes._prim(st, Formes._cyl(0.12, 0.06, 0.09, 8), Transform3D(Basis(), Vector3(0, 0.66, 0)), SOMBRE, 0.0)
		"armoire":
			_pl(st, Vector3(1.24, 0.12, 0.6), Vector3(0, 0.1, 0), SOMBRE)
			_pl(st, Vector3(1.14, 1.78, 0.52), Vector3(0, 1.03, 0), BOIS)
			_pl(st, Vector3(1.3, 0.12, 0.64), Vector3(0, 1.96, 0), SOMBRE)
			_pl(st, Vector3(0.7, 0.13, 0.5), Vector3(0, 2.07, 0), SOMBRE.lightened(0.05))
			for sx in [-1.0, 1.0]:
				_porte(st, Vector2(0.5, 1.56), Vector3(sx * 0.27, 1.03, 0.27), CLAIR)
				Formes._prim(st, Formes._boule(0.026, 7, 5), Transform3D(Basis(), Vector3(sx * 0.055, 1.02, 0.325)), BRONZE, 0.0)
		"commode":
			_pieds(st, 0.46, 0.18, 0.16, 0.05, SOMBRE, 0.05)
			_pl(st, Vector3(1.08, 0.74, 0.46), Vector3(0, 0.51, 0), BOIS)
			_pl(st, Vector3(1.18, 0.07, 0.54), Vector3(0, 0.91, 0), CLAIR)
			for k in 3:
				_pl(st, Vector3(0.96, 0.2, 0.04), Vector3(0, 0.27 + k * 0.235, 0.24), CLAIR.darkened(0.06))
				for sx in [-0.27, 0.27]:
					Formes._prim(st, Formes._boule(0.027, 7, 5), Transform3D(Basis(), Vector3(sx, 0.27 + k * 0.235, 0.275)), BRONZE, 0.0)
		"etagere":
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.07, 1.84, 0.34), Vector3(sx * 0.54, 0.92, 0), SOMBRE)
			for k in 4:
				_pl(st, Vector3(1.08, 0.05, 0.32), Vector3(0, 0.18 + k * 0.5, 0), CLAIR, Vector3(0, 0, 0.008 * (k % 3 - 1)))
			_bibelots(st, Vector3(0, 0.205, 0), 1.0, 0)
			_bibelots(st, Vector3(0, 0.705, 0), 1.0, 1)
			_bibelots(st, Vector3(0, 1.205, 0), 1.0, 2)
		"etagere_murale":
			_pl(st, Vector3(1.1, 0.055, 0.24), Vector3(0, -0.12, 0.12), CLAIR)
			for sx in [-0.4, 0.4]:
				_pl(st, Vector3(0.05, 0.2, 0.05), Vector3(sx, -0.23, 0.03), SOMBRE)
				_pl(st, Vector3(0.045, 0.05, 0.22), Vector3(sx, -0.21, 0.1), SOMBRE, Vector3(0.7, 0, 0))
			_bibelots(st, Vector3(0, -0.095, 0.12), 0.95, 1)
		"tonneau":
			_tonneau(st, 0.3, 0.84, Transform3D(Basis(), Vector3(0, 0.42, 0)))
		"caisse":
			_pl(st, Vector3(0.74, 0.5, 0.56), Vector3(0, 0.27, 0), CLAIR)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_pl(st, Vector3(0.08, 0.56, 0.08), Vector3(sx * 0.35, 0.28, sz * 0.26), SOMBRE)
			for y in [0.05, 0.51]:
				for sz in [-1.0, 1.0]:
					_pl(st, Vector3(0.66, 0.07, 0.05), Vector3(0, y, sz * 0.28), BOIS)
				for sx in [-1.0, 1.0]:
					_pl(st, Vector3(0.05, 0.07, 0.5), Vector3(sx * 0.37, y, 0), BOIS)
			_pl(st, Vector3(0.68, 0.06, 0.05), Vector3(0, 0.28, 0.285), BOIS, Vector3(0, 0, 0.58))
		"panier":
			Formes._prim(st, Formes._cyl(0.25, 0.19, 0.26, 12), Transform3D(Basis(), Vector3(0, 0.13, 0)), Color("b7914f"), 0.0)
			for k in 3:
				Formes._prim(st, Formes._cyl(0.265 - 0.022 * k, 0.255 - 0.022 * k, 0.035, 12), Transform3D(Basis(), Vector3(0, 0.25 - k * 0.09, 0)), Color("9a7639"), 0.0)
			Formes._prim(st, Formes._cyl(0.22, 0.22, 0.01, 12), Transform3D(Basis(), Vector3(0, 0.262, 0)), Color("5c4520"), 0.0)
			for k in 9:
				var a := PI * k / 8.0
				Formes._prim(st, Formes._boule(0.024, 5, 4), Transform3D(Basis(), Vector3(cos(a) * 0.24, 0.27 + sin(a) * 0.22, 0)), Color("9a7639"), 0.0)
		"lit_bois", "grand_lit":
			var l := 1.02 if t == "lit_bois" else 1.62
			for sz in [-1.0, 1.0]:
				var hh := 0.98 if sz < 0.0 else 0.62
				for sx in [-1.0, 1.0]:
					_pl(st, Vector3(0.11, hh, 0.11), Vector3(sx * l * 0.5, hh * 0.5, sz * 1.02), SOMBRE)
					Formes._prim(st, Formes._boule(0.075, 8, 5), Transform3D(Basis(), Vector3(sx * l * 0.5, hh + 0.05, sz * 1.02)), BOIS, 0.0)
				_pl(st, Vector3(l - 0.05, hh * 0.5, 0.06), Vector3(0, hh * 0.68, sz * 1.02), CLAIR)
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.07, 0.2, 2.0), Vector3(sx * l * 0.5, 0.28, 0), BOIS)
			_pl(st, Vector3(l - 0.08, 0.2, 1.96), Vector3(0, 0.36, 0), DRAP, Vector3.ZERO, 0.0)
			_pl(st, Vector3(l + 0.02, 0.1, 1.3), Vector3(0, 0.465, 0.33), LAINE, Vector3.ZERO, 0.0)
			_pl(st, Vector3(l + 0.03, 0.105, 0.17), Vector3(0, 0.468, -0.38), DRAP.lightened(0.04), Vector3.ZERO, 0.0)
			for sx in ([0.0] if t == "lit_bois" else [-0.38, 0.38]):
				_coussin(st, Vector3(0.62, 0.17, 0.36), Vector3(sx, 0.52, -0.74), DRAP.lightened(0.05))
		"berceau":
			for sz in [-1.0, 1.0]:
				_pl(st, Vector3(0.5, 0.42, 0.05), Vector3(0, 0.36, sz * 0.4), BOIS)
				_pl(st, Vector3(0.6, 0.06, 0.06), Vector3(0, 0.06, sz * 0.34), SOMBRE)
				for sx in [-1.0, 1.0]:
					_pl(st, Vector3(0.12, 0.05, 0.06), Vector3(sx * 0.32, 0.085, sz * 0.34), SOMBRE, Vector3(0, 0, sx * 0.5))
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.04, 0.3, 0.8), Vector3(sx * 0.24, 0.32, 0), CLAIR, Vector3(0, 0, sx * -0.16))
			_pl(st, Vector3(0.42, 0.1, 0.74), Vector3(0, 0.29, 0), DRAP)
			_pl(st, Vector3(0.44, 0.06, 0.44), Vector3(0, 0.36, 0.12), Color("7f9cb4"))
			_coussin(st, Vector3(0.28, 0.1, 0.18), Vector3(0, 0.38, -0.25), DRAP.lightened(0.05))
		"paravent":
			for k in 3:
				var x := (k - 1) * 0.56
				var r := 0.32 * (1.0 if k % 2 == 0 else -1.0)
				var b := Basis(Vector3.UP, r)
				var c := Vector3(x, 0.86, 0)
				Formes._prim(st, Formes._boite(Vector3(0.5, 1.5, 0.02)), Transform3D(b, c), DRAP if k != 1 else DRAP.darkened(0.05), 0.0)
				for sx in [-1.0, 1.0]:
					Formes._prim(st, Formes._boite(Vector3(0.055, 1.72, 0.055)), Transform3D(b, c + b * Vector3(sx * 0.27, 0, 0)), SOMBRE, 0.0)
				for y in [-0.76, 0.76]:
					Formes._prim(st, Formes._boite(Vector3(0.52, 0.06, 0.045)), Transform3D(b, c + Vector3(0, y, 0)), BOIS, 0.0)
				Formes._prim(st, Formes._boule(0.13, 10, 6), Transform3D(b.scaled_local(Vector3(1, 1, 0.1)), c + b * Vector3(0, 0.1, 0.012)), LAINE, 0.0)
		"pot_fleurs":
			Formes._prim(st, Formes._cyl(0.19, 0.13, 0.26, 11), Transform3D(Basis(), Vector3(0, 0.13, 0)), Color("b06a45"), 0.0)
			Formes._prim(st, Formes._cyl(0.215, 0.205, 0.06, 11), Transform3D(Basis(), Vector3(0, 0.25, 0)), Color("bd7851"), 0.0)
			Formes._prim(st, Formes._cyl(0.18, 0.18, 0.01, 11), Transform3D(Basis(), Vector3(0, 0.282, 0)), Color("3d2c1e"), 0.0)
			_fleurs(st, Vector3(0, 0.28, 0), 7, Vector2(0.24, 0.24), 0.26, 1)
		"jardiniere":
			_pl(st, Vector3(1.1, 0.26, 0.32), Vector3(0, 0.16, 0), BOIS)
			for sx in [-0.5, 0.5]:
				_pl(st, Vector3(0.07, 0.34, 0.38), Vector3(sx, 0.17, 0), SOMBRE)
			_pl(st, Vector3(1.0, 0.02, 0.26), Vector3(0, 0.29, 0), Color("3d2c1e"))
			_fleurs(st, Vector3(0, 0.29, 0), 14, Vector2(0.94, 0.2), 0.2, 3)
		"livres":
			var tons := [Color("7a2f2a"), Color("2f4a6a"), Color("3f5f3a"), Color("8a6a34")]
			for k in 4:
				_pl(st, Vector3(0.3 - 0.02 * k, 0.055, 0.22), Vector3(0.01 * (k % 2), 0.03 + k * 0.058, 0), tons[k], Vector3(0, 0.35 * ((k * 7) % 3 - 1), 0))
				_pl(st, Vector3(0.28 - 0.02 * k, 0.038, 0.215), Vector3(0.018, 0.03 + k * 0.058, 0.006), DRAP, Vector3(0, 0.35 * ((k * 7) % 3 - 1), 0))
		"tonnelet":
			for sx in [-0.22, 0.22]:
				for sz in [-1.0, 1.0]:
					_pl(st, Vector3(0.06, 0.62, 0.06), Vector3(sx, 0.28, sz * 0.14), SOMBRE, Vector3(sz * -0.42, 0, 0))
			_tonneau(st, 0.21, 0.62, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.66, 0)))
			Formes._prim(st, Formes._cyl(0.02, 0.02, 0.12, 6), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.36, 0.55, 0)), BRONZE, 0.0)
		"ratelier":
			for sx in [-1.0, 1.0]:
				_pl(st, Vector3(0.09, 1.3, 0.12), Vector3(sx * 0.62, 0.65, 0), SOMBRE)
				_pl(st, Vector3(0.12, 0.08, 0.5), Vector3(sx * 0.62, 0.05, 0), SOMBRE)
			for y in [0.45, 1.1]:
				_pl(st, Vector3(1.26, 0.09, 0.1), Vector3(0, y, 0.02), BOIS)
			for k in 4:
				var x := -0.42 + k * 0.28
				_pl(st, Vector3(0.05, 1.42, 0.05), Vector3(x, 0.74, 0.11), CLAIR, Vector3(-0.1, 0, 0.02 * (k % 2)))
				Formes._prim(st, Formes._boite(Vector3(0.16, 0.13, 0.05) if k % 2 == 0 else Vector3(0.05, 0.34, 0.03)), Transform3D(Basis(Vector3.RIGHT, -0.1), Vector3(x, 1.42 + 0.06 * (k % 2), 0.045)), Color("8b9097"), 0.0)
		"chandelier":
			for k in 3:
				var a := TAU * k / 3.0
				_pl(st, Vector3(0.3, 0.035, 0.05), Vector3(cos(a) * 0.14, 0.05, sin(a) * 0.14), FER, Vector3(0, -a, 0.2))
			Formes._prim(st, Formes._cyl(0.022, 0.03, 1.3, 7), Transform3D(Basis(), Vector3(0, 0.72, 0)), FER, 0.0)
			for k in 3:
				var a := TAU * k / 3.0 + 0.5
				_pl(st, Vector3(0.22, 0.025, 0.03), Vector3(cos(a) * 0.11, 1.28, sin(a) * 0.11), FER, Vector3(0, -a, 0.18))
				Formes._prim(st, Formes._cyl(0.026, 0.028, 0.13, 7), Transform3D(Basis(), Vector3(cos(a) * 0.21, 1.385, sin(a) * 0.21)), DRAP, 0.0)
				Formes._prim(st, Formes._cyl(0.055, 0.03, 0.025, 8), Transform3D(Basis(), Vector3(cos(a) * 0.21, 1.31, sin(a) * 0.21)), FER.lightened(0.1), 0.0)
			Formes._prim(st, Formes._cyl(0.028, 0.03, 0.13, 7), Transform3D(Basis(), Vector3(0, 1.43, 0)), DRAP, 0.0)
		"bougeoir":
			Formes._prim(st, Formes._cyl(0.09, 0.1, 0.02, 10), Transform3D(Basis(), Vector3(0, 0.012, 0)), BRONZE, 0.0)
			Formes._prim(st, Formes._cyl(0.02, 0.035, 0.08, 8), Transform3D(Basis(), Vector3(0, 0.06, 0)), BRONZE, 0.0)
			Formes._prim(st, Formes._cyl(0.026, 0.028, 0.13, 8), Transform3D(Basis(), Vector3(0, 0.165, 0)), DRAP, 0.0)
		"lanterne_murale":
			_pl(st, Vector3(0.12, 0.34, 0.03), Vector3(0, 0.08, 0.015), SOMBRE)
			_pl(st, Vector3(0.04, 0.04, 0.26), Vector3(0, 0.19, 0.13), FER)
			_pl(st, Vector3(0.03, 0.2, 0.03), Vector3(0, 0.1, 0.09), FER, Vector3(0.8, 0, 0))
			_pl(st, Vector3(0.2, 0.025, 0.2), Vector3(0, -0.2, 0.24), FER)
			Formes._prim(st, Formes._cyl(0.02, 0.15, 0.1, 4), Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, 0.12, 0.24)), FER, 0.0)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					Formes._prim(st, Formes._boite(Vector3(0.018, 0.27, 0.018)), Transform3D(Basis(), Vector3(sx * 0.085, -0.065, 0.24 + sz * 0.085)), FER, 0.0)
			Formes._prim(st, Formes._cyl(0.026, 0.028, 0.1, 6), Transform3D(Basis(), Vector3(0, -0.14, 0.24)), DRAP, 0.0)
		"portemanteau":
			_pl(st, Vector3(0.88, 0.14, 0.035), Vector3(0, 0.06, 0.018), BOIS)
			for k in 4:
				_pl(st, Vector3(0.035, 0.035, 0.13), Vector3(-0.33 + k * 0.22, 0.05, 0.09), SOMBRE, Vector3(-0.35, 0, 0))
			_pl(st, Vector3(0.24, 0.4, 0.07), Vector3(-0.33, -0.16, 0.09), Color("55704a"), Vector3(0.06, 0, 0.03))
			Formes._prim(st, Formes._cyl(0.1, 0.13, 0.1, 9), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.33, 0.0, 0.13)), Color("6b4a2e"), 0.0)
		"miroir":
			Formes._prim(st, Formes._cyl(0.24, 0.24, 0.04, 18), Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled_local(Vector3(1, 1, 1.6)), Vector3(0, 0, 0.02)), SOMBRE, 0.0)
			Formes._prim(st, Formes._cyl(0.2, 0.2, 0.05, 18), Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled_local(Vector3(1, 1, 1.68)), Vector3(0, 0, 0.022)), Color("bccad2"), 0.0)
			Formes._prim(st, Formes._boule(0.045, 7, 5), Transform3D(Basis(), Vector3(0, 0.39, 0.03)), BRONZE, 0.0)
		"blason":
			for k in 7:
				var y := 0.3 - k * 0.09
				var l := 0.52 if k < 3 else 0.52 * sqrt(maxf(0.0, 1.0 - pow((k - 2.5) / 4.6, 2.0)))
				_pl(st, Vector3(l, 0.094, 0.05), Vector3(0, y, 0.025), BRONZE)
				_pl(st, Vector3(maxf(l - 0.08, 0.05), 0.094, 0.05), Vector3(0, y - (0.0 if k > 0 else 0.03), 0.034), LAINE if (k / 2) % 2 == 0 else Color("2c4a86"))
			Formes._prim(st, Formes._boule(0.07, 9, 6), Transform3D(Basis().scaled(Vector3(1, 1, 0.5)), Vector3(0, 0.05, 0.07)), BRONZE, 0.0)


## Ce qui traîne sur une étagère : pots, livres, petites boîtes.
static func _bibelots(st: SurfaceTool, ou: Vector3, l: float, graine: int) -> void:
	var tons := [Color("7a2f2a"), Color("2f4a6a"), Color("3f5f3a"), Color("8a6a34"), Color("6a4a72")]
	var x := -l * 0.44
	var k := graine
	while x < l * 0.4:
		k += 1
		match (k * 7 + graine) % 4:
			0, 1:
				for q in 4:
					var h := 0.2 + 0.05 * ((q * 5 + k) % 3)
					Formes._prim(st, Formes._boite(Vector3(0.035, h, 0.16)), Transform3D(Basis(Vector3.BACK, 0.0 if q < 3 else -0.18), ou + Vector3(x + q * 0.042, h * 0.5, 0)), tons[(q + k) % tons.size()], 0.0)
				x += 0.26
			2:
				Formes._prim(st, Formes._cyl(0.045, 0.07, 0.15, 9), Transform3D(Basis(), ou + Vector3(x + 0.05, 0.075, 0)), Color("b06a45"), 0.0)
				Formes._prim(st, Formes._cyl(0.05, 0.05, 0.02, 9), Transform3D(Basis(), ou + Vector3(x + 0.05, 0.16, 0)), CLAIR, 0.0)
				x += 0.2
			3:
				_pl(st, Vector3(0.2, 0.12, 0.16), ou + Vector3(x + 0.08, 0.06, 0), CLAIR)
				x += 0.28
