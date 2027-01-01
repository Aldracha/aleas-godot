class_name Clips
extends RefCounted
## Les animations de Quaternius (Universal Animation Library, CC0) sur le corps universel. Elles prennent la place des poses du
## jeu (Poses) là où elles existent : repos, marche, course, danse, hache… ; le reste garde nos poses, et l'on passe de l'une à
## l'autre en fondu. Fichier : personnages/corps_universel/gestes.gz (outils/corps_universel/animations.py).

const FICHIER := "res://personnages/corps_universel/gestes.gz"
const BRAS := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]
const BRAS_GAUCHE := ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l"]
## Foulées (m par cycle, corps de 1,8 m) : au pas, au trot.
const PAS := 1.30
const TROT := 5.5
const CADENCE := 1.15                  # cycles par seconde, au plus, avant d'allonger le pas

static var actif := true
static var _lu := false
static var os := PackedStringArray()   # les os animés (sans les doigts)
static var L := {}                     # nom -> {n, duree, boucle, q: [Quaternion] rangés image par image, h}
static var _masques := {}


static func disponible() -> bool:
	_lire()
	return actif and not L.is_empty()


static func _lire() -> void:
	if _lu:
		return
	_lu = true
	if not FileAccess.file_exists(FICHIER):
		return
	var z := FileAccess.get_file_as_bytes(FICHIER)
	var brut := z.slice(4).decompress(z.decode_u32(0), FileAccess.COMPRESSION_GZIP)
	var n := brut.decode_u32(0)
	var E: Dictionary = JSON.parse_string(brut.slice(4, 4 + n).get_string_from_utf8())
	var b := brut.slice(4 + n)
	var garder := []
	for i in E.os.size():
		var nom := str(E.os[i])
		if not ["index", "middle", "ring", "pinky", "thumb"].any(func(x): return nom.begins_with(x)):
			garder.append(i)
			os.append(nom)
	var tous: int = E.os.size()
	for nom in E.clips:
		var c: Dictionary = E.clips[nom]
		var q: Array[Quaternion] = []
		q.resize(int(c.n) * garder.size())
		var o := int(c.q)
		for t in int(c.n):
			for k in garder.size():
				var a: int = o + (t * tous + int(garder[k])) * 8
				q[t * garder.size() + k] = Quaternion(b.decode_s16(a) / 32767.0, b.decode_s16(a + 2) / 32767.0, b.decode_s16(a + 4) / 32767.0, b.decode_s16(a + 6) / 32767.0).normalized()
		var h := PackedVector3Array()
		for v in c.h:
			h.append(Vector3(v[0], v[1], v[2]))
		L[nom] = {"n": int(c.n), "duree": float(c.duree), "boucle": bool(c.boucle), "q": q, "h": h}
	_masques["bras"] = _masque(BRAS)
	_masques["bras_g"] = _masque(BRAS_GAUCHE)


