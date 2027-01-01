class_name ToileCorps
extends RefCounted
## Ce qu'il faut savoir d'un corps pour tailler dessus (couture, 1er janvier) : ses sommets sans les doublures de texture, leurs
## voisins, à quoi ils tiennent (bras, jambe, tête), et de quoi couper une forme le long d'une ligne quelconque.

static var _B := {}


## Le corps d'un sexe, une fois pour toutes : {n, de (sommet du modèle), vers (sommet réduit), tri, debut, vois, os, w, bras, jambe, tete, main}.
static func base(s: String) -> Dictionary:
	if _B.has(s):
		return _B[s]
	CorpsUniversel._lire()
	var p := CorpsUniversel.piece("corps", s)
	var fus: PackedInt32Array = p.fus
	var vers := PackedInt32Array()
	vers.resize(p.n)
	var vu := {}                                           # le numéro de groupe n'est pas un numéro de sommet
	var de := PackedInt32Array()
	for i in int(p.n):
		if not vu.has(fus[i]):
			vu[fus[i]] = de.size()
			de.append(i)
		vers[i] = vu[fus[i]]
	var n := de.size()
	var ix: PackedInt32Array = p.lods[0][0]
	var tri := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		var a := vers[ix[t]]
		var b := vers[ix[t + 1]]
		var c := vers[ix[t + 2]]
		if a != b and b != c and a != c:
			tri.append_array([a, b, c])
	var ens := []
	ens.resize(n)
	for i in n:
		ens[i] = {}
	for t in range(0, tri.size(), 3):
		for k in 3:
			ens[tri[t + k]][tri[t + (k + 1) % 3]] = true
			ens[tri[t + k]][tri[t + (k + 2) % 3]] = true
	var debut := PackedInt32Array()
	var vois := PackedInt32Array()
	for i in n:
		debut.append(vois.size())
		for k in ens[i]:
			vois.append(k)
	debut.append(vois.size())
	var noms: Array = CorpsUniversel._D.os
	var genre := PackedInt32Array()                  # 1 bras, 2 jambe, 3 tête, 4 main, 0 tronc
	for o in noms:
		var q := str(o)
		genre.append(1 if q.begins_with("upperarm") or q.begins_with("lowerarm") else 2 if q.begins_with("thigh") or q.begins_with("calf") or q.begins_with("foot") or q.begins_with("ball") else
			3 if q == "Head" else 4 if q.begins_with("hand") or q.contains("_0") and not q.begins_with("spine") and not q.begins_with("neck") else 0)
	var os := PackedInt32Array()
	var w := PackedFloat32Array()
	var parts := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for g in 5:
		parts[g].resize(n)
	for i in n:
		var f := de[i]
		for k in 4:
			var o: int = p.os[f * 4 + k]
			var x: float = p.poids[f * 4 + k]
			os.append(o)
			w.append(x)
			parts[genre[o]][i] += x
	_B[s] = {"n": n, "de": de, "vers": vers, "tri": tri, "debut": debut, "vois": vois, "os": os, "w": w, "bras": parts[1], "jambe": parts[2], "tete": parts[3], "main": parts[4]}
	return _B[s]


## Les positions de ce corps (formes mêlées), sans les doublures.
static func reduire(s: String, v: PackedVector3Array) -> PackedVector3Array:
	var B := base(s)
	var de: PackedInt32Array = B.de
	var r := PackedVector3Array()
	r.resize(de.size())
	for i in de.size():
		r[i] = v[de[i]]
	return r


static func normales(P: PackedVector3Array, tri: PackedInt32Array) -> PackedVector3Array:
	var nn := PackedVector3Array()
	nn.resize(P.size())
	for t in range(0, tri.size(), 3):
		var i := tri[t]
		var j := tri[t + 1]
		var k := tri[t + 2]
		var g := (P[k] - P[i]).cross(P[j] - P[i])
		nn[i] += g
		nn[j] += g
		nn[k] += g
	for i in nn.size():
		nn[i] = nn[i].normalized()
	return nn


