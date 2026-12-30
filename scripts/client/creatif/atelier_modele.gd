class_name AtelierModele
extends CanvasLayer
## La fiche d'un modèle 3D ajouté (MesModeles) : le voir à sa place (à côté d'un personnage, dans un mur, dans une main…),
## dire ce que c'est, régler sa taille et son sens, et lire ce qui ne va pas. Le fichier est relu tout seul quand Blender l'enregistre.

signal ferme(poser: bool)

const ANGLES := [["bois", "Poteaux de bois"], ["colombage", "Enduit et poteaux"], ["pierre", "Moellons"], ["pierre_taille", "Pierre taillée"], ["brique", "Briques"]]
const DURS := [["exact", "Sa forme exacte"], ["boite", "Une boîte simple"], ["non", "On passe au travers"]]

var c: Creatif
var nom := ""
var _vue: SubViewport
var _cam: Camera3D
var _scene: Node3D
var _boite := AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
var _tour := 0.6
var _haut := 0.35
var _loin := 1.0
var _regl: VBoxContainer
var _bilan: VBoxContainer
var _titre: Label


func _init(p: Creatif, n: String) -> void:
	c = p
	nom = n
	layer = 12


func _ready() -> void:
	var fond := ColorRect.new()
	fond.color = Color("161a17")
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for x in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + x, 14)
	add_child(m)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	m.add_child(page)
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 8)
	page.add_child(tete)
	_titre = InterfaceCreatif.texte("Modèle 3D", 20, InterfaceCreatif.DORE)
	_titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titre.clip_text = true
	tete.add_child(_titre)
	tete.add_child(InterfaceCreatif.bouton("Fermer", func(): _finir(false)))
	var ok := InterfaceCreatif.bouton("Poser dans le monde", func(): _finir(true))
	ok.add_theme_color_override("font_color", InterfaceCreatif.DORE)
	tete.add_child(ok)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	# --- à gauche : le modèle, à sa place
	var gauche := VBoxContainer.new()
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(gauche)
	var s := SubViewportContainer.new()
	s.stretch = true
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.gui_input.connect(_souris)
	s.mouse_default_cursor_shape = Control.CURSOR_DRAG
	gauche.add_child(s)
	_vue = SubViewport.new()
	_vue.own_world_3d = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.handle_input_locally = false
	s.add_child(_vue)
	Vignettes.eclairer(_vue)
	var env := (_vue.get_child(0) as WorldEnvironment).environment
	env.background_color = Color("2c3430")
	for l in _vue.get_children():
		if l is DirectionalLight3D:
			l.shadow_enabled = true
			l.light_energy = 0.85
	_cam = Camera3D.new()
	_cam.fov = 38
	_vue.add_child(_cam)
	var sol := PlaneMesh.new()
	sol.size = Vector2(24, 24)
	var g := ShaderMaterial.new()
	g.shader = Shader.new()
	g.shader.code = "shader_type spatial;\nvarying vec3 p;\nvoid vertex() { p = VERTEX; }\nvoid fragment() {\n\tvec2 q = abs(fract(p.xz - 0.5) - 0.5) / fwidth(p.xz);\n\tfloat l = 1.0 - min(min(q.x, q.y), 1.0);\n\tALBEDO = mix(vec3(0.16, 0.2, 0.17), vec3(0.4, 0.46, 0.4), l);\n\tROUGHNESS = 1.0;\n}\n"
	_vue.add_child(Vignettes._mi(sol, g))
	_scene = Node3D.new()
	_vue.add_child(_scene)
	gauche.add_child(InterfaceCreatif.texte("Tirer : tourner autour · molette : s'approcher · un carreau = 1 m", 12, Color(1, 1, 1, 0.6)))
	# --- à droite : les réglages, puis le contrôle
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.x = 430
	cols.add_child(sc)
	var droite := VBoxContainer.new()
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droite.add_theme_constant_override("separation", 6)
	sc.add_child(droite)
	_regl = VBoxContainer.new()
	_regl.add_theme_constant_override("separation", 6)
	droite.add_child(_regl)
	droite.add_child(HSeparator.new())
	_bilan = VBoxContainer.new()
	droite.add_child(_bilan)
	refaire()


