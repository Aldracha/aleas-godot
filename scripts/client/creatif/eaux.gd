class_name Eaux
extends RefCounted
## Les rivières, les lacs et les douves du mode créatif. Un élément {g: « eau »} : genre (donnees/p26_creation.json, « eaux »), points,
## larg, prof, berge (0 douce, 1 normale, 2 raide), dn (surface plus haute ou plus basse), courbe, ferme, plein (un lac).
##
## Ici, la géométrie seulement : le tracé, le niveau de l'eau d'un bout à l'autre, et la coupe du lit. ReliefCreation creuse le sol et
## dessine la surface. Une rivière descend toujours : son niveau suit le terrain, sans jamais remonter ; un lac est de niveau.

const PENTES := [0.3, 0.65, 2.6]        # des berges, selon « berge »
const MARGE := 1.6                      # la nappe d'eau passe un peu sous la berge


static func est(e: Dictionary) -> bool:
	return e.get("g", "") == "eau"


static func genre(e: Dictionary) -> Dictionary:
	return Creation.D().eaux.get(str(e.get("genre", "riviere")), Creation.D().eaux.riviere)


static func larg(e: Dictionary) -> float:
	return float(e.get("larg", genre(e).larg))


static func prof(e: Dictionary) -> float:
	return float(e.get("prof", genre(e).prof))


static func lac(e: Dictionary) -> bool:
	return FormesMurs.ferme(e) and bool(e.get("plein", false))


static func nom(e: Dictionary) -> String:
	return str(e.get("nom", genre(e).nom))


static func pente(e: Dictionary) -> float:
	return PENTES[clampi(int(e.get("berge", genre(e).get("berge", 1))), 0, 2)]


## Où passe l'eau et à quelle hauteur.
##   sol(x, z) : le terrain sans aucune eau ; autres : les profils déjà faits (un affluent s'y raccorde)
##   -> {e, l (tracé), niv (surface en chaque point), v (vitesse), sens (1, ou -1 : le tracé remonte le courant), chute, haut, bas}
static func profil(e: Dictionary, sol: Callable, mer: float, autres: Array) -> Dictionary:
	var l := Routes.ligne(e)
	var n := l.size()
	var R := {"e": e, "l": l, "niv": PackedFloat32Array(), "v": PackedFloat32Array(), "sens": 1, "larg": larg(e), "prof": prof(e), "pente": pente(e), "lac": lac(e)}
	R.niv.resize(n)
	R.v.resize(n)
	var dn := float(e.get("dn", 0.0))
	var demi := larg(e) * 0.5
	var g := PackedFloat32Array()                      # le point le plus bas des rives, en travers
	for k in n:
		var t := (l[mini(k + 1, n - 1)] - l[maxi(k - 1, 0)]).normalized()
		var tr := Vector2(-t.y, t.x)
		var bas := INF
		for s in ([0.0, 1.0] if R.lac else [-1.0, -0.5, 0.0, 0.5, 1.0]):
			var q: Vector2 = l[k] + tr * s * ((demi + 1.5) if not R.lac else 0.0)
			bas = minf(bas, sol.call(q.x, q.y))
		g.append(bas - 0.15)
	if R.lac or FormesMurs.ferme(e):                     # un lac, des douves : de niveau
		var y := INF
		for v in g:
			y = minf(y, v)
		y = maxf(y + dn, mer - 0.05)
		R.niv.fill(y)
		R.haut = y
		R.bas = y
		R.chute = 0.0
		return R
	var debut := _niveau_en(l[0], autres)
	var fin := _niveau_en(l[n - 1], autres)
	if debut == -INF and g[0] + 0.15 < mer:
		debut = mer - 0.05
	if fin == -INF and g[n - 1] + 0.15 < mer:
		fin = mer - 0.05
	var a := debut if debut > -INF else g[0]
	var b := fin if fin > -INF else g[n - 1]
	var ordre := range(n)
	if a < b - 0.05:                                     # tracée de bas en haut : l'eau descend quand même
		R.sens = -1
		ordre.reverse()
		var x := debut
		debut = fin
		fin = x
	var cours := debut if debut > -INF else INF
	for k: int in ordre:
		cours = minf(cours, g[k])
		cours = maxf(cours, maxf(fin, mer - 0.05))
		R.niv[k] = cours
	# les marches s'adoucissent ; une suite qui descend reste une suite qui descend
	for tour in 2:
		var x: PackedFloat32Array = R.niv.duplicate()
		for k in range(1, n - 1):
			R.niv[k] = (x[maxi(0, k - 2)] + x[k - 1] + x[k] + x[k + 1] + x[mini(n - 1, k + 2)]) / 5.0
	for k in n:
		R.niv[k] = maxf(R.niv[k] + dn, mer - 0.05)
		var i := maxi(k - 1, 0)
		var j := mini(k + 1, n - 1)
		R.v[k] = R.sens * clampf(0.35 + absf(R.niv[j] - R.niv[i]) / maxf(0.5, l[i].distance_to(l[j])) * 7.0, 0.35, 2.6)
	R.haut = maxf(R.niv[0], R.niv[n - 1])
	R.bas = minf(R.niv[0], R.niv[n - 1])
	R.chute = R.haut - R.bas
	return R


