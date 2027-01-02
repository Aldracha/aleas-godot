extends Node3D
## La partie : relie l'état reçu du serveur (EtatClient) à l'affichage (MondeVisuel, Personnage, Hud),
## lit les commandes du joueur et gère la caméra en vue de 3/4.

const NOMS_ACTIONS := {"branche": "Ramasser du bois mort", "cailloux": "Ramasser des cailloux", "pin": "Abattre le pin", "chene": "Abattre le chêne", "rocher": "Casser le rocher", "buisson_baies": "Cueillir les baies",
	"filon_cuivre": "Extraire le cuivre", "filon_etain": "Extraire l'étain", "filon_fer": "Extraire le fer", "filon_charbon": "Extraire le charbon", "filon_argent": "Extraire l'argent", "filon_or": "Extraire l'or"}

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
var _dernier_lever := 0
var _regard_envoye := 100.0
var _regard_t := 0
var _oeil := Vector3(0, 1.62, 0)  # yeux dans le repère du personnage (adouci)
var _rotation_souris := false
var _capture_auto := false        # captures d'écran automatiques (--capture) : on ne touche pas à la souris
var _acc_masque := 0.0
var vue_fp := false            # vue à la première personne (touche V, ou molette au plus près)
var _mouvement_ignore := false   # le premier mouvement après la capture de la souris peut être un grand saut
var _souris_prise := false       # navigateur : la souris était capturée à l'image précédente
var _souris_redemande := 0       # navigateur : prochaine demande de capture (ms)
var _attente_souris := 0
var _echap_jusqu := 0
var _cam_tangage := 0.0        # première personne : regarder en haut / en bas (radians)
var _grille := {}              # case de 8 m -> [id de ressource]
var _interaction := []         # [type, cible, texte]
var _acc_interaction := 0.0
var _heure_forcee := -1.0
var _construction := ""        # recette en cours de placement ("" = pas en mode construction)
var _cons_angle := 0.0
var _cons_pos := Vector2.ZERO
var _cons_ok := false
var _meuble_uid := -1          # mode construction pour poser un meuble (palier 2) : _construction == "meuble"
const NOMS_POSTES := {"etabli": "l'établi", "billot": "le billot", "metier_tisser": "le métier à tisser", "atelier": "l'atelier",
	"table_architecte": "la table d'architecte", "charbonniere": "la meule à charbon", "bas_fourneau": "le bas fourneau", "forge": "la forge", "chevalet": "le chevalet"}
var sons: Sons                      # tout ce qu'on entend
var arpenteur: Arpenteur            # tracé des parcelles ouvert (chaîne d'arpenteur)
var parcelles: ParcellesVisuel      # bornes, panneaux et limites (touche P)
var couture: AtelierCouture          # un vêtement en train (1er janvier)
var serrure: EcranCrochetage         # une serrure qu'on crochète (1er janvier)
var atelier: AtelierArt              # tableau, tapis ou bas-relief ouvert (lot 7 du 29/12)
var architecte: Architecte          # éditeur de plans ouvert (table d'architecte, ou agrandir un bâtiment)


func _ready() -> void:
	etat = Reseau.etat
	if etat == null or etat.id == 0:
		get_tree().change_scene_to_file.call_deferred("res://scenes/accueil.tscn")
		return
	monde = etat.monde
	_definir_touches()
	if Donnees.dessinee:                   # une carte dessinée (ou des retouches du val) : elle se construit derrière un voile
		EcranVoyage.montrer(get_tree(), str(etat.carte.get("titre", "")), "", true)
		var brut := Donnees.dessinee.brute()
		brut.menues = Donnees.monde.menues
		visuel = MondeVisuel.new(brut)
		visuel.creatif = not Donnees.dessinee.calque
	else:
		visuel = MondeVisuel.new(monde)
	add_child(visuel)
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 600.0
	add_child(camera)
	moi = Personnage.creer(_skin_de(etat.id), etat.pseudo)
	moi.soi = true
	add_child(moi)
	sons = Sons.new(etat, visuel)
	add_child(sons)
	if etat.vue_imposee == "fp":
		basculer_vue(true)
	hud = Hud.new(etat)
	sons.hud = hud
	add_child(hud)
	hud.interagir.connect(_interagir)
	hud.quitter.connect(_quitter)
	hud.demande_vue.connect(func(): basculer_vue(not vue_fp))
	hud.construire.connect(_entrer_construction)
	hud.poser_meuble.connect(_entrer_pose_meuble)
	hud.accrocher.connect(_entrer_accroche)
	hud.regarder.connect(regarder_oeuvre)
	visuel.demander_oeuvre = etat.demander_oeuvre
	etat.oeuvre_recue.connect(_sur_oeuvre)
	Patrons.connus.clear()                 # les numéros de patron sont ceux de ce monde-ci
	Patrons.demander_patron = etat.demander_patron
	hud.arpenter.connect(ouvrir_arpenteur)
	hud.arpenter_sur.connect(ouvrir_arpenteur)
	parcelles = ParcellesVisuel.new(etat)
	add_child(parcelles)
	for r in monde.ressources + monde.menues:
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
	etat.climat_change.connect(_appliquer_climat)
	_appliquer_climat()
	etat.joueur_arrive.connect(_creer_autre)
	etat.joueur_parti.connect(func(oid):
		if _autres.has(oid):
			_autres[oid].queue_free()
			_autres.erase(oid))
	Reseau.echec.connect(func(r):
		hud.toast(r)
		get_tree().create_timer(2.0).timeout.connect(_quitter))
	_cam_cible = etat.pos
	_cam_yaw = etat.angle + PI if etat.angle != 0.0 or Reseau.arrivees > 1 else _cam_yaw
	Reseau.ecran_de_voyage = _voyager
	_dessiner_la_carte()
	var args := preload("res://scripts/client/accueil.gd")._arguments()
	if args.has("capture"):
		_capture_auto = true
		etat.vue_imposee = ""         # captures : la caméra se place librement (la commande FP repasse aux yeux)
		basculer_vue(false)
		_captures(args)
	if Reseau.arrivees > 1:
		hud.journal("[i][color=#e8d090]Tu arrives : %s.[/color][/i]" % str(etat.carte.get("titre", "")))
		return
	if Donnees.carte_active != Cartes.PRINCIPALE:          # partie d'essai, commencée sur une carte dessinée
		hud.journal("[i][color=#e8d090]Tu te réveilles ici : %s.[/color][/i]" % str(etat.carte.get("titre", "")))
		return
	hud.journal("[i][color=#e8d090]Tu ouvres les yeux. L'herbe est humide, le ciel immense. Tu ne te souviens de rien.[/color][/i]")
	if not etat.veilleur_vu:
		hud.journal("[color=#c8c8c0]Approche-toi de la silhouette encapuchonnée près du feu et appuie sur E.[/color]")


# ================================================================ cartes dessinées, et voyage de l'une à l'autre
var vue: VueCreation                  # ce que le mode créatif a posé sur cette carte (null : rien)
var habitants: Habitants
var _dialogue_cree: DialogueCree
var _chemin_dit := ""


func parle_a_quelqu_un() -> bool:
	return _dialogue_cree != null and _dialogue_cree.visible


func _dessiner_la_carte() -> void:
	if Donnees.dessinee == null:
		EcranVoyage.lever()
		return
	vue = VueCreation.new(Donnees.dessinee.creation, visuel.monde, visuel)
	vue.jeu = true
	add_child(vue)
	vue.avance.connect(func(k, n): EcranVoyage.dire("%d %%" % (k * 100 / maxi(1, n))))
	await vue.tout()
	habitants = Habitants.new(vue, etat.batiments)
	add_child(habitants)
	_dialogue_cree = DialogueCree.new()
	add_child(_dialogue_cree)
	for k in 3:
		await get_tree().process_frame
	EcranVoyage.lever()


