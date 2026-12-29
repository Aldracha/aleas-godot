class_name Arpenteur
extends CanvasLayer
## Plan d'arpentage du prévôt et des MJ : le terrain vu de dessus, autour du joueur ou d'une parcelle.
## Clic sur une parcelle : la choisir. « Nouveau terrain » : cliquer borne après borne, puis sur la première pour fermer.
## « Déplacer les bornes » : les tirer une à une ; clic sur un côté : ajouter une borne ; clic droit sur une borne :
## l'ôter. Glisser le bouton droit : déplacer la vue ; molette : zoomer. Les règles sont vérifiées en direct
## (Cadastre.refus_trace) et une borne s'accroche d'elle-même à celles des voisins.

signal ferme

const VUE := Vector2(760, 600)

var etat: EtatClient
var _carte: Control
var _centre := Vector2.ZERO
var _echelle := 5.0                  # pixels par mètre
var _outil := ""                     # "", "tracer", "bornes", "couper", "reunir"
var _trace := []                     # bornes du terrain en cours
var _tire := -1                      # borne qu'on déplace
var _choix := ""
var _info: Label
var _etat_l: Label
var _boutons: VBoxContainer
var _tex: ImageTexture
var _pas := 1
var _souris := Vector2.ZERO
var _bouge := false


func ouvrir(e: EtatClient, id := "") -> void:
	etat = e
	layer = 12
	_centre = Vector2(etat.pos.x, etat.pos.z)
	if etat.cadastre.parcelles.has(id):
		_choix = id
		_centre = Cadastre.centre(etat.cadastre.parcelles[id])
		_echelle = 9.0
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
	_info = _texte(v)
	_etat_l = _texte(v)
	_boutons = VBoxContainer.new()
	v.add_child(_boutons)
	var aide := _texte(v)
	aide.text = "Clic : choisir une parcelle\nBouton droit : déplacer le plan · molette : zoom"
	aide.add_theme_font_size_override("font_size", 12)
	aide.modulate = Color(1, 1, 1, 0.55)
	etat.evenement.connect(_evenement)
	_relief()
	_maj()


func _texte(v: VBoxContainer) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 280
	v.add_child(l)
	return l


func fermer() -> void:
	etat.evenement.disconnect(_evenement)
	ferme.emit()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if _outil != "":
			_prendre("")
		else:
			fermer()


func _evenement(e: Dictionary) -> void:
	if e.t in ["parcelle", "parcelle_retiree"]:
		if e.t == "parcelle" and _outil in ["tracer", "bornes"] and _trace.size() == e.p.bornes.size() and Cadastre.surface(e.p) > 0.0 \
				and absf(Cadastre.surface(e.p) - Cadastre.aire(Cadastre.poly(_trace))) < 0.5:
			_choix = e.p.id
			_prendre("")
		_maj()
	elif e.t == "refus":
		_dire(e.texte, Color("ffa080"))


func _dire(t: String, c := Color("e8d090")) -> void:
	_etat_l.text = t
	_etat_l.modulate = c


func _relief() -> void:
	var m := etat.monde
	var n := m.taille
	var pas := maxi(1, n / 512)          # sur une grande carte, un point sur deux suffit
	_pas = pas
	var img := Image.create(n / pas, n / pas, false, Image.FORMAT_RGB8)
	for z in range(0, n - pas + 1, pas):
		for x in range(0, n - pas + 1, pas):
			var h := m.hauteurs[z * n + x]
			var c := Color("7f9a5c")
			if h < m.niveau_eau:
				c = Color("4f86b0")
			else:
				var gx := m.hauteurs[z * n + mini(x + 1, n - 1)] - h
				var gz := m.hauteurs[mini(z + 1, n - 1) * n + x] - h
				c = c.lerp(Color("a08a68"), clampf(Vector2(gx, gz).length() * 2.5, 0.0, 1.0)).darkened(clampf((gx + gz) * 0.5, 0.0, 0.35))
			img.set_pixel(x / pas, z / pas, c)
	_tex = ImageTexture.create_from_image(img)


func _ecran(p: Vector2) -> Vector2:
	return (p - _centre) * _echelle + VUE * 0.5


func _monde(p: Vector2) -> Vector2:
	return (p - VUE * 0.5) / _echelle + _centre


func _sauf() -> Array:
	return [_choix] if _outil == "bornes" else []


## Où tomberait la borne : accrochée au voisin, ou au demi-mètre.
func _borne(p: Vector2) -> Array:
	var q := etat.cadastre.accrocher(p, _sauf())
	return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)]


func _borne_sous(p: Vector2) -> int:
	for i in _trace.size():
		if _ecran(Vector2(_trace[i][0], _trace[i][1])).distance_to(p) < 11.0:
			return i
	return -1


