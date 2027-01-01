extends BaseTest
## Crochetage (1er janvier) : la serrure seule (calcul partagé), puis le serveur : portes, coffres, bruit, gardes, traces, réglages.
## Lancer : godot --headless res://tests/test_crochetage.tscn

var s: Dictionary
var k := 0
var dehors: Vector2
var dedans: Vector2


func _ready() -> void:
	preparer()
	nom_test = "CROCHETAGE"
	var t0 := Time.get_ticks_msec()
	for f in [_serrure, _niveaux, _outils, _porte, _bruit, _garde, _coffre, _etude, _triche, _ecran]:
		nouvelle_sim()
		s = {}
		await f.call()
	bilan(t0)


func act(j: Dictionary, type: String, args := []) -> String:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


## Une remise bâtie, à j, avec sa porte : remplit s, k, dehors, dedans.
func maison(j: Dictionary, plan := "remise") -> void:
	var P: Dictionary = Donnees.construction.plans[plan]
	var ici := Vector2(j.pos.x, j.pos.z)
	s = {"id": sim.prochaine_structure, "type": "batiment", "plan": plan, "nom": P.nom, "x": ici.x, "z": ici.y - 6.0, "r": 0, "angle": 0.0, "w": P.w, "d": P.d,
		"etages": P.get("etages", 1), "proprio": j.cle, "par": j.pseudo, "modules": P.modules.duplicate(true)}
	s.base_y = Batiments.base_y(m, s)
	for x in s.modules:
		x.f = 9999.0
		x.m = true
	sim.prochaine_structure += 1
	sim.structures[int(s.id)] = s
	sim.batiments.maj(s)
	reperer()


func reperer() -> void:
	for i in s.modules.size():
		if Portes.est_porte(s.modules[i]) and int(s.modules[i].n) == 0:
			k = i
	var pp := Batiments.position_module(s, s.modules[k])
	var t: Array = sim.batiments._liste[int(s.id)].portes[0][0]
	var nrm := Vector2(-(t[1] - t[0]).y, (t[1] - t[0]).x).normalized()
	if nrm.dot(pp - Vector2(float(s.x), float(s.z))) < 0.0:
		nrm = -nrm
	dehors = pp + nrm * 0.6
	dedans = pp - nrm * 0.6


func passe(qui: String, a: Vector2, b: Vector2) -> bool:
	sim.batiments.passant = qui
	return not sim.batiments.bloque(Vector3(a.x, float(s.base_y), a.y), b, 0)


