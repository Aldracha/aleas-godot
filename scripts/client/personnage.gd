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
const ETAT_A_GENOUX := 12
const ETAT_FUITE := 13
const ETAT_NAGE := 14
const ETAT_SAUT := 15
const ETAT_MONTE := 16
const ETAT_PECHE := 17
const ETAT_RAME := 18

static var _cache_mesh := {}
static var _cache_mat := {}

var tete: Node3D
var corps: Node3D
var bras_d: Node3D
var bras_g: Node3D
var jambe_d: Node3D
var jambe_g: Node3D
var avant_bras_d: Node3D       # squelette articulé (lot 2) : coudes et genoux
var avant_bras_g: Node3D
var tibia_d: Node3D
var tibia_g: Node3D
var haut := 0                  # haut du corps gardé en marchant : 1 bras croisés, 2 mains jointes
var siege := false             # assis sur un meuble (et non par terre)
var dans_les_yeux := false     # vue à la première personne : la tête est cachée, l'outil tenu reste visible
var _pose: Array = []
var _etat_avant := -1
var _t_geste := 0.0
var _geste_predit := Gestes.BASE
var _accessoires: Node3D
var etiquette: Label3D
var bulle: Label3D
var etat := ETAT_REPOS
var _phase := 0.0
var _action_t := 0.0
var _bulle_t := 0.0
var _outil: MeshInstance3D
var objet_tenu := ""
var bete := false             # animal ou créature (skin « bete_<espèce> ») : modèle à quatre pattes
var _haut_bete := 1.0


static func creer(skin: String, nom := "") -> Personnage:
	var p := Personnage.new()
	p._construire(skin, nom)
	return p


func _construire(skin: String, nom: String) -> void:
	if skin.begins_with("bete_") and Donnees.faune.get("especes", {}).has(skin.substr(5)):
		_construire_bete(Donnees.faune.especes[skin.substr(5)], nom)
		return
	var mat := _materiau(skin)
	# pivots : hanches à 12 px, épaules à 22 px, cou à 24 px ; le personnage regarde vers +Z
	jambe_d = _articule(self, "jambe_d", mat, Vector3(-2, 12, 0))
	tibia_d = jambe_d.get_node("bas")
	jambe_g = _articule(self, "jambe_g", mat, Vector3(2, 12, 0))
	tibia_g = jambe_g.get_node("bas")
	corps = _membre("corps", mat, Vector3(0, 12, 0), Vector3(0, 6, 0))
	tete = Node3D.new()
	tete.position = Vector3(0, 12, 0) * PX
	corps.add_child(tete)
	_boite_dans(tete, "tete", mat, Vector3(0, 4, 0))
	_boite_dans(tete, "capuche", mat, Vector3(0, 4, 0), 0.55)
	_boite_dans(corps.get_child(0), "veste", mat, Vector3.ZERO, 0.3, true)
	# le pivot de l'épaule est 2 px sous le haut du bras : le haut du bras dépasse un peu au-dessus de l'articulation
	bras_d = _articule(corps, "bras_d", mat, Vector3(-6, 10, 0), 2.0)
	avant_bras_d = bras_d.get_node("bas")
	bras_g = _articule(corps, "bras_g", mat, Vector3(6, 10, 0), 2.0)
	avant_bras_g = bras_g.get_node("bas")
	_pose = Poses.vide()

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


