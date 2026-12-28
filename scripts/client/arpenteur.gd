class_name Arpenteur
extends CanvasLayer
## Chaîne d'arpenteur (lot 8) : plan du terrain vu de dessus, autour du joueur, pour le prévôt et les MJ.
## Glisser le bouton gauche : tracer un rectangle (grille de 2 m) ; clic sur une parcelle : la choisir ; glisser le
## bouton droit : déplacer la vue ; molette : zoomer. Les règles sont vérifiées en direct (Cadastre.refus_trace).

signal ferme

const VUE := Vector2(760, 600)

var etat: EtatClient
var _carte: Control
var _centre := Vector2.ZERO
var _echelle := 5.0                  # pixels par mètre
var _debut := Vector2.INF
var _trace := []                     # rectangles en cours
var _choix := ""
var _coupe := ""                     # "", "x" ou "z" : on attend le trait de division
var _fusion := false
var _info: Label
var _etat_l: Label
var _boutons: VBoxContainer
var _tex: ImageTexture
var _souris := Vector2.ZERO


func ouvrir(e: EtatClient) -> void:
	etat = e
	layer = 12
	_centre = Vector2(etat.pos.x, etat.pos.z)
	var fond := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.085, 0.075, 0.97)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	fond.add_theme_stylebox_override("panel", st)
	fond.set_anchors_preset(Control.PRESET_CENTER)
	fond.position = Vector2(-540, -330)
	add_child(fond)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	fond.add_child(h)
	_carte = Control.new()
	_carte.custom_minimum_size = VUE
	_carte.clip_contents = true
	_carte.draw.connect(_dessiner)
	_carte.gui_input.connect(_souris_carte)
	h.add_child(_carte)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 280
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	var t := Label.new()
	t.text = "Arpentage"
	t.add_theme_font_size_override("font_size", 20)
	t.modulate = Color("e8d090")
	v.add_child(t)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size.x = 280
	v.add_child(_info)
	_etat_l = Label.new()
	_etat_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_etat_l.custom_minimum_size.x = 280
	v.add_child(_etat_l)
	_boutons = VBoxContainer.new()
	v.add_child(_boutons)
	var aide := Label.new()
	aide.text = "Glisser : tracer un rectangle\nMaj + glisser : en ajouter un (forme en L)\nClic : choisir une parcelle\nBouton droit : déplacer · molette : zoom"
	aide.add_theme_font_size_override("font_size", 12)
	aide.modulate = Color(1, 1, 1, 0.55)
	v.add_child(aide)
	etat.evenement.connect(_evenement)
	_relief()
	_maj()


func fermer() -> void:
	etat.evenement.disconnect(_evenement)
	ferme.emit()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		fermer()


func _evenement(e: Dictionary) -> void:
	if e.t in ["parcelle", "parcelle_retiree"]:
		if e.t == "parcelle" and not _trace.is_empty() and str(e.p.rects) == str(_trace):
			_trace = []
			_choix = e.p.id
		_maj()
	elif e.t == "refus":
		_etat_l.text = e.texte
		_etat_l.modulate = Color("ffa080")


func _relief() -> void:
	var m := etat.monde
	var n := m.taille
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for z in n:
		for x in n:
			var h := m.hauteurs[z * n + x]
			var c := Color("7f9a5c")
			if h < m.niveau_eau:
				c = Color("4f86b0")
			else:
				var gx := m.hauteurs[z * n + mini(x + 1, n - 1)] - h
				var gz := m.hauteurs[mini(z + 1, n - 1) * n + x] - h
				c = c.lerp(Color("a08a68"), clampf(Vector2(gx, gz).length() * 2.5, 0.0, 1.0)).darkened(clampf((gx + gz) * 0.5, 0.0, 0.35))
			img.set_pixel(x, z, c)
	_tex = ImageTexture.create_from_image(img)


func _ecran(p: Vector2) -> Vector2:
	return (p - _centre) * _echelle + VUE * 0.5


func _monde(p: Vector2) -> Vector2:
	return (p - VUE * 0.5) / _echelle + _centre


static func _grille(p: Vector2) -> Vector2:
	return (p / 2.0).round() * 2.0


