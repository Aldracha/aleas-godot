class_name FormesBatiments
extends RefCounted
## Construction (phase A) : modèles provisoires des modules, dessinés par le code (formes simples, style low-poly).
## Ils seront remplaçables par des modèles Blender (.glb) de Cédric ou Claude, au même nom de module
## (modeles/batiments/<module>.glb), sans toucher au reste. Repère d'un module :
## - « case » (sol, plancher, toit, escalier, échelle) : centré sur la case de 2 x 2 m, y = 0 au plancher ;
##   un module orienté monte vers -z (toit, escalier) ou s'appuie contre le côté -z (échelle) ;
## - « bord » (mur, pignon) : le long de x, de -1 à +1, y = 0 au pied du mur.

const COULEURS := {
	"clayonnage": Color("9a7b52"), "bois": Color("8a6440"), "poteau": Color("5e4430"), "pierre": Color("8f8b82"),
	"pierre_sombre": Color("6f6b64"), "terre": Color("7d5f3e"), "plancher": Color("a47c50"), "chaume": Color("a88745"),
	"tuile": Color("a4502f"), "volet": Color("4f6b4a"), "porte": Color("5a3d26"), "fondation": Color("7b766c"),
	"colombage": Color("e2d6bb"), "pan_bois": Color("4a3424"), "brique": Color("9c4a32"), "joint": Color("cfc3a8"),
	"pierre_taille": Color("b9b09d"), "rondins": Color("7a5636"), "bardeaux": Color("6d4a32"), "dalle": Color("9a968c"),
	"pave": Color("817c72"), "cloison": Color("b08a5c"), "mortier": Color("a39a86"), "pierre_claire": Color("a8a294"),
}
## Ouverture d'un mur : [demi-largeur, bas, haut].
const OUVERTURES := {"porte": [0.5, 0.0, 2.2], "fenetre": [0.4, 1.0, 2.0], "vitrine": [0.8, 0.65, 2.35], "baie": [0.75, 0.0, 2.45], "comptoir": [0.8, 1.0, 2.35]}
const COIN := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]      # coin gardé d'une demi-case (x, z)

static var _cache := {}
static var _memoire := {}
static var _simple := false          # version allégée : vue de loin et ombres portées (sans pierres, tuiles ni pans de bois fins)


static func matiere(t: String) -> String:
	for m in ["cloison", "clayonnage", "colombage", "brique", "pierre_taille", "rondins", "pierre", "bois"]:
		if t.contains(m):
			return m
	return "bois"


static func epaisseur(t: String) -> float:
	return {"cloison": 0.1, "clayonnage": 0.16, "bois": 0.2, "pierre": 0.4, "colombage": 0.22, "brique": 0.3, "pierre_taille": 0.45, "rondins": 0.32}[matiere(t)]


