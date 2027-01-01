class_name PanneauSac
extends PanelContainer
## Inventaire (touche Tab) : ce qu'on porte, rangé là où c'est rangé (ceinture, poches, sac au dos, à bout de bras), avec
## la place prise dans chaque contenant. En haut, une barre partagée montre ce qui pèse. Un clic sur un objet ouvre sa
## fiche, à droite, avec ce qu'on peut en faire. La répartition vient de Charge.ranger.

const GENRES := [["Ressource", "Matériaux", "9a7648"], ["Outil", "Outils et armes", "7f8c98"], ["Alimentation", "Nourriture", "7fae52"],
	["Vêtement", "Vêtements", "9a6a9c"], ["Meuble", "Meubles", "b0713c"], ["", "Divers", "8a8478"]]

var hud: Hud
var etat: EtatClient
var choix := {}                    # {o} ou {u}
var _titre: Label
var _barre: HBoxContainer
var _legende: HFlowContainer
var _contenants: VBoxContainer
var _fiche: VBoxContainer


func _init(p_hud: Hud) -> void:
	hud = p_hud
	etat = p_hud.etat


static func genre(o: String) -> int:
	var t := str(Donnees.objets.get(o, {}).get("type", ""))
	match t:
		"Arme", "Munition":
			t = "Outil"
		"Armure":
			t = "Vêtement"
		"Graine":
			t = "Ressource"
	for k in GENRES.size():
		if GENRES[k][0] == t:
			return k
	return GENRES.size() - 1


func _ready() -> void:
	custom_minimum_size = Vector2(1060, 600)
	size = custom_minimum_size
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.085, 0.075, 0.97)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	st.border_color = Color("6b5636")
	st.set_border_width_all(1)
	add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	_titre = Label.new()
	_titre.add_theme_font_size_override("font_size", 20)
	_titre.modulate = Color("e8d090")
	v.add_child(_titre)
	_barre = HBoxContainer.new()
	_barre.add_theme_constant_override("separation", 1)
	_barre.custom_minimum_size.y = 18
	v.add_child(_barre)
	_legende = HFlowContainer.new()
	_legende.add_theme_constant_override("h_separation", 14)
	v.add_child(_legende)
	var corps := HBoxContainer.new()
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override("separation", 12)
	v.add_child(corps)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_child(sc)
	_contenants = VBoxContainer.new()
	_contenants.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_contenants.add_theme_constant_override("separation", 8)
	sc.add_child(_contenants)
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _fond(Color(1, 1, 1, 0.045), 12))
	cadre.custom_minimum_size.x = 280
	corps.add_child(cadre)
	_fiche = VBoxContainer.new()
	_fiche.add_theme_constant_override("separation", 6)
	cadre.add_child(_fiche)
	v.add_child(_texte("Clic : voir un objet · F : artisanat · B : bâtir · K : s'équiper · Tab ou Échap : fermer", 12, Color(1, 1, 1, 0.55)))


