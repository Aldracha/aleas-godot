class_name PanneauxKit
extends RefCounted
## Toutes les formes de mur du Medieval Village MegaKit, à mettre à la place d'un panneau de 2 m : portes droites, rondes, en
## retrait, fenêtres étroites, larges, cintrées, écharpes, claire-voie, arcades, balcon. La liste est dans
## donnees/p26_creation.json (« formes_mur »). Et les poteaux et chaînes d'angle du kit.
##
## Un panneau s'écrit « kit:forme|matière|a|b » (la fin vide s'omet) ; matière vide : celle du mur.
##   porte   : a = battant ("" au hasard, 1, 2, 4, 8, sans), b = encadrement ("" bois, pierre) ; balcon : b = balustres, croisillons
##   fenêtre : a = volets ("" selon la place, ouverts, fermes, sans), b = auvent

const PREFIXE := "kit:"
const MATIERES := ["colombage", "pierre", "pierre_taille", "brique", "bois"]
const BALCON := 1.0                 # de combien il avance
const RETRAIT := -0.76              # le cadre d'une porte en retrait

static var _aisselier := []


static func est(o: String) -> bool:
	return o.begins_with(PREFIXE)


## {id, F (la forme), mat, a, b}, ou {}.
static func lire(o: String) -> Dictionary:
	if not est(o):
		return {}
	var x := o.substr(PREFIXE.length()).split("|")
	var F: Dictionary = Creation.D().formes_mur.get(x[0], {})
	if F.is_empty():
		return {}
	return {"id": x[0], "F": F, "mat": x[1] if x.size() > 1 else "", "a": x[2] if x.size() > 2 else "", "b": x[3] if x.size() > 3 else ""}


static func ecrire(id: String, mat := "", a := "", b := "") -> String:
	return PREFIXE + "|".join([id, mat, a, b]).rstrip("|")


## Le genre de module qui lui correspond (« mur_brique_porte ») : ce qu'on franchit, ce qu'on voit de loin.
static func type(q: Dictionary, mat: String) -> String:
	var m: String = q.mat if q.mat != "" else mat
	if not m in MATIERES:
		m = "colombage"
	var o := str(q.F.get("o", ""))
	return "mur_" + m + ("_" + o if o != "" else "")


static func ouvert(q: Dictionary) -> bool:
	return str(q.F.get("o", "")) != ""


