class_name Serrures
extends RefCounted
## Le crochetage (1er janvier). Une serrure à chevilles : des chevilles tombent dans le pêne et le bloquent ; la clé les lève toutes à
## la bonne hauteur. Le crochet les lève une à une pendant qu'on tire sur le pêne (la tension). Sous la tension, une seule cheville
## se coince à la fois, toujours dans le même ordre pour une même serrure : il faut la trouver (elle résiste), puis la monter
## doucement jusqu'au déclic. Trop haut : elle se coince, et il faut relâcher. Trop brusque : le crochet plie, puis casse. Tout
## s'entend.
##
## Le même calcul tourne chez le joueur (sans délai) et sur le serveur, qui refait chaque pas avec les mêmes gestes et décide seul :
## rien que des additions, des produits et des comparaisons, pour tomber sur le même résultat partout.
## Données : donnees/p31_serrures.json. Serveur : scripts/serveur/p31_crochetage.gd. Écran : scripts/client/crochetage.gd

const TPS := 30
const REPOS := 0.14                 # hauteur du crochet où il touche le bas des chevilles au repos
const DEMI := 0.34                  # demi-largeur d'une cheville (1 = d'une cheville à l'autre)
const LIBRE := 0
const PRISE := 1                    # levée à la bonne hauteur, le pêne la tient
const COINCEE := 2                  # trop haut
const GORGE := 3                    # arrêtée sur sa gorge : faux déclic


static func D() -> Dictionary:
	return Donnees.serrures


static func niveau(n: int) -> Dictionary:
	return D().niveaux[clampi(n, 0, D().niveaux.size() - 1)]


static func de_l_objet(objet: String) -> int:
	return int(D().serrures.get(objet, 0))


# ================================================================ la serrure
## Un tirage entier, le même partout.
class Hasard:
	var g: int

	func _init(graine: int) -> void:
		g = (graine * 48271 + 11) % 2147483647
		if g <= 0:
			g += 2147483646
		for k in 5:
			tirer(10)

	func tirer(n: int) -> int:
		g = (g * 48271) % 2147483647
		return (g >> 7) % n


## Ce que valent l'adresse et le talent devant cette serrure : {marge, bruit, indice}.
static func maitrise(n: int, maraudage: float, dexterite: float, perception: float) -> Dictionary:
	var M: Dictionary = D().maitrise
	var manque := maxf(0.0, float(niveau(n).maraudage) - maraudage)
	return {
		"marge": maxf(float(M.marge_min), 1.0 + maraudage * float(M.marge_par_niveau) + (dexterite - 3.0) * float(M.marge_par_dexterite) - manque * float(M.marge_manque)),
		"bruit": maxf(float(M.bruit_min), 1.0 + maraudage * float(M.bruit_par_niveau) + (dexterite - 3.0) * float(M.bruit_par_dexterite)),
		"indice": clampf(0.25 + maraudage * float(M.indice_par_niveau) + (perception - 3.0) * float(M.indice_par_perception), 0.0, 1.0),
	}


## La serrure de numéro `graine` : toujours la même. m : maitrise() ; crochet : une entrée de « crochets ».
static func creer(graine: int, n: int, m: Dictionary, crochet: Dictionary) -> Dictionary:
	var N := niveau(n)
	var h := Hasard.new(graine)
	var k := int(N.chevilles)
	var ordre := range(k)
	for i in range(k - 1, 0, -1):
		var x := h.tirer(i + 1)
		var t: int = ordre[i]
		ordre[i] = ordre[x]
		ordre[x] = t
	var hauteurs := []
	var genres := []
	var gorges := []
	for i in k:
		hauteurs.append(0.34 + h.tirer(48) * 0.01)
		genres.append("")
		gorges.append(0.0)
	var reste := range(k)
	for quoi in [["lourde", int(N.lourdes)], ["ressort", int(N.ressorts)], ["gorge", int(N.gorges)]]:
		for z in quoi[1]:
			if reste.is_empty():
				break
			var i: int = reste[h.tirer(reste.size())]
			reste.erase(i)
			genres[i] = quoi[0]
			if quoi[0] == "gorge":
				hauteurs[i] = maxf(float(hauteurs[i]), 0.55)
				gorges[i] = float(hauteurs[i]) - 0.17 - h.tirer(8) * 0.01
	# à partir d'un certain point, la serrure de maître demande une autre tension
	var tensions := []
	for i in k:
		var d := 0
		if int(N.derive) > 0 and i >= 2:
			d = h.tirer(3) - 1
		var mini_ := 2 if int(N.gorges) > 0 else 1                   # il faut pouvoir relâcher d'un cran sans tout perdre
		tensions.append([clampi(int(N.tension[0]) + d, mini_, 5), clampi(int(N.tension[1]) + d, mini_, 5)])
	return {"n": n, "k": k, "ordre": ordre, "h": hauteurs, "genres": genres, "gorges": gorges, "tensions": tensions,
		"marge": float(N.marge) * float(m.marge), "depasse": float(N.depasse) * float(m.marge), "bruit": float(N.bruit) * float(m.bruit) * float(crochet.get("bruit", 1.0)),
		"solide": float(crochet.get("solide", 0.9)), "fige": int(N.fige)}


