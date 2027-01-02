class_name Foret
extends Node3D
## Les arbres, les rochers et les buissons de la carte. Chacun a trois versions : détaillée de près, plus simple ensuite, légère
## au loin. Tout tient en une trentaine de lots (un par modèle et par version) : on ne fait que changer une plante de lot quand
## on s'approche ou qu'on s'éloigne.

const MODELES := {"pin": ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"], "chene": ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"],
	"rocher": ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], "buisson_baies": ["Bush_Common"]}
const GRANDEUR := {"pin": 1.12, "chene": 1.05, "rocher": 0.62, "buisson_baies": 0.95}
## Jusqu'à telle distance (m), tels lots : 0, 1, 2 les versions ; o l'ombre (la version moyenne, qui ne se voit pas) ; b les baies.
const BANDES := {
	"arbre": [[36.0, ["0", "o"]], [72.0, ["1", "o"]], [105.0, ["1"]], [460.0, ["2"]]],
	"rocher": [[50.0, ["0", "o"]], [72.0, ["1", "o"]], [230.0, ["1"]]],
	"buisson_baies": [[24.0, ["0", "o", "b"]], [72.0, ["1", "o", "b"]], [230.0, ["1"]]]}

static var _baies: ArrayMesh
static var _souche: ArrayMesh

var monde: Monde
var leger := false                       # téléphone, navigateur : les versions détaillées restent plus près
var _p := {}                             # id -> {t, m, tr, b (bande), l {lot: rang}, coupe, ote}
var _lots := {}                          # nom -> {mi, mm, ids}
var _compte := {}                        # modèle -> nombre de plantes
var _ou := Vector3.INF
var _ids := PackedInt32Array()           # en tableaux, pour aller vite
var _xz := PackedVector2Array()
var _bandes := PackedInt32Array()


static func connait(type: String) -> bool:
	return MODELES.has(type)


func _init(m: Monde) -> void:
	monde = m
	name = "Foret"
	leger = OS.has_feature("web") or OS.has_feature("mobile")


## Le modèle d'une ressource et sa taille. (Obstacles s'en sert aussi, sur le serveur comme chez le joueur.)
static func modele(r: Array) -> Array:
	if r.size() > 7:                         # choisi et posé à la main (carte dessinée)
		return [str(r[7]), float(r[5])]
	var L: Array = MODELES[str(r[1])]
	return [L[absi(hash(Vector2i(roundi(float(r[2]) * 7.0), roundi(float(r[3]) * 7.0)))) % L.size()], float(r[5]) * float(GRANDEUR[str(r[1])])]


func ajouter(r: Array) -> void:
	var id := int(r[0])
	var t := str(r[1])
	var x := float(r[2])
	var z := float(r[3])
	var q := modele(r)
	var m: String = q[0]
	var tr := Transform3D(Basis(Vector3.UP, float(r[4])).scaled(Vector3.ONE * float(q[1])), Vector3(x, float(r[8]) if r.size() > 8 else monde.hauteur(x, z) - (0.0 if t != "rocher" else 0.12), z))
	_p[id] = {"t": t, "m": m, "tr": tr, "l": {}, "coupe": false, "ote": false, "k": _ids.size()}
	_compte[m] = int(_compte.get(m, 0)) + 1
	_ids.append(id)
	_xz.append(Vector2(x, z))
	_bandes.append(-1)


func a(id: int) -> bool:
	return _p.has(id)


func modele_de(id: int) -> String:
	return _p[id].m


func place(id: int) -> Transform3D:
	return _p[id].tr


## Coupé, cassé ou cueilli (une souche, un buisson sans baies restent), ou repoussé.
func epuiser(id: int, oui: bool) -> void:
	if _p[id].coupe != oui:
		_p[id].coupe = oui
		_ranger(id)


## Ôté pour de bon, sans rien laisser (mode créatif), ou remis.
func oter(id: int, oui: bool) -> void:
	if _p[id].ote != oui:
		_p[id].ote = oui
		_ranger(id)


