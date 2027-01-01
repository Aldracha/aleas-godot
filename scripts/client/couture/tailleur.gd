class_name Tailleur
extends RefCounted
## Taille un vêtement sur un corps (couture, 1er janvier). Un patron (Patrons) dit la coupe, les étoffes, les bords et les ornements ;
## on en fait des formes posées sur CE corps, avec sa taille, sa carrure et son embonpoint, tenues par le même squelette.
##  - corsage, manches, pantalon : la peau elle-même, gonflée, lissée comme un tissu, puis coupée le long des lignes du patron ;
##  - jupes et bas de robe : des anneaux qui tombent de la taille, écartés par les hanches, l'évasement et les plis ;
##  - bords (galon, dentelle, fourrure, rabat) et ornements : posés le long des coupes ou à l'endroit choisi.
## Calcul seul, sans rien afficher : tourne sur un autre fil. L'habillage (matières) est dans Etoffes.

static func epaisseur(F: Dictionary) -> float:
	return 0.0025 + float(F.epaisseur) * 0.010


const AISE := 0.009
const Piece := ToileCorps.Piece


static func _os(nom: String) -> int:
	return CorpsUniversel._D.os.find(nom)


## Les repères d'un corps : hauteurs, axes des membres.
static func reperes(s: String, joints: Array) -> Dictionary:
	var j := func(n: String) -> Vector3: return joints[_os(n)]
	var cou: Vector3 = j.call("neck_01")
	var ep: Vector3 = j.call("upperarm_l")
	var main: Vector3 = j.call("hand_l")
	var hanche: Vector3 = j.call("thigh_l")
	var genou: Vector3 = j.call("calf_l")
	var pied: Vector3 = j.call("foot_l")
	var bassin: Vector3 = j.call("pelvis")
	var dos: Vector3 = j.call("spine_02")
	return {"s": s, "cou": cou, "xs": ep.x, "xm": main.x, "ya": ep.y, "za": ep.z, "hanche": hanche, "genou": genou, "cheville": pied, "zc": (bassin.z + dos.z) * 0.5 + 0.01,
		"taille": bassin.y + (cou.y - bassin.y) * (0.25 if s == "f" else 0.20), "poitrine": bassin.y + (cou.y - bassin.y) * 0.62}


## → {pieces: [{p: Piece, zone, mode}], couvert: PackedByteArray (par sommet réduit), bas_cache, rep, aise_taille}
## autre : {dessous (on porte un bas), env (points à englober sous la jupe), bottes (hauteur des bottes)}
static func tailler(pat: Dictionary, s: String, v: PackedVector3Array, joints: Array, autre := {}) -> Dictionary:
	var B := ToileCorps.base(s)
	var P := ToileCorps.reduire(s, v)
	var N := ToileCorps.normales(P, B.tri)
	var R := reperes(s, joints)
	var couvert := PackedByteArray()
	couvert.resize(B.n)
	var res := {"pieces": [], "couvert": couvert, "rep": R, "cache_y": INF, "P": P}
	var F := Patrons.forme(pat)
	match str(pat.genre):
		"haut":
			_haut(F, B, P, N, R, autre, res)
		"jupe":
			_jupe_seule(F, B, P, N, R, autre, res)
		"pantalon":
			_pantalon(F, B, P, N, R, autre, res)
	return res


# ================================================================ une étoffe posée sur la peau
## La peau gonflée d'une aise, puis lissée comme un tissu : elle franchit les creux au lieu de les suivre.
static func _poser(B: Dictionary, P: PackedVector3Array, N: PackedVector3Array, garde: PackedByteArray, aise: float, tours: int, large := PackedFloat32Array()) -> PackedVector3Array:
	var G := PackedVector3Array()
	G.resize(P.size())
	var ids := PackedInt32Array()
	for i in P.size():
		if garde[i]:
			G[i] = P[i] + N[i] * aise
			ids.append(i)
	var debut: PackedInt32Array = B.debut
	var vois: PackedInt32Array = B.vois
	for tour in tours:
		var H := G.duplicate()
		for i in ids:
			var m := Vector3.ZERO
			var k := 0
			for z in range(debut[i], debut[i + 1]):
				var q := vois[z]
				if garde[q]:
					m += G[q]
					k += 1
			if k < debut[i + 1] - debut[i] or k == 0:
				continue                                   # au bord de la région : elle ne bouge pas
			var c := G[i].lerp(m / k, 0.55)
			var d := (c - P[i]).dot(N[i])
			if d < aise:
				c += N[i] * (aise - d)
			elif not large.is_empty() and d > aise + large[i]:
				c += N[i] * (aise + large[i] - d)
			H[i] = c
		G = H
	return G


static func _piece(B: Dictionary, G: PackedVector3Array, garde: PackedByteArray) -> Array:
	var q := Piece.new()
	var vers := PackedInt32Array()
	vers.resize(B.n)
	vers.fill(-1)
	var NG := ToileCorps.normales(G, _tri_de(B, garde))
	var tri := PackedInt32Array()
	var T := _tri_de(B, garde)
	for i in T:
		if vers[i] < 0:
			vers[i] = q.ajouter(G[i], NG[i], Vector2.ZERO, B.os, B.w, i)
		tri.append(vers[i])
	q.tri = tri
	var de := PackedInt32Array()
	de.resize(q.p.size())
	for i in vers.size():
		if vers[i] >= 0:
			de[vers[i]] = i
	return [q, de]


static func _tri_de(B: Dictionary, garde: PackedByteArray) -> PackedInt32Array:
	var tri: PackedInt32Array = B.tri
	var r := PackedInt32Array()
	for t in range(0, tri.size(), 3):
		if garde[tri[t]] and garde[tri[t + 1]] and garde[tri[t + 2]]:
			r.append(tri[t])
			r.append(tri[t + 1])
			r.append(tri[t + 2])
	return r


static func _copie(q: ToileCorps.Piece) -> ToileCorps.Piece:
	var r := Piece.new()
	r.p = q.p.duplicate()
	r.n = q.n.duplicate()
	r.uv = q.uv.duplicate()
	r.os = q.os.duplicate()
	r.w = q.w.duplicate()
	r.g = q.g.duplicate()
	r.tri = q.tri.duplicate()
	r.bords = q.bords.duplicate(true)
	return r


