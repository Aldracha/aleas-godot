class_name CorpsAleas
extends RefCounted
## Le corps des personnages d'Aléas : un seul corps de base par sexe, sans vêtements (sous-vêtements toujours portés), que
## l'on compose à la demande : visage et silhouette réglables, coiffures, barbes, sourcils, marques, et les vêtements du
## jeu, chacun taillé à part. Un habit suit la morphologie de celui qui le porte et cache ce qu'il recouvre.
## Les formes viennent de personnages/corps/corps.gz, fabriqué par outils/corps/ (base libre CC0 de MakeHuman, retravaillée).
## Réglages, visages et couleurs des habits : donnees/p25_corps.json. Notes : docs/corps-aleas.md

const DOSSIER := "res://personnages/corps/"
const OMBRE := 0.5                     # part de la couleur des cheveux qui se voit sur la peau du crâne
static var actif := true               # le choix de l'accueil (un corps composé par le jeu)
static var universel := true           # celui de Quaternius (CorpsUniversel), ou notre premier corps

static var _D := {}                    # ce que contient corps.gz, déplié
static var _lu := false
static var _cache := {}                # code -> formes composées
static var _mat: ShaderMaterial
## Les corps se composent sur un autre fil, sans arrêter l'image (pas dans les tests, ni dans un navigateur sans fils).
static var asynchrone := DisplayServer.get_name() != "headless" and (not OS.has_feature("web") or OS.has_feature("threads"))
static var _attente := {}              # code -> ceux qui attendent ces formes


## Le corps de Quaternius est-il celui du moment ?
static func neuf() -> bool:
	return universel and CorpsUniversel.disponible()


static func disponible() -> bool:
	return actif and FileAccess.file_exists(DOSSIER + "corps.gz")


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
		var p := {"n": int(e.n), "m": tr.call(e.m).to_vector3_array(), "f": tr.call(e.f).to_vector3_array(), "os": tr.call(e.os).to_int32_array(), "poids": tr.call(e.poids).to_float32_array(),
			"role": tr.call(e.role).to_int32_array(), "ton": tr.call(e.ton).to_float32_array(), "couv": tr.call(e.couv).to_int32_array(), "uv": tr.call(e.uv).to_vector2_array(), "lods": []}
		for l in e.lods:
			p.lods.append([tr.call(l[0]).to_int32_array() if int(l[0][1]) > 0 else PackedInt32Array(), tr.call(l[1]).to_int32_array() if not l[1].is_empty() else PackedInt32Array()])
		if e.has("masques"):
			p.masques = tr.call(e.masques).to_float32_array()
			p.uvb = tr.call(e.uvb).to_vector2_array()
		P[nom] = p
	var C := {}
	for nom in E.cibles:
		var c := {"p": {}, "j": []}
		for q in E.cibles[nom].p:
			var l: Array = E.cibles[nom].p[q]
			c.p[q] = [tr.call(l[0]).to_int32_array(), tr.call(l[1]).to_vector3_array()]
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
		_mat.set_shader_parameter("marques", load(DOSSIER + "marques.png"))
		_mat.set_shader_parameter("matieres", load(DOSSIER + "matieres.png"))
	return _mat


# ================================================================ ce qu'on porte et comment on est fait
## Morphologies à mêler : {cible: poids}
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
		if _D.cibles.has(c + "|" + s):
			c += "|" + s
		if _D.cibles.has(c):
			r[c] = float(r.get(c, 0.0)) + v
	var visage: Dictionary = R.visages[int(a.visage) % R.visages.size()].formes
	var totaux := {}
	for k in visage:
		totaux[k] = float(visage[k])
	var lus := Apparence.lire_reglages(a)
	for k in lus:
		totaux[k] = float(totaux.get(k, 0.0)) + float(lus[k])
	for k in totaux:
		ajouter.call(k, clampf(totaux[k], -1.5, 1.5))
	ajouter.call("maigre", 0.85 if int(a.morpho) == 0 else 0.0)
	ajouter.call("fort", 0.85 if int(a.morpho) == 2 else 0.0)
	ajouter.call("vieux", [0.0, 0.3, 0.6, 0.95][int(a.get("gris", 0))])
	return r


static func _pieces(a: Dictionary) -> Array:
	var t: Dictionary = a.get("tenue", {})
	var r := ["corps", "yeux", "sous_" + str(a.sexe)]
	if a.sexe == "f" or int(a.sourcils) == 0:
		r.append("cils")
	else:
		r.append("cils")
	if int(a.sourcils) > 0:
		r.append("sourcils_%d" % int(a.sourcils))
	for p in ["jambes", "pieds", "torse", "ceinture", "tete"]:
		if _D.pieces.has(str(t.get(p, ""))):
			r.append("ceinture_nue" if p == "ceinture" and str(t.get("torse", "")) == "" else str(t[p]))
	var couvre: bool = _D.pieces.has(str(t.get("tete", "")))
	var c := int(a.cheveux)
	if couvre:
		if not c in [0, 9, 10] and int(a.get("calvitie", 0)) < 2 and str(t.tete) != "Item_Vet_CapucheVeilleur":
			r.append("cheveux_frange")
	elif _D.pieces.has("cheveux_%d" % c):
		r.append("cheveux_%d" % c)
	if _D.pieces.has("barbe_%d" % int(a.barbe)):
		r.append("barbe_%d" % int(a.barbe))
	return r