func _souris_carte(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris = e.position
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_centre -= e.relative / _echelle
		_carte.queue_redraw()
		if _debut != Vector2.INF:
			_maj_etat()
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_echelle = minf(_echelle * 1.2, 16.0)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_echelle = maxf(_echelle / 1.2, 1.4)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_debut = _monde(e.position)
			elif _debut != Vector2.INF:
				_relacher(_monde(e.position), e.shift_pressed)
		_carte.queue_redraw()
		_carte.accept_event()


func _relacher(fin: Vector2, ajouter: bool) -> void:
	var a := _debut
	_debut = Vector2.INF
	if a.distance_to(fin) < 1.5:
		var p := etat.cadastre.en(fin)
		if _coupe != "" and _choix != "":
			Reseau.action_ext("cad_diviser", [_choix, _coupe, fin.x if _coupe == "x" else fin.y])
			_coupe = ""
		elif _fusion and _choix != "" and not p.is_empty() and p.id != _choix:
			Reseau.action_ext("cad_fusionner", [_choix, p.id])
			_fusion = false
		else:
			_choix = str(p.get("id", ""))
			_trace = []
	else:
		var r := _rect(a, fin)
		_trace = (_trace + [r]) if ajouter else [r]
	_maj()


static func _rect(a: Vector2, b: Vector2) -> Array:
	var p := _grille(Vector2(minf(a.x, b.x), minf(a.y, b.y)))
	var q := _grille(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)))
	return [p.x, p.y, q.x, q.y]


func _maj() -> void:
	for c in _boutons.get_children():
		c.queue_free()
	var p: Dictionary = etat.cadastre.parcelles.get(_choix, {})
	if p.is_empty():
		_choix = ""
		_info.text = "Aucune parcelle choisie."
	else:
		_info.text = "%s\nPrix : %s" % [ParcellesVisuel.resume(p, etat.cle), Donnees.monnaie(int(p.prix))]
	if not _trace.is_empty():
		_bouton("Créer une parcelle", func(): Reseau.action_ext("cad_tracer", ["", _trace]), etat.cadastre.refus_trace(etat.monde, _trace) != "")
		if _choix != "" and p.zone != "ville":
			_bouton("Redessiner %s ainsi" % _choix, func(): Reseau.action_ext("cad_tracer", [_choix, _trace]), etat.cadastre.refus_trace(etat.monde, _trace, [_choix]) != "")
		_bouton("Effacer le tracé", func():
			_trace = []
			_maj())
	if _choix != "":
		if p.zone != "ville":
			_bouton("Diviser (limite nord-sud)…", func(): _attendre("x"))
			_bouton("Diviser (limite est-ouest)…", func(): _attendre("z"))
			_bouton("Réunir avec une voisine…", func():
				_fusion = true
				_etat_l.text = "Clique sur la parcelle voisine."
				_etat_l.modulate = Color("e8d090"))
			_bouton("Effacer la parcelle", func(): Reseau.action_ext("cad_supprimer", [_choix]))
		_bouton("Statut, prix, note…", func():
			Reseau.action_ext("cad_ouvrir", ["parcelle", _choix])
			fermer())
	_bouton("Fermer", fermer)
	_maj_etat()
	_carte.queue_redraw()


func _attendre(axe: String) -> void:
	_coupe = axe
	_fusion = false
	_etat_l.text = "Clique là où passe la limite."
	_etat_l.modulate = Color("e8d090")


func _bouton(t: String, f: Callable, inactif := false) -> void:
	var b := Button.new()
	b.text = t
	b.disabled = inactif
	b.pressed.connect(f)
	_boutons.add_child(b)


func _maj_etat() -> void:
	var rects: Array = _trace.duplicate()
	if _debut != Vector2.INF:
		rects = [_rect(_debut, _monde(_souris))]
	if rects.is_empty():
		_etat_l.text = ""
		return
	var refus := etat.cadastre.refus_trace(etat.monde, rects, [_choix] if _choix != "" else [])
	var q := {"rects": rects, "zone": Cadastre.zone_des_rects(rects)}
	_etat_l.text = "%d m² — %s%s" % [int(Cadastre.surface(q)), Donnees.monnaie(Cadastre.prix_terrain(q)), "" if refus == "" else "\n" + refus]
	_etat_l.modulate = Color("a8e090") if refus == "" else Color("ffa080")