## Le modèle d'un module (mis en cache : un toit ou un pignon dépend aussi de ses hauteurs).
static func mesh(m: Dictionary) -> Mesh:
	var cle := _cle(m)
	if _cache.has(cle):
		return _cache[cle]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var t: String = m.t
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	var demi := sqrt(2.0) if int(m.get("c", 0)) >= 4 else 1.0       # demi-longueur d'un côté : un biais est plus long
	if t.begins_with("mur_"):
		_mur(st, t, demi, variante(m), int(m.get("n", 0)) > 0)
	elif t.begins_with("portique") or t == "garde_corps":
		_portique(st, t, demi)
	elif t.begins_with("pignon_"):
		_pignon(st, t, float(h[0]), float(h[1]), float(h[2]), demi)
	elif t.begins_with("toit_"):
		_toit(st, t, float(h[0]), float(h[1]), float(h[2]), m.get("b", [0.0, 0.0]), m.get("r", []), int(m.get("e", 1)) == 0)
	else:
		match t:
			"sol_terre":
				Formes._prim(st, Formes._boite(Vector3(2.0, 0.3, 2.0)), _tr(0, -0.15, 0), COULEURS.terre, 0.0)
			"sol_dalles":
				Formes._prim(st, Formes._boite(Vector3(2.0, 0.28, 2.0)), _tr(0, -0.15, 0), COULEURS.joint.darkened(0.3), 0.0)
				for a in 3:
					for b in 3:
						Formes._prim(st, Formes._boite(Vector3(0.62, 0.06, 0.62)), _tr(-0.66 + 0.66 * a, -0.02, -0.66 + 0.66 * b),
							COULEURS.dalle.darkened(0.06 * ((a + b * 2) % 3)))
			"sol_paves":
				Formes._prim(st, Formes._boite(Vector3(2.0, 0.28, 2.0)), _tr(0, -0.15, 0), COULEURS.terre.darkened(0.2), 0.0)
				for a in 6:
					for b in 6:
						var dx := 0.15 if b % 2 == 0 else 0.0
						if a == 5 and dx > 0.0:
							continue
						Formes._prim(st, Formes._boite(Vector3(0.28, 0.07, 0.28)), _tr(-0.83 + 0.33 * a + dx, -0.02, -0.83 + 0.33 * b),
							COULEURS.pave.darkened(0.05 * ((a * 7 + b * 3) % 4)), 0.02)
			"plancher":
				for k in 4:
					Formes._prim(st, Formes._boite(Vector3(2.0, 0.12, 0.5)), _tr(0, -0.06, -0.75 + 0.5 * k),
						COULEURS.plancher.darkened(0.06 * (k % 2)))
			"trappe":
				for b in [[Vector3(2.0, 0.12, 0.55), Vector3(0, -0.06, -0.725)], [Vector3(2.0, 0.12, 0.55), Vector3(0, -0.06, 0.725)],
						[Vector3(0.55, 0.12, 0.9), Vector3(-0.725, -0.06, 0)], [Vector3(0.55, 0.12, 0.9), Vector3(0.725, -0.06, 0)]]:
					Formes._prim(st, Formes._boite(b[0]), Transform3D(Basis(), b[1]), COULEURS.plancher)
			"tremie":                                 # l'ouverture elle-même ne se dessine pas ; ce cadre la montre pendant qu'on la place
				for b in [[Vector3(2.0, 0.12, 0.08), Vector3(0, -0.06, -0.96)], [Vector3(2.0, 0.12, 0.08), Vector3(0, -0.06, 0.96)],
						[Vector3(0.08, 0.12, 1.84), Vector3(-0.96, -0.06, 0)], [Vector3(0.08, 0.12, 1.84), Vector3(0.96, -0.06, 0)]]:
					Formes._prim(st, Formes._boite(b[0]), Transform3D(Basis(), b[1]), COULEURS.poteau)
			"escalier":
				# 3 m de long pour monter 3 m (Batiments.LONG_ESCALIER) : du bord d'arrivée (z = -1) à 1 m dans la case de devant ;
				# un sol dessous, des marches de bois sur deux limons, une main courante de chaque côté
				Formes._prim(st, Formes._boite(Vector3(2.0, 0.11, 2.0)), _tr(0, -0.065, 0), COULEURS.plancher.darkened(0.08), 0.0)
				var pente := Basis(Vector3.RIGHT, PI / 4.0)
				for k in 14:
					var y := 3.0 * (k + 1) / 14.0
					Formes._prim(st, Formes._boite(Vector3(1.5, 0.06, 0.27)), _tr(0, y - 0.03, 2.0 - 3.0 * (k + 0.5) / 14.0), COULEURS.plancher.darkened(0.05 * (k % 2)))
				for x in [-0.72, 0.72]:
					Formes._prim(st, Formes._boite(Vector3(0.09, 0.2, 4.1)), Transform3D(pente, Vector3(x, 1.38, 0.5)), COULEURS.poteau)
					Formes._prim(st, Formes._boite(Vector3(0.08, 0.08, 4.1)), Transform3D(pente, Vector3(x, 2.4, 0.5)), COULEURS.poteau)
					for q in 4:
						Formes._prim(st, Formes._boite(Vector3(0.06, 0.95, 0.06)), _tr(x, 0.55 + 0.95 * q, 1.9 - 0.95 * q), COULEURS.poteau)
			"echelle":
				for x in [-0.28, 0.28]:
					Formes._prim(st, Formes._boite(Vector3(0.07, 3.3, 0.07)), _tr(x, 1.65, -0.85), COULEURS.poteau)
				for k in 10:
					Formes._prim(st, Formes._boite(Vector3(0.56, 0.05, 0.05)), _tr(0, 0.3 + 0.3 * k, -0.85), COULEURS.bois)
	if m.has("q") and demi == 1.0:
		st = _demi_case(st, m)
	st.generate_normals()
	_memoire[cle] = FormeMemoire.new(st.commit_to_arrays())
	var res := st.commit()
	_cache[cle] = res
	return res


static func _cle(m: Dictionary) -> String:
	return ("loin " if _simple else "") + str(m.t) + _cle_variante(m) + (str(m.h) if m.has("h") else "") + ("q%d" % _coin_local(m) if m.has("q") and int(m.get("c", 0)) < 4 else "") + ("b" if int(m.get("c", 0)) >= 4 else "") + (str(m.b) if m.has("b") else "") + (str(m.r) if m.has("r") else "") + ("e" if m.has("e") else "")


## Deux murs voisins ne se ressemblent pas : pans de bois et appareil de pierre changent avec la place dans le bâtiment.
static func variante(m: Dictionary) -> int:
	return posmod(int(m.get("i", 0)) * 7 + int(m.get("j", 0)) * 5 + int(m.get("n", 0)) * 4 + int(m.get("c", 0)), 3)


static func _cle_variante(m: Dictionary) -> String:
	if not str(m.t).begins_with("mur_"):
		return ""
	var mat := matiere(str(m.t))
	return ("v%d" % variante(m) if mat in ["colombage", "pierre"] else "") + ("u" if mat == "colombage" and int(m.get("n", 0)) > 0 else "")


## Coin gardé, vu depuis le module (un pan de toit est tourné vers son côté haut).
static func _coin_local(m: Dictionary) -> int:
	return posmod(int(m.q) - int(m.get("c", 0)), 4)


