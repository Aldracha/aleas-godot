class_name Apparence
extends RefCounted
## Lot 4 — apparence modulaire. L'apparence d'un personnage est un petit CODE de texte, « app_ » suivi de 23 signes :
## il voyage partout où voyageait déjà le nom de la skin (arrivée, sauvegarde, aperçu), et chacun en reconstruit la
## même image en empilant des calques (personnages/calques/*.png) : corps, visage, yeux, sourcils, marques,
## sous-vêtements, vêtements portés, barbe, cheveux.
##   - les GÈNES sont choisis à la création (sexe, peau, yeux, taille…) ou changés chez le barbier (cheveux, barbe) ;
##   - le RESTE est calculé par le serveur : morphologie (alimentation), cheveux gris et calvitie (âge), vêtements portés.
## Réglages : donnees/p14_apparence.json · Notes : docs/apparence.md

const PREFIXE := "app_"
const SIGNES := "0123456789abcdefghijklmnopqrstuvwxyz"
const GENES := ["sexe", "peau", "visage", "yeux", "sourcils", "cheveux", "couleur", "barbe", "marque", "marque2", "taille", "morpho"]
const PLACES := ["tete", "torse", "jambes", "pieds", "ceinture", "dos"]
## gène -> liste de p14_apparence.json où il pioche
const LISTES := {"peau": "peaux", "visage": "visages", "yeux": "yeux", "sourcils": "sourcils", "cheveux": "coiffures",
	"couleur": "couleurs_cheveux", "barbe": "barbes", "marque": "marques", "marque2": "marques", "morpho": "morphologies"}
const LONGUEUR := 4 + 13 + 2 + 6 + 2  # préfixe, gènes (la taille prend deux signes), gris et calvitie, vêtements, teintures
## Ensuite, s'il y en a, les réglages fins (donnees/p25_corps.json) : un signe chacun, de MILIEU - CRANS à MILIEU + CRANS.
const MILIEU := 18
const CRANS := 10

static var _textures := {}            # code (sans taille ni morphologie) -> ImageTexture
static var _pleins := {}              # code -> [la capuche sert, la veste sert] (calques externes)
static var _calques := {}             # « nom|couleur » -> Image


static func est(id: String) -> bool:
	return id.begins_with(PREFIXE) and id.length() >= LONGUEUR and not decoder(id).is_empty()


## Les réglages fins d'une apparence, de -1 à 1 : {clé: valeur}, sans ceux qui sont au milieu.
static func lire_reglages(a: Dictionary) -> Dictionary:
	var r := {}
	var t := str(a.get("reglages", ""))
	var L: Array = Donnees.corps3d.get("reglages", [])
	for i in mini(t.length(), L.size()):
		var v := SIGNES.find(t[i]) - MILIEU
		if v != 0:
			r[L[i].cle] = clampf(float(v) / CRANS, -1.0, 1.0)
	return r


static func ecrire_reglages(r: Dictionary) -> String:
	var t := ""
	for d in Donnees.corps3d.get("reglages", []):
		t += SIGNES[MILIEU + clampi(roundi(float(r.get(d.cle, 0.0)) * CRANS), -CRANS, CRANS)]
	return _propre(t)


## Rien que des signes permis ; la fin, si tout est au milieu, ne s'écrit pas.
static func _propre(t: String) -> String:
	var r := ""
	for i in mini(t.length(), (Donnees.corps3d.get("reglages", []) as Array).size()):
		var v := SIGNES.find(t[i])
		r += SIGNES[clampi(v, MILIEU - CRANS, MILIEU + CRANS)] if v >= 0 else SIGNES[MILIEU]
	return r.rstrip(SIGNES[MILIEU])


static func defaut(sexe := "m") -> Dictionary:
	var f := sexe == "f"
	return {"sexe": sexe, "peau": 1, "visage": 0, "yeux": 0, "sourcils": 1, "cheveux": 4 if f else 1, "couleur": 2, "barbe": 0,
		"marque": 0, "marque2": 0, "taille": int(Donnees.apparence.taille[sexe]), "morpho": 1, "reglages": ""}