# ================================================================ composer
static func _cle(a: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [a.sexe, a.peau, a.visage, a.yeux, a.sourcils, a.cheveux, a.couleur, a.barbe, a.marque, a.marque2, a.morpho, a.get("gris", 0), a.get("calvitie", 0), a.get("tenue", {}), a.get("teintes", [0, 0]), a.get("reglages", "")] + _cle_mesure(a)


## Les vêtements sur mesure comptent aussi (et l'image d'un motif, qui peut arriver après).
static func _cle_mesure(a: Dictionary) -> String:
	var P: Dictionary = a.get("patrons", {})
	return "" if P.is_empty() else "|" + JSON.stringify(P).md5_text()


static func pret(a: Dictionary) -> bool:
	if neuf():
		return CorpsUniversel.pret(a)
	return not asynchrone or _cache.has(_cle(a))


## Compose ces formes sur un autre fil, puis appelle `ensuite` (sur le fil principal).
static func demander(a: Dictionary, ensuite: Callable) -> void:
	if neuf():
		CorpsUniversel.demander(a, ensuite)
		return
	_lire()
	var cle := _cle(a)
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


## Des tableaux aux maillages : à faire sur le fil principal.
static func _garder(cle: String, f: Dictionary) -> void:
	if _cache.size() > 160:
		_cache.clear()
	for groupe in ["corps", "tete"]:
		f[groupe] = _maillage(f[groupe])
	_cache[cle] = f


## Les formes d'une apparence : {corps, tete (ArrayMesh), joints, bas, haut}. Gardées en mémoire.
static func composer(a: Dictionary) -> Dictionary:
	if neuf():
		return CorpsUniversel.composer(a)
	_lire()
	if _D.is_empty():
		return {}
	var cle := _cle(a)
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
		var h: int = _D.habits.find(n)
		if h >= 0:
			porte |= 1 << h
	var res := {"joints": joints}
	for groupe in ["corps", "tete"]:
		res[groupe] = _assembler(a, noms.filter(func(n): return _est_tete(n) == (groupe == "tete")), F, porte, res)
	return res


## Ce qui disparaît en première personne : tout ce qui tient à la tête.
static func _est_tete(n: String) -> bool:
	return n in ["yeux", "cils"] or n.begins_with("sourcils") or n.begins_with("cheveux") or n.begins_with("barbe") or (n.begins_with("Item_") and (n.contains("Capuche") or n.contains("Chaperon") or n.contains("Coiffe")))


static func _assembler(a: Dictionary, noms: Array, F: Dictionary, porte: int, res: Dictionary) -> Array:
	var s: String = a.sexe
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var O := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var chauve := int(a.get("calvitie", 0))
	for nom in noms:
		var p: Dictionary = _D.pieces[nom]
		var n: int = p.n
		var v: PackedVector3Array = (p[s] as PackedVector3Array).duplicate()
		for c in F:
			var e: Variant = _D.cibles[c].p.get(nom)
			if e == null:
				continue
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
		var nn := PackedVector3Array()
		nn.resize(n)
		var couv: PackedInt32Array = p.couv
		var base := V.size()
		for l in 3:
			var ix: PackedInt32Array = p.lods[l][0]
			var niv: PackedInt32Array = p.lods[l][1]
			var out := PackedInt32Array()
			out.resize(ix.size())
			var m := 0
			var filtre: bool = porte != 0 and (nom == "corps" or nom.begins_with("sous") or nom.begins_with("Item_"))
			var perd: bool = chauve > 0 and not niv.is_empty()
			for t in ix.size() / 3:
				var i := ix[t * 3]
				var j := ix[t * 3 + 1]
				var k := ix[t * 3 + 2]
				if l == 0:
					var g := (v[k] - v[i]).cross(v[j] - v[i])
					nn[i] += g
					nn[j] += g
					nn[k] += g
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
		for i in n:
			nn[i] = nn[i].normalized()
		V.append_array(v)
		N.append_array(nn)
		C.append_array(_couleurs(a, nom, p))
		if nom == "corps":
			U.append_array(_uv_marque(p, int(a.marque)))
			U2.append_array(_uv_marque(p, int(a.marque2)))
		else:
			U.append_array(p.uv)
			U2.append_array(p.uv)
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
	ar[Mesh.ARRAY_BONES] = O
	ar[Mesh.ARRAY_WEIGHTS] = W
	ar[Mesh.ARRAY_INDEX] = I[0]
	# versions allégées, choisies par Godot selon la taille à l'écran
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
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t[0], [], t[1])
	am.surface_set_material(0, materiau())
	return am


