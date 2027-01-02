extends BaseTest
## Retours de test du 2 janvier : ce qui se traversait ne se traverse plus (arbres, rochers, filons), on marche sur les ponts au lieu
## d'y nager, et chaque maison de la ville a une cheminée sous son conduit. Lancer : godot --headless res://tests/test_solides.tscn


func _ready() -> void:
	carte = "val"
	preparer()
	nom_test = "SOLIDES"
	var t0 := Time.get_ticks_msec()
	for f in [_troncs, _ponts, _ramasser, _cheminees]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


func marcher(j: Dictionary, dir: Vector2, n: int, course := false) -> Vector3:
	for i in n:
		sim._recevoir_entree(j, j.dernier_seq + 1 + j.entrees.size(), dir, course)
		sim._appliquer_entrees(j)
	return j.pos


func plat(r: Array) -> bool:
	for k in 8:
		var p := Vector2(r[2], r[3]) + Vector2.from_angle(TAU * k / 8.0) * 4.0
		if m.profondeur_eau(p.x, p.y) > -0.2 or absf(m.hauteur(p.x, p.y) - m.hauteur(r[2], r[3])) > 1.2 or not sim.batiments.segment_libre(Vector2(r[2], r[3]), p):
			return false
	return true


func _troncs() -> void:
	titre("Troncs, rochers et filons")
	var j := joueur(1, "Cogne", Vector2(500, 600))
	j.inventaire = {}
	for type in ["chene", "pin", "rocher"]:
		var pire := INF
		var bloque := 0
		var faits := 0
		for r in m.ressources:
			if r[1] != type or not plat(r) or faits >= 40:
				continue
			faits += 1
			var o := Vector2(r[2], r[3])
			for a in [0.0, 1.3, 2.9, 4.4]:
				var d := Vector2.from_angle(a)
				placer(j, o - d * 3.4)
				j.jauges.energie = 100.0
				var cercles := Obstacles.cercles(r)
				for k in 70:
					marcher(j, d, 1, k % 2 == 0)
					for c in cercles:
						pire = minf(pire, Vector2(j.pos.x, j.pos.z).distance_to(Vector2(c[0], c[1])) - float(c[2]))
				if (Vector2(j.pos.x, j.pos.z) - o).dot(d) < 0.8:
					bloque += 1
		ok("On n'entre plus dans : %s" % type, faits > 5 and pire > 0.2, "au plus près : %.2f m de l'écorce, %d essayés" % [pire, faits])
		ok("… et l'on glisse autour au lieu de rester collé", bloque <= faits * 4 / 50, "%d arrêts sur %d" % [bloque, faits * 4])
	# abattu, il ne gêne plus
	var t: Array = m.ressources.filter(func(r): return r[1] == "pin" and plat(r))[3]
	sim.ressources[int(t[0])].repousse_a = sim.temps + 900.0
	placer(j, Vector2(t[2] - 3.0, t[3]))
	var pres := INF
	for k in 60:
		marcher(j, Vector2(1, 0), 1)
		pres = minf(pres, Vector2(j.pos.x, j.pos.z).distance_to(Vector2(t[2], t[3])))
	ok("Abattu, on passe où il était", pres < 0.25, "%.2f m" % pres)
	# il repousse sur quelqu'un : on peut sortir
	placer(j, Vector2(t[2] + 0.05, t[3]))
	sim.ressources[int(t[0])].repousse_a = -1.0
	marcher(j, Vector2(1, 0), 40)
	ok("S'il repousse là où l'on se tient, on en sort", float(j.pos.x) - float(t[2]) > 0.8, "%.2f m" % (float(j.pos.x) - float(t[2])))
	# la récolte reste à portée, de tous les côtés
	var loin := 0
	for r in m.ressources:
		if str(r[1]) in ["pin", "chene", "rocher"]:
			for c in Obstacles.cercles(r):
				if Vector2(r[2], r[3]).distance_to(Vector2(c[0], c[1])) + float(c[2]) + Obstacles.GENS > float(R.actions.portee_recolte) + 0.6:
					loin += 1
	ok("Du pied de chacun, on peut encore le récolter", loin == 0, "%d trop gros" % loin)
	# le client prédit le même pas que le serveur
	var ec := EtatClient.new()
	Capitale.installer(ec.batiments, m)
	ec.batiments.obstacles = Obstacles.new(m, func(id): return not ec.epuisees.has(id))          # comme à l'arrivée du monde
	var r0: Array = m.ressources.filter(func(r): return r[1] == "chene" and plat(r))[2]
	placer(j, Vector2(r0[2] - 2.5, r0[3] + 0.1))
	var p: Vector3 = j.pos
	var q: Vector3 = j.pos
	for k in 40:
		p = Regles.deplacer(m, R, p, Vector2(1, 0), false, 1.0, sim.batiments)
		q = Regles.deplacer(m, R, q, Vector2(1, 0), false, 1.0, ec.batiments)
	ok("Le client et le serveur tournent pareil autour d'un tronc", p.distance_to(q) < 0.001 and p.x > float(r0[2]) + 0.8, "%s / %s" % [p, q])


