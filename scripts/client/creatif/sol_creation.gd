class_name SolCreation
extends RefCounted
## Le sol d'un projet créatif : la carte du jeu dont on a ôté rues et chemins, puis les routes du projet peintes par-dessus, dans
## l'ordre. Seuls les endroits touchés sont repeints. Une case par mètre, comme le terrain du jeu (carte « contrôle » de
## Terrain3D : matière, matière du dessus, dosage).

const HERBE := 0
const ROCHE := 1
const TERRE := 2
const SABLE := 3
const PAVE := 4

var monde: Monde
var terrain: Node3D                       # Terrain3D
var routes := {}                          # numéro -> {e, l (tracé), rect}
var ordre: Array = []
var relief: ReliefCreation
var _carte := PackedInt32Array()          # le sol de la carte de départ, sans rues ni chemins
var _nu := PackedInt32Array()             # pareil, là où le relief a changé : herbe, roche ou sable selon la pente et l'eau ; et le sol peint
var _sol := PackedInt32Array()            # le sol d'à présent
var _sales: Array[Rect2i] = []
var _D := PackedFloat32Array()
var _bruit := FastNoiseLite.new()
var peints := Rect2i()                    # ce que le dernier passage a repeint


func _init(m: Monde, t: Node3D, p_relief: ReliefCreation = null, neuve := false) -> void:
	relief = p_relief
	monde = m
	terrain = t
	_bruit.seed = 11
	_bruit.frequency = 0.23
	_nu = monde.octets("controle").to_int32_array()
	if not neuve:
		_denuder()
	_carte = _nu.duplicate()
	_sol = _nu.duplicate()
	_sales = [Rect2i(0, 0, monde.taille, monde.taille)]


static func enc(sol: int, dessus := 0, dose := 0) -> int:
	return (sol << 27) | (dessus << 22) | (dose << 14)


## Ôte les rues et les chemins de la carte : terre battue en ville, herbe et roche ailleurs.
func _denuder() -> void:
	var T := monde.taille
	var c := Capitale.centre()
	var R := float(Donnees.capitale.get("rayon", 60.0)) + 3.6
	for z in range(maxi(0, int(c.y - R)), mini(T, int(c.y + R))):
		for x in range(maxi(0, int(c.x - R)), mini(T, int(c.x + R))):
			if (_nu[z * T + x] >> 27) & 31 == PAVE:
				_nu[z * T + x] = enc(TERRE)
	for v in Donnees.parcelles.get("voies", []):
		var demi := float(v.largeur) * 0.5 + 1.3
		for k in v.points.size() - 1:
			var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
			var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
			var r := _cadre([a, b], demi)
			for z in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var i := z * T + x
					var ici := (_nu[i] >> 27) & 31
					if not ici in [TERRE, PAVE] or Vector2(x, z).distance_to(c) < R:
						continue
					if Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z)) < demi:
						_nu[i] = _naturel(x, z)


func _naturel(x: int, z: int) -> int:
	var h := monde.hauteur(x, z)
	if h < monde.niveau_eau + 1.0:
		return enc(SABLE)
	var pente := rad_to_deg(atan(Vector2(monde.hauteur(x + 1, z) - monde.hauteur(x - 1, z), monde.hauteur(x, z + 1) - monde.hauteur(x, z - 1)).length() * 0.5))
	return enc(HERBE, ROCHE, int(clampf((pente - 20.0) / 16.0, 0.0, 1.0) * 255.0))


## Le relief, l'eau ou le sol peint ont changé dans cette zone.
func renaturer(r: Rect2i) -> void:
	var T := monde.taille
	r = r.intersection(Rect2i(0, 0, T, T))
	if relief == null or not r.has_area():
		return
	var R := relief
	var H := monde.hauteurs
	var W := monde.eaux
	var mer := monde.niveau_eau
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := z * T + x
			var c := _carte[i]
			if R.masque[i] or R.dessous[i] != 0.0 or R.dessus[i] != 0.0:
				c = CarteNeuve.naturel(H, T, x, z, mer, monde.herbe)
				if W[i] > -900.0 and H[i] > mer:          # le lit et la rive d'une rivière
					var d := W[i] - H[i]
					if d > -0.05:
						c = enc(SABLE)
					elif d > -0.55:
						c = enc((c >> 27) & 31, SABLE, int((0.55 + d) * 2.0 * 230.0))
			var p := R.peint[i]
			if p != 255:
				var n := R.dose[i]
				if n > 245:
					c = enc(p)
				elif n > 10:
					var ici := (c >> 22) & 31 if ((c >> 14) & 255) > 127 else (c >> 27) & 31
					c = enc(ici, p, n) if ici != p else enc(p)
			_nu[i] = c
	_salir(r)


func _cadre(pts: Array, marge: float) -> Rect2i:
	var a := Vector2(INF, INF)
	var b := -a
	for q: Vector2 in pts:
		a = a.min(q)
		b = b.max(q)
	return Rect2i(Vector2i((a - Vector2.ONE * marge).floor()), Vector2i(((b - a) + Vector2.ONE * (marge * 2.0 + 2.0)).ceil())).intersection(Rect2i(0, 0, monde.taille, monde.taille))