static func depart(L: Dictionary) -> Dictionary:
	var h := []
	var p := []
	for i in L.k:
		h.append(0.0)
		p.append(LIBRE)
	return {"x": -0.9, "y": 0.0, "h": h, "p": p, "t": 0, "force": 0.0, "fatigue": 0.0, "fige": 0, "touche": -1, "prises": 0, "pas": 0, "fini": "", "detente": 0, "faux_t": 0, "contact": false}


## La cheville que le pêne coince en ce moment, ou -1.
static func coincee(L: Dictionary, E: Dictionary) -> int:
	if int(E.t) >= 1:
		for i in L.k:
			if E.p[i] == GORGE:
				return i                          # elle tient par sa gorge, même quand on relâche un peu
	if int(E.t) < int(L.tensions[mini(int(E.prises), int(L.k) - 1)][0]):
		return -1
	for i in L.ordre:
		if E.p[i] == COINCEE:
			return -1                             # rien d'autre ne bouge tant qu'une cheville est coincée trop haut
		if E.p[i] != PRISE:
			return i
	return -1


## Trop de tension : tout accroche, on force davantage.
static func trop_tendu(L: Dictionary, E: Dictionary) -> bool:
	return int(E.t) > int(L.tensions[mini(int(E.prises), int(L.k) - 1)][1])


# ================================================================ un pas (1/30 s)
## x, y : où la main pousse le crochet (x en chevilles, y de 0 à 1) ; t : la tension, de 0 à 5.
## Rend ce qui s'est passé : [[nom, cheville, rayon en mètres]…]. E.fini : « ouverte » ou « cassé ».
static func pas(L: Dictionary, E: Dictionary, x: float, y: float, t: int) -> Array:
	var ev := []
	if E.fini != "":
		return ev
	E.pas += 1
	_tension(L, E, clampi(t, 0, 5), ev)
	# ------------------------------ le crochet va vers la main, pas plus vite qu'elle ne peut
	var bas := clampf(y, 0.0, 1.0)
	var vise := clampf(x, -1.0, float(L.k) - 0.5)
	var nx: float = E.x + clampf(vise - float(E.x), -0.34, 0.34)
	nx = _sans_traverser(L, E, nx, ev)
	E.x = nx
	var i := _sous(L, nx)
	if i != int(E.touche):
		E.touche = i
		E.contact = false
	var coin := coincee(L, E)
	var ecart: float = bas - float(E.y)
	if int(E.fige) > 0:
		E.fige -= 1
	var monte := 0.0
	var resiste := false
	if ecart <= 0.0:
		monte = maxf(ecart, -0.16)
	else:
		monte = minf(ecart, 0.16)
		if i >= 0 and float(E.y) + monte > REPOS + float(E.h[i]) * (1.0 - REPOS):
			if E.p[i] == LIBRE and i != coin:
				monte = minf(ecart, 0.07 if L.genres[i] != "lourde" else 0.035)
			else:
				resiste = true
				# plus la main pousse, plus elle monte vite : doucement, on a le temps d'entendre le déclic
				var v := clampf((ecart - maxf(0.0, REPOS + float(E.h[i]) * (1.0 - REPOS) - float(E.y))) * 0.11, 0.003, 0.05)
				if L.genres[i] == "lourde":
					v *= 0.65
				if trop_tendu(L, E):
					v *= 0.5
				if int(E.fige) > 0 or (E.p[i] == COINCEE) or (E.p[i] == GORGE and int(E.t) >= int(E.faux_t)):
					v = 0.0
				# jusqu'au bas de la cheville on va vite ; ensuite elle résiste
				var dessous := maxf(0.0, REPOS + float(E.h[i]) * (1.0 - REPOS) - float(E.y))
				monte = minf(ecart, dessous + v)
	var avant: float = E.y
	E.y += monte
	# ------------------------------ on force : le crochet plie
	var cible := 0.0
	if resiste:
		cible = (bas - float(E.y)) * (1.15 + 0.18 * int(E.t)) * (1.5 if trop_tendu(L, E) else 1.0)
	E.force += (cible - float(E.force)) * 0.22
	if float(E.force) > float(L.solide):
		if E.fatigue == 0.0:
			ev.append(["plie", i, 1.5 * float(L.bruit)])
		E.fatigue += (float(E.force) - float(L.solide)) * 0.16 + 0.004
		if float(E.fatigue) >= 1.0:
			E.fini = "casse"
			ev.append(["casse", i, 9.0 * float(L.bruit)])
			return ev
	elif E.fatigue > 0.0 and float(E.force) < float(L.solide) * 0.7:
		E.fatigue = maxf(0.0, float(E.fatigue) - 0.004)
	# ------------------------------ les chevilles
	if i >= 0:
		_lever(L, E, i, coin, avant, ev)
	else:
		E.contact = false
	for k in L.k:
		if k != i or _bout(E) < float(E.h[k]):
			_tomber(L, E, k, k == coin, _bout(E) if k == i else 0.0, ev)
	return ev


