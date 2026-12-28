class_name ArbreTalents
extends PanelContainer
## Talents en arbre (fiche K, onglet Talents), présentés comme l'artisanat : les talents primaires à gauche, ce qui en
## découle à droite, reliés par des fils. Chaque bulle se remplit avec le niveau (0 à 100). La fiche dit où l'on en est,
## ce que ce niveau change pour la qualité des objets, et ce qu'il faut pour débloquer.

const BRANCHES := [["artisanat", "Artisanat"], ["environnement", "Environnement"], ["scientifique", "Sciences"], ["physique", "Physique"], ["art", "Arts"]]
const L_COL := 236.0
const L_NOEUD := 178.0
const H_LIGNE := 42.0
const COUL_QUALITE := {"grossiere": "8d8478", "correcte": "c9c4b8", "bonne": "7fc06a", "belle": "6aa6e0", "exceptionnelle": "e8b84a"}

signal vers_fiche

var etat: EtatClient
var branche := "environnement"
var choix := ""
var _onglets: HBoxContainer
var _titre: Label
var _toile: Control
var _fiche: VBoxContainer
var _noeuds := {}


func _init(p_etat: EtatClient) -> void:
	etat = p_etat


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
	add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var retour := Button.new()
	retour.text = "‹ Personnage"
	retour.pressed.connect(func(): vers_fiche.emit())
	h.add_child(retour)
	_titre = Label.new()
	_titre.add_theme_font_size_override("font_size", 20)
	_titre.modulate = Color("e8d090")
	_titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_titre)
	_onglets = HBoxContainer.new()
	h.add_child(_onglets)
	var corps := HBoxContainer.new()
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override("separation", 12)
	v.add_child(corps)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_child(sc)
	_toile = Control.new()
	_toile.draw.connect(_dessiner)
	sc.add_child(_toile)
	var cadre := PanelContainer.new()
	var st2 := StyleBoxFlat.new()
	st2.bg_color = Color(1, 1, 1, 0.045)
	st2.set_corner_radius_all(5)
	st2.set_content_margin_all(12)
	cadre.add_theme_stylebox_override("panel", st2)
	cadre.custom_minimum_size.x = 300
	corps.add_child(cadre)
	_fiche = VBoxContainer.new()
	_fiche.add_theme_constant_override("separation", 6)
	cadre.add_child(_fiche)
	var aide := Label.new()
	aide.text = "Vert : acquis · Doré : à ta portée · Sombre : pas encore · la barre d'une bulle montre le niveau, de 0 à 100 · Échap : fermer"
	aide.add_theme_font_size_override("font_size", 12)
	aide.modulate = Color(1, 1, 1, 0.55)
	v.add_child(aide)


func ouvrir() -> void:
	visible = true
	construire()


func fermer() -> void:
	visible = false


## Les parents d'un talent : prérequis, synergies, ou à défaut le talent primaire de son groupe.
static func parents(id: String) -> Array:
	var t: Dictionary = Donnees.talents[id]
	var res := []
	for p in t.get("prerequis", []) + t.get("synergie_de", []):
		if Donnees.talents.has(p) and not p in res:
			res.append(p)
	var g := str(t.get("groupe", ""))
	if res.is_empty() and g != id and Donnees.talents.has(g):
		res.append(g)
	return res