## Coupe un module « case » en diagonale : on garde le triangle du coin q, et l'on ferme la tranche.
static func _demi_case(st: SurfaceTool, m: Dictionary) -> SurfaceTool:
	st.index()
	st.deindex()
	var tab := st.commit_to_arrays()
	var pts: PackedVector3Array = tab[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = tab[Mesh.ARRAY_COLOR]
	var n2: Vector2 = COIN[_coin_local(m)].normalized()
	var toit := str(m.t).begins_with("toit_")
	var bord := 0.12 if toit else 0.0                   # le toit déborde un peu du mur en biais
	var res := SurfaceTool.new()
	res.begin(Mesh.PRIMITIVE_TRIANGLES)
	res.set_smooth_group(-1)
	var f := func(p: Vector3) -> float: return p.x * n2.x + p.z * n2.y + bord
	for k in range(0, pts.size(), 3):
		var garde := []
		for a in 3:
			var p := pts[k + a]
			var q := pts[k + (a + 1) % 3]
			var dp: float = f.call(p)
			var dq: float = f.call(q)
			if dp >= 0.0:
				garde.append(p)
			if (dp >= 0.0) != (dq >= 0.0):
				garde.append(p.lerp(q, dp / (dp - dq)))
		for a in range(1, garde.size() - 1):
			for v in [garde[0], garde[a], garde[a + 1]]:
				res.set_color(cols[k])
				res.add_vertex(v)
	# la tranche : une planche de rive le long du biais, qui suit la pente du toit (ou ferme l'épaisseur du sol)
	var u := Vector2(-n2.y, n2.x) * sqrt(2.0)
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	var haut := func(q: Vector2) -> float:
		return lerpf(float(h[0]), float(h[1]), 1.0 - q.y) if q.y > 0.0 else lerpf(float(h[1]), float(h[2]), -q.y)
	var ep := 0.34 if m.t == "toit_chaume" else (0.2 if toit else 0.3 if str(m.t).begins_with("sol_") else 0.12)
	var c := Color("5e4430") if toit else (COULEURS.plancher as Color).darkened(0.15) if m.t == "plancher" else (COULEURS.fondation as Color)
	var milieux := [-u, Vector2.ZERO, u]
	for k in 2:
		var a: Vector2 = milieux[k] - n2 * bord
		var b: Vector2 = milieux[k + 1] - n2 * bord
		var ya: float = (haut.call(milieux[k]) + ep * 0.95) if toit else 0.0
		var yb: float = (haut.call(milieux[k + 1]) + ep * 0.95) if toit else 0.0
		var A := Vector3(a.x, ya, a.y)
		var B := Vector3(b.x, yb, b.y)
		var D := Vector3(0, ep, 0)
		_quad(res, [A, B, B - D, A - D], c)
		_quad(res, [B, A, A - D, B - D], c)
	return res


## Le même modèle, en mémoire seulement : pour l'assemblage.
static func en_memoire(m: Dictionary) -> FormeMemoire:
	var cle := _cle(m)
	if not _memoire.has(cle):
		mesh(m)
	return _memoire[cle]


static func _tr(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))


static func ouverture(t: String) -> String:
	for o in OUVERTURES:
		if t.ends_with("_" + o):
			return o
	return ""


