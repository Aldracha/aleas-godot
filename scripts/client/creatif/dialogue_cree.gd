class_name DialogueCree
extends CanvasLayer
## Joue le dialogue d'un personnage créé : en promenade dans le mode créatif, et dans l'atelier pour l'essayer.
## dialogue : {debut: id, revoir: id (déjà rencontré), repliques: [{id, texte, reponses: [{texte, vers}]}]}

signal fini

var _boite: PanelContainer
var _texte: Label
var _nom: Label
var _reponses: VBoxContainer
var _d := {}
var _memoire := {}


func _init() -> void:
	layer = 14
	visible = false


func _ready() -> void:
	_boite = PanelContainer.new()
	_boite.add_theme_stylebox_override("panel", InterfaceCreatif.style(Color(0.06, 0.06, 0.1, 0.94), 14))
	_boite.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boite.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boite.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_boite.offset_bottom = -40
	_boite.custom_minimum_size = Vector2(700, 120)
	add_child(_boite)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	_boite.add_child(v)
	_nom = InterfaceCreatif.texte("", 15, Color("b0b8ff"))
	v.add_child(_nom)
	_texte = InterfaceCreatif.texte("", 16, Color.WHITE)
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD
	_texte.custom_minimum_size.x = 670
	v.add_child(_texte)
	_reponses = VBoxContainer.new()
	v.add_child(_reponses)


## memoire : ce personnage a-t-il déjà parlé à ce joueur ? (rempli ici)
func ouvrir(e: Dictionary, memoire := {}) -> void:
	_d = e.get("dialogue", {})
	_memoire = memoire
	_nom.text = str(e.nom) if str(e.get("nom", "")) != "" else "Inconnu"
	if str(e.get("metier", "")) != "" and not Donnees._simplifier(_nom.text).contains(Donnees._simplifier(str(e.metier))):
		_nom.text += ", " + str(e.metier).to_lower()
	visible = true
	var debut := str(_d.get("debut", ""))
	if _memoire.get("vu", false) and str(_d.get("revoir", "")) != "":
		debut = str(_d.revoir)
	_memoire.vu = true
	aller(debut)


static func replique(d: Dictionary, id: String) -> Dictionary:
	for r in d.get("repliques", []):
		if str(r.id) == id:
			return r
	return {}


func aller(id: String) -> void:
	for x in _reponses.get_children():
		_reponses.remove_child(x)
		x.queue_free()
	var r := replique(_d, id)
	if r.is_empty():
		_texte.text = "(Ce personnage n'a encore rien à dire.)" if _d.get("repliques", []).is_empty() else ""
		if _texte.text == "":
			fermer()
			return
	else:
		_texte.text = str(r.texte)
	for x in r.get("reponses", []):
		if str(x.get("texte", "")).strip_edges() != "":
			_bouton(str(x.texte), func(): aller(str(x.get("vers", ""))) if str(x.get("vers", "")) != "" else fermer())
	if r.get("reponses", []).is_empty():
		_bouton("Au revoir", fermer)
	_boite.reset_size()


func _bouton(t: String, f: Callable) -> void:
	var b := InterfaceCreatif.bouton(t, f)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	_reponses.add_child(b)


func fermer() -> void:
	if visible:
		visible = false
		fini.emit()
