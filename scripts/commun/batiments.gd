class_name Batiments
extends RefCounted
## Construction (phase A) — géométrie commune au serveur (qui fait foi) et au client (prédiction des déplacements) :
## où tombe chaque module d'un plan posé, quels murs bâtis arrêtent un personnage, à quelle hauteur on marche sur un
## plancher, et à quel étage. Données : donnees/construction.json (outils/generer_plans.py). Doc : docs/construction.md
##
## Un bâtiment (structure « chantier » ou « batiment ») : {x, z (centre), r (0-3 quarts de tour), w, d (cases),
## base_y (hauteur du sol fini), modules: [{t, i, j, n, c?, h?, f (heures faites), m (matériaux pris)}]}.
## Demi-case (lot 4 du 29/12) : un sol ou un toit avec « q » n'occupe que le triangle du coin q (0 nord-ouest,
## 1 nord-est, 2 sud-est, 3 sud-ouest) ; le mur en biais est sur le « côté » 4 (nord-ouest / sud-est) ou 5 (nord-est /
## sud-ouest), avec le même q.
## Un module est BÂTI quand f >= son travail requis ; seuls les modules bâtis arrêtent et portent.

const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const COTES_Q := [[0, 3], [0, 1], [1, 2], [2, 3]]     # côtés droits de la demi-case du coin q
const DIAG_Q := [5, 4, 5, 4]                          # son côté en biais
const ANGLE_C := [0.0, -PI / 2.0, PI, PI / 2.0]      # rotation d'un module « case » orienté vers c (repère du plan)

## Un escalier monte un étage (3 m) en LONG_ESCALIER mètres : il occupe sa case, et ses premières marches avancent dans la
## case de devant (qui a toujours un sol). À 45 degrés, on ne se cogne pas au plancher du dessus.
const LONG_ESCALIER := 3.0

const INTERDIT := -99         # pas interdit (l'étage -1, lui, existe : ce sont les grottes)

var passant := "*"            # clé de celui qui se déplace ; « * » : ouvre toutes les portes (PNJ) ; « ! » : aucune (bêtes, brigands)
var _liste := {}          # id -> {s, theta, segments: {n: [[a, b]]}, sols: {n: {Vector2i: true}}, rayon}
## Rampes : escaliers qu'on monte en marchant (escaliers des bâtiments, des tours, des remparts). Un rectangle
## {centre, axe (vers le haut), long, larg, y0, y1, e0 (étage du bas), e1 (étage du haut), id}. Sur la rampe on est
## à l'étage du bas ; on en sort par le haut à l'étage du haut, par le bas à l'étage du bas ; pas par les côtés.
var rampes: Array = []
## Surfaces : sols qui ne sont pas des cases de bâtiment (chemin de ronde des remparts) :
## {poly: PackedVector2Array, etage, hauteur: Callable(x, z) -> float, id}.
var surfaces: Array = []
## Joints entre deux niveaux d'une mine : {p, t, demi, ea, eb} — franchir p dans le sens t mène de l'étage ea à l'étage eb.
var joints: Array = []
## Murs fixes du monde (remparts, tours) : {n: [[a, b]]}, comme ceux des bâtiments.
var murs_fixes := {}
## Enceinte de la capitale (polygone) et ses portes [[intérieur, extérieur]] : les chemins des PNJ passent par une porte.
var enceinte := PackedVector2Array()
var portes: Array = []
## Les mêmes, rangés par cases de 8 m : {étage: {Vector2i: [segments]}}. Refait par invalider().
var _fixes := {}


var obstacles: Obstacles                # troncs et rochers (null : on passe à travers)


## Murs fixes de cet étage près de ce point.
func _fixes_pres(p: Vector2, etage: int) -> Array:
	if _sale:
		_refaire_grille()
	return _fixes.get(etage, {}).get(_case_g(p), [])


## Ceux qu'un trajet de a à b peut croiser.
func _fixes_entre(a: Vector2, b: Vector2, etage: int) -> Array:
	if _sale:
		_refaire_grille()
	var F: Dictionary = _fixes.get(etage, {})
	if F.is_empty():
		return []
	var res := {}
	var lo := _case_g(Vector2(minf(a.x, b.x), minf(a.y, b.y)))
	var hi := _case_g(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)))
	for i in range(lo.x, hi.x + 1):
		for j in range(lo.y, hi.y + 1):
			for seg in F.get(Vector2i(i, j), []):
				res[seg] = true
	return res.keys()


static func R() -> Dictionary:
	return Donnees.construction.reglages


static func def(t: String) -> Dictionary:
	return Donnees.construction.modules.get(t, {})


static func requis(m: Dictionary) -> float:
	return float(def(m.t).get("travail", 1.0)) * float(R().facteur_duree)


static func bati(m: Dictionary) -> bool:
	return float(m.get("f", 0.0)) >= requis(m) - 0.0001


static func est_batiment(s: Dictionary) -> bool:
	return s.get("type", "") in ["chantier", "batiment"]


## Taille du plan au sol, en mètres, une fois tourné.
static func emprise(s: Dictionary) -> Vector2:
	var c: float = float(R().case)
	var e := Vector2(float(s.w) * c, float(s.d) * c)
	var t := theta(s)
	if absf(sin(2.0 * t)) < 0.001:
		return e if int(roundf(t / (PI * 0.5))) % 2 == 0 else Vector2(e.y, e.x)
	return Vector2(e.x * absf(cos(t)) + e.y * absf(sin(t)), e.x * absf(sin(t)) + e.y * absf(cos(t)))


## Rayon du cercle qui contient le bâtiment (chevauchements, interactions).
static func rayon(s: Dictionary) -> float:
	return Vector2(float(s.w), float(s.d)).length() * float(R().case) * 0.5


## Orientation : r quarts de tour, plus un angle libre `a` (radians) pour les maisons qui suivent leur rue.
static func theta(s: Dictionary) -> float:
	return float(int(s.r)) * PI * 0.5 + float(s.get("a", 0.0))


## Repère du plan (mètres, origine au coin nord-ouest) -> monde (x, z).
static func vers_monde(s: Dictionary, lx: float, lz: float) -> Vector2:
	var c: float = float(R().case)
	var v := Basis(Vector3.UP, theta(s)) * Vector3(lx - float(s.w) * c * 0.5, 0, lz - float(s.d) * c * 0.5)
	return Vector2(float(s.x) + v.x, float(s.z) + v.z)


## Les quatre coins au sol, tournés comme le bâtiment.
static func contour(s: Dictionary) -> PackedVector2Array:
	var c: float = float(R().case)
	return PackedVector2Array([vers_monde(s, 0, 0), vers_monde(s, float(s.w) * c, 0), vers_monde(s, float(s.w) * c, float(s.d) * c), vers_monde(s, 0, float(s.d) * c)])


## Monde -> repère du plan (mètres, origine au coin nord-ouest).
static func vers_plan(s: Dictionary, x: float, z: float) -> Vector2:
	var c: float = float(R().case)
	var v := Basis(Vector3.UP, -theta(s)) * Vector3(x - float(s.x), 0, z - float(s.z))
	return Vector2(v.x + float(s.w) * c * 0.5, v.z + float(s.d) * c * 0.5)


