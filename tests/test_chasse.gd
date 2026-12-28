extends BaseTest
## Lot 6 : arc et flèches, pièges, pêche, nage, barque, saut et chute, nouvelles espèces.
## Lancer : godot --headless res://tests/test_chasse.tscn


func _ready() -> void:
	preparer()
	nom_test = "CHASSE"
	var t0 := Time.get_ticks_msec()
	for f in [_especes, _arc, _arc_refus, _pieges, _nage, _barque, _peche, _saut, _chutes]:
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


func chasseur(ou: Vector2) -> Dictionary:
	var j := joueur(1, "Aude", ou)
	j.inventaire = {}
	j.equipement = {}
	sim.donner_a(j.inventaire, "Item_Arm_Arc", 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire)[0].u))
	sim.donner_a(j.inventaire, "Item_Mun_Fleche", 20)
	return j


func bete(espece: String) -> Dictionary:
	for j in sim.joueurs.values():
		if j.has("bete") and j.bete.espece == espece:
			return j
	return {}


## Un coin plat et dégagé : pas d'arbre à moins de 6 m du segment de 20 m vers l'est.
func clairiere() -> Vector2:
	for z in range(60, 460, 6):
		for x in range(330, 470, 6):
			var ok_ := true
			for d in range(0, 24, 3):
				if m.profondeur_eau(x + d, z) > -1.0 or absf(m.hauteur(x + d, z) - m.hauteur(x, z)) > 0.6:
					ok_ = false
			if ok_ and sim.ressources.values().all(func(r): return r.z < z - 4 or r.z > z + 4 or r.x < x - 4 or r.x > x + 26):
				return Vector2(x, z)
	return Vector2.INF


func eau(prof_min: float) -> Vector2:
	for z in range(400, 470, 2):
		for x in range(270, 340, 2):
			if m.profondeur_eau(x, z) > prof_min:
				return Vector2(x, z)
	return Vector2.INF


func pas(j: Dictionary, dir: Vector2, n: int, course := false) -> void:
	for k in n:
		j.credit = 6.0
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
		sim.temps += Regles.PAS
		sim._appliquer_entrees(j)


func _especes() -> void:
	titre("Bestiaire")
	for e in ["lievre", "belette", "blaireau", "rat", "raton", "herisson", "cerf", "loup"]:
		ok("Il y a : %s" % e, not bete(e).is_empty())
	var sans: Array = Donnees.faune.especes.keys().filter(func(e): return not Donnees.faune.especes[e].forme.has("L"))
	ok("Toutes les espèces ont leur forme", sans.is_empty(), str(sans))
	# le hérisson ne se sauve pas : il se roule en boule tant qu'on est près
	var c := clairiere()
	var j := chasseur(c)
	var h := bete("herisson")
	h.pos = m.position_3d(c.x + 1.5, c.y)
	h.bete.zone = c
	while absf(Regles.heure(sim.temps, sim.R.duree_jour) - 23.0) > 0.5:      # la nuit
		sim.temps += 5.0
	h.bete.prochain = 0.0
	var d: Dictionary = sim.faune.penser(h)
	ok("Le hérisson se roule en boule quand on approche", h.bete.get("en_boule", false) and d.dir == Vector2.ZERO)
	j.pos = m.position_3d(c.x + 20.0, c.y)
	sim.temps += 5.0
	sim.faune.penser(h)
	ok("On s'éloigne : il se déroule", not h.bete.get("en_boule", false))


