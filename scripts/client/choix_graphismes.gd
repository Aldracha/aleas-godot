class_name ChoixGraphismes
extends VBoxContainer
## Le choix du niveau de graphismes et de l'herbe : le même à l'accueil, dans le menu Échap et dans l'aide du mode créatif.

var _dit: Label
var _herbe: CheckBox


func _init(largeur := 0.0) -> void:
	Rendu.lire()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	add_child(h)
	var l := Label.new()
	l.text = "Graphismes"
	h.add_child(l)
	var o := OptionButton.new()
	o.name = "Niveau"
	for n in Rendu.NOMS:
		o.add_item(n)
	o.selected = Rendu.niveau
	o.disabled = not Rendu.avance()
	h.add_child(o)
	_herbe = CheckBox.new()
	_herbe.text = "Herbe haute"
	_herbe.button_pressed = Rendu.herbe
	_herbe.disabled = not Rendu.avance()
	h.add_child(_herbe)
	_dit = Label.new()
	_dit.add_theme_font_size_override("font_size", 12)
	_dit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dit.custom_minimum_size.x = largeur
	_dit.modulate.a = 0.75
	add_child(_dit)
	o.item_selected.connect(func(n):
		Rendu.choisir(n, _herbe.button_pressed)
		_dire())
	_herbe.toggled.connect(func(oui): Rendu.choisir(Rendu.niveau, oui))
	_dire()


func _dire() -> void:
	_dit.text = Rendu.DIT[Rendu.niveau] if Rendu.avance() else "Le rendu simple est en marche (navigateur, téléphone, ou carte graphique trop ancienne) : pas de choix ici."