# ================================================================ la serrure seule
func _serrure() -> void:
	titre("La serrure")
	var C: Dictionary = Serrures.D().crochets
	var m := Serrures.maitrise(1, 0.0, 3.0, 3.0)
	var L := Serrures.creer(77, 1, m, C.Item_Out_CrochetFer)
	ok("Toujours la même serrure pour un même numéro", str(L) == str(Serrures.creer(77, 1, m, C.Item_Out_CrochetFer)) and str(L.ordre) + str(L.h) != str(Serrures.creer(78, 1, m, C.Item_Out_CrochetFer).ordre) + str(Serrures.creer(78, 1, m, C.Item_Out_CrochetFer).h))
	var E := Serrures.depart(L)
	var bonne: int = L.ordre[0]
	var autre: int = L.ordre[1]
	var pas := func(x: float, y: float, t: int, n: int) -> Array:
		var l := []
		for z in n:
			l.append_array(Serrures.pas(L, E, x, y, t))
		return l.map(func(e): return str(e[0]))
	pas.call(bonne, 0.0, 0, 20)
	var e0: Array = pas.call(bonne, 0.3, 0, 20)
	ok("Sans tension, toutes les chevilles sont libres", e0.has("touche") and not e0.has("touche_dure"), str(e0))
	var e1: Array = pas.call(bonne, 0.0, 0, 20)
	ok("… et retombent", e1.has("tombe") and float(E.h[bonne]) == 0.0, str(e1))
	pas.call(autre, 0.0, 2, 20)
	ok("Sous tension, celle qui n'est pas au tour reste libre", not (pas.call(autre, 0.9, 2, 30) as Array).has("touche_dure"))
	pas.call(autre, 0.0, 2, 20)
	pas.call(bonne, 0.0, 2, 20)
	var e2: Array = pas.call(bonne, 0.2, 2, 20)
	ok("Une seule résiste", e2.has("touche_dure"), str(e2))
	var vu := []
	while not vu.has("declic") and int(E.pas) < 900:
		vu.append_array(pas.call(bonne, minf(1.0, float(E.y) + 0.15), 2, 1))
	ok("Montée doucement, elle donne un déclic", vu.has("declic") and E.p[bonne] == Serrures.PRISE and int(E.prises) == 1, str(vu))
	pas.call(bonne, 0.0, 2, 30)
	ok("Elle tient toute seule", float(E.h[bonne]) > 0.3)
	ok("C'est alors au tour de la suivante", Serrures.coincee(L, E) == autre)
	var e3: Array = pas.call(bonne, 0.0, 0, 3)
	ok("Lâcher la tension fait tout retomber, et s'entend", e3.has("relache") and int(E.prises) == 0)
	# trop haut
	pas.call(bonne, 0.0, 2, 20)
	vu = pas.call(bonne, 0.95, 2, 60)
	ok("Poussée trop fort, elle se coince trop haut", vu.has("trop_haut") and E.p[bonne] == Serrures.COINCEE, str(vu))
	pas.call(bonne, 0.0, 2, 20)
	ok("Plus rien n'accroche alors", Serrures.coincee(L, E) == -1)
	vu = pas.call(bonne, 0.0, 1, 20)
	ok("Relâcher juste un peu la libère", vu.has("retombe") and E.p[bonne] == Serrures.LIBRE, str(vu))
	# on ne passe pas à travers les autres
	pas.call(autre, 0.0, 0, 30)
	pas.call(autre, 0.6, 2, 30)
	var cote := autre + 1 if autre + 1 < int(L.k) else autre - 1
	var x0 := float(E.x)
	pas.call(cote, 0.6, 2, 30)
	ok("Crochet levé, on bute contre la cheville d'à côté", absf(float(E.x) - cote) > 0.3 and absf(float(E.x) - x0) > 0.05, "%.2f" % float(E.x))
	# forcer casse
	var Lb := Serrures.creer(77, 3, Serrures.maitrise(3, 0, 3, 3), C.Item_Out_CrochetBois)
	var Eb := Serrures.depart(Lb)
	var b0: int = Lb.ordre[0]
	var casse := []
	for z in 30:
		Serrures.pas(Lb, Eb, b0, 0.0, 5)
	for z in 300:
		casse.append_array(Serrures.pas(Lb, Eb, b0, 1.0, 5).map(func(e): return str(e[0])))
	ok("Forcer comme une brute casse un crochet de bois", casse.has("plie") and Eb.fini == "casse", str(casse))
	# le même calcul des deux côtés
	var g := PackedByteArray()
	var R1 := RobotCrocheteur.new(Serrures.creer(5, 2, m, C.Item_Out_CrochetFer), 1.0)
	while R1.E.fini == "" and int(R1.E.pas) < 3000:
		var q := R1.jouer()
		var b := Serrures.coder(q[0], q[1], q[2])
		g.append_array(b)
		q = Serrures.decoder(b, 0)
		R1.entendre(Serrures.pas(R1.L, R1.E, q[0], q[1], q[2]))
	var L2 := Serrures.creer(5, 2, m, C.Item_Out_CrochetFer)
	var E2 := Serrures.depart(L2)
	for z in g.size() / 4:
		var q := Serrures.decoder(g, z)
		Serrures.pas(L2, E2, q[0], q[1], q[2])
	ok("Rejouer les mêmes gestes donne exactement le même résultat", R1.E.fini == "ouverte" and str(E2) == str(R1.E), "%d pas" % int(E2.pas))


