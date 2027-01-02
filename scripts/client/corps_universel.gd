class_name CorpsUniversel
extends RefCounted
## Le corps des personnages, d'après les packs de Quaternius (CC0) : Universal Base Characters et Modular Character Outfits.
## Un corps par sexe, composé à la demande : visage et silhouette réglables, coiffures, barbes, marques, et les vêtements du
## jeu, qui suivent la morphologie de celui qui les porte et cachent ce qu'ils recouvrent.
## Formes : personnages/corps_universel/corps.gz, fabriqué par outils/corps_universel/. Notes : docs/corps-universel.md
## CorpsAleas aiguille vers cette classe ; mêmes fonctions, mêmes codes d'apparence.

const DOSSIER := "res://personnages/corps_universel/"
const OMBRE := 0.45                    # part de la couleur des cheveux qui se voit sur la peau du crâne

static var _D := {}
static var _lu := false
static var _cache := {}                # code -> formes composées
static var _attente := {}
static var _mat: ShaderMaterial
static var _repos := {}                # pièce -> normales lisses de la forme de départ


static func disponible() -> bool:
	return FileAccess.file_exists(DOSSIER + "corps.gz")


# ================================================================ lecture
static func _lire() -> void:
	if _lu:
		return
	_lu = true
	var z := FileAccess.get_file_as_bytes(DOSSIER + "corps.gz")
	if z.size() < 8:
		return
	var brut := z.slice(4).decompress(z.decode_u32(0), FileAccess.COMPRESSION_GZIP)
	var n := brut.decode_u32(0)
	var E: Dictionary = JSON.parse_string(brut.slice(4, 4 + n).get_string_from_utf8())
	var b := brut.slice(4 + n)
	var tr := func(o: Array) -> PackedByteArray: return b.slice(int(o[0]), int(o[0]) + int(o[1]))
	var P := {}
	for nom in E.pieces:
		var e: Dictionary = E.pieces[nom]
		var p := {"cle": nom, "n": int(e.n), "couche": tr.call(e.couche), "role": tr.call(e.role), "ton": tr.call(e.ton).to_float32_array(), "couv": tr.call(e.couv).to_int32_array(),
			"uv": tr.call(e.uv).to_vector2_array(), "os": tr.call(e.os).to_int32_array(), "poids": tr.call(e.poids).to_float32_array(), "lods": []}
		for s in ["m", "f"]:
			if e.has(s):
				p[s] = tr.call(e[s]).to_vector3_array()
			if e.has("n" + s):
				p["n" + s] = tr.call(e["n" + s]).to_vector3_array()
		for l in e.lods:
			p.lods.append([tr.call(l[0]).to_int32_array(), tr.call(l[1]).to_int32_array() if not l[1].is_empty() else PackedInt32Array()])
		if e.has("fus"):
			p.fus = tr.call(e.fus).to_int32_array()
		if e.has("masques"):
			p.masques = tr.call(e.masques).to_float32_array()
			p.uv2 = tr.call(e.uv2).to_float32_array()
		P[nom] = p
	var pas := float(E.pas)
	var C := {}
	for nom in E.cibles:
		var c := {"p": {}, "j": []}
		for q in E.cibles[nom].p:
			var l: Array = E.cibles[nom].p[q]
			var h: PackedByteArray = tr.call(l[1])
			var d := PackedVector3Array()
			d.resize(h.size() / 6)
			for i in d.size():
				d[i] = Vector3(h.decode_s16(i * 6), h.decode_s16(i * 6 + 2), h.decode_s16(i * 6 + 4)) * pas
			c.p[q] = [tr.call(l[0]).to_int32_array(), d]
		for v in E.cibles[nom].j:
			c.j.append(Vector3(v[0], v[1], v[2]))
		C[nom] = c
	var J := {}
	for s in E.joints:
		J[s] = E.joints[s].map(func(v): return Vector3(v[0], v[1], v[2]))
	_D = {"os": E.os, "parents": E.parents, "habits": E.habits, "pieces": P, "cibles": C, "joints": J}


static func materiau() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(DOSSIER + "corps.gdshader")
		_mat.set_shader_parameter("matieres", load(DOSSIER + "matieres.webp"))
		_mat.set_shader_parameter("reliefs", load(DOSSIER + "reliefs.webp"))
		_mat.set_shader_parameter("marques", load(CorpsAleas.DOSSIER + "marques.png"))
	return _mat


