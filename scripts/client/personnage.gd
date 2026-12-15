class_name Personnage
extends Node3D
## Personnage « en blocs » habillé par une skin 64 x 64 au format Minecraft (dessinée par Arthy).
## Tête, corps, bras et jambes sont des pavés dont les faces piochent dans la skin ;
## les calques (capuche, veste) sont des pavés un peu plus grands, transparents là où la skin l'est.

const PX := 0.0575            # 1 pixel de skin = 5,75 cm (32 px de haut ≈ 1,84 m)
const ETAT_REPOS := 0
const ETAT_MARCHE := 1
const ETAT_COURSE := 2
const ETAT_ACTION := 3
const ETAT_ASSIS := 4

static var _cache_mesh := {}
static var _cache_mat := {}

var tete: Node3D
var corps: Node3D
var bras_d: Node3D
var bras_g: Node3D
var jambe_d: Node3D
var jambe_g: Node3D
var etiquette: Label3D
var bulle: Label3D
var etat := ETAT_REPOS
var _phase := 0.0
var _action_t := 0.0
var _bulle_t := 0.0
var _assis_f := 0.0


static func creer(skin: String, nom := "") -> Personnage:
	var p := Personnage.new()
	p._construire(skin, nom)
	return p


func _construire(skin: String, nom: String) -> void:
	var mat := _materiau(skin)
	# pivots : hanches à 12 px, épaules à 22 px, cou à 24 px ; le personnage regarde vers +Z
	jambe_d = _membre("jambe_d", mat, Vector3(-2, 12, 0), Vector3(0, -6, 0))
	jambe_g = _membre("jambe_g", mat, Vector3(2, 12, 0), Vector3(0, -6, 0))
	corps = _membre("corps", mat, Vector3(0, 12, 0), Vector3(0, 6, 0))
	tete = Node3D.new()
	tete.position = Vector3(0, 12, 0) * PX
	corps.add_child(tete)
	_boite_dans(tete, "tete", mat, Vector3(0, 4, 0))
	_boite_dans(tete, "capuche", mat, Vector3(0, 4, 0), 0.55)
	_boite_dans(corps.get_child(0), "veste", mat, Vector3.ZERO, 0.3, true)
	bras_d = Node3D.new()
	bras_d.position = Vector3(-6, 10, 0) * PX
	corps.add_child(bras_d)
	_boite_dans(bras_d, "bras_d", mat, Vector3(0, -4, 0))
	bras_g = Node3D.new()
	bras_g.position = Vector3(6, 10, 0) * PX
	corps.add_child(bras_g)
	_boite_dans(bras_g, "bras_g", mat, Vector3(0, -4, 0))

	etiquette = Label3D.new()
	etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiquette.position = Vector3(0, 2.25, 0)
	etiquette.pixel_size = 0.011
	etiquette.font_size = 36
	etiquette.outline_size = 10
	etiquette.no_depth_test = false
	etiquette.fixed_size = false
	etiquette.text = nom
	etiquette.visibility_range_end = 45.0
	add_child(etiquette)
	bulle = Label3D.new()
	bulle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bulle.position = Vector3(0, 2.7, 0)
	bulle.pixel_size = 0.009
	bulle.font_size = 32
	bulle.outline_size = 12
	bulle.modulate = Color("fff6d8")
	bulle.width = 520
	bulle.autowrap_mode = TextServer.AUTOWRAP_WORD
	bulle.visible = false
	add_child(bulle)