func _niveaux() -> void:
	titre("Difficulté")
	var C: Dictionary = Serrures.D().crochets
	var T := {}
	for cas in [["débutant soigneux", 0.0, 3.0, "Item_Out_CrochetBois", 1.0], ["débutant brusque", 0.0, 3.0, "Item_Out_CrochetBois", 0.0], ["bon maraudeur", 45.0, 5.0, "Item_Out_CrochetFer", 1.0], ["maître", 90.0, 8.0, "Item_Out_CrochetMaitre", 1.0]]:
		for n in Serrures.D().niveaux.size():
			var x := [0, 0, 0.0, 0.0]
			for g in 16:
				var r := RobotCrocheteur.partie(1000 + g * 17, n, Serrures.maitrise(n, cas[1], cas[2], 3.0), C[cas[3]], cas[4], 120.0)
				x[0] += 1 if r.E.fini == "ouverte" else 0
				x[1] += 1 if r.E.fini == "casse" else 0
				x[2] += int(r.E.pas) / 30.0 / 16.0
				x[3] += r.bruit_max / 16.0
			T[cas[0] + str(n)] = x
			print("       %-18s %-18s ouvertes %2d/16, cassés %2d, %3.0f s, bruit %.1f m" % [cas[0], Serrures.niveau(n).nom, x[0], x[1], x[2], x[3]])
	ok("Un débutant patient ouvre une serrure de bois", T["débutant soigneux1"][0] == 16)
	ok("… mais pas celle d'un trésor", T["débutant soigneux5"][0] <= 2)
	ok("La précipitation ne marche plus dès la serrure de fer", T["débutant brusque3"][0] < 12)
	ok("Un maître ouvre presque tout", T["maître5"][0] >= 14 and T["maître4"][0] >= 14)
	ok("Plus la serrure est fine, plus c'est long", T["maître1"][2] < T["maître3"][2] and T["maître3"][2] < T["maître5"][2])
	ok("Le talent rend discret", T["maître3"][3] < T["débutant soigneux3"][3] * 0.6)


# ================================================================ le serveur
func _crochet(j: Dictionary, quoi := "Item_Out_CrochetFer") -> void:
	sim.donner_a(j.inventaire, quoi, 1)


## Un robot joue la serrure ouverte, par paquets de 4 gestes, à la vitesse du temps. Rend [fini, secondes].
func jouer(j: Dictionary, soin := 1.0, maxi_s := 90.0) -> Array:
	var ev: Dictionary = res.evenements(j.id, "crochetage").back()
	var r := RobotCrocheteur.new(Serrures.creer(int(ev.graine), int(ev.n), ev.m, ev.outil), soin)
	var b := PackedByteArray()
	var n := 0
	while r.E.fini == "" and n < maxi_s * 30 and sim.crochetage.sessions.has(int(j.id)):
		var q := r.jouer()
		var c := Serrures.coder(q[0], q[1], q[2])
		b.append_array(c)
		q = Serrures.decoder(c, 0)
		r.entendre(Serrures.pas(r.L, r.E, q[0], q[1], q[2]))
		n += 1
		if b.size() >= 16 or r.E.fini != "":
			sim.temps += b.size() / 4 / 30.0
			sim.crochetage.gestes(j, b)
			b = PackedByteArray()
		if n % 30 == 0:
			sim.crochetage.chaque_seconde()
	return [r.E.fini, n / 30.0]


func _outils() -> void:
	titre("Crochets et serrures")
	var a := joueur(1, "Aude", Vector2(150, 200))
	for id in ["crochet_bois", "crochet_fer", "trousse_serrurier", "serrure_ferree", "serrure_fer", "serrure_maitre", "serrure_tresor"]:
		var R: Dictionary = Donnees.recettes[id]
		if not (R.ingredients.keys() + R.produit.keys()).all(func(o): return Donnees.objets.has(o)):
			ok("Recette " + id, false, str(R))
	ok("Tout se fabrique avec des matières du jeu", true)
	sim.donner_a(a.inventaire, "Item_Serrure_Fer", 1)
	var l := Inventaire.exemplaires(a.inventaire, "Item_Serrure_Fer")
	ok("Une serrure de fer vient avec ses deux clés", l.size() == 1 and l[0].has("num") and Inventaire.exemplaires(a.inventaire, Portes.CLE).size() == 2)
	ok("Sans crochet, on ne crochète pas", act(a, "crocheter", ["etude", int(l[0].u), -1]).contains("crochet"))
	_crochet(a, "Item_Out_CrochetBois")
	_crochet(a, "Item_Out_CrochetMaitre")
	ok("On prend le meilleur crochet de son sac", Crochetage.crochet(a.inventaire).o == "Item_Out_CrochetMaitre")


