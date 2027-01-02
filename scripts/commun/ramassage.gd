class_name Ramassage
extends RefCounted
## Le bois mort et les cailloux, à ramasser à mains nues (2 janvier) : il faut une hache pour abattre un arbre et une pioche pour casser
## un rocher, donc de quoi tailler ses premiers outils. Il y en a sous les arbres et au pied des rochers, toujours aux mêmes places
## sur une carte donnée : le serveur et les clients les sèment pareil.

const IDS := 5000000                      # + numéro de l'arbre ou du rocher


static func semer(monde: Monde) -> void:
	monde.menues = []
	monde.oublier_places()
	var H := RandomNumberGenerator.new()
	var ville := not Donnees.capitale.is_empty()
	for r in monde.ressources:
		var t := str(r[1])
		if not t in ["pin", "chene", "rocher"] or (r.size() > 6 and int(r[6]) < 0):
			continue
		H.seed = hash([int(r[0]), roundi(float(r[2])), 7])
		var de := H.randf()
		var quoi := ""
		if t == "rocher":
			quoi = "cailloux" if de < 0.6 else ""
		else:
			quoi = "branche" if de < 0.34 else ("cailloux" if de < 0.43 else "")
		if quoi == "":
			continue
		var p := Vector2(float(r[2]), float(r[3])) + Vector2.from_angle(H.randf() * TAU) * H.randf_range(1.5, 3.0)
		if p.x < 3.0 or p.y < 3.0 or p.x > monde.taille - 3.0 or p.y > monde.taille - 3.0 or monde.profondeur_eau(p.x, p.y) > -0.15:
			continue
		if ville and p.distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 3.0:
			continue
		monde.menues.append([IDS + int(r[0]), quoi, p.x, p.y, H.randf() * TAU, H.randf_range(0.85, 1.2), 0, "", monde.hauteur(p.x, p.y)])
