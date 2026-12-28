class_name FormeMemoire
extends Mesh
## Un modèle gardé en mémoire, jamais envoyé à la carte graphique : sert à assembler des bâtiments avec
## SurfaceTool.append_from, qui sinon relirait chaque module depuis la carte graphique (très lent dans un navigateur).

var tableaux: Array


func _init(t: Array = []) -> void:
	tableaux = t


func _get_surface_count() -> int:
	return 1


func _surface_get_arrays(_i: int) -> Array:
	return tableaux


func _surface_get_primitive_type(_i: int) -> int:
	return Mesh.PRIMITIVE_TRIANGLES


func _surface_get_array_len(_i: int) -> int:
	return (tableaux[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()


func _surface_get_array_index_len(_i: int) -> int:
	return 0


func _surface_get_format(_i: int) -> int:
	return Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_COLOR