# ================================================================ changer
## Pose, change ou retire (e vide) une route. Rien ne se voit avant peindre().
func changer(id: int, e: Dictionary) -> void:
	if routes.has(id):
		_salir(routes[id].rect)
		routes.erase(id)
	if not e.is_empty() and (e.points as Array).size() > 1:
		var l := Routes.ligne(e)
		var r := _cadre(Array(l), (0.0 if Routes.plein(e) else Routes.larg(e) * 0.5) + 1.6)
		routes[id] = {"e": e, "l": l, "rect": r}
		_salir(r)
	ordre = routes.keys()
	ordre.sort_custom(func(a, b):
		var x := int(routes[a].e.get("rang", 0))
		var y := int(routes[b].e.get("rang", 0))
		# le tracé en cours (numéro négatif) passe devant
		return x < y or (x == y and (a if a > 0 else 1 << 30) < (b if b > 0 else 1 << 30)))


func _salir(r: Rect2i) -> void:
	if not r.has_area():
		return
	var k := 0
	while k < _sales.size():
		if _sales[k].intersects(r):
			r = r.merge(_sales[k])
			_sales.remove_at(k)
			k = 0
		else:
			k += 1
	_sales.append(r)


func a_peindre() -> bool:
	return not _sales.is_empty()


## La route la plus haute sous ce point, ou 0.
func route_en(q: Vector2) -> int:
	for k in range(ordre.size() - 1, -1, -1):
		var r: Dictionary = routes[ordre[k]]
		if ordre[k] > 0 and (r.rect as Rect2i).has_point(Vector2i(q)) and Routes.distance(r.l, Routes.larg(r.e) * 0.5, Routes.plein(r.e), q) < 0.15:
			return ordre[k]
	return 0


## Vrai si une autre route que celle-ci passe là.
func croise(q: Vector2, sauf: int) -> bool:
	for id in routes:
		var r: Dictionary = routes[id]
		if id != sauf and (r.rect as Rect2i).has_point(Vector2i(q)) and int(Routes.genre(r.e).sol) != HERBE and Routes.distance(r.l, Routes.larg(r.e) * 0.5, Routes.plein(r.e), q) < 0.1:
			return true
	return false


# ================================================================ peindre
func peindre() -> void:
	var T := monde.taille
	var tuiles := {}
	peints = Rect2i()
	var data: Object = terrain.get_data()
	var cote: int = terrain.get_region_size()
	for r in _sales:
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_sol[z * T + x] = _nu[z * T + x]
		for id in ordre:
			var ici: Rect2i = r.intersection(routes[id].rect)
			if ici.has_area():
				_tracer(routes[id], ici)
		for j in range(r.position.y / cote, (r.end.y - 1) / cote + 1):
			for i in range(r.position.x / cote, (r.end.x - 1) / cote + 1):
				tuiles[Vector2i(i, j)] = true
		peints = r if not peints.has_area() else peints.merge(r)
	_sales.clear()
	for t in tuiles:
		var region: Object = data.get_region(t)
		if region == null:
			continue
		var o := PackedByteArray()
		for z in cote:
			var d: int = (t.y * cote + z) * T + t.x * cote
			o.append_array(_sol.slice(d, d + cote).to_byte_array())
		(region.get_control_map() as Image).set_data(cote, cote, false, Image.FORMAT_RF, o)
		region.set_edited(true)
	data.update_maps(1, false, false)
	for t in tuiles:
		if data.get_region(t):
			data.get_region(t).set_edited(false)


func _tracer(r: Dictionary, zone: Rect2i) -> void:
	var T := monde.taille
	var e: Dictionary = r.e
	var G := Routes.genre(e)
	var remplie := Routes.plein(e)
	var demi := 0.0 if remplie else Routes.larg(e) * 0.5
	var w := zone.size.x
	_D.resize(w * zone.size.y)
	_D.fill(1e9)
	var l: PackedVector2Array = r.l
	# distance au milieu de la route, bout par bout
	for k in l.size() - 1:
		var a := l[k]
		var d := l[k + 1] - a
		var L2 := maxf(d.length_squared(), 0.0001)
		var c := _cadre([a, l[k + 1]], demi + 1.6).intersection(zone)
		for z in range(c.position.y, c.end.y):
			for x in range(c.position.x, c.end.x):
				var qx := x - a.x
				var qz := z - a.y
				var t := clampf((qx * d.x + qz * d.y) / L2, 0.0, 1.0)
				qx -= d.x * t
				qz -= d.y * t
				var i := (z - zone.position.y) * w + x - zone.position.x
				_D[i] = minf(_D[i], qx * qx + qz * qz)
	var sol := int(G.sol)
	var force := float(G.get("force", 1.0))
	var au_milieu := float(G.get("milieu", 1.0))
	var use := float(G.get("use", 0.0))
	var eau := monde.niveau_eau - 0.05
	for z in range(zone.position.y, zone.end.y):
		for x in range(zone.position.x, zone.end.x):
			var i := (z - zone.position.y) * w + x - zone.position.x
			var d := sqrt(_D[i])
			if remplie:
				if Geometry2D.is_point_in_polygon(Vector2(x, z), l):
					d = -d
			elif d > demi + 1.6:
				continue
			var f := clampf(demi - d + 0.5 + (_bruit.get_noise_2d(x, z) * use * 2.0 if use > 0.0 else 0.0), 0.0, 1.0) * force
			if f < 0.04 or monde.hauteurs[z * T + x] < (maxf(eau, monde.eaux[z * T + x] - 0.05) if relief else eau):
				continue
			if au_milieu < 1.0 and d < 0.55 and demi > 1.1 and not remplie:
				f *= au_milieu
			var j := z * T + x
			var avant := _sol[j]
			var dessous := (avant >> 22) & 31 if ((avant >> 14) & 255) > 127 else (avant >> 27) & 31
			if dessous == sol or f > 0.97:
				_sol[j] = enc(sol)
			else:
				_sol[j] = enc(dessous, sol, int(f * 255.0))