## Case du plan sous un point du monde (Vector2i(-1, -1) si dehors).
static func case_de(s: Dictionary, x: float, z: float) -> Vector2i:
	var c: float = float(R().case)
	var p := vers_plan(s, x, z)
	var i := floori(p.x / c)
	var j := floori(p.y / c)
	if i < 0 or j < 0 or i >= int(s.w) or j >= int(s.d):
		return Vector2i(-1, -1)
	return Vector2i(i, j)


## Centre d'une case (monde).
static func centre_case(s: Dictionary, i: int, j: int) -> Vector2:
	var c: float = float(R().case)
	return vers_monde(s, (i + 0.5) * c, (j + 0.5) * c)


## Les deux bouts du côté c de la case (i, j), dans le repère du plan (x croissant pour c = 0/2, z croissant pour 1/3).
static func bord_plan(i: int, j: int, c: int) -> Array:
	var k: float = float(R().case)
	match c:
		0: return [Vector2(i * k, j * k), Vector2((i + 1) * k, j * k)]
		1: return [Vector2((i + 1) * k, j * k), Vector2((i + 1) * k, (j + 1) * k)]
		2: return [Vector2(i * k, (j + 1) * k), Vector2((i + 1) * k, (j + 1) * k)]
		4: return [Vector2(i * k, j * k), Vector2((i + 1) * k, (j + 1) * k)]
		5: return [Vector2(i * k, (j + 1) * k), Vector2((i + 1) * k, j * k)]
		_: return [Vector2(i * k, j * k), Vector2(i * k, (j + 1) * k)]


## Ce point de la case (fx, fz de 0 à 1) est-il dans la demi-case du coin q ? (q < 0 : case entière)
static func dans_demi(q: int, fx: float, fz: float) -> bool:
	match q:
		0: return fx + fz <= 1.02
		1: return fx >= fz - 0.02
		2: return fx + fz >= 0.98
		3: return fx <= fz + 0.02
	return true


## Demi-largeur du passage laissé par une ouverture (0 : on ne passe pas).
static func passage(t: String) -> float:
	return {"porte": 0.5, "baie": 0.75}.get(str(def(t).get("ouverture", "")), 0.0)


## Où travaille-t-on sur ce module ? (monde) Le centre de la case, ou le milieu du côté.
static func position_module(s: Dictionary, m: Dictionary) -> Vector2:
	if def(m.t).get("place", "case") == "bord":
		var b := bord_plan(int(m.i), int(m.j), int(m.c))
		var mil: Vector2 = (b[0] + b[1]) * 0.5
		return vers_monde(s, mil.x, mil.y)
	return centre_case(s, int(m.i), int(m.j))


## Distance d'un point au bâtiment (0 dedans).
static func distance(s: Dictionary, x: float, z: float) -> float:
	var p := vers_plan(s, x, z)
	var c: float = float(R().case)
	var dx := maxf(0.0, maxf(-p.x, p.x - float(s.w) * c))
	var dz := maxf(0.0, maxf(-p.y, p.y - float(s.d) * c))
	return Vector2(dx, dz).length()


## Arrivée en haut d'un escalier ou d'une échelle (module m de l'étage n) : [case d'arrivée, étage n + 1].
static func arrivee_haut(m: Dictionary) -> Vector2i:
	if m.t == "escalier":
		var d: Vector2 = DIRS[int(m.get("c", 0))]
		return Vector2i(int(m.i) + int(d.x), int(m.j) + int(d.y))
	return Vector2i(int(m.i), int(m.j))


# ================================================================ pose d'un plan
## Coins et points du sol sous le plan, pour juger la pente : [hmin, hmax, sec].
static func releve_terrain(monde: Monde, s: Dictionary) -> Array:
	var c: float = float(R().case)
	var hmin := INF
	var hmax := -INF
	var sec := true
	for a in int(s.w) * 2 + 1:
		for b in int(s.d) * 2 + 1:
			var p := vers_monde(s, a * c * 0.5, b * c * 0.5)
			var h := monde.hauteur(p.x, p.y)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
			if monde.profondeur_eau(p.x, p.y) > -0.15:
				sec = false
	return [hmin, hmax, sec]


## Peut-on poser ce plan ici ? "" si oui. Partagé par le client (fantôme vert / rouge) et le serveur (qui tranche).
## `plan` : l'identifiant d'un plan tout fait, ou le plan lui-même (Dictionary : w, d, modules), ou {} si inconnu.
static func refus_plan(monde: Monde, structures: Array, ressource_presente: Callable, pos_joueur: Vector3,
		plan: Variant, x: float, z: float, r: int, ignorer := -1, cad: Cadastre = null, cle := "", a := 0.0) -> String:
	var P: Dictionary = plan if typeof(plan) == TYPE_DICTIONARY else Donnees.construction.plans.get(str(plan), {})
	if P.is_empty():
		return "Plan inconnu."
	var s := {"x": x, "z": z, "r": r, "a": a, "w": P.w, "d": P.d}
	var V: Dictionary = Donnees.regles.village
	var ray := rayon(s)
	if distance(s, pos_joueur.x, pos_joueur.z) > float(V.distance_pose_max):
		return "Trop loin de toi."
	if Vector2(x, z).distance_to(monde.point("village")) < float(V.rayon_construction_interdite) + ray:
		return "Le village appartient à tous : construis en dehors."
	if not Donnees.capitale.is_empty() and Vector2(x, z).distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 10.0 + ray:
		return "Trop près des remparts de la capitale : laisse un fossé libre (10 m)."
	if cad:
		var refus_p := cad.refus_batir_plan(cle, s)
		if refus_p != "":
			return refus_p
	var t := releve_terrain(monde, s)
	if not t[2]:
		return "Le sol est trop humide ici."
	if float(t[1]) - float(t[0]) > float(R().pente_max):
		return "Le terrain est trop en pente (%.1f m de dénivelé, %.1f au plus)." % [float(t[1]) - float(t[0]), float(R().pente_max)]
	for o in structures:
		if int(o.get("id", -2)) == ignorer:
			continue
		var ro: float = rayon(o) if est_batiment(o) else float(Donnees.recettes.get(o.type, {}).get("emprise", 1.0))
		if est_batiment(o):
			# deux bâtiments : rectangles qui ne se touchent pas (on teste les coins de l'un dans l'autre, et le centre)
			if distance(o, x, z) < 0.5 or distance(s, float(o.x), float(o.z)) < 0.5 or _rectangles_proches(s, o):
				return "Il y a déjà une construction ici."
		elif distance(s, float(o.x), float(o.z)) < ro + 0.2:
			return "Il y a déjà une construction ici."
	for res in monde.ressources:
		if absf(float(res[2]) - x) < ray + 1.5 and absf(float(res[3]) - z) < ray + 1.5:
			if distance(s, float(res[2]), float(res[3])) < 0.8 and ressource_presente.call(int(res[0])):
				return "Dégage d'abord le terrain (arbre, rocher ou buisson)."
	return ""