func _porte() -> void:
	titre("Crocheter une porte")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	placer(a, dehors)
	var b := joueur(2, "Bruno", dehors + Vector2(0.5, 0))
	sim.donner_a(a.inventaire, "Item_Serrure_Ferree", 1)
	ok("On pose une serrure ferrée", act(a, "porte_serrure", [s.id, k, 2]) == "" and int(Portes.etat(s, s.modules[k]).n) == 2, refus(a))
	ok("On ferme à clé", act(a, "porte_verrou", [s.id, k, true]) == "")
	_crochet(b)
	var menu := sim.portes.choix(b, s).map(func(c): return str(c.texte))
	ok("Avec un crochet, le menu propose de crocheter, et dit quelle serrure", menu.any(func(t): return t.contains("Crocheter") and t.contains("ferrée")), str(menu))
	ok("Celui qui a la clé n'y pense pas", not sim.portes.choix(a, s).any(func(c): return str(c.texte).contains("Crocheter")))
	ok("L'écran s'ouvre", act(b, "crocheter", ["porte", s.id, k]) == "" and res.evenements(2, "crochetage").size() == 1, refus(b))
	ok("On le voit, un genou à terre", str(b.geste) == "crochete")
	placer(a, dehors + Vector2(200, 0))
	var n0 := float(b.niveaux.get("maraudage", 0.0))
	var r := jouer(b)
	ok("La serrure cède : la porte n'est plus fermée à clé", r[0] == "ouverte" and not Portes.etat(s, s.modules[k]).get("v", false), str(r))
	ok("Le serveur le dit", res.evenements(2, "crochetage_fin").any(func(e): return e.ok))
	ok("On progresse en maraudage", float(b.niveaux.get("maraudage", 0.0)) > n0, "%.2f" % float(b.niveaux.get("maraudage", 0.0)))
	ok("Le crochet s'use un peu", float(Crochetage.crochet(b.inventaire).d) < float(Crochetage.crochet(b.inventaire).m))
	ok("La porte s'ouvre", act(b, "porte", [s.id, k]) == "" and passe(b.cle, dehors, dedans))
	act(b, "porte", [s.id, k])
	placer(a, dehors)
	act(a, "porte_verrou", [s.id, k, true])
	ok("Le maître des lieux remarque les rayures", res.messages(1).any(func(t): return t.contains("rayures")), str(res.messages(1)))
	act(a, "porte_verrou", [s.id, k, false])
	ok("… une seule fois", not res.messages(1).any(func(t): return t.contains("rayures")))
	act(a, "porte_verrou", [s.id, k, true])
	# un crochet casse
	sim.temps += 20.0
	act(b, "crocheter", ["porte", s.id, k])
	var S: Dictionary = sim.crochetage.sessions[2]
	S.L.solide = 0.05
	sim.crochetage.chaque_seconde()
	for z in 60:
		if not sim.crochetage.sessions.has(2):
			break
		sim.temps += 0.1
		sim.crochetage.chaque_seconde()
		var x: int = S.L.ordre[0]
		sim.crochetage.gestes(b, Serrures.coder(x, 0.0 if z < 8 else 1.0, 2) + Serrures.coder(x, 0.0 if z < 8 else 1.0, 2) + Serrures.coder(x, 0.0 if z < 8 else 1.0, 2))
	ok("Un crochet qui casse est perdu, et la porte reste close", Crochetage.crochet(b.inventaire).is_empty() and Portes.etat(s, s.modules[k]).v, str(S.E.fini))
	_crochet(b)
	ok("Il faut souffler avant de recommencer", act(b, "crocheter", ["porte", s.id, k]).contains("souffler"))
	sim.temps += 10.0
	act(b, "crocheter", ["porte", s.id, k])
	placer(b, dehors + Vector2(3, 0))
	sim.crochetage.chaque_seconde()
	ok("S'éloigner fait tout lâcher", not sim.crochetage.sessions.has(2))
	placer(b, dehors)
	sim.temps += 10.0
	sim.joueurs.erase(1)
	ok("Le propriétaire absent est protégé (réglage)", act(b, "crocheter", ["porte", s.id, k]).contains("défendre"))


func refus(j: Dictionary) -> String:
	return str(res.refus(j.id))


