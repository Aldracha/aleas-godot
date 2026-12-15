extends Node3D
## La partie : relie l'état reçu du serveur (EtatClient) à l'affichage (MondeVisuel, Personnage, Hud),
## lit les commandes du joueur et gère la caméra en vue de 3/4.

const NOMS_ACTIONS := {"pin": "Abattre le pin", "chene": "Abattre le chêne", "rocher": "Casser le rocher", "buisson_baies": "Cueillir les baies"}

var etat: EtatClient
var monde: Monde
var visuel: MondeVisuel
var hud: Hud
var camera: Camera3D
var moi: Personnage
var _autres := {}              # id -> Personnage
var _cam_yaw := 0.6
var _cam_dist := 15.0
var _cam_cible := Vector3.ZERO
var _rotation_souris := false
var _grille := {}              # case de 8 m -> [id de ressource]
var _interaction := []         # [type, cible, texte]
var _acc_interaction := 0.0
var _heure_forcee := -1.0


func _ready() -> void:
	etat = Reseau.etat
	if etat == null or etat.id == 0:
		get_tree().change_scene_to_file.call_deferred("res://scenes/accueil.tscn")
		return
	monde = etat.monde
	_definir_touches()
	visuel = MondeVisuel.new(monde)
	add_child(visuel)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 600.0
	add_child(camera)
	moi = Personnage.creer(_skin_de(etat.id), etat.pseudo)
	add_child(moi)
	hud = Hud.new(etat)
	add_child(hud)
	hud.interagir.connect(_interagir)
	hud.quitter.connect(_quitter)
	for r in monde.ressources:
		var c := Vector2i(int(r[2]) >> 3, int(r[3]) >> 3)
		if not _grille.has(c):
			_grille[c] = []
		_grille[c].append(int(r[0]))
	for id in etat.epuisees:
		visuel.ressource_epuisee(id, true)
	for s in etat.structures.values():
		visuel.ajouter_structure(s)
	for oid in etat.autres:
		_creer_autre(oid)
	etat.evenement.connect(_sur_evenement)
	etat.joueur_arrive.connect(_creer_autre)
	etat.joueur_parti.connect(func(oid):
		if _autres.has(oid):
			_autres[oid].queue_free()
			_autres.erase(oid))
	Reseau.echec.connect(func(r):
		hud.toast(r)
		get_tree().create_timer(2.0).timeout.connect(_quitter))
	_cam_cible = etat.pos
	var args := preload("res://scripts/client/accueil.gd")._arguments()
	if args.has("capture"):
		_captures(args)
	hud.journal("[i][color=#e8d090]Tu ouvres les yeux. L'herbe est humide, le ciel immense. Tu ne te souviens de rien.[/color][/i]")
	if not etat.veilleur_vu:
		hud.journal("[color=#c8c8c0]Approche-toi de la silhouette encapuchonnée près du feu et appuie sur E.[/color]")


func _skin_de(id: int) -> String:
	if id == etat.id:
		var a := Reseau._skin
		return a if a != "" else "voyageur"
	return etat.autres[id].skin


func _creer_autre(oid: int) -> void:
	if _autres.has(oid) or not etat.autres.has(oid):
		return
	var p := Personnage.creer(etat.autres[oid].skin, etat.autres[oid].nom)
	p.visible = false
	add_child(p)
	_autres[oid] = p


