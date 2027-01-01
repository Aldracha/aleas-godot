class_name Poses
extends RefCounted
## Poses des personnages (squelette articulé, lot 2) : pour un état, un angle par articulation. Le personnage glisse
## ensuite vers cette pose (Personnage._animer) : toutes les transitions sont donc animées.
##
## Repères : le personnage regarde vers +Z, sa droite est du côté -X. Un membre pend vers -Y.
##   rotation.x négative = vers l'avant (jambe levée devant, bras tendu devant) ; genou : positif = tibia vers l'arrière ;
##   coude : négatif = avant-bras vers l'avant ; rotation.z négative = bras droit écarté vers l'extérieur.
## Unités : radians ; les hanches (H) sont en pixels de skin (1 px = 5,75 cm), debout = 12.

enum { H, CORPS, TETE, BD, CD, BG, CG, JD, GD, JG, GG }
const N := 11
const PI2 := PI / 2.0


static func vide() -> Array:
	var p := []
	p.resize(N)
	p.fill(Vector3.ZERO)
	p[H] = Vector3(0, 12, 0)
	return p


## Pose visée. `phase` : cycle de la marche ; `t` : horloge (s) ; `tg` : temps depuis le début du geste.
static func cible(etat: int, haut: int, phase: float, t: float, tg: float, siege: bool) -> Array:
	var p := vide()
	match etat:
		Personnage.ETAT_MARCHE:
			_marche(p, phase, 0.55, 0.45, -0.2)
		Personnage.ETAT_COURSE:
			_marche(p, phase, 0.95, 0.8, -1.35)
			p[CORPS].x = 0.14
		Personnage.ETAT_FUITE:
			_fuite(p, phase, t)
		Personnage.ETAT_ASSIS:
			_assis(p, siege)
		Personnage.ETAT_SALUE:
			# bras levé sur le côté, avant-bras vertical, la main s'agite
			p[BD] = Vector3(-0.15, 0, -1.75)
			p[CD] = Vector3(0, 0, -1.15 + sin(t * 10.0) * 0.4)
			p[TETE].z = 0.08
		Personnage.ETAT_INCLINE:
			p[CORPS].x = 0.7
			p[TETE].x = 0.25
			p[BD] = Vector3(-0.75, 0, 0.45)
			p[CD] = Vector3(-0.9, 0, 0.5)
			p[BG] = Vector3(0.35, 0, 0.1)
			p[JD].x = -0.05
			p[JG].x = 0.05
		Personnage.ETAT_AGENOUILLE:
			_genou(p)
			p[BG] = Vector3(-0.75, 0, 0.0)
			p[CG] = Vector3(-0.55, 0, 0)
			p[TETE].x = 0.18
		Personnage.ETAT_A_GENOUX:
			_a_genoux(p)
			p[BD] = Vector3(-0.35, 0, 0.1)
			p[CD].x = -0.45
			p[BG] = Vector3(-0.35, 0, -0.1)
			p[CG].x = -0.45
		Personnage.ETAT_ALLONGE:
			# hanches au sol, buste renversé en arrière, jambes devant : la suite naturelle de la position assise
			p[H].y = 2.0
			p[CORPS].x = -PI2
			p[TETE].x = 0.12
			p[JD] = Vector3(-PI2, 0, 0.04)
			p[JG] = Vector3(-PI2, 0, -0.04)
			p[BD].z = -0.18
			p[BG].z = 0.18
		Personnage.ETAT_BRAS_CROISES:
			_haut(p, 1)
		Personnage.ETAT_MONTRE:
			p[BD] = Vector3(-PI2, 0, 0)
			p[TETE].x = -0.05
		Personnage.ETAT_DANSE:
			_danse(p, t)
		Personnage.ETAT_NAGE:
			_nage(p, t)
		Personnage.ETAT_SAUT:
			p[JD].x = -0.7
			p[GD].x = 0.9
			p[JG].x = 0.15
			p[GG].x = 0.6
			p[BD] = Vector3(-0.6, 0, -0.7)
			p[BG] = Vector3(-0.6, 0, 0.7)
		Personnage.ETAT_MONTE:
			# à cheval : assis haut, jambes écartées, mains aux rênes
			p[H].y = 12.0
			p[JD] = Vector3(-1.15, 0, -0.45)
			p[JG] = Vector3(-1.15, 0, 0.45)
			p[GD].x = 1.1
			p[GG].x = 1.1
			p[BD] = Vector3(-0.6, 0, 0.12)
			p[CD].x = -0.8
			p[BG] = Vector3(-0.6, 0, -0.12)
			p[CG].x = -0.8
		Personnage.ETAT_PECHE:
			p[BD] = Vector3(-0.5, 0, 0.12)
			p[CD].x = -0.35 + sin(t * 1.3) * 0.05
			p[BG] = Vector3(-0.8, 0, -0.35)
			p[CG].x = -0.6
			p[TETE].x = 0.15
		Personnage.ETAT_RAME:
			_assis(p, true)
			var r := sin(t * 2.6)
			p[CORPS].x = 0.15 + r * 0.3
			p[BD] = Vector3(-1.0 - r * 0.25, 0, 0.0)
			p[CD].x = -0.7 + r * 0.6
			p[BG] = Vector3(-1.0 - r * 0.25, 0, 0.0)
			p[CG].x = -0.7 + r * 0.6
		_:
			if Gestes.est_geste(etat):
				_geste(p, Gestes.nom(etat), tg)
			else:
				# repos : respiration légère
				p[CORPS].x = sin(t * 1.6) * 0.012
				p[BD] = Vector3(0.02, 0, -0.05)
				p[BG] = Vector3(0.02, 0, 0.05)
				p[CD].x = -0.12
				p[CG].x = -0.12
	if haut > 0 and etat in [Personnage.ETAT_REPOS, Personnage.ETAT_MARCHE, Personnage.ETAT_ASSIS, Personnage.ETAT_A_GENOUX, Personnage.ETAT_AGENOUILLE]:
		_haut(p, haut)
	return p