## On passe sur une autre carte : un voile, la carte se prépare, et le jeu recommence là-bas.
func _voyager(i: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	var v := EcranVoyage.montrer(get_tree(), str(i.titre))
	Reseau.pret.connect(func(_e): Reseau.get_tree().change_scene_to_file("res://scenes/jeu.tscn"), CONNECT_ONE_SHOT)
	v.pose.connect(func(): Reseau.arriver(i), CONNECT_ONE_SHOT)


func _sur_la_carte(delta: float) -> void:
	if vue and vue.sous != (etat.etage < 0) and not vue.noeuds.is_empty():
		vue.passer(etat.etage < 0, false)
	if vue:
		vue.regler_nuit(Lumieres.il_fait_nuit(_heure_forcee if _heure_forcee >= 0.0 else fmod(8.0 + etat.temps_estime() / etat.duree_jour * 24.0, 24.0), etat.climat))
	if habitants:
		habitants.animer(delta, etat.temps_estime(), moi.position, etat.etage, -camera.global_basis.z, _dialogue_cree.visible)
	if Donnees.dessinee and etat.etage <= 0:
		var p: Dictionary = Donnees.dessinee.passage_pres(Vector2(etat.pos.x, etat.pos.z), 24.0, etat.etage)
		var t := "" if p.is_empty() else "Au bout du chemin : %s" % (Cartes.titre(str(p.vers)) if str(p.vers) != "" else "rien encore")
		if t != _chemin_dit:
			_chemin_dit = t
			if t != "":
				hud.toast(t)


func _skin_de(id: int) -> String:
	if id == etat.id:
		return etat.skin
	return etat.autres[id].skin


func _creer_autre(oid: int) -> void:
	if _autres.has(oid) or not etat.autres.has(oid):
		return
	var p := Personnage.creer(etat.autres[oid].skin, etat.autres[oid].nom)
	p.visible = false
	add_child(p)
	p.tenir(str(etat.autres[oid].get("main", "")))
	_autres[oid] = p


func _definir_touches() -> void:
	# touches physiques : ZQSD sur AZERTY = WASD sur QWERTY
	var touches := {
		"avancer": [KEY_W, KEY_UP], "reculer": [KEY_S, KEY_DOWN], "gauche": [KEY_A, KEY_LEFT], "droite": [KEY_D, KEY_RIGHT],
		"courir": [KEY_SHIFT], "interagir": [KEY_E], "sac": [KEY_TAB, KEY_I], "assis": [KEY_C], "parler": [KEY_ENTER, KEY_KP_ENTER],
		"tourner_g": [KEY_Q], "tourner_d": [KEY_R], "perf": [KEY_F3], "menu": [KEY_ESCAPE], "perso": [KEY_K],
		"emotes": [KEY_G], "mj": [KEY_F10], "vue": [KEY_V], "carte": [KEY_SEMICOLON, KEY_M],
		"artisanat": [KEY_F], "batir": [KEY_B], "parcelles": [KEY_P], "torche": [KEY_L], "sauter": [KEY_SPACE],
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
	visuel.suivre_vehicules(func(id): return moi if id == etat.id else _autres.get(id), etat.structures, delta)
	# mon personnage : position interpolée entre deux pas de simulation (20 par seconde)
	var alpha := clampf(Reseau._acc_entree / Regles.PAS, 0.0, 1.0)
	var p := etat.pos_precedente.lerp(etat.pos, alpha)
	moi.position = p
	_regard(delta)
	var bouge := Reseau.entree_dir.length() > 0.05 and etat.pos.distance_to(etat.pos_precedente) > 0.001
	if bouge:
		moi.etat = Personnage.ETAT_COURSE if Reseau.entree_course and etat.jauges.endurance > 0 else Personnage.ETAT_MARCHE
	else:
		# posture, émote ou geste : l'état vient du serveur
		moi.etat = Personnage.ETAT_REPOS if etat.etat in [Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE, Personnage.ETAT_FUITE] else etat.etat
	if etat.mode == 2:
		moi.etat = Personnage.ETAT_PECHE if etat.etat == Personnage.ETAT_PECHE else Personnage.ETAT_RAME
	elif etat.mode == 1 and Regles.nage(monde, etat.batiments, p.x, p.z, etat.etage):
		moi.etat = Personnage.ETAT_NAGE
	if int(etat.liens.get(etat.id, {}).get("monte", 0)) != 0:
		moi.etat = Personnage.ETAT_MONTE
	moi.haut = etat.haut
	_vol(etat.id, moi, delta)
	visuel.avancer_fleches(delta)
	visuel.animer_portes(delta, _passants())
	visuel.animer_bouchon()
	_viser(delta)
	moi.tenir(str(etat.equipement.get("main", {}).get("o", "")) + ("/" + Lumieres.TORCHE if etat.equipement.get("main_g", {}).get("allume", false) else ""))
	_poser_sur_lit(moi)
	# les autres
	for oid in _autres:
		var pa := etat.position_autre(oid)
		var perso: Personnage = _autres[oid]
		perso.visible = not pa.is_empty() and (int(pa[3]) < 0) == (etat.etage < 0)
		if perso.visible:
			perso.position = pa[0]
			perso.rotation.y = lerp_angle(perso.rotation.y, pa[1], 1.0 - exp(-delta * 10.0))
			perso.etat = int(pa[2])
			perso.haut = int(etat.autres[oid].get("haut", 0))
			perso.etiquette.text = etat.autres[oid].nom
			_vol(oid, perso, delta)
			_poser_sur_lit(perso)
	_lier_betes(delta)
	_gerer_souris()
	_camera(delta)
	var c := etat.climat
	visuel.vue_fp = vue_fp
	visuel.passer_sous_terre(etat.etage < 0)
	_sur_la_carte(delta)
	parcelles.visible = etat.etage >= 0
	visuel.regler_heure(_heure_forcee if _heure_forcee >= 0.0 else fmod(8.0 + etat.temps_estime() / etat.duree_jour * 24.0, 24.0),
		float(c.get("lever", 6.0)), float(c.get("coucher", 18.0)))
	visuel.herbe.passants = [moi] + _autres.values()
	if visuel.precipitations:
		visuel.precipitations.position = _cam_cible       # autour du personnage, là où regarde la caméra
	_acc_interaction += delta
	_acc_masque += delta
	if _acc_masque > 0.2:
		_acc_masque = 0.0
		var maison := etat.batiments.dedans(etat.pos.x, etat.pos.z)
		visuel.entrer_maison(int(maison.id) if not maison.is_empty() else -1)
		var dedans := {} if vue_fp else maison
		visuel.masquer_dessus(int(dedans.id) if not dedans.is_empty() else -1, etat.etage)
	if _construction != "":
		_maj_construction()
	elif _acc_interaction > 0.15:
		_acc_interaction = 0.0
		_chercher_interaction()


func _entrees(delta: float) -> void:
	var dir := Vector2.ZERO
	var bloque := hud.chat_ouvert() or hud.dialogue_ouvert() or parle_a_quelqu_un() or _outil_ouvert() or hud.saisie_en_cours()
	if not bloque:
		dir = Vector2(Input.get_axis("gauche", "droite"), Input.get_axis("reculer", "avancer"))
		if hud.joystick and hud.joystick.direction.length() > 0.1:
			dir = Vector2(hud.joystick.direction.x, -hud.joystick.direction.y)
		var rot := (1.0 if Input.is_action_pressed("tourner_g") else 0.0) - (1.0 if Input.is_action_pressed("tourner_d") else 0.0)
		if _construction != "":
			_cons_angle += rot * delta * 2.0
			_mur_h = clampf(_mur_h + rot * delta * 1.2, 0.2, 2.8)
		else:
			_cam_yaw += rot * delta * 1.8
	# l'avant est la direction où regarde la caméra
	var avant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var droite := Vector2(cos(_cam_yaw), -sin(_cam_yaw))
	Reseau.entree_dir = (avant * dir.y + droite * dir.x).limit_length(1.0)
	if etat.etat in [Personnage.ETAT_ASSIS, Personnage.ETAT_ALLONGE]:
		# assis ou allongé : un pas demande d'abord de se relever (allongé -> assis -> debout), puis on marche
		if Reseau.entree_dir.length() > 0.05 and Time.get_ticks_msec() - _dernier_lever > 400:
			_dernier_lever = Time.get_ticks_msec()
			Reseau.action("se_lever", 0)
		Reseau.entree_dir = Vector2.ZERO
	if not hud.joystick:
		Reseau.entree_course = Input.is_action_pressed("courir") and not bloque


## À la première personne, le corps se tourne vers là où l'on regarde (et les autres le voient) ; sinon, vers sa marche.
func _regard(delta: float) -> void:
	var posture := etat.etat in [Personnage.ETAT_ASSIS, Personnage.ETAT_ALLONGE]
	if vue_fp and not posture:
		var a := wrapf(_cam_yaw + PI, -PI, PI)
		etat.angle = a
		moi.rotation.y = a
		var depuis := Time.get_ticks_msec() - _regard_t
		if (absf(angle_difference(a, _regard_envoye)) > 0.06 and depuis > 90) or (Reseau.entree_dir.length() > 0.05 and depuis > 900):
			_regard_envoye = a
			_regard_t = Time.get_ticks_msec()
			Reseau.regarder(a)
	else:
		moi.rotation.y = lerp_angle(moi.rotation.y, etat.angle, 1.0 - exp(-delta * 14.0))


## Vue à la première personne : on voit par les yeux du personnage (rien derrière soi, pas par-dessus les murs).
func basculer_vue(fp: bool) -> void:
	if vue_imposee():
		fp = true
	vue_fp = fp
	# on voit son propre corps (bras, outils, jambes) ; seule la tête est cachée
	moi.dans_les_yeux = fp
	moi.montrer_tete(not fp)
	moi.etiquette.visible = not fp
	camera.near = 0.05 if fp else 0.05
	camera.fov = 70.0 if fp else 50.0
	if fp:
		_cam_tangage = -0.1
	elif _cam_dist < 7.0:
		_cam_dist = 9.0


## Allongé sur un lit : le corps est posé sur le matelas, dans l'axe du lit (le serveur place les hanches : Simulation.HANCHES_AU_LIT).
func _poser_sur_lit(p: Personnage) -> void:
	p.siege = false
	if not p.etat in [Personnage.ETAT_ALLONGE, Personnage.ETAT_ASSIS]:
		return
	for s in etat.structures.values():
		var usage: String = Donnees.meubles.types.get(s.type, {}).get("usage", "")
		if (s.type == "tabouret" or usage == "assise") and p.etat == Personnage.ETAT_ASSIS and int(s.get("etage", 0)) == int(p.get_meta("etage", etat.etage)) \
				and Vector2(float(s.x), float(s.z)).distance_to(Vector2(p.position.x, p.position.z)) < (0.4 if s.type != "banc" else 0.6):
			p.siege = true          # assis sur un tabouret, pas par terre
			p.position.y += 0.437 * (1.0 - p.scale.y)      # petits et grands s'assoient à la même hauteur
			return
		if s.type != "lit" and usage != "lit":
			continue
		var a := float(s.get("angle", 0.0))
		var hanches := Vector2(float(s.x) + sin(a) * Simulation.HANCHES_AU_LIT, float(s.z) + cos(a) * Simulation.HANCHES_AU_LIT)
		if hanches.distance_to(Vector2(p.position.x, p.position.z)) < 0.5:
			p.position.y = float(s.get("y", monde.hauteur(s.x, s.z))) + 0.44
			p.rotation.y = a
			return


## Vue à la première personne imposée (par défaut) : seul le MJ (rôle « mj ») peut passer en 3e personne.
func vue_imposee() -> bool:
	return etat.vue_imposee == "fp" and etat.role == "joueur"


## Souris capturée en vue à la première personne, comme dans un FPS : la caméra suit la souris sans clic.
## Libérée dès qu'un menu, le chat, un dialogue, la carte ou la roue des émotes est ouvert, ou tant qu'on tient Alt.
func _gerer_souris() -> void:
	if _capture_auto:
		return
	var capturer := vue_fp and not hud.ui_ouverte() and not parle_a_quelqu_un() and not _outil_ouvert() and not Input.is_key_pressed(KEY_ALT) \
		and get_window().has_focus()
	var voulu := Input.MOUSE_MODE_CAPTURED if capturer else Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("web"):
		_gerer_souris_web(capturer, voulu)
	elif Input.mouse_mode != voulu:
		Input.mouse_mode = voulu
		_mouvement_ignore = true


## Dans un navigateur, Échap rend la souris sans prévenir le jeu : on le prend comme un appui sur Échap (menu). Et la
## souris ne se reprend qu'après un clic : on le dit au joueur, et on ne redemande pas à chaque image.
func _gerer_souris_web(capturer: bool, voulu: int) -> void:
	var prise := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var t := Time.get_ticks_msec()
	if prise and not _souris_prise:
		_mouvement_ignore = true
	if _souris_prise and not prise and capturer:
		_souris_prise = false
		_echap_jusqu = t + 300          # certains navigateurs envoient aussi la touche : ne pas refermer aussitôt
		_echap()
		return
	_souris_prise = prise
	if Input.mouse_mode == voulu:
		_attente_souris = 0
		return
	if not capturer:
		_souris_prise = false
		Input.mouse_mode = voulu
	elif t >= _souris_redemande:
		_souris_redemande = t + 250
		Input.mouse_mode = voulu
		_attente_souris += 1
		if _attente_souris % 12 == 4 and not DisplayServer.is_touchscreen_available():
			hud.toast("Clique dans le jeu pour regarder autour de toi.")


## Échap : ferme ce qui est ouvert, sinon ouvre le menu.
func _echap() -> void:
	if _construction != "":
		_sortir_construction()
	elif not etat.bornage.is_empty():
		Reseau.action_ext("bor_abandonner", [])
	elif hud.carte_ouverte():
		hud.basculer_carte(0.0)
	elif hud.panneau_ouvert():
		hud.fermer_panneau()
	else:
		hud.basculer("menu")


var _cam_leve := 0.0                # ce que la caméra ajoute à son inclinaison pour voir par-dessus les toits
var _cam_part := 1.0                # part de la distance voulue
var _cam_voulu := [0.0, 1.0]
var _cam_attente := 0.0


func _camera(delta: float) -> void:
	if vue_fp:
		# les yeux suivent la posture : plus bas assis ou à genoux, à la tête quand on est allongé
		_oeil = _oeil.lerp(moi.yeux(), 1.0 - exp(-delta * 10.0))
		var oeil := moi.position + _oeil.rotated(Vector3.UP, moi.rotation.y)
		_cam_cible = oeil
		camera.position = oeil
		var devant := Vector3(-sin(_cam_yaw) * cos(_cam_tangage), sin(_cam_tangage), -cos(_cam_yaw) * cos(_cam_tangage))
		camera.look_at(oeil + devant, Vector3.UP)
		return
	_cam_cible = _cam_cible.lerp(moi.position + Vector3(0, 1.4, 0), 1.0 - exp(-delta * 8.0))
	var dist := _cam_dist if etat.etage >= 0 else minf(_cam_dist, 11.0)          # sous terre, on voit la galerie d'en haut
	var tangage := deg_to_rad(lerpf(22.0, 50.0, inverse_lerp(6.0, 40.0, _cam_dist)) if etat.etage >= 0 else 52.0)
	if etat.etage >= 0:
		_degager_vue(tangage, dist, delta)
		tangage += _cam_leve
		dist *= _cam_part
	var offset := Vector3(sin(_cam_yaw) * cos(tangage), sin(tangage), cos(_cam_yaw) * cos(tangage)) * dist
	var pos := _cam_cible + offset
	if etat.etage >= 0:
		pos.y = maxf(pos.y, monde.hauteur(pos.x, pos.z) + 1.2)
	camera.position = pos
	camera.look_at(_cam_cible, Vector3.UP)


## Entre les maisons, la caméra se relève pour voir par-dessus les toits ; si cela ne suffit pas, elle se rapproche.
func _degager_vue(tangage: float, dist: float, delta: float) -> void:
	_cam_attente -= delta
	if _cam_attente <= 0.0:
		_cam_attente = 0.12
		var chez: Dictionary = etat.batiments.dedans(moi.position.x, moi.position.z)
		var sauf := int(chez.id) if not chez.is_empty() else -1
		var mieux := -10.0
		var voulu := [0.0, 1.0]
		var plus := 0.0
		while tangage + plus < deg_to_rad(86.0) or plus == 0.0:
			var libre := _distance_libre(tangage + plus, dist, sauf)
			# trop près, on ne voit plus qu'une nuque ou l'intérieur d'un mur : mieux vaut regarder d'en haut
			var note := minf(libre / dist, 0.96) - plus * 0.35 - maxf(3.5 - libre, 0.0) * 0.3
			if note > mieux:
				mieux = note
				voulu = [plus, clampf(libre / dist, 1.6 / dist, 1.0)]
			if libre >= dist:
				break
			plus += deg_to_rad(8.0)
		_cam_voulu = voulu
	var f := 1.0 - exp(-delta * 5.0)
	_cam_leve = lerpf(_cam_leve, float(_cam_voulu[0]), f)
	_cam_part = lerpf(_cam_part, float(_cam_voulu[1]), f)


func _distance_libre(tangage: float, dist: float, sauf: int) -> float:
	var axe := Vector3(sin(_cam_yaw) * cos(tangage), sin(tangage), cos(_cam_yaw) * cos(tangage))
	# un peu plus loin et plus bas que le regard : l'avancée des toits ne doit pas cacher le personnage non plus
	var garde := Vector3(sin(_cam_yaw) * 0.7, -1.0, cos(_cam_yaw) * 0.7)
	var cote := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw)) * 0.4
	var d := 1.0
	while d < dist:
		var q := _cam_cible + axe * d + garde * minf(1.0, d * 0.4)
		if etat.batiments.plein(q + cote, sauf) or etat.batiments.plein(q - cote, sauf):
			return maxf(d - 0.6, 0.0)
		d += 0.5
	return dist