func _definir_touches() -> void:
	# touches physiques : ZQSD sur AZERTY = WASD sur QWERTY
	var touches := {
		"avancer": [KEY_W, KEY_UP], "reculer": [KEY_S, KEY_DOWN], "gauche": [KEY_A, KEY_LEFT], "droite": [KEY_D, KEY_RIGHT],
		"courir": [KEY_SHIFT], "interagir": [KEY_E], "sac": [KEY_TAB, KEY_I], "assis": [KEY_C], "parler": [KEY_ENTER, KEY_KP_ENTER],
		"tourner_g": [KEY_Q], "tourner_d": [KEY_R], "perf": [KEY_F3], "menu": [KEY_ESCAPE],
	}
	for action in touches:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in touches[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


# ================================================================ boucle
func _process(delta: float) -> void:
	_entrees(delta)
	# mon personnage : position interpolée entre deux pas de simulation (20 par seconde)
	var alpha := clampf(Reseau._acc_entree / Regles.PAS, 0.0, 1.0)
	var p := etat.pos_precedente.lerp(etat.pos, alpha)
	moi.position = p
	moi.rotation.y = lerp_angle(moi.rotation.y, etat.angle, 1.0 - exp(-delta * 14.0))
	var bouge := Reseau.entree_dir.length() > 0.05 and etat.pos.distance_to(etat.pos_precedente) > 0.001
	moi.etat = Personnage.ETAT_ASSIS if etat.assis else (
		(Personnage.ETAT_COURSE if Reseau.entree_course and etat.jauges.endurance > 0 else Personnage.ETAT_MARCHE) if bouge else Personnage.ETAT_REPOS)
	# les autres
	for oid in _autres:
		var pa := etat.position_autre(oid)
		var perso: Personnage = _autres[oid]
		perso.visible = not pa.is_empty()
		if perso.visible:
			perso.position = pa[0]
			perso.rotation.y = lerp_angle(perso.rotation.y, pa[1], 1.0 - exp(-delta * 10.0))
			perso.etat = int(pa[2])
			perso.etiquette.text = etat.autres[oid].nom
	_camera(delta)
	visuel.regler_heure(_heure_forcee if _heure_forcee >= 0.0 else fmod(8.0 + etat.temps_estime() / etat.duree_jour * 24.0, 24.0))
	_acc_interaction += delta
	if _acc_interaction > 0.15:
		_acc_interaction = 0.0
		_chercher_interaction()


func _entrees(delta: float) -> void:
	var dir := Vector2.ZERO
	var bloque := hud.chat_ouvert() or hud.dialogue_ouvert()
	if not bloque:
		dir = Vector2(Input.get_axis("gauche", "droite"), Input.get_axis("reculer", "avancer"))
		if hud.joystick and hud.joystick.direction.length() > 0.1:
			dir = Vector2(hud.joystick.direction.x, -hud.joystick.direction.y)
		if Input.is_action_pressed("tourner_g"):
			_cam_yaw += delta * 1.8
		if Input.is_action_pressed("tourner_d"):
			_cam_yaw -= delta * 1.8
	# l'avant est la direction où regarde la caméra
	var avant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var droite := Vector2(cos(_cam_yaw), -sin(_cam_yaw))
	Reseau.entree_dir = (avant * dir.y + droite * dir.x).limit_length(1.0)
	if not hud.joystick:
		Reseau.entree_course = Input.is_action_pressed("courir") and not bloque


func _camera(delta: float) -> void:
	_cam_cible = _cam_cible.lerp(moi.position + Vector3(0, 1.4, 0), 1.0 - exp(-delta * 8.0))
	var tangage := deg_to_rad(lerpf(22.0, 50.0, inverse_lerp(6.0, 40.0, _cam_dist)))
	var offset := Vector3(sin(_cam_yaw) * cos(tangage), sin(tangage), cos(_cam_yaw) * cos(tangage)) * _cam_dist
	var pos := _cam_cible + offset
	pos.y = maxf(pos.y, monde.hauteur(pos.x, pos.z) + 1.2)
	camera.position = pos
	camera.look_at(_cam_cible, Vector3.UP)


func _unhandled_input(e: InputEvent) -> void:
	if hud.chat_ouvert():
		return
	if e.is_action_pressed("parler"):
		hud.ouvrir_chat()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("interagir"):
		if hud.dialogue_ouvert():
			hud.dialogue_suivant()
		else:
			_interagir()
	elif e.is_action_pressed("sac"):
		hud.basculer_sac()
	elif e.is_action_pressed("assis"):
		Reseau.action("s_asseoir", 0)
	elif e.is_action_pressed("perf"):
		hud.basculer_perf()
	elif e.is_action_pressed("menu"):
		if hud.sac_ouvert():
			hud.basculer_sac()
		else:
			hud.basculer_sac()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_rotation_souris = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_cam_dist = clampf(_cam_dist * 0.9, 6.0, 40.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_cam_dist = clampf(_cam_dist * 1.1, 6.0, 40.0)
	elif e is InputEventMouseMotion and _rotation_souris:
		_cam_yaw -= e.relative.x * 0.006
	elif e is InputEventScreenDrag and e.position.x > get_viewport().get_visible_rect().size.x * 0.5:
		_cam_yaw -= e.relative.x * 0.008
		_cam_dist = clampf(_cam_dist + e.relative.y * 0.05, 6.0, 40.0)


# ================================================================ interactions
func _chercher_interaction() -> void:
	var p := etat.pos
	var A: Dictionary = Donnees.regles.actions
	_interaction = []
	var v := monde.point("veilleur")
	if Vector2(p.x, p.z).distance_to(v) < A.portee_veilleur:
		_interaction = ["veilleur", 0, "[E] Parler au Veilleur"]
	if _interaction.is_empty():
		var meilleur := float(A.portee_recolte)
		var c := Vector2i(int(p.x) >> 3, int(p.z) >> 3)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for id in _grille.get(c + Vector2i(dx, dz), []):
					if etat.epuisees.has(id):
						continue
					var r: Array = monde.ressources[id]
					var d := Vector2(p.x, p.z).distance_to(Vector2(r[2], r[3]))
					if d < meilleur:
						meilleur = d
						var reste := ""
						if etat.entamees.has(id):
							reste = " (encore %d)" % etat.entamees[id]
						_interaction = ["recolter", id, "[E] %s%s" % [NOMS_ACTIONS[r[1]], reste]]
	if _interaction.is_empty():
		for oid in _autres:
			var pa := etat.position_autre(oid)
			if not pa.is_empty() and pa[0].distance_to(p) < A.portee_presentation - 0.5 and etat.autres[oid].nom == "Inconnu(e)":
				_interaction = ["se_presenter", oid, "[E] Te présenter à cette personne"]
				break
	if _interaction.is_empty() and monde.eau_proche(p.x, p.z, A.portee_eau - 0.3):
		_interaction = ["boire", 0, "[E] Boire"]
	hud.invite(_interaction[2] if not _interaction.is_empty() else "")


func _interagir() -> void:
	if _interaction.is_empty():
		return
	Reseau.action(_interaction[0], _interaction[1])
	if _interaction[0] in ["recolter", "boire"]:
		moi.frapper()
		if _interaction[0] == "recolter":
			var rp := visuel.position_ressource(_interaction[1])
			if rp != Vector3.INF:
				etat.angle = atan2(rp.x - etat.pos.x, rp.z - etat.pos.z)


func _sur_evenement(ev: Dictionary) -> void:
	hud.afficher_evenement(ev)
	match ev.t:
		"ressource":
			visuel.ressource_epuisee(int(ev.id), ev.epuisee)
		"coup":
			var rp := visuel.position_ressource(int(ev.id))
			var type: String = monde.ressources[int(ev.id)][1]
			visuel.eclats(rp, Color("a07850") if type in ["pin", "chene"] else (Color("909090") if type == "rocher" else Color("b3203f")))
			if _autres.has(int(ev.par)):
				_autres[int(ev.par)].frapper()
		"structure":
			visuel.ajouter_structure(ev.s)
		"chat":
			var qui: Personnage = moi if int(ev.de) == etat.id else _autres.get(int(ev.de))
			if qui and ev.mode != "hrp":
				qui.dire(("* " + ev.texte) if ev.mode == "emote" else ev.texte)


## Captures d'écran automatiques (tests) : --capture dossier [--vues "yaw,dist,attente;..."]
func _captures(args: Dictionary) -> void:
	var dossier: String = args.capture
	DirAccess.make_dir_recursive_absolute(dossier)
	var vues: Array = str(args.get("vues", "0.6,15,4")).split(";")
	for i in vues.size():
		var v: PackedStringArray = vues[i].split(",")
		_cam_yaw = float(v[0])
		_cam_dist = float(v[1])
		if v.size() > 3 and Reseau.simulation:
			var j: Dictionary = Reseau.simulation.joueurs[etat.id]
			j.pos = monde.position_3d(float(v[3]), float(v[4]))
			etat.recevoir_teleporte(j.pos, j.dernier_seq)
			_cam_cible = j.pos
		if v.size() > 5:
			visuel.regler_heure(float(v[5]))
			_heure_forcee = float(v[5])
		if v.size() > 6:
			_chercher_interaction()
			_interagir()
		await get_tree().create_timer(float(v[2])).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/vue_%d.png" % [dossier, i])
		print("capture %d : %d i/s, %d appels de dessin" % [i, Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


func _quitter() -> void:
	Reseau.quitter()
	get_tree().change_scene_to_file("res://scenes/accueil.tscn")