static func _rectangles_proches(a: Dictionary, b: Dictionary) -> bool:
	var c: float = float(R().case)
	for s in [[a, b], [b, a]]:
		for u in [0.0, 0.5, 1.0]:
			for v in [0.0, 0.5, 1.0]:
				var p := vers_monde(s[0], u * float(s[0].w) * c, v * float(s[0].d) * c)
				if distance(s[1], p.x, p.y) < 0.4:
					return true
	return false


## Au pied ou au milieu d'un escalier ou d'une échelle de cet étage (on n'y pose rien) ?
static func sur_passage(s: Dictionary, x: float, z: float, n := 0) -> bool:
	var p := Vector2(x, z)
	for m in s.get("modules", []):
		if int(m.n) != n or def(m.t).get("famille", "") != "acces" or not bati(m):
			continue
		var c := centre_case(s, int(m.i), int(m.j))
		if c.distance_to(p) < 1.3:
			return true
		if m.t == "escalier":                      # les marches du bas, dans la case de devant
			var d: Vector2 = DIRS[int(m.get("c", 0))]
			var a := vers_monde(s, (int(m.i) + 0.5 - d.x) * 2.0, (int(m.j) + 0.5 - d.y) * 2.0)
			if Geometry2D.get_closest_point_to_segment(p, c, c.lerp(a, 0.75)).distance_to(p) < 1.1:
				return true
	return false


## Hauteur du sol fini d'un plan posé ici : le point le plus haut du terrain, un peu rehaussé.
static func base_y(monde: Monde, s: Dictionary) -> float:
	return float(releve_terrain(monde, s)[1]) + float(R().rehausse)


# ================================================================ plans dessinés (atelier d'architecte, agrandissements)
const TAILLE_MAX := 8         # cases de côté
const ETAGES_MAX := 3


## Clé d'emplacement d'un module : deux modules ne peuvent pas avoir la même. Un côté partagé par deux cases a une
## seule clé (le côté est de (i, j) est le côté ouest de (i + 1, j)).
static func emplacement(m: Dictionary) -> String:
	var dm := def(m.t)
	var f: String = dm.get("famille", "")
	if dm.get("place", "case") == "bord":
		var i := int(m.i)
		var j := int(m.j)
		var c := int(m.c)
		if c >= 4:
			return "%s:%d:%d:%d:4" % ["pignon" if f == "pignon" else "bord", i, j, int(m.n)]     # un seul biais par case
		if c == 1:
			i += 1
			c = 3
		elif c == 2:
			j += 1
			c = 0
		return "%s:%d:%d:%d:%d" % ["pignon" if f == "pignon" else "bord", i, j, int(m.n), c]
	var couche := "sol" if f in ["sol", "vide"] else ("acces" if f == "acces" else "toit")
	return "%s:%d:%d:%d" % [couche, int(m.i), int(m.j), int(m.n)]


## Un plan dessiné est-il bâtissable ? Liste des erreurs (vide : oui). Partagé : l'éditeur les affiche, le serveur tranche.
static func erreurs_plan(P: Dictionary) -> Array:
	var err := []
	var w := int(P.get("w", 0))
	var d := int(P.get("d", 0))
	if w < 1 or d < 1 or w > TAILLE_MAX or d > TAILLE_MAX:
		return ["Un plan fait de 1 à %d cases de côté." % TAILLE_MAX]
	var mods: Array = P.get("modules", [])
	if mods.is_empty():
		return ["Le plan est vide."]
	if mods.size() > 700:
		return ["Trop de modules."]
	var vus := {}
	var sols := {}        # "i:j:n" -> type du sol (sol_terre, plancher, trappe) ou de l'accès
	var acces := {}
	var demis := {}       # "i:j:n" -> coin gardé
	var portes_rdc := 0
	for m in mods:
		if typeof(m) != TYPE_DICTIONARY or not Donnees.construction.modules.has(str(m.get("t", ""))):
			return ["Module inconnu."]
		var n := int(m.get("n", -1))
		if int(m.get("i", -1)) < 0 or int(m.get("i", 0)) >= w or int(m.get("j", -1)) < 0 or int(m.get("j", 0)) >= d or n < 0 or n >= ETAGES_MAX:
			return ["Un module sort du plan."]
		var dm := def(m.t)
		if (dm.get("place", "") == "bord" or dm.get("famille", "") in ["acces", "toit"]) and not int(m.get("c", -1)) in ([0, 1, 2, 3, 4, 5] if dm.get("place", "") == "bord" else [0, 1, 2, 3]):
			return ["Un module n'a pas d'orientation."]
		if m.has("q") and (not int(m.q) in [0, 1, 2, 3] or dm.famille == "acces" or m.t == "trappe"):
			return ["Ce module ne se coupe pas en deux."]
		var e := emplacement(m)
		if vus.has(e):
			err.append("Deux modules au même endroit (%s)." % str(dm.nom).to_lower())
		vus[e] = true
		var k := "%d:%d:%d" % [int(m.i), int(m.j), n]
		if dm.famille == "sol":
			sols[k] = m.t
			if m.has("q"):
				demis[k] = int(m.q)
		elif dm.famille == "acces":
			acces[k] = m
		if dm.get("ouverture", "") in ["porte", "baie", "libre"] and n == 0 and not dm.get("interieur", false):
			portes_rdc += 1
	# cage d'escalier : la case au-dessus d'un escalier est vide, mais elle fait partie de l'étage (murs, toit)
	var cage := {}
	for m in mods:
		if m.t == "escalier":
			cage["%d:%d:%d" % [int(m.i), int(m.j), int(m.n) + 1]] = true
		elif m.t == "tremie":
			cage["%d:%d:%d" % [int(m.i), int(m.j), int(m.n)]] = true
	var cle := func(i: int, j: int, n: int) -> String: return "%d:%d:%d" % [i, j, n]
	# la case k offre-t-elle du sol le long de son côté c ?
	var borde := func(k: String, c: int) -> bool:
		if not (sols.has(k) or acces.has(k) or cage.has(k)):
			return false
		return not demis.has(k) or c in COTES_Q[demis[k]] or c == DIAG_Q[demis[k]]
	for m in mods:
		var dm := def(m.t)
		var i := int(m.i)
		var j := int(m.j)
		var n := int(m.n)
		var k: String = cle.call(i, j, n)
		match dm.famille:
			"mur", "pignon":
				if dm.famille == "pignon":
					continue
				var c := int(m.c)
				var ici: bool = borde.call(k, c)
				var la: bool = ici and not demis.has(k)
				if c < 4:
					var dv: Vector2 = DIRS[c]
					la = borde.call(cle.call(i + int(dv.x), j + int(dv.y), n), (c + 2) % 4)
				if not ici and not la:
					err.append("Un mur (étage %d) ne borde aucun sol." % n)
					break
				if dm.get("interieur", false) and not (ici and la):
					err.append("Une cloison se pose à l'intérieur, entre deux sols.")
					break
			"sol":
				if n > 0 and not (sols.has(cle.call(i, j, n - 1)) or acces.has(cle.call(i, j, n - 1)) or cage.has(cle.call(i, j, n - 1))):
					err.append("Un plancher de l'étage %d n'a rien en dessous." % n)
					break
				if n > 0 and demis.has(cle.call(i, j, n - 1)) and demis.get(k, -1) != demis[cle.call(i, j, n - 1)]:
					err.append("À l'étage %d, une case dépasse de la demi-case du dessous." % n)
					break
			"acces":
				if not sols.has(k) and n > 0:
					pass
				var hk := arrivee_haut(m)
				var arrivee: String = cle.call(hk.x, hk.y, n + 1)
				if hk.x < 0 or hk.y < 0 or hk.x >= w or hk.y >= d or not sols.has(arrivee):
					err.append("%s : il faut un plancher où l'on arrive, à l'étage %d." % [dm.nom, n + 1])
					break
				if m.t == "echelle" and sols.get(arrivee, "") != "trappe":
					err.append("Une échelle monte par une trappe : mets un plancher à trappe au-dessus.")
					break
				if m.t == "escalier":
					var dv0: Vector2 = DIRS[int(m.c)]
					if not sols.has(cle.call(i - int(dv0.x), j - int(dv0.y), n)):
						err.append("Un escalier doit avoir un sol devant sa première marche (côté opposé à la montée).")
						break
				if m.t == "escalier" and sols.has(cle.call(i, j, n + 1)):
					err.append("Au-dessus d'un escalier, il faut laisser le vide (pas de plancher).")
					break
			"toit":
				if not (sols.has(k) or acces.has(k) or cage.has(k)):
					err.append("Un toit (étage %d) couvre une case sans sol." % n)
					break
				var pente := pente_module(m)
				if pente < float(dm.get("pente_min", 0)) - 1.0:
					err.append("%s : la pluie passe à %d°, il faut au moins %d°." % [dm.nom, roundi(pente), int(dm.pente_min)])
					break
				if pente > float(R().pente_max_toit) + 1.5:
					err.append("Un toit ne dépasse pas %d°." % int(R().pente_max_toit))
					break
	if portes_rdc == 0:
		err.append("Il faut au moins une porte au rez-de-chaussée.")
	return err


