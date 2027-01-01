extends Node
func _ready():
	var R := PiecesModelees._reference()
	var T := Tailleur.tailler({"genre": "haut", "f": {"encolure": "montante", "prof": 0.3, "long": 0.0, "cintre": 0.6, "m_long": 0.0}, "tissus": [{"m": "lin", "c": {}}]}, "m", R.v, R.j, {})
	var b := PiecesModelees._bord(T.pieces[0].p)
	print("col ", b.c, " n ", b.l.size())
	for i in range(0, b.l.size(), 8): print("%.2f %.3f %.3f" % [b.l[i][0], b.l[i][1], b.l[i][2]])
	FileAccess.open("/tmp/essai/bord_col.json", FileAccess.WRITE).store_string(JSON.stringify([[b.c.x, b.c.y, b.c.z], b.l.map(func(x): return [x[0], x[1], x[2]])]))
	var S := PiecesModelees._support_manche("m", R.v, R.j, 1.0)
	print("manche ", S.p.size(), " ", S.p[31], S.p[-1])
	var G := PiecesModelees._attacher("x", "/tmp/essai/manche_crevee.glb")
	for part in G.parts:
		var mx := [0.0, 0.0, 0.0]
		for a in part.att:
			for z in 3: mx[z] = maxf(mx[z], absf(a[2 + z]))
		print(part.p.size(), " ", part.t, " ", mx)
		var nb := 0
		for i in part.att.size():
			if absf(part.att[i][2]) > 0.15:
				nb += 1
				if nb < 6: print("  ", part.p[i], part.att[i])
		print("  loin : ", nb)
	for c in [1.0, -1.0]:
		var q = PiecesModelees.manche("/tmp/essai/manche_crevee.glb", "m", R.v, R.j, c)
		var z := 0
		for x in q:
			var pire := 0.0
			var part = G.parts[z]
			for i in x[0].p.size():
				pire = maxf(pire, x[0].p[i].distance_to(part.p[i] * Vector3(c, 1, 1)))
				var s := 0.0
				for k in 4: s += x[0].w[i * 4 + k]
				if s < 0.9: print("poids ", s)
			print("écart à l'original, mm : ", pire * 1000, " os ", x[0].os.size() / 4, " w ", x[0].w.size() / 4, " uv ", x[0].uv.size(), " p ", x[0].p.size())
			z += 1
	get_tree().quit()