func _ponts() -> void:
	titre("Ponts")
	var P: Dictionary = Donnees.capitale.ponts[0]
	var c := Vector2(float(P.x), float(P.z))
	var j := joueur(1, "Passant", c - Vector2(float(P.long) * 0.5 + 4.0, 0))
	j.inventaire = {}
	var nage := false
	var bas := INF
	var pas := 0
	while j.pos.x < c.x + float(P.long) * 0.5 + 3.0 and pas < 900:
		marcher(j, Vector2(1, 0), 1)
		pas += 1
		if absf(j.pos.x - c.x) < float(P.long) * 0.4:
			nage = nage or Regles.nage(m, sim.batiments, j.pos.x, j.pos.z, int(j.get("etage", 0)))
			bas = minf(bas, j.pos.y - m.niveau(j.pos.x, j.pos.z))
	ok("On traverse le Pont de la Ville à pied", pas < 900 and not nage, "%d pas, %.1f m au-dessus de l'eau au plus bas" % [pas, bas])
	ok("… au-dessus de l'eau", bas > 0.5)
	placer(j, c)
	ok("Du tablier, on ne peut pas boire", not Regles.eau_a_boire(m, sim.batiments, Vector3(c.x, sim.batiments.hauteur(c.x, c.y, 0), c.y), 0, 3.0) and m.eau_proche(c.x, c.y, 3.0))
	ok("On ne se mouille pas : la torche reste allumée", not sim.lumieres._mouillee(j))
	var nagent := 0
	for dx in range(-20, 21):
		for dz in [-30.0, -24.0, -20.0, -12.0, -5.0, 5.0, 12.0, 15.0, 20.0, 25.0]:
			if Regles.nage(m, sim.batiments, c.x + dx, c.y + dz, 0):
				nagent += 1
	ok("À côté du pont, on nage toujours", nagent > 4, "%d points" % nagent)
	ok("Dessous (à la barque), c'est encore de l'eau", m.profondeur_eau(c.x, c.y) > 1.0)