## Membre articulé : 12 px de skin coupés en deux moitiés de 6 px (la texture du membre est simplement partagée entre
## les deux), plus une petite boîte à l'articulation pour boucher l'angle quand le membre plie.
func _articule(parent: Node3D, nom: String, mat: Material, pivot: Vector3, depasse := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = nom
	n.position = pivot * PX
	parent.add_child(n)
	_segment(n, nom, mat, 0, Vector3(0, depasse - 3.0, 0))
	var bas := Node3D.new()
	bas.name = "bas"
	bas.position = Vector3(0, depasse - 6.0, 0) * PX
	n.add_child(bas)
	_segment(bas, nom, mat, 1, Vector3(0, -3.0, 0))
	_segment(bas, nom, mat, 2, Vector3.ZERO)
	return n


func _segment(parent: Node3D, nom: String, mat: Material, partie: int, centre: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_partie(nom, partie)
	mi.material_override = mat
	mi.position = centre * PX
	parent.add_child(mi)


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


## Une moitié de membre : partie 0 = haut (6 px), 1 = bas (6 px), 2 = articulation (4 px au milieu, un peu plus fine).
static func _mesh_partie(nom: String, partie: int) -> ArrayMesh:
	var cle := "%s_partie%d" % [nom, partie]
	if not _cache_mesh.has(cle):
		var b: Array = BOITES[nom]
		var v0: float = [0.0, 6.0, 4.0][partie]
		_cache_mesh[cle] = _pave(b[0], b[1], b[2], b[4], v0, [6.0, 6.0, 4.0][partie], -0.12 if partie == 2 else 0.0)
	return _cache_mesh[cle]


static func _mesh(nom: String, gonfle: float) -> ArrayMesh:
	var cle := "%s_%s" % [nom, gonfle]
	if _cache_mesh.has(cle):
		return _cache_mesh[cle]
	var b: Array = BOITES[nom]
	var m := _pave(b[0], b[1], b[2], b[4], 0.0, b[3], gonfle)
	_cache_mesh[cle] = m
	return m


## Pavé de skin : origine (u, v) du dépliage, largeur, profondeur, et tranche verticale [v0, v0 + h] des côtés.
static func _pave(u: float, v: float, w: float, d: float, v0: float, h: float, gonfle: float) -> ArrayMesh:
	var hx := (w / 2.0 + gonfle) * PX
	var hy := (h / 2.0 + gonfle) * PX
	var hz := (d / 2.0 + gonfle) * PX
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# chaque face : 4 coins (haut-gauche, haut-droite, bas-droite, bas-gauche vus de l'extérieur) + rectangle UV
	var faces := [
		# face (+Z) : gauche de l'image = côté droit du personnage (-X)
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Rect2(u + d, v + d + v0, w, h), Vector3.BACK],
		# dos (-Z)
		[Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Rect2(u + 2 * d + w, v + d + v0, w, h), Vector3.FORWARD],
		# côté droit du personnage (-X)
		[Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz), Rect2(u, v + d + v0, d, h), Vector3.LEFT],
		# côté gauche (+X)
		[Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Rect2(u + d + w, v + d + v0, d, h), Vector3.RIGHT],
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
	return st.commit()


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
# ---------------------------------------------------------------- bêtes (faune et créatures, nuit de Noël)
## Modèle procédural à quatre pattes, d'après la « forme » de l'espèce (donnees/p8_faune.json). Les pattes arrière
## sont jambe_d/jambe_g, les pattes avant bras_d/bras_g : l'animation de marche les balance en diagonale.
func _construire_bete(E: Dictionary, nom: String) -> void:
	bete = true
	var f: Dictionary = E.forme
	var L := float(f.long)
	var H := float(f.haut)
	_haut_bete = H
	var trapu: bool = f.get("trapu", false)
	var c_corps := Color(str(f.corps))
	var c_ventre := Color(str(f.ventre))
	var c_tete := Color(str(f.tete))
	var patte := H * (0.45 if trapu else 0.56)
	var hc := H - patte + 0.05            # hauteur du tronc
	var W := L * (0.42 if trapu else 0.3)
	var mat := Formes.materiau()
	corps = Node3D.new()
	add_child(corps)
	var st := _st()
	Formes._prim(st, Formes._boite(Vector3(W, hc, L * 0.78)), Transform3D(Basis(), Vector3(0, patte + hc * 0.5, 0)), c_corps, 0.0)
	Formes._prim(st, Formes._boite(Vector3(W * 0.86, hc * 0.3, L * 0.6)), Transform3D(Basis(), Vector3(0, patte + hc * 0.12, 0)), c_ventre, 0.0)
	if trapu:
		Formes._prim(st, Formes._boite(Vector3(W * 1.05, hc * 1.12, L * 0.3)), Transform3D(Basis(), Vector3(0, patte + hc * 0.56, L * 0.2)), c_corps.darkened(0.06), 0.0)
	var q := float(f.get("queue", 0.1))
	if q > 0.0:
		Formes._prim(st, Formes._boite(Vector3(W * 0.22, W * 0.22, q)), Transform3D(Basis(Vector3.RIGHT, 0.5 if q > 0.3 else -0.6), Vector3(0, patte + hc * 0.75, -L * 0.39 - q * 0.4)), c_corps.darkened(0.1), 0.0)
	if f.has("pics"):
		for k in 6:
			var z := -L * 0.3 + k * L * 0.12
			Formes._prim(st, Formes._cyl(0.0, W * 0.12, hc * 0.45, 4), Transform3D(Basis(), Vector3(0, patte + hc + hc * 0.2, z)), Color(str(f.pics)), 0.0)
	_poser_mesh(corps, st, mat)
	# tête (au bout du cou)
	tete = Node3D.new()
	var cou := float(f.get("cou", 0.2))
	tete.position = Vector3(0, patte + hc * 0.75 + cou * H * 0.5, L * 0.39)
	corps.add_child(tete)
	var ht := H * (0.28 if not trapu else 0.32)
	var st2 := _st()
	if cou > 0.2:
		Formes._prim(st2, Formes._boite(Vector3(W * 0.5, cou * H, W * 0.5)), Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, -cou * H * 0.35, -0.05)), c_corps, 0.0)
	Formes._prim(st2, Formes._boite(Vector3(ht * 0.9, ht, ht * 1.1)), Transform3D(Basis(), Vector3(0, cou * H * 0.15, ht * 0.35)), c_tete, 0.0)
	if f.get("museau", false) or not f.get("oreilles", false):
		Formes._prim(st2, Formes._boite(Vector3(ht * 0.5, ht * 0.5, ht * 0.6)), Transform3D(Basis(), Vector3(0, cou * H * 0.15 - ht * 0.18, ht * 1.1)), c_tete.lightened(0.08), 0.0)
		Formes._prim(st2, Formes._boite(Vector3(ht * 0.2, ht * 0.14, ht * 0.06)), Transform3D(Basis(), Vector3(0, cou * H * 0.15 - ht * 0.08, ht * 1.42)), Color("1d1714"), 0.0)
	if f.get("oreilles", false):
		for sg in [-1.0, 1.0]:
			Formes._prim(st2, Formes._boite(Vector3(ht * 0.18, ht * 1.1, ht * 0.1)), Transform3D(Basis(Vector3.BACK, sg * 0.15), Vector3(sg * ht * 0.22, cou * H * 0.15 + ht * 0.95, ht * 0.15)), c_tete, 0.0)
	if f.get("oreilles_pointues", false) or f.get("oreilles_rondes", false):
		for sg in [-1.0, 1.0]:
			var oreille: PrimitiveMesh = Formes._cyl(0.0, ht * 0.16, ht * 0.4, 4) if f.get("oreilles_pointues", false) else Formes._boule(ht * 0.15, 6, 3)
			Formes._prim(st2, oreille, Transform3D(Basis(), Vector3(sg * ht * 0.3, cou * H * 0.15 + ht * 0.62, ht * 0.15)), c_tete.darkened(0.1), 0.0)
	if f.get("bois", false):
		for sg in [-1.0, 1.0]:
			var base := Vector3(sg * ht * 0.25, cou * H * 0.15 + ht * 0.5, ht * 0.2)
			Formes._prim(st2, Formes._cyl(0.025, 0.04, 0.7, 5), Transform3D(Basis(Vector3.BACK, sg * 0.45), base + Vector3(sg * 0.15, 0.3, 0)), Color("d8c8a4"), 0.0)
			for k in 3:
				Formes._prim(st2, Formes._cyl(0.015, 0.03, 0.3, 4), Transform3D(Basis(Vector3.RIGHT, 0.7) * Basis(Vector3.BACK, sg * 0.2), base + Vector3(sg * (0.1 + 0.1 * k), 0.2 + 0.17 * k, 0.1)), Color("d8c8a4"), 0.0)
	if f.get("defenses", false):
		for sg in [-1.0, 1.0]:
			Formes._prim(st2, Formes._cyl(0.0, 0.035, 0.22, 4), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(sg * ht * 0.3, cou * H * 0.15 - ht * 0.15, ht * 1.15)), Color("efe6d2"), 0.0)
	if f.has("corne"):
		Formes._prim(st2, Formes._cyl(0.0, ht * 0.16, ht * 1.4, 6), Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, cou * H * 0.15 + ht * 0.75, ht * 0.75)), Color(str(f.corne)), 0.0)
	_poser_mesh(tete, st2, mat)
	if f.has("yeux"):
		var my := StandardMaterial3D.new()
		my.albedo_color = Color(str(f.yeux))
		my.emission_enabled = true
		my.emission = Color(str(f.yeux))
		my.emission_energy_multiplier = 2.5
		for sg in [-1.0, 1.0]:
			var oeil := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(ht * 0.16, ht * 0.12, ht * 0.05)
			oeil.mesh = bm
			oeil.material_override = my
			oeil.position = Vector3(sg * ht * 0.24, cou * H * 0.15 + ht * 0.15, ht * 0.91)
			tete.add_child(oeil)
	# pattes : arrière (jambe_d, jambe_g), avant (bras_d, bras_g)
	var lp := W * (0.3 if trapu else 0.22)
	var pts := {"jambe_d": Vector3(-W * 0.32, patte, -L * 0.29), "jambe_g": Vector3(W * 0.32, patte, -L * 0.29),
		"bras_d": Vector3(-W * 0.32, patte, L * 0.29), "bras_g": Vector3(W * 0.32, patte, L * 0.29)}
	for n in pts:
		var nd := Node3D.new()
		nd.position = pts[n]
		corps.add_child(nd)
		var st3 := _st()
		Formes._prim(st3, Formes._boite(Vector3(lp, patte, lp)), Transform3D(Basis(), Vector3(0, -patte * 0.5, 0)), c_corps.darkened(0.12), 0.0)
		Formes._prim(st3, Formes._boite(Vector3(lp * 1.05, patte * 0.14, lp * 1.1)), Transform3D(Basis(), Vector3(0, -patte * 0.93, 0.01)), Color("2a221c"), 0.0)
		_poser_mesh(nd, st3, mat)
		set(n, nd)
	etiquette = Label3D.new()
	etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiquette.position = Vector3(0, H + 0.55, 0)
	etiquette.pixel_size = 0.011
	etiquette.font_size = 32
	etiquette.outline_size = 10
	etiquette.text = nom
	etiquette.modulate = Color("ffd0c0") if E.get("comportement", "") == "hostile" else Color.WHITE
	etiquette.visibility_range_end = 30.0
	add_child(etiquette)
	bulle = Label3D.new()
	bulle.visible = false
	add_child(bulle)


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st


