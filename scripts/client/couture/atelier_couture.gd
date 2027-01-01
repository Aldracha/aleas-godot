class_name AtelierCouture
extends CanvasLayer
## L'atelier de couture (1er janvier) : on compose un vêtement (coupe, étoffes, teintures, motifs, bords, ornements) et on le voit
## aussitôt sur un mannequin, ou sur soi. À droite : ce que le patron demande de métier et de fournitures, et ce qu'il vaudra.
## Le dessin se fait ici ; le serveur (p32_couture.gd) revérifie tout quand on coud. Le patron en cours est gardé sur la machine.
## Raccourcis : Ctrl+Z / Ctrl+Y ; glisser : tourner ; molette : approcher ; clic : poser un ornement ; clic droit : en retirer un.

signal ferme

const ONGLETS := [["modeles", "Patrons"], ["coupe", "Coupe"], ["etoffes", "Étoffes"], ["bords", "Bords"], ["orne", "Ornements"]]
const GENRES := [["haut", "Haut ou robe"], ["jupe", "Jupe"], ["pantalon", "Pantalon"]]
const NOMS_ZONES := {"corps": "Corsage", "manches": "Manches", "jupe": "Jupe", "jambes": "Jambes", "mi": "Côté droit", "doublure": "Doublure"}
const BAINS := [{}, {"garance": 2, "m": "alun"}, {"garance": 5, "m": "alun"}, {"garance": 7, "brou": 2, "m": "alun"}, {"cochenille": 6, "m": "alun"}, {"orseille": 4, "m": "alun"}, {"guede": 2, "m": "alun"}, {"guede": 5, "m": "alun"},
	{"guede": 8, "garance": 1, "m": "alun"}, {"guede": 2, "gaude": 3, "m": "alun"}, {"guede": 4, "gaude": 5, "m": "alun"}, {"vertgris": 4, "m": "alun"}, {"gaude": 4, "m": "alun"}, {"gaude": 4, "garance": 2, "m": "alun"}, {"brou": 2, "m": "aucun"}, {"brou": 6, "m": "aucun"}, {"galle": 3, "m": "aucun"}, {"galle": 6, "m": "fer"}]
const OR := Color("e8d090")
const DOUX := Color(1, 1, 1, 0.62)

var etat: EtatClient
var niveau := 0.0
var libre := false
var p := {}
var onglet := "coupe"

var _mannequin: Mannequin
var _gauche: VBoxContainer
var _defile: ScrollContainer
var _droite: VBoxContainer
var _tabs := {}
var _nom: LineEdit
var _dit: Label
var _coudre: Button
var _annuler := []
var _refaire := []
var _derniere := ["", 0]
var _tissu := 0                        # l'étoffe qu'on règle
var _puce := 0                         # sa couleur : 0 le fond, 1 à 3 le motif
var _pinceau := {"o": "bouton", "c": 0, "e": 1.0, "r": 0, "miroir": true}      # l'ornement qu'on pose
var _inventaire := ""
var _attend := ""                      # motif envoyé, avant de coudre
var _fini := false
static var _brouillon := {}


func ouvrir(p_etat: EtatClient, ev: Dictionary) -> void:
	etat = p_etat
	niveau = float(ev.get("niveau", 0.0))
	libre = bool(ev.get("libre", false))
	layer = 21
	MotifsPerso.relire()
	if ev.has("p") and not (ev.p as Dictionary).is_empty():
		p = Patrons.valider(ev.p)
		p.erase("auteur")
	elif not _brouillon.is_empty():
		p = _brouillon.duplicate(true)
	else:
		var d := Patrons.lire(FileAccess.get_file_as_string("user://couture_brouillon.json") if FileAccess.file_exists("user://couture_brouillon.json") else "")
		p = d if not d.is_empty() else Patrons.valider(Donnees.couture.modeles[1])
	_construire()
	var moi := Apparence.decoder(etat.skin if etat else "")
	_mannequin.genes = moi if not moi.is_empty() else Apparence.defaut("f")
	_mannequin.cadrer("tout")
	_mannequin.montrer(p)
	aller(onglet)


# ================================================================ le patron change
## Un changement : f modifie p. cle : les glissements d'un même curseur ne font qu'une étape à annuler.
func changer(f: Callable, cle := "", refaire_panneau := true) -> void:
	var t := Time.get_ticks_msec()
	if cle == "" or _derniere[0] != cle or t - int(_derniere[1]) > 900:
		_annuler.append(p.duplicate(true))
		if _annuler.size() > 120:
			_annuler.pop_front()
	_derniere = [cle, t]
	_refaire.clear()
	f.call()
	_suite(refaire_panneau)


func _suite(refaire_panneau := true) -> void:
	_mannequin.montrer(p)
	_bilan()
	if refaire_panneau:
		_remplir.call_deferred()


func defaire() -> void:
	if not _annuler.is_empty():
		_refaire.append(p.duplicate(true))
		p = _annuler.pop_back()
		_derniere = ["", 0]
		_nom.text = str(p.nom)
		_suite()


func retablir() -> void:
	if not _refaire.is_empty():
		_annuler.append(p.duplicate(true))
		p = _refaire.pop_back()
		_nom.text = str(p.nom)
		_suite()


func prendre(nouveau: Dictionary) -> void:
	var q := Patrons.valider(nouveau)
	if q.is_empty():
		return dire("Ce n'est pas un patron de couture.")
	q.erase("auteur")
	_tissu = 0
	_puce = 0
	changer(func():
		p = q
		_nom.text = str(p.nom))


# ================================================================ l'écran
static func _boite(c: Color, marge := 10.0, bord := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(6)
	s.set_content_margin_all(marge)
	if bord.a > 0.0:
		s.border_color = bord
		s.set_border_width_all(2)
	return s


## L'allure des boutons : ce qui est choisi se voit d'un coup d'œil.
static func _theme() -> Theme:
	var t := Theme.new()
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, _petite(Color("332b25")))
		t.set_stylebox("hover", c, _petite(Color("453a31")))
		t.set_stylebox("pressed", c, _petite(Color("5c4724"), OR))
		t.set_stylebox("hover_pressed", c, _petite(Color("6b5329"), OR))
		t.set_stylebox("disabled", c, _petite(Color("262019")))
		t.set_stylebox("focus", c, StyleBoxEmpty.new())
		t.set_color("font_pressed_color", c, Color("fff1c9"))
		t.set_color("font_hover_pressed_color", c, Color("fff1c9"))
		t.set_color("font_disabled_color", c, Color(1, 1, 1, 0.30))
	return t


