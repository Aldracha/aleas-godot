class_name Patrons
extends RefCounted
## Atelier de couture (1er janvier) : ce qu'est un vêtement sur mesure. Un PATRON est un petit dictionnaire, le même chez le joueur
## et sur le serveur :
##   {genre: haut | jupe | pantalon, nom, auteur, f: {formes}, tissus: [{m, c (teinture), motif: {id, t, rot, c}}], zones: {corps, manches,
##    jupe, jambes, mi, doublure : n° d'étoffe}, bords: {lieu: {g, l, t, motif, n, c}}, orne: [...], embleme: {id, e, h, c}}
## Une teinture est une recette : {garance: 3, guede: 1, m: "alun"}, ou {fil: "or"}.
## Ici : vérifier, teindre, compter ce qu'il faut, juger le résultat. Données : donnees/p32_couture.json. Doc : docs/couture.md

const ZONES := {"haut": ["corps", "manches", "jupe"], "jupe": ["corps", "jupe"], "pantalon": ["jambes"]}
## Les patrons et les motifs reçus, par numéro : chez le joueur, tout ce qu'il a déjà vu ; rempli par EtatClient.
static var connus := {}
static var motifs_perso := {}
## Chez le joueur : comment demander au serveur ce qu'on n'a pas encore, et qui l'attend.
static var demander_patron: Callable
static var _attentes := {}


## Ce patron manque : on le demande, et `ensuite` est appelé quand il arrive.
static func attendre(id: String, ensuite: Callable) -> void:
	if not _attentes.has(id):
		_attentes[id] = []
	(_attentes[id] as Array).append(ensuite)
	if demander_patron.is_valid():
		demander_patron.call(id)


static func recevoir(id: String, p: Dictionary) -> void:
	connus[id] = p
	var l: Array = _attentes.get(id, [])
	_attentes.erase(id)
	for c in l:
		if (c as Callable).is_valid():
			(c as Callable).call()


static func D() -> Dictionary:
	return Donnees.couture


static func place(genre: String) -> String:
	return "torse" if genre == "haut" else "jambes"


static func cles(genre: String) -> Dictionary:
	var r := {}
	for g in D().formes[genre].groupes:
		r.merge(g.cles)
	return r


## Les formes, avec les réglages d'origine pour ce qui n'est pas précisé.
static func forme(p: Dictionary) -> Dictionary:
	var r := {"fronce": 0.0}
	var C := cles(str(p.genre))
	for k in C:
		r[k] = p.get("f", {}).get(k, C[k].defaut)
	return r


static func zone(p: Dictionary, z: String) -> int:
	return clampi(int(p.get("zones", {}).get(z, -1 if z in ["mi", "doublure"] else 0)), -1, (p.tissus as Array).size() - 1)


# ================================================================ vérifier
## Un patron écrit en texte (presse-papiers, réseau, fichier) ; {} s'il est illisible.
static func lire(t: String) -> Dictionary:
	var j := JSON.new()
	return valider(j.data) if t != "" and j.parse(t) == OK else {}


static func _nombre(x: Variant, a: float, b: float, defaut: float) -> float:
	if not typeof(x) in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(x)):
		return defaut
	return clampf(float(x), a, b)


static func _teinture(c: Variant) -> Dictionary:
	if typeof(c) != TYPE_DICTIONARY:
		return {}
	if D().fils.has(c.get("fil", "")):
		return {"fil": str(c.fil)}
	var r := {}
	for k in D().colorants:
		if r.size() >= int(D().reglages.colorants_max):
			break
		var n := roundi(_nombre(c.get(k, 0), 0, float(D().reglages.doses_max), 0))
		if n > 0:
			r[k] = n
	if not r.is_empty():
		r.m = str(c.m) if D().mordants.has(c.get("m", "")) else "aucun"
	return r


static func _teintures(l: Variant, n: int) -> Array:
	var r := []
	for k in n:
		r.append(_teinture(l[k]) if typeof(l) == TYPE_ARRAY and k < l.size() else {})
	return r


## Le motif d'un numéro : fourni avec le jeu, ou ajouté par un joueur (« p: » et son empreinte).
static func motif(id: String) -> Dictionary:
	if D().motifs.has(id):
		return D().motifs[id]
	if id.begins_with("p:") and id.length() == 18 and id.substr(2).is_valid_hex_number():
		return {"nom": str(motifs_perso.get(id, {}).get("nom", "Motif personnel")), "niveau": 10, "couleurs": int(motifs_perso.get(id, {}).get("couleurs", 3)), "taille_m": 0.18}
	return {}


