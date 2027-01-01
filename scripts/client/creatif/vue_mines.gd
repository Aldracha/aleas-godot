class_name VueMines
extends Node3D
## Les mines qu'on voit : dehors, les bouches ; dessous, les galeries creusées (Mines). On ne recreuse que les réseaux qui ont changé,
## et seulement quand on regarde sous terre.

const PLAFOND := 4                       # couche de la voûte : elle n'arrête que le promeneur
const TEINTES := {"fer": Color("7d695d"), "cuivre": Color("71806c"), "etain": Color("777a84"), "argent": Color("7b8298"), "sombre": Color("55504e"), "claire": Color("b3a68c")}

var vue: VueCreation
var galeries := {}                       # numéro -> élément
var entrees := {}                        # numéro -> élément
var dedans := Node3D.new()
var atelier := true                      # vue d'en haut, pour dessiner : ni voûte ni nuit
var y_travail := 0.0                     # la profondeur où l'on dessine, quand on vise la roche
var reseaux := []                        # [{m: [morceaux], T: trame}]
var _faits := {}                         # empreinte -> {n: Node3D, T}
var _sale := true
var _fantome: MeshInstance3D
static var _mat: ShaderMaterial
static var _noms_teintes := {}


func _init(v: VueCreation) -> void:
	vue = v
	name = "Mines"
	add_child(dedans)
	dedans.visible = false


static func materiau(roche: String) -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://rendu/mine.gdshader")
		_mat.set_shader_parameter("roche", load("res://monde/textures/roche.png"))
		_mat.set_shader_parameter("terre", load("res://monde/textures/terre.png"))
		if ResourceLoader.exists("res://monde/textures/roche_relief.png"):
			_mat.set_shader_parameter("relief", load("res://monde/textures/roche_relief.png"))
	if not _noms_teintes.has(roche):
		var m: ShaderMaterial = _mat.duplicate()
		m.set_shader_parameter("teinte", TEINTES.get(roche, TEINTES.fer))
		_noms_teintes[roche] = m
	return _noms_teintes[roche]


func galerie(id: int, e: Dictionary) -> void:
	if e.is_empty():
		galeries.erase(id)
	else:
		galeries[id] = e
	_sale = true


## La bouche, dehors. Rend le nœud à poser.
func entree(id: int, e: Dictionary) -> Node3D:
	_sale = true
	if e.is_empty():
		entrees.erase(id)
		return null
	entrees[id] = e
	var n := Node3D.new()
	var b := Mines.bouche(e)
	var u := Mines.dir(e)
	var g := {"nom": Mines.nom(e), "x": b.x, "z": b.y, "u": u, "y1": seuil(e), "larg": float(e.get("larg", 3.0)), "couleur": TEINTES.get(str(e.get("roche", "fer")), TEINTES.fer).darkened(0.12)}
	GrottesVisuel.dessiner_bouche(n, g, vue.monde)
	return n


func seuil(e: Dictionary) -> float:
	return Mines.seuil(e, vue.relief.sol_brut) + 0.06


## Passer sous terre, ou ressortir. p_atelier : d'en haut, pour dessiner ; sinon à pied.
func montrer(sous: bool, p_atelier: bool) -> void:
	atelier = p_atelier
	dedans.visible = sous
	for k in _faits:
		_faits[k].voute.visible = not atelier
		for x in _faits[k].jours:
			x.visible = not atelier
	materiau("fer")
	for r in TEINTES:
		materiau(r).set_shader_parameter("atelier", 1.0 if atelier else 0.0)
	if sous:
		refaire()
	if sous and atelier and _fantome == null:
		_fantome = MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = Vector2.ONE * vue.monde.taille
		p.subdivide_width = 255
		p.subdivide_depth = 255
		_fantome.mesh = p
		_fantome.position = Vector3(vue.monde.taille * 0.5, 0, vue.monde.taille * 0.5)
		_fantome.custom_aabb = AABB(Vector3(-600, -100, -600), Vector3(1200, 500, 1200))
		_fantome.material_override = Ambiance.matiere("fantome_relief", {"hauteurs": vue.visuel.carte_hauteurs, "taille": float(vue.monde.taille), "mer": vue.monde.niveau_eau})
		_fantome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_fantome)
	if _fantome:
		_fantome.visible = sous and atelier
	for b in dedans.find_children("*", "StaticBody3D", true, false):
		b.collision_layer = int(b.get_meta("couche")) if sous else 0