static func _petite(c: Color, bord := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := _boite(c, 0, bord)
	s.set_corner_radius_all(5)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	if bord.a > 0.0:
		s.set_border_width_all(1)
	return s


func _construire() -> void:
	var fond := ColorRect.new()
	fond.color = Color("161310")
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + c, 12)
	marge.theme = _theme()
	add_child(marge)
	var col := HBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	marge.add_child(col)
	# ------------------------------ à gauche : les réglages
	var g := PanelContainer.new()
	g.add_theme_stylebox_override("panel", _boite(Color("221d19"), 12))
	g.custom_minimum_size.x = 430
	col.add_child(g)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 8)
	g.add_child(gv)
	var barre := HBoxContainer.new()
	barre.add_theme_constant_override("separation", 4)
	gv.add_child(barre)
	for o in ONGLETS:
		var b := Button.new()
		b.text = o[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(aller.bind(o[0]))
		barre.add_child(b)
		_tabs[o[0]] = b
	_defile = ScrollContainer.new()
	_defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gv.add_child(_defile)
	var dm := MarginContainer.new()
	dm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dm.add_theme_constant_override("margin_right", 10)
	_defile.add_child(dm)
	_gauche = VBoxContainer.new()
	_gauche.add_theme_constant_override("separation", 7)
	dm.add_child(_gauche)
	# ------------------------------ au milieu : le mannequin
	var mv := VBoxContainer.new()
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(mv)
	_mannequin = Mannequin.new()
	_mannequin.touche.connect(_toucher)
	mv.add_child(_mannequin)
	_dit = Label.new()
	_dit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dit.custom_minimum_size.y = 24
	_dit.add_theme_color_override("font_color", OR)
	mv.add_child(_dit)
	var outils := HFlowContainer.new()
	outils.alignment = FlowContainer.ALIGNMENT_CENTER
	mv.add_child(outils)
	for v in [["tout", "En entier"], ["buste", "Buste"], ["bas", "Bas"], ["dos", "Dos"]]:
		_bouton(outils, v[1], _mannequin.cadrer.bind(v[0]))
	outils.add_child(VSeparator.new())
	var qui := OptionButton.new()
	for n in ["Sur moi", "Femme", "Homme", "Femme forte", "Homme fort", "Femme mince", "Homme mince"]:
		qui.add_item(n)
	qui.item_selected.connect(func(i):
		var moi := Apparence.decoder(etat.skin if etat else "")
		var a := Apparence.defaut("f" if i % 2 == 1 else "m")
		a.morpho = [1, 1, 1, 2, 2, 0, 0][i]
		a.cheveux = 11 if i % 2 == 1 else 1
		_mannequin.genes = moi if i == 0 and not moi.is_empty() else a
		_mannequin.montrer(p))
	outils.add_child(qui)
	var avec := OptionButton.new()
	avec.add_item("Porté avec : du simple")
	avec.add_item("Porté avec : rien")
	avec.item_selected.connect(func(i):
		_mannequin.avec = ["chemise", "rien"][i]
		_mannequin.montrer(p))
	outils.add_child(avec)
	# ------------------------------ à droite : le bilan
	var d := PanelContainer.new()
	d.add_theme_stylebox_override("panel", _boite(Color("221d19"), 12))
	d.custom_minimum_size.x = 290
	col.add_child(d)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 7)
	d.add_child(dv)
	_nom = LineEdit.new()
	_nom.max_length = int(Donnees.couture.reglages.nom_max)
	_nom.placeholder_text = "Nom du vêtement"
	_nom.text = str(p.get("nom", ""))
	_nom.text_changed.connect(func(t): p.nom = t)
	dv.add_child(_nom)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dv.add_child(ds)
	_droite = VBoxContainer.new()
	_droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_droite)
	_coudre = Button.new()
	_coudre.text = "Coudre"
	_coudre.custom_minimum_size.y = 42
	_coudre.add_theme_font_size_override("font_size", 18)
	_coudre.pressed.connect(coudre)
	dv.add_child(_coudre)
	var h := HBoxContainer.new()
	dv.add_child(h)
	_bouton(h, "Annuler", defaire, "Ctrl+Z").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bouton(h, "Rétablir", retablir, "Ctrl+Y").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bouton(dv, "Garder ce patron", garder, "Il rejoint « Mes patrons », sur cette machine.")
	_bouton(dv, "Fermer", fermer, "Échap. Ton patron en cours est gardé.")
	_bilan()


func dire(t: String) -> void:
	_dit.text = t
	var tw := create_tween()
	_dit.modulate.a = 1.0
	tw.tween_interval(6.0)
	tw.tween_property(_dit, "modulate:a", 0.0, 1.0)


# ================================================================ petites pièces d'interface
func _bouton(ou: Control, t: String, f: Callable, aide := "") -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = aide
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(f)
	ou.add_child(b)
	return b


