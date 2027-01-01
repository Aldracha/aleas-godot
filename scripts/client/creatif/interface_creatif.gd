class_name InterfaceCreatif
extends CanvasLayer
## L'interface du mode créatif : barre du haut (projet, grille, vue en coupe, heure), catalogue à vignettes en bas,
## réglages de ce qui est choisi à droite. Les actions elles-mêmes sont dans Creatif.

const FOND := Color(0.075, 0.085, 0.08, 0.93)
const DORE := Color("e8d8a8")
const PRESETS := [["voyageur", "Voyageur"], ["voyageuse", "Voyageuse"], ["garde", "Garde"], ["robot_0", "Villageois"], ["robot_1", "Villageoise"], ["robot_2", "Artisan"], ["robot_3", "Marchande"], ["veilleur", "Veilleur"], ["bandit", "Brigand"]]
const MURS_BAT := [["pierre", "Pierre"], ["pierre_taille", "Pierre taillée"], ["brique", "Briques"], ["colombage", "Colombage"], ["bois", "Bois"], ["rondins", "Rondins"], ["clayonnage", "Clayonnage"]]
const TOITS_BAT := [["toit_tuile", "Tuiles"], ["toit_bardeaux", "Bardeaux"], ["toit_chaume", "Chaume"]]
const DESSUS := [["toit_tuile", "Toit de tuiles"], ["toit_bardeaux", "Toit de bardeaux"], ["toit_chaume", "Toit de chaume"], ["terrasse", "Terrasse"], ["", "Ouvert (rien)"]]
const GARDES := [["bois", "En bois"], ["muret", "Muret"], ["creneaux", "Créneaux"], ["", "Aucun"]]
const ANGLES := [["", "Selon le mur"], ["bois", "Poteau de bois"], ["bois_large", "Gros poteau"], ["pierre", "Chaîne de pierre"], ["pierre_large", "Grosse chaîne"], ["aucun", "Aucun"]]
const DESSOUS := [["", "Arrondi"], ["consoles", "Consoles"]]
const BATTANTS := [["", "Selon la maison"], ["1", "Claire-voie"], ["2", "Ferrée"], ["4", "À croisillons"], ["8", "Ajourée"], ["sans", "Sans porte"]]
const VOLETS := [["", "Selon la place"], ["ouverts", "Ouverts"], ["fermes", "Fermés"], ["sans", "Aucun"]]
const VUES := [[-1, "Tout voir"], [9, "Sans les toits"], [0, "Rez-de-chaussée"], [1, "Jusqu'au 1er étage"], [2, "Jusqu'au 2e étage"], [-2, "Sous terre"]]
const BERGES := [[0, "Douces"], [1, "Normales"], [2, "Raides"]]
const SAISONS := [["printemps", "Printemps"], ["ete", "Été"], ["automne", "Automne"], ["hiver", "Hiver"]]

var c: Creatif
var rayon := "batiments"
var coller_maisons := true
var angles_droits := false
var mur_haut := 0.0                       # 0 : la hauteur du style
var mur_tours := true
var varier := true                     # plantes et rochers : angle et taille au hasard
var semis_rayon := 1.5                  # largeur du semis, bouton enfoncé
var route_larg := 0.0                   # 0 : la largeur habituelle du genre
var route_courbe := true
var route_place := true
var route_bord := ""
var maison_etages := 1
var maison_droits := true
var maison_sol := true
var maison_dessus := "toit_tuile"          # ce qui couvre une maison qu'on vient de fermer
var avancee := 1.0                        # « Étage qui avance » : de combien
var dessous := ""                         # et ce qui le porte : arrondi, ou consoles
var kit_mat := ""                         # les formes de mur du kit : matière, battant, encadrement, volets, auvent, balcon
var kit_battant := ""
var kit_cadre := ""
var kit_volets := ""
var kit_auvent := false
var kit_rampe := ""
var aimant := true                        # les pièces de bâtiment s'emboîtent
var pinceau_larg := 14.0                  # relief : largeur du pinceau, force, part du rond où il agit à plein
var pinceau_force := 1.0
var pinceau_dur := 0.25
var pinceau_cible_fixe := false           # aplanir : à cette hauteur, plutôt qu'à celle du premier clic
var pinceau_cible := 12.0
var eau_larg := 0.0                       # 0 : les mesures habituelles du genre
var eau_prof := 0.0
var eau_courbe := true
var chemin_larg := 1.8
var chemin_courbe := true
var mine_larg := 0.0
var mine_haut := 0.0
var mine_courbe := false
var mine_droits := false
var mine_roche := "fer"
var atelier: AtelierPnj
var fiche_modele: AtelierModele
var mesures: Label                        # F3

var _racine: Control
var _haut: PanelContainer
var _bas: PanelContainer
var _droite: PanelContainer
var _corps_droite: VBoxContainer
var _cartes: HFlowContainer
var _defil: ScrollContainer
var _options_rayon: HBoxContainer
var _familles: HFlowContainer             # les familles d'un rayon chargé
var _famille := {}                        # rayon -> famille montrée ("" : tout)
var _onglets := {}
var _cherche: LineEdit
var _aide: Label
var _vive: Label
var _toast: Label
var _t_toast := 0.0
var _t_vive := 0.0
var _voile: ColorRect
var _voile_texte: Label
var _nom: Label
var _b_annuler: Button
var _b_retablir: Button
var _b_choisir: Button
var _b_arbres: Button
var _o_vue: OptionButton
var _o_pas: OptionButton
var _l_heure: Label
var _choisies := {}                       # clé -> bouton de la carte
var _sale := false
var _signature := ""
var _maj: Array[Callable] = []
var _grand := false
var _marche_boite: Control
var _invite: Label
var _dialogue: DialogueCree
var _recents: Array = []
var _apercu: ApercuObjet
var _boite_question: Control


func _init(p: Creatif) -> void:
	c = p


func _ready() -> void:
	layer = 5
	_racine = Control.new()
	_racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_racine)
	_barre_du_haut()
	_catalogue()
	_inspecteur()
	_textes()
	_dialogue = DialogueCree.new()
	add_child(_dialogue)
	_voile = ColorRect.new()
	_voile.color = Color(0.06, 0.07, 0.065, 0.94)
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_voile)
	_voile_texte = Label.new()
	_voile_texte.text = "Construction de « %s »…" % c.creation.nom
	_voile_texte.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voile_texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_voile_texte.add_theme_font_size_override("font_size", 20)
	_voile.add_child(_voile_texte)


func chargement(fait: int, total: int) -> void:
	_voile_texte.text = "Construction de « %s »…  %d %%" % [c.creation.nom, roundi(100.0 * fait / maxi(1, total))]


func pret() -> void:
	_voile.queue_free()
	ouvrir_rayon(rayon)
	outil_change()
	a_rafraichir()
	message("Bouton droit tenu : regarder. Z Q S D : voler. E : monter, A : descendre.")


