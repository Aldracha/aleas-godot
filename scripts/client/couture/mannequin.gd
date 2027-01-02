class_name Mannequin
extends SubViewportContainer
## Le mannequin de l'atelier de couture : le vêtement en cours, porté par un vrai personnage du jeu. On tourne en glissant, on
## s'approche à la molette, on monte ou descend au clic du milieu ; un clic sans bouger désigne un endroit du vêtement.

signal touche(ou: Dictionary, retirer: bool)        # {z, a, h, k} : zone, angle, hauteur, côté

static var _numero := 900000000
var genes := {}
var avec := "chemise"                                # ce qu'on porte avec : chemise, rien
var _vue: SubViewport
var _cam: Camera3D
var _perso: Personnage
var _angle := 0.35
var _haut := 0.95
var _dist := 3.4
var _voulu := [0.35, 0.95, 3.4]
var _appui := Vector2.INF
var _tourne := false
var _monte := false
var _patron := {}
var _sale := false
var _mes := []                                       # numéros provisoires en usage
var _anciens := []
var _code := ""


func _init() -> void:
	stretch = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vue = SubViewport.new()
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	add_child(_vue)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("2b2622")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfd6e6")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	_vue.add_child(env)
	for l in [[Vector3(-0.75, 0.55, 0), 0.95, true], [Vector3(-0.35, -2.4, 0), 0.40, false], [Vector3(-0.2, -0.9, 0), 0.22, false]]:
		var s := DirectionalLight3D.new()
		s.rotation = l[0]
		s.light_energy = l[1]
		s.shadow_enabled = l[2]
		s.directional_shadow_max_distance = 8.0
		_vue.add_child(s)
	var socle := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25
	cyl.bottom_radius = 1.3
	cyl.height = 0.06
	cyl.radial_segments = 48
	socle.mesh = cyl
	socle.position.y = -0.03
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("4a3b2c")
	m.roughness = 0.8
	socle.material_override = m
	_vue.add_child(socle)
	_cam = Camera3D.new()
	_cam.fov = 30
	_vue.add_child(_cam)


## De loin, de près : « tout », « buste », « bas », « dos ».
func cadrer(quoi: String) -> void:
	var t := (1.68 if genes.get("sexe", "m") == "f" else 1.8) * float(genes.get("taille", 176)) / (165.0 if genes.get("sexe", "m") == "f" else 176.0)
	match quoi:
		"tout": _voulu = [0.35, t * 0.53, 3.9]
		"buste": _voulu = [0.25, t * 0.74, 1.75]
		"bas": _voulu = [0.3, t * 0.28, 2.2]
		"dos": _voulu = [PI + 0.3, t * 0.53, 3.9]


func montrer(p: Dictionary) -> void:
	_patron = p
	_sale = true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var k := 1.0 - exp(-delta * 9.0)
	_angle = lerpf(_angle, _voulu[0], k)
	_haut = lerpf(_haut, _voulu[1], k)
	_dist = lerpf(_dist, _voulu[2], k)
	_cam.look_at_from_position(Vector3(sin(_angle) * _dist, _haut + _dist * 0.06, cos(_angle) * _dist), Vector3(0, _haut, 0))
	if (not _sale and _anciens.is_empty()) or calcule():     # un réglage à la fois : le suivant part quand celui-ci est fini
		return
	if _sale:
		_sale = false
		_refaire()
	else:
		var garde := CorpsAleas._cle(Apparence.decoder(_code))
		for c in _anciens:                                 # ce qui a servi aux réglages d'avant ne sert plus
			if CorpsAleas._cle(c[0]) != garde:             # (revenu au même vêtement : il sert encore)
				CorpsUniversel.oublier(c[0])
			for n in c[1]:
				Patrons.connus.erase(str(n))
		_anciens.clear()


## Les formes du réglage affiché sont-elles encore en train de se faire ?
func calcule() -> bool:
	return _code != "" and CorpsUniversel.en_calcul(Apparence.decoder(_code))


func _donner(p: Dictionary) -> int:
	_numero += 1
	Patrons.connus[str(_numero)] = p
	return _numero