func _titre(t: String, ou: Control = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", OR)
	(ou if ou else _gauche).add_child(l)
	return l


func _texte(t: String, ou: Control = null, c := DOUX) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", c)
	(ou if ou else _gauche).add_child(l)
	return l


func _ferme_a(n: Variant) -> bool:
	return niveau < float(n)


## Des choix côte à côte : liste [{id, nom, niveau}] ; ce qu'on ne sait pas encore faire est grisé, avec le niveau qu'il faut.
func _choix(liste: Array, courant: Variant, f: Callable, ou: Control = null) -> void:
	var l := HFlowContainer.new()
	l.add_theme_constant_override("h_separation", 4)
	l.add_theme_constant_override("v_separation", 4)
	(ou if ou else _gauche).add_child(l)
	for c in liste:
		var b := Button.new()
		b.text = str(c.nom)
		b.toggle_mode = true
		b.button_pressed = str(c.id) == str(courant)
		b.add_theme_font_size_override("font_size", 13)
		if _ferme_a(c.get("niveau", 0)):
			b.disabled = not b.button_pressed
			b.text += "  (%d)" % int(c.niveau)
			b.tooltip_text = "Il faut %d en Ouvrage Textile." % int(c.niveau)
		elif c.has("aide"):
			b.tooltip_text = str(c.aide)
		b.pressed.connect(f.bind(c.id))
		l.add_child(b)


func _curseur(nom: String, v: float, mini_: float, maxi_: float, pas: float, f: Callable, gauche := "", droite := "", n := 0.0, ou: Control = null) -> void:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 0)
	(ou if ou else _gauche).add_child(b)
	var h := HBoxContainer.new()
	b.add_child(h)
	var t := Label.new()
	t.text = nom + ("  (%d en Ouvrage Textile)" % int(n) if _ferme_a(n) else "")
	t.add_theme_font_size_override("font_size", 13)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	if gauche != "":
		var s := Label.new()
		s.text = "%s ↔ %s" % [gauche, droite]
		s.add_theme_font_size_override("font_size", 11)
		s.add_theme_color_override("font_color", Color(1, 1, 1, 0.42))
		h.add_child(s)
	var c := HSlider.new()
	c.min_value = mini_
	c.max_value = maxi_
	c.step = pas
	c.value = v
	c.editable = not _ferme_a(n)
	c.custom_minimum_size.y = 20
	c.value_changed.connect(f)
	b.add_child(c)


func _vignette(taille: Vector2, tex: Texture2D, couleurs: Array, rep := Vector2.ONE, etoffe: Texture2D = null) -> TextureRect:
	var r := TextureRect.new()
	r.custom_minimum_size = taille
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture = tex if tex else Etoffes.image("etoffes/lin")
	var m := ShaderMaterial.new()
	m.shader = load(Etoffes.DOSSIER + "vignette.gdshader")
	if tex:
		m.set_shader_parameter("motif", tex)
	if etoffe:
		m.set_shader_parameter("etoffe", etoffe)
		m.set_shader_parameter("trame", 1.0)
	m.set_shader_parameter("rep", rep)
	for k in couleurs.size():
		m.set_shader_parameter(["fond", "m1", "m2", "m3"][k], couleurs[k])
	r.material = m
	return r


## Un bouton qui n'est qu'une image (motif, étoffe, couleur).
func _carre(ou: Control, img: Control, choisi: bool, f: Callable, aide: String, n := 0.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = img.custom_minimum_size + Vector2(8, 8)
	b.tooltip_text = aide + ("\nIl faut %d en Ouvrage Textile." % int(n) if _ferme_a(n) else "")
	for e in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(e, _boite(Color(1, 1, 1, 0.14) if e == "hover" else Color(0, 0, 0, 0.25), 4, OR if choisi else Color(0, 0, 0, 0)))
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.offset_left = 4
	img.offset_top = 4
	img.offset_right = -4
	img.offset_bottom = -4
	b.add_child(img)
	if _ferme_a(n):
		b.disabled = true
		img.modulate = Color(1, 1, 1, 0.28)
	b.pressed.connect(f)
	ou.add_child(b)
	return b


func _couleur_pleine(c: Color, taille := Vector2(30, 24)) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = taille
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _flux(sep := 4) -> HFlowContainer:
	var l := HFlowContainer.new()
	l.add_theme_constant_override("h_separation", sep)
	l.add_theme_constant_override("v_separation", sep)
	_gauche.add_child(l)
	return l


## Le bain de teinture : lire() donne la recette, poser(r) la change.
func _teinturier(matiere: String, lire: Callable, poser: Callable, fils := true) -> void:
	var r: Dictionary = lire.call()
	var D: Dictionary = Donnees.couture
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_gauche.add_child(h)
	h.add_child(_couleur_pleine(Patrons.couleur(matiere, r), Vector2(64, 44)))
	var q := _texte(Patrons.lire_teinture(r), h, Color(1, 1, 1, 0.85))
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tout := _flux(3)
	for b in BAINS:
		var n := 0.0
		for k in b:
			n = maxf(n, float(D.mordants[b.m].get("niveau", 0)) if k == "m" else float(D.colorants[k].get("niveau", 0)))
		_carre(tout, _couleur_pleine(Patrons.couleur(matiere, b), Vector2(24, 20)), b == r, func(): changer(func(): poser.call(b.duplicate())), Patrons.lire_teinture(b).capitalize() if b.is_empty() else Patrons.lire_teinture(b), n)
	var pris := r.keys().filter(func(k): return D.colorants.has(k)).size()
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 2)
	_gauche.add_child(g)
	for k in D.colorants:
		var C: Dictionary = D.colorants[k]
		var l := HBoxContainer.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_constant_override("separation", 4)
		g.add_child(l)
		var pastille := _couleur_pleine(Color(str(C.plein)), Vector2(14, 14))
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(pastille)
		var t := Label.new()
		t.text = str(C.nom)
		t.clip_text = true
		t.add_theme_font_size_override("font_size", 12)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.tooltip_text = "%s : %s.%s" % [C.nom, C.note, " Il faut %d en Ouvrage Textile." % int(C.niveau) if C.has("niveau") else ""]
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		l.add_child(t)
		var n := int(r.get(k, 0))
		var ferme_ := _ferme_a(C.get("niveau", 0)) or (n == 0 and pris >= int(D.reglages.colorants_max))
		for s in [-1, 0, 1]:
			if s == 0:
				var v := Label.new()
				v.text = str(n)
				v.custom_minimum_size.x = 14
				v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_theme_font_size_override("font_size", 13)
				v.modulate.a = 1.0 if n > 0 else 0.35
				l.add_child(v)
				continue
			var b := _bouton(l, "−" if s < 0 else "+", func(): changer(func():
				var x := {} if r.has("fil") else r.duplicate()
				x[k] = clampi(n + s, 0, int(D.reglages.doses_max))
				if int(x[k]) == 0:
					x.erase(k)
				if x.size() == 1 and x.has("m"):
					x = {}
				elif not x.is_empty() and not x.has("m"):
					x.m = "aucun" if C.get("sans_mordant", false) else "alun"
				poser.call(x)))
			b.custom_minimum_size = Vector2(24, 22)
			b.disabled = (s < 0 and n == 0) or (s > 0 and (ferme_ or n >= int(D.reglages.doses_max)))
	if pris > 0:
		_choix(D.mordants.keys().map(func(k): return {"id": k, "nom": D.mordants[k].nom, "niveau": D.mordants[k].get("niveau", 0), "aide": D.mordants[k].note}), r.get("m", "aucun"),
			func(k): changer(func():
				var x := r.duplicate()
				x.m = k
				poser.call(x)))
	if fils:
		var l := HBoxContainer.new()
		_gauche.add_child(l)
		for k in D.fils:
			var b := _bouton(l, "%s%s" % [D.fils[k].nom, "  (%d)" % int(D.fils[k].niveau) if _ferme_a(D.fils[k].niveau) else ""], func(): changer(func(): poser.call({"fil": k})))
			b.toggle_mode = true
			b.button_pressed = r.get("fil", "") == k
			b.disabled = _ferme_a(D.fils[k].niveau)


