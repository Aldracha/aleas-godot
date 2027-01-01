class_name Ambiance
extends Node3D
## Ce qui flotte dans l'air : fumée des cheminées, feuilles qui tombent, poussières dans le soleil, lucioles des nuits d'été,
## gouttes qui éclatent au sol. Tout reste autour de la caméra, et se tait quand le niveau de graphismes est « Léger »
## (sauf la fumée, trois cheminées au plus).

const LOIN_FUMEE := 130.0

var visuel: MondeVisuel
var cheminees := {}                    # id de bâtiment -> sortie du conduit, dans le monde
var _fumees: Array[CPUParticles3D] = []
var _a_qui := []                       # cheminée de chaque fumée
var feuilles: CPUParticles3D
var poussieres: CPUParticles3D
var lucioles: CPUParticles3D
var eclats: MultiMeshInstance3D
var _arbres := {}                      # Vector2i (carrés de 16 m) -> nombre de feuillus
var _t := 0.0
var heure := 12.0
var jour := 1.0
var saison := "ete"


func _init(v: MondeVisuel) -> void:
	visuel = v
	name = "Ambiance"


static func matiere(nom: String, reglages := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://rendu/%s.gdshader" % nom)
	for k in reglages:
		m.set_shader_parameter(k, reglages[k])
	return m


## Un nuage de particules, avec ce qui change d'habitude.
static func nuage(n: int, vie: float, mat: Material, taille: float, reglages := {}) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = vie
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE * taille
	q.material = mat
	p.mesh = q
	for k in reglages:
		p.set(k, reglages[k])
	return p


static func degrade(l: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(l.map(func(x): return x[0]))
	g.colors = PackedColorArray(l.map(func(x): return x[1]))
	return g


static func courbe(l: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p in l:
		c.add_point(Vector2(p[0], p[1]))
	return c


## Un feu de camp : langues de feu, braises qui montent, filet de fumée.
static func feu(n: Node3D) -> void:
	var f := nuage(20, 0.75, matiere("etincelle", {"trouble": 1.0, "force": 1.5}), 0.42, {"direction": Vector3.UP, "spread": 10.0, "initial_velocity_min": 0.7, "initial_velocity_max": 1.3, "gravity": Vector3(0, 0.8, 0),
		"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.13, "angle_max": 360.0, "scale_amount_min": 0.6, "scale_amount_max": 1.0, "scale_amount_curve": courbe([[0, 0.7], [0.3, 1.0], [1, 0.25]]),
		"color_ramp": degrade([[0.0, Color(1.0, 0.75, 0.28, 0.9)], [0.45, Color(1.0, 0.38, 0.08, 0.7)], [1.0, Color(0.6, 0.08, 0.01, 0.0)]]), "visibility_range_end": 90.0})
	f.position = Vector3(0, 0.22, 0)
	n.add_child(f)
	var b := nuage(9, 1.9, matiere("etincelle", {"force": 4.0}), 0.035, {"direction": Vector3.UP, "spread": 28.0, "initial_velocity_min": 0.6, "initial_velocity_max": 1.5, "gravity": Vector3(0.12, 0.25, 0.05),
		"emission_shape": CPUParticles3D.EMISSION_SHAPE_SPHERE, "emission_sphere_radius": 0.16, "lifetime_randomness": 0.6, "color_ramp": degrade([[0.0, Color(1.0, 0.6, 0.2)], [0.7, Color(1.0, 0.25, 0.05)], [1.0, Color(0.4, 0.05, 0.0, 0.0)]]),
		"visibility_range_end": 35.0})
	b.position = Vector3(0, 0.35, 0)
	n.add_child(b)
	var s := nuage(12, 4.2, matiere("particule", {"trouble": 1.0}), 0.9, {"direction": Vector3.UP, "spread": 8.0, "initial_velocity_min": 0.5, "initial_velocity_max": 0.8, "gravity": Vector3(0.10, 0.06, 0.05), "angle_max": 360.0,
		"angular_velocity_min": -18.0, "angular_velocity_max": 18.0, "scale_amount_curve": courbe([[0, 0.25], [1, 1.5]]), "color_ramp": degrade([[0.0, Color(0.5, 0.48, 0.46, 0.0)], [0.15, Color(0.55, 0.53, 0.52, 0.20)], [1.0, Color(0.7, 0.7, 0.72, 0.0)]]),
		"visibility_range_end": 90.0})
	s.position = Vector3(0, 0.9, 0)
	n.add_child(s)


func _ready() -> void:
	for r in visuel.monde.ressources:
		if str(r[1]) == "chene":
			var c := Vector2i(int(float(r[2]) / 16.0), int(float(r[3]) / 16.0))
			_arbres[c] = int(_arbres.get(c, 0)) + 1
	feuilles = nuage(26, 7.0, matiere("particule", {"feuille": 1.0}), 0.10, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(16, 1.5, 16), "direction": Vector3.DOWN, "spread": 20.0,
		"initial_velocity_min": 0.2, "initial_velocity_max": 0.5, "gravity": Vector3(0.22, -0.16, 0.12), "angle_max": 360.0, "angular_velocity_min": -120.0, "angular_velocity_max": 120.0, "scale_amount_min": 0.7, "scale_amount_max": 1.3})
	poussieres = nuage(90, 9.0, matiere("poussiere"), 0.022, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(7, 2.4, 7), "direction": Vector3(1, 0.3, 0.5), "spread": 180.0, "initial_velocity_min": 0.02,
		"initial_velocity_max": 0.12, "gravity": Vector3(0.012, 0.004, 0.01), "color_ramp": degrade([[0.0, Color(1, 1, 1, 0)], [0.2, Color.WHITE], [0.8, Color.WHITE], [1.0, Color(1, 1, 1, 0)]])})
	lucioles = nuage(34, 8.0, matiere("etincelle", {"force": 3.0, "clignote": 1.0}), 0.07, {"emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(14, 1.0, 14), "direction": Vector3.UP, "spread": 180.0,
		"initial_velocity_min": 0.08, "initial_velocity_max": 0.3, "gravity": Vector3.ZERO, "color": Color(0.75, 1.0, 0.3), "color_ramp": degrade([[0.0, Color(1, 1, 1, 0)], [0.2, Color.WHITE], [0.8, Color.WHITE], [1.0, Color(1, 1, 1, 0)]])})
	for p in [feuilles, poussieres, lucioles]:
		p.emitting = false
		p.visible = false
		add_child(p)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = matiere("eclaboussure", {"hauteurs": visuel.carte_hauteurs, "taille": float(visuel.monde.taille), "niveau": visuel.monde.niveau_eau - 0.05})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 420
	eclats = MultiMeshInstance3D.new()
	eclats.multimesh = mm
	eclats.custom_aabb = AABB(Vector3(-10000, -1000, -10000), Vector3(20000, 3000, 20000))
	eclats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eclats.layers = Reflet.COUCHE_CACHEE
	eclats.visible = false
	add_child(eclats)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var o := cam.global_position
	var devant := -cam.global_basis.z
	feuilles.global_position = o + Vector3(devant.x * 7.0, 5.5, devant.z * 7.0)
	poussieres.global_position = o + devant * 5.0
	lucioles.global_position = Vector3(o.x + devant.x * 9.0, visuel.monde.hauteur(o.x, o.z) + 1.1, o.z + devant.z * 9.0)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var beau := Rendu.niveau >= Rendu.BEAU
	var pluie := visuel._mouille_voulu > 0.5
	var dedans := visuel.herbe.dans_batiment(o.x, o.z)
	eclats.visible = beau and pluie and not dedans
	var sol := visuel.monde.hauteur(o.x, o.z)
	var pres := o.y - sol < 14.0                          # vue d'en haut (mode créatif), rien de tout cela ne se verrait
	_montrer(poussieres, beau and pres and not pluie and jour > 0.45 and visuel._couvert < 0.7)
	var c := Vector2i(int(o.x / 16.0), int(o.z / 16.0))
	var arbres := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			arbres += int(_arbres.get(c + Vector2i(dx, dz), 0))
	var combien := 26 if saison == "automne" else 6
	if feuilles.amount != combien:
		feuilles.amount = combien
	_montrer(feuilles, beau and pres and not dedans and arbres >= 2 and saison != "hiver")
	_montrer(lucioles, beau and pres and not dedans and not pluie and jour < 0.12 and saison in ["ete", "printemps"] and visuel.pre_en(o.x, o.z))
	_fumer(o)


static func _montrer(p: CPUParticles3D, oui: bool) -> void:
	if p.emitting != oui:
		p.emitting = oui
		if oui:
			p.visible = true
	elif not oui and p.visible and not p.emitting:
		p.visible = false


## Les cheminées les plus proches fument ; l'été en plein jour, seulement celles où l'on cuisine.
func _fumer(o: Vector3) -> void:
	var n: int = [3, 7, 12][clampi(Rendu.niveau, 0, 2)]
	while _fumees.size() < n:
		var f := nuage(20, 7.5, matiere("particule", {"trouble": 1.0}), 1.5, {"direction": Vector3.UP, "spread": 7.0, "initial_velocity_min": 0.55, "initial_velocity_max": 0.9, "gravity": Vector3(0.11, 0.02, 0.06), "angle_max": 360.0,
			"angular_velocity_min": -14.0, "angular_velocity_max": 14.0, "scale_amount_curve": courbe([[0, 0.28], [1, 2.2]]),
			"color_ramp": degrade([[0.0, Color(0.62, 0.61, 0.60, 0.0)], [0.08, Color(0.60, 0.59, 0.58, 0.27)], [0.5, Color(0.66, 0.66, 0.68, 0.12)], [1.0, Color(0.8, 0.8, 0.82, 0.0)]]), "preprocess": 6.0})
		f.emitting = false
		f.visible = false
		add_child(f)
		_fumees.append(f)
		_a_qui.append(null)
	var froid := saison in ["automne", "hiver"] or heure < 8.5 or (heure > 11.2 and heure < 13.5) or heure > 18.0
	var l := []
	for id in cheminees:
		var p: Vector3 = cheminees[id]
		var d := p.distance_squared_to(o)
		if d < LOIN_FUMEE * LOIN_FUMEE and absi(hash(id)) % 10 < (8 if froid else 3):
			l.append([d, id])
	l.sort_custom(func(a, b): return a[0] < b[0])
	l = l.slice(0, n).map(func(x): return x[1])
	for k in _fumees.size():
		if _a_qui[k] != null and not _a_qui[k] in l:
			_a_qui[k] = null
			_fumees[k].emitting = false
			_fumees[k].visible = false
	for id in l:
		if id in _a_qui:
			continue
		var k := _a_qui.find(null)
		if k < 0:
			break
		_a_qui[k] = id
		_fumees[k].global_position = cheminees[id]
		_fumees[k].visible = true
		_fumees[k].restart()