## Le fichier ou un réglage a changé.
func refaire() -> void:
	if not MesModeles.existe(nom):
		_finir(false)
		return
	_reglages()
	_montrer()
	_controler()


func _regler(champs: Dictionary, tout := true) -> void:
	MesModeles.regler(nom, champs)
	c.modele_maj(nom)
	if tout:
		refaire()


func _ligne(t: String, ctrl: Control) -> void:
	var l := HBoxContainer.new()
	var x := InterfaceCreatif.texte(t, 13)
	x.custom_minimum_size.x = 128
	l.add_child(x)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(ctrl)
	_regl.add_child(l)


func _note(t: String) -> void:
	var l := InterfaceCreatif.texte(t, 12, Color(1, 1, 1, 0.6))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_regl.add_child(l)


func _coche(t: String, v: bool, f: Callable) -> void:
	var b := CheckButton.new()
	b.text = t
	b.button_pressed = v
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.toggled.connect(f)
	_regl.add_child(b)


func _boutons(l: Array) -> void:
	var h := HFlowContainer.new()
	for x in l:
		h.add_child(InterfaceCreatif.bouton(x[0], x[1], x[2] if x.size() > 2 else ""))
	_regl.add_child(h)


func _reglages() -> void:
	for x in _regl.get_children():
		_regl.remove_child(x)
		x.queue_free()
	var F := MesModeles.fiche(nom)
	var g := str(F.genre)
	_titre.text = str(F.nom)
	if MesModeles.partage(nom):
		_note("Ce modèle est livré avec le jeu : ses réglages ne se changent pas ici.")
		_note("Fichier : %s.glb" % nom)
		return
	var n := LineEdit.new()
	n.text = str(F.nom)
	n.max_length = 48
	n.text_submitted.connect(func(_t): n.release_focus())
	n.focus_exited.connect(func():
		if n.text.strip_edges() != "" and n.text.strip_edges() != str(MesModeles.fiche(nom).nom):
			_regler({"nom": n.text.strip_edges()}, false)
			_titre.text = n.text.strip_edges())
	_ligne("Nom", n)
	_ligne("C'est…", InterfaceCreatif.liste(MesModeles.GENRES, g, func(v): _regler({"genre": v})))
	var t := InterfaceCreatif._nombre_libre(float(F.taille) * 100.0, 1.0, 10000.0, 1.0, "%", func(v): _regler({"taille": v / 100.0}, false))
	t.value_changed.connect(func(_v):
		_montrer()
		_controler())
	_ligne("Taille", t)
	_boutons([["Tourner de 90°", func(): _regler({"tourne": fposmod(float(MesModeles.fiche(nom).tourne) + 90.0, 360.0)}), "L'avant du modèle doit regarder vers toi quand la vue s'ouvre."],
		["Relever" if not F.releve else "Recoucher", func(): _regler({"releve": not MesModeles.fiche(nom).releve}), "Pour un modèle qui arrive couché."]])
	_coche("Recentrer (pieds au sol, au milieu)" if g != "main" else "Recentrer", bool(F.centrer), func(v): _regler({"centrer": v}))
	match g:
		"mur":
			_ligne("Angles et pignons", InterfaceCreatif.liste(ANGLES, str(F.angle), func(v): _regler({"angle": v})))
			_note("Tu le traces au rayon « Murs de maison ». Pour ses fenêtres et sa porte : ajoute un modèle par panneau, et choisis ce mur dans « Va avec ».")
		"fenetre", "vitrine", "comptoir", "baie", "porte":
			var L := [["", "Aucun mur en particulier"]]
			for x in MesModeles.noms():
				if MesModeles.fiche(x).genre == "mur":
					L.append([x, str(MesModeles.fiche(x).nom)])
			_ligne("Va avec", InterfaceCreatif.liste(L, str(F.famille), func(v): _regler({"famille": v})))
			_note("Avec un mur choisi : l'outil « %s » du catalogue mettra ce panneau dans ce mur. Sans : sa carte le pose dans n'importe quel mur." % _nom_panneau(g))
		"objet", "mural", "plafond":
			_ligne("Solide", InterfaceCreatif.liste(DURS, str(F.dur), func(v): _regler({"dur": v}, false)))
			_coche("Une flamme s'y allume la nuit", F.get("flamme") is Array, func(v): _regler({"flamme": _place_flamme() if v else null}))
			if F.get("flamme") is Array:
				for x in [[1, "Hauteur de la flamme"], [2, "Flamme en avant"], [0, "Flamme de côté"]]:
					_ligne(x[1], InterfaceCreatif._nombre_libre(float(F.flamme[x[0]]), -10.0, 10.0, 0.02, "m", func(v):
						var p: Array = (MesModeles.fiche(nom).flamme as Array).duplicate()
						p[x[0]] = v
						_regler({"flamme": p}, false)
						_montrer()))
		"main":
			_note("Dans Blender : l'origine là où la main serre, le manche debout (vers le haut), le tranchant vers toi. Il apparaît dans « En main » des personnages.")
		"cloture":
			_note("Il se trace au rayon « Murs et remparts » et se répète d'un angle à l'autre.")
	if str(F.origine) != "":
		_coche("Remplacer partout « %s » du jeu" % str(FormesCreation.fiche(str(F.origine)).get("nom", F.origine)), bool(F.remplace), func(v): _regler({"remplace": v}, false))
	_boutons([["Voir le fichier" if not OS.has_feature("web") else "Télécharger le fichier", func(): InterfaceCreatif.sortir_fichier(MesModeles.chemin(nom)), "Ouvre le dossier : fais glisser le fichier dans Blender (Fichier, Importer, glTF 2.0)."],
		["Relire le fichier", func():
			MesModeles._liste[nom].erase("forme")
			c.modele_maj(nom)
			refaire()],
		["Supprimer…", func(): _demander_suppression()]])
	_note("Enregistre depuis Blender sur ce même fichier (Fichier, Exporter, glTF 2.0, format .glb) : le modèle se met à jour dès que tu reviens ici.")