## Ce que le crochet lève, en hauteur de cheville.
static func _bout(E: Dictionary) -> float:
	return maxf(0.0, (float(E.y) - REPOS) / (1.0 - REPOS))


static func _sous(L: Dictionary, x: float) -> int:
	var i := int(floor(x + 0.5))
	return i if i >= 0 and i < int(L.k) and absf(x - i) < DEMI else -1


## Le bout du crochet bute contre une cheville plus basse que lui : il faut le baisser pour passer.
static func _sans_traverser(L: Dictionary, E: Dictionary, nx: float, ev: Array) -> float:
	var i := _sous(L, nx)
	if i < 0 or i == int(E.touche):
		# une grande enjambée : on regarde aussi la cheville du milieu
		i = _sous(L, (nx + float(E.x)) * 0.5)
		if i < 0 or i == int(E.touche):
			return nx
	if _bout(E) <= float(E.h[i]) + 0.03:
		return nx
	var bord := i - DEMI - 0.01 if nx > float(E.x) else i + DEMI + 0.01
	if absf(nx - float(E.x)) > 0.12:
		ev.append(["bute", i, 2.2 * float(L.bruit)])
	return bord if (bord - float(E.x)) * (nx - float(E.x)) > 0.0 else float(E.x)


static func _tension(L: Dictionary, E: Dictionary, t: int, ev: Array) -> void:
	var avant: int = E.t
	E.t = t
	if t == avant:
		if t == 0 and avant == 0:
			return
	elif t == 0:
		# tout retombe
		var n := 0
		for i in L.k:
			if E.p[i] != LIBRE:
				n += 1 if E.p[i] == PRISE else 0
				E.p[i] = LIBRE
		if n > 0:
			ev.append(["relache", n, (1.5 + 1.1 * n) * float(L.bruit)])
		E.prises = 0
		E.detente = 0
		return
	elif avant == 0:
		ev.append(["tend", t, 0.8 * float(L.bruit)])
	# relâcher juste un peu (cran 1) libère la cheville coincée trop haut, et la dernière qu'on avait prise
	var haut := -1
	for i in L.k:
		if E.p[i] == COINCEE:
			haut = i
	if haut >= 0 and t <= 1:
		E.detente += 1
		if E.detente >= 8:
			E.p[haut] = LIBRE
			E.detente = 0
			ev.append(["retombe", haut, 2.5 * float(L.bruit)])
			for z in range(L.k - 1, -1, -1):
				var i: int = L.ordre[z]
				if E.p[i] == PRISE:
					E.p[i] = LIBRE
					E.prises -= 1
					ev.append(["retombe", i, 1.5 * float(L.bruit)])
					break
	else:
		E.detente = 0


