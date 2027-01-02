extends Node
## Mesure la largeur des troncs et l'empreinte des rochers du Stylized Nature MegaKit -> donnees/p33_obstacles.json
##   godot --headless res://outils/obstacles/mesurer.tscn
## Chaque modèle devient une liste de cercles [x, z, rayon], à sa taille d'origine.

func _ready() -> void:
	var D := {"_note": "Fait par outils/obstacles/mesurer.gd. modeles : cercles [x, z, rayon] qui arrêtent le pas, à la taille d'origine du modèle. filon : rayon d'un filon.", "filon": 0.78, "modeles": {}}
	for nom in Nature.noms():
		var V: PackedVector3Array = Nature.tableaux(nom, 0)[Mesh.ARRAY_VERTEX]
		if ["CommonTree", "TwistedTree", "DeadTree", "Pine"].any(func(k): return nom.begins_with(k)):
			# le tronc : les points les plus proches de l'axe, à hauteur de genou
			var l := []
			for z in [[0.9, 1.2], [1.6, 1.2], [1.6, 2.4], [9.0, 9.0]]:
				for v in V:
					if v.y > -0.05 and v.y < z[1] and Vector2(v.x, v.z).length() < z[0]:
						l.append(Vector2(v.x, v.z).length())
				if l.size() > 5:
					break
			l.sort()
			D.modeles[nom] = [[0.0, 0.0, snappedf(l[int(l.size() * 0.5)], 0.001)]]
		elif nom.begins_with("Rock_"):
			D.modeles[nom] = _rocher(V)
	var f := FileAccess.open("res://donnees/p33_obstacles.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(D, " ", false) + "\n")
	print(JSON.stringify(D.modeles))
	get_tree().quit()


## Trois cercles qui couvrent le pied du rocher (nuées dynamiques sur les points de son contour plein).
func _rocher(V: PackedVector3Array) -> Array:
	var pied := PackedVector2Array()
	for v in V:
		if v.y < 0.9:
			pied.append(Vector2(v.x, v.z))
	var H := Geometry2D.convex_hull(pied)
	var b := Rect2(H[0], Vector2.ZERO)
	for p in H: b = b.expand(p)
	var pts := []
	for i in 24:
		for j in 24:
			var p := b.position + b.size * Vector2((i + 0.5) / 24.0, (j + 0.5) / 24.0)
			if Geometry2D.is_point_in_polygon(p, H): pts.append(p)
	var K := [pts[0], pts[pts.size() / 2], pts[-1]]
	var qui := []
	for tour in 30:
		qui = pts.map(func(p):
			var m := 0
			for k in 3:
				if p.distance_squared_to(K[k]) < p.distance_squared_to(K[m]): m = k
			return m)
		for k in 3:
			var s := Vector2.ZERO
			var n := 0
			for i in pts.size():
				if qui[i] == k:
					s += pts[i]
					n += 1
			if n > 0: K[k] = s / n
	var aire := b.size.x * b.size.y / 576.0
	var r := []
	for k in 3:
		var n: int = qui.count(k)
		r.append([snappedf(K[k].x, 0.001), snappedf(K[k].y, 0.001), snappedf(sqrt(n * aire / PI) * 1.02, 0.001)])
	return r
