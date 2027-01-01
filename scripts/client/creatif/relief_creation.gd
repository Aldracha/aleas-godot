class_name ReliefCreation
extends RefCounted
## Le relief d'un projet créatif. Le sol qu'on voit est une pile :
##   la carte de départ  +  ce qu'on sculpte (dessous)  ->  creusé par les rivières et les lacs  +  ce qu'on sculpte dans leur lit (dessus)
## Ainsi, une rivière déplacée rend le sol qu'elle avait creusé, et une île posée dans un lac y reste.
##
## Ce qu'on sculpte est rangé par carrés de 32 m, chacun dans un élément {g: « relief », i, j, h, h2, s} du projet : annuler,
## rétablir et enregistrer marchent comme pour le reste. h et h2 : hauteurs en centimètres ; s : sol peint (matière et dosage) ; tous
## trois comprimés. Seuls les carrés touchés sont recalculés.

const COTE := 32
const FLOU := 3                          # l'adoucissement regarde à tant de mètres

var monde: Monde
var terrain: Node3D
var base: PackedFloat32Array             # la carte de départ
var dessous := PackedFloat32Array()
var dessus := PackedFloat32Array()
var peint := PackedByteArray()           # 255 : rien
var dose := PackedByteArray()
var masque := PackedByteArray()          # 1 : l'eau a façonné le sol ici
var courant := PackedVector2Array()      # vitesse de l'eau
var carres := {}                         # Vector2i -> [numéro, élément]
var profils := {}                        # numéro -> Eaux.profil, avec « par » (carré -> bouts) et « sig »
var entrees := {}                        # entrées de mine : numéro -> {e, b, u, demi, y1, carres}
var sales := {}                          # carrés à recalculer
var changes := Rect2i()                  # ce que le dernier calcul a changé
var nappes := {}                         # carrés dont la surface de l'eau est à redessiner
var _eaux := {}                          # numéro -> élément, à profiler
var _eaux_sales := false
var _n := 0                              # carrés par côté


func _init(m: Monde, t: Node3D) -> void:
	monde = m
	terrain = t
	base = monde.hauteurs.duplicate()
	var T2 := monde.taille * monde.taille
	_n = monde.taille / COTE
	dessous.resize(T2)
	dessus.resize(T2)
	peint.resize(T2)
	peint.fill(255)
	dose.resize(T2)
	masque.resize(T2)
	courant.resize(T2)
	monde.eaux.resize(T2)
	monde.eaux.fill(Monde.SANS_EAU)