## Le plan demande-t-il le talent Architecture ? Sans lui : un seul niveau et 6 cases au plus.
static func plan_complexe(P: Dictionary) -> bool:
	var cases := {}
	var etages := 0
	for m in P.modules:
		etages = maxi(etages, int(m.n) + 1)
		if def(m.t).get("famille", "") == "sol":
			cases["%d:%d" % [int(m.i), int(m.j)]] = true
		if m.has("q"):
			return true                # les biais demandent un architecte
	return etages > 1 or cases.size() > 6


## Bilan d'un plan : matériaux et heures de travail (avant facteur_duree).
static func bilan(P: Dictionary) -> Dictionary:
	var mats := {}
	var travail := 0.0
	for m in P.modules:
		var dm := def(m.t)
		travail += float(dm.get("travail", 0))
		for o in dm.get("materiaux", {}):
			mats[o] = int(mats.get(o, 0)) + int(dm.materiaux[o])
	return {"materiaux": mats, "travail": travail}


# ---------------------------------------------------------------- toits
## Pente d'un module de toit, en degrés (d'après ses hauteurs).
static func pente_module(m: Dictionary) -> float:
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	return rad_to_deg(atan(maxf(absf(float(h[1]) - float(h[0])), absf(float(h[2]) - float(h[1]))) / (float(R().case) * 0.5)))


## Les parties d'un bâtiment à couvrir : pour chaque étage, les cases que rien ne surmonte, découpées en rectangles
## (les plus grands d'abord ; `long` : à taille égale, on préfère les rectangles couchés le long de « x » ou de « z »).
## [{cle, n, i, j, w, d, contre (côté d'un corps plus haut, ou -1), voisin ([côté, rang] d'une partie de même hauteur contre
## laquelle elle bute, ou []), libres (côtés où rien ne touche), demis: {Vector2i: q}}]
static func parties_toit(P: Dictionary, long := "x") -> Array:
	var plein := []           # par étage : {case: coin gardé, ou -1}
	for n in ETAGES_MAX + 1:
		plein.append({})
	for m in P.modules:
		var f: String = def(m.t).get("famille", "")
		var k := Vector2i(int(m.i), int(m.j))
		if f in ["sol", "acces"]:
			plein[int(m.n)][k] = int(m.get("q", -1))
		if m.t == "escalier":
			plein[int(m.n) + 1][k] = -1         # la cage d'escalier fait partie de l'étage
		elif m.t == "tremie":
			plein[int(m.n)][k] = -1
	var res := []
	for n in ETAGES_MAX:
		var reste := {}
		for k in plein[n]:
			if not plein[n + 1].has(k):
				reste[k] = true
		while not reste.is_empty():
			var mieux := Rect2i()
			var note := -1.0
			for k in reste:
				var larg_max := TAILLE_MAX
				for b in TAILLE_MAX:
					if not reste.has(Vector2i(k.x, k.y + b)):
						break
					var l := 0
					while l < larg_max and reste.has(Vector2i(k.x + l, k.y + b)):
						l += 1
					larg_max = l
					var x: float = l * (b + 1) + (0.4 if (l >= b + 1) == (long == "x") else 0.0) - 0.001 * (k.x + k.y * 9)
					if x > note:
						note = x
						mieux = Rect2i(k, Vector2i(l, b + 1))
			var q := {"cle": "%d:%d:%d:%d:%d" % [n, mieux.position.x, mieux.position.y, mieux.size.x, mieux.size.y], "n": n, "i": mieux.position.x, "j": mieux.position.y,
				"w": mieux.size.x, "d": mieux.size.y, "contre": -1, "demis": {}}
			var haut := [0, 0, 0, 0]
			for i in range(mieux.position.x, mieux.end.x):
				for j in range(mieux.position.y, mieux.end.y):
					var k := Vector2i(i, j)
					reste.erase(k)
					if plein[n][k] >= 0:
						q.demis[k] = plein[n][k]
					for c in 4:
						if plein[n + 1].has(k + Vector2i(DIRS[c])):
							haut[c] += 1
			var c_haut := haut.find(haut.max())
			if haut[c_haut] > 0:
				q.contre = c_haut
			res.append(q)
	for a in res.size():
		var q: Dictionary = res[a]
		q.voisin = []
		q.libres = [true, true, true, true]
		var r := Rect2i(q.i, q.j, q.w, q.d)
		for c in 4:
			var bande := Rect2i(r.position + Vector2i(DIRS[c]), r.size)      # la même, décalée d'une case de ce côté
			for k in plein[q.n]:
				if bande.has_point(k) and not r.has_point(k):
					q.libres[c] = false
			for b in a:
				var v: Dictionary = res[b]
				var rv := Rect2i(v.i, v.j, v.w, v.d)
				if v.n != q.n or not q.voisin.is_empty():
					continue
				# toute la largeur doit buter contre l'autre partie
				var touche := bande.intersection(rv)
				if touche.has_area() and (touche.size.x == r.size.x if c % 2 == 0 else touche.size.y == r.size.y):
					q.voisin = [c, b]
	return res