## Remet un patron reçu dans les clous ; {} s'il n'en est pas un. Le résultat est toujours neuf, sans rien de trop.
static func valider(p: Variant) -> Dictionary:
	if typeof(p) != TYPE_DICTIONARY or not ZONES.has(p.get("genre", "")):
		return {}
	var R: Dictionary = D().reglages
	var r := {"genre": str(p.genre), "nom": str(p.get("nom", "")).strip_edges().left(int(R.nom_max)), "f": {}, "tissus": [], "zones": {}, "bords": {}, "orne": []}
	var C := cles(r.genre)
	var f: Variant = p.get("f", {})
	if typeof(f) == TYPE_DICTIONARY:
		for k in C:
			if not f.has(k):
				continue
			if C[k].genre == "liste":
				if (C[k].choix as Array).any(func(c): return c.id == f[k]):
					r.f[k] = str(f[k])
			else:
				r.f[k] = snappedf(_nombre(f[k], C[k].min, C[k].max, C[k].defaut), float(C[k].pas))
	for t in (p.get("tissus", []) if typeof(p.get("tissus")) == TYPE_ARRAY else []):
		if typeof(t) != TYPE_DICTIONARY or not D().matieres.has(t.get("m", "")) or r.tissus.size() >= int(R.tissus_max):
			continue
		var n := {"m": str(t.m), "c": _teinture(t.get("c", {}))}
		var mo: Variant = t.get("motif")
		if typeof(mo) == TYPE_DICTIONARY and not motif(str(mo.get("id", ""))).is_empty():
			n.motif = {"id": str(mo.id), "t": snappedf(_nombre(mo.get("t"), 0.3, 3.0, 1.0), 0.05), "rot": roundi(_nombre(mo.get("rot"), 0, 180, 0)), "c": _teintures(mo.get("c", []), int(motif(str(mo.id)).couleurs))}
		r.tissus.append(n)
	if r.tissus.is_empty():
		r.tissus.append({"m": "toile", "c": {}})
	var z: Variant = p.get("zones", {})
	if typeof(z) == TYPE_DICTIONARY:
		for k in ZONES[r.genre] + ["mi", "doublure"]:
			if z.has(k):
				var n := roundi(_nombre(z[k], -1, r.tissus.size() - 1, 0))
				if n >= 0 or k in ["mi", "doublure"]:
					r.zones[k] = n
	var b: Variant = p.get("bords", {})
	if typeof(b) == TYPE_DICTIONARY:
		for lieu in D().lieux[r.genre]:
			var e: Variant = b.get(lieu)
			if typeof(e) != TYPE_DICTIONARY or not D().bords.has(e.get("g", "")) or str(e.g) == "aucun":
				continue
			var B: Dictionary = D().bords[e.g]
			if B.has("ou") and not lieu in B.ou:
				continue
			var n := {"g": str(e.g), "l": snappedf(_nombre(e.get("l"), 0, 1, 0.4), 0.01), "t": roundi(_nombre(e.get("t"), 0, r.tissus.size() - 1, 0))}
			if e.g == "galon":
				n.motif = str(e.motif) if D().galons.has(e.get("motif", "")) else "uni"
				n.c = _teintures(e.get("c", []), int(D().galons[n.motif].couleurs))
			elif e.g == "dentelle":
				n.n = roundi(_nombre(e.get("n"), 1, (D().dentelles as Array).size(), 1))
				n.c = _teintures(e.get("c", []), 1)
			r.bords[lieu] = n
	var pts := 0
	for o in (p.get("orne", []) if typeof(p.get("orne")) == TYPE_ARRAY else []):
		if typeof(o) != TYPE_DICTIONARY or not D().ornements.has(o.get("o", "")) or r.orne.size() >= int(R.orne_points_max):
			continue
		var O: Dictionary = D().ornements[o.o]
		var n := {"o": str(o.o), "e": snappedf(_nombre(o.get("e"), 0.5, 2.5, 1.0), 0.05)}
		if typeof(O.get("couleurs")) == TYPE_STRING:
			n.c = _teinture(o.get("c", {}))
		else:
			n.c = roundi(_nombre(o.get("c"), 0, (O.couleurs as Array).size() - 1, 0))
		if o.has("bord") and D().lieux[r.genre].has(o.bord):
			n.bord = str(o.bord)
			n.pas = snappedf(_nombre(o.get("pas"), 0.012, 0.25, 0.04), 0.002)
		elif (ZONES[r.genre] as Array).has(o.get("z", "")):
			n.z = str(o.z)
			if o.has("ligne"):
				n.ligne = roundi(_nombre(o.ligne, 2, 30, 6))
				n.a = snappedf(_nombre(o.get("a"), -PI, PI, 0.0), 0.01)
			else:
				n.a = snappedf(_nombre(o.get("a"), -PI, PI, 0.0), 0.01)
				n.h = snappedf(_nombre(o.get("h"), 0, 1, 0.5), 0.005)
				n.k = -1 if _nombre(o.get("k"), -1, 1, 1) < 0.0 else 1
				n.r = roundi(_nombre(o.get("r"), -180, 180, 0))
		else:
			continue
		pts += combien(r, n)
		if pts > int(R.orne_points_max):
			break
		r.orne.append(n)
	var em: Variant = p.get("embleme")
	if r.genre == "haut" and typeof(em) == TYPE_DICTIONARY and D().emblemes.has(em.get("id", "")):
		r.embleme = {"id": str(em.id), "e": snappedf(_nombre(em.get("e"), 0.05, 0.32, 0.16), 0.01), "h": snappedf(_nombre(em.get("h"), 0.1, 0.9, 0.45), 0.01), "c": _teintures(em.get("c", []), 3)}
	if p.has("auteur"):
		r.auteur = str(p.auteur).left(40)
	return r


