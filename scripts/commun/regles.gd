class_name Regles
extends RefCounted
## Règles de déplacement partagées. Le serveur et le client appliquent EXACTEMENT ce code
## aux mêmes entrées : le client prédit son mouvement, le serveur le valide.

const PAS := 1.0 / 20.0   # un pas de simulation (= un tick serveur)


## Fait avancer un personnage d'un pas. `dir` est la direction voulue dans le plan (x, z), longueur <= 1.
## Retourne la nouvelle position au sol.
static func deplacer(monde: Monde, r: Dictionary, pos: Vector3, dir: Vector2, course: bool) -> Vector3:
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	if dir.length_squared() < 0.0001:
		return monde.position_3d(pos.x, pos.z)
	var d: Dictionary = r.deplacement
	var vitesse: float = d.vitesse_course if course else d.vitesse_marche
	var prof := monde.profondeur_eau(pos.x, pos.z)
	if prof > float(d.profondeur_gue):
		vitesse *= float(d.facteur_eau_peu_profonde)
	var cible := Vector2(pos.x, pos.z) + dir * vitesse * PAS
	var marge: float = d.marge_bord
	cible.x = clampf(cible.x, marge, monde.taille * monde.espacement - marge)
	cible.y = clampf(cible.y, marge, monde.taille * monde.espacement - marge)
	if _bloque(monde, d, pos, cible):
		# on essaie de glisser le long de l'obstacle, axe par axe
		var cx := Vector2(cible.x, pos.z)
		var cz := Vector2(pos.x, cible.y)
		if not _bloque(monde, d, pos, cx):
			cible = cx
		elif not _bloque(monde, d, pos, cz):
			cible = cz
		else:
			return monde.position_3d(pos.x, pos.z)
	return monde.position_3d(cible.x, cible.y)


static func _bloque(monde: Monde, d: Dictionary, pos: Vector3, cible: Vector2) -> bool:
	if monde.profondeur_eau(cible.x, cible.y) > float(d.profondeur_max):
		return true
	var dist := Vector2(pos.x, pos.z).distance_to(cible)
	if dist < 0.0001:
		return false
	var montee := monde.hauteur(cible.x, cible.y) - pos.y
	return montee > 0.0 and rad_to_deg(atan(montee / dist)) > float(d.pente_max_degres)
