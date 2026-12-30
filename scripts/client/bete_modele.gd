class_name BeteModele
extends Bete
## Les animaux animés de Quaternius (CC0), préparés par outils/animaux_quaternius.py. Les espèces qui n'y sont pas gardent le
## modèle fait par le code (Bete). Même usage : animer(delta, allure, coup).

## espèce du jeu -> modèle. Un cheval blanc ou un chien roux portent leur robe dans leur apparence (« bete_cheval~100~cheval_blanc »).
const MODELES := {"cerf": "cerf", "biche": "biche", "renard": "renard", "loup": "loup", "brumeloup": "loup", "cheval": "cheval", "ane": "ane",
	"vache": "vache", "boeuf": "boeuf", "chien": "husky", "cheval_blanc": "cheval_blanc", "alpaga": "alpaga", "husky": "husky", "shiba": "shiba"}
const BOUCLES := ["repos", "repos2", "broute", "marche", "galop"]

static var _mats := {}
static var _scenes := {}

var modele := ""
var _ap: AnimationPlayer
var _infos: Dictionary
var _echelle := 1.0
var _avant := Vector3.INF
var _v := 0.0                            # vitesse au sol, mesurée
var _retard := 0.0
var _joue := ""
var _mort := false
var _loin_t := 0.0
var _pas := 1                            # une image sur _pas : les bêtes lointaines s'animent moins souvent


## La bête de cette espèce : le modèle animé s'il existe, sinon celle du code.
static func pour(espece: String, f: Dictionary, robe := "") -> Bete:
	var L: Dictionary = Donnees.animaux.get("modeles", {})
	var m := robe if L.has(robe) else str(MODELES.get(espece, ""))
	if not L.has(m):
		return Bete.creer(f)
	if not _scenes.has(m):
		_scenes[m] = load("res://modeles/animaux/%s.glb" % m)
	if _scenes[m] == null:
		return Bete.creer(f)
	var b := BeteModele.new()
	b.forme = f
	b.modele = m
	b._t = randf() * 20.0
	b._monter(espece)
	return b


static func materiau(espece: String) -> ShaderMaterial:
	if not _mats.has(espece):
		var m := ShaderMaterial.new()
		m.shader = load("res://modeles/animaux/animaux.gdshader")
		if espece == "brumeloup":                       # pâle, presque translucide, les yeux qui luisent
			m.set_shader_parameter("pale", 0.85)
			m.set_shader_parameter("teinte", Vector3(0.82, 0.95, 1.1))
			m.set_shader_parameter("yeux", Color("8fe8ff"))
		_mats[espece] = m
	return _mats[espece]


func _monter(espece: String) -> void:
	_infos = Donnees.animaux.modeles[modele]
	var H := float(forme.get("H", 1.2))
	_echelle = H / float(_infos.garrot)
	hauteur = maxf(H, float(_infos.haut) * _echelle * 0.88)
	corps = _noeud(self, Vector3.ZERO)
	tete = _noeud(corps, Vector3(0, hauteur, H * 0.6))
	var s: Node3D = (_scenes[modele] as PackedScene).instantiate()
	s.scale = Vector3.ONE * _echelle
	corps.add_child(s)
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = materiau(espece if espece == "brumeloup" else "")
		(mi as MeshInstance3D).extra_cull_margin = 1.0
	_ap = s.find_children("*", "AnimationPlayer", true, false)[0]
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for a in BOUCLES:
		if _ap.has_animation(a):
			_ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_jouer("repos", 0.0)
	_ap.advance(randf() * 3.0)


func _jouer(a: String, fondu := 0.22) -> void:
	if a != _joue and _ap.has_animation(a):
		_joue = a
		_ap.play(a, fondu)


func animer(delta: float, allure: int, coup := false) -> void:
	if _mort:
		return
	_t += delta
	var ici := global_position if is_inside_tree() else Vector3.ZERO
	if _avant != Vector3.INF and delta > 0.0:
		_v = lerpf(_v, minf(Vector2(ici.x - _avant.x, ici.z - _avant.z).length() / delta, 20.0), 1.0 - exp(-delta * 8.0))
	_avant = ici
	_loin_t -= delta
	if _loin_t <= 0.0:
		_loin_t = 0.4 + randf() * 0.2
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var d := cam.global_position.distance_to(ici) if cam else 0.0
		_pas = 1 if d < 22.0 else (2 if d < 45.0 else (4 if d < 90.0 else 12))
	var rythme := 1.0
	if coup and _joue != "coup":
		_jouer("coup", 0.08)
	elif _joue == "coup" and _ap.is_playing() and _ap.current_animation_position < _ap.current_animation_length - 0.08:
		rythme = 1.3
	elif allure == 0:
		var cycle := fmod(_t + float(get_instance_id() % 17), 19.0)
		_jouer("broute" if forme.get("broute", false) and cycle < 9.0 else ("repos2" if cycle > 15.0 else "repos"), 0.35)
	else:
		var gar := float(_infos.garrot) * _echelle * global_basis.get_scale().y
		var marche := maxf(0.2, float(_infos.marche) * gar)
		var galop := maxf(0.6, float(_infos.galop) * gar)
		var a := "galop" if allure == 2 or _v > marche * 2.6 else "marche"
		_jouer(a)
		# les pattes suivent le chemin parcouru
		rythme = clampf(_v / (marche if a == "marche" else galop), 0.55, 2.4 if a == "marche" else 1.7) if _v > 0.15 else 1.0
	_retard += delta * rythme
	if (Engine.get_process_frames() + get_instance_id()) % _pas == 0:
		_ap.advance(_retard)
		_retard = 0.0


## Couché pour de bon : la fin de l'animation, figée.
func mourir() -> void:
	_mort = true
	_ap.play("mort", 0.0)
	_ap.advance(0.0)
	_ap.seek(_ap.current_animation_length - 0.01, true)
	_ap.pause()
	(_ap.get_parent() as Node3D).position.y = maxf(0.0, -float(_infos.get("couche", 0.0)) - 0.03) * float(_infos.garrot) * _echelle     # posé sur le sol, pas dedans