static func au_hasard(sexe := "") -> Dictionary:
	var a := defaut(sexe if sexe != "" else ["m", "f"].pick_random())
	for g in ["peau", "visage", "yeux", "cheveux", "couleur"]:
		a[g] = randi() % (Donnees.apparence[LISTES[g]] as Array).size()
	a.sourcils = randi_range(1, (Donnees.apparence.sourcils as Array).size() - 1)
	if a.sexe == "f" and a.cheveux in [0, 1, 9, 10]:
		a.cheveux = [3, 4, 5, 6, 7, 8, 11, 12].pick_random()
	if a.sexe == "m" and randf() < 0.6:
		a.barbe = randi() % (Donnees.apparence.barbes as Array).size()
	if randf() < 0.3:
		a.marque = randi() % (Donnees.apparence.marques as Array).size()
	a.taille = clampi(roundi(randfn(float(a.taille), 8.0)), int(Donnees.apparence.taille.min), int(Donnees.apparence.taille.max))
	var tir := RandomNumberGenerator.new()
	tir.randomize()
	a.reglages = traits_au_hasard(tir, str(a.sexe))
	return a


## Les bâtis proposés pour ce sexe : [{nom, reglages}] (donnees/p25_corps.json).
static func batis(sexe: String) -> Array:
	return (Donnees.corps3d.get("batis", {}) as Dictionary).get(sexe, {}).get("choix", [])


## Des traits différents pour chacun, sans caricature ; l'un des bâtis, au hasard.
static func traits_au_hasard(h: RandomNumberGenerator, sexe := "") -> String:
	var r := {}
	for d in Donnees.corps3d.get("reglages", []):
		r[d.cle] = clampf(h.randfn(0.0, 0.42 if d.groupe == "visage" else 0.3), -0.9, 0.9)
	var l := batis(sexe)
	if not l.is_empty():
		var b: Dictionary = l[absi(hash(ecrire_reglages(r))) % l.size()].reglages      # sans tirer de plus : la suite (habits, teintes) ne change pas
		for k in b:
			r[k] = clampf(float(r.get(k, 0.0)) * 0.7 + float(b[k]), -1.0, 1.0)
	return ecrire_reglages(r)


## Remet dans les bornes ce qu'un client envoie (jamais d'erreur : un gène absurde redevient ordinaire).
static func valider(a: Dictionary) -> Dictionary:
	var r := defaut("f" if str(a.get("sexe", "m")) == "f" else "m")
	for g in LISTES:
		if a.has(g) and typeof(a[g]) in [TYPE_INT, TYPE_FLOAT] and int(a[g]) >= 0 and int(a[g]) < (Donnees.apparence[LISTES[g]] as Array).size():
			r[g] = int(a[g])
	if typeof(a.get("taille")) in [TYPE_INT, TYPE_FLOAT]:
		r.taille = clampi(int(a.taille), int(Donnees.apparence.taille.min), int(Donnees.apparence.taille.max))
	r.reglages = _propre(str(a.get("reglages", "")))
	if r.sexe == "f":
		r.barbe = 0
	if r.marque2 == r.marque:
		r.marque2 = 0
	return r