# ================================================================ souris
func _souris_carte(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_souris = e.position
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_centre -= e.relative / _echelle
			_bouge = true
		elif _tire >= 0:
			_trace[_tire] = _borne(_monde(e.position))
		_carte.queue_redraw()
		if _outil in ["tracer", "bornes"]:
			_maj_etat()
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_echelle = minf(_echelle * 1.2, 22.0)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_echelle = maxf(_echelle / 1.2, 0.7)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_appuyer(e.position)
			elif _tire >= 0:
				_tire = -1
				_maj()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if e.pressed:
				_bouge = false
			elif not _bouge and _outil in ["tracer", "bornes"]:
				var i := _borne_sous(e.position)
				if _outil == "tracer":
					_trace.pop_back()
				elif i >= 0 and _trace.size() > 3:
					_trace.remove_at(i)
				_maj()
		_carte.queue_redraw()
		_carte.accept_event()


func _appuyer(ou: Vector2) -> void:
	var q := _monde(ou)
	var p := etat.cadastre.en(q)
	match _outil:
		"tracer":
			if _trace.size() >= 3 and _borne_sous(ou) == 0:
				_envoyer()
			else:
				_trace.append(_borne(q))
		"bornes":
			_tire = _borne_sous(ou)
			if _tire < 0:
				# sur un côté : une borne de plus
				for i in _trace.size():
					var a := Vector2(_trace[i][0], _trace[i][1])
					var b := Vector2(_trace[(i + 1) % _trace.size()][0], _trace[(i + 1) % _trace.size()][1])
					if _trace.size() < 12 and Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) * _echelle < 8.0:
						_trace.insert(i + 1, _borne(q))
						_tire = i + 1
						break
		"couper":
			_trace.append([snappedf(q.x, 0.5), snappedf(q.y, 0.5)])
			if _trace.size() == 2:
				Reseau.action_ext("cad_diviser", [_choix, _trace[0][0], _trace[0][1], _trace[1][0], _trace[1][1]])
				_prendre("")
		"reunir":
			if not p.is_empty() and p.id != _choix:
				Reseau.action_ext("cad_fusionner", [_choix, p.id])
				_prendre("")
		_:
			_choix = str(p.get("id", ""))
	_maj()


func _envoyer() -> void:
	Reseau.action_ext("cad_tracer", [_choix if _outil == "bornes" else "", _trace])


func _prendre(outil: String) -> void:
	_outil = outil
	_trace = []
	_tire = -1
	match outil:
		"tracer":
			_dire("Clique borne après borne, puis sur la première pour fermer. Clic droit : ôter la dernière.")
		"bornes":
			_trace = etat.cadastre.parcelles[_choix].bornes.duplicate(true)
		"couper":
			_dire("Clique deux points : la limite passera par là.")
		"reunir":
			_dire("Clique sur la parcelle voisine.")
		_:
			_dire("")
	_maj()


# ================================================================ panneau
func _maj() -> void:
	for c in _boutons.get_children():
		c.queue_free()
	var p: Dictionary = etat.cadastre.parcelles.get(_choix, {})
	if p.is_empty():
		_choix = ""
		_info.text = "Aucune parcelle choisie."
	else:
		_info.text = "%s\nPrix : %s" % [ParcellesVisuel.resume(p, etat.cle), Donnees.monnaie(int(p.prix))]
	var refus := etat.cadastre.refus_trace(etat.monde, _trace, _sauf(), true) if _outil in ["tracer", "bornes"] else ""
	match _outil:
		"tracer":
			_bouton("Fermer le terrain", _envoyer, refus != "")
		"bornes":
			_bouton("Enregistrer les bornes de %s" % _choix, _envoyer, refus != "")
	if _outil != "":
		_bouton("Annuler", func(): _prendre(""))
	else:
		_bouton("Nouveau terrain", func(): _prendre("tracer"))
		if not p.is_empty():
			if not p.has("bat"):
				_bouton("Déplacer les bornes", func(): _prendre("bornes"))
				if p.statut != "provisoire":
					_bouton("Couper en deux…", func(): _prendre("couper"))
					_bouton("Réunir avec une voisine…", func(): _prendre("reunir"))
					_bouton("Effacer la parcelle", func(): Reseau.action_ext("cad_supprimer", [_choix]))
			_bouton("Statut, prix, note…", func():
				Reseau.action_ext("cad_ouvrir", ["parcelle", _choix])
				fermer())
		_bouton("Fermer", fermer)
	_maj_etat()
	_carte.queue_redraw()


func _bouton(t: String, f: Callable, inactif := false) -> void:
	var b := Button.new()
	b.text = t
	b.disabled = inactif
	b.pressed.connect(f)
	_boutons.add_child(b)


