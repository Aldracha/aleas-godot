extends Node3D
## Vitrine d'assets : rend des modèles seuls, sans le monde, et enregistre une image.
## godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --sortie f.png --jeu murs|sols|toits|faune|ville
## Sert aux captures de contrôle (les modèles sont ceux du jeu : FormesBatiments, Formes, etc.).

var sortie := "/tmp/vitrine.png"
var jeu := "murs"
var cam: Camera3D


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for k in a.size() - 1:
		if a[k] == "--sortie":
			sortie = a[k + 1]
		elif a[k] == "--jeu":
			jeu = a[k + 1]
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("a9c4d8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.8)
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	sol.mesh = pm
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("6f8f4e")
	sol.material_override = ms
	sol.position.y = -0.31
	add_child(sol)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 45
	add_child(cam)
	call(jeu)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(sortie)
	get_tree().quit()


func _poser(m: Mesh, tr: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Formes.materiau()
	mi.transform = tr
	add_child(mi)


func _texte(t: String, p: Vector3) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 40
	l.pixel_size = 0.006
	l.position = p
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 8
	add_child(l)


func murs() -> void:
	var mats := ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille"]
	for k in mats.size():
		for j in 3:
			var t: String = "mur_%s%s" % [mats[k], ["", "_fenetre", "_porte"][j]]
			if not Donnees.construction.modules.has(t):
				continue
			_poser(FormesBatiments.mesh({"t": t}), Transform3D(Basis(), Vector3((k - 3) * 2.6, 0, -j * 3.2)))
		_texte(mats[k], Vector3((k - 3) * 2.6, 3.6, 0.3))
	cam.position = Vector3(0, 6, 14)
	cam.look_at(Vector3(0, 1.0, -3.2))


func sols() -> void:
	var sols := ["sol_terre", "sol_paves", "sol_dalles", "plancher", "trappe"]
	for k in sols.size():
		_poser(FormesBatiments.mesh({"t": sols[k]}), Transform3D(Basis(), Vector3((k - 2) * 2.4, 0.3, 0)))
		_texte(sols[k], Vector3((k - 2) * 2.4, 0.9, 0))
	var toits := ["toit_chaume", "toit_tuile", "toit_bardeaux"]
	var pig := ["pignon_clayonnage", "pignon_brique", "pignon_colombage", "pignon_pierre", "pignon_rondins", "pignon_bois"]
	for k in toits.size():
		for c in [0, 2]:
			_poser(FormesBatiments.mesh({"t": toits[k], "h": [0.0, 0.7, 1.4]}),
				Transform3D(Basis(Vector3.UP, c * PI / 2.0), Vector3((k - 1) * 4.6 + (1.0 if c == 0 else -1.0), 0, -5)))
		_texte(toits[k], Vector3((k - 1) * 4.6, 2.2, -5))
	for k in pig.size():
		_poser(FormesBatiments.mesh({"t": pig[k], "h": [0.0, 1.0, 0.0]}), Transform3D(Basis(), Vector3((k - 2.5) * 2.3, 0, -9)))
	cam.position = Vector3(0, 7, 9)
	cam.look_at(Vector3(0, 0, -4))