# ================================================================ les onglets
func aller(quoi: String) -> void:
	onglet = quoi
	for k in _tabs:
		_tabs[k].set_pressed_no_signal(k == quoi)
	_defile.scroll_vertical = 0
	_remplir()


func _remplir() -> void:
	var ou := _defile.scroll_vertical
	for c in _gauche.get_children():
		_gauche.remove_child(c)
		c.queue_free()
	match onglet:
		"modeles": _page_modeles()
		"coupe": _page_coupe()
		"etoffes": _page_etoffes()
		"bords": _page_bords()
		"orne": _page_orne()
	_defile.set_deferred("scroll_vertical", ou)


func _page_modeles() -> void:
	_titre("Partir d'un patron du métier")
	for m in Donnees.couture.modeles:
		var q := Patrons.valider(m)
		var e := Patrons.exigences(q)
		var n: float = e[0][0] if not e.is_empty() else 0.0
		var b := _bouton(_gauche, "%s%s" % [q.nom, "   (%d)" % int(n) if _ferme_a(n) else ""], prendre.bind(q))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = "Tu peux le prendre pour base ; pour le coudre tel quel, il faut %d en Ouvrage Textile." % int(n) if _ferme_a(n) else ""
	_bouton(_gauche, "Au hasard, dans ce que je sais faire", func(): prendre(au_hasard(niveau)))
	_gauche.add_child(HSeparator.new())
	_titre("Mes patrons")
	var l := mes_patrons()
	if l.is_empty():
		_texte("« Garder ce patron » (à droite) le range ici.")
	for i in l.size():
		var h := HBoxContainer.new()
		_gauche.add_child(h)
		var b := _bouton(h, Patrons.nom(l[i]), prendre.bind(l[i]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bouton(h, "Oublier", func():
			l.remove_at(i)
			_ecrire_patrons(l)
			_remplir())
	_gauche.add_child(HSeparator.new())
	_titre("Partager")
	_texte("Un patron tient dans un texte : copie-le, envoie-le à un ami, il le colle chez lui.")
	var h := HBoxContainer.new()
	_gauche.add_child(h)
	_bouton(h, "Copier ce patron", func():
		DisplayServer.clipboard_set(JSON.stringify(Patrons.valider(p)))
		dire("Patron copié : colle-le où tu veux."))
	_bouton(h, "Coller un patron", func(): prendre(Patrons.lire(DisplayServer.clipboard_get())))


static func mes_patrons() -> Array:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://mes_patrons.json")) if FileAccess.file_exists("user://mes_patrons.json") else []
	return (v as Array).map(func(x): return Patrons.valider(x)).filter(func(x): return not x.is_empty()) if typeof(v) == TYPE_ARRAY else []


static func _ecrire_patrons(l: Array) -> void:
	var f := FileAccess.open("user://mes_patrons.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(l))


func garder() -> void:
	var l := mes_patrons()
	var q := Patrons.valider(p)
	q.nom = Patrons.nom(q)
	l.push_front(q)
	_ecrire_patrons(l.slice(0, int(Donnees.couture.reglages.modeles_gardes_max)))
	dire("« %s » est rangé dans Mes patrons." % q.nom)
	if onglet == "modeles":
		_remplir()


## Un vêtement tiré au sort, dans ce que ce niveau permet.
static func au_hasard(n: float) -> Dictionary:
	var D: Dictionary = Donnees.couture
	var permis := func(d: Dictionary) -> Array: return d.keys().filter(func(k): return float(d[k].get("niveau", 0)) <= n)
	var q := {"genre": ["haut", "haut", "jupe", "pantalon"].pick_random(), "f": {}, "tissus": [], "zones": {}, "bords": {}, "orne": []}
	var C := Patrons.cles(q.genre)
	for k in C:
		if C[k].genre == "liste":
			q.f[k] = (C[k].choix as Array).filter(func(c): return float(c.niveau) <= n).pick_random().id
		elif float(C[k].get("niveau", 0)) <= n:
			q.f[k] = clampf(randfn(float(C[k].defaut), 0.25 * (float(C[k].max) - float(C[k].min))), C[k].min, C[k].max)
	if q.f.get("fente", "") != "aucune" and randf() < 0.7:
		q.f.fente = "aucune"
	if randf() < 0.8:
		q.f.traine = 0.0
	var bains := BAINS.filter(func(b): return b.keys().all(func(k): return float(D.mordants[b.m].get("niveau", 0)) <= n if k == "m" else float(D.colorants[k].get("niveau", 0)) <= n))
	for i in 2:
		var t := {"m": permis.call(D.matieres).filter(func(k): return k != "fourrure").pick_random(), "c": bains.pick_random()}
		if randf() < 0.45:
			t.motif = {"id": permis.call(D.motifs).pick_random(), "t": randf_range(0.6, 1.3), "c": [bains.pick_random(), bains.pick_random(), bains.pick_random()]}
		q.tissus.append(t)
	if q.genre == "haut":
		q.zones = {"corps": 0, "manches": [0, 0, 1].pick_random(), "jupe": [0, 0, 1].pick_random()}
	var bords: Array = permis.call(D.bords).filter(func(k): return k != "aucun")
	for l in D.lieux[q.genre]:
		if randf() < 0.45 and not bords.is_empty():
			var g: String = bords.pick_random()
			q.bords[l] = {"g": g, "l": randf_range(0.15, 0.6), "t": 1, "motif": permis.call(D.galons).pick_random(), "n": randi_range(1, 3), "c": [bains.pick_random(), bains.pick_random(), bains.pick_random()]}
	return Patrons.valider(q)


func _page_coupe() -> void:
	_choix(GENRES.map(func(g): return {"id": g[0], "nom": g[1]}), p.genre, func(g): changer(func():
		var q := p.duplicate(true)
		q.genre = g
		q.nom = ""
		p = Patrons.valider(q)
		_nom.text = ""))
	var F := Patrons.forme(p)
	for g in Donnees.couture.formes[p.genre].groupes:
		_gauche.add_child(HSeparator.new())
		_titre(str(g.nom))
		for k in g.cles:
			var c: Dictionary = g.cles[k]
			if (k in ["m_ampl", "manche"] and p.genre == "haut" and float(F.m_long) < 0.02) or (k == "creux" and int(F.plis) == 0) or (k == "p_ampl" and str(F.coupe) == "ajuste"):
				continue
			if c.genre == "liste":
				if str(c.nom) != "Forme":
					_texte(str(c.nom), null, Color(1, 1, 1, 0.9))
				_choix(c.choix, F[k], func(v): changer(func(): p.f[k] = v))
			else:
				var charniere: bool = k in ["m_long", "plis"]           # d'autres réglages en dépendent
				_curseur(str(c.nom), float(F[k]), float(c.min), float(c.max), float(c.pas), func(v):
					var avant := float(Patrons.forme(p)[k])
					changer(func(): p.f[k] = v, "f_" + k, false)
					if charniere and (avant < 0.02) != (v < 0.02):
						_remplir.call_deferred(), str(c.gauche), str(c.droite), float(c.get("niveau", 0)))


func _couleurs_de(t: Dictionary) -> Array:
	var l := [Patrons.couleur(str(t.m), t.c)]
	for c in t.get("motif", {}).get("c", []):
		l.append(Patrons.couleur(str(t.m), c))
	return l


func _page_etoffes() -> void:
	var D: Dictionary = Donnees.couture
	_tissu = clampi(_tissu, 0, p.tissus.size() - 1)
	_titre("Mes étoffes")
	var l := _flux(6)
	for i in p.tissus.size():
		var t: Dictionary = p.tissus[i]
		var tex: Texture2D = null
		if t.has("motif"):
			tex = Etoffes.image(str(t.motif.id) if str(t.motif.id).begins_with("p:") else "motifs/" + str(t.motif.id))
		_carre(l, _vignette(Vector2(84, 56), tex, _couleurs_de(t), Vector2(3, 2) if tex else Vector2.ONE, Etoffes.image("etoffes/" + str(t.m))), i == _tissu, func():
			_tissu = i
			_puce = 0
			_remplir(), "Étoffe %d : %s" % [i + 1, D.matieres[t.m].nom])
	if p.tissus.size() < int(D.reglages.tissus_max):
		_bouton(l, "+ une autre", func(): changer(func():
			p.tissus.append({"m": "toile", "c": {}})
			_tissu = p.tissus.size() - 1
			_puce = 0)).custom_minimum_size = Vector2(84, 64)
	if p.tissus.size() > 1:
		_bouton(l, "Retirer\ncelle-ci", func(): changer(func():
			p.tissus.remove_at(_tissu)
			for z in p.zones:
				if int(p.zones[z]) >= _tissu:
					p.zones[z] = int(p.zones[z]) - 1 if int(p.zones[z]) > _tissu or z in ["mi", "doublure"] and int(p.zones[z]) > _tissu else (-1 if z in ["mi", "doublure"] else 0)
			for b in p.bords:
				p.bords[b].t = clampi(int(p.bords[b].t) - (1 if int(p.bords[b].t) > _tissu else 0), 0, p.tissus.size() - 1)
			_tissu = 0))
	var t: Dictionary = p.tissus[_tissu]
	# ------------------------------ où elle va
	_texte("Où vont-elles ? Chaque partie prend le numéro d'une étoffe.")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	_gauche.add_child(g)
	for z in Patrons.ZONES[p.genre] + ["mi", "doublure"]:
		var n := Label.new()
		n.text = NOMS_ZONES[z]
		n.add_theme_font_size_override("font_size", 13)
		n.tooltip_text = {"mi": "Mi-parti : la moitié droite du vêtement dans une autre étoffe.", "doublure": "Ce qu'on voit à l'envers, dans les manches et sous la jupe. Plus chaud."}.get(z, "")
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		g.add_child(n)
		var h := HBoxContainer.new()
		g.add_child(h)
		var ici := Patrons.zone(p, z)
		for k in range(-1 if z in ["mi", "doublure"] else 0, p.tissus.size()):
			var b := _bouton(h, "comme l'autre" if k < 0 and z == "mi" else "aucune" if k < 0 else str(k + 1), func(): changer(func(): p.zones[z] = k))
			b.toggle_mode = true
			b.button_pressed = k == ici
			b.disabled = k >= 0 and _ferme_a({"mi": 10, "doublure": 15}.get(z, 0))
	# ------------------------------ la matière
	_gauche.add_child(HSeparator.new())
	_titre("Étoffe %d" % (_tissu + 1))
	_choix(D.matieres.keys().map(func(k): return {"id": k, "nom": D.matieres[k].nom, "niveau": D.matieres[k].niveau}), t.m, func(k): changer(func(): t.m = k))
	# ------------------------------ les couleurs
	var noms := ["Fond"]
	if t.has("motif"):
		for k in (t.motif.c as Array).size():
			noms.append("Motif %d" % (k + 1))
	_puce = clampi(_puce, 0, noms.size() - 1)
	var cs := _couleurs_de(t)
	var lc := _flux(6)
	for k in noms.size():
		var v := VBoxContainer.new()
		lc.add_child(v)
		_carre(v, _couleur_pleine(cs[k], Vector2(54, 26)), k == _puce, func():
			_puce = k
			_remplir(), "Teindre : " + noms[k])
		var e := _texte(noms[k], v)
		e.autowrap_mode = TextServer.AUTOWRAP_OFF
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_teinturier(str(t.m), func(): return t.c if _puce == 0 else t.motif.c[_puce - 1], func(r):
		if _puce == 0:
			t.c = r
		else:
			t.motif.c[_puce - 1] = r, _puce > 0)
	# ------------------------------ le motif
	_gauche.add_child(HSeparator.new())
	_titre("Motif")
	var lm := _flux(4)
	_carre(lm, _couleur_pleine(cs[0], Vector2(46, 46)), not t.has("motif"), func(): changer(func():
		t.erase("motif")
		_puce = 0), "Uni")
	for k in D.motifs:
		_vig_motif(lm, t, cs, k)
	if t.has("motif"):
		_curseur("Taille du motif", float(t.motif.t), 0.3, 3.0, 0.05, func(v): changer(func(): t.motif.t = v, "mt", false), "petit", "grand")
		_curseur("Sens", float(t.motif.rot), 0, 180, 5, func(v): changer(func(): t.motif.rot = v, "mr", false), "droit", "de travers")
	_titre("Mes motifs")
	var lp := _flux(4)
	for k in MotifsPerso.liste:
		_vig_motif(lp, t, cs, k)
	_texte("Dépose une image (PNG, JPG…) dans le dossier : on y prend le fond et jusqu'à trois couleurs, que tu teindras ensuite. Mieux vaut un dessin simple, qui se répète bord à bord.")
	for f in MotifsPerso.erreurs:
		_texte("%s : %s" % [f, MotifsPerso.erreurs[f]], null, Color("f0a080"))
	var h := HBoxContainer.new()
	_gauche.add_child(h)
	if not OS.has_feature("web"):
		_bouton(h, "Ouvrir le dossier", MotifsPerso.montrer_dossier)
	_bouton(h, "Relire le dossier", func():
		MotifsPerso.relire()
		_remplir())


func _vig_motif(ou: Control, t: Dictionary, cs: Array, k: String) -> void:
	var m := Patrons.motif(k)
	var tex := Etoffes.image(k if k.begins_with("p:") else "motifs/" + k)
	var l := [cs[0]]
	for i in 3:
		l.append(cs[i + 1] if i + 1 < cs.size() else [Color("ecd9a0") if (cs[0] as Color).v < 0.72 else Color("6b4a35"), Color("f3eee2"), Color("54708f")][i])
	_carre(ou, _vignette(Vector2(46, 46), tex, l), t.get("motif", {}).get("id", "") == k, func(): changer(func():
		var c: Array = t.get("motif", {}).get("c", [])
		var depart := [{"gaude": 2, "m": "alun"}, {}, {"guede": 4, "m": "alun"}] if Patrons.couleur(str(t.m), t.c).v < 0.72 else [{"brou": 4, "m": "aucun"}, {"garance": 4, "m": "alun"}, {"guede": 4, "m": "alun"}]
		var n := []
		for i in int(m.couleurs):
			n.append(c[i] if i < c.size() else depart[i])
		t.motif = {"id": k, "t": float(t.get("motif", {}).get("t", 1.0)), "rot": int(t.get("motif", {}).get("rot", 0)), "c": n}), str(m.nom), float(m.niveau))


func _page_bords() -> void:
	var D: Dictionary = Donnees.couture
	for lieu in D.lieux[p.genre]:
		_titre(str(D.lieux[p.genre][lieu]))
		var b: Dictionary = p.bords.get(lieu, {})
		_choix(D.bords.keys().filter(func(k): return not D.bords[k].has("ou") or lieu in D.bords[k].ou).map(func(k): return {"id": k, "nom": D.bords[k].nom, "niveau": D.bords[k].niveau}), b.get("g", "aucun"), func(k): changer(func():
			if k == "aucun":
				p.bords.erase(lieu)
				return
			var n := b.duplicate(true)
			n.merge({"l": 0.4, "t": mini(1, p.tissus.size() - 1), "n": 1, "motif": "uni" if _ferme_a(D.galons.lisere.niveau) else "lisere", "c": [{"garance": 5, "m": "alun"}, {}, {"guede": 5, "m": "alun"}]})
			n.g = k
			if k == "dentelle":
				n.c = [{}]
			p.bords[lieu] = n
			p = Patrons.valider(p)))
		if b.is_empty():
			_gauche.add_child(HSeparator.new())
			continue
		_curseur("Largeur", float(b.l), 0, 1, 0.01, func(v): changer(func(): p.bords[lieu].l = v, "bl" + lieu, false), "fin", "large")
		if b.g != "dentelle" and p.tissus.size() > 1:
			_texte("Dans quelle étoffe ?")
			_choix(range(p.tissus.size()).map(func(k): return {"id": k, "nom": "%d · %s" % [k + 1, D.matieres[p.tissus[k].m].nom]}), int(b.t), func(k): changer(func(): p.bords[lieu].t = k))
		if b.g == "galon":
			var l := _flux(4)
			var tt: Dictionary = p.tissus[int(b.t)]
			for k in D.galons:
				var cs := [Patrons.couleur(str(tt.m), tt.c)]
				for c in b.c:
					cs.append(Patrons.couleur("soie", c))
				_carre(l, _vignette(Vector2(112, 26), Etoffes.image("motifs/galon_" + k) if k != "uni" else null, cs.slice(0, 4) if k != "uni" else cs.slice(0, 1)), b.motif == k, func(): changer(func():
					var n: Dictionary = p.bords[lieu]
					n.motif = k
					while (n.c as Array).size() < int(D.galons[k].couleurs):
						n.c.append([{"garance": 5, "m": "alun"}, {}, {"guede": 5, "m": "alun"}][n.c.size()])
					n.c = (n.c as Array).slice(0, int(D.galons[k].couleurs))), str(D.galons[k].nom), float(D.galons[k].niveau))
			if int(D.galons[b.motif].couleurs) > 0:
				_bain_de(lieu, b, "soie")
		elif b.g == "dentelle":
			_choix(range(3).map(func(k): return {"id": k + 1, "nom": D.dentelles[k]}), int(b.n), func(k): changer(func(): p.bords[lieu].n = k))
			_bain_de(lieu, b, "lin")
		_gauche.add_child(HSeparator.new())


var _puces_bord := {}

func _bain_de(lieu: String, b: Dictionary, matiere: String) -> void:
	var k := clampi(int(_puces_bord.get(lieu, 0)), 0, (b.c as Array).size() - 1)
	if (b.c as Array).size() > 1:
		var l := _flux(6)
		for i in (b.c as Array).size():
			_carre(l, _couleur_pleine(Patrons.couleur(matiere, b.c[i]), Vector2(54, 20)), i == k, func():
				_puces_bord[lieu] = i
				_remplir(), "Couleur %d" % (i + 1))
	_teinturier(matiere, func(): return b.c[k], func(r): p.bords[lieu].c[k] = r)


func _page_orne() -> void:
	var D: Dictionary = Donnees.couture
	_titre("Ornement à poser")
	_texte("Choisis, puis clique sur le vêtement. Clic droit sur un ornement : le retirer.")
	_choix(D.ornements.keys().map(func(k): return {"id": k, "nom": D.ornements[k].nom, "niveau": D.ornements[k].niveau}), _pinceau.o, func(k):
		_pinceau.o = k
		_pinceau.c = {"garance": 5, "m": "alun"} if typeof(D.ornements[k].couleurs) == TYPE_STRING else 0
		_remplir())
	var O: Dictionary = D.ornements[_pinceau.o]
	if typeof(O.couleurs) == TYPE_STRING:
		_teinturier("soie", func(): return _pinceau.c, func(r): _pinceau.c = r)
	else:
		var l := _flux(4)
		for i in (O.couleurs as Array).size():
			_carre(l, _couleur_pleine(Color(str(O.couleurs[i][1])), Vector2(40, 22)), i == int(_pinceau.c), func():
				_pinceau.c = i
				_remplir(), str(O.couleurs[i][0]))
	_curseur("Taille", float(_pinceau.e), 0.5, 2.5, 0.05, func(v): _pinceau.e = v, "petit", "gros")
	_curseur("Inclinaison", float(_pinceau.r), -180, 180, 5, func(v): _pinceau.r = v)
	var mi := CheckBox.new()
	mi.text = "De l'autre côté aussi, en miroir"
	mi.button_pressed = _pinceau.miroir
	mi.add_theme_font_size_override("font_size", 13)
	mi.toggled.connect(func(v): _pinceau.miroir = v)
	_gauche.add_child(mi)
	_texte("Ou d'un coup, tout le long d'un bord :")
	var h := _flux(4)
	for lieu in D.lieux[p.genre]:
		_bouton(h, str(D.lieux[p.genre][lieu]), func(): changer(func():
			p.orne.append({"o": _pinceau.o, "c": _copie(_pinceau.c), "e": _pinceau.e, "bord": lieu, "pas": maxf(0.02, float(O.taille) * float(_pinceau.e) * 3.2)})
			p = Patrons.valider(p)))
	_bouton(h, "Une rangée devant", func(): changer(func():
		p.orne.append({"o": _pinceau.o, "c": _copie(_pinceau.c), "e": _pinceau.e, "z": Patrons.ZONES[p.genre][-1] if p.genre != "haut" else "corps", "ligne": 7, "a": 0.0})
		p = Patrons.valider(p)))
	_gauche.add_child(HSeparator.new())
	var maxi_: int = int(D.reglages.orne_max[Patrons.rang(niveau)])
	_titre("Sur le vêtement (%d / %d)" % [p.orne.size(), maxi_])
	if p.orne.is_empty():
		_texte("Rien pour l'instant.")
	for i in p.orne.size():
		var o: Dictionary = p.orne[i]
		var b := HBoxContainer.new()
		_gauche.add_child(b)
		var t := Label.new()
		t.text = "%s%s" % [D.ornements[o.o].nom, " × %d, %s" % [Patrons.combien(p, o), str(D.lieux[p.genre][o.bord]).to_lower()] if o.has("bord") else " × %d, en rangée" % int(o.ligne) if o.has("ligne") else ""]
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		t.add_theme_font_size_override("font_size", 13)
		b.add_child(t)
		if o.has("bord"):
			_bouton(b, "serrer", func(): changer(func(): p.orne[i].pas = maxf(0.012, float(o.pas) * 0.8)))
			_bouton(b, "écarter", func(): changer(func(): p.orne[i].pas = minf(0.25, float(o.pas) * 1.25)))
		elif o.has("ligne"):
			_bouton(b, "−", func(): changer(func(): p.orne[i].ligne = maxi(2, int(o.ligne) - 1)))
			_bouton(b, "+", func(): changer(func(): p.orne[i].ligne = mini(30, int(o.ligne) + 1)))
		_bouton(b, "retirer", func(): changer(func(): p.orne.remove_at(i)))
	if p.genre != "haut":
		return
	_gauche.add_child(HSeparator.new())
	_titre("Emblème sur la poitrine")
	var le := _flux(4)
	var em: Dictionary = p.get("embleme", {})
	var fond: Color = _couleurs_de(p.tissus[maxi(0, Patrons.zone(p, "corps"))])[0]
	_carre(le, _couleur_pleine(fond, Vector2(46, 46)), em.is_empty(), func(): changer(func(): p.erase("embleme")), "Aucun")
	for k in D.emblemes:
		var cs := [fond]
		for c in em.get("c", [{"gaude": 4, "m": "alun"}, {}, {"guede": 5, "m": "alun"}]):
			cs.append(Patrons.couleur("laine", c))
		_carre(le, _vignette(Vector2(46, 46), Etoffes.image("motifs/embleme_" + k), cs), em.get("id", "") == k, func(): changer(func():
			p.embleme = {"id": k, "e": em.get("e", 0.16), "h": em.get("h", 0.45), "c": em.get("c", [{"gaude": 4, "m": "alun"}, {}, {"guede": 5, "m": "alun"}])}), str(D.emblemes[k].nom), float(D.emblemes[k].niveau))
	if em.is_empty():
		return
	_curseur("Taille", float(em.e), 0.05, 0.32, 0.01, func(v): changer(func(): p.embleme.e = v, "ee", false), "petit", "grand")
	_curseur("Hauteur", float(em.h), 0.1, 0.9, 0.01, func(v): changer(func(): p.embleme.h = v, "eh", false), "haut", "bas")
	var k := clampi(int(_puces_bord.get("embleme", 0)), 0, 2)
	var lc := _flux(6)
	for i in 3:
		_carre(lc, _couleur_pleine(Patrons.couleur("laine", em.c[i]), Vector2(54, 20)), i == k, func():
			_puces_bord.embleme = i
			_remplir(), "Couleur %d" % (i + 1))
	_teinturier("laine", func(): return em.c[k], func(r): p.embleme.c[k] = r)


static func _copie(v: Variant) -> Variant:
	return v.duplicate() if typeof(v) == TYPE_DICTIONARY else v


## Un clic sur le mannequin.
func _toucher(ou: Dictionary, retirer: bool) -> void:
	if onglet != "orne":
		return
	if retirer:
		var mieux := 0.22
		var lequel := -1
		for i in p.orne.size():
			var o: Dictionary = p.orne[i]
			if not o.has("h") or o.z != ou.z or int(o.get("k", 1)) != int(ou.k):
				continue
			var d := Vector2(angle_difference(float(o.a), float(ou.a)), (float(o.h) - float(ou.h)) * 2.5).length()
			if d < mieux:
				mieux = d
				lequel = i
		if lequel >= 0:
			changer(func(): p.orne.remove_at(lequel))
		return
	var maxi_: int = int(Donnees.couture.reglages.orne_max[Patrons.rang(niveau)])
	if p.orne.size() >= maxi_:
		return dire("Ton métier permet %d ornements ou lignes d'ornements par vêtement." % maxi_)
	changer(func():
		var o := {"o": _pinceau.o, "c": _copie(_pinceau.c), "e": _pinceau.e, "z": ou.z, "a": ou.a, "h": ou.h, "k": ou.k, "r": _pinceau.r}
		p.orne.append(o)
		var pair: bool = ou.z in ["manches", "jambes"]
		if _pinceau.miroir and p.orne.size() < maxi_ and (pair or absf(float(ou.a)) > 0.12 and absf(float(ou.a)) < PI - 0.12):
			var m := o.duplicate(true)
			if pair:
				m.k = -int(ou.k)
			else:
				m.a = -float(ou.a)
			m.r = -int(_pinceau.r)
			p.orne.append(m)
		p = Patrons.valider(p))


# ================================================================ le bilan
func _process(_d: float) -> void:
	if etat and not libre:
		var s := str(etat.inventaire.hash())
		if s != _inventaire:
			_inventaire = s
			_bilan()


func _bilan() -> void:
	if _droite == null:
		return
	for c in _droite.get_children():
		_droite.remove_child(c)
		c.queue_free()
	var q := Patrons.valider(p)
	var N := Patrons.notes(q)
	_titre("Ce que ça vaudra", _droite)
	_texte("%s · prestance %d" % [N.titre, int(N.prestance)], _droite, Color.WHITE).add_theme_font_size_override("font_size", 16)
	var barre := ProgressBar.new()
	barre.value = float(N.prestance)
	barre.show_percentage = false
	barre.custom_minimum_size.y = 8
	_droite.add_child(barre)
	_texte("Chaleur +%d °C · solidité %d · %s kg" % [roundi(float(N.chaleur)), int(N.durabilite), ("%.1f" % float(N.poids)).replace(".", ",")], _droite, Color(1, 1, 1, 0.85))
	_titre("Métier", _droite)
	var D: Dictionary = Donnees.couture
	_texte("%s (Ouvrage Textile %d)" % [D.niveaux[Patrons.rang(niveau)].nom, int(niveau)] + (" · essai libre" if libre else ""), _droite, Color(1, 1, 1, 0.85))
	var trop := Patrons.exigences(q).filter(func(e): return e[0] > niveau)
	var vus := {}
	for e in trop:
		if not vus.has(e[1]) and vus.size() < 6:
			vus[e[1]] = true
			_texte("✗ %s : il faut %d" % [e[1], int(e[0])], _droite, Color("f0a080"))
	_titre("Fournitures", _droite)
	var C := Patrons.cout(q)
	var manque := false
	for o in C:
		var a := int(etat.inventaire.get(o, 0)) if etat else 0
		var ok: bool = libre or a >= int(C[o])
		manque = manque or not ok
		_texte("%s %s   %s" % ["✓" if ok else "✗", Donnees.nom_objet(o), str(int(C[o])) if libre else "%d / %d" % [a, int(C[o])]], _droite, Color("b8e0a0") if ok else Color("f0a080"))
	_coudre.disabled = not trop.is_empty() or manque or _attend != ""
	_coudre.tooltip_text = "Il te manque du métier." if not trop.is_empty() else "Il te manque des fournitures." if manque else ""


# ================================================================ coudre
func coudre() -> void:
	var q := Patrons.valider(p)
	if etat == null or q.is_empty():
		return
	for t in q.tissus:                                     # un motif à soi part d'abord
		var m := str(t.get("motif", {}).get("id", ""))
		if m.begins_with("p:") and _attend != m and MotifsPerso.liste.has(m):
			_attend = m
			_bilan()
			var l: Dictionary = MotifsPerso.liste[m]
			Reseau.action_ext("cou_motif_mettre", [{"nom": l.nom, "n": l.n, "s": l.s, "d": l.d}])
			return
	Reseau.action_ext("cou_coudre", [JSON.stringify(q)])


func evenement(ev: Dictionary) -> void:
	match str(ev.t):
		"motif_range":
			if _attend == str(ev.id):
				Reseau.action_ext("cou_coudre", [JSON.stringify(Patrons.valider(p))])
				_attend = ""
				_bilan()
		"couture_faite":
			niveau = float(ev.niveau)
			dire("Cousu : %s, qualité %s. C'est dans ton sac." % [str(ev.nom), Donnees.nom_qualite(str(ev.q)).to_lower()])
			_bilan()
		"refus":
			_attend = ""
			dire(str(ev.get("texte", "")))
			_bilan()


func fermer() -> void:
	if _fini:
		return
	_fini = true
	_brouillon = Patrons.valider(p)
	var f := FileAccess.open("user://couture_brouillon.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_brouillon))
	ferme.emit()
	queue_free()


func _input(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	if _nom and _nom.has_focus():
		if e.pressed and e.keycode in [KEY_ESCAPE, KEY_ENTER]:
			_nom.release_focus()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if not e.pressed:
		return
	if e.keycode == KEY_ESCAPE:
		fermer()
	elif e.ctrl_pressed and e.keycode == KEY_Z:
		if e.shift_pressed:
			retablir()
		else:
			defaire()
	elif e.ctrl_pressed and e.keycode == KEY_Y:
		retablir()
