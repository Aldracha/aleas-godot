class_name Cadastre
extends RefCounted
## Parcelles et propriété (lot 8) — règles communes au serveur (qui fait foi) et au client (aperçu, affichage).
## Données : donnees/p10_parcelles.json (outils/generer_parcelles.py). Doc : docs/parcelles.md
##
## Une parcelle : {id, zone, bornes: [[x, z], …], prix, statut, proprio (clé), nom (du propriétaire),
##   droits: {clé: {nom, batir, recolter, coffres, habiter}}, note_pub?, bat? (rang du bâtiment de ville),
##   promis?: {cle, nom, fin} (celui qui l'a fait borner a la priorité pour l'acheter)}
## Les bornes sont les coins du terrain, dans l'ordre : de 3 à 12, tous les angles sont permis (docs/parcelles.md).
## Statuts : « a_vendre » (à acheter ou à louer), « vendue », « louee », « reservee » (projet de la ville, habitants PNJ),
##   « publique », « provisoire » (bornée, le prévôt n'a pas encore répondu).
## Identifiants : V01… (ville, un lot par bâtiment de la capitale), F01… (faubourgs), P… (bornées par les joueurs).

const DROITS := {"batir": "bâtir", "recolter": "récolter", "coffres": "ouvrir les coffres", "habiter": "habiter"}
const STATUTS := {"a_vendre": "à vendre ou à louer", "vendue": "vendue", "louee": "louée", "reservee": "réservée", "publique": "publique", "provisoire": "provisoire"}
const VILLE := "@ville"          # propriétaire des bâtiments saisis
const _CASE := 16.0

var parcelles := {}               # id -> parcelle
var obligatoire := true          # faut-il une parcelle pour bâtir ? (réglage du serveur)
var _grille := {}                 # Vector2i -> [ids]
var _contours := {}               # id -> PackedVector2Array
var _sale := true


static func D() -> Dictionary:
	return Donnees.parcelles


static func reg(cle: String) -> Variant:
	return D().reglages[cle]


# ================================================================ parcelles de départ
## Lots prédécoupés : un par bâtiment de la capitale, puis les faubourgs et la campagne.
func creer_lots() -> void:
	parcelles.clear()
	var V: Dictionary = D().ville
	var marge: float = float(reg("ville").marge)
	var B: Array = Donnees.capitale.get("batiments", [])
	var pnj := batiments_pnj()
	for k in B.size():
		var b: Dictionary = B[k]
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var e := Batiments.emprise({"w": P.w, "d": P.d, "r": b.r})
		var id := "V%02d" % (k + 1)
		var r := [snappedf(float(b.x) - e.x * 0.5 - marge, 0.5), snappedf(float(b.z) - e.y * 0.5 - marge, 0.5),
			snappedf(float(b.x) + e.x * 0.5 + marge, 0.5), snappedf(float(b.z) + e.y * 0.5 + marge, 0.5)]
		var publique: bool = b.plan in V.publics_plans or k == int(V.maison_prevot)
		var p := {"id": id, "zone": "ville", "bornes": b.bornes.duplicate(true) if b.has("bornes") else rect(r[0], r[1], r[2], r[3]), "statut": "publique" if publique else ("reservee" if k in pnj else "a_vendre"),
			"proprio": "", "nom": "", "droits": {}, "bat": k}
		p.prix = prix_terrain(p) + valeur_plan(P)
		if k in pnj:
			p.note_pub = "logement d'habitants de la ville"
		if k == int(V.maison_prevot):
			p.note_pub = "maison du prévôt"
		parcelles[id] = p
	for l in D().lots:
		parcelles[l.id] = {"id": l.id, "zone": l.zone, "bornes": l.bornes.duplicate(true), "prix": int(l.prix), "statut": "a_vendre",
			"proprio": "", "nom": "", "droits": {}}
	_sale = true


## Bâtiments de la ville gardés pour les habitants PNJ (part_pnj, arrondie au-dessus) : les moins chers d'abord,
## bien répartis (on prend des maisons, pas des granges ni des échoppes).
static func batiments_pnj() -> Array:
	var B: Array = Donnees.capitale.get("batiments", [])
	var n := ceili(B.size() * float(reg("part_pnj")))
	var maisons := []
	for k in B.size():
		if (str(B[k].plan).begins_with("ville_maison") or B[k].plan in ["rue_etroite", "rue_colombage", "rue_brique", "rue_bourgeoise"]) and k != int(D().ville.maison_prevot):
			maisons.append(k)
	var res := []
	for i in mini(n, maisons.size()):
		res.append(maisons[int((i + 0.5) * maisons.size() / n)])
	return res