## Réglage de départ du toit d'une partie : un pan contre un corps plus haut ; une aile de même hauteur a son faîtage
## perpendiculaire au corps principal ; sinon deux pans, faîtage dans la longueur.
static func reglage_toit(q: Dictionary, t: String) -> Dictionary:
	if int(q.contre) >= 0:
		return {"t": t, "forme": "un", "c": int(q.contre), "pente": float(def(t).get("pente", 35))}
	if not q.get("voisin", []).is_empty():
		return {"t": t, "forme": "deux", "c": 1 if int(q.voisin[0]) % 2 == 0 else 2, "pente": float(def(t).get("pente", 35))}
	return {"t": t, "forme": "deux", "c": 2 if int(q.w) >= int(q.d) else 1, "pente": float(def(t).get("pente", 35))}


## Les toits de toutes les parties, raccordés entre eux. `reglage` : Callable(partie) -> réglage ; `pignon` : Callable(partie) -> module.
static func toits(parties: Array, reglage: Callable, pignon: Callable) -> Array:
	var res := []
	for q in parties:
		var r: Dictionary = reglage.call(q)
		var raccord := {}
		if not q.voisin.is_empty() and r.forme == "deux" and int(r.c) % 2 != int(q.voisin[0]) % 2:
			var v: Dictionary = parties[q.voisin[1]]
			var rv: Dictionary = reglage.call(v)
			# le toit de l'aile se prolonge jusqu'au versant du corps principal, s'il lui fait face et monte au moins aussi haut
			if str(rv.t) != "" and rv.forme == "deux" and int(rv.c) % 2 == int(q.voisin[0]) % 2:
				var portee: int = q.w if int(r.c) % 2 == 1 else q.d
				var portee_v: int = v.w if int(rv.c) % 2 == 1 else v.d
				if portee * tan(deg_to_rad(float(r.pente))) <= portee_v * tan(deg_to_rad(float(rv.pente))) + 0.01:
					raccord = {"cote": int(q.voisin[0]), "cot": 1.0 / tan(deg_to_rad(float(rv.pente)))}
		res.append_array(toit_sur(q, r, pignon.call(q), raccord))
	return res


## Le toit d'une partie. reglage : {t (matière), forme « deux » (deux pans, le faîtage est en travers de c) ou « un »
## (un seul pan, qui monte vers c), c, pente en degrés}. Rend les pans et les pignons. Un pan de rive déborde (« b » :
## [à gauche, à droite] en mètres, vu depuis l'égout) ; « r » : [côté, cotangente] le prolonge jusqu'au versant voisin.
static func toit_sur(q: Dictionary, reglage: Dictionary, pignon: String, raccord := {}) -> Array:
	var res := []
	if str(reglage.get("t", "")) == "":
		return res
	var c := int(reglage.c)
	var en_z := c % 2 == 0                       # la pente suit z
	var portee := int(q.d) if en_z else int(q.w)
	var monte := tan(deg_to_rad(float(reglage.pente))) * float(R().case)
	var un: bool = reglage.forme == "un"
	var H := func(u: float) -> float:
		if un:
			return snappedf((u if c in [1, 2] else portee - u) * monte, 0.001)
		return snappedf(minf(u, portee - u) * monte, 0.001)
	for a in int(q.w):
		for b in int(q.d):
			var i := int(q.i) + a
			var j := int(q.j) + b
			var u := float(b if en_z else a)
			var h0: float = H.call(u)
			var h1: float = H.call(u + 0.5)
			var h2: float = H.call(u + 1.0)
			var vers_plus := h2 > h0 + 0.0001 or (absf(h2 - h0) < 0.0001 and u < portee * 0.5)
			var coin: int = q.demis.get(Vector2i(i, j), -1)
			var pan := {"t": reglage.t, "i": i, "j": j, "n": int(q.n), "c": (2 if vers_plus else 0) if en_z else (1 if vers_plus else 3), "h": [h0, h1, h2] if vers_plus else [h2, h1, h0]}
			if coin >= 0:
				pan.q = coin
			# rives : les deux bouts du faîtage
			var gauche: int = [3, 0, 1, 2][int(pan.c)]
			var bords := [0.0, 0.0]
			for k in 2:
				var cote: int = gauche if k == 0 else (gauche + 2) % 4
				if not [b == 0, a == int(q.w) - 1, b == int(q.d) - 1, a == 0][cote]:
					continue
				if raccord.get("cote", -1) == cote:
					pan.r = [-1.0 if k == 0 else 1.0, snappedf(float(raccord.cot), 0.001)]
				elif q.get("libres", [true, true, true, true])[cote] and (coin < 0 or cote in COTES_Q[coin]):
					bords[k] = 0.3
			if bords[0] + bords[1] > 0.0:
				pan.b = bords
			res.append(pan)
			for cote in 4:
				if coin >= 0 and not cote in COTES_Q[coin]:
					continue
				var dehors: bool = [b == 0, a == int(q.w) - 1, b == int(q.d) - 1, a == 0][cote]
				if not dehors or raccord.get("cote", -1) == cote:
					continue
				var h: Array
				if (cote % 2 == 0) == en_z:
					var v: float = h0 if cote in [0, 3] else h2         # côté égout ou côté haut : une hauteur
					h = [v, v, v]
				else:
					h = [h0, h1, h2]                                     # pignon : suit la pente
				if h.max() > 0.05:
					res.append({"t": pignon, "i": i, "j": j, "n": int(q.n), "c": cote, "h": h})
			if coin >= 0:
				# le biais : hauteurs à ses deux bouts (d'ouest en est) et au milieu
				var ouest := 0.0 if DIAG_Q[coin] == 4 else 1.0
				var ho: float = H.call(float(b) + ouest if en_z else float(a))
				var he: float = H.call(float(b) + 1.0 - ouest if en_z else float(a) + 1.0)
				if maxf(maxf(ho, he), h1) > 0.05:
					res.append({"t": pignon, "i": i, "j": j, "n": int(q.n), "c": DIAG_Q[coin], "q": coin, "h": [ho, h1, he]})
	return res


