extends BaseTest
## Lot 5 : poids d'inventaire, ceinture et sacs, ballots, brouettes et charrettes.
## Lancer : godot --headless res://tests/test_charge.tscn


func _ready() -> void:
	preparer()
	nom_test = "CHARGE"
	var t0 := Time.get_ticks_msec()
	for f in [_poids, _sacs, _vitesse, _coffres, _ballot, _vehicule, _donnees]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func act(j: Dictionary, type: String, args: Array) -> void:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)


func refus(j: Dictionary) -> String:
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


func porteur(id := 1, nom := "Aude") -> Dictionary:
	var j := joueur(id, nom, point_plat_sec(Vector2(150, 330)))
	j.inventaire = {}
	j.equipement = {}
	return j


func mettre(j: Dictionary, objet: String) -> void:
	sim.donner_a(j.inventaire, objet, 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, objet).back().u))
	sim.charge.maj(j)


func _poids() -> void:
	titre("Poids")
	var a := porteur()
	sim.charge.maj(a)
	ok("Au départ : les mains et les poches, 15 kg environ", absf(float(a.capacite) - 15.0) < 5.0 and a.charge == 0.0, "%.1f" % a.capacite)
	a.inventaire = {"Item_Res_Bois": 10}
	sim.charge.maj(a)
	ok("10 bois pèsent 12 kg", absf(float(a.charge) - 12.0) < 0.01, str(a.charge))
	var avant := float(a.capacite)
	a.attributs.force.n = int(a.attributs.force.n) + 5
	sim.charge.maj(a)
	ok("La force fait porter plus", float(a.capacite) > avant, "%.1f -> %.1f" % [avant, a.capacite])


func _sacs() -> void:
	titre("Ceinture et sacs")
	var a := porteur()
	sim.charge.maj(a)
	var nu := float(a.capacite)
	mettre(a, "Item_Out_Besace")
	var besace := float(a.capacite)
	mettre(a, "Item_Out_Hotte")
	ok("Une besace, puis une hotte : de plus en plus", nu < besace and besace < float(a.capacite), "%.0f, %.0f, %.0f kg" % [nu, besace, a.capacite])
	ok("Un seul sac au dos", int(a.inventaire.get("Item_Out_Besace", 0)) == 1)
	a.inventaire = {}
	for o in ["Item_Out_HachePierre", "Item_Out_Pioche", "Item_Out_Scie", "Item_Out_Faucille", "Item_Out_Couteau"]:
		sim.donner_a(a.inventaire, o, 1)
	sim.charge.maj(a)
	var sans := float(a.charge)
	mettre(a, "Item_Out_Ceinture")
	ok("La ceinture porte quatre outils : ils ne pèsent plus", absf(float(a.charge) - 0.3) < 0.01, "%.1f -> %.1f kg" % [sans, a.charge])


func _vitesse() -> void:
	titre("Trop chargé")
	var a := porteur()
	ok("Dans sa capacité : pleine vitesse", Charge.facteur_vitesse(15, 15) == 1.0)
	ok("Au-delà : on ralentit peu à peu", Charge.facteur_vitesse(20, 15) < 1.0 and Charge.facteur_vitesse(22, 15) < Charge.facteur_vitesse(18, 15))
	a.inventaire = {"Item_Res_Pierre": 14}
	sim.charge.maj(a)
	ok("Très chargé : on ne court plus", not sim.charge.peut_courir(a), "%.0f / %.0f kg" % [a.charge, a.capacite])
	var p0: Vector3 = a.pos
	var libre := porteur(2, "Bruno")
	placer(libre, Vector2(a.pos.x, a.pos.z))
	for j in [a, libre]:
		for k in 10:
			j.credit = 6.0
			sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), Vector2(1, 0), true)
			sim._appliquer_entrees(j)
	ok("On va moins vite que quelqu'un de léger", p0.distance_to(a.pos) < p0.distance_to(libre.pos) * 0.75, "%.2f m / %.2f m" % [p0.distance_to(a.pos), p0.distance_to(libre.pos)])
	a.inventaire = {"Item_Res_Pierre": 40}
	ok("À une fois et demie sa capacité, on ne prend plus rien", sim.charge.refus_prendre(a, 5.0) != "")
	sim.charge.maj(a)
	var ici: Vector3 = a.pos
	for k in 10:
		a.credit = 6.0
		sim._recevoir_entree(a, a.dernier_seq + 1 + a.entrees.size(), Vector2(1, 0), true)
		sim._appliquer_entrees(a)
	ok("Beaucoup trop lourd : on n'avance plus du tout", sim.charge.bloque(a) and ici.distance_to(a.pos) < 0.01)
	a.bourse = 100000
	ok("Le marchand ne vend pas ce qu'on ne peut pas porter", sim.village.acheter(a, "Item_Res_Bois", 5) != "" and a.bourse == 100000)
	a.inventaire = {"Item_Res_Pierre": 5}
	sim.charge.maj(a)
	ok("On pose son fardeau : on repart", not sim.charge.bloque(a) and float(a.vitesse_charge) > 0.3)