## La pièce d'un nom : la même pour les deux sexes, ou celle de chacun.
static func piece(nom: String, s: String) -> Dictionary:
	return _D.pieces.get(nom + "|" + s, _D.pieces.get(nom, {}))


# ================================================================ ce qu'on porte et comment on est fait
## Réglages à mêler : {réglage: poids}
static func _formes(a: Dictionary) -> Dictionary:
	var R: Dictionary = Donnees.corps3d
	var s: String = a.sexe
	var r := {}
	var ajouter := func(cle: String, v: float) -> void:
		if absf(v) < 0.01:
			return
		var c := cle
		if R.symetriques.has(cle):
			c = cle + ("+" if v > 0.0 else "-")
			v = absf(v)
		c += "|" + s
		if _D.cibles.has(c):
			r[c] = float(r.get(c, 0.0)) + v
	var totaux := {}
	var visage: Dictionary = R.visages[int(a.visage) % R.visages.size()].formes
	for k in visage:
		totaux[k] = float(visage[k])
	var lus := Apparence.lire_reglages(a)
	for k in lus:
		totaux[k] = float(totaux.get(k, 0.0)) + float(lus[k])
	var base: Dictionary = R.get("batis", {}).get(s, {}).get("base", {})      # le milieu des curseurs n'est pas le corps du pack
	for k in base:
		var b := float(base[k])
		var v := float(totaux.get(k, 0.0))
		totaux[k] = b + v * (1.0 + b if v < 0.0 else 1.0)
	for k in totaux:
		ajouter.call(k, clampf(totaux[k], -1.5, 1.5))
	ajouter.call("maigre", 0.85 if int(a.morpho) == 0 else 0.0)
	ajouter.call("fort", 0.85 if int(a.morpho) == 2 else 0.0)
	ajouter.call("vieux", [0.0, 0.25, 0.5, 0.8][int(a.get("gris", 0))])
	return r


## La forme d'un objet du jeu : quelques habits partagent la même, dans d'autres couleurs.
static func forme_de(objet: String) -> String:
	return str(Donnees.corps3d.universel.formes.get(objet, objet))


static func _pieces(a: Dictionary) -> Array:
	var t: Dictionary = a.get("tenue", {})
	var s: String = a.sexe
	var r := [["corps", ""], ["yeux", ""]]
	if int(a.sourcils) > 0:
		r.append(["sourcils_%d" % int(a.sourcils), ""])
	var torse := str(t.get("torse", ""))
	for p in ["jambes", "pieds", "torse", "ceinture", "tete"]:
		var o := str(t.get(p, ""))
		if o == "":
			continue
		var f := forme_de(o)
		if p == "ceinture":
			if Donnees.corps3d.universel.ceintures.has(torse):
				continue                                   # cette tenue a déjà la sienne
			if torse == "":
				f = "ceinture_nue"
			elif torse == "Item_Vet_Pourpoint":
				f = "ceinture_rodeur"
		if not piece(f, s).is_empty():
			r.append([f, o])
	var c := int(a.cheveux)
	var chauve := int(a.get("calvitie", 0))
	if not piece(forme_de(str(t.get("tete", ""))), s).is_empty():
		if not c in [0, 9, 10] and chauve < 2 and str(t.tete) != "Item_Vet_CapucheVeilleur":
			r.append(["cheveux_frange", ""])
	else:
		if chauve > 1 and not piece("cheveux_%d" % c, s).is_empty() and piece("cheveux_%d" % c, s).lods[0][1].is_empty():
			c = 10 if c != 9 else 0                        # ces coiffures ne savent pas se dégarnir : une couronne de cheveux
		if not piece("cheveux_%d" % c, s).is_empty():
			r.append(["cheveux_%d" % c, ""])
	if not piece("barbe_%d" % int(a.barbe), s).is_empty():
		r.append(["barbe_%d" % int(a.barbe), ""])
	return r


# ================================================================ composer
static func pret(a: Dictionary) -> bool:
	return not CorpsAleas.asynchrone or _cache.has(CorpsAleas._cle(a))


## Un autre fil est-il en train de composer ces formes ?
static func en_calcul(a: Dictionary) -> bool:
	return _attente.has(CorpsAleas._cle(a))


