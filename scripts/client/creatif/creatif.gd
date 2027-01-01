class_name Creatif
extends Node3D
## Le mode créatif : une copie de la capitale où l'on vole librement, où l'on pose, déplace et règle tout ce que le jeu sait
## dessiner. Rien n'y touche la vraie ville ni une partie. Notes : docs/mode-creatif.md
##
## Souris : bouton droit tenu = regarder (et voler, comme dans l'éditeur d'Unreal) ; bouton gauche = choisir, poser, faire
## glisser ; molette = tourner ce qu'on pose, avancer sinon. Clavier : ZQSD, E monter, A descendre.

static var projet: Creation              # le projet à ouvrir (choisi à l'accueil)

const ANGLES := [0.0, 5.0, 15.0, 45.0, 90.0]
const PAS := [0.0, 0.1, 0.25, 0.5, 1.0, 2.0]

var creation: Creation
var monde: Monde
var _monde_du_jeu: Monde
var visuel: MondeVisuel
var vue: VueCreation
var ui: InterfaceCreatif
var sol: OutilsTerrain                    # relief, eau, mines
var vignettes: Vignettes
var cam: Camera3D
var pret := false

# --- vol
var lacet := 0.0
var tangage := -0.5
var vitesse := 12.0
var _regard := false                     # bouton droit tenu
var _panoramique := false
var _chemin_souris := 0.0
var _souris_avant := Vector2.ZERO
var souris := Vector2.ZERO

# --- outils
const TRACES := ["mur", "route", "eau", "galerie", "chemin"]      # outils où l'on pose des points
var outil := "choisir"                   # choisir, poser, mur, route, eau, galerie, relief, peindre, ouverture, panneau, arbres
var cle := ""                            # ce qu'on pose (catalogue), le style du mur, le type d'ouverture
var pas := 0.0
var pas_angle := 15.0
var tour := 0.0                          # rotation donnée à la molette
var haut_plus := 0.0
var taille := 1.0
var serie := true                        # reposer le même objet après un clic
var _fantome: Node3D
var _place := {}                         # où tomberait ce qu'on pose
var _trace: Array = []                   # points du mur en cours
var _trace_mi: Node3D
var _trace_vu := []
var _trace_dans := 0                     # tracé commencé dans cette maison, à cette hauteur
var _trace_y := 0.0
var _trace_t := 0
var _graine_trace := 1
var _semis := Vector2.INF                # dernière plante semée, bouton enfoncé
var _main_levee := 0                     # points posés en tirant une route, bouton enfoncé

# --- sélection
var selection: Array = []
var poignee := {}                        # {point: k} ou {ouv: i} du mur choisi
var tourner := false                     # le trépied montre des anneaux au lieu des flèches
var _trepied: Node3D
var _poignees: Array = []                # [{n: nœud, …}]
var _glisse := {}                        # glissement en cours
var _presse := {}                        # clic pas encore relâché
var copie := {}                          # presse-papiers : un modèle

# --- promenade
var marche := false
var _pieton: CharacterBody3D
var _chute := 0.0
var _parle_a := 0
var _passants := {}                      # habitant -> {but, attente, dit}
var _t_sauve := 0.0
var _saison := "ete"


func _ready() -> void:
	MesModeles.lire()
	creation = projet if projet else Creation.copie_capitale(Donnees.monde)
	_monde_du_jeu = Donnees.monde
	monde = CarteNeuve.monde(creation.terrain) if CarteNeuve.connait(creation.terrain) else Donnees.monde.copie()
	Donnees.monde = monde                          # le jeu retrouve la sienne en sortant (_exit_tree)
	visuel = MondeVisuel.new(monde)
	visuel.creatif = not creation.terrain.has("calque")       # retoucher le val : sa ville et ses gens sont là, sans pouvoir y toucher
	add_child(visuel)
	if not visuel.creatif:
		for s in Capitale.batiments_ville(_monde_du_jeu):
			visuel.ajouter_structure(s)
	cam = Camera3D.new()
	cam.fov = 62
	cam.near = 0.08
	cam.far = 1600.0
	add_child(cam)
	cam.make_current()
	vue = VueCreation.new(creation, monde, visuel)
	add_child(vue)
	vignettes = Vignettes.new()
	add_child(vignettes)
	ui = InterfaceCreatif.new(self)
	add_child(ui)
	sol = OutilsTerrain.new(self)
	_placer_camera()
	regler_saison("ete")
	visuel.regler_meteo("beau")
	visuel._brouillard_meteo = -0.0024             # d'en haut, on veut voir la ville entière
	vue.avance.connect(ui.chargement)
	creation.change.connect(func(_l): ui.a_rafraichir())
	get_viewport().disable_3d = true               # derrière le voile du chargement, rien à dessiner
	await vue.tout()
	get_viewport().disable_3d = false
	pret = true
	ui.pret()
	get_window().files_dropped.connect(recevoir_fichiers)
	var manque := {}
	for id in creation.elements:
		for x in [str(creation.elements[id].get("c", "")), str(creation.elements[id].get("style", ""))]:
			if MesModeles.est(x) and not MesModeles.existe(x):
				manque[x.trim_prefix(MesModeles.PREFIXE)] = true
	if not manque.is_empty():
		ui.message("Il manque des modèles 3D dans « mes_modeles » : %s." % ", ".join(manque.keys()))


# ================================================================ modèles 3D du joueur (MesModeles)
## Des fichiers lâchés sur la fenêtre, ou choisis.
func recevoir_fichiers(l: PackedStringArray) -> void:
	if not pret:
		return
	var dernier := ""
	for f in l:
		var n := MesModeles.recevoir(f)
		if n == "":
			ui.message(str(MesModeles.erreurs.get("", "Fichier refusé.")))
		else:
			dernier = n
			modele_maj(n)
	if dernier != "" and ui.atelier == null and ui.fiche_modele == null:
		if marche:
			basculer_marche()
		ui.ouvrir_rayon("perso")
		ui.regler_modele(dernier)


## De retour de Blender : les fichiers enregistrés entre-temps sont relus.
func relire_modeles() -> void:
	var l := MesModeles.lire()
	for n in l:
		modele_maj(n)
	if not l.is_empty():
		ui.message("Modèle mis à jour : %s." % ", ".join(l.map(func(n): return str(MesModeles.fiche(n).nom))))
		if ui.fiche_modele and ui.fiche_modele.nom in l:
			ui.fiche_modele.refaire()


## Ce modèle a changé : images du catalogue et éléments posés.
func modele_maj(nom: String) -> void:
	var c: String = MesModeles.PREFIXE + nom
	FormesCreation.oublier(c)
	for x in ["perso:", "mur:perso:", "pan:perso:", "modele:"]:
		Vignettes.oublier(x)
	var o := str(MesModeles.fiche(nom).origine)
	if o != "":
		FormesCreation.oublier(o)
		Vignettes.oublier(o)
	vue.modele_change(c)
	if outil == "poser" and cle == c:
		prendre("poser", c)
	ui.catalogue_change()


func _placer_camera() -> void:
	if creation.camera.size() == 5:
		cam.position = Vector3(creation.camera[0], creation.camera[1], creation.camera[2])
		lacet = creation.camera[3]
		tangage = creation.camera[4]
	else:
		var c := Capitale.centre() if not CarteNeuve.connait(creation.terrain) else Vector2(monde.taille, monde.taille) * 0.5
		cam.position = Vector3(c.x + 4.0, monde.hauteur(c.x, c.y) + 26.0, c.y + 46.0)
		lacet = 0.0
		tangage = -0.5
	_orienter()


func _orienter() -> void:
	cam.rotation = Vector3(tangage, lacet, 0)


func regler_saison(s: String) -> void:
	_saison = s
	visuel.regler_saison(s)


# ================================================================ à chaque image
func _process(delta: float) -> void:
	var h := creation.heure
	visuel.regler_heure(h, 6.0, 19.0)
	vue.regler_nuit(h < 6.3 or h > 18.7)
	if visuel.precipitations:
		visuel.precipitations.position = cam.position + Vector3(0, -4, 0)
	if not pret:
		return
	if _semis != Vector2.INF and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_semis = Vector2.INF                       # relâché au-dessus d'un panneau
		creation.finir()
	if marche:
		_promener(delta)
	else:
		_voler(delta)
		_viser_outil()
		sol.pinceau(delta)
	_regler_trepied()
	visuel.animer_portes(delta, _qui_passe())
	_t_sauve += delta
	if creation.sale and _t_sauve > 20.0 and _glisse.is_empty() and _trace.is_empty() and sol.coup.is_empty():
		enregistrer(true)


func enregistrer(discret := false) -> void:
	_t_sauve = 0.0
	creation.camera = [cam.position.x, cam.position.y, cam.position.z, lacet, tangage]
	var ok := creation.enregistrer()
	if not ok:
		ui.message("Impossible d'enregistrer : le disque refuse l'écriture.")
	elif not discret:
		ui.message("Projet enregistré.")