## etat : {gris 0-3, calvitie 0-3, tenue {emplacement: objet}, teintes [torse, jambes], mesure {torse, jambes : n° de patron}}
## Un vêtement sur mesure s'écrit à la fin : « ~12~0 », le patron du haut puis celui du bas (0 : aucun).
static func encoder(a: Dictionary, etat := {}) -> String:
	var s := PREFIXE + str(a.sexe)
	for g in GENES.slice(1, 10):
		s += SIGNES[int(a[g])]
	var t := int(a.taille) - 100
	s += SIGNES[t / 36] + SIGNES[t % 36] + SIGNES[int(a.morpho)]
	s += SIGNES[int(etat.get("gris", 0))] + SIGNES[int(etat.get("calvitie", 0))]
	var tenue: Dictionary = etat.get("tenue", {})
	for p in PLACES:
		s += SIGNES[maxi(0, (Donnees.apparence.vetements[p] as Array).find(str(tenue.get(p, ""))))]
	var teintes: Array = etat.get("teintes", [0, 0])
	s += SIGNES[int(teintes[0])] + SIGNES[int(teintes[1])] + _propre(str(a.get("reglages", "")))
	var mes: Dictionary = etat.get("mesure", {})
	return s if mes.is_empty() else s + "~%d~%d" % [int(mes.get("torse", 0)), int(mes.get("jambes", 0))]


## Gènes, gris, calvitie et tenue d'un code ; {} s'il est malformé.
static func decoder(id: String) -> Dictionary:
	var mesure := {}
	if id.contains("~"):
		var l := id.split("~")
		if l.size() != 3 or not l[1].is_valid_int() or not l[2].is_valid_int() or id.length() > LONGUEUR + 60:
			return {}
		id = l[0]
		for k in 2:
			if int(l[k + 1]) > 0:
				mesure[["torse", "jambes"][k]] = int(l[k + 1])
	if id.length() < LONGUEUR or id.length() > LONGUEUR + (Donnees.corps3d.get("reglages", []) as Array).size() or not id.begins_with(PREFIXE):
		return {}
	var fins := id.substr(LONGUEUR)
	if fins != _propre(fins):
		return {}
	var c := id.substr(PREFIXE.length(), LONGUEUR - PREFIXE.length())
	if not c[0] in ["m", "f"]:
		return {}
	var n := []
	for i in range(1, c.length()):
		var v := SIGNES.find(c[i])
		if v < 0:
			return {}
		n.append(v)
	var a := {"sexe": c[0]}
	for i in 9:
		a[GENES[i + 1]] = n[i]
	a["taille"] = 100 + n[9] * 36 + n[10]
	a["morpho"] = n[11]
	for g in LISTES:
		if a[g] >= (Donnees.apparence[LISTES[g]] as Array).size():
			return {}
	if a.taille < int(Donnees.apparence.taille.min) or a.taille > int(Donnees.apparence.taille.max) or n[12] > 3 or n[13] > 3:
		return {}
	a["gris"] = n[12]
	a["calvitie"] = n[13]
	a["tenue"] = {}
	for i in PLACES.size():
		var liste: Array = Donnees.apparence.vetements[PLACES[i]]
		if n[14 + i] >= liste.size():
			return {}
		if n[14 + i] > 0:
			a.tenue[PLACES[i]] = liste[n[14 + i]]
	a["teintes"] = [n[20], n[21]]
	if maxi(n[20], n[21]) >= (Donnees.apparence.teintures as Array).size():
		return {}
	a["reglages"] = fins
	if not mesure.is_empty():                              # le patron lui-même, s'il est déjà arrivé
		a["mesure"] = mesure
		a["patrons"] = {}
		for p in mesure:
			var pat: Dictionary = Patrons.connus.get(str(mesure[p]), {})
			if not pat.is_empty() and Patrons.place(str(pat.genre)) == p:
				a.patrons[p] = pat
	return a


