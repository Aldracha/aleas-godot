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
	"pave": Color("817c72"),
}

static var _cache := {}
static var _memoire := {}


static func matiere(t: String) -> String:
	for m in ["clayonnage", "colombage", "brique", "pierre_taille", "rondins", "pierre", "bois"]:
		if t.contains(m):
			return m
	return "bois"


static func epaisseur(t: String) -> float:
	return {"clayonnage": 0.16, "bois": 0.2, "pierre": 0.4, "colombage": 0.22, "brique": 0.3, "pierre_taille": 0.45, "rondins": 0.32}[matiere(t)]


## Le modèle d'un module (mis en cache : un toit ou un pignon dépend aussi de ses hauteurs).
static func mesh(m: Dictionary) -> Mesh:
	var cle: String = str(m.t) + (str(m.h) if m.has("h") else "")
	if _cache.has(cle):
		return _cache[cle]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var t: String = m.t
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	if t.begins_with("mur_"):
		_mur(st, t)
	elif t.begins_with("pignon_"):
		_pignon(st, t, float(h[0]), float(h[1]), float(h[2]))
	elif t.begins_with("toit_"):
		_toit(st, t, float(h[0]), float(h[1]), float(h[2]))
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
			"escalier":
				for k in 8:
					var y := 3.0 * (k + 1) / 8.0
					Formes._prim(st, Formes._boite(Vector3(1.4, 0.1, 0.28)), _tr(0, y - 0.05, 0.85 - 0.25 * k), COULEURS.plancher)
				for x in [-0.72, 0.72]:
					Formes._prim(st, Formes._boite(Vector3(0.08, 0.25, 2.3)), Transform3D(Basis(Vector3.RIGHT, -atan(3.0 / 2.0)), Vector3(x, 1.5, 0.0)), COULEURS.poteau)
			"echelle":
				for x in [-0.28, 0.28]:
					Formes._prim(st, Formes._boite(Vector3(0.07, 3.3, 0.07)), _tr(x, 1.65, -0.85), COULEURS.poteau)
				for k in 10:
					Formes._prim(st, Formes._boite(Vector3(0.56, 0.05, 0.05)), _tr(0, 0.3 + 0.3 * k, -0.85), COULEURS.bois)
	st.generate_normals()
	_memoire[cle] = FormeMemoire.new(st.commit_to_arrays())
	var res := st.commit()
	_cache[cle] = res
	return res


## Le même modèle, en mémoire seulement : pour l'assemblage.
static func en_memoire(m: Dictionary) -> FormeMemoire:
	var cle: String = str(m.t) + (str(m.h) if m.has("h") else "")
	if not _memoire.has(cle):
		mesh(m)
	return _memoire[cle]


static func _tr(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))