func _dessiner() -> void:
	var c := _carte
	var src := Rect2(_monde(Vector2.ZERO), VUE / _echelle)
	c.draw_rect(Rect2(Vector2.ZERO, VUE), Color("2a2620"))
	c.draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, VUE), src)
	if _echelle >= 4.0:
		var g0 := _grille(src.position)
		var x := g0.x
		while x < src.end.x:
			c.draw_line(_ecran(Vector2(x, src.position.y)), _ecran(Vector2(x, src.end.y)), Color(0, 0, 0, 0.10))
			x += 2.0
		var z := g0.y
		while z < src.end.y:
			c.draw_line(_ecran(Vector2(src.position.x, z)), _ecran(Vector2(src.end.x, z)), Color(0, 0, 0, 0.10))
			z += 2.0
	for r in etat.monde.ressources:
		var q := Vector2(float(r[2]), float(r[3]))
		if src.has_point(q) and not etat.epuisees.has(int(r[0])):
			c.draw_circle(_ecran(q), maxf(1.5, _echelle * (0.8 if r[1] in ["pin", "chene"] else 0.5)), Color("3f6a34") if r[1] in ["pin", "chene"] else (Color("8a8780") if r[1] == "rocher" else Color("a04058")))
	if not Donnees.capitale.is_empty():
		var poly := PackedVector2Array()
		for q in Capitale.sommets():
			poly.append(_ecran(q))
		poly.append(poly[0])
		c.draw_polyline(poly, Color("3b3530"), 2.4 * _echelle)
	for s in etat.structures.values():
		var e := Cadastre.emprise(s)
		if s.has("ex") or not src.intersects(Rect2(e[0], e[1], e[2] - e[0], e[3] - e[1])):
			continue
		var a := _ecran(Vector2(e[0], e[1]))
		c.draw_rect(Rect2(a, _ecran(Vector2(e[2], e[3])) - a), Color("6a4a30"))
	var police := _carte.get_theme_default_font()
	for p in etat.cadastre.parcelles.values():
		var col: Color = ParcellesVisuel.COUL[ParcellesVisuel.genre(p, etat.cle)]
		for r in p.rects:
			var a := _ecran(Vector2(float(r[0]), float(r[1])))
			var rect := Rect2(a, _ecran(Vector2(float(r[2]), float(r[3]))) - a)
			if not rect.intersects(Rect2(Vector2.ZERO, VUE)):
				continue
			c.draw_rect(rect, Color(col, 0.28 if p.id == _choix else 0.14))
			c.draw_rect(rect, col, false, 3.0 if p.id == _choix else 1.5)
		c.draw_string_outline(police, _ecran(Cadastre.centre(p)) - Vector2(12, -4), p.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
		c.draw_string(police, _ecran(Cadastre.centre(p)) - Vector2(12, -4), p.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var rects: Array = _trace.duplicate()
	if _debut != Vector2.INF:
		rects.append(_rect(_debut, _monde(_souris)))
	for r in rects:
		var a := _ecran(Vector2(r[0], r[1]))
		var rect := Rect2(a, _ecran(Vector2(r[2], r[3])) - a)
		c.draw_rect(rect, Color(1, 1, 1, 0.22))
		c.draw_rect(rect, Color.WHITE, false, 2.0)
		c.draw_string(police, rect.position + Vector2(4, -4), "%d x %d m" % [int(r[2] - r[0]), int(r[3] - r[1])], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	if _coupe != "":
		var q := _grille(_monde(_souris))
		if _coupe == "x":
			c.draw_line(_ecran(Vector2(q.x, src.position.y)), _ecran(Vector2(q.x, src.end.y)), Color.WHITE, 2.0)
		else:
			c.draw_line(_ecran(Vector2(src.position.x, q.y)), _ecran(Vector2(src.end.x, q.y)), Color.WHITE, 2.0)
	c.draw_circle(_ecran(Vector2(etat.pos.x, etat.pos.z)), 5.0, Color("e8c040"))