static func _mur(st: SurfaceTool, t: String, demi := 1.0, v := 0, etage := false) -> void:
	var mat := matiere(t)
	var ep := epaisseur(t)
	var c: Color = COULEURS[mat]
	var L := 2.0 * demi + ep     # dépasse d'une demi-épaisseur aux deux bouts : les angles se ferment
	var o := ouverture(t)
	var pieces := []             # [taille, centre]
	var O: Array = OUVERTURES.get(o, [0.0, 0.0, 0.0])
	if o == "":
		pieces = [[Vector3(L, 3.0, ep), Vector3(0, 1.5, 0)]]
	else:
		var lx: float = L / 2.0 - O[0]
		for sg in [-1.0, 1.0]:
			pieces.append([Vector3(lx, 3.0, ep), Vector3(sg * (O[0] + lx / 2.0), 1.5, 0)])
		pieces.append([Vector3(O[0] * 2.0, 3.0 - O[2], ep), Vector3(0, (3.0 + O[2]) / 2.0, 0)])
		if O[1] > 0.0:
			pieces.append([Vector3(O[0] * 2.0, O[1], ep), Vector3(0, O[1] / 2.0, 0)])
	for p in pieces:
		Formes._prim(st, Formes._boite(p[0]), Transform3D(Basis(), p[1]), c if mat != "pierre" or _simple else COULEURS.mortier, 0.0)
		_decor_piece(st, mat, p[0], p[1], ep, v)
	match mat if not _simple or mat == "colombage" else "":
		"pierre":
			if o != "":                       # linteau et jambages de grosses pierres claires
				Formes._prim(st, Formes._boite(Vector3(O[0] * 2.0 + 0.5, 0.24, ep + 0.1)), _tr(0, O[2] + 0.12, 0), COULEURS.pierre_claire)
				for sg in [-1.0, 1.0]:
					var y := O[1] as float
					var kk := 0
					while y < O[2] - 0.05:
						var h := minf(0.36, O[2] - y)
						var l := 0.3 if kk % 2 == 0 else 0.2
						Formes._prim(st, Formes._boite(Vector3(l, h - 0.02, ep + 0.08)), _tr(sg * (O[0] + l * 0.5), y + h * 0.5, 0), (COULEURS.pierre_claire as Color).darkened(0.05 * (kk % 2)))
						y += h
						kk += 1
		"colombage":
			# pans de bois : poteaux, sablière, lisse, et croix de Saint-André dans les panneaux pleins
			for x in [-demi, demi]:
				Formes._prim(st, Formes._boite(Vector3(0.18, 3.0, ep + 0.04)), _tr(x, 1.5, 0), COULEURS.pan_bois)
			for y in ([0.08, 1.5, 2.92] if o == "" else [0.08, 2.92]):
				Formes._prim(st, Formes._boite(Vector3(L if y > 1.0 or O[1] > 0.0 or o == "" else 0.02, 0.14, ep + 0.04)), _tr(0, y, 0), COULEURS.pan_bois)
			if etage and not _simple:         # les abouts de solives, sous l'étage
				for k in 5:
					Formes._prim(st, Formes._boite(Vector3(0.13, 0.15, ep + 0.2)), _tr((-0.8 + 0.4 * k) * demi, -0.02, 0), (COULEURS.pan_bois as Color).lightened(0.06 * (k % 2)))
			if o == "" and v == 0:
				# croix de Saint-André en bas, deux décharges en haut
				for s in [-1.0, 1.0]:
					Formes._prim(st, Formes._boite(Vector3(1.6 * demi, 0.13, ep + 0.03)), Transform3D(Basis(Vector3.BACK, s * 0.72 / demi), Vector3(0, 0.79, 0)), COULEURS.pan_bois)
					Formes._prim(st, Formes._boite(Vector3(0.13, 1.42, ep + 0.03)), Transform3D(Basis(Vector3.BACK, s * 0.42), Vector3(s * 0.56 * demi, 2.2, 0)), COULEURS.pan_bois)
			elif o == "" and v == 1:
				# trois potelets, et une grande écharpe
				for x in [-0.5, 0.0, 0.5]:
					Formes._prim(st, Formes._boite(Vector3(0.12, 2.8, ep + 0.03)), Transform3D(Basis(Vector3.BACK, 0.02 * signf(x)), Vector3(x * demi, 1.5, 0)), COULEURS.pan_bois)
				Formes._prim(st, Formes._boite(Vector3(2.02 * demi, 0.13, ep + 0.035)), Transform3D(Basis(Vector3.BACK, 0.62 / demi), Vector3(0, 2.2, 0)), COULEURS.pan_bois)
			elif o == "":
				# losange au milieu, briques de remplissage en bas
				for s in [-1.0, 1.0]:
					for s2 in [-1.0, 1.0]:
						Formes._prim(st, Formes._boite(Vector3(0.92, 0.12, ep + 0.03)), Transform3D(Basis(Vector3.BACK, s * s2 * -0.78), Vector3(s * 0.31, 2.2 + s2 * 0.31, 0)), COULEURS.pan_bois)
				Formes._prim(st, Formes._boite(Vector3(0.12, 1.4, ep + 0.03)), _tr(0, 0.78, 0), COULEURS.pan_bois)
				for k in (9 if not _simple else 0):
					for x in 4:
						if (k + x) % 2 == 0:
							Formes._prim(st, Formes._boite(Vector3(0.36, 0.12, ep + 0.012)), Transform3D(Basis(Vector3.BACK, 0.5 if x < 2 else -0.5), Vector3(-0.66 + x * 0.44, 0.24 + k * 0.14, 0)),
								(COULEURS.brique as Color).lightened(0.05 * ((k * 3 + x) % 3)))
			else:
				for x in [-O[0] - 0.05, O[0] + 0.05]:
					Formes._prim(st, Formes._boite(Vector3(0.14, 3.0, ep + 0.03)), _tr(x, 1.5, 0), COULEURS.pan_bois)
				if O[1] > 0.0:
					Formes._prim(st, Formes._boite(Vector3(L, 0.12, ep + 0.035)), _tr(0, O[1] - 0.06, 0), COULEURS.pan_bois)
		"rondins":
			# bouts de rondins croisés aux angles
			for x in [-demi - ep * 0.3, demi + ep * 0.3]:
				for k in 9:
					Formes._prim(st, Formes._cyl(0.16, 0.16, ep + 0.25, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 0.17 + 0.33 * k, 0)), COULEURS.rondins.lightened(0.1))
		"bois", "clayonnage":
			for x in [-demi, demi]:
				Formes._prim(st, Formes._boite(Vector3(0.2, 3.0, ep + 0.06)), _tr(x, 1.5, 0), COULEURS.poteau)
			Formes._prim(st, Formes._boite(Vector3(L, 0.16, ep + 0.06)), _tr(0, 2.92, 0), COULEURS.poteau)
		"cloison":
			for y in [0.06, 2.94]:
				Formes._prim(st, Formes._boite(Vector3(L if y > 1.0 or o == "" else 0.02, 0.12, ep + 0.03)), _tr(0, y, 0), COULEURS.poteau)
			for k in 9:                       # joints des planches
				var x := (-0.8 + 0.2 * k) * demi
				if o == "" or absf(x) > 0.55:
					Formes._prim(st, Formes._boite(Vector3(0.015, 2.8, ep + 0.008)), _tr(x, 1.5, 0), COULEURS.cloison.darkened(0.3))
	match o:
		"fenetre":
			Formes._prim(st, Formes._boite(Vector3(0.9, 0.06, ep + 0.14)), _tr(0, 1.0, 0), COULEURS.poteau)       # appui
			for s in [-1.0, 1.0]:                # volets de planches, un peu entrouverts
				var bv := Basis(Vector3.UP, s * -0.16)
				for k in 3:
					Formes._prim(st, Formes._boite(Vector3(0.128, 0.97, 0.035)), Transform3D(bv, Vector3(s * 0.62, 1.5, ep / 2.0 + 0.07) + bv * Vector3((k - 1) * 0.133, 0, 0)), (COULEURS.volet as Color).lightened(0.05 * (k % 2)))
				for y in [-0.3, 0.3]:
					Formes._prim(st, Formes._boite(Vector3(0.38, 0.07, 0.02)), Transform3D(bv, Vector3(s * 0.62, 1.5 + y, ep / 2.0 + 0.095)), (COULEURS.volet as Color).darkened(0.2))
			Formes._prim(st, Formes._boite(Vector3(0.05, 1.0, 0.05)), _tr(0, 1.5, 0), COULEURS.poteau)         # croisée
			Formes._prim(st, Formes._boite(Vector3(0.8, 0.05, 0.05)), _tr(0, 1.58, 0), COULEURS.poteau)
		"porte":
			for x in [-0.53, 0.53]:             # l'huisserie
				Formes._prim(st, Formes._boite(Vector3(0.08, 2.2, ep + 0.05)), _tr(x, 1.1, 0), COULEURS.poteau)
			Formes._prim(st, Formes._boite(Vector3(1.14, 0.09, ep + 0.05)), _tr(0, 2.22, 0), COULEURS.poteau)
		"baie":
			for x in [-0.78, 0.78]:
				Formes._prim(st, Formes._boite(Vector3(0.12, 2.45, ep + 0.07)), _tr(x, 1.225, 0), COULEURS.poteau)
				Formes._prim(st, Formes._boite(Vector3(0.09, 0.62, 0.1)), Transform3D(Basis(Vector3.BACK, signf(x) * 0.78), Vector3(x * 0.72, 2.2, 0)), COULEURS.poteau)
			Formes._prim(st, Formes._boite(Vector3(1.86, 0.18, ep + 0.09)), _tr(0, 2.5, 0), COULEURS.poteau)
		"vitrine":
			# un grand châssis à croisillons, un appui large pour montrer la marchandise, un petit toit au-dessus
			for x in [-0.8, 0.8]:
				Formes._prim(st, Formes._boite(Vector3(0.1, 1.8, ep + 0.08)), _tr(x, 1.5, 0), COULEURS.poteau)
			for y in [0.62, 2.38]:
				Formes._prim(st, Formes._boite(Vector3(1.74, 0.1, ep + 0.08)), _tr(0, y, 0), COULEURS.poteau)
			for x in [-0.48, -0.16, 0.16, 0.48]:
				Formes._prim(st, Formes._boite(Vector3(0.035, 1.7, 0.05)), _tr(x, 1.5, ep * 0.2), COULEURS.pan_bois)
			for y in [1.07, 1.5, 1.93]:
				Formes._prim(st, Formes._boite(Vector3(1.6, 0.035, 0.05)), _tr(0, y, ep * 0.2), COULEURS.pan_bois)
			Formes._prim(st, Formes._boite(Vector3(1.8, 0.06, 0.34)), _tr(0, 0.68, ep / 2.0 + 0.12), COULEURS.plancher)
			_auvent(st, 2.62, ep, 0.45)
		"comptoir":
			# le volet du bas sert de comptoir, celui du haut est relevé en auvent
			Formes._prim(st, Formes._boite(Vector3(1.84, 0.08, ep + 0.62)), _tr(0, 1.02, 0.2), COULEURS.plancher)
			for x in [-0.72, 0.72]:
				Formes._prim(st, Formes._boite(Vector3(0.07, 0.5, 0.07)), Transform3D(Basis(Vector3.RIGHT, 0.78), Vector3(x, 0.8, ep / 2.0 + 0.2)), COULEURS.poteau)
				Formes._prim(st, Formes._boite(Vector3(0.1, 1.4, ep + 0.06)), _tr(signf(x) * 0.8, 1.7, 0), COULEURS.poteau)
			_auvent(st, 2.42, ep, 0.85)


