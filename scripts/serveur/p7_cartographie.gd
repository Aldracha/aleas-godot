class_name Cartographie
extends RefCounted
## PALIER 7 — squelette. Brouillard personnel (cases de 16 m), cartes-objets dessinées, usure et falsification.
## GDD §6.3 : pas de mini-carte ; on s'oriente avec une carte physique.

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p7_social.json").cartographie


## Marque les cases vues autour d'une position ; `explore` est un PackedByteArray (1 bit par case) du personnage.
func explorer(explore: PackedByteArray, pos: Vector3, taille_monde: int, rayon_vue := 48.0) -> void:
	var n := taille_monde / int(D.case_m)
	if explore.size() < (n * n + 7) / 8:
		explore.resize((n * n + 7) / 8)
	var c := int(D.case_m)
	for dz in range(-int(rayon_vue), int(rayon_vue) + 1, c):
		for dx in range(-int(rayon_vue), int(rayon_vue) + 1, c):
			var x := int(pos.x + dx) / c
			var z := int(pos.z + dz) / c
			if x >= 0 and z >= 0 and x < n and z < n and Vector2(dx, dz).length() <= rayon_vue:
				var i := z * n + x
				explore[i >> 3] |= 1 << (i & 7)


func dessiner_carte(_j: Dictionary, _zone: Rect2) -> String:
	return "À implémenter (palier 7)."