# ================================================================ dessin
## Ce panneau, posé en M (le long de x, la rue vers +z). ty : type() ; voisins : [à x < 0, à x > 0], déjà un balcon ?
static func dessiner(a: Kits.Assemblage, M: Transform3D, ty: String, q: Dictionary, etage: bool, T: Dictionary, g: int, serre := false, voisins := [false, false]) -> void:
	var mat := FormesBatiments.matiere(ty)
	var F: Dictionary = q.F
	var bois: Color = T.get(Kits.BOIS, Color.WHITE)
	var x := HabitVille._echanges("mur_" + mat, etage and str(q.id) != "soubassement")
	var teintes := T.duplicate()
	if mat == "bois":
		teintes[Kits.MOELLONS] = Color(1.25, 1.15, 1.05)
	elif mat == "pierre_taille":
		teintes[Kits.MOELLONS] = Color(1.16, 1.12, 1.05)
	var piece := str(F.e)
	if mat != "colombage" and F.has("m"):
		piece = str(F.m)
	elif mat != "colombage":                          # une forme que le kit n'a qu'enduite : la matière du mur à la place de l'enduit
		var c := FormesMaison.couche_de(mat)
		x = {Kits.ENDUIT: c, Kits.APPAREIL: c, Kits.PIERRE_TAILLEE: c}
		teintes[Kits.ENDUIT] = teintes.get(Kits.MOELLONS, Color.WHITE)
	if q.id == "arcade":                               # une planche mince dans le kit : elle prend l'épaisseur du mur
		a.piece(piece, M * Transform3D(Basis.from_scale(Vector3(1, 0.98, 4.6)), Vector3(0, 0, -0.2)), {Kits.BOIS: bois})
		a.poutre(Vector3(2.02, 0.24, 0.34), M * Transform3D(Basis(), Vector3(0, 2.98, -0.06)), false, bois)
		return
	if F.has("trou"):                                  # le kit a la fenêtre, pas son mur : on ouvre un mur plein
		_troue(a, M, piece, teintes, x, F.trou)
	else:
		a.piece(piece, M, teintes, x)
	var volet: Color = HabitVille.VOLETS[(g / 5) % HabitVille.VOLETS.size()]
	match str(F.get("o", "")):
		"porte", "baie":
			var cadre := M * Transform3D(Basis(), Vector3(0, 0, RETRAIT if q.id == "porte_retrait" else 0.0))
			var pierre: bool = q.b == "pierre" or (q.b == "" and F.get("cadre", "") == "pierre")
			a.piece("DoorFrame_%s_%s" % ["Round" if F.get("rond", false) else "Flat", "Brick" if pierre else "WoodDark"], cadre, {} if pierre else teintes)
			if q.id == "balcon":
				_balcon(a, M, q.b == "croisillons", bois, voisins)
		"fenetre" when F.has("cadre"):
			a.piece(str(F.cadre), M, teintes)
			var auvent: bool = q.b == "auvent" or F.get("auvent", false)
			var rond: bool = F.get("rond", false)
			var large: bool = F.get("large", false)
			var v: String = q.a if q.a != "" else ("sans" if serre or auvent else "ouverts")
			if v != "sans":
				var s := Vector3(0.8 if v == "ouverts" and large else 1.0, 1, 1)
				a.piece("WindowShutters_%s_%s_%s" % ["Wide" if large else "Thin", "Round" if rond else "Flat", "Open" if v == "ouverts" else "Closed"], M * Transform3D(Basis.from_scale(s), Vector3.ZERO), {Kits.BOIS: volet})
			if auvent:
				a.piece("Window_Roof_Wide" if large else "Window_Roof_Thin", M * Transform3D(Basis.from_scale(Vector3(1.12, 1, 1)), Vector3(-0.05, 0.32 if rond else 0.14, 0.08)), {Kits.BOIS: volet})


## Un mur plein et un trou : [demi-largeur, bas, haut].
static func _troue(a: Kits.Assemblage, M: Transform3D, piece: String, teintes: Dictionary, x: Dictionary, trou: Array) -> void:
	var l := float(trou[0])
	var bas := float(trou[1])
	var haut := float(trou[2])
	for plans in [[Vector4(1, 0, 0, -l)], [Vector4(-1, 0, 0, -l)], [Vector4(1, 0, 0, l), Vector4(-1, 0, 0, l), Vector4(0, 1, 0, bas)], [Vector4(1, 0, 0, l), Vector4(-1, 0, 0, l), Vector4(0, -1, 0, -haut)]]:
		var b := Kits.Assemblage.new()
		b.piece(piece, Transform3D(), teintes, x)
		b.tailler(plans)
		a.forme(b.en_forme(), M)


## Le battant, sur sa charnière ; null s'il n'y en a pas : [pièce, place].
static func battant(q: Dictionary, g: int) -> Array:
	if str(q.F.get("o", "")) != "porte" or q.a == "sans":
		return []
	var n: String = q.a if q.a != "" else ["1", "4", "8"][(g / 13) % 3]
	return ["Door_%s_%s" % [n, "Round" if q.F.get("rond", false) else "Flat"], Vector3(-0.51, 0, RETRAIT if q.id == "porte_retrait" else 0.0)]