static func demander(a: Dictionary, ensuite: Callable) -> void:
	_lire()
	var cle := CorpsAleas._cle(a)
	if _attente.has(cle):
		_attente[cle].append(ensuite)
		return
	_attente[cle] = [ensuite]
	materiau()
	WorkerThreadPool.add_task(func(): _recu.call_deferred(cle, _calculer(a.duplicate(true))))


static func _recu(cle: String, f: Dictionary) -> void:
	_garder(cle, f)
	var qui: Array = _attente.get(cle, [])
	_attente.erase(cle)
	for c in qui:
		if (c as Callable).is_valid():
			(c as Callable).call()


static func _garder(cle: String, f: Dictionary) -> void:
	if _cache.size() > 160:
		_cache.clear()
	for groupe in ["corps", "tete"]:
		f[groupe] = _maillage(f[groupe])
	for p in f.get("mesure", {}):
		Etoffes.poser(f.corps, f.mesure[p][0], f.mesure[p][1])
		var c: PackedFloat32Array = f.mesure[p][0].cotes
		var W: Dictionary = f.mesure[p][0].get("baleines", {})
		if not W.is_empty() and (not f.has("baleines") or W.long):
			f.baleines = W
		if not f.has("cotes"):
			f.cotes = c
		else:
			for i in c.size():
				f.cotes[i] = maxf(f.cotes[i], c[i])
		if f.mesure[p][0].has("pieces"):                   # l'atelier de couture veut savoir où l'on clique
			f.decoupe = f.mesure[p][0].pieces
		f.mesure[p][0] = {}
	f.erase("couvert")
	_cache[cle] = f


## Un essai de l'atelier de couture, qui ne servira plus.
static func oublier(a: Dictionary) -> void:
	_cache.erase(CorpsAleas._cle(a))


## Les formes d'une apparence : {corps, tete (ArrayMesh), joints, bas, haut}. Gardées en mémoire.
static func composer(a: Dictionary) -> Dictionary:
	_lire()
	if _D.is_empty():
		return {}
	var cle := CorpsAleas._cle(a)
	if not _cache.has(cle):
		_garder(cle, _calculer(a))
	return _cache[cle]


static func _calculer(a: Dictionary) -> Dictionary:
	var s: String = a.sexe
	var F := _formes(a)
	var joints: Array = (_D.joints[s] as Array).duplicate()
	for c in F:
		var dj: Array = _D.cibles[c].j
		for k in dj.size():
			joints[k] += dj[k] * F[c]
	var noms := _pieces(a)
	var porte := 0                                 # les habits portés, un bit chacun
	for n in noms:
		var h: int = _D.habits.find(n[0])
		if h >= 0:
			porte |= 1 << h
	var res := {"joints": joints, "universel": true}
	_vetir(a, F, res)
	if res.has("mesure"):
		noms = noms.filter(func(n): return not (n[0] in ["ceinture_nue", "ceinture_rodeur"] and res.mesure.has("torse")))
	for groupe in ["corps", "tete"]:
		res[groupe] = _assembler(a, noms.filter(func(n): return _est_tete(n[0]) == (groupe == "tete")), F, porte, res)
	return res


## Les vêtements sur mesure (atelier de couture) : taillés sur ce corps-ci. a.patrons : {torse, jambes}
static func _vetir(a: Dictionary, F: Dictionary, res: Dictionary) -> void:
	var pats: Dictionary = a.get("patrons", {})
	if pats.is_empty():
		return
	var s: String = a.sexe
	var v := _deformer(piece("corps", s), s, F)
	var t: Dictionary = a.get("tenue", {})
	res.mesure = {}
	var autre := {}
	var bottes := forme_de(str(t.get("pieds", "")))
	if not piece(bottes, s).is_empty() and bottes.contains("Botte"):
		var h := 0.0
		for q in _deformer(piece(bottes, s), s, F):
			h = maxf(h, q.y)
		autre.bottes = h
	if pats.has("jambes"):
		res.mesure.jambes = [Etoffes.composer(pats.jambes, s, v, res.joints, autre), pats.jambes]
	if pats.has("torse"):
		var o := {"dessous": pats.has("jambes") or str(t.get("jambes", "")) != "", "ceinture": str(t.get("ceinture", "")) != ""}
		if pats.has("jambes"):
			o.env = res.mesure.jambes[0].P
		else:                                              # des braies du jeu : elles sont plus larges que la jambe
			var bas := piece(forme_de(str(t.get("jambes", ""))), s)
			if not bas.is_empty():
				o.env = _deformer(bas, s, F)
		res.mesure.torse = [Etoffes.composer(pats.torse, s, v, res.joints, o), pats.torse]
	# ce que les vêtements cachent du corps, sommet par sommet
	var c := PackedByteArray()
	c.resize(ToileCorps.base(s).n)
	for p in res.mesure:
		var k: PackedByteArray = res.mesure[p][0].couvert
		for i in c.size():
			c[i] |= k[i]
	res.couvert = c


