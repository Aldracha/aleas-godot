class_name Architecte
extends CanvasLayer
## Construction, phases B et C : l'éditeur de plans. Deux usages, un seul outil :
## - « dessin » (table d'architecte du village) : on dessine un plan, qui devient un objet Plan (coûte une toile) ;
## - « agrandir » (son bâtiment) : on ajoute ou retire des modules ; le bâtiment repasse en chantier pour le nouveau.
## Grille vue de dessus : clic gauche pose le module choisi (sur une case, ou sur un côté pour les murs), clic droit
## efface, R tourne un escalier ou une échelle. Le toit se fait tout seul (deux pans) sur l'étage du haut.

signal ferme

const COUL := {"sol_terre": Color("7d5f3e"), "plancher": Color("b08a5a"), "trappe": Color("b08a5a"), "escalier": Color("d8b27a"),
	"echelle": Color("8a6440"), "clayonnage": Color("b09060"), "bois": Color("6e4b2e"), "pierre": Color("8f8b82"),
	"colombage": Color("e2d6bb"), "brique": Color("9c4a32"), "pierre_taille": Color("c4bba8"), "rondins": Color("7a5636"),
	"sol_dalles": Color("9a968c"), "sol_paves": Color("817c72")}
const PALETTE := [["Sols", ["sol_terre", "sol_paves", "sol_dalles", "plancher", "trappe"]],
	["Murs (plein, fenêtre, porte)", ["clayonnage", "rondins", "bois", "colombage", "brique", "pierre", "pierre_taille"]],
	["Étages", ["escalier", "echelle"]]]

static var brouillon := {}             # le dernier plan dessiné (rouvrir la table le retrouve)

var etat: EtatClient
var mode := "dessin"
var batiment := {}
var plan := {"nom": "", "w": 3, "d": 2, "modules": []}
var di := 0
var dj := 0
var etage := 0
var outil := "sol_terre"
var orient := 0
var toit := "toit_chaume"              # "" : pas de toit automatique
var sens := "x"
var erreurs: Array = []

