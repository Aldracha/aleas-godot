class_name Obstacles
extends RefCounted
## Les troncs, les rochers et les filons arrêtent le pas (2 janvier, demande de Cédric). Chacun est un cercle, ou trois, mesurés sur
## son modèle (outils/obstacles/mesurer.gd -> donnees/p33_obstacles.json) ; à trois, on remplit l'espace entre eux, sans quoi l'on
## resterait pris dans le creux. On ne se cogne pas : on glisse autour. Le serveur et le client s'en servent à l'identique, dans
## Regles.deplacer.

const CASE := 4.0
const GENS := 0.28                        # la largeur d'un personnage (demi), contre un tronc

var debout: Callable                      # id -> encore là ? (un arbre abattu ne gêne plus)
var _cases := {}                          # Vector2i -> [[centres, rayon avec celui du marcheur, id, étage]]


func _init(monde: Monde, p_debout: Callable) -> void:
	debout = p_debout
	for r in monde.ressources:
		var e := int(r[6]) if r.size() > 6 else 0
		var C := cercles(r)
		if C.is_empty():
			continue
		var P := PackedVector2Array()
		var R := 0.0
		var lo := Vector2(INF, INF)
		var hi := -lo
		for c in C:
			var o := Vector2(c[0], c[1])
			P.append(o)
			R = maxf(R, float(c[2]) + GENS)
			lo = lo.min(o)
			hi = hi.max(o)
		for cx in range(floori((lo.x - R) / CASE), floori((hi.x + R) / CASE) + 1):
			for cz in range(floori((lo.y - R) / CASE), floori((hi.y + R) / CASE) + 1):
				var k := Vector2i(cx, cz)
				if not _cases.has(k):
					_cases[k] = []
				_cases[k].append([P, R, int(r[0]), e])


## Les cercles d'une ressource : [[x, z, rayon]]. Un buisson se traverse.
static func cercles(r: Array) -> Array:
	var t := str(r[1])
	var D: Dictionary = Donnees.obstacles
	if t.begins_with("filon_"):
		return [[float(r[2]), float(r[3]), float(D.filon) * float(r[5])]]
	if not Foret.connait(t):
		return []
	var q := Foret.modele(r)
	var l: Array = D.modeles.get(str(q[0]).get_slice("@", 0), [])
	var a := float(r[4])
	return l.map(func(c): 
		var p := Vector2(c[0], c[1]).rotated(-a) * float(q[1])
		return [float(r[2]) + p.x, float(r[3]) + p.y, float(c[2]) * float(q[1])])


## Le point du cœur de l'obstacle le plus proche de q (q lui-même s'il est dedans).
static func _coeur(P: PackedVector2Array, q: Vector2) -> Vector2:
	if P.size() == 1:
		return P[0]
	if P.size() > 2 and Geometry2D.is_point_in_polygon(q, P):
		return q
	var mieux := P[0]
	for k in P.size():
		var x := Geometry2D.get_closest_point_to_segment(q, P[k], P[(k + 1) % P.size()])
		if x.distance_squared_to(q) < mieux.distance_squared_to(q):
			mieux = x
	return mieux


## Le pas de p à q, détourné si un tronc est devant. Rend p quand on est coincé entre deux.
func contourner(p: Vector2, q: Vector2, etage: int) -> Vector2:
	var l: Array = _cases.get(Vector2i(floori(q.x / CASE), floori(q.y / CASE)), [])
	if l.is_empty():
		return q
	var pas := q - p
	for tour in 3:
		var touche := false
		for c in l:
			if int(c[3]) != etage:
				continue
			var o := _coeur(c[0], q)
			var d := q.distance_to(o)
			var R: float = c[1]
			if d >= R - 0.0005 or not debout.call(c[2]):
				continue
			var dp := p.distance_to(_coeur(c[0], p))
			if dp < R - 0.02:                     # déjà dedans (un arbre a repoussé là) : on peut toujours en sortir
				var m := _milieu(c[0])
				if q.distance_to(m) >= p.distance_to(m):
					continue
				return p
			touche = true
			var n := (q - o) / d if d > 0.001 else (p - _coeur(c[0], p)).normalized()
			var t := n.orthogonal()
			if t.dot(pas) < 0.0:
				t = -t
			# de face aussi, on part d'un côté : sinon on piétinerait contre le tronc
			q = o + (n + t * clampf(pas.length() / R * 0.35, 0.0, 0.3)).normalized() * R
		if not touche:
			return q
	for c in l:
		if int(c[3]) == etage and q.distance_to(_coeur(c[0], q)) < float(c[1]) - 0.01 and debout.call(c[2]):
			return p
	return q


static func _milieu(P: PackedVector2Array) -> Vector2:
	var s := Vector2.ZERO
	for x in P:
		s += x
	return s / P.size()