## Le sol a bougé ici (mode créatif) : les plantes y restent posées.
func recaler(r: Rect2) -> void:
	for k in _ids.size():
		if not r.has_point(_xz[k]):
			continue
		var P: Dictionary = _p[_ids[k]]
		P.tr.origin.y = monde.hauteur(_xz[k].x, _xz[k].y) - (0.0 if P.t != "rocher" else 0.12)
		for l in P.l:
			_lots[l].mm.set_instance_transform(P.l[l], P.tr)


# ================================================================ à chaque pas
func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and is_visible_in_tree() and cam.global_position.distance_squared_to(_ou) > 6.0:
		regarder(cam.global_position)


## Range chaque plante dans la version qui convient à sa distance.
func regarder(o: Vector3) -> void:
	_ou = o
	var q := Vector2(o.x, o.z)
	var haut := maxf(0.0, o.y - monde.hauteur(o.x, o.z) - 8.0)            # vue d'en haut (mode créatif) : tout est plus loin
	var seuils := {}
	for t in MODELES:
		var l := PackedFloat32Array()
		for b in _bande_de(t):
			var d := float(b[0]) * (0.7 if leger else 1.0)
			l.append(maxf(0.0, d * d - haut * haut))
		seuils[t] = l
	for k in _ids.size():
		var d2 := _xz[k].distance_squared_to(q)
		var s: PackedFloat32Array = seuils[_p[_ids[k]].t]
		var b := 0
		while b < s.size() and d2 > s[b]:
			b += 1
		if b != _bandes[k]:
			_bandes[k] = b
			_ranger(_ids[k])


static func _bande_de(t: String) -> Array:
	return BANDES.arbre if t in ["pin", "chene"] else BANDES[t]


func _ranger(id: int) -> void:
	var P: Dictionary = _p[id]
	var b := _bandes[P.k]
	var voulus := []
	var B := _bande_de(P.t)
	if P.ote or b < 0:
		pass
	elif P.coupe and P.t in ["pin", "chene"]:
		if b < 3:
			voulus.append("souche")
	elif P.coupe and P.t == "rocher":
		pass
	elif b < B.size():
		for q in B[b][1]:
			if q == "b":
				if not P.coupe:
					voulus.append("baies")
			else:
				voulus.append(str(P.m) + "/" + str(q))
	for l in P.l.keys():
		if not l in voulus:
			_sortir(id, l)
	for l in voulus:
		if not P.l.has(l):
			_entrer(id, l)


func _lot(nom: String) -> Dictionary:
	if not _lots.has(nom):
		var m := nom.get_slice("/", 0)
		var q := nom.get_slice("/", 1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		match nom:
			"souche": mm.mesh = souche()
			"baies": mm.mesh = baies()
			_: mm.mesh = Nature.maillage(m, 1 if q == "o" else int(q))
		mm.instance_count = int(_compte.get(m, _ids.size()))
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(0, -40, 0), Vector3(monde.taille, 320, monde.taille))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Nature.materiau("buisson" if m.begins_with("Bush_") or m == "baies" else m.get_slice("@", 1) if m.contains("@") else "")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if q == "o" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_lots[nom] = {"mi": mi, "mm": mm, "ids": []}
	return _lots[nom]


func _entrer(id: int, nom: String) -> void:
	var L := _lot(nom)
	var k: int = L.ids.size()
	L.ids.append(id)
	_p[id].l[nom] = k
	L.mm.set_instance_transform(k, _p[id].tr)
	L.mm.visible_instance_count = k + 1
	L.mi.visible = true


func _sortir(id: int, nom: String) -> void:
	var L := _lot(nom)
	var k: int = _p[id].l[nom]
	var fin: int = L.ids.size() - 1
	if k != fin:                                 # la dernière prend sa place
		var autre: int = L.ids[fin]
		L.ids[k] = autre
		_p[autre].l[nom] = k
		L.mm.set_instance_transform(k, _p[autre].tr)
	L.ids.pop_back()
	_p[id].l.erase(nom)
	L.mm.visible_instance_count = fin
	L.mi.visible = fin > 0