static func _masque(noms: Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	for n in noms:
		r.append(os.find(n))
	return r


# ================================================================ quelle animation pour quel état
## Cycles par seconde et part de trot, à cette vitesse (m/s) ; `taille` : 1 pour un corps de 1,8 m.
static func allure(vitesse: float, taille := 1.0) -> Vector2:
	var v := vitesse / maxf(taille, 0.1)
	var cadence := clampf(v / PAS, 0.35, CADENCE)
	var trot := clampf((v / cadence - PAS) / (TROT - PAS), 0.0, 1.0)
	if trot >= 1.0:
		cadence = v / TROT
	return Vector2(cadence, trot)


static func _boucle(t: float, nom: String) -> float:
	return fposmod(t / float(L[nom].duree), 1.0)


## Ce qu'il faut jouer : [[nom, moment de 0 à 1, poids, masque]], ou rien si le jeu garde ses propres poses.
##  phase : cycle de la marche (Personnage) ; t : horloge ; tg : temps depuis le début du geste.
static func plan(p: Personnage, e: int, t: float, tg: float) -> Array:
	var r := []
	var part := p._phase / TAU - 0.25
	match e:
		Personnage.ETAT_REPOS:
			if p.haut == 1:
				r = [["bras_croises", _boucle(t, "bras_croises"), 1.0, ""]]
			elif p.haut == 0:
				var parle := p._bulle_t > 0.0
				r = [["parle", _boucle(t, "parle"), 1.0, ""]] if parle else [["repos", _boucle(t, "repos"), 1.0, ""]]
		Personnage.ETAT_BRAS_CROISES:
			r = [["bras_croises", _boucle(t, "bras_croises"), 1.0, ""]]
		Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE:
			if p.haut != 2:
				var trot := p._trot
				r = [["marche", fposmod(part, 1.0), 1.0, ""]]
				if trot > 0.01:
					r.append(["trot", fposmod(part, 1.0), trot, ""])
				if p.haut == 1:
					r.append(["bras_croises", _boucle(t, "bras_croises"), 1.0, "bras"])
		Personnage.ETAT_FUITE:
			r = [["trot", fposmod(part, 1.0), 1.0, ""], ["course", fposmod(part - 0.125, 1.0), 0.75, ""]]
		Personnage.ETAT_ASSIS:
			if p.siege and p.haut == 0:
				r = [["assis", _boucle(t, "assis"), 1.0, ""]]
		Personnage.ETAT_DANSE:
			r = [["danse", _boucle(t, "danse"), 1.0, ""]]
		Personnage.ETAT_NAGE:
			r = [["nage", _boucle(t, "nage"), 1.0, ""]]
		Personnage.ETAT_SAUT:
			r = [["saut", _boucle(t, "saut"), 1.0, ""]]
		_:
			if Gestes.est_geste(e):
				r = _geste(p, Gestes.nom(e), tg)
	if r.is_empty():
		return r
	if p._torche and not Gestes.est_geste(e) and e in [Personnage.ETAT_REPOS, Personnage.ETAT_MARCHE, Personnage.ETAT_COURSE, Personnage.ETAT_FUITE, Personnage.ETAT_BRAS_CROISES]:
		r.append(["torche", _boucle(t, "torche"), 1.0, "bras_g"])
	return r


static func _geste(p: Personnage, geste: String, tg: float) -> Array:
	match geste:
		"hache":                       # le fer touche le bois quand on l'entend (Sons.GESTES : à 0,70 s, toutes les 0,9 s)
			return [["hache", fposmod((tg - 0.70) / 0.9 + 0.27, 1.0), 1.0, ""]]
		"crochete":                    # un genou à terre, devant la serrure
			return [["repare", _boucle(tg * 0.6, "repare"), 1.0, ""]]
		"frappe":
			if p.objet_tenu.get_slice("/", 0) == "":
				return [["frappe", clampf(0.10 + tg * 1.0, 0.0, 0.95), 1.0, ""]]
			return [["epee", clampf(0.30 + tg * 0.72, 0.0, 0.98), 1.0, ""]]
	return []


# ================================================================ lire une pose
## Rotations (dans l'ordre de `os`) et déplacement des hanches (en part de leur hauteur) d'un mélange d'animations.
static func lire(plan_: Array, q: Array[Quaternion]) -> Vector3:
	var nb := os.size()
	var h := Vector3.ZERO
	var premier := true
	for x in plan_:
		var c: Dictionary = L[x[0]]
		var f: float = x[1] * (c.n - 1)
		var i := mini(int(f), c.n - 2)
		var k := f - i
		var src: Array[Quaternion] = c.q
		var a := i * nb
		var poids: float = x[2]
		if x[3] != "":
			for b in _masques[x[3]]:
				q[b] = q[b].slerp(src[a + b].slerp(src[a + nb + b], k), poids)
			continue
		var hc := (c.h[i] as Vector3).lerp(c.h[i + 1], k)
		if premier:
			for b in nb:
				q[b] = src[a + b].slerp(src[a + nb + b], k)
			h = hc
		else:
			for b in nb:
				q[b] = q[b].slerp(src[a + b].slerp(src[a + nb + b], k), poids)
			h = h.lerp(hc, poids)
		premier = false
	return h