func _bruit() -> void:
	titre("Le bruit")
	var b := joueur(2, "Bruno", Vector2(150, 200))
	var pres := joueur(3, "Cécile", Vector2(153, 200))
	var loin := joueur(4, "Denis", Vector2(170, 200))
	res.vider()
	sim.crochetage.bruit(b, "trop_haut", 5.0)
	ok("On l'entend à portée, pas au-delà", res.evenements(3, "bruit").size() == 1 and res.evenements(4, "bruit").is_empty())
	ok("Un bruit fort dit d'où il vient", res.messages(3).any(func(t): return t.contains("serrure") and t.contains("l'ouest")), str(res.messages(3)))
	sim.meteo.actuelle = "beau"
	var beau := sim.crochetage.couvre(b.pos)
	sim.meteo.actuelle = "orage"
	ok("L'orage couvre le bruit", sim.crochetage.couvre(b.pos) < beau * 0.6)
	sim.meteo.actuelle = "beau"
	var ancien: Variant = Donnees.capitale.get("monuments")
	Donnees.capitale.monuments = [{"type": "clocher", "x": 500.0, "z": 500.0}]
	var ici := Vector3(530.0, 0, 500.0)
	var D := float(sim.R.duree_jour)
	while absf(Regles.heure(sim.temps, D) - 12.0) > 0.02:
		sim.temps += 0.1
	sim.temps += 1.0
	ok("La cloche de midi aussi, près du clocher", sim.crochetage.cloche(ici) and not sim.crochetage.cloche(ici + Vector3(600, 0, 0)))
	sim.temps += 15.0
	ok("… pendant qu'elle sonne", not sim.crochetage.cloche(ici))
	if ancien == null:
		Donnees.capitale.erase("monuments")
	else:
		Donnees.capitale.monuments = ancien


func _garde() -> void:
	titre("Les gardes")
	var g: Dictionary = sim.gardes.gardes().filter(func(x): return x.garde.poste == "rues")[0]
	g.pos = m.position_3d(180, 200)
	g.garde.cible = -1
	var b := joueur(2, "Bruno", Vector2(150, 200))
	maison(b)
	placer(b, dehors)
	b.bourse = 100
	_crochet(b)
	s.portes = {Portes.nom_porte(s.modules[k]): {"s": 999, "v": true}}
	s.proprio = ""
	g.pos = m.position_3d(dehors.x + 9.0, dehors.y + 4.0)
	g.angle = PI / 2.0                                  # il regarde ailleurs
	ok("On peut crocheter une maison de la ville", act(b, "crocheter", ["porte", s.id, k]) == "", refus(b))
	sim.crochetage.chaque_seconde()
	ok("Un garde qui n'a rien vu ne fait rien", sim.crochetage.sessions.has(2))
	sim.crochetage.bruit(b, "trop_haut", 5.0)
	ok("Un claquement l'alerte", g.garde.has("enquete"))
	var d0 := Vector2(g.pos.x, g.pos.z).distance_to(dehors)
	for z in 400:
		sim.tick()
		if not sim.crochetage.sessions.has(2):
			break
	ok("Il vient voir, et prend le voleur sur le fait", not sim.crochetage.sessions.has(2), "parti de %.1f m, arrivé à %.1f m" % [d0, Vector2(g.pos.x, g.pos.z).distance_to(dehors)])
	ok("Crochets confisqués, amende, karma", Crochetage.crochet(b.inventaire).is_empty() and int(b.bourse) == 75 and float(b.karma) < 0.0, "%d, %.1f" % [int(b.bourse), float(b.karma)])


func _coffre() -> void:
	titre("Les coffres")
	var a := joueur(1, "Aude", Vector2(150, 200))
	var b := joueur(2, "Bruno", Vector2(151, 200))
	sim.structures[90001] = {"id": 90001, "type": "coffre", "x": 150.5, "z": 200.8, "angle": 0.0, "proprio": a.cle, "par": a.pseudo, "contenu": {"Item_Res_Bois": 5}, "ex": Inventaire.nouvel(90002, "Item_Meu_Coffre")}
	ok("Le coffre d'un autre est fermé", act(b, "ouvrir_reserve", [90001]).contains("clé"))
	_crochet(b)
	sim.donner_a(a.inventaire, "Item_Serrure_Fer", 1)
	ok("On change la serrure de son coffre", act(a, "serrure_coffre", [90001, 3]) == "" and int(Crochetage.serrure_de(sim.structures[90001]).n) == 3, refus(a))
	var cles := Inventaire.exemplaires(a.inventaire, Portes.CLE)
	var c := joueur(3, "Cécile", Vector2(150, 201))
	sim.ajouter_exemplaire(c.inventaire, cles[0].duplicate())
	ok("Qui a la clé l'ouvre", act(c, "ouvrir_reserve", [90001]) == "", refus(c))
	placer(a, Vector2(400, 200))
	b.niveaux.maraudage = 40.0
	ok("On le crochète", act(b, "crocheter", ["coffre", 90001, -1]) == "", refus(b))
	var r := jouer(b)
	ok("Il s'ouvre, le contenu se montre", r[0] == "ouverte" and res.evenements(2, "reserve").size() == 1, str(r))
	var k0 := float(b.karma)
	var i := Donnees.objets.keys().find("Item_Res_Bois")
	act(b, "retirer", [90001, i, 2])
	ok("Se servir est un vol, et pèse sur le karma", int(b.inventaire.get("Item_Res_Bois", 0)) == 2 and float(b.karma) < k0, refus(b))
	sim.temps += 200.0
	ok("Il se referme tout seul", act(b, "ouvrir_reserve", [90001]).contains("clé"))
	placer(a, Vector2(150, 200))
	act(a, "ouvrir_reserve", [90001])
	ok("Le propriétaire voit les rayures", res.messages(1).any(func(t): return t.contains("rayures")), str(res.messages(1)))