## Un auvent de planches au-dessus d'une ouverture, soutenu par deux jambes de force.
static func _auvent(st: SurfaceTool, y: float, ep: float, avance: float) -> void:
	var ang := 0.42
	for k in 4:
		var l := avance / 4.0
		Formes._prim(st, Formes._boite(Vector3(1.95, 0.05, l + 0.03)), Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, y - (k + 0.5) * l * sin(ang), ep / 2.0 + (k + 0.5) * l * cos(ang))),
			(COULEURS.bardeaux as Color).lightened(0.08 * (k % 2)))
	for x in [-0.85, 0.85]:
		Formes._prim(st, Formes._boite(Vector3(0.05, 0.05, avance * 1.0)), Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(x, y - 0.32, ep / 2.0 + avance * 0.4)), COULEURS.poteau)


## Terrasses et halles : deux poteaux et une poutre (portique), un garde-corps, ou les deux.
static func _portique(st: SurfaceTool, t: String, demi: float) -> void:
	if t != "garde_corps":
		for x in [-demi, demi]:
			Formes._prim(st, Formes._boite(Vector3(0.2, 2.86, 0.2)), _tr(x, 1.43, 0), COULEURS.poteau, 0.02)
			Formes._prim(st, Formes._boite(Vector3(0.28, 0.16, 0.28)), _tr(x, 0.08, 0), COULEURS.pierre_sombre)
			Formes._prim(st, Formes._boite(Vector3(0.1, 0.8, 0.1)), Transform3D(Basis(Vector3.BACK, signf(x) * 0.78), Vector3(x - signf(x) * 0.27, 2.55, 0)), COULEURS.poteau)
		Formes._prim(st, Formes._boite(Vector3(demi * 2.0 + 0.2, 0.2, 0.2)), _tr(0, 2.9, 0), COULEURS.poteau)
	if t != "portique":
		for x in ([-demi, demi] if t == "garde_corps" else []):
			Formes._prim(st, Formes._boite(Vector3(0.12, 1.08, 0.12)), _tr(x, 0.54, 0), COULEURS.poteau)
		Formes._prim(st, Formes._boite(Vector3(demi * 2.0, 0.08, 0.13)), _tr(0, 1.0, 0), COULEURS.poteau)
		Formes._prim(st, Formes._boite(Vector3(demi * 2.0, 0.07, 0.07)), _tr(0, 0.16, 0), COULEURS.poteau)
		var n := roundi(demi * 7.0)
		for k in n:
			Formes._prim(st, Formes._boite(Vector3(0.05, 0.82, 0.05)), _tr(-demi + demi * 2.0 * (k + 0.5) / n, 0.58, 0), COULEURS.bois)