## Les sommets d'une pièce, après les réglages du corps.
static func _deformer(p: Dictionary, s: String, F: Dictionary) -> PackedVector3Array:
	var v: PackedVector3Array = (p[s] as PackedVector3Array).duplicate()
	for c in F:
		var e: Variant = _D.cibles[c].p.get(p.cle)
		if e == null:
			continue
		var idx: PackedInt32Array = e[0]
		var d: PackedVector3Array = e[1]
		var w: float = F[c]
		for k in idx.size():
			v[idx[k]] += d[k] * w
	return v


## Ce qui disparaît en première personne : tout ce qui tient à la tête.
static func _est_tete(n: String) -> bool:
	return n == "yeux" or n.begins_with("sourcils") or n.begins_with("cheveux") or n.begins_with("barbe") or (n.begins_with("Item_") and (n.contains("Capuche") or n.contains("Chaperon") or n.contains("Coiffe")))


## Normales lisses d'une forme, coutures de texture réunies.
static func _lisses(v: PackedVector3Array, ix: PackedInt32Array, fus: PackedInt32Array) -> PackedVector3Array:
	var nn := PackedVector3Array()
	nn.resize(v.size())
	var u := not fus.is_empty()
	for t in range(0, ix.size(), 3):
		var i := ix[t]
		var j := ix[t + 1]
		var k := ix[t + 2]
		var g := (v[k] - v[i]).cross(v[j] - v[i])
		if u:
			i = fus[i]
			j = fus[j]
			k = fus[k]
		nn[i] += g
		nn[j] += g
		nn[k] += g
	if u:
		var r := PackedVector3Array()
		r.resize(v.size())
		for i in v.size():
			r[i] = nn[fus[i]].normalized()
		return r
	for i in v.size():
		nn[i] = nn[i].normalized()
	return nn