func _fond(c: Color, marge := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(5)
	s.set_content_margin_all(marge)
	return s


func _texte(t: String, taille := 13, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taille)
	l.modulate = c
	return l


static func _kg(v: float) -> String:
	return ("%s kg" % str(snappedf(v, 0.1 if v >= 1.0 else 0.01))).replace(".", ",")


func ouvrir() -> void:
	visible = true
	rafraichir()


func fermer() -> void:
	visible = false


func rafraichir() -> void:
	if not visible:
		return
	_titre.text = "Inventaire — %s" % Donnees.monnaie(etat.bourse)
	var rangs := Charge.ranger(etat.inventaire, etat.equipement, etat.capacite)
	_repartition(rangs)
	for c in _contenants.get_children():
		c.queue_free()
	var vu := false
	for r in rangs:
		_contenant(r)
		for x in r.objets:
			vu = vu or _est_choisi(x)
	if not vu:
		choix = {}
		for r in rangs:
			if choix.is_empty() and not r.objets.is_empty():
				choix = _cle(r.objets[0])
	_remplir_fiche()


static func _cle(x: Dictionary) -> Dictionary:
	return {"u": int(x.e.u)} if x.has("e") else {"o": x.o}


func _est_choisi(x: Dictionary) -> bool:
	return not choix.is_empty() and _cle(x) == choix


## Ce qui pèse : une part de barre par genre d'objets, sur la capacité totale.
func _repartition(rangs: Array) -> void:
	for c in _barre.get_children() + _legende.get_children():
		c.queue_free()
	var parts := []
	parts.resize(GENRES.size())
	parts.fill(0.0)
	var total := 0.0
	for r in rangs:
		if r.get("sans_poids", false):
			continue
		for x in r.objets:
			parts[genre(x.o)] += float(x.kg)
			total += float(x.kg)
	for k in GENRES.size():
		if parts[k] <= 0.0:
			continue
		var c := ColorRect.new()
		c.color = Color(GENRES[k][2])
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = parts[k]
		c.tooltip_text = "%s : %s" % [GENRES[k][1], _kg(parts[k])]
		_barre.add_child(c)
		_legende.add_child(_texte("■ %s %s" % [GENRES[k][1], _kg(parts[k])], 13, Color(GENRES[k][2]).lightened(0.25)))
	var libre := etat.capacite - total
	if libre > 0.0:
		var vide := ColorRect.new()
		vide.color = Color(1, 1, 1, 0.08)
		vide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vide.size_flags_stretch_ratio = libre
		_barre.add_child(vide)
	_legende.add_child(_texte(hud.texte_charge(), 13, Color(1, 1, 1, 0.8) if libre >= 0.0 else Color("ffb080")))


func _contenant(r: Dictionary) -> void:
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", _fond(Color(0.36, 0.16, 0.08, 0.35) if r.get("trop", false) else Color(1, 1, 1, 0.04), 8))
	_contenants.add_child(cadre)
	var v := VBoxContainer.new()
	cadre.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var nom := _texte(r.nom, 15, Color("f0c0a0") if r.get("trop", false) else Color("e8d8b0"))
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nom)
	if r.get("sans_poids", false):
		h.add_child(_texte("%d / %d outils accrochés — ils ne pèsent pas" % [r.objets.size(), int(r.places)], 12, Color(1, 1, 1, 0.6)))
	elif r.get("trop", false):
		h.add_child(_texte("%s de trop : tu ralentis" % _kg(r.kg), 12, Color("ffb080")))
	else:
		var b := ProgressBar.new()
		b.max_value = maxf(0.1, float(r.capacite))
		b.value = float(r.kg)
		b.show_percentage = false
		b.custom_minimum_size = Vector2(150, 9)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		h.add_child(_texte("  %s / %s" % [_kg(r.kg), _kg(r.capacite)], 12, Color(1, 1, 1, 0.7)))
	if r.objets.is_empty():
		v.add_child(_texte("Vide", 12, Color(1, 1, 1, 0.4)))
		return
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	v.add_child(f)
	for x in r.objets:
		f.add_child(_tuile(x))


func _tuile(x: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(164, 44)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 13)
	var nom: String = Donnees.nom_objet(x.o)
	if x.has("e") and (x.e.has("plan") or x.e.has("num")):
		nom = Inventaire.decrire(x.e)
	b.text = "%s\n%s%s" % [nom, "×%d · " % int(x.n) if int(x.n) > 1 else "", _kg(x.kg)]
	b.tooltip_text = Inventaire.decrire(x.e) if x.has("e") else nom
	var s := _fond(Color("4a4334") if _est_choisi(x) else Color("2c2925"), 6)
	s.border_color = Color(GENRES[genre(x.o)][2])
	s.border_width_left = 5
	s.content_margin_left = 11
	for e in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, s)
	if x.has("e"):
		b.add_theme_color_override("font_color", Hud._couleur_qualite(str(x.e.get("q", "correcte"))))
	b.pressed.connect(func():
		choix = _cle(x)
		rafraichir())
	return b