func _unhandled_input(e: InputEvent) -> void:
	if hud.saisie_en_cours() and e.is_action_pressed("menu"):
		hud.fermer_panneau()
		return
	if hud.chat_ouvert() or _outil_ouvert() or hud.saisie_en_cours():
		return
	if e.is_action_pressed("parler"):
		hud.ouvrir_chat()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("interagir"):
		if hud.dialogue_ouvert():
			hud.dialogue_suivant()
		elif _construction != "":
			_valider_construction()
		else:
			_interagir()
	elif not etat.bornage.is_empty() and e is InputEventKey and e.pressed and e.keycode == KEY_BACKSPACE:
		Reseau.action_ext("bor_oter", [])
	elif e.is_action_pressed("sac"):
		hud.basculer("sac")
	elif e.is_action_pressed("artisanat"):
		hud.basculer("artisanat")
	elif e.is_action_pressed("batir"):
		hud.basculer("batir")
	elif e.is_action_pressed("parcelles"):
		hud.toast("Limites des parcelles : vert à toi, jaune à vendre, rouge à quelqu'un, gris à la ville." if parcelles.basculer() else "Limites cachées.")
	elif e.is_action_pressed("torche"):
		Reseau.action_ext("torche", [])
	elif e.is_action_pressed("perso"):
		hud.basculer("perso")
	elif e.is_action_pressed("sauter"):
		_sauter()
	elif e.is_action_pressed("assis"):
		Reseau.action("s_asseoir", 0)
	elif e.is_action_pressed("perf"):
		hud.basculer_perf()
	elif e.is_action_pressed("emotes"):
		hud.basculer_emotes()
	elif e.is_action_pressed("mj"):
		hud.basculer("mj")
	elif e.is_action_pressed("vue"):
		if vue_imposee():
			hud.toast("Vue à la première personne (la vue extérieure est réservée aux MJ).")
		else:
			basculer_vue(not vue_fp)
	elif e.is_action_pressed("carte"):
		hud.basculer_carte(_cam_yaw)
	elif e.is_action_pressed("menu"):
		if Time.get_ticks_msec() > _echap_jusqu:
			_echap()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_rotation_souris = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed and _construction != "":
			_valider_construction()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_clic(e.pressed)
		elif (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN) and hud.ui_ouverte():
			pass          # un menu est ouvert : la molette ne sert qu'à lui (pas de zoom)
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			if _construction != "":
				_cons_angle += PI / 12.0 if _construction.begins_with("plan:") else 0.2
				_mur_h = minf(_mur_h + 0.1, 2.8)
			elif not vue_fp:
				if _cam_dist <= 6.01:
					basculer_vue(true)          # molette au plus près : on entre dans la tête du personnage
				_cam_dist = clampf(_cam_dist * 0.9, 6.0, 40.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			if _construction != "":
				_cons_angle -= PI / 12.0 if _construction.begins_with("plan:") else 0.2
				_mur_h = maxf(_mur_h - 0.1, 0.2)
			elif vue_fp:
				if not vue_imposee():
					basculer_vue(false)
			else:
				_cam_dist = clampf(_cam_dist * 1.1, 6.0, 40.0)
	elif e is InputEventMouseMotion and (_rotation_souris or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		if _mouvement_ignore or absf(e.relative.x) + absf(e.relative.y) > 700.0:
			_mouvement_ignore = false          # saut du curseur, pas un geste de la main
			return
		_cam_yaw -= e.relative.x * 0.006
		if vue_fp:
			_cam_tangage = clampf(_cam_tangage - e.relative.y * 0.005, -1.3, 1.3)
	elif e is InputEventScreenDrag and e.position.x > get_viewport().get_visible_rect().size.x * 0.5:
		_cam_yaw -= e.relative.x * 0.008
		if vue_fp:
			_cam_tangage = clampf(_cam_tangage - e.relative.y * 0.006, -1.3, 1.3)
		else:
			_cam_dist = clampf(_cam_dist + e.relative.y * 0.05, 6.0, 40.0)


# ================================================================ montures et attelages (lot 7)
var _avant_lien := {}            # joueur -> [position, vitesse lissée]


## La monture est sous son cavalier (qu'on hausse à la hauteur du dos), la bête de trait entre lui et la carriole.
func _lier_betes(delta: float) -> void:
	for jid in etat.liens:
		var l: Dictionary = etat.liens[jid]
		var p: Personnage = moi if int(jid) == etat.id else _autres.get(int(jid))
		if p == null or not p.visible:
			continue
		var m := int(l.get("monte", 0))
		var a := int(l.get("attele", 0))
		if m == 0 and a == 0:
			continue
		var b: Personnage = _autres.get(m if m != 0 else a)
		if b == null:
			continue
		var av: Array = _avant_lien.get(jid, [p.position, 0.0])
		var v := Vector2(p.position.x - av[0].x, p.position.z - av[0].z).length() / maxf(delta, 0.001)
		av = [p.position, lerpf(float(av[1]), v, 1.0 - exp(-delta * 8.0))]
		_avant_lien[jid] = av
		b.visible = true
		b.etat = Personnage.ETAT_REPOS if float(av[1]) < 0.4 else (Personnage.ETAT_COURSE if float(av[1]) > 7.0 else Personnage.ETAT_MARCHE)
		if m != 0:
			b.rotation.y = p.rotation.y
			b.position = p.position
			b.etiquette.visible = false
			var esp := str(etat.autres[m].skin).substr(5).split("~")[0]
			p.position.y += float(Donnees.elevage.especes.get(esp, {}).get("monture", {}).get("selle", 0.8)) + absf(sin(Time.get_ticks_msec() / 110.0)) * 0.05 * clampf(float(av[1]) / 6.0, 0.0, 1.0)
		else:
			b.rotation.y = lerp_angle(b.rotation.y, p.rotation.y, 1.0 - exp(-delta * 6.0))
			var q := p.position - Vector3(sin(b.rotation.y), 0, cos(b.rotation.y)) * 1.9
			b.position = Vector3(q.x, monde.hauteur(q.x, q.z), q.z)


# ================================================================ sauter, tomber, viser (lot 6)
var _vols := {}                # id -> {t, duree, de?, a?} : saut sur place, ou chute
var _bande := -1.0             # arc bandé : 0 à 1 (−1 : non)


func _sauter() -> void:
	if etat.etat in [Personnage.ETAT_ASSIS, Personnage.ETAT_ALLONGE, Personnage.ETAT_NAGE] or _vols.has(etat.id):
		return
	Reseau.action_ext("sauter", [wrapf(_cam_yaw + PI, -PI, PI) if vue_fp else etat.angle])
	if etat.etage == 0 and etat.mode != 2 and etat.jauges.endurance >= float(Donnees.chasse.saut.endurance) and etat.tire == 0:
		_vols[etat.id] = {"t": 0.0, "duree": float(Donnees.chasse.saut.duree_s)}


## Saut ou chute en cours : décale le personnage (et les yeux) par rapport à sa position au sol.
func _vol(id: int, p: Personnage, delta: float) -> void:
	if not _vols.has(id):
		if id != etat.id and p.etat == Personnage.ETAT_SAUT:
			_vols[id] = {"t": 0.0, "duree": float(Donnees.chasse.saut.duree_s)}
		else:
			return
	var v: Dictionary = _vols[id]
	v.t += delta
	var u := clampf(float(v.t) / float(v.duree), 0.0, 1.0)
	if v.has("de"):
		var de: Vector3 = v.de
		var a: Vector3 = v.a
		p.position = Vector3(lerpf(de.x, a.x, minf(1.0, u * 1.6)), 0, lerpf(de.z, a.z, minf(1.0, u * 1.6)))
		p.position.y = de.y + 0.5 * sin(minf(u * 5.0, PI)) * (1.0 - u) - (de.y - a.y) * u * u
	else:
		p.position.y += 4.0 * u * (1.0 - u) * float(Donnees.chasse.saut.hauteur)
	if u < 1.0:
		p.etat = Personnage.ETAT_SAUT
	elif p.etat != Personnage.ETAT_SAUT or id == etat.id or v.has("de"):
		_vols.erase(id)


func _a_un_arc() -> bool:
	return Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).has("tir")


## Clic gauche : bander puis tirer avec un arc ; sinon frapper ce qu'on a devant soi.
## Les PNJ poussent les portes en passant (les joueurs, eux, les ouvrent d'un clic).
func _passants() -> Array:
	var r := []
	for oid in _autres:
		var a: Dictionary = etat.autres.get(oid, {})
		if a.get("pnj", false) and not a.get("bandit", false) and not str(a.get("skin", "")).begins_with("bete_") and _autres[oid].visible:
			r.append(_autres[oid].position)
	return r


## La porte devant soi : [id du bâtiment, rang du module, distance], ou [].
func _porte_visee() -> Array:
	var ici := Vector2(etat.pos.x, etat.pos.z)
	var devant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw)) if vue_fp else Vector2(sin(etat.angle), cos(etat.angle))
	var res := []
	var mieux := float(Donnees.portes_.reglages.portee) - 0.3
	for b in etat.batiments._proche(ici).b:
		var sb: Dictionary = b.s
		for k in sb.modules.size():
			var m: Dictionary = sb.modules[k]
			if not Portes.est_porte(m) or int(m.n) != etat.etage:
				continue
			var q := Batiments.position_module(sb, m)
			var d := ici.distance_to(q)
			if d < mieux and (d < 0.5 or (q - ici).normalized().dot(devant) > 0.45):
				mieux = d
				res = [int(sb.id), k, d]
	return res


func _clic(appuye: bool) -> void:
	if hud.ui_ouverte() or etat.mode == 2:
		_bande = -1.0
		return
	if not etat.bornage.is_empty():
		if appuye:
			_interagir()
		return
	if appuye and _bande < 0.0:
		var pv := _porte_visee()
		if not pv.is_empty():
			Reseau.action_ext("porte", [pv[0], pv[1]])
			return
	if _a_un_arc():
		if appuye:
			if int(etat.inventaire.get("Item_Mun_Fleche", 0)) <= 0:
				hud.toast("Tu n'as plus de flèches.")
				return
			_bande = 0.0
			moi.frapper("arc")
		elif _bande >= 0.0:
			var d := -camera.global_transform.basis.z
			if not vue_fp:
				d = Vector3(sin(etat.angle), 0.08, cos(etat.angle))
			Reseau.action_ext("tirer", [d.x, d.y, d.z, maxf(_bande, 0.15)])
			_bande = -1.0
		return
	if not appuye:
		return
	var devant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw)) if vue_fp else Vector2(sin(etat.angle), cos(etat.angle))
	var mieux := -1
	var dmin := float(Donnees.faune.reglages.portee_attaque) + 0.3
	for oid in _autres:
		var sk: String = str(etat.autres[oid].get("skin", ""))
		if not (sk.begins_with("bete_") or etat.autres[oid].get("bandit", false)) or _de_ferme(sk):
			continue
		var pb := etat.position_autre(oid)
		if pb.is_empty():
			continue
		var e := Vector2(pb[0].x - etat.pos.x, pb[0].z - etat.pos.z)
		if e.length() < dmin and e.normalized().dot(devant) > 0.3:
			dmin = e.length()
			mieux = oid
	moi.frapper()
	if mieux >= 0:
		Reseau.action("attaquer", mieux)


func _viser(delta: float) -> void:
	var arc := _a_un_arc() and vue_fp and not hud.ui_ouverte() and etat.mode != 2
	if _bande >= 0.0:
		_bande = minf(1.0, _bande + delta / float(Donnees.chasse.arc.bande_s))
		if moi._action_t < 0.2:
			moi._action_t = 0.25             # garde l'arc bandé à l'écran tant qu'on tient
	hud.reticule((maxf(_bande, 0.0)) if arc else -1.0)
	camera.fov = lerpf(camera.fov, 70.0 * (1.0 - 0.22 * maxf(_bande, 0.0)), 1.0 - exp(-delta * 8.0)) if vue_fp else camera.fov


func _de_ferme(sk: String) -> bool:
	return sk.begins_with("bete_") and Donnees.elevage.get("especes", {}).has(sk.substr(5).split("~")[0])


func _liee(oid: int) -> bool:
	return etat.liens.values().any(func(l): return int(l.get("monte", 0)) == oid or int(l.get("attele", 0)) == oid)


