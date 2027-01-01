extends Node
## Écrit quelques vêtements de l'atelier de couture, tels que le jeu les taille, pour outils/corps_universel/vers_blender.py.
##   godot --headless res://outils/couture/exporter_vetements.tscn -- /tmp/vetements.json
const LOTS := [["f", [2]], ["m", [4, 10]]]           # sexe, patrons du métier (donnees/p32_couture.json, « modeles »)


func _ready() -> void:
	var sortie := OS.get_cmdline_user_args()[0]
	CorpsUniversel._lire()
	var r := []
	for l in LOTS:
		var a := Apparence.defaut(l[0])
		a.tenue = {"pieds": "Item_Vet_Bottes"}
		a.patrons = {}
		for k in l[1]:
			var p := Patrons.valider(Donnees.couture.modeles[k])
			a.patrons[Patrons.place(p.genre)] = p
		var res := {"joints": (CorpsUniversel._D.joints[l[0]] as Array).duplicate()}
		CorpsUniversel._vetir(a, {}, res)
		var lot := {"sexe": l[0], "couvert": Array(res.couvert), "pieces": []}
		for place in res.mesure:
			var R: Dictionary = res.mesure[place][0]
			var p: Dictionary = res.mesure[place][1]
			var pc := {"nom": Patrons.nom(p), "patron": p, "surfaces": []}
			if R.has("baleines") and (not lot.has("baleines") or R.baleines.long):
				lot.baleines = {"w": _plat(R.baleines.w), "k": _plat(R.baleines.k), "b": _plat(R.baleines.b)}
			for s in R.surfaces:
				var m: ShaderMaterial = Etoffes.matiere(p, s.info, float(R.torse))
				var d := {}
				for u in m.shader.get_shader_uniform_list():
					var v: Variant = m.get_shader_parameter(u.name)
					if v is Texture2D:
						d[u.name] = (v as Texture2D).resource_path
					elif v is Color:
						d[u.name] = (v as Color).to_html(false)
					elif v is Vector2 or v is Vector3 or v is Vector4:
						d[u.name] = [v.x, v.y] + ([v.z] if not v is Vector2 else []) + ([v.w] if v is Vector4 else [])
					elif v != null:
						d[u.name] = v
				var t: Dictionary = p.tissus[int(s.info.t)] if s.info.quoi == "tissu" else {}
				pc.surfaces.append({"quoi": s.info.quoi, "etoffe": "%s, %s" % [Donnees.couture.matieres[t.m].nom, Patrons.lire_teinture(t.c)] if not t.is_empty() else "", "u": d,
					"v": _plat(s.a[Mesh.ARRAY_VERTEX]), "n": _plat(s.a[Mesh.ARRAY_NORMAL]), "uv": _plat(s.a[Mesh.ARRAY_TEX_UV]), "c": _plat(s.a[Mesh.ARRAY_COLOR]),
					"os": Array(s.a[Mesh.ARRAY_BONES]), "w": Array(s.a[Mesh.ARRAY_WEIGHTS]), "ix": Array(s.a[Mesh.ARRAY_INDEX])})
			lot.pieces.append(pc)
		r.append(lot)
	FileAccess.open(sortie, FileAccess.WRITE).store_string(JSON.stringify(r))
	print("écrit : ", sortie)
	get_tree().quit()


func _plat(l: Variant) -> Array:
	var r := []
	for x in l:
		if x is Vector2:
			r.append_array([x.x, x.y])
		elif x is Vector3:
			r.append_array([x.x, x.y, x.z])
		else:
			r.append_array([x.r, x.g, x.b])
	return r
