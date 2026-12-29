class_name AtelierArt
extends CanvasLayer
## L'atelier d'art (lot 7 du 29/12) : on dessine un tableau, un tapis ou un bas-relief point par point. Même outil pour les
## trois ; pour un bas-relief, les « couleurs » sont des profondeurs, jusqu'à percer la plaque. Sert aussi à regarder une
## œuvre de près (mode « voir »). Le dessin s'envoie quand on enregistre ; en attendant, il est gardé sur la machine.
## Raccourcis : B crayon, G gomme, R remplir, I pipette, L ligne, C rectangle, O ovale ; Ctrl+Z / Ctrl+Y ; molette : zoom ;
## clic du milieu ou Espace : déplacer ; clic droit : pipette ; 1 à 4 : taille du trait.

signal ferme

const OUTILS := [["crayon", "Crayon (B)", KEY_B], ["gomme", "Gomme (G)", KEY_G], ["remplir", "Remplir (R)", KEY_R], ["pipette", "Pipette (I)", KEY_I],
	["ligne", "Ligne (L)", KEY_L], ["rectangle", "Rectangle (C)", KEY_C], ["ovale", "Ovale (O)", KEY_O]]

var etat: EtatClient
var voir := false
var uid := -1
var id := ""
var o := {}
var niveau := 0.0
var w := 20
var h := 30
var px := PackedByteArray()
var garde := PackedByteArray()          # ce que le serveur a
var outil := "crayon"
var valeur := 0                         # couleur (numéro) ou profondeur
var trait_ := 1
var sym := 0                            # 0 aucune, 1 gauche-droite, 2 haut-bas, 3 les deux
var plein := false
var grille := true

var _toile: Control
var _zoom := 12.0
var _centre := Vector2.ZERO             # en points
var _tex: ImageTexture
var _img: Image
var _annuler := []
var _refaire := []
var _debut := Vector2i(-1, -1)
var _dernier := Vector2i(-1, -1)
var _provisoire := PackedByteArray()
var _glisse := false
var _espace := false
var _infos: Label
var _message: Label
var _boutons := {}
var _palette := []
var _titre: LineEdit
var _enregistrer: Button
var _signer: Button
var _fermeture := false


func ouvrir(p_etat: EtatClient, ev: Dictionary) -> void:
	etat = p_etat
	uid = int(ev.get("uid", -1))
	voir = uid < 0
	niveau = float(ev.get("niveau", 0.0))
	_charger(str(ev.id), ev.o)
	_construire()
	_cadrer.call_deferred()
	if not voir and FileAccess.file_exists(_brouillon()):
		var f := FileAccess.get_file_as_string(_brouillon())
		var p := Oeuvres.lire(f, w, h)
		if not p.is_empty() and p != garde:
			px = p
			_peindre_tout()
			_dire("Ton dessin non enregistré a été retrouvé.")
	_maj()


func _charger(p_id: String, p_o: Dictionary) -> void:
	id = p_id
	o = p_o
	w = int(o.w)
	h = int(o.h)
	px = Oeuvres.lire(str(o.px), w, h)
	if px.is_empty():
		px = Oeuvres.vide(w, h)
	garde = px.duplicate()
	_annuler.clear()
	_refaire.clear()
	_peindre_tout()


func _brouillon() -> String:
	return "user://dessin_%s_%s.txt" % [str(etat.cle).validate_filename(), id]


func _relief() -> bool:
	return o.g == "relief"


func _permis(v: int) -> bool:
	return v <= Oeuvres.profondeur_max(niveau) if _relief() else niveau >= float(Donnees.art.palette[v].niveau)


func _teinte(v: int) -> Color:
	if v == Oeuvres.NU:
		return OeuvresVisuel.couleur(o.g, v)
	if _relief():
		return Color("0c0a09") if v >= int(Donnees.art.genres.relief.percer) else Color(str(Donnees.art.genres.relief.fond)).darkened(0.14 * v)
	return OeuvresVisuel.couleur(o.g, v)


func _peindre_tout() -> void:
	_img = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			_img.set_pixel(x, y, _teinte(px[y * w + x]))
	_tex = ImageTexture.create_from_image(_img)
	if _toile:
		_toile.queue_redraw()


