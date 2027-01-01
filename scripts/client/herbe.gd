class_name Herbe
extends Node3D
## L'herbe du Stylized Nature MegaKit, posée toute seule là où le sol est en herbe : ni sur les chemins, ni dans l'eau, ni dans les
## bâtiments, ni sur les pentes de roche. Elle n'existe qu'autour de la caméra : le sol est découpé en carrés de 8 m, on en
## remplit un ou deux par image quand on avance et on oublie ceux qu'on quitte. De près, la touffe du kit (155 triangles) ; plus
## loin, la même en brins de trois triangles.
##
## Portée et quantité suivent le niveau de graphismes (Rendu), et l'herbe se coupe à part (menu Échap).

const CASE := 8.0
const PRES := 10.0                                    # au-delà, la touffe simplifiée
const PORTEE := [0.0, 42.0, 66.0]                     # par niveau de graphismes
const DENSITE := [0.0, 5.0, 6.5]                      # touffes par mètre carré, de près
const PORTEE_LEGERE := 20.0                           # navigateur : un petit cercle, touffes simples
const DENSITE_LEGERE := 1.2
const FLEURS := {"Clover_1": 0.5, "Flower_3_Single": 0.25, "Flower_4_Single": 0.25}
const PORTEE_FLEURS := 26.0

static var _touffes := []                             # [de près, de loin]

var visuel: MondeVisuel
var materiau: ShaderMaterial
var passants: Array = []                              # Node3D qui couchent l'herbe (le jeu les donne)
var portee := 0.0
var densite := 0.0
var _carres := {}                                     # Vector2i -> {"i": MultiMeshInstance3D, "f": [fleurs], "n": touffes, "pres": bool}
var _pris := {}                                       # id -> [x, z, rayon, structure ou {}]
var _ou := Vector2i(99999, 99999)
var _file: Array[Vector2i] = []
var _fleurs := true
var _hiver := false


func _init(v: MondeVisuel) -> void:
	visuel = v
	name = "Herbe"


func _ready() -> void:
	materiau = ShaderMaterial.new()
	materiau.shader = load("res://rendu/herbe.gdshader")
	regler()
	Rendu.suivre(regler)


## Le niveau de graphismes a changé.
func regler() -> void:
	Rendu.lire()
	var n := Rendu.niveau
	if not Rendu.herbe or not Nature.existe("Grass_Common_Short"):
		portee = 0.0
	elif n == Rendu.LEGER:
		portee = PORTEE_LEGERE if Rendu.avance() else 0.0          # au navigateur, le sol peint suffit
		densite = DENSITE_LEGERE
	else:
		portee = PORTEE[n]
		densite = DENSITE[n]
	materiau.set_shader_parameter("portee", portee)
	vider()
	set_process(portee > 0.0)


func vider() -> void:
	for c in _carres:
		_oublier(c)
	_carres.clear()
	_file.clear()
	_ou = Vector2i(99999, 99999)


func saison(quoi: String, teinte: Color) -> void:
	_hiver = quoi == "hiver"
	_fleurs = quoi in ["printemps", "ete"]
	materiau.set_shader_parameter("pied", Color(0.50, 0.44, 0.27) if _hiver else Color(0.25, 0.345, 0.135))          # l'hiver, de la paille
	materiau.set_shader_parameter("teinte", Vector3.ONE if _hiver else Vector3(teinte.r, teinte.g, teinte.b))
	materiau.set_shader_parameter("neige", 1.0 if _hiver else 0.0)
	materiau.set_shader_parameter("grandeur", 0.7 if _hiver else 1.0)
	vider()


# ---------------------------------------------------------------- ce qui l'empêche de pousser
func occuper(id: Variant, x: float, z: float, rayon: float, batiment := {}) -> void:
	_pris[id] = [x, z, rayon, batiment]
	_refaire(x, z, rayon)