func _coffres() -> void:
	titre("Contenance des coffres")
	var a := porteur()
	var s := {"id": 50, "type": "coffre", "x": a.pos.x + 0.5, "z": a.pos.z, "angle": 0.0, "par": "Aude", "proprio": a.cle, "contenu": {}, "bat": -1, "etage": 0}
	sim.structures[50] = s
	a.inventaire = {"Item_Res_Pierre": 100}
	act(a, "deposer", [50, Donnees.objets.keys().find("Item_Res_Pierre"), 100])
	ok("Un coffre contient 120 kg : on y met ce qui rentre", Charge.poids(s.contenu) <= 120.0 and Charge.poids(s.contenu) > 90.0, "%.0f kg" % Charge.poids(s.contenu))
	var maison: Dictionary = sim.structures[int(Donnees.capitale.id_premier_batiment) + 3]
	maison.proprio = a.cle
	maison.usages = {"0": "entrepot"}
	s.bat = maison.id
	ok("Dans un entrepôt, le double", sim.charge.contenance(s) == 240.0)
	var grand := {"id": 51, "type": "reserve", "x": a.pos.x, "z": a.pos.z, "angle": 0.0, "par": "Aude", "proprio": a.cle, "contenu": {"Item_Res_Pierre": 90}}
	sim.structures[51] = grand
	a.inventaire = {}
	act(a, "retirer", [51, Donnees.objets.keys().find("Item_Res_Pierre"), 90])
	sim.charge.maj(a)
	ok("On ne prend que ce qu'on peut porter", int(a.inventaire.get("Item_Res_Pierre", 0)) > 5 and float(a.charge) <= float(a.capacite) * 3.0 + 0.1, "%.0f kg" % a.charge)


func _ballot() -> void:
	titre("Poser à terre")
	var a := porteur()
	var b := porteur(2, "Bruno")
	placer(b, Vector2(a.pos.x + 1.0, a.pos.z))
	a.inventaire = {"Item_Res_Bois": 8}
	sim.donner_a(a.inventaire, "Item_Out_HachePierre", 1, "belle")
	act(a, "lacher", ["Item_Res_Bois", -1, 6])
	act(a, "lacher", ["", int(Inventaire.exemplaires(a.inventaire)[0].u), 1])
	var l: Array = sim.structures.values().filter(func(s): return s.type == "ballot")
	ok("Un seul ballot, avec les deux objets", l.size() == 1 and int(l[0].contenu.Item_Res_Bois) == 6 and int(a.inventaire.Item_Res_Bois) == 2, refus(a))
	var karma := float(b.karma)
	act(b, "retirer", [int(l[0].id), Donnees.objets.keys().find("Item_Out_HachePierre"), 1])
	ok("N'importe qui le ramasse, sans vol", Inventaire.exemplaires(b.inventaire).size() == 1 and Inventaire.exemplaires(b.inventaire)[0].q == "belle" and float(b.karma) == karma, refus(b))
	act(b, "retirer", [int(l[0].id), Donnees.objets.keys().find("Item_Res_Bois"), 6])
	sim.charge.chaque_seconde()
	ok("Vide, il disparaît", not sim.structures.has(int(l[0].id)))


func _vehicule() -> void:
	titre("Brouette et charrette")
	var a := porteur()
	a.inventaire = {"Item_Res_Planche": 6, "Item_Res_Poutre": 2, "Item_Res_Corde": 1}
	var p := Vector2(a.pos.x + 1.5, a.pos.z)
	sim._construire(a, "brouette", p.x, p.y, 0.0)
	var l: Array = sim.structures.values().filter(func(s): return s.type == "brouette")
	ok("On fabrique une brouette", l.size() == 1, refus(a))
	if l.is_empty():
		return
	var br: Dictionary = l[0]
	a.inventaire = {"Item_Res_Pierre": 60}
	act(a, "deposer", [int(br.id), Donnees.objets.keys().find("Item_Res_Pierre"), 60])
	ok("Elle porte 80 kg", Charge.poids(br.contenu) <= 80.0 and Charge.poids(br.contenu) > 60.0, "%.0f kg" % Charge.poids(br.contenu))
	a.inventaire = {}
	act(a, "vehicule", [int(br.id)])
	ok("Prendre les poignées", int(a.get("tire", 0)) == int(br.id) and int(br.tireur) == a.id, refus(a))
	ok("On ne court pas avec, et on va moins vite", not sim.charge.peut_courir(a) and float(a.vitesse_charge) < 0.8, str(a.vitesse_charge))
	var avant := Vector2(br.x, br.z)
	a.pos = m.position_3d(a.pos.x + 4.0, a.pos.z)
	sim.charge.chaque_seconde()
	ok("Elle suit", Vector2(br.x, br.z).distance_to(avant) > 2.0)
	var b := porteur(2, "Bruno")
	placer(b, Vector2(br.x, br.z))
	act(b, "vehicule", [int(br.id)])
	ok("Un seul à la fois", refus(b).contains("pousse"), refus(b))
	act(a, "vehicule", [int(br.id)])
	ok("La lâcher", not a.has("tire") and not br.has("tireur"))
	var karma := float(b.karma)
	act(b, "vehicule", [int(br.id)])
	ok("Emmener celle d'un autre, c'est du vol", float(b.karma) < karma and b.has("tire"))
	sim.retirer_joueur(b.id)
	ok("Celui qui part la lâche", not br.has("tireur"))
	ok("La charrette porte plus, mais va moins vite", float(Donnees.charges.vehicules.charrette.capacite) > 80.0 and float(Donnees.charges.vehicules.charrette.vitesse_vide) < float(Donnees.charges.vehicules.brouette.vitesse_vide))


func _donnees() -> void:
	titre("Données")
	var sans := Donnees.objets.keys().filter(func(o): return not Donnees.objets[o].has("poids"))
	ok("Tous les objets ont un poids", sans.is_empty(), str(sans))
