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
}

static var _cache := {}


static func matiere(t: String) -> String:
	for m in ["clayonnage", "pierre", "bois"]:
		if t.contains(m):
			return m
	return "bois"


static func epaisseur(t: String) -> float:
	return {"clayonnage": 0.16, "bois": 0.2, "pierre": 0.4}[matiere(t)]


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
	var res := st.commit()
	_cache[cle] = res
	return res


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
		"bois", "clayonnage":
			for x in [-1.0, 1.0]:
				Formes._prim(st, Formes._boite(Vector3(0.2, 3.0, ep + 0.06)), _tr(x, 1.5, 0), COULEURS.poteau)
			Formes._prim(st, Formes._boite(Vector3(L, 0.16, ep + 0.06)), _tr(0, 2.92, 0), COULEURS.poteau)
	if t.ends_with("_fenetre"):
		Formes._prim(st, Formes._boite(Vector3(0.9, 0.06, ep + 0.14)), _tr(0, 1.0, 0), COULEURS.poteau)       # appui
		for s in [-1.0, 1.0]:
			Formes._prim(st, Formes._boite(Vector3(0.4, 0.95, 0.04)), _tr(s * 0.62, 1.5, ep / 2.0 + 0.04), COULEURS.volet)
	elif t.ends_with("_porte"):
		# battant entrouvert (la porte laisse passer)
		var b := Basis(Vector3.UP, deg_to_rad(70))
		Formes._prim(st, Formes._boite(Vector3(0.95, 2.15, 0.06)), Transform3D(b, Vector3(-0.5, 1.08, 0) + b * Vector3(0.475, 0, 0)), COULEURS.porte)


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
	if matiere(t) != "pierre":
		Formes._prim(st, Formes._boite(Vector3(0.16, maxf(h1, 0.05), 0.24)), _tr(0, h1 / 2.0, 0), COULEURS.poteau)


static func _quad(st: SurfaceTool, p: Array, c: Color) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.add_vertex(p[i])


## Pan de toit sur une case : du bord bas (z = +1, hauteur h0) au milieu (h1) puis au bord haut (z = -1, h2).
static func _toit(st: SurfaceTool, t: String, h0: float, h1: float, h2: float) -> void:
	var chaume := t == "toit_chaume"
	var ep := 0.32 if chaume else 0.12
	var c: Color = COULEURS.chaume if chaume else COULEURS.tuile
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
static func assembler(s: Dictionary, modules: Array) -> Mesh:
	if modules.is_empty():
		return null
	var st := SurfaceTool.new()
	for m in modules:
		st.append_from(mesh(m), 0, transformation(s, m))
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
