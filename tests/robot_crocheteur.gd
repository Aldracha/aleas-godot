class_name RobotCrocheteur
extends RefCounted
## Un joueur de serrures, pour les essais. Il ne connaît pas le secret : il n'entend que ce qu'entend le joueur (une cheville qui
## résiste, un déclic clair ou mat), avec un temps de réaction. `soin` : 1 = patient, 0 = brusque.
var L: Dictionary
var E: Dictionary
var soin := 1.0
var reaction := 7                     # pas entre ce qu'on entend et ce qu'on fait
var i := 0                            # cheville visée
var but := 0.0
var x := -0.9
var y := 0.0
var t := 0
var phase := "tendre"
var attente := 0
var file := []                        # ce qu'on a entendu, avec l'heure
var faites := {}
var mauvaise := {}                    # tension qui n'accroche rien
var essais := 0
var relache := false
var bruit_max := 0.0
var bruits := []


func _init(p_L: Dictionary, p_soin := 1.0) -> void:
	L = p_L
	E = Serrures.depart(L)
	soin = p_soin
	reaction = 7
	t = 0


func entendre(ev: Array) -> void:
	for e in ev:
		bruit_max = maxf(bruit_max, float(e[2]))
		bruits.append(float(e[2]))
		file.append([int(E.pas) + reaction, e[0], e[1]])


## Un pas de plus. Rend les gestes [x, y, t].
func jouer() -> Array:
	var su := []
	while not file.is_empty() and file[0][0] <= int(E.pas):
		su.append(file.pop_front())
	for s in su:
		match s[1]:
			"touche_dure":
				if phase == "sonder" and s[2] == i:
					phase = "monter"
			"declic":
				if relache:
					t += 1
					relache = false
				faites[s[2]] = true
				phase = "baisser"
				essais = 0
			"faux":
				if phase == "monter":
					t = maxi(1, t - 1)            # un peu moins de tension, et l'on continue
					relache = true
			"trop_haut":
				phase = "detendre"
				attente = 0
			"relache":
				faites.clear()
	match phase:
		"tendre":
			t = 2
			attente += 1
			if attente > 8:
				attente = 0
				phase = "aller"
		"aller":
			y = maxf(0.0, y - 0.08)
			if y <= 0.01 and float(E.y) < 0.06:
				x = i
				if absf(float(E.x) - i) < 0.05:
					phase = "sonder"
					attente = 0
					but = 0.24
		"sonder":
			y = minf(but, y + lerpf(0.05, 0.012, soin))
			if y >= but:
				attente += 1
				if attente > reaction + 2:
					_suivante()
		"monter":
			y = minf(1.0, maxf(y, float(E.y)) if float(E.y) + 0.35 > y else y)
			y = minf(1.0, float(E.y) + lerpf(0.5, 0.16, soin))
			attente += 1
			if attente > 300:
				phase = "detendre"
				attente = 0
		"baisser":
			y = maxf(0.0, y - 0.1)
			if float(E.y) < 0.08:
				if L.genres.size() > 0 and t < 2:
					t = 2
				_suivante()
		"detendre":
			y = maxf(0.0, y - 0.1)
			t = 1
			attente += 1
			if attente > 20:
				attente = 0
				t = 2
				faites.clear()
				for k in L.k:
					if E.p[k] == Serrures.PRISE:
						faites[k] = true
				i = 0
				phase = "aller"
	return [x, y, t]


func _suivante() -> void:
	phase = "aller"
	attente = 0
	for z in L.k:
		i = (i + 1) % int(L.k)
		essais += 1
		if not faites.has(i):
			break
	if essais > L.k + 1:                                     # rien n'accroche : ce n'est pas la bonne tension
		essais = 0
		t = 3 if t == 2 else (4 if t == 3 else (1 if t == 4 else 2))


static func partie(graine: int, n: int, m: Dictionary, crochet: Dictionary, p_soin := 1.0, maxi_s := 300.0) -> RobotCrocheteur:
	var L_ := Serrures.creer(graine, n, m, crochet)
	var r := RobotCrocheteur.new(L_, p_soin)
	while r.E.fini == "" and int(r.E.pas) < maxi_s * Serrures.TPS:
		var g := r.jouer()
		r.entendre(Serrures.pas(r.L, r.E, g[0], g[1], g[2]))
	return r
