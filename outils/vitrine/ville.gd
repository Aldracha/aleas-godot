extends "res://outils/vitrine/vitrine.gd"
## Les bâtiments de la ville, habillés avec le kit : --jeu plans [--liste rue_etroite,…]
func plans() -> void:
	var a := OS.get_cmdline_user_args()
	var L: Array = ["rue_etroite", "rue_colombage", "rue_brique", "rue_bourgeoise", "rue_echoppe", "rue_taverne", "rue_grange", "rue_chapelle"]
	if a.has("--liste"):
		L = Array(a[a.find("--liste") + 1].split(","))
	var loin := a.has("--loin")
	var x := 0.0
	for k in L.size():
		var P: Dictionary = Donnees.construction.plans[L[k]]
		var s := {"id": 900000 + k, "x": 17.3 * k + 3.0, "z": 5.1 * k, "w": P.w, "d": P.d, "modules": P.modules, "ville": true, "plan": L[k]}
		var col := k % 4
		if col == 0:
			x = -13.0
		x += float(P.w)
		var t := Transform3D(Basis(Vector3.UP, 0.0), Vector3(x, 0, -float(k / 4) * 14.0))
		x += float(P.w) + 1.4
		var t0 := Time.get_ticks_usec()
		var m := HabitVille.assembler(s, P.modules, loin)
		print(L[k], " ", (Time.get_ticks_usec() - t0) / 1000, " ms ", m.surface_get_array_index_len(0) / 3, " triangles")
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Kits.materiau()
		mi.transform = t
		add_child(mi)
		for q in P.modules:
			if str(q.t).ends_with("_porte"):
				var b := MeshInstance3D.new()
				b.mesh = HabitVille.battant(s, q)
				b.material_override = Kits.materiau()
				b.transform = t * FormesBatiments.transformation(s, q) * Transform3D(Basis(), Vector3(-0.51, 0, 0))
				add_child(b)
	var vue := a[a.find("--vue") + 1].split_floats(",") if a.has("--vue") else PackedFloat64Array([2.0, 6.0, 20.0, 1.0, 3.0, -2.0])
	cam.position = Vector3(vue[0], vue[1], vue[2])
	cam.look_at(Vector3(vue[3], vue[4], vue[5]))