# ================================================================ petites pièces
static func style(fond := FOND, marge := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.set_corner_radius_all(6)
	s.set_content_margin_all(marge)
	return s


static func bouton(texte: String, f: Callable, astuce := "", bascule := false) -> Button:
	var b := Button.new()
	b.text = texte
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = bascule
	b.tooltip_text = astuce
	b.add_theme_font_size_override("font_size", 13)
	habiller(b)
	b.pressed.connect(f)
	return b


## Un bouton qui se voit sur les panneaux sombres.
static func habiller(b: Button) -> void:
	for x in [["normal", Color(0.19, 0.215, 0.2)], ["hover", Color(0.27, 0.3, 0.275)], ["pressed", Color(0.42, 0.37, 0.22)], ["hover_pressed", Color(0.47, 0.42, 0.26)], ["disabled", Color(0.13, 0.145, 0.135)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = x[1]
		s.set_corner_radius_all(4)
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(x[0], s)


static func texte(t: String, taille := 13, couleur := Color(1, 1, 1, 0.8)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taille)
	l.modulate = couleur
	return l


static func liste(choix: Array, actuel: Variant, f: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size", 13)
	o.fit_to_longest_item = false
	habiller(o)
	o.clip_text = true
	for k in choix.size():
		o.add_item(str(choix[k][1]))
		o.set_item_metadata(k, choix[k][0])
		if choix[k][0] == actuel:
			o.select(k)
	if not choix.any(func(x): return x[0] == actuel):
		o.select(-1)
	o.item_selected.connect(func(k): f.call(o.get_item_metadata(k)))
	return o


# ================================================================ barre du haut
func _barre_du_haut() -> void:
	_haut = PanelContainer.new()
	_haut.add_theme_stylebox_override("panel", style(FOND, 5))
	_haut.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_haut.offset_left = 6
	_haut.offset_right = -6
	_haut.offset_top = 6
	_racine.add_child(_haut)
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	_haut.add_child(l)
	var m := MenuButton.new()
	m.text = "Projet"
	m.flat = false
	m.focus_mode = Control.FOCUS_NONE
	habiller(m)
	m.add_theme_font_size_override("font_size", 13)
	for x in ["Enregistrer (Ctrl+S)", "Renommer…", "Enregistrer une copie…", "Ouvrir le dossier des projets", "Retour à l'accueil", "Mettre cette carte en jeu…"]:
		m.get_popup().add_item(x)
	m.get_popup().id_pressed.connect(_menu)
	l.add_child(m)
	_nom = texte(c.creation.nom, 14, DORE)
	_nom.custom_minimum_size.x = 70
	_nom.clip_text = true
	_nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(_nom)
	_b_annuler = bouton("Annuler", func(): _ctrl(KEY_Z), "Ctrl+Z")
	_b_retablir = bouton("Rétablir", func(): _ctrl(KEY_Y), "Ctrl+Y")
	l.add_child(_b_annuler)
	l.add_child(_b_retablir)
	l.add_child(VSeparator.new())
	_b_choisir = bouton("Choisir", func(): c.prendre("choisir"), "Choisir, déplacer et régler ce qui est posé (Échap)", true)
	l.add_child(_b_choisir)
	_b_arbres = bouton("Arbres", func(): c.prendre("choisir" if c.outil == "arbres" else "arbres"), "Cliquer un arbre ou un rocher de la carte l'enlève", true)
	l.add_child(_b_arbres)
	l.add_child(VSeparator.new())
	_o_pas = liste(Creatif.PAS.map(func(v): return [v, "Sans grille" if v == 0.0 else ("Grille %d cm" % roundi(v * 100.0) if v < 1.0 else "Grille %d m" % int(v))]), c.pas, func(v): c.pas = v)
	_o_pas.custom_minimum_size.x = 112
	_o_pas.tooltip_text = "Pas de la grille quand on pose, déplace ou trace."
	l.add_child(_o_pas)
	var oa := liste(Creatif.ANGLES.map(func(v): return [v, "Angle libre" if v == 0.0 else "Angle %d°" % int(v)]), c.pas_angle, func(v): c.pas_angle = v)
	oa.custom_minimum_size.x = 98
	oa.tooltip_text = "Pas de rotation."
	l.add_child(oa)
	_o_vue = liste(VUES, -1, func(v): c.regler_coupe(v))
	_o_vue.custom_minimum_size.x = 132
	_o_vue.tooltip_text = "Ôte les toits et les étages du dessus pour aménager l'intérieur."
	l.add_child(_o_vue)
	l.add_child(VSeparator.new())
	_l_heure = texte("")
	_l_heure.custom_minimum_size.x = 40
	l.add_child(_l_heure)
	var h := HSlider.new()
	h.focus_mode = Control.FOCUS_NONE
	h.min_value = 0
	h.max_value = 23.75
	h.step = 0.25
	h.value = c.creation.heure
	h.custom_minimum_size.x = 80
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.tooltip_text = "Heure du jour : les lanternes s'allument à la nuit."
	h.value_changed.connect(func(v):
		c.creation.heure = v
		_heure())
	l.add_child(h)
	_heure()
	var os := liste(SAISONS, "ete", func(v): c.regler_saison(v))
	os.custom_minimum_size.x = 92
	l.add_child(os)
	l.add_child(bouton("Marcher", func(): c.basculer_marche(), "À pied, à hauteur d'homme (V)"))
	l.add_child(bouton("Aide", _montrer_aide))


func _heure() -> void:
	_l_heure.text = "%d h %02d" % [int(c.creation.heure), roundi(fmod(c.creation.heure, 1.0) * 60.0)]


func _ctrl(k: Key) -> void:
	var e := InputEventKey.new()
	e.ctrl_pressed = true
	e.keycode = k
	c.touche(e)


func _menu(k: int) -> void:
	match k:
		0:
			c.enregistrer()
		1:
			demander("Nouveau nom du projet", c.creation.nom, func(t):
				c.creation.nom = t
				_nom.text = t
				c.enregistrer())
		2:
			demander("Nom de la copie", c.creation.nom + " (copie)", func(t):
				c.enregistrer(true)
				c.creation.nom = t
				c.creation.fichier = ""
				c.creation.jeu.erase("jouable")             # une copie ne remplace pas la carte en jeu
				_nom.text = t
				c.enregistrer()
				message("Tu travailles maintenant sur « %s »." % t))
		3:
			c.enregistrer(true)
			var d := Creation.dossier_a_cote()
			OS.shell_open(d if d != "" else ProjectSettings.globalize_path(Creation.DOSSIER))
		4:
			c.quitter()
		5:
			mise_en_jeu()


# ================================================================ catalogue
func _catalogue() -> void:
	_bas = PanelContainer.new()
	_bas.add_theme_stylebox_override("panel", style(FOND, 6))
	_bas.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bas.offset_left = 6
	_bas.offset_right = -6
	_bas.offset_bottom = -6
	_bas.offset_top = -6
	_bas.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_racine.add_child(_bas)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_bas.add_child(v)
	var onglets := HFlowContainer.new()
	onglets.add_theme_constant_override("h_separation", 3)
	onglets.add_theme_constant_override("v_separation", 3)
	v.add_child(onglets)
	for r in Creation.D().rayons:
		var b := bouton(str(r[1]), func(): ouvrir_rayon(r[0]), "", true)
		b.add_theme_font_size_override("font_size", 12)
		onglets.add_child(b)
		_onglets[r[0]] = b
	_cherche = LineEdit.new()
	_cherche.placeholder_text = "Chercher"
	_cherche.clear_button_enabled = true
	_cherche.custom_minimum_size.x = 130
	_cherche.add_theme_font_size_override("font_size", 12)
	_cherche.text_changed.connect(func(_t): _remplir())
	onglets.add_child(_cherche)
	onglets.add_child(bouton("Agrandir", func():
		_grand = not _grand
		_taille_catalogue(), "Plus ou moins de lignes"))
	onglets.add_child(bouton("Replier", basculer_catalogue, "Tab"))
	_familles = HFlowContainer.new()
	_familles.add_theme_constant_override("h_separation", 3)
	_familles.add_theme_constant_override("v_separation", 3)
	v.add_child(_familles)
	_options_rayon = HBoxContainer.new()
	_options_rayon.add_theme_constant_override("separation", 10)
	v.add_child(_options_rayon)
	_defil = ScrollContainer.new()
	_defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_defil)
	_cartes = HFlowContainer.new()
	_cartes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cartes.add_theme_constant_override("h_separation", 5)
	_cartes.add_theme_constant_override("v_separation", 5)
	_defil.add_child(_cartes)
	_taille_catalogue()


func _taille_catalogue() -> void:
	_defil.custom_minimum_size.y = 358 if _grand else 118
	_serrer.call_deferred()


## Le panneau du bas reprend sa hauteur la plus petite, posé en bas.
func _serrer() -> void:
	_bas.offset_top = -6
	_bas.offset_bottom = -6
	_taille_inspecteur()


func basculer_catalogue() -> void:
	_bas.visible = not _bas.visible
	_taille_inspecteur()
	if not _bas.visible:
		message("Catalogue replié : Tab pour le rouvrir.")


func masquer() -> void:
	_racine.visible = not _racine.visible


func ouvrir_rayon(r: String) -> void:
	rayon = r
	if _cherche.text != "":
		_cherche.text = ""
	_remplir()


func catalogue_change() -> void:
	if rayon in ["modeles", "batiments", "personnages", "perso", "maison", "murs"]:
		_remplir()


## Toutes les cartes d'un rayon : [[clé, nom], …].
func articles(r: String) -> Array:
	var l := []
	match r:
		"modeles":
			var B := Creation.bibliotheque()
			for k in B.size():
				l.append(["modele:%d" % k, str(B[k].nom)])
			var J := Creation.modeles_du_jeu()
			for k in J.size():
				l.append(["modele:jeu%d" % k, str(J[k].nom)])
		"batiments":
			for p in Donnees.construction.plans:
				l.append(["bat:" + str(p), str(Donnees.construction.plans[p].nom)])
		"maison":
			for s in Creation.D().murs:
				if Creation.D().murs[s].genre == "maison":
					l.append(["mur:" + str(s), str(Creation.D().murs[s].nom)])
			for x in Creation.D().panneaux:
				l.append(["pan:" + str(x[0]), str(x[1])])
			for x in Creation.D().formes_mur:
				l.append(["pan:kit:" + str(x), str(Creation.D().formes_mur[x].nom)])
			l.append_array(_mes_panneaux())
		"murs":
			for s in Creation.D().murs:
				if Creation.D().murs[s].genre != "maison":
					l.append(["mur:" + str(s), str(Creation.D().murs[s].nom)])
			for o in Creation.D().ouvertures:
				l.append(["ouv:" + str(o), str(Creation.D().ouvertures[o].nom)])
		"routes":
			for s in Creation.D().routes:
				l.append(["route:" + str(s), str(Creation.D().routes[s].nom)])
			l.append(["passage:chemin", "Passage vers une autre carte"])
		"relief":
			for s in Creation.D().pinceaux:
				l.append(["relief:" + str(s), str(Creation.D().pinceaux[s].nom)])
			for s in Creation.D().sols:
				l.append(["peindre:" + str(s[0]), str(s[1])])
		"eau":
			for s in Creation.D().eaux:
				l.append(["eau:" + str(s), str(Creation.D().eaux[s].nom)])
		"mines":
			l.append(["entree:mine", "Entrée de mine"])
			l.append(["passage:mine", "Passage vers une autre carte"])
			for s in Creation.D().galeries:
				l.append(["galerie:" + str(s), str(Creation.D().galeries[s].nom)])
			for s in ["terre", "gravier", "pave", "dalles", "sable"]:
				l.append(["chemin:" + str(s), {"terre": "Terre battue", "gravier": "Gravier", "pave": "Pavés", "dalles": "Dalles", "sable": "Sable"}[s] + " au sol d'une galerie"])
		"perso":
			for n in MesModeles.noms():
				if MesModeles.fiche(n).genre in ["mur", "cloture"]:
					l.append(["mur:perso:" + str(n), str(MesModeles.fiche(n).nom)])
			l.append_array(_mes_panneaux())
		"animaux":
			for E in [Donnees.elevage, Donnees.animaux, Donnees.faune]:
				for s in E.get("especes", {}):
					if not s in ["chien", "lapin_ferme"]:             # le chien : gris ou roux, au choix
						l.append(["pnj:bete_" + str(s), str(E.especes[s].nom)])
		"personnages":
			var B := Creation.bibliotheque()
			for k in B.size():
				if B[k].genre == "pnj":
					l.append(["modele:%d" % k, str(B[k].nom)])
			for p in PRESETS:
				l.append(["pnj:" + Apparence.habiller(p[0], str(p[1])), p[1]])
	for cle in Creation.D().catalogue:
		if Creation.D().catalogue[cle].rayon == r and not Creation.D().catalogue[cle].get("cache", false):
			l.append([cle, str(Creation.D().catalogue[cle].nom)])
	return l


## La famille d'une carte, dans les rayons qui en ont beaucoup ("" ailleurs).
func famille_de(r: String, cle: String) -> String:
	if r == "pieces":
		return str(Creation.D().catalogue.get(cle, {}).get("famille", ""))
	if r == "relief":
		return "Peindre le sol" if cle.begins_with("peindre:") else "Sculpter"
	if r != "maison":
		return ""
	if cle.begins_with("mur:"):
		return "Murs à tracer"
	if cle.begins_with("pan:perso:"):
		return "Mes panneaux"
	if cle in ["pan:avance", "pan:kit:balcon"]:
		return "Avancées et balcons"
	if cle.begins_with("pan:kit:"):
		return str(Creation.D().formes_mur[cle.substr(8)].groupe)
	return "Panneaux"


## Les boutons des familles, au-dessus des cartes.
func _montrer_familles(l: Array) -> void:
	for x in _familles.get_children():
		x.queue_free()
	var F := []
	for a in l:
		var f := famille_de(rayon, a[0])
		if f != "" and not f in F:
			F.append(f)
	_familles.visible = F.size() > 1
	if not _familles.visible:
		return
	if not _famille.get(rayon, "") in F:
		_famille[rayon] = ""
	for f in [""] + F:
		var b := bouton("Tout" if f == "" else f, func():
			_famille[rayon] = f
			_remplir(), "", true)
		b.add_theme_font_size_override("font_size", 11)
		b.set_pressed_no_signal(_famille.get(rayon, "") == f)
		_familles.add_child(b)


## Une forme de mur du kit, avec les réglages du rayon : « kit:porte_ronde|brique|2|pierre ».
func panneau_kit(forme: String) -> String:
	var q := PanneauxKit.lire(forme)
	if q.is_empty():
		return forme
	var a := ""
	var b := ""
	match str(q.F.get("o", "")):
		"porte":
			a = kit_battant
			b = kit_rampe if q.id == "balcon" else kit_cadre
		"fenetre" when q.F.has("cadre"):
			a = kit_volets
			b = "auvent" if kit_auvent else ""
	return PanneauxKit.ecrire(q.id, kit_mat, a, b)


## Un par un : les panneaux de mur ajoutés par le joueur.
func _mes_panneaux() -> Array:
	var l := []
	for n in MesModeles.noms():
		var F := MesModeles.fiche(n)
		if F.genre == "mur" or F.genre in MesModeles.OUVERTURES:
			l.append(["pan:perso:" + str(n), str(F.nom) + (" (un panneau)" if F.genre == "mur" else "")])
	return l


func _remplir() -> void:
	for x in _cartes.get_children():
		x.queue_free()
	_choisies.clear()
	c.vignettes.vider()
	_defil.scroll_vertical = 0
	var q := Donnees._simplifier(_cherche.text)
	for r in _onglets:
		_onglets[r].set_pressed_no_signal(r == rayon and q == "")
	_options()
	var l := []
	if q != "":
		for r in Creation.D().rayons:
			for a in articles(r[0]):
				if Donnees._simplifier(a[1]).contains(q) and not l.any(func(x): return x[0] == a[0]):
					l.append(a)
		_familles.visible = false
	else:
		l = articles(rayon)
		_montrer_familles(l)
		if _famille.get(rayon, "") != "":
			l = l.filter(func(a): return famille_de(rayon, a[0]) == _famille[rayon])
		match rayon:
			"batiments":
				_cartes.add_child(_carte_plus("Nouveau bâtiment", func(): c.dessiner(0)))
			"perso":
				_cartes.add_child(_carte_plus("Ajouter un modèle 3D", ajouter_modele))
			"personnages":
				_cartes.add_child(_carte_plus("Nouveau personnage", func(): editer_pnj(0)))
	if l.is_empty() and rayon == "perso" and q == "":
		_cartes.add_child(texte("Tes propres modèles, faits dans Blender : objets, panneaux de mur, clôtures, outils. Glisse un fichier .glb sur la fenêtre, ou clique « Ajouter un modèle 3D ».", 13))
	elif l.is_empty():
		_cartes.add_child(texte("Rien ici pour l'instant." if q != "" else "Choisis des éléments posés, puis « Ranger dans mes modèles » : ils apparaîtront ici, prêts à être reposés.", 13))
	for a in l:
		_cartes.add_child(_carte(a[0], a[1]))


func _carte_plus(nom: String, f: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	habiller(b)
	b.custom_minimum_size = Vector2(96, 114)
	b.text = "+\n" + nom
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", DORE)
	b.pressed.connect(f)
	return b


func _carte(cle: String, nom: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	habiller(b)
	b.custom_minimum_size = Vector2(96, 114)
	b.tooltip_text = nom
	b.set_pressed_no_signal(_cle_outil() == cle)
	var im := TextureRect.new()
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.position = Vector2(8, 3)
	im.size = Vector2(80, 80)
	b.add_child(im)
	var l := texte(nom, 11, Color(1, 1, 1, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.max_lines_visible = 2
	l.add_theme_constant_override("line_spacing", -3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(3, 80)
	l.size = Vector2(90, 33)
	b.add_child(l)
	b.pressed.connect(func(): choisir_article(cle))
	b.mouse_entered.connect(func(): _apercu.montrer(cle, nom))
	b.mouse_exited.connect(func(): _apercu.lacher())
	var ref: WeakRef = weakref(im)
	c.vignettes.demander(cle, func(t: Texture2D):
		var x: TextureRect = ref.get_ref()
		if x:
			x.texture = t)
	_choisies[cle] = b
	return b


func _cle_outil() -> String:
	match c.outil:
		"poser": return c.cle
		"mur": return "mur:" + c.cle
		"route": return "route:" + c.cle
		"ouverture": return "ouv:" + c.cle
		"panneau": return "pan:" + c.cle
		"relief": return "relief:" + c.cle
		"peindre": return "peindre:" + c.cle
		"eau": return "eau:" + c.cle
		"galerie": return "galerie:" + c.cle
		"chemin": return "chemin:" + c.cle
	return ""


func choisir_article(cle: String) -> void:
	if _cle_outil() == cle:
		c.prendre("choisir")
	elif cle.begins_with("mur:"):
		c.prendre("mur", cle.substr(4))
		mur_haut = 0.0
		_options()
	elif cle.begins_with("route:"):
		c.prendre("route", cle.substr(6))
		route_larg = 0.0
		_options()
	elif cle.begins_with("relief:") or cle.begins_with("peindre:"):
		c.prendre(cle.get_slice(":", 0), cle.get_slice(":", 1))
		_options()
	elif cle.begins_with("eau:"):
		c.prendre("eau", cle.substr(4))
		eau_larg = 0.0
		eau_prof = 0.0
		_options()
	elif cle.begins_with("galerie:"):
		c.prendre("galerie", cle.substr(8))
		mine_larg = 0.0
		mine_haut = 0.0
		_options()
	elif cle.begins_with("chemin:"):
		c.prendre("chemin", cle.substr(7))
		_options()
		if c.vue.mines.galeries.is_empty() and c.vue.mines.entrees.is_empty():
			message("Creuse d'abord une galerie : le chemin se pose sur son sol.")
	elif cle.begins_with("ouv:"):
		c.prendre("ouverture", cle.substr(4))
	elif cle.begins_with("pan:"):
		c.prendre("panneau", cle.substr(4))
		_options()
	else:
		c.prendre("poser", cle)


var _l_pinceau: SpinBox


func regler_pinceau(v: float) -> void:
	pinceau_larg = clampf(v, 2.0, 120.0)
	if is_instance_valid(_l_pinceau):
		_l_pinceau.set_value_no_signal(pinceau_larg)


func compter(cle: String) -> void:
	if not cle in _recents:
		_recents.push_front(cle)


## Les réglages propres à un rayon, au-dessus des cartes.
func _options() -> void:
	for x in _options_rayon.get_children():
		x.queue_free()
	var coche := func(t: String, v: bool, f: Callable, astuce := "") -> void:
		var b := CheckButton.new()
		b.text = t
		b.button_pressed = v
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = astuce
		b.add_theme_font_size_override("font_size", 12)
		b.toggled.connect(f)
		_options_rayon.add_child(b)
	var choix := func(nom: String, l: Array, v: Variant, f: Callable) -> void:
		_options_rayon.add_child(texte(nom, 12))
		var o := liste(l, v, f)
		o.custom_minimum_size.x = 132
		_options_rayon.add_child(o)
	_options_rayon.visible = rayon in ["batiments", "maison", "murs", "routes", "relief", "eau", "mines", "arbres", "nature", "rochers", "modeles", "perso", "pieces"] and _cherche.text == ""
	_serrer.call_deferred()
	match rayon:
		"batiments":
			coche.call("Coller aux maisons voisines", coller_maisons, func(v): coller_maisons = v, "Près d'une maison, la nouvelle vient s'aligner contre elle.")
		"maison" when c.outil == "panneau" and c.cle == "avance":
			_options_rayon.add_child(texte("Avance de", 12))
			_options_rayon.add_child(_nombre(avancee, 0.25, 2.0, 0.25, "m", func(v): avancee = v))
			choix.call("Porté par", DESSOUS, dessous, func(v): dessous = v)
			_options_rayon.add_child(texte("Clique un mur à l'étage : tout le côté avance, le toit suit. Reclique : il recule.", 12, Color(1, 1, 1, 0.55)))
		"maison" when c.outil == "panneau" and PanneauxKit.est(c.cle):
			var F: Dictionary = PanneauxKit.lire(c.cle).get("F", {})
			choix.call("Matière", [["", "Celle du mur"], ["colombage", "Enduit"], ["pierre", "Moellons"], ["pierre_taille", "Pierre taillée"], ["brique", "Briques"], ["bois", "Planches"]], kit_mat, func(v): kit_mat = v)
			match str(F.get("o", "")):
				"porte":
					choix.call("Porte", BATTANTS, kit_battant, func(v): kit_battant = v)
					if c.cle == "kit:balcon":
						choix.call("Balcon", [["", "Balustres"], ["croisillons", "Croisillons"]], kit_rampe, func(v): kit_rampe = v)
					else:
						choix.call("Encadrement", [["", "En bois"], ["pierre", "En pierre"]], kit_cadre, func(v): kit_cadre = v)
				"fenetre" when F.has("cadre"):
					choix.call("Volets", VOLETS, kit_volets, func(v): kit_volets = v)
					coche.call("Auvent", kit_auvent, func(v): kit_auvent = v, "Un petit toit de planches au-dessus.")
			_options_rayon.add_child(texte("Clique un panneau. Maj : tout le côté.", 12, Color(1, 1, 1, 0.55)))
		"pieces":
			coche.call("Aimant", aimant, func(v): aimant = v, "Les pièces s'emboîtent sur les murs et entre elles, tous les 2 m. Alt tenue : libre.")
			_options_rayon.add_child(texte("Les pièces du kit une par une, à emboîter. Alt tenue : pose libre. Molette ou R : tourner.", 12, Color(1, 1, 1, 0.55)))
		"maison":
			coche.call("Angles droits", maison_droits, func(v): maison_droits = v, "Chaque mur d'équerre avec le premier. Maj tenue : par pas de 15°.")
			_options_rayon.add_child(texte("Étages", 12))
			_options_rayon.add_child(_nombre(maison_etages, 1, 5, 1, "", func(v): maison_etages = int(v)))
			coche.call("Plancher", maison_sol, func(v): maison_sol = v, "Quand le mur se referme : un sol à chaque étage.")
			_options_rayon.add_child(texte("Dessus", 12))
			var o := liste(DESSUS, maison_dessus, func(v): maison_dessus = v)
			o.custom_minimum_size.x = 140
			_options_rayon.add_child(o)
			_options_rayon.add_child(texte("Tire les murs, reviens au premier point : la maison se ferme. Maj + clic avec un panneau : tout le côté.", 12, Color(1, 1, 1, 0.55)))
		"murs":
			coche.call("Angles droits", angles_droits, func(v): angles_droits = v, "Maj tenue : par pas de 15°.")
			coche.call("Tours aux angles (rempart)", mur_tours, func(v): mur_tours = v)
			_options_rayon.add_child(texte("Hauteur", 12))
			var S: Dictionary = Creation.D().murs.get(c.cle if c.outil == "mur" else "muret", {})
			var s := _nombre(mur_haut if mur_haut > 0.0 else float(S.get("haut", 1.0)), 0.3, 20.0, 0.1, "m", func(v): mur_haut = v)
			_options_rayon.add_child(s)
			_options_rayon.add_child(texte("Clique chaque angle ; clic droit ou Entrée pour finir ; reviens au premier point pour fermer.", 12, Color(1, 1, 1, 0.55)))
		"arbres", "nature", "rochers":
			coche.call("Varier l'angle et la taille", varier, func(v):
				varier = v
				c.varier(), "Deux plantes voisines ne se ressemblent plus.")
			_options_rayon.add_child(texte("Largeur du semis", 12))
			_options_rayon.add_child(_nombre(semis_rayon * 2.0, 0.0, 30.0, 0.5, "m", func(v): semis_rayon = v * 0.5))
			_options_rayon.add_child(texte("Un clic en pose une. Bouton enfoncé : tu sèmes en bougeant la souris.", 12, Color(1, 1, 1, 0.55)))
		"routes":
			_options_rayon.add_child(texte("Largeur", 12))
			var G: Dictionary = Creation.D().routes.get(c.cle if c.outil == "route" else "terre", {})
			_options_rayon.add_child(_nombre(route_larg if route_larg > 0.0 else float(G.get("larg", 3.0)), 0.8, 24.0, 0.2, "m", func(v): route_larg = v))
			coche.call("Souple", route_courbe, func(v): route_courbe = v, "Le tracé ondule par tes points. Sinon : des bouts droits, aux angles arrondis.")
			coche.call("Boucle remplie : une place", route_place, func(v): route_place = v, "Quand tu reviens au premier point.")
			_options_rayon.add_child(texte("Bordure", 12))
			var lb := liste(Creation.D().bordures, route_bord, func(v): route_bord = v)
			lb.custom_minimum_size.x = 130
			_options_rayon.add_child(lb)
			_options_rayon.add_child(texte("Dessine bouton enfoncé, ou clique point par point.", 12, Color(1, 1, 1, 0.55)))
		"relief":
			_options_rayon.add_child(texte("Largeur", 12))
			_l_pinceau = _nombre(pinceau_larg, 2.0, 120.0, 1.0, "m", func(v): pinceau_larg = v)
			_options_rayon.add_child(_l_pinceau)
			if c.outil != "relief" or c.cle != "rampe":
				_options_rayon.add_child(texte("Force", 12))
				_options_rayon.add_child(_nombre(pinceau_force * 100.0, 10.0, 400.0, 10.0, "%", func(v): pinceau_force = v / 100.0))
			_options_rayon.add_child(texte("Bord", 12))
			var ob := liste([[0.0, "Très doux"], [0.25, "Doux"], [0.6, "Net"], [0.92, "Abrupt"]], pinceau_dur, func(v): pinceau_dur = v)
			ob.custom_minimum_size.x = 104
			_options_rayon.add_child(ob)
			if c.outil == "relief" and c.cle == "aplanir":
				coche.call("À une hauteur fixe", pinceau_cible_fixe, func(v):
					pinceau_cible_fixe = v
					_options.call_deferred(), "Sinon : à la hauteur du sol là où tu cliques.")
				if pinceau_cible_fixe:
					_options_rayon.add_child(_nombre(pinceau_cible, -20.0, 300.0, 0.5, "m", func(v): pinceau_cible = v))
			_options_rayon.add_child(texte({"rampe": "Appuie au départ, tire, lâche à l'arrivée : une pente régulière entre les deux.", "monter": "Bouton enfoncé : le sol monte. Ctrl tenue : il descend."}.get(c.cle if c.outil == "relief" else "", "Bouton enfoncé, comme un pinceau. Alt + molette : sa largeur."), 12,
				Color(1, 1, 1, 0.55)))
		"eau":
			var G: Dictionary = Creation.D().eaux.get(c.cle if c.outil == "eau" else "riviere", {})
			if not G.get("plein", false):
				_options_rayon.add_child(texte("Largeur", 12))
				_options_rayon.add_child(_nombre(eau_larg if eau_larg > 0.0 else float(G.larg), 0.8, 60.0, 0.2, "m", func(v): eau_larg = v))
			_options_rayon.add_child(texte("Profondeur", 12))
			_options_rayon.add_child(_nombre(eau_prof if eau_prof > 0.0 else float(G.prof), 0.2, 20.0, 0.1, "m", func(v): eau_prof = v))
			coche.call("Souple", eau_courbe, func(v): eau_courbe = v, "Les rives ondulent par tes points. Sinon : des bouts droits.")
			_options_rayon.add_child(texte("Fais le tour du lac ; il se referme tout seul." if G.get("plein", false) or G.get("boucle", false) else "Dessine bouton enfoncé, ou point par point. L'eau coule vers le bas ; elle rejoint une autre eau si tu finis dedans.", 12, Color(1, 1, 1, 0.55)))
		"mines" when c.outil == "galerie":
			var G: Dictionary = Creation.D().galeries.get(c.cle, {})
			if not G.get("plein", false):
				_options_rayon.add_child(texte("Largeur", 12))
				_options_rayon.add_child(_nombre(mine_larg if mine_larg > 0.0 else float(G.larg), 1.2, 12.0, 0.1, "m", func(v): mine_larg = v))
			_options_rayon.add_child(texte("Hauteur", 12))
			_options_rayon.add_child(_nombre(mine_haut if mine_haut > 0.0 else float(G.haut), 1.8, 20.0, 0.1, "m", func(v): mine_haut = v))
			coche.call("Angles réguliers", mine_droits, func(v): mine_droits = v, "Par pas de 45°. Maj tenue : par pas de 15°.")
			coche.call("Souple", mine_courbe, func(v): mine_courbe = v, "La galerie ondule par tes points.")
			_options_rayon.add_child(texte("Fais le tour de la salle." if G.get("plein", false) else "Clique chaque angle. Ctrl + molette : monter ou descendre.", 12, Color(1, 1, 1, 0.55)))
		"mines" when c.outil == "chemin":
			_options_rayon.add_child(texte("Largeur", 12))
			_options_rayon.add_child(_nombre(chemin_larg, 0.6, 12.0, 0.1, "m", func(v): chemin_larg = v))
			coche.call("Souple", chemin_courbe, func(v): chemin_courbe = v, "Le chemin ondule par tes points.")
			_options_rayon.add_child(texte("Clique le long de la galerie : le chemin suit le sol, même en pente. Ou choisis une galerie, puis « Y poser un chemin ».", 12, Color(1, 1, 1, 0.55)))
		"mines":
			choix.call("Roche", Creation.D().roches, mine_roche, func(v): mine_roche = v)
			_options_rayon.add_child(bouton("Remonter au jour" if c.vue.sous else "Voir sous terre", func():
				c.prendre("choisir")
				c.regler_coupe(-1 if c.vue.sous else -2)
				_options.call_deferred()))
			if c.vue.sous and c.vue.mines.profondeur_max() > 1:
				choix.call("Montrer", [[0, "Tous les niveaux"]] + range(1, c.vue.mines.profondeur_max() + 1).map(func(k): return [k, "Le niveau %d et dessous" % k]), c.vue.mines.niveau_vu, func(k):
					c.vue.mines.niveau_vu = k
					c.vue.mines._cacher())
			_options_rayon.add_child(texte("Pose d'abord une entrée au pied d'une pente, puis trace les galeries comme des murs.", 12, Color(1, 1, 1, 0.55)))
		"perso":
			_options_rayon.add_child(bouton("Régler le modèle choisi", func():
				var n := c.cle.trim_prefix("perso:")
				if not c.cle.begins_with("perso:") or not MesModeles.existe(n):
					message("Choisis d'abord un de tes modèles 3D.")
					return
				regler_modele(n)))
			_options_rayon.add_child(bouton("Ouvrir le dossier", func(): MesModeles.montrer_dossier()))
			_options_rayon.add_child(texte("Glisse un fichier .glb sur la fenêtre pour l'ajouter. Un fichier enregistré de nouveau se met à jour tout seul.", 12, Color(1, 1, 1, 0.6)))
		"modeles":
			_options_rayon.add_child(texte("Tes modèles servent dans tous tes projets.", 12, Color(1, 1, 1, 0.6)))
			_options_rayon.add_child(bouton("Supprimer le modèle choisi", func():
				var k := c.cle.trim_prefix("modele:")
				if c.outil != "poser" or not c.cle.begins_with("modele:") or k.begins_with("jeu"):
					message("Choisis d'abord un de tes modèles.")
					return
				var L := Creation.bibliotheque()
				var nom := str(L[int(k)].nom)
				confirmer("Supprimer le modèle « %s » ? Ce qui est déjà posé reste." % nom, func():
					L.remove_at(int(k))
					Creation.garder_bibliotheque(L)
					Vignettes.oublier("modele:")
					c.prendre("choisir")
					_remplir())))


## Un nombre à part du catalogue (AtelierModele).
static func _nombre_libre(v: float, mini: float, maxi_: float, pas: float, suffixe: String, f: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = mini
	s.max_value = maxi_
	s.step = pas
	s.value = v
	s.suffix = suffixe
	s.get_line_edit().text_submitted.connect(func(_t): s.get_line_edit().release_focus())
	s.value_changed.connect(f)
	return s


func _nombre(v: float, mini: float, maxi_: float, pas: float, suffixe: String, f: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = mini
	s.max_value = maxi_
	s.step = pas
	s.value = v
	s.suffix = suffixe
	s.add_theme_font_size_override("font_size", 12)
	s.get_line_edit().add_theme_font_size_override("font_size", 12)
	s.get_line_edit().text_submitted.connect(func(_t): s.get_line_edit().release_focus())
	s.value_changed.connect(f)
	return s


# ================================================================ outil et textes
func outil_change() -> void:
	_b_choisir.set_pressed_no_signal(c.outil == "choisir")
	_b_arbres.set_pressed_no_signal(c.outil == "arbres")
	var ici := _cle_outil()
	for k in _choisies:
		_choisies[k].set_pressed_no_signal(k == ici)
	if rayon in ["maison", "relief", "eau", "mines"] and _options_rayon:
		_options()
	match c.outil:
		"panneau" when c.cle == "avance":
			_aide.text = "Clique le mur d'un étage : tout ce côté avance sur la rue · clic droit : arrêter"
		"poser" when c.cle.begins_with("nature:"):
			_aide.text = "Clic : poser · tirer bouton enfoncé : semer · molette ou R : tourner · Alt+molette : taille · clic droit : arrêter"
		"poser" when aimant and FormesCreation.fiche(c.cle).has("aimant"):
			_aide.text = "Clic : poser, emboîté · Alt tenue : libre · molette ou R : tourner · Ctrl+molette : hauteur · clic droit : arrêter"
		"poser":
			_aide.text = "Clic : poser · molette ou R : tourner · Ctrl+molette : hauteur · Alt+molette : taille · clic droit : arrêter"
		"panneau":
			_aide.text = "Clique un panneau de mur, dans une maison ou un bâtiment, pour le changer · Maj : tout le côté · clic droit : arrêter"
		"mur":
			_aide.text = "Clic, ou tirer bouton enfoncé : ajouter un angle · clic droit ou Entrée : finir · sur le premier point : fermer · Maj : angles réguliers"
		"relief" when c.cle == "rampe":
			_aide.text = "Appuyer au départ, tirer, lâcher à l'arrivée · Alt+molette : largeur · clic droit : arrêter"
		"relief", "peindre":
			_aide.text = "Bouton enfoncé : appliquer · Ctrl : l'inverse (monter, creuser) · Alt+molette : largeur du pinceau · clic droit : arrêter"
		"eau":
			_aide.text = "Tirer bouton enfoncé : dessiner d'un trait · clic : ajouter un point · clic droit ou Entrée : finir · Maj : angles réguliers"
		"galerie":
			_aide.text = "Clic : ajouter un angle · Ctrl+molette ou Page haut, Page bas : monter, descendre · clic droit ou Entrée : finir · Maj : angles réguliers · Alt : sans s'accrocher"
		"chemin":
			_aide.text = "Clic sur le sol d'une galerie : ajouter un point · clic droit ou Entrée : finir · premier point : une place · Alt : sans s'accrocher au milieu"
		"poser" when c.cle.begins_with("passage:"):
			_aide.text = "Clic au bout du chemin : poser le passage, tourné vers l'extérieur · molette ou R : tourner · clic droit : arrêter"
		"poser" when c.cle.begins_with("entree:"):
			_aide.text = "Clic au pied d'une pente : poser l'entrée, tournée vers la montagne · molette ou R : tourner · clic droit : arrêter"
		"route":
			_aide.text = "Tirer bouton enfoncé : dessiner d'un trait · clic : ajouter un point · clic droit ou Entrée : finir · premier point : une place · Maj : angles réguliers · Alt : sans s'accrocher"
		"ouverture":
			_aide.text = "Clique sur un mur, un rempart ou une clôture pour y ouvrir ce passage · clic droit : arrêter"
		"arbres":
			_aide.text = "Clique un arbre, un buisson ou un rocher de la carte pour l'enlever · clic droit : arrêter"
		_:
			_aide.text = "Clic : choisir, faire glisser · Ctrl+clic : plusieurs · flèches : pousser · T : flèches ou anneaux · Suppr · Ctrl+D : dupliquer · F : s'approcher"


func _textes() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_TOP_LEFT)
	v.position = Vector2(10, 52)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(v)
	_aide = texte("", 12, Color(1, 1, 1, 0.9))
	for l in [_aide]:
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	v.add_child(_aide)
	mesures = texte("", 12, Color(1, 1, 1, 0.9))
	mesures.add_theme_constant_override("outline_size", 5)
	mesures.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	mesures.visible = false
	v.add_child(mesures)
	_vive = texte("", 18, DORE)
	_vive.add_theme_constant_override("outline_size", 6)
	_vive.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	v.add_child(_vive)
	_toast = texte("", 15, Color("ffe9b0"))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.position.y = 84
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_toast)
	_apercu = ApercuObjet.new()
	_apercu.position = Vector2(10, 96)
	_racine.add_child(_apercu)
	# la promenade : un point au milieu, et ce qu'on peut faire
	_marche_boite = Control.new()
	_marche_boite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marche_boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marche_boite.visible = false
	add_child(_marche_boite)
	var pt := texte("·", 26)
	pt.set_anchors_preset(Control.PRESET_CENTER)
	pt.position = Vector2(-4, -20)
	_marche_boite.add_child(pt)
	_invite = texte("", 16, DORE)
	_invite.set_anchors_preset(Control.PRESET_CENTER)
	_invite.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_invite.position.y = 36
	_invite.add_theme_constant_override("outline_size", 6)
	_invite.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_marche_boite.add_child(_invite)
	var am := texte("Z Q S D : marcher · Maj : courir · Espace : sauter · E : parler · V : reprendre le vol", 12, Color(1, 1, 1, 0.75))
	am.position = Vector2(12, 10)
	_marche_boite.add_child(am)


func message(t: String) -> void:
	_toast.text = t
	_t_toast = 4.5


func aide_vive(t: String) -> void:
	_vive.text = t
	_t_vive = 0.8


func _process(delta: float) -> void:
	if mesures.visible:
		mesures.text = "%d images par seconde · %d dessins · %d milliers de triangles · %d lumières sur %d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Flamme.allumees, maxi(0, Flamme.budget)]
	_t_toast -= delta
	_toast.modulate.a = clampf(_t_toast, 0.0, 1.0)
	_t_vive -= delta
	if _t_vive <= 0.0 and _vive.text != "":
		_vive.text = ""
	if _sale and c.pret:
		_sale = false
		_rafraichir()


func a_rafraichir() -> void:
	_sale = true


func saisie() -> bool:
	if atelier != null or fiche_modele != null or not visible or _boite_question != null:
		return true
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func survolee() -> bool:
	return get_viewport().gui_get_hovered_control() != null


# ================================================================ ce qui est choisi : réglages
func _inspecteur() -> void:
	_droite = PanelContainer.new()
	_droite.add_theme_stylebox_override("panel", style())
	_droite.anchor_left = 1.0
	_droite.anchor_right = 1.0
	_droite.offset_left = -6
	_droite.offset_right = -6
	_droite.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_droite.custom_minimum_size.x = 292
	_droite.offset_top = 52
	_droite.visible = false
	_racine.add_child(_droite)
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_droite.add_child(s)
	_corps_droite = VBoxContainer.new()
	_corps_droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corps_droite.add_theme_constant_override("separation", 5)
	s.add_child(_corps_droite)
	_corps_droite.minimum_size_changed.connect(_taille_inspecteur)


func _taille_inspecteur() -> void:
	var place := _racine.size.y - 52.0 - (_bas.size.y + 18.0 if _bas.visible else 12.0) - 16.0
	(_corps_droite.get_parent() as ScrollContainer).custom_minimum_size.y = clampf(_corps_droite.get_combined_minimum_size().y, 40.0, maxf(140.0, place))
	_droite.set_deferred("size", Vector2(292, 0))


func _rafraichir() -> void:
	_b_annuler.disabled = c.creation.histoire.is_empty()
	_b_retablir.disabled = c.creation.futur.is_empty()
	for k in VUES.size():
		if VUES[k][0] == (-2 if c.vue.sous else c.vue.coupe):
			_o_vue.select(k)
	var sig := ""
	for id in c.selection:
		var e: Dictionary = c.creation.elements.get(id, {})
		if e.get("g", "") == "mur" and FormesMaison.est(e):
			sig += str([e.get("ferme"), e.get("y") != null, e.get("sur"), e.get("toit"), e.get("niveaux"), FormesMaison.rectangle(FormesMurs.points(e)), e.get("pignons"), c.creation.etages_sur(id).size()])
		if Routes.trace(e):
			sig += str([e.get("genre"), e.get("etais"), e.get("ferme"), e.get("plein"), (e.get("ys", []) as Array).size()])
		if e.get("g", "") == "route":
			sig += str([e.get("ferme"), e.get("plein"), e.get("genre")])
		sig += "%d %s %s/" % [id, e.get("g", ""), str([e.get("c", ""), e.get("style", ""), e.get("ouv", []).size(), (e.get("points", []) as Array).size(), e.has("alt"), e.get("tours", {}).keys()]) if e.get("g", "") != "batiment" else str(e.get("modules", []).size())]
	if c.poignee.has("ouv") and c.selection.size() == 1:
		var l: Array = c.creation.elements[c.selection[0]].get("ouv", [])
		sig += str(l[c.poignee.ouv].t) if int(c.poignee.ouv) < l.size() else ""
	sig += str(c.poignee)
	if sig != _signature:
		_signature = sig
		_construire_inspecteur()
	else:
		for f in _maj:
			f.call()


func _construire_inspecteur() -> void:
	for x in _corps_droite.get_children():
		_corps_droite.remove_child(x)
		x.queue_free()
	_maj.clear()
	_droite.visible = not c.selection.is_empty()
	if c.selection.is_empty():
		return
	if c.selection.size() > 1:
		_titre("%d éléments choisis" % c.selection.size())
		_ligne_boutons([["Tourner de %d°" % int(maxf(c.pas_angle, 1.0)), func(): c.pivoter(maxf(c.pas_angle, 1.0))], ["Ranger dans mes modèles", _ranger]])
		return
	var id: int = c.selection[0]
	match str(c.creation.elements[id].g):
		"objet": _regler_objet(id)
		"batiment": _regler_batiment(id)
		"mur": _regler_mur(id)
		"route": _regler_route(id)
		"eau": _regler_eau(id)
		"galerie": _regler_galerie(id)
		"entree": _regler_entree(id)
		"passage": _regler_passage(id)
		"pnj": _regler_pnj(id)


func _e(id: int) -> Dictionary:
	return c.creation.elements.get(id, {})


func _titre(t: String, communs := true) -> void:
	var l := texte(t, 15, DORE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_corps_droite.add_child(l)
	if communs:
		_ligne_boutons([["Dupliquer", c.dupliquer], ["Supprimer", func():
			c.poignee = {}
			c.supprimer()]])


func _ligne(nom: String, ctrl: Control) -> void:
	var l := HBoxContainer.new()
	var t := texte(nom, 12)
	t.custom_minimum_size.x = 104
	l.add_child(t)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(ctrl)
	_corps_droite.add_child(l)


func _ligne_boutons(bs: Array) -> void:
	var l := HBoxContainer.new()
	for x in bs:
		var b := bouton(x[0], x[1])
		b.add_theme_font_size_override("font_size", 12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.tooltip_text = x[0]
		l.add_child(b)
	_corps_droite.add_child(l)


## Un nombre lié à l'élément : lire() rend sa valeur, ecrire(v) la change.
func _champ(nom: String, lire: Callable, ecrire: Callable, mini: float, maxi_: float, pas: float, suffixe := "") -> void:
	var s := _nombre(float(lire.call()), mini, maxi_, pas, suffixe, func(v): ecrire.call(v))
	_ligne(nom, s)
	_maj.append(func(): if is_instance_valid(s) and not s.get_line_edit().has_focus(): s.set_value_no_signal(float(lire.call())))


func _coche(nom: String, lire: Callable, ecrire: Callable, astuce := "") -> void:
	var b := CheckButton.new()
	b.text = nom
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = astuce
	b.add_theme_font_size_override("font_size", 12)
	b.button_pressed = bool(lire.call())
	b.toggled.connect(func(v): ecrire.call(v))
	_corps_droite.add_child(b)
	_maj.append(func(): if is_instance_valid(b): b.set_pressed_no_signal(bool(lire.call())))


func _texte_lie(nom: String, lire: Callable, ecrire: Callable, vide := "") -> void:
	var t := LineEdit.new()
	t.text = str(lire.call())
	t.placeholder_text = vide
	t.add_theme_font_size_override("font_size", 12)
	t.text_submitted.connect(func(_x): t.release_focus())
	t.focus_exited.connect(func(): if t.text != str(lire.call()): ecrire.call(t.text))
	_ligne(nom, t)


func _position(id: int) -> void:
	for x in [["x", "Est-ouest"], ["z", "Nord-sud"], ["y", "Hauteur"]]:
		if _e(id).has(x[0]):
			_champ(x[1], func(): return _e(id).get(x[0], 0.0), func(v): _bouge(id, x[0], v), -50.0, 1100.0, 0.01, "m")


func _bouge(id: int, axe: String, v: float) -> void:
	var d := v - float(_e(id)[axe])
	c.pousser(Vector3(d if axe == "x" else 0.0, d if axe == "y" else 0.0, d if axe == "z" else 0.0))


func _angle(id: int) -> void:
	_champ("Tourné", func(): return _e(id).get("a", 0.0), func(v): c.pivoter(v - float(_e(id).get("a", 0.0))), -360.0, 720.0, 1.0, "°")


func _ranger() -> void:
	var e := _e(c.selection[0])
	demander("Nom du modèle", str(e.get("nom", "")) if str(e.get("nom", "")) != "" else "Mon modèle", c.ranger_selection)


# ---------------------------------------------------------------- objets
func _regler_objet(id: int) -> void:
	var e := _e(id)
	var F := FormesCreation.fiche(str(e.c))
	_titre(str(F.get("nom", e.c)))
	for p in F.get("p", []):
		if float(p[3]) == 0.0 and float(p[4]) == 1.0 and float(p[5]) == 1.0:
			_coche(p[1], func(): return float(_e(id).get("p", {}).get(p[0], p[2])) > 0.5, func(v): _param(id, p[0], 1.0 if v else 0.0))
		elif p[0] == "matiere":
			_ligne(p[1], liste([[0, "Dalles"], [1, "Pierre"], [2, "Moellons"], [3, "Briques"], [4, "Planches"], [5, "Tuiles"]], int(e.get("p", {}).get("matiere", 0)), func(v): _param(id, "matiere", v)))
		else:
			_champ(p[1], func(): return _e(id).get("p", {}).get(p[0], p[2]), func(v): _param(id, p[0], v), p[3], p[4], p[5])
	if MesModeles.est(str(e.c)):
		if MesModeles.existe(str(e.c)):
			_ligne_boutons([["Régler ce modèle…", func(): regler_modele(str(e.c).trim_prefix("perso:"))]])
		else:
			_corps_droite.add_child(texte("Le fichier « %s.glb » manque dans mes_modeles." % str(e.c).trim_prefix("perso:"), 12, Color(1.0, 0.78, 0.45)))
			(_corps_droite.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
	elif MesModeles.exportable(str(e.c)):
		_ligne_boutons([["Refaire ce modèle dans Blender…", func(): refaire_dans_blender(str(e.c), e.get("p", {}))]])
	_angle(id)
	_champ("Penché avant", func(): return _e(id).get("rx", 0.0), func(v): c.modifier(id, {"rx": v}), -180, 180, 1, "°")
	_champ("Penché côté", func(): return _e(id).get("rz", 0.0), func(v): c.modifier(id, {"rz": v}), -180, 180, 1, "°")
	_champ("Taille", func(): return float(_e(id).get("e", 1.0)) * 100.0, func(v): c.modifier(id, {"e": v / 100.0}), 10, 800, 1, "%")
	_position(id)
	if F.has("flammes") or F.get("lumiere", false):
		_ligne("Lumière", liste([["nuit", "La nuit"], ["toujours", "Toujours"], ["jamais", "Éteinte"]], VueCreation.quand_feu(e), func(v): c.modifier(id, {"feu": v})))
	_ligne_boutons([["Poser au sol", func(): _au_sol(id)], ["Redresser", func(): c.modifier(id, {"rx": 0.0, "rz": 0.0}, "Redresser")]])
	if e.has("dans"):
		var b := _e(int(e.dans))
		_corps_droite.add_child(texte("Suit : %s" % str(b.get("nom", "le bâtiment")), 12, Color(1, 1, 1, 0.55)))


func _param(id: int, k: String, v: float) -> void:
	var p: Dictionary = _e(id).get("p", {}).duplicate()
	p[k] = v
	c.modifier(id, {"p": p})


func _au_sol(id: int) -> void:
	var e := _e(id)
	var bas := c.vue.viser(Vector3(float(e.x), float(e.y) + 0.4, float(e.z)), Vector3.DOWN, [id], VueCreation.PLEIN, 60.0)
	if not bas.is_empty():
		c.modifier(id, {"y": bas.p.y}, "Poser au sol")
		c.choisir([id])


# ---------------------------------------------------------------- bâtiments
func _regler_batiment(id: int) -> void:
	var e := _e(id)
	var P := Creation.plan_de(e)
	_titre(str(e.get("nom", "Bâtiment")))
	_ligne_boutons([["Aménager l'intérieur", func(): c.amenager(id)]])
	_ligne_boutons([["Modifier les murs et le toit", func(): c.dessiner(id)]])
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
		c.modifier(id, {"nom": t}, "Renommer")
		_signature = ""
		a_rafraichir())
	var bas := ""
	var haut := ""
	var toit := ""
	for m in P.modules:
		if str(m.t).begins_with("mur_") and not str(m.t).contains("cloison"):
			if int(m.n) == 0:
				bas = FormesBatiments.matiere(m.t) if bas == "" else bas
			elif haut == "":
				haut = FormesBatiments.matiere(m.t)
		elif str(m.t).begins_with("toit_"):
			toit = str(m.t)
	_ligne("Murs du bas", liste(MURS_BAT, bas, func(v): c.matiere_batiment(id, "bas", v)))
	if haut != "":
		_ligne("Murs des étages", liste(MURS_BAT, haut, func(v): c.matiere_batiment(id, "haut", v)))
	if toit != "":
		_ligne("Toit", liste(TOITS_BAT, toit, func(v): c.matiere_batiment(id, "toit", v)))
	_ligne("Habit", liste([["ville", "De la ville"], ["campagne", "Simple"]], str(e.get("habit", "ville")), func(v): c.modifier(id, {"habit": v}, "Changer d'habit")))
	_ligne_boutons([["Autres couleurs", func(): c.modifier(id, {"graine": 1 + randi() % 1000000}, "Changer les couleurs")]])
	_angle(id)
	_champ("Rehaussé", func(): return _e(id).get("dy", 0.0), func(v): _rehausser(id, v), -4.0, 12.0, 0.05, "m")
	for x in [[3, "Collé à gauche"], [1, "Collé à droite"]]:
		_coche(x[1], func(): return x[0] in _e(id).get("mit", []), func(v):
			var m: Array = _e(id).get("mit", []).duplicate()
			if v and not x[0] in m:
				m.append(x[0])
			elif not v:
				m.erase(x[0])
			c.modifier(id, {"mit": m if not m.is_empty() else null}, "Mitoyen"), "Vu depuis la rue : ni fenêtre ni débord de toit de ce côté.")
	var n := c.creation.elements.values().filter(func(x): return int(x.get("dans", 0)) == id).size()
	_corps_droite.add_child(texte("%d objet%s ou personnage%s à l'intérieur" % [n, "s" if n > 1 else "", "s" if n > 1 else ""], 12, Color(1, 1, 1, 0.55)))
	_ligne_boutons([["Ranger dans mes modèles, avec ses meubles", _ranger]])


func _rehausser(id: int, v: float) -> void:
	var d := v - float(_e(id).get("dy", 0.0))
	c.pousser(Vector3(0, d, 0))


# ---------------------------------------------------------------- murs
func _regler_mur(id: int) -> void:
	var e := _e(id)
	var S := FormesMurs.style(e)
	if str(S.genre) == "maison" and not c.poignee.has("point"):
		_regler_maison(id)
		return
	if c.poignee.has("ouv") and int(c.poignee.ouv) < e.get("ouv", []).size():
		_regler_ouverture(id, int(c.poignee.ouv))
		return
	if c.poignee.has("point"):
		_regler_angle(id, int(c.poignee.point))
		return
	_titre(str(e.get("nom", S.nom)))
	_corps_droite.add_child(texte("Boules jaunes : angles à faire glisser. Boules blanches : ajouter un angle. Cubes bleus : portes.", 11, Color(1, 1, 1, 0.6)))
	(_corps_droite.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
	_ligne("Style", liste(Creation.D().murs.keys().filter(func(k): return Creation.D().murs[k].genre != "maison").map(func(k): return [k, Creation.D().murs[k].nom]), str(e.style), func(v): c.modifier(id, {"style": v, "matiere": null, "ep": null, "chaperon": null, "creneaux": null}, "Changer de style")))
	if e.has("alt"):
		_champ("Altitude du haut", func(): return _e(id).get("alt", 0.0), func(v): c.modifier(id, {"alt": v}), -5, 80, 0.1, "m")
	else:
		_champ("Hauteur", func(): return FormesMurs.haut(_e(id)), func(v): c.modifier(id, {"haut": v}), 0.3, 30, 0.1, "m")
	_coche("Sommet de niveau", func(): return _e(id).has("alt"), func(v): _niveler(id, v), "Coché : le haut est plat. Sinon, il suit le terrain.")
	if str(S.genre) in ["plein", "rempart", "grille", "haie"]:
		_champ("Épaisseur", func(): return FormesMurs.ep(_e(id)), func(v): c.modifier(id, {"ep": v}), 0.15, 6.0, 0.05, "m")
	if str(S.genre) in ["plein", "rempart"]:
		_ligne("Matière", liste(Creation.D().matieres_mur.map(func(x): return [int(x[0]), x[1]]), int(e.get("matiere", S.get("matiere", 3))), func(v): c.modifier(id, {"matiere": v})))
		_coche("Créneaux", func(): return _e(id).get("creneaux", FormesMurs.style(_e(id)).get("creneaux", false)), func(v): c.modifier(id, {"creneaux": v}))
		_ligne("Couvert de", liste([["", "Rien"], ["dalle", "Dalles"], ["tuiles", "Tuiles"]], str(e.get("chaperon", S.get("chaperon", ""))), func(v): c.modifier(id, {"chaperon": v})))
	_coche("Fermé en boucle", func(): return _e(id).get("ferme", false), func(v): c.modifier(id, {"ferme": v}))
	_coche("Retourné (l'extérieur de l'autre côté)", func(): return _e(id).get("envers", false), func(v): c.modifier(id, {"envers": v}))
	_ligne_boutons([["Tours à tous les angles", func(): _tours(id, true)], ["Sans tours", func(): _tours(id, false)]])
	_ligne_boutons([["Ajouter une porte : choisis-la dans « Murs et remparts »", func():
		ouvrir_rayon("murs")
		c.prendre("ouverture", "arche" if FormesMurs.haut(_e(id)) > 3.0 else "portillon")]])
	_ligne_boutons([["Ranger dans mes modèles", _ranger]])


func _regler_route(id: int) -> void:
	var e := _e(id)
	if c.poignee.has("point"):
		_titre("Point %d" % (int(c.poignee.point) + 1), false)
		_ligne_boutons([["Supprimer ce point", c.supprimer], ["Revenir à la route", func():
			c.poignee = {}
			c.choisir(c.selection)]])
		return
	_titre(Routes.nom(e))
	if Routes.dessous(e):
		_note("Sous terre, posé sur le sol de la galerie. Reclique dessus pour choisir la galerie elle-même.")
	_corps_droite.add_child(texte("Boules jaunes : points à faire glisser. Boules blanches : ajouter un point.", 11, Color(1, 1, 1, 0.6)))
	(_corps_droite.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
		c.modifier(id, {"nom": t if t != "" else null}, "Renommer")
		_signature = ""
		a_rafraichir(), "Rue du Four")
	_ligne("Sol", liste(Creation.D().routes.keys().map(func(k): return [k, Creation.D().routes[k].nom]), str(e.genre), func(v): c.modifier(id, {"genre": v}, "Changer de sol")))
	if not Routes.plein(e):
		_champ("Largeur", func(): return Routes.larg(_e(id)), func(v): c.modifier(id, {"larg": v}, "Changer la largeur"), 0.8, 24.0, 0.2, "m")
	_ligne("Bordure", liste(Creation.D().bordures, str(e.get("bord", "")), func(v): c.modifier(id, {"bord": v if v != "" else null}, "Changer la bordure")))
	_coche("Souple", func(): return _e(id).get("courbe", true), func(v): c.modifier(id, {"courbe": v}), "Le tracé ondule par ses points. Sinon : des bouts droits, aux angles arrondis.")
	if (e.points as Array).size() > 2:
		_coche("Fermée en boucle", func(): return _e(id).get("ferme", false), func(v): c.modifier(id, {"ferme": v}))
	if FormesMurs.ferme(e):
		_coche("Remplie : une place", func(): return _e(id).get("plein", false), func(v): c.modifier(id, {"plein": v}))
	_ligne_boutons([["Passer dessus", func(): _ordre_route(id, 1)], ["Passer dessous", func(): _ordre_route(id, -1)]])
	if not Routes.passages_d_eau(e, c.monde).is_empty():
		_ligne_boutons([["Poser un pont", func(): c.poser_ponts(id)]])
	_ligne_boutons([["Ranger dans mes modèles", _ranger]])


func _note(t: String, coul := Color(1, 1, 1, 0.6)) -> void:
	var l := texte(t, 11, coul)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_corps_droite.add_child(l)


## Le panneau d'un point choisi sur un tracé. Vrai s'il y en avait un.
func _regler_point(id: int, retour: String) -> bool:
	if not c.poignee.has("point"):
		return false
	var k := int(c.poignee.point)
	_titre("Point %d" % (k + 1), false)
	if _e(id).has("ys") and not Mines.salle(_e(id)):
		_champ("Sol à", func(): return (_e(id).ys as Array)[mini(k, (_e(id).ys as Array).size() - 1)], func(v):
			var ys: Array = (_e(id).ys as Array).duplicate()
			ys[k] = v
			c.modifier(id, {"ys": ys}, "Changer la profondeur"), -80.0, 300.0, 0.25, "m")
		var q := FormesMurs.points(_e(id))[k]
		_note("Le terrain est à %.1f m au-dessus de ce point." % (c.monde.hauteur(q.x, q.y) - float((_e(id).ys as Array)[k])))
	_ligne_boutons([["Supprimer ce point", c.supprimer], [retour, func():
		c.poignee = {}
		c.choisir(c.selection)]])
	return true


# ---------------------------------------------------------------- rivières et lacs
func _regler_eau(id: int) -> void:
	if _regler_point(id, "Revenir à l'eau"):
		return
	var e := _e(id)
	var lac := Eaux.lac(e)
	_titre(Eaux.nom(e))
	_note("Boules jaunes : points à faire glisser. Boules blanches : ajouter un point.")
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
		c.modifier(id, {"nom": t if t != "" else null}, "Renommer")
		_signature = ""
		a_rafraichir(), "Le lac" if lac else "La rivière")
	if not lac:
		_champ("Largeur", func(): return Eaux.larg(_e(id)), func(v): c.modifier(id, {"larg": v}, "Changer la largeur"), 0.8, 60.0, 0.2, "m")
	_champ("Profondeur", func(): return Eaux.prof(_e(id)), func(v): c.modifier(id, {"prof": v}, "Changer la profondeur"), 0.2, 30.0, 0.1, "m")
	_ligne("Berges", liste(BERGES, int(e.get("berge", Eaux.genre(e).get("berge", 1))), func(v): c.modifier(id, {"berge": v}, "Changer les berges")))
	_champ("Niveau de l'eau", func(): return _e(id).get("dn", 0.0), func(v): c.modifier(id, {"dn": v}, "Changer le niveau"), -20.0, 20.0, 0.1, "m")
	_note("0 : juste sous la rive la plus basse. Plus haut : une levée de terre retient l'eau.")
	_coche("Souple", func(): return _e(id).get("courbe", true), func(v): c.modifier(id, {"courbe": v}))
	var l := texte("", 12, Color(1, 1, 1, 0.75))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_corps_droite.add_child(l)
	var dire := func():
		var R: Dictionary = c.vue.relief.profils.get(id, {})
		if is_instance_valid(l) and not R.is_empty():
			l.text = "Surface à %.1f m, %d m²." % [R.haut, roundi(Cadastre.aire(R.l))] if lac else ("De niveau, à %.1f m." % R.haut if R.chute < 0.05 else "L'eau descend de %.1f m à %.1f m." % [R.haut, R.bas])
	dire.call()
	_maj.append(dire)
	_ligne_boutons([["Ranger dans mes modèles", _ranger]])


# ---------------------------------------------------------------- mines
func _regler_entree(id: int) -> void:
	_titre(Mines.nom(_e(id)))
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
		c.modifier(id, {"nom": t}, "Renommer")
		_signature = ""
		a_rafraichir(), "Mine du Vallon")
	_ligne("Roche", liste(Creation.D().roches, str(_e(id).get("roche", "fer")), func(v): c.modifier(id, {"roche": v}, "Changer la roche")))
	_angle(id)
	_champ("Largeur", func(): return _e(id).get("larg", 3.0), func(v): c.modifier(id, {"larg": v}, "Élargir l'entrée"), 2.0, 6.0, 0.2, "m")
	_champ("Longueur", func(): return Mines.long(_e(id)), func(v): c.modifier(id, {"long": v}, "Allonger la descente"), 4.0, 60.0, 0.5, "m")
	_champ("Descend de", func(): return c.vue.mines.seuil(_e(id)) - float(_e(id).get("y", 0.0)), func(v): c.modifier(id, {"y": c.vue.mines.seuil(_e(id)) - v}, "Changer la descente"), -2.0, 40.0, 0.25, "m")
	_note("La pente se règle avec la longueur : 9 m pour descendre de 3 m se marche bien. « Descend de » à 0 : un tunnel de plain-pied ; en négatif, il monte.")
	_y_poser_un_chemin(id)
	_ligne_boutons([["Voir sous terre" if not c.vue.sous else "Remonter au jour", func(): c.regler_coupe(-2 if not c.vue.sous else -1)]])


# ---------------------------------------------------------------- passages vers les autres cartes
## Les destinations possibles : le val, et tous les projets qui sont des cartes (sauf celui-ci). [[clé, nom, en jeu]]
func _destinations() -> Array:
	var ici := Cartes.cle_de(c.creation.fichier, c.creation.terrain)
	var l := [["", "Nulle part", true]]
	if ici != Cartes.PRINCIPALE:
		l.append([Cartes.PRINCIPALE, "Le val (la carte du jeu)", true])
	var vus := {}
	for k in Cartes.cles():
		if k != Cartes.PRINCIPALE and k != ici:
			l.append([k, Cartes.titre(k), true])
			vus[k] = true
	for p in Creation.liste():
		var k: String = str(p.fichier).get_file().get_basename()
		if not vus.has(k) and k != ici and not p.get("calque", false):
			l.append([k, str(p.nom), false])
	return l


func _regler_passage(id: int) -> void:
	_titre("Passage vers une autre carte")
	var e := _e(id)
	var l := _destinations()
	var vers := str(e.get("vers", ""))
	var change := func(champs: Dictionary, lib: String):
		c.modifier(id, champs, lib)
		_signature = ""
		a_rafraichir()
	_ligne("Mène à", liste(l.map(func(x): return [x[0], x[1] + ("" if x[2] else " (pas en jeu)")]), vers, func(v): change.call({"vers": v, "arr": ""}, "Choisir la destination")))
	var la: Array = l.filter(func(x): return x[0] == vers)
	if vers != "":
		var P: Array = Cartes.lire().get(vers, {}).get("passages", [])
		var ici := Cartes.cle_de(c.creation.fichier, c.creation.terrain)
		var choix := [["", "Au passage qui ramène ici"]]
		for p in P:
			if p.nom != "":
				choix.append([p.nom, p.nom])
		_ligne("On arrive", liste(choix, str(e.get("arr", "")), func(v): change.call({"arr": v}, "Choisir l'arrivée")))
		if la.is_empty():
			_note("Cette carte n'existe plus : le chemin est coupé.", Color(1.0, 0.72, 0.4))
		elif not la[0][2]:
			_note("« %s » n'est pas encore en jeu : ouvre-la, puis Projet → « Mettre cette carte en jeu »." % la[0][1], Color(1.0, 0.72, 0.4))
		elif str(e.get("arr", "")) == "" and not P.any(func(p): return p.vers == ici):
			_note("Là-bas, aucun passage ne ramène ici : on arrivera au milieu de la carte. Poses-y un passage vers « %s »." % (c.creation.nom if ici != Cartes.PRINCIPALE else "Le val"), Color(1.0, 0.72, 0.4))
		else:
			_note("Aller et retour : les deux passages se répondent.")
	if not c.creation.jeu.get("jouable", false):
		_note("Ta carte n'est pas encore en jeu : Projet → « Mettre cette carte en jeu ».", Color(1.0, 0.72, 0.4))
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t): change.call({"nom": t}, "Renommer"), "Col de l'Est")
	_champ("Largeur", func(): return _e(id).get("larg", 6.0), func(v): c.modifier(id, {"larg": v}, "Élargir le passage"), 1.5, 30.0, 0.5, "m")
	_angle(id)
	_note("Le panneau regarde vers l'extérieur : on passe en franchissant la ligne entre les deux bornes, ou avec E devant le panneau.")


# ---------------------------------------------------------------- mettre une carte en jeu
func mise_en_jeu() -> void:
	var J := c.creation.jeu
	var calque: bool = c.creation.terrain.has("calque")
	var v := _boite("Mettre cette carte en jeu")
	var l := texte("Les retouches s'ajoutent au val : sa ville, ses gens et les parties commencées ne bougent pas." if calque else
		"Cette carte devient un endroit où l'on peut aller : ses murs arrêtent, ses arbres s'abattent, ses filons se creusent, ses mines se visitent. On s'y rend par un passage (rayon « Routes et chemins »).", 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(l)
	var b := CheckButton.new()
	b.text = "En jeu"
	b.button_pressed = J.get("jouable", false)
	b.focus_mode = Control.FOCUS_NONE
	v.add_child(b)
	b.toggled.connect(func(oui):
		J.jouable = oui
		c.creation.sale = true)
	if not calque:
		var h := HBoxContainer.new()
		v.add_child(h)
		h.add_child(texte("Bêtes sauvages", 13))
		var o := liste([["aucune", "Aucune"], ["paisibles", "Paisibles seulement"], ["toutes", "Toutes, prédateurs compris"]], str(J.get("betes", "toutes")), func(x):
			J.betes = x
			c.creation.sale = true)
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(o)
		var b2 := CheckButton.new()
		b2.text = "Terre libre : chacun peut y bâtir sans acheter de parcelle"
		b2.button_pressed = J.get("batir", true)
		b2.focus_mode = Control.FOCUS_NONE
		b2.toggled.connect(func(oui):
			J.batir = oui
			c.creation.sale = true)
		v.add_child(b2)
	var P := c.creation.elements.values().filter(func(e): return e.g == "passage")
	var t := "%d passage%s sur cette carte." % [P.size(), "s" if P.size() > 1 else ""] if not P.is_empty() else "Aucun passage pour l'instant : personne ne pourrait y venir ni en repartir."
	var lp := texte(t, 12, Color(1, 1, 1, 0.6) if not P.is_empty() else Color(1.0, 0.72, 0.4))
	lp.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(lp)
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(bas)
	bas.add_child(bouton("Essayer en jeu", func():
		J.jouable = true
		_fermer_boite()
		c.essayer(), "Une partie pour de faux, sur cette carte, sans rien enregistrer. Échap pour revenir à l'accueil."))
	bas.add_child(bouton("Fermer", func():
		_fermer_boite()
		c.enregistrer(true)
		Cartes.oublier()
		_signature = ""
		a_rafraichir()
		message("« %s » est en jeu. Lance une partie pour y aller." % c.creation.nom if J.get("jouable", false) else "Cette carte reste un brouillon.")))


func _y_poser_un_chemin(id: int) -> void:
	_ligne("Y poser un chemin", liste([["", "Choisir…"], ["terre", "Terre battue"], ["gravier", "Gravier"], ["pave", "Pavés"], ["dalles", "Dalles"], ["sable", "Sable"]], "", func(v):
		if v != "":
			var n := c.sol.paver_galerie(id, v)
			c.choisir([n])))


func _regler_galerie(id: int) -> void:
	if _regler_point(id, "Revenir à la galerie"):
		return
	var e := _e(id)
	var salle := Mines.salle(e)
	_titre(Mines.nom(e))
	_note("Boules jaunes : points à faire glisser ; clique-en une pour régler sa profondeur. Boules blanches : ajouter un point.")
	var souci := texte("", 12, Color(1.0, 0.78, 0.45))
	souci.autowrap_mode = TextServer.AUTOWRAP_WORD
	_corps_droite.add_child(souci)
	var dire := func():
		if is_instance_valid(souci):
			souci.text = c.vue.mines.souci(id)
			souci.visible = souci.text != ""
	dire.call()
	_maj.append(dire)
	if salle:
		_champ("Sol à", func(): return float(_e(id).ys[0]), func(v): c.modifier(id, {"ys": (_e(id).ys as Array).map(func(_x): return v)}, "Changer la profondeur"), -80.0, 300.0, 0.25, "m")
	else:
		_champ("Largeur", func(): return Mines.champ(_e(id), "larg"), func(v): c.modifier(id, {"larg": v}, "Changer la largeur"), 1.2, 12.0, 0.1, "m")
	_champ("Hauteur", func(): return Mines.champ(_e(id), "haut"), func(v): c.modifier(id, {"haut": v}, "Changer la hauteur"), 1.8, 25.0, 0.1, "m")
	_champ("Parois brutes", func(): return Mines.champ(_e(id), "brut") * 100.0, func(v): c.modifier(id, {"brut": v / 100.0}, "Changer les parois"), 0.0, 200.0, 5.0, "%")
	if not salle:
		_coche("Étais de bois", func(): return Mines.option(_e(id), "etais"), func(v): c.modifier(id, {"etais": v}))
		_coche("Lanternes", func(): return Mines.option(_e(id), "lanternes"), func(v): c.modifier(id, {"lanternes": v}))
		_coche("Rails", func(): return Mines.option(_e(id), "rails"), func(v): c.modifier(id, {"rails": v}))
		_coche("Souple", func(): return _e(id).get("courbe", false), func(v): c.modifier(id, {"courbe": v}))
	_y_poser_un_chemin(id)


## Aux croisements : cette route par-dessus toutes les autres, ou dessous.
func _ordre_route(id: int, sens: int) -> void:
	var r := 0
	for x in c.creation.elements.values():
		if x.g == "route":
			r = maxi(r, int(x.get("rang", 0))) if sens > 0 else mini(r, int(x.get("rang", 0)))
	c.modifier(id, {"rang": r + sens}, "Changer l'ordre")


func _regler_maison(id: int) -> void:
	var e := _e(id)
	var clos := FormesMurs.ferme(e)
	_titre(str(e.get("nom", ("Étage à part" if e.has("sur") else "Maison tracée") if clos else str(FormesMurs.style(e).nom))))
	if clos:
		_ligne_boutons([["Aménager l'intérieur", func(): c.amenager(id)]])
		_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
			c.modifier(id, {"nom": t if t != "" else null}, "Renommer")
			_signature = ""
			a_rafraichir(), "Étage à part" if e.has("sur") else "Maison tracée")
		_choix_etage(id)
	var mats: Array = Creation.D().murs.keys().filter(func(k): return Creation.D().murs[k].genre == "maison").map(func(k): return [k, Creation.D().murs[k].nom])
	_ligne("Murs du bas", liste(mats, str(e.style), func(v): c.modifier(id, {"style": v}, "Changer de matière")))
	if not e.has("y") or e.has("sur"):
		_champ("Étages", func(): return FormesMaison.niveaux(_e(id)), func(v): c.modifier(id, {"niveaux": int(v)}, "Changer les étages"), 1, 5, 1)
		_ligne("Murs du haut", liste([["", "Comme en bas"]] + MURS_BAT + MesModeles.noms().filter(func(n): return MesModeles.fiche(n).genre == "mur").map(func(n): return ["perso:" + str(n), str(MesModeles.fiche(n).nom)]), str(e.get("mat_haut", "")), func(v): c.modifier(id, {"mat_haut": v if v != "" else null}, "Changer de matière")))
	if clos:
		_ligne("Sol", liste([["plancher", "Plancher"], ["dalles", "Dalles"], ["paves", "Pavés"], ["terre", "Terre battue"], ["", "Aucun"]], str(e.get("sol", "plancher")), func(v): c.modifier(id, {"sol": v})))
		_dessus(id)
	_ligne("Angles", liste(ANGLES, str(e.get("angle", "")), func(v): c.modifier(id, {"angle": v if v != "" else null}, "Changer les angles")))
	if e.has("avance"):
		_ligne("Étages portés par", liste(DESSOUS, "consoles" if str(e.get("dessous", "")) == "consoles" else "", func(v): c.modifier(id, {"dessous": v if v != "" else ("arrondi" if e.has("sur") else null)})))
	_coche("Portes ouvertes", func(): return _e(id).get("portes_ouvertes", false), func(v): c.modifier(id, {"portes_ouvertes": v}))
	_coche("Fermé en boucle", func(): return _e(id).get("ferme", false), func(v): c.modifier(id, {"ferme": v}))
	_coche("Retourné (la rue de l'autre côté)", func(): return _e(id).get("envers", false), func(v): c.modifier(id, {"envers": v}))
	if not e.has("sur"):
		_champ("Rehaussé", func(): return _e(id).get("y" if _e(id).has("y") else "dy", 0.0), func(v): c.pousser(Vector3(0, v - float(_e(id).get("y" if _e(id).has("y") else "dy", 0.0)), 0)), -10.0, 90.0, 0.05, "m")
	_ligne_boutons([["Autres couleurs", func(): c.modifier(id, {"graine": 1 + randi() % 1000000}, "Changer les couleurs")]])
	var mat := str(FormesMurs.style(e).mat)
	if MesModeles.est(mat):
		_ligne_boutons([["Régler ce mur…", func(): regler_modele(mat.trim_prefix("perso:"))]])
	else:
		_ligne_boutons([["Nouveau mur d'après celui-ci…", func(): _nouveau_mur(mat)]])
	_corps_droite.add_child(texte("Boules jaunes : étirer le mur. Fenêtres et portes : rayon « Murs de maison ».", 11, Color(1, 1, 1, 0.6)))
	(_corps_droite.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD
	_ligne_boutons([["Ranger dans mes modèles", _ranger]])


## Les étages à part : passer de l'un à l'autre, en séparer un, en ajouter un.
func _choix_etage(id: int) -> void:
	var e := _e(id)
	var P := c.creation.pile(id)
	if P.size() > 1:
		var l := []
		for i in P:
			var bas := c.creation.rang_etage(i)
			var N := FormesMaison.niveaux(_e(i))
			var t: String = "Rez-de-chaussée" if bas == 0 else ("1er étage" if bas == 1 else "%de étage" % bas)
			if N > 1:
				t += " et %d au-dessus" % (N - 1)
			l.append([i, t])
		_ligne("Régler", liste(l, id, func(v): c.choisir([v])))
	if FormesMaison.niveaux(e) > 1:
		_ligne_boutons([["Séparer l'étage du haut", func():
			var n := c.separer_etage(id)
			c.choisir([n])
			message("Le dernier étage a maintenant ses propres murs. Fais glisser ses boules : ce qui dépasse dessous devient une terrasse.")]])
	_ligne_boutons([["Ajouter un étage à part", func():
		var n := c.etage_dessus(id)
		c.choisir([n])
		message("Un étage est posé dessus, avec ses propres murs. Fais glisser ses boules : ce qui dépasse dessous devient une terrasse.")]])


## Ce qui couvre la maison : un toit et sa forme, une terrasse et son garde-corps, ou rien.
func _dessus(id: int) -> void:
	var e := _e(id)
	var toit := str(e.get("toit", ""))
	_ligne("Dessus", liste(DESSUS, toit, func(v):
		c.modifier(id, {"toit": v}, "Changer le dessus")
		c._dire_souci(id)))
	if toit == "terrasse":
		_ligne("Garde-corps", liste(GARDES, str(e.get("garde", "bois")), func(v): c.modifier(id, {"garde": v}, "Changer le garde-corps")))
		_ligne("Sol du haut", liste([["", "Selon les murs"], ["plancher", "Plancher"], ["dalles", "Dalles"], ["paves", "Pavés"]], str(e.get("sol_haut", "")), func(v): c.modifier(id, {"sol_haut": v if v != "" else null})))
	elif toit != "":
		var p := FormesMurs.points(e)
		var F := []
		if FormesMaison.rectangle(p):
			F.append(["deux", "Deux pans et deux pignons"])
		F.append(["pans", "Un pan par mur"])
		F.append(["un", "Un seul pan"])
		var l := FormesMaison.pignons_vus(e)
		var ici := "pans" if l.is_empty() else ("deux" if FormesMaison.rectangle(p) and FormesMaison.deux_pans(e.merged({"toit_max": 0.0}, true), p) else ("un" if l.size() == p.size() - 1 else "choix"))
		if ici == "choix":
			F.append(["choix", "Pignons choisis"])
		_ligne("Forme du toit", liste(F, ici, func(v):
			var n: Variant = l
			match v:
				"deux": n = null
				"pans": n = []
				"un":
					var long := 0                          # le toit descend vers le plus long mur
					for s in p.size():
						if p[s].distance_to(p[(s + 1) % p.size()]) > p[long].distance_to(p[(long + 1) % p.size()]) + 0.01:
							long = s
					n = range(p.size()).filter(func(s): return s != long)
			c.modifier(id, {"pignons": n}, "Changer la forme du toit")
			c._dire_souci(id)))
		_champ("Pente du toit", func(): return _e(id).get("pente", 40.0), func(v): c.modifier(id, {"pente": v}), 15, 60, 1, "°")
		_champ("Coupé à plat à", func(): return _e(id).get("toit_max", 0.0), func(v): c.modifier(id, {"toit_max": v if v > 0.0 else null}), 0, 12, 0.25, "m")
		_corps_droite.add_child(texte("Pour choisir un pignon mur par mur : « Pignon ou pan de toit », dans « Murs de maison ». Coupé à plat : 0 = toit entier.", 11, Color(1, 1, 1, 0.6)))
		(_corps_droite.get_child(-1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD


func _niveler(id: int, v: bool) -> void:
	var e := _e(id)
	var p := FormesMurs.points(e)
	if v:
		var h := -INF
		for q in p:
			h = maxf(h, c.monde.hauteur(q.x, q.y))
		c.modifier(id, {"alt": snappedf(h + FormesMurs.haut(e), 0.1)}, "Mettre de niveau")
	else:
		var m := 0.0
		for q in p:
			m += (float(e.alt) - c.monde.hauteur(q.x, q.y)) / p.size()
		c.modifier(id, {"alt": null, "haut": clampf(snappedf(m, 0.1), 0.3, 30.0)}, "Suivre le terrain")


func _tours(id: int, oui: bool) -> void:
	var t := {}
	if oui:
		for k in (_e(id).points as Array).size():
			t[str(k)] = _e(id).get("tours", {}).get(str(k), {"r": maxf(1.4, FormesMurs.ep(_e(id)) * 1.15), "sup": 0.0, "cotes": 8, "toit": false})
	c.modifier(id, {"tours": t}, "Tours")


func _regler_angle(id: int, k: int) -> void:
	_titre("Angle %d" % (k + 1), false)
	if FormesMaison.est(_e(id)):
		_ligne("Angle", liste([["", "Comme la maison"]] + ANGLES.slice(1), str(_e(id).get("angles", {}).get(str(k), "")), func(v):
			var l: Dictionary = _e(id).get("angles", {}).duplicate()
			l.erase(str(k))
			if v != "":
				l[str(k)] = v
			c.modifier(id, {"angles": l if not l.is_empty() else null}, "Changer un angle")))
		_ligne_boutons([["Supprimer cet angle", c.supprimer], ["Revenir au mur", func():
			c.poignee = {}
			c.choisir(c.selection)]])
		return
	var cle := str(k)
	var t := func() -> Dictionary: return _e(id).get("tours", {}).get(cle, {})
	var ecrire := func(champs: Dictionary) -> void:
		var tours: Dictionary = _e(id).get("tours", {}).duplicate()
		var x: Dictionary = (tours.get(cle, {"r": 2.8, "sup": 0.0, "cotes": 8, "toit": false}) as Dictionary).duplicate()
		x.merge(champs, true)
		tours[cle] = x
		c.modifier(id, {"tours": tours}, "Régler une tour")
	_coche("Une tour ici", func(): return _e(id).get("tours", {}).has(cle), func(v):
		if v:
			ecrire.call({})
		else:
			var tours: Dictionary = _e(id).get("tours", {}).duplicate()
			tours.erase(cle)
			c.modifier(id, {"tours": tours}, "Ôter une tour"))
	if _e(id).get("tours", {}).has(cle):
		_ligne("Forme", liste([[4, "Carrée"], [8, "À huit pans"], [16, "Ronde"]], int(t.call().get("cotes", 8)), func(v): ecrire.call({"cotes": v})))
		_champ("Rayon", func(): return t.call().get("r", 2.8), func(v): ecrire.call({"r": v}), 0.6, 9.0, 0.1, "m")
		_champ("Plus haute de", func(): return t.call().get("sup", 0.0), func(v): ecrire.call({"sup": v}), -2.0, 15.0, 0.25, "m")
		_coche("Toit de tuiles", func(): return t.call().get("toit", false), func(v): ecrire.call({"toit": v}))
	_ligne_boutons([["Supprimer cet angle", c.supprimer], ["Revenir au mur", func():
		c.poignee = {}
		c.choisir(c.selection)]])


func _regler_ouverture(id: int, i: int) -> void:
	var o := func() -> Dictionary:
		var l: Array = _e(id).get("ouv", [])
		return l[i] if i < l.size() else {}
	var T: Dictionary = Creation.D().ouvertures.get(str(o.call().t), {})
	_titre(str(o.call().get("nom", T.get("nom", "Ouverture"))), false)
	var ecrire := func(champs: Dictionary) -> void:
		var l: Array = _e(id).ouv.duplicate()
		var x: Dictionary = l[i].duplicate()
		x.merge(champs, true)
		l[i] = x
		c.modifier(id, {"ouv": l}, "Régler une porte")
	_ligne("Genre", liste(Creation.D().ouvertures.keys().map(func(k): return [k, Creation.D().ouvertures[k].nom]), str(o.call().t), func(v):
		var N: Dictionary = Creation.D().ouvertures[v]
		var l: Array = _e(id).ouv.duplicate()
		l[i] = {"s": int(l[i].s), "u": float(l[i].u), "t": v, "larg": float(N.larg), "haut": float(N.haut)}
		c.modifier(id, {"ouv": l}, "Changer de porte")))
	_champ("Largeur", func(): return o.call().get("larg", T.get("larg", 2.0)), func(v): ecrire.call({"larg": v}), 0.6, 12.0, 0.1, "m")
	_champ("Hauteur", func(): return o.call().get("haut", T.get("haut", 2.2)), func(v): ecrire.call({"haut": v}), 0.6, 14.0, 0.1, "m")
	for x in [["battants", "Battants de bois"], ["ouverte", "Battants ouverts"], ["arc", "En arc"], ["herse", "Herse"], ["baissee", "Herse baissée"], ["bannieres", "Bannières"], ["tours", "Tours de chaque côté"]]:
		_coche(x[1], func(): return bool(o.call().get(x[0], T.get(x[0], false))), func(v): ecrire.call({x[0]: (2 if float(o.call().get("larg", 2.0)) > 1.6 else 1) if x[0] == "battants" and v else (0 if x[0] == "battants" else v)}))
	_ligne_boutons([["Supprimer la porte", c.supprimer], ["Revenir au mur", func():
		c.poignee = {}
		c.choisir(c.selection)]])


# ---------------------------------------------------------------- animaux
func _regler_animal(id: int) -> void:
	var e := _e(id)
	var m := str(e.skin).trim_prefix("bete_").split("~")
	var genre := m[0]
	for E in [Donnees.elevage, Donnees.animaux, Donnees.faune]:
		if E.get("especes", {}).has(m[0]):
			genre = str(E.especes[m[0]].nom)
	_titre(str(e.nom) if str(e.nom) != "" else genre)
	_texte_lie("Nom", func(): return _e(id).get("nom", ""), func(t):
		c.modifier(id, {"nom": t}, "Renommer")
		_signature = ""
		a_rafraichir(), genre)
	_champ("Taille", func():
		var x := str(_e(id).skin).split("~")
		return float(x[1]) if x.size() > 1 else 100.0, func(v): c.modifier(id, {"skin": "bete_" + m[0] + ("" if is_equal_approx(v, 100.0) else "~%d" % roundi(v))}, "Changer la taille"), 20, 200, 5, "%")
	_champ("Va et vient, à", func(): return _e(id).get("rayon", 0.0), func(v): c.modifier(id, {"rayon": v}), 0, 60, 0.5, "m")
	_angle(id)
	_position(id)
	_ligne_boutons([["Poser au sol", func(): _au_sol(id)], ["Ranger dans mes modèles", _ranger]])


# ---------------------------------------------------------------- personnages
func _regler_pnj(id: int) -> void:
	var e := _e(id)
	if str(e.skin).begins_with("bete_"):
		_regler_animal(id)
		return
	_titre(str(e.nom) if str(e.nom) != "" else "Personnage sans nom")
	_ligne_boutons([["Apparence, tenue et dialogues…", func(): editer_pnj(id)]])
	_ligne("Posture", liste(Creation.D().postures, str(e.get("posture", "debout")), func(v): c.modifier(id, {"posture": v})))
	_ligne("En main", liste(Creation.D().mains, str(e.get("main", "")), func(v): c.modifier(id, {"main": v})))
	_champ("Flâne autour, à", func(): return _e(id).get("rayon", 0.0), func(v): c.modifier(id, {"rayon": v}), 0, 30, 0.5, "m")
	_angle(id)
	_position(id)
	_ligne_boutons([["Poser au sol", func(): _au_sol(id)], ["Ranger dans mes modèles", _ranger]])


func editer_pnj(id: int) -> void:
	if atelier:
		return
	atelier = AtelierPnj.new()
	atelier.layer = 12
	add_sibling(atelier)
	var e: Dictionary = _e(id).duplicate(true) if id != 0 else {"g": "pnj", "nom": "", "metier": "", "skin": Apparence.encoder(Apparence.au_hasard(), {"tenue": {"torse": "Item_Vet_TuniqueToile", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes"}}), "posture": "debout"}
	atelier.ouvrir(e, id == 0)
	visible = false
	atelier.fini.connect(func(res: Dictionary):
		atelier = null
		visible = true
		if res.is_empty():
			return
		if id != 0:
			var champs := {}
			for k in ["nom", "metier", "skin", "posture", "main", "rayon", "passant", "dialogue", "note"]:
				champs[k] = res.get(k)
			c.modifier(id, champs, "Modifier un personnage")
			_signature = ""
			c.choisir([id])
			return
		var x := res.duplicate(true)
		x.merge({"x": 0.0, "y": 0.0, "z": 0.0, "a": 0.0, "id": 1}, true)
		Creation.ranger_modele({"nom": str(res.nom), "genre": "pnj", "elements": [x]})
		Vignettes.oublier("modele:")
		catalogue_change()
		c.prendre("poser", "modele:%d" % (Creation.bibliotheque().size() - 1))
		message("« %s » est rangé dans tes modèles : clique où le placer." % res.nom))


# ================================================================ modèles 3D du joueur (MesModeles)
func regler_modele(nom: String) -> void:
	if fiche_modele or not MesModeles.existe(nom):
		return
	fiche_modele = AtelierModele.new(c, nom)
	visible = false
	add_sibling(fiche_modele)
	fiche_modele.ferme.connect(func(poser: bool):
		var n := fiche_modele.nom
		fiche_modele = null
		visible = true
		_signature = ""
		a_rafraichir()
		if poser and MesModeles.existe(n):
			ouvrir_rayon("perso")
			var g := str(MesModeles.fiche(n).genre)
			c.prendre("choisir")
			choisir_article(("mur:perso:" if g in ["mur", "cloture"] else ("pan:perso:" if g in MesModeles.OUVERTURES else "perso:")) + n))


## Copie un objet du jeu en .glb et ouvre sa fiche.
func refaire_dans_blender(cle: String, p := {}) -> void:
	var nom := MesModeles.copier_du_jeu(cle, p)
	if nom == "":
		message("Ce modèle ne se copie pas.")
		return
	c.modele_maj(nom)
	regler_modele(nom)


func _nouveau_mur(mat: String) -> void:
	demander("Nom du nouveau mur", "Mon mur", func(t: String):
		var n := MesModeles.copier_panneau(mat, "", t)
		if n == "":
			message("Ce mur ne se copie pas.")
			return
		for o in ["fenetre", "porte"]:                 # et ses deux panneaux de base, de la même famille
			var x := MesModeles.copier_panneau(mat, o, "%s %s" % [n, {"fenetre": "fenêtre", "porte": "porte"}[o]])
			if x != "":
				MesModeles.regler(x, {"famille": n})
		c.modele_maj(n)
		regler_modele(n))


## « Ajouter un modèle 3D » : un fichier à soi, une base neuve, ou les matières du jeu.
func ajouter_modele() -> void:
	var v := _boite("Ajouter un modèle 3D")
	var dire := func(t: String) -> void:
		var l := texte(t, 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size.x = 560
		v.add_child(l)
	dire.call("Tu as déjà un fichier (.glb, .gltf ou .fbx) : choisis-le, ou fais-le glisser sur la fenêtre du jeu.")
	v.add_child(bouton("Choisir un fichier…", func():
		_fermer_boite()
		_choisir_fichier()))
	v.add_child(HSeparator.new())
	dire.call("Tu pars de rien : le jeu te fait une base aux bonnes dimensions, avec ses matières. Tu la retouches dans Blender.")
	var h := HBoxContainer.new()
	var nom := LineEdit.new()
	nom.placeholder_text = "Nom du modèle"
	nom.max_length = 48
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nom)
	var genre := liste(MesModeles.GENRES, "objet", func(_v): pass)
	genre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(genre)
	h.add_child(bouton("Créer la base", func():
		var n := MesModeles.gabarit(str(MesModeles.GENRES[genre.selected][0]), nom.text if nom.text.strip_edges() != "" else "Mon modèle")
		_fermer_boite()
		if n == "":
			message("Je n'arrive pas à écrire dans le dossier des modèles.")
			return
		c.modele_maj(n)
		regler_modele(n)))
	v.add_child(h)
	v.add_child(HSeparator.new())
	dire.call("Tu veux retoucher un objet du jeu : pose-le, clique dessus, puis « Refaire ce modèle dans Blender… ». Pour un mur de maison : « Nouveau mur d'après celui-ci… ».")
	v.add_child(HSeparator.new())
	dire.call("Les matières du jeu (planches, pierre, tuiles…) dans un fichier à importer une fois dans Blender.")
	v.add_child(bouton("Matières du jeu pour Blender", func():
		_fermer_boite()
		var ch := MesModeles.palette()
		if ch != "":
			sortir_fichier(ch)))
	v.add_child(HSeparator.new())
	v.add_child(bouton("Annuler", _fermer_boite))


func _choisir_fichier() -> void:
	var f := FileDialog.new()
	f.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	f.access = FileDialog.ACCESS_FILESYSTEM
	f.use_native_dialog = true
	f.title = "Choisir un modèle 3D"
	f.filters = PackedStringArray(["*.glb, *.gltf, *.fbx ; Modèles 3D"])
	add_child(f)
	f.files_selected.connect(func(l):
		c.recevoir_fichiers(l)
		f.queue_free())
	f.canceled.connect(f.queue_free)
	f.popup_centered(Vector2i(900, 600))


## Montre le fichier dans l'explorateur ; dans un navigateur, le télécharge.
static func sortir_fichier(ch: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(ch), ch.get_file(), "model/gltf-binary")
	else:
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(ch))


# ================================================================ promenade et dialogues
func marche_change() -> void:
	_racine.visible = not c.marche
	_marche_boite.visible = c.marche
	_toast.visible = true


func invite(id: int) -> void:
	_invite.text = "" if id == 0 or dialogue_ouvert() else "E : parler à %s" % (str(_e(id).nom) if str(_e(id).get("nom", "")) != "" else "cette personne")


func parler(e: Dictionary, memoire: Dictionary) -> void:
	_dialogue.ouvrir(e, memoire)
	if not _dialogue.fini.is_connected(_dialogue_fini):
		_dialogue.fini.connect(_dialogue_fini)


func _dialogue_fini() -> void:
	if c.marche:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func dialogue_ouvert() -> bool:
	return _dialogue.visible


func fin_dialogue() -> void:
	_dialogue.fermer()


# ================================================================ questions
func _boite(titre: String) -> VBoxContainer:
	if _boite_question:
		_boite_question.queue_free()
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0.5)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	_boite_question = f
	var ce := CenterContainer.new()
	ce.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(ce)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(Color(0.1, 0.115, 0.105), 16))
	p.custom_minimum_size.x = 420
	ce.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var t := texte(titre, 16, DORE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(t)
	return v


func _fermer_boite() -> void:
	if _boite_question:
		_boite_question.queue_free()
		_boite_question = null


func demander(titre: String, valeur: String, f: Callable) -> void:
	var v := _boite(titre)
	var l := LineEdit.new()
	l.text = valeur
	l.max_length = 48
	v.add_child(l)
	var valider := func() -> void:
		var t := l.text.strip_edges()
		if t == "":
			return
		_fermer_boite()
		f.call(t)
	l.text_submitted.connect(func(_t): valider.call())
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(bouton("Annuler", _fermer_boite))
	h.add_child(bouton("Valider", valider))
	v.add_child(h)
	l.grab_focus.call_deferred()
	l.select_all.call_deferred()


func confirmer(question: String, f: Callable) -> void:
	var v := _boite(question)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(bouton("Annuler", _fermer_boite))
	h.add_child(bouton("Oui", func():
		_fermer_boite()
		f.call()))
	v.add_child(h)


func _montrer_aide() -> void:
	var v := _boite("Mode créatif : les gestes")
	v.add_child(ChoixGraphismes.new(620))
	for x in [["Voler", "Bouton droit tenu : regarder. Z Q S D : avancer, reculer, de côté. E ou Espace : monter. A : descendre. Maj : vite. Bouton droit + molette : vitesse. Bouton du milieu : glisser la vue."],
			["Poser", "Clique une image du catalogue, puis le sol, une table, un mur. Molette ou R : tourner. Ctrl+molette : monter ou descendre. Alt+molette : agrandir. Clic droit : arrêter."],
			["Déplacer", "Clique l'objet, puis fais-le glisser, ou tire une des trois flèches. T : anneaux pour le tourner et le pencher. Flèches du clavier et Page haut, Page bas : petits pas (Maj : 1 cm)."],
			["Meubler", "Choisis un bâtiment, puis « Aménager l'intérieur » : le toit s'ôte. Ce que tu y poses le suivra partout."],
			["Maisons", "Rayon « Murs de maison » : tire un mur, il se remplit de panneaux de 2 m. Reviens au premier point pour fermer la pièce : sol et toit se font seuls. « Fenêtre », « Porte »… changent le panneau cliqué, aussi dans les bâtiments de la ville. Maj + clic : tout le côté."],
			["Toits et terrasses", "Clique la maison, puis « Dessus », à droite : toit, terrasse ou rien. « Pignon ou pan de toit » (rayon « Murs de maison ») change la forme du toit mur par mur."],
			["Étages différents", "« Séparer l'étage du haut » ou « Ajouter un étage à part » : cet étage a ses propres murs à tirer. Ce qui dépasse dessous devient une terrasse. « Sans mur » et « Garde-corps » ouvrent un panneau."],
			["Morceaux du kit", "« Murs de maison » : portes, fenêtres, écharpes, arcades, balcons, à cliquer sur un panneau. « Étage qui avance » pousse un côté sur la rue. « Pièces de bâtiment » : les mêmes une par une, qui s'emboîtent (Alt tenue : libre)."],
			["Escaliers", "Pose un escalier dans une maison : l'étage du dessus s'ouvre tout seul."],
			["Routes et chemins", "Dessine la route d'un trait, bouton enfoncé, ou point par point. Revenir au premier point fait une place. Les rues de la capitale se modifient pareil : clique dessus."],
			["Relief", "Rayon « Relief » : bouton enfoncé, le sol monte, se creuse, s'aplanit ou s'adoucit sous le rond. « Pente » relie deux hauteurs. Alt + molette : largeur. Maisons, arbres et objets suivent le sol. « Peindre » : herbe, roche, terre, sable."],
			["Rivières et lacs", "Dessine la rivière comme un chemin : elle creuse son lit et coule vers le bas. Fais le tour pour un lac ou des douves. Clique l'eau pour régler sa largeur, sa profondeur et son niveau."],
			["Mines", "Rayon « Mines » : pose une entrée au pied d'une pente. La vue passe sous terre : trace galeries et salles comme des murs, elles se rejoignent toutes seules. Ctrl + molette : descendre. Puis filons, tonneaux, lanternes. V : s'y promener. « Sous terre », en haut, pour y revenir."],
			["Passer d'une carte à l'autre", "Rayon « Routes et chemins » → « Passage » : pose-le au bout d'un chemin, puis choisis à droite où il mène. Fais pareil sur l'autre carte, dans l'autre sens. Projet → « Mettre cette carte en jeu » : elle devient un endroit où l'on va vraiment. Un passage se pose aussi au fond d'une mine."],
			["Arbres et plantes", "Clique pour en poser un, ou tire bouton enfoncé pour semer ; la largeur du semis se règle au-dessus du catalogue."],
			["Tes modèles 3D", "Rayon « Mes modèles 3D » : ajoute un fichier de Blender (.glb), une base neuve, ou la copie d'un objet du jeu à retoucher. Objets, murs de maison, portes, clôtures, outils."],
			["Murs et remparts", "Clique chaque angle. Un mur choisi montre des boules (angles) et des cubes (portes) à faire glisser."],
			["Raccourcis", "Ctrl+Z, Ctrl+Y · Ctrl+D dupliquer · Ctrl+C, Ctrl+V · Suppr · F s'approcher · V se promener · H cacher l'interface · Tab catalogue · Ctrl+S · F3 mesures"]]:
		v.add_child(texte(x[0], 13, DORE))
		var l := texte(x[1], 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size.x = 620
		v.add_child(l)
	v.add_child(bouton("Fermer", _fermer_boite))


func _input(e: InputEvent) -> void:
	if _boite_question and e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		_fermer_boite()
		get_viewport().set_input_as_handled()


# ================================================================ le grand aperçu
## En survolant une carte : l'objet en plus grand, qui tourne.
class ApercuObjet:
	extends PanelContainer

	var _vue: SubViewport
	var _cam: Camera3D
	var _n: Node3D
	var _b := AABB()
	var _cle := ""
	var _nom: Label
	var _t := 0.0
	var _voulu := ""
	var _attente := 0.0

	func _init() -> void:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", InterfaceCreatif.style(Color(0.075, 0.085, 0.08, 0.88)))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var s := SubViewportContainer.new()
		s.custom_minimum_size = Vector2(230, 200)
		s.stretch = true
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(s)
		_vue = SubViewport.new()
		_vue.own_world_3d = true
		_vue.transparent_bg = true
		_vue.msaa_3d = Viewport.MSAA_4X
		s.add_child(_vue)
		Vignettes.eclairer(_vue)
		_cam = Camera3D.new()
		_cam.fov = 28
		_vue.add_child(_cam)
		_nom = InterfaceCreatif.texte("", 13, InterfaceCreatif.DORE)
		_nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_nom)

	func montrer(cle: String, nom: String) -> void:
		_voulu = cle
		_nom.set_meta("t", nom)
		_attente = 0.18

	func lacher() -> void:
		_voulu = ""
		visible = false

	func _process(delta: float) -> void:
		if _voulu != "" and not visible:
			_attente -= delta
			if _attente > 0.0:
				return
			if _cle != _voulu:
				if _n:
					_n.queue_free()
				_n = Vignettes.contenu(_voulu)
				_cle = _voulu
				if _n:
					_vue.add_child(_n)
					_b = Vignettes.encombrement(_n)
			var t := _b.size
			_nom.text = "%s\n%.2f × %.2f m, haut de %.2f m" % [_nom.get_meta("t"), t.x, t.z, t.y] if not _voulu.get_slice(":", 0) in ["pnj", "modele", "relief", "peindre", "eau", "galerie", "chemin", "entree", "passage"] else str(_nom.get_meta("t"))
			visible = _n != null
		if visible and _n:
			_t += delta * 0.8
			Vignettes.cadrer(_cam, _b, _cle, _t)