static func _mur(st: SurfaceTool, t: String) -> void:
	var mat := matiere(t)
	var ep := epaisseur(t)
	var c: Color = COULEURS[mat]
	var L := 2.0 + ep            # dépasse d'une demi-épaisseur aux deux bouts : les angles se ferment
	var pieces := []             # [taille, centre]
	if t.ends_with("_fenetre"):
		pieces = [[Vector3(L, 1.0, ep), Vector3(0, 0.5, 0)], [Vector3(L, 1.0, ep), Vector3(0, 2.5, 0)],
			[Vector3(L / 2.0 - 0.4, 1.0, ep), Vector3(-(0.4 + (L / 2.0 - 0.4) / 2.0), 1.5, 0)],
			[Vector3(L / 2.0 - 0.4, 1.0, ep), Vector3(0.4 + (L / 2.0 - 0.4) / 2.0, 1.5, 0)]]
	elif t.ends_with("_porte"):
		pieces = [[Vector3(L / 2.0 - 0.5, 3.0, ep), Vector3(-(0.5 + (L / 2.0 - 0.5) / 2.0), 1.5, 0)],
			[Vector3(L / 2.0 - 0.5, 3.0, ep), Vector3(0.5 + (L / 2.0 - 0.5) / 2.0, 1.5, 0)],
			[Vector3(1.0, 0.8, ep), Vector3(0, 2.6, 0)]]
	else:
		pieces = [[Vector3(L, 3.0, ep), Vector3(0, 1.5, 0)]]
	for p in pieces:
		Formes._prim(st, Formes._boite(p[0]), Transform3D(Basis(), p[1]), c, 0.0)
		_decor_piece(st, mat, p[0], p[1], ep)
	match mat:
		"pierre":
			# quelques pierres plus sombres, et une chaîne d'angle
			for k in 6:
				var x := -0.8 + 0.32 * k
				var y := 0.3 + fmod(k * 1.37, 2.4)
				if t.ends_with("_fenetre") and absf(x) < 0.55 and y > 0.9 and y < 2.1:
					continue
				if t.ends_with("_porte") and absf(x) < 0.65 and y < 2.3:
					continue
				Formes._prim(st, Formes._boite(Vector3(0.3, 0.2, ep + 0.02)), _tr(x, y, 0), COULEURS.pierre_sombre)
		"colombage":
			# pans de bois : poteaux, sablière, lisse, et croix de Saint-André dans les panneaux pleins
			for x in [-1.0, 1.0]:
				Formes._prim(st, Formes._boite(Vector3(0.18, 3.0, ep + 0.04)), _tr(x, 1.5, 0), COULEURS.pan_bois)
			for y in [0.08, 1.5, 2.92]:
				Formes._prim(st, Formes._boite(Vector3(L, 0.14, ep + 0.04)), _tr(0, y, 0), COULEURS.pan_bois)
			if not t.ends_with("_fenetre") and not t.ends_with("_porte"):
				for s in [-1.0, 1.0]:
					for haut in [0.79, 2.21]:
						Formes._prim(st, Formes._boite(Vector3(1.6, 0.12, ep + 0.03)), Transform3D(Basis(Vector3.BACK, s * 0.72), Vector3(0, haut, 0)), COULEURS.pan_bois)
			else:
				for x in [-0.55, 0.55]:
					Formes._prim(st, Formes._boite(Vector3(0.14, 3.0, ep + 0.03)), _tr(x, 1.5, 0), COULEURS.pan_bois)
		"rondins":
			# bouts de rondins croisés aux angles
			for x in [-1.0 - ep * 0.3, 1.0 + ep * 0.3]:
				for k in 9:
					Formes._prim(st, Formes._cyl(0.16, 0.16, ep + 0.25, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 0.17 + 0.33 * k, 0)), COULEURS.rondins.lightened(0.1))
		"bois", "clayonnage":
			for x in [-1.0, 1.0]:
				Formes._prim(st, Formes._boite(Vector3(0.2, 3.0, ep + 0.06)), _tr(x, 1.5, 0), COULEURS.poteau)
			Formes._prim(st, Formes._boite(Vector3(L, 0.16, ep + 0.06)), _tr(0, 2.92, 0), COULEURS.poteau)
	if t.ends_with("_fenetre"):
		Formes._prim(st, Formes._boite(Vector3(0.9, 0.06, ep + 0.14)), _tr(0, 1.0, 0), COULEURS.poteau)       # appui
		for s in [-1.0, 1.0]:
			Formes._prim(st, Formes._boite(Vector3(0.4, 0.95, 0.04)), _tr(s * 0.62, 1.5, ep / 2.0 + 0.04), COULEURS.volet)
	elif t.ends_with("_porte"):
		for x in [-0.53, 0.53]:             # l'huisserie
			Formes._prim(st, Formes._boite(Vector3(0.08, 2.2, ep + 0.05)), _tr(x, 1.1, 0), COULEURS.poteau)
		Formes._prim(st, Formes._boite(Vector3(1.14, 0.09, ep + 0.05)), _tr(0, 2.22, 0), COULEURS.poteau)


