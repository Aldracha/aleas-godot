class_name MenuCreations
extends CanvasLayer
## Le choix d'un projet, à l'accueil : reprendre une création, repartir d'une copie de la capitale, d'un terrain sans ville, ou d'une carte vierge.

var _liste: VBoxContainer
var _nom: LineEdit
var _message: Label
var _efface := ""
var _forme := "plaine"


func _ready() -> void:
	layer = 30
	var f := ColorRect.new()
	f.color = Color(0.05, 0.06, 0.055, 0.92)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	var ce := CenterContainer.new()
	ce.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(ce)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", InterfaceCreatif.style(Color("1b201c"), 20))
	p.custom_minimum_size = Vector2(640, 0)
	ce.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(InterfaceCreatif.texte("Mode créatif", 24, InterfaceCreatif.DORE))
	var t := InterfaceCreatif.texte("Tu travailles sur une copie : la vraie capitale et tes parties ne changent pas. Tes projets s'enregistrent tout seuls.", 13)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(t)
	v.add_child(HSeparator.new())
	v.add_child(InterfaceCreatif.texte("Commencer un projet", 15, InterfaceCreatif.DORE))
	_nom = LineEdit.new()
	_nom.placeholder_text = "Nom du projet"
	_nom.text = _nom_libre("Ma ville")
	_nom.max_length = 40
	v.add_child(_nom)
	var h := HBoxContainer.new()
	v.add_child(h)
	var b1 := InterfaceCreatif.bouton("Copie de la capitale", func(): _neuf(true), "Toutes ses maisons, ses remparts, ses étals et ses habitants, modifiables un par un")
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b1)
	var b2 := InterfaceCreatif.bouton("Terrain sans la ville", func(): _neuf(false), "La même vallée, avec les rues pavées seulement")
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b2)
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	var o := InterfaceCreatif.liste(CarteNeuve.FORMES.map(func(f): return [f[0], f[1]]), _forme, func(f): _forme = f)
	o.custom_minimum_size.x = 130
	o.tooltip_text = "\n".join(CarteNeuve.FORMES.map(func(f): return "%s : %s" % [f[1], f[2].to_lower()]))
	var b3 := InterfaceCreatif.bouton("Carte vierge", func(): _carte_vierge(), "Une carte neuve de 1 km, sans rien dessus : relief, eau, mines, tout est à faire")
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(b3)
	h2.add_child(o)
	v.add_child(HSeparator.new())
	v.add_child(InterfaceCreatif.texte("Reprendre", 15, InterfaceCreatif.DORE))
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = 210
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	_liste = VBoxContainer.new()
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(_liste)
	_message = InterfaceCreatif.texte("", 13, Color("e8c070"))
	v.add_child(_message)
	v.add_child(InterfaceCreatif.bouton("Fermer", queue_free))
	_remplir()


static func _nom_libre(base: String) -> String:
	var pris := Creation.liste().map(func(x): return str(x.nom))
	if not base in pris:
		return base
	var k := 2
	while "%s %d" % [base, k] in pris:
		k += 1
	return "%s %d" % [base, k]


func _remplir() -> void:
	for x in _liste.get_children():
		x.queue_free()
	var l := Creation.liste()
	if l.is_empty():
		_liste.add_child(InterfaceCreatif.texte("Aucun projet pour l'instant.", 13, Color(1, 1, 1, 0.55)))
	for p in l:
		var h := HBoxContainer.new()
		var b := InterfaceCreatif.bouton("%s   ·   %d éléments   ·   %s" % [p.nom, p.n, p.date], func(): _ouvrir(p.fichier))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		h.add_child(b)
		h.add_child(InterfaceCreatif.bouton("Supprimer ?" if _efface == p.fichier else "Supprimer", func():
			if _efface != p.fichier:
				_efface = p.fichier
				_message.text = "Clique encore une fois pour supprimer « %s » pour de bon." % p.nom
			else:
				Creation.effacer(p.fichier)
				_efface = ""
				_message.text = ""
			_remplir()))
		_liste.add_child(h)


func _neuf(copie: bool) -> void:
	var n := _nom.text.strip_edges()
	if n == "":
		_message.text = "Donne un nom au projet."
		return
	Creatif.projet = Creation.copie_capitale(Donnees.monde, _nom_libre(n)) if copie else Creation.vide(_nom_libre(n))
	_partir()


func _carte_vierge() -> void:
	var n := _nom.text.strip_edges()
	if n == "":
		_message.text = "Donne un nom au projet."
		return
	Creatif.projet = Creation.carte_neuve(_nom_libre(n if n != "Ma ville" else "Ma carte"), _forme, 1 + randi() % 99999)
	_partir()


func _ouvrir(f: String) -> void:
	Creatif.projet = Creation.ouvrir(f)
	if Creatif.projet == null:
		_message.text = "Ce fichier est abîmé. Sa version d'avant est à côté, avec « .avant » à la fin de son nom."
		return
	_partir()


func _partir() -> void:
	get_tree().change_scene_to_file("res://scenes/creatif.tscn")
