extends Node3D
## Visionneuse de skins pour Arthy : ouvrir outils/art/visionneuse.tscn dans Godot puis F6.
## Affiche toutes les skins de personnages/skins/ qui tournent et changent d'animation.
## On peut aussi GLISSER-DÉPOSER un fichier PNG depuis l'explorateur sur la fenêtre pour l'essayer sans l'installer.

var _persos: Array[Personnage] = []
var _etat := 0
var _info: Label


func _ready() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 8.0)
	cam.look_at(Vector3(0, 1.0, 0))
	add_child(cam)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-40, 30, 0)
	soleil.shadow_enabled = true
	add_child(soleil)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2a2f28")
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 10)
	sol.mesh = pm
	add_child(sol)
	var calque := CanvasLayer.new()
	add_child(calque)
	_info = Label.new()
	_info.position = Vector2(16, 12)
	_info.add_theme_font_size_override("font_size", 16)
	calque.add_child(_info)
	var noms: Array[String] = []
	for f in DirAccess.get_files_at("res://personnages/skins"):
		var n := f.trim_suffix(".import")
		if n.ends_with(".png") and not noms.has(n.get_basename()):
			noms.append(n.get_basename())
	for nom in noms:
		_ajouter(Personnage.creer(nom, nom))
	get_window().files_dropped.connect(_deposer)
	_maj_info()


func _ajouter(p: Personnage) -> void:
	p.etiquette.pixel_size = 0.006
	add_child(p)
	_persos.append(p)
	var n := _persos.size()
	for i in n:
		_persos[i].position = Vector3((i - (n - 1) / 2.0) * 1.8, 0, 0)


func _deposer(fichiers: PackedStringArray) -> void:
	for f in fichiers:
		if not f.to_lower().ends_with(".png"):
			continue
		var img := Image.load_from_file(f)
		if img == null or img.get_width() != img.get_height():
			_info.text = "Image refusée (il faut un PNG carré : 64, 128 ou 256 px) : " + f
			continue
		var nom := "essai_" + f.get_file().get_basename()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		Personnage._cache_mat[nom] = m
		_ajouter(Personnage.creer(nom, f.get_file()))
	_maj_info()


func _process(delta: float) -> void:
	for p in _persos:
		p.rotation.y += delta * 0.6
	if Engine.get_process_frames() % 150 == 0:
		_etat = (_etat + 1) % 5
		for p in _persos:
			p.etat = _etat
		_maj_info()


func _maj_info() -> void:
	_info.text = "%d skins · animation : %s · glisser un PNG sur la fenêtre pour l'essayer" % [_persos.size(),
		["repos", "marche", "course", "action (coup)", "assis"][_etat]]