## Le sol sans aucune eau : ce que suivent les rivières.
func sol_brut(x: float, z: float) -> float:
	var T := monde.taille
	var fx := clampf(x, 0.0, T - 1.001)
	var fz := clampf(z, 0.0, T - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * T + ix
	return lerpf(lerpf(base[i] + dessous[i], base[i + 1] + dessous[i + 1], fx - ix), lerpf(base[i + T] + dessous[i + T], base[i + T + 1] + dessous[i + T + 1], fx - ix), fz - iz)


# ================================================================ les carrés sculptés
static func comprimer(o: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(o.compress(FileAccess.COMPRESSION_DEFLATE))


static func deplier(s: String, taille: int) -> PackedByteArray:
	return Marshalls.base64_to_raw(s).decompress(taille, FileAccess.COMPRESSION_DEFLATE)


## Un carré vient d'être posé, changé (e), ou retiré (e vide).
func carre(id: int, e: Dictionary) -> void:
	if e.is_empty():
		for k in carres:
			if carres[k][0] == id:
				carres.erase(k)
				_lire(k, {})
				return
		return
	var k := Vector2i(int(e.i), int(e.j))
	if carres.has(k) and is_same(carres[k][1], e):
		return                                        # c'est nous qui venons de l'écrire
	carres[k] = [id, e]
	_lire(k, e)


func _lire(k: Vector2i, e: Dictionary) -> void:
	var T := monde.taille
	for c in [["h", dessous], ["h2", dessus]]:
		var o := deplier(str(e[c[0]]), COTE * COTE * 2) if e.has(c[0]) else PackedByteArray()
		var d: PackedFloat32Array = c[1]
		for z in COTE:
			var i := (k.y * COTE + z) * T + k.x * COTE
			for x in COTE:
				d[i + x] = o.decode_s16((z * COTE + x) * 2) * 0.01 if not o.is_empty() else 0.0
	var s := deplier(str(e.s), COTE * COTE * 2) if e.has("s") else PackedByteArray()
	for z in COTE:
		var i := (k.y * COTE + z) * T + k.x * COTE
		for x in COTE:
			peint[i + x] = s[(z * COTE + x) * 2] if not s.is_empty() else 255
			dose[i + x] = s[(z * COTE + x) * 2 + 1] if not s.is_empty() else 0
	sales[k] = true
	_eaux_sales = true


## L'élément de ce carré tel qu'il est à présent, ou {} s'il est comme au départ. Les hauteurs s'arrondissent au centimètre.
func ecrire(k: Vector2i) -> Dictionary:
	var T := monde.taille
	var e := {"g": "relief", "i": k.x, "j": k.y}
	for c in [["h", dessous], ["h2", dessus]]:
		var o := PackedByteArray()
		o.resize(COTE * COTE * 2)
		var d: PackedFloat32Array = c[1]
		var utile := false
		for z in COTE:
			var i := (k.y * COTE + z) * T + k.x * COTE
			for x in COTE:
				var v := clampi(roundi(d[i + x] * 100.0), -32000, 32000)
				if v != 0:
					utile = true
				d[i + x] = v * 0.01
				o.encode_s16((z * COTE + x) * 2, v)
		if utile:
			e[c[0]] = comprimer(o)
	var s := PackedByteArray()
	s.resize(COTE * COTE * 2)
	var couleur := false
	for z in COTE:
		var i := (k.y * COTE + z) * T + k.x * COTE
		for x in COTE:
			s[(z * COTE + x) * 2] = peint[i + x]
			s[(z * COTE + x) * 2 + 1] = dose[i + x]
			couleur = couleur or peint[i + x] != 255
	if couleur:
		e.s = comprimer(s)
	return e if e.size() > 3 else {}


# ================================================================ les entrées de mine
## Une entrée se taille dans la pente : un seuil plat devant la bouche, et de quoi la couvrir derrière (une butte, en terrain plat).
func entree(id: int, e: Dictionary) -> void:
	var avant: Dictionary = entrees.get(id, {})
	entrees.erase(id)
	if not e.is_empty():
		var b := Mines.bouche(e)
		var c := {}
		for j in range(maxi(0, floori((b.y - 13.0) / COTE)), mini(_n - 1, floori((b.y + 13.0) / COTE)) + 1):
			for i in range(maxi(0, floori((b.x - 13.0) / COTE)), mini(_n - 1, floori((b.x + 13.0) / COTE)) + 1):
				c[Vector2i(i, j)] = true
		entrees[id] = {"e": e, "b": b, "u": Mines.dir(e), "demi": float(e.get("larg", 3.0)) * 0.5, "y1": Mines.seuil(e, sol_brut), "carres": c}
		if not avant.is_empty() and avant.b == b and avant.u == entrees[id].u and avant.demi == entrees[id].demi and is_equal_approx(avant.y1, entrees[id].y1):
			return
		sales.merge(c)
	if not avant.is_empty():
		sales.merge(avant.carres)


# ================================================================ l'eau
func eau(id: int, e: Dictionary) -> void:
	if e.is_empty():
		_eaux.erase(id)
	else:
		_eaux[id] = e
	_eaux_sales = true


## Refait les profils, et note les carrés où quelque chose a changé.
func _profiler() -> void:
	_eaux_sales = false
	for id in entrees.keys():
		entree(id, entrees[id].e)
	var faits := []
	var neufs := {}
	var ids := _eaux.keys()
	ids.sort_custom(func(a, b):                         # les lacs d'abord, puis les rivières dans l'ordre où on les a tracées
		var la := Eaux.lac(_eaux[a])
		return la if la != Eaux.lac(_eaux[b]) else a < b)
	for id in ids:
		var R := Eaux.profil(_eaux[id], sol_brut, monde.niveau_eau, faits)
		faits.append(R)
		R.par = {}
		R.sig = {}
		var l: PackedVector2Array = R.l
		for k in l.size() - 1:
			var r: float = Eaux.portee(R, k, sol_brut) + (0.0 if R.lac else R.larg * 0.5)
			var a := l[k].min(l[k + 1]) - Vector2.ONE * r
			var b := l[k].max(l[k + 1]) + Vector2.ONE * r
			for j in range(maxi(0, floori(a.y / COTE)), mini(_n - 1, floori(b.y / COTE)) + 1):
				for i in range(maxi(0, floori(a.x / COTE)), mini(_n - 1, floori(b.x / COTE)) + 1):
					var q := Vector2i(i, j)
					if not R.par.has(q):
						R.par[q] = [PackedInt32Array(), PackedFloat32Array()]
					R.par[q][0].append(k)
					R.par[q][1].append(r)
		if R.lac:                                       # et tout l'intérieur
			var bb := Cadastre.boite(l)
			for j in range(maxi(0, floori(bb.position.y / COTE)), mini(_n - 1, floori(bb.end.y / COTE)) + 1):
				for i in range(maxi(0, floori(bb.position.x / COTE)), mini(_n - 1, floori(bb.end.x / COTE)) + 1):
					var q := Vector2i(i, j)
					if not R.par.has(q) and Geometry2D.is_point_in_polygon((Vector2(q) + Vector2(0.5, 0.5)) * COTE, l):
						R.par[q] = [PackedInt32Array(), PackedFloat32Array()]
		for q in R.par:
			var s := [R.prof, R.pente, R.larg, R.lac]
			for k in R.par[q][0]:
				s.append_array([l[k], l[k + 1], R.niv[k], R.niv[k + 1]])
			if (R.par[q][0] as PackedInt32Array).is_empty():
				s.append(R.niv[0])
			R.sig[q] = hash(s)
		var avant: Dictionary = profils.get(id, {}).get("sig", {})
		for q in R.sig:
			if avant.get(q, 0) != R.sig[q]:
				sales[q] = true
		for q in avant:
			if not R.sig.has(q):
				sales[q] = true
		neufs[id] = R
	for id in profils:
		if not neufs.has(id):
			for q in profils[id].sig:
				sales[q] = true
	profils = neufs


## Le numéro du cours d'eau ou du lac sous ce point, ou 0.
func eau_en(q: Vector2) -> int:
	var mieux := 0
	var d := 0.6
	for id in profils:
		var R: Dictionary = profils[id]
		if id > 0 and R.par.has(Vector2i(q / COTE)):
			var x := Routes.distance(R.l, R.larg * 0.5, R.lac, q)
			if x < d:
				d = x
				mieux = id
	return mieux


# ================================================================ recalculer
func a_composer() -> bool:
	return not sales.is_empty() or _eaux_sales


## Recalcule les carrés salis et les montre. Rend faux s'il n'y avait rien à faire.
func composer() -> bool:
	if _eaux_sales:
		_profiler()
	if sales.is_empty():
		return false
	var r := Rect2i()
	for k in sales:
		_composer_un(k)
		var c := Rect2i(k * COTE, Vector2i(COTE, COTE))
		r = c if not r.has_area() else r.merge(c)
		for d in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
			nappes[k + d] = true
	sales.clear()
	changes = r
	montrer(r)
	return true


func _composer_un(k: Vector2i) -> void:
	var T := monde.taille
	var x0 := k.x * COTE
	var z0 := k.y * COTE
	var H := monde.hauteurs
	var W := monde.eaux
	var ici := profils.values().filter(func(R): return R.par.has(k))
	var bouches := entrees.values().filter(func(x): return x.carres.has(k))
	if ici.is_empty() and bouches.is_empty():
		for z in range(z0, z0 + COTE):
			for i in range(z * T + x0, z * T + x0 + COTE):
				H[i] = base[i] + dessous[i] + dessus[i]
				W[i] = Monde.SANS_EAU
				masque[i] = 0
		return
	var nb := COTE * COTE
	var plafond := PackedFloat32Array()                # le lit et ses berges
	var plancher := PackedFloat32Array()               # la levée de terre, là où le terrain est plus bas que l'eau
	var niv := PackedFloat32Array()
	var dedans := PackedFloat32Array()                 # distance au bord de l'eau, négative dedans
	var flux := PackedVector2Array()
	for a: PackedFloat32Array in [plafond, plancher, niv, dedans]:
		a.resize(nb)
	flux.resize(nb)
	plafond.fill(1e9)
	plancher.fill(-1e9)
	niv.fill(Monde.SANS_EAU)
	dedans.fill(1e9)
	var D := PackedFloat32Array()
	var Y := PackedFloat32Array()
	var F := PackedVector2Array()
	D.resize(nb)
	Y.resize(nb)
	F.resize(nb)
	for R: Dictionary in ici:
		D.fill(1e9)
		var l: PackedVector2Array = R.l
		var bouts: PackedInt32Array = R.par[k][0]
		for m in bouts.size():
			var s := bouts[m]
			var r: float = R.par[k][1][m]
			var a := l[s]
			var b := l[s + 1]
			var d := b - a
			var L2 := maxf(d.length_squared(), 0.0001)
			var u := d / sqrt(L2)
			var ya: float = R.niv[s]
			var yb: float = R.niv[s + 1]
			var va: float = R.v[s]
			var vb: float = R.v[s + 1]
			for z in range(maxi(z0, floori(minf(a.y, b.y) - r)), mini(z0 + COTE - 1, ceili(maxf(a.y, b.y) + r)) + 1):
				for x in range(maxi(x0, floori(minf(a.x, b.x) - r)), mini(x0 + COTE - 1, ceili(maxf(a.x, b.x) + r)) + 1):
					var qx := x - a.x
					var qz := z - a.y
					var t := clampf((qx * d.x + qz * d.y) / L2, 0.0, 1.0)
					qx -= d.x * t
					qz -= d.y * t
					var d2 := qx * qx + qz * qz
					var i := (z - z0) * COTE + x - x0
					if d2 < D[i] and d2 < r * r:
						D[i] = d2
						Y[i] = lerpf(ya, yb, t)
						F[i] = u * lerpf(va, vb, t)
		var demi: float = R.larg * 0.5
		var prof: float = R.prof
		var pente: float = R.pente
		var est_lac: bool = R.lac
		var large := maxf(1.0, prof / minf(pente, 1.2) * 1.5)          # sur tant de mètres, le fond du lac descend
		var partout := est_lac and bouts.is_empty()
		var nl: float = R.niv[0]
		for i in nb:
			var e := D[i]
			if est_lac:
				var q := Vector2(x0 + i % COTE, z0 + i / COTE)
				e = sqrt(e) if e < 1e8 else 1e6
				if partout or Geometry2D.is_point_in_polygon(q, l):
					e = -e
				elif e > 1e5:
					continue
			elif e > 1e8:
				continue
			else:
				e = sqrt(e) - demi
			var y := nl if est_lac else Y[i]
			if e < 0.0:
				var t := clampf(-e / (large if est_lac else demi), 0.0, 1.0)
				plafond[i] = minf(plafond[i], y - 0.04 - prof * (1.0 - (1.0 - t) * (1.0 - t)))
			else:
				plafond[i] = minf(plafond[i], y + 0.12 + e * pente)
				if e < 7.0:
					plancher[i] = maxf(plancher[i], y + 0.14 - maxf(0.0, e - 1.3) * 0.5)
			if e < dedans[i]:
				dedans[i] = e
				if e < Eaux.MARGE:
					niv[i] = y
					flux[i] = Vector2.ZERO if est_lac else F[i] * clampf(1.0 - maxf(0.0, e + demi) * maxf(0.0, e + demi) / (demi * demi + 0.1) * 0.6, 0.25, 1.0)
	var taille := PackedByteArray()                     # touché par une entrée de mine
	taille.resize(nb)
	for x: Dictionary in bouches:
		var b: Vector2 = x.b
		var u: Vector2 = x.u
		var y1: float = x.y1
		var demi: float = x.demi
		for i in nb:
			var v := Vector2(x0 + i % COTE, z0 + i / COTE) - b
			var s := v.dot(u)
			var lat := absf(v.dot(Vector2(-u.y, u.x)))
			if s < -8.0 or s > 11.5 or lat > demi + 7.0:
				continue
			if s < 1.4:                                       # le seuil, à plat ; ses côtés remontent vite
				var d := Vector2(maxf(0.0, lat - demi - 0.8), maxf(0.0, -4.0 - s)).length()
				if d < 4.0:
					taille[i] = 1
					plafond[i] = minf(plafond[i], y1 + d * 2.4)
					plancher[i] = maxf(plancher[i], y1 - d * 0.7)
			elif s > 1.9:                                     # la roche au-dessus de la descente
				var f := clampf(1.0 - maxf(0.0, lat - demi - 1.2) / 4.6, 0.0, 1.0) * clampf(1.0 - maxf(0.0, s - 4.5) / 6.5, 0.0, 1.0)
				if f > 0.0:
					taille[i] = 1
					f = f * f * (3.0 - 2.0 * f)
					plancher[i] = maxf(plancher[i], y1 - 3.0 + 7.1 * f)
	var seuil := monde.niveau_eau + 0.02
	for z in COTE:
		for x in COTE:
			var n := z * COTE + x
			var i := (z0 + z) * T + x0 + x
			var h := base[i] + dessous[i]
			if dedans[n] < 1e8 or taille[n]:
				masque[i] = 1
				h = minf(maxf(h, plancher[n]), plafond[n])
			else:
				masque[i] = 0
			H[i] = h + dessus[i]
			W[i] = niv[n] if niv[n] > seuil else Monde.SANS_EAU
			courant[i] = flux[n]


## Montre les hauteurs de cette zone : les régions de Terrain3D qu'elle touche.
func montrer(r: Rect2i) -> void:
	if terrain == null:                       # sur le serveur, seul le calcul compte
		return
	var T := monde.taille
	var data: Object = terrain.get_data()
	var cote: int = terrain.get_region_size()
	var l := []
	for j in range(r.position.y / cote, (r.end.y - 1) / cote + 1):
		for i in range(r.position.x / cote, (r.end.x - 1) / cote + 1):
			var region: Object = data.get_region(Vector2i(i, j))
			if region == null:
				continue
			var o := PackedByteArray()
			for z in cote:
				var d := (j * cote + z) * T + i * cote
				o.append_array(monde.hauteurs.slice(d, d + cote).to_byte_array())
			(region.get_height_map() as Image).set_data(cote, cote, false, Image.FORMAT_RF, o)
			region.calc_height_range()
			region.set_edited(true)
			l.append(region)
	data.update_maps(0, false, false)
	data.calc_height_range(false)
	for region in l:
		region.set_edited(false)


# ================================================================ sculpter
## Un coup de pinceau. quoi : monter, creuser, aplanir (vers « cible »), adoucir, bosseler, retablir ; force : mètres (ou part, de 0 à 1)
## au centre, pour ce coup-ci. Rend la zone touchée ; les carrés salis s'ajoutent à « touches ».
func coup(quoi: String, c: Vector2, rayon: float, force: float, cible: float, dur: float, touches: Dictionary) -> Rect2i:
	var T := monde.taille
	var r := Rect2i(Vector2i((c - Vector2.ONE * rayon).floor()), Vector2i.ONE * (ceili(rayon * 2.0) + 2)).intersection(Rect2i(0, 0, T, T))
	if not r.has_area():
		return r
	var H := monde.hauteurs
	var avant := H.duplicate() if quoi == "adoucir" else H
	var bruit := _bosses() if quoi == "bosseler" else null
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(x - c.x, z - c.y).length() / rayon
			if d >= 1.0:
				continue
			var f := clampf((1.0 - d) / maxf(0.02, 1.0 - dur), 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f) * force
			var i := z * T + x
			var h := H[i]
			var v := h
			match quoi:
				"monter":
					v = h + f
				"creuser":
					v = h - f
				"aplanir":
					v = lerpf(h, cible, minf(1.0, f))
				"bosseler":
					v = h + bruit.get_noise_2d(x, z) * f
				"adoucir":
					var s := 0.0
					var nb := 0
					for q in [Vector2i(0, 0), Vector2i(FLOU, 0), Vector2i(-FLOU, 0), Vector2i(0, FLOU), Vector2i(0, -FLOU), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
						var qx := x + int(q.x)
						var qz := z + int(q.y)
						if qx >= 0 and qz >= 0 and qx < T and qz < T:
							s += avant[qz * T + qx]
							nb += 1
					v = lerpf(h, s / nb, minf(1.0, f))
				"retablir":
					f = minf(1.0, f)
					v = h - (dessous[i] + dessus[i]) * f
					dessous[i] *= 1.0 - f
					dessus[i] *= 1.0 - f
					H[i] = v
					continue
			v = clampf(v, -60.0, 320.0)
			if masque[i]:
				dessus[i] += v - h
			else:
				dessous[i] += v - h
			H[i] = v
	_toucher(r, touches)
	return r


## Une rampe entre deux points, large de deux rayons, adoucie sur ses bords.
func rampe(a: Vector2, b: Vector2, ya: float, yb: float, rayon: float, dur: float, touches: Dictionary) -> Rect2i:
	var T := monde.taille
	var p0 := a.min(b) - Vector2.ONE * rayon
	var r := Rect2i(Vector2i(p0.floor()), Vector2i((a.max(b) + Vector2.ONE * (rayon + 1.0) - p0.floor()).ceil())).intersection(Rect2i(0, 0, T, T))
	var H := monde.hauteurs
	var d := b - a
	var L2 := maxf(0.01, d.length_squared())
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var q := Vector2(x, z)
			var t := clampf((q - a).dot(d) / L2, 0.0, 1.0)
			var e := q.distance_to(a + d * t) / rayon
			if e >= 1.0:
				continue
			var f := clampf((1.0 - e) / maxf(0.02, 1.0 - dur), 0.0, 1.0)
			f = f * f * (3.0 - 2.0 * f)
			var i := z * T + x
			var v := lerpf(H[i], lerpf(ya, yb, t), f) - H[i]
			if masque[i]:
				dessus[i] += v
			else:
				dessous[i] += v
			H[i] += v
	_toucher(r, touches)
	return r


## Peindre une matière sur le sol (255 : rendre le sol naturel).
func peindre(c: Vector2, rayon: float, force: float, sol: int, dur: float, touches: Dictionary) -> Rect2i:
	var T := monde.taille
	var r := Rect2i(Vector2i((c - Vector2.ONE * rayon).floor()), Vector2i.ONE * (ceili(rayon * 2.0) + 2)).intersection(Rect2i(0, 0, T, T))
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := Vector2(x - c.x, z - c.y).length() / rayon
			if d >= 1.0:
				continue
			var f := clampf((1.0 - d) / maxf(0.02, 1.0 - dur), 0.0, 1.0) * force
			var v := int(minf(1.0, f) * 255.0)
			var i := z * T + x
			if sol == 255:
				var reste := maxi(0, int(dose[i]) - v)
				dose[i] = reste
				if reste < 12:
					peint[i] = 255
			elif peint[i] == sol:
				dose[i] = maxi(dose[i], v)
			elif peint[i] == 255 or v > 110:
				if v > 10:
					peint[i] = sol
					dose[i] = v
	_toucher(r, touches)
	return r


func _toucher(r: Rect2i, touches: Dictionary) -> void:
	for j in range(r.position.y / COTE, (r.end.y - 1) / COTE + 1):
		for i in range(r.position.x / COTE, (r.end.x - 1) / COTE + 1):
			touches[Vector2i(i, j)] = true


static var _bosse: FastNoiseLite


static func _bosses() -> FastNoiseLite:
	if _bosse == null:
		_bosse = FastNoiseLite.new()
		_bosse.frequency = 0.09
		_bosse.fractal_octaves = 3
		_bosse.seed = 5
	return _bosse


# ================================================================ la surface de l'eau
## La nappe d'un carré, ou null s'il n'y a pas d'eau à lui. UV2 : vitesse du courant.
func nappe(k: Vector2i) -> ArrayMesh:
	var T := monde.taille
	var W := monde.eaux
	var H := monde.hauteurs
	var rang := PackedInt32Array()
	rang.resize((COTE + 1) * (COTE + 1))
	rang.fill(-1)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var idx := PackedInt32Array()
	var x0 := k.x * COTE
	var z0 := k.y * COTE
	if x0 < 0 or z0 < 0:
		return null
	for z in COTE:
		if z0 + z >= T - 1:
			break
		for x in COTE:
			if x0 + x >= T - 1:
				break
			var i := (z0 + z) * T + x0 + x
			if W[i] < -900.0 or W[i + 1] < -900.0 or W[i + T] < -900.0 or W[i + T + 1] < -900.0:
				continue
			if H[i] > W[i] + 0.06 and H[i + 1] > W[i + 1] + 0.06 and H[i + T] > W[i + T] + 0.06 and H[i + T + 1] > W[i + T + 1] + 0.06:
				continue
			var q := PackedInt32Array()
			for d in [0, 1, COTE + 1, COTE + 2]:
				var c := z * (COTE + 1) + x + int(d)
				if rang[c] < 0:
					rang[c] = v.size()
					var px := x0 + c % (COTE + 1)
					var pz := z0 + c / (COTE + 1)
					var j := pz * T + px
					v.append(Vector3(px, W[j], pz))
					var gx := (W[j + 1] - W[j]) if px < T - 1 and W[j + 1] > -900.0 else ((W[j] - W[j - 1]) if W[j - 1] > -900.0 else 0.0)
					var gz := (W[j + T] - W[j]) if pz < T - 1 and W[j + T] > -900.0 else ((W[j] - W[j - T]) if W[j - T] > -900.0 else 0.0)
					n.append(Vector3(-gx, 1.0, -gz).normalized())
					u.append(courant[j])
				q.append(rang[c])
			idx.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	if idx.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV2] = u
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