func _etude() -> void:
	titre("S'exercer")
	var b := joueur(2, "Bruno", Vector2(150, 200))
	var voisin := joueur(3, "Cécile", Vector2(151, 200))
	sim.donner_a(b.inventaire, "Item_Serrure", 1)
	_crochet(b)
	var u := int(Inventaire.exemplaires(b.inventaire, "Item_Serrure")[0].u)
	ok("On s'exerce sur une serrure de son sac", act(b, "crocheter", ["etude", u, -1]) == "", refus(b))
	var r := jouer(b)
	ok("Sans gêner les voisins", r[0] == "ouverte" and res.evenements(3, "bruit").is_empty())
	ok("On y apprend un peu", float(b.niveaux.get("maraudage", 0.0)) > 0.0, "%.3f" % float(b.niveaux.get("maraudage", 0.0)))


func _triche() -> void:
	titre("Ce que le serveur refuse")
	var b := joueur(2, "Bruno", Vector2(150, 200))
	sim.donner_a(b.inventaire, "Item_Serrure", 1)
	_crochet(b)
	act(b, "crocheter", ["etude", int(Inventaire.exemplaires(b.inventaire, "Item_Serrure")[0].u), -1])
	var p := PackedByteArray()
	for z in 80:
		p.append_array(Serrures.coder(0.0, 0.0, 2))
	sim.crochetage.gestes(b, p)
	ok("Des gestes plus rapides que le temps", not sim.crochetage.sessions.has(2))
	ok("Une porte trop loin, un coffre inconnu", act(b, "crocheter", ["porte", 12345, 0]) != "" and act(b, "crocheter", ["coffre", 12345, 0]) != "")
	act(b, "crocheter", ["essai", 1, 5])
	ok("L'essai des MJ", not sim.crochetage.sessions.has(2))


func _ecran() -> void:
	titre("L'écran du joueur")
	get_window().size = Vector2i(1280, 720)
	var ev := {"t": "crochetage", "graine": 12, "n": 1, "m": Serrures.maitrise(1, 10, 3, 3), "outil": Serrures.D().crochets.Item_Out_CrochetFer, "objet": "Item_Out_CrochetFer", "titre": "Essai", "couvre": 1.0}
	var e := EcranCrochetage.new()
	add_child(e)
	e.ouvrir(null, ev)
	e.set_process(false)
	var bouge := func(dx: float, dy: float) -> void:
		var q := InputEventMouseMotion.new()
		q.relative = Vector2(dx, dy)
		e._input(q)
	bouge.call(108.0, 0.0)
	e.tenue = true
	for z in 20:
		e._un_pas()
	ok("La souris mène le crochet sous une cheville, Espace tient la tension", int(e.E.touche) == 0 and int(e.E.t) == 2, "%.2f" % float(e.E.x))
	var q := InputEventMouseButton.new()
	q.button_index = MOUSE_BUTTON_WHEEL_UP
	q.pressed = true
	e._input(q)
	e._un_pas()
	ok("La molette tire plus fort", int(e.E.t) == 3)
	bouge.call(0.0, -120.0)
	for z in 20:
		e._un_pas()
		e._montrer(0.03)
	ok("La souris vers le haut lève la cheville, et l'image suit", float(e.E.h[0]) > 0.02 and e._pieces[0][0].position.y > Serrures.REPOS * EcranCrochetage.HAUT + 0.01, "%.2f" % float(e.E.h[0]))
	ok("La jauge de bruit bouge", e._pire > 0.0)
	e.verdict({"ok": true, "texte": "La serrure cède."})
	ok("Le verdict du serveur s'affiche", e._texte.text == "La serrure cède." and e._fini)
	e.queue_free()