# ================================================================ interface
func _construire() -> void:
	layer = 21
	var fond := ColorRect.new()
	fond.color = Color(0.09, 0.08, 0.07, 1.0)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + c, 14)
	add_child(marge)
	var col := HBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	marge.add_child(col)
	if not voir:
		col.add_child(_colonne_outils())
	_toile = Control.new()
	_toile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_toile.clip_contents = true
	_toile.focus_mode = Control.FOCUS_ALL
	_toile.draw.connect(_dessiner)
	_toile.gui_input.connect(_saisie)
	_toile.resized.connect(_toile.queue_redraw)
	col.add_child(_toile)
	col.add_child(_colonne_droite())


func _etiquette(t: String, taille := 14, c := Color("e8d9b5")) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taille)
	l.modulate = c
	return l


func _colonne_outils() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 210
	v.add_theme_constant_override("separation", 5)
	v.add_child(_etiquette(str(Donnees.art.genres[o.g].verbe), 20))
	var g := GridContainer.new()
	g.columns = 2
	for d in OUTILS:
		var b := Button.new()
		b.text = d[1]
		b.toggle_mode = true
		b.custom_minimum_size.x = 102
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			outil = d[0]
			_maj())
		_boutons[d[0]] = b
		g.add_child(b)
	var bp := CheckButton.new()
	bp.text = "Plein"
	bp.add_theme_font_size_override("font_size", 13)
	bp.focus_mode = Control.FOCUS_NONE
	bp.tooltip_text = "Rectangles et ovales pleins"
	bp.toggled.connect(func(x): plein = x)
	g.add_child(bp)
	v.add_child(g)
	var ht := HBoxContainer.new()
	ht.add_child(_etiquette("Trait", 13))
	for k in 4:
		var b := Button.new()
		b.text = str(k + 1)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			trait_ = k + 1
			_maj())
		_boutons["t%d" % (k + 1)] = b
		ht.add_child(b)
	v.add_child(ht)
	var sm := OptionButton.new()
	sm.focus_mode = Control.FOCUS_NONE
	for t in ["Sans symétrie", "Symétrie gauche-droite", "Symétrie haut-bas", "Les deux symétries"]:
		sm.add_item(t)
	sm.item_selected.connect(func(k):
		sym = k
		_toile.queue_redraw())
	v.add_child(sm)
	v.add_child(HSeparator.new())
	v.add_child(_etiquette("Profondeur" if _relief() else "Couleurs", 15))
	var gp := GridContainer.new()
	gp.columns = 1 if _relief() else 6
	var n: int = int(Donnees.art.genres.relief.percer) + 1 if _relief() else Donnees.art.palette.size()
	for k in n:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(200, 26) if _relief() else Vector2(30, 30)
		for e in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = _teinte(k) if _permis(k) else _teinte(k).lerp(Color("201c18"), 0.72)
			sb.set_corner_radius_all(3)
			b.add_theme_stylebox_override(e, sb)
		if _relief():
			b.text = "Surface (lisser)" if k == 0 else ("Percer" if k == n - 1 else "%d cran%s" % [k, "s" if k > 1 else ""])
			b.add_theme_color_override("font_color", Color("241c14") if k < 3 else Color("e8dcc4"))
			b.add_theme_color_override("font_disabled_color", Color("8a7f70"))
			b.tooltip_text = "" if _permis(k) else "Il te faut plus de métier en sculpture."
		else:
			var P: Dictionary = Donnees.art.palette[k]
			b.tooltip_text = str(P.nom) if _permis(k) else "%s : niveau %d en %s" % [P.nom, int(P.niveau), Donnees.nom_talent(Donnees.art.genres[o.g].talent).to_lower()]
		b.disabled = not _permis(k)
		b.pressed.connect(func():
			valeur = k
			if outil in ["gomme", "pipette"]:
				outil = "crayon"
			_maj())
		_palette.append(b)
		gp.add_child(b)
	v.add_child(gp)
	valeur = 2 if _relief() else 0
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(vide)
	var ha := HBoxContainer.new()
	for d in [["Annuler", func(): _defaire()], ["Rétablir", func(): _retablir()]]:
		var b := Button.new()
		b.text = d[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(d[1])
		ha.add_child(b)
	v.add_child(ha)
	return v


func _colonne_droite() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 230
	v.add_theme_constant_override("separation", 7)
	var fait := str(o.get("titre", ""))
	var tl := _etiquette("« %s »" % fait if fait != "" else "%s %d × %d" % [str(Donnees.art.genres[o.g].nom), w, h], 20)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tl)
	v.add_child(_etiquette("de %s" % str(o.auteur), 14, Color("c0b090")))
	var t := Oeuvres.taille(o)
	v.add_child(_etiquette("%d × %d points, %.2f × %.2f m" % [w, h, t.x, t.y], 13, Color("a89878")))
	_infos = _etiquette("", 13, Color("d8c8a0"))
	_infos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_infos)
	var bg := CheckButton.new()
	bg.text = "Quadrillage"
	bg.button_pressed = not voir
	grille = not voir
	bg.focus_mode = Control.FOCUS_NONE
	bg.toggled.connect(func(x):
		grille = x
		_toile.queue_redraw())
	v.add_child(bg)
	var bc := Button.new()
	bc.text = "Voir en entier"
	bc.focus_mode = Control.FOCUS_NONE
	bc.pressed.connect(_cadrer)
	v.add_child(bc)
	if not voir and px.count(Oeuvres.NU) == w * h:
		var bt := Button.new()
		bt.text = "Tourner (portrait ou paysage)"
		bt.focus_mode = Control.FOCUS_NONE
		bt.pressed.connect(func():
			_fermer(false)
			Reseau.action_ext("art_tourner", [uid]))
		v.add_child(bt)
	var vide := Control.new()
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(vide)
	_message = _etiquette("", 13, Color("f0b080"))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_message)
	if not voir:
		_enregistrer = Button.new()
		_enregistrer.text = "Enregistrer (Ctrl+S)"
		_enregistrer.focus_mode = Control.FOCUS_NONE
		_enregistrer.pressed.connect(enregistrer)
		v.add_child(_enregistrer)
		_titre = LineEdit.new()
		_titre.placeholder_text = "Titre, pour la signer"
		_titre.max_length = int(Donnees.art.reglages.titre_max)
		_titre.text_changed.connect(func(_t): _maj())
		v.add_child(_titre)
		_signer = Button.new()
		_signer.text = "Signer (définitif)"
		_signer.focus_mode = Control.FOCUS_NONE
		_signer.pressed.connect(func():
			Reseau.action_ext("art_finir", [uid, _titre.text])
			_fermer(false))
		v.add_child(_signer)
	var bf := Button.new()
	bf.text = "Fermer (Échap)"
	bf.focus_mode = Control.FOCUS_NONE
	bf.pressed.connect(func(): _fermer(true))
	v.add_child(bf)
	return v