static func _nom_panneau(g: String) -> String:
	for x in Creation.D().panneaux:
		if x[0] == g:
			return x[1]
	return g


func _place_flamme() -> Array:
	var f: Array = MesModeles.forme(nom).get("flammes", [])
	if not f.is_empty():
		return [snappedf(f[0].x, 0.01), snappedf(f[0].y, 0.01), snappedf(f[0].z, 0.01)]
	var b := MesModeles.mesures(nom)
	return [snappedf(b.get_center().x, 0.01), snappedf(b.end.y if MesModeles.fiche(nom).genre != "plafond" else b.position.y, 0.01), snappedf(b.get_center().z, 0.01)]


func _demander_suppression() -> void:
	c.ui.visible = true
	visible = false
	c.ui.confirmer("Mettre « %s » à la corbeille ? Là où il est posé, une caisse grise le remplacera." % str(MesModeles.fiche(nom).nom), func():
		var n := nom
		MesModeles.supprimer(n)
		c.modele_maj(n)
		_finir(false))
	c.ui._boite_question.tree_exited.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			visible = true
			c.ui.visible = false)


func _controler() -> void:
	for x in _bilan.get_children():
		_bilan.remove_child(x)
		x.queue_free()
	for x in MesModeles.controle(nom):
		var l := InterfaceCreatif.texte(("Bien : " if x[0] else "À revoir : ") + str(x[1]), 13, Color(0.72, 0.9, 0.7) if x[0] else Color(1.0, 0.78, 0.45))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		_bilan.add_child(l)