## Valeur d'un bâtiment : le prix de ses matériaux, fois « facteur_batiment ».
static func valeur_plan(P: Dictionary) -> int:
	var t := 0.0
	var mats: Dictionary = P.get("materiaux", {})
	if mats.is_empty() and P.has("modules"):
		mats = Batiments.bilan(P).materiaux
	for o in mats:
		t += float(mats[o]) * float(Donnees.commerce.articles.get(o, {}).get("prix", reg("prix_defaut").get(o, 2)))
	return roundi(t * float(reg("facteur_batiment")))


# ================================================================ géométrie
## Les quatre bornes d'un rectangle.
static func rect(x0: float, z0: float, x1: float, z1: float) -> Array:
	return [[x0, z0], [x1, z0], [x1, z1], [x0, z1]]


static func contour(p: Dictionary) -> PackedVector2Array:
	return poly(p.bornes)


static func poly(bornes: Array) -> PackedVector2Array:
	var res := PackedVector2Array()
	for b in bornes:
		res.append(Vector2(float(b[0]), float(b[1])))
	return res


static func en_bornes(c: PackedVector2Array) -> Array:
	return Array(c).map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)])


## Les anciennes sauvegardes décrivaient une parcelle par des rectangles.
static func depuis_rects(rects: Array) -> Array:
	var c := poly(rect(rects[0][0], rects[0][1], rects[0][2], rects[0][3]))
	for r in rects.slice(1):
		var m := reunir(c, poly(rect(r[0], r[1], r[2], r[3])))
		if not m.is_empty():
			c = m
	return en_bornes(c)