# ================================================================ teindre
static func _k(c: Dictionary) -> Vector3:                # ce qu'une dose absorbe de rouge, de vert, de bleu
	var l := Color(str(c.plein)).srgb_to_linear()
	return Vector3(-log(maxf(l.r, 0.004) / 0.86), -log(maxf(l.g, 0.004) / 0.86), -log(maxf(l.b, 0.004) / 0.86)) / 5.0


## La couleur d'une étoffe (ou d'un fil) après teinture. Les colorants se mélangent comme de vraies teintures : chacun absorbe sa part
## de lumière, et l'étoffe garde le reste. Bleu et jaune font donc du vert, pas du gris.
static func couleur(matiere: String, c: Dictionary) -> Color:
	if c.has("fil") and D().fils.has(c.fil):
		return Color(str(D().fils[c.fil].couleur))
	var M: Dictionary = D().matieres.get(matiere, D().matieres.lin)
	var l := Color(str(M.couleur)).srgb_to_linear()
	var mo: Dictionary = D().mordants.get(str(c.get("m", "aucun")), D().mordants.aucun)
	var s := Vector3.ZERO
	var doses := 0.0
	for k in c:
		if not D().colorants.has(k):
			continue
		var d := float(c[k])
		var C: Dictionary = D().colorants[k]
		var f := float(mo.force)
		if C.get("sans_mordant", false):
			f = maxf(f, 0.95)
		if k == "galle":
			f *= float(mo.get("galle", 1.0))
		s += _k(C) * d * f * float(M.affinite)
		doses += d
	var g: Array = mo.get("gris", [0, 0, 0])
	s += Vector3(g[0], g[1], g[2]) * doses * float(M.affinite)
	return Color(maxf(l.r * exp(-s.x), 0.006), maxf(l.g * exp(-s.y), 0.006), maxf(l.b * exp(-s.z), 0.006)).clamp().linear_to_srgb()


## « Garance 3, guède 1 · alun »
static func lire_teinture(c: Dictionary) -> String:
	if c.has("fil"):
		return str(D().fils[c.fil].nom)
	var l := []
	for k in c:
		if k != "m":
			l.append("%s %d" % [str(D().colorants[k].nom).to_lower(), int(c[k])])
	return "sans teinture" if l.is_empty() else ", ".join(l) + ("" if str(c.m) == "aucun" else " · " + str(D().mordants[c.m].nom).to_lower())


