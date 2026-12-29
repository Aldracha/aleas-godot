class_name Grottes
extends RefCounted
## Grottes à minerais (lot 6 du 29/12) : on ne creuse pas la carte, on entre dans des cavernes. Une grotte est l'étage −1 :
## un sol plat fermé de parois, sous la montagne ; on y descend par une rampe derrière la bouche (0 dehors, −1 dedans).
## Commun au serveur (déplacements) et au client (prédiction, affichage). Données : monde/<carte>_lieux.json, « grottes »
## (outils/generer_val.py) : {nom, x, z (bouche), dir (degrés, vers l'intérieur), y0 (sol), y1 (dehors), rampe, larg, haut,
## contour, piliers}. Doc : docs/mines.md

const ID := -20
const ETAGE := -1
const SEUIL := 3.0


static func toutes() -> Array:
	return Donnees.grottes


static func poly(l: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in l:
		p.append(Vector2(float(q[0]), float(q[1])))
	return p


static func dir(g: Dictionary) -> Vector2:
	return Vector2.from_angle(deg_to_rad(float(g.dir)))


static func bouche(g: Dictionary) -> Vector2:
	return Vector2(float(g.x), float(g.z))


## Le sol devant la bouche.
static func seuil(g: Dictionary) -> PackedVector2Array:
	var u := dir(g)
	var n := Vector2(-u.y, u.x) * float(g.larg) * 0.5
	var b := bouche(g)
	return PackedVector2Array([b - u * SEUIL - n, b + u * 0.2 - n, b + u * 0.2 + n, b - u * SEUIL + n])


static func installer(bat: Batiments) -> void:
	bat.surfaces = bat.surfaces.filter(func(s): return int(s.id) != ID)
	bat.rampes = bat.rampes.filter(func(r): return int(r.id) != ID)
	var segs := []
	for g in toutes():
		var u := dir(g)
		var n := Vector2(-u.y, u.x)
		var L := float(g.rampe)
		var fond := bouche(g) + u * L
		var y0 := float(g.y0)
		var c := poly(g.contour)
		bat.surfaces.append({"poly": c, "etage": ETAGE, "id": ID, "hauteur": func(_x: float, _z: float) -> float: return y0})
		bat.rampes.append({"centre": bouche(g) + u * L * 0.5, "axe": -u, "long": L, "larg": float(g.larg), "y0": y0, "y1": float(g.y1), "e0": ETAGE, "e1": 0, "id": ID})
		# devant la bouche, le sol monte doucement jusqu'au seuil
		var pied := bouche(g) - u * SEUIL
		var h0 := Donnees.monde.hauteur(pied.x, pied.y)
		var y1 := float(g.y1)
		bat.surfaces.append({"poly": seuil(g), "etage": 0, "id": ID, "hauteur": func(x: float, z: float) -> float:
			return maxf(lerpf(h0, y1, clampf((Vector2(x, z) - pied).dot(u) / SEUIL, 0.0, 1.0)), minf(Donnees.monde.hauteur(x, z), y1))})
		# les parois, sauf le passage au pied de la rampe
		for k in c.size():
			segs.append_array(_hors_passage(c[k], c[(k + 1) % c.size()], fond, n, float(g.larg) * 0.5))
		for pi in g.get("piliers", []):
			var q := poly(pi)
			for k in q.size():
				segs.append([q[k], q[(k + 1) % q.size()]])
	bat.murs_fixes[ETAGE] = segs


## Un morceau de paroi, sans la partie qui barre le pied de la rampe.
static func _hors_passage(a: Vector2, b: Vector2, fond: Vector2, n: Vector2, demi: float) -> Array:
	var u := Vector2(-n.y, n.x)
	if absf((a - fond).dot(u)) > 0.8 or absf((b - fond).dot(u)) > 0.8:
		return [[a, b]]
	var res := []
	var ta := (a - fond).dot(n)
	var tb := (b - fond).dot(n)
	for iv in [[-1e9, -demi], [demi, 1e9]]:
		var lo := maxf(minf(ta, tb), iv[0])
		var hi := minf(maxf(ta, tb), iv[1])
		if hi - lo > 0.05:
			res.append([a.lerp(b, (lo - ta) / (tb - ta)), a.lerp(b, (hi - ta) / (tb - ta))])
	return res


const LUMIERES := ["feu_de_camp", "torche_pied", "lanterne", "brasero"]


## Poser une lumière dans une grotte : "" si oui, sinon pourquoi non. Commun au client et au serveur.
static func refus_pose(place: String, pos_joueur: Vector3, x: float, z: float, structures: Array) -> String:
	if not place in LUMIERES:
		return "Sous terre, on ne pose que de quoi s'éclairer : torche sur pied, lanterne, brasero ou feu."
	var p := Vector2(x, z)
	if Vector2(pos_joueur.x, pos_joueur.z).distance_to(p) > float(Donnees.regles.village.distance_pose_max):
		return "Trop loin de toi."
	var g := ici(p)
	if g.is_empty() or not Geometry2D.is_point_in_polygon(p, poly(g.contour)):
		return "Il n'y a que de la roche ici."
	for q in [g.contour] + g.get("piliers", []):
		var c := poly(q)
		if q != g.contour and Geometry2D.is_point_in_polygon(p, c):
			return "Il n'y a que de la roche ici."
		for k in c.size():
			if Geometry2D.get_closest_point_to_segment(p, c[k], c[(k + 1) % c.size()]).distance_to(p) < 0.45:
				return "Trop près de la paroi."
	for s in structures:
		if int(s.get("etage", 0)) == ETAGE and Vector2(float(s.x), float(s.z)).distance_to(p) < 1.2:
			return "Il y a déjà quelque chose ici."
	return ""


## La grotte où l'on est (étage −1), ou {}.
static func ici(p: Vector2) -> Dictionary:
	for g in toutes():
		if bouche(g).distance_to(p) < 110.0 and (Geometry2D.is_point_in_polygon(p, poly(g.contour)) or _sur_rampe(g, p)):
			return g
	return {}


static func _sur_rampe(g: Dictionary, p: Vector2) -> bool:
	var d := p - bouche(g)
	var u := dir(g)
	return d.dot(u) > -0.5 and d.dot(u) < float(g.rampe) + 0.5 and absf(d.dot(Vector2(-u.y, u.x))) < float(g.larg) * 0.5 + 0.3
