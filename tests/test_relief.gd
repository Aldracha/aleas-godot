extends Node
## Test : le relief calculé par le serveur (Monde.hauteur) colle-t-il au relief affiché par Terrain3D ?
## 1) aux sommets de la grille (1 m), les deux doivent être identiques ;
## 2) entre les sommets, Terrain3D dessine des triangles et le serveur interpole en bilinéaire :
##    on mesure l'écart maximal possible (au centre de chaque maille).
## Note : Terrain3D.get_height() renvoie la hauteur du sommet inférieur gauche (pas d'interpolation),
## d'où la comparaison aux seuls sommets.

func _ready() -> void:
	var v := MondeVisuel.new(Donnees.monde)
	add_child(v)
	await get_tree().process_frame
	var m: Monde = Donnees.monde
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ecart_sommets := 0.0
	for i in 5000:
		var x := rng.randi_range(1, m.taille - 2)
		var z := rng.randi_range(1, m.taille - 2)
		ecart_sommets = maxf(ecart_sommets, absf(v.hauteur_affichee(x, z) - m.hauteur(x, z)))
	var ecarts := PackedFloat32Array()
	var praticable_max := 0.0
	var pente_max: float = Donnees.regles.deplacement.pente_max_degres
	for z in m.taille - 1:
		for x in m.taille - 1:
			var i := z * m.taille + x
			var e := absf(m.hauteurs[i] + m.hauteurs[i + m.taille + 1] - m.hauteurs[i + 1] - m.hauteurs[i + m.taille]) / 4.0
			ecarts.append(e)
			# sur les mailles où l'on peut marcher (pente < pente max), c'est ce qui compte pour les pieds
			var pente := rad_to_deg(atan(maxf(absf(m.hauteurs[i + 1] - m.hauteurs[i]), absf(m.hauteurs[i + m.taille] - m.hauteurs[i]))))
			if pente < pente_max:
				praticable_max = maxf(praticable_max, e)
	ecarts.sort()
	print("RELIEF sommets : écart max %.4f m (5000 points)" % ecart_sommets)
	print("RELIEF entre sommets : écart médian %.3f m, 99e centile %.3f m, max %.3f m, max là où l'on peut marcher %.3f m" % [
		ecarts[ecarts.size() / 2], ecarts[int(ecarts.size() * 0.99)], ecarts[-1], praticable_max])
	var ok := ecart_sommets < 0.01 and praticable_max < 0.35
	print("RELIEF ", "OK" if ok else "ÉCHEC")
	get_tree().quit(0 if ok else 1)
