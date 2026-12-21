class_name Batiments
extends RefCounted
## Construction (phase A) — géométrie commune au serveur (qui fait foi) et au client (prédiction des déplacements) :
## où tombe chaque module d'un plan posé, quels murs bâtis arrêtent un personnage, à quelle hauteur on marche sur un
## plancher, et à quel étage. Données : donnees/construction.json (outils/generer_plans.py). Doc : docs/construction.md
##
## Un bâtiment (structure « chantier » ou « batiment ») : {x, z (centre), r (0-3 quarts de tour), w, d (cases),
## base_y (hauteur du sol fini), modules: [{t, i, j, n, c?, h?, f (heures faites), m (matériaux pris)}]}.
## Un module est BÂTI quand f >= son travail requis ; seuls les modules bâtis arrêtent et portent.

const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const ANGLE_C := [0.0, -PI / 2.0, PI, PI / 2.0]      # rotation d'un module « case » orienté vers c (repère du plan)

var _liste := {}          # id -> {s, theta, segments: {n: [[a, b]]}, sols: {n: {Vector2i: true}}, rayon}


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
	return e if int(s.r) % 2 == 0 else Vector2(e.y, e.x)


## Rayon du cercle qui contient le bâtiment (chevauchements, interactions).
static func rayon(s: Dictionary) -> float:
	return emprise(s).length() * 0.5


static func theta(s: Dictionary) -> float:
	return float(int(s.r)) * PI * 0.5


## Repère du plan (mètres, origine au coin nord-ouest) -> monde (x, z).
static func vers_monde(s: Dictionary, lx: float, lz: float) -> Vector2:
	var c: float = float(R().case)
	var v := Basis(Vector3.UP, theta(s)) * Vector3(lx - float(s.w) * c * 0.5, 0, lz - float(s.d) * c * 0.5)
	return Vector2(float(s.x) + v.x, float(s.z) + v.z)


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
		_: return [Vector2(i * k, j * k), Vector2(i * k, (j + 1) * k)]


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
static func refus_plan(monde: Monde, structures: Array, ressource_presente: Callable, pos_joueur: Vector3,
		plan: String, x: float, z: float, r: int) -> String:
	var P: Dictionary = Donnees.construction.plans.get(plan, {})
	if P.is_empty():
		return "Plan inconnu."
	var s := {"x": x, "z": z, "r": r, "w": P.w, "d": P.d}
	var V: Dictionary = Donnees.regles.village
	var ray := rayon(s)
	if distance(s, pos_joueur.x, pos_joueur.z) > float(V.distance_pose_max):
		return "Trop loin de toi."
	if Vector2(x, z).distance_to(monde.point("village")) < float(V.rayon_construction_interdite) + ray:
		return "Le village appartient à tous : construis en dehors."
	var t := releve_terrain(monde, s)
	if not t[2]:
		return "Le sol est trop humide ici."
	if float(t[1]) - float(t[0]) > float(R().pente_max):
		return "Le terrain est trop en pente (%.1f m de dénivelé, %.1f au plus)." % [float(t[1]) - float(t[0]), float(R().pente_max)]
	for o in structures:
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


## Hauteur du sol fini d'un plan posé ici : le point le plus haut du terrain, un peu rehaussé.
static func base_y(monde: Monde, s: Dictionary) -> float:
	return float(releve_terrain(monde, s)[1]) + float(R().rehausse)


# ================================================================ index : murs bâtis, planchers bâtis
func reconstruire(structures: Dictionary) -> void:
	_liste.clear()
	for s in structures.values():
		maj(s)


func maj(s: Dictionary) -> void:
	var id := int(s.id)
	if not est_batiment(s):
		_liste.erase(id)
		return
	var segs := {}
	var sols := {}
	for m in s.modules:
		if not bati(m):
			continue
		var dm := def(m.t)
		var n := int(m.n)
		if dm.get("place", "") == "bord" and dm.get("bloque", false):
			var b := bord_plan(int(m.i), int(m.j), int(m.c))
			var a := vers_monde(s, b[0].x, b[0].y)
			var z := vers_monde(s, b[1].x, b[1].y)
			if not segs.has(n):
				segs[n] = []
			if dm.get("ouverture", "") == "porte":
				# la porte laisse un passage de 1 m au milieu du mur
				segs[n].append([a, a.lerp(z, 0.25)])
				segs[n].append([a.lerp(z, 0.75), z])
			else:
				segs[n].append([a, z])
		elif dm.get("famille", "") in ["sol", "acces"]:
			if not sols.has(n):
				sols[n] = {}
			sols[n][Vector2i(int(m.i), int(m.j))] = true
	_liste[id] = {"s": s, "segments": segs, "sols": sols, "rayon": rayon(s)}


func retirer(id: int) -> void:
	_liste.erase(id)


func tous() -> Array:
	return _liste.values()


## Hauteur où l'on marche en (x, z) à l'étage donné, ou NAN s'il n'y a pas de plancher bâti là.
func hauteur(x: float, z: float, etage: int) -> float:
	for b in _liste.values():
		var s: Dictionary = b.s
		if absf(x - float(s.x)) > b.rayon or absf(z - float(s.z)) > b.rayon:
			continue
		var k := case_de(s, x, z)
		if k.x >= 0 and b.sols.get(etage, {}).has(k):
			return float(s.base_y) + float(etage) * float(R().etage)
	return NAN


## Un pas de `depuis` à `vers` est-il arrêté par un mur bâti (ou, à l'étage, par le vide) ?
func bloque(depuis: Vector3, vers: Vector2, etage: int) -> bool:
	var p := Vector2(depuis.x, depuis.z)
	var rj: float = float(R().rayon_joueur)
	for b in _liste.values():
		var s: Dictionary = b.s
		if p.distance_to(Vector2(float(s.x), float(s.z))) > b.rayon + 2.0:
			continue
		for seg in b.segments.get(etage, []):
			if Geometry2D.segment_intersects_segment(p, vers, seg[0], seg[1]) != null:
				return true
			var dv := vers.distance_to(Geometry2D.get_closest_point_to_segment(vers, seg[0], seg[1]))
			if dv < rj and dv < p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])):
				return true
	if etage > 0 and is_nan(hauteur(vers.x, vers.y, etage)):
		return true            # à l'étage, on ne marche que sur les planchers
	return false


## Bâtiment (structure) qui contient ce point, ou {}.
func dedans(x: float, z: float) -> Dictionary:
	for b in _liste.values():
		if case_de(b.s, x, z).x >= 0:
			return b.s
	return {}