static func _marche(p: Array, phase: float, amp: float, bras: float, coude: float) -> void:
	var s := sin(phase)
	var c := cos(phase)
	p[JD].x = s * amp
	p[JG].x = -s * amp
	# le genou plie pendant que la jambe revient devant
	p[GD].x = maxf(0.0, -c) * amp * 1.25 + 0.05
	p[GG].x = maxf(0.0, c) * amp * 1.25 + 0.05
	p[BD] = Vector3(-s * bras, 0, -0.06)
	p[BG] = Vector3(s * bras, 0, 0.06)
	p[CD].x = coude - maxf(0.0, s) * 0.25
	p[CG].x = coude - maxf(0.0, -s) * 0.25
	p[H].y = 12.0 - absf(s) * amp * 0.9


## Course de panique : buste jeté en avant, bras qui battent, regards en arrière.
static func _fuite(p: Array, phase: float, t: float) -> void:
	_marche(p, phase, 1.05, 0.2, -1.0)
	p[CORPS] = Vector3(0.32, sin(phase) * 0.15, 0)
	p[BD] = Vector3(-1.9 + sin(phase * 1.0) * 0.6, 0, -0.55)
	p[BG] = Vector3(-1.9 - sin(phase * 1.0) * 0.6, 0, 0.55)
	p[CD].x = -0.7
	p[CG].x = -0.7
	p[TETE] = Vector3(-0.2, 0.9 if fmod(t, 3.0) < 0.7 else 0.0, 0)


static func _assis(p: Array, siege: bool) -> void:
	if siege:
		p[H].y = 9.6
		p[JD] = Vector3(-PI2, 0, -0.08)
		p[JG] = Vector3(-PI2, 0, 0.08)
		p[GD].x = PI2
		p[GG].x = PI2
		p[BD] = Vector3(-0.5, 0, 0.05)
		p[BG] = Vector3(-0.5, 0, -0.05)
		p[CD].x = -0.7
		p[CG].x = -0.7
	else:
		# par terre, genoux relevés, pieds à plat, mains sur les genoux
		p[H].y = 2.2
		p[CORPS].x = 0.1
		p[JD] = Vector3(-2.15, 0, -0.12)
		p[JG] = Vector3(-2.15, 0, 0.12)
		p[GD].x = 1.75
		p[GG].x = 1.75
		p[BD] = Vector3(-1.05, 0, 0.0)
		p[BG] = Vector3(-1.05, 0, 0.0)
		p[CD].x = -0.25
		p[CG].x = -0.25


## Un genou à terre (le droit), le pied gauche à plat devant.
static func _genou(p: Array) -> void:
	p[H].y = 8.0
	p[JD].x = 0.05
	p[GD].x = PI2 - 0.05
	p[JG].x = -1.3
	p[GG].x = 1.3


