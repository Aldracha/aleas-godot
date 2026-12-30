class_name Architecte
extends CanvasLayer
## Construction, phases B et C : l'éditeur de plans. Deux usages, un seul outil :
## - « dessin » (table d'architecte du village) : on dessine un plan, qui devient un objet Plan (coûte une toile) ;
## - « agrandir » (son bâtiment) : on ajoute ou retire des modules ; le bâtiment repasse en chantier pour le nouveau.
## Grille vue de dessus : clic gauche pose le module choisi (sur une case, ou sur un côté pour les murs), clic droit
## efface, R tourne un escalier, une échelle ou une demi-case. Les toits se font tout seuls, un par partie du bâtiment
## (corps principal, aile basse…) : on règle la matière, la forme, le sens et la pente de chacun.

signal ferme
signal fait(plan: Dictionary)          # mode créatif : le plan validé

const COUL := {"sol_terre": Color("7d5f3e"), "plancher": Color("b08a5a"), "trappe": Color("b08a5a"), "escalier": Color("d8b27a"),
	"echelle": Color("8a6440"), "tremie": Color("211d1a"), "clayonnage": Color("b09060"), "bois": Color("6e4b2e"), "pierre": Color("8f8b82"),
	"colombage": Color("e2d6bb"), "brique": Color("9c4a32"), "pierre_taille": Color("c4bba8"), "rondins": Color("7a5636"),
	"sol_dalles": Color("9a968c"), "sol_paves": Color("817c72"), "cloison": Color("d9b98a")}
