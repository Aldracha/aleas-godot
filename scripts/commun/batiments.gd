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

var passant := "*"            # clé de celui qui se déplace ; « * » : ouvre toutes les portes (PNJ) ; « ! » : aucune (bêtes, brigands)
var _liste := {}          # id -> {s, theta, segments: {n: [[a, b]]}, sols: {n: {Vector2i: true}}, rayon}
## Rampes : escaliers qu'on monte en marchant (escaliers des bâtiments, des tours, des remparts). Un rectangle
## {centre, axe (vers le haut), long, larg, y0, y1, e0 (étage du bas), e1 (étage du haut), id}. Sur la rampe on est
## à l'étage du bas ; on en sort par le haut à l'étage du haut, par le bas à l'étage du bas ; pas par les côtés.
var rampes: Array = []
## Surfaces : sols qui ne sont pas des cases de bâtiment (chemin de ronde des remparts) :
## {poly: PackedVector2Array, etage, hauteur: Callable(x, z) -> float, id}.
var surfaces: Array = []
## Murs fixes du monde (remparts, tours) : {n: [[a, b]]}, comme ceux des bâtiments.
var murs_fixes := {}
## Enceinte de la capitale (polygone) et ses portes [[intérieur, extérieur]] : les chemins des PNJ passent par une porte.
var enceinte := PackedVector2Array()
var portes: Array = []
## Couronne où sont les murs fixes (centre x, z et rayon max ; rayon min à part) : on ne les teste que là.
var anneau := Vector3.ZERO
var anneau_min := 0.0


func _pres_des_fixes(p: Vector2) -> bool:
	if anneau.z <= 0.0:
		return not murs_fixes.is_empty()
	var d := p.distance_to(Vector2(anneau.x, anneau.y))
	return d < anneau.z and d > anneau_min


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
## `plan` : l'identifiant d'un plan tout fait, ou le plan lui-même (Dictionary : w, d, modules), ou {} si inconnu.
static func refus_plan(monde: Monde, structures: Array, ressource_presente: Callable, pos_joueur: Vector3,
		plan: Variant, x: float, z: float, r: int, ignorer := -1, cad: Cadastre = null, cle := "") -> String:
	var P: Dictionary = plan if typeof(plan) == TYPE_DICTIONARY else Donnees.construction.plans.get(str(plan), {})
	if P.is_empty():
		return "Plan inconnu."
	var s := {"x": x, "z": z, "r": r, "w": P.w, "d": P.d}
	var V: Dictionary = Donnees.regles.village
	var ray := rayon(s)
	if distance(s, pos_joueur.x, pos_joueur.z) > float(V.distance_pose_max):
		return "Trop loin de toi."
	if Vector2(x, z).distance_to(monde.point("village")) < float(V.rayon_construction_interdite) + ray:
		return "Le village appartient à tous : construis en dehors."
	if not Donnees.capitale.is_empty() and Vector2(x, z).distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 10.0 + ray:
		return "Trop près des remparts de la capitale : laisse un fossé libre (10 m)."
	if cad:
		var refus_p := cad.refus_batir(cle, Cadastre.emprise(s), true)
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
	for m in s.get("modules", []):
		if int(m.n) == n and def(m.t).get("famille", "") == "acces" and bati(m) and centre_case(s, int(m.i), int(m.j)).distance_to(Vector2(x, z)) < 1.3:
			return true
	return false


## Hauteur du sol fini d'un plan posé ici : le point le plus haut du terrain, un peu rehaussé.
static func base_y(monde: Monde, s: Dictionary) -> float:
	return float(releve_terrain(monde, s)[1]) + float(R().rehausse)