## Un PNJ, d'après son rôle (« garde », « bandit », « robot_1 »…) et son nom : le même nom donne toujours la même tête.
## Un code déjà composé, ou une bête, est rendu tel quel.
static func habiller(role: String, nom: String) -> String:
	if role.begins_with("bete_") or est(role):
		return role
	var P: Dictionary = Donnees.apparence.pnj
	var R: Dictionary = P.roles.get(role, P.roles["voyageur"]).duplicate(true)
	R.merge(P.noms.get(nom, {}), true)
	var h := RandomNumberGenerator.new()
	h.seed = hash(nom + "/" + role)
	var D: Dictionary = Donnees.apparence
	var a := defaut(R.get("sexe", "m"))
	a.peau = h.randi_range(0, 5) if h.randf() < 0.88 else h.randi_range(6, 8)
	a.visage = h.randi_range(0, (D.visages as Array).size() - 1)
	a.yeux = h.randi_range(0, 6)
	a.couleur = h.randi_range(0, 7) if a.peau < 5 else h.randi_range(0, 1)
	a.sourcils = h.randi_range(1, 4)
	a.cheveux = [3, 4, 5, 6, 7, 8, 11, 12][h.randi_range(0, 7)] if a.sexe == "f" else [1, 1, 2, 2, 3, 8, 9, 10][h.randi_range(0, 7)]
	a.barbe = [0, 0, 1, 2, 3, 4, 4, 5][h.randi_range(0, 7)] if a.sexe == "m" else 0
	a.marque = h.randi_range(1, 7) if h.randf() < 0.25 else 0
	a.taille = clampi(roundi(h.randfn(float(a.taille), 6.0)), int(D.taille.min), int(D.taille.max))
	a.morpho = 1 if h.randf() < 0.7 else [0, 2][h.randi_range(0, 1)]
	a.reglages = traits_au_hasard(h, str(a.sexe))
	a.merge(R.get("traits", {}), true)
	var tenue := {}
	for p in R.get("tenue", {}):
		var v: Variant = R.tenue[p]
		tenue[p] = v if typeof(v) == TYPE_STRING else v[h.randi_range(0, v.size() - 1)]
	var teintes: Array = R.get("teintes", [[0], [0]])
	return encoder(valider(a), {"gris": int(R.get("gris", 0)), "calvitie": int(R.get("calvitie", 0)), "tenue": tenue,
		"teintes": [teintes[0][h.randi_range(0, teintes[0].size() - 1)], teintes[1][h.randi_range(0, teintes[1].size() - 1)]]})


static func genes(a: Dictionary) -> Dictionary:
	var r := {}
	for g in GENES:
		r[g] = a[g]
	r["reglages"] = str(a.get("reglages", ""))
	return r


# ================================================================ client : l'image
static func texture(id: String) -> Texture2D:
	var a := decoder(id)
	if a.is_empty():
		return null
	var cle := _cle(id)
	if not _textures.has(cle):
		if _textures.size() > 400:
			_textures.clear()
		var img := composer(a)
		var k := img.get_width() / 64
		_pleins[cle] = [not img.get_region(Rect2i(32 * k, 0, 32 * k, 16 * k)).is_invisible(), not img.get_region(Rect2i(16 * k, 32 * k, 24 * k, 16 * k)).is_invisible()]
		_textures[cle] = ImageTexture.create_from_image(img)
	return _textures[cle]


## La taille et la morphologie ne changent pas l'image.
static func _cle(id: String) -> String:
	return id.left(PREFIXE.length() + 10) + id.left(LONGUEUR).substr(PREFIXE.length() + 13)


## [capuche, veste] : les pavés extérieurs vides ne sont pas dessinés (leur bord laisserait un liseré).
static func calques_externes(id: String) -> Array:
	return _pleins.get(_cle(id), [true, true])


static func couleur_cheveux(a: Dictionary) -> Color:
	var c := Color(str(Donnees.apparence.couleurs_cheveux[a.couleur].c))
	var g := int(a.get("gris", 0))
	return c if g == 0 else c.lerp(Color(str(Donnees.apparence.age.gris_couleur)), float(Donnees.apparence.age.gris[g - 1][1]))