func _process(_d: float) -> void:
	if _sale and vue.sous:
		refaire()


## Recreuse les réseaux qui ont changé.
func refaire() -> void:
	if not _sale:
		return
	_sale = false
	var l := []
	for id in galeries:
		if (galeries[id].points as Array).size() > 1:
			l.append(Mines.morceau(id, galeries[id]))
	for id in entrees:
		l.append(Mines.descente(id, entrees[id], seuil(entrees[id])))
	reseaux.clear()
	var gardes := {}
	for g in Mines.reseaux(l):
		g.sort_custom(func(a, b): return a.id < b.id)
		var s := []
		for m in g:
			s.append_array([m.l, m.y, m.demi, m.haut, m.mur, m.brut, m.salle, m.e.get("roche", ""), Mines.option(m.e, "etais"), Mines.option(m.e, "lanternes"), Mines.option(m.e, "rails")])
		var k := hash(s)
		if not _faits.has(k):
			_faits[k] = _faire(g)
		gardes[k] = true
		reseaux.append({"m": g, "T": _faits[k].T, "marche": Mines.marche(g)})
	for k in _faits.keys():
		if not gardes.has(k):
			_faits[k].n.queue_free()
			_faits.erase(k)


static func roche_de(g: Array) -> String:
	for m in g:
		if m.has("bouche"):
			return str(m.e.get("roche", "fer"))
	for m in g:
		if str(m.e.get("roche", "")) != "":
			return str(m.e.roche)
	return "fer"


func _faire(g: Array) -> Dictionary:
	var n := Node3D.new()
	dedans.add_child(n)
	var R := Mines.creuser(g)
	var mat := materiau(roche_de(g))
	var sol := Vignettes._mi(R.sol, mat)
	n.add_child(sol)
	var voute := Vignettes._mi(R.voute, mat)
	voute.visible = not atelier
	n.add_child(voute)
	_corps(n, R.sol, VueCreation.PLEIN)
	_corps(n, R.voute, PLAFOND)
	var jours := []
	for m in g:
		var q := Mines.garnir(m, R.trame)
		if q[0] and q[0].get_surface_count() > 0:
			n.add_child(Vignettes._mi(q[0], Kits.materiau()))
		for t: Transform3D in q[1]:
			_lanterne(n, t)
		if m.has("bouche"):
			jours.append(_jour(n, m))
	return {"n": n, "T": R.trame, "voute": voute, "jours": jours}


func _corps(n: Node3D, m: Mesh, couche: int) -> void:
	if m == null:
		return
	var b := StaticBody3D.new()
	b.collision_layer = couche if vue.sous else 0
	b.collision_mask = 0
	b.set_meta("id", 0)
	b.set_meta("couche", couche)
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(m.get_faces())
	var c := CollisionShape3D.new()
	c.shape = s
	b.add_child(c)
	n.add_child(b)


func _lanterne(n: Node3D, t: Transform3D) -> void:
	var c := Node3D.new()
	c.transform = t
	var m := FormesCreation.mesh("forme:lanterne_murale")
	if m:
		var mi := Vignettes._mi(m, FormesCreation.materiau("forme:lanterne_murale"))
		mi.layers = Flamme.COUCHE
		mi.position.y = -float(Donnees.lumieres.lumieres.get("lanterne_murale", {}).get("flamme", [0, 0, 0])[1])
		c.add_child(mi)
	var d: Dictionary = Donnees.lumieres.lumieres.get("lanterne_murale", {})
	var f := Flamme.creer(float(d.get("portee", 7.0)), 0.4)
	f.position = Vector3(float(d.get("flamme", [0, 0, 0.2])[0]), 0.0, float(d.get("flamme", [0, 0, 0.2])[2]))
	f.pied = 1.6
	c.add_child(f)
	n.add_child(c)