const PALETTE := [["Sols", ["sol_terre", "sol_paves", "sol_dalles", "plancher", "trappe"]],
	["Murs", ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille", "cloison"]],
	["Terrasses et halles", ["portique", "portique_garde", "garde_corps"]],
	["Étages", ["escalier", "echelle", "tremie"]]]
const SORTES := ["", "_fenetre", "_vitrine", "_comptoir", "_baie", "_porte"]
const MATIERES := {"clayonnage": "Clayonnage", "rondins": "Rondins", "bois": "Bois", "colombage": "Colombage", "brique": "Brique", "pierre": "Pierre",
	"pierre_taille": "Pierre taillée", "cloison": "Cloison (10 cm)"}
const TOITS := [["Chaume", "toit_chaume"], ["Tuiles", "toit_tuile"], ["Bardeaux", "toit_bardeaux"], ["Pas de toit", ""]]

static var brouillon := {}             # le dernier plan dessiné (rouvrir la table le retrouve)

var etat: EtatClient
var mode := "dessin"                   # dessin, agrandir, creation (mode créatif : ni coût ni talent)
var ville := false                     # aperçu avec l'habit de la ville
var batiment := {}
var plan := {"nom": "", "w": 3, "d": 2, "modules": []}
var di := 0
var dj := 0
var etage := 0
var outil := "sol_terre"
var orient := 0
var toit := "toit_chaume"              # matière des toits qu'on n'a pas réglés (« » : aucun)
var demi := false                      # poser des demi-cases (sols coupés en diagonale)
var parties := []                      # parties du bâtiment à couvrir (Batiments.parties_toit)
var partie := 0                        # celle qu'on règle
var _long := "x"                       # sens de la découpe en parties
var _garder_toit := false              # agrandir : le toit bâti reste tel quel tant qu'on n'y touche pas
var erreurs: Array = []

var _grille: Control
var _apercu_vp: SubViewport
var _apercu: MeshInstance3D
var _cam: Camera3D
var _boite_toit: VBoxContainer
var _bilan: Label
var _erreurs: Label
var _nom: LineEdit
var _w: SpinBox
var _d: SpinBox
var _valider: Button
var _boutons_outil := {}
var _boutons_etage := []
var _survol := []                      # [i, j, c] (c = -1 : la case)


func ouvrir_dessin(e: EtatClient) -> void:
	etat = e
	mode = "dessin"
	if not brouillon.is_empty():
		plan = brouillon.duplicate(true)
	else:
		plan = {"nom": "", "w": 3, "d": 2, "modules": []}
		for i in 3:
			for j in 2:
				plan.modules.append({"t": "sol_terre", "i": i, "j": j, "n": 0})
	_construire()
	_changer()


func ouvrir_agrandir(e: EtatClient, s: Dictionary) -> void:
	etat = e
	mode = "agrandir"
	batiment = s
	plan = {"nom": str(s.nom), "w": int(s.w), "d": int(s.d), "modules": []}
	toit = ""
	for m in s.modules:
		var c: Dictionary = {"t": m.t, "i": int(m.i), "j": int(m.j), "n": int(m.n)}
		if m.has("c"):
			c.c = int(m.c)
		if m.has("h"):
			c.h = m.h.duplicate()
		plan.modules.append(c)
		if str(m.t).begins_with("toit_"):
			toit = m.t
	plan.toits = s.get("toits", {}).duplicate(true)
	_garder_toit = plan.toits.is_empty()
	_construire()
	_changer(false)


## Mode créatif : retoucher un bâtiment posé (P : son plan), ou en dessiner un nouveau (P vide).
func ouvrir_creation(P: Dictionary, nom: String, p_ville: bool) -> void:
	mode = "creation"
	ville = p_ville and Kits.disponible()
	if P.is_empty():
		plan = {"nom": nom, "w": 4, "d": 3, "modules": []}
		for i in 4:
			for j in 3:
				plan.modules.append({"t": "plancher", "i": i, "j": j, "n": 0})
		toit = "toit_tuile"
		outil = "mur_pierre"
	else:
		plan = {"nom": nom, "w": int(P.w), "d": int(P.d), "modules": []}
		toit = ""
		for m in P.modules:
			var c: Dictionary = (m as Dictionary).duplicate(true)
			c.erase("f")
			c.erase("m")
			for k in ["i", "j", "n", "c", "q"]:
				if c.has(k):
					c[k] = int(c[k])
			plan.modules.append(c)
			if str(m.t).begins_with("toit_"):
				toit = m.t
		plan.toits = P.get("toits", {}).duplicate(true)
		_garder_toit = plan.toits.is_empty()
	_construire()
	_changer(P.is_empty())


# ================================================================ interface
func _construire() -> void:
	layer = 20
	var fond := ColorRect.new()
	fond.color = Color(0.08, 0.09, 0.08, 1.0)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 16)
	add_child(marge)
	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 14)
	marge.add_child(colonnes)
	# --- palette
	var gauche := VBoxContainer.new()
	gauche.custom_minimum_size.x = 275
	colonnes.add_child(gauche)
	_entete(gauche, "Table d'architecte" if mode != "agrandir" else "Agrandir : %s" % batiment.get("nom", ""))
	for groupe in PALETTE:
		_etiquette(gauche, groupe[0])
		var grille_b := GridContainer.new()
		grille_b.columns = 2
		gauche.add_child(grille_b)
		for t in groupe[1]:
			if Donnees.construction.modules.has(t):
				var b := Button.new()
				b.text = str(Batiments.def(t).nom)
				b.toggle_mode = true
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.add_theme_font_size_override("font_size", 12)
				b.pressed.connect(func(): _choisir(t))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.clip_text = true
				b.tooltip_text = b.text
				grille_b.add_child(b)
				_boutons_outil[t] = b
				continue
			# une matière de mur : plein, fenêtre, porte sur une ligne
			var ligne := HBoxContainer.new()
			var nom := Label.new()
			nom.text = MATIERES[t]
			nom.custom_minimum_size.x = 92
			nom.add_theme_font_size_override("font_size", 12)
			ligne.add_child(nom)
			ligne.add_theme_constant_override("separation", 2)
			for v in SORTES:
				var id: String = "mur_%s%s" % [t, v]
				if not Donnees.construction.modules.has(id):
					continue
				var b2 := Button.new()
				b2.tooltip_text = str(Batiments.def(id).nom)
				b2.toggle_mode = true
				b2.custom_minimum_size = Vector2(28, 26)
				b2.pressed.connect(func(): _choisir(id))
				b2.draw.connect(func(): _icone(b2, v, COUL[t]))
				ligne.add_child(b2)
				_boutons_outil[id] = b2
			gauche.add_child(ligne)
	var case_demi := CheckButton.new()
	case_demi.text = "Demi-case en biais (R : tourner)"
	case_demi.tooltip_text = "Les sols se posent sur un triangle. Un mur se pose alors aussi sur le biais."
	case_demi.add_theme_font_size_override("font_size", 12)
	case_demi.toggled.connect(func(oui):
		demi = oui
		_grille.queue_redraw())
	gauche.add_child(case_demi)
	var tour := Button.new()
	tour.text = "Murs tout autour de l'étage"
	tour.tooltip_text = "Pose le mur choisi sur tous les côtés libres de cet étage."
	tour.add_theme_font_size_override("font_size", 12)
	tour.pressed.connect(entourer)
	gauche.add_child(tour)
	var gomme := Button.new()
	gomme.text = "Gomme (clic droit)"
	gomme.toggle_mode = true
	gomme.pressed.connect(func(): _choisir("gomme"))
	gauche.add_child(gomme)
	_boutons_outil["gomme"] = gomme
	var tourner := Button.new()
	tourner.text = "Tourner l'escalier, l'échelle, le biais (R)"
	tourner.add_theme_font_size_override("font_size", 12)
	tourner.pressed.connect(func():
		orient = (orient + 1) % 4
		_grille.queue_redraw())
	gauche.add_child(tourner)
	# --- grille
	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonnes.add_child(centre)
	var barre := HBoxContainer.new()
	centre.add_child(barre)
	for n in Batiments.ETAGES_MAX:
		var b := Button.new()
		b.text = "Rez-de-chaussée" if n == 0 else "Étage %d" % n
		b.toggle_mode = true
		b.pressed.connect(func():
			etage = n
			_maj_boutons()
			_grille.queue_redraw())
		barre.add_child(b)
		_boutons_etage.append(b)
	barre.add_child(VSeparator.new())
	if mode != "agrandir":
		_w = _spin(barre, "Largeur", int(plan.w))
		_d = _spin(barre, "Profondeur", int(plan.d))
	if mode == "creation":                     # la barre serait trop longue : une ligne de plus
		barre = HBoxContainer.new()
		var ag := Label.new()
		ag.text = "Agrandir d'une case :"
		barre.add_child(ag)
		centre.add_child(barre)
	if mode != "dessin":
		for cote in [["+ ouest", -1, 0], ["+ est", 1, 0], ["+ nord", 0, -1], ["+ sud", 0, 1]]:
			var b := Button.new()
			b.text = cote[0]
			b.pressed.connect(func(): _etendre(cote[1], cote[2]))
			barre.add_child(b)
	_grille = Control.new()
	_grille.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grille.mouse_filter = Control.MOUSE_FILTER_STOP
	_grille.draw.connect(_dessiner_grille)
	_grille.gui_input.connect(_clic_grille)
	_grille.mouse_exited.connect(func():
		_survol = []
		_grille.queue_redraw())
	centre.add_child(_grille)
	var aide := Label.new()
	aide.text = "Clic gauche : poser (un mur se pose sur un côté de case, un sol au milieu) · clic droit : effacer · R : tourner · les toits se font tout seuls : règle-les à droite, partie par partie"
	aide.add_theme_font_size_override("font_size", 11)
	aide.modulate = Color(1, 1, 1, 0.6)
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD
	centre.add_child(aide)
	# --- aperçu et bilan
	var droite := VBoxContainer.new()
	droite.custom_minimum_size.x = 330
	colonnes.add_child(droite)
	if mode != "agrandir":
		_nom = LineEdit.new()
		_nom.placeholder_text = "Nom du plan"
		_nom.text = str(plan.nom)
		_nom.text_changed.connect(func(t): plan.nom = t)
		droite.add_child(_nom)
	var cadre := SubViewportContainer.new()
	cadre.custom_minimum_size = Vector2(330, 250)
	cadre.stretch = true
	_apercu_vp = SubViewport.new()
	_apercu_vp.own_world_3d = true
	cadre.add_child(_apercu_vp)
	_cam = Camera3D.new()
	_cam.fov = 45
	_apercu_vp.add_child(_cam)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-50, 35, 0)
	_apercu_vp.add_child(soleil)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("2a312a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	_apercu_vp.add_child(env)
	_apercu = MeshInstance3D.new()
	_apercu.material_override = Kits.materiau() if ville else Formes.materiau()
	_apercu_vp.add_child(_apercu)
	droite.add_child(cadre)
	_boite_toit = VBoxContainer.new()
	_boite_toit.add_theme_constant_override("separation", 4)
	droite.add_child(_boite_toit)
	_bilan = Label.new()
	_bilan.autowrap_mode = TextServer.AUTOWRAP_WORD
	_bilan.add_theme_font_size_override("font_size", 12)
	_bilan.custom_minimum_size.x = 320
	droite.add_child(_bilan)
	_erreurs = Label.new()
	_erreurs.autowrap_mode = TextServer.AUTOWRAP_WORD
	_erreurs.add_theme_font_size_override("font_size", 12)
	_erreurs.modulate = Color("f0a080")
	_erreurs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	droite.add_child(_erreurs)
	_valider = Button.new()
	_valider.text = "Dessiner le plan (%s)" % _cout_texte() if mode == "dessin" else ("Valider" if mode == "creation" else "Lancer les travaux")
	_valider.pressed.connect(valider)
	droite.add_child(_valider)
	var fermer := Button.new()
	fermer.text = "Fermer (Échap)"
	fermer.pressed.connect(fermer_editeur)
	droite.add_child(fermer)
	_choisir(outil)
	_maj_boutons()


func _entete(parent: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.modulate = Color("e8d8a8")
	parent.add_child(l)


func _etiquette(parent: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(1, 1, 1, 0.6)
	parent.add_child(l)


func _spin(parent: Control, titre: String, v: int) -> SpinBox:
	var l := Label.new()
	l.text = titre
	parent.add_child(l)
	var s := SpinBox.new()
	s.min_value = 1
	s.max_value = Batiments.TAILLE_MAX
	s.value = v
	s.suffix = "cases"
	s.value_changed.connect(func(_x): _redimensionner())
	parent.add_child(s)
	return s


func _cout_texte() -> String:
	var parts := []
	var cout: Dictionary = Donnees.construction.architecte.cout
	for o in cout:
		parts.append("%d %s" % [int(cout[o]), Donnees.nom_objet(o).to_lower()])
	return ", ".join(parts)


func _choisir(t: String) -> void:
	outil = t
	for k in _boutons_outil:
		_boutons_outil[k].button_pressed = k == t


func _maj_boutons() -> void:
	for n in _boutons_etage.size():
		_boutons_etage[n].button_pressed = n == etage


# ================================================================ édition
func _redimensionner() -> void:
	plan.w = int(_w.value)
	plan.d = int(_d.value)
	plan.modules = plan.modules.filter(func(m): return int(m.i) < int(plan.w) and int(m.j) < int(plan.d))
	_changer()


## Agrandir : une rangée ou une colonne de plus d'un côté (les modules existants glissent si l'on ajoute à l'ouest ou au nord).
func _etendre(dx: int, dz: int) -> void:
	if dx != 0 and int(plan.w) >= Batiments.TAILLE_MAX or dz != 0 and int(plan.d) >= Batiments.TAILLE_MAX:
		return
	plan.w = int(plan.w) + absi(dx)
	plan.d = int(plan.d) + absi(dz)
	if _w:
		_w.set_value_no_signal(int(plan.w))
		_d.set_value_no_signal(int(plan.d))
	if dx < 0 or dz < 0:
		for m in plan.modules:
			m.i = int(m.i) + (1 if dx < 0 else 0)
			m.j = int(m.j) + (1 if dz < 0 else 0)
		var toits := {}                       # les réglages de toit suivent les cases
		for k in plan.get("toits", {}):
			var x: PackedStringArray = str(k).split(":")
			toits["%s:%d:%d:%s:%s" % [x[0], int(x[1]) + (1 if dx < 0 else 0), int(x[2]) + (1 if dz < 0 else 0), x[3], x[4]]] = plan.toits[k]
		plan.toits = toits
		di += 1 if dx < 0 else 0
		dj += 1 if dz < 0 else 0
	_changer()


## Pose (ou efface) au point de la grille : `c` = -1 pour la case, 0-3 pour un côté.
func poser_ici(i: int, j: int, c: int, t: String) -> void:
	if i < 0 or j < 0 or i >= int(plan.w) or j >= int(plan.d):
		return
	if t == "gomme":
		effacer_ici(i, j, c)
		return
	var dm := Batiments.def(t)
	var m := {"t": t, "i": i, "j": j, "n": etage}
	if dm.get("place", "case") == "bord":
		if c < 0:
			return
		m.c = c
		if c >= 4:
			var coin := _coin(i, j)
			if coin < 0:
				return
			m.q = coin
	elif c >= 0 and dm.get("place", "case") == "case":
		pass
	if dm.get("famille", "") == "acces":
		m.c = orient
	if demi and dm.get("famille", "") == "sol" and t != "trappe":
		m.q = orient
		# un biais posé avant dans l'autre sens ne sert plus
		plan.modules = plan.modules.filter(func(x): return not (int(x.get("c", 0)) >= 4 and int(x.i) == i and int(x.j) == j and int(x.n) == etage and int(x.get("q", -1)) != orient))
	var e := Batiments.emplacement(m)
	plan.modules = plan.modules.filter(func(x): return Batiments.emplacement(x) != e)
	plan.modules.append(m)
	_changer()


func effacer_ici(i: int, j: int, c: int) -> void:
	var avant: int = plan.modules.size()
	if c >= 0:
		var e := Batiments.emplacement({"t": "mur_bois", "i": i, "j": j, "n": etage, "c": c})
		plan.modules = plan.modules.filter(func(x): return Batiments.emplacement(x) != e)
	if plan.modules.size() == avant:
		# la case : l'accès d'abord, puis le sol
		for couche in ["acces", "sol"]:
			var e2 := "%s:%d:%d:%d" % [couche, i, j, etage]
			var n: int = plan.modules.size()
			plan.modules = plan.modules.filter(func(x): return Batiments.emplacement(x) != e2)
			if plan.modules.size() != n:
				break
	_changer()


## Coin gardé si cette case de l'étage est une demi-case, sinon -1.
func _coin(i: int, j: int) -> int:
	for m in plan.modules:
		if int(m.i) == i and int(m.j) == j and int(m.n) == etage and Batiments.def(m.t).get("famille", "") == "sol":
			return int(m.get("q", -1))
	return -1


## Pose le mur choisi sur tous les côtés de l'étage qui donnent sur le vide.
func entourer() -> void:
	var dm := Batiments.def(outil)
	if dm.get("place", "") != "bord" or dm.get("interieur", false):
		_erreurs.text = "Choisis d'abord un mur."
		return
	var cases := {}
	var pris := {}
	for m in plan.modules:
		var f: String = Batiments.def(m.t).get("famille", "")
		if int(m.n) == etage and f in ["sol", "acces"]:
			cases[Vector2i(int(m.i), int(m.j))] = int(m.get("q", -1))
		elif m.t == "escalier" and int(m.n) == etage - 1:
			cases[Vector2i(int(m.i), int(m.j))] = -1
		if int(m.n) == etage and f == "mur":
			pris[Batiments.emplacement(m)] = true
	for k in cases:
		var coin: int = cases[k]
		var cotes: Array = [0, 1, 2, 3] if coin < 0 else Batiments.COTES_Q[coin] + [Batiments.DIAG_Q[coin]]
		for c in cotes:
			if c < 4:
				var v: Vector2i = k + Vector2i(Batiments.DIRS[c])
				if cases.has(v) and (cases[v] < 0 or (c + 2) % 4 in Batiments.COTES_Q[cases[v]]):
					continue
			var m := {"t": outil, "i": k.x, "j": k.y, "n": etage, "c": c}
			if c >= 4:
				m.q = coin
			if not pris.has(Batiments.emplacement(m)):
				plan.modules.append(m)
	_changer()


# ================================================================ toits
func reglage(q: Dictionary) -> Dictionary:
	return plan.get("toits", {}).get(q.cle, Batiments.reglage_toit(q, toit))


func _regler(cle: String, v: Variant) -> void:
	if parties.is_empty():
		return
	var q: Dictionary = parties[partie]
	var r: Dictionary = reglage(q).duplicate()
	r[cle] = v
	if cle == "t" and v != "":
		r.pente = maxf(float(r.pente), float(Batiments.def(v).get("pente_min", 0)))
	if not plan.has("toits"):
		plan.toits = {}
	plan.toits[q.cle] = r
	_garder_toit = false
	_changer()


## Un toit par partie du bâtiment, refait à chaque changement.
func _refaire_toits() -> void:
	plan.modules = plan.modules.filter(func(m): return not Batiments.def(m.t).get("famille", "") in ["toit", "pignon"])
	var utiles := {}
	plan.modules.append_array(Batiments.toits(parties, reglage, _pignon_pour))
	for q in parties:
		if plan.get("toits", {}).has(q.cle):
			utiles[q.cle] = reglage(q)
	plan.toits = utiles


## Le pignon prend la matière la plus fréquente des murs de sa partie.
func _pignon_pour(q: Dictionary) -> String:
	var compte := {}
	for m in plan.modules:
		if int(m.n) == int(q.n) and str(m.t).begins_with("mur_") and not Batiments.def(m.t).get("interieur", false) \
				and int(m.i) >= int(q.i) - 1 and int(m.i) <= int(q.i) + int(q.w) and int(m.j) >= int(q.j) - 1 and int(m.j) <= int(q.j) + int(q.d):
			var mt := FormesBatiments.matiere(m.t)
			compte[mt] = int(compte.get(mt, 0)) + 1
	var mieux := ""
	for mt in compte:
		if mieux == "" or int(compte[mt]) > int(compte[mieux]):
			mieux = mt
	return {"clayonnage": "pignon_clayonnage", "colombage": "pignon_colombage", "brique": "pignon_brique", "pierre": "pignon_pierre",
		"pierre_taille": "pignon_pierre_taille", "rondins": "pignon_rondins"}.get(mieux, "pignon_bois")


func _panneau_toit() -> void:
	for c in _boite_toit.get_children():
		c.queue_free()
	if parties.is_empty():
		return
	partie = clampi(partie, 0, parties.size() - 1)
	var q: Dictionary = parties[partie]
	var r := reglage(q)
	var l1 := HBoxContainer.new()
	_boite_toit.add_child(l1)
	var choix := OptionButton.new()
	for k in parties.size():
		var x: Dictionary = parties[k]
		choix.add_item("Toit %d : %s, %d × %d m" % [k + 1, "rez-de-chaussée" if x.n == 0 else "étage %d" % x.n, int(x.w) * 2, int(x.d) * 2])
	choix.selected = partie
	choix.item_selected.connect(func(k):
		partie = k
		etage = int(parties[k].n)
		_maj_boutons()
		_panneau_toit()
		_grille.queue_redraw())
	choix.add_theme_font_size_override("font_size", 12)
	choix.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.add_child(choix)
	var l2 := HBoxContainer.new()
	_boite_toit.add_child(l2)
	var mat := OptionButton.new()
	mat.add_theme_font_size_override("font_size", 12)
	for o in TOITS:
		mat.add_item(o[0])
	mat.selected = maxi(0, TOITS.map(func(o): return o[1]).find(str(r.t)))
	mat.item_selected.connect(func(k): _regler("t", TOITS[k][1]))
	l2.add_child(mat)
	if str(r.t) == "":
		return
	l2.add_child(_petit("Deux pans" if r.forme == "deux" else "Un seul pan", func(): _regler("forme", "un" if r.forme == "deux" else "deux")))
	var noms := ["le nord", "l'est", "le sud", "l'ouest"]
	if r.forme == "deux":
		l2.add_child(_petit("Faîtage %s" % ("est-ouest" if int(r.c) % 2 == 0 else "nord-sud"), func(): _regler("c", 1 if int(r.c) % 2 == 0 else 2)))
	else:
		l2.add_child(_petit("Monte vers %s" % noms[int(r.c)], func(): _regler("c", (int(r.c) + 1) % 4)))
	var l3 := HBoxContainer.new()
	_boite_toit.add_child(l3)
	var mini_ := int(Batiments.def(r.t).get("pente_min", 0))
	var lab := Label.new()
	lab.text = "Pente : %d°" % roundi(float(r.pente))
	lab.tooltip_text = "Au moins %d° avec cette matière, sinon la pluie passe." % mini_
	lab.mouse_filter = Control.MOUSE_FILTER_PASS
	lab.add_theme_font_size_override("font_size", 12)
	lab.custom_minimum_size.x = 80
	l3.add_child(lab)
	var g := HSlider.new()
	g.min_value = mini_
	g.max_value = float(Donnees.construction.reglages.pente_max_toit)
	g.step = 1
	g.value = float(r.pente)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.value_changed.connect(func(v): lab.text = "Pente : %d°" % int(v))
	g.drag_ended.connect(func(_x): _regler("pente", g.value))
	l3.add_child(g)
	if parties.size() > 1:
		var l4 := HBoxContainer.new()
		_boite_toit.add_child(l4)
		l4.add_child(_petit("Découper autrement", func():
			_long = "z" if _long == "x" else "x"
			plan.toits = {}
			_garder_toit = false
			_changer()))
		l4.add_child(_petit("Partout ce toit", func():
			toit = str(r.t)
			for x in parties:
				var rx: Dictionary = Batiments.reglage_toit(x, toit)
				rx.pente = r.pente
				if not plan.has("toits"):
					plan.toits = {}
				plan.toits[x.cle] = rx
			_garder_toit = false
			_changer()))


func _petit(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(f)
	return b


func _changer(refaire_toit := true) -> void:
	parties = Batiments.parties_toit(plan, _long) if not plan.modules.is_empty() else []
	if refaire_toit and not (_garder_toit and _toit_couvre()):
		_refaire_toits()
	_panneau_toit()
	erreurs = Batiments.erreurs_plan(plan)
	var complexe := Batiments.plan_complexe(plan) if not plan.modules.is_empty() else false
	if mode != "creation" and complexe and not str(Donnees.construction.architecte.talent) in etat.talents:
		erreurs.append("Sans le talent Architecture, un plan reste simple : un seul niveau, 6 cases au plus.")
	var b := Batiments.bilan(plan)
	var mats := []
	for o in b.materiaux:
		mats.append("%d %s" % [int(b.materiaux[o]), Donnees.nom_objet(o).to_lower()])
	var heures := float(b.travail) * float(Donnees.construction.reglages.facteur_duree)
	_bilan.text = "%d x %d m · %d modules · environ %d h de travail\n%s" % [int(plan.w) * 2, int(plan.d) * 2, plan.modules.size(), roundi(heures), ", ".join(mats)]
	if mode == "creation":
		_bilan.text = "%d x %d m" % [int(plan.w) * 2, int(plan.d) * 2]
	if mode == "agrandir":
		_bilan.text += "\nCe qui est déjà bâti et reste dans le plan est gardé ; ce que tu retires est démoli."
	_erreurs.text = "\n".join(erreurs.map(func(e): return "• " + str(e))) if not erreurs.is_empty() else "Plan bâtissable."
	_erreurs.modulate = Color("f0a080") if not erreurs.is_empty() else Color("a0e0a0")
	_valider.disabled = not erreurs.is_empty()
	var recul := maxf(1.0, maxf(float(plan.w), float(plan.d)) / 3.4)         # un grand bâtiment se regarde de plus loin
	_cam.look_at_from_position(Vector3(0, 9, 13) * recul, Vector3(0, 2.0 + recul, 0))
	if ville:
		_apercu.mesh = HabitVille.assembler({"w": plan.w, "d": plan.d, "x": 0.0, "z": 0.0, "graine": 7, "modules": plan.modules}, plan.modules, true)
	else:
		_apercu.mesh = FormesBatiments.assembler({"w": plan.w, "d": plan.d}, plan.modules)
	if mode == "dessin":
		brouillon = plan.duplicate(true)
	_grille.queue_redraw()


## Agrandir une maison d'avant les réglages de toit : on garde son toit tant qu'il couvre encore les mêmes cases.
func _toit_couvre() -> bool:
	var a := {}
	for m in plan.modules:
		if Batiments.def(m.t).get("famille", "") == "toit":
			a["%d:%d:%d" % [int(m.n), int(m.i), int(m.j)]] = true
	var n := 0
	for q in parties:
		for i in int(q.w):
			for j in int(q.d):
				n += 1
				if not a.has("%d:%d:%d" % [int(q.n), int(q.i) + i, int(q.j) + j]):
					return false
	return n == a.size()


func valider() -> void:
	if not erreurs.is_empty():
		return
	if mode == "creation":
		fait.emit(plan.duplicate(true))
	elif mode == "dessin":
		Reseau.action_ext("dessiner_plan", [plan.duplicate(true)])
	else:
		Reseau.action_ext("agrandir", [int(batiment.id), plan.duplicate(true), di, dj])
	fermer_editeur()


func fermer_editeur() -> void:
	ferme.emit()
	queue_free()


# ================================================================ grille vue de dessus
func _geometrie() -> Array:
	var taille := _grille.size
	var px := floorf(minf((taille.x - 20.0) / float(plan.w), (taille.y - 20.0) / float(plan.d)))
	px = clampf(px, 20.0, 140.0)
	var origine := (taille - Vector2(float(plan.w), float(plan.d)) * px) * 0.5
	return [origine, px]


func _dessiner_grille() -> void:
	var g := _geometrie()
	var o: Vector2 = g[0]
	var px: float = g[1]
	var W := int(plan.w)
	var D := int(plan.d)
	_grille.draw_rect(Rect2(o, Vector2(W, D) * px), Color(0.16, 0.18, 0.15))
	for m in plan.modules:
		var dm := Batiments.def(m.t)
		var n := int(m.n)
		if dm.get("place", "case") != "case" or dm.get("famille", "") == "toit":
			continue
		if n != etage and n != etage - 1:
			continue
		var r := Rect2(o + Vector2(int(m.i), int(m.j)) * px + Vector2(2, 2), Vector2(px - 4, px - 4))
		var c: Color = COUL.get(m.t, Color.GRAY)
		if n == etage - 1:
			c = Color(c, 0.25)
		if m.has("q"):
			_grille.draw_colored_polygon(_triangle(r, int(m.q)), c)
		else:
			_grille.draw_rect(r, c)
		if n == etage:
			if m.t == "trappe":
				_grille.draw_rect(Rect2(r.get_center() - Vector2(px, px) * 0.2, Vector2(px, px) * 0.4), Color(0.1, 0.1, 0.1))
			elif m.t in ["escalier", "echelle"]:
				var dv: Vector2 = Batiments.DIRS[int(m.get("c", 0))]
				var a := r.get_center() - dv * px * 0.3
				var b := r.get_center() + dv * px * 0.3
				_grille.draw_line(a, b, Color.WHITE, 3)
				_grille.draw_line(b, b - dv * px * 0.15 + dv.orthogonal() * px * 0.12, Color.WHITE, 3)
				_grille.draw_line(b, b - dv * px * 0.15 - dv.orthogonal() * px * 0.12, Color.WHITE, 3)
	# lignes de la grille
	for i in W + 1:
		_grille.draw_line(o + Vector2(i, 0) * px, o + Vector2(i, D) * px, Color(1, 1, 1, 0.12))
	for j in D + 1:
		_grille.draw_line(o + Vector2(0, j) * px, o + Vector2(W, j) * px, Color(1, 1, 1, 0.12))
	# murs
	for m in plan.modules:
		var dm := Batiments.def(m.t)
		if dm.get("place", "") != "bord" or int(m.n) != etage or dm.get("famille", "") != "mur":
			continue
		var b := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
		var a: Vector2 = o + b[0] / 2.0 * px
		var z: Vector2 = o + b[1] / 2.0 * px
		var c: Color = COUL[FormesBatiments.matiere(m.t)]
		var ep := 8.0 if FormesBatiments.matiere(m.t) == "pierre" else 6.0
		if FormesBatiments.matiere(m.t) == "cloison":
			ep = 3.0
		match dm.get("ouverture", ""):
			"libre", "garde":
				_grille.draw_circle(a.lerp(z, 0.04), 4.0, COUL.bois)
				_grille.draw_circle(a.lerp(z, 0.96), 4.0, COUL.bois)
				if m.t == "portique":
					_grille.draw_dashed_line(a, z, Color(COUL.bois, 0.9), 2.0, 5.0)
				else:
					_grille.draw_line(a, z, COUL.bois.lightened(0.25), 2.5)
			"baie":
				_grille.draw_line(a, a.lerp(z, 0.13), c, ep)
				_grille.draw_line(a.lerp(z, 0.87), z, c, ep)
			"vitrine", "comptoir":
				_grille.draw_line(a, z, c, ep)
				_grille.draw_line(a.lerp(z, 0.12), a.lerp(z, 0.88), Color("e8d8a0") if dm.ouverture == "comptoir" else Color("9fc8e8"), ep * 0.6)
			"porte":
				_grille.draw_line(a, a.lerp(z, 0.25), c, ep)
				_grille.draw_line(a.lerp(z, 0.75), z, c, ep)
				# le battant ouvert, vers l'intérieur de la case
				var charn := a.lerp(z, 0.25)
				var dedans := (z - a).normalized().orthogonal() * (-1.0 if int(m.c) in [0, 1] else 1.0)
				_grille.draw_line(charn, charn + dedans * a.distance_to(z) * 0.45, Color(1, 1, 1, 0.5), 2.0)
			"fenetre":
				_grille.draw_line(a, z, c, ep)
				_grille.draw_line(a.lerp(z, 0.3), a.lerp(z, 0.7), Color("9fc8e8"), ep * 0.5)
			_:
				_grille.draw_line(a, z, c, ep)
	# toit : un voile sur l'étage qu'il couvre
	for k in parties.size():
		var q: Dictionary = parties[k]
		if int(q.n) != etage:
			continue
		var r := Rect2(o + Vector2(int(q.i), int(q.j)) * px, Vector2(int(q.w), int(q.d)) * px)
		var rt := reglage(q)
		if str(rt.t) != "":
			_grille.draw_rect(r, Color(1.0, 0.85, 0.4, 0.07) if rt.t == "toit_chaume" else Color(0.9, 0.35, 0.2, 0.07))
			if rt.forme == "deux":
				var u := Vector2(1, 0) if int(rt.c) % 2 == 0 else Vector2(0, 1)
				_grille.draw_dashed_line(r.get_center() - u * r.size * 0.5, r.get_center() + u * r.size * 0.5, Color(1, 0.8, 0.5, 0.55), 2.0, 8.0)
		if parties.size() > 1:
			_grille.draw_rect(r.grow(-3), Color(1, 0.8, 0.4, 0.8 if k == partie else 0.25), false, 2.0)
	# survol
	if not _survol.is_empty():
		var i: int = _survol[0]
		var j: int = _survol[1]
		var c: int = _survol[2]
		if c < 0 and demi and Batiments.def(outil).get("famille", "") == "sol":
			_grille.draw_colored_polygon(_triangle(Rect2(o + Vector2(i, j) * px, Vector2(px, px)), orient), Color(1, 1, 1, 0.35))
		elif c < 0:
			_grille.draw_rect(Rect2(o + Vector2(i, j) * px, Vector2(px, px)), Color(1, 1, 1, 0.5), false, 2)
		else:
			var b := Batiments.bord_plan(i, j, c)
			_grille.draw_line(o + b[0] / 2.0 * px, o + b[1] / 2.0 * px, Color(1, 1, 0.6, 0.8), 4)


static func _triangle(r: Rect2, q: int) -> PackedVector2Array:
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	return PackedVector2Array([c[(q + 3) % 4], c[q], c[(q + 1) % 4]])


## Petite image d'un mur : plein, fenêtre, vitrine, comptoir, grande ouverture, porte.
static func _icone(b: Button, sorte: String, c: Color) -> void:
	var r := Rect2(Vector2(5, 4), b.size - Vector2(10, 8))
	b.draw_rect(r, c)
	var vide := Color(0.1, 0.1, 0.1)
	var x := func(x0: float, y0: float, x1: float, y1: float, k: Color) -> void:
		b.draw_rect(Rect2(r.position + Vector2(x0, y0) * r.size, Vector2(x1 - x0, y1 - y0) * r.size), k)
	match sorte:
		"_fenetre":
			x.call(0.3, 0.25, 0.7, 0.65, Color("bfe0f4"))
		"_vitrine":
			x.call(0.1, 0.2, 0.9, 0.75, Color("bfe0f4"))
			for k in 3:
				x.call(0.28 + 0.2 * k, 0.2, 0.33 + 0.2 * k, 0.75, Color("4a3424"))
		"_comptoir":
			x.call(0.1, 0.2, 0.9, 0.62, vide)
			x.call(0.0, 0.62, 1.0, 0.75, Color("e8d8a0"))
		"_baie":
			x.call(0.14, 0.15, 0.86, 1.0, vide)
		"_porte":
			x.call(0.3, 0.25, 0.7, 1.0, Color("5a3d26"))


## Case et côté sous la souris : [i, j, c] (c = -1 au milieu de la case), ou [] hors du plan.
func point_grille(pos: Vector2) -> Array:
	var g := _geometrie()
	var p: Vector2 = (pos - g[0]) / float(g[1])
	var i := floori(p.x)
	var j := floori(p.y)
	if i < 0 or j < 0 or i >= int(plan.w) or j >= int(plan.d):
		return []
	var f := p - Vector2(i, j)
	var bord := 0.22
	var distances := [f.y, 1.0 - f.x, 1.0 - f.y, f.x, 9.0, 9.0]
	var coin := _coin(i, j)
	if coin >= 0:
		# demi-case : son biais remplace les deux côtés coupés
		for k in 4:
			if not k in Batiments.COTES_Q[coin]:
				distances[k] = 9.0
		distances[Batiments.DIAG_Q[coin]] = absf(f.x - f.y) * 0.7 if Batiments.DIAG_Q[coin] == 4 else absf(f.x + f.y - 1.0) * 0.7
	var c := -1
	var dmin := bord
	for k in 6:
		if distances[k] < dmin:
			dmin = distances[k]
			c = k
	var dm := Batiments.def(outil)
	if outil != "gomme" and dm.get("place", "case") == "bord" and c < 0:
		# un mur se pose toujours sur le côté le plus proche
		c = distances.find(distances.min())
	return [i, j, c]


func _clic_grille(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_survol = point_grille(e.position)
		_grille.queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		var p := point_grille(e.position)
		if p.is_empty():
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			poser_ici(p[0], p[1], p[2], outil)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			poser_ici(p[0], p[1], p[2], "gomme")


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			fermer_editeur()
			get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_R and not (_nom and _nom.has_focus()):
			orient = (orient + 1) % 4
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _apercu:
		_apercu.rotation.y += delta * 0.4