## La case d'une marque dans la planche (4 x 2) ; la 5 (tatouage au bras) se pose sur le bras.
static func _uv_marque(p: Dictionary, marque: int) -> PackedVector2Array:
	var src: PackedVector2Array = p.uvb if marque == 5 else p.uv
	var r := PackedVector2Array()
	r.resize(src.size())
	var o := Vector2(marque % 4, marque / 4)
	for i in src.size():
		r[i] = Vector2((o.x + src[i].x) * 0.25, (o.y + src[i].y) * 0.5)
	return r


static func _couleurs(a: Dictionary, nom: String, p: Dictionary) -> PackedColorArray:
	var A: Dictionary = Donnees.apparence
	var H: Dictionary = Donnees.corps3d
	var r := PackedColorArray()
	var n: int = p.n
	r.resize(n)
	var ton: PackedFloat32Array = p.ton
	var role: PackedInt32Array = p.role
	var poil := Apparence.couleur_cheveux(a)
	if nom == "corps":
		var peau := Color(str(A.peaux[int(a.peau)].c)) * Color(0.90, 0.86, 0.84)      # sinon elle brûle au soleil et près d'une torche
		var fonce := 1.0 - peau.v
		var levres := Color(peau.r * 0.90, peau.g * (0.60 + 0.12 * fonce), peau.b * (0.60 + 0.14 * fonce)) if a.sexe == "f" else Color(peau.r * 0.93, peau.g * 0.74, peau.b * 0.72)
		var m: PackedFloat32Array = p.masques
		var barbe: float = {0: 0.10, 3: 0.55}.get(int(a.barbe), 0.4) if a.sexe == "m" else 0.0
		var crane: float = {0: 0.0, 9: 0.82, 10: 0.0}.get(int(a.cheveux), OMBRE)
		if int(a.get("calvitie", 0)) > 1:
			crane *= 0.35
		var rouge := 0.20 * (1.0 - 0.6 * fonce)
		for i in n:
			var c := peau * minf(ton[i], 1.0)
			c = c.lerp(levres * minf(ton[i] * 1.05, 1.0), m[i * 4])
			var b := m[i * 4 + 1]
			c.g *= 1.0 - rouge * b
			c.b *= 1.0 - rouge * b
			c = c.lerp(poil * 0.8, maxf(m[i * 4 + 2] * barbe, m[i * 4 + 3] * crane))
			c.a = 0.0
			r[i] = c
		return r
	var pal := []
	if nom == "yeux":
		var iris := Color(str(A.yeux[int(a.yeux)].c))
		pal = [Color.BLACK, Color(0.05, 0.04, 0.04), iris.lightened(0.08), iris.darkened(0.5), Color(0.93, 0.91, 0.88), Color(1.3, 1.3, 1.3)]
	elif nom.begins_with("cheveux") or nom.begins_with("barbe") or nom.begins_with("sourcils"):
		var x := poil.darkened(0.25) if nom.begins_with("sourcils") else (poil.darkened(0.06) if nom.begins_with("barbe") else poil)
		pal = [x, Color(str(H.lien)), x, x, x, x]
	elif nom == "cils":
		pal = [poil.darkened(0.62).lerp(Color(0.10, 0.07, 0.06), 0.6)]
	else:
		var h: Dictionary = H.habits.get("Item_Out_Ceinture" if nom == "ceinture_nue" else nom, H.habits.defaut)
		for c in h.couleurs:
			pal.append(Color(str(c)))
		var tt: Array = a.get("teintes", [0, 0])
		var t := 0
		if h.get("teinte", "") == "torse":
			t = int(tt[0])
		elif h.get("teinte", "") == "jambes":
			t = int(tt[1])
		if t > 0:
			pal[0] = Color(str(A.teintures[t].c)).lerp(pal[0], 0.12)
	while pal.size() < 6:
		pal.append(pal[-1])
	for i in n:
		var k := role[i]
		var c: Color = pal[mini(k & 255, 5)]
		var f := ton[i]
		r[i] = Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0), float(k >> 8) / 10.0)
	return r


# ================================================================ dans la scène
## Un squelette habillé de ces formes : ses maillages « corps » et « tete » sont ses enfants.
static func scene(a: Dictionary) -> Skeleton3D:
	if neuf():
		return CorpsUniversel.scene(a)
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
	if f.has("universel"):
		CorpsUniversel.habiller(sk, f)
		return
	var peau := Skin.new()
	for i in _D.os.size():
		var pr := int(_D.parents[i])
		var ou: Vector3 = f.joints[i]
		sk.set_bone_rest(i, Transform3D(Basis(), ou - (f.joints[pr] if pr >= 0 else Vector3.ZERO)))
		sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
		peau.add_bind(i, Transform3D(Basis(), -ou))
	for m in ["corps", "tete"]:
		var mi := sk.get_node(m) as MeshInstance3D
		mi.mesh = f[m]
		mi.skin = peau
		mi.skeleton = NodePath("..")
	sk.set_meta("formes", f)