# ================================================================ le haut : corsage, manches, basque ou robe
## L'encolure : positif là où il reste du tissu (en mètres, à peu près).
static func encolure(F: Dictionary, R: Dictionary, q: Vector3) -> float:
	var cou: Vector3 = R.cou
	var genre := str(F.encolure)
	var yb := cou.y + 0.012
	if genre == "montante":
		return yb + 0.012 + float(F.prof) * 0.05 - q.y
	var avant := smoothstep(-0.03, 0.05, q.z - cou.z)
	var prof := lerpf(0.022, 0.035 + float(F.prof) * 0.20, avant)
	var large := 0.070 + float(F.larg) * 0.085
	if genre == "bateau":
		large = 0.115 + float(F.larg) * 0.05
		prof = lerpf(0.03, 0.045 + float(F.prof) * 0.07, avant)
	var x := absf(q.x) / large
	var y := (yb - q.y) / prof
	match genre:
		"v":
			return (x + y - 1.0) * minf(large, prof) * 0.7
		"carree":
			y = maxf(y, 0.0)
			return (pow(pow(x, 8.0) + pow(y, 8.0), 0.125) - 1.0) * minf(large, prof)
		"coeur":
			y = maxf(y, 0.0) / (0.78 + 0.34 * sin(clampf(x * 1.6, 0.0, 1.0) * PI * 0.5) if avant > 0.5 else 1.0)
			return (sqrt(x * x + y * y) - 1.0) * minf(large, prof)
		"lacee":                                          # une fente étroite, qu'un lacet referme
			var f := (absf(q.x) - 0.004 - 0.020 * clampf(1.0 - (yb - q.y) / (0.06 + float(F.prof) * 0.24), 0.0, 1.0)) if yb - q.y < 0.06 + float(F.prof) * 0.24 and avant > 0.5 else 1.0
			y = maxf(yb - q.y, 0.0) / 0.035
			return minf(f, (sqrt(x * x + y * y) - 1.0) * 0.035)
	y = maxf(y, 0.0)
	return (sqrt(x * x + y * y) - 1.0) * minf(large, prof)


## De combien la manche s'écarte du bras, à la part t (0 épaule, 1 poignet) ; fin : où elle s'arrête.
static func ampleur_manche(F: Dictionary, t: float, fin: float) -> float:
	var a := float(F.m_ampl)
	var u := clampf(t / maxf(fin, 0.05), 0.0, 1.0)
	match str(F.manche):
		"evasee":
			return a * (0.012 + 0.15 * u * u) * smoothstep(0.0, 0.1, t)
		"bouffante":                                      # un ballon à l'épaule, puis le bras ajusté
			return a * 0.085 * pow(maxf(0.0, sin(PI * clampf(t / minf(0.36, fin), 0.0, 1.0))), 0.7)
		"gigot":
			return a * 0.095 * smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.22, 0.62, t))
		"ballon":                                         # ample, froncée au poignet
			return a * 0.085 * pow(maxf(0.0, sin(PI * pow(u, 1.25))), 0.75)
	return a * 0.050 * smoothstep(0.0, 0.14, t)


