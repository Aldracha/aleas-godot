class_name ApercuPerso
extends SubViewportContainer
## Aperçu 3D d'un personnage (fiche K, création) : on le fait tourner en glissant la souris ; molette pour s'approcher.

var perso: Personnage
var _vue: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _angle := 0.45
var _dist := 3.8
var _toise := false            # création : cadre fixe et règle graduée, pour juger de la taille
var _repere: Node3D
var _trait: MeshInstance3D
var _mesure: Label3D
var _vise := 0.5               # hauteur visée, en part de la taille du personnage
var _glisse := false
var _auto := true              # il tourne doucement tant qu'on n'y touche pas


func _init(taille := Vector2i(230, 330)) -> void:
	custom_minimum_size = taille
	stretch = true
	_vue = SubViewport.new()
	_vue.size = taille
	_vue.own_world_3d = true
	_vue.transparent_bg = true
	_vue.msaa_3d = Viewport.MSAA_4X
	add_child(_vue)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cfd6e6")
	e.ambient_light_energy = 0.4
	env.environment = e
	_vue.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.7, 0.5, 0)
	sol.light_energy = 0.9
	_vue.add_child(sol)
	_cam = Camera3D.new()
	_cam.fov = 38
	_vue.add_child(_cam)
	_pivot = Node3D.new()
	_vue.add_child(_pivot)
	var socle := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.7
	cyl.height = 0.08
	socle.mesh = cyl
	socle.position.y = -0.04
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("5b5146")
	socle.material_override = m
	_vue.add_child(socle)
	tooltip_text = "Glisser : tourner · molette : approcher"


func montrer(p: Personnage) -> void:
	if perso:
		perso.queue_free()
	perso = p
	perso.calme = 0.9                  # la toise mesure un corps bien droit
	if perso.etiquette != null:
		perso.etiquette.visible = false
	_pivot.add_child(perso)


## De face ; en gros plan pour choisir une coupe ou une barbe.
func de_face(gros_plan := false) -> void:
	_auto = false
	_angle = 0.4
	_dist = 2.5 if gros_plan else 3.8
	_vise = 0.74 if gros_plan else 0.5


## Réglage du visage : on vient tout près, la toise s'efface.
func portrait(oui: bool) -> void:
	_auto = false
	_dist = 1.05 if oui else 4.5
	_angle = 0.35 if oui else 0.3
	if _repere:
		_repere.visible = not oui


## Création : la caméra ne suit plus la taille du personnage. À côté de lui, une toise graduée et une silhouette de
## 1,75 m ; un trait suit le sommet de son crâne.
func toiser() -> void:
	_toise = true
	_auto = false
	_angle = 0.3
	_dist = 4.5
	if _repere:
		_repere.queue_free()
	_repere = Node3D.new()
	_vue.add_child(_repere)
	_barre(Vector3(0.06, 2.3, 0.04), Vector3(-0.78, 1.15, -0.1), Color("8a6a44"))
	for k in range(0, 24):
		var long := k % 5 == 0
		_barre(Vector3(0.16 if long else 0.09, 0.012, 0.05), Vector3(-0.74 if long else -0.76, k * 0.1, -0.09), Color("f0e4c4"))
		if k in [10, 15, 20]:
			_texte("%d,%d0 m" % [k / 10, k % 10], Vector3(-0.98, k * 0.1, -0.08), Color(1, 1, 1, 0.75))
	_trait = _barre(Vector3(1.0, 0.012, 0.012), Vector3(-0.3, 1.7, -0.08), Color("f0c050"))
	_mesure = _texte("", Vector3(-0.5, 1.8, 0.1), Color("f0c050"))
	_mesure.font_size = 40
	var temoin := Personnage.creer("voyageur", "")
	temoin.etiquette.visible = false
	temoin.changer_skin(Apparence.encoder(Apparence.defaut().merged({"taille": 175}, true)))
	temoin.position = Vector3(0.78, 0, -0.5)
	var ombre := StandardMaterial3D.new()
	ombre.albedo_color = Color(0.36, 0.38, 0.44)
	ombre.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in temoin.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = ombre
	temoin.process_mode = Node.PROCESS_MODE_DISABLED
	_repere.add_child(temoin)
	_texte("1,75 m", Vector3(0.78, 1.86, -0.5), Color(1, 1, 1, 0.6))


func _barre(taille: Vector3, ou: Vector3, couleur: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = taille
	mi.mesh = b
	mi.position = ou
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	mi.material_override = m
	_repere.add_child(mi)
	return mi


func _texte(t: String, ou: Vector3, couleur: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.position = ou
	l.pixel_size = 0.0032
	l.font_size = 30
	l.outline_size = 6
	l.modulate = couleur
	_repere.add_child(l)
	return l


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _auto:
		_angle += delta * 0.35
	_pivot.rotation.y = _angle
	var h := perso.hauteur() if perso else 1.85
	if _toise:
		_trait.position.y = h
		_mesure.position.y = h + 0.08
		var cm := roundi(h * 100.0)
		_mesure.text = "%d,%02d m" % [cm / 100, cm % 100]
		var pres := clampf(inverse_lerp(4.5, 1.5, _dist), 0.0, 1.0)          # en s'approchant, on vise le visage
		var y := lerpf(1.1, h * 0.915, pres)
		_cam.look_at_from_position(Vector3(-0.1 * (1.0 - pres), y + 0.12 * (1.0 - pres), _dist), Vector3(-0.1 * (1.0 - pres), y, 0))
		return
	_cam.position = Vector3(0, h * (_vise + 0.12), _dist * h / 1.85)
	_cam.look_at_from_position(_cam.position, Vector3(0, h * _vise, 0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_glisse = e.pressed
			_auto = false
			accept_event()
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_dist = clampf(_dist * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.9, 4.5 if _toise else 6.0)
			accept_event()
	elif e is InputEventMouseMotion and _glisse:
		_angle += e.relative.x * 0.012
		accept_event()
