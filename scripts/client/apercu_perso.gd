class_name ApercuPerso
extends SubViewportContainer
## Aperçu 3D d'un personnage (fiche K, création) : on le fait tourner en glissant la souris ; molette pour s'approcher.

var perso: Personnage
var _vue: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _angle := 0.45
var _dist := 3.8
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
	e.ambient_light_energy = 0.55
	env.environment = e
	_vue.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.7, 0.5, 0)
	sol.light_energy = 1.15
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
	if perso.etiquette != null:
		perso.etiquette.visible = false
	_pivot.add_child(perso)


## De face ; en gros plan pour choisir une coupe ou une barbe.
func de_face(gros_plan := false) -> void:
	_auto = false
	_angle = 0.4
	_dist = 2.5 if gros_plan else 3.8
	_vise = 0.74 if gros_plan else 0.5


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _auto:
		_angle += delta * 0.35
	_pivot.rotation.y = _angle
	var h := perso.hauteur() if perso else 1.85
	_cam.position = Vector3(0, h * (_vise + 0.12), _dist * h / 1.85)
	_cam.look_at_from_position(_cam.position, Vector3(0, h * _vise, 0))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_glisse = e.pressed
			_auto = false
			accept_event()
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_dist = clampf(_dist * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 1.4, 6.0)
			accept_event()
	elif e is InputEventMouseMotion and _glisse:
		_angle += e.relative.x * 0.012
		accept_event()