func _dire(t: String) -> void:
	if _message:
		_message.text = t


func _maj() -> void:
	for k in _boutons:
		_boutons[k].button_pressed = k == outil or k == "t%d" % trait_
	for k in _palette.size():
		for e in ["normal", "hover", "pressed"]:
			var sb: StyleBoxFlat = _palette[k].get_theme_stylebox(e)
			sb.set_border_width_all(3 if k == valeur else 0)
			sb.border_color = Color("fff4d0")
	if voir:
		_infos.text = "Molette : s'approcher. Clic du milieu : déplacer."
	else:
		var n := Oeuvres.changes(px, garde)
		var t := "%d point(s) à enregistrer." % n
		if not _relief():
			var pots := int(etat.inventaire.get("Item_Art_Pigments", 0))
			t += "\nPots de couleurs : %d (un pot pour %d points)." % [pots, int(Donnees.art.reglages.points_par_pot)]
		t += "\n%s : %s (%d)" % [Donnees.nom_talent(Donnees.art.genres[o.g].talent), Progression.titre(niveau), int(niveau)]
		_infos.text = t
		_enregistrer.disabled = n == 0
		_signer.disabled = n > 0 or _titre.text.strip_edges() == "" or px.count(Oeuvres.NU) == w * h
		_signer.tooltip_text = "Enregistre d'abord ton dessin et donne-lui un titre." if _signer.disabled else "On ne pourra plus y toucher."
	_toile.queue_redraw()


# ================================================================ la toile
func _cadrer() -> void:
	var t := _toile.size
	_zoom = clampf(minf(t.x / (w + 3.0), t.y / (h + 3.0)), 1.0, 40.0)
	_centre = Vector2(w, h) * 0.5
	_toile.queue_redraw()


func _origine() -> Vector2:
	return _toile.size * 0.5 - _centre * _zoom