func construire() -> void:
	for c in _onglets.get_children():
		c.queue_free()
	for b in BRANCHES:
		var bt := Button.new()
		bt.text = b[1]
		bt.toggle_mode = true
		bt.button_pressed = b[0] == branche
		bt.pressed.connect(func():
			branche = b[0]
			choix = ""
			construire())
		_onglets.add_child(bt)
	for c in _toile.get_children():
		c.queue_free()
	_noeuds.clear()
	# un bloc par groupe : le primaire, puis ses secondaires, puis tertiaires et synergies
	var ids := Donnees.talents.keys().filter(func(i): return Donnees.talents[i].branche == branche)
	var groupes := []
	for i in ids:
		var g := str(Donnees.talents[i].get("groupe", i))
		if not g in groupes:
			groupes.append(g)
	var y := 6.0
	var droite := 0.0
	for g in groupes:
		var cols := [[], [], []]
		for i in ids:
			if str(Donnees.talents[i].get("groupe", i)) == g:
				var type := str(Donnees.talents[i].type)
				cols[0 if type == "primaire" else 1 if type == "secondaire" else 2].append(i)
		if cols[0].is_empty() and cols[1].size() == 1:
			cols = [cols[1], [], cols[2]]
		var n := maxi(1, maxi(cols[0].size(), maxi(cols[1].size(), cols[2].size())))
		for c in 3:
			var decal: float = (n - cols[c].size()) * H_LIGNE * 0.5
			for k in cols[c].size():
				_bulle(cols[c][k], Vector2(6.0 + c * L_COL, y + decal + k * H_LIGNE))
				droite = maxf(droite, 6.0 + c * L_COL + L_NOEUD + 10.0)
		y += n * H_LIGNE + 12.0
	_toile.custom_minimum_size = Vector2(droite, y)
	if choix == "":
		for i in ids:
			if choix == "" or float(etat.niveaux.get(i, 0.0)) > float(etat.niveaux.get(choix, 0.0)):
				choix = i
	rafraichir()


func _bulle(id: String, ou: Vector2) -> void:
	var b := Button.new()
	b.position = ou
	b.size = Vector2(L_NOEUD, 32)
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func():
		choix = id
		rafraichir())
	var barre := ColorRect.new()
	barre.name = "barre"
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.position = Vector2(3, 27)
	barre.size = Vector2(0, 3)
	b.add_child(barre)
	_toile.add_child(b)
	_noeuds[id] = b


func rafraichir() -> void:
	if not visible:
		return
	_titre.text = "  Talents — %d point%s à dépenser" % [etat.points, "s" if etat.points > 1 else ""]
	for id in _noeuds:
		var b: Button = _noeuds[id]
		var t: Dictionary = Donnees.talents[id]
		var niveau := float(etat.niveaux.get(id, 0.0))
		var acquis: bool = id in etat.talents
		b.text = "%s%s%s" % ["✦ " if t.type == "synergie" else "", t.nom, "  %d" % int(niveau) if niveau >= 1.0 else ""]
		var fond := Color("3f6b3a") if acquis else Color("6b5a34") if Progression.refus_deblocage(etat.talents, etat.points, id, etat.attributs) == "" else Color("2a2825")
		var sb := StyleBoxFlat.new()
		sb.bg_color = fond
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 8
		sb.content_margin_right = 6
		if id == choix:
			sb.border_color = Color("f0d890")
			sb.set_border_width_all(2)
		for e in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(e, sb)
		var barre: ColorRect = b.get_node("barre")
		barre.size.x = (L_NOEUD - 6.0) * clampf(niveau / 100.0, 0.0, 1.0)
		barre.color = Color("f0c860")
	_toile.queue_redraw()
	_remplir_fiche()


func _dessiner() -> void:
	for id in _noeuds:
		for p in parents(id):
			if not _noeuds.has(p):
				continue
			var a: Vector2 = _noeuds[p].position + Vector2(L_NOEUD, 16)
			var b: Vector2 = _noeuds[id].position + Vector2(0, 16)
			if b.x <= a.x:                 # même colonne : on relie par la gauche
				a = _noeuds[p].position + Vector2(20, 32 if b.y > a.y else 0)
				b = _noeuds[id].position + Vector2(20, 0 if b.y > a.y else 32)
			var vif: bool = id == choix or p == choix
			var pts := PackedVector2Array()
			for k in 17:
				pts.append(a.bezier_interpolate(a + Vector2(30, 0), b - Vector2(30, 0), b, k / 16.0))
			_toile.draw_polyline(pts, Color("e8d090") if vif else Color(1, 1, 1, 0.16), 2.0 if vif else 1.2, true)