# ================================================================ mesurer, compter
## Surfaces (m²), zone par zone. Une taille ordinaire pour tout le monde : le tailleur ne facture pas les centimètres.
static func surfaces(p: Dictionary) -> Dictionary:
	var F := forme(p)
	var tombe := func(l: float, tour: float) -> float:
		return l * (tour + PI * l * 0.62 * float(F.evase) + 0.035 * float(F.plis) * (0.3 + float(F.creux))) * (1.0 + 0.3 * float(F.traine))
	match str(p.genre):
		"haut":
			var bras := 0.56 * float(F.m_long)
			return {"corps": 0.62 * (1.0 + 0.3 * float(F.ampleur)), "manches": 2.0 * bras * (0.34 + 0.55 * float(F.m_ampl) * (1.0 if str(F.manche) != "droite" else 0.5)), "jupe": tombe.call(0.97 * float(F.long), 0.92)}
		"jupe":
			return {"corps": 0.12, "jupe": tombe.call(0.10 + 0.87 * float(F.long), 0.88)}
	return {"jambes": 0.34 + 2.0 * 0.80 * float(F.long) * (0.46 + 0.5 * float(F.p_ampl) * (0.0 if str(F.coupe) == "ajuste" else 1.0))}


## Longueur de chaque bord (m).
static func longueurs(p: Dictionary) -> Dictionary:
	var F := forme(p)
	match str(p.genre):
		"haut":
			return {"encolure": 0.42 + 0.45 * float(F.prof) + 0.3 * float(F.larg), "poignet": (0.0 if float(F.m_long) < 0.02 else 0.40 + 1.5 * float(F.m_ampl) * (1.0 if str(F.manche) == "evasee" else 0.15)) if float(F.m_long) >= 0.02 else 0.9,
				"taille": 0.86, "ourlet": 0.92 + TAU * 0.62 * float(F.evase) * 0.97 * float(F.long) + 0.03 * float(F.plis)}
		"jupe":
			return {"ceinture": 0.82, "ourlet": 0.95 + TAU * 0.62 * float(F.evase) * (0.10 + 0.87 * float(F.long)) + 0.03 * float(F.plis)}
	return {"ceinture": 0.82, "cheville": 0.56 + 0.6 * float(F.p_ampl)}


## Combien d'ornements pose cette ligne.
static func combien(p: Dictionary, o: Dictionary) -> int:
	if o.has("bord"):
		return maxi(2, roundi(float(longueurs(p)[o.bord]) / float(o.pas)))
	return int(o.get("ligne", 1))


static func points_orne(p: Dictionary) -> int:
	var n := 0
	for o in p.get("orne", []):
		n += combien(p, o)
	return n


## Ce que prend chaque étoffe, en m² : [m² de l'étoffe 0, 1, 2]
static func par_tissu(p: Dictionary) -> Array:
	var r := []
	r.resize((p.tissus as Array).size())
	r.fill(0.0)
	var S := surfaces(p)
	var mi := zone(p, "mi")
	for z in S:
		var t := maxi(0, zone(p, z))
		if mi >= 0:
			r[t] += S[z] * 0.5
			r[mi] += S[z] * 0.5
		else:
			r[t] += S[z]
	if zone(p, "doublure") >= 0:
		r[zone(p, "doublure")] += float(S.get("corps", 0.0)) * 0.8 + float(S.get("jupe", 0.0)) * 0.9 + float(S.get("jambes", 0.0)) * 0.8
	var L := longueurs(p)
	for b in p.get("bords", {}):
		var e: Dictionary = p.bords[b]
		if str(e.g) in ["volant", "col", "franges", "galon"]:
			var l: Array = D().bords[e.g].larg
			r[int(e.t)] += float(L[b]) * lerpf(l[0], l[1], float(e.l)) * (2.2 if e.g == "volant" else 1.2)
	return r


static func _ajouter(r: Dictionary, objet: String, n: float) -> void:
	if objet != "" and n > 0.0:
		r[objet] = float(r.get(objet, 0.0)) + n


## Un bain de teinture : autant de chaque colorant que la teinte a de doses, et un mordant (demande de Cédric, 2 janvier : cinq guèdes
## dans la teinte, cinq guèdes à fournir). La même teinte, reprise ailleurs sur le vêtement, sort du même bain.
static func _bain(r: Dictionary, bains: Dictionary, c: Dictionary, m2: float) -> void:
	if c.has("fil"):
		_ajouter(r, str(D().fils[c.fil].objet), m2 * 4.0)
		return
	var l := []
	for q in c:
		if D().colorants.has(q) and int(c[q]) > 0:
			l.append("%s%d" % [q, int(c[q])])
	if l.is_empty():
		return
	l.sort()
	var cle := str(c.get("m", "aucun")) + "|" + "|".join(l)
	if bains.has(cle):
		return
	bains[cle] = true
	for q in c:
		if D().colorants.has(q):
			_ajouter(r, str(D().colorants[q].objet), float(c[q]))
	_ajouter(r, str(D().mordants[c.m].get("objet", "")), 1.0)


