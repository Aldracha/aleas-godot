class_name Reflet
extends Node
## Le reflet du paysage dans l'eau (réflexion plane) : une deuxième caméra, en miroir sous la surface, prend une image plus petite que
## l'eau affiche à l'envers. Elle redessine le paysage : elle ne travaille donc que si de l'eau est à l'écran et assez proche.
##
## Le miroir ne voit ni l'eau elle-même ni l'herbe (COUCHE_CACHEE), et le sol sous l'eau y est remonté à la surface (SolRendu), sinon
## le lit de la rivière boucherait la vue.

const COUCHE_CACHEE := 1 << 17          # ce que le miroir ne montre pas
const PORTEE := 150.0                   # au-delà, le ciel suffit
const CASE := 16

var visuel: MondeVisuel
var vue: SubViewport
var oeil: Camera3D
var air: Environment
var _eaux := PackedVector3Array()       # le centre des carrés où il y a de l'eau
var _t := 0.0
var _actif := false


func _init(v: MondeVisuel) -> void:
	visuel = v
	name = "Reflet"


func _ready() -> void:
	var m := visuel.monde
	for z in range(CASE / 2, m.taille, CASE):
		for x in range(CASE / 2, m.taille, CASE):
			for k in [Vector2i(0, 0), Vector2i(-5, -5), Vector2i(5, -5), Vector2i(-5, 5), Vector2i(5, 5)]:
				if m.hauteurs[(z + k.y) * m.taille + x + k.x] < m.niveau_eau - 0.1:
					_eaux.append(Vector3(x, m.niveau_eau, z))
					break


func _fabriquer() -> void:
	vue = SubViewport.new()
	vue.use_hdr_2d = true                  # l'image garde la pleine lumière : l'eau l'éclaire et la ternit ensuite elle-même
	vue.handle_input_locally = false
	vue.gui_disable_input = true
	vue.positional_shadow_atlas_size = 0
	vue.mesh_lod_threshold = 5.0
	vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vue)
	oeil = Camera3D.new()
	oeil.cull_mask = 0xFFFFF & ~COUCHE_CACHEE
	air = Environment.new()
	oeil.environment = air
	vue.add_child(oeil)
	oeil.current = true
	visuel.eau.material_override.set_shader_parameter("reflet", vue.get_texture())


func _process(delta: float) -> void:
	if not Rendu.avance():
		set_process(false)
		return
	var cam := get_viewport().get_camera_3d()
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		var oui := Rendu.niveau >= Rendu.BEAU and cam != null and visuel.eau.is_visible_in_tree() and not visuel.sous_terre and _eau_en_vue(cam)
		if oui and vue == null:
			_fabriquer()
		if oui != _actif:
			_actif = oui
			vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS if oui else SubViewport.UPDATE_DISABLED
			visuel.eau.material_override.set_shader_parameter("miroir", 1.0 if oui else 0.0)
	if not _actif or cam == null:
		return
	var h := visuel.eau.global_position.y
	if cam.global_position.y < h + 0.02:                     # l'œil est sous l'eau
		return
	var s := Vector2i(get_viewport().get_visible_rect().size * (0.7 if Rendu.niveau == Rendu.TRES_BEAU else 0.45)).max(Vector2i(64, 64))
	if vue.size != s:
		vue.size = s
	var c := cam.global_transform
	var r := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	oeil.global_transform = Transform3D(Basis(r.call(c.basis.x), -r.call(c.basis.y), r.call(c.basis.z)), Vector3(c.origin.x, 2.0 * h - c.origin.y, c.origin.z))
	oeil.projection = cam.projection
	oeil.fov = cam.fov
	oeil.size = cam.size
	oeil.keep_aspect = cam.keep_aspect
	oeil.near = cam.near
	oeil.far = minf(cam.far, 420.0 if Rendu.niveau == Rendu.BEAU else 900.0)
	var e := visuel.environnement
	for p in ["background_mode", "background_color", "sky", "ambient_light_source", "ambient_light_color", "ambient_light_energy", "ambient_light_sky_contribution", "fog_enabled", "fog_light_color", "fog_density",
			"fog_sky_affect", "fog_aerial_perspective", "fog_sun_scatter"]:
		if air.get(p) != e.get(p):
			air.set(p, e.get(p))


func _eau_en_vue(cam: Camera3D) -> bool:
	var o := cam.global_position
	var plans := cam.get_frustum()
	for p in _eaux:
		if Vector2(p.x - o.x, p.z - o.z).length_squared() > PORTEE * PORTEE:
			continue
		var dedans := true
		for k in plans.size():
			if k != 1 and plans[k].distance_to(p) > CASE * 0.75:
				dedans = false
				break
		if dedans:
			return true
	return false