## Motif d'une matière sur un morceau de mur plein (taille t, centre c) : joints de briques ou de pierre, rainures des rondins.
static func _decor_piece(st: SurfaceTool, mat: String, t: Vector3, c: Vector3, ep: float, v := 0) -> void:
	if _simple:
		return
	var y0 := c.y - t.y / 2.0
	var y1 := c.y + t.y / 2.0
	var x0 := c.x - t.x / 2.0
	match mat:
		"brique":
			var h := 0.25
			var n := int(t.y / h)
			for k in range(1, n):
				Formes._prim(st, Formes._boite(Vector3(t.x, 0.025, ep + 0.012)), _tr(c.x, y0 + k * h, 0), COULEURS.joint)
			for k in n:
				var dec := 0.0 if k % 2 == 0 else 0.25
				var x := x0 + dec + 0.5
				while x < x0 + t.x - 0.02:
					Formes._prim(st, Formes._boite(Vector3(0.025, h - 0.02, ep + 0.012)), _tr(x, y0 + (k + 0.5) * h, 0), COULEURS.joint)
					x += 0.5
		"pierre":
			# un appareil de pierres inégales, qui dépassent plus ou moins du mortier ; d'un pan à l'autre (`v`), jamais d'autant : ils se
			# chevauchent aux bouts, et deux faces à la même place scintilleraient
			var y := y0
			var rang := v
			while y < y1 - 0.06:
				var h := minf([0.36, 0.28, 0.42, 0.32][(rang * 3 + v) % 4], y1 - y)
				if y1 - y - h < 0.12:
					h = y1 - y
				var x := x0
				var k := rang * 5 + v * 7
				while x < x0 + t.x - 0.04:
					k += 1
					var l := minf([0.42, 0.62, 0.34, 0.52, 0.72][(k * 7 + rang) % 5], x0 + t.x - x)
					if x0 + t.x - x - l < 0.16:
						l = x0 + t.x - x
					var ton: Color = [COULEURS.pierre, COULEURS.pierre_claire, COULEURS.pierre_sombre, COULEURS.pierre][(k * 11 + rang * 3) % 4]
					Formes._prim(st, Formes._boite(Vector3(l - 0.035, h - 0.035, ep + 0.035 + 0.03 * ((k * 5) % 3) + 0.005 * v)), _tr(x + l * 0.5, y + h * 0.5, 0), ton.lightened(0.035 * ((k * 3) % 3)), 0.0)
					x += l
				y += h
				rang += 1
		"pierre_taille":
			var hp := 0.5
			var np := int(round(t.y / hp))
			for k in range(1, np):
				Formes._prim(st, Formes._boite(Vector3(t.x, 0.035, ep + 0.015)), _tr(c.x, y0 + k * hp, 0), COULEURS.pierre_taille.darkened(0.25))
			for k in np:
				var x2 := x0 + (0.4 if k % 2 == 0 else 0.8)
				while x2 < x0 + t.x - 0.05:
					Formes._prim(st, Formes._boite(Vector3(0.035, hp - 0.03, ep + 0.015)), _tr(x2, y0 + (k + 0.5) * hp, 0), COULEURS.pierre_taille.darkened(0.25))
					x2 += 0.8
		"rondins":
			var hr := 0.33
			var y := y0 + hr
			while y < y1 - 0.05:
				Formes._prim(st, Formes._boite(Vector3(t.x, 0.05, ep + 0.04)), _tr(c.x, y, 0), COULEURS.rondins.darkened(0.3))
				y += hr


## Pignon : mur triangulaire (ou en trapèze) au-dessus du haut du mur, hauteurs h0, h1, h2 en x = -1, 0, +1.
static func _pignon(st: SurfaceTool, t: String, h0: float, h1: float, h2: float, demi := 1.0) -> void:
	var c: Color = COULEURS[matiere(t)]
	var e := epaisseur(t) / 2.0
	var xs := [-demi, 0.0, demi]
	var hs := [h0, h1, h2]
	for k in 2:
		var a := Vector2(xs[k], 0)
		var b := Vector2(xs[k + 1], 0)
		var bh := Vector2(xs[k + 1], hs[k + 1])
		var ah := Vector2(xs[k], hs[k])
		for z in [-e, e]:
			var face := [Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(bh.x, bh.y, z), Vector3(ah.x, ah.y, z)]
			if z < 0:
				face.reverse()
			_quad(st, face, c.darkened(0.05 if z < 0 else 0.0))
		# dessus (le long de la pente)
		_quad(st, [Vector3(ah.x, ah.y, -e), Vector3(bh.x, bh.y, -e), Vector3(bh.x, bh.y, e), Vector3(ah.x, ah.y, e)], c.darkened(0.1))
	if not matiere(t) in ["pierre", "brique", "pierre_taille"]:
		Formes._prim(st, Formes._boite(Vector3(0.16, maxf(h1, 0.05), 0.24)), _tr(0, h1 / 2.0, 0), COULEURS.pan_bois if matiere(t) == "colombage" else COULEURS.poteau)


static func _quad(st: SurfaceTool, p: Array, c: Color) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.add_vertex(p[i])