func _arc() -> void:
	titre("Tirer à l'arc")
	var c := clairiere()
	var j := chasseur(c)
	var b := bete("biche")
	b.pos = m.position_3d(c.x + 14.0, c.y)
	var vie := float(b.bete.vie)
	var o: Vector3 = j.pos + Vector3(0, 1.5, 0)
	# viser un peu haut : la flèche tombe
	var but: Vector3 = b.pos + Vector3(0, 0.75, 0)
	var touche := false
	for essai in 8:
		b.pos = m.position_3d(c.x + 14.0, c.y)
		var d := (but - o)
		d.y += 9.8 * 0.5 * pow(d.length() / 34.0, 2.0)
		d = d.normalized()
		act(j, "tirer", [d.x, d.y, d.z, 1.0])
		if not sim.joueurs.has(b.id) or float(b.bete.vie) < vie:
			touche = true
			break
	ok("À 14 m, un tir bien ajusté touche", touche, refus(j))
	ok("La biche fuit (ou tombe)", not sim.joueurs.has(b.id) or float(b.bete.fuite_jusqua) > sim.temps)
	ok("Une flèche dépensée par tir", int(j.inventaire.get("Item_Mun_Fleche", 0)) < 20)
	ok("Le vol est envoyé aux clients", res.evenements(1, "tir").size() == 1)
	ok("Le métier de chasse progresse", float(j.niveaux.get("chasse", 0.0)) > 0.0 or not "chasse" in j.talents)
	var haut := sim.chasse.trajectoire(o, Vector3(0, 30, 0), 1)
	ok("Une flèche retombe", float(haut.t) > 1.0)
	# un arbre arrête la flèche
	var arbre: Array = ressource("pin")
	var pa := Vector2(arbre[2], arbre[3])
	var de := m.position_3d(pa.x - 5.0, pa.y) + Vector3(0, 1.5, 0)
	var vers := (m.position_3d(pa.x, pa.y) + Vector3(0, 1.4, 0) - de).normalized() * 30.0
	var r := sim.chasse.trajectoire(de, vers, 1)
	ok("Un arbre arrête la flèche", Vector2(r.p.x, r.p.z).distance_to(pa) < 1.2, "%.1f m" % Vector2(r.p.x, r.p.z).distance_to(pa))
	# plantée, on la reprend
	sim.chasse._planter(j.pos + Vector3(1, 0, 0), Vector3.RIGHT)
	var f: Dictionary = sim.structures.values().filter(func(s): return s.type == "fleche").back()
	var n := int(j.inventaire.get("Item_Mun_Fleche", 0))
	act(j, "ramasser_fleche", [int(f.id)])
	ok("On reprend une flèche plantée", int(j.inventaire.Item_Mun_Fleche) == n + 1 and not sim.structures.has(int(f.id)))


func _arc_refus() -> void:
	titre("Conditions du tir")
	var c := clairiere()
	var j := chasseur(c)
	j.inventaire = {}
	act(j, "tirer", [1.0, 0.0, 0.0, 1.0])
	ok("Sans flèche, non", refus(j).contains("flèche"))
	j.equipement = {}
	act(j, "tirer", [1.0, 0.0, 0.0, 1.0])
	ok("Sans arc, non", refus(j).contains("arc"))
	var ami := joueur(2, "Bruno", c + Vector2(6, 0))
	var r := sim.chasse.trajectoire(j.pos + Vector3(0, 1.3, 0), Vector3(30, 0, 0), 1)
	ok("On ne blesse pas les autres joueurs", not r.has("cible") and ami.jauges.vie == 100.0)


func _pieges() -> void:
	titre("Pièges")
	var b := bete("lievre")
	var z: Vector2 = b.bete.zone
	var j := joueur(1, "Aude", z + Vector2(3, 0))
	j.inventaire = {"Item_Res_Corde": 2, "Item_Res_Bois": 1, "Item_Ali_Navet": 2}
	var pose := Vector2.INF
	for k in 24:
		var q := Vector2(j.pos.x, j.pos.z) + Vector2.from_angle(TAU * k / 12.0) * (2.0 + k * 0.1)
		if Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, j.pos, "collet", q.x, q.y, sim.prevot.cad, j.cle) == "":
			pose = q
			break
	sim._construire(j, "collet", pose.x, pose.y, 0.0)
	var l: Array = sim.structures.values().filter(func(s): return s.type == "collet")
	ok("Un collet se pose hors de toute parcelle", l.size() == 1, refus(j))
	var s: Dictionary = l[0]
	b.pos = m.position_3d(s.x + 6.0, s.z)
	b.bete.prochain = 0.0
	placer(j, Vector2(s.x, s.z) + Vector2(1, 1))
	sim._action_ext(j, "examiner", [int(s.id)])
	ok("On l'appâte depuis son menu", res.dialogue(1).get("choix", []).any(func(c): return c.type == "piege_appater"), str(res.dialogue(1)))
	act(j, "piege_appater", [int(s.id), "Item_Ali_Navet"])
	ok("L'appât est pris dans le sac", int(j.inventaire.Item_Ali_Navet) == 1 and s.appat == "Item_Ali_Navet", refus(j))
	var dec := sim.faune.penser(b)
	ok("Tant qu'on est là, le lièvre se sauve", dec.course)
	placer(j, Vector2(s.x, s.z) + Vector2(40, 0))
	b.pos = m.position_3d(s.x + 5.0, s.z)
	b.bete.fuite_jusqua = 0.0
	for k in 400:
		if str(s.get("prise", "")) != "":
			break
		sim.temps += 0.5
		b.bete.prochain = 0.0
		var d2 := sim.faune.penser(b)
		b.pos = Regles.deplacer(m, R, b.pos, d2.dir, false, 6.0, sim.batiments, 0)
	ok("Seul, il va vers l'appât et se fait prendre", str(s.get("prise", "")) == "lievre" and not sim.joueurs.has(b.id))
	placer(j, Vector2(s.x, s.z) + Vector2(1, 0))
	act(j, "piege_relever", [int(s.id)])
	ok("Relever le piège donne la prise", int(j.inventaire.get("Item_Ali_ViandeCrue", 0)) == 2 and str(s.prise) == "", refus(j))
	act(j, "piege_demonter", [int(s.id)])
	ok("On le démonte", not sim.structures.has(int(s.id)) and int(j.inventaire.Item_Res_Corde) == 2)