func _point(p: Vector2) -> Vector2i:
	var q := (p - _origine()) / _zoom
	return Vector2i(floori(q.x), floori(q.y))


func _dessiner() -> void:
	var or_ := _origine()
	var r := Rect2(or_, Vector2(w, h) * _zoom)
	_toile.draw_rect(r.grow(8), Color("4a3524"))
	_toile.draw_rect(r.grow(2), Color("1c140d"))
	_toile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toile.draw_texture_rect(_tex, r, false)
	if grille and _zoom >= 6.0:
		var c := Color(0, 0, 0, 0.13)
		for x in range(1, w):
			_toile.draw_line(or_ + Vector2(x * _zoom, 0), or_ + Vector2(x * _zoom, h * _zoom), c if x % 10 else Color(0, 0, 0, 0.32))
		for y in range(1, h):
			_toile.draw_line(or_ + Vector2(0, y * _zoom), or_ + Vector2(w * _zoom, y * _zoom), c if y % 10 else Color(0, 0, 0, 0.32))
	if sym & 1:
		_toile.draw_line(or_ + Vector2(w * _zoom * 0.5, -6), or_ + Vector2(w * _zoom * 0.5, h * _zoom + 6), Color("60a8e8"), 1.5)
	if sym & 2:
		_toile.draw_line(or_ + Vector2(-6, h * _zoom * 0.5), or_ + Vector2(w * _zoom + 6, h * _zoom * 0.5), Color("60a8e8"), 1.5)
	if not voir and _dedans(_dernier):
		var d := trait_ if outil in ["crayon", "gomme", "ligne"] else 1
		_toile.draw_rect(Rect2(or_ + Vector2(_dernier - Vector2i.ONE * ((d - 1) / 2)) * _zoom, Vector2(d, d) * _zoom), Color(1, 1, 1, 0.75), false, 1.5)