## Nettoie un plan venu d'un client : on ne garde que les champs connus, avec les bons types.
static func plan_propre(P: Dictionary) -> Dictionary:
	var mods := []
	for m in P.get("modules", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var c := {"t": str(m.get("t", "")), "i": int(m.get("i", -1)), "j": int(m.get("j", -1)), "n": int(m.get("n", -1))}
		if m.has("c"):
			c.c = int(m.c)
		if m.has("h") and typeof(m.h) == TYPE_ARRAY and m.h.size() == 3:
			c.h = [clampf(float(m.h[0]), 0.0, 12.0), clampf(float(m.h[1]), 0.0, 12.0), clampf(float(m.h[2]), 0.0, 12.0)]
		if m.has("q"):
			c.q = int(m.q)
		for x in [["b", 0.0, 0.6], ["r", -4.0, 4.0]]:
			if m.has(x[0]) and typeof(m[x[0]]) == TYPE_ARRAY and m[x[0]].size() == 2:
				c[x[0]] = [clampf(float(m[x[0]][0]), x[1], x[2]), clampf(float(m[x[0]][1]), x[1], x[2])]
		mods.append(c)
	var res := {"nom": str(P.get("nom", "Plan")).strip_edges().left(40), "w": int(P.get("w", 0)), "d": int(P.get("d", 0)), "modules": mods}
	# les réglages de toit choisis, pour les retrouver en agrandissant
	var toits := {}
	if typeof(P.get("toits")) == TYPE_DICTIONARY:
		for k in P.toits.keys().slice(0, 24):
			var r: Variant = P.toits[k]
			if typeof(r) == TYPE_DICTIONARY and (str(r.get("t", "")) == "" or def(str(r.t)).get("famille", "") == "toit"):
				toits[str(k).left(24)] = {"t": str(r.get("t", "")), "forme": "un" if r.get("forme") == "un" else "deux", "c": posmod(int(r.get("c", 0)), 4),
					"pente": clampf(float(r.get("pente", 35)), 5.0, float(R().pente_max_toit))}
	if not toits.is_empty():
		res.toits = toits
	return res


# ================================================================ index : murs bâtis, planchers bâtis
# Grille d'accélération (cases de 8 m) : bâtiments, rampes et surfaces proches de chaque case. Refaite à la demande
# quand quelque chose a changé (invalider()). Sans elle, chaque pas de chaque PNJ parcourrait tous les bâtiments.
const CASE_GRILLE := 8.0
var _grille := {}
var _sale := true
const _VIDE := {"b": [], "r": [], "s": [], "j": []}


func invalider() -> void:
	_sale = true


func _case_g(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CASE_GRILLE), floori(p.y / CASE_GRILLE))


func _inscrire(cle: String, e: Variant, lo: Vector2, hi: Vector2) -> void:
	var a := _case_g(lo)
	var b := _case_g(hi)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var k := Vector2i(i, j)
			if not _grille.has(k):
				_grille[k] = {"b": [], "r": [], "s": [], "j": []}
			_grille[k][cle].append(e)


func _refaire_grille() -> void:
	_grille.clear()
	_sale = false
	for b in _liste.values():
		var c := Vector2(float(b.s.x), float(b.s.z))
		var m := float(b.rayon) + 2.5
		_inscrire("b", b, c - Vector2(m, m), c + Vector2(m, m))
	for r in rampes:
		var m2 := float(r.long) * 0.5 + 2.5
		_inscrire("r", r, Vector2(r.centre) - Vector2(m2, m2), Vector2(r.centre) + Vector2(m2, m2))
	for jt in joints:
		_inscrire("j", jt, Vector2(jt.p) - Vector2.ONE * (float(jt.demi) + 2.0), Vector2(jt.p) + Vector2.ONE * (float(jt.demi) + 2.0))
	for sf in surfaces:
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in sf.poly:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		_inscrire("s", sf, lo - Vector2(2, 2), hi + Vector2(2, 2))
	_fixes.clear()
	for n in murs_fixes:
		_fixes[n] = {}
		for seg in murs_fixes[n]:
			var a := Vector2(seg[0])
			var b := Vector2(seg[1])
			var c0 := _case_g(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE)
			var c1 := _case_g(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE)
			for i in range(c0.x, c1.x + 1):
				for j in range(c0.y, c1.y + 1):
					var k := Vector2i(i, j)
					if not _fixes[n].has(k):
						_fixes[n][k] = []
					_fixes[n][k].append(seg)


func _proche(p: Vector2) -> Dictionary:
	if _sale:
		_refaire_grille()
	return _grille.get(_case_g(p), _VIDE)


func reconstruire(structures: Dictionary) -> void:
	_sale = true
	_liste.clear()
	for s in structures.values():
		maj(s)


func maj(s: Dictionary) -> void:
	_sale = true
	var id := int(s.id)
	if not est_batiment(s):
		_liste.erase(id)
		return
	var segs := {}
	var sols := {}
	var portes_b := {}
	rampes = rampes.filter(func(r): return r.id != id)
	for m in s.modules:
		if not bati(m):
			continue
		var dm := def(m.t)
		var n := int(m.n)
		if m.t == "escalier":
			var cc := centre_case(s, int(m.i), int(m.j))
			var dv: Vector2 = DIRS[int(m.get("c", 0))]
			var ax3 := Basis(Vector3.UP, theta(s)) * Vector3(dv.x, 0, dv.y)
			var et: float = float(R().etage)
			var axe := Vector2(ax3.x, ax3.z).normalized()
			rampes.append({"centre": cc - axe * (LONG_ESCALIER - float(R().case)) * 0.5, "axe": axe, "long": LONG_ESCALIER, "larg": 1.5,
				"y0": float(s.base_y) + n * et, "y1": float(s.base_y) + (n + 1) * et, "e0": n, "e1": n + 1, "id": id})
		if dm.get("place", "") == "bord" and dm.get("bloque", false):
			var b := bord_plan(int(m.i), int(m.j), int(m.c))
			var a := vers_monde(s, b[0].x, b[0].y)
			var z := vers_monde(s, b[1].x, b[1].y)
			if not segs.has(n):
				segs[n] = []
			var demi := passage(m.t)
			if demi > 0.0:
				# la porte laisse un passage de 1 m au milieu du mur (la grande ouverture : 1,5 m, sans battant)
				var f := demi / a.distance_to(z)
				segs[n].append([a, a.lerp(z, 0.5 - f)])
				segs[n].append([a.lerp(z, 0.5 + f), z])
				if dm.ouverture == "porte":
					if not portes_b.has(n):
						portes_b[n] = []
					portes_b[n].append([a.lerp(z, 0.5 - f), a.lerp(z, 0.5 + f), Portes.nom_porte(m)])
			else:
				segs[n].append([a, z])
		elif dm.get("famille", "") in ["sol", "acces"]:
			if not sols.has(n):
				sols[n] = {}
			sols[n][Vector2i(int(m.i), int(m.j))] = int(m.get("q", -1))
	var atre := Atres.murs(s)                     # la cheminée de la maison : on ne passe pas à travers
	for n in atre:
		if not segs.has(n):
			segs[n] = []
		segs[n].append_array(atre[n])
	_liste[id] = {"s": s, "segments": segs, "sols": sols, "portes": portes_b, "rayon": rayon(s)}


func retirer(id: int) -> void:
	_sale = true
	_liste.erase(id)
	rampes = rampes.filter(func(r): return r.id != id)


func tous() -> Array:
	return _liste.values()


## Dans le volume d'un bâtiment ou d'un rempart (caméra) ? `sauf` : le bâtiment où l'on se trouve (son toit est caché).
func plein(p: Vector3, sauf := -1) -> bool:
	var q := Vector2(p.x, p.z)
	var pres := _proche(q)
	for b in pres.b:
		if int(b.s.id) == sauf:
			continue
		if not b.has("hauts"):
			b.hauts = _hauts(b.s)
		if p.y < float(b.hauts.get(case_de(b.s, p.x, p.z), -INF)):
			return true
	for sf in pres.s:
		if int(sf.etage) >= 1 and p.y < float(sf.hauteur.call(p.x, p.z)) + 1.3 and Geometry2D.is_point_in_polygon(q, sf.poly):
			return true
	return false