## Les deux genoux à terre, assis sur les talons.
static func _a_genoux(p: Array) -> void:
	p[H].y = 7.6
	p[JD] = Vector3(-0.15, 0, -0.06)
	p[JG] = Vector3(-0.15, 0, 0.06)
	p[GD].x = PI2 + 0.15
	p[GG].x = PI2 + 0.15


## Haut du corps gardé en marchant : 1 = bras croisés, 2 = mains jointes.
static func _haut(p: Array, quoi: int) -> void:
	if quoi == 1:
		# coudes devant le buste, avant-bras à l'horizontale, l'un sur l'autre
		p[BD] = Vector3(-0.95, 0, -0.05)
		p[CD] = Vector3(0, 0, 1.62)
		p[BG] = Vector3(-0.68, 0, 0.05)
		p[CG] = Vector3(0, 0, -1.5)
	else:
		p[BD] = Vector3(-0.5, 0, 0.12)
		p[CD] = Vector3(-1.0, 0, 0.72)
		p[BG] = Vector3(-0.5, 0, -0.12)
		p[CG] = Vector3(-1.0, 0, -0.72)


static func _danse(p: Array, t: float) -> void:
	var s := sin(t * 6.5)
	var lent := sin(t * 3.25)
	# un pied se lève à chaque temps, genou plié ; le corps rebondit sur l'autre jambe
	p[JD].x = -maxf(0.0, s) * 0.85
	p[GD].x = maxf(0.0, s) * 1.2
	p[JG].x = -maxf(0.0, -s) * 0.85
	p[GG].x = maxf(0.0, -s) * 1.2
	p[H] = Vector3(lent * 0.8, 12.0, 0)
	p[CORPS] = Vector3(0.04, lent * 0.35, lent * 0.07)
	p[TETE].z = -lent * 0.1
	p[BD] = Vector3(-0.35, 0, -1.15 - s * 0.25)
	p[CD] = Vector3(0, 0, -1.0 - s * 0.35)
	p[BG] = Vector3(-0.35, 0, 1.15 - s * 0.25)
	p[CG] = Vector3(0, 0, 1.0 - s * 0.35)


static func _nage(p: Array, t: float) -> void:
	# brasse : le corps presque à plat, juste sous la surface
	var c := t * 3.2
	var k := (sin(c) + 1.0) * 0.5
	p[H].y = 15.0
	p[CORPS].x = 1.25
	p[TETE].x = -0.95
	p[JD] = Vector3(0.25 - k * 0.7, 0, -0.1 - k * 0.45)
	p[JG] = Vector3(0.25 - k * 0.7, 0, 0.1 + k * 0.45)
	p[GD].x = k * 1.4
	p[GG].x = k * 1.4
	p[BD] = Vector3(-2.7 + k * 0.9, 0, -k * 1.1)
	p[BG] = Vector3(-2.7 + k * 0.9, 0, k * 1.1)
	p[CD].x = -k * 0.9
	p[CG].x = -k * 0.9


## 0 -> 1 lentement (on arme le coup), puis 1 -> 0 d'un coup sec.
static func _coup(t: float, periode: float) -> float:
	var f := fmod(t, periode) / periode
	return smoothstep(0.0, 1.0, f / 0.62) if f < 0.62 else 1.0 - smoothstep(0.0, 1.0, (f - 0.62) / 0.2)