func quitter() -> void:
	if marche:
		basculer_marche()
	enregistrer(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/accueil.tscn")


## Une partie d'essai sur cette carte, sans sauvegarde.
## Là où l'on regarde, hors de l'eau : c'est là que commence l'essai.
func _sous_les_yeux() -> Array:
	var c := get_viewport().get_visible_rect().size * 0.5
	var s := vue.sol(cam.project_ray_origin(c), cam.project_ray_normal(c)) if not vue.sous else Vector3.INF
	if s == Vector3.INF:
		s = cam.position
	for r in [0.0, 3.0, 6.0, 12.0, 20.0, 30.0]:
		for k in 8:
			var q := Vector2(s.x, s.z) + Vector2.from_angle(k * TAU / 8.0) * float(r)
			if monde.profondeur_eau(q.x, q.y) < 0.3 and creation.batiment_en(Vector3(q.x, monde.hauteur(q.x, q.y) + 0.05, q.y), monde) == 0:
				return [q.x, q.y]
	return [s.x, s.z]


func essayer() -> void:
	if marche:
		basculer_marche()
	enregistrer(true)
	Cartes.oublier()
	var cle := Cartes.cle_de(creation.fichier, creation.terrain)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ou := _sous_les_yeux()
	EcranVoyage.montrer(get_tree(), creation.nom, "La carte se prépare…", true)
	await get_tree().process_frame
	await get_tree().process_frame
	Donnees.monde = _monde_du_jeu                 # le jeu reprend la sienne avant de charger celle-ci
	Reseau.demarrer_local("Essai", "voyageur", 0, "", {"carte": cle, "depart": ou})
	get_tree().change_scene_to_file("res://scenes/jeu.tscn" if Reseau.etat and Reseau.etat.id != 0 else "res://scenes/accueil.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and pret:
		relire_modeles()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and creation and creation.sale:
		creation.enregistrer()


func _exit_tree() -> void:
	projet = null
	if _monde_du_jeu:
		Donnees.monde = _monde_du_jeu


# ================================================================ vol libre
func _voler(delta: float) -> void:
	if ui.saisie() or Input.is_key_pressed(KEY_CTRL):
		return
	var d := Vector3.ZERO
	var b := cam.basis
	for x in [[KEY_W, -b.z], [KEY_S, b.z], [KEY_A, -b.x], [KEY_D, b.x], [KEY_E, Vector3.UP], [KEY_Q, Vector3.DOWN], [KEY_SPACE, Vector3.UP]]:
		if Input.is_physical_key_pressed(x[0]):
			d += x[1]
	if d.length() < 0.01:
		return
	var v := vitesse * (3.5 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	cam.position += d.normalized() * v * delta
	var bord := float(monde.taille)
	cam.position = cam.position.clamp(Vector3(2, -90 if vue.sous else -5, 2), Vector3(bord - 2, 420, bord - 2))
	if not vue.sous:
		cam.position.y = maxf(cam.position.y, monde.hauteur(cam.position.x, cam.position.z) + 0.25)


func rayon(p := Vector2.INF) -> Array:
	var q := souris if p == Vector2.INF else p
	return [cam.project_ray_origin(q), cam.project_ray_normal(q)]


## Se placer devant un élément, à la bonne distance.
func cadrer(ids: Array) -> void:
	if ids.is_empty():
		return
	var b := AABB()
	for k in ids.size():
		var c := vue.cadre(ids[k])
		var x: AABB = c[0] * c[1]
		b = x if k == 0 else b.merge(x)
	var r := maxf(1.0, b.size.length() * 0.6)
	cam.position = b.get_center() + cam.basis.z * r / tan(deg_to_rad(cam.fov * 0.5)) * 1.05
	if not vue.sous:
		cam.position.y = maxf(cam.position.y, monde.hauteur(cam.position.x, cam.position.z) + 1.0)


# ================================================================ entrées
func _unhandled_input(e: InputEvent) -> void:
	if not pret:
		return
	if marche:
		_entree_marche(e)
		return
	if e is InputEventMouseMotion:
		if _regard:
			_chemin_souris += e.relative.length()
			lacet -= e.relative.x * 0.0042
			tangage = clampf(tangage - e.relative.y * 0.0042, -1.55, 1.55)
			_orienter()
		elif _panoramique:
			var k := 0.02 * clampf(vitesse / 8.0, 0.4, 6.0)
			cam.position += (-cam.basis.x * e.relative.x + cam.basis.y * e.relative.y) * k
		else:
			souris = e.position
			if outil in ["route", "eau"] and not _trace.is_empty() and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_tirer_route()
			elif _semis != Vector2.INF:
				_semer()
			else:
				_glisser()
	elif e is InputEventMouseButton:
		_bouton(e)
	elif e is InputEventKey and e.pressed:
		if touche(e):
			get_viewport().set_input_as_handled()


func _bouton(e: InputEventMouseButton) -> void:
	if e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if e.pressed:
			get_viewport().gui_release_focus()
			_souris_avant = e.position
			_chemin_souris = 0.0
			_regard = e.button_index == MOUSE_BUTTON_RIGHT
			_panoramique = not _regard
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			var clic := _regard and _chemin_souris < 5.0
			_regard = false
			_panoramique = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().warp_mouse(_souris_avant)
			souris = _souris_avant
			if clic:
				_renoncer()
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
		_molette(1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0, e)
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	souris = e.position
	if e.pressed:
		get_viewport().gui_release_focus()
		_presser(e)
	else:
		_relacher()


func _molette(s: float, e: InputEventMouseButton) -> void:
	if _regard:
		vitesse = clampf(vitesse * (1.2 if s > 0.0 else 1.0 / 1.2), 1.0, 120.0)
		ui.message("Vitesse de vol : %d m/s" % roundi(vitesse))
	elif outil in ["relief", "peindre"] and e.alt_pressed:
		ui.regler_pinceau(ui.pinceau_larg * (1.12 if s > 0.0 else 1.0 / 1.12))
	elif outil in ["galerie", "chemin"] and e.ctrl_pressed:
		haut_plus += s * 0.5
	elif outil == "poser" and e.ctrl_pressed:
		haut_plus += s * (pas if pas > 0.0 else 0.1)
	elif outil == "poser" and e.alt_pressed:
		taille = clampf(taille * (1.05 if s > 0.0 else 1.0 / 1.05), 0.1, 8.0)
	elif outil == "poser":
		tour = fposmod(tour + s * (pas_angle if pas_angle > 0.0 and not e.shift_pressed else 1.0), 360.0)
	elif not selection.is_empty() and e.ctrl_pressed:
		pousser(Vector3(0, s * (pas if pas > 0.0 else 0.05), 0))
	elif not selection.is_empty() and e.shift_pressed:
		pivoter(s * (pas_angle if pas_angle > 0.0 else 1.0))
	else:
		cam.position += cam.project_ray_normal(souris) * s * clampf(vitesse * 0.22, 0.4, 12.0)


## Clic droit bref, ou Échap : on lâche l'outil, puis la sélection.
func _renoncer() -> void:
	if not _glisse.is_empty():
		_glisse = {}
		creation.abandonner()
		choisir(selection)
	elif outil in TRACES and not _trace.is_empty():
		finir_mur()
	elif outil != "choisir":
		prendre("choisir")
	else:
		choisir([])


## Les raccourcis. Rend vrai si la touche a servi.
func touche(e: InputEventKey) -> bool:
	if ui.saisie():
		return false
	if e.ctrl_pressed:
		match e.keycode:
			KEY_Z:
				var l := creation.retablir() if e.shift_pressed else creation.annuler()
				ui.message(("Rétabli : %s" if e.shift_pressed else "Annulé : %s") % l if l != "" else "Rien à annuler." if not e.shift_pressed else "Rien à rétablir.")
				choisir(selection)
			KEY_Y:
				var l := creation.retablir()
				ui.message("Rétabli : %s" % l if l != "" else "Rien à rétablir.")
				choisir(selection)
			KEY_D:
				dupliquer()
			KEY_C:
				if not selection.is_empty():
					copie = creation.modele(selection, "copie", monde)
					_reprendre_angle()
					ui.message("Copié. Ctrl+V pour poser.")
			KEY_V:
				if not copie.is_empty():
					prendre("poser", "copie")
			KEY_S:
				enregistrer()
			KEY_A:
				pass
			_:
				return false
		return true
	match e.physical_keycode:
		KEY_ESCAPE:
			_renoncer()
		KEY_ENTER, KEY_KP_ENTER:
			if outil in TRACES:
				finir_mur()
		KEY_DELETE, KEY_BACKSPACE:
			supprimer()
		KEY_R:
			var a := (pas_angle if pas_angle > 0.0 else 5.0) * (-1.0 if e.shift_pressed else 1.0)
			if outil == "poser":
				tour = fposmod(tour + a, 360.0)
			else:
				pivoter(a)
		KEY_F3:
			ui.mesures.visible = not ui.mesures.visible
		KEY_T:
			tourner = not tourner
			ui.a_rafraichir()
		KEY_F:
			cadrer(selection)
		KEY_V:
			basculer_marche()
		KEY_H:
			ui.masquer()
		KEY_TAB:
			ui.basculer_catalogue()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN:
			_fleche(e.physical_keycode, e.shift_pressed)
		_:
			return false
	return true


## Les flèches poussent la sélection, dans le sens de la vue ; Page haut et Page bas, de haut en bas.
func _fleche(k: int, fin: bool) -> void:
	var d := pas if pas > 0.0 else 0.1
	if fin:
		d = 0.01
	var a := roundf(lacet / (PI * 0.5)) * PI * 0.5
	var v: Vector3 = {KEY_LEFT: Vector3(-1, 0, 0), KEY_RIGHT: Vector3(1, 0, 0), KEY_UP: Vector3(0, 0, -1), KEY_DOWN: Vector3(0, 0, 1), KEY_PAGEUP: Vector3(0, 1, 0), KEY_PAGEDOWN: Vector3(0, -1, 0)}[k]
	if outil == "poser":
		haut_plus += v.y * d
		return
	if outil == "galerie":
		haut_plus += v.y * (0.1 if fin else 0.5)
		return
	pousser(v.rotated(Vector3.UP, a) * d)


# ================================================================ choisir un outil
func prendre(o: String, c := "") -> void:
	if not _trace.is_empty():
		_trace.clear()
		_trace_vu = []
		_montrer_trace()
	sol.ys.clear()
	if pret and o != "choisir" and (o in ["galerie", "chemin"]) != vue.sous and not (o == "poser" and vue.sous and not c.begins_with("bat:") and not c.begins_with("entree:") and not c.begins_with("modele")):
		sol.passer(o in ["galerie", "chemin"])
	outil = o
	cle = c
	_place = {}
	if pret and not o in ["galerie", "chemin"]:
		vue.mines.regler_plafond(INF)
	_montrer_trace()
	ui.aide_vive("")
	tour = 0.0 if o != "poser" else tour
	haut_plus = 0.0
	taille = 1.0
	if _fantome:
		_fantome.queue_free()
		_fantome = null
	if o != "choisir":
		choisir([])
	if o == "poser":
		_fantome = _faire_fantome(c)
		if _fantome:
			add_child(_fantome)
	varier()
	ui.outil_change()


func modele_de(c: String) -> Dictionary:
	if c == "copie":
		return copie
	if c.begins_with("modele:jeu"):
		return Creation.modeles_du_jeu()[int(c.trim_prefix("modele:jeu"))]
	if c.begins_with("modele:"):
		return Creation.bibliotheque()[int(c.trim_prefix("modele:"))]
	return {}


func _faire_fantome(c: String) -> Node3D:
	var n: Node3D
	if c == "copie":
		n = Node3D.new()
		Vignettes._modele(n, copie.merged({"genre": "groupe"}, true))
	elif c.begins_with("modele:"):
		n = Node3D.new()
		Vignettes._modele(n, modele_de(c).merged({"genre": "groupe"}, true))
	else:
		n = Vignettes.contenu(c)
	if n == null:
		return null
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).transparency = 0.0
		(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


# ================================================================ où tomberait l'objet
func _viser_outil() -> void:
	if ui.survolee() or _regard:
		if _fantome:
			_fantome.visible = false
		return
	match outil:
		"poser":
			_place = placement(cle, souris)
			if _fantome:
				_fantome.visible = not _place.is_empty()
				if not _place.is_empty():
					_fantome.position = Vector3(_place.x, _place.y, _place.z)
					_fantome.basis = VueCreation.base({"a": _place.a})
					_fantome.scale = Vector3.ONE * taille
		"mur", "route", "eau", "galerie", "chemin":
			var h := _point_trace()
			if h != Vector2.INF:
				_trace_vu = [h]
				_montrer_trace()
		"ouverture":
			_place = _sur_un_mur()
			_montrer_ouverture()
		"panneau":
			_place = panneau_vise()
			_montrer_panneau()


## Calcule la place d'un objet du catalogue sous la souris : {x, y, z, a, dans, mit…} ou {} si on vise le ciel.
func placement(c: String, ou: Vector2, sauf := [], angle := NAN, garde_haut := NAN) -> Dictionary:
	var r := rayon(ou)
	var hit := vue.viser(r[0], r[1], sauf, VueCreation.PLEIN)
	var genre := c.get_slice(":", 0)
	var ref := c                                # un modèle fait d'un seul objet se pose comme cet objet
	var reg := {}
	var ech := taille
	if genre in ["modele", "copie"]:
		var l: Array = modele_de(c).get("elements", [])
		if l.size() == 1 and l[0].g == "objet":
			ref = str(l[0].c)
			reg = l[0].get("p", {})
			ech *= float(l[0].get("e", 1.0))
	var F := FormesCreation.fiche(ref)
	var t := tour if is_nan(angle) else 0.0
	if hit.is_empty():
		var p: Vector3 = r[0] + r[1] * 9.0
		return {"x": p.x, "y": p.y, "z": p.z, "a": t if is_nan(angle) else angle, "dans": 0}
	var p: Vector3 = hit.p
	var n: Vector3 = hit.n
	if genre == "passage":                     # tourné vers le bord de la carte le plus proche
		var bords := [[p.x, 90.0], [monde.taille - p.x, 270.0], [p.z, 0.0], [monde.taille - p.z, 180.0]]
		bords.sort_custom(func(a, b): return a[0] < b[0])
		return {"x": p.x, "y": p.y if vue.sous else monde.hauteur(p.x, p.z), "z": p.z, "a": fposmod(float(bords[0][1]) + t, 360.0) if is_nan(angle) else angle, "dans": 0}
	if genre == "entree":
		var penche := Mines.angle_de_la_pente(Vector2(p.x, p.z), vue.relief.sol_brut)
		return {"x": p.x, "y": monde.hauteur(p.x, p.z), "z": p.z, "a": fposmod((0.0 if is_nan(penche) else penche) + t, 360.0) if is_nan(angle) else angle, "dans": 0}
	if genre == "bat" or (genre in ["modele", "copie"] and modele_de(c).get("elements", []).any(func(x): return x.g == "batiment")):
		return _place_batiment(c, p, t if is_nan(angle) else angle, sauf)
	var dans := 0 if vue.sous else creation.batiment_en(p + n * 0.05, monde, sauf)
	var base := 0.0
	var origine := Vector2.ZERO
	if dans != 0:
		var R := Creation.repere(creation.elements[dans])
		base = R[1]
		origine = R[0]
	var plus := haut_plus
	var boite := FormesCreation.boite(ref, reg) if ref.get_slice(":", 0) in Creation.OBJETS else AABB()
	var leve := -boite.position.y * ech if boite.position.y < -0.005 and str(F.get("rayon", "")) != "pieces" and ref.begins_with("kit:") else 0.0
	var a := base + t if is_nan(angle) else angle
	var res := {"dans": dans}
	if F.has("toit") and hit.id != 0:                                           # une lucarne, une cheminée : dans le sens de la pente
		var x := Aimant.pan(self, hit, sauf)
		if not x.is_empty():
			res.merge(Aimant.sur_le_toit(F.toit, x.p, x.n, t if is_nan(angle) else 0.0))
			res.y += plus
			if res.has("p") and creation.elements[hit.id].has("graine"):           # ses tuiles sont celles de la maison
				res.p.teinte = (int(creation.elements[hit.id].graine) / 3) % HabitVille.TOITS.size()
			return res
	if ui.aimant and genre == "kit" and F.has("aimant") and is_equal_approx(ech, 1.0) and not Input.is_key_pressed(KEY_ALT):
		var x := Aimant.place(self, ref, hit, t if is_nan(angle) else angle, not is_nan(angle), sauf)
		if not x.is_empty():
			res.merge(x)
			res.y += plus
			return res
	if F.get("mur", false):
		if absf(n.y) < 0.6:
			a = rad_to_deg(atan2(n.x, n.z)) + (t if is_nan(angle) else 0.0)
			var y := p.y - boite.get_center().y * ech
			if pas > 0.0:
				y = snappedf(y, pas)
			p = Vector3(p.x, y, p.z) + n * 0.004
			if pas > 0.0:
				var l := Vector2(p.x, p.z) - origine
				var tg := Vector2(-n.z, n.x).normalized()
				var u := l.dot(tg)
				var q := l + tg * (snappedf(u, pas) - u)
				p = Vector3(origine.x + q.x, p.y, origine.y + q.y)
		else:
			p.y += leve
		res.merge({"x": p.x, "y": p.y + plus, "z": p.z, "a": fposmod(a + float(F.get("tourne", 0.0)), 360.0)})
		return res
	if F.get("plafond", false) and n.y > 0.5:
		var haut := vue.viser(p + Vector3.UP * 0.3, Vector3.UP, sauf, VueCreation.PLEIN, 12.0)
		p.y = haut.p.y if not haut.is_empty() else p.y + 2.6 - boite.position.y
	elif F.get("plafond", false):
		pass
	elif absf(n.y) < 0.5 and genre != "pnj" and hit.id != 0 and creation.elements[hit.id].g in ["batiment", "mur"] and not F.has("escalier"):
		# contre un mur : l'objet s'y adosse, les pieds au sol
		if is_nan(angle):
			a = rad_to_deg(atan2(n.x, n.z)) + t
		var fond := absf(boite.position.z) if is_zero_approx(fmod(absf(t), 180.0)) else maxf(absf(boite.position.x), absf(boite.position.z))
		p += n * (fond * ech + 0.02)
		var bas := vue.viser(p + Vector3.UP * 0.15, Vector3.DOWN, sauf, VueCreation.PLEIN, 30.0)
		if not bas.is_empty():
			p.y = bas.p.y
		p.y += leve
		res.merge({"x": p.x, "y": p.y + plus, "z": p.z, "a": fposmod(a, 360.0)})
		return res
	else:
		if absf(n.y) < 0.5:                         # le flanc d'un autre objet : on se pose devant
			p += n * (maxf(absf(boite.position.z), 0.2) * ech + 0.02)
			var bas := vue.viser(p + Vector3.UP * 0.1, Vector3.DOWN, sauf, VueCreation.PLEIN, 30.0)
			if not bas.is_empty():
				p.y = bas.p.y
		if F.has("escalier") and dans != 0 and is_nan(angle):
			a = base + snappedf(t, 90.0)
			if creation.elements[dans].g == "batiment":
				var q := _caler_escalier(dans, Vector2(p.x, p.z), a, FormesCreation.montee(ref, reg)[0] * ech)
				p = Vector3(q.x, p.y, q.y)
		elif pas > 0.0:
			var l := (Vector2(p.x, p.z) - origine).rotated(deg_to_rad(base))
			l = l.snapped(Vector2(pas, pas))
			var q := origine + l.rotated(-deg_to_rad(base))
			if hit.id == 0:
				p.y = monde.hauteur(q.x, q.y)
			p = Vector3(q.x, p.y, q.y)
		p.y += leve
	res.merge({"x": p.x, "y": (p.y if is_nan(garde_haut) else garde_haut) + plus, "z": p.z, "a": fposmod(a, 360.0)})
	return res


## Dans un bâtiment, un escalier arrive pile au bord d'une case, au milieu de sa largeur : le plancher s'ouvre proprement.
func _caler_escalier(bat: int, q: Vector2, a: float, long: float) -> Vector2:
	var s := Creation.emprise(creation.elements[bat])
	var dir := Vector2(0, -1).rotated(-deg_to_rad(a - float(creation.elements[bat].a)))           # sens de la montée, dans le plan
	var haut := Batiments.vers_plan(s, q.x, q.y) + dir * long
	if absf(dir.x) > 0.5:
		haut = Vector2(snappedf(haut.x, 2.0), snappedf(haut.y - 1.0, 2.0) + 1.0)
	else:
		haut = Vector2(snappedf(haut.x - 1.0, 2.0) + 1.0, snappedf(haut.y, 2.0))
	haut = haut.clamp(Vector2(0, 0), Vector2(float(s.w) * 2.0, float(s.d) * 2.0))
	var pied := haut - dir * long
	return Batiments.vers_monde(s, pied.x, pied.y)


## Les maisons où sont ces escaliers.
func _maisons_d_escaliers(ids: Array) -> Array:
	var l := []
	for id in ids:
		var e: Dictionary = creation.elements.get(id, {})
		if e.get("g", "") == "objet" and e.has("dans") and FormesCreation.fiche(str(e.c)).has("escalier") and not int(e.dans) in l:
			l.append(int(e.dans))
	return l


## Les trous qu'ouvrent les escaliers posés dans cette maison : [{n: étage où ils arrivent, p: quatre points}].
func _trous_d_escaliers(bat: int) -> Array:
	var e: Dictionary = creation.elements[bat]
	var sol := Creation.sol_de(e, monde)
	var trous := []
	for x in creation.elements.values():
		if x.g != "objet" or int(x.get("dans", 0)) != bat:
			continue
		var m := FormesCreation.montee(str(x.c), x.get("p", {}))
		if m.is_empty():
			continue
		var k := float(x.get("e", 1.0))
		var n := roundi((float(x.y) - sol) / 3.0) + 1
		if absf(float(x.y) + float(m[1]) * k - sol - 3.0 * n) > 0.45:
			continue                                 # il n'arrive pas à un étage
		var L := float(m[0]) * k
		var sous := 1.02 if e.g == "batiment" else 0.85        # tant qu'on est monté de moins que ça, on passe sous le plancher
		var u0 := L * sous / maxf(sous, float(m[1]) * k)
		var w := float(m[2]) * k * 0.5 + 0.06
		var pied := Vector2(float(x.x), float(x.z))
		var dir := Vector2(0, -1).rotated(-deg_to_rad(float(x.a)))
		var cote := Vector2(-dir.y, dir.x)
		trous.append({"n": n, "p": [pied + dir * u0 - cote * w, pied + dir * L - cote * w, pied + dir * L + cote * w, pied + dir * u0 + cote * w].map(func(q): return [q.x, q.y])})
	return trous


## Ouvre le plancher au-dessus de chaque escalier posé dans cette maison, et le referme là où il n'y en a plus. Un escalier qui
## arrive sous un étage à part ouvre aussi le sol de celui-ci.
func _ouvrir_planchers(bat: int) -> void:
	if not creation.elements.has(bat):
		return
	var e: Dictionary = creation.elements[bat]
	var trous := _trous_d_escaliers(bat)
	if e.g == "mur":
		var dessous := int(e.get("sur", 0))
		if creation.elements.has(dessous):
			var N := FormesMaison.niveaux(creation.elements[dessous])
			for t in _trous_d_escaliers(dessous):
				if int(t.n) == N:
					trous.append({"n": 0, "p": t.p})
		if JSON.stringify(e.get("trous", [])) != JSON.stringify(trous):
			creation.modifier(bat, {"trous": trous if not trous.is_empty() else null})
		for i in creation.etages_sur(bat):
			_ouvrir_planchers(i)
		return
	var P := Creation.plan_de(e)
	var s := Creation.emprise(e)
	var vides := {}
	for t in trous:
		var a := Vector2(t.p[0][0], t.p[0][1])
		var u := Vector2(t.p[1][0], t.p[1][1]) - a
		var v := Vector2(t.p[3][0], t.p[3][1]) - a
		for i in 13:
			for j in [0.2, 0.5, 0.8]:
				var q: Vector2 = a + u * (0.04 + 0.92 * i / 12.0) + v * j
				vides["%s:%d" % [Batiments.case_de(s, q.x, q.y), t.n]] = true
	var l := []
	var change := false
	for m in P.modules:
		var c: Dictionary = m
		var ici := vides.has("%s:%d" % [Vector2i(int(m.i), int(m.j)), int(m.n)])
		if m.t == "tremie" and m.has("etait") and not ici:
			c = {"t": m.etait, "i": m.i, "j": m.j, "n": m.n}
			change = true
		elif ici and Batiments.def(m.t).get("famille", "") == "sol":
			c = {"t": "tremie", "i": m.i, "j": m.j, "n": m.n, "etait": m.t}
			change = true
		l.append(c)
	if change:
		creation.modifier(bat, {"modules": l, "w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)), "toits": P.get("toits", {})})


## Un bâtiment se pose au sol ; près d'une maison, il vient se coller à elle, façades alignées.
func _place_batiment(c: String, p: Vector3, a: float, sauf := []) -> Dictionary:
	var P: Dictionary = {}
	if c.begins_with("bat:"):
		P = Donnees.construction.plans[c.substr(4)]
	elif c.begins_with("#"):
		P = Creation.plan_de(creation.elements[int(c.substr(1))])
	else:
		for e in modele_de(c).elements:
			if e.g == "batiment":
				P = Creation.plan_de(e)
				break
	var q := Vector2(p.x, p.z)
	if pas > 0.0:
		q = q.snapped(Vector2(pas, pas))
	var res := {"x": q.x, "z": q.y, "a": fposmod(a, 360.0), "dans": 0, "colle": 0}
	var court := 2.2
	if ui.coller_maisons:
		for id in creation.elements:
			var b: Dictionary = creation.elements[id]
			if b.g != "batiment" or id in sauf or Vector2(float(b.x), float(b.z)).distance_to(q) > 24.0:
				continue
			var B := Creation.plan_de(b)
			for sg in [1.0, -1.0]:
				var l := Vector2(sg * (float(B.w) + float(P.w)), float(B.d) - float(P.d))
				var m := Vector2(float(b.x), float(b.z)) + l.rotated(-deg_to_rad(float(b.a)))
				if m.distance_to(q) < court:
					court = m.distance_to(q)
					res = {"x": m.x, "z": m.y, "a": float(b.a), "dans": 0, "colle": id, "cote": 3 if sg > 0.0 else 1}
	res.y = Batiments.base_y(monde, {"x": res.x, "z": res.z, "r": 0, "a": deg_to_rad(res.a), "w": int(P.w), "d": int(P.d)}) + haut_plus
	return res


# ================================================================ poser
func _presser(e: InputEventMouseButton) -> void:
	match outil:
		"poser" when cle.begins_with("nature:"):
			if not _place.is_empty():                    # le clic en pose une ; bouton tenu, on sème
				creation.commencer("Semer")
				creation.ajouter(nouvel_element(cle, _place))
				_semis = Vector2(_place.x, _place.z)
				ui.compter(cle)
				varier()
		"poser":
			poser_ici()
		"relief", "peindre":
			sol.commencer_coup()
		"mur", "route", "eau", "galerie", "chemin":
			_main_levee = 0
			if e.double_click and _trace.size() > 1:
				finir_mur()
			else:
				_ajouter_point()
		"ouverture":
			_percer()
		"panneau":
			changer_panneau()
		"arbres":
			var r := rayon()
			var id := vue.arbre_vise(r[0], r[1])
			if id >= 0:
				creation.commencer("Enlever un arbre")
				creation.ajouter({"g": "coupe", "res": id})
				creation.finir()
		_:
			_presser_choix(e)


## Angle et taille au hasard pour la prochaine plante.
func varier() -> void:
	if outil != "poser" or not cle.begins_with("nature:"):
		return
	if ui.varier:
		tour = randf() * 360.0
		taille = randf_range(0.8, 1.22)
	else:
		taille = 1.0


## Semer : des plantes au hasard autour de la souris, à mesure qu'elle avance.
func _semer() -> void:
	var r := rayon()
	var h := vue.viser(r[0], r[1], [], VueCreation.PLEIN)
	if h.is_empty():
		return
	var q := Vector2(h.p.x, h.p.z)
	var b := FormesCreation.boite(cle)
	var place := maxf(0.3, maxf(b.size.x, b.size.z) * (0.62 if b.size.y > 3.0 else 0.9))
	var R: float = ui.semis_rayon
	var avance := maxf(place, R * 0.8)
	if q.distance_to(_semis) < avance:
		return
	_semis = q
	var nb := clampi(roundi(2.0 * R * avance / (place * place * 3.2)), 1, 24)
	var pris: Array[Vector2] = []
	for k in nb:
		var o := q + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * R
		if pris.any(func(x): return x.distance_to(o) < place * 0.8):
			continue
		var s := vue.viser(Vector3(o.x, h.p.y + 3.0, o.y), Vector3.DOWN, [], VueCreation.PLEIN, 30.0)
		if s.is_empty() or s.n.y < 0.55 or absf(s.p.y - h.p.y) > 2.5 + R or (s.id != 0 and str(creation.elements[s.id].get("c", "")).begins_with("nature:")):
			continue                                 # trop raide, ou déjà un arbre, un rocher
		pris.append(o)
		varier()
		creation.ajouter(nouvel_element(cle, {"x": o.x, "y": s.p.y, "z": o.y, "a": tour, "dans": creation.batiment_en(s.p + Vector3.UP * 0.05, monde) if s.id != 0 else 0}))


func poser_ici() -> Array:
	if _place.is_empty():
		return []
	creation.commencer("Poser")
	var neufs := []
	var genre := cle.get_slice(":", 0)
	if genre in ["modele", "copie"]:
		var M := modele_de(cle)
		neufs = creation.poser_modele(M, Vector3(_place.x, _place.y, _place.z), _place.a, monde)
		if int(_place.get("dans", 0)) != 0:
			for id in neufs:
				if creation.elements[id].g in ["objet", "pnj"] and not creation.elements[id].has("dans"):
					creation.modifier(id, {"dans": int(_place.dans)})
	else:
		var x := nouvel_element(cle, _place)
		if x.is_empty():
			creation.finir()
			return []
		if x.g == "entree":
			var fait := [0]
			sol.changer_eau(func(): fait[0] = creation.ajouter(x))
			neufs = fait
		else:
			neufs = [creation.ajouter(x)]
	if int(_place.get("colle", 0)) != 0 and not neufs.is_empty():
		_mitoyen(neufs[0], int(_place.colle), int(_place.cote))
	for id in neufs:
		_degager(id)
	for b in _maisons_d_escaliers(neufs):
		_ouvrir_planchers(b)
	creation.finir()
	ui.compter(cle)
	if genre == "entree":                            # la suite se dessine dessous, à partir du pied de la descente
		vue.recomposer()
		vue.mines.y_travail = float(creation.elements[neufs[0]].y)
		prendre("galerie", "galerie")
		ui.ouvrir_rayon("mines")
		ui.message("Entrée posée. Te voici sous terre : trace ta première galerie à partir du bas de la descente.")
		return neufs
	if genre == "passage":
		prendre("choisir")
		choisir(neufs)
		ui.message("Choisis à droite où mène ce chemin.")
		return neufs
	if not serie or genre == "copie" and false:
		prendre("choisir")
		choisir(neufs)
	return neufs


## Les arbres et les rochers de la carte s'effacent là où l'on bâtit.
func _degager(id: int) -> void:
	var e: Dictionary = creation.elements.get(id, {})
	if not e.get("g", "") in ["batiment", "mur", "route", "eau", "entree", "passage"] or e.has("dans") or e.has("sur") or Routes.dessous(e):
		return
	var tr := Routes.ligne(e) if e.g in ["route", "eau"] else PackedVector2Array()
	var pris := {}
	for x in creation.elements.values():
		if x.g == "coupe":
			pris[int(x.res)] = true
	var c: Array = vue.cadre(id)
	var b: AABB = (c[0] * c[1]).grow(4.0 + (float(e.get("larg", 3.0)) if e.g in ["route", "eau"] else 0.0))
	var n := 0
	for r in monde.ressources:
		var q := Vector2(float(r[2]), float(r[3]))
		if q.x < b.position.x or q.x > b.end.x or q.y < b.position.z or q.y > b.end.z or pris.has(int(r[0])) or (r.size() > 6 and int(r[6]) < 0):
			continue
		var marge := (2.4 if str(r[1]) in ["pin", "chene"] else 1.0) * float(r[5])
		var d := INF
		if e.g == "batiment":
			d = Batiments.distance(Creation.emprise(e), q.x, q.y)
		elif e.g == "entree":
			d = q.distance_to(Vector2(float(e.x), float(e.z))) - 3.0
		elif e.g == "eau":                            # tout ce qui aurait les pieds dans l'eau
			d = Routes.distance(tr, Eaux.larg(e) * 0.5, Eaux.lac(e), q)
			marge = 0.4
		elif e.g == "route":                          # le tronc hors du chemin suffit : les branches peuvent passer au-dessus
			d = Routes.distance(tr, Routes.larg(e) * 0.5, Routes.plein(e), q)
			marge = (0.7 if str(r[1]) in ["pin", "chene"] else 0.9) * float(r[5])
		else:
			var p := FormesMurs.points(e)
			if Creation.conteneur(e) and Geometry2D.is_point_in_polygon(q, p):
				d = 0.0
			for s in FormesMurs.nb_cotes(e):
				d = minf(d, Geometry2D.get_closest_point_to_segment(q, p[s], p[(s + 1) % p.size()]).distance_to(q) - FormesMurs.ep(e) * 0.5)
			for t in FormesMurs.tours(e):
				d = minf(d, q.distance_to(t.c) - float(t.r))
		if d < marge:
			creation.ajouter({"g": "coupe", "res": int(r[0])})
			n += 1
	if n > 0:
		ui.message("%d arbre%s ou rocher%s enlevé%s pour faire la place." % [n, "s" if n > 1 else "", "s" if n > 1 else "", "s" if n > 1 else ""])


## Deux maisons collées : ni fenêtre dans le mur commun, ni toit qui déborde chez la voisine.
func _mitoyen(neuf: int, voisin: int, cote: int) -> void:
	for x in [[neuf, cote], [voisin, (cote + 2) % 4]]:
		var m: Array = creation.elements[x[0]].get("mit", []).duplicate()
		if not x[1] in m:
			m.append(x[1])
			creation.modifier(x[0], {"mit": m})


func nouvel_element(c: String, p: Dictionary) -> Dictionary:
	var genre := c.get_slice(":", 0)
	var nom := c.substr(genre.length() + 1)
	if genre in Creation.OBJETS:
		genre = "objet"
	match genre:
		"objet":
			var e := {"g": "objet", "c": c, "x": p.x, "y": p.y, "z": p.z, "a": p.a}
			if not is_equal_approx(taille, 1.0):
				e.e = taille
			if p.has("p"):
				e.p = p.p
			if int(p.dans) != 0:
				e.dans = int(p.dans)
			if vue.sous:
				e.mine = true
			return e
		"passage":
			var e := {"g": "passage", "x": p.x, "z": p.z, "a": p.a, "larg": 2.4 if vue.sous else 6.0, "nom": "", "vers": "", "arr": ""}
			if vue.sous:
				e.mine = true
				e.y = p.y
			return e
		"entree":
			return sol.entree_ici(Vector3(p.x, p.y, p.z), p.a)
		"bat":
			var e := {"g": "batiment", "plan": nom, "nom": str(Donnees.construction.plans[nom].nom), "x": p.x, "z": p.z, "a": p.a, "habit": Creation.habit_de(nom), "graine": 1 + randi() % 1000000}
			if not is_zero_approx(haut_plus):
				e.dy = haut_plus
			return e
		"pnj":
			var e := {"g": "pnj", "nom": "", "metier": "", "skin": nom, "posture": "debout", "x": p.x, "y": p.y, "z": p.z, "a": p.a}
			if int(p.dans) != 0:
				e.dans = int(p.dans)
			if vue.sous:
				e.mine = true
			return e
	return {}


# ================================================================ tracer une route
func _point_route() -> Vector2:
	var r := rayon()
	var s := vue.sol(r[0], r[1])
	if s == Vector3.INF:
		return Vector2.INF
	var q := Vector2(s.x, s.z)
	if _trace.size() > 2 and q.distance_to(_trace[0]) < 1.6:
		return _trace[0]
	# un bout s'accroche à une autre route : à son extrémité, sinon en son milieu (Alt tenue : non)
	if not Input.is_key_pressed(KEY_ALT):
		var court := INF
		var mieux := q
		for id in (vue.routes() if outil == "route" else []):
			var R: Dictionary = vue.voirie.routes[id]
			if not (R.rect as Rect2i).grow(3).has_point(Vector2i(q)) or Routes.plein(R.e):
				continue
			var l: PackedVector2Array = R.l
			for b in ([] if FormesMurs.ferme(R.e) else [l[0], l[l.size() - 1]]):
				if q.distance_to(b) < 2.4 and q.distance_to(b) - 3.0 < court:
					court = q.distance_to(b) - 3.0
					mieux = b
			for k in l.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(q, l[k], l[k + 1])
				if c.distance_to(q) < maxf(1.0, Routes.larg(R.e) * 0.5) and c.distance_to(q) < court:
					court = c.distance_to(q)
					mieux = c
		if court < INF:
			return mieux
	if pas > 0.0:
		q = q.snapped(Vector2(pas, pas))
	if not _trace.is_empty() and Input.is_key_pressed(KEY_SHIFT):
		var o: Vector2 = _trace.back()
		var base: float = (o - _trace[_trace.size() - 2]).angle() if _trace.size() > 1 else 0.0
		var g := base + snappedf((q - o).angle() - base, deg_to_rad(15.0))
		q = o + Vector2.from_angle(g) * (q - o).dot(Vector2.from_angle(g))
	return q


## Dessiner la route à main levée : un point tous les quelques mètres tant que le bouton est tenu.
func _tirer_route() -> void:
	var r := rayon()
	var s := vue.sol(r[0], r[1])
	if s == Vector3.INF:
		return
	var q := Vector2(s.x, s.z)
	var choisie := ui.eau_larg if outil == "eau" else ui.route_larg
	if q.distance_to(_trace.back()) > maxf(3.0, choisie if choisie > 0.0 else float(Creation.D()["eaux" if outil == "eau" else "routes"][cle].larg)):
		_trace.append(q)
		_main_levee += 1
	_trace_vu = [q]
	_montrer_trace()


func _route_neuve(pts: Array, boucle: bool) -> Dictionary:
	var e := {"g": "route", "genre": cle, "points": pts.map(func(q): return [q.x, q.y]), "ferme": boucle, "courbe": ui.route_courbe,
		"larg": ui.route_larg if ui.route_larg > 0.0 else float(Creation.D().routes[cle].larg)}
	if boucle:
		e.plein = ui.route_place
	if ui.route_bord != "" and cle != "herbe":
		e.bord = ui.route_bord
	return e


func finir_route(boucle := false) -> void:
	if _trace.size() > 1:
		var e := _route_neuve(_trace, boucle)
		creation.commencer("Tracer une route")
		var id := creation.ajouter(e)
		_degager(id)
		creation.finir()
		var eau := Routes.passages_d_eau(e, monde).size() if cle != "herbe" else 0
		if eau > 0:
			ui.message("Cette route traverse l'eau. Choisis-la, puis « Poser un pont ».")
		elif boucle:
			ui.message("Place posée." if e.plein else "Boucle posée.")
	_trace.clear()
	_trace_vu = []
	_main_levee = 0
	_montrer_trace()


## Un pont à chaque endroit où cette route passe l'eau, dans l'axe et à la bonne longueur.
func poser_ponts(id: int) -> int:
	var e: Dictionary = creation.elements[id]
	if not Routes.est(e):
		return 0
	var n := 0
	creation.commencer("Poser un pont")
	for p in Routes.passages_d_eau(e, monde):
		if creation.elements.values().any(func(x): return x.g == "objet" and str(x.c).contains("pont") and Vector2(float(x.x) - p.x, float(x.z) - p.z).length() < p.long * 0.5):
			continue
		var pierre := str(e.genre) in ["pave", "dalles"]
		var c := "compo:pont" if pierre else "compo:pont_bois"
		var fond := 0.5
		var dir := Vector2.from_angle(-deg_to_rad(p.a))
		for k in 21:
			var q: Vector2 = Vector2(p.x, p.z) + dir * p.long * (k / 20.0 - 0.5)
			fond = maxf(fond, p.y - monde.hauteur(q.x, q.y) + 0.6)
		var R := {"long": snappedf(p.long + (3.0 if pierre else 1.0), 0.5), "larg": Routes.larg(e) + (0.4 if pierre else 0.2), "fleche": snappedf(clampf(p.long * 0.04, 0.3, 1.6), 0.1)}
		if not pierre:
			R.pieux = snappedf(minf(fond, 14.0), 0.5)
			R.rampe = 1.0
		creation.ajouter({"g": "objet", "c": c, "x": p.x, "y": p.y, "z": p.z, "a": p.a, "p": R})
		n += 1
	creation.finir()
	ui.message(("%d pont%s posé%s." % [n, "s" if n > 1 else "", "s" if n > 1 else ""]) if n > 0 else "Cette route ne traverse pas l'eau, ou elle a déjà son pont.")
	return n


# ================================================================ tracer un mur
func _point_trace() -> Vector2:
	if outil == "galerie":
		return sol.point_galerie()
	if outil == "chemin":
		return sol.point_chemin()
	if outil in ["route", "eau"]:
		return _point_route()
	var r := rayon()
	var s := vue.viser(r[0], r[1], [], VueCreation.PLEIN)
	if s.is_empty():
		return Vector2.INF
	var q := Vector2(s.p.x, s.p.z)
	if _trace.is_empty():
		# une cloison ou un mur commencé sur le plancher d'une maison lui appartient
		_trace_dans = creation.batiment_en(s.p + Vector3.UP * 0.1, monde) if _maison() else 0
		_trace_y = s.p.y
	else:
		var d: Vector2 = _trace[0]
		if _trace.size() > 2 and q.distance_to(d) < (1.6 if _maison() else 1.2):
			return d                                # on referme
	for id in creation.elements:                     # s'accroche au bout d'un autre mur
		var e: Dictionary = creation.elements[id]
		if e.g == "mur":
			for x in e.points:
				if Vector2(float(x[0]), float(x[1])).distance_to(q) < 0.7:
					return Vector2(float(x[0]), float(x[1]))
	if pas > 0.0:
		q = q.snapped(Vector2(pas, pas))
	if _maison() and ui.maison_droits and not _trace.is_empty() and not Input.is_key_pressed(KEY_SHIFT):
		return _au_carre(q)
	if not _trace.is_empty() and (Input.is_key_pressed(KEY_SHIFT) or ui.angles_droits):
		var o: Vector2 = _trace.back()
		var base := 0.0
		if _trace.size() > 1:
			base = (o - _trace[_trace.size() - 2]).angle()
		var v := q - o
		var g := base + snappedf(v.angle() - base, deg_to_rad(45.0 if ui.angles_droits else 15.0))
		q = o + Vector2.from_angle(g) * v.dot(Vector2.from_angle(g))
	return q


## Une maison à angles droits : le premier mur va où l'on veut (les suivants sont d'équerre avec lui), et le bout s'aligne sur le
## point de départ quand on arrive à sa hauteur.
func _au_carre(q: Vector2) -> Vector2:
	var o: Vector2 = _trace.back()
	var v := q - o
	if _trace.size() == 1:
		var g := snappedf(v.angle(), PI * 0.5)
		return o + Vector2.from_angle(g) * v.dot(Vector2.from_angle(g)) if absf(angle_difference(v.angle(), g)) < 0.1 else q
	var base: float = (_trace[1] - _trace[0]).angle()
	var u := Vector2.from_angle(base + snappedf(v.angle() - base, PI * 0.5))
	var l := v.dot(u)
	var a: float = (_trace[0] - o).dot(u)
	return o + u * (a if absf(a - l) < 1.0 and absf(a) > 0.5 else l)


func _ajouter_point() -> void:
	var q := _point_trace()
	if q == Vector2.INF:
		return
	if _trace.size() > 2 and q.is_equal_approx(_trace[0]):
		finir_mur(true)
		return
	if not _trace.is_empty() and q.distance_to(_trace.back()) < 0.15:
		return
	_trace.append(q)
	if outil in ["galerie", "chemin"]:
		sol.point_pose()
	_trace_t = Time.get_ticks_msec()
	_montrer_trace()


## Le style choisi est-il un mur de maison (panneaux de 2 m) ?
func _maison() -> bool:
	return str(Creation.D().murs.get(cle, {}).get("genre", "")) == "maison"


## On referme une maison à angles droits : trois points suffisent (le quatrième angle s'ajoute), et le dernier angle glisse
## jusqu'à être d'équerre avec le premier.
func _refermer_au_carre() -> void:
	var u: Vector2 = (_trace[1] - _trace[0]).normalized()
	var fin: Vector2 = _trace[0] - _trace.back()
	if fin.length() < 0.2 or minf(absf(fin.normalized().dot(u)), absf(fin.normalized().cross(u))) < 0.02:
		return
	if _trace.size() == 3:
		_trace.append(_trace[0] + _trace[2] - _trace[1])
		return
	var d: Vector2 = (_trace.back() - _trace[_trace.size() - 2]).normalized()
	var q: Vector2 = _trace.back() + d * fin.dot(d)
	if q.distance_to(_trace[_trace.size() - 2]) > 0.5:
		_trace[_trace.size() - 1] = q


func finir_mur(boucle := false) -> void:
	if outil == "route":
		finir_route(boucle)
		return
	if outil == "eau":
		sol.finir_eau(boucle)
		return
	if outil == "galerie":
		sol.finir_galerie(boucle)
		return
	if outil == "chemin":
		sol.finir_chemin(boucle)
		return
	if boucle and _maison() and ui.maison_droits and _trace.size() > 2:
		_refermer_au_carre()
	if _trace.size() > 1:
		var e := _mur_neuf(_trace, boucle)
		creation.commencer("Tracer un mur")
		var id := creation.ajouter(e)
		_degager(id)
		creation.finir()
		_graine_trace = 1 + randi() % 1000000
		if e.has("sur"):
			_ouvrir_planchers(id)
		ui.message("Mur posé. Prends « Fenêtre » ou « Porte de maison » et clique sur un panneau pour l'ouvrir." if _maison() else "Mur posé. Clique dessus avec l'outil Choisir pour régler sa hauteur, ses tours et ses portes.")
	_trace.clear()
	_trace_vu = []
	_montrer_trace()


func _mur_neuf(pts: Array, boucle: bool) -> Dictionary:
	var S: Dictionary = Creation.D().murs[cle]
	if S.genre == "maison":
		var m := {"g": "mur", "style": cle, "points": pts.map(func(q): return [q.x, q.y]), "ferme": boucle, "niveaux": ui.maison_etages, "graine": _graine_trace, "sol": "plancher" if ui.maison_sol else ""}
		if boucle and ui.maison_dessus != "":
			m.toit = ui.maison_dessus
		if ui.maison_etages > 1 and cle in ["maison_pierre", "maison_brique", "maison_taille"]:
			m.mat_haut = "colombage"
		var E: Dictionary = creation.elements.get(_trace_dans, {})
		if boucle and E.get("g", "") == "mur" and absf(_trace_y - FormesMaison.dessus(E, monde)) < 0.3:      # sur une terrasse : un étage à part
			m.merge({"y": FormesMaison.dessus(E, monde), "sur": _trace_dans}, true)
		elif _trace_dans != 0 and not E.is_empty():
			m.merge({"y": _trace_y, "dans": _trace_dans, "sol": "", "niveaux": 1}, true)
			m.erase("toit")
			m.erase("mat_haut")
		return m
	var e := {"g": "mur", "style": cle, "points": pts.map(func(q): return [q.x, q.y]), "ferme": boucle, "haut": ui.mur_haut if ui.mur_haut > 0.0 else float(S.haut)}
	if S.genre == "rempart":
		var h := -INF
		for q in pts:
			h = maxf(h, monde.hauteur(q.x, q.y))
		e.alt = h + float(e.haut)
	if S.get("tours", false) and ui.mur_tours:
		e.tours = {}
		for k in pts.size():
			e.tours[str(k)] = {"r": 2.8, "sup": 0.0, "cotes": 8, "toit": false}
	return e


func _montrer_trace() -> void:
	if _trace_mi:
		_trace_mi.queue_free()
		_trace_mi = null
	if outil != "route" and vue.voirie and vue.voirie.routes.has(-1):
		vue.voirie.changer(-1, {})
	if vue.mines and vue.mines.chemins.has(-1):
		vue.mines.chemin(-1, {})
	if not outil in TRACES:
		return
	var pts := _trace.duplicate()
	if not _trace_vu.is_empty() and (pts.is_empty() or (_trace_vu[0] as Vector2).distance_to(pts.back()) > 0.1):
		pts.append(_trace_vu[0])
	if pts.is_empty():
		if vue.voirie.routes.has(-1):
			vue.voirie.changer(-1, {})
		return
	_trace_mi = Node3D.new()
	add_child(_trace_mi)
	if outil == "route":
		_montrer_route(pts)
	elif outil == "eau":
		sol.montrer_eau(pts)
		return
	elif outil == "galerie":
		sol.montrer_galerie(pts)
		return
	elif outil == "chemin":
		sol.montrer_chemin(pts)
		return
	elif pts.size() > 1:
		var boucle: bool = pts.size() > 3 and (pts.back() as Vector2).is_equal_approx(pts[0])
		if boucle:
			pts.pop_back()
		var neuf := _mur_neuf(pts, boucle)
		if neuf.has("graine"):
			neuf.erase("toit")                          # le toit vient quand le tracé est fini
		var r := FormesMurs.assembler(neuf, monde)
		if r.mur.get_surface_count() > 0:
			_trace_mi.add_child(Vignettes._mi(r.mur, Kits.materiau()))
		var L := (pts.back() as Vector2).distance_to(pts[pts.size() - 2])
		ui.aide_vive(FormesMaison.compte(L) if _maison() else "%.1f m" % L)
	for q in pts:
		_trace_mi.add_child(_bille(Vector3(q.x, monde.hauteur(q.x, q.y) + 0.1, q.y), 0.14, Color("ffd76a")))


## La route en cours se peint sur le sol, comme elle sera.
func _montrer_route(pts: Array) -> void:
	var boucle: bool = pts.size() > 3 and (pts.back() as Vector2).is_equal_approx(pts[0])
	if boucle:
		pts.pop_back()
	var n := {}
	if pts.size() > 1:
		n = _route_neuve(pts, boucle)
		var l := Routes.ligne(n)
		var L := 0.0
		for k in l.size() - 1:
			L += l[k].distance_to(l[k + 1])
		ui.aide_vive("%d m" % roundi(L))
	else:
		_trace_mi.add_child(_bille(Vector3(pts[0].x, monde.hauteur(pts[0].x, pts[0].y) + 0.1, pts[0].y), 0.2, Color("ffd76a")))
	var avant: Dictionary = vue.voirie.routes.get(-1, {}).get("e", {})
	if JSON.stringify(avant) != JSON.stringify(n):
		vue.voirie.changer(-1, n)


func _bille(p: Vector3, r: float, c: Color, forme := "bille") -> MeshInstance3D:
	var m: Mesh
	if forme == "bille":
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 12
		s.rings = 6
		m = s
	else:
		var b := BoxMesh.new()
		b.size = Vector3.ONE * r * 1.7
		m = b
	var mi := Vignettes._mi(m, VueCreation.trait_visible(c))
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ================================================================ percer une porte
## Le mur visé : {id, s (côté), u (0 à 1), p}, ou {}.
func _sur_un_mur(ou := Vector2.INF) -> Dictionary:
	var r := rayon(ou)
	var hit := vue.viser(r[0], r[1])
	if hit.is_empty() or hit.id == 0 or creation.elements[hit.id].g != "mur":
		return {}
	return _cote_proche(hit.id, Vector2(hit.p.x, hit.p.z))


func _cote_proche(id: int, q: Vector2) -> Dictionary:
	var e: Dictionary = creation.elements[id]
	var p := FormesMurs.points(e)
	var res := {}
	var court := INF
	for s in FormesMurs.nb_cotes(e):
		var a := p[s]
		var b := p[(s + 1) % p.size()]
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		if c.distance_to(q) < court:
			court = c.distance_to(q)
			res = {"id": id, "s": s, "u": a.distance_to(c) / maxf(0.01, a.distance_to(b)), "p": c, "t": (b - a).normalized(), "L": a.distance_to(b)}
	return res


func _montrer_ouverture() -> void:
	if _trace_mi:
		_trace_mi.queue_free()
		_trace_mi = null
	if _place.is_empty():
		return
	var O: Dictionary = Creation.D().ouvertures[cle]
	_trace_mi = Node3D.new()
	add_child(_trace_mi)
	var b := BoxMesh.new()
	b.size = Vector3(float(O.larg), float(O.haut), FormesMurs.ep(creation.elements[_place.id]) + 0.3)
	var mi := Vignettes._mi(b, VueCreation.trait_visible(Color(0.4, 1.0, 0.5, 0.45) if float(_place.L) > float(O.larg) else Color(1.0, 0.3, 0.25, 0.45), false))
	mi.position = Vector3(_place.p.x, monde.hauteur(_place.p.x, _place.p.y) + float(O.haut) * 0.5, _place.p.y)
	mi.rotation.y = atan2(-_place.t.y, _place.t.x)
	_trace_mi.add_child(mi)


func _percer() -> void:
	if _place.is_empty() or not _place.has("L"):
		ui.message("Vise un mur pour y ouvrir un passage.")
		return
	if FormesMaison.est(creation.elements[_place.id]):
		ui.message("Ce mur est fait de panneaux : prends plutôt « Fenêtre » ou « Porte de maison », dans « Murs de maison ».")
		return
	var O: Dictionary = Creation.D().ouvertures[cle]
	if float(_place.L) <= float(O.larg):
		ui.message("Ce côté est trop court pour cette ouverture.")
		return
	var e: Dictionary = creation.elements[_place.id]
	var l: Array = e.get("ouv", []).duplicate()
	l.append({"s": int(_place.s), "u": float(_place.u), "t": cle, "larg": float(O.larg), "haut": float(O.haut)})
	creation.commencer("Ouvrir un passage")
	creation.modifier(_place.id, {"ouv": l})
	creation.finir()
	var id: int = _place.id
	prendre("choisir")
	choisir([id])
	poignee = {"ouv": l.size() - 1}
	_refaire_poignees()
	ui.a_rafraichir()


# ================================================================ changer un panneau : fenêtre, porte, vitrine…
## Le panneau de mur sous la souris, dans une maison tracée ou un bâtiment : {id, M (sa place), l, …}, ou {}.
func panneau_vise(ou := Vector2.INF) -> Dictionary:
	var r := rayon(ou)
	var hit := vue.viser(r[0], r[1])
	var vide := _panneau_ote(r[0], r[1], (hit.p as Vector3).distance_to(r[0]) if not hit.is_empty() else INF)
	if not vide.is_empty():
		return vide
	if hit.is_empty() or hit.id == 0 or (absf(hit.n.y) > 0.6 and not cle in ["vide", "garde", "plein"]):
		return {}
	var e: Dictionary = creation.elements[hit.id]
	var p: Vector3 = hit.p - hit.n * 0.05
	if e.g == "mur" and FormesMaison.est(e):
		var x := FormesMaison.panneau_en(e, monde, p)
		if x.is_empty():
			return {}
		var c: Vector2 = x.p0 + x.t * (float(x.q.u) + float(x.q.l) * 0.5)
		x.merge({"id": hit.id, "l": float(x.q.l), "M": Transform3D(Basis(Vector3.UP, atan2(x.nrm.x, x.nrm.y)), Vector3(c.x, x.y, c.y))})
		return x
	if e.g != "batiment":
		return {}
	var s := Creation.emprise(e)
	var P := Creation.plan_de(e)
	var n := floori((p.y - Creation.base_y(e, monde)) / 3.0)
	var q := Batiments.vers_plan(s, p.x, p.z)
	var court := 0.75
	var res := {}
	for k in P.modules.size():
		var m: Dictionary = P.modules[k]
		if int(m.n) != n or Batiments.def(m.t).get("famille", "") != "mur":
			continue
		var b := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
		var d := Geometry2D.get_closest_point_to_segment(q, b[0], b[1]).distance_to(q)
		if d < court:
			court = d
			var T := FormesBatiments.transformation(s, m)
			res = {"id": hit.id, "module": k, "l": 2.0, "M": Transform3D(Basis(Vector3.UP, s.a), Vector3(s.x, Creation.base_y(e, monde), s.z)) * T}
	return res


## Là où un panneau a été ôté (ou un garde-corps), il n'y a plus rien à toucher : on vise sa place. loin : ce qui est déjà devant.
func _panneau_ote(o: Vector3, d: Vector3, loin: float) -> Dictionary:
	var res := {}
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g != "mur" or not e.has("pans") or not (e.pans as Dictionary).values().any(func(x): return x in ["vide", "garde"]):
			continue
		var y := FormesMaison.base(e, monde)
		for k in e.pans:
			if not e.pans[k] in ["vide", "garde"]:
				continue
			var x: PackedStringArray = str(k).split(":")
			var s := int(x[0])
			var n := int(x[2])
			var p := FormesMaison.contour(e, mini(n, FormesMaison.niveaux(e) - 1))
			if s >= FormesMurs.nb_cotes(e) or n > FormesMaison.niveaux(e) or (n == FormesMaison.niveaux(e) and str(e.get("toit", "")) != "terrasse"):
				continue
			if vue.coupe >= 0 and vue.coupe < 9 and n + creation.rang_etage(id) > vue.coupe:
				continue
			var p0 := p[s]
			var p1 := p[(s + 1) % p.size()]
			var l := FormesMaison.decouper(p0.distance_to(p1))
			if int(x[1]) >= l.size():
				continue
			var q: Dictionary = l[int(x[1])]
			var t := (p1 - p0).normalized()
			var nrm := FormesMurs._normale(p0, p1, FormesMurs.sens(e))
			var N := Vector3(nrm.x, 0, nrm.y)
			if absf(d.dot(N)) < 0.02:
				continue
			var a := (Vector3(p0.x, 0, p0.y) - o).dot(N) / d.dot(N)
			if a < 0.0 or a > loin:
				continue
			var ou := o + d * a
			var u := (Vector2(ou.x, ou.z) - p0).dot(t)
			var h := ou.y - y - FormesMaison.E * n
			if u < float(q.u) or u > float(q.u) + float(q.l) or h < 0.0 or h > (1.1 if n == FormesMaison.niveaux(e) else FormesMaison.E):
				continue
			loin = a
			var c := p0 + t * (float(q.u) + float(q.l) * 0.5)
			res = {"s": s, "k": int(x[1]), "n": n, "q": q, "p0": p0, "t": t, "nrm": nrm, "y": y + FormesMaison.E * n, "id": id, "l": float(q.l), "M": Transform3D(Basis(Vector3.UP, atan2(nrm.x, nrm.y)), Vector3(c.x, y + FormesMaison.E * n, c.y))}
	return res


## Les panneaux que le prochain clic change : celui qu'on vise, ou tout le côté (Maj tenue).
func _panneaux_du_clic() -> Array:
	if not _place.has("s"):
		return []
	var e: Dictionary = creation.elements[_place.id]
	if not Input.is_key_pressed(KEY_SHIFT) and not cle in ["pignon", "avance"]:
		return [int(_place.k)]
	var p := _contour_vise(e)
	return range(FormesMaison.decouper(p[_place.s].distance_to(p[(int(_place.s) + 1) % p.size()])).size())


## Le contour de l'étage visé (il peut avancer sur la rue).
func _contour_vise(e: Dictionary) -> PackedVector2Array:
	return FormesMaison.contour(e, clampi(int(_place.n), 0, FormesMaison.niveaux(e) - 1))


## L'étage que « Étage qui avance » fera bouger ici, ou -1.
func _etage_avance(e: Dictionary) -> int:
	var premier := 0 if e.has("sur") else 1
	var N := FormesMaison.niveaux(e)
	return clampi(int(_place.n), premier, N - 1) if N > premier else -1


func _montrer_panneau() -> void:
	if _trace_mi:
		_trace_mi.queue_free()
		_trace_mi = null
	if _place.is_empty() or not _place.has("M"):
		return
	_trace_mi = Node3D.new()
	add_child(_trace_mi)
	var haut := 2.96
	var l := float(_place.l)
	var M: Transform3D = _place.M
	if _place.has("s"):
		var e: Dictionary = creation.elements[_place.id]
		if int(_place.n) == FormesMaison.niveaux(e):
			haut = 1.0
		if cle == "avance":
			if _etage_avance(e) < 0:
				return
			M.origin.y += (_etage_avance(e) - int(_place.n)) * FormesMaison.E
			haut = 2.96
		if _panneaux_du_clic().size() > 1:                 # tout le côté
			var p := FormesMaison.contour(e, maxi(0, _etage_avance(e))) if cle == "avance" else _contour_vise(e)
			var q := p[_place.s].lerp(p[(int(_place.s) + 1) % p.size()], 0.5)
			l = p[_place.s].distance_to(p[(int(_place.s) + 1) % p.size()])
			M.origin = Vector3(q.x, M.origin.y, q.y)
	var b := BoxMesh.new()
	b.size = Vector3(l - 0.04, haut, 0.62)
	var mi := Vignettes._mi(b, VueCreation.trait_visible(Color(0.4, 1.0, 0.5, 0.35), false))
	mi.transform = M * Transform3D(Basis(), Vector3(0, haut * 0.5 + 0.02, 0))
	_trace_mi.add_child(mi)


func changer_panneau() -> void:
	if _place.is_empty() or not _place.has("M"):
		ui.message("Vise un mur de maison : le panneau visé s'éclaire en vert.")
		return
	var e: Dictionary = creation.elements[_place.id]
	var quoi := "" if cle == "plein" else cle
	if quoi == "pignon":
		_changer_pignon()
		return
	if quoi == "avance":
		_changer_avance()
		return
	if PanneauxKit.est(quoi):
		quoi = ui.panneau_kit(quoi)
		if quoi.begins_with("kit:balcon") and int(_place.n if _place.has("n") else Creation.plan_de(e).modules[_place.module].n) == 0 and not e.has("sur"):
			ui.message("Un balcon se met à l'étage : vise un panneau plus haut.")
			return
	var garde: bool = _place.has("s") and int(_place.n) == FormesMaison.niveaux(e)
	if garde and not quoi in ["", "garde", "vide"]:
		ui.message("C'est le bord d'une terrasse : « Sans mur » ôte le garde-corps, « Garde-corps » le remet.")
		return
	creation.commencer("Changer un panneau")
	if e.g == "mur" and (quoi in ["vide", "garde"] or _panneaux_du_clic().size() > 1):
		var pans: Dictionary = e.get("pans", {}).duplicate()
		var p := _contour_vise(e)
		var l := FormesMaison.decouper(p[_place.s].distance_to(p[(int(_place.s) + 1) % p.size()]))
		for k in _panneaux_du_clic():
			var c := "%d:%d:%d" % [_place.s, k, _place.n]
			if quoi == "" or (garde and quoi == "garde" and str(e.get("garde", "bois")) != ""):
				pans.erase(c)
			elif quoi in ["vide", "garde"] or (_tient(quoi, l[k])):
				pans[c] = quoi
		creation.modifier(_place.id, {"pans": pans})
	elif e.g == "mur":
		if quoi != "" and not _tient(quoi, _place.get("q", {"l": _place.l, "coupe": 0.0})):
			ui.message("Ce morceau est trop court pour une ouverture : allonge le mur ou choisis un panneau entier.")
		else:
			var pans: Dictionary = e.get("pans", {}).duplicate()
			var k := "%d:%d:%d" % [_place.s, _place.k, _place.n]
			if quoi == "":
				pans.erase(k)
			else:
				pans[k] = quoi
			creation.modifier(_place.id, {"pans": pans})
			var mat := FormesMaison.matiere(creation.elements[_place.id], int(_place.n))
			if quoi != "" and MesModeles.est(mat) and not MesModeles.est(quoi) and MesModeles.variante(mat, quoi) == mat:
				ui.message("Ce mur est à toi : ajoute-lui un modèle « %s », avec « Va avec » : %s." % [AtelierModele._nom_panneau(quoi).to_lower(), MesModeles.fiche(mat.trim_prefix("perso:")).nom])
			elif quoi != "" and FormesMaison.type_panneau(creation.elements[_place.id], _place.s, _place.k, _place.n).get_slice("_", 1) == "":
				ui.message("Cette matière n'a pas ce panneau.")
	elif quoi in ["vide", "garde"]:
		ui.message("Cela marche sur les murs de maison que tu traces, pas encore sur les bâtiments tout faits.")
	elif MesModeles.est(quoi):
		ui.message("Tes panneaux vont dans les murs de maison que tu traces, pas encore dans les bâtiments tout faits.")
	else:
		var P := Creation.plan_de(e)
		var l: Array = P.modules.duplicate()
		var m: Dictionary = l[_place.module].duplicate()
		var t := "mur_" + FormesBatiments.matiere(m.t) + ("_" + quoi if quoi != "" else "")
		m.erase("kit")
		if PanneauxKit.est(quoi):
			t = PanneauxKit.type(PanneauxKit.lire(quoi), FormesBatiments.matiere(m.t))
			m.kit = quoi
		if m.has("kit") and str(e.get("habit", "ville")) != "ville":
			ui.message("Ce bâtiment de campagne n'est pas fait avec le kit : ces formes vont dans les maisons de la ville et dans celles que tu traces.")
		elif not str(m.t).begins_with("mur_") or not Donnees.construction.modules.has(t):
			ui.message("Cette matière n'a pas ce panneau.")
		else:
			m.t = t
			l[_place.module] = m
			creation.modifier(_place.id, {"modules": l, "w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)), "toits": P.get("toits", {})})
	creation.finir()


## Ce panneau a-t-il la place de cette forme ? Un morceau coupé ne prend que les murs sans ouverture du kit.
func _tient(quoi: String, q: Dictionary) -> bool:
	var K := PanneauxKit.lire(quoi)
	if K.is_empty():
		return float(q.l) >= 1.5
	return float(q.coupe) == 0.0 or not PanneauxKit.ouvert(K)


## Le côté visé avance sur la rue à partir de cet étage, ou recule s'il avançait déjà d'autant.
func _changer_avance() -> void:
	var e: Dictionary = creation.elements[_place.id]
	if e.g != "mur" or not _place.has("s"):
		ui.message("Un étage avance sur les maisons que tu traces, pas encore sur les bâtiments tout faits.")
		return
	var n := _etage_avance(e)
	if n < 0:
		ui.message("Il faut un étage : clique la maison, mets « Étages » à 2, puis reviens ici.")
		return
	var d: float = ui.avancee
	var l := FormesMaison.prolonge(e, int(_place.s))
	var av: Dictionary = e.get("avance", {}).duplicate()
	var deja: bool = l.all(func(s): return is_equal_approx(float(av.get("%d:%d" % [s, n], 0.0)), d)) and str(e.get("dessous", "")) == ui.dessous
	for s in l:
		if deja:
			av.erase("%d:%d" % [s, n])
		else:
			av["%d:%d" % [s, n]] = d
	var essai := e.duplicate()
	essai.avance = av
	if not deja and not FormesMaison.avance_possible(essai):
		ui.message("Pas la place d'avancer autant ici.")
		return
	creation.commencer("Reculer l'étage" if deja else "Faire avancer l'étage")
	creation.modifier(_place.id, {"avance": av if not av.is_empty() else null, "dessous": ui.dessous if ui.dessous != "" else null})
	creation.finir()
	_dire_souci(_place.id)


## Le mur visé monte en pignon jusqu'au toit, ou redevient un pan de toit.
func _changer_pignon() -> void:
	var e: Dictionary = creation.elements[_place.id]
	if e.g != "mur" or not FormesMurs.ferme(e):
		ui.message("Le pignon se choisit sur une maison tracée et fermée.")
		return
	if str(e.get("toit", "")) in ["", "terrasse"]:
		ui.message("Cette maison n'a pas de toit : choisis-en un dans « Dessus », à droite.")
		return
	var l := FormesMaison.pignons_vus(e).duplicate()
	var s := int(_place.s)
	if s in l:
		l.erase(s)
	elif l.size() >= (e.points as Array).size() - 1:
		ui.message("Il faut au moins un pan de toit.")
		return
	else:
		l.append(s)
	creation.commencer("Pignon")
	creation.modifier(_place.id, {"pignons": l})
	creation.finir()
	_dire_souci(_place.id)


## Le toit demandé ne se ferme pas ainsi : on le dit.
func _dire_souci(id: int) -> void:
	var n: Node3D = vue.noeuds.get(id)
	match str(n.get_meta("souci", "")) if n else "":
		"pignon": ui.message("Avec ces pignons, le toit ne se ferme pas : j'ai mis un pan sur chaque mur.")
		"forme": ui.message("Le tracé se croise ou se replie trop : pas de toit ici, juste un plancher.")


# ================================================================ étages à part
## L'étage du haut devient une maison à lui, posée sur celle-ci : ses murs se tirent et se changent seuls.
func separer_etage(id: int) -> int:
	var e: Dictionary = creation.elements[id]
	var N := FormesMaison.niveaux(e)
	if N < 2:
		return 0
	creation.commencer("Séparer l'étage")
	var h := e.duplicate(true)
	for k in ["trous", "pans", "dy", "nom", "mat_haut", "avance", "dessous"]:
		h.erase(k)
	var av := {}                                         # l'étage emporte ce qu'il avançait ; son tracé est celui du dessous
	var av_bas := {}
	var ronds := str(e.get("dessous", "")) == ""
	var p0 := FormesMaison.contour(e, N - 2)
	for k in e.get("avance", {}):
		var x: PackedStringArray = str(k).split(":")
		if int(x[1]) == N - 1:
			av[x[0] + ":0"] = e.avance[k]
			var nb := FormesMaison.decouper(p0[int(x[0])].distance_to(p0[(int(x[0]) + 1) % p0.size()])).size()
			ronds = ronds and range(nb).all(func(i): return Encorbellement.arrondi(e, int(x[0]), i, N - 1))
		else:
			av_bas[k] = e.avance[k]
	if e.has("avance"):
		h.points = Array(p0).map(func(q): return [q.x, q.y])
	if not av.is_empty():
		h.avance = av
		h.dessous = "arrondi" if ronds else "consoles"
	h.merge({"niveaux": 1, "sur": id, "y": FormesMaison.base(e, monde) + FormesMaison.E * (N - 1), "style": _style_de(FormesMaison.matiere(e, N - 1), str(e.style))}, true)
	var bas := {}
	var pans := {}
	for k in e.get("pans", {}):
		var x: PackedStringArray = str(k).split(":")
		if int(x[2]) >= N - 1:
			pans["%s:%s:%d" % [x[0], x[1], int(x[2]) - N + 1]] = e.pans[k]
		else:
			bas[k] = e.pans[k]
	if not pans.is_empty():
		h.pans = pans
	creation.modifier(id, {"niveaux": N - 1, "pans": bas, "avance": av_bas if not av_bas.is_empty() else null, "toit": "terrasse", "pignons": null, "toit_max": null})
	var neuf := creation.ajouter(h)
	for i in creation.elements.keys():                   # ce qui est posé là-haut suit l'étage
		var x: Dictionary = creation.elements[i]
		if int(x.get("dans", 0)) == id and float(x.get("y", -INF)) > float(h.y) - 0.3:
			creation.modifier(i, {"dans": neuf})
	for i in creation.etages_sur(id):
		if i != neuf:
			creation.modifier(i, {"sur": neuf})
	_ouvrir_planchers(id)
	creation.finir()
	return neuf


## Un étage de plus, à part, posé sur le dessus : le même contour, à tirer ensuite. Le toit monte avec lui.
func etage_dessus(id: int) -> int:
	var e: Dictionary = creation.elements[id]
	creation.commencer("Ajouter un étage")
	var h := {"g": "mur", "style": _style_de(FormesMaison.matiere(e, FormesMaison.niveaux(e) - 1), str(e.style)), "points": Array(FormesMaison.sommet(e)).map(func(q): return [q.x, q.y]), "ferme": true, "niveaux": 1, "graine": FormesMaison.graine(e),
		"sol": "plancher", "sur": id, "y": FormesMaison.dessus(e, monde)}
	for k in ["toit", "pente", "pignons", "envers", "garde", "toit_max", "angle", "angles"]:
		if e.has(k):
			h[k] = e[k]
	creation.modifier(id, {"toit": "terrasse", "pignons": null, "toit_max": null})
	var neuf := creation.ajouter(h)
	_ouvrir_planchers(id)
	creation.finir()
	return neuf


## Le mur du catalogue fait dans cette matière.
func _style_de(mat: String, sinon: String) -> String:
	for k in Creation.D().murs:
		if Creation.D().murs[k].genre == "maison" and str(Creation.D().murs[k].mat) == mat:
			return str(k)
	return sinon


# ================================================================ choisir, déplacer
func choisir(ids: Array) -> void:
	selection = ids.filter(func(i): return creation.elements.has(i))
	if selection.size() != 1 or not creation.elements[selection[0]].has("points"):
		poignee = {}
	vue.montrer_cadres(selection)
	_refaire_poignees()
	ui.a_rafraichir()


func _presser_choix(e: InputEventMouseButton) -> void:
	var g := _trepied_sous(souris)
	if not g.is_empty():
		_commencer_glisse(g)
		return
	var p := _poignee_sous(souris)
	if not p.is_empty():
		if p.has("milieu"):
			_couper_cote(int(p.milieu))
			p = {"point": int(p.milieu) + 1}
		poignee = p
		_refaire_poignees()
		ui.a_rafraichir()
		_commencer_glisse({"poignee": p})
		return
	var r := rayon()
	var hit := vue.viser(r[0], r[1])
	var id := int(hit.get("id", 0)) if not hit.is_empty() else 0
	if id == 0 and not hit.is_empty():
		id = vue.sous_le_clic(hit.p, selection[0] if selection.size() == 1 else 0)
	if e.ctrl_pressed and id != 0:
		choisir(selection.filter(func(i): return i != id) if id in selection else selection + [id])
		return
	if e.double_click and id != 0 and creation.elements[id].g == "pnj" and not str(creation.elements[id].skin).begins_with("bete_"):
		ui.editer_pnj(id)
		return
	_presse = {"ou": souris, "id": id, "deja": id in selection}
	if not id in selection:
		choisir([id] if id != 0 else [])


func _glisser() -> void:
	if not _presse.is_empty() and _glisse.is_empty() and int(_presse.id) != 0 and souris.distance_to(_presse.ou) > 5.0:
		if _presse.deja or creation.elements[_presse.id].g in ["objet", "pnj"]:
			_commencer_glisse({"libre": int(_presse.id)})
		_presse = {}
	if _glisse.is_empty():
		return
	if _glisse.has("libre"):
		_glisser_libre()
	elif _glisse.has("poignee"):
		_glisser_poignee()
	elif _glisse.has("axe"):
		_glisser_axe()
	elif _glisse.has("anneau"):
		_glisser_anneau()


func _commencer_glisse(g: Dictionary) -> void:
	_glisse = g
	g.terrain = _avant_terrain(selection)
	g.depart = {}
	for id in creation.avec_contenu(selection):
		g.depart[id] = creation.elements[id]
	creation.commencer({"libre": "Déplacer", "axe": "Déplacer", "anneau": "Tourner", "poignee": "Retoucher un tracé"}[g.keys().filter(func(k): return k in ["libre", "axe", "anneau", "poignee"])[0]])
	vue.vite = g.depart.values().any(func(x): return FormesMaison.est(x))
	if g.has("axe"):
		g.o = centre_selection()
		g.s0 = _sur_axe(g.o, g.axe)
	elif g.has("anneau"):
		g.o = centre_selection()
		g.a0 = _angle_plan(g.o, g.anneau)


## Un geste va toucher une rivière, un lac ou une entrée de mine : de quoi faire suivre ce qui est posé sur le sol.
func _avant_terrain(ids: Array) -> Dictionary:
	if not ids.any(func(i): return creation.elements.get(i, {}).get("g", "") in ["eau", "entree"]):
		return {}
	vue.recomposer()
	vue.en_geste = true
	vue._a_suivre = Rect2i()
	return sol.avant_sol()


func _apres_terrain(avant: Dictionary) -> void:
	if avant.is_empty():
		return
	vue.recomposer()
	if vue._a_suivre.has_area():
		sol.suivre_sol(avant, vue._a_suivre)
	vue.en_geste = false


func _relacher() -> void:
	_presse = {}
	if _semis != Vector2.INF:
		_semis = Vector2.INF
		creation.finir()
	if outil in ["route", "eau"] and not _trace.is_empty() and _main_levee > 0:
		var q := _point_route()                       # dessinée d'un trait : le lâcher la termine
		if q != Vector2.INF and q.distance_to(_trace.back()) > 0.3:
			_trace.append(q)
		var boucle: bool = _trace.size() > 3 and (_trace.back() as Vector2).distance_to(_trace[0]) < 1.6
		if boucle:
			_trace.pop_back()
		if _main_levee > 1 or boucle:
			_trace = Array(Routes.simplifier(PackedVector2Array(_trace), 0.45))
		_main_levee = 0
		finir_mur(boucle)
	if outil == "mur" and _trace.size() > 0 and Time.get_ticks_msec() - _trace_t > 180:
		var q := _point_trace()                       # on a tiré le mur bouton enfoncé : le lâcher pose son bout
		if q != Vector2.INF and q.distance_to(_trace.back()) > 0.8:
			_ajouter_point()
	if _glisse.is_empty():
		return
	var ids: Array = _glisse.depart.keys()
	var maisons := []
	for x in _glisse.depart.values():
		if x.g == "objet" and x.has("dans") and FormesCreation.fiche(str(x.c)).has("escalier"):
			maisons.append(int(x.dans))
	var colle: Array = _glisse.get("colle", [])
	var depart: Dictionary = _glisse.depart
	var tire: bool = _glisse.has("poignee")
	var terrain: Dictionary = _glisse.get("terrain", {})
	_glisse = {}
	for id in ids:                                      # la dernière position, même si le dessin était en retard
		if creation.elements.has(id) and Routes.trace(creation.elements[id]):
			vue.refaire(id)
	_apres_terrain(terrain)
	if vue.vite:                                        # les toits retrouvent leur relief
		vue.vite = false
		for id in ids:
			if creation.elements.has(id) and FormesMaison.est(creation.elements[id]):
				vue.refaire(id)
				if tire:
					creation.recaler(id, depart[id], monde)
				for i in [int(creation.elements[id].get("sur", 0))]:
					if creation.elements.has(i):
						vue.refaire(i)
	if not colle.is_empty() and selection.size() == 1:
		_mitoyen(selection[0], colle[0], colle[1])
	for id in ids:
		_degager(id)
		var e: Dictionary = creation.elements.get(id, {})
		if e.get("g", "") in ["objet", "pnj"] and not e.get("mine", false) and not int(e.get("dans", 0)) in ids:      # entré dans une maison, ou sorti
			var dans := creation.batiment_en(Vector3(float(e.x), float(e.y) + 0.05, float(e.z)), monde)
			if dans != int(e.get("dans", 0)):
				creation.modifier(id, {"dans": dans if dans != 0 else null})
	for b in maisons + _maisons_d_escaliers(ids):
		_ouvrir_planchers(b)
	creation.finir()
	# les maisons déplacées refont leur soubassement, les objets changent peut-être de maison
	for id in ids:
		if creation.elements.has(id) and creation.elements[id].g == "batiment" and vue.noeuds.has(id):
			vue.noeuds[id].set_meta("e", {"g": "batiment"})
			vue.refaire(id)
	choisir(selection)


## Applique un déplacement et une rotation à toute la sélection, depuis ses positions de départ.
func _appliquer(depart: Dictionary, d: Vector3, da := 0.0, pivot := Vector2.ZERO) -> void:
	var neufs := Creation.deplacer(depart, d, da, pivot, monde)
	for id in depart:
		creation.elements[id] = depart[id]
		var n: Dictionary = neufs[id]
		if n.g == "batiment" and n.has("mit") and (Vector2(d.x, d.z).length() > 0.05 or not is_zero_approx(da)) and depart.size() < 2 + depart.values().filter(func(x): return x.has("dans")).size():
			n.erase("mit")                          # décollée de ses voisines : elle retrouve ses fenêtres de côté
		creation._mettre(id, n)
		_bouger_vue(id, n)
	vue.montrer_cadres(selection)


## Pendant un glissement, une maison ou un mur ne se refait pas : son nœud bouge.
func _bouger_vue(id: int, e: Dictionary) -> void:
	var n: Node3D = vue.noeuds.get(id)
	if n == null:
		return
	match str(e.g):
		"batiment":
			n.position = Vector3(float(e.x), Creation.base_y(e, monde), float(e.z))
			n.rotation.y = deg_to_rad(float(e.a))
		"mur", "route", "eau", "galerie", "entree":
			vue.refaire(id)
		_:
			n.set_meta("e", e)
			VueCreation.placer(n, e)


func _glisser_libre() -> void:
	var id: int = _glisse.libre
	var e: Dictionary = _glisse.depart[id]
	var ids: Array = _glisse.depart.keys()
	if e.has("points") or _glisse.depart.size() > 1 and e.g != "batiment":
		# plusieurs éléments, ou un mur : on glisse à plat
		if not _glisse.has("p0"):
			_glisse.y = _glisse_hauteur(e)
			_glisse.p0 = _a_plat(_glisse.y)
		var q := _a_plat(_glisse.y)
		if q == Vector3.INF or _glisse.p0 == Vector3.INF:
			return
		var d: Vector3 = q - _glisse.p0
		if pas > 0.0:
			d = d.snapped(Vector3(pas, pas, pas))
		_appliquer(_glisse.depart, Vector3(d.x, 0, d.z))
		return
	if e.g == "entree":
		var r := rayon()
		var s := vue.sol(r[0], r[1])
		if s == Vector3.INF:
			return
		if not _glisse.has("p0"):
			_glisse.p0 = Vector3(float(e.x) - s.x, 0, float(e.z) - s.z)
		var n := e.duplicate()
		n.x = s.x + _glisse.p0.x
		n.z = s.z + _glisse.p0.z
		n.y = float(e.y) + Mines.seuil(n, vue.relief.sol_brut) - Mines.seuil(e, vue.relief.sol_brut)
		creation._mettre(id, n)
		vue.refaire(id)
		vue.montrer_cadres(selection)
		return
	if e.g == "batiment":
		var r := rayon()
		var s := vue.sol(r[0], r[1])
		if s == Vector3.INF:
			return
		if not _glisse.has("p0"):
			_glisse.p0 = Vector3(float(e.x) - s.x, 0, float(e.z) - s.z)
		var place := _place_batiment("#%d" % id, s + _glisse.p0, float(e.a), ids)
		_appliquer(_glisse.depart, Vector3(place.x - float(e.x), 0, place.z - float(e.z)), place.a - float(e.a), Vector2(float(e.x), float(e.z)))
		if int(place.colle) != 0:
			_glisse.colle = [int(place.colle), int(place.cote)]
		else:
			_glisse.erase("colle")
		return
	var garde := [haut_plus, taille]
	haut_plus = 0.0
	taille = float(e.get("e", 1.0))
	var c := str(e.get("c", "pnj:"))
	var F := FormesCreation.fiche(c)
	var p := placement(c, souris, ids, float(e.a))
	haut_plus = garde[0]
	taille = garde[1]
	if p.is_empty():
		return
	var n := e.duplicate()
	n.x = p.x
	n.y = p.y
	n.z = p.z
	if F.get("mur", false) or F.has("aimant") or F.has("toit"):
		n.a = p.a
	if p.has("p"):
		n.p = (e.get("p", {}) as Dictionary).merged(p.p, true)
	if int(p.dans) != 0:
		n.dans = int(p.dans)
	else:
		n.erase("dans")
	creation._mettre(id, n)
	_bouger_vue(id, n)
	vue.montrer_cadres(selection)


func _glisse_hauteur(e: Dictionary) -> float:
	if e.has("ys"):
		return float(e.ys[0])
	if e.has("points"):
		var p := FormesMurs.points(e)
		return monde.hauteur(p[0].x, p[0].y)
	return float(e.get("y", monde.hauteur(float(e.x), float(e.z))))


func _a_plat(y: float) -> Vector3:
	var r := rayon()
	if absf(r[1].y) < 0.01:
		return Vector3.INF
	var t: float = (y - r[0].y) / r[1].y
	return r[0] + r[1] * t if t > 0.0 and t < 600.0 else Vector3.INF


# ---------------------------------------------------------------- au clavier et dans l'inspecteur
func pousser(d: Vector3) -> void:
	if selection.is_empty():
		return
	creation.commencer("Déplacer")
	var terrain := _avant_terrain(selection)
	var avant := {}
	for id in creation.avec_contenu(selection):
		avant[id] = creation.elements[id]
	var neufs := Creation.deplacer(avant, d, 0.0, Vector2.ZERO, monde)
	for id in neufs:
		creation._mettre(id, neufs[id])
		vue.refaire(id)
	for b in _maisons_d_escaliers(neufs.keys()):
		_ouvrir_planchers(b)
	_apres_terrain(terrain)
	creation.finir()
	choisir(selection)


func pivoter(da: float) -> void:
	if selection.is_empty():
		return
	creation.commencer("Tourner")
	var terrain := _avant_terrain(selection)
	var c := centre_selection()
	var pivot := Vector2(c.x, c.z)
	if selection.size() == 1 and creation.elements[selection[0]].has("x"):
		pivot = Vector2(float(creation.elements[selection[0]].x), float(creation.elements[selection[0]].z))
	var avant := {}
	for id in creation.avec_contenu(selection):
		avant[id] = creation.elements[id]
	var neufs := Creation.deplacer(avant, Vector3.ZERO, da, pivot, monde)
	for id in neufs:
		creation._mettre(id, neufs[id])
		vue.refaire(id)
	for b in _maisons_d_escaliers(neufs.keys()):
		_ouvrir_planchers(b)
	_apres_terrain(terrain)
	creation.finir()
	choisir(selection)


func supprimer() -> void:
	if selection.is_empty():
		return
	if not poignee.is_empty():
		var id: int = selection[0]
		var e: Dictionary = creation.elements[id]
		creation.commencer("Retoucher un tracé")
		var terrain := _avant_terrain([id])
		if poignee.has("ouv"):
			var l: Array = e.ouv.duplicate()
			l.remove_at(int(poignee.ouv))
			creation.modifier(id, {"ouv": l})
		elif (e.points as Array).size() > 2:
			_retirer_point(id, int(poignee.point))
		else:
			creation.retirer([id])
		_apres_terrain(terrain)
		creation.finir()
		poignee = {}
		choisir(selection)
		return
	creation.commencer("Supprimer")
	var maisons := _maisons_d_escaliers(selection)
	var terrain := _avant_terrain(selection)
	creation.retirer(selection)
	_apres_terrain(terrain)
	for b in maisons:
		_ouvrir_planchers(b)
	creation.finir()
	choisir([])


func dupliquer() -> void:
	if selection.is_empty():
		return
	copie = creation.modele(selection, "copie", monde)
	_reprendre_angle()
	prendre("poser", "copie")


## La copie garde l'orientation de l'original (comptée depuis la maison où il se trouve).
func _reprendre_angle() -> void:
	var e: Dictionary = creation.elements.get(selection[0], {}) if not selection.is_empty() else {}
	var b: Dictionary = creation.elements.get(int(e.get("dans", 0)), {})
	tour = fposmod(float(copie.get("a", 0.0)) - (float(Creation.repere(b)[1]) if not b.is_empty() else 0.0), 360.0) if not FormesCreation.fiche(str(e.get("c", ""))).get("mur", false) else 0.0


func modifier(id: int, champs: Dictionary, lib := "Régler") -> void:
	creation.commencer(lib)
	var avant: Dictionary = creation.elements.get(id, {})
	var terrain := _avant_terrain([id])
	creation.modifier(id, champs)
	_apres_terrain(terrain)
	creation.recaler(id, avant, monde)
	if champs.has("niveaux"):
		_ouvrir_planchers(id)
	for b in _maisons_d_escaliers([id]):
		_ouvrir_planchers(b)
	creation.finir()
	vue.montrer_cadres(selection)
	_refaire_poignees()


# ================================================================ retoucher un mur
func _refaire_poignees() -> void:
	for p in _poignees:
		p.n.queue_free()
	_poignees.clear()
	if selection.size() != 1 or not creation.elements[selection[0]].has("points"):
		return
	var e: Dictionary = creation.elements[selection[0]]
	var p := FormesMurs.points(e)
	for k in p.size():
		_ajouter_poignee({"point": k}, p[k], 0.45, Color("ff8a3c") if poignee.get("point", -1) == k else Color("ffd76a"))
	for s in FormesMurs.nb_cotes(e):
		var a := p[s]
		var b := p[(s + 1) % p.size()]
		if a.distance_to(b) > 2.0:
			_ajouter_poignee({"milieu": s}, Routes.milieu(e, s) if Routes.trace(e) else a.lerp(b, 0.5), 0.45, Color(1, 1, 1, 0.55), "bille", 0.6)
		if Routes.trace(e):
			continue
		for o in FormesMurs.ouvertures(e, s):
			_ajouter_poignee({"ouv": int(o.i)}, a + (b - a).normalized() * float(o.m), 0.95, Color("ff8a3c") if poignee.get("ouv", -1) == int(o.i) else Color("7fd0ff"), "cube")


func _ajouter_poignee(quoi: Dictionary, q: Vector2, plus: float, c: Color, forme := "bille", t := 1.0) -> void:
	var e: Dictionary = creation.elements[selection[0]]
	var n := _bille(Vector3(q.x, FormesMurs.sommet(e, monde, q) + plus, q.y), 0.1, c, forme)
	n.set_meta("t", t)
	add_child(n)
	_poignees.append({"n": n, "quoi": quoi})


func _poignee_sous(ou: Vector2) -> Dictionary:
	var mieux := {}
	var court := 13.0
	for p in _poignees:
		if cam.is_position_behind(p.n.position):
			continue
		var d := cam.unproject_position(p.n.position).distance_to(ou) * (1.6 if p.quoi.has("milieu") else 1.0)
		if d < court:
			court = d
			mieux = p.quoi
	return mieux.duplicate()


func _glisser_poignee() -> void:
	var id: int = selection[0]
	var e: Dictionary = _glisse.depart[id]
	var p: Dictionary = _glisse.poignee
	var n := e.duplicate()
	if p.has("ouv"):
		var l: Array = (e.ouv as Array).duplicate()
		var r := rayon()
		var y := FormesMurs.sommet(e, monde, FormesMurs.points(e)[int(l[int(p.ouv)].s)])
		var q := _a_plat(y)
		var s := vue.sol(r[0], r[1])
		if q == Vector3.INF:
			if s == Vector3.INF:
				return
			q = s
		var c := _cote_proche(id, Vector2(q.x, q.z))
		var o: Dictionary = l[int(p.ouv)].duplicate()
		o.s = c.s
		o.u = c.u
		if pas > 0.0:
			o.u = clampf(snappedf(float(c.u) * float(c.L), pas) / float(c.L), 0.0, 1.0)
		l[int(p.ouv)] = o
		n.ouv = l
	else:
		var k := int(p.point)
		var a := FormesMurs.points(e)
		if not _glisse.has("y"):
			_glisse.y = FormesMurs.sommet(e, monde, a[k])
		var q := _a_plat(_glisse.y)
		if q == Vector3.INF:
			return
		var v := Vector2(q.x, q.z)
		if Routes.dessous(e):
			var r := rayon()
			var h := sol.sol_vise(r[0], r[1])
			if h == Vector3.INF:
				return
			v = Vector2(h.x, h.z)
			if not (n.ys as Array).is_empty():
				n.ys = (n.ys as Array).duplicate()
				n.ys[k] = snappedf(h.y, 0.01)
		elif e.g in ["route", "eau"]:                  # sur le terrain, pas à la hauteur de départ
			var r := rayon()
			var s := vue.sol(r[0], r[1])
			if s == Vector3.INF:
				return
			v = Vector2(s.x, s.z)
		if pas > 0.0:
			v = v.snapped(Vector2(pas, pas))
		var pts: Array = (e.points as Array).duplicate()
		pts[k] = [v.x, v.y]
		n.points = pts
	creation._mettre(id, n)
	if Time.get_ticks_msec() - int(_glisse.get("t", 0)) > 45:
		vue.refaire(id)
		_glisse.t = Time.get_ticks_msec()
	vue.montrer_cadres(selection)
	_refaire_poignees()


## Ajoute un point au milieu d'un côté (tours et ouvertures se décalent).
func _couper_cote(s: int) -> void:
	var id: int = selection[0]
	var e: Dictionary = creation.elements[id]
	var pts: Array = e.points.duplicate()
	var a: Array = pts[s]
	var b: Array = pts[(s + 1) % pts.size()]
	if Routes.trace(e):
		var m := Routes.milieu(e, s)
		pts.insert(s + 1, [m.x, m.y])
		creation.commencer("Ajouter un point")
		var champs := {"points": pts}
		if e.has("ys"):
			var ys: Array = (e.ys as Array).duplicate()
			ys.insert(s + 1, (float(ys[s]) + float(ys[(s + 1) % ys.size()])) * 0.5)
			champs.ys = ys
		creation.modifier(id, champs)
		creation.finir()
		return
	pts.insert(s + 1, [(float(a[0]) + float(b[0])) * 0.5, (float(a[1]) + float(b[1])) * 0.5])
	var ouv := []
	for o in e.get("ouv", []):
		var x: Dictionary = o.duplicate()
		if int(o.s) > s:
			x.s = int(o.s) + 1
		elif int(o.s) == s:
			x.s = s if float(o.u) < 0.5 else s + 1
			x.u = float(o.u) * 2.0 if float(o.u) < 0.5 else float(o.u) * 2.0 - 1.0
		ouv.append(x)
	var tours := {}
	for k in e.get("tours", {}):
		tours[str(int(k) + (1 if int(k) > s else 0))] = e.tours[k]
	creation.commencer("Ajouter un angle")
	if e.get("pignons") is Array:
		creation.modifier(id, {"pignons": FormesToit.pignons(e).map(func(x): return x if x <= s else x + 1) + ([s + 1] if s in FormesToit.pignons(e) else [])})
	creation.modifier(id, {"points": pts, "ouv": ouv, "tours": tours, "pans": _pans_decales(e, s, 1)} if FormesMaison.est(e) else {"points": pts, "ouv": ouv, "tours": tours})
	if e.has("avance"):                                  # les deux moitiés avancent comme le côté
		var av := {}
		for k in e.avance:
			var x: PackedStringArray = str(k).split(":")
			for s2 in ([s, s + 1] if int(x[0]) == s else [int(x[0]) + (1 if int(x[0]) > s else 0)]):
				av["%d:%s" % [s2, x[1]]] = e.avance[k]
		creation.modifier(id, {"avance": av})
	if e.has("angles"):
		var an := {}
		for k in e.angles:
			an[str(int(k) + (1 if int(k) > s else 0))] = e.angles[k]
		creation.modifier(id, {"angles": an})
	creation.finir()


## Les panneaux choisis, quand un côté s'ajoute (d = 1) ou disparaît (d = -1) après le côté s ; ceux de s repartent pleins.
func _pans_decales(e: Dictionary, s: int, d: int) -> Dictionary:
	var r := {}
	for k in e.get("pans", {}):
		var x: PackedStringArray = str(k).split(":")
		if int(x[0]) < s:
			r[k] = e.pans[k]
		elif int(x[0]) > s + (1 if d < 0 else 0):
			r["%d:%s:%s" % [int(x[0]) + d, x[1], x[2]]] = e.pans[k]
	return r


func _retirer_point(id: int, k: int) -> void:
	var e: Dictionary = creation.elements[id]
	if FormesMaison.est(e):
		creation.modifier(id, {"pans": _pans_decales(e, maxi(0, k - 1), -1)})
		if e.get("pignons") is Array:
			var nb: int = (e.points as Array).size()
			var l := []
			for x in FormesToit.pignons(e):
				var y: int = (nb - 2 if x in [0, nb - 1] else x - 1) if k == 0 else (x - 1 if x >= k else x)
				if not y in l:
					l.append(y)
			creation.modifier(id, {"pignons": l if l.size() < nb - 1 else []})
		if e.has("avance"):
			var nb: int = (e.points as Array).size()
			var av := {}
			for x in e.avance:
				var y: PackedStringArray = str(x).split(":")
				var s := int(y[0])
				s = (nb - 2 if s in [0, nb - 1] else s - 1) if k == 0 else (s - 1 if s >= k else s)
				av["%d:%s" % [s, y[1]]] = maxf(float(e.avance[x]), float(av.get("%d:%s" % [s, y[1]], 0.0)))
			creation.modifier(id, {"avance": av})
		if e.has("angles"):
			var an := {}
			for x in e.angles:
				if int(x) != k:
					an[str(int(x) - (1 if int(x) > k else 0))] = e.angles[x]
			creation.modifier(id, {"angles": an})
		e = creation.elements[id]
	var pts: Array = e.points.duplicate()
	var p := FormesMurs.points(e)
	var ouv := []
	pts.remove_at(k)
	if Routes.trace(e):
		var champs := {"points": pts, "ferme": bool(e.get("ferme", false)) and pts.size() > 2}
		if e.has("ys"):
			champs.ys = (e.ys as Array).duplicate()
			champs.ys.remove_at(k)
		creation.modifier(id, champs)
		return
	var tours := {}
	for x in e.get("tours", {}):
		if int(x) != k:
			tours[str(int(x) - (1 if int(x) > k else 0))] = e.tours[x]
	creation.modifier(id, {"points": pts, "tours": tours, "ouv": [], "ferme": bool(e.get("ferme", false)) and pts.size() > 2})
	for o in e.get("ouv", []):                    # chaque porte retrouve le côté le plus proche
		var a := p[int(o.s)]
		var b := p[(int(o.s) + 1) % p.size()]
		var c := _cote_proche(id, a.lerp(b, float(o.u)))
		var x: Dictionary = o.duplicate()
		x.s = c.s
		x.u = c.u
		ouv.append(x)
	creation.modifier(id, {"ouv": ouv})


# ================================================================ trépied : flèches et anneaux
func centre_selection() -> Vector3:
	var b := AABB()
	for k in selection.size():
		var c := vue.cadre(selection[k])
		var x: AABB = c[0] * c[1]
		if selection.size() == 1 and creation.elements[selection[0]].has("x"):
			return (c[0] as Transform3D).origin
		b = x if k == 0 else b.merge(x)
	return b.get_center() - Vector3(0, b.size.y * 0.5, 0)


func _regler_trepied() -> void:
	var utile := not selection.is_empty() and outil == "choisir" and not marche and poignee.is_empty() and selection.all(func(i): return creation.elements.has(i))
	if not utile:
		if _trepied:
			_trepied.visible = false
	else:
		if _trepied == null:
			_faire_trepied()
		_trepied.visible = true
		_trepied.position = centre_selection()
		_trepied.scale = Vector3.ONE * _echelle(_trepied.position)
		for a in 3:
			_trepied.get_child(a).visible = not tourner
			_trepied.get_child(a + 3).visible = tourner and (a == 1 or _penchable())
	for p in _poignees:
		p.n.scale = Vector3.ONE * clampf(_echelle(p.n.position) * 0.85, 0.3, 30.0) * float(p.n.get_meta("t"))


func _penchable() -> bool:
	return selection.size() == 1 and creation.elements[selection[0]].g == "objet"


func _echelle(p: Vector3) -> float:
	return maxf(0.15, cam.position.distance_to(p) * 0.13)


const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const TEINTES := [Color("e8554a"), Color("7fc94f"), Color("4f8fe8")]


func _faire_trepied() -> void:
	_trepied = Node3D.new()
	add_child(_trepied)
	for a in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var b := Basis() if a == 1 else (Basis(Vector3.BACK, -PI / 2) if a == 0 else Basis(Vector3.RIGHT, PI / 2))
		Formes._prim(st, Formes._cyl(0.022, 0.022, 0.82, 8), Transform3D(b, AXES[a] * 0.41), Color.WHITE)
		Formes._prim(st, Formes._cyl(0.0, 0.075, 0.22, 10), Transform3D(b, AXES[a] * 0.92), Color.WHITE)
		_trepied.add_child(Vignettes._mi(st.commit(), VueCreation.trait_visible(TEINTES[a])))
	for a in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.93
		t.outer_radius = 0.97
		t.rings = 48
		t.ring_segments = 6
		var mi := Vignettes._mi(t, VueCreation.trait_visible(TEINTES[a]))
		mi.basis = Basis() if a == 1 else (Basis(Vector3.BACK, -PI / 2) if a == 0 else Basis(Vector3.RIGHT, PI / 2))
		_trepied.add_child(mi)
	for m in _trepied.get_children():
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _trepied_sous(ou: Vector2) -> Dictionary:
	if _trepied == null or not _trepied.visible or cam.is_position_behind(_trepied.position):
		return {}
	var o := _trepied.position
	var t := _trepied.scale.x
	var mieux := {}
	var court := 10.0
	for a in 3:
		if not tourner:
			var p0 := cam.unproject_position(o + AXES[a] * t * 0.18)
			var p1 := cam.unproject_position(o + AXES[a] * t * 1.02)
			var d := Geometry2D.get_closest_point_to_segment(ou, p0, p1).distance_to(ou)
			if d < court:
				court = d
				mieux = {"axe": a}
		elif a == 1 or _penchable():
			var u: Vector3 = AXES[(a + 1) % 3]
			var v: Vector3 = AXES[(a + 2) % 3]
			for k in 48:
				var q := o + (u * cos(TAU * k / 48.0) + v * sin(TAU * k / 48.0)) * t * 0.95
				if not cam.is_position_behind(q) and cam.unproject_position(q).distance_to(ou) < court:
					court = cam.unproject_position(q).distance_to(ou)
					mieux = {"anneau": a}
	return mieux


func _sur_axe(o: Vector3, a: int) -> float:
	var r := rayon()
	var u: Vector3 = AXES[a]
	var w: Vector3 = o - r[0]
	var b: float = u.dot(r[1])
	var d := 1.0 - b * b
	return (b * r[1].dot(w) - u.dot(w)) / d if d > 0.0005 else 0.0


func _glisser_axe() -> void:
	var d := _sur_axe(_glisse.o, _glisse.axe) - float(_glisse.s0)
	if pas > 0.0:
		d = snappedf(d, pas)
	if absf(d) > 300.0:
		return
	_appliquer(_glisse.depart, AXES[_glisse.axe] * d)
	ui.aide_vive("%+.2f m" % d)


func _angle_plan(o: Vector3, a: int) -> float:
	var r := rayon()
	var n: Vector3 = AXES[a]
	if absf(r[1].dot(n)) < 0.02:
		return 0.0
	var p: Vector3 = r[0] + r[1] * ((o - r[0]).dot(n) / r[1].dot(n)) - o
	return atan2(p.dot(AXES[(a + 2) % 3]), p.dot(AXES[(a + 1) % 3]))


func _glisser_anneau() -> void:
	var a: int = _glisse.anneau
	var da := rad_to_deg(angle_difference(float(_glisse.a0), _angle_plan(_glisse.o, a)))
	if pas_angle > 0.0:
		da = snappedf(da, pas_angle)
	ui.aide_vive("%+.0f°" % da)
	if a == 1:
		_appliquer(_glisse.depart, Vector3.ZERO, da, Vector2(_glisse.o.x, _glisse.o.z))
		return
	# penché : on tourne autour de l'axe du monde, puis on relit les trois angles
	var id: int = selection[0]
	var e: Dictionary = _glisse.depart[id]
	var b := Basis(AXES[a], deg_to_rad(da)) * VueCreation.base(e)
	var eu := b.get_euler(EULER_ORDER_YXZ)
	var n := e.duplicate()
	n.a = fposmod(rad_to_deg(eu.y), 360.0)
	n.rx = rad_to_deg(eu.x)
	n.rz = rad_to_deg(eu.z)
	creation._mettre(id, n)
	_bouger_vue(id, n)
	vue.montrer_cadres(selection)


# ================================================================ bâtiments
## Ouvre la table d'architecte sur ce bâtiment (ou sur une feuille blanche, id = 0).
func dessiner(id: int) -> void:
	var a := Architecte.new()
	add_child(a)
	var e: Dictionary = creation.elements.get(id, {})
	var P: Dictionary = Creation.plan_de(e) if id != 0 else {}
	a.fait.connect(func(plan): _plan_dessine(id, plan, a.di, a.dj))
	a.ferme.connect(func(): ui.visible = true)
	ui.visible = false
	a.ouvrir_creation(P, str(e.get("nom", "")), str(e.get("habit", "ville")) == "ville")


func _plan_dessine(id: int, plan: Dictionary, di: int, dj: int) -> void:
	var champs := {"modules": plan.modules, "w": int(plan.w), "d": int(plan.d), "etages": Creation.etages_de(plan.modules), "toits": plan.get("toits", {})}
	if str(plan.nom).strip_edges() != "":
		champs.nom = str(plan.nom).strip_edges()
	if id == 0:
		# un plan neuf se range d'abord dans les modèles : on le pose où l'on veut, autant qu'on veut
		var e := {"g": "batiment", "plan": "", "x": 0.0, "z": 0.0, "a": 0.0, "habit": "ville", "graine": 1 + randi() % 1000000, "id": 1}
		e.merge(champs, true)
		if not e.has("nom"):
			e.nom = "Bâtiment %d" % (Creation.bibliotheque().size() + 1)
		var M := {"nom": e.nom, "genre": "batiment", "elements": [e]}
		Creation.ranger_modele(M)
		Vignettes.oublier("modele:")
		ui.message("« %s » est rangé dans tes modèles : clique où le bâtir." % e.nom)
		ui.catalogue_change()
		prendre("poser", "modele:%d" % (Creation.bibliotheque().size() - 1))
		return
	var e: Dictionary = creation.elements[id]
	var P := Creation.plan_de(e)
	# agrandi à l'ouest ou au nord : les murs d'avant ne bougent pas, c'est le milieu du plan qui se déplace
	var s := Creation.emprise(e)
	var k: float = float(Donnees.construction.reglages.case)
	var c := Batiments.vers_monde(s, (-di + int(plan.w) * 0.5) * k, (-dj + int(plan.d) * 0.5) * k)
	if int(plan.w) != int(P.w) or int(plan.d) != int(P.d) or di != 0 or dj != 0:
		champs.x = c.x
		champs.z = c.y
	var bas := Creation.base_y(e, monde)
	creation.commencer("Modifier un bâtiment")
	creation.modifier(id, champs)
	var monte := Creation.base_y(creation.elements[id], monde) - bas
	if absf(monte) > 0.001:                       # son sol a changé de hauteur : les meubles suivent
		for i in creation.avec_contenu([id]):
			if i != id:
				creation.modifier(i, {"y": float(creation.elements[i].y) + monte})
	_degager(id)
	creation.finir()
	choisir([id])


## Change la matière des murs (étage : 0 rez-de-chaussée, 1 les étages) ou du toit d'un bâtiment.
func matiere_batiment(id: int, quoi: String, mat: String) -> void:
	var e: Dictionary = creation.elements[id]
	var P := Creation.plan_de(e)
	var l := []
	for m in P.modules:
		var c: Dictionary = m.duplicate()
		var t := str(m.t)
		var f := str(Batiments.def(t).get("famille", ""))
		if quoi == "toit" and f == "toit":
			c.t = mat
		elif quoi != "toit" and t.begins_with("mur_") and not t.contains("cloison") and (int(m.n) == 0) == (quoi == "bas"):
			var suite := t.substr(4 + FormesBatiments.matiere(t).length())
			if Donnees.construction.modules.has("mur_" + mat + suite):
				c.t = "mur_" + mat + suite
		elif quoi == "haut" and f == "pignon" or (quoi == "bas" and f == "pignon" and int(P.get("etages", 1)) == 1):
			if Donnees.construction.modules.has("pignon_" + mat):
				c.t = "pignon_" + mat
		l.append(c)
	modifier(id, {"modules": l, "w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)), "toits": P.get("toits", {})}, "Changer de matière")
	choisir([id])


## Se placer au-dessus d'un bâtiment dont on ôte le toit, pour le meubler.
func amenager(id: int, etage := 0) -> void:
	var e: Dictionary = creation.elements[id]
	regler_coupe(etage + creation.rang_etage(id))
	var y := Creation.sol_de(e, monde) + 3.0 * etage
	var R := Creation.repere(e)
	var c: Array = vue.cadre(id)
	var r := maxf(c[1].size.x, c[1].size.z) * 0.58 + 5.0
	lacet = deg_to_rad(float(R[1]))
	tangage = -0.95
	_orienter()
	cam.position = Vector3(R[0].x, y, R[0].y) + cam.basis.z * r * 1.25
	pas = 0.0 if pas > 0.5 else pas
	choisir([])
	ui.message("Le toit est ôté : choisis un meuble dans le catalogue. Les objets posés ici suivront le bâtiment.")
	ui.a_rafraichir()


## -1 : tout ; 9 : sans les toits ; 0, 1… : jusqu'à cet étage ; -2 : sous terre, les mines.
func regler_coupe(n: int) -> void:
	if (n == -2) != vue.sous:
		if outil != "choisir":
			prendre("choisir")
		choisir([])
		sol.passer(n == -2)
	if n == -2:
		ui.a_rafraichir()
		return
	vue.couper(n)
	ui.a_rafraichir()


func ranger_selection(nom: String) -> void:
	var M := creation.modele(selection, nom, monde)
	if M.is_empty():
		return
	Creation.ranger_modele(M)
	Vignettes.oublier("modele:")
	ui.catalogue_change()
	ui.message("« %s » est rangé dans tes modèles." % nom)


# ================================================================ promenade à pied
func basculer_marche() -> void:
	if marche:
		marche = false
		cam.position = _pieton.position + Vector3(0, 1.62, 0)
		if _torche:
			_torche.queue_free()
			_torche = null
		if vue.sous:                                 # on reprend l'atelier, d'en haut
			vue.passer(true, true)
			cam.position.y += 9.0
			tangage = -1.0
			_orienter()
		_pieton.queue_free()
		_pieton = null
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		ui.fin_dialogue()
		for id in _passants:                         # les flâneurs reviennent à leur place
			if vue.noeuds.has(id):
				VueCreation.placer(vue.noeuds[id], creation.elements[id])
				VueCreation.posture(vue.noeuds[id].get_node("perso"), str(creation.elements[id].get("posture", "debout")), str(creation.elements[id].get("main", "")))
		_passants.clear()
		ui.marche_change()
		return
	prendre("choisir")
	choisir([])
	if vue.coupe != -1:
		regler_coupe(-1)
	if vue.sous:
		vue.passer(true, false)
	marche = true
	_pieton = CharacterBody3D.new()
	_pieton.collision_mask = VueCreation.PLEIN | VueMines.PLAFOND
	_pieton.collision_layer = 0
	_pieton.floor_max_angle = deg_to_rad(60.0)
	_pieton.floor_snap_length = 0.35
	_pieton.floor_constant_speed = true
	var c := CapsuleShape3D.new()
	c.radius = 0.27
	c.height = 1.5                              # on baisse un peu la tête sous une poutre d'escalier
	var cs := CollisionShape3D.new()
	cs.shape = c
	cs.position.y = 0.77
	_pieton.add_child(cs)
	add_child(_pieton)
	# on descend tout droit jusqu'à ce qui porte
	var bas := vue.viser(cam.position, Vector3.DOWN, [], VueCreation.PLEIN)
	_pieton.position = (bas.p if not bas.is_empty() else monde.position_3d(cam.position.x, cam.position.z)) + Vector3(0, 0.05, 0)
	if vue.sous:
		_dans_la_mine(bas)
	tangage = clampf(tangage, -0.5, 0.5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.marche_change()


var _torche: OmniLight3D                  # à pied sous terre, on voit devant soi


## Le promeneur part sous terre : là où l'on regardait, sinon au pied de l'entrée la plus proche.
func _dans_la_mine(bas: Dictionary) -> void:
	if bas.is_empty() or vue.mines.en(Vector2(bas.p.x, bas.p.z)) == 0:
		var court := INF
		for e in vue.mines.entrees.values() + vue.mines.galeries.values():
			var q := Mines.pied(e) if e.g == "entree" else FormesMurs.points(e)[0]
			if q.distance_to(Vector2(cam.position.x, cam.position.z)) < court:
				court = q.distance_to(Vector2(cam.position.x, cam.position.z))
				_pieton.position = Vector3(q.x, (float(e.y) if e.g == "entree" else float(e.ys[0])) + 0.2, q.y)
		if court == INF:
			vue.passer(false)
			_pieton.position = monde.position_3d(cam.position.x, cam.position.z)
			return
	_allumer_torche()


func _allumer_torche() -> void:
	if vue.sous and _torche == null:
		_torche = OmniLight3D.new()
		_torche.light_color = Color("ffe4c4")
		_torche.light_energy = 0.8
		_torche.omni_range = 11.0
		_torche.omni_attenuation = 1.3
		_torche.position = Vector3(0.25, -0.15, -0.3)
		cam.add_child(_torche)
	elif not vue.sous and _torche:
		_torche.queue_free()
		_torche = null


func _entree_marche(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		lacet -= e.relative.x * 0.0042
		tangage = clampf(tangage - e.relative.y * 0.0042, -1.45, 1.45)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not ui.dialogue_ouvert():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_V, KEY_ESCAPE:
				if ui.dialogue_ouvert():
					ui.fin_dialogue()
				else:
					basculer_marche()
			KEY_E:
				if not ui.dialogue_ouvert() and _parle_a != 0:
					_parler(_parle_a)
			KEY_H:
				ui.masquer()
		get_viewport().set_input_as_handled()


func _promener(delta: float) -> void:
	var d := Vector2.ZERO
	if not ui.dialogue_ouvert():
		for x in [[KEY_W, Vector2(0, -1)], [KEY_S, Vector2(0, 1)], [KEY_A, Vector2(-1, 0)], [KEY_D, Vector2(1, 0)]]:
			if Input.is_physical_key_pressed(x[0]):
				d += x[1]
	var v := d.normalized().rotated(-lacet) * (5.8 if Input.is_key_pressed(KEY_SHIFT) else 2.6)
	var bas := _plancher()
	var porte := _pieton.is_on_floor() or _pieton.position.y <= bas + 0.02
	if porte:
		_chute = 0.0
		if Input.is_physical_key_pressed(KEY_SPACE) and not ui.dialogue_ouvert():
			_chute = 4.6
	else:
		_chute -= 14.0 * delta
	_pieton.velocity = Vector3(v.x, _chute, v.y)
	var avant := _pieton.position
	_pieton.move_and_slide()
	# une marche : on essaie la même avancée 45 cm plus haut
	var voulu := v.length() * delta
	var fait := Vector2(_pieton.position.x - avant.x, _pieton.position.z - avant.z).length()
	if porte and _chute <= 0.0 and voulu > 0.001 and fait < voulu * 0.6:
		var pas_v := Vector3(v.x, 0, v.y) * delta
		var t := Transform3D(Basis(), avant)
		if not _pieton.test_move(t, Vector3(0, 0.45, 0)) and not _pieton.test_move(t.translated(Vector3(0, 0.45, 0)), pas_v * 2.0):
			_pieton.position = avant + Vector3(0, 0.45, 0) + pas_v
			_pieton.move_and_collide(Vector3(0, -0.45, 0))
	var seuil := vue.mines.passage(_pieton.position, vue.sous)
	if not seuil.is_empty():                       # on entre dans une mine, ou on en sort
		vue.passer(seuil[0], false)
		_pieton.position.y = float(seuil[1]) + 0.12
		_chute = 0.0
		_allumer_torche()
	elif vue.sous and _pieton.position.y < _dernier_sol.y - 12.0:
		_pieton.position = _dernier_sol
		_chute = 0.0
	if _pieton.is_on_floor():
		_dernier_sol = _pieton.position + Vector3.UP * 0.1
	bas = _plancher()
	if _pieton.position.y < bas:
		_pieton.position.y = bas
		_chute = maxf(_chute, 0.0)
	cam.position = cam.position.lerp(_pieton.position + Vector3(0, 1.62, 0), 1.0 - exp(-delta * 22.0)) if cam.position.distance_to(_pieton.position) < 4.0 else _pieton.position + Vector3(0, 1.62, 0)
	_orienter()
	_animer_habitants(delta)


var _dernier_sol := Vector3.ZERO


## Là où le promeneur ne peut pas descendre : le terrain, ou l'eau profonde où il flotte. Sous terre, seule la galerie le porte.
func _plancher() -> float:
	if vue.sous:
		return -INF
	var x := _pieton.position.x
	var z := _pieton.position.z
	return maxf(monde.hauteur(x, z), monde.niveau(x, z) - 1.25)


## Ceux devant qui les portes s'ouvrent : le promeneur et les habitants.
func _qui_passe() -> Array:
	var l := []
	if marche:
		l.append(_pieton.position)
		for id in _passants:
			if vue.noeuds.has(id):
				l.append(vue.noeuds[id].position)
	return l


func _animer_habitants(delta: float) -> void:
	_parle_a = 0
	var court := 2.6
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g != "pnj" or not vue.noeuds.has(id):
			continue
		var n: Node3D = vue.noeuds[id]
		var dist := n.position.distance_to(_pieton.position)
		if dist > 60.0:
			continue
		if not _passants.has(id):
			_passants[id] = {"attente": randf_range(0.5, 4.0), "dit": 0.0}
		var q: Dictionary = _passants[id]
		q.dit = float(q.dit) - delta
		if not str(e.skin).begins_with("bete_") and dist < court and (n.position - _pieton.position).normalized().dot(-cam.basis.z) > 0.5:
			court = dist
			_parle_a = id
		var p := n.get_node("perso") as Personnage
		if dist < 4.5 and float(q.dit) <= 0.0 and not e.get("passant", []).is_empty() and not ui.dialogue_ouvert():
			p.dire(str((e.passant as Array).pick_random()), 5.0)
			q.dit = randf_range(16.0, 30.0)
		var r := float(e.get("rayon", 0.0))
		if r > 0.0:
			_flaner(n, p, e, q, r, delta)
	ui.invite(_parle_a)


## Va et vient autour de sa place, s'arrête, repart ; jamais à travers un mur.
func _flaner(n: Node3D, p: Personnage, e: Dictionary, q: Dictionary, r: float, delta: float) -> void:
	if not q.has("but"):
		q.attente = float(q.attente) - delta
		if float(q.attente) > 0.0 or ui.dialogue_ouvert():
			return
		var but := Vector2(float(e.x), float(e.z)) + Vector2.from_angle(randf() * TAU) * r * sqrt(randf())
		var o := n.position + Vector3.UP * 0.9
		var v := Vector3(but.x - o.x, 0, but.y - o.z)
		var mur := vue.viser(o, v.normalized(), [], VueCreation.PLEIN, v.length() + 0.4)
		if not mur.is_empty() and o.distance_to(mur.p) < v.length() + 0.4 or v.length() < 0.8:
			q.attente = 0.3
			return
		q.but = but
		p.etat = Personnage.ETAT_MARCHE
	var d: Vector2 = q.but - Vector2(n.position.x, n.position.z)
	var pas_ := 1.25 * delta
	if d.length() <= pas_:
		q.erase("but")
		q.attente = randf_range(2.0, 7.0)
		VueCreation.posture(p, str(e.get("posture", "debout")), str(e.get("main", "")))
		return
	d = d.normalized()
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), 1.0 - exp(-delta * 8.0))
	n.position.x += d.x * pas_
	n.position.z += d.y * pas_
	var bas := vue.viser(n.position + Vector3.UP * 0.6, Vector3.DOWN, [], VueCreation.PLEIN, 2.0)
	if not bas.is_empty():
		n.position.y = bas.p.y


func _parler(id: int) -> void:
	var e: Dictionary = creation.elements[id]
	var n: Node3D = vue.noeuds[id]
	var v := _pieton.position - n.position
	if not str(e.get("posture", "debout")).begins_with("g:"):
		n.rotation.y = atan2(v.x, v.z)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.parler(e, _passants.get(id, {}))