## Pan de toit sur une case : du bord bas (z = +1, hauteur h0) au milieu (h1) puis au bord haut (z = -1, h2).
## `coupe` : l'égout s'arrête au nu du mur (maison mitoyenne). `b` : débords de rive à gauche et à droite ; `r` : [côté, cotangente], prolongé jusqu'au versant d'un toit voisin.
static func _toit(st: SurfaceTool, t: String, h0: float, h1: float, h2: float, b := [0.0, 0.0], r := [], coupe := false) -> void:
	var chaume := t == "toit_chaume"
	var ep := 0.32 if chaume else (0.14 if t == "toit_bardeaux" else 0.12)
	var c: Color = COULEURS.chaume if chaume else (COULEURS.bardeaux if t == "toit_bardeaux" else COULEURS.tuile)
	var segs := [[1.0, h0, 0.0, h1], [0.0, h1, -1.0, h2]]
	var lx: float = 2.04 + b[0] + b[1]
	var cx: float = (b[1] - b[0]) * 0.5
	for k in 2:
		var s: Array = segs[k]
		var z0: float = s[0]
		var y0: float = s[1]
		var z1: float = s[2]
		var y1: float = s[3]
		if k == 0 and h0 <= 0.001 and h1 > h0 and not coupe:
			# débord à l'égout : on prolonge la pente de 35 cm
			var pente := (y1 - y0) / (z0 - z1)
			z0 += 0.35
			y0 -= 0.35 * pente
		var long := Vector2(z0 - z1, y1 - y0).length()
		var ang := atan2(y1 - y0, z0 - z1)
		var mil := Vector3(cx, (y0 + y1) / 2.0 + ep / 2.0, (z0 + z1) / 2.0)
		Formes._prim(st, Formes._boite(Vector3(lx, ep, long + 0.02)), Transform3D(Basis(Vector3.RIGHT, ang), mil), c, 0.0)
		if not r.is_empty():
			# raccord : le versant se prolonge jusqu'à toucher celui du corps principal
			var sg := float(r[0])
			var A := Vector3(sg, maxf(y0, 0.0) + ep, z0)
			var B := Vector3(sg, y1 + ep, z1)
			var C := Vector3(sg * (1.0 + (y1 + ep) * float(r[1])), y1 + ep, z1)
			var D := Vector3(sg * (1.0 + (maxf(y0, 0.0) + ep) * float(r[1])), maxf(y0, 0.0) + ep, z0)
			_quad(st, [A, B, C, D] if sg > 0.0 else [D, C, B, A], c.darkened(0.06))
			_quad(st, [D, C, B, A] if sg > 0.0 else [A, B, C, D], c.darkened(0.3))
			for x in 5:
				var f := (x + 0.5) / 5.0
				var y := lerpf(maxf(y0, 0.0), y1, f)
				var l: float = (y + ep) * float(r[1])
				Formes._prim(st, Formes._boite(Vector3(l, 0.03, 0.05)), Transform3D(Basis(Vector3.RIGHT, ang), Vector3(sg * (1.0 + l * 0.5), y + ep + 0.012, lerpf(z0, z1, f))), c.darkened(0.25))
		if chaume:
			# bottes de chaume : des bourrelets irréguliers le long de la pente
			var nb := int(long / 0.45)
			for rg in nb:
				var f := (rg + 0.5) / float(nb)
				var p := Vector3(cx, lerpf(y0, y1, f) + ep * 0.95, lerpf(z0, z1, f))
				Formes._prim(st, Formes._boite(Vector3(lx, 0.1, 0.3)), Transform3D(Basis(Vector3.RIGHT, ang), p), c.lightened(0.08 if rg % 2 == 0 else -0.05), 0.06)
		else:
			# rangs de tuiles ou de bardeaux : chacun recouvre le précédent, en lés de tons un peu différents
			var n := maxi(2, int(long / 0.36)) if not _simple else 0
			for rg in n:
				var f := (rg + 0.5) / float(n)
				var g := rg + k * 3
				var bords := [0.0, [0.31, 0.42, 0.24][g % 3], [0.66, 0.72, 0.58][g % 3], 1.0]
				for q in 3:
					var l: float = lx * (bords[q + 1] - bords[q])
					var xq: float = cx - lx * 0.5 + lx * (bords[q] + bords[q + 1]) * 0.5
					var ton := c.lightened(0.07 * ((g * 5 + q * 3) % 3)).darkened(0.07 * ((g + q) % 2))
					Formes._prim(st, Formes._boite(Vector3(l - 0.012, 0.055, long / n * 1.12)), Transform3D(Basis(Vector3.RIGHT, ang - 0.09), Vector3(xq, lerpf(y0, y1, f) + ep + 0.018 + 0.008 * ((g + q) % 2), lerpf(z0, z1, f))), ton, 0.0)
		if k == 0 and h0 <= 0.001 and h1 > h0 and not _simple and not coupe:
			# bouts de chevrons sous l'égout
			for q in 4:
				Formes._prim(st, Formes._boite(Vector3(0.09, 0.1, 0.42)), Transform3D(Basis(Vector3.RIGHT, ang), Vector3(-0.75 + 0.5 * q, y0 + 0.02, z0 - 0.17)), COULEURS.poteau)
	if not r.is_empty():
		var l_f: float = (maxf(h1, h2) + ep) * float(r[1])
		if (h1 > h0 + 0.01 and h1 > h2 + 0.01) or (h2 >= h1 and h2 > h0):
			Formes._prim(st, Formes._boite(Vector3(l_f, ep * 0.9, 0.3)), _tr(float(r[0]) * (1.0 + l_f * 0.5), maxf(h1, h2) + ep, 0.0 if h1 > h2 + 0.01 else -1.0), c.darkened(0.15))
	# faîtage : au point le plus haut s'il est au milieu de la case, ou au bord haut
	if h1 > h0 + 0.01 and h1 > h2 + 0.01:
		Formes._prim(st, Formes._boite(Vector3(lx, ep * 0.9, 0.3)), _tr(cx, h1 + ep, 0), c.darkened(0.15))
	elif h2 >= h1 and h2 > h0:
		Formes._prim(st, Formes._boite(Vector3(lx, ep * 0.9, 0.3)), _tr(cx, h2 + ep, -1.0), c.darkened(0.15))


# ================================================================ placement des modules dans le bâtiment
## Transformation d'un module dans le repère du bâtiment (centre du plan, y = 0 au sol fini, avant rotation).
static func transformation(s: Dictionary, m: Dictionary) -> Transform3D:
	var C: Dictionary = Donnees.construction.reglages
	var k: float = float(C.case)
	var et: float = float(C.etage)
	var dm := Batiments.def(m.t)
	var ox := float(s.w) * k * 0.5
	var oz := float(s.d) * k * 0.5
	var y := float(m.n) * et
	if dm.get("place", "case") == "bord":
		var b := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
		var mil: Vector2 = (b[0] + b[1]) * 0.5
		var rot: float = [0.0, -PI / 2.0, 0.0, -PI / 2.0, -PI / 4.0, PI / 4.0][int(m.c)]
		# volets, auvents et comptoirs regardent dehors
		if dm.get("ouverture", "") in ["fenetre", "vitrine", "comptoir"] and (int(m.c) in [0, 1] or (int(m.c) >= 4 and int(m.get("q", 0)) in [2, 3])):
			rot += PI
		if dm.get("famille", "") == "pignon":
			y += et
		return Transform3D(Basis(Vector3.UP, rot), Vector3(mil.x - ox, y, mil.y - oz))
	var centre := Vector3((float(m.i) + 0.5) * k - ox, y, (float(m.j) + 0.5) * k - oz)
	if dm.get("famille", "") == "toit":
		centre.y += et
	var ang: float = Batiments.ANGLE_C[int(m.get("c", 0))] if m.has("c") else 0.0
	return Transform3D(Basis(Vector3.UP, ang), centre)