static func _haut(F: Dictionary, B: Dictionary, P: PackedVector3Array, N: PackedVector3Array, R: Dictionary, autre: Dictionary, res: Dictionary) -> void:
	var ep := 0.002 + float(F.epaisseur) * 0.010
	var bas := AISE + ep + (0.008 if autre.get("dessous", false) else 0.0)       # à la taille, par-dessus le pantalon
	var aise := 0.005 + ep                                 # aux épaules et aux bras, l'étoffe est posée sur la peau
	var yt: float = R.taille
	var xs: float = R.xs - 0.022
	var fin := float(F.m_long)
	var xf: float = lerpf(xs, float(R.xm) - 0.004, fin) if fin > 0.02 else xs + 0.004
	var garde := PackedByteArray()
	garde.resize(B.n)
	var cou: Vector3 = R.cou
	for i in B.n:
		var q := P[i]
		if q.y > yt - 0.06 and q.y < cou.y + 0.10 and B.tete[i] < 0.6 and absf(q.x) < xf + 0.05:
			garde[i] = 1
	var zc: float = R.zc
	var large := PackedFloat32Array()                      # de combien l'étoffe peut s'écarter de la peau : peu sur les épaules
	large.resize(B.n)
	for i in B.n:
		large[i] = lerpf(0.030, 0.003, smoothstep(cou.y - 0.13, cou.y - 0.03, P[i].y))
	var G := _poser(B, P, N, garde, aise, 14, large)
	_tendre(B, P, G, garde, R, aise, 0.45 + 0.4 * float(F.cintre))
	var manche := PackedFloat32Array()
	manche.resize(B.n)
	for i in B.n:
		if not garde[i]:
			continue
		var q := G[i]
		manche[i] = minf(absf(P[i].x) - xs, (float(B.bras[i]) + float(B.main[i]) - 0.28) * 0.10)
		var h := Vector3(q.x, 0, q.z - zc)
		var vers_bas := 1.0 - smoothstep(yt + 0.10, cou.y - 0.13, q.y)
		var a := (bas - aise) * (1.0 - smoothstep(yt + 0.04, yt + 0.22, q.y)) + float(F.ampleur) * 0.055 * vers_bas * (1.0 - 0.9 * float(F.cintre) * (1.0 - smoothstep(0.0, 0.16, q.y - yt)))
		G[i] = q + h.normalized() * a * (1.0 - smoothstep(-0.03, 0.01, manche[i]))
	var z := _piece(B, G, garde)
	var tout: ToileCorps.Piece = z[0]
	var de: PackedInt32Array = z[1]
	var n := tout.p.size()
	var fe := PackedFloat32Array()
	var fm := PackedFloat32Array()
	var fy := PackedFloat32Array()
	fe.resize(n)
	fm.resize(n)
	fy.resize(n)
	for i in n:
		fe[i] = encolure(F, R, tout.p[i] - tout.n[i] * aise)
		fm[i] = manche[de[i]]
		fy[i] = tout.p[i].y - yt
	# ------------------------------ le corsage
	var corps := _copie(tout)
	corps.g = fe
	corps.couper(fy, "taille")
	corps.couper(_valeurs(corps, fm, n, func(q): return minf(absf(q.x) - xs, 1.0), true), "emmanchure")
	corps.couper(_reste(corps), "encolure")
	corps.tasser()
	_dechirer(corps, func(q: Vector3) -> float: return atan2(q.x, q.z - zc))      # la couture est dans le dos
	for i in corps.p.size():
		corps.uv[i] = Vector2(corps.uv[i].x * 0.15, cou.y - corps.p[i].y)
	res.pieces.append({"p": corps, "zone": "corps", "par": _par(corps, func(q: Vector3, _g: float) -> Vector2: return Vector2(atan2(q.x, q.z - zc), (cou.y - q.y) / (cou.y - yt)))})
	# ------------------------------ les manches
	if fin > 0.02:
		for cote in [1.0, -1.0]:
			var m := _manche(F, B, P, R, corps, cote, xs, xf, aise)
			if m:
				res.pieces.append({"p": m, "zone": "manches", "cote": int(cote), "par": m.par})
	# ------------------------------ ce qui tombe de la taille
	var yb: float = lerpf(yt - 0.03, 0.02, clampf(float(F.long), 0.0, 1.0)) + float(autre.get("ourlet", 0.0))      # un volant ou une dentelle rallonge d'autant
	yb = minf(yb, yt - 0.03)
	var a_basque: bool = float(F.long) > 0.015
	if a_basque:
		var r0 := _contour(corps, "taille", zc)
		if not r0.is_empty():
			var j := _tomber(F, B, P, R, r0, yt, yb, bas, autre)
			res.pieces.append({"p": j, "zone": "jupe", "par": j.par})
	# ------------------------------ ce que l'étoffe cache
	var couvert: PackedByteArray = res.couvert
	var visible := yb + 0.07 + (float(F.traine) * 0.0)
	if str(F.fente) != "aucune":
		visible = maxf(visible, yt - 0.16)
	for i in B.n:
		var q := P[i]
		if q.y >= yt - 0.01:
			if not garde[i]:
				continue
			var ax := absf(q.x)
			if manche[i] > 0.0:
				couvert[i] = 1 if ax < xf - 0.022 and fin > 0.02 else 0
			else:
				couvert[i] = 1 if encolure(F, R, q) > 0.014 and (fin > 0.02 or manche[i] < -0.014) else 0
		elif a_basque and q.y > visible and float(B.main[i]) < 0.3 and float(B.bras[i]) < 0.3:
			couvert[i] = 1
	res.couvert = couvert
	res.cache_y = visible if a_basque else yt


## L'étoffe du corsage ne plonge pas dans les creux : par tranches de 2 cm, elle va d'une bosse à l'autre (poitrine, omoplates).
static func _tendre(B: Dictionary, P: PackedVector3Array, G: PackedVector3Array, garde: PackedByteArray, R: Dictionary, aise: float, force: float) -> void:
	var H := 0.02
	var y0: float = float(R.taille) - 0.08
	var nh := int((float(R.cou.y) - y0) / H) + 2
	var zc: float = R.zc
	var env := []
	for k in nh:
		var e := PackedFloat32Array()
		e.resize(32)
		env.append(e)
	var dirs := PackedVector2Array()
	for d in 32:
		dirs.append(Vector2(sin(TAU * d / 32.0), cos(TAU * d / 32.0)))
	for i in B.n:
		var k := int((P[i].y - y0) / H)
		if k < 0 or k >= nh or float(B.bras[i]) > 0.12 or float(B.main[i]) > 0.0 or P[i].y < y0:
			continue
		var x := P[i].x
		var z := P[i].z - zc
		for d in 32:
			var s := x * dirs[d].x + z * dirs[d].y
			if s > env[k][d]:
				env[k][d] = s
	var xs: float = R.xs
	for i in B.n:
		if not garde[i]:
			continue
		var w := force * (1.0 - smoothstep(float(R.ya) - 0.07, float(R.ya) + 0.0, P[i].y)) * (1.0 - smoothstep(xs - 0.07, xs - 0.02, absf(P[i].x))) * (1.0 - smoothstep(0.0, 0.15, float(B.bras[i])))
		if w < 0.01:
			continue
		var y := (G[i].y - y0) / H - 0.5
		var k := clampi(floori(y), 0, nh - 2)
		var f := clampf(y - k, 0.0, 1.0)
		var h := Vector2(G[i].x, G[i].z - zc)
		var l := h.length()
		if l < 1e-4:
			continue
		h /= l
		var m := INF
		for d in 32:
			var c := h.dot(dirs[d])
			if c > 0.2:
				m = minf(m, lerpf(env[k][d], env[k + 1][d], f) / c)
		m += aise
		if m > l and m < l + 0.12:
			h *= lerpf(l, m, w)
			G[i] = Vector3(h.x, G[i].y, h.y + zc)


