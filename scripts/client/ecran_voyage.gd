class_name EcranVoyage
extends CanvasLayer
## Le voile entre deux cartes : il se pose, la nouvelle carte se construit derrière, puis il se lève.

signal pose

static var _ici: EcranVoyage
var _fond: ColorRect
var _bas: Label


static func montrer(arbre: SceneTree, titre: String, dessous := "Tu prends la route…", vite := false) -> EcranVoyage:
	if is_instance_valid(_ici):
		_ici._bas.text = dessous
		return _ici
	_ici = EcranVoyage.new()
	arbre.root.add_child(_ici)
	_ici._titre(titre, dessous)
	if vite:
		_ici._fond.modulate.a = 1.0
	else:
		_ici.create_tween().tween_property(_ici._fond, "modulate:a", 1.0, 0.45)
	_ici.get_tree().create_timer(0.05 if vite else 0.5).timeout.connect(_ici.pose.emit)
	return _ici


static func dire(t: String) -> void:
	if is_instance_valid(_ici):
		_ici._bas.text = t


static func lever() -> void:
	if is_instance_valid(_ici):
		var v := _ici
		_ici = null
		var t := v.create_tween()
		t.tween_interval(0.25)
		t.tween_property(v._fond, "modulate:a", 0.0, 0.7)
		t.tween_callback(v.queue_free)


func _init() -> void:
	layer = 90
	_fond = ColorRect.new()
	_fond.color = Color("0d100e")
	_fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fond.modulate.a = 0.0
	add_child(_fond)


func _titre(titre: String, dessous: String) -> void:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fond.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	var t := InterfaceCreatif.texte(titre, 40, Color("f0e0b0"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_bas = InterfaceCreatif.texte(dessous, 17, Color(1, 1, 1, 0.65))
	_bas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_bas)
