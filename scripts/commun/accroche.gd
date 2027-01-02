class_name Accroche
extends RefCounted
## Accrocher au mur (lots 7 et 8 du 29/12) : tableau, tapisserie, bas-relief, étagère, lanterne murale… Partagé par le client
## (aperçu) et le serveur (qui tranche). On vise un point ; l'objet se plaque sur le mur plein le plus proche, du côté où
## l'on se tient, sans dépasser sur une porte ou une fenêtre ni chevaucher un autre objet.

const ECART := 0.025          # entre le mur et l'objet


## {refus} si ce n'est pas possible (avec la position quand même, si un mur a été trouvé), sinon {refus: "", x, y, z, angle, bat}.
static func pour(bat: Batiments, structures: Array, vise: Vector2, depuis: Vector3, etage: int, larg: float, haut: float, hauteur: float) -> Dictionary:
	var ici := Vector2(depuis.x, depuis.z)
	var portee := float(Donnees.art.reglages.accroche_portee)
	var mieux := {}
	var d_mieux := portee
	for b in bat._proche(vise).b + bat._proche(ici).b:
		for m in b.s.modules:
			if int(m.n) != etage or not Batiments.bati(m) or not _plein(m):
				continue
			var q := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
			var a := Batiments.vers_monde(b.s, q[0].x, q[0].y)
			var z := Batiments.vers_monde(b.s, q[1].x, q[1].y)
			var d := Geometry2D.get_closest_point_to_segment(vise, a, z).distance_to(vise)
			if d < d_mieux:
				d_mieux = d
				mieux = {"b": b.s, "a": a, "z": z, "m": m}
	if mieux.is_empty():
		return {"refus": "Approche-toi d'un mur plein (sans porte ni fenêtre)."}
	var s: Dictionary = mieux.b
	var a: Vector2 = mieux.a
	var t: Vector2 = (Vector2(mieux.z) - a).normalized()
	var n := Vector2(-t.y, t.x)
	if (ici - a).dot(n) < 0.0:
		n = -n
	# l'étendue de mur plein sur cette ligne, de part et d'autre
	var bouts := []
	for m in s.modules:
		if int(m.n) != etage or not Batiments.bati(m) or not _plein(m):
			continue
		var q := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
		var p0 := Batiments.vers_monde(s, q[0].x, q[0].y) - a
		var p1 := Batiments.vers_monde(s, q[1].x, q[1].y) - a
		if absf(p0.dot(n)) < 0.05 and absf(p1.dot(n)) < 0.05:
			bouts.append([minf(p0.dot(t), p1.dot(t)), maxf(p0.dot(t), p1.dot(t))])
	bouts.sort_custom(func(x, y): return x[0] < y[0])
	var u := (vise - a).dot(t)
	var lo := INF
	var hi := -INF
	for iv in bouts:
		if hi > -INF and iv[0] <= hi + 0.05:
			hi = maxf(hi, iv[1])
		else:
			if hi > -INF and u >= lo - 0.3 and u <= hi + 0.3:
				break
			lo = iv[0]
			hi = iv[1]
	var ep := _epaisseur(str(mieux.m.t))
	if hi - lo < larg + 0.1:
		return {"refus": "Ce pan de mur est trop étroit (%.1f m, il en faut %.1f)." % [hi - lo, larg + 0.1]}
	u = clampf(u, lo + larg * 0.5 + 0.05, hi - larg * 0.5 - 0.05)
	var etg := float(Batiments.R().etage)
	hauteur = clampf(hauteur, haut * 0.5 + 0.05, etg - haut * 0.5 - 0.12)
	if haut > etg - 0.2:
		return {"refus": "C'est trop haut pour cet étage."}
	var p := a + t * u + n * (ep * 0.5 + ECART)
	var res := {"refus": "", "x": p.x, "z": p.y, "y": float(s.base_y) + etage * etg + hauteur, "angle": atan2(n.x, n.y), "bat": int(s.id), "etage": etage}
	if Atres.occupe(s, p, etage, larg * 0.5 + 0.05):
		res.refus = "La cheminée est là."
	for o in structures:
		if not o.get("mur", false) or int(o.get("bat", -1)) != int(s.id) or int(o.get("etage", 0)) != etage or absf(angle_difference(float(o.angle), res.angle)) > 0.1:
			continue
		var d := Vector2(float(o.x), float(o.z)) - p
		if absf(d.dot(n)) < 0.4 and absf(d.dot(t)) < (larg + float(o.get("l", 0.5))) * 0.5 and absf(float(o.y) - res.y) < (haut + float(o.get("h", 0.5))) * 0.5:
			res.refus = "Il y a déjà quelque chose à cet endroit du mur."
	return res


static func _plein(m: Dictionary) -> bool:
	var d := Batiments.def(m.t)
	return d.get("place", "") == "bord" and d.get("bloque", false) and Batiments.passage(m.t) <= 0.0 and str(m.t).begins_with("mur_") \
		and not str(m.t).contains("fenetre") and not str(m.t).contains("vitrine") and not str(m.t).contains("comptoir") and not str(m.t).contains("baie")


static func _epaisseur(t: String) -> float:
	for k in ["cloison", "clayonnage", "pierre_taille", "pierre", "colombage", "brique", "rondins"]:
		if t.contains(k):
			return {"cloison": 0.1, "clayonnage": 0.16, "pierre": 0.4, "colombage": 0.22, "brique": 0.3, "pierre_taille": 0.45, "rondins": 0.32}[k]
	return 0.2


## A-t-on le droit de fixer quelque chose à ce mur ?
static func refus_droit(s: Dictionary, etage: int, cle: String, cad: Cadastre) -> String:
	if Cadastre.maitre_etage(s, etage) == cle or s.get("proprio", "") == cle:
		return ""
	if cad != null and Cadastre.droit(cad.en(Vector2(float(s.x), float(s.z))), cle, "habiter"):
		return ""
	return "Ce mur n'est pas à toi."