# ================================================================ plans dessinés (atelier d'architecte, agrandissements)
const TAILLE_MAX := 6         # cases de côté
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
		if c == 1:
			i += 1
			c = 3
		elif c == 2:
			j += 1
			c = 0
		return "%s:%d:%d:%d:%d" % ["pignon" if f == "pignon" else "bord", i, j, int(m.n), c]
	var couche := "sol" if f == "sol" else ("acces" if f == "acces" else "toit")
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
	if mods.size() > 300:
		return ["Trop de modules."]
	var vus := {}
	var sols := {}        # "i:j:n" -> type du sol (sol_terre, plancher, trappe) ou de l'accès
	var acces := {}
	var portes_rdc := 0
	for m in mods:
		if typeof(m) != TYPE_DICTIONARY or not Donnees.construction.modules.has(str(m.get("t", ""))):
			return ["Module inconnu."]
		var n := int(m.get("n", -1))
		if int(m.get("i", -1)) < 0 or int(m.get("i", 0)) >= w or int(m.get("j", -1)) < 0 or int(m.get("j", 0)) >= d or n < 0 or n >= ETAGES_MAX:
			return ["Un module sort du plan."]
		var dm := def(m.t)
		if (dm.get("place", "") == "bord" or dm.get("famille", "") in ["acces", "toit"]) and not int(m.get("c", -1)) in [0, 1, 2, 3]:
			return ["Un module n'a pas d'orientation."]
		var e := emplacement(m)
		if vus.has(e):
			err.append("Deux modules au même endroit (%s)." % str(dm.nom).to_lower())
		vus[e] = true
		var k := "%d:%d:%d" % [int(m.i), int(m.j), n]
		if dm.famille == "sol":
			sols[k] = m.t
		elif dm.famille == "acces":
			acces[k] = m
		if dm.get("ouverture", "") == "porte" and n == 0:
			portes_rdc += 1
	# cage d'escalier : la case au-dessus d'un escalier est vide, mais elle fait partie de l'étage (murs, toit)
	var cage := {}
	for m in mods:
		if m.t == "escalier":
			cage["%d:%d:%d" % [int(m.i), int(m.j), int(m.n) + 1]] = true
	var cle := func(i: int, j: int, n: int) -> String: return "%d:%d:%d" % [i, j, n]
	for m in mods:
		var dm := def(m.t)
		var i := int(m.i)
		var j := int(m.j)
		var n := int(m.n)
		var k: String = cle.call(i, j, n)
		match dm.famille:
			"mur", "pignon":
				var dv: Vector2 = DIRS[int(m.c)]
				var voisin: String = cle.call(i + int(dv.x), j + int(dv.y), n)
				var porte := sols.has(k) or acces.has(k) or cage.has(k) or sols.has(voisin) or acces.has(voisin) or cage.has(voisin)
				if dm.famille == "mur" and not porte:
					err.append("Un mur (étage %d) ne borde aucun sol." % n)
					break
			"sol":
				if n > 0 and not (sols.has(cle.call(i, j, n - 1)) or acces.has(cle.call(i, j, n - 1))):
					err.append("Un plancher de l'étage %d n'a rien en dessous." % n)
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


## Toit automatique à deux pans sur un rectangle de cases (i0, j0, larg x prof) à l'étage n.
## sens "x" : faîtage le long de x (pans vers le nord et le sud, pignons à l'ouest et à l'est) ; "z" : l'inverse.
static func toit_deux_pans(i0: int, j0: int, larg: int, prof: int, n: int, toit: String, pignon: String, sens := "x", pente := -1.0) -> Array:
	if pente < 0.0:
		pente = 1.3 if toit == "toit_chaume" else 1.0
	var res := []
	var portee := prof if sens == "x" else larg      # nombre de cases dans le sens de la pente
	var long := larg if sens == "x" else prof
	var hauteurs := []
	for k in portee + 1:
		hauteurs.append(mini(k, portee - k) * pente)
	for a in portee:
		var h0: float = hauteurs[a]
		var h1: float = hauteurs[a + 1]
		var faite := absf(a + 0.5 - portee / 2.0) < 0.01
		var mil: float = (h0 + h1) / 2.0 if not faite else maxf(h0, h1) + pente / 2.0
		var monte := h1 > h0 or (h1 == h0 and a < portee / 2.0)
		for b in long:
			var i := i0 + (b if sens == "x" else a)
			var j := j0 + (a if sens == "x" else b)
			if sens == "x":
				res.append({"t": toit, "i": i, "j": j, "n": n, "c": 2 if monte else 0, "h": [h0, mil, h1] if monte else [h1, mil, h0]})
			else:
				res.append({"t": toit, "i": i, "j": j, "n": n, "c": 1 if monte else 3, "h": [h0, mil, h1] if monte else [h1, mil, h0]})
		# pignons aux deux bouts : hauteurs dans le sens croissant du côté
		if sens == "x":
			res.append({"t": pignon, "i": i0, "j": j0 + a, "n": n, "c": 3, "h": [h0, mil, h1]})
			res.append({"t": pignon, "i": i0 + larg - 1, "j": j0 + a, "n": n, "c": 1, "h": [h0, mil, h1]})
		else:
			res.append({"t": pignon, "i": i0 + a, "j": j0, "n": n, "c": 0, "h": [h0, mil, h1]})
			res.append({"t": pignon, "i": i0 + a, "j": j0 + prof - 1, "n": n, "c": 2, "h": [h0, mil, h1]})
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
			c.h = [clampf(float(m.h[0]), 0.0, 6.0), clampf(float(m.h[1]), 0.0, 6.0), clampf(float(m.h[2]), 0.0, 6.0)]
		mods.append(c)
	return {"nom": str(P.get("nom", "Plan")).strip_edges().left(40), "w": int(P.get("w", 0)), "d": int(P.get("d", 0)), "modules": mods}