# ================================================================ interactions
func _chercher_interaction() -> void:
	var p := etat.pos
	var ici := Vector2(p.x, p.z)
	var A: Dictionary = Donnees.regles.actions
	_interaction = []
	if etat.etat == Personnage.ETAT_PECHE:
		_interaction = ["pecher", 0, "[E] Ferrer !" if visuel._bouchon_mord else "[E] Relever la ligne"]
		hud.invite(_interaction[2])
		return
	# 1) les personnes et la réserve : on prend la PLUS PROCHE (pas un ordre fixe)
	var candidats := []      # [distance, interaction]
	var v := monde.point("veilleur")
	if ici.distance_to(v) < A.portee_veilleur:
		candidats.append([ici.distance_to(v), ["veilleur", 0, "[E] Parler au Veilleur"]])
	for qui in ["marchande", "intendant"]:
		var d_pnj := ici.distance_to(monde.point(qui))
		if d_pnj < A.portee_veilleur:
			candidats.append([d_pnj, ["parler", qui, "[E] Parler à %s" % Donnees.village.pnj[qui].nom]])
	if habitants and habitants.vise != 0:
		candidats.append([1.2, ["habitant", habitants.vise, "[E] Parler à %s" % habitants.nom(habitants.vise)]])
	if Donnees.dessinee and etat.etage <= 0:
		var pp: Dictionary = Donnees.dessinee.passage_pres(ici, 6.5, etat.etage)
		if not pp.is_empty():
			candidats.append([3.0, ["chemin", 0, "[E] Prendre le chemin : %s" % Cartes.titre(str(pp.vers))]])
	if not Donnees.parcelles.is_empty():
		var d_pv := ici.distance_to(Vector2(float(Donnees.parcelles.prevot.x), float(Donnees.parcelles.prevot.z)))
		if d_pv < A.portee_veilleur:
			candidats.append([d_pv, ["parler", "prevot", "[E] Parler au greffier"]])
		var d_el := ici.distance_to(Vector2(float(Donnees.elevage.eleveuse.x), float(Donnees.elevage.eleveuse.z)))
		if d_el < A.portee_veilleur:
			candidats.append([d_el, ["parler", "eleveuse", "[E] Parler à Odile l'éleveuse"]])
		var barb: Dictionary = Donnees.apparence.barbier
		var d_ba := ici.distance_to(Vector2(float(barb.x), float(barb.z)))
		if d_ba < A.portee_veilleur:
			candidats.append([d_ba, ["parler", "barbiere", "[E] Parler à %s" % barb.nom]])
		var d_reg := ici.distance_to(Vector2(float(Donnees.parcelles.registre.x), float(Donnees.parcelles.registre.z)))
		if d_reg < 2.0:
			candidats.append([d_reg, ["cadastre", ["registre", ""], "[E] Consulter le registre des terres"]])
	for id in Donnees.maitres.maitres:
		var m: Dictionary = Donnees.maitres.maitres[id]
		if m.has("pos"):
			var d_m := ici.distance_to(Vector2(float(m.pos[0]), float(m.pos[1])))
			if d_m < A.portee_veilleur:
				candidats.append([d_m, ["parler", id, "[E] Parler à %s" % m.nom]])
	for lieu in Donnees.foi.lieux_sacres:
		var ls: Dictionary = Donnees.foi.lieux_sacres[lieu]
		var d_l := ici.distance_to(Vector2(float(ls.x), float(ls.z)))
		if d_l < Foi.PORTEE:
			candidats.append([d_l, ["autel", lieu, "[E] S'approcher de l'autel"]])
	for p_pub in Artisanat.postes_du_village(monde):
		var d_p := ici.distance_to(Vector2(p_pub.x, p_pub.z))
		if d_p < A.portee_station:
			var lib_p: String = "[E] Dessiner un plan (table d'architecte)" if p_pub.type == "table_architecte" else ("[E] Travailler à %s du village" % NOMS_POSTES[p_pub.type]).replace("à le ", "au ")
			candidats.append([d_p + 0.3, ["poste", p_pub.type, lib_p]])
	for s in etat.structures.values():
		var d_s := ici.distance_to(Vector2(s.x, s.z))
		var emprise := float(Donnees.recettes.get(s.type, {}).get("emprise", 0.6))
		if s.type in ["reserve"] and d_s < A.portee_station:
			var a_moi: bool = s.get("proprio", "") == etat.cle
			candidats.append([d_s + 0.5, ["ouvrir_reserve", int(s.id), "[E] Ouvrir %s" % ("ta réserve" if a_moi else "la réserve de " + str(s.get("par", "?")))]])
		elif s.type == "feu_de_camp" and d_s < 2.0:
			candidats.append([d_s + 0.4, ["examiner", int(s.id), "[E] Le feu de camp%s" % (" (éteint)" if s.get("eteint", false) else "")]])
		elif s.type == "abri" and s.has("fin_reelle") and d_s < 2.4:
			candidats.append([d_s + 1.0, ["examiner", int(s.id), "[E] Abri de fortune"]])
		elif s.type == "corps" and d_s < float(Donnees.depouilles.reglages.portee) and int(s.get("etage", 0)) == etat.etage and not s.has("tireur"):
			if not s.get("os", false):
				candidats.append([d_s - 0.2, ["examiner", int(s.id), "[E] %s" % (("Dépecer : " if s.genre == "bete" else "Le corps : ") + str(s.nom).to_lower())]])
		elif s.type == "tombe" and d_s < 1.8:
			candidats.append([d_s + 0.4, ["examiner", int(s.id), "[E] Lire la tombe"]])
		elif (Lumieres.est_lumiere(s) or Lumieres.est_foyer(s)) and d_s < 2.2 and (int(s.get("bat", -1)) < 0 or int(s.get("etage", 0)) == etat.etage):
			candidats.append([d_s + 0.5, ["examiner", int(s.id), "[E] %s%s" % [(Donnees.lumieres.foyers if Lumieres.est_foyer(s) else Donnees.lumieres.lumieres)[s.type].nom, (" (froide)" if s.type == "cheminee" else " (froid)") if s.get("eteint", false) else ""]]])
		elif s.type == "fleche" and d_s < 1.6:
			candidats.append([d_s + 0.3, ["ramasser_fleche", int(s.id), "[E] Reprendre la flèche"]])
		elif Elevage.est_enclos(s) and d_s < float(Donnees.elevage.enclos[s.type].rayon) + 1.2:
			candidats.append([maxf(d_s, 1.9) + 0.5, ["examiner", int(s.id), "[E] %s%s" % [Donnees.elevage.enclos[s.type].nom, "" if s.get("proprio", "") == etat.cle else " de " + str(s.get("par", "?"))]]])
		elif Chasse.est_piege(s) and d_s < 2.4:
			candidats.append([d_s, ["examiner", int(s.id), "[E] %s%s" % [Donnees.chasse.pieges[s.type].nom, " : une prise !" if str(s.get("prise", "")) != "" else ""]]])
		elif s.type == "ballot" and d_s < 1.8 and int(s.get("etage", 0)) == etat.etage:
			candidats.append([d_s, ["ouvrir_reserve", int(s.id), "[E] Ballot posé à terre"]])
		elif Donnees.charges.vehicules.has(s.type) and not s.has("tireur") and etat.tire == 0 and d_s < (3.6 if s.type == "barque" else 2.2):
			candidats.append([d_s + 0.2, ["examiner", int(s.id), "[E] %s%s" % [Donnees.charges.vehicules[s.type].nom, "" if s.get("proprio", "") == etat.cle else " de " + str(s.get("par", "?"))]]])
		elif s.type == "comptoir" and d_s < 2.4 and int(s.get("etage", 0)) == etat.etage:
			candidats.append([d_s - 0.3, ["examiner", int(s.id), "[E] %s" % ("Ton comptoir" if s.get("proprio", "") == etat.cle else "Acheter au comptoir de " + str(s.get("par", "?")))]])
		elif s.type in ["chevalet", "tableau", "tapis", "relief"] and int(s.get("etage", 0)) == etat.etage and d_s < (2.0 if s.type != "tapis" else 1.2):
			candidats.append([d_s + (1.2 if s.type == "tapis" else 0.4), ["examiner", int(s.id), "[E] %s" % {"chevalet": "Le chevalet", "tableau": "Regarder le tableau", "tapis": "Regarder le tapis",
				"relief": "Regarder le bas-relief"}[s.type]]])
		elif Donnees.meubles.types.has(s.type) and not Lumieres.est_lumiere(s) and int(s.get("etage", 0)) == etat.etage and d_s < 2.0:
			var M: Dictionary = Donnees.meubles.types[s.type]
			candidats.append([d_s + (0.2 if M.usage != "decor" else 1.0), ["examiner", int(s.id), "[E] %s : %s" % [{"assise": "S'asseoir", "rangement": "Ouvrir", "lit": "Se coucher", "decor": "Voir"}[M.usage], str(M.nom).to_lower()]]])
		elif s.type in NOMS_POSTES and d_s < A.portee_station + emprise:
			candidats.append([d_s + 0.6, ["poste", s.type, ("[E] Travailler à %s" % NOMS_POSTES[s.type]).replace("à le ", "au ")]])
		elif s.type in ["champ", "lit", "coffre", "table", "tabouret", "boite_aux_lettres"] and int(s.get("etage", 0)) == etat.etage \
				and d_s < (A.portee_station + emprise * 0.8 if s.type == "champ" else 2.2):
			var libelle: String = {"champ": "le champ", "lit": "le lit", "coffre": "le coffre", "table": "la table", "tabouret": "le tabouret",
				"boite_aux_lettres": "ta boîte aux lettres" if s.get("proprio", "") == etat.cle else ("la boîte aux lettres (logement libre)" if s.get("proprio", "") == "" else "la boîte aux lettres de " + str(s.get("par", "?")))}[s.type]
			candidats.append([d_s + (1.5 if s.type == "champ" else (0.7 if s.get("fixe", false) else -0.3)), ["examiner", int(s.id), "[E] Voir %s" % libelle]])
	# construction : chantiers et bâtiments, escaliers et échelles
	for b in etat.batiments.tous():
		var sb: Dictionary = b.s
		for k in sb.modules.size():
			var mo: Dictionary = sb.modules[k]
			if mo.t != "echelle" or not Batiments.bati(mo):
				continue            # un escalier se monte en marchant
			var nom_acces := "l'escalier" if mo.t == "escalier" else "l'échelle"
			var bas := Batiments.centre_case(sb, int(mo.i), int(mo.j))
			var hk := Batiments.arrivee_haut(mo)
			var haut := Batiments.centre_case(sb, hk.x, hk.y)
			if etat.etage == int(mo.n) and ici.distance_to(bas) < 1.6:
				candidats.append([ici.distance_to(bas), ["acces", [int(sb.id), k], "[E] Monter par %s" % nom_acces]])
			elif etat.etage == int(mo.n) + 1 and ici.distance_to(haut) < 1.6:
				candidats.append([ici.distance_to(haut), ["acces", [int(sb.id), k], "[E] Descendre par %s" % nom_acces]])
	# bâtiments : un chantier s'examine de près ; un bâtiment fini, seulement à sa porte (les siens et ceux de la ville),
	# pour ne pas avoir « [E] » partout à l'intérieur et laisser la main aux meubles
	for s in etat.structures.values():
		if not Batiments.est_batiment(s) or etat.etage != 0:
			continue
		if s.type == "chantier":
			var d_c := Batiments.distance(s, ici.x, ici.y)
			if d_c < 1.8:
				candidats.append([d_c + 1.2, ["examiner", int(s.id), "[E] Chantier : %s (%d %%)" % [s.nom, roundi(Chantiers.avancement(s) * 100.0)]]])
			continue
		var logement: bool = not s.get("a_louer", {}).is_empty() or s.get("occupants", {}).values().any(func(o): return o.get("cle", "") == etat.cle)
		var cles_ici: bool = Portes.numeros(s).any(func(num): return Portes.a_la_cle(etat.inventaire, num))
		if s.get("proprio", "") != etat.cle and not Capitale.est_ville(s) and not logement and not cles_ici:
			continue
		if Vector2(s.x, s.z).distance_to(ici) > 20.0:
			continue
		for mo in s.modules:
			if int(mo.n) == 0 and str(mo.t).ends_with("_porte") and Batiments.bati(mo):
				var d_porte := ici.distance_to(Batiments.position_module(s, mo))
				if d_porte < 1.4:
					# maison à vendre : c'est son panneau qui répond ; dans les deux cas, on laisse passer les gens d'abord
					var libre: bool = Capitale.est_ville(s) and s.get("proprio", "") == ""
					candidats.append([d_porte + (2.4 if libre else 0.8), ["examiner", int(s.id), "[E] %s" % s.nom]])
					break
	# panneau d'une parcelle à vendre ; borne de la sienne (ou d'une autre, pour savoir à qui elle est)
	if etat.etage == 0:
		for pa_c in etat.cadastre.proches(ici, 3.0):
			if pa_c.zone != "ville" and not parcelles.limites:
				continue                       # hors des murs, rien ne dépasse : les limites se montrent avec P
			if pa_c.statut == "a_vendre":
				var d_pa := ici.distance_to(Cadastre.panneau(pa_c))
				if d_pa < float(Cadastre.reg("portee_panneau")):
					candidats.append([d_pa + (1.7 if pa_c.has("bat") else 0.4), ["cadastre", ["parcelle", pa_c.id], "[E] Parcelle %s : à vendre %s" % [pa_c.id, Donnees.monnaie(int(pa_c.prix))]]])
			elif not pa_c.has("bat"):
				for q_c in Cadastre.contour(pa_c):
					var d_bo := ici.distance_to(q_c)
					if d_bo < float(Cadastre.reg("portee_borne")):
						candidats.append([d_bo + 0.8, ["cadastre", ["parcelle", pa_c.id], "[E] Borne de la parcelle %s%s" % [pa_c.id, "" if pa_c.nom == "" else " (%s)" % pa_c.nom]]])
						break
	for oid in _autres:
		var sk: String = str(etat.autres[oid].get("skin", ""))
		if _de_ferme(sk):
			var pf := etat.position_autre(oid)
			if not pf.is_empty() and pf[0].distance_to(p) < float(Donnees.elevage.reglages.portee) and not _liee(oid):
				candidats.append([pf[0].distance_to(p) + 0.2, ["elv_examiner", oid, "[E] %s (%s)" % [etat.autres[oid].nom, Donnees.elevage.especes[sk.substr(5).split("~")[0]].nom.to_lower()]]])
			continue
		if sk.begins_with("bete_") or etat.autres[oid].get("bandit", false):
			# faune, créatures, brigands : on attaque (arme en main de préférence)
			var pb := etat.position_autre(oid)
			if not pb.is_empty() and pb[0].distance_to(p) < float(Donnees.faune.get("reglages", {}).get("portee_attaque", 2.4)):
				candidats.append([pb[0].distance_to(p) - 0.5, ["attaquer", oid, "[E] Attaquer : %s" % etat.autres[oid].nom]])
			continue
		if etat.autres[oid].get("pnj", false):
			var pa := etat.position_autre(oid)
			if not pa.is_empty() and pa[0].distance_to(p) < 3.0:
				var nom: String = etat.autres[oid].nom
				candidats.append([pa[0].distance_to(p), ["se_presenter", oid, "[E] Parler à %s" % ("cette personne" if nom == "Inconnu(e)" else nom)]])
	if int(etat.liens.get(etat.id, {}).get("monte", 0)) != 0 and candidats.is_empty():
		candidats.append([0.0, ["elv_descendre", 0, "[E] Descendre de selle"]])
	if etat.mode == 2 and Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).get("outil", "") == "canne":
		candidats = [[0.0, ["pecher", 0, "[E] Pêcher   ·   Espace : quitter la barque"]]]
	if etat.tire != 0 and candidats.is_empty():
		var sv: Dictionary = etat.structures.get(etat.tire, {})
		candidats.append([0.0, ["vehicule", etat.tire, ("[E] Débarquer de la %s" if etat.mode == 2 else "[E] Lâcher : %s") % str(Donnees.charges.vehicules.get(sv.get("type", ""), {}).get("nom", "")).to_lower()]])
	if not candidats.is_empty():
		candidats.sort_custom(func(x, y): return x[0] < y[0])
		_interaction = candidats[0][1]
	var pv_c := _porte_visee()
	var texte_porte := ""
	if not pv_c.is_empty():
		var sp: Dictionary = etat.structures[pv_c[0]]
		var ep := Portes.etat(sp, sp.modules[pv_c[1]])
		texte_porte = "fermer la porte" if ep.get("o", false) else ("porte fermée à clé" if ep.get("v", false) and not Portes.a_la_cle(etat.inventaire, int(ep.get("s", 0))) else "ouvrir la porte")
		if _interaction.is_empty() and ep.get("v", false) and not Portes.a_la_cle(etat.inventaire, int(ep.get("s", 0))) and not Crochetage.crochet(etat.inventaire).is_empty():
			_interaction = ["crocheter", ["porte", pv_c[0], pv_c[1]], "[E] Crocheter : %s   ·   porte fermée à clé" % Serrures.niveau(int(ep.get("n", 1))).nom.to_lower()]
			texte_porte = ""
		if _interaction.is_empty():
			_interaction = ["porte", [pv_c[0], pv_c[1]], "[E ou clic] %s" % texte_porte.capitalize().left(1) + texte_porte.substr(1)]
			texte_porte = ""
	if _interaction.is_empty():
		var meilleur := float(A.portee_recolte)
		var c := Vector2i(int(p.x) >> 3, int(p.z) >> 3)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for id in _grille.get(c + Vector2i(dx, dz), []):
					if etat.epuisees.has(id):
						continue
					var r: Array = monde.ressource(id)
					if r.is_empty():
						continue
					var d := Vector2(p.x, p.z).distance_to(Vector2(r[2], r[3]))
					if d < meilleur and (int(r[6]) if r.size() > 6 else 0) == mini(etat.etage, 0):
						meilleur = d
						var reste := ""
						if etat.entamees.has(id):
							reste = " (encore %d)" % etat.entamees[id]
						if r[1] in ["pin", "chene"] and Vector2(r[2], r[3]).distance_to(monde.point("village")) < float(Donnees.regles.village.rayon_protege):
							reste += " — arbre du village, mal vu"
						var D_r: Dictionary = Donnees.types_ressources[r[1]]
						if D_r.get("necessaire", false) and not _a_l_outil(str(D_r.outil)):
							reste = " : il te faut une %s" % D_r.outil
						_interaction = ["recolter", id, "[E] %s%s" % [NOMS_ACTIONS[r[1]], reste]]
	if _interaction.is_empty():
		for oid in _autres:
			var pa := etat.position_autre(oid)
			if not pa.is_empty() and pa[0].distance_to(p) < A.portee_presentation - 0.5 and etat.autres[oid].nom == "Inconnu(e)" and not etat.autres[oid].get("pnj", false):
				_interaction = ["se_presenter", oid, "[E] Te présenter à cette personne"]
				break
	if _interaction.is_empty() and monde.eau_proche(p.x, p.z, 4.0) \
			and Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).get("outil", "") == "canne":
		_interaction = ["pecher", 0, "[E] Pêcher"]
	if _interaction.is_empty() and Regles.eau_a_boire(monde, etat.batiments, p, etat.etage, A.portee_eau - 0.3):
		_interaction = ["boire", 0, "[E] Boire"]
	if not etat.bornage.is_empty() and etat.etage == 0:
		_interaction = ["bornage", 0, parcelles.texte_trace()]
		texte_porte = ""
	hud.invite((_interaction[2] + ("   ·   Clic : " + texte_porte if texte_porte != "" else "")) if not _interaction.is_empty() else "")
	if not etat.bornage.is_empty():
		hud.bandeau("Bornage   ·   Retour arrière : ôter la dernière borne   ·   Échap : abandonner")
	elif parcelles.limites:
		var p_ici := etat.cadastre.en(ici)
		hud.bandeau(ParcellesVisuel.resume(p_ici, etat.cle) if not p_ici.is_empty() else {"ville": "Rues de la Capitale", "abords": "Fossé des remparts (à tous)",
			"faubourg": "Faubourgs : terrain commun", "campagne": "Campagne : terrain commun"}[Cadastre.zone_de(ici)])
	else:
		hud.bandeau("")


