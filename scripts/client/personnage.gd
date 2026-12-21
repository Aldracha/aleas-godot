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
const ETAT_SALUE := 5
const ETAT_INCLINE := 6
const ETAT_AGENOUILLE := 7
const ETAT_ALLONGE := 8
const ETAT_BRAS_CROISES := 9
const ETAT_MONTRE := 10
const ETAT_DANSE := 11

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
var _allonge_f := 0.0
var _outil: MeshInstance3D
var objet_tenu := ""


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


static var _ecoute_skins := false


static func _materiau(skin: String) -> Material:
	if _cache_mat.has(skin):
		return _cache_mat[skin]
	var m := StandardMaterial3D.new()
	if Skins.est_perso(skin):
		# skin personnelle : celle du fichier si on l'a, sinon la voyageuse/le voyageur en attendant le serveur ;
		# le matériau est partagé, donc tous les personnages qui la portent changent d'un coup à la réception.
		var t := Skins.texture(skin)
		m.albedo_texture = t if t else load("res://personnages/skins/voyageur.png")
	else:
		var chemin := "res://personnages/skins/%s.png" % skin
		if not Skins.nom_valide(skin) or not ResourceLoader.exists(chemin):
			chemin = "res://personnages/skins/voyageur.png"
		m.albedo_texture = load(chemin)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	_cache_mat[skin] = m
	if not _ecoute_skins:
		_ecoute_skins = true
		Skins.a_la_reception(func(id: String, t: Texture2D):
			if _cache_mat.has(id):
				_cache_mat[id].albedo_texture = t)
	return m


# ---------------------------------------------------------------- animation
func dire(texte: String, duree := 6.0) -> void:
	bulle.text = texte
	bulle.visible = true
	_bulle_t = duree


func frapper() -> void:
	_action_t = 0.5


## Objet tenu dans la main droite (outil équipé) : "" pour rien.
func tenir(objet: String) -> void:
	if objet == objet_tenu:
		return
	objet_tenu = objet
	if _outil:
		_outil.queue_free()
		_outil = null
	var type: String = Donnees.objets.get(objet, {}).get("outil", "")
	if type == "":
		return
	_outil = MeshInstance3D.new()
	_outil.mesh = Formes.mesh("outil_" + type)
	_outil.position = Vector3(0, -11, 1) * PX
	_outil.rotation = Vector3(PI / 2.0, 0, 0)
	bras_d.add_child(_outil)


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
	bras_d.rotation = Vector3(-s * 0.9, 0, 0)
	bras_g.rotation = Vector3(s * 0.9, 0, 0)
	corps.rotation.x = 0.12 * amp if etat == ETAT_COURSE else 0.0
	_allonge_f = move_toward(_allonge_f, 1.0 if etat == ETAT_ALLONGE else 0.0, delta * 3.0)
	rotation.x = -PI / 2.0 * _allonge_f
	var bas := -12.0 * PX * _assis_f
	jambe_d.position.y = 12 * PX + bas
	jambe_g.position.y = 12 * PX + bas
	corps.position.y = 12 * PX + bas
	_emote(delta)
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


## Poses des émotes (états 5 à 11), par-dessus la pose de base.
func _emote(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	match etat:
		ETAT_SALUE:
			bras_d.rotation = Vector3(-2.9, 0, 0.35 + sin(t * 11.0) * 0.35)
		ETAT_INCLINE:
			corps.rotation.x = 0.55
			bras_d.rotation.x = 0.3
			bras_g.rotation.x = 0.3
		ETAT_AGENOUILLE:
			jambe_d.rotation.x = -1.45
			jambe_g.rotation.x = 1.2
			var b := -5.0 * PX
			jambe_d.position.y = 12 * PX + b
			jambe_g.position.y = 12 * PX + b
			corps.position.y = 12 * PX + b
		ETAT_BRAS_CROISES:
			bras_d.rotation = Vector3(-1.25, 0, 0.75)
			bras_g.rotation = Vector3(-1.25, 0, -0.75)
		ETAT_MONTRE:
			bras_d.rotation = Vector3(-PI / 2.0, 0, 0)
		ETAT_DANSE:
			bras_d.rotation = Vector3(-2.6 + sin(t * 8.0) * 0.5, 0, 0.3)
			bras_g.rotation = Vector3(-2.6 - sin(t * 8.0) * 0.5, 0, -0.3)
			jambe_d.rotation.x = sin(t * 8.0) * 0.5
			jambe_g.rotation.x = -sin(t * 8.0) * 0.5
			corps.rotation.x = sin(t * 4.0) * 0.08
		ETAT_ALLONGE:
			jambe_d.rotation.x = 0.0
			jambe_g.rotation.x = 0.0
			bras_d.rotation.x = 0.0
			bras_g.rotation.x = 0.0