static func _lever(L: Dictionary, E: Dictionary, i: int, coin: int, avant: float, ev: Array) -> void:
	var b := _bout(E)
	if b <= float(E.h[i]):
		if b < float(E.h[i]) - 0.03:
			E.contact = false
		return
	if not E.contact and E.p[i] in [LIBRE, GORGE]:
		# on la touche : le coup s'entend si le crochet arrive vite
		var v := maxf(0.0, float(E.y) - avant)
		ev.append(["touche" if i != coin else "touche_dure", i, (0.5 + v * 9.0) * float(L.bruit)])
	E.contact = true
	if E.p[i] == PRISE:
		if b > float(L.h[i]) + float(L.depasse):
			E.p[i] = COINCEE
			E.prises -= 1
			E.h[i] = b
			ev.append(["trop_haut", i, 5.0 * float(L.bruit)])
		elif b > float(L.h[i]):
			E.h[i] = b
		return
	E.h[i] = minf(1.0, b)
	if i != coin:
		return
	if L.genres[i] == "gorge" and E.p[i] != GORGE and absf(b - float(L.gorges[i])) <= float(L.marge):
		E.p[i] = GORGE
		E.faux_t = int(E.t)                                    # relâcher d'un cran pour qu'elle reparte
		E.fige = 6
		ev.append(["faux", i, 2.0 * float(L.bruit)])
		return
	if E.p[i] == GORGE and b <= float(L.gorges[i]) + float(L.marge):
		return
	var d := b - float(L.h[i])
	if d >= -float(L.marge) and d <= float(L.marge):
		E.p[i] = PRISE
		E.prises += 1
		E.fige = int(L.fige)
		ev.append(["declic", i, (2.2 + (1.5 if trop_tendu(L, E) else 0.0)) * float(L.bruit)])
		if int(E.prises) >= int(L.k):
			E.fini = "ouverte"
			ev.append(["ouverte", i, 4.5 * float(L.bruit)])
	elif d > float(L.marge):
		E.p[i] = COINCEE
		ev.append(["trop_haut", i, 5.0 * float(L.bruit)])


## Une cheville que rien ne tient redescend. Lâchée de haut, elle claque.
static func _tomber(L: Dictionary, E: Dictionary, i: int, coin: bool, plancher: float, ev: Array) -> void:
	var h: float = E.h[i]
	if h <= plancher or E.p[i] in [PRISE, COINCEE]:
		if E.p[i] == PRISE and h > float(L.h[i]):
			E.h[i] = maxf(float(L.h[i]), h - 0.04)
		return
	if E.p[i] == GORGE and int(E.t) > 0:
		E.h[i] = maxf(float(L.gorges[i]), h - 0.04)
		return
	var v := 0.13
	if coin:                                          # le pêne la pince : elle ne redescend presque pas…
		v = 0.0035 if L.genres[i] != "ressort" else 0.05       # … sauf si un ressort la pousse
	elif L.genres[i] == "lourde":
		v = 0.2
	var n := maxf(plancher, h - v)
	E.h[i] = n
	if E.p[i] == GORGE and n < float(L.gorges[i]) - float(L.marge):
		E.p[i] = LIBRE
	if n <= 0.001 and v > 0.1:
		E.h[i] = 0.0
		ev.append(["tombe", i, (0.7 + (1.6 if L.genres[i] == "lourde" else 0.0)) * float(L.bruit)])


## Ce qu'on sent sous le crochet : 0 rien, 1 tout près du déclic.
static func proche(L: Dictionary, E: Dictionary) -> float:
	var i: int = E.touche
	if i < 0 or i != coincee(L, E) or float(E.h[i]) < 0.02:
		return 0.0
	return clampf(1.0 - absf(float(L.h[i]) - float(E.h[i])) / 0.22, 0.0, 1.0)


# ================================================================ les gestes, en octets (4 par pas)
static func coder(x: float, y: float, t: int) -> PackedByteArray:
	var b := PackedByteArray([0, 0, 0, 0])
	b.encode_u16(0, clampi(roundi((x + 1.0) * 4000.0), 0, 65535))
	b[2] = clampi(roundi(y * 255.0), 0, 255)
	b[3] = clampi(t, 0, 5)
	return b


static func decoder(b: PackedByteArray, k: int) -> Array:
	return [b.decode_u16(k * 4) / 4000.0 - 1.0, b[k * 4 + 2] / 255.0, int(b[k * 4 + 3])]