## Assemble des modules en un seul modèle (un appel de dessin), dans le repère du bâtiment.
static func assembler(s: Dictionary, modules: Array, battants := true, loin := false) -> Mesh:
	if modules.is_empty():
		return null
	_simple = loin
	var st := SurfaceTool.new()
	for m in modules:
		if m.t == "tremie":
			continue
		st.append_from(en_memoire(m), 0, transformation(s, m))
		if battants and str(m.t).ends_with("_porte"):      # aperçus et chantiers : la porte, fermée
			st.append_from(_battant_en_memoire(), 0, transformation(s, m) * _tr(-0.48, 0, 0))
	_simple = false
	return st.commit()


## Soubassement de pierre sous le sol fini (le terrain n'est jamais tout à fait plat) : une case à la fois, en suivant les
## biais et les creux du plan.
static func fondation(s: Dictionary, profondeur: float) -> Mesh:
	return _fondation(s, profondeur).commit()


static func _fondation(s: Dictionary, profondeur: float) -> SurfaceTool:
	var k: float = float(Donnees.construction.reglages.case)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cases := {}
	for m in s.get("modules", []):
		if int(m.n) == 0 and Batiments.def(m.t).get("famille", "") in ["sol", "acces"]:
			cases[Vector2i(int(m.i), int(m.j))] = int(m.get("q", -1))
	if cases.is_empty():
		for i in int(s.w):
			for j in int(s.d):
				cases[Vector2i(i, j)] = -1
	for c in cases:
		var o := Vector2((c.x + 0.5) * k - float(s.w) * k * 0.5, (c.y + 0.5) * k - float(s.d) * k * 0.5)
		var r := k * 0.5 + 0.15
		var poly := PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
		if cases[c] >= 0:
			var n2: Vector2 = COIN[cases[c]].normalized()
			var u := Vector2(-n2.y, n2.x)
			var coupe := Geometry2D.intersect_polygons(poly, PackedVector2Array([-n2 * 0.15 - u * 9.0, -n2 * 0.15 + u * 9.0, n2 * 9.0 + u * 9.0, n2 * 9.0 - u * 9.0]))
			if not coupe.is_empty():
				poly = coupe[0]
		_prisme(st, poly, o, -0.29 - profondeur, -0.29)
	st.generate_normals()
	return st


## Un socle : contour au sol (sens quelconque), du bas y0 au dessus y1.
static func _prisme(st: SurfaceTool, poly: PackedVector2Array, o: Vector2, y0: float, y1: float) -> void:
	var p := poly.duplicate()
	if not Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var c: Color = COULEURS.fondation
	for i in p.size():
		var a := p[i] + o
		var b := p[(i + 1) % p.size()] + o
		_quad(st, [Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y0, b.y), Vector3(a.x, y0, a.y)], c)
	for i in range(1, p.size() - 1):
		for q in [p[0], p[i + 1], p[i]]:
			st.set_color(c)
			st.add_vertex(Vector3(q.x + o.x, y1, q.y + o.y))


## Battant de porte : planches, pentures de fer et anneau. L'origine est au gond : il tourne autour de son bord gauche.
static func battant() -> Mesh:
	if not _cache.has("battant"):
		_battant_en_memoire()
	return _cache["battant"]


static func _battant_en_memoire() -> FormeMemoire:
	if not _memoire.has("battant"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 5:
			Formes._prim(st, Formes._boite(Vector3(0.186, 2.14, 0.05)), _tr(0.098 + k * 0.191, 1.08, 0), (COULEURS.porte as Color).lightened(0.05 * ((k * 3) % 4)))
		for y in [0.42, 1.74]:
			for z in [-0.03, 0.03]:
				Formes._prim(st, Formes._boite(Vector3(0.82, 0.07, 0.014)), _tr(0.42, y, z), Color("2c2a2a"))
		for z in [-0.045, 0.045]:
			Formes._prim(st, Formes._cyl(0.05, 0.05, 0.02, 8), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.84, 1.06, z)), Color("3a3836"))
			Formes._prim(st, Formes._boite(Vector3(0.09, 0.02, 0.02)), _tr(0.84, 1.0, z * 1.2), Color("4a4744"))
		st.generate_normals()
		_memoire["battant"] = FormeMemoire.new(st.commit_to_arrays())
		_cache["battant"] = st.commit()
	return _memoire["battant"]


## Plaque de serrure, posée sur le battant quand la porte en a une.
static func serrure() -> Mesh:
	if not _cache.has("serrure"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for z in [-0.034, 0.034]:
			Formes._prim(st, Formes._boite(Vector3(0.15, 0.2, 0.02)), _tr(0.83, 0.82, z), Color("6e5a34"))
			Formes._prim(st, Formes._boite(Vector3(0.018, 0.06, 0.026)), _tr(0.83, 0.81, z), Color("17130f"))
		st.generate_normals()
		_cache["serrure"] = st.commit()
	return _cache["serrure"]
