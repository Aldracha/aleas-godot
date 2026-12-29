class_name Flamme
extends Node3D
## Une flamme et sa lumière : torche en main, torche sur pied, lanterne, brasero, four, feu de camp. Toutes les flammes se
## voient ; seules les plus proches éclairent vraiment (MAX_ALLUMEES), pour que la version web reste fluide : Flamme.gerer.

const MAX_ALLUMEES := 8
const LOIN := 55.0

static var toutes: Array[Flamme] = []
static var _mat: Array = []

var force := 1.5
var s_entend := false               # feux et foyers : on les entend crépiter (Sons)
var portee := 8.0
var lumiere: OmniLight3D
var _q: MeshInstance3D
var _taille := 1.0
var _phase := randf() * 10.0


static func creer(p_portee := 8.0, taille := 1.0, avec_flamme := true) -> Flamme:
	var f := Flamme.new()
	f.portee = p_portee
	f._taille = taille
	f.lumiere = OmniLight3D.new()
	f.lumiere.light_color = Color(1.0, 0.66, 0.34)
	f.lumiere.omni_range = p_portee
	f.lumiere.omni_attenuation = 1.1
	f.lumiere.shadow_enabled = false
	f.lumiere.position.y = 0.25
	f.lumiere.visible = false
	f.add_child(f.lumiere)
	if avec_flamme:
		f._q = MeshInstance3D.new()
		f._q.mesh = _forme()
		f._q.scale = Vector3.ONE * taille
		f._q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(f._q)
	return f


## Deux langues de feu croisées, plus claires au cœur ; toujours visibles, même sans lumière du jour.
static func _forme() -> ArrayMesh:
	if not _mat.is_empty():
		return _mat[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [[0.085, 0.34, Color("ff7a1e")], [0.055, 0.22, Color("ffd25a")]]:
		for k in 7:
			var a := TAU * k / 7.0
			var b := TAU * (k + 1) / 7.0
			var r: float = x[0]
			var bas := Vector3(0, -0.03, 0)
			var ventre := 0.10
			st.set_color(x[2])
			for v in [bas, Vector3(cos(b) * r, ventre, sin(b) * r), Vector3(cos(a) * r, ventre, sin(a) * r)]:
				st.add_vertex(v)
			st.set_color((x[2] as Color).lerp(Color("ffb038"), 0.4))
			for v in [Vector3(cos(a) * r, ventre, sin(a) * r), Vector3(cos(b) * r, ventre, sin(b) * r), Vector3(0, x[1], 0)]:
				st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := st.commit()
	am.surface_set_material(0, m)
	_mat = [am]
	return am


func _enter_tree() -> void:
	toutes.append(self)


func _exit_tree() -> void:
	toutes.erase(self)


## Une fois par image : la flamme danse. Deux fois par seconde : les plus proches éclairent.
static var _t := 0.0


static var sous_terre := false       # dans une grotte, les yeux s'habituent : les flammes portent plus loin


static func gerer(oeil: Vector3, jour: float, delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		var pres := toutes.filter(func(f): return f.is_visible_in_tree() and f.global_position.distance_to(oeil) < LOIN)
		pres.sort_custom(func(a, b): return a.global_position.distance_squared_to(oeil) < b.global_position.distance_squared_to(oeil))
		for k in pres.size():
			pres[k].lumiere.visible = k < MAX_ALLUMEES
		for f in toutes:
			if not f in pres:
				f.lumiere.visible = false
	var t := Time.get_ticks_msec() / 1000.0
	for f in toutes:
		if not f.lumiere.visible:
			continue
		var v := sin(t * 11.0 + f._phase) * 0.10 + sin(t * 27.0 + f._phase * 3.0) * 0.07
		f.lumiere.light_energy = (f.force + v) * (2.6 if sous_terre else lerpf(1.7, 0.75, jour))
		f.lumiere.omni_range = f.portee * (1.9 if sous_terre else 1.0)
		if f._q:
			f._q.scale = Vector3(1.0 - v * 0.6, 1.0 + v * 1.4, 1.0 - v * 0.6) * f._taille
			f._q.rotation.y = t * 1.7 + f._phase


## Lanternes de la capitale : autour de la place et le long de la rue, là où aucun bâtiment ne gêne.
static func lanternes_ville(monde: Monde) -> Array:
	var c := Capitale.centre()
	var P: Dictionary = Donnees.capitale.porte
	var pe := Vector2(float(P.interieur[0]), float(P.interieur[1]))
	var murs := Capitale.batiments_ville(monde)
	var res := []
	var essais := []
	if Donnees.capitale.has("voies"):
		# une lanterne tous les 13 m, d'un côté puis de l'autre de chaque rue ; et autour de la place
		for q in Donnees.capitale.place:
			var p := Vector2(float(q[0]), float(q[1]))
			essais.append(p + (c - p).normalized() * 0.9)
		for v in Donnees.capitale.voies:
			var fait := 4.0
			var sg := 1.0
			for k in v.points.size() - 1:
				var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
				var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
				var t := (b - a).normalized()
				while fait < a.distance_to(b):
					essais.append(a + t * fait + Vector2(-t.y, t.x) * sg * (float(v.largeur) * 0.5 - 0.25))
					sg = -sg
					fait += 13.0
				fait -= a.distance_to(b)
		for p in essais:
			if Capitale.dedans(p) and p.distance_to(c) < float(Donnees.capitale.rayon) - 6.0 and not murs.any(func(b): return Batiments.distance(b, p.x, p.y) < 0.4) and not res.any(func(q): return q.distance_to(p) < 7.0):
				res.append(p)
		return res
	for k in 10:
		essais.append(c + Vector2.from_angle(TAU * (k + 0.5) / 10.0) * 14.2)
	var rue := (pe - c).normalized()
	var cote := Vector2(-rue.y, rue.x)
	var d := 20.0
	while d < c.distance_to(pe):
		for sg in [-1.0, 1.0]:
			essais.append(c + rue * d + cote * 3.2 * sg)
		d += 8.0
	for r in Donnees.capitale.rues:
		essais.append(Vector2(float(r[0]), float(r[1])) + (Vector2(float(r[0]), float(r[1])) - c).normalized() * 1.6)
	for p in essais:
		if murs.any(func(b): return Batiments.distance(b, p.x, p.y) < 0.7) or res.any(func(q): return q.distance_to(p) < 5.0):
			continue
		res.append(p)
	return res