## Motif d'une matière sur un morceau de mur plein (taille t, centre c) : joints de briques ou de pierre, rainures des rondins.
static func _decor_piece(st: SurfaceTool, mat: String, t: Vector3, c: Vector3, ep: float) -> void:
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
static func _pignon(st: SurfaceTool, t: String, h0: float, h1: float, h2: float) -> void:
	var c: Color = COULEURS[matiere(t)]
	var e := epaisseur(t) / 2.0
	var xs := [-1.0, 0.0, 1.0]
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
static func _toit(st: SurfaceTool, t: String, h0: float, h1: float, h2: float) -> void:
	var chaume := t == "toit_chaume"
	var ep := 0.32 if chaume else (0.14 if t == "toit_bardeaux" else 0.12)
	var c: Color = COULEURS.chaume if chaume else (COULEURS.bardeaux if t == "toit_bardeaux" else COULEURS.tuile)
	var segs := [[1.0, h0, 0.0, h1], [0.0, h1, -1.0, h2]]
	for k in 2:
		var s: Array = segs[k]
		var z0: float = s[0]
		var y0: float = s[1]
		var z1: float = s[2]
		var y1: float = s[3]
		if k == 0 and h0 <= 0.001 and h1 > h0:
			# débord à l'égout : on prolonge la pente de 35 cm
			var pente := (y1 - y0) / (z0 - z1)
			z0 += 0.35
			y0 -= 0.35 * pente
		var long := Vector2(z0 - z1, y1 - y0).length()
		var ang := atan2(y1 - y0, z0 - z1)
		var mil := Vector3(0, (y0 + y1) / 2.0 + ep / 2.0, (z0 + z1) / 2.0)
		Formes._prim(st, Formes._boite(Vector3(2.04, ep, long + 0.02)), Transform3D(Basis(Vector3.RIGHT, ang), mil), c, 0.0)
		if chaume:
			# bottes de chaume : des bourrelets irréguliers le long de la pente
			var nb := int(long / 0.45)
			for r in nb:
				var f := (r + 0.5) / float(nb)
				var p := Vector3(0, lerpf(y0, y1, f) + ep * 0.95, lerpf(z0, z1, f))
				Formes._prim(st, Formes._boite(Vector3(2.04, 0.1, 0.3)), Transform3D(Basis(Vector3.RIGHT, ang), p), c.lightened(0.08 if r % 2 == 0 else -0.05), 0.06)
		else:
			# rangs de tuiles : de fines lignes plus sombres
			var n := int(long / 0.33)
			for r in n:
				var f := (r + 0.5) / float(n)
				var p := Vector3(0, lerpf(y0, y1, f) + ep + 0.015, lerpf(z0, z1, f))
				Formes._prim(st, Formes._boite(Vector3(2.04, 0.03, 0.05)), Transform3D(Basis(Vector3.RIGHT, ang), p), c.darkened(0.25))
	# faîtage : au point le plus haut s'il est au milieu de la case, ou au bord haut
	if h1 > h0 + 0.01 and h1 > h2 + 0.01:
		Formes._prim(st, Formes._boite(Vector3(2.04, ep * 0.9, 0.3)), _tr(0, h1 + ep, 0), c.darkened(0.15))
	elif h2 >= h1 and h2 > h0:
		Formes._prim(st, Formes._boite(Vector3(2.04, ep * 0.9, 0.3)), _tr(0, h2 + ep, -1.0), c.darkened(0.15))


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
		var rot := 0.0 if int(m.c) % 2 == 0 else -PI / 2.0
		if dm.get("famille", "") == "pignon":
			y += et
		return Transform3D(Basis(Vector3.UP, rot), Vector3(mil.x - ox, y, mil.y - oz))
	var centre := Vector3((float(m.i) + 0.5) * k - ox, y, (float(m.j) + 0.5) * k - oz)
	if dm.get("famille", "") == "toit":
		centre.y += et
	var ang: float = Batiments.ANGLE_C[int(m.get("c", 0))] if m.has("c") else 0.0
	return Transform3D(Basis(Vector3.UP, ang), centre)


## Assemble des modules en un seul modèle (un appel de dessin), dans le repère du bâtiment.
static func assembler(s: Dictionary, modules: Array, battants := true) -> Mesh:
	if modules.is_empty():
		return null
	var st := SurfaceTool.new()
	for m in modules:
		st.append_from(en_memoire(m), 0, transformation(s, m))
		if battants and str(m.t).ends_with("_porte"):      # aperçus et chantiers : la porte, fermée
			st.append_from(_battant_en_memoire(), 0, transformation(s, m) * _tr(-0.48, 0, 0))
	return st.commit()


## Soubassement de pierre sous le sol fini (le terrain n'est jamais tout à fait plat).
static func fondation(s: Dictionary, profondeur: float) -> Mesh:
	var C: Dictionary = Donnees.construction.reglages
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var taille := Vector3(float(s.w) * float(C.case) + 0.3, profondeur, float(s.d) * float(C.case) + 0.3)
	Formes._prim(st, Formes._boite(taille), _tr(0, -0.3 - profondeur / 2.0 + 0.01, 0), COULEURS.fondation, 0.0)
	st.generate_normals()
	return st.commit()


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