func _nage() -> void:
	titre("Nager")
	var e := eau(1.3)
	var j := joueur(1, "Aude", e)
	j.inventaire = {}
	sim.charge.maj(j)
	ok("Un joueur sait nager", sim.eau.mode(j) == 1)
	j.jauges.endurance = 100.0
	pas(j, Vector2(1, 0), 20)
	ok("Dans l'eau profonde : il nage, à la surface", j.etat == "nage" and absf(j.pos.y - maxf(m.hauteur(j.pos.x, j.pos.z), m.niveau_eau - 1.0)) < 0.05, "%s %.2f" % [j.etat, j.pos.y])
	ok("Il avance, lentement", absf(j.pos.x - e.x) > 0.8 and absf(j.pos.x - e.x) < 2.6, "%.2f m" % absf(j.pos.x - e.x))
	ok("Nager essouffle", float(j.jauges.endurance) < 97.0, str(j.jauges.endurance))
	ok("Il est trempé : il a plus froid", sim.meteo.ressentie(j) < sim.meteo.temperature_air(j.pos) + 0.1)
	j.jauges.endurance = 0.0
	var vie := float(j.jauges.vie)
	pas(j, Vector2.ZERO, 40)
	ok("À bout de souffle, on se noie peu à peu", float(j.jauges.vie) < vie - 5.0, str(j.jauges.vie))
	j.inventaire = {"Item_Res_Pierre": 40}
	sim.charge.maj(j)
	ok("Trop chargé, on ne nage pas", sim.eau.mode(j) == 0)
	ok("Les bêtes et les villageois n'entrent toujours pas dans l'eau profonde", sim.eau.mode(bete("cerf")) == 0)


func _barque() -> void:
	titre("Barque")
	var bord := Vector2.INF
	for x in range(240, 300):
		if m.profondeur_eau(x, 440) < 0.1 and m.profondeur_eau(x + 5, 440) > 0.5:
			bord = Vector2(x, 440)
	var j := joueur(1, "Aude", bord)
	j.talents.append("menuiserie")
	j.inventaire = {"Item_Res_Planche": 18, "Item_Res_Poutre": 4, "Item_Res_Corde": 3}
	var r := Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, j.pos, "barque", bord.x - 4, bord.y, sim.prevot.cad, j.cle)
	ok("Une barque ne se pose pas à terre", r.contains("eau"), r)
	sim._construire(j, "barque", bord.x + 5.0, bord.y, 0.0)
	var l: Array = sim.structures.values().filter(func(s): return s.type == "barque")
	ok("Elle se met à l'eau", l.size() == 1, refus(j))
	var b: Dictionary = l[0]
	placer(j, bord + Vector2(2, 0))
	act(j, "vehicule", [int(b.id)])
	ok("Monter dedans", j.has("barque") and sim.eau.mode(j) == 2, refus(j))
	pas(j, Vector2(1, 0), 60)
	ok("Ramer", j.etat == "rame" and j.pos.x > b.x + 3.0 and absf(j.pos.y - (m.niveau_eau - 0.1)) < 0.01, "%.1f" % (j.pos.x - float(b.x)))
	sim.charge.chaque_seconde()
	ok("La barque suit", absf(float(b.x) - j.pos.x) < 0.1)
	act(j, "vehicule", [int(b.id)])
	ok("Au milieu du lac, on ne débarque pas", refus(j).contains("rive"), refus(j))
	pas(j, Vector2(-1, 0), 200)
	var x_min: float = j.pos.x
	ok("Elle s'arrête au bord", m.profondeur_eau(x_min, j.pos.z) >= 0.34)
	act(j, "vehicule", [int(b.id)])
	ok("Débarquer sur la rive", not j.has("barque") and m.profondeur_eau(j.pos.x, j.pos.z) < 0.15 and not b.has("tireur"), refus(j))


