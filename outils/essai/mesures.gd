extends Node3D
## Ce que la pièce modelée entre dans la peau, à l'arrêt et en mouvement, et l'ouverture à la couture ; adaptée ou non.
func _ready() -> void:
	CorpsAleas.asynchrone = false
	var M := {"manches": "/tmp/essai/manche_crevee.glb", "col": "/tmp/essai/fraise.glb"}
	for brut in [0, 1, 2]:
		for s in ["m", "f"]:
			for mo in 3:
				PiecesModelees.mesures.clear()
				var q := Patrons.valider({"genre": "haut", "f": {"encolure": "montante", "prof": 0.3, "m_ampl": 0.1, "long": 0.16, "cintre": 0.8}, "tissus": [{"m": "velours"}, {"m": "soie"}], "zones": {"doublure": 1}})
				if brut < 2: q["_pieces"] = M.merged({"brut": brut == 1})
				q["_e"] = true
				var id := 1 + Patrons.connus.size()
				Patrons.connus[str(id)] = q
				var ap := Apparence.defaut(s)
				ap.morpho = mo
				var p := Personnage.creer(Apparence.encoder(ap, {"tenue": {"jambes": "Item_Vet_Braies"}, "mesure": {"torse": id}}), "")
				add_child(p)
				await get_tree().process_frame
				var sk := p.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var f: Dictionary = sk.get_meta("formes", {})
				var B := ToileCorps.base(s)
				var P: PackedVector3Array = ToileCorps.reduire(s, CorpsUniversel._deformer(CorpsUniversel.piece("corps", s), s, CorpsUniversel._formes(Apparence.decoder(Apparence.encoder(ap, {})))))
				_couvert = Tailleur.tailler(q, s, CorpsUniversel._deformer(CorpsUniversel.piece("corps", s), s, CorpsUniversel._formes(Apparence.decoder(Apparence.encoder(ap, {})))), f.joints, {"dessous": true}).couvert
				PiecesModelees.mesures.resize(mini(3, PiecesModelees.mesures.size()))
				var ligne := "%s %s %d : " % [["adapté", "brut", "générateur"][brut], s, mo]
				ligne += mesurer(f, B, P, [], s) + " | "
				var temps := ""
				for x in PiecesModelees.mesures: temps += "%s %d pts %.0f ms, " % x
				p.calme = 0.0
				for e in [Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE]:
					p.etat = e
					var pire := [0.0, 0.0, 0.0, 0.0]
					for i in 60:
						p.position.x += (1.4 if e == Personnage.ETAT_MARCHE else 4.0) * 0.016
						await get_tree().process_frame
						if i % 12 == 11:
							var X := []
							for b in f.joints.size():
								X.append(sk.get_bone_global_pose(b) * Transform3D(Basis(), -(f.joints[b] as Vector3)))
							var r := _brut(f, B, P, X, s)
							for z in 4: pire[z] = maxf(pire[z], r[z])
					ligne += "%s : %.0f mm, %.1f %% (peau visible %.1f %%) ; couture %.1f mm | " % ["marche" if e == Personnage.ETAT_MARCHE else "course", pire[0], pire[1], pire[2], pire[3]]
				print(ligne, temps)
				p.queue_free()
	get_tree().quit()

var _couvert := PackedByteArray()

func _peau(p: PackedVector3Array, os: PackedInt32Array, w: PackedFloat32Array, X: Array) -> PackedVector3Array:
	if X.is_empty(): return p
	var r := PackedVector3Array()
	for i in p.size():
		var v := Vector3.ZERO
		for k in 4:
			if w[i * 4 + k] > 0.0: v += (X[os[i * 4 + k]] as Transform3D) * p[i] * w[i * 4 + k]
		r.append(v)
	return r

func mesurer(f, B, P, X, s) -> String:
	var r := _brut(f, B, P, X, s)
	return "arrêt : %.0f mm, %.1f %% (peau visible %.1f %%) ; couture %.1f mm" % r

## [profondeur maximale dans la peau (mm), part des points dedans (%), ouverture à l'emmanchure (mm)]
func _brut(f: Dictionary, B: Dictionary, P: PackedVector3Array, X: Array, _s: String) -> Array:
	var Q := _peau(P, B.os, B.w, X)
	var N := ToileCorps.normales(Q, B.tri)
	var cases := {}
	for i in Q.size():
		if float(B.bras[i]) + float(B.main[i]) < 0.3: continue
		var c := Vector3i((Q[i] / 0.05).floor())
		if not cases.has(c): cases[c] = []
		cases[c].append(i)
	var pire := 0.0
	var dedans := 0
	var total := 0
	var visible := 0
	var bord := []
	var tete := []
	for pc in f.decoupe:
		var q: ToileCorps.Piece = pc.p
		if pc.zone == "corps":
			var v := _peau(q.p, q.os, q.w, X)
			for e in q.bords.emmanchure: bord.append([v[e[0]], v[e[1]]])
			continue
		if not pc.has("cote"): continue
		var v := _peau(q.p, q.os, q.w, X)
		for i in range(0, v.size(), 3):
			if (q.g[i] < 0.004 if f.decoupe.size() > 4 else (i < 62 and i >= 31)) and int(pc.cote) > 0: tete.append(v[i])
			if q.g[i] < 0.05 or q.g[i] > 0.97: continue
			var c := Vector3i((v[i] / 0.05).floor())
			var d := INF
			var m := -1
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for dz in range(-1, 2):
						for z in cases.get(c + Vector3i(dx, dy, dz), []):
							var e := Q[z].distance_squared_to(v[i])
							if e < d:
								d = e
								m = z
			total += 1
			if m < 0: continue
			var h := (v[i] - Q[m]).dot(N[m])
			if h < -0.0005:
				dedans += 1
				if not _couvert[m]: visible += 1
				pire = maxf(pire, -h)
	var ouvert := 0.0
	for t in tete:
		var d := INF
		for b in bord: d = minf(d, t.distance_to(Geometry3D.get_closest_point_to_segment(t, b[0], b[1])))
		ouvert = maxf(ouvert, d)
	return [pire * 1000.0, 100.0 * dedans / maxi(1, total), 100.0 * visible / maxi(1, total), ouvert * 1000.0]