## Une manche, en anneaux le long du bras (le corps est bras écartés) : elle part du tour de l'emmanchure.
static func _manche(F: Dictionary, B: Dictionary, P: PackedVector3Array, R: Dictionary, corps: ToileCorps.Piece, cote: float, xs: float, xf: float, aise: float) -> ToileCorps.Piece:
	var NA := 33
	var fin := float(F.m_long)
	# le bras, par tranches de 2 cm : son milieu et son gabarit dans 32 directions
	var H := 0.02
	var nh := int((xf + 0.04 - xs + 0.06) / H) + 2
	var x0 := xs - 0.06
	var tr := []
	for k in nh:
		tr.append(PackedInt32Array())
	for i in B.n:
		var x := P[i].x * cote
		if x < x0 or x > xf + 0.05 or float(B.bras[i]) + float(B.main[i]) < 0.35:
			continue
		var k := int((x - x0) / H)
		if k < nh:
			tr[k].append(i)
	var mil := []
	for k in nh:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in range(maxi(0, k - 1), mini(nh, k + 2)):
			for i in tr[q]:
				lo = lo.min(Vector2(P[i].y, P[i].z))
				hi = hi.max(Vector2(P[i].y, P[i].z))
		mil.append((lo + hi) * 0.5 if lo.x < INF else (mil[k - 1] if k > 0 else Vector2(float(R.ya), float(R.za))))
	for tour in 2:
		var m2 := mil.duplicate()
		for k in range(1, nh - 1):
			mil[k] = (m2[k - 1] + m2[k] * 2.0 + m2[k + 1]) * 0.25
	var env := []
	for k in nh:
		var e := PackedFloat32Array()
		e.resize(NA)
		for q in range(maxi(0, k - 1), mini(nh, k + 2)):
			for i in tr[q]:
				var d: Vector2 = Vector2(P[i].y, P[i].z) - (mil[k] as Vector2)
				for a in NA:
					var th := -PI + TAU * a / (NA - 1)
					e[a] = maxf(e[a], d.x * cos(th) + d.y * sin(th))
		env.append(e)
	# le tour de l'emmanchure
	var c0: Vector2 = mil[clampi(int((xs - x0) / H), 0, nh - 1)]
	var bord := []
	for e in corps.bords.get("emmanchure", []):
		for i in e:
			var v: Vector3 = corps.p[i]
			if v.x * cote > 0.0:
				bord.append([atan2(v.z - c0.y, v.y - c0.x), Vector2(v.y - c0.x, v.z - c0.y).length(), v.x * cote, i])
	if bord.size() < 8:
		return null
	bord.sort_custom(func(a, b): return a[0] < b[0])
	bord.push_front([bord.back()[0] - TAU, bord.back()[1], bord.back()[2], bord.back()[3]])
	bord.append([bord[1][0] + TAU, bord[1][1], bord[1][2], bord[1][3]])
	var lire := func(th: float) -> Array:                    # rayon, x, et les deux sommets du corsage entre lesquels on est
		for i in bord.size() - 1:
			if bord[i + 1][0] >= th:
				var d: float = bord[i + 1][0] - bord[i][0]
				var f := clampf((th - bord[i][0]) / d, 0.0, 1.0) if d > 1e-5 else 0.0
				return [lerpf(bord[i][1], bord[i + 1][1], f), lerpf(bord[i][2], bord[i + 1][2], f), bord[i][3], bord[i + 1][3], f]
		return [bord.back()[1], bord.back()[2], bord.back()[3], bord.back()[3], 0.0]
	var genre := str(F.manche)
	var ampl := float(F.m_ampl)
	var fronces := 0 if genre in ["droite", "evasee"] else 15
	var nu := 30 if fronces == 0 else 60
	var long := xf - xs
	var nv := clampi(ceili(long / (0.030 if fronces == 0 else 0.022)), 3, 30)
	var q := Piece.new()
	var dep := []
	for u in nu + 1:
		var th := -PI + TAU * u / nu
		dep.append(lire.call(th))
	for k in range(-1, nv + 1):
		var s := maxf(0.0, float(k) / nv)
		for u in nu + 1:
			var th := -PI + TAU * u / nu
			var d0 := Vector2(dep[u][0], dep[u][1])
			var x := lerpf(d0.y - 0.001, xf, s)
			var kx := clampf((x - x0) / H - 0.5, 0.0, nh - 1.001)
			var k0 := int(kx)
			var mi: Vector2 = (mil[k0] as Vector2).lerp(mil[k0 + 1], kx - k0)
			var a := (th + PI) / TAU * (NA - 1)
			var a0 := mini(int(a), NA - 2)
			var g := lerpf(lerpf(env[k0][a0], env[k0][a0 + 1], a - a0), lerpf(env[k0 + 1][a0], env[k0 + 1][a0 + 1], a - a0), kx - k0) + aise
			var t := (x - xs) / (float(R.xm) - xs)
			var am := ampleur_manche(F, maxf(t, 0.0), fin)
			if genre in ["bouffante", "gigot"]:
				am *= 0.62 + 0.38 * cos(th)                    # le ballon monte sur l'épaule
			if fronces > 0:
				am *= 1.0 + 0.13 * cos(th * fronces) * clampf(am / 0.04, 0.0, 1.0)
			var rr := lerpf(d0.x, g, smoothstep(0.0, 0.16 if nv > 6 else 0.5, s)) + am
			if genre == "droite":                             # quelques plis au coude
				rr += (0.0015 + 0.004 * ampl) * sin(x * 95.0 + 1.2 * sin(th)) * smoothstep(0.1, 0.3, s) * (1.0 - smoothstep(0.85, 1.0, s))
			if k == -1:                                      # le premier rang est cousu sous le corsage
				x = d0.y - 0.012
				rr = d0.x - 0.004
			var centre := c0.lerp(mi, smoothstep(0.0, 0.12, s))
			var v := Vector3(x * cote, centre.x + cos(th) * rr, centre.y + sin(th) * rr)
			var d := _os_du_bras(B, P, tr, x0, H, v, x)
			var cousu := 1.0 - smoothstep(0.0, 0.07, x - d0.y)    # contre l'emmanchure, elle suit le corsage : rien ne s'ouvre
			if cousu > 0.0:
				var total := 0.0
				for o in d:
					total += d[o]
				var m := {}
				for o in d:
					m[o] = float(d[o]) / maxf(total, 1e-9) * (1.0 - cousu)
				for z in 4:
					for b in [[dep[u][2], 1.0 - float(dep[u][4])], [dep[u][3], float(dep[u][4])]]:
						var o: int = corps.os[int(b[0]) * 4 + z]
						m[o] = float(m.get(o, 0.0)) + corps.w[int(b[0]) * 4 + z] * float(b[1]) * cousu
				d = m
			q._poids(d)
			q.p.append(v)
			q.n.append(Vector3.UP)
			q.g.append(x)
			q.uv.append(Vector2(th * (0.062 + 0.045 * ampl), x - xs))
			q.par.append(Vector2(th, clampf(t, 0.0, 1.2)))
	var nc := nu + 1
	nv += 1
	for k in nv:
		for u in nu:
			var a := k * nc + u
			if cote < 0.0:
				q.tri.append_array([a, a + 1, a + nc, a + 1, a + nc + 1, a + nc])
			else:
				q.tri.append_array([a, a + nc, a + 1, a + 1, a + nc, a + nc + 1])
	_normales_grille(q, nc, nv + 1)
	q.bords["poignet"] = []
	for u in nu:
		q.bords.poignet.append([nv * nc + u + 1, nv * nc + u] if cote < 0.0 else [nv * nc + u, nv * nc + u + 1])
	return q