## A-t-on cet outil, en main ou dans le sac ? (Le serveur le prend en main tout seul.)
func _a_l_outil(type: String) -> bool:
	if Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).get("outil", "") == type:
		return true
	return Inventaire.exemplaires(etat.inventaire).any(func(e): return Donnees.objets.get(e.o, {}).get("outil", "") == type)


func _interagir() -> void:
	if _interaction.is_empty():
		return
	if _interaction[0] == "parler":
		Reseau.action_ext("parler", [_interaction[1]])
		return
	if _interaction[0] == "habitant":
		var q := habitants.ecouter(int(_interaction[1]), etat.pos)
		_dialogue_cree.ouvrir(q[0], q[1])
		return
	if _interaction[0] == "chemin":
		Reseau.action_ext("prendre_chemin", [])
		return
	if _interaction[0] == "bornage":
		Reseau.action_ext("bor_planter", [])
		moi.frapper("marteau")
		return
	if _interaction[0] == "crocheter":
		Reseau.action_ext("crocheter", _interaction[1].duplicate())
		return
	if _interaction[0] == "porte":
		Reseau.action_ext("porte", _interaction[1])
		return
	if _interaction[0] in ["pecher", "ramasser_fleche", "elv_examiner", "elv_descendre"]:
		Reseau.action_ext(_interaction[0], [int(_interaction[1])] if _interaction[0] in ["ramasser_fleche", "elv_examiner"] else [])
		return
	if _interaction[0] == "vehicule":
		Reseau.action_ext("vehicule", [int(_interaction[1])])
		return
	if _interaction[0] == "cadastre":
		Reseau.action_ext("cad_ouvrir", _interaction[1].duplicate())
		return
	if _interaction[0] == "ouvrir_reserve":
		Reseau.action_ext("ouvrir_reserve", [_interaction[1]])
		return
	if _interaction[0] == "autel":
		Reseau.action_ext("autel", [_interaction[1]])
		return
	if _interaction[0] == "acces":
		Reseau.action_ext("acces", _interaction[1])
		return
	if _interaction[0] == "examiner":
		Reseau.action_ext("examiner", [_interaction[1]])
		return
	if _interaction[0] == "poste":
		if _interaction[1] == "table_architecte":
			ouvrir_architecte({})
		else:
			hud.ouvrir_poste(_interaction[1])
		return
	Reseau.action(_interaction[0], _interaction[1])
	if _interaction[0] == "attaquer":
		moi.frapper()
	if _interaction[0] in ["recolter", "boire"]:
		var geste := "boire"
		if _interaction[0] == "recolter":
			var r_g: Array = monde.ressource(int(_interaction[1]))
			geste = Gestes.de_ressource(str(Donnees.types_ressources.get(r_g[1], {}).get("outil", ""))) if not r_g.is_empty() else "cueille"
		moi.frapper(geste)
		if _interaction[0] == "recolter":
			var rp := visuel.position_ressource(_interaction[1])
			if rp != Vector3.INF:
				etat.angle = atan2(rp.x - etat.pos.x, rp.z - etat.pos.z)


func _outil_ouvert() -> bool:
	return architecte != null or arpenteur != null or atelier != null or serrure != null or couture != null


func ouvrir_arpenteur(id := "") -> void:
	if arpenteur != null:
		return
	arpenteur = Arpenteur.new()
	add_child(arpenteur)
	arpenteur.ouvrir(etat, id)
	arpenteur.ferme.connect(func(): arpenteur = null)


## Une serrure devant soi, un crochet en main (événements « crochetage » et « crochetage_fin » du serveur).
func ouvrir_serrure(ev: Dictionary) -> void:
	if serrure != null:
		return
	hud.fermer_panneau()
	hud._dialogue.visible = false
	serrure = EcranCrochetage.new()
	if OS.get_cmdline_user_args().has("--crocheteur"):       # captures : un robot joue la serrure
		serrure.robot = load("res://tests/robot_crocheteur.gd").new(Serrures.creer(int(ev.graine), int(ev.n), ev.m, ev.outil), 1.0)
	add_child(serrure)
	serrure.ouvrir(etat, ev)
	serrure.ferme.connect(func(): serrure = null)


## Composer un vêtement au métier à tisser (événement « couture » du serveur).
func ouvrir_couture(ev: Dictionary) -> void:
	if couture != null:
		return
	hud.fermer_panneau()
	hud._dialogue.visible = false
	couture = AtelierCouture.new()
	add_child(couture)
	couture.ouvrir(etat, ev)
	couture.ferme.connect(func(): couture = null)


## Peindre, tisser, sculpter (événement « art_editer » du serveur), ou regarder une œuvre de près.
func ouvrir_atelier(ev: Dictionary) -> void:
	if atelier != null:
		return
	hud.fermer_panneau()
	hud._dialogue.visible = false
	atelier = AtelierArt.new()
	add_child(atelier)
	atelier.ouvrir(etat, ev)
	atelier.ferme.connect(func(): atelier = null)


var _a_regarder := ""

func regarder_oeuvre(oid: String) -> void:
	var o := etat.demander_oeuvre(oid)
	if o.is_empty():
		_a_regarder = oid                 # elle arrive
		return
	ouvrir_atelier({"id": oid, "o": o})


func _sur_oeuvre(oid: String) -> void:
	visuel.oeuvre_recue(oid, etat.structures)
	if _a_regarder == oid:
		_a_regarder = ""
		regarder_oeuvre(oid)


## L'éditeur de plans : vide (table d'architecte) ou sur un de ses bâtiments (agrandir, modifier).
func ouvrir_architecte(s: Dictionary) -> void:
	if architecte != null:
		return
	hud.fermer_panneau()
	hud._dialogue.visible = false
	architecte = Architecte.new()
	add_child(architecte)
	if s.is_empty():
		architecte.ouvrir_dessin(etat)
	else:
		architecte.ouvrir_agrandir(etat, s)
	architecte.ferme.connect(func(): architecte = null)


# ================================================================ construction (aperçu)
func _entrer_construction(recette: String) -> void:
	_construction = recette
	_cons_angle = _cam_yaw + PI
	if recette.begins_with("plan:"):
		visuel.fantome_plan(recette.substr(5), Chantiers.resoudre({"inventaire": etat.inventaire}, recette.substr(5)))
		hud.toast("Pose le plan : molette ou A/R pour tourner, E ou clic pour poser le chantier, Échap pour annuler.")
		return
	visuel.fantome(Donnees.recettes[recette].place)
	if recette == "cheminee":
		hud.toast("Dans ta maison, regarde le mur où la bâtir : E ou clic pour construire, Échap pour annuler.")
		return
	hud.toast("Place ton bâtiment : A/R ou molette pour tourner, E ou clic pour construire, Échap pour annuler.")


func _entrer_pose_meuble(uid: int) -> void:
	var e := Inventaire.trouver(etat.inventaire, uid)
	if e.is_empty():
		return
	_construction = "meuble"
	_meuble_uid = uid
	_cons_angle = _cam_yaw + PI
	visuel.fantome(Donnees.objets[e.o].meuble)
	hud.toast("Pose ton meuble dans ta cabane, ton abri ou ton atelier : A/R pour tourner, E ou clic pour poser, Échap pour annuler.")


func _sortir_construction() -> void:
	_construction = ""
	_meuble_uid = -1
	visuel.cacher_fantome()
	hud.invite("")


# ---------------------------------------------------------------- accrocher au mur
var _mur_h := 1.55

func _entrer_accroche(uid: int) -> void:
	var e := Inventaire.trouver(etat.inventaire, uid)
	if e.is_empty():
		return
	_construction = "mur"
	_meuble_uid = uid
	_mur_h = float(Donnees.objets[e.o].get("hauteur_mur", Donnees.art.reglages.hauteur_centre))
	hud.toast("Regarde le mur : A/R ou la molette pour monter et descendre, E ou clic pour accrocher, Échap pour annuler.")


func _maj_accroche() -> void:
	var e := Inventaire.trouver(etat.inventaire, _meuble_uid)
	if e.is_empty():
		_sortir_construction()
		return
	var devant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	_cons_pos = Vector2(etat.pos.x, etat.pos.z) + devant * 1.5
	var def: Dictionary = Donnees.objets[e.o]
	var t := Vector2(float(def.get("taille_mur", [0.6, 0.5])[0]), float(def.get("taille_mur", [0.6, 0.5])[1]))
	if e.has("oeuvre"):
		t = Vector2(int(e.format[0]), int(e.format[1])) * float(Donnees.art.genres[def.art].cm_par_point) / 100.0
	var r := Accroche.pour(etat.batiments, etat.structures.values(), _cons_pos, etat.pos, etat.etage, t.x, t.y, _mur_h)
	var raison: String = r.refus
	if r.has("bat"):
		if raison == "":
			raison = Accroche.refus_droit(etat.structures[int(r.bat)], etat.etage, etat.cle, etat.cadastre)
		_cons_pos = Vector2(r.x, r.z)
	var f := visuel.fantome_mur(t) if e.has("oeuvre") else visuel.fantome(str(def.meuble))
	f.position = Vector3(r.x, r.y, r.z) if r.has("bat") else Vector3(_cons_pos.x, etat.pos.y + _mur_h, _cons_pos.y)
	f.rotation.y = float(r.get("angle", _cam_yaw))
	_cons_ok = raison == ""
	visuel.fantome_valide(_cons_ok)
	hud.invite("[E] Accrocher   ·   A/R ou molette : plus haut, plus bas (%.1f m)   ·   Échap : annuler" % _mur_h if _cons_ok else raison)


func _maj_construction() -> void:
	if _construction == "mur":
		_maj_accroche()
		return
	if _construction == "meuble":
		var e := Inventaire.trouver(etat.inventaire, _meuble_uid)
		if e.is_empty():
			_sortir_construction()
			return
		var devant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
		_cons_pos = Vector2(etat.pos.x, etat.pos.z) + devant * 1.6
		var fm := visuel.fantome(Donnees.objets[e.o].meuble)
		var y_m := etat.batiments.hauteur(_cons_pos.x, _cons_pos.y, etat.etage)
		fm.position = Vector3(_cons_pos.x, monde.hauteur(_cons_pos.x, _cons_pos.y) if is_nan(y_m) else y_m, _cons_pos.y)
		fm.rotation.y = _cons_angle
		var r := Regles.refus_meuble(monde, etat.structures.values(), etat.pos, etat.cle, _cons_pos.x, _cons_pos.y, str(Donnees.objets[e.o].meuble), etat.etage, etat.cadastre)
		if r == "" and Donnees.objets[e.o].meuble == "comptoir":
			var b_c := etat.batiments.dedans(_cons_pos.x, _cons_pos.y)
			if b_c.is_empty() or Cadastre.usage(b_c, etat.etage) != "echoppe":
				r = "Un comptoir se pose dans une échoppe (choisis cet usage au menu de la porte)."
		if r == "" and etat.etage > 0 and is_nan(y_m):
			r = "Il n'y a pas de plancher ici."
		if r == "" and e.get("abime", false):
			r = "Ce meuble est abîmé : répare-le d'abord."
		_cons_ok = r == ""
		visuel.fantome_valide(_cons_ok)
		hud.invite(("[E] Poser : %s   ·   A/R : tourner   ·   Échap : annuler" % Donnees.nom_objet(e.o)) if _cons_ok else r)
		return
	if _construction.begins_with("plan:"):
		_maj_pose_plan(_construction.substr(5))
		return
	var rec: Dictionary = Donnees.recettes[_construction]
	var avant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	_cons_pos = Vector2(etat.pos.x, etat.pos.z) + avant * (float(rec.get("emprise", 1.5)) + 2.5)
	var f := visuel.fantome(rec.place)
	f.position = monde.position_3d(_cons_pos.x, _cons_pos.y)
	var y_b := etat.batiments.hauteur(_cons_pos.x, _cons_pos.y, 0)
	if not is_nan(y_b) and not etat.batiments.dedans(_cons_pos.x, _cons_pos.y).is_empty():
		f.position.y = y_b                 # un poste de travail dans un bâtiment
	if etat.etage < 0:
		f.position.y = etat.pos.y
	f.rotation.y = _cons_angle
	if rec.place == "cheminee":
		_viser_atre(f, avant)
	# l'ordre des messages : d'abord ce qui ne dépend pas de l'endroit (talent, matériaux), puis l'emplacement
	var raison := ""
	if rec.has("talent") and not rec.talent in etat.talents:
		raison = "Il te faut le talent « %s » (K)." % Donnees.nom_talent(rec.talent)
	if raison == "":
		for o in rec.ingredients:
			if int(etat.inventaire.get(o, 0)) < int(rec.ingredients[o]):
				raison = "Il te manque des matériaux (%s)." % Donnees.nom_objet(o).to_lower()
				break
	if raison == "":
		raison = Grottes.refus_pose(str(rec.place), etat.pos, _cons_pos.x, _cons_pos.y, etat.structures.values()) if etat.etage < 0 else Regles.refus_pose(monde, etat.structures.values(), func(id): return not etat.epuisees.has(id), etat.pos, _construction, _cons_pos.x, _cons_pos.y, etat.cadastre, etat.cle)
	_cons_ok = raison == ""
	visuel.fantome_valide(_cons_ok)
	hud.invite(("[E] Construire : %s   ·   %sÉchap : annuler" % [rec.nom, "" if rec.place == "cheminee" else "A/R : tourner   ·   "]) if _cons_ok else raison)