var _grille: Control
var _apercu_vp: SubViewport
var _apercu: MeshInstance3D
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
			sens = "x" if int(m.c) % 2 == 0 else "z"
	_construire()
	_changer(false)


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
	gauche.custom_minimum_size.x = 210
	colonnes.add_child(gauche)
	_entete(gauche, "Table d'architecte" if mode == "dessin" else "Agrandir : %s" % batiment.get("nom", ""))
	for groupe in PALETTE:
		_etiquette(gauche, groupe[0])
		for t in groupe[1]:
			if Donnees.construction.modules.has(t):
				var b := Button.new()
				b.text = str(Batiments.def(t).nom)
				b.toggle_mode = true
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.add_theme_font_size_override("font_size", 12)
				b.pressed.connect(func(): _choisir(t))
				gauche.add_child(b)
				_boutons_outil[t] = b
				continue
			# une matière de mur : plein, fenêtre, porte sur une ligne
			var ligne := HBoxContainer.new()
			var nom := Label.new()
			nom.text = {"clayonnage": "Clayonnage", "rondins": "Rondins", "bois": "Bois", "colombage": "Colombage", "brique": "Brique",
				"pierre": "Pierre", "pierre_taille": "Pierre de taille"}[t]
			nom.custom_minimum_size.x = 92
			nom.add_theme_font_size_override("font_size", 12)
			ligne.add_child(nom)
			for v in [["", "▮"], ["_fenetre", "▢"], ["_porte", "⌂"]]:
				var id: String = "mur_%s%s" % [t, v[0]]
				if not Donnees.construction.modules.has(id):
					continue
				var b2 := Button.new()
				b2.text = v[1]
				b2.tooltip_text = str(Batiments.def(id).nom)
				b2.toggle_mode = true
				b2.custom_minimum_size.x = 34
				b2.pressed.connect(func(): _choisir(id))
				ligne.add_child(b2)
				_boutons_outil[id] = b2
			gauche.add_child(ligne)
	var gomme := Button.new()
	gomme.text = "Gomme (clic droit)"
	gomme.toggle_mode = true
	gomme.pressed.connect(func(): _choisir("gomme"))
	gauche.add_child(gomme)
	_boutons_outil["gomme"] = gomme
	var tourner := Button.new()
	tourner.text = "Tourner l'escalier / l'échelle (R)"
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
	if mode == "dessin":
		_w = _spin(barre, "Largeur", int(plan.w))
		_d = _spin(barre, "Profondeur", int(plan.d))
	else:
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
	aide.text = "Clic gauche : poser (un mur se pose sur un côté de case, un sol au milieu) · clic droit : effacer · R : tourner · le toit se fait tout seul sur l'étage du haut"
	aide.add_theme_font_size_override("font_size", 11)
	aide.modulate = Color(1, 1, 1, 0.6)
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD
	centre.add_child(aide)
	# --- aperçu et bilan
	var droite := VBoxContainer.new()
	droite.custom_minimum_size.x = 330
	colonnes.add_child(droite)
	if mode == "dessin":
		_nom = LineEdit.new()
		_nom.placeholder_text = "Nom du plan"
		_nom.text = str(plan.nom)
		_nom.text_changed.connect(func(t): plan.nom = t)
		droite.add_child(_nom)
	var cadre := SubViewportContainer.new()
	cadre.custom_minimum_size = Vector2(330, 230)
	cadre.stretch = true
	_apercu_vp = SubViewport.new()
	_apercu_vp.own_world_3d = true
	cadre.add_child(_apercu_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 9, 13)
	cam.fov = 45
	_apercu_vp.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 2, 0))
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
	_apercu.material_override = Formes.materiau()
	_apercu_vp.add_child(_apercu)
	droite.add_child(cadre)
	var ligne_toit := HBoxContainer.new()
	droite.add_child(ligne_toit)
	var choix_toit := OptionButton.new()
	for o in [["Toit de chaume", "toit_chaume"], ["Toit de tuiles", "toit_tuile"], ["Toit de bardeaux", "toit_bardeaux"], ["Pas de toit", ""]]:
		choix_toit.add_item(o[0])
		choix_toit.set_item_metadata(choix_toit.item_count - 1, o[1])
	choix_toit.selected = ["toit_chaume", "toit_tuile", "toit_bardeaux", ""].find(toit)
	choix_toit.item_selected.connect(func(k):
		toit = choix_toit.get_item_metadata(k)
		_changer())
	ligne_toit.add_child(choix_toit)
	var faite := Button.new()
	faite.text = "Faîtage : est-ouest" if sens == "x" else "Faîtage : nord-sud"
	faite.pressed.connect(func():
		sens = "z" if sens == "x" else "x"
		faite.text = "Faîtage : est-ouest" if sens == "x" else "Faîtage : nord-sud"
		_changer())
	ligne_toit.add_child(faite)
	_bilan = Label.new()
	_bilan.autowrap_mode = TextServer.AUTOWRAP_WORD
	_bilan.add_theme_font_size_override("font_size", 12)
	droite.add_child(_bilan)
	_erreurs = Label.new()
	_erreurs.autowrap_mode = TextServer.AUTOWRAP_WORD
	_erreurs.add_theme_font_size_override("font_size", 12)
	_erreurs.modulate = Color("f0a080")
	_erreurs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	droite.add_child(_erreurs)
	_valider = Button.new()
	_valider.text = "Dessiner le plan (%s)" % _cout_texte() if mode == "dessin" else "Lancer les travaux"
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
	if dx < 0 or dz < 0:
		for m in plan.modules:
			m.i = int(m.i) + (1 if dx < 0 else 0)
			m.j = int(m.j) + (1 if dz < 0 else 0)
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
	elif c >= 0 and dm.get("place", "case") == "case":
		pass
	if dm.get("famille", "") == "acces":
		m.c = orient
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


