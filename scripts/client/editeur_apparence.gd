class_name EditeurApparence
extends VBoxContainer
## Réglages d'une apparence composée (lot 4) : à la création du personnage, chez la barbière, ou avec /mj miroir.
## Une ligne par trait : pastilles pour les couleurs, flèches pour les formes. Le personnage se voit à côté (ApercuPerso).

signal change

const TOUT := ["sexe", "taille", "morpho", "peau", "yeux", "visage", "sourcils", "cheveux", "couleur", "barbe", "marque", "marque2"]
const BARBIER := ["cheveux", "couleur", "barbe", "sourcils"]
const NOMS := {"sexe": "Corps", "taille": "Taille", "morpho": "Morphologie", "peau": "Peau", "yeux": "Yeux", "visage": "Visage",
	"sourcils": "Sourcils", "cheveux": "Coiffure", "couleur": "Couleur", "barbe": "Barbe", "marque": "Marque", "marque2": "Autre marque"}
const COULEURS := ["peau", "yeux", "couleur"]

var a := {}                  # gènes, plus gris / calvitie / tenue quand on part d'un personnage existant
var _champs: Array
var _lignes := {}            # gène -> fonction qui rafraîchit la ligne
var _barbe: Control


func _init(depart: Dictionary, champs: Array = TOUT) -> void:
	a = depart.duplicate(true)
	_champs = champs
	add_theme_constant_override("separation", 3)
	for g in champs:
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 4)
		var t := Label.new()
		t.text = NOMS[g]
		t.custom_minimum_size.x = 96
		t.add_theme_font_size_override("font_size", 13)
		l.add_child(t)
		add_child(l)
		if g == "sexe":
			_choix_sexe(l)
		elif g == "taille":
			_glissiere(l)
		elif g in COULEURS:
			_pastilles(l, g)
		else:
			_fleches(l, g)
		if g == "barbe":
			_barbe = l
	rafraichir()


func code() -> String:
	return Apparence.encoder(a, a)


func fixer(nouvelle: Dictionary) -> void:
	a.merge(nouvelle, true)
	rafraichir()
	change.emit()


func rafraichir() -> void:
	for g in _lignes:
		(_lignes[g] as Callable).call()
	if _barbe:
		_barbe.visible = a.sexe == "m"


func _mettre(g: String, v: Variant) -> void:
	a[g] = v
	if g == "sexe":
		if v == "f":
			a.barbe = 0
		if int(a.taille) in [int(Donnees.apparence.taille.m), int(Donnees.apparence.taille.f)]:
			a.taille = int(Donnees.apparence.taille[v])      # la taille moyenne suit, tant qu'on n'y a pas touché
	rafraichir()
	change.emit()


func _choix_sexe(l: HBoxContainer) -> void:
	var bs := {}
	for s in [["m", "Masculin"], ["f", "Féminin"]]:
		var b := Button.new()
		b.text = s[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _mettre("sexe", s[0]))
		l.add_child(b)
		bs[s[0]] = b
	_lignes["sexe"] = func():
		for s in bs:
			bs[s].set_pressed_no_signal(a.sexe == s)


func _glissiere(l: HBoxContainer) -> void:
	var h := HSlider.new()
	h.min_value = int(Donnees.apparence.taille.min)
	h.max_value = int(Donnees.apparence.taille.max)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.tooltip_text = "Fixe une fois le personnage créé."
	l.add_child(h)
	var t := Label.new()
	t.custom_minimum_size.x = 56
	t.add_theme_font_size_override("font_size", 13)
	l.add_child(t)
	h.value_changed.connect(func(v): _mettre("taille", int(v)))
	_lignes["taille"] = func():
		h.set_value_no_signal(int(a.taille))
		t.text = "%d,%02d m" % [int(a.taille) / 100, int(a.taille) % 100]


func _pastilles(l: HBoxContainer, g: String) -> void:
	var liste: Array = Donnees.apparence[Apparence.LISTES[g]]
	var bs := []
	for i in liste.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(24, 22)
		b.tooltip_text = liste[i].nom
		b.pressed.connect(func(): _mettre(g, i))
		l.add_child(b)
		bs.append(b)
	_lignes[g] = func():
		for i in bs.size():
			var st := StyleBoxFlat.new()
			st.bg_color = Color(str(liste[i].c))
			st.set_corner_radius_all(4)
			st.set_border_width_all(3 if int(a[g]) == i else 1)
			st.border_color = Color("f0d890") if int(a[g]) == i else Color(0, 0, 0, 0.5)
			for e in ["normal", "hover", "pressed", "focus"]:
				bs[i].add_theme_stylebox_override(e, st)


func _fleches(l: HBoxContainer, g: String) -> void:
	var liste: Array = Donnees.apparence[Apparence.LISTES[g]]
	var avant := Button.new()
	avant.text = "‹"
	avant.custom_minimum_size.x = 30
	l.add_child(avant)
	var t := Label.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 13)
	l.add_child(t)
	var apres := Button.new()
	apres.text = "›"
	apres.custom_minimum_size.x = 30
	l.add_child(apres)
	avant.pressed.connect(func(): _mettre(g, posmod(int(a[g]) - 1, liste.size())))
	apres.pressed.connect(func(): _mettre(g, posmod(int(a[g]) + 1, liste.size())))
	_lignes[g] = func():
		var e: Variant = liste[int(a[g])]
		t.text = str(e.nom) if typeof(e) == TYPE_DICTIONARY else str(e)