func _membre(nom: String, mat: Material, pivot: Vector3, centre: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pivot * PX
	add_child(n)
	_boite_dans(n, nom, mat, centre)
	return n


func _boite_dans(parent: Node3D, nom: String, mat: Material, centre: Vector3, gonfle := 0.0, enfant_direct := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(nom, gonfle)
	mi.material_override = mat
	mi.position = centre * PX
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if gonfle == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if enfant_direct:
		mi.position = Vector3.ZERO
	parent.add_child(mi)


# ---------------------------------------------------------------- géométrie
const BOITES := {
	"tete": [0, 0, 8, 8, 8], "capuche": [32, 0, 8, 8, 8],
	"corps": [16, 16, 8, 12, 4], "veste": [16, 32, 8, 12, 4],
	"bras_d": [40, 16, 4, 12, 4], "bras_g": [32, 48, 4, 12, 4],
	"jambe_d": [0, 16, 4, 12, 4], "jambe_g": [16, 48, 4, 12, 4],
}


static func _mesh(nom: String, gonfle: float) -> ArrayMesh:
	var cle := "%s_%s" % [nom, gonfle]
	if _cache_mesh.has(cle):
		return _cache_mesh[cle]
	var b: Array = BOITES[nom]
	var u: float = b[0]
	var v: float = b[1]
	var w: float = b[2]
	var h: float = b[3]
	var d: float = b[4]
	var hx := (w / 2.0 + gonfle) * PX
	var hy := (h / 2.0 + gonfle) * PX
	var hz := (d / 2.0 + gonfle) * PX
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# chaque face : 4 coins (haut-gauche, haut-droite, bas-droite, bas-gauche vus de l'extérieur) + rectangle UV
	var faces := [
		# face (+Z) : gauche de l'image = côté droit du personnage (-X)
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Rect2(u + d, v + d, w, h), Vector3.BACK],
		# dos (-Z)
		[Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Rect2(u + 2 * d + w, v + d, w, h), Vector3.FORWARD],
		# côté droit du personnage (-X)
		[Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz), Rect2(u, v + d, d, h), Vector3.LEFT],
		# côté gauche (+X)
		[Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Rect2(u + d + w, v + d, d, h), Vector3.RIGHT],
		# dessus (+Y) : bas de l'image du côté de la face
		[Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Rect2(u + d, v, w, d), Vector3.UP],
		# dessous (-Y)
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Rect2(u + d + w, v, w, d), Vector3.DOWN],
	]
	for f in faces:
		var r: Rect2 = f[4]
		var uv := [r.position / 64.0, Vector2(r.end.x, r.position.y) / 64.0, r.end / 64.0, Vector2(r.position.x, r.end.y) / 64.0]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(f[5])
			st.set_uv(uv[k])
			st.add_vertex(f[k])
	var m := st.commit()
	_cache_mesh[cle] = m
	return m


static func _materiau(skin: String) -> Material:
	if _cache_mat.has(skin):
		return _cache_mat[skin]
	var chemin := "res://personnages/skins/%s.png" % skin
	if not ResourceLoader.exists(chemin):
		chemin = "res://personnages/skins/voyageur.png"
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(chemin)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	_cache_mat[skin] = m
	return m


# ---------------------------------------------------------------- animation
func dire(texte: String, duree := 6.0) -> void:
	bulle.text = texte
	bulle.visible = true
	_bulle_t = duree


func frapper() -> void:
	_action_t = 0.5


func _process(delta: float) -> void:
	var vitesse := 0.0
	match etat:
		ETAT_MARCHE:
			vitesse = 9.0
		ETAT_COURSE:
			vitesse = 14.0
	if etat == ETAT_ACTION and _action_t <= 0.0:
		_action_t = 0.5
	_phase += delta * vitesse
	var amp := 0.0 if vitesse == 0.0 else (0.6 if etat == ETAT_MARCHE else 0.95)
	var s := sin(_phase) * amp
	_assis_f = move_toward(_assis_f, 1.0 if etat == ETAT_ASSIS else 0.0, delta * 4.0)
	jambe_d.rotation.x = lerpf(s, -PI / 2.0, _assis_f)
	jambe_g.rotation.x = lerpf(-s, -PI / 2.0, _assis_f)
	bras_d.rotation.x = -s * 0.9
	bras_g.rotation.x = s * 0.9
	corps.rotation.x = 0.12 * amp if etat == ETAT_COURSE else 0.0
	var bas := -12.0 * PX * _assis_f
	jambe_d.position.y = 12 * PX + bas
	jambe_g.position.y = 12 * PX + bas
	corps.position.y = 12 * PX + bas
	if _action_t > 0.0:
		_action_t -= delta
		var k := 1.0 - _action_t / 0.5
		bras_d.rotation.x = -2.6 * sin(k * PI)    # coup de hache / cueillette
	else:
		tete.rotation.y = sin(Time.get_ticks_msec() / 1700.0 + get_instance_id()) * 0.15 * (1.0 - amp)
	if _bulle_t > 0.0:
		_bulle_t -= delta
		if _bulle_t <= 0.0:
			bulle.visible = false