func liberer(id: Variant) -> void:
	if _pris.has(id):
		var p: Array = _pris[id]
		_pris.erase(id)
		_refaire(p[0], p[1], p[2])


func dans_batiment(x: float, z: float) -> bool:
	for id in _pris:
		var p: Array = _pris[id]
		if not p[3].is_empty() and Vector2(x - p[0], z - p[1]).length_squared() < p[2] * p[2] and Batiments.distance(p[3], x, z) < 0.01:
			return true
	return false


func _refaire(x: float, z: float, r: float) -> void:
	refaire_zone(Rect2(x - r, z - r, r * 2.0, r * 2.0))


## Le sol a changé ici (une route tracée, une maison posée).
func refaire_zone(z: Rect2) -> void:
	for cz in range(maxi(_ou.y - 10, floori(z.position.y / CASE)), mini(_ou.y + 10, floori(z.end.y / CASE)) + 1):
		for cx in range(maxi(_ou.x - 10, floori(z.position.x / CASE)), mini(_ou.x + 10, floori(z.end.x / CASE)) + 1):
			var c := Vector2i(cx, cz)
			if _carres.has(c):
				_oublier(c)
				_carres.erase(c)
				_file.push_front(c)


# ---------------------------------------------------------------- à chaque image
func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var o := cam.global_position
	if o.y - visuel.monde.hauteur(o.x, o.z) > portee:            # vue de haut (mode créatif) : elle ne se verrait pas
		if not _carres.is_empty():
			vider()
		return
	var ici := Vector2i(floori(o.x / CASE), floori(o.z / CASE))
	if ici != _ou:
		_ou = ici
		_ranger(Vector2(o.x, o.z))
	var debut := Time.get_ticks_usec()
	while not _file.is_empty():
		var c: Vector2i = _file.pop_front()
		if not _carres.has(c):
			_remplir(c)
			if _carres.size() > 30 and Time.get_ticks_usec() - debut > 1500:          # le premier cercle d'un coup, la suite au fil de l'eau
				break
	var l := PackedVector4Array()
	l.resize(6)
	var k := 0
	for p in passants:
		if k < 6 and is_instance_valid(p) and p.global_position.distance_squared_to(o) < 900.0:
			l[k] = Vector4(p.global_position.x, p.global_position.y, p.global_position.z, 0.75)
			k += 1
	materiau.set_shader_parameter("passants", l)


func _ranger(o: Vector2) -> void:
	var r := ceili(portee / CASE)
	var garde := {}
	var neufs := []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := _ou + Vector2i(dx, dz)
			var d := ((Vector2(c) + Vector2(0.5, 0.5)) * CASE).distance_to(o)
			if d > portee + CASE * 0.5:
				continue
			garde[c] = true
			if _carres.has(c):
				_niveau(c, d)
			else:
				neufs.append([d, c])
	for c in _carres.keys():
		if not garde.has(c):
			_oublier(c)
			_carres.erase(c)
	neufs.sort_custom(func(a, b): return a[0] < b[0])
	_file.assign(neufs.map(func(x): return x[1]))


func _oublier(c: Vector2i) -> void:
	var q: Dictionary = _carres[c]
	for n in [q.i] + q.f:
		if n:
			n.queue_free()


func _niveau(c: Vector2i, d: float) -> void:
	var q: Dictionary = _carres[c]
	if q.i == null:
		return
	var pres: bool = d < PRES and Rendu.niveau > Rendu.LEGER
	if pres != q.pres:
		q.pres = pres
		q.i.multimesh.mesh = touffe(0 if pres else 1)
	# moins de touffes au loin : on ne les compterait pas
	q.i.multimesh.visible_instance_count = int(q.n * (1.0 if d < portee * 0.45 else 0.62))
	for f in q.f:
		f.visible = d < PORTEE_FLEURS