## Tout ce qu'il faut : {objet: nombre}
static func cout(p: Dictionary) -> Dictionary:
	var r := {}
	var R: Dictionary = D().reglages
	var A := par_tissu(p)
	var bains := {}
	for i in A.size():
		if A[i] <= 0.0:
			continue
		var t: Dictionary = p.tissus[i]
		_ajouter(r, str(D().matieres[t.m].objet), A[i] / float(R.m2_par_coupon))
		_bain(r, bains, t.c, A[i])
		if t.has("motif"):
			for c in t.motif.c:
				_bain(r, bains, c, A[i] * 0.25)
	var L := longueurs(p)
	for b in p.get("bords", {}):
		var e: Dictionary = p.bords[b]
		var B: Dictionary = D().bords[e.g]
		_ajouter(r, str(B.get("objet", "")), float(L[b]) * float(B.get("par_m", 0)) * (0.5 + float(e.l)))
		for c in e.get("c", []):
			_bain(r, bains, c, float(L[b]) * lerpf(B.larg[0], B.larg[1], float(e.l)) * 0.5)
	for o in p.get("orne", []):
		var O: Dictionary = D().ornements[o.o]
		_ajouter(r, str(O.objet), combien(p, o) * (0.25 if typeof(O.couleurs) == TYPE_STRING else 1.0))
		if typeof(O.couleurs) == TYPE_STRING:
			_bain(r, bains, o.c, combien(p, o) * 0.02)
	if p.has("embleme"):
		for c in p.embleme.c:
			_bain(r, bains, c, 0.05)
	_ajouter(r, "Item_Res_Corde", 1.0)                    # le fil à coudre
	for k in r:
		r[k] = maxi(1, ceili(float(r[k]) - 0.05))
	return r


# ================================================================ ce qu'il faut savoir faire
## Tout ce qui demande du métier dans ce patron : [[niveau, quoi]…], du plus dur au plus simple.
static func exigences(p: Dictionary) -> Array:
	var r := []
	var demander := func(n: Variant, quoi: String) -> void:
		if float(n) > 0.0:
			r.append([float(n), quoi])
	var C := cles(str(p.genre))
	for k in p.get("f", {}):
		if C[k].genre == "liste":
			for c in C[k].choix:
				if c.id == p.f[k]:
					demander.call(c.niveau, str(C[k].nom) + " : " + str(c.nom).to_lower())
		elif C[k].has("niveau") and absf(float(p.f[k]) - float(C[k].defaut)) > 0.001:
			demander.call(C[k].niveau, str(C[k].nom).to_lower())
	var A := par_tissu(p)
	var teint := func(c: Dictionary) -> void:
		if c.has("fil"):
			demander.call(D().fils[c.fil].niveau, str(D().fils[c.fil].nom).to_lower())
			return
		for k in c:
			if k != "m":
				demander.call(D().colorants[k].get("niveau", 0), str(D().colorants[k].nom).to_lower())
		demander.call(D().mordants[c.get("m", "aucun")].get("niveau", 0), str(D().mordants[c.get("m", "aucun")].nom).to_lower())
		if c.size() > 3:
			demander.call(10, "mélange de trois colorants")
	for i in A.size():
		if A[i] <= 0.0:
			continue
		var t: Dictionary = p.tissus[i]
		demander.call(D().matieres[t.m].niveau, str(D().matieres[t.m].nom).to_lower())
		teint.call(t.c)
		if t.has("motif"):
			demander.call(motif(str(t.motif.id)).niveau, "motif « %s »" % motif(str(t.motif.id)).nom)
			for c in t.motif.c:
				teint.call(c)
	if zone(p, "mi") >= 0:
		demander.call(10, "vêtement mi-parti")
	if zone(p, "doublure") >= 0:
		demander.call(15, "doublure")
	for b in p.get("bords", {}):
		var e: Dictionary = p.bords[b]
		demander.call(D().bords[e.g].niveau, str(D().bords[e.g].nom).to_lower())
		if e.has("motif"):
			demander.call(D().galons[e.motif].niveau, "galon « %s »" % D().galons[e.motif].nom)
		for c in e.get("c", []):
			teint.call(c)
	for o in p.get("orne", []):
		demander.call(D().ornements[o.o].niveau, str(D().ornements[o.o].nom).to_lower())
	if p.has("embleme"):
		demander.call(D().emblemes[p.embleme.id].niveau, "emblème « %s »" % D().emblemes[p.embleme.id].nom)
		for c in p.embleme.c:
			teint.call(c)
	r.sort_custom(func(a, b): return a[0] > b[0])
	return r