func _ramasser() -> void:
	titre("Bois mort et cailloux")
	var b := m.menues.filter(func(r): return r[1] == "branche")
	var k := m.menues.filter(func(r): return r[1] == "cailloux")
	ok("Il y en a par toute la vallée", b.size() > 300 and k.size() > 150, "%d branches, %d tas de cailloux" % [b.size(), k.size()])
	ok("Chaque numéro est unique", m.menues.map(func(r): return r[0]).all(func(i): return sim.ressources.has(int(i))))
	var v := m.point("village") if Donnees.regles.has("village") else Vector2.ZERO
	var d := func(l: Array) -> float: return l.map(func(r): return Vector2(r[2], r[3]).distance_to(v)).min()
	ok("Pas trop loin du village où l'on commence", d.call(b) < 90.0 and d.call(k) < 130.0, "%.0f m et %.0f m" % [d.call(b), d.call(k)])
	# du réveil à la première hache, à mains nues
	var j := joueur(1, "Naufragé", v)
	j.inventaire = {}
	var prendre := func(l: Array, objet: String, combien: int) -> void:
		for r in l:
			if int(j.inventaire.get(objet, 0)) >= combien:
				return
			placer(j, Vector2(r[2] + 0.7, r[3]))
			j.jauges.energie = 100.0
			sim.temps += 3.0
			for z in 6:
				sim.temps += 2.0
				sim._recolter(j, int(r[0]))
	prendre.call(b, "Item_Res_Bois", 2)
	prendre.call(k, "Item_Res_Pierre", 2)
	prendre.call(m.ressources.filter(func(r): return str(r[1]) == "buisson_baies"), "Item_Res_Fibre", 3)
	sim.temps += 5.0
	sim._fabriquer(j, "corde")
	sim.temps += 5.0
	sim._fabriquer(j, "hache_pierre")
	ok("Bois mort, cailloux, fibres : de quoi tailler sa hache sans outil", int(j.inventaire.get("Item_Out_HachePierre", 0)) == 1, str(j.inventaire) + str(res.refus(1)))


func _cheminees() -> void:
	titre("Cheminées")
	var sans := {}
	var avec := 0
	var gene := []
	var couche := 0.0
	var nus := []
	var j := joueur(1, "Frileux", Vector2(430, 520))
	var traverse := []
	for s in sim.structures.values():
		if s.type != "batiment" or not s.get("ville", false):
			continue
		var a := Atres.de(s)
		if a.is_empty():
			sans[str(s.plan)] = int(sans.get(str(s.plan), 0)) + 1
			continue
		avec += 1
		couche = maxf(couche, (a.sortie as Vector2).distance_to(a.o))
		var d := Atres.devant(s)
		for x in sim.structures.values():
			if x.type != "batiment" and Vector2(float(x.x), float(x.z)).distance_to(d) < 1.1:
				gene.append("%s devant le feu de %s" % [x.type, s.nom])
		for x in sim.joueurs.values():
			if x.id != 1 and Vector2(x.pos.x, x.pos.z).distance_to(d) < 0.8:
				gene.append("%s devant le feu de %s" % [x.nom, s.nom])
		# on ne marche pas dans le feu, à aucun étage
		var dedans: Vector2 = Atres.au_monde(s, a.o + a.d * 0.3)
		for n in int(a.niveaux):
			var y := float(s.base_y) + 3.0 * n
			if not sim.batiments.bloque(Vector3(d.x, y, d.y), dedans, n):
				traverse.append([s.plan, n])
		if not sim.batiments.bloque(Vector3(d.x, float(s.base_y), d.y), d, 0) and not Atres.proche(sim.batiments, Vector3(d.x, float(s.base_y), d.y), 2.0):
			nus.append(s.plan)
	ok("Les maisons de la ville ont un foyer", avec >= 75, "%d avec, sans : %s" % [avec, sans])
	ok("Rien ni personne n'est posé dedans ni devant", gene.is_empty(), str(gene.slice(0, 6)))
	ok("Le conduit arrête, à chaque étage", traverse.is_empty(), str(traverse.slice(0, 6)))
	ok("On s'y chauffe et on y cuit, depuis la pièce", nus.is_empty(), str(nus))
	ok("Il ne se couche pas de plus de quatre mètres", couche < 4.3, "%.2f m" % couche)
	var s0: Dictionary = sim.structures.values().filter(func(x): return x.type == "batiment" and not Atres.de(x).is_empty())[0]
	var d0 := Atres.devant(s0)
	j.pos = Vector3(d0.x, float(s0.base_y), d0.y)
	ok("Le serveur tient le feu pour proche", sim.lumieres.feu_proche(j.pos, 2.0))
	j.pos.y += 3.0
	ok("… mais pas depuis l'étage", not sim.lumieres.feu_proche(j.pos, 2.0))