static func _assembler(a: Dictionary, noms: Array, F: Dictionary, porte: int, res: Dictionary) -> Array:
	var s: String = a.sexe
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var X := PackedFloat32Array()
	var O := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var chauve := int(a.get("calvitie", 0))
	for nom_ in noms:
		var nom: String = nom_[0]
		var p := piece(nom, s)
		var n: int = p.n
		var v: PackedVector3Array = (p[s] as PackedVector3Array).duplicate()
		var bouge := false
		for c in F:
			var e: Variant = _D.cibles[c].p.get(p.cle)
			if e == null:
				continue
			bouge = true
			var idx: PackedInt32Array = e[0]
			var d: PackedVector3Array = e[1]
			var w: float = F[c]
			for k in idx.size():
				v[idx[k]] += d[k] * w
		if nom == "corps":
			var bas := INF
			var haut := -INF
			for q in v:
				bas = minf(bas, q.y)
				haut = maxf(haut, q.y)
			res.bas = bas
			res.haut = haut
		var nn: PackedVector3Array
		if p.has("n" + s):
			nn = p["n" + s]
			if bouge:                                  # les normales du modèle, tournées comme la forme a tourné
				var cle: String = p.cle + s
				if not _repos.has(cle):
					_repos[cle] = _lisses(p[s], p.lods[0][0], p.fus)
				var avant: PackedVector3Array = _repos[cle]
				var apres := _lisses(v, p.lods[0][0], p.fus)
				nn = nn.duplicate()
				for i in n:
					nn[i] = (nn[i] + apres[i] - avant[i]).normalized()
		else:
			nn = _lisses(v, p.lods[0][0], PackedInt32Array())
		var couv: PackedInt32Array = p.couv
		var base := V.size()
		var filtre: bool = porte != 0 and (nom == "corps" or nom.begins_with("Item_"))
		var sous := PackedByteArray()                      # caché par un vêtement sur mesure
		if res.has("couvert"):
			if nom == "corps":
				var vers: PackedInt32Array = ToileCorps.base(s).vers
				sous.resize(n)
				for i in n:
					sous[i] = res.couvert[vers[i]]
			elif res.mesure.has("torse") and nom_[1] == str(a.get("tenue", {}).get("jambes", "-")):
				sous.resize(n)
				for i in n:
					sous[i] = 1 if v[i].y > float(res.mesure.torse[0].cache_y) and v[i].y < float(res.mesure.torse[0].haut_y) + 0.10 else 0
		for l in 3:
			var ix: PackedInt32Array = p.lods[l][0]
			var niv: PackedInt32Array = p.lods[l][1]
			var out := PackedInt32Array()
			out.resize(ix.size())
			var m := 0
			var perd: bool = chauve > 0 and not niv.is_empty()
			for t in ix.size() / 3:
				var i := ix[t * 3]
				var j := ix[t * 3 + 1]
				var k := ix[t * 3 + 2]
				if not sous.is_empty() and sous[i] and sous[j] and sous[k]:
					continue
				if filtre and (couv[i] & porte) != 0 and (couv[j] & porte) != 0 and (couv[k] & porte) != 0:
					continue
				if perd and niv[t] > 0 and niv[t] <= chauve:
					continue
				out[m] = i + base
				out[m + 1] = j + base
				out[m + 2] = k + base
				m += 3
			out.resize(m)
			var deja: PackedInt32Array = I[l]
			deja.append_array(out)
			I[l] = deja
		V.append_array(v)
		N.append_array(nn)
		C.append_array(_couleurs(a, nom, nom_[1], p))
		U.append_array(p.uv)
		var x := PackedFloat32Array()
		x.resize(n * 2)
		var u2 := PackedVector2Array()
		u2.resize(n)
		if nom == "corps":
			U2.append_array(_uv_marque(p, int(a.marque)))
			x = _uv_marque(p, int(a.marque2)).to_byte_array().to_float32_array()
		else:
			U2.append_array(u2)
		X.append_array(x)
		O.append_array(p.os)
		W.append_array(p.poids)
	if V.is_empty() or I[0].is_empty():
		return []
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = V
	ar[Mesh.ARRAY_NORMAL] = N
	ar[Mesh.ARRAY_COLOR] = C
	ar[Mesh.ARRAY_TEX_UV] = U
	ar[Mesh.ARRAY_TEX_UV2] = U2
	ar[Mesh.ARRAY_CUSTOM0] = X
	ar[Mesh.ARRAY_BONES] = O
	ar[Mesh.ARRAY_WEIGHTS] = W
	ar[Mesh.ARRAY_INDEX] = I[0]
	var lods := {}
	if I[1].size() > 0 and I[1].size() < I[0].size():
		lods[0.012] = I[1]
	if I[2].size() > 0 and I[2].size() < I[1].size():
		lods[0.05] = I[2]
	return [ar, lods]