# ================================================================ fiche
func _ajouter(t: String, taille := 13, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", taille)
	l.modulate = c
	_fiche.add_child(l)
	return l


func _remplir_fiche() -> void:
	for c in _fiche.get_children():
		c.queue_free()
	if choix == "":
		return
	var t: Dictionary = Donnees.talents[choix]
	var niveau := float(etat.niveaux.get(choix, 0.0))
	var acquis: bool = choix in etat.talents
	_ajouter(t.nom, 19, Color("f0e0b0"))
	_ajouter("%s · %s" % [str(t.type).capitalize(), "acquis" if acquis else "%d point%s" % [int(t.cout), "s" if int(t.cout) > 1 else ""]], 13, Color("a8e090") if acquis else Color(1, 1, 1, 0.7))
	var plafond := 100.0 if acquis else float(Donnees.regles.talents.plafond_sans_talent)
	_ajouter("Niveau %s sur 100 — %s" % [str(snappedf(niveau, 0.1)).replace(".", ","), Progression.titre(niveau)], 14, Color("e8d090"))
	var barre := ProgressBar.new()
	barre.max_value = 100.0
	barre.value = niveau
	barre.show_percentage = false
	barre.custom_minimum_size.y = 9
	_fiche.add_child(barre)
	if not acquis:
		_ajouter("Sans ce talent, on progresse jusqu'à %d seulement." % int(plafond), 12, Color(1, 1, 1, 0.55))
	var fait := _objets_de_qualite(choix)
	if not fait.is_empty():
		_ajouter("Qualité de ce que tu fabriques", 14, Color("e8d090"))
		_fiche.add_child(barre_qualite(niveau))
		var suivant := palier_suivant(niveau)
		if suivant > 0:
			_ajouter("Prochain palier au niveau %d :" % suivant, 12, Color(1, 1, 1, 0.65))
			_fiche.add_child(barre_qualite(float(suivant), false))
		_ajouter("Concerne : %s%s." % [", ".join(fait.slice(0, 5)), "…" if fait.size() > 5 else ""], 12, Color(1, 1, 1, 0.55))
	var def := str(t.definition)
	var l := _ajouter(def, 12, Color(1, 1, 1, 0.7))
	l.max_lines_visible = 6
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text = def
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if not acquis:
		var refus := Progression.refus_deblocage(etat.talents, etat.points, choix, etat.attributs)
		if refus != "":
			_ajouter("✗ " + refus, 13, Color("f0a080"))
		var b := Button.new()
		b.text = "Débloquer (%d pt)" % int(t.cout)
		b.disabled = refus != ""
		b.pressed.connect(func(): Reseau.action_ext("debloquer", [choix]))
		_fiche.add_child(b)


## Les objets dont la qualité dépend de ce talent.
static func _objets_de_qualite(talent: String) -> Array:
	var res := []
	for r in Donnees.recettes:
		var rec: Variant = Donnees.recettes[r]
		if typeof(rec) == TYPE_DICTIONARY and rec.get("qualite", false) and str(rec.get("xp", rec.get("talent", ""))) == talent:
			res.append(str(rec.nom).to_lower())
	return res


static func palier_suivant(niveau: float) -> int:
	for p in Artisanat.PALIERS_QUALITE:
		if niveau < p:
			return int(p)
	return 0


## Chances de chaque qualité à ce niveau : une barre partagée en couleurs, et les pourcentages dessous.
static func barre_qualite(niveau: float, detail := true) -> Control:
	var chances := Artisanat.chances_qualite(niveau)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 1)
	v.add_child(h)
	var textes := HFlowContainer.new()
	textes.add_theme_constant_override("h_separation", 8)
	textes.add_theme_constant_override("v_separation", 0)
	for q in chances:
		if chances[q] <= 0.0:
			continue
		var c := ColorRect.new()
		c.color = Color(COUL_QUALITE.get(q, "ffffff"))
		c.custom_minimum_size.y = 10 if detail else 6
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = chances[q]
		h.add_child(c)
		var l := Label.new()
		l.text = "%s %d %%" % [str(Donnees.qualite.get("noms", {}).get(q, q)), roundi(chances[q] * 100.0)]
		l.add_theme_font_size_override("font_size", 12 if detail else 11)
		l.modulate = Color(COUL_QUALITE.get(q, "ffffff"))
		textes.add_child(l)
	v.add_child(textes)
	return v