## La surface d'une autre eau sous ce point, ou -INF.
static func _niveau_en(q: Vector2, autres: Array) -> float:
	for R in autres:
		var l: PackedVector2Array = R.l
		if R.lac and Geometry2D.is_point_in_polygon(q, l):
			return R.niv[0]
		for k in l.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(q, l[k], l[k + 1])
			if c.distance_to(q) < (1.5 if R.lac else R.larg * 0.5 + 1.0):
				return lerpf(R.niv[k], R.niv[k + 1], l[k].distance_to(c) / maxf(0.01, l[k].distance_to(l[k + 1])))
	return -INF


## Jusqu'où, au-delà du bord de l'eau, le sol peut être retaillé autour de ce bout-là.
static func portee(R: Dictionary, k: int, sol: Callable) -> float:
	var l: PackedVector2Array = R.l
	var m := (l[k] + l[mini(k + 1, l.size() - 1)]) * 0.5
	var d := 0.0
	var t := (l[mini(k + 1, l.size() - 1)] - l[k]).normalized()
	for s in [-1.0, 1.0]:
		for r in [3.0, 9.0, 18.0]:
			var q: Vector2 = m + Vector2(-t.y, t.x) * s * (r + (0.0 if R.lac else R.larg * 0.5))
			d = maxf(d, minf(r + 3.0, (sol.call(q.x, q.y) - R.niv[k]) / R.pente + 2.0))
	return clampf(d, 7.0, 22.0)


## Un ruban bleu au-dessus du sol : la rivière ou le lac qu'on est en train de tracer.
static func ruban(R: Dictionary, monde: Monde) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var l: PackedVector2Array = R.l
	var pt := func(q: Vector2, y: float) -> void:
		st.add_vertex(Vector3(q.x, maxf(y, monde.hauteur(q.x, q.y)) + 0.12, q.y))
	if R.lac:
		var poly := l.slice(0, l.size() - 1)
		for i in Geometry2D.triangulate_polygon(poly):
			pt.call(poly[i], R.niv[0])
	else:
		var avant := []
		for k in l.size():
			var t := (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()
			var n: Vector2 = Vector2(-t.y, t.x) * R.larg * 0.5
			var ici := [l[k] - n, l[k] + n, R.niv[k]]
			if k > 0:
				for x in [[avant, 0], [avant, 1], [ici, 1], [avant, 0], [ici, 1], [ici, 0]]:
					pt.call(x[0][x[1]], x[0][2])
			avant = ici
	return st.commit()