## Case -> hauteur du haut (murs, planchers, toit au milieu de la case).
static func _hauts(s: Dictionary) -> Dictionary:
	var res := {}
	var et := float(R().etage)
	for m in s.modules:
		if not bati(m):
			continue
		var h := float(s.base_y) + int(m.n) * et
		if def(m.t).get("famille", "") == "toit":
			var hs: Array = m.get("h", [0.0, 0.0, 0.0])
			h += maxf(float(hs[0]), maxf(float(hs[1]), float(hs[2]))) + 0.2
		elif def(m.t).get("place", "") == "bord":
			h += et
		var k := Vector2i(int(m.i), int(m.j))
		res[k] = maxf(h, float(res.get(k, -INF)))
	return res


# ================================================================ rampes et surfaces
## Position sur une rampe : [u, v] (u le long de l'axe, de -long/2 en bas à +long/2 en haut ; v en travers).
static func sur_rampe(r: Dictionary, p: Vector2) -> Vector2:
	var d: Vector2 = p - r.centre
	return Vector2(d.dot(r.axe), d.dot(Vector2(-r.axe.y, r.axe.x)))


static func dans_rampe(r: Dictionary, p: Vector2) -> bool:
	var uv := sur_rampe(r, p)
	return absf(uv.x) <= float(r.long) * 0.5 and absf(uv.y) <= float(r.larg) * 0.5


## L'étage après un pas de `depuis` à `vers` (rampes : on monte ou on descend en marchant), ou INTERDIT si le pas est
## interdit (entrer ou sortir d'une rampe par le côté, ou par le haut quand on est en bas).
func etage_pour(depuis: Vector2, vers: Vector2, etage: int) -> int:
	if etage < 0:
		for jt in _proche(depuis).j:
			if etage != int(jt.ea) and etage != int(jt.eb):
				continue
			var v: Vector2 = vers - jt.p
			if absf(v.dot(Vector2(-jt.t.y, jt.t.x))) > float(jt.demi) + 0.8:
				continue
			var s0: float = (depuis - jt.p).dot(jt.t)
			var s1: float = v.dot(jt.t)
			if etage == int(jt.ea) and s0 < 0.0 and s1 >= 0.0:
				return int(jt.eb)
			if etage == int(jt.eb) and s0 >= 0.0 and s1 < 0.0:
				return int(jt.ea)
	for r in _proche(depuis).r:
		var e0 := int(r.e0)
		var e1 := int(r.e1)
		if etage != e0 and etage != e1:
			continue
		var in_d := dans_rampe(r, depuis)
		var in_v := dans_rampe(r, vers)
		if in_d == in_v:
			continue
		var demi := float(r.long) * 0.5
		if r.get("mine", false) and etage == e1 and sur_rampe(r, depuis).x <= demi:
			continue                   # on marche sur la colline, au-dessus de la descente
		if etage == e0 and in_d:
			var u := sur_rampe(r, vers).x
			if u > demi:
				return e1          # on sort en haut
			if u < -demi:
				return e0          # on sort en bas
			return INTERDIT        # pas par le côté
		if etage == e0 and in_v:
			return e0 if sur_rampe(r, depuis).x < -demi else INTERDIT     # on entre par le bas
		if etage == e1 and in_v:
			return e0 if sur_rampe(r, depuis).x > demi else INTERDIT      # on descend par le haut
	return etage


func etage_apres(depuis: Vector2, vers: Vector2, etage: int) -> int:
	var e := etage_pour(depuis, vers, etage)
	return etage if e == INTERDIT else e


## Hauteur où l'on marche en (x, z) à l'étage donné, ou NAN s'il n'y a pas de plancher bâti là.
func hauteur(x: float, z: float, etage: int) -> float:
	var p := Vector2(x, z)
	var pr := _proche(p)
	for r in pr.r:
		if int(r.e0) == etage and dans_rampe(r, p):
			return lerpf(float(r.y0), float(r.y1), clampf(sur_rampe(r, p).x / float(r.long) + 0.5, 0.0, 1.0))
	for sf in pr.s:
		if int(sf.etage) == etage and Geometry2D.is_point_in_polygon(p, sf.poly):
			var hs := float(sf.hauteur.call(x, z))
			if not is_nan(hs):                     # une mine ne porte que dans ses galeries
				return hs
	for b in pr.b:
		var s: Dictionary = b.s
		if absf(x - float(s.x)) > b.rayon or absf(z - float(s.z)) > b.rayon:
			continue
		var k := case_de(s, x, z)
		if k.x >= 0 and b.sols.get(etage, {}).has(k):
			var coin: int = b.sols[etage][k]
			if coin >= 0:
				var pl := vers_plan(s, x, z) / float(R().case)
				if not dans_demi(coin, pl.x - k.x, pl.y - k.y):
					continue
			return float(s.base_y) + float(etage) * float(R().etage)
	return NAN


## Un pas de `depuis` à `vers` est-il arrêté par un mur bâti (ou, à l'étage, par le vide) ?
func bloque(depuis: Vector3, vers: Vector2, etage: int) -> bool:
	var p := Vector2(depuis.x, depuis.z)
	var rj: float = float(R().rayon_joueur)
	var e2 := etage_pour(p, vers, etage)
	if e2 == INTERDIT:
		return true
	if e2 == etage:
		for seg in _fixes_pres(p, etage):
			if Geometry2D.segment_intersects_segment(p, vers, seg[0], seg[1]) != null:
				return true
			var dvf := vers.distance_to(Geometry2D.get_closest_point_to_segment(vers, seg[0], seg[1]))
			if dvf < rj and dvf < p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])):
				return true
	if e2 != etage:
		# on change d'étage par une rampe : le haut (ou le bas) est un sol ; un étage fermé à clé reste fermé
		if e2 > etage:
			var chez := dedans(vers.x, vers.y)
			if not chez.is_empty() and not Cadastre.peut_entrer(chez, e2, passant):
				return true
		return etage < 0 and e2 < 0 and is_nan(hauteur(vers.x, vers.y, e2))
	for b in _proche(p).b:
		var s: Dictionary = b.s
		if p.distance_to(Vector2(float(s.x), float(s.z))) > b.rayon + 2.0:
			continue
		for seg in b.segments.get(etage, []):
			if Geometry2D.segment_intersects_segment(p, vers, seg[0], seg[1]) != null:
				return true
			var dv := vers.distance_to(Geometry2D.get_closest_point_to_segment(vers, seg[0], seg[1]))
			if dv < rj and dv < p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])):
				return true
		if passant != "*":
			# une porte fermée arrête tout le monde, dedans comme dehors ; les gens du pays (« * ») l'ouvrent en passant
			for pt in b.portes.get(etage, []):
				if not s.get("portes", {}).get(pt[2], {}).get("o", false) and (Geometry2D.segment_intersects_segment(p, vers, pt[0], pt[1]) != null \
						or (vers.distance_to(Geometry2D.get_closest_point_to_segment(vers, pt[0], pt[1])) < rj * 0.8 and vers.distance_to(Geometry2D.get_closest_point_to_segment(vers, pt[0], pt[1])) < p.distance_to(Geometry2D.get_closest_point_to_segment(p, pt[0], pt[1])))):
					return true
	if etage != 0 and is_nan(hauteur(vers.x, vers.y, etage)):
		return true            # à l'étage ou sous terre, on ne marche que sur les planchers (rampes et chemins de ronde compris)
	return false


