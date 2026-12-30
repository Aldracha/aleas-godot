extends "res://outils/vitrine/vitrine.gd"
## Les murs, murets, remparts et portes du mode créatif : --jeu murs | rempart | portes | compos
class Pente:
	extends Monde
	func hauteur(x: float, z: float) -> float:
		return 0.4 * sin(x * 0.16) + 0.2 * cos(z * 0.2)


func _mur(e: Dictionary, m: Monde) -> void:
	var t0 := Time.get_ticks_usec()
	var r := FormesMurs.assembler(e, m)
	print(e.style, " ", (Time.get_ticks_usec() - t0) / 1000, " ms ", r.mur.surface_get_array_index_len(0) / 3 if r.mur.get_surface_count() else 0, " triangles")
	for k in ["mur", "battants"]:
		if r[k]:
			var mi := MeshInstance3D.new()
			mi.mesh = r[k]
			mi.material_override = Kits.materiau()
			add_child(mi)


func murs() -> void:
	var m := Pente.new()
	var z := 0.0
	for s in ["muret", "mur_moellons", "mur_pierre", "mur_brique", "mur_enduit", "palissade", "cloture", "claie", "grille", "haie"]:
		var k := int(z / 5.0)
		var x := -13.0 if k % 2 == 0 else 1.0
		_mur({"style": s, "points": [[x, -z], [x + 8, -z], [x + 11, -z - 3]], "ouv": [{"s": 0, "u": 0.35, "t": ["portillon", "porte", "cochere", "arche", "passage"][k % 5]}]}, m)
		z += 5.0
	_vue([0.0, 9.0, 14.0, 0.0, 0.0, -14.0])


func rempart() -> void:
	var m := Monde.new()
	m = FormesCreation.Plat.new()
	_mur({"style": "rempart", "points": [[-14, 0], [14, 0], [20, -16], [-20, -16]], "ferme": true, "alt": 8.0, "tours": {"0": {"r": 2.8}, "1": {"r": 3.0, "cotes": 4, "sup": 2.0}, "2": {"r": 2.6, "cotes": 16, "toit": true, "sup": 1.5}, "3": {"cotes": 4, "toit": true, "r": 2.6}},
		"ouv": [{"s": 0, "u": 0.5, "t": "fortifiee", "ouverte": true}]}, m)
	_vue([-4.0, 11.0, 26.0, 0.0, 4.0, -2.0])


func portes() -> void:
	var m := FormesCreation.Plat.new()
	var k := 0
	for t in ["portillon", "porte", "cochere", "arche", "fortifiee", "passage"]:
		_mur({"style": ["mur_moellons", "mur_enduit", "mur_brique", "mur_pierre", "enceinte", "muret"][k], "points": [[-15 + 10 * (k % 3), -9 * (k / 3)], [-6 + 10 * (k % 3), -9 * (k / 3)]], "haut": [2.4, 2.8, 3.4, 4.2, 6.0, 0.9][k], "ouv": [{"s": 0, "u": 0.5, "t": t, "tours": false, "ouverte": k == 2, "baissee": k == 4}]}, m)
		k += 1
	_vue([-1.0, 5.0, 15.0, 0.0, 1.5, -3.0])


func compos() -> void:
	var x := -22.0
	for c in ["tour", "escalier_rempart", "escalier_pierre", "pilier", "dalle", "clocher", "puits", "pont"]:
		var mi := MeshInstance3D.new()
		mi.mesh = FormesCreation.mesh("compo:" + c)
		mi.material_override = Kits.materiau()
		mi.position = Vector3(x, 0, 0)
		add_child(mi)
		x += 7.0 if c != "puits" else 16.0
	_vue([0.0, 12.0, 34.0, 2.0, 5.0, 0.0])


func _vue(v: Array) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--vue"):
		v = Array(a[a.find("--vue") + 1].split_floats(","))
	cam.position = Vector3(v[0], v[1], v[2])
	cam.look_at(Vector3(v[3], v[4], v[5]))


## Les escaliers : ceux du kit à leur taille, puis les courts, dans le même style.
func escaliers() -> void:
	var x := -7.0
	for c in ["kit:Stair_Interior_Simple", "kit:Stair_Interior_Solid", "compo:escalier_kit", "compo:escalier_court", "compo:escalier_meunier"]:
		var mi := MeshInstance3D.new()
		mi.mesh = FormesCreation.mesh(c)
		mi.material_override = Kits.materiau()
		mi.position = Vector3(x, 0, 0)
		mi.rotation.y = 0.6
		add_child(mi)
		x += 3.4
	_vue([0.0, 3.0, 11.0, 0.0, 1.4, -1.0])


func maisons() -> void:
	var m := Pente.new()
	_mur({"style": "maison_pierre", "points": [[-14, 0], [-7, 0]], "graine": 5, "pans": {"0:1:0": "porte", "0:2:0": "fenetre"}}, m)
	_mur({"style": "maison_colombage", "points": [[-14, -6], [-9, -6], [-6.5, -9]], "graine": 8, "pans": {"0:0:0": "fenetre"}}, m)
	_mur({"style": "maison_brique", "points": [[-4, 0], [5, 0], [5, -6.5], [-4, -6.5]], "ferme": true, "niveaux": 2, "mat_haut": "colombage", "graine": 1234, "toit": "toit_tuile", "pans": {"0:1:0": "porte", "0:3:0": "fenetre", "0:0:1": "fenetre", "0:2:1": "fenetre", "1:1:0": "vitrine", "1:1:1": "fenetre"}}, m)
	_mur({"style": "maison_rondins", "points": [[8, 0], [15, 0], [15, -5], [8, -5]], "ferme": true, "graine": 77, "toit": "toit_chaume", "pente": 48.0, "pans": {"0:1:0": "porte", "0:2:0": "fenetre"}}, m)
	_vue([1.0, 7.0, 16.0, 0.5, 2.2, -3.0])