## Un balcon d'un mètre : plancher, garde-corps du kit devant et sur les côtés libres, deux consoles dessous.
static func _balcon(a: Kits.Assemblage, M: Transform3D, croix: bool, bois: Color, voisins: Array) -> void:
	var rampe := "Balcony_Cross_Straight" if croix else "Balcony_Simple_Straight"
	var t := {Kits.BOIS: bois}
	for k in 5:
		a.poutre(Vector3(2.0, 0.07, 0.196), M * Transform3D(Basis(), Vector3(0, -0.005, 0.18 + 0.2 * k)), true, Color(1.05, 1.02, 0.98).darkened(0.05 * ((k * 3) % 4)), 0.17 * k)
	a.piece(rampe, M, t)
	for sg in [-1.0, 1.0]:
		if voisins[0 if sg < 0.0 else 1]:
			continue
		var b := Kits.Assemblage.new()
		b.piece(rampe, Transform3D(Basis(Vector3.UP, sg * PI * 0.5), Vector3(-sg * 0.08, 0, 0)), t)
		b.tailler([Vector4(0, 0, -1, -0.09), Vector4(0, 0, 1, 1.0)])
		a.forme(b.en_forme(), M)
	console(a, M * Transform3D(Basis(), Vector3(-1.0 if voisins[0] else -0.86, 0, 0)), BALCON, bois)
	if not voisins[1]:
		console(a, M * Transform3D(Basis(), Vector3(0.86, 0, 0)), BALCON, bois)


## Une console de bois du kit sous un plancher qui avance de d mètres : M est au nu du mur, à la hauteur du plancher.
static func console(a: Kits.Assemblage, M: Transform3D, d: float, bois: Color) -> void:
	var h := clampf(d / 1.25, 0.5, 1.0)
	a.piece("Prop_Support", M * Transform3D(Basis.from_scale(Vector3(1, h, (d + 0.04) / 1.92)), Vector3(0, -0.1 - 2.92 * h, 0)), {Kits.BOIS: bois})


## L'aisselier courbe des encorbellements du kit, pour une avancée d'un mètre ; M au pied du mur du dessous.
static func aisselier(a: Kits.Assemblage, M: Transform3D, r: float, bois: Color) -> void:
	if _aisselier.is_empty():
		var p := Kits.piece("Overhang_Plaster_Short")
		var S: Array = (p.s as Array).filter(func(s): return s[0] == Kits.BOIS)[0]
		var v: PackedVector3Array = p.v
		var vu := {}
		var f := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), null, PackedInt32Array()]
		for k in range(0, p.i.size(), 3):
			var t := [p.i[k], p.i[k + 1], p.i[k + 2]]
			if not t.all(func(s): return s >= S[1] and s < S[2] and absf(v[s].x) < 0.25):
				continue
			for s in t:
				if not vu.has(s):
					vu[s] = f[0].size()
					f[0].append(v[s])
					f[1].append(p.n[s])
					f[2].append(p.u[s])
				f[4].append(vu[s])
		_aisselier = f
	var c := PackedColorArray()
	c.resize(_aisselier[0].size())
	c.fill(Kits.couleur(bois, Kits.BOIS))
	a.forme([_aisselier[0], _aisselier[1], _aisselier[2], c, _aisselier[4]], M * Transform3D(Basis.from_scale(Vector3(1, 1, r)), Vector3.ZERO))


# ================================================================ angles
const ANGLES := {"bois": "Corner_Exterior_Wood", "bois_large": "Corner_ExteriorWide_Wood", "pierre": "Corner_Exterior_Brick", "pierre_large": "Corner_ExteriorWide_Brick"}


## Le poteau ou la chaîne de pierres du kit à un angle droit qui sort. n1, n2 : vers la rue, de chaque côté. Faux : à faire autrement.
static func angle(a: Kits.Assemblage, q: Vector2, y: float, n1: Vector2, n2: Vector2, genre: String, sort: bool, bois: Color) -> bool:
	if not ANGLES.has(genre) or absf(n1.dot(n2)) > 0.05 or not sort:
		return false
	var bis := (n1 + n2).normalized()
	# dans le kit, la rue est vers +x et vers -z
	var tour := atan2(bis.x, bis.y) - atan2(1.0, -1.0)
	a.piece(ANGLES[genre], Transform3D(Basis(Vector3.UP, tour), Vector3(q.x, y, q.y)), {Kits.BOIS: bois})
	return true