# ================================================================ index : murs bâtis, planchers bâtis
# Grille d'accélération (cases de 8 m) : bâtiments, rampes et surfaces proches de chaque case. Refaite à la demande
# quand quelque chose a changé (invalider()). Sans elle, chaque pas de chaque PNJ parcourrait tous les bâtiments.
const CASE_GRILLE := 8.0
var _grille := {}
var _sale := true
const _VIDE := {"b": [], "r": [], "s": []}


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
				_grille[k] = {"b": [], "r": [], "s": []}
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
	for sf in surfaces:
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in sf.poly:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		_inscrire("s", sf, lo - Vector2(2, 2), hi + Vector2(2, 2))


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
			rampes.append({"centre": cc, "axe": Vector2(ax3.x, ax3.z).normalized(), "long": float(R().case), "larg": 1.5,
				"y0": float(s.base_y) + n * et, "y1": float(s.base_y) + (n + 1) * et, "e0": n, "e1": n + 1, "id": id})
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
				if not portes_b.has(n):
					portes_b[n] = []
				portes_b[n].append([a.lerp(z, 0.25), a.lerp(z, 0.75), Portes.nom_porte(m)])
			else:
				segs[n].append([a, z])
		elif dm.get("famille", "") in ["sol", "acces"]:
			if not sols.has(n):
				sols[n] = {}
			sols[n][Vector2i(int(m.i), int(m.j))] = true
	_liste[id] = {"s": s, "segments": segs, "sols": sols, "portes": portes_b, "rayon": rayon(s)}


func retirer(id: int) -> void:
	_sale = true
	_liste.erase(id)
	rampes = rampes.filter(func(r): return r.id != id)


func tous() -> Array:
	return _liste.values()


# ================================================================ rampes et surfaces
## Position sur une rampe : [u, v] (u le long de l'axe, de -long/2 en bas à +long/2 en haut ; v en travers).
static func sur_rampe(r: Dictionary, p: Vector2) -> Vector2:
	var d: Vector2 = p - r.centre
	return Vector2(d.dot(r.axe), d.dot(Vector2(-r.axe.y, r.axe.x)))


static func dans_rampe(r: Dictionary, p: Vector2) -> bool:
	var uv := sur_rampe(r, p)
	return absf(uv.x) <= float(r.long) * 0.5 and absf(uv.y) <= float(r.larg) * 0.5


## L'étage après un pas de `depuis` à `vers` (rampes : on monte ou on descend en marchant), ou -1 si le pas est
## interdit (entrer ou sortir d'une rampe par le côté, ou par le haut quand on est en bas).
func etage_pour(depuis: Vector2, vers: Vector2, etage: int) -> int:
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
		if etage == e0 and in_d:
			var u := sur_rampe(r, vers).x
			if u > demi:
				return e1          # on sort en haut
			if u < -demi:
				return e0          # on sort en bas
			return -1              # pas par le côté
		if etage == e0 and in_v:
			return e0 if sur_rampe(r, depuis).x < -demi else -1     # on entre par le bas
		if etage == e1 and in_v:
			return e0 if sur_rampe(r, depuis).x > demi else -1      # on descend par le haut
	return etage


func etage_apres(depuis: Vector2, vers: Vector2, etage: int) -> int:
	var e := etage_pour(depuis, vers, etage)
	return etage if e < 0 else e


## Hauteur où l'on marche en (x, z) à l'étage donné, ou NAN s'il n'y a pas de plancher bâti là.
func hauteur(x: float, z: float, etage: int) -> float:
	var p := Vector2(x, z)
	var pr := _proche(p)
	for r in pr.r:
		if int(r.e0) == etage and dans_rampe(r, p):
			return lerpf(float(r.y0), float(r.y1), clampf(sur_rampe(r, p).x / float(r.long) + 0.5, 0.0, 1.0))
	for sf in pr.s:
		if int(sf.etage) == etage and Geometry2D.is_point_in_polygon(p, sf.poly):
			return float(sf.hauteur.call(x, z))
	for b in pr.b:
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
	var e2 := etage_pour(p, vers, etage)
	if e2 < 0:
		return true
	if e2 == etage and _pres_des_fixes(p):
		for seg in murs_fixes.get(etage, []):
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
		return false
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
	if etage > 0 and is_nan(hauteur(vers.x, vers.y, etage)):
		return true            # à l'étage, on ne marche que sur les planchers (rampes et chemins de ronde compris)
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
	if anneau.z > 0.0 and mil.distance_to(Vector2(anneau.x, anneau.y)) < anneau.z + demi:
		for seg in murs_fixes.get(etage, []):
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