## Deux terrains qui se touchent, en un seul contour (vide s'ils ne se touchent pas, ou s'il reste un trou au milieu).
static func reunir(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var m := Geometry2D.merge_polygons(a, b)
	if m.size() != 1:
		# un jour de quelques centimètres entre deux tracés au pas de 10 cm : on le referme
		var g := Geometry2D.offset_polygon(b, 0.12)
		if g.size() != 1:
			return PackedVector2Array()
		m = Geometry2D.merge_polygons(a, g[0])
	return simplifier(m[0]) if m.size() == 1 else PackedVector2Array()


## Enlève les bornes inutiles : doublons et points au milieu d'un côté droit.
static func simplifier(c: PackedVector2Array) -> PackedVector2Array:
	var pts := Array(c)
	var k := 0
	while k < pts.size() and pts.size() > 3:
		var a: Vector2 = pts[(k + pts.size() - 1) % pts.size()]
		var b: Vector2 = pts[k]
		var d: Vector2 = pts[(k + 1) % pts.size()]
		if a.distance_to(b) < 0.3 or Geometry2D.get_closest_point_to_segment(b, a, d).distance_to(b) < 0.15:
			pts.remove_at(k)
			k = maxi(0, k - 1)
		else:
			k += 1
	return PackedVector2Array(pts)


## Coupe un terrain par la droite qui passe par a et b : [un côté, l'autre], ou [] si elle ne le coupe pas en deux.
static func couper(c: PackedVector2Array, a: Vector2, b: Vector2) -> Array:
	if a.distance_to(b) < 0.5:
		return []
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	var res := []
	for sg in [1.0, -1.0]:
		var m := Geometry2D.intersect_polygons(c, PackedVector2Array([a - u * 900.0, a + u * 900.0, a + u * 900.0 + n * sg * 900.0, a - u * 900.0 + n * sg * 900.0]))
		if m.size() != 1:
			return []
		res.append(simplifier(m[0]))
	return res


static func aire(c: PackedVector2Array) -> float:
	var t := 0.0
	for i in c.size():
		t += c[i].cross(c[(i + 1) % c.size()])
	return absf(t) * 0.5


static func perimetre(c: PackedVector2Array) -> float:
	var t := 0.0
	for i in c.size():
		t += c[i].distance_to(c[(i + 1) % c.size()])
	return t


## Surface commune à deux terrains (m²).
static func empietement(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var t := 0.0
	for m in Geometry2D.intersect_polygons(a, b):
		if not Geometry2D.is_polygon_clockwise(m):
			t += aire(m)
	return t


static func boite(c: PackedVector2Array) -> Rect2:
	var r := Rect2(c[0], Vector2.ZERO)
	for q in c:
		r = r.expand(q)
	return r


static func distance_contour(c: PackedVector2Array, q: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(q, c):
		return 0.0
	var d := INF
	for i in c.size():
		d = minf(d, Geometry2D.get_closest_point_to_segment(q, c[i], c[(i + 1) % c.size()]).distance_to(q))
	return d


static func surface(p: Dictionary) -> float:
	return aire(contour(p))


static func centre(p: Dictionary) -> Vector2:
	var c := contour(p)
	var g := Vector2.ZERO
	var t := 0.0
	for i in c.size():
		var k := c[i].cross(c[(i + 1) % c.size()])
		g += (c[i] + c[(i + 1) % c.size()]) * k
		t += k
	return g / (3.0 * t) if absf(t) > 0.001 else c[0]


## Un point sûrement dans le terrain (le centre d'un terrain en L peut tomber dehors).
static func dedans(p: Dictionary) -> Vector2:
	var c := contour(p)
	var g := centre(p)
	if Geometry2D.is_point_in_polygon(g, c):
		return g
	for i in c.size():
		var m := (c[(i + c.size() - 1) % c.size()] + c[i] + c[(i + 1) % c.size()]) / 3.0
		if Geometry2D.is_point_in_polygon(m, c):
			return m
	return c[0]


## Prix du terrain seul (sans bâtiment, sans bonus de rivière ni malus de pente).
static func prix_terrain(p: Dictionary) -> int:
	return roundi(surface(p) * float(reg(p.zone).prix_m2))


static func loyer(p: Dictionary) -> int:
	return maxi(1, roundi(float(p.prix) * float(reg("loyer"))))


## Impôt par saison : une part du prix, plus une taxe au m² de plancher selon l'usage de chaque étage.
static func impot(p: Dictionary, batiments_dessus: Array) -> int:
	var t := float(p.prix) * float(reg("impot"))
	for s in batiments_dessus:
		if s.get("type", "") != "batiment":
			continue
		for n in int(s.get("etages", 1)):
			t += surface_etage(s, n) * float(D().usages.get(usage(s, n), {}).get("taxe_m2", 0.0))
	return maxi(1, roundi(t))


## Surface de plancher d'un étage (m²) : les cases de sol ; au rez-de-chaussée sans sol posé, toute l'emprise.
static func surface_etage(s: Dictionary, n: int) -> float:
	var cases := {}
	for m in s.get("modules", []):
		if int(m.n) == n and Batiments.def(m.t).get("famille", "") in ["sol", "acces"]:
			cases[Vector2i(int(m.i), int(m.j))] = 0.5 if m.has("q") else 1.0
	var c: float = float(Donnees.construction.reglages.case)
	if cases.is_empty():
		return float(s.w) * float(s.d) * c * c if n == 0 else 0.0
	return cases.values().reduce(func(a, b): return a + b, 0.0) * c * c


static func usage(s: Dictionary, n: int) -> String:
	return str(s.get("usages", {}).get(str(n), "habitation"))


## Un étage peut-il avoir cet usage ? "" si oui.
static func refus_usage(s: Dictionary, n: int, u: String) -> String:
	var def: Dictionary = D().usages.get(u, {})
	if def.is_empty():
		return "Usage inconnu."
	if n < 0 or n >= int(s.get("etages", 1)):
		return "Cet étage n'existe pas."
	var m2 := surface_etage(s, n)
	if m2 < float(def.min_m2):
		return "Trop petit pour cet usage : %d m² ici, il en faut au moins %d." % [int(m2), int(def.min_m2)]
	return ""


# ================================================================ recherche
func remplacer(p: Dictionary) -> void:
	parcelles[str(p.id)] = p
	_sale = true


func retirer(id: String) -> void:
	parcelles.erase(id)
	_sale = true


func _refaire() -> void:
	_sale = false
	_grille.clear()
	_contours.clear()
	for id in parcelles:
		_contours[id] = contour(parcelles[id])
		var r := boite(_contours[id])
		for i in range(floori(r.position.x / _CASE), floori(r.end.x / _CASE) + 1):
			for k in range(floori(r.position.y / _CASE), floori(r.end.y / _CASE) + 1):
				var c := Vector2i(i, k)
				if not _grille.has(c):
					_grille[c] = []
				_grille[c].append(id)


## La parcelle qui contient ce point ({} si aucune).
func en(p: Vector2) -> Dictionary:
	if _sale:
		_refaire()
	for id in _grille.get(Vector2i(floori(p.x / _CASE), floori(p.y / _CASE)), []):
		if Geometry2D.is_point_in_polygon(p, _contours[id]):
			return parcelles[id]
	return {}


func proches(p: Vector2, rayon: float) -> Array:
	return parcelles.values().filter(func(q): return distance(q, p) <= rayon)


static func distance(p: Dictionary, q: Vector2) -> float:
	return distance_contour(contour(p), q)


## Zone d'un point : « ville », « abords » (fossé des remparts), « faubourg » ou « campagne ».
static func zone_de(p: Vector2) -> String:
	if Donnees.capitale.is_empty():
		return "campagne"
	if Capitale.dedans(p):
		return "ville"
	var d := p.distance_to(Capitale.centre()) - float(Donnees.capitale.rayon)
	if d < float(reg("abords_remparts")):
		return "abords"
	return "faubourg" if d < float(reg("faubourg_jusqu_a")) else "campagne"


## Place du panneau : au milieu du côté le mieux tourné vers la ville, un peu à l'intérieur.
## Où l'on accroche le panneau d'une maison de ville : au-dessus de sa porte, à plat contre la façade ; sans porte (une
## grange), au milieu d'un pan de mur plein, à hauteur d'yeux. {ou (axe du mur), n (vers dehors), t (module), haut}
static func facade(k: int) -> Dictionary:
	var b: Dictionary = Donnees.capitale.batiments[k]
	var P: Dictionary = Donnees.construction.plans[b.plan]
	var s := {"x": float(b.x), "z": float(b.z), "r": int(b.r), "a": float(b.get("a", 0.0)), "w": int(P.w), "d": int(P.d)}
	var plein := {}
	for m in P.modules:
		if int(m.n) != 0 or int(m.get("c", -1)) != 2 or Batiments.def(m.t).get("famille", "") != "mur":
			continue
		var o := str(Batiments.def(m.t).get("ouverture", ""))
		if o == "porte" or (o == "" and plein.is_empty()):
			var ou := Batiments.position_module(s, m)
			var r := {"ou": ou, "n": (ou - Batiments.centre_case(s, int(m.i), int(m.j))).normalized(), "t": str(m.t), "haut": 2.64 if o == "porte" else 1.6}
			if o == "porte":
				return r
			plein = r
	return plein


## Où se tient le panneau d'une parcelle (et où l'on doit être pour le lire).
static func panneau(p: Dictionary) -> Vector2:
	if p.has("bat"):
		var f := facade(int(p.bat))
		if not f.is_empty():
			return f.ou - f.n * 0.1
	var but: Vector2 = Capitale.centre() if not Donnees.capitale.is_empty() else Vector2.ZERO
	var c := contour(p)
	var vers := (but - centre(p)).normalized()
	var mieux := -INF
	var res := c[0]
	for i in c.size():
		var a := c[i]
		var b := c[(i + 1) % c.size()]
		var m := (a + b) * 0.5
		var n := Vector2((b - a).y, -(b - a).x).normalized()
		if Geometry2D.is_point_in_polygon(m + n * 0.2, c):
			n = -n
		var note := n.dot(vers) + minf(a.distance_to(b), 12.0) * 0.02
		if note > mieux and Geometry2D.is_point_in_polygon(m - n * 0.4, c):
			mieux = note
			res = m - n * 0.4
	return res


# ================================================================ droits
static func droit(p: Dictionary, cle: String, quoi: String) -> bool:
	if p.is_empty() or cle == "":
		return false
	if p.proprio == cle:
		return true
	return bool(p.get("droits", {}).get(cle, {}).get(quoi, false))


## Droit d'agir ici : vrai hors de toute parcelle privée.
func droit_ici(cle: String, ici: Vector2, quoi: String) -> bool:
	var p := en(ici)
	return p.is_empty() or p.proprio == "" or droit(p, cle, quoi)


## Peut-on bâtir sur tout ce rectangle [x0, z0, x1, z1] ? "" si oui, sinon la raison. Sur un terrain provisoire, on
## s'installe (meubles, coffre, champ, abri), mais on n'ouvre pas de chantier (`gros`).
func refus_batir(cle: String, r: Array, gros := false) -> String:
	if not obligatoire:
		return ""
	var x0 := float(r[0])
	var z0 := float(r[1])
	var nx := maxi(1, ceili((float(r[2]) - x0) / 1.0))
	var nz := maxi(1, ceili((float(r[3]) - z0) / 1.0))
	var points := []
	for i in nx + 1:
		for k in nz + 1:
			points.append(Vector2(lerpf(x0 + 0.01, float(r[2]) - 0.01, float(i) / nx), lerpf(z0 + 0.01, float(r[3]) - 0.01, float(k) / nz)))
	return _refus_points(cle, points, Vector2((x0 + float(r[2])) * 0.5, (z0 + float(r[3])) * 0.5), gros)


## De même pour un bâtiment, tourné comme on veut : tous les points de son plan doivent être chez soi.
func refus_batir_plan(cle: String, s: Dictionary) -> String:
	if not obligatoire:
		return ""
	var c := float(Donnees.construction.reglages.case)
	var points := []
	for i in int(s.w) * 2 + 1:
		for k in int(s.d) * 2 + 1:
			points.append(Batiments.vers_monde(s, clampf(i * c * 0.5, 0.01, int(s.w) * c - 0.01), clampf(k * c * 0.5, 0.01, int(s.d) * c - 0.01)))
	return _refus_points(cle, points, Vector2(float(s.x), float(s.z)), true)


func _refus_points(cle: String, points: Array, milieu: Vector2, gros: bool) -> String:
	var ok := 0
	var autre := {}
	for q in points:
		var p := en(q)
		if droit(p, cle, "batir"):
			ok += 1
		elif not p.is_empty():
			autre = p
	if ok == points.size():
		if gros and en(milieu).get("statut", "") == "provisoire":
			return "Ce terrain est provisoire : on n'y ouvre pas de chantier avant la réponse du prévôt."
		return ""
	if ok > 0:
		return "Cela dépasse de ta parcelle (touche P : voir les limites)."
	if autre.is_empty():
		return "On ne bâtit que sur sa parcelle : achète ou loue un terrain au prévôt (touche P : voir les parcelles)."
	return str(raison_autre(autre))


static func raison_autre(p: Dictionary) -> String:
	match str(p.statut):
		"a_vendre":
			return "Parcelle %s : à vendre (%s) ou à louer. Va voir son panneau ou le prévôt." % [p.id, Donnees.monnaie(int(p.prix))]
		"reservee", "publique":
			return "La parcelle %s appartient à la ville." % p.id
		"provisoire":
			return "%s a borné ce terrain et attend la réponse du prévôt." % p.nom
	return "La parcelle %s est à %s." % [p.id, p.nom]


## Emprise d'un bâtiment ou d'une construction, en rectangle [x0, z0, x1, z1].
static func emprise(s: Dictionary) -> Array:
	var e: Vector2
	if Batiments.est_batiment(s) or s.has("w"):
		e = Batiments.emprise(s) * 0.5
	else:
		var r := float(Donnees.recettes.get(s.get("type", ""), {}).get("emprise", 1.0))
		e = Vector2(r, r)
	return [float(s.x) - e.x, float(s.z) - e.y, float(s.x) + e.x, float(s.z) + e.y]


# ================================================================ monter aux étages
## Qui peut monter à l'étage n, si son maître l'a fermé ? (Les portes de la rue ont de vraies serrures : Portes.)
static func peut_entrer(s: Dictionary, n: int, cle: String) -> bool:
	if not s.get("ferme", {}).get(str(n), false):
		return true
	if cle == "*" or cle == s.get("proprio", ""):
		return true
	var occ: Dictionary = s.get("occupants", {})
	if occ.get(str(n), {}).get("cle", "") == cle:
		return true
	if n == 0 and occ.values().any(func(o): return o.get("cle", "") == cle):
		return true
	return cle in s.get("entrants", [])


## Celui qui est chez lui à cet étage : l'occupant s'il y en a un, sinon le propriétaire du bâtiment.
static func maitre_etage(s: Dictionary, n: int) -> String:
	var o: Dictionary = s.get("occupants", {}).get(str(n), {})
	return str(o.cle) if str(o.get("cle", "")) != "" else str(s.get("proprio", ""))


# ================================================================ bornage
## Où planter une borne qu'on pose ici : sur la borne d'un voisin toute proche, sur sa limite, ou au demi-mètre.
func accrocher(q: Vector2, sauf: Array = []) -> Vector2:
	var coin := Vector2.INF
	var bord := Vector2.INF
	for p in proches(q, 1.5):
		if p.id in sauf:
			continue
		var c := contour(p)
		for i in c.size():
			if c[i].distance_to(q) < minf(1.2, coin.distance_to(q)):
				coin = c[i]
			var b := Geometry2D.get_closest_point_to_segment(q, c[i], c[(i + 1) % c.size()])
			if b.distance_to(q) < minf(0.9, bord.distance_to(q)):
				bord = b
	if coin != Vector2.INF:
		return coin
	return bord.snappedf(0.1) if bord != Vector2.INF else q.snappedf(0.5)


## Peut-on borner ce terrain ? "" si oui. `sauf` : ids ignorés (la parcelle modifiée) ; `prevot` : il peut aussi borner
## dans la ville ; `fini` : false pendant qu'on pose les bornes (on ne juge pas encore la taille).
func refus_trace(monde: Monde, bornes: Array, sauf: Array = [], prevot := false, fini := true) -> String:
	var B: Dictionary = reg("bornes")
	var c := poly(bornes)
	if c.size() < 3:
		return "Il faut au moins trois bornes." if fini else ""
	if c.size() > int(B.max):
		return "Douze bornes au plus."
	for i in c.size():
		var a := c[i]
		var b := c[(i + 1) % c.size()]
		if a.distance_to(b) < float(B.cote_min):
			return "Deux bornes sont trop proches (%d m au moins)." % int(B.cote_min)
		for k in range(i + 2, c.size()):
			if (k + 1) % c.size() != i and Geometry2D.segment_intersects_segment(a, b, c[k], c[(k + 1) % c.size()]) != null:
				return "Les côtés se croisent."
	# les lieux : ni la ville (sauf le prévôt), ni le fossé, ni les rues, ni l'eau
	var zones := {}
	for i in c.size():
		var a := c[i]
		var b := c[(i + 1) % c.size()]
		var n := maxi(1, ceili(a.distance_to(b) / 3.0))
		for k in n:
			var q := a.lerp(b, float(k) / n)
			if q.x < 10 or q.y < 10 or q.x > monde.taille * monde.espacement - 10 or q.y > monde.taille * monde.espacement - 10:
				return "C'est le bord du monde."
			zones[zone_de(q)] = true
	if zones.has("abords"):
		return "Trop près des remparts : le fossé reste libre."
	if zones.has("ville") and not prevot:
		return "Dans la ville, seul le prévôt trace les terrains."
	if zones.has("ville") and zones.size() > 1:
		return "Un terrain est dans la ville ou dehors, pas les deux."
	for res in D().reserves:
		if distance_contour(c, Vector2(float(res.x), float(res.z))) < float(res.r):
			return "Lieu réservé (%s)." % res.nom
	for v in D().get("voies", []):
		if distance_voie(c, v) < float(v.largeur) * 0.5 - 0.05:
			return "Le passage doit rester libre (%s)." % v.nom
	var r := boite(c)
	var x := r.position.x
	while x <= r.end.x:
		var z := r.position.y
		while z <= r.end.y:
			if monde.profondeur_eau(x, z) > -0.1 and Geometry2D.is_point_in_polygon(Vector2(x, z), c):
				return "L'eau et ses rives restent à tous."
			z += 1.5
		x += 1.5
	if _sale:
		_refaire()
	for id in parcelles:
		if not id in sauf and boite(_contours[id]).intersects(r) and empietement(c, _contours[id]) > 0.4:
			return "Cela empiète sur la parcelle %s." % id
	if not fini:
		return ""
	var Z: Dictionary = reg(zone_des_bornes(bornes))
	var m2 := aire(c)
	if m2 < float(Z.surface_min):
		return "%s : au moins %d m² (ici %d)." % [Z.nom, int(Z.surface_min), int(m2)]
	if m2 > float(Z.surface_max):
		return "%s : au plus %d m² (ici %d)." % [Z.nom, int(Z.surface_max), int(m2)]
	if 4.0 * m2 / perimetre(c) < float(B.largeur_min):
		return "Ce terrain est trop étroit."
	return ""


## Distance entre un terrain et une rue {points: [[x, z], …], largeur}.
static func distance_voie(c: PackedVector2Array, v: Dictionary) -> float:
	var d := INF
	for k in v.points.size() - 1:
		var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
		var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
		if Geometry2D.is_point_in_polygon(a, c) or Geometry2D.is_point_in_polygon(b, c):
			return 0.0
		for i in c.size():
			var pts := Geometry2D.get_closest_points_between_segments(a, b, c[i], c[(i + 1) % c.size()])
			d = minf(d, pts[0].distance_to(pts[1]))
	return d


static func zone_des_bornes(bornes: Array) -> String:
	var z := zone_de(centre({"bornes": bornes}))
	return z if z in ["ville", "campagne"] else "faubourg"