# ================================================================ une forme qu'on coupe
## Une pièce : sommets (p, n, uv, os et poids par 4, g : un nombre libre), triangles, et ses bords : {nom: [arêtes a, b, …]}.
class Piece:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var os := PackedInt32Array()
	var w := PackedFloat32Array()
	var g := PackedFloat32Array()
	var baleines := {}                                    # jupes : ce qui les tient (Tailleur._tomber)
	var par := PackedVector2Array()                       # jupes : angle et hauteur, de 0 à 1
	var tri := PackedInt32Array()
	var bords := {}

	func ajouter(q: Vector3, nq: Vector3, u: Vector2, o: PackedInt32Array, x: PackedFloat32Array, de: int, libre := 0.0) -> int:
		p.append(q)
		n.append(nq)
		uv.append(u)
		for k in 4:
			os.append(o[de * 4 + k])
			w.append(x[de * 4 + k])
		g.append(libre)
		return p.size() - 1

	## Le sommet à la part t entre a et b.
	func entre(a: int, b: int, t: float) -> int:
		p.append(p[a].lerp(p[b], t))
		n.append(n[a].lerp(n[b], t).normalized())
		uv.append(uv[a].lerp(uv[b], t))
		g.append(lerpf(g[a], g[b], t))
		var d := {}
		for k in 4:
			d[os[a * 4 + k]] = float(d.get(os[a * 4 + k], 0.0)) + w[a * 4 + k] * (1.0 - t)
			d[os[b * 4 + k]] = float(d.get(os[b * 4 + k], 0.0)) + w[b * 4 + k] * t
		_poids(d)
		return p.size() - 1

	func _poids(d: Dictionary) -> void:
		var l := d.keys()
		l.sort_custom(func(x, y): return d[x] > d[y])
		var s := 0.0
		for k in 4:
			s += float(d[l[k]]) if k < l.size() else 0.0
		for k in 4:
			os.append(int(l[k]) if k < l.size() else 0)
			w.append(float(d[l[k]]) / maxf(s, 1e-6) if k < l.size() else 0.0)

	## Ne garde que là où f > 0 ; le bord neuf prend ce nom. f : une valeur par sommet.
	func couper(f: PackedFloat32Array, nom: String) -> void:
		var neuf := PackedInt32Array()
		var arete := {}
		var bord: Array = bords.get(nom, [])
		var n0 := p.size()
		var milieu := func(a: int, b: int) -> int:
			var c := mini(a, b) * n0 + maxi(a, b)
			if not arete.has(c):
				var x := mini(a, b)
				var y := maxi(a, b)
				arete[c] = entre(x, y, clampf(f[x] / (f[x] - f[y]), 0.02, 0.98))
			return arete[c]
		for t in range(0, tri.size(), 3):
			var s := [tri[t], tri[t + 1], tri[t + 2]]
			var d := 0
			for k in 3:
				d += 1 if f[s[k]] > 0.0 else 0
			if d == 3:
				neuf.append_array(s)
			elif d == 2:
				var k := 0
				while f[s[k]] > 0.0:
					k += 1
				var a: int = s[(k + 1) % 3]
				var b: int = s[(k + 2) % 3]
				var x: int = milieu.call(b, s[k])
				var y: int = milieu.call(a, s[k])
				neuf.append_array([a, b, x, a, x, y])
				bord.append([x, y])
			elif d == 1:
				var k := 0
				while f[s[k]] <= 0.0:
					k += 1
				var x: int = milieu.call(s[k], s[(k + 1) % 3])
				var y: int = milieu.call(s[k], s[(k + 2) % 3])
				neuf.append_array([s[k], x, y])
				bord.append([x, y])
		tri = neuf
		# les bords d'avant, recoupés
		for b in bords:
			if b == nom:
				continue
			var l := []
			for e in bords[b]:
				var fa := f[e[0]] > 0.0 if e[0] < n0 else true
				var fb := f[e[1]] > 0.0 if e[1] < n0 else true
				if fa and fb:
					l.append(e)
				elif fa or fb:
					var m: int = milieu.call(e[0], e[1])
					l.append([e[0], m] if fa else [m, e[1]])
			bords[b] = l
		bords[nom] = bord

	## Enlève les sommets qui ne servent plus.
	func tasser() -> void:
		var vers := PackedInt32Array()
		vers.resize(p.size())
		vers.fill(-1)
		var q := Piece.new()
		for i in tri.size():
			var a := tri[i]
			if vers[a] < 0:
				vers[a] = q.ajouter(p[a], n[a], uv[a], os, w, a, g[a])
			tri[i] = vers[a]
		for b in bords:
			var l := []
			for e in bords[b]:
				if vers[e[0]] >= 0 and vers[e[1]] >= 0:
					l.append([vers[e[0]], vers[e[1]]])
			bords[b] = l
		p = q.p
		n = q.n
		uv = q.uv
		os = q.os
		w = q.w
		g = q.g

	## Les bords de ce nom, mis bout à bout : [[sommets dans l'ordre, fermé ?]…], du plus long au plus court.
	func boucles(nom: String) -> Array:
		var suite := {}
		var arrive := {}
		for e in bords.get(nom, []):
			suite[e[0]] = e[1]
			arrive[e[1]] = true
		var r := []
		var vu := {}
		for depart in suite.keys().filter(func(x): return not arrive.has(x)) + suite.keys():
			if vu.has(depart):
				continue
			var l := [depart]
			vu[depart] = true
			var x: int = depart
			var ferme := false
			while suite.has(x):
				x = suite[x]
				if x == depart:
					ferme = true
					break
				if vu.has(x):
					break
				vu[x] = true
				l.append(x)
			if l.size() > 2:
				r.append([l, ferme])
		r.sort_custom(func(a, b): return a[0].size() > b[0].size())
		return r