## Une manche tient aux mêmes os que la peau la plus proche.
static func _os_du_bras(B: Dictionary, P: PackedVector3Array, tr: Array, x0: float, H: float, v: Vector3, x: float) -> Dictionary:
	var d := {}
	var c := int((x - x0) / H)
	for larg in [1, 3, 6]:
		for k in range(maxi(0, c - larg), mini(tr.size(), c + larg + 1)):
			for i in tr[k]:
				var e := 1.0 / (pow(P[i].distance_squared_to(v) * 1000.0, 2.0) + 0.02)
				for z in 4:
					var w: float = B.w[i * 4 + z]
					if w > 0.0:
						d[B.os[i * 4 + z]] = float(d.get(B.os[i * 4 + z], 0.0)) + w * e
		if not d.is_empty():
			break
	return d


## Une valeur par sommet, après une coupe : les sommets d'avant gardent la leur, les neufs la retrouvent par interpolation de `g`.
static func _valeurs(q: ToileCorps.Piece, f: PackedFloat32Array, n: int, _approche: Callable, oppose := false) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(q.p.size())
	for i in q.p.size():
		r[i] = (-f[i] if oppose else f[i]) if i < n else -1.0
	# les sommets nés de la coupe : la moyenne de leurs voisins d'avant
	if q.p.size() > n:
		var s := PackedFloat32Array()
		var k := PackedInt32Array()
		s.resize(q.p.size())
		k.resize(q.p.size())
		for t in range(0, q.tri.size(), 3):
			for a in 3:
				var i := q.tri[t + a]
				if i < n:
					continue
				for b in 3:
					var o := q.tri[t + b]
					if o < n:
						s[i] += r[o]
						k[i] += 1
		for i in range(n, q.p.size()):
			r[i] = s[i] / k[i] if k[i] > 0 else 1.0
	return r


static func _par(q: ToileCorps.Piece, f: Callable) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in q.p.size():
		r.append(f.call(q.p[i], q.g[i]))
	return r


static func _reste(q: ToileCorps.Piece) -> PackedFloat32Array:
	return q.g.duplicate()


## Ouvre une forme ronde le long de la ligne où l'angle saute (sous le bras, derrière) : l'angle va dans uv.x, sans saut.
static func _dechirer(q: ToileCorps.Piece, angle: Callable) -> void:
	var a := PackedFloat32Array()
	a.resize(q.p.size())
	for i in q.p.size():
		a[i] = angle.call(q.p[i])
		q.uv[i] = Vector2(a[i], 0)
	var double := {}
	var bords_de := {}
	for t in range(0, q.tri.size(), 3):
		var x := a[q.tri[t]]
		var y := a[q.tri[t + 1]]
		var z := a[q.tri[t + 2]]
		if maxf(x, maxf(y, z)) - minf(x, minf(y, z)) < PI:
			continue
		for k in 3:
			var i := q.tri[t + k]
			if a[i] < 0.0:
				if not double.has(i):
					double[i] = q.ajouter(q.p[i], q.n[i], Vector2(a[i] + TAU, 0), q.os, q.w, i, q.g[i])
				q.tri[t + k] = double[i]


# ================================================================ ce qui tombe : jupes, basques, bas de robe
## Le tour d'une forme le long d'un bord, en rayon selon l'angle (0 = devant) : 97 valeurs, de -PI à PI.
static func _contour(q: ToileCorps.Piece, nom: String, zc: float) -> PackedFloat32Array:
	var l := []
	for e in q.bords.get(nom, []):
		for i in e:
			var v: Vector3 = q.p[i]
			l.append(Vector2(atan2(v.x, v.z - zc), Vector2(v.x, v.z - zc).length()))
	if l.size() < 8:
		return PackedFloat32Array()
	l.sort_custom(func(a, b): return a.x < b.x)
	l.push_front(Vector2(l.back().x - TAU, l.back().y))
	l.append(Vector2(l[1].x + TAU, l[1].y))
	var r := PackedFloat32Array()
	var k := 0
	for i in 97:
		var t := -PI + TAU * i / 96.0
		while k < l.size() - 2 and l[k + 1].x < t:
			k += 1
		var d: float = l[k + 1].x - l[k].x
		r.append(lerpf(l[k].y, l[k + 1].y, clampf((t - l[k].x) / d, 0.0, 1.0) if d > 1e-5 else 0.0))
	return r


static func _lire_tour(r: PackedFloat32Array, t: float) -> float:
	var x := (wrapf(t, -PI, PI) + PI) / TAU * 96.0
	var i := clampi(int(x), 0, 95)
	return lerpf(r[i], r[i + 1], x - i)