static func _maillage(t: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	if t.is_empty():
		return am
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t[0], [], t[1], Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	am.surface_set_material(0, materiau())
	return am


## La case d'une marque dans la planche (4 x 2) ; la 5 (tatouage au bras) se pose sur le bras.
static func _uv_marque(p: Dictionary, marque: int) -> PackedVector2Array:
	var src: PackedFloat32Array = p.uv2
	var k := 2 if marque == 5 else 0
	var r := PackedVector2Array()
	r.resize(p.n)
	var o := Vector2(marque % 4, marque / 4)
	for i in r.size():
		r[i] = Vector2((o.x + clampf(src[i * 4 + k], 0.0, 1.0)) * 0.25, (o.y + clampf(src[i * 4 + k + 1], 0.0, 1.0)) * 0.5)
	return r


static func _couleurs(a: Dictionary, nom: String, objet: String, p: Dictionary) -> PackedColorArray:
	var A: Dictionary = Donnees.apparence
	var H: Dictionary = Donnees.corps3d
	var r := PackedColorArray()
	var n: int = p.n
	r.resize(n)
	var ton: PackedFloat32Array = p.ton
	var role: PackedByteArray = p.role
	var couche: PackedByteArray = p.couche
	var poil := Apparence.couleur_cheveux(a)
	if nom == "corps":
		var peau := Color(str(A.peaux[int(a.peau)].c)) * Color(0.82, 0.74, 0.68)
		var m: PackedFloat32Array = p.masques
		var barbe: float = {0: 0.0, 3: 0.5}.get(int(a.barbe), 0.3) if a.sexe == "m" else 0.0
		var crane: float = {0: 0.0, 9: 0.75, 10: 0.0}.get(int(a.cheveux), OMBRE)
		if int(a.get("calvitie", 0)) > 1:
			crane *= 0.3
		for i in n:
			var c := peau
			var k := maxf(m[i * 4 + 2] * barbe, m[i * 4 + 3] * crane)
			if k > 0.004:
				c = c.lerp(poil * 1.1, k)
			c.a = float(couche[i]) / 16.0 + 0.004
			r[i] = c
		return r
	var pal := {}
	var defaut := Color.WHITE
	if nom == "yeux":
		defaut = Color(str(A.yeux[int(a.yeux)].c)).darkened(0.12)
	elif nom.begins_with("cheveux") or nom.begins_with("barbe") or nom.begins_with("sourcils"):
		defaut = poil.darkened(0.25) if nom.begins_with("sourcils") else poil
		pal[1] = Color(str(H.lien))
	else:
		var h: Dictionary = H.universel.couleurs.get(objet, H.habits.get(objet, H.habits.defaut))
		var l: Array = h.couleurs
		for k in l.size():
			pal[k] = Color(str(l[k]))
		var tt: Array = a.get("teintes", [0, 0])
		var t := 0
		if h.get("teinte", "") == "torse":
			t = int(tt[0])
		elif h.get("teinte", "") == "jambes":
			t = int(tt[1])
		if t > 0:
			for k in h.get("teint_" + str(a.sexe), [0]):
				pal[int(k)] = Color(str(A.teintures[t].c)).lerp(pal.get(int(k), Color.WHITE), 0.12)
		defaut = pal.get(pal.size() - 1, Color.WHITE)
	for i in n:
		var c: Color = pal.get(int(role[i]), defaut)
		var f := ton[i]
		r[i] = Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0), float(couche[i]) / 16.0 + 0.004)
	return r


# ================================================================ dans la scène
## Un squelette habillé de ces formes : ses maillages « corps » et « tete » sont ses enfants.
static func scene(a: Dictionary) -> Skeleton3D:
	var f := composer(a)
	if f.is_empty():
		return null
	var sk := Skeleton3D.new()
	for i in _D.os.size():
		sk.add_bone(str(_D.os[i]))
	for i in _D.os.size():
		sk.set_bone_parent(i, int(_D.parents[i]))
	for m in ["corps", "tete"]:
		var mi := MeshInstance3D.new()
		mi.name = m
		sk.add_child(mi)
	habiller(sk, f)
	return sk


## Change les formes d'un squelette déjà en place (réglage de l'apparence, vêtement enfilé).
static func habiller(sk: Skeleton3D, f: Dictionary) -> void:
	var peau := Skin.new()
	for i in _D.os.size():
		var pr := int(_D.parents[i])
		var ou: Vector3 = f.joints[i]
		sk.set_bone_rest(i, Transform3D(Basis(), ou - (f.joints[pr] if pr >= 0 else Vector3.ZERO)))
		sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
		peau.add_bind(i, Transform3D(Basis(), -ou))
	if f.has("baleines"):                                  # les seize os d'une jupe (Tailleur), ajoutés une fois pour toutes
		var W: Dictionary = f.baleines
		var n: int = _D.os.size()
		var bassin: int = _D.os.find("pelvis")
		for i in 16:
			if sk.get_bone_count() <= n + i:
				sk.add_bone("baleine_%d" % i)
			var ou: Vector3 = W.w[i] if i < 8 else W.k[i - 8]
			var sur: Vector3 = f.joints[bassin] if i < 8 else W.w[i - 8]
			sk.set_bone_parent(n + i, bassin if i < 8 else n + i - 8)
			sk.set_bone_rest(n + i, Transform3D(Basis(), ou - sur))
			sk.set_bone_pose_position(n + i, ou - sur)
			peau.add_bind(n + i, Transform3D(Basis(), -ou))
	for m in ["corps", "tete"]:
		var mi := sk.get_node(m) as MeshInstance3D
		mi.mesh = f[m]
		mi.skin = peau
		mi.skeleton = NodePath("..")
	sk.set_meta("formes", f)