func _refaire() -> void:
	if _patron.is_empty() or genes.is_empty():
		return
	if _code != "":
		_anciens.append([Apparence.decoder(_code), _mes])
	_mes = []
	var q := Patrons.valider(_patron)
	q["_e"] = true                                       # garde les formes, pour savoir où l'on clique
	var place := Patrons.place(q.genre)
	var mes := {place: _donner(q)}
	var tenue := {"pieds": "Item_Vet_Bottes"}
	if avec == "chemise":
		if place == "jambes":
			mes.torse = _donner(Patrons.valider({"genre": "haut", "f": {"encolure": "lacee", "prof": 0.35, "m_ampl": 0.35, "long": 0.0, "cintre": 0.6}, "tissus": [{"m": "lin"}]}))
		else:
			tenue.jambes = "Item_Vet_Braies"
	_mes = mes.values()
	_code = Apparence.encoder(genes, {"tenue": tenue, "mesure": mes, "gris": int(genes.get("gris", 0)), "calvitie": int(genes.get("calvitie", 0))})
	if _perso == null:
		_perso = Personnage.creer(_code, "")
		_perso.calme = 0.9
		_vue.add_child(_perso)
		_perso.etiquette.visible = false
	else:
		_perso.changer_skin(_code)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					_voulu[2] = clampf(_voulu[2] * (0.88 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), 0.55, 6.0)
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					_appui = e.position
					_tourne = true
				else:
					if _appui.is_finite() and _appui.distance_to(e.position) < 5.0:
						_designer(e.position, false)
					_tourne = false
					_appui = Vector2.INF
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_designer(e.position, true)
			MOUSE_BUTTON_MIDDLE:
				_monte = e.pressed
		accept_event()
	elif e is InputEventMouseMotion:
		if _tourne and (not _appui.is_finite() or _appui.distance_to(e.position) >= 5.0):
			_appui = Vector2.INF
			_voulu[0] -= e.relative.x * 0.011
			_voulu[1] = clampf(_voulu[1] + e.relative.y * 0.0016 * _voulu[2], 0.1, 2.0)
		elif _monte:
			_voulu[1] = clampf(_voulu[1] + e.relative.y * 0.0016 * _voulu[2], 0.1, 2.0)
		accept_event()


# ================================================================ où a-t-on cliqué ?
func _designer(pos: Vector2, retirer: bool) -> void:
	var r := viser(pos)
	if not r.is_empty():
		touche.emit(r, retirer)


## Le point du vêtement sous le curseur : {z, a, h, k}, ou {}.
func viser(pos: Vector2) -> Dictionary:
	if _perso == null:
		return {}
	var l := _perso.find_children("*", "Skeleton3D", true, false)
	if l.is_empty():
		return {}
	var sk := l[0] as Skeleton3D
	var f: Dictionary = sk.get_meta("formes", {})
	if not f.has("decoupe"):
		return {}
	var o := _cam.project_ray_origin(pos)
	var d := _cam.project_ray_normal(pos)
	var M := []
	for i in sk.get_bone_count():
		M.append(sk.global_transform * sk.get_bone_global_pose(i) * Transform3D(Basis(), -(f.joints[i] as Vector3)))
	var mieux := INF
	var res := {}
	for pc in f.decoupe:
		var q: ToileCorps.Piece = pc.p
		var v := PackedVector3Array()
		v.resize(q.p.size())
		for i in q.p.size():
			var s := Vector3.ZERO
			for k in 4:
				var w := q.w[i * 4 + k]
				if w > 0.0:
					s += (M[q.os[i * 4 + k]] as Transform3D) * q.p[i] * w
			v[i] = s
		for t in range(0, q.tri.size(), 3):
			var a := v[q.tri[t]]
			if (a - o).cross(d).length_squared() > 0.04:
				continue
			var x: Variant = Geometry3D.ray_intersects_triangle(o, d, a, v[q.tri[t + 1]], v[q.tri[t + 2]])
			if x == null:
				continue
			var e: float = (x - o).dot(d)
			if e > mieux:
				continue
			mieux = e
			var b := Geometry3D.get_triangle_barycentric_coords(x, a, v[q.tri[t + 1]], v[q.tri[t + 2]])
			var pa: Vector2 = pc.par[q.tri[t]]
			var pb: Vector2 = pc.par[q.tri[t + 1]]
			var pc_: Vector2 = pc.par[q.tri[t + 2]]
			if maxf(pa.x, maxf(pb.x, pc_.x)) - minf(pa.x, minf(pb.x, pc_.x)) > PI:
				if pa.x < 0.0: pa.x += TAU
				if pb.x < 0.0: pb.x += TAU
				if pc_.x < 0.0: pc_.x += TAU
			var u := pa * b.x + pb * b.y + pc_ * b.z
			res = {"z": str(pc.zone), "a": wrapf(u.x, -PI, PI), "h": clampf(u.y, 0.0, 1.0), "k": int(pc.get("cote", 1))}
	return res