static func _tomber(F: Dictionary, B: Dictionary, P: PackedVector3Array, R: Dictionary, r0: PackedFloat32Array, y0: float, y1: float, aise: float, autre: Dictionary) -> ToileCorps.Piece:
	var zc: float = R.zc
	var long := y0 - y1
	var plis := int(F.plis)
	var nu := clampi(maxi(44, plis * 6), 44, 132)
	var nv := clampi(ceili(long / 0.045), 3, 22)
	# ------------------------------ ce qu'il y a dessous, par tranches de 3 cm, dans 32 directions
	var H := 0.03
	var nh := int(long / H) + 3
	var env := []
	for k in nh:
		var e := PackedFloat32Array()
		e.resize(33)
		env.append(e)
	var pts := PackedVector3Array()
	for i in B.n:
		if P[i].y < y0 + H and P[i].y > y1 - H and float(B.bras[i]) < 0.2 and float(B.main[i]) < 0.2:
			pts.append(P[i])
	pts.append_array(autre.get("env", PackedVector3Array()))
	var dirs := PackedVector2Array()
	for d in 32:
		dirs.append(Vector2(sin(-PI + TAU * d / 32.0), cos(-PI + TAU * d / 32.0)))
	for q in pts:
		var c := int((y0 + H - q.y) / H)
		if c < 0 or c >= nh:
			continue
		var x := q.x
		var z := q.z - zc
		for d in 32:
			var s := x * dirs[d].x + z * dirs[d].y
			if s > env[c][d]:
				env[c][d] = s
	for k in nh:
		env[k][32] = env[k][0]
	# ------------------------------ les anneaux
	var evas := float(F.evase)
	var pente := evas * 0.62 + (0.02 if evas > 0.0 else 0.0)           # m de rayon par m de chute
	var q := Piece.new()
	var os0: int = CorpsUniversel._D.os.size()
	var genou: float = R.genou.y
	var rampe := clampf(long * 0.4, 0.04, 0.11)               # une basque courte se soulève dès la taille
	var tient := COURTE * smoothstep(genou - 0.05, genou + 0.15, y1)      # et suit en partie les cuisses
	var traine := float(F.traine)
	var fentes := []
	match str(F.fente):
		"devant": fentes = [0.0]
		"cotes": fentes = [-PI / 2.0, PI / 2.0]
		"gauche": fentes = [PI / 2.0 - 0.45]
	var cols := []                                     # [angle, côté de la fente : 0, -1, 1, n° de fente]
	for u in nu + 1:
		var t := -PI + TAU * u / nu
		var f := -1
		for k in fentes.size():
			if absf(t - fentes[k]) < PI / nu + 1e-4 and not cols.any(func(c): return c[2] == k):
				f = k
		if f >= 0:
			cols.append([fentes[f], -1, f])
			cols.append([fentes[f], 1, f])
		else:
			cols.append([t, 0, -1])
	var nc := cols.size()
	var dy := long / nv
	# ------------------------------ le tombé : colonne par colonne, puis lissé comme un tissu qui ne suit pas les creux
	var libre := []
	var ray := []
	for k in nv + 1:
		var l := PackedFloat32Array()
		var r := PackedFloat32Array()
		for c in nc:
			var t: float = cols[c][0]
			if k == 0:
				l.append(_lire_tour(r0, t))
				r.append(l[c])
				continue
			l.append(maxf(_sous(env, y0 - dy * k + H * 0.5, y0, H, nh, t), _sous(env, y0 - dy * k - H * 0.5, y0, H, nh, t)) + aise)
			r.append(maxf(l[c], ray[k - 1][c] - dy * (0.9 if evas < 0.05 else 0.25)) + pente * dy * (0.35 + 1.0 * k / nv))
		libre.append(l)
		ray.append(r)
	for tour in 5:
		var avant := ray.duplicate(true)
		for k in range(1, nv + 1):
			for c in nc:
				var m: float = avant[k][c] * 0.4 + (avant[k - 1][c] + avant[mini(k + 1, nv)][c] if k < nv else avant[k][c] * 2.0) * 0.15 + (avant[k][posmod(c - 1, nc)] + avant[k][(c + 1) % nc]) * 0.15
				ray[k][c] = maxf(m, libre[k][c])
	var tour0 := 0.0
	for c in nc:
		tour0 += ray[0][c] / nc
	var descend := 0.0                                       # longueur d'étoffe depuis la taille, le long du tombé
	var tour_avant := tour0
	for k in nv + 1:
		var h := float(k) / nv
		var tour := 0.0                                      # l'étoffe s'étale sans suivre les plis : un motif ne s'y tord pas
		for c in nc:
			tour += ray[k][c] / nc
		if k > 0:
			descend += Vector2(dy, tour - tour_avant).length()
		tour_avant = tour
		for c in nc:
			var t: float = cols[c][0]
			var bas := long * (1.0 + _ourlet(F, t, h)) + (traine * 0.55 * smoothstep(0.2, 1.0, -cos(t)) if k > 0 else 0.0)
			var y := maxf(y0 - bas * h, 0.012)
			var rr: float = ray[k][c]
			if plis > 0:
				var a := (0.010 + 0.05 * float(F.creux)) * smoothstep(0.0, 0.5, h) * (0.5 + evas)
				rr += a * (cos(t * plis) + 0.35 * cos(t * plis * 2.0 + 1.0))
				rr = maxf(rr, _sous(env, y, y0, H, nh, t) + aise * 0.6)
			if traine > 0.0:
				rr += traine * 0.55 * smoothstep(0.35, 1.0, -cos(t)) * h * h
			var ta := t
			for f in fentes.size():                       # la fente s'ouvre vers le bas
				var d := t - float(fentes[f])
				var ouvre := 0.05 * smoothstep(0.32, 1.0, h)
				if cols[c][2] == f:
					ta += ouvre * float(cols[c][1]) * 2.2
				elif absf(d) < 0.7:
					ta += ouvre * signf(d) * (1.0 - absf(d) / 0.7) * 2.2
			if k == 0:
				y += 0.005
				rr += 0.0012
			var v := Vector3(sin(ta) * rr, y, zc + cos(ta) * rr)
			_ajouter_poids(q, v, Vector2(t * (tour * 0.85 + tour0 * 0.15), descend * bas / long), os0, genou, t, (y0 - y) / rampe, y, tient)
			q.par.append(Vector2(t, h))
	for k in nv:
		for c in nc - 1:
			if cols[c][2] >= 0 and cols[c][1] == -1 and cols[c + 1][2] == cols[c][2]:
				if k >= int(0.32 * nv):
					continue                                 # l'ouverture
			var a := k * nc + c
			q.tri.append_array([a, a + 1, a + nc, a + 1, a + nc + 1, a + nc])
	# les baleines : où elles s'accrochent, à la taille et au genou, et où finit l'étoffe
	var W := {"w": PackedVector3Array(), "k": PackedVector3Array(), "b": PackedVector3Array()}
	var kg := clampi(roundi((y0 - genou) / dy), 1, nv)
	for d in DIRS:
		var th := TAU * d / DIRS
		var c := clampi(roundi((wrapf(th, -PI, PI) + PI) / TAU * (nc - 1)), 0, nc - 1)
		var s := Vector3(sin(th), 0, cos(th))
		for z in [["w", 0], ["k", kg], ["b", nv]]:
			W[z[0]].append(Vector3(0, y0 - dy * int(z[1]), zc) + s * float(ray[z[1]][c]))
	W.long = y1 < genou - 0.05
	W.cuisse = _grosseur(autre.get("env", PackedVector3Array()), R)
	q.baleines = W
	_normales_grille(q, nc, nv + 1)
	q.bords["ourlet"] = []
	for c in range(nc - 1, 0, -1):
		if cols[c][2] >= 0 and cols[c][1] == 1:
			continue
		q.bords["ourlet"].append([nv * nc + c, nv * nc + c - 1])
	q.bords["fente"] = []
	for c in nc:
		if cols[c][2] >= 0:
			for k in range(int(0.32 * nv), nv):
				q.bords["fente"].append([k * nc + c, (k + 1) * nc + c] if cols[c][1] == -1 else [(k + 1) * nc + c, k * nc + c])
	return q