func _dedans(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h


func _saisie(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_toile.grab_focus()
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var avant: Vector2 = (e.position - _origine()) / _zoom
			_zoom = clampf(_zoom * (1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1.0, 60.0)
			_centre += avant - (e.position - _origine()) / _zoom
			_toile.queue_redraw()
		elif e.button_index == MOUSE_BUTTON_MIDDLE or (e.button_index == MOUSE_BUTTON_LEFT and (_espace or voir)):
			_glisse = e.pressed
		elif voir:
			return
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			_prendre(_point(e.position))
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_appuyer(_point(e.position))
			else:
				_relacher(_point(e.position))
	elif e is InputEventMouseMotion:
		if _glisse:
			_centre -= e.relative / _zoom
			_toile.queue_redraw()
			return
		var p := _point(e.position)
		if p != _dernier:
			if _debut.x > -9999 and not voir and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _provisoire.is_empty():
				_glisser(p)
			_dernier = p
			_toile.queue_redraw()


## Commence un geste : le dessin d'avant est gardé pour « Annuler ».
func _appuyer(p: Vector2i) -> void:
	_dire("")
	if outil == "pipette":
		_prendre(p)
		return
	_provisoire = px.duplicate()
	_debut = p
	_dernier = p
	if outil == "remplir":
		if _dedans(p):
			_remplir(p)
		_terminer()
	elif outil in ["crayon", "gomme"]:
		_marquer(p, trait_)
		_rafraichir()


func _glisser(p: Vector2i) -> void:
	match outil:
		"crayon", "gomme":
			_tracer(_dernier, p)
		"ligne", "rectangle", "ovale":
			px = _provisoire.duplicate()
			_forme(_debut, p)
	_rafraichir()


func _relacher(p: Vector2i) -> void:
	if _provisoire.is_empty():
		return
	if outil in ["ligne", "rectangle", "ovale"]:
		px = _provisoire.duplicate()
		_forme(_debut, p)
	_terminer()


func _terminer() -> void:
	if px != _provisoire:
		_annuler.append(_provisoire)
		if _annuler.size() > 60:
			_annuler.pop_front()
		_refaire.clear()
	_provisoire = PackedByteArray()
	_peindre_tout()
	_maj()


func _rafraichir() -> void:
	_peindre_tout()


func _mettre(p: Vector2i) -> void:
	var v := Oeuvres.NU if outil == "gomme" else (Oeuvres.NU if _relief() and valeur == 0 else valeur)
	for q in ([p] if sym == 0 else ([p, Vector2i(w - 1 - p.x, p.y)] if sym == 1 else ([p, Vector2i(p.x, h - 1 - p.y)] if sym == 2 else
			[p, Vector2i(w - 1 - p.x, p.y), Vector2i(p.x, h - 1 - p.y), Vector2i(w - 1 - p.x, h - 1 - p.y)]))):
		if _dedans(q):
			px[q.y * w + q.x] = v


func _marquer(p: Vector2i, d: int) -> void:
	var c := p - Vector2i.ONE * ((d - 1) / 2)
	for y in d:
		for x in d:
			_mettre(c + Vector2i(x, y))


func _tracer(a: Vector2i, b: Vector2i) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for k in n + 1:
		_marquer(Vector2i(Vector2(a).lerp(Vector2(b), float(k) / maxi(n, 1)).round()), trait_)


func _forme(a: Vector2i, b: Vector2i) -> void:
	if outil == "ligne":
		_tracer(a, b)
		return
	var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var hi := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var c := Vector2(lo + hi) * 0.5
	var r := Vector2(hi - lo) * 0.5 + Vector2(0.5, 0.5)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var p := Vector2i(x, y)
			if outil == "rectangle":
				if plein or x < lo.x + trait_ or x > hi.x - trait_ or y < lo.y + trait_ or y > hi.y - trait_:
					_mettre(p)
			else:
				var d := ((Vector2(p) - c) / r).length()
				var dans := ((Vector2(p) - c) / (r - Vector2.ONE * trait_).max(Vector2(0.01, 0.01))).length()
				if d <= 1.0 and (plein or dans > 1.0):
					_mettre(p)


func _remplir(p: Vector2i) -> void:
	var v0 := px[p.y * w + p.x]
	var file := [p]
	var vus := {p: true}
	while not file.is_empty():
		var q: Vector2i = file.pop_back()
		_mettre(q)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = q + d
			if _dedans(n) and not vus.has(n) and _provisoire[n.y * w + n.x] == v0:
				vus[n] = true
				file.append(n)


func _prendre(p: Vector2i) -> void:
	if not _dedans(p):
		return
	var v := px[p.y * w + p.x]
	if v == Oeuvres.NU:
		outil = "gomme"
	elif _permis(v):
		valeur = v
		outil = "crayon"
	_maj()


func _defaire() -> void:
	if not _annuler.is_empty():
		_refaire.append(px)
		px = _annuler.pop_back()
		_peindre_tout()
		_maj()


func _retablir() -> void:
	if not _refaire.is_empty():
		_annuler.append(px)
		px = _refaire.pop_back()
		_peindre_tout()
		_maj()


# ================================================================ garder, fermer
func enregistrer() -> void:
	if Oeuvres.changes(px, garde) > 0:
		_garder_ici()
		Reseau.action_ext("art_enregistrer", [uid, Oeuvres.ecrire(px)])


## Le dessin sur la machine, au cas où (pots de couleurs qui manquent, coupure).
func _garder_ici() -> void:
	var f := FileAccess.open(_brouillon(), FileAccess.WRITE)
	if f:
		f.store_string(Oeuvres.ecrire(px))


func evenement(ev: Dictionary) -> void:
	if ev.t == "art_garde" and str(ev.id) == id:
		niveau = float(ev.niveau)
		garde = px.duplicate()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_brouillon()))
		_dire("Enregistré.")
		_maj()
	elif ev.t == "refus":
		_dire(str(ev.texte))


func _fermer(sauver: bool) -> void:
	if _fermeture:
		return
	_fermeture = true
	if sauver and not voir and Oeuvres.changes(px, garde) > 0:
		enregistrer()
	ferme.emit()
	queue_free()


func _input(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	if _titre and _titre.has_focus():
		if e.pressed and e.keycode == KEY_ESCAPE:
			_titre.release_focus()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if e.keycode == KEY_SPACE:
		_espace = e.pressed
		return
	if not e.pressed:
		return
	if e.keycode == KEY_ESCAPE:
		_fermer(true)
	elif voir:
		return
	elif e.ctrl_pressed:
		match e.keycode:
			KEY_Z:
				_defaire()
			KEY_Y:
				_retablir()
			KEY_S:
				enregistrer()
	elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_4:
		trait_ = e.physical_keycode - KEY_0
		_maj()
	else:
		for d in OUTILS:
			if d[2] == e.keycode:
				outil = d[0]
				_maj()