static func _geste(p: Array, geste: String, t: float) -> void:
	match geste:
		"hache":
			var k := _coup(t, 0.9)
			p[CORPS] = Vector3(0.18, -0.35 + k * 1.0, 0)
			p[BD] = Vector3(-1.35 - k * 0.35, 0, 0.15)
			p[CD].x = -0.35 - k * 0.5
			p[BG] = Vector3(-1.35 - k * 0.2, 0, -0.6)
			p[CG] = Vector3(-0.3 - k * 0.4, 0, -0.2)
			p[JD].x = 0.22
			p[JG].x = -0.3
			p[GG].x = 0.25
			p[H].y = 11.6
		"pioche":
			var k2 := _coup(t, 0.9)
			p[CORPS].x = 0.55 - k2 * 0.7
			p[BD] = Vector3(-1.1 - k2 * 1.75, 0, 0.18)
			p[CD].x = -0.2 - k2 * 0.55
			p[BG] = Vector3(-1.1 - k2 * 1.75, 0, -0.18)
			p[CG].x = -0.2 - k2 * 0.55
			p[JD].x = 0.2
			p[JG].x = -0.35
			p[GG].x = 0.35
			p[H].y = 11.5
		"frappe":
			var f := clampf(t / 0.55, 0.0, 1.0)
			var arc := sin(f * PI)
			p[CORPS].y = 0.35 - f * 0.7
			p[BD] = Vector3(-0.4 - arc * 2.0, 0, -0.3 * arc)
			p[CD].x = -0.9 * (1.0 - f) - 0.2
			p[JG].x = -0.25
			p[JD].x = 0.2
		"taille_pierre":
			var k3 := _coup(t, 0.42)
			_genou(p)
			p[CORPS].x = 0.22
			p[TETE].x = 0.3
			p[BG] = Vector3(-0.95, 0, -0.32)
			p[CG] = Vector3(-0.35, 0, -0.1)
			p[BD] = Vector3(-0.95 - k3 * 0.15, 0, 0.22)
			p[CD].x = -0.45 - k3 * 1.0
		"scie":
			var k4 := sin(t * 7.0) * 0.5 + 0.5
			p[CORPS] = Vector3(0.42, 0.12, 0)
			p[TETE].x = 0.15
			p[JG].x = -0.35
			p[GG].x = 0.35
			p[JD].x = 0.25
			p[H].y = 11.4
			p[BG] = Vector3(-0.85, 0, -0.1)
			p[CG].x = -0.35
			p[BD] = Vector3(-0.35 - k4 * 0.75, 0, 0.08)
			p[CD].x = -1.25 + k4 * 0.95
		"rabot":
			var k5 := sin(t * 3.6) * 0.5 + 0.5
			p[CORPS].x = 0.25 + k5 * 0.25
			p[TETE].x = 0.2
			p[JG].x = -0.35
			p[GG].x = 0.3
			p[JD].x = 0.28
			p[H] = Vector3(0, 11.5, k5 * 1.2)
			p[BD] = Vector3(-0.55 - k5 * 0.55, 0, 0.12)
			p[CD].x = -0.95 + k5 * 0.75
			p[BG] = Vector3(-0.65 - k5 * 0.55, 0, -0.12)
			p[CG].x = -0.8 + k5 * 0.65
		"crochete", "coud":
			if geste == "crochete":
				_a_genoux(p)
			var kc := sin(t * 5.0) * 0.06
			p[TETE].x = 0.3
			p[BD] = Vector3(-0.85 + kc, 0, 0.12)
			p[CD].x = -0.75 - kc
			p[BG] = Vector3(-0.8, 0, -0.12)
			p[CG].x = -0.8 + kc * 0.5
		"marteau":
			var k6 := _coup(t, 0.55)
			p[CORPS].y = -0.1
			p[BG] = Vector3(-1.25, 0, -0.2)
			p[CG].x = -0.25
			p[BD] = Vector3(-1.2 - k6 * 0.35, 0, 0.1)
			p[CD].x = -0.3 - k6 * 1.35
		"arrose":
			var k7 := sin(t * 3.0)
			p[CORPS] = Vector3(0.22, k7 * 0.25, 0)
			p[BD] = Vector3(-0.95, 0, 0.12)
			p[CD].x = -0.35
			p[BG] = Vector3(-0.85, 0, -0.35)
			p[CG].x = -0.5
			p[TETE].x = 0.3
		"recolte":
			var k8 := sin(t * 5.5) * 0.5 + 0.5
			p[H].y = 10.6
			p[CORPS] = Vector3(0.85, 0.2 - k8 * 0.4, 0)
			p[TETE].x = -0.2
			p[JD].x = -0.35
			p[GD].x = 0.6
			p[JG].x = -0.55
			p[GG].x = 0.75
			p[BG] = Vector3(-0.95, 0, -0.1)
			p[CG].x = -0.25
			p[BD] = Vector3(-0.75, 0, -0.55 + k8 * 0.95)
			p[CD].x = -0.35
		"seme":
			var k9 := sin(t * 4.2)
			p[CORPS].y = k9 * 0.22
			p[BG] = Vector3(-0.35, 0, -0.1)
			p[CG] = Vector3(-1.3, 0, -0.35)
			p[BD] = Vector3(-0.8 - absf(k9) * 0.25, 0, k9 * 0.75)
			p[CD].x = -0.55 + absf(k9) * 0.3
			p[TETE].x = 0.25
		"tissage":
			var k10 := sin(t * 4.5)
			p[TETE].x = 0.2
			p[BD] = Vector3(-1.05 - k10 * 0.15, 0, 0.1 + k10 * 0.25)
			p[CD].x = -0.6 + k10 * 0.25
			p[BG] = Vector3(-1.05 + k10 * 0.15, 0, -0.1 + k10 * 0.25)
			p[CG].x = -0.6 - k10 * 0.25
		"cuisine":
			_a_genoux(p)
			p[CORPS].x = 0.22
			p[TETE].x = 0.25
			p[BD] = Vector3(-0.85 + sin(t * 4.0) * 0.12, 0, 0.15 + cos(t * 4.0) * 0.2)
			p[CD].x = -0.45
			p[BG] = Vector3(-0.4, 0, -0.05)
			p[CG].x = -0.5
		"boire":
			var k11 := smoothstep(0.0, 1.0, sin(clampf(t / 1.5, 0.0, 1.0) * PI) * 1.4)
			_genou(p)
			p[CORPS].x = 0.55 - k11 * 0.4
			p[TETE].x = -0.25 * k11
			p[BD] = Vector3(-0.8 - k11 * 0.15, 0, 0.25)
			p[CD].x = -0.35 - k11 * 1.65
			p[BG] = Vector3(-0.8 - k11 * 0.15, 0, -0.25)
			p[CG].x = -0.35 - k11 * 1.65
		"manger":
			var k12 := sin(t * 7.0) * 0.5 + 0.5
			p[BD] = Vector3(-0.75, 0, 0.35)
			p[CD].x = -1.75 - k12 * 0.25
			p[TETE].x = 0.05 + k12 * 0.06
		"mains":
			var k13 := sin(t * 6.0)
			p[TETE].x = 0.3
			p[BD] = Vector3(-0.55 + k13 * 0.06, 0, 0.1)
			p[CD] = Vector3(-1.0 - k13 * 0.12, 0, 0.55)
			p[BG] = Vector3(-0.55 - k13 * 0.06, 0, -0.1)
			p[CG] = Vector3(-1.0 + k13 * 0.12, 0, -0.55)
		"creuse":
			var k14 := _coup(t, 1.0)
			p[CORPS] = Vector3(0.6 - k14 * 0.35, 0.15, 0)
			p[JG].x = -0.4
			p[GG].x = 0.45
			p[JD].x = 0.25
			p[H].y = 11.3
			p[BD] = Vector3(-0.75 - k14 * 0.6, 0, 0.15)
			p[CD].x = -0.35 - k14 * 0.3
			p[BG] = Vector3(-0.95 - k14 * 0.5, 0, -0.25)
			p[CG].x = -0.2 - k14 * 0.3
		"cueille":
			var k15 := sin(t * 5.0)
			p[H].y = 11.2
			p[CORPS].x = 0.5
			p[JD].x = -0.2
			p[GD].x = 0.35
			p[JG].x = -0.35
			p[GG].x = 0.5
			p[BD] = Vector3(-1.05 - k15 * 0.3, 0, 0.1)
			p[CD].x = -0.4 + k15 * 0.3
			p[BG] = Vector3(-1.05 + k15 * 0.3, 0, -0.1)
			p[CG].x = -0.4 - k15 * 0.3
		"ramasse":
			var k16 := sin(clampf(t / 0.75, 0.0, 1.0) * PI)
			p[H].y = 12.0 - k16 * 3.0
			p[CORPS].x = k16 * 0.8
			p[JD].x = -k16 * 0.9
			p[GD].x = k16 * 1.5
			p[JG].x = -k16 * 0.9
			p[GG].x = k16 * 1.5
			p[BD].x = -k16 * 0.9
		"caresse", "trait":
			var k17 := sin(t * (4.0 if geste == "caresse" else 6.5))
			_genou(p)
			p[CORPS].x = 0.3
			p[BD] = Vector3(-1.1 + k17 * 0.12, 0, 0.1)
			p[CD].x = -0.3 - k17 * 0.2
			if geste == "trait":
				p[BG] = Vector3(-1.1 - k17 * 0.12, 0, -0.1)
				p[CG].x = -0.3 + k17 * 0.2
		"arc":
			var k18 := clampf(t / 0.45, 0.0, 1.0)
			p[CORPS].y = -1.0
			p[TETE].y = 0.95
			p[BG] = Vector3(-0.2, 0, 1.5)
			p[BD] = Vector3(-0.3, 0, 1.0 - k18 * 2.35)
			p[CD] = Vector3(0, 0, 0.3 + k18 * 2.0)