## Le rayon de ce qui habille la cuisse (braies, pantalon) : la jupe s'écarte d'autant quand la jambe se lève.
static func _grosseur(pts: PackedVector3Array, R: Dictionary) -> float:
	var a: Vector3 = R.hanche
	var b: Vector3 = R.genou
	var l := []
	for q in pts:
		var t := (a.y - q.y) / maxf(a.y - b.y, 0.01)
		if q.x > 0.0 and t > 0.3 and t < 0.9:
			var c := a.lerp(b, t)
			l.append(Vector2(q.x - c.x, q.z - c.z).length())
	if l.size() < 20:
		return 0.11
	l.sort()
	return clampf(float(l[int(l.size() * 0.95)]) + 0.01, 0.11, 0.17)


static func _sous(env: Array, y: float, y0: float, H: float, nh: int, t: float) -> float:
	var e: PackedFloat32Array = env[clampi(int((y0 + H - y) / H), 0, nh - 1)]
	var x := (wrapf(t, -PI, PI) + PI) / TAU * 32.0
	var i := clampi(int(x), 0, 31)
	return lerpf(e[i], e[i + 1], clampf(x - i, 0.0, 1.0))


## De combien l'ourlet descend en plus (en part de la longueur), selon l'angle.
static func _ourlet(F: Dictionary, t: float, h: float) -> float:
	match str(F.ourlet):
		"pointes":
			return 0.16 * (absf(sin(t * 2.0)) - 0.5) * h
		"dents":
			return 0.05 * (absf(fposmod(t / TAU * 18.0, 1.0) - 0.5) * 4.0 - 1.0) * smoothstep(0.85, 1.0, h)
		"arrondi":
			return -0.14 * absf(cos(t)) * h + 0.05 * h
	return 0.0


## Une jupe ne suit pas les jambes : elle pend à seize baleines (huit directions, au-dessus et au-dessous du genou), que le
## squelette écarte à chaque image pour laisser passer les cuisses, les genoux et les pieds (CorpsSquelette). En haut, elle tient au bassin.
const DIRS := 8
const COURTE := 0.45                                      # part d'une jupe courte qui suit les cuisses, comme un pan de tunique


static func _ajouter_poids(q: ToileCorps.Piece, v: Vector3, uv: Vector2, os0: int, genou: float, t: float, chute: float, y: float, tient := 0.0) -> void:
	q.p.append(v)
	q.n.append(Vector3.UP)
	q.uv.append(uv)
	q.g.append(0.0)
	var libre := smoothstep(0.0, 1.0, chute)
	var bas := smoothstep(genou + 0.06, genou - 0.06, y)
	var f := fposmod(t / TAU * DIRS, DIRS)
	var i := int(f) % DIRS
	var j := (i + 1) % DIRS
	var u := f - floorf(f)
	var d := {_os("pelvis"): 1.0 - libre, os0 + i: libre * (1.0 - bas) * (1.0 - u) + 1e-5, os0 + j: libre * (1.0 - bas) * u + 1e-5,
		os0 + DIRS + i: libre * bas * (1.0 - u) + 1e-5, os0 + DIRS + j: libre * bas * u + 1e-5}
	if tient > 0.0:
		for o in d:
			if o >= os0:
				d[o] *= 1.0 - tient
		var gauche := smoothstep(-0.07, 0.07, v.x)
		d[_os("thigh_l")] = libre * tient * gauche
		d[_os("thigh_r")] = libre * tient * (1.0 - gauche)
	q._poids(d)


static func _normales_grille(q: ToileCorps.Piece, nc: int, nl: int) -> void:
	var nn := ToileCorps.normales(q.p, q.tri)
	for k in nl:                                          # la couture de derrière : le même point, deux fois
		var a := k * nc
		var b := k * nc + nc - 1
		var m := (nn[a] + nn[b]).normalized()
		nn[a] = m
		nn[b] = m
	q.n = nn