## Combien de triangles et de lots se dessinent à présent (contrôle).
func bilan() -> Dictionary:
	var n := 0
	var ombre := 0
	var lots := 0
	for nom in _lots:
		var t: int = _lots[nom].ids.size() * (_lots[nom].mm.mesh.surface_get_array_index_len(0) / 3)
		if nom.ends_with("/o"):
			ombre += t
		else:
			n += t
		lots += 1 if not _lots[nom].ids.is_empty() else 0
	return {"triangles": n, "ombres": ombre, "lots": lots}


# ================================================================ souche, baies
static func _surface(v: PackedVector3Array, n: PackedVector3Array, u: PackedVector2Array, s: PackedVector2Array, c: PackedColorArray, i: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = s
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Ce qui reste d'un arbre abattu : le pied évasé, et le bois clair de la coupe.
static func souche() -> ArrayMesh:
	if _souche == null:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var u := PackedVector2Array()
		var s := PackedVector2Array()
		var c := PackedColorArray()
		var i := PackedInt32Array()
		var N := 11
		var profil := [[0.62, -0.25], [0.5, 0.06], [0.4, 0.24], [0.37, 0.46]]
		for j in profil.size():
			for k in N + 1:
				var t := TAU * k / N
				var r: float = profil[j][0] * (1.0 + 0.09 * sin(t * 4.0 + 0.5) * (1.0 - j * 0.28))
				v.append(Vector3(sin(t) * r, profil[j][1] + 0.03 * sin(t * 3.0) * (1.0 if j == 3 else 0.0), cos(t) * r))
				n.append(Vector3(sin(t), 0.35, cos(t)).normalized())
				u.append(Vector2(k * 2.0 / N, -float(profil[j][1]) * 0.8))
				s.append(Vector2.ZERO)
				c.append(Color(0.75, 0.75, 0.75, 2 * 16.0 / 255.0))
				if j > 0 and k > 0:
					var b := j * (N + 1) + k
					i.append_array([b - 1, b, b - N - 2, b, b - N - 1, b - N - 2])
		for anneau in [[1.0, Color("a5794a")], [0.8, Color("d8b07a")], [0.45, Color("c29660")], [0.0, Color("e0bd88")]]:
			var b0 := v.size()
			for k in N + 1:
				var p := v[3 * (N + 1) + k]
				v.append(Vector3(p.x * anneau[0], p.y + 0.004, p.z * anneau[0]))
				n.append(Vector3.UP)
				u.append(Vector2.ZERO)
				s.append(Vector2.ZERO)
				c.append(Color(anneau[1], 0.0))
				if anneau[0] < 1.0 and k > 0:
					i.append_array([b0 + k - 1, b0 + k, b0 + k - N - 2, b0 + k, b0 + k - N - 1, b0 + k - N - 2])
		_souche = _surface(v, n, u, s, c, i)
	return _souche


## Des baies rouges à la surface du buisson.
static func baies() -> ArrayMesh:
	if _baies == null:
		var a := Nature.tableaux("Bush_Common", 0)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ps: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var pc: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var u := PackedVector2Array()
		var s := PackedVector2Array()
		var c := PackedColorArray()
		var i := PackedInt32Array()
		var pris: Array[Vector3] = []
		for q in range(0, 4000):
			var k := (q * 397) % pv.size()
			if pris.size() >= 26:
				break
			if pc[k].r < 0.5 or pv[k].y < 0.35 or pris.any(func(x): return x.distance_to(pv[k]) < 0.24):
				continue
			pris.append(pv[k])
			var r := 0.045 + 0.012 * (q % 3)
			for p in 2:                            # par deux, côte à côte
				var o := pv[k] + pn[k] * 0.02 + Vector3(0.07 * p, -0.03 * p, 0.03 * p)
				var b := v.size()
				for d in [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN]:
					v.append(o + d * r)
					n.append(d)
					u.append(Vector2.ZERO)
					s.append(ps[k])
					c.append(Color(0.78, 0.07, 0.13, 0.0))
				for t in [[0, 2, 1], [0, 3, 2], [0, 4, 3], [0, 1, 4], [5, 1, 2], [5, 2, 3], [5, 3, 4], [5, 4, 1]]:
					i.append_array([b + t[0], b + t[2], b + t[1]])
		_baies = _surface(v, n, u, s, c, i)
	return _baies
