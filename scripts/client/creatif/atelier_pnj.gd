class_name AtelierPnj
extends CanvasLayer
## L'atelier des personnages : visage et silhouette (EditeurApparence), tenue et teintures, posture, puis ce qu'il dit : phrases
## en passant et dialogue à réponses, que l'on peut essayer tout de suite. Rend l'élément complété (fini), ou {} si on renonce.

signal fini(e: Dictionary)

const PLACES := [["tete", "Tête"], ["torse", "Torse"], ["jambes", "Jambes"], ["pieds", "Pieds"], ["ceinture", "Ceinture"], ["dos", "Dos"]]
const NUS := {"tete": "Nu-tête", "torse": "Sans rien", "jambes": "Sans rien", "pieds": "Pieds nus", "ceinture": "Sans", "dos": "Sans"}
const TENUES := [["Paysan", {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Sabots", "tete": "Item_Vet_Chaperon"}, [5, 0]],
	["Artisan", {"torse": "Item_Vet_Tablier", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "ceinture": "Item_Out_Ceinture"}, [0, 5]],
	["Aubergiste", {"torse": "Item_Vet_Tablier", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Sabots"}, [1, 0]],
	["Dame", {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Bottes", "tete": "Item_Vet_Coiffe"}, [2, 0]],
	["Notable", {"torse": "Item_Vet_Pourpoint", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "ceinture": "Item_Out_Ceinture"}, [7, 9]],
	["Garde", {"torse": "Item_Arm_Tabard", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "ceinture": "Item_Out_Ceinture"}, [0, 5]],
	["Voyageur", {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes", "tete": "Item_Vet_Capuche", "dos": "Item_Out_Besace"}, [4, 5]],
	["Moine", {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Sabots", "tete": "Item_Vet_Capuche", "ceinture": "Item_Out_Ceinture"}, [5, 0]]]

var e := {}
var d := {}                             # le dialogue en cours
var choisie := ""                       # la réplique ouverte
var essai: DialogueCree
var _editeur: EditeurApparence
var _apercu: ApercuPerso
var _nom: LineEdit
var _metier: LineEdit
var _passant: TextEdit
var _note: TextEdit
var _tenue: VBoxContainer
var _repliques: VBoxContainer
var _replique: VBoxContainer
var _tetes: HBoxContainer
var _rayon: SpinBox
var _pages: TabContainer
var _i := 0


func ouvrir(p: Dictionary, neuf: bool) -> void:
	e = p
	d = e.get("dialogue", {}).duplicate(true)
	if d.is_empty():
		d = {"debut": "r1", "revoir": "", "repliques": []}
		if neuf:
			d.repliques = [{"id": "r1", "texte": "Bonjour à toi, voyageur. Que puis-je pour toi ?", "reponses": [{"texte": "Qui es-tu ?", "vers": "r2"}, {"texte": "Rien, bonne journée.", "vers": ""}]},
				{"id": "r2", "texte": "Quelqu'un d'ici. Demande à qui tu veux, tout le monde me connaît.", "reponses": [{"texte": "Je m'en souviendrai.", "vers": ""}]}]
	for r in d.repliques:
		_i = maxi(_i, int(str(r.id).trim_prefix("r")))
	choisie = str(d.repliques[0].id) if not d.repliques.is_empty() else ""
	_construire(neuf)


func _construire(neuf: bool) -> void:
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
	# --- en-tête : nom, métier, valider
	var tete := HBoxContainer.new()
	tete.add_theme_constant_override("separation", 8)
	page.add_child(tete)
	tete.add_child(InterfaceCreatif.texte("Nouveau personnage" if neuf else "Personnage", 20, InterfaceCreatif.DORE))
	_nom = LineEdit.new()
	_nom.placeholder_text = "Nom"
	_nom.text = str(e.get("nom", ""))
	_nom.max_length = 40
	_nom.custom_minimum_size.x = 230
	tete.add_child(_nom)
	_metier = LineEdit.new()
	_metier.placeholder_text = "Métier ou rôle"
	_metier.text = str(e.get("metier", ""))
	_metier.max_length = 40
	_metier.custom_minimum_size.x = 170
	tete.add_child(_metier)
	var choix := MenuButton.new()
	choix.text = "Exemples"
	choix.flat = false
	choix.focus_mode = Control.FOCUS_NONE
	for x in Creation.D().metiers:
		choix.get_popup().add_item(x)
	choix.get_popup().id_pressed.connect(func(k): _metier.text = Creation.D().metiers[k])
	tete.add_child(choix)
	var vide := Control.new()
	vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(vide)
	tete.add_child(InterfaceCreatif.bouton("Annuler", func(): _finir({})))
	var ok := InterfaceCreatif.bouton("Créer ce personnage" if neuf else "Valider", valider)
	ok.add_theme_color_override("font_color", InterfaceCreatif.DORE)
	tete.add_child(ok)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(cols)
	# --- à gauche : le corps
	var sg := ScrollContainer.new()
	sg.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sg.custom_minimum_size.x = 380
	cols.add_child(sg)
	var gauche := VBoxContainer.new()
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sg.add_child(gauche)
	var a := Apparence.decoder(Apparence.habiller(str(e.get("skin", "voyageur")), str(e.get("nom", ""))))
	_editeur = EditeurApparence.new(a)
	_editeur.change.connect(_montrer)
	gauche.add_child(_editeur)
	gauche.add_child(InterfaceCreatif.bouton("Un corps et un visage au hasard", func(): _editeur.fixer(Apparence.au_hasard(str(_editeur.a.sexe)))))
	for x in [["gris", "Cheveux gris", 3], ["calvitie", "Calvitie", 3]]:
		var l := HBoxContainer.new()
		var t := InterfaceCreatif.texte(x[1])
		t.custom_minimum_size.x = 110
		l.add_child(t)
		var h := HSlider.new()
		h.max_value = x[2]
		h.step = 1
		h.tick_count = 4
		h.value = int(_editeur.a.get(x[0], 0))
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.value_changed.connect(func(v):
			_editeur.a[x[0]] = int(v)
			_montrer())
		l.add_child(h)
		gauche.add_child(l)
	# --- au milieu : lui
	var centre := VBoxContainer.new()
	cols.add_child(centre)
	_apercu = ApercuPerso.new(Vector2i(280, 440))
	_apercu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(_apercu)
	_editeur.page.connect(func(p): _apercu.de_face(p == "visage"))
	var post := InterfaceCreatif.liste(Creation.D().postures, str(e.get("posture", "debout")), func(v):
		e.posture = v
		_poser())
	centre.add_child(_ligne("Posture", post))
	centre.add_child(_ligne("En main", InterfaceCreatif.liste(Creation.D().mains, str(e.get("main", "")), func(v):
		e.main = v
		_poser())))
	_rayon = SpinBox.new()
	_rayon.max_value = 30
	_rayon.step = 0.5
	_rayon.suffix = "m"
	_rayon.value = float(e.get("rayon", 0.0))
	_rayon.tooltip_text = "0 : il reste à sa place. Sinon, il va et vient jusqu'à cette distance."
	centre.add_child(_ligne("Flâne à", _rayon))
	# --- à droite : tenue, dialogue, phrases, notes
	_pages = TabContainer.new()
	_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(_pages)
	_tenue = VBoxContainer.new()
	_tenue.name = "Tenue"
	_tenue.add_theme_constant_override("separation", 7)
	_pages.add_child(_tenue)
	_page_tenue()
	_page_dialogue()
	var ph := VBoxContainer.new()
	ph.name = "Phrases en passant"
	_pages.add_child(ph)
	ph.add_child(_note_de("Une phrase par ligne. Il en dit une, au hasard, quand quelqu'un passe près de lui."))
	_passant = _zone("Belle journée pour la saison !\nOn dit que les loups sont descendus de la montagne…")
	_passant.text = "\n".join(e.get("passant", []))
	ph.add_child(_passant)
	var no := VBoxContainer.new()
	no.name = "Notes"
	_pages.add_child(no)
	no.add_child(_note_de("Pour toi et Arthy : son histoire, son caractère, ce qu'il vend, ses secrets. Les joueurs ne le voient pas."))
	_note = _zone("")
	_note.text = str(e.get("note", ""))
	no.add_child(_note)
	essai = DialogueCree.new()
	add_child(essai)
	_apercu.montrer(Personnage.creer(_editeur.code(), ""))
	_apercu.de_face()
	_poser()


func _ligne(nom: String, ctrl: Control) -> HBoxContainer:
	var l := HBoxContainer.new()
	var t := InterfaceCreatif.texte(nom)
	t.custom_minimum_size.x = 74
	l.add_child(t)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(ctrl)
	return l


func _note_de(t: String) -> Label:
	var l := InterfaceCreatif.texte(t, 12, Color(1, 1, 1, 0.65))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _zone(exemple: String) -> TextEdit:
	var t := TextEdit.new()
	t.placeholder_text = exemple
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return t


func _montrer() -> void:
	if _apercu and _apercu.perso:
		_apercu.perso.changer_skin(_editeur.code())


func _poser() -> void:
	if _apercu.perso:
		VueCreation.posture(_apercu.perso, str(e.get("posture", "debout")), str(e.get("main", "")))


# ================================================================ tenue
func _page_tenue() -> void:
	for x in _tenue.get_children():
		x.queue_free()
	_tenue.add_child(_note_de("Tenues toutes prêtes :"))
	var fl := HFlowContainer.new()
	_tenue.add_child(fl)
	for t in TENUES:
		fl.add_child(InterfaceCreatif.bouton(t[0], func():
			_editeur.a.tenue = (t[1] as Dictionary).duplicate()
			_editeur.a.teintes = (t[2] as Array).duplicate()
			_page_tenue()
			_montrer()))
	_tenue.add_child(HSeparator.new())
	var tenue: Dictionary = _editeur.a.get("tenue", {})
	for p in PLACES:
		var choix := []
		for v in Donnees.apparence.vetements[p[0]]:
			choix.append([v, NUS[p[0]] if v == "" else Donnees.nom_objet(v)])
		_tenue.add_child(_ligne(p[1], InterfaceCreatif.liste(choix, str(tenue.get(p[0], "")), func(v):
			var n: Dictionary = _editeur.a.get("tenue", {}).duplicate()
			if v == "":
				n.erase(p[0])
			else:
				n[p[0]] = v
			_editeur.a.tenue = n
			_montrer())))
	for x in [[0, "Couleur du haut"], [1, "Couleur du bas"]]:
		_tenue.add_child(InterfaceCreatif.texte(x[1]))
		var l := HFlowContainer.new()
		_tenue.add_child(l)
		var teintes: Array = _editeur.a.get("teintes", [0, 0])
		for k in Donnees.apparence.teintures.size():
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(30, 26)
			b.tooltip_text = Donnees.apparence.teintures[k].nom
			var s := StyleBoxFlat.new()
			s.bg_color = Color(str(Donnees.apparence.teintures[k].c))
			s.set_corner_radius_all(4)
			s.set_border_width_all(3 if int(teintes[x[0]]) == k else 1)
			s.border_color = Color("f0d890") if int(teintes[x[0]]) == k else Color(0, 0, 0, 0.5)
			for et in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(et, s)
			b.pressed.connect(func():
				var n: Array = _editeur.a.get("teintes", [0, 0]).duplicate()
				n[x[0]] = k
				_editeur.a.teintes = n
				_page_tenue()
				_montrer())
			l.add_child(b)


# ================================================================ dialogue
func _page_dialogue() -> void:
	var v := VBoxContainer.new()
	v.name = "Dialogue"
	v.add_theme_constant_override("separation", 7)
	_pages.add_child(v)
	_tetes = HBoxContainer.new()
	v.add_child(_tetes)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.x = 190
	h.add_child(s)
	_repliques = VBoxContainer.new()
	_repliques.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(_repliques)
	var s2 := ScrollContainer.new()
	s2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s2)
	_replique = VBoxContainer.new()
	_replique.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replique.add_theme_constant_override("separation", 6)
	s2.add_child(_replique)
	_refaire_dialogue()


func _resume(r: Dictionary) -> String:
	var t := str(r.texte).replace("\n", " ").strip_edges()
	return "%s. %s" % [str(r.id).trim_prefix("r"), t.left(26) + ("…" if t.length() > 26 else "") if t != "" else "(vide)"]


func nouvelle_replique() -> String:
	_i += 1
	var id := "r%d" % _i
	d.repliques.append({"id": id, "texte": "", "reponses": []})
	if DialogueCree.replique(d, str(d.get("debut", ""))).is_empty():
		d.debut = id
	return id


func _refaire_dialogue() -> void:
	for boite in [_tetes, _repliques, _replique]:
		for x in boite.get_children():
			boite.remove_child(x)
			x.queue_free()
	var noms := (d.repliques as Array).map(func(r): return [str(r.id), _resume(r)])
	_tetes.add_child(InterfaceCreatif.texte("À la première rencontre", 12))
	var o1 := InterfaceCreatif.liste(noms, str(d.get("debut", "")), func(v): d.debut = v)
	o1.custom_minimum_size.x = 130
	_tetes.add_child(o1)
	_tetes.add_child(InterfaceCreatif.texte("Ensuite", 12))
	var o2 := InterfaceCreatif.liste([["", "la même"]] + noms, str(d.get("revoir", "")), func(v): d.revoir = v)
	o2.custom_minimum_size.x = 130
	_tetes.add_child(o2)
	_tetes.add_child(InterfaceCreatif.bouton("Essayer", func():
		essai.ouvrir({"nom": _nom.text, "metier": _metier.text, "dialogue": d}, {})))
	for r in d.repliques:
		var b := InterfaceCreatif.bouton(_resume(r), func():
			choisie = str(r.id)
			_refaire_dialogue(), "", true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.set_pressed_no_signal(str(r.id) == choisie)
		_repliques.add_child(b)
	_repliques.add_child(InterfaceCreatif.bouton("+ Une réplique", func():
		choisie = nouvelle_replique()
		_refaire_dialogue()))
	var r := DialogueCree.replique(d, choisie)
	if r.is_empty():
		_replique.add_child(_note_de("Ajoute une réplique : ce que dit le personnage, puis les réponses que le joueur peut choisir. Chaque réponse mène à une autre réplique, ou termine la conversation."))
		return
	_replique.add_child(InterfaceCreatif.texte("Il dit :", 13, InterfaceCreatif.DORE))
	var t := _zone("")
	t.text = str(r.texte)
	t.custom_minimum_size.y = 110
	t.size_flags_vertical = Control.SIZE_FILL
	t.text_changed.connect(func():
		r.texte = t.text
		for k in d.repliques.size():
			(_repliques.get_child(k) as Button).text = _resume(d.repliques[k]))
	_replique.add_child(t)
	_replique.add_child(InterfaceCreatif.texte("Le joueur peut répondre :", 13, InterfaceCreatif.DORE))
	for k in r.reponses.size():
		var x: Dictionary = r.reponses[k]
		var l := HBoxContainer.new()
		var le := LineEdit.new()
		le.text = str(x.texte)
		le.placeholder_text = "Réponse"
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_changed.connect(func(v): x.texte = v)
		l.add_child(le)
		var o := InterfaceCreatif.liste([["", "fin de la conversation"]] + noms + [["+", "+ une nouvelle réplique"]], str(x.get("vers", "")), func(v):
			if v == "+":
				x.vers = nouvelle_replique()
				choisie = x.vers
				_refaire_dialogue()
			else:
				x.vers = v)
		o.custom_minimum_size.x = 170
		l.add_child(o)
		if str(x.get("vers", "")) != "":
			l.add_child(InterfaceCreatif.bouton("Voir", func():
				choisie = str(x.vers)
				_refaire_dialogue()))
		l.add_child(InterfaceCreatif.bouton("Ôter", func():
			r.reponses.remove_at(k)
			_refaire_dialogue()))
		_replique.add_child(l)
	_replique.add_child(InterfaceCreatif.bouton("+ Une réponse", func():
		r.reponses.append({"texte": "", "vers": ""})
		_refaire_dialogue()))
	if d.repliques.size() > 1:
		_replique.add_child(InterfaceCreatif.bouton("Supprimer cette réplique", func():
			d.repliques.erase(r)
			for y in d.repliques:
				for z in y.reponses:
					if str(z.get("vers", "")) == str(r.id):
						z.vers = ""
			if str(d.debut) == str(r.id):
				d.debut = str(d.repliques[0].id)
			if str(d.get("revoir", "")) == str(r.id):
				d.revoir = ""
			choisie = str(d.repliques[0].id)
			_refaire_dialogue()))


# ================================================================ finir
func valider() -> void:
	var nom := _nom.text.strip_edges()
	if nom == "":
		_nom.placeholder_text = "Donne-lui un nom"
		_nom.grab_focus()
		return
	var r := e.duplicate(true)
	r.nom = nom
	r.metier = _metier.text.strip_edges()
	r.skin = _editeur.code()
	r.rayon = _rayon.value
	r.passant = Array(_passant.text.split("\n", false)).map(func(x): return x.strip_edges()).filter(func(x): return x != "")
	r.note = _note.text.strip_edges()
	r.dialogue = d
	_finir(r)


func _finir(r: Dictionary) -> void:
	fini.emit(r)
	queue_free()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE and essai.visible:
		essai.fermer()
	get_viewport().set_input_as_handled()