static func _jupe_seule(F: Dictionary, B: Dictionary, P: PackedVector3Array, N: PackedVector3Array, R: Dictionary, autre: Dictionary, res: Dictionary) -> void:
	var ep := 0.002 + float(F.epaisseur) * 0.010
	var aise := 0.006 + ep
	var yt: float = R.taille + (float(F.hauteur) - 0.5) * 0.14
	var garde := PackedByteArray()
	garde.resize(B.n)
	for i in B.n:
		if absf(P[i].y - yt) < 0.09 and float(B.bras[i]) < 0.2 and float(B.main[i]) < 0.2:
			garde[i] = 1
	var G := _poser(B, P, N, garde, aise, 8)
	var z := _piece(B, G, garde)
	var c: ToileCorps.Piece = z[0]
	var f := PackedFloat32Array()
	f.resize(c.p.size())
	for i in c.p.size():
		f[i] = c.p[i].y - yt + 0.03
		c.g[i] = yt - c.p[i].y
	c.couper(f, "bas")
	c.couper(_reste(c), "ceinture")
	c.tasser()
	_dechirer(c, func(q: Vector3) -> float: return atan2(q.x, q.z - float(R.zc)))
	for i in c.p.size():
		c.uv[i] = Vector2(c.uv[i].x * 0.15, yt - c.p[i].y)
	res.pieces.append({"p": c, "zone": "corps", "par": _par(c, func(q: Vector3, _g: float) -> Vector2: return Vector2(atan2(q.x, q.z - float(R.zc)), (yt - q.y) / 0.03))})
	var yb: float = minf(lerpf(yt - 0.10, 0.02, clampf(float(F.long), 0.0, 1.0)) + float(autre.get("ourlet", 0.0)), yt - 0.08)
	var r0 := _contour(c, "bas", R.zc)
	if r0.is_empty():
		return
	var j := _tomber(F, B, P, R, r0, yt - 0.03, yb, aise, autre)
	res.pieces.append({"p": j, "zone": "jupe", "par": j.par})
	var visible := yb + 0.07
	if str(F.fente) != "aucune":
		visible = maxf(visible, yt - 0.18)
	var couvert: PackedByteArray = res.couvert
	for i in B.n:
		if P[i].y > visible and P[i].y < yt - 0.012 and float(B.bras[i]) < 0.3 and float(B.main[i]) < 0.3:
			couvert[i] = 1
	res.couvert = couvert
	res.cache_y = visible


# ================================================================ le pantalon
static func ampleur_jambe(F: Dictionary, t: float, fin: float) -> float:
	var a := float(F.p_ampl)
	var u := clampf(t / maxf(fin, 0.05), 0.0, 1.0)
	match str(F.coupe):
		"ajuste":
			return 0.0
		"evase":
			return a * (0.012 + 0.085 * u * u) * smoothstep(0.0, 0.2, t)
		"bouffant":
			return a * 0.085 * pow(maxf(0.0, sin(PI * pow(u, 1.15))), 0.7)
	return a * 0.050 * smoothstep(0.02, 0.35, t)


static func _pantalon(F: Dictionary, B: Dictionary, P: PackedVector3Array, N: PackedVector3Array, R: Dictionary, autre: Dictionary, res: Dictionary) -> void:
	var ep := 0.002 + float(F.epaisseur) * 0.008
	var aise := 0.005 + ep
	var yt: float = R.taille + (float(F.hauteur) - 0.5) * 0.14
	var yh: float = R.hanche.y
	var yc: float = R.cheville.y + 0.015
	var fin := clampf(float(F.long), 0.06, 1.0)
	var yb := lerpf(yh - 0.10, yc, fin)
	if autre.has("bottes"):                                  # rentré dans les bottes
		yb = maxf(yb, float(autre.bottes) - 0.05)
	var garde := PackedByteArray()
	garde.resize(B.n)
	for i in B.n:
		if P[i].y < yt + 0.06 and P[i].y > yb - 0.06 and float(B.bras[i]) < 0.2 and float(B.main[i]) < 0.2:
			garde[i] = 1
	var G := _poser(B, P, N, garde, aise, 10)
	var xj: float = R.hanche.x
	var tf := (yh - yb) / (yh - yc)
	for i in B.n:
		if not garde[i]:
			continue
		var q := G[i]
		var t := clampf((yh - 0.06 - P[i].y) / (yh - 0.06 - yc), 0.0, 1.0)
		var k := ampleur_jambe(F, t, tf)
		if autre.has("bottes"):                              # et resserré en y entrant
			k *= smoothstep(float(autre.bottes) - 0.02, float(autre.bottes) + 0.16, P[i].y)
		if k > 0.0:
			var c := signf(P[i].x)
			var y := P[i].y
			var z := lerpf(float(R.hanche.z), float(R.genou.z), clampf((yh - y) / (yh - float(R.genou.y)), 0.0, 1.0)) if y > float(R.genou.y) else lerpf(float(R.genou.z), float(R.cheville.z), clampf((float(R.genou.y) - y) / (float(R.genou.y) - yc), 0.0, 1.0))
			var d := Vector3(q.x - xj * c, 0, q.z - z)
			if str(F.coupe) == "bouffant":
				k *= 1.0 + 0.14 * sin(atan2(d.x, d.z) * 11.0)
			q += d.normalized() * k
			if q.x * c < 0.004:
				q.x = 0.004 * c
		G[i] = q
	var z := _piece(B, G, garde)
	var tout: ToileCorps.Piece = z[0]
	var de: PackedInt32Array = z[1]
	for cote in [1.0, -1.0]:
		var m := _copie(tout)
		var fx := PackedFloat32Array()
		fx.resize(m.p.size())
		for i in m.p.size():
			fx[i] = P[de[i]].x * cote + 0.0001
			m.g[i] = m.p[i].y
		m.couper(fx, "milieu")
		var f2 := PackedFloat32Array()
		f2.resize(m.p.size())
		for i in m.p.size():
			f2[i] = yt - m.g[i]
		m.couper(f2, "ceinture")
		f2.resize(m.p.size())
		for i in m.p.size():
			f2[i] = m.g[i] - yb
		m.couper(f2, "cheville")
		m.tasser()
		_dechirer(m, func(q: Vector3) -> float: return atan2(q.z + 0.03, (q.x * cote - xj)))
		var ang := PackedVector2Array()
		for i in m.p.size():
			ang.append(Vector2(m.uv[i].x, (yt - m.g[i]) / (yt - yc)))
			m.uv[i] = Vector2(m.uv[i].x * 0.085, yt - m.g[i])
		res.pieces.append({"p": m, "zone": "jambes", "cote": int(cote), "par": ang})
	var couvert: PackedByteArray = res.couvert
	for i in B.n:
		if P[i].y > yb + 0.03 and P[i].y < yt - 0.012 and float(B.bras[i]) < 0.3 and float(B.main[i]) < 0.3:
			couvert[i] = 1
	res.couvert = couvert
	res.cache_y = yb + 0.03