## Une cheminée se plaque contre le mur qu'on regarde, dans la maison où l'on est.
func _viser_atre(f: Node3D, avant: Vector2) -> void:
	var ici := Vector2(etat.pos.x, etat.pos.z)
	_cons_pos = ici + avant * 1.5
	var s := etat.batiments.dedans(ici.x, ici.y)
	if s.is_empty():
		f.position = monde.position_3d(_cons_pos.x, _cons_pos.y)
		return
	f.position = Vector3(_cons_pos.x, float(s.base_y), _cons_pos.y)
	var v := Atres.viser(s, _cons_pos)
	if v.is_empty():                                 # au milieu d'une grande salle : le refus dira de s'approcher d'un mur
		return
	var essai := s.duplicate()
	essai.atre = v
	var a := Atres.de(essai)
	if a.is_empty():                                 # une porte, une fenêtre : on montre quand même lequel
		return
	var pied := Atres.au_monde(s, a.o)
	_cons_pos = Atres.au_monde(s, a.o + a.d * 0.7)
	f.position = Vector3(pied.x, float(s.base_y), pied.y)
	f.rotation.y = Atres.angle(essai)


var _cons_r := 0
var _cons_a := 0.0                  # angle libre d'un plan, en plus des quarts de tour


func _maj_pose_plan(plan: String) -> void:
	var P := Chantiers.resoudre({"inventaire": etat.inventaire}, plan)
	if P.is_empty():
		_sortir_construction()
		return
	# par crans de 15° : des quarts de tour, plus un angle libre
	var tour := snappedf(_cons_angle - PI, PI / 12.0)
	_cons_r = posmod(roundi(tour / (PI / 2.0)), 4)
	_cons_a = snappedf(angle_difference(roundf(tour / (PI / 2.0)) * PI / 2.0, tour), PI / 12.0)
	var s := {"x": 0.0, "z": 0.0, "r": _cons_r, "a": _cons_a, "w": P.w, "d": P.d}
	var avant := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var p := Vector2(etat.pos.x, etat.pos.z) + avant * (Batiments.rayon(s) + 1.5)
	_cons_pos = Vector2(snappedf(p.x, 0.5), snappedf(p.y, 0.5))           # au demi-mètre
	s.x = _cons_pos.x
	s.z = _cons_pos.y
	var f := visuel.fantome_plan(plan, P)
	f.position = Vector3(_cons_pos.x, Batiments.base_y(monde, s), _cons_pos.y)
	f.rotation.y = Batiments.theta(s)
	var raison := Batiments.refus_plan(monde, etat.structures.values(), func(id): return not etat.epuisees.has(id), etat.pos, P, _cons_pos.x, _cons_pos.y, _cons_r, -1, etat.cadastre, etat.cle, _cons_a)
	_cons_ok = raison == ""
	visuel.fantome_valide(_cons_ok)
	hud.invite(("[E] Poser le chantier : %s   ·   molette ou A/R : tourner (15°)   ·   Échap : annuler" % P.nom) if _cons_ok else raison)


func _valider_construction() -> void:
	if not _cons_ok:
		hud.toast("Impossible de construire ici.")
		return
	if _construction == "mur":
		Reseau.action_ext("art_accrocher", [_meuble_uid, _cons_pos.x, _cons_pos.y, _mur_h])
	elif _construction == "meuble":
		Reseau.action_ext("poser", [_meuble_uid, _cons_pos.x, _cons_pos.y, _cons_angle])
	elif _construction.begins_with("plan:"):
		Reseau.action_ext("poser_plan", [_construction.substr(5), _cons_pos.x, _cons_pos.y, _cons_r, _cons_a])
	else:
		Reseau.action_ext("construire", [Donnees.recettes.keys().find(_construction), _cons_pos.x, _cons_pos.y, _cons_angle])
	moi.frapper()
	_sortir_construction()


func _appliquer_climat() -> void:
	if etat.climat.is_empty():
		return
	visuel.regler_saison(str(etat.climat.get("aspect", etat.climat.saison)))
	visuel.regler_meteo(etat.climat.meteo)


func _sur_evenement(ev: Dictionary) -> void:
	hud.afficher_evenement(ev)
	sons.evenement(ev)
	match ev.t:
		"ressource":
			visuel.ressource_epuisee(int(ev.id), ev.epuisee)
			if ev.epuisee and ev.has("vers"):
				visuel.abattre(int(ev.id), float(ev.vers))
		"coup":
			var rp := visuel.position_ressource(int(ev.id))
			var rr: Array = monde.ressource(int(ev.id))
			var type: String = rr[1] if not rr.is_empty() else ""
			visuel.eclats(rp, Color("a07850") if type in ["pin", "chene"] else (Color("909090") if type == "rocher" else Color("b3203f")))
		"structure":
			visuel.ajouter_structure(ev.s)
			if str(ev.s.get("type", "")) == "batiment":
				parcelles._sale = true          # l'enseigne a pu changer
		"art_editer":
			ouvrir_atelier(ev)
		"crochetage":
			ouvrir_serrure(ev)
		"crochetage_fin":
			if serrure != null:
				serrure.verdict(ev)
		"couture":
			ouvrir_couture(ev)
		"couture_faite", "motif_range":
			if couture != null:
				couture.evenement(ev)
		"art_garde", "refus":
			if couture != null:
				couture.evenement(ev)
			if atelier != null:
				atelier.evenement(ev)
		"architecte":
			if etat.structures.has(int(ev.id)):
				ouvrir_architecte(etat.structures[int(ev.id)])
		"structure_retiree":
			visuel.retirer_structure(int(ev.id))
		"tir":
			visuel.tirer_fleche(ev.o, ev.v, float(ev.duree))
		"chute":
			_vols[int(ev.id)] = {"t": 0.0, "duree": float(ev.duree), "de": ev.de, "a": ev.a}
		"peche":
			visuel.bouchon(float(ev.get("x", 0)), float(ev.get("z", 0)), str(ev.etat))
		"apparence":
			if _autres.has(int(ev.id)):
				_autres[int(ev.id)].tenir(str(ev.main))
				_autres[int(ev.id)].changer_skin(str(ev.get("skin", "")))
			elif int(ev.id) == etat.id:
				moi.changer_skin(etat.skin)
		"chat":
			var qui: Personnage = moi if int(ev.de) == etat.id else _autres.get(int(ev.de))
			if qui and ev.mode == "chuchotement_vu":
				qui.dire("…", 2.5)
			elif qui and ev.mode == "chuchoter":
				qui.dire("(" + ev.texte + ")", 5.0)
			elif qui and ev.mode != "hrp":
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
		if v.size() > 4 and v[3] != "" and Reseau.simulation:
			var j: Dictionary = Reseau.simulation.joueurs[etat.id]
			j.pos = monde.position_3d(float(v[3]), float(v[4]))
			j.etage = 0
			etat.recevoir_teleporte(j.pos, j.dernier_seq)
			_cam_cible = j.pos
		if v.size() > 5 and v[5] != "":
			visuel.regler_heure(float(v[5]))
			_heure_forcee = float(v[5])
		if v.size() > 6:
			for cmd in v[6].split("+"):
				_commande_capture(cmd)
		if v[2].begins_with("f"):                     # « f12 » : douze images, quel que soit le temps qu'elles prennent
			for k in int(v[2].substr(1)):
				await get_tree().process_frame
		else:
			await get_tree().create_timer(float(v[2])).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/vue_%d.png" % [dossier, i])
		print("capture %d : %d i/s, %d appels de dessin, %d milliers de triangles" % [i, Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0])
	print("structures connues du client : ", etat.structures.values().map(func(s): return s.type))
	get_tree().quit()


## Captures : un paysage, un tapis et un bas-relief d'essai ; dans l'atelier, ou accrochés dans la maison où l'on est.
func _capture_art(aux_murs: bool) -> void:
	var sc: Simulation = Reseau.simulation
	var j: Dictionary = sc.joueurs[etat.id]
	j.niveaux.illustration = 60.0
	j.niveaux.sculpture = 60.0
	j.niveaux.tissage = 60.0
	var faits := []
	for d in [["tableau", 72, 48], ["tapis", 60, 90], ["relief", 32, 48], ["tableau", 20, 30]]:
		var obj: String = Donnees.art.genres[d[0]].objet
		sc.donner_a(j.inventaire, obj, 1)
		var e: Dictionary = Inventaire.exemplaires(j.inventaire, obj).back()
		sc.art.neuve(j, e, {"genre": d[0], "w": d[1], "h": d[2]})
		var o: Dictionary = sc.art.de(e)
		var px := Oeuvres.vide(d[1], d[2])
		for y in int(d[2]):
			for x in int(d[1]):
				var u := float(x) / float(d[1])
				var v := float(y) / float(d[2])
				var c := 0
				match d[0]:
					"tableau":
						var mont := 0.45 - 0.22 * absf(sin(u * 5.0 + 0.6)) - 0.05 * absf(sin(u * 17.0))
						c = 25 if v < mont - 0.12 else (26 if v < mont else (2 if v < mont + 0.09 else (18 if v < 0.55 else (19 if v < 0.66 + 0.04 * sin(u * 9.0) else (20 if v < 0.84 else 24)))))
						if Vector2(u - 0.76, (v - 0.14) * d[2] / d[1]).length() < 0.06:
							c = 16
					"tapis":
						var a := absf(u - 0.5) * 2.0
						var b := absf(v - 0.5) * 2.0
						c = 11 if maxf(a, b) > 0.88 else (8 if maxf(a, b) > 0.78 else (22 if (a + b * 1.4) > 1.15 else (12 if (a + b * 1.4) > 0.75 else (9 if (a + b * 1.4) > 0.5 else 11))))
						if (x + y) % 6 == 0 and c == 22:
							c = 8
					"relief":
						var r := Vector2(u - 0.5, (v - 0.42) * 1.5).length()
						c = 5 if r < 0.12 else (3 if r < 0.2 else (1 if r < 0.3 else (4 if r < 0.36 else 0)))
						if v > 0.78 and absf(sin(u * 14.0)) > 0.55:
							c = 2
				px[y * int(d[1]) + x] = c if c != 0 or d[0] != "relief" else Oeuvres.NU
		o.px = Oeuvres.ecrire(px)
		faits.append(e)
	if not aux_murs:
		sc.artisanat.postes_publics.append({"type": "chevalet", "x": j.pos.x, "z": j.pos.z})
		sc.art.ouvrir(j, int(faits[0].u))
		return
	var b := sc.batiments.dedans(j.pos.x, j.pos.z)
	if b.is_empty():
		return
	b.proprio = j.cle
	for k in faits.size():
		faits[k].fini = true
		if k == 1:
			print("tapis : ", sc._poser_meuble(j, int(faits[k].u), j.pos.x, j.pos.z, float(b.angle)))
		else:
			for essai in 24:
				var a := TAU * (essai * 5 % 24) / 24.0
				if sc.art.accrocher(j, int(faits[k].u), Vector2(j.pos.x, j.pos.z) + Vector2.from_angle(a) * 2.6, 1.5) == "":
					break
	print("aux murs : ", sc.structures.values().filter(func(x): return x.get("mur", false)).size())