func _remplir(c: Vector2i) -> void:
	var coin := Vector2(c) * CASE
	var q := {"i": null, "f": [], "n": 0, "pres": false}
	_carres[c] = q
	var m := visuel.monde
	if coin.x < 1.0 or coin.y < 1.0 or coin.x + CASE > m.taille - 1.0 or coin.y + CASE > m.taille - 1.0:
		return
	var sol: Object = visuel.terrain.get_data()
	var h := RandomNumberGenerator.new()
	h.seed = hash(c)
	var genent := []
	for id in _pris:
		var p: Array = _pris[id]
		if absf(p[0] - coin.x - CASE * 0.5) < p[2] + CASE * 0.5 and absf(p[1] - coin.y - CASE * 0.5) < p[2] + CASE * 0.5:
			genent.append(p)
	# une touffe par petit carreau, placée au hasard dedans : ni rangs, ni trous
	var cote := maxi(1, roundi(CASE * sqrt(densite * (0.2 if _hiver else 1.0))))
	var n := cote * cote
	var ordre := range(n)
	for i in range(n - 1, 0, -1):                           # mêlées : au loin on n'en montre qu'une partie
		var j := h.randi() % (i + 1)
		var tmp: int = ordre[i]
		ordre[i] = ordre[j]
		ordre[j] = tmp
	var b := PackedFloat32Array()
	b.resize(n * 16)
	var k := 0
	for i in ordre:
		var x := coin.x + (float(i % cote) + h.randf()) * CASE / cote
		var z := coin.y + (float(i / cote) + h.randf()) * CASE / cote
		var tour := h.randf() * TAU
		var g := h.randf()
		var y := _pousse(sol, m, x, z, genent)
		if y == -INF:
			continue
		# des prés plus hauts par endroits, et ras au bord de l'eau
		var s := lerpf(0.42, 0.78, g) * (1.0 + 0.45 * sin(x * 0.11 + sin(z * 0.07) * 2.0) * sin(z * 0.09 + 1.3))
		var l := lerpf(1.5, 2.1, h.randf())
		var co := cos(tour)
		var si := sin(tour)
		var t: Color = sol.get_color(Vector3(x, 0, z))
		var o := k * 16
		b[o] = co * l
		b[o + 2] = si * l
		b[o + 3] = x
		b[o + 5] = s
		b[o + 7] = y - 0.02
		b[o + 8] = -si * l
		b[o + 10] = co * l
		b[o + 11] = z
		b[o + 12] = t.r
		b[o + 13] = t.g
		b[o + 14] = t.b
		b[o + 15] = 1.0
		k += 1
	if k == 0:
		return
	b.resize(k * 16)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = touffe(1)
	mm.instance_count = k
	mm.buffer = b
	q.n = k
	q.i = _noeud(mm, materiau)
	if _fleurs and portee >= PORTEE_FLEURS and m.base != "":
		_semer(q, h, sol, coin, genent)
	var cam := get_viewport().get_camera_3d().global_position
	_niveau(c, ((Vector2(c) + Vector2(0.5, 0.5)) * CASE).distance_to(Vector2(cam.x, cam.z)))


## La hauteur du sol si l'herbe y pousse, -INF sinon.
func _pousse(sol: Object, m: Monde, x: float, z: float, genent: Array) -> float:
	var ou := Vector3(x, 0, z)
	var melange: float = sol.get_control_blend(ou)
	if int(sol.get_control_base_id(ou)) == 0:
		if melange > 0.42 and int(sol.get_control_overlay_id(ou)) != 0:
			return -INF
	elif melange < 0.62 or int(sol.get_control_overlay_id(ou)) != 0:
		return -INF
	var y: float = sol.get_height(ou)
	if y < m.niveau(x, z) + 0.12 or is_nan(y):
		return -INF
	for p in genent:
		if Vector2(x - p[0], z - p[1]).length_squared() < p[2] * p[2] and (p[3].is_empty() or Batiments.distance(p[3], x, z) < 0.25):
			return -INF
	return y