# ================================================================ le montrer à sa place
func _montrer() -> void:
	for x in _scene.get_children():
		_scene.remove_child(x)
		x.queue_free()
	var F := MesModeles.fiche(nom)
	var cle: String = MesModeles.PREFIXE + nom
	var b := MesModeles.mesures(nom)
	var plat := FormesCreation.Plat.new()
	var a_cote := 0.0
	match str(F.genre):
		"mur", "fenetre", "vitrine", "comptoir", "baie", "porte":
			var e := {"g": "mur", "style": cle if F.genre == "mur" else "maison_pierre", "points": [[-3.0, 0.0], [3.0, 0.0]], "graine": 12, "y": 0.0}
			if F.genre != "mur":
				if MesModeles.existe(str(F.famille)):
					e.style = MesModeles.PREFIXE + str(F.famille)
				e.pans = {"0:1:0": cle}
			_mur(e, plat)
			_boite = AABB(Vector3(-3, 0, -0.4), Vector3(6, 3, 1.2))
			a_cote = 3.7
		"cloture":
			var l := maxf(0.5, b.size.x)
			_mur({"g": "mur", "style": cle, "points": [[-l * 1.5, 0.0], [l * 1.5, 0.0]]}, plat)
			_boite = AABB(Vector3(-l * 1.5, 0, -0.5), Vector3(l * 3.0, maxf(b.end.y, 1.0), 1.0))
			a_cote = l * 1.5 + 0.8
		"main":
			var p := Personnage.creer("voyageur", "")
			p.calme = 0.9
			_scene.add_child(p)
			p.tenir(cle)
			_boite = AABB(Vector3(-0.8, 0.1, -0.7), Vector3(1.6, 1.9, 1.6))
		_:
			var o := Node3D.new()
			_scene.add_child(o)
			var mi := Vignettes._mi(FormesCreation.mesh(cle), FormesCreation.materiau(cle))
			o.add_child(mi)
			if F.genre == "mural":
				_mur({"g": "mur", "style": "maison_pierre", "points": [[-2.0, 0.0], [2.0, 0.0]], "graine": 12, "y": 0.0}, plat)
				o.position = Vector3(0, 1.6, FormesMaison.Z1)
			elif F.genre == "plafond":
				o.position.y = 3.0
			if F.get("flamme") is Array:
				var f := Flamme.creer(6.0, 0.42)
				f.position = Vector3(F.flamme[0], F.flamme[1], F.flamme[2])
				o.add_child(f)
			_boite = AABB(b.position + o.position, b.size)
			if F.genre != "objet":
				_boite = _boite.merge(AABB(Vector3(-0.5, 0, -0.2), Vector3(1.0, 1.8, 0.4)))
			a_cote = b.end.x + 0.55
	if F.genre != "main" and _boite.size.length() < 14.0:
		var p := Personnage.creer("voyageur", "")          # un bonhomme, pour l'échelle
		p.calme = 0.9
		p.position = Vector3(a_cote, 0, 0.5 if F.genre in ["mural", "mur"] or F.genre in MesModeles.OUVERTURES else 0.0)
		_scene.add_child(p)
		_boite = _boite.merge(AABB(p.position + Vector3(-0.3, 0, -0.2), Vector3(0.6, 1.8, 0.4)))
	_cadrer()


func _mur(e: Dictionary, plat: Monde) -> void:
	Vignettes._mur(_scene, e, plat)


func _cadrer() -> void:
	var r := maxf(0.4, _boite.size.length() * 0.5)
	var ce := _boite.get_center()
	var dir := Vector3(sin(_tour) * cos(_haut), sin(_haut), cos(_tour) * cos(_haut))
	var d := r / sin(deg_to_rad(_cam.fov * 0.5)) * 0.9 * _loin
	_cam.near = maxf(0.01, d * 0.01)
	_cam.far = d * 20.0 + 40.0
	_cam.look_at_from_position(ce + dir * d, ce)


func _souris(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask != 0:
		_tour -= e.relative.x * 0.008
		_haut = clampf(_haut + e.relative.y * 0.008, -0.2, 1.5)
		_cadrer()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_loin = clampf(_loin * (0.88 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.14), 0.15, 4.0)
		_cadrer()


func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finir(false)


func _finir(poser: bool) -> void:
	if is_queued_for_deletion():
		return
	var f := get_viewport().gui_get_focus_owner()
	if f:
		f.release_focus()                                  # un nom en cours de frappe est gardé
	ferme.emit(poser)
	queue_free()