## Toit automatique : deux pans sur l'étage du haut (rectangle), refait à chaque changement.
func _refaire_toit() -> String:
	plan.modules = plan.modules.filter(func(m): return not Batiments.def(m.t).get("famille", "") in ["toit", "pignon"])
	if toit == "":
		return ""
	var haut := -1
	for m in plan.modules:
		if Batiments.def(m.t).get("famille", "") in ["sol", "acces"]:
			haut = maxi(haut, int(m.n))
	if haut < 0:
		return ""
	var cases := {}
	var clay := true
	for m in plan.modules:
		var f: String = Batiments.def(m.t).get("famille", "")
		if (int(m.n) == haut and f in ["sol", "acces"]) or (m.t == "escalier" and int(m.n) == haut - 1):
			cases[Vector2i(int(m.i), int(m.j))] = true      # la cage d'escalier fait partie de l'étage
		if int(m.n) == haut and f == "mur" and not str(m.t).contains("clayonnage"):
			clay = false
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-1, -1)
	for k in cases:
		lo = Vector2i(mini(lo.x, k.x), mini(lo.y, k.y))
		hi = Vector2i(maxi(hi.x, k.x), maxi(hi.y, k.y))
	if cases.size() != (hi.x - lo.x + 1) * (hi.y - lo.y + 1):
		return "Toit automatique : l'étage du haut doit former un rectangle."
	# le pignon prend la matière des murs du haut (la plus fréquente)
	var compte := {}
	for m in plan.modules:
		if int(m.n) == haut and Batiments.def(m.t).get("famille", "") == "mur":
			var mt := FormesBatiments.matiere(m.t)
			compte[mt] = int(compte.get(mt, 0)) + 1
	var mat_haut := "bois"
	for mt in compte:
		if int(compte[mt]) > int(compte.get(mat_haut, 0)):
			mat_haut = mt
	var pignon: String = {"clayonnage": "pignon_clayonnage", "colombage": "pignon_colombage", "brique": "pignon_brique",
		"pierre": "pignon_pierre", "pierre_taille": "pignon_pierre", "rondins": "pignon_rondins"}.get(mat_haut, "pignon_bois")
	if clay and toit == "toit_chaume" and compte.is_empty():
		pignon = "pignon_clayonnage"
	plan.modules.append_array(Batiments.toit_deux_pans(lo.x, lo.y, hi.x - lo.x + 1, hi.y - lo.y + 1, haut, toit, pignon, sens))
	return ""


func _changer(refaire_toit := true) -> void:
	var avis_toit := _refaire_toit() if refaire_toit else ""
	erreurs = Batiments.erreurs_plan(plan)
	if avis_toit != "":
		erreurs.push_front(avis_toit)
	var complexe := Batiments.plan_complexe(plan) if not plan.modules.is_empty() else false
	if complexe and not str(Donnees.construction.architecte.talent) in etat.talents:
		erreurs.append("Sans le talent Architecture, un plan reste simple : un seul niveau, 6 cases au plus.")
	var b := Batiments.bilan(plan)
	var mats := []
	for o in b.materiaux:
		mats.append("%d %s" % [int(b.materiaux[o]), Donnees.nom_objet(o).to_lower()])
	var heures := float(b.travail) * float(Donnees.construction.reglages.facteur_duree)
	_bilan.text = "%d x %d m · %d modules · environ %d h de travail\n%s" % [int(plan.w) * 2, int(plan.d) * 2, plan.modules.size(), roundi(heures), ", ".join(mats)]
	if mode == "agrandir":
		_bilan.text += "\nCe qui est déjà bâti et reste dans le plan est gardé ; ce que tu retires est démoli."
	_erreurs.text = "\n".join(erreurs.map(func(e): return "• " + str(e))) if not erreurs.is_empty() else "Plan bâtissable."
	_erreurs.modulate = Color("f0a080") if not erreurs.is_empty() else Color("a0e0a0")
	_valider.disabled = not erreurs.is_empty()
	_apercu.mesh = FormesBatiments.assembler({"w": plan.w, "d": plan.d}, plan.modules)
	if mode == "dessin":
		brouillon = plan.duplicate(true)
	_grille.queue_redraw()


func valider() -> void:
	if not erreurs.is_empty():
		return
	if mode == "dessin":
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
		match dm.get("ouverture", ""):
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
	if toit != "":
		for m in plan.modules:
			if Batiments.def(m.t).get("famille", "") == "toit" and int(m.n) == etage:
				var r := Rect2(o + Vector2(int(m.i), int(m.j)) * px, Vector2(px, px))
				_grille.draw_rect(r, Color(1.0, 0.85, 0.4, 0.08) if toit == "toit_chaume" else Color(0.9, 0.35, 0.2, 0.08))
	# survol
	if not _survol.is_empty():
		var i: int = _survol[0]
		var j: int = _survol[1]
		var c: int = _survol[2]
		if c < 0:
			_grille.draw_rect(Rect2(o + Vector2(i, j) * px, Vector2(px, px)), Color(1, 1, 1, 0.5), false, 2)
		else:
			var b := Batiments.bord_plan(i, j, c)
			_grille.draw_line(o + b[0] / 2.0 * px, o + b[1] / 2.0 * px, Color(1, 1, 0.6, 0.8), 4)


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
	var distances := [f.y, 1.0 - f.x, 1.0 - f.y, f.x]
	var c := -1
	var dmin := bord
	for k in 4:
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