# ================================================================ fiche de l'objet choisi
func _bouton(t: String, f: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.pressed.connect(f)
	_fiche.add_child(b)


func _dire(t: String, taille := 13, c := Color(1, 1, 1, 0.75)) -> void:
	var l := _texte(t, taille, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_fiche.add_child(l)


func _remplir_fiche() -> void:
	for c in _fiche.get_children():
		c.queue_free()
	if choix.is_empty():
		_dire("Tu ne portes rien pour l'instant.")
		return
	var e := Inventaire.trouver(etat.inventaire, int(choix.u)) if choix.has("u") else {}
	var o: String = e.o if not e.is_empty() else str(choix.get("o", ""))
	if o == "":
		return
	var def: Dictionary = Donnees.objets.get(o, {})
	_dire(Inventaire.decrire(e) if not e.is_empty() else Donnees.nom_objet(o), 18, Color("f0e0b0"))
	if def.has("description"):
		_dire(str(def.description))
	var n := 1 if not e.is_empty() else int(etat.inventaire.get(o, 0))
	var kg := Charge.poids_exemplaire(e) if not e.is_empty() else float(def.get("poids", 0.0))
	_dire("%s%s" % [_kg(kg) + (" pièce · %s en tout" % _kg(kg * n) if n > 1 else ""), "" if not def.has("faim") else " · faim +%d" % int(def.faim)])
	var proche := hud._joueur_proche()
	var idx: int = Donnees.objets.keys().find(o)
	if not e.is_empty():
		var uid := int(e.u)
		if def.has("emplacement"):
			_bouton("Équiper", func(): Reseau.action_ext("equiper", [uid]))
		if o == "Item_Out_Chaine":
			_bouton("Borner un terrain en marchant", func():
				hud.fermer_panneau()
				Reseau.action_ext("bor_commencer", []))
			_bouton("Arpenter sur le plan (prévôt)…", func():
				hud.fermer_panneau()
				hud.arpenter.emit())
		if Serrures.de_l_objet(o) > 0 and not Crochetage.crochet(etat.inventaire).is_empty():
			_bouton("S'exercer dessus (crochet)", func():
				hud.fermer_panneau()
				Reseau.action_ext("crocheter", ["etude", uid, -1]))
		if e.has("patron"):
			_bouton("Reprendre son patron (métier à tisser)", func(): Reseau.action_ext("cou_ouvrir", [uid]))
		if o == Portes.CLE:
			_bouton("Tailler un double (établi, 1 bois)", func(): Reseau.action_ext("cle_double", [uid]))
		if e.has("lettre"):
			_bouton("Lire", func():
				hud.fermer_panneau()
				Reseau.action_ext("lire_lettre", [uid]))
		if e.has("oeuvre"):
			if not e.get("fini", false):
				_bouton(str(Donnees.art.genres[def.art].verbe) + "…", func(): Reseau.action_ext("art_ouvrir", [uid]))
			_bouton("Regarder", func():
				hud.fermer_panneau()
				hud.regarder.emit(str(e.oeuvre)))
		if def.get("mur", false):
			_bouton("Accrocher au mur…", func():
				hud.fermer_panneau()
				hud.accrocher.emit(uid))
		if def.has("meuble") and (not def.get("mur", false) or def.meuble == "tapis"):
			_bouton("Poser…" if def.meuble != "tapis" else "Poser au sol…", func():
				hud.fermer_panneau()
				hud.poser_meuble.emit(uid))
		if (float(e.get("m", 0)) > 0 and float(e.d) < float(e.m)) or e.get("abime", false):
			_bouton("Réparer", func(): Reseau.action_ext("reparer", [uid]))
		if proche >= 0:
			_bouton("Donner", func(): Reseau.action_ext("donner_ex", [proche, uid]))
		_bouton("Poser à terre", func(): Reseau.action_ext("lacher", ["", uid, 1]))
		return
	if def.has("faim") or def.has("soif"):
		_bouton("Consommer", func(): Reseau.action("manger", idx))
	if o == "Item_Parchemin":
		_bouton("Écrire…", func():
			hud.fermer_panneau()
			hud._ouvrir("ecrire"))
	if o == Bornage.PERMIS:
		_bouton("Borner un terrain", func():
			hud.fermer_panneau()
			Reseau.action_ext("bor_commencer", []))
	if o == "Item_Registre_Prevot":
		_bouton("Consulter", func(): Reseau.action_ext("cad_ouvrir", ["prevot", ""]))
	if def.has("carte"):
		_bouton("Ouvrir", func():
			hud.fermer_panneau()
			hud.carte.set_meta("yaw", 0.0)
			hud.carte.ouvrir(str(def.carte))
			hud.carte.visible = true)
	if proche >= 0:
		_bouton("Donner 1", func(): Reseau.action_ext("donner", [proche, idx, 1]))
	_bouton("Poser 1 à terre", func(): Reseau.action_ext("lacher", [o, -1, 1]))
	if n > 1:
		_bouton("Tout poser (%d)" % n, func(): Reseau.action_ext("lacher", [o, -1, n]))