## Le tracé, avec la borne qui suit la souris.
func _en_cours() -> Array:
	if _outil == "tracer" and _borne_sous(_souris) != 0:
		return _trace + [_borne(_monde(_souris))]
	return _trace


func _maj_etat() -> void:
	if not _outil in ["tracer", "bornes"] or _trace.is_empty():
		return
	var t := _en_cours()
	if t.size() < 3:
		return
	var refus := etat.cadastre.refus_trace(etat.monde, t, _sauf(), true)
	var q := {"bornes": t, "zone": Cadastre.zone_des_bornes(t)}
	_dire("%d bornes, %d m² — %s%s" % [t.size(), int(Cadastre.surface(q)), Donnees.monnaie(Cadastre.prix_terrain(q)), "" if refus == "" else "\n" + refus], Color("a8e090") if refus == "" else Color("ffa080"))


# ================================================================ dessin
func _contour(c: Control, k: PackedVector2Array, coul: Color, plein: float, large: float, clos := true) -> void:
	var e := PackedVector2Array(Array(k).map(_ecran))
	if clos and e.size() >= 3 and not Geometry2D.triangulate_polygon(e).is_empty():
		c.draw_colored_polygon(e, Color(coul, plein))
	if clos:
		e.append(e[0])
	if e.size() > 1:
		c.draw_polyline(e, coul, large)


func _dessiner() -> void:
	var c := _carte
	var src := Rect2(_monde(Vector2.ZERO), VUE / _echelle)
	c.draw_rect(Rect2(Vector2.ZERO, VUE), Color("2a2620"))
	var esp := etat.monde.espacement
	c.draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, VUE), Rect2(src.position / esp / _pas, src.size / esp / _pas))
	for v in Donnees.parcelles.get("voies", []):
		var pts := PackedVector2Array(v.points.map(func(q): return _ecran(Vector2(float(q[0]), float(q[1])))))
		c.draw_polyline(pts, Color("b8a078"), float(v.largeur) * _echelle)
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
		if Batiments.est_batiment(s):
			c.draw_colored_polygon(PackedVector2Array(Array(Batiments.contour(s)).map(_ecran)), Color("6a4a30"))
			continue
		var a := _ecran(Vector2(e[0], e[1]))
		c.draw_rect(Rect2(a, _ecran(Vector2(e[2], e[3])) - a), Color("6a4a30"))
	var police := _carte.get_theme_default_font()
	for p in etat.cadastre.parcelles.values():
		if _outil == "bornes" and p.id == _choix:
			continue
		var k := Cadastre.contour(p)
		if not Cadastre.boite(k).intersects(src):
			continue
		_contour(c, k, ParcellesVisuel.COUL[ParcellesVisuel.genre(p, etat.cle)], 0.28 if p.id == _choix else 0.14, 3.0 if p.id == _choix else 1.5)
		if _echelle > 2.0:
			var ou := _ecran(Cadastre.dedans(p)) - Vector2(12, -4)
			c.draw_string_outline(police, ou, p.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
			c.draw_string(police, ou, p.id, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	if _outil in ["tracer", "bornes"]:
		var t := _en_cours()
		var ok := etat.cadastre.refus_trace(etat.monde, t, _sauf(), true, t.size() == _trace.size()) == ""
		var coul := Color.WHITE if ok else Color("ff7058")
		var k := Cadastre.poly(t)
		if not k.is_empty():
			_contour(c, k, coul, 0.2, 2.0, k.size() >= 3)
		for i in k.size():
			var b := _ecran(k[(i + 1) % k.size()])
			c.draw_circle(_ecran(k[i]), 6.0 if i == 0 and _outil == "tracer" and _trace.size() >= 3 else 4.5, Color("f0d040") if i == 0 and _outil == "tracer" else coul)
			if k.size() >= 2 and (i < k.size() - 1 or k.size() >= 3):
				c.draw_string_outline(police, (_ecran(k[i]) + b) * 0.5, "%.1f m" % k[i].distance_to(k[(i + 1) % k.size()]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.7))
				c.draw_string(police, (_ecran(k[i]) + b) * 0.5, "%.1f m" % k[i].distance_to(k[(i + 1) % k.size()]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	elif _outil == "couper" and _trace.size() == 1:
		var a := Vector2(_trace[0][0], _trace[0][1])
		var u := (_monde(_souris) - a).normalized() * 200.0
		c.draw_line(_ecran(a - u), _ecran(a + u), Color.WHITE, 2.0)
	c.draw_circle(_ecran(Vector2(etat.pos.x, etat.pos.z)), 5.0, Color("e8c040"))