static func composer(a: Dictionary) -> Image:
	var tenue: Dictionary = a.get("tenue", {})
	var poil := couleur_cheveux(a)
	var pile: Array[Image] = [
		_calque("corps_%s" % a.sexe, Color(str(Donnees.apparence.peaux[a.peau].c))),
		_calque("traits_%s" % a.sexe), _calque("visage_%d" % a.visage), _calque("yeux"), _calque("iris", Color(str(Donnees.apparence.yeux[a.yeux].c))),
		_calque("regard_%s" % a.sexe),
		_calque("marque_%d" % a.marque), _calque("marque_%d" % a.marque2), _calque("sous_vetements_%s" % a.sexe)]
	for p in ["jambes", "pieds", "torse", "ceinture"]:
		if tenue.has(p):
			var tt: Array = a.get("teintes", [0, 0])
			pile.append(_teindre("vet_%s" % str(tenue[p]).to_lower(), int(tt[0]) if p == "torse" else int(tt[1]) if p == "jambes" else 0))
	pile.append(_calque("sourcils_%d" % a.sourcils, poil))
	pile.append(_calque("barbe_%d" % a.barbe, poil))
	pile.append(_sans(_calque("cheveux_%d" % a.cheveux, poil), _calque("calvitie_%d" % int(a.get("calvitie", 0)))))
	if tenue.has("tete"):
		pile.append(_calque("vet_%s" % str(tenue.tete).to_lower()))
	var cote := 64
	for i in pile:
		if i:
			cote = maxi(cote, i.get_width())
	var res := Image.create_empty(cote, cote, false, Image.FORMAT_RGBA8)
	for i in pile:
		if i == null:
			continue
		if i.get_width() != cote:
			i = i.duplicate()
			i.resize(cote, cote, Image.INTERPOLATE_NEAREST)
		res.blend_rect(i, Rect2i(0, 0, cote, cote), Vector2i.ZERO)
	return res


## Un calque, teinté s'il le faut (il est alors dessiné en gris). null s'il n'existe pas : « cheveux_0 », c'est chauve.
static func _calque(nom: String, teinte := Color.WHITE) -> Image:
	var cle := "%s|%s" % [nom, teinte.to_html(false)]
	if _calques.has(cle):
		return _calques[cle]
	var chemin := "res://personnages/calques/%s.png" % nom
	var img: Image = null
	if ResourceLoader.exists(chemin):
		img = ((load(chemin) as Texture2D).get_image()).duplicate()
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		if teinte != Color.WHITE:
			var d := img.get_data()
			var tr := teinte.r
			var tv := teinte.g
			var tb := teinte.b
			for i in range(0, d.size(), 4):
				if d[i + 3] > 0:
					d[i] = int(d[i] * tr)
					d[i + 1] = int(d[i + 1] * tv)
					d[i + 2] = int(d[i + 2] * tb)
			img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
	_calques[cle] = img
	return img


## Un vêtement passé à la teinture : on garde les plis et la trame, on change la couleur.
static func _teindre(nom: String, teinture: int) -> Image:
	if teinture <= 0:
		return _calque(nom)
	var cle := "%s#%d" % [nom, teinture]
	if not _calques.has(cle):
		var img := _calque(nom)
		if img:
			var c := Color(str(Donnees.apparence.teintures[teinture].c))
			var d := img.get_data()
			for i in range(0, d.size(), 4):
				if d[i + 3] > 0:
					var g := (d[i] * 0.35 + d[i + 1] * 0.5 + d[i + 2] * 0.15) / 168.0
					d[i] = mini(255, int(c.r8 * g))
					d[i + 1] = mini(255, int(c.g8 * g))
					d[i + 2] = mini(255, int(c.b8 * g))
			img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
		_calques[cle] = img
	return _calques[cle]


## Calvitie : là où la gomme est opaque, les cheveux s'effacent.
static func _sans(img: Image, gomme: Image) -> Image:
	if img == null or gomme == null:
		return img
	if gomme.get_width() != img.get_width():
		gomme = gomme.duplicate()
		gomme.resize(img.get_width(), img.get_height(), Image.INTERPOLATE_NEAREST)
	var d := img.get_data()
	var g := gomme.get_data()
	for i in range(3, d.size(), 4):
		if g[i] > 127:
			d[i] = 0
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
