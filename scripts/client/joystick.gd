class_name Joystick
extends Control
## Manette virtuelle pour les écrans tactiles : renvoie une direction (longueur 0 à 1).

var direction := Vector2.ZERO
var _doigt := -1
var _centre := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _doigt == -1:
			_doigt = e.index
			_centre = e.position
		elif not e.pressed and e.index == _doigt:
			_doigt = -1
			direction = Vector2.ZERO
		queue_redraw()
	elif e is InputEventScreenDrag and e.index == _doigt:
		direction = ((e.position - _centre) / 70.0).limit_length(1.0)
		queue_redraw()


func _draw() -> void:
	var c := _centre if _doigt != -1 else size / 2.0
	draw_circle(c, 70, Color(1, 1, 1, 0.12))
	draw_arc(c, 70, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(c + direction * 70, 28, Color(1, 1, 1, 0.4))