func _commande_capture(cmd: String) -> void:
	match cmd:
		"E":
			_chercher_interaction()
			_interagir()
		"K":
			hud.basculer("perso")
		"C0":
			if not hud._dialogue_options.is_empty():
				var c: Dictionary = hud._dialogue_options[0]
				hud._dialogue.visible = false
				hud._dialogue_options = []
				Reseau.action_ext(c.type, c.args)
		"SAC":
			hud.basculer("sac")
		"ARTISANAT":
			hud.basculer("artisanat")
		"BATIR":
			hud.basculer("batir")
		"TALENTS":
			hud.basculer("talents")
		"CORPS":
			var sc: Simulation = Reseau.simulation
			var q: Vector3 = sc.joueurs[etat.id].pos
			var mal: Array = sc.joueurs.values().filter(func(x): return x.has("bandit"))
			var betes: Array = sc.joueurs.values().filter(func(x): return x.has("bete") and x.bete.espece in ["cerf", "sanglier"])
			for k in 2:
				betes[k].pos = monde.position_3d(q.x - 2.6 + k * 4.4, q.z - 1.6)
				sc.corps.tomber(betes[k], "bete", "La bête")
				mal[k].pos = monde.position_3d(q.x - 1.0 + k * 2.2, q.z + 1.6)
				sc.corps.tomber(mal[k], "humain", "Un brigand", {}, 5)
				sc.joueurs[etat.id].karma = 0.0
			sc.donner_a(sc.joueurs[etat.id].inventaire, "Item_Out_Pelle", 1)
			sc.corps.enterrer(sc.joueurs[etat.id], int(sc.structures.values().filter(func(x): return x.type == "corps" and x.genre == "humain")[1].id))
		"SURVOL":                             # caméra libre, 26 m au-dessus, vers le nord (« yaw » la tourne)
			var cam := Camera3D.new()
			add_child(cam)
			cam.position = etat.pos + Vector3(0, _cam_dist, 0) + Vector3(0, 0, _cam_dist * 0.8).rotated(Vector3.UP, _cam_yaw)
			cam.look_at(etat.pos)
			cam.fov = 60.0
			cam.make_current()
		"NU":                                 # sans l'interface
			hud.visible = false
		"YEUX":                               # par les yeux du personnage, le regard un peu baissé
			basculer_vue(true)
			_cam_tangage = -0.75
		"LEVE":                               # par les yeux du personnage, le regard au-dessus des toits
			basculer_vue(true)
			_cam_tangage = 0.22
		"DROIT":
			basculer_vue(true)
			_cam_tangage = -0.22
		"AVANCE":
			Input.action_press("avancer")
		"STOP":
			Input.action_release("avancer")
		"HACHER", "PIOCHER", "SCIER", "MARTELER":
			moi.frapper({"HACHER": "hache", "PIOCHER": "pioche", "SCIER": "scie", "MARTELER": "marteau"}[cmd])
			moi._action_t = 3.2
		"LOGER", "LOGER2":                    # une maison à soi, finie, à l'endroit où l'on est ; on se tient dedans (ou devant)
			var sl: Simulation = Reseau.simulation
			var jl: Dictionary = sl.joueurs[etat.id]
			var plan_l := "maison_etage" if cmd == "LOGER" else "cabane_chaume"
			var PL: Dictionary = Donnees.construction.plans[plan_l]
			var b_l := {"id": sl.prochaine_structure, "type": "batiment", "plan": plan_l, "nom": PL.nom, "x": jl.pos.x, "z": jl.pos.z, "r": 0, "w": int(PL.w), "d": int(PL.d), "etages": int(PL.etages), "par": jl.pseudo,
				"proprio": jl.cle, "contenu": {}, "lits": 0, "modules": PL.modules.map(func(q): return (q as Dictionary).merged({"f": 9999.0, "m": true}))}
			b_l.base_y = Batiments.base_y(monde, b_l)
			sl.prochaine_structure += 1
			sl.structures[b_l.id] = b_l
			sl.maj_structure(b_l)
			jl.pos.y = float(b_l.base_y)
			jl.inventaire = {}
			sl.donner_a(jl.inventaire, "Item_Res_Pierre", 20)
			sl.donner_a(jl.inventaire, "Item_Res_Poutre", 1)
		"ATRE0":                              # sa fiche, au menu « Bâtir »
			hud.arbre_batir.famille = "habitation"
			hud.arbre_batir.choix = "st:cheminee"
			hud.basculer("batir")
		"ATRE":                               # l'aperçu de la cheminée, contre le mur qu'on regarde
			_entrer_construction("cheminee")
		"ATRE2":                              # on la bâtit, on y met du bois
			_maj_construction()
			_valider_construction()
			await get_tree().create_timer(1.0).timeout
			for st_a in Reseau.simulation.structures.values():
				if st_a.type == "cheminee":
					st_a.erase("eteint")
					st_a.fin = Reseau.simulation.temps + 5000.0
					Reseau.simulation.maj_structure(st_a)
		"HABITATION":
			hud.arbre_batir.famille = "habitation"
			hud.arbre_batir.choix = "st:plan:maison_etage"
			hud.arbre_batir.construire()
		"GARNIR":
			var moi_g: Dictionary = Reseau.simulation.joueurs[etat.id]
			for x in [["Item_Res_Bois", 9], ["Item_Res_Pierre", 5], ["Item_Res_Fibre", 24], ["Item_Alim_Baies", 12], ["Item_Res_Toile", 4], ["Item_Out_HachePierre", 1], ["Item_Vet_Robe", 1], ["Item_Vet_Coiffe", 1], ["Item_Vet_Tablier", 1], ["Item_Vet_Bottes", 1], ["Item_Vet_Braies", 1], ["Item_Out_Ceinture", 1], ["Item_Out_SacCuir", 1]]:
				if Donnees.objets.has(x[0]):
					Reseau.simulation.donner_a(moi_g.inventaire, x[0], x[1], "bonne")
			for u in Inventaire.exemplaires(moi_g.inventaire).duplicate():
				if Donnees.objets[u.o].get("emplacement", "") in ["ceinture", "dos", "pieds", "jambes"]:
					Reseau.simulation.equiper(moi_g, int(u.u))
			for t in [["travail_du_bois", 34.0], ["abattage", 22.0], ["botanique", 14.0], ["ouvrage_textile", 7.0], ["chasse", 3.0]]:
				moi_g.niveaux[t[0]] = t[1]
		"ABATTRE":                            # l'arbre le plus proche, d'un dernier coup de hache
			var sa: Simulation = Reseau.simulation
			var ja: Dictionary = sa.joueurs[etat.id]
			ja.inventaire = {}
			sa.donner_a(ja.inventaire, "Item_Out_HacheFer", 1, "bonne")
			for r_a in sa.vue_ressources_proches(ja.pos, ["pin", "chene"], 40.0):
				sa.ressources[r_a[1]].coups = 0.1
				ja.pos = Vector3(r_a[2], 0, r_a[3]) + (ja.pos - Vector3(r_a[2], ja.pos.y, r_a[3])).normalized() * 1.5
				ja.pos.y = monde.hauteur(ja.pos.x, ja.pos.z)
				ja.derniere_action = -99.0
				sa._recolter(ja, int(r_a[1]))
				etat.pos = ja.pos
				break
		"BETES":                              # une bête de chaque autour de soi
			var sb: Simulation = Reseau.simulation
			var o: Vector3 = sb.joueurs[etat.id].pos
			var k := 0
			for x in ["cheval", "vache", "chien", "ane", "boeuf", "mouton"]:
				sb.elevage.creer(x, sb.joueurs[etat.id].cle, Vector2(o.x - 6.0 + 2.4 * k, o.z - 3.5 - (k % 2) * 1.5), {"robe": "cheval_blanc"} if x == "cheval" else {})
				k += 1
		"BOURSE":
			Reseau.simulation.joueurs[etat.id].bourse = 100000
		"LIMITES":
			parcelles.basculer()
		"ARPENTER":
			ouvrir_arpenteur()
		"MENU":
			hud.basculer("menu")
		"FERMER":
			hud.fermer_panneau()
			hud._dialogue.visible = false
		"SUITE":
			for k in 8:
				hud.dialogue_suivant() if hud._dialogue_options.is_empty() or not hud._dialogue_lignes.is_empty() else null
		"TRICHE":
			# capture d'écran uniquement (mode local) : matériaux, talents, réputation
			var j: Dictionary = Reseau.simulation.joueurs[etat.id]
			for o in {"Item_Res_Bois": 120, "Item_Res_Pierre": 40, "Item_Res_Corde": 12, "Item_Res_Fibre": 10, "Item_Ali_Baies": 12}:
				Reseau.simulation.donner_a(j.inventaire, o, {"Item_Res_Bois": 120, "Item_Res_Pierre": 40, "Item_Res_Corde": 12, "Item_Res_Fibre": 10, "Item_Ali_Baies": 12}[o])
			j.talents.append_array(["assemblage_de_charpente", "travail_du_bois"])
			j.points = 3
			j.reputation = 15.0
			j.bourse = 140
			j.niveaux = {"abattage": 7.5, "assemblage_de_charpente": 12.0, "travail_du_bois": 4.0, "botanique": 2.0}
		_:
			if cmd.begins_with("SERR") and Reseau.simulation:         # SERR3 : une serrure de fer (avec --crocheteur, un robot joue)
				Reseau.simulation.crochetage.commencer(Reseau.simulation.joueurs[etat.id], "essai", 4242, int(cmd.substr(4)))
			elif cmd.begins_with("MJ:") and Reseau.simulation:          # MJ:couture, MJ:heure_14 (les espaces s'écrivent _)
				Reseau.simulation.admin.executer(Reseau.simulation.joueurs[etat.id], cmd.substr(3).replace("_", " "))
			elif cmd.begins_with("COUDRE:") and Reseau.simulation:      # COUDRE:3 : coudre ce patron du métier et l'enfiler
				var jc: Dictionary = Reseau.simulation.joueurs[etat.id]
				Reseau.simulation.couture._libre[int(jc.id)] = true
				Reseau.simulation.couture.coudre(jc, JSON.stringify(Donnees.couture.modeles[int(cmd.substr(7))]))
				for ec in Inventaire.exemplaires(jc.inventaire):
					if ec.has("patron"):
						Reseau.simulation.equiper(jc, int(ec.u))
			elif cmd.begins_with("Z-") and Reseau.simulation:          # Z-2 : sous terre, à ce niveau, au même endroit
				var jm: Dictionary = Reseau.simulation.joueurs[etat.id]
				jm.etage = int(cmd.substr(1))
				jm.pos.y = etat.batiments.hauteur(jm.pos.x, jm.pos.z, jm.etage)
				etat.recevoir_teleporte(jm.pos, jm.dernier_seq, jm.etage)
				_cam_cible = jm.pos
			elif cmd.begins_with("B:"):
				_entrer_construction(cmd.substr(2))
			elif cmd.begins_with("OEIL:"):        # OEIL:x:z:hauteur:lacet:tangage (degrés) : une caméra libre, à cette hauteur du sol
				var o := cmd.split(":")
				if not has_node("oeil_libre"):
					var libre := Camera3D.new()
					libre.name = "oeil_libre"
					libre.fov = 70.0
					libre.near = 0.05
					libre.far = 600.0
					add_child(libre)
				var oeil: Camera3D = get_node("oeil_libre")
				oeil.position = Vector3(float(o[1]), float(o[3].substr(1)), float(o[2])) if o[3].begins_with("=") else monde.position_3d(float(o[1]), float(o[2])) + Vector3(0, float(o[3]), 0)      # =y : hauteur absolue
				oeil.rotation = Vector3(deg_to_rad(float(o[5])), deg_to_rad(float(o[4])), 0)
				oeil.make_current()
			elif cmd.begins_with("RENDU:"):
				Rendu.niveau = int(cmd.substr(6))
				visuel._regler_rendu()
			elif cmd.begins_with("ENV:") or cmd.begins_with("SOLEIL:"):        # ENV:ssao_enabled:false, pour régler ou chercher un défaut
				var q := cmd.split(":")
				(visuel.environnement if q[0] == "ENV" else visuel.soleil).set(q[1], str_to_var(q[2]))
			elif cmd.begins_with("CACHE:"):       # CACHE:terrain, eau, foret, murs…
				for c in visuel.get_children():
					if c == visuel.get(cmd.substr(6)) or (cmd == "CACHE:murs" and c in visuel._structures.values()) or (cmd == "CACHE:reste" and c is Node3D and not c in visuel._structures.values() and not c in [visuel.terrain, visuel.eau, visuel.foret, visuel.soleil, visuel.lune]):
						c.visible = false
			elif cmd == "GRANDS":                 # qui occupe beaucoup de place autour de la caméra ?
				for v3 in get_tree().root.find_children("*", "VisualInstance3D", true, false):
					var b3: AABB = v3.global_transform * v3.get_aabb()
					if v3.is_visible_in_tree() and b3.has_point(camera.global_position):
						print("GRAND ", v3.get_class(), " ", get_path_to(v3), " ", b3)
			elif cmd.begins_with("SANS:"):        # cacher tous les objets d'une classe
				for v3 in get_tree().root.find_children("*", cmd.substr(5), true, false):
					v3.visible = false
			elif cmd.begins_with("SANSRES:"):     # cacher (ou, avec SEULRES, ne garder que) les maillages à squelette d'un fichier
				for v3 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
					if v3.get_node_or_null(v3.skeleton) is Skeleton3D and v3.mesh:
						var ou3: String = str(v3.mesh.resource_path) + "|" + str(get_path_to(v3))
						v3.visible = not cmd.substr(8) in ou3
						if v3.visible and v3.global_position.distance_to(camera.global_position) < 40:
							print("RESTE ", cmd, " ", ou3, " ", v3.global_position, " ", v3.global_transform.basis.get_scale(), " ", v3.mesh.get_surface_count())
			elif cmd.begins_with("BIT:"):
				var k4 := 0
				for v3 in get_tree().root.find_children("*", "MeshInstance3D", true, false):
					if v3.name == "tete" and v3.get_node_or_null(v3.skeleton) is Skeleton3D:
						v3.visible = not (k4 >> int(cmd.substr(4))) & 1
						if cmd == "BIT:9":
							print("TETE ", k4, " ", get_path_to(v3), " ", v3.global_position, " surf ", v3.mesh.get_surface_count(), " som ", v3.mesh.surface_get_array_len(0) if v3.mesh.get_surface_count() else 0, " ", v3.mesh.get_aabb(), " ", v3.get_aabb(), " ", v3.get_parent().get_parent().get_parent().get_parent().get("apparence"))
							var s4: Skeleton3D = v3.get_parent()
							var t4: Array = v3.mesh.surface_get_arrays(0)
							var w4: PackedFloat32Array = t4[Mesh.ARRAY_WEIGHTS]
							var b4: PackedInt32Array = t4[Mesh.ARRAY_BONES]
							var n4: PackedVector3Array = t4[1]
							var mal := 0
							var nz := 0
							var po := 0
							for i4 in n4.size():
								if n4[i4].length() < 0.9 or not n4[i4].is_finite():
									nz += 1
								var so := 0.0
								for j4 in 4:
									so += w4[i4 * 4 + j4]
									if b4[i4 * 4 + j4] >= s4.get_bone_count():
										mal += 1
								if absf(so - 1.0) > 0.01:
									po += 1
							print("  TETE bis ", k4, " os ", s4.get_bone_count(), " hors ", mal, " normales ", nz, " poids ", po, " format ", v3.mesh.surface_get_format(0), " w ", w4.size(), " idx ", t4[Mesh.ARRAY_INDEX].size(), " min ", Array(t4[Mesh.ARRAY_INDEX]).max())
							for o4 in s4.get_bone_count():
								var g4: Transform3D = s4.get_bone_global_pose(o4)
								if not g4.is_finite() or g4.origin.length() > 3 or absf(g4.basis.determinant() - 1.0) > 0.05:
									print("   OS ", k4, " ", s4.get_bone_name(o4), " ", g4)
						k4 += 1
			elif cmd == "SEUL":                   # personne à l'image
				for x in _autres.values() + [moi]:
					for v3 in x.find_children("*", "VisualInstance3D", true, false):
						v3.layers = 0
			elif cmd.begins_with("SAISON:"):
				visuel.regler_saison(cmd.substr(7))
			elif cmd.begins_with("METEO:"):
				visuel.regler_meteo(cmd.substr(6))
				visuel._couvert = visuel._couvert_voulu
				visuel._mouille = visuel._mouille_voulu
			elif cmd.begins_with("Y:"):
				_cam_yaw = float(cmd.substr(2))
			elif cmd == "POSE":
				_maj_construction()
				_valider_construction()
			elif cmd.begins_with("MJ:"):
				Reseau.chat("mj", "/mj " + cmd.substr(3))
			elif cmd.begins_with("EQUIPER:"):
				var je: Dictionary = Reseau.simulation.joueurs[etat.id]
				Reseau.simulation.donner_a(je.inventaire, cmd.substr(8), 1)
				Reseau.simulation.equiper(je, int(Inventaire.exemplaires(je.inventaire, cmd.substr(8)).back().u))
			elif cmd == "ART_EDITER" or cmd == "ART_MURS":
				_capture_art(cmd == "ART_MURS")
			elif cmd == "SOUS_TERRE":
				var jg: Dictionary = Reseau.simulation.joueurs[etat.id]
				var gr := Grottes.ici(Vector2(jg.pos.x, jg.pos.z))
				jg.etage = -1
				jg.pos.y = float(gr.y0)
				etat.recevoir_teleporte(jg.pos, jg.dernier_seq, -1)
				_cam_cible = jg.pos
				Reseau.simulation.donner_a(jg.inventaire, "Item_Out_Torche", 1) if Donnees.objets.has("Item_Out_Torche") else null
			elif cmd == "BANDER":
				_clic(true)
			elif cmd == "LACHER":
				_clic(false)
			elif cmd == "SAUTER":
				_sauter()
			elif cmd.begins_with("STRUCT:"):
				# pose une structure devant soi, sans vérification : STRUCT:type:distance
				var ps := cmd.split(":")
				var js: Dictionary = Reseau.simulation.joueurs[etat.id]
				var ds := Vector2(-sin(_cam_yaw), -cos(_cam_yaw)) * float(ps[2])
				var st := {"id": Reseau.simulation.prochaine_structure, "type": ps[1], "x": js.pos.x + ds.x, "z": js.pos.z + ds.y, "angle": _cam_yaw + PI, "par": js.pseudo, "proprio": js.cle, "contenu": {}}
				Reseau.simulation.structures[st.id] = st
				Reseau.simulation.prochaine_structure += 1
				Reseau.simulation.maj_structure(st)
			elif cmd.begins_with("FERME:"):
				# une bête à soi, devant : FERME:espece:distance[:suit]
				var pf2 := cmd.split(":")
				var jf: Dictionary = Reseau.simulation.joueurs[etat.id]
				var df := Vector2(-sin(_cam_yaw), -cos(_cam_yaw)).rotated(randf_range(-0.4, 0.4)) * float(pf2[2])
				var ou := Vector2(jf.pos.x, jf.pos.z) + df
				Reseau.simulation.elevage.creer(pf2[1], jf.cle, ou, {"suit": int(etat.id) if pf2.size() > 3 else 0, "x": ou.x, "z": ou.y})
			elif cmd == "MONTER":
				for bm in Reseau.simulation.elevage.betes_de(Reseau.simulation.joueurs[etat.id].cle):
					if Donnees.elevage.especes[bm.ferme.espece].has("monture"):
						bm.pos = Reseau.simulation.joueurs[etat.id].pos
						Reseau.action_ext("elv_monter", [int(bm.id)])
						break
			elif cmd == "VEHICULE":
				for sv in Reseau.simulation.structures.values():
					if Charge.est_vehicule(sv) and Vector2(sv.x, sv.z).distance_to(Vector2(etat.pos.x, etat.pos.z)) < 4.0:
						Reseau.action_ext("vehicule", [int(sv.id)])
						break
			elif cmd.begins_with("EXT:"):
				# action étendue : EXT:type:arg:arg (nombres entiers et true/false reconnus)
				var pe := cmd.substr(4).split(":")
				var ae := []
				for v in pe.slice(1):
					ae.append(int(v) if v.is_valid_int() else (v == "true" if v in ["true", "false"] else str(v)))
				Reseau.action_ext(pe[0], ae)
			elif cmd.begins_with("EMOTE:"):
				hud.faire_emote(cmd.substr(6))
			elif cmd == "FICHE":
				hud.basculer("perso")
			elif cmd.begins_with("BORNER:"):        # BORNER:x,z;… remplacé par des « / » : bornes déjà plantées (capture)
				var sb_: Simulation = Reseau.simulation
				sb_.joueurs[etat.id].bornage = {"pts": Array(cmd.substr(7).split("/")).map(func(q): return [float(q.split("_")[0]), float(q.split("_")[1])]), "titre": "prevot"}
				sb_.prevot.prevot_cle = etat.cle
				sb_.prevot.bornage._dire(sb_.joueurs[etat.id])
			elif cmd == "TRACER":
				ouvrir_arpenteur()
				arpenteur._prendre("tracer")
				var ca := Vector2(etat.pos.x, etat.pos.z)
				for q in [Vector2(-12, -8), Vector2(6, -14), Vector2(18, 0), Vector2(8, 12)]:
					arpenteur._trace.append(arpenteur._borne(ca + q))
				arpenteur._souris = arpenteur._ecran(ca + Vector2(-9, 9))
				arpenteur._maj()
			elif cmd.begins_with("ENSEIGNE:"):      # ENSEIGNE:style:motif:couleur:texte, sur le dernier bâtiment posé ; porte ouverte
				var x: PackedStringArray = cmd.split(":")
				var sb: Dictionary = Reseau.simulation.structures[Reseau.simulation.prochaine_structure - 1]
				sb.enseigne = {"style": x[1], "motif": x[2], "couleur": x[3], "texte": x[4]}
				for mo in sb.modules:
					if Portes.est_porte(mo):
						sb.portes = {Portes.nom_porte(mo): {"o": x[1] == "ecu", "s": 7}}
				Reseau.simulation.maj_structure(sb)
			elif cmd.begins_with("PLAN:"):
				# capture d'écran uniquement (mode local) : PLAN:plan:dx:dz:r[:fini|%]
				var a: PackedStringArray = cmd.split(":")
				var sim_p: Simulation = Reseau.simulation
				var jp: Dictionary = sim_p.joueurs[etat.id]
				var id_p := sim_p.prochaine_structure
				var P: Dictionary = Donnees.construction.plans[a[1]]
				var sp := {"id": id_p, "type": "chantier", "plan": a[1], "nom": P.nom, "x": jp.pos.x + float(a[2]), "z": jp.pos.z + float(a[3]),
					"r": int(a[4]), "angle": 0.0, "w": int(P.w), "d": int(P.d), "par": jp.pseudo, "proprio": jp.cle, "contenu": {}, "lits": int(P.get("lits", 0)), "modules": []}
				sp.base_y = Batiments.base_y(monde, sp)
				for mo in P.modules:
					var c: Dictionary = mo.duplicate()
					c.f = 0.0
					c.m = false
					sp.modules.append(c)
				sim_p.structures[id_p] = sp
				sim_p.prochaine_structure += 1
				if a.size() > 5:
					var part := 1.0 if a[5] == "fini" else float(a[5]) / 100.0
					var n_fait := int(sp.modules.size() * part)
					var ordre: Array = range(sp.modules.size())
					ordre.sort_custom(func(x, y): return Chantiers.cle(sp.modules[x]) < Chantiers.cle(sp.modules[y]))
					for q in ordre.size():
						var mo: Dictionary = sp.modules[ordre[q]]
						if q < n_fait:
							mo.m = true
							mo.f = Batiments.requis(mo)
						elif q < n_fait + 3:
							mo.m = true
							mo.f = Batiments.requis(mo) * 0.4
					if a[5] == "fini":
						sp.type = "batiment"
				sim_p.maj_structure(sp)
			elif cmd == "ARCHITECTE":
				Architecte.brouillon = {}
				ouvrir_architecte({})
			elif cmd == "ARCHI_ESSAI":
				# capture : une maison en L avec un angle coupé, dans l'éditeur
				Architecte.brouillon = load("res://tests/test_architecte.gd").plan(["#####", "#####", "##...", "#0..."], "mur_colombage",
					{"2,1,2": "mur_colombage_comptoir", "3,1,2": "mur_colombage_vitrine", "0,3,2": "mur_colombage_porte", "4,0,1": "mur_colombage_fenetre", "4,1,2": "mur_colombage_baie", "0,1,3": "mur_colombage_fenetre"})
				Architecte.brouillon.modules.append({"t": "mur_cloison_porte", "i": 1, "j": 0, "n": 0, "c": 1})
				Architecte.brouillon.modules.append({"t": "mur_cloison", "i": 1, "j": 1, "n": 0, "c": 1})
				etat.talents.append("architecture")
				ouvrir_architecte({})
				architecte.toit = "toit_tuile"
				architecte.partie = 1
				architecte._changer()
				architecte._choisir("mur_colombage_vitrine")
			elif cmd.begins_with("ARCHI_POSE:"):
				# capture : ARCHI_POSE:type:i:j:c (c = -1 : la case)
				var a2: PackedStringArray = cmd.split(":")
				architecte.poser_ici(int(a2[2]), int(a2[3]), int(a2[4]), a2[1])
			elif cmd.begins_with("ARCHI_ETAGE:"):
				architecte.etage = int(cmd.substr(12))
				architecte._maj_boutons()
				architecte._changer()
			elif cmd == "VITRINE":
				# capture : une vitrine de tous les murs (plein, fenêtre, porte), toits et sols
				var mats := ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille"]
				var mods := []
				for k in mats.size():
					for jj in 3:
						mods.append({"t": "mur_%s%s" % [mats[k], ["", "_fenetre", "_porte"][jj]], "i": k, "j": jj * 2, "n": 0, "c": 0, "f": 999.0, "m": true})
				var sols := ["sol_terre", "sol_paves", "sol_dalles", "plancher", "trappe", "sol_paves", "sol_dalles"]
				for k in 7:
					mods.append({"t": sols[k], "i": k, "j": 6, "n": 0, "f": 999.0, "m": true})
				var toits := ["toit_chaume", "toit_tuile", "toit_bardeaux"]
				for k in 3:
					mods.append({"t": toits[k], "i": 2 * k, "j": 7, "n": -1, "c": 2, "h": [0.0, 0.6, 1.2], "f": 999.0, "m": true})
				var jv: Dictionary = Reseau.simulation.joueurs[etat.id]
				var sv := {"id": 999001, "type": "batiment", "plan": "vitrine", "nom": "Vitrine", "x": jv.pos.x, "z": jv.pos.z - 10.0, "r": 0,
					"w": 7, "d": 8, "par": "Claude", "proprio": "", "contenu": {}, "modules": mods}
				sv.base_y = Batiments.base_y(monde, sv)
				Reseau.simulation.structures[999001] = sv
				Reseau.simulation.maj_structure(sv)
			elif cmd == "FP":
				basculer_vue(true)
			elif cmd == "RONDE":
				# capture : sur le chemin de ronde, en haut du premier escalier des remparts
				var rr: Dictionary = Capitale.rampes()[0]
				var pr: Vector2 = rr.centre + rr.axe * (float(rr.long) * 0.5 + 0.6)
				var jr: Dictionary = Reseau.simulation.joueurs[etat.id]
				jr.etage = int(Donnees.capitale.etage_ronde)
				jr.pos = Vector3(pr.x, float(Donnees.capitale.sommet), pr.y)
				etat.etage = jr.etage
				etat.recevoir_teleporte(jr.pos, jr.dernier_seq)
				_cam_cible = jr.pos
			elif cmd.begins_with("BETE:"):
				var esp := cmd.substr(5)
				for b in Reseau.simulation.joueurs.values():
					if (b.has("bete") and str(b.bete.espece) == esp) or (esp == "bandit" and b.has("bandit")):
						var jb: Dictionary = Reseau.simulation.joueurs[etat.id]
						b.vitesse_x = 0.0
						jb.pos = monde.position_3d(b.pos.x + 3.5, b.pos.z + 2.0)
						etat.recevoir_teleporte(jb.pos, jb.dernier_seq)
						_cam_cible = jb.pos
						break
			elif cmd.begins_with("DONNER:"):
				var pd := cmd.split(":")
				Reseau.simulation.donner_a(Reseau.simulation.joueurs[etat.id].inventaire, pd[1], int(pd[2]) if pd.size() > 2 else 1)
				etat.inventaire[pd[1]] = int(etat.inventaire.get(pd[1], 0)) + (int(pd[2]) if pd.size() > 2 else 1)
			elif cmd == "CARTE":
				for oc in ["Item_Carte_Ville", "Item_Carte_Region"]:
					if Donnees.objets.has(oc):
						Reseau.simulation.donner_a(Reseau.simulation.joueurs[etat.id].inventaire, oc, 1)
				get_tree().create_timer(1.2).timeout.connect(func(): hud.basculer_carte(_cam_yaw))
			elif cmd == "REGION":
				hud.carte.ouvrir("region")
			elif cmd == "ECRIRE":
				hud._ouvrir("ecrire")
			elif cmd == "DEDANS":
				var b_d: Array = etat.batiments.tous()
				if not b_d.is_empty():
					var sd: Dictionary = b_d[-1].s
					var c_d := Batiments.centre_case(sd, 1, int(sd.d) - 1)
					var jd: Dictionary = Reseau.simulation.joueurs[etat.id]
					jd.pos = Regles._poser(monde, c_d.x, c_d.y, Reseau.simulation.batiments, 0)
					etat.recevoir_teleporte(jd.pos, jd.dernier_seq)
					_cam_cible = jd.pos
			elif cmd == "PANNEAU_MJ":
				hud.basculer("mj")
			elif cmd == "EQ":
				var js: Dictionary = Reseau.simulation.joueurs[etat.id]
				for e in Inventaire.exemplaires(js.inventaire):
					if Donnees.objets[e.o].has("emplacement"):
						Reseau.simulation.equiper(js, int(e.u))
			elif cmd.begins_with("POSER:"):
				# capture d'écran uniquement (mode local) : POSER:type:dx:dz[:culture:jours]
				var a: PackedStringArray = cmd.split(":")
				var sim_l: Simulation = Reseau.simulation
				var jl: Dictionary = sim_l.joueurs[etat.id]
				var st := {"id": sim_l.prochaine_structure, "type": a[1], "x": jl.pos.x + float(a[2]), "z": jl.pos.z + float(a[3]), "angle": 0.3, "par": jl.pseudo, "proprio": jl.cle}
				if a[1] == "champ":
					sim_l.agriculture.preparer(st)
					if a.size() > 5:
						st.culture = a[4]
						st.jours = int(a[5])
				sim_l.structures[st.id] = st
				sim_l.prochaine_structure += 1
				sim_l.maj_structure(st)


func _quitter() -> void:
	Reseau.quitter()
	get_tree().change_scene_to_file("res://scenes/accueil.tscn")