static func _poser_mesh(parent: Node3D, st: SurfaceTool, mat: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


func _animer_bete(delta: float) -> void:
	var vitesse := 0.0
	match etat:
		ETAT_MARCHE:
			vitesse = 7.0
		ETAT_COURSE:
			vitesse = 13.0
	vitesse /= sqrt(maxf(_haut_bete, 0.25))
	_phase += delta * vitesse
	var amp := 0.0 if vitesse == 0.0 else (0.45 if etat == ETAT_MARCHE else 0.8)
	var s := sin(_phase) * amp
	jambe_d.rotation.x = s
	bras_g.rotation.x = s
	jambe_g.rotation.x = -s
	bras_d.rotation.x = -s
	corps.position.y = absf(sin(_phase)) * 0.04 * amp * _haut_bete
	if etat == ETAT_ACTION and _action_t <= 0.0:
		_action_t = 0.5
	if _action_t > 0.0:
		_action_t -= delta
		var k := 1.0 - _action_t / 0.5
		tete.rotation.x = 0.5 * sin(k * PI)          # coup de tête, morsure
		corps.position.z = 0.25 * sin(k * PI) * _haut_bete
	else:
		tete.rotation.x = 0.35 if etat == ETAT_REPOS and fmod(Time.get_ticks_msec() / 1000.0 + get_instance_id() % 7, 9.0) < 3.0 else 0.0
		corps.position.z = 0.0


func dire(texte: String, duree := 6.0) -> void:
	bulle.text = texte
	bulle.visible = true
	_bulle_t = duree


## Geste montré tout de suite chez soi, en attendant l'état du serveur.
func frapper(geste := "frappe") -> void:
	_action_t = 0.45
	_geste_predit = Gestes.BASE + maxi(0, Gestes.LISTE.find(geste))
	if _etat_avant == _geste_predit and geste == "frappe":
		_t_geste = 0.0


func tenir_si_humain(objet: String) -> void:
	if not bete:
		tenir(objet)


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
	_outil.position = Vector3(0, -5, 1) * PX
	_outil.rotation = Vector3(PI / 2.0, 0, 0)
	avant_bras_d.add_child(_outil)


func _process(delta: float) -> void:
	if bete:
		_animer_bete(delta)
		return
	_animer(delta)
	if _bulle_t > 0.0:
		_bulle_t -= delta
		if _bulle_t <= 0.0:
			bulle.visible = false


## Le personnage glisse vers la pose de son état (scripts/client/poses.gd) : s'asseoir, s'agenouiller, se relever,
## s'incliner… sont donc des mouvements, pas des changements de position secs.
func _animer(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0 + float(get_instance_id() % 97)
	var e := etat
	if _action_t > 0.0:                 # coup donné tout de suite, sans attendre la réponse du serveur
		_action_t -= delta
		if e in [ETAT_REPOS, ETAT_ACTION]:
			e = _geste_predit
	if e == ETAT_ACTION:
		e = Gestes.BASE
	if e != _etat_avant:
		_etat_avant = e
		_t_geste = 0.0
		_equiper_geste(Gestes.nom(e))
	_t_geste += delta
	match e:
		ETAT_MARCHE:
			_phase += delta * 8.5
		ETAT_COURSE:
			_phase += delta * 12.5
		ETAT_FUITE:
			_phase += delta * 14.0
	var c := Poses.cible(e, haut, _phase, t, _t_geste, siege)
	if e == ETAT_REPOS or e == ETAT_ASSIS:
		c[Poses.TETE].y += sin(t / 1.7) * 0.15        # il regarde un peu autour de lui
	if dans_les_yeux and _outil and _outil.visible and e in [ETAT_REPOS, ETAT_MARCHE, ETAT_COURSE] and haut == 0:
		# première personne : l'outil tenu est levé devant soi, dans le champ de vision
		c[Poses.BD] = Vector3(-0.95 + c[Poses.BD].x * 0.12, 0, 0.05)
		c[Poses.CD] = Vector3(-1.15, 0, 0)
	# vitesse de transition : vive en marchant et pour les gestes, plus lente pour les postures
	var v := 16.0 if e in [ETAT_MARCHE, ETAT_COURSE, ETAT_FUITE] or Gestes.est_geste(e) else 5.5
	if e == ETAT_REPOS and _pose[Poses.H].y > 11.0:
		v = 11.0
	var f := 1.0 - exp(-delta * v)
	for k in Poses.N:
		_pose[k] = _pose[k].lerp(c[k], f)
	_appliquer_pose()
	_animer_accessoires()


func _appliquer_pose() -> void:
	var h: Vector3 = _pose[Poses.H]
	if not etat in [ETAT_NAGE, ETAT_SAUT, ETAT_MONTE, ETAT_RAME] and not siege:
		# les pieds et les genoux ne s'enfoncent pas dans le sol, même au milieu d'une transition
		for jb in [[Poses.JD, Poses.GD], [Poses.JG, Poses.GG]]:
			var a: float = _pose[jb[0]].x
			var genou := 6.0 * cos(a)
			h.y = maxf(h.y, maxf(genou + 6.0 * cos(a + _pose[jb[1]].x), genou + 1.6))
	corps.position = h * PX
	jambe_d.position = (h + Vector3(-2, 0, 0)) * PX
	jambe_g.position = (h + Vector3(2, 0, 0)) * PX
	corps.rotation = _pose[Poses.CORPS]
	tete.rotation = _pose[Poses.TETE]
	bras_d.rotation = _pose[Poses.BD]
	avant_bras_d.rotation = _pose[Poses.CD]
	bras_g.rotation = _pose[Poses.BG]
	avant_bras_g.rotation = _pose[Poses.CG]
	jambe_d.rotation = _pose[Poses.JD]
	tibia_d.rotation = _pose[Poses.GD]
	jambe_g.rotation = _pose[Poses.JG]
	tibia_g.rotation = _pose[Poses.GG]


## Position des yeux dans le repère du personnage (vue à la première personne) : ils suivent la posture.
func yeux() -> Vector3:
	if bete:
		return Vector3(0, _haut_bete, 0)
	var couche := clampf(-corps.rotation.x / (PI / 2.0), 0.0, 1.0)      # allongé : au-dessus du visage, pas dans le buste
	return corps.transform * (tete.position + Vector3(0, 4.2, 1.6 + 4.0 * couche) * PX)


## Les accessoires d'un geste de travail (bloc de pierre et burin, bûche et scie…), posés devant lui ou en main.
func _equiper_geste(geste: String) -> void:
	if _accessoires:
		_accessoires.queue_free()
		_accessoires = null
	for m in [avant_bras_d, avant_bras_g]:
		var vieux := (m as Node3D).get_node_or_null("accessoire")
		if vieux:
			vieux.name = "ancien"
			vieux.queue_free()
	var A := Accessoires.pour(geste)
	if A.is_empty():
		if _outil:
			_outil.visible = true
		return
	if _outil:
		_outil.visible = not A.get("cache_outil", false)
	if A.has("sol"):
		_accessoires = Node3D.new()
		add_child(_accessoires)
		for a in A.sol:
			_accessoires.add_child(Accessoires.instance(a))
	for cote in [["main_d", avant_bras_d], ["main_g", avant_bras_g]]:
		if A.has(cote[0]):
			var n := Accessoires.instance(A[cote[0]])
			n.name = "accessoire"
			n.position += Vector3(0, -5, 0) * PX
			(cote[1] as Node3D).add_child(n)


func _animer_accessoires() -> void:
	if _accessoires == null:
		return
	var rabot := _accessoires.get_node_or_null("rabot") as Node3D
	if rabot:
		rabot.position.z = 0.5 + (sin(_t_geste * 3.6) * 0.5 + 0.5) * 0.42


## Taille du personnage en mètres (du sol au sommet du crâne).
func hauteur() -> float:
	return 32.0 * PX * scale.y