func _peche() -> void:
	titre("Pêche")
	var bord := Vector2.INF
	for x in range(240, 300):
		if m.profondeur_eau(x, 440) < 0.1 and m.profondeur_eau(x + 3, 440) > 0.5:
			bord = Vector2(x, 440)
	var j := joueur(1, "Aude", bord)
	j.angle = PI / 2.0
	act(j, "pecher", [])
	ok("Il faut une canne", refus(j).contains("canne"))
	sim.donner_a(j.inventaire, "Item_Out_Canne", 1)
	j.angle = -PI / 2.0
	act(j, "pecher", [])
	ok("Il faut se tourner vers l'eau", refus(j).contains("eau"), refus(j))
	j.angle = PI / 2.0
	act(j, "pecher", [])
	ok("Lancer la ligne", j.has("peche") and j.etat == "peche", refus(j))
	act(j, "pecher", [])
	ok("Ferrer trop tôt : rien", refus(j).contains("tôt") and not j.has("peche"), refus(j))
	var pris := 0
	for k in 12:
		j.jauges.energie = 100.0
		act(j, "pecher", [])
		sim.temps = float(j.peche.mord) - 0.5
		res.vider()
		sim._action_ext(j, "pecher", []) if false else null
		sim.temps = float(j.peche.mord) + 0.4
		sim.eau.chaque_tick()
		if k == 0:
			ok("Ça mord : le joueur est prévenu", res.evenements(1, "peche").any(func(e): return e.etat == "touche"))
		sim._action_ext(j, "pecher", [])
	for o in ["Item_Ali_Truite", "Item_Ali_Carpe", "Item_Ali_Brochet"]:
		pris += int(j.inventaire.get(o, 0))
	ok("Ferrer à temps : du poisson, le plus souvent", pris >= 6, "%d prises sur 12" % pris)
	act(j, "pecher", [])
	pas(j, Vector2(-1, 0), 3)
	ok("Bouger arrête la pêche", not j.has("peche"))


func _saut() -> void:
	titre("Sauter")
	var j := joueur(1, "Aude", point_plat_sec(Vector2(150, 330)))
	var p: Vector3 = j.pos
	act(j, "sauter", [0.0])
	pas(j, Vector2.ZERO, 2)
	ok("Un saut sur place", j.etat == "saut" and j.pos.distance_to(p) < 0.01, j.etat)
	pas(j, Vector2.ZERO, 20)
	ok("…qui retombe", j.etat == "repos", j.etat)
	j.jauges.endurance = 2.0
	act(j, "sauter", [0.0])
	ok("Essoufflé, non", refus(j).contains("essoufflé"))


func _chutes() -> void:
	titre("Tomber des murailles")
	ok("Moins de 2,6 m : sans mal", Eau.degats_chute(2.0, false, 0.0) == 0.0)
	ok("Plus c'est haut, plus ça fait mal", Eau.degats_chute(3.0, false, 0.0) < Eau.degats_chute(6.0, false, 0.0))
	ok("Du rempart (10 m) : gravement blessé, pas forcément mort", Eau.degats_chute(9.0, false, 0.0) > 60.0 and Eau.degats_chute(9.0, false, 0.0) < 100.0, str(Eau.degats_chute(9.0, false, 0.0)))
	ok("L'eau amortit", Eau.degats_chute(9.0, true, 0.0) < 10.0)
	var r: Array = Donnees.capitale.ronde
	var k := 3
	var p := (Vector2(float(r[k][0]), float(r[k][1])) + Vector2(float(r[k + 1][0]), float(r[k + 1][1]))) * 0.5
	var j := joueur(1, "Aude", p)
	j.etage = int(Donnees.capitale.etage_ronde)
	j.pos = Vector3(p.x, float(Donnees.capitale.sommet), p.y)
	var dehors := (p - Capitale.centre()).normalized()
	act(j, "sauter", [atan2(dehors.x, dehors.y)])
	var q := Vector2(j.pos.x, j.pos.z)
	ok("Sauter du chemin de ronde vers l'extérieur", j.has("chute") and int(j.etage) == 0 and not Capitale.dedans(q) and not Capitale.dans_mur(q), refus(j))
	ok("Les autres voient la chute", res.evenements(1, "chute").size() == 1)
	var vie := float(j.jauges.vie)
	pas(j, Vector2(1, 0), 4)
	ok("En l'air, on ne marche pas", Vector2(j.pos.x, j.pos.z).distance_to(q) < 0.01)
	pas(j, Vector2.ZERO, 60)
	ok("À l'arrivée : blessure selon la hauteur", float(j.jauges.vie) < vie - 20.0, "%.0f -> %.0f" % [vie, j.jauges.vie])
	ok("…et on boite un moment", sim.eau.facteur_boite(j) < 1.0 and not sim.charge.peut_courir(j))
	sim.temps += 200.0
	ok("Puis ça passe", sim.eau.facteur_boite(j) == 1.0)
	j.etage = int(Donnees.capitale.etage_ronde)
	j.pos = Vector3(p.x, float(Donnees.capitale.sommet), p.y)
	j.jauges.endurance = 100.0
	act(j, "sauter", [atan2(-dehors.x, -dehors.y)])
	ok("Vers la ville aussi", j.has("chute") and Capitale.dedans(Vector2(j.pos.x, j.pos.z)), refus(j))