static func rang(niveau: float) -> int:
	var r := 0
	for i in (D().niveaux as Array).size():
		if niveau >= float(D().niveaux[i].a):
			r = i
	return r


static func refus(p: Dictionary, niveau: float) -> String:
	var e := exigences(p)
	if not e.is_empty() and niveau < e[0][0]:
		return "%s : il faut %d en Ouvrage Textile, tu as %d." % [str(e[0][1]).capitalize() if str(e[0][1]).length() < 3 else str(e[0][1])[0].to_upper() + str(e[0][1]).substr(1), int(e[0][0]), int(niveau)]
	var lignes := (p.get("orne", []) as Array).size()
	var maxi_: int = int(D().reglages.orne_max[rang(niveau)])
	if lignes > maxi_:
		return "%d ornements ou lignes d'ornements : ton métier en permet %d (%s)." % [lignes, maxi_, str(D().niveaux[rang(niveau)].nom).to_lower()]
	return ""


# ================================================================ ce que ça vaut
const QUALITES := {"grossiere": 0.7, "correcte": 1.0, "bonne": 1.15, "belle": 1.3, "exceptionnelle": 1.5}


## {chaleur, durabilite, poids, prestance (0-100), titre}
static func notes(p: Dictionary, qualite := "") -> Dictionary:
	var A := par_tissu(p)
	var total := 0.0
	var chaud := 0.0
	var solide := 0.0
	var poids := 0.0
	var riche := 0.0
	var teinte := 0.0
	for i in A.size():
		var a: float = A[i]
		if a <= 0.0:
			continue
		var t: Dictionary = p.tissus[i]
		var M: Dictionary = D().matieres[t.m]
		total += a
		chaud += a * float(M.chaleur)
		solide += a * float(M.solidite)
		poids += a * float(M.poids)
		var c := couleur(str(t.m), t.c)
		riche += a * (float(M.prestance) + (float(motif(str(t.motif.id)).niveau) * 0.22 + 3.0 if t.has("motif") else 0.0))
		teinte += a * (c.s * 7.0 if not t.c.is_empty() else 0.0)
	total = maxf(total, 0.05)
	var F := forme(p)
	var ep := float(F.epaisseur)
	var x := riche / total + teinte / total
	for b in p.get("bords", {}):
		var e: Dictionary = p.bords[b]
		x += float(D().bords[e.g].prestance) * (0.5 + 0.6 * float(e.l)) + (float(D().galons[e.motif].niveau) * 0.08 if e.has("motif") else 0.0)
		for c in e.get("c", []):
			x += 2.0 if c.has("fil") else 0.0
	var orn := 0.0
	for o in p.get("orne", []):
		orn += float(D().ornements[o.o].prestance) * combien(p, o) * lerpf(0.8, 1.2, (float(o.e) - 0.5) / 2.0)
	x += 4.2 * sqrt(orn)
	if p.has("embleme"):
		x += 5.0
	var coupe := 0.0
	for e in exigences(p):
		coupe += float(e[0]) * 0.035
	x += minf(coupe, 12.0) + minf(float(surfaces(p).values().reduce(func(a, b): return a + b, 0.0)) * 1.6, 8.0)
	var q := float(QUALITES.get(qualite, 1.0))
	x = 100.0 * (1.0 - exp(-x * (0.6 + 0.4 * q) / 62.0))    # de plus en plus dur à monter
	var titre := ""
	for l in D().prestances:
		if x >= float(l[0]):
			titre = str(l[1])
	return {"chaleur": snappedf(chaud / total * sqrt(total) * 1.5 + ep * 2.5, 0.5), "durabilite": roundi(300.0 * solide / total * (1.0 + 0.4 * ep)), "poids": snappedf(poids * (1.0 + ep), 0.1), "prestance": roundi(x), "titre": titre, "m2": total}


## Le nom qu'on lit dans le sac si le couturier n'en donne pas.
static func nom(p: Dictionary) -> String:
	if str(p.get("nom", "")) != "":
		return str(p.nom)
	var F := forme(p)
	if p.genre == "haut":
		return "Robe" if float(F.long) > 0.7 else "Cotte" if float(F.long) > 0.38 else "Tunique"
	return "Jupe" if p.genre == "jupe" else "Pantalon"


static func empreinte(p: Dictionary) -> String:
	return JSON.stringify(p).md5_text()