## Le jour au bout de la descente, et sa lueur.
func _jour(n: Node3D, m: Dictionary) -> Node3D:
	var u: Vector2 = m.u
	var b: Vector2 = m.bouche
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(m.demi * 2.0 + 0.9, 3.3)
	var mj := StandardMaterial3D.new()
	mj.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mj.albedo_color = Color("dfeaf2")
	mj.cull_mode = BaseMaterial3D.CULL_DISABLED
	mj.disable_fog = true
	q.material = mj
	mi.mesh = q
	mi.position = Vector3(b.x - u.x * 0.06, m.y1 + 1.55, b.y - u.y * 0.06)
	mi.rotation.y = atan2(u.x, u.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("cfe0f0")
	l.omni_range = 15.0
	l.light_energy = 1.6
	l.position = Vector3(b.x + u.x * 1.6, m.y1 + 1.7, b.y + u.y * 1.6)
	n.add_child(l)
	mi.visible = not atelier
	return mi


# ================================================================ viser, se renseigner
## La galerie ou l'entrée sous ce point, ou 0.
func en(q: Vector2) -> int:
	var mieux := 0
	var d := 0.5
	for id in galeries:
		if (galeries[id].points as Array).size() > 1:
			var x := Mines.distance(galeries[id], q)
			if x < d:
				d = x
				mieux = id
	for id in entrees:
		var v := q - Mines.bouche(entrees[id])
		var u := Mines.dir(entrees[id])
		if v.dot(u) > -0.5 and v.dot(u) < Mines.long(entrees[id]) and absf(v.dot(Vector2(-u.y, u.x))) < float(entrees[id].get("larg", 3.0)) * 0.5 and d > -0.3:
			mieux = id
	return mieux


## Où s'accroche un tracé : [point, hauteur du sol], ou [] — le milieu d'une galerie proche, le pied d'une descente.
func accroche(q: Vector2, portee := 1.8) -> Array:
	var res := []
	for id in entrees:
		var p := Mines.pied(entrees[id])
		if p.distance_to(q) < maxf(portee, 2.4):
			return [p, float(entrees[id].y)]
	for id in galeries:
		var e: Dictionary = galeries[id]
		if (e.points as Array).size() < 2:
			continue
		if Mines.salle(e):
			if Geometry2D.is_point_in_polygon(q, Mines.ligne(e)[0]):
				return [q, float(e.ys[0])]
			continue
		var L := Mines.ligne(e)
		var l: PackedVector2Array = L[0]
		for b in [0, l.size() - 1]:                            # un bout, d'abord
			if l[b].distance_to(q) < portee:
				return [l[b], L[1][b]]
		for k in l.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(q, l[k], l[k + 1])
			if c.distance_to(q) < portee:
				portee = c.distance_to(q)
				res = [c, lerpf(L[1][k], L[1][k + 1], l[k].distance_to(c) / maxf(0.01, l[k].distance_to(l[k + 1])))]
	return res


## Le réseau de cette galerie, ou {}.
func reseau(id: int) -> Dictionary:
	refaire()
	for r in reseaux:
		if r.m.any(func(m): return m.id == id):
			return r
	return {}


## Ce qui ne va pas avec cette galerie, ou "".
func souci(id: int) -> String:
	var r := reseau(id)
	if r.is_empty():
		return ""
	var m: Dictionary = r.m.filter(func(x): return x.id == id)[0]
	if float(r.marche) > 0.6:
		return "Deux galeries se touchent à des hauteurs différentes : %.1f m d'écart. Règle la hauteur d'un point." % r.marche
	for k in m.l.size() - 1:
		if absf(m.y[k + 1] - m.y[k]) / maxf(0.1, m.l[k].distance_to(m.l[k + 1])) > 0.75:
			return "Trop raide par endroits : on ne pourrait pas y marcher."
	if epaisseur(m) < 1.0:
		return "Trop près de la surface : elle perce le sol par endroits."
	if not r.m.any(func(x): return x.has("bouche")):
		return "Pas encore reliée à une entrée."
	return ""


## La roche la plus mince au-dessus d'un morceau.
func epaisseur(m: Dictionary) -> float:
	var d := INF
	for k in m.l.size():
		if not m.has("bouche") or k > 2:
			d = minf(d, vue.monde.hauteur(m.l[k].x, m.l[k].y) - m.y[k] - m.haut)
	return d


## Le promeneur franchit-il une bouche ? [dedans, hauteur du sol], ou [].
func passage(p: Vector3, sous: bool) -> Array:
	for id in entrees:
		var e: Dictionary = entrees[id]
		var u := Mines.dir(e)
		var v := Vector2(p.x, p.z) - Mines.bouche(e)
		var s := v.dot(u)
		if absf(v.dot(Vector2(-u.y, u.x))) > float(e.get("larg", 3.0)) * 0.5 + 0.2:
			continue
		var y1 := seuil(e)
		if not sous and s > 0.45 and s < 1.6 and absf(p.y - y1) < 2.0:
			return [true, lerpf(y1, float(e.y), s / Mines.long(e))]
		if sous and s < 0.15 and s > -1.5:
			return [false, y1]
	return []