## Trèfles et fleurs, par petites taches.
func _semer(q: Dictionary, h: RandomNumberGenerator, sol: Object, coin: Vector2, genent: Array) -> void:
	for nom in FLEURS:
		if h.randf() > FLEURS[nom]:
			continue
		var c := coin + Vector2(h.randf(), h.randf()) * CASE
		var l := []
		for i in h.randi_range(3, 7):
			var p := c + Vector2.from_angle(h.randf() * TAU) * h.randf() * 1.6
			var y := _pousse(sol, visuel.monde, p.x, p.y, genent)
			if y > -INF:
				l.append(Transform3D(Basis(Vector3.UP, h.randf() * TAU).scaled(Vector3.ONE * h.randf_range(0.55, 0.85)), Vector3(p.x, y - 0.02, p.y)))
		if l.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Nature.maillage(nom)
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, l[i])
		q.f.append(_noeud(mm, Nature.materiau()))


func _noeud(mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.layers = Reflet.COUCHE_CACHEE
	add_child(i)
	return i


## La touffe du kit, et la même où chaque brin tient en trois triangles.
static func touffe(loin: int) -> ArrayMesh:
	if _touffes.is_empty():
		var a := Nature.tableaux("Grass_Common_Short")
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var blanc := PackedColorArray()
		blanc.resize(v.size())
		blanc.fill(Color.WHITE)
		var t := []
		t.resize(Mesh.ARRAY_MAX)
		t[Mesh.ARRAY_VERTEX] = v
		t[Mesh.ARRAY_NORMAL] = nn
		t[Mesh.ARRAY_INDEX] = ix
		t[Mesh.ARRAY_COLOR] = blanc
		var pres := ArrayMesh.new()
		pres.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		_touffes = [pres, _simplifier(v, nn, ix)]
	return _touffes[loin]


static func _simplifier(v: PackedVector3Array, nn: PackedVector3Array, ix: PackedInt32Array) -> ArrayMesh:
	# les brins : ce qui se tient par les triangles
	var par := PackedInt32Array(range(v.size()))
	var tete := func(x: int) -> int:
		while par[x] != x:
			x = par[x]
		return x
	for t in ix.size() / 3:
		for k in [1, 2]:
			par[tete.call(ix[t * 3 + k])] = tete.call(ix[t * 3])
	var brins := {}
	for i in v.size():
		var r: int = tete.call(i)
		if not brins.has(r):
			brins[r] = []
		brins[r].append(i)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	for r in brins:
		var l: Array = brins[r]
		l.sort_custom(func(a, b): return v[a].y < v[b].y)
		var haut: Vector3 = v[l[-1]]
		var bas: float = v[l[0]].y
		var paire := func(y: float) -> Array:            # les deux bords du brin vers cette hauteur
			var pres := l.filter(func(i): return absf(v[i].y - y) < (haut.y - bas) * 0.16)
			if pres.size() < 2:
				pres = l.slice(0, 2)
			var m := [pres[0], pres[1]]
			for a in pres:
				for b in pres:
					if Vector2(v[a].x - v[b].x, v[a].z - v[b].z).length() > Vector2(v[m[0]].x - v[m[1]].x, v[m[0]].z - v[m[1]].z).length():
						m = [a, b]
			return m
		var A: Array = paire.call(bas)
		var B: Array = paire.call(lerpf(bas, haut.y, 0.5))
		if (v[A[1]] - v[A[0]]).dot(v[B[1]] - v[B[0]]) < 0.0:
			B.reverse()
		var o := V.size()
		for i in [A[0], A[1], B[0], B[1], l[-1]]:
			V.append(v[i])
			N.append(nn[i])
		I.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2, o + 2, o + 3, o + 4])
	var c := PackedColorArray()
	c.resize(V.size())
	c.fill(Color.WHITE)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = V
	t[Mesh.ARRAY_NORMAL] = N
	t[Mesh.ARRAY_COLOR] = c
	t[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return am