## Un mur (ou une fenêtre) de cet étage entre ces deux points ?
func mur_entre(a: Vector2, b: Vector2, etage: int) -> bool:
	for bat in _proche(a).b:
		for seg in bat.segments.get(etage, []):
			if Geometry2D.segment_intersects_segment(a, b, seg[0], seg[1]) != null:
				return true
	return false


# ================================================================ chemins (villageois : contourner les murs)
## La ligne droite de a à b passe-t-elle à l'écart de tous les murs bâtis (avec la largeur d'un personnage) ?
func segment_libre(a: Vector2, b: Vector2, etage := 0) -> bool:
	var rj: float = float(R().rayon_joueur) + 0.05
	var mil := (a + b) * 0.5
	var demi := a.distance_to(b) * 0.5
	if not enceinte.is_empty() and etage == 0 and Geometry2D.is_point_in_polygon(a, enceinte) != Geometry2D.is_point_in_polygon(b, enceinte):
		# l'enceinte sépare a et b : libre seulement par la porte (a et b de part et d'autre, dans l'axe)
		var libre_porte := false
		for pt in portes:
			if a.distance_to(pt[0]) + b.distance_to(pt[1]) < 3.0 or a.distance_to(pt[1]) + b.distance_to(pt[0]) < 3.0:
				libre_porte = true
		if not libre_porte:
			return false
	for seg in _fixes_entre(a, b, etage):
		var pf := Geometry2D.get_closest_points_between_segments(a, b, seg[0], seg[1])
		if pf[0].distance_to(pf[1]) < rj:
			return false
	for bat in _liste.values():
		var s: Dictionary = bat.s
		if mil.distance_to(Vector2(float(s.x), float(s.z))) > demi + bat.rayon + 1.0:
			continue
		for seg in bat.segments.get(etage, []):
			var pts := Geometry2D.get_closest_points_between_segments(a, b, seg[0], seg[1])
			if pts[0].distance_to(pts[1]) < rj:
				return false
	return true


## Chemin de a à b qui contourne les murs (et passe par les portes) : points de passage, b compris.
## [b] si la ligne droite est libre ; [] si aucun chemin n'est trouvé dans la zone.
func chemin(a: Vector2, b: Vector2, etage := 0) -> Array:
	if segment_libre(a, b, etage):
		return [b]
	if not enceinte.is_empty() and etage == 0 and Geometry2D.is_point_in_polygon(a, enceinte) != Geometry2D.is_point_in_polygon(b, enceinte):
		# de part et d'autre de l'enceinte : jusqu'à la porte la plus courte, on la franchit, puis la suite
		var meilleure: Array = []
		var cout := INF
		for pt in portes:
			var ad: Vector2 = pt[0] if Geometry2D.is_point_in_polygon(a, enceinte) else pt[1]
			var bd: Vector2 = pt[1] if Geometry2D.is_point_in_polygon(a, enceinte) else pt[0]
			var cc := a.distance_to(ad) + b.distance_to(bd)
			if cc < cout:
				cout = cc
				meilleure = [ad, bd]
		if meilleure.is_empty():
			return []
		var avant := chemin(a, meilleure[0], etage) if a.distance_to(meilleure[0]) > 0.5 else []
		if avant.is_empty() and a.distance_to(meilleure[0]) > 0.5:
			return []
		return avant + [meilleure[1]] + (chemin(meilleure[1], b, etage) if b.distance_to(meilleure[1]) > 0.5 else [b])
	var c := 0.25          # cases de 25 cm : une porte de 1 m laisse passer au moins une rangée de cases libres
	var but := b
	if a.distance_to(b) > 60.0:
		but = a + (b - a).normalized() * 60.0        # on contourne ce qui est proche, la suite viendra
	var mini := Vector2(minf(a.x, but.x), minf(a.y, but.y)) - Vector2(8, 8)
	var maxi := Vector2(maxf(a.x, but.x), maxf(a.y, but.y)) + Vector2(8, 8)
	var taille := Vector2i(ceili((maxi.x - mini.x) / c), ceili((maxi.y - mini.y) / c))
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, taille)
	g.cell_size = Vector2(c, c)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var marge: float = float(R().rayon_joueur)
	var a_bloquer: Array = []
	for seg in murs_fixes.get(etage, []):
		a_bloquer.append(seg)
	for bat in _liste.values():
		var s: Dictionary = bat.s
		var centre := Vector2(float(s.x), float(s.z))
		if centre.x + bat.rayon < mini.x or centre.x - bat.rayon > maxi.x or centre.y + bat.rayon < mini.y or centre.y - bat.rayon > maxi.y:
			continue
		a_bloquer.append_array(bat.segments.get(etage, []))
	if true:
		for seg in a_bloquer:
			var lo := Vector2(minf(seg[0].x, seg[1].x), minf(seg[0].y, seg[1].y)) - Vector2(marge, marge)
			var hi := Vector2(maxf(seg[0].x, seg[1].x), maxf(seg[0].y, seg[1].y)) + Vector2(marge, marge)
			for ix in range(maxi(0, floori((lo.x - mini.x) / c)), mini(taille.x, ceili((hi.x - mini.x) / c) + 1)):
				for iy in range(maxi(0, floori((lo.y - mini.y) / c)), mini(taille.y, ceili((hi.y - mini.y) / c) + 1)):
					var p := mini + Vector2(ix + 0.5, iy + 0.5) * c
					if p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])) < marge:
						g.set_point_solid(Vector2i(ix, iy))
	var ca := Vector2i(clampi(floori((a.x - mini.x) / c), 0, taille.x - 1), clampi(floori((a.y - mini.y) / c), 0, taille.y - 1))
	var cb := Vector2i(clampi(floori((but.x - mini.x) / c), 0, taille.x - 1), clampi(floori((but.y - mini.y) / c), 0, taille.y - 1))
	g.set_point_solid(ca, false)          # collé à un mur : on peut toujours s'en écarter
	if g.is_point_solid(cb):
		g.set_point_solid(cb, false)
	var ids := g.get_id_path(ca, cb)
	if ids.is_empty():
		return []
	var pts := []
	for id in ids:
		pts.append(mini + (Vector2(id) + Vector2(0.5, 0.5)) * c)
	pts[-1] = but
	if pts.size() > 1:
		pts.pop_front()          # la case où l'on est déjà : collé à un mur, elle ramènerait contre lui
	# on tend la ficelle : on saute les points qu'une ligne droite libre permet d'éviter
	var res := []
	var depuis := a
	var k := 0
	while k < pts.size():
		var loin := k
		for q in range(pts.size() - 1, k, -1):
			if segment_libre(depuis, pts[q], etage):
				loin = q
				break
		res.append(pts[loin])
		depuis = pts[loin]
		k = loin + 1
	if but != b:
		res.append(b)
	return res


## Bâtiment (structure) qui contient ce point, ou {}.
func dedans(x: float, z: float) -> Dictionary:
	for b in _proche(Vector2(x, z)).b:
		if case_de(b.s, x, z).x >= 0:
			return b.s
	return {}
