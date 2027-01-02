extends BaseTest
## Atelier de couture (1er janvier) : patrons, teintures, fournitures, objet cousu, motifs des joueurs, et formes sur tous les corps.


func _ready() -> void:
	preparer()
	nom_test = "COUTURE"
	var t0 := Time.get_ticks_msec()
	for f in [_patrons, _teintures, _teinture_comptee, _atelier, _motifs, _formes]:
		f.call()
	await _mannequin()
	bilan(t0)


func _modele(k: int) -> Dictionary:
	return Patrons.valider(Donnees.couture.modeles[k])


func _patrons() -> void:
	titre("Patrons")
	var M: Array = Donnees.couture.modeles
	ok("Les patrons du métier sont tous lisibles (%d)" % M.size(), M.all(func(m): return not Patrons.valider(m).is_empty()))
	ok("Vérifier deux fois ne change rien", M.all(func(m): return Patrons.valider(Patrons.valider(m)) == Patrons.valider(m)))
	ok("… ni passer par le réseau ou la sauvegarde", M.all(func(m): return Patrons.valider(JSON.parse_string(JSON.stringify(Patrons.valider(m)))) == Patrons.valider(m)))
	for faux in [null, 3, "x", [], {}, {"genre": "chapeau"}]:
		ok("Refusé : %s" % str(faux), Patrons.valider(faux).is_empty())
	var fou := Patrons.valider({"genre": "haut", "nom": "x".repeat(300), "f": {"long": 99, "encolure": "zz", "m_long": NAN, "inconnu": 3}, "tissus": [{"m": "adamantium"}, {"m": "toile", "c": {"garance": 900, "guede": -4, "m": "zz"}, "motif": {"id": "../../x"}}, 4, {"m": "laine"}, {"m": "laine"}, {"m": "laine"}],
		"zones": {"corps": 77, "mi": -50}, "bords": {"encolure": {"g": "galon", "l": INF, "motif": 5, "c": 3}, "cheville": {"g": "galon"}, "poignet": 3}, "orne": [{"o": "bouton", "z": "corps", "a": 1e9, "h": -4, "e": 1000}, {"o": "zz"}, 5, {"o": "perle", "bord": "ourlet", "pas": 0.0001}], "embleme": {"id": "x"}})
	ok("Un patron trafiqué est remis dans les clous", float(fou.f.long) == 1.0 and not fou.f.has("encolure") and not fou.f.has("inconnu") and fou.tissus.size() == 3 and int(fou.tissus[0].c.garance) == 9 and not fou.tissus[0].has("motif") and not fou.has("embleme") and (fou.nom as String).length() <= 32, str(fou))
	ok("… sans planter quand on le compte", not Patrons.cout(fou).is_empty() and Patrons.points_orne(fou) <= int(Donnees.couture.reglages.orne_points_max))
	var beaucoup := {"genre": "jupe", "tissus": [{"m": "toile"}], "orne": []}
	for k in 300:
		beaucoup.orne.append({"o": "perle", "bord": "ourlet", "pas": 0.012})
	ok("Pas plus de %d ornements en tout" % int(Donnees.couture.reglages.orne_points_max), Patrons.points_orne(Patrons.valider(beaucoup)) <= int(Donnees.couture.reglages.orne_points_max))
	ok("Une débutante coud une chemise simple, pas une robe de cour", Patrons.refus(Patrons.valider({"genre": "haut", "tissus": [{"m": "toile"}]}), 0.0) == "" and Patrons.refus(_modele(3), 9.0).contains("il faut"), Patrons.refus(_modele(3), 9.0))
	ok("Les niveaux ouvrent les choix un à un", Patrons.exigences(_modele(3))[0][0] >= 45.0 and Patrons.refus(_modele(3), 100.0) == "")
	var court: Dictionary = Patrons.valider({"genre": "haut", "f": {"long": 0.1}, "tissus": [{"m": "laine"}]})
	var long: Dictionary = Patrons.valider({"genre": "haut", "f": {"long": 1.0, "evase": 0.8}, "tissus": [{"m": "laine"}]})
	ok("Une robe longue et large prend plus d'étoffe, tient plus chaud, pèse plus", int(Patrons.cout(long).Item_Res_Drap) > int(Patrons.cout(court).Item_Res_Drap) and Patrons.notes(long).chaleur > Patrons.notes(court).chaleur and Patrons.notes(long).poids > Patrons.notes(court).poids)
	ok("La laine tient plus chaud que la toile, le cuir dure plus", Patrons.notes(court).chaleur > Patrons.notes(Patrons.valider({"genre": "haut", "f": {"long": 0.1}, "tissus": [{"m": "toile"}]})).chaleur and Patrons.notes(Patrons.valider({"genre": "haut", "tissus": [{"m": "cuir"}]})).durabilite > Patrons.notes(Patrons.valider({"genre": "haut", "tissus": [{"m": "laine"}]})).durabilite)
	ok("De la chemise à la robe de cour, la prestance monte", Patrons.notes(_modele(0)).prestance < Patrons.notes(_modele(1)).prestance and Patrons.notes(_modele(1)).prestance < Patrons.notes(_modele(2)).prestance and Patrons.notes(_modele(2)).prestance < Patrons.notes(_modele(3)).prestance,
		str([0, 1, 2, 3].map(func(k): return Patrons.notes(_modele(k)).prestance)))
	var bon := true
	for n in [0.0, 12.0, 30.0, 60.0, 100.0]:
		for k in 25:
			var h := AtelierCouture.au_hasard(n)
			if h.is_empty() or Patrons.refus(h, n) != "":
				bon = false
				print("   au hasard : ", n, " ", Patrons.refus(h, n))
	ok("Au hasard : toujours à la portée du couturier", bon)
	var manque := []
	for o in Patrons.cout(_modele(3)).keys() + Patrons.cout(_modele(5)).keys():
		if not Donnees.objets.has(o):
			manque.append(o)
	for g in ["matieres", "colorants", "mordants", "fils", "bords", "ornements"]:
		for k in Donnees.couture[g]:
			var o := str(Donnees.couture[g][k].get("objet", ""))
			if o != "" and not Donnees.objets.has(o):
				manque.append(o)
	ok("Toutes les fournitures existent", manque.is_empty(), str(manque))
	var introuvables := []
	for k in Donnees.couture.objets:
		if k.begins_with("Item_Vet") or Donnees.commerce.articles.get(k, {}).get("vend", false):
			continue
		if not Donnees.recettes.values().any(func(r): return r.get("produit", {}).has(k)) and not Donnees.cultures.cultures.values().any(func(c): return c.recolte.has(k)):
			introuvables.append(k)
	ok("… et toutes se trouvent, se cultivent, se fabriquent ou s'achètent", introuvables.is_empty(), str(introuvables))
	for g in [["motifs", ""], ["emblemes", "embleme_"], ["galons", "galon_"]]:
		ok("Chaque dessin a son image : %s" % g[0], Donnees.couture[g[0]].keys().all(func(k): return k == "uni" or ResourceLoader.exists("res://personnages/couture/motifs/%s%s.png" % [g[1], k])))


func _teintures() -> void:
	titre("Teintures")
	var c := func(r: Dictionary, m := "laine") -> Color: return Patrons.couleur(m, r)
	var bleu: Color = c.call({"guede": 4, "m": "alun"})
	var jaune: Color = c.call({"gaude": 4, "m": "alun"})
	var vert: Color = c.call({"guede": 3, "gaude": 4, "m": "alun"})
	var violet: Color = c.call({"guede": 3, "garance": 3, "m": "alun"})
	ok("Guède : bleu", bleu.b > bleu.r and bleu.b > bleu.g, bleu.to_html())
	ok("Gaude : jaune", jaune.r > jaune.b * 1.8 and jaune.g > jaune.b * 1.5, jaune.to_html())
	ok("Guède et gaude : vert", vert.g > vert.r and vert.g > vert.b, vert.to_html())
	ok("Guède et garance : violet sombre", violet.r > violet.g and violet.b > violet.g, violet.to_html())
	ok("Plus de doses : plus foncé", (c.call({"garance": 7, "m": "alun"}) as Color).get_luminance() < (c.call({"garance": 2, "m": "alun"}) as Color).get_luminance())
	ok("Sans mordant, la couleur reste pâle", (c.call({"garance": 5, "m": "aucun"}) as Color).get_luminance() > (c.call({"garance": 5, "m": "alun"}) as Color).get_luminance() + 0.03)
	var noir: Color = c.call({"galle": 6, "m": "fer"})
	ok("Noix de galle et fer : presque noir", noir.get_luminance() < 0.1 and noir.s < 0.5, noir.to_html())
	ok("La soie prend mieux que le cuir", (c.call({"guede": 4, "m": "alun"}, "soie") as Color).s > 0.3 and (c.call({"gaude": 5, "m": "alun"}, "cuir") as Color).get_luminance() < (c.call({"gaude": 5, "m": "alun"}, "soie") as Color).get_luminance())


func _atelier() -> void:
	titre("Atelier")
	nouvelle_sim()
	sim.ajouter_joueur(1, "Aude", Apparence.encoder(Apparence.defaut("f")), false, "", {})
	sim.ajouter_joueur(2, "Brun", Apparence.encoder(Apparence.defaut("m")), false, "", {})
	var j: Dictionary = sim.joueurs[1]
	var act := func(type: String, a: Array, qui := 1) -> String:
		sim.temps += 1.0
		res.vider()
		sim._action_ext(sim.joueurs[qui], type, a)
		var x := res.refus(qui)
		return str(x.back()) if not x.is_empty() else ""
	var chemise := Patrons.valider({"genre": "haut", "nom": "Chemise d'Aude", "f": {"long": 0.2}, "tissus": [{"m": "toile", "c": {"garance": 2, "m": "aucun"}}]})
	j.pos = sim.monde.position_3d(6.0, 6.0)
	ok("Loin d'un métier à tisser : non", act.call("cou_ouvrir", [-1]).contains("métier à tisser"))
	var poste: Dictionary = {}
	for p in sim.artisanat.postes_publics:
		if p.type == "metier_tisser":
			poste = p
	j.pos = sim.monde.position_3d(float(poste.x), float(poste.z))
	ok("Devant le métier du village, l'atelier s'ouvre", act.call("cou_ouvrir", [-1]) == "" and res.evenements(1, "couture").size() == 1)
	ok("Sans fournitures : il dit ce qui manque", act.call("cou_coudre", [JSON.stringify(chemise)]).contains("Il te manque"))
	var cout := Patrons.cout(chemise)
	for o in cout:
		sim.donner_a(j.inventaire, o, int(cout[o]) + 1)
	ok("Trop difficile : refusé", act.call("cou_coudre", [JSON.stringify(_modele(3))]).contains("il faut"))
	ok("Illisible : refusé", act.call("cou_coudre", ["{zz"]) != "" and act.call("cou_coudre", ["[]"]) != "" and act.call("cou_coudre", ["x".repeat(20000)]) != "")
	act.call("cou_coudre", [JSON.stringify(chemise)])
	var ex := Inventaire.exemplaires(j.inventaire, "Item_Vet_MesureHaut")
	ok("Avec ce qu'il faut : cousue", ex.size() == 1 and res.evenements(1, "couture_faite").size() == 1)
	if ex.is_empty():
		return
	var e: Dictionary = ex[0]
	ok("Les fournitures sont parties, au compte près", cout.keys().all(func(o): return int(j.inventaire.get(o, 0)) == 1), str(cout))
	ok("L'objet porte son nom, sa chaleur, son poids, sa prestance et un numéro de patron", e.titre == "Chemise d'Aude" and e.has("ch") and e.has("kg") and e.has("pr") and e.patron == "1", Inventaire.decrire(e))
	ok("… et n'emporte pas le dessin", JSON.stringify(e).length() < 320, str(JSON.stringify(e).length()))
	ok("Elle se porte, et l'apparence dit quel patron", act.call("equiper", [int(e.u)]) == "" and int(Apparence.decoder(j.skin).mesure.torse) == 1, j.skin)
	ok("Un autre joueur demande la coupe et la reçoit", act.call("cou_voir", ["1"], 2) == "" and res.evenements(2, "patron").size() == 1 and res.evenements(2, "patron")[0].p.nom == "Chemise d'Aude")
	ok("Un numéro inconnu ne donne rien", act.call("cou_voir", ["999"], 2) == "" and res.evenements(2, "patron").is_empty())
	ok("Elle tient chaud comme le dit le patron", absf(sim.chaleur_vetements(j) - float(e.ch) * (0.7 + 0.3 * Inventaire.effet(e.q, "force"))) < 0.01)
	act.call("desequiper", ["torse"])
	ok("Retirée, l'apparence redevient ordinaire", not Apparence.decoder(j.skin).has("mesure"), j.skin)
	e = Inventaire.exemplaires(j.inventaire, "Item_Vet_MesureHaut")[0]
	ok("Le poids du sac compte le sien", absf(Charge.poids({"Item_Vet_MesureHaut": 1, "_ex": [e]}) - float(e.kg)) < 0.001)
	ok("On repart de son patron", act.call("cou_ouvrir", [int(e.u)]) == "" and res.evenements(1, "couture")[0].p.nom == "Chemise d'Aude")
	e.d = 10.0
	sim.donner_a(j.inventaire, "Item_Res_Toile", 1)
	sim.donner_a(j.inventaire, "Item_Res_Corde", 1)
	ok("Elle se reprise", act.call("reparer", [int(e.u)]) == "" and float(e.d) == float(e.m), str(res.refus(1)))
	ok("Elle se vend d'après ce qu'elle vaut", sim.village._valeur_vente(j, "Item_Vet_MesureHaut", 1) >= 1)
	# le même patron, la même fiche
	var avant: int = sim.couture.patrons.size()
	for o in cout:
		sim.donner_a(j.inventaire, o, int(cout[o]))
	act.call("cou_coudre", [JSON.stringify(chemise)])
	ok("Le même patron ne se range pas deux fois", sim.couture.patrons.size() == avant and Inventaire.exemplaires(j.inventaire, "Item_Vet_MesureHaut").size() == 2)
	# essai libre
	sim.admin.role_pour_tous = "test"
	res.vider()
	ok("/mj couture : tout est permis, rien ne se dépense", sim.admin.executer(j, "couture") == "" and res.evenements(1, "couture").back().libre)
	var sac := int(j.inventaire.get("Item_Res_Velours", 0))
	ok("… une robe de cour d'un coup", act.call("cou_coudre", [JSON.stringify(_modele(3))]) == "" and Inventaire.exemplaires(j.inventaire, "Item_Vet_MesureHaut").size() == 3 and sac == 0)
	# sauvegarde
	var garde: Dictionary = JSON.parse_string(JSON.stringify(sim.couture.exporter()))
	var autre := Couture.new(sim)
	autre.importer(garde)
	ok("Rechargés, les patrons sont les mêmes", autre.patrons == sim.couture.patrons and autre.prochain == sim.couture.prochain)
	var id := autre.garder(sim.couture.patrons["1"])
	ok("… et toujours reconnus", id == "1", id)


func _motifs() -> void:
	titre("Motifs des joueurs")
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("f0e8d8"))
	for y in 64:
		for x in 64:
			if Vector2(x - 20, y - 20).length() < 12.0:
				img.set_pixel(x, y, Color("c03020"))
			elif Vector2(x - 46, y - 46).length() < 8.0:
				img.set_pixel(x, y, Color("2040a0"))
	var img_m := MotifsPerso.convertir(img)
	ok("Une image à deux couleurs sur un fond : un motif à deux couleurs", int(img_m.get("n", 0)) == 2, str(img_m.get("n")))
	var b := Couture.lire_motif(img_m)
	ok("… fond, rouge et bleu à leur place", b.size() == 128 * 128 and b[2 * 128 + 100] == 0 and b[40 * 128 + 40] == 3 and b[92 * 128 + 92] == 12, str([b[2 * 128 + 100], b[40 * 128 + 40], b[92 * 128 + 92]] if b.size() > 0 else []))
	var masque := Image.create(32, 32, false, Image.FORMAT_RGB8)
	masque.fill(Color.BLACK)
	masque.fill_rect(Rect2i(0, 0, 4, 32), Color(0, 0, 1))
	masque.fill_rect(Rect2i(8, 0, 12, 32), Color(0, 1, 0))
	masque.fill_rect(Rect2i(24, 0, 2, 32), Color(1, 0, 0))
	var c := Couture.lire_motif(MotifsPerso.convertir(masque))
	ok("Une image noire, rouge, verte, bleue garde l'ordre de ses couleurs", c.size() > 0 and c[64 * 128 + 8] == 48 and c[64 * 128 + 56] == 12 and c[64 * 128 + 100] == 3, str([c[64 * 128 + 8], c[64 * 128 + 56], c[64 * 128 + 100]] if c.size() > 0 else []))
	var uni := Image.create(16, 16, false, Image.FORMAT_RGB8)
	uni.fill(Color.RED)
	ok("Une image d'une seule couleur n'est pas un motif", MotifsPerso.convertir(uni).is_empty())
	for faux in [{}, {"s": 128, "d": "zz"}, {"s": 99999, "d": img_m.d}, {"s": 128, "d": "A".repeat(200000)}, {"s": 64, "d": img_m.d}]:
		ok("Motif refusé : %s" % str(faux).left(30), Couture.lire_motif(faux).is_empty())
	nouvelle_sim()
	sim.ajouter_joueur(1, "Aude", Apparence.encoder(Apparence.defaut("f")), false, "", {})
	img_m.nom = "Pois d'Aude"
	sim._action_ext(sim.joueurs[1], "cou_motif_mettre", [img_m])
	var id: String = res.evenements(1, "motif_range")[0].id
	ok("Le serveur range le motif sous son empreinte", id == Couture.numero_motif(b) and sim.couture.motifs.has(id))
	res.vider()
	sim.temps += 1.0
	sim._action_ext(sim.joueurs[1], "cou_motif", [id])
	ok("… et le donne à qui le demande", res.evenements(1, "motif").size() == 1)
	var p := Patrons.valider({"genre": "jupe", "tissus": [{"m": "toile", "motif": {"id": id, "c": [{"garance": 3, "m": "alun"}]}}]})
	ok("Un patron peut s'en servir", p.tissus[0].has("motif") and (p.tissus[0].motif.c as Array).size() == 2)
	# chez celui qui regarde : le patron attend l'image
	Patrons.connus.erase("77")
	var garde: Dictionary = Patrons.motifs_perso[id]
	Patrons.motifs_perso.erase(id)
	var demandes := []
	var venu := [false]
	Patrons.attendre("77", func(): venu[0] = true)
	MotifsPerso.patron_recu("77", p, func(k): demandes.append(k))
	ok("Patron reçu avant l'image du motif : il attend, et la demande", demandes == [id] and not venu[0] and not Patrons.connus.has("77"))
	MotifsPerso.motif_recu(id, sim.couture.motifs[id], func(k): demandes.append(k))
	ok("L'image arrive : le vêtement peut se montrer", venu[0] and Patrons.connus.has("77"))
	Patrons.motifs_perso[id] = garde


func _formes() -> void:
	titre("Formes")
	if not CorpsUniversel.disponible():
		return
	CorpsUniversel._lire()
	var pire := 0
	var trous := []
	var nuls := []
	var lourds := 0
	for s in ["m", "f"]:
		for morpho in 3:
			var a := Apparence.defaut(s)
			a.morpho = morpho
			var F := CorpsUniversel._formes(a)
			var v := CorpsUniversel._deformer(CorpsUniversel.piece("corps", s), s, F)
			var joints: Array = (CorpsUniversel._D.joints[s] as Array).duplicate()
			for c in F:
				for k in joints.size():
					joints[k] += CorpsUniversel._D.cibles[c].j[k] * F[c]
			for k in Donnees.couture.modeles.size():
				var t := Time.get_ticks_msec()
				var R := Etoffes.composer(_modele(k), s, v, joints, {})
				pire = maxi(pire, Time.get_ticks_msec() - t)
				var n := 0
				for z in R.surfaces:
					var ar: Array = z.a
					n += (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					for q in ar[Mesh.ARRAY_VERTEX]:
						if not (q as Vector3).is_finite() or absf(q.x) > 1.2 or q.y < -0.05 or q.y > 2.3 or absf(q.z) > 1.5:
							nuls.append([s, k, q])
							break
					var w: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
					for i in range(0, w.size(), 4 * 37):
						if absf(w[i] + w[i + 1] + w[i + 2] + w[i + 3] - 1.0) > 0.01:
							nuls.append([s, k, "poids"])
							break
				lourds = maxi(lourds, n)
				if R.surfaces.is_empty() or (R.couvert as PackedByteArray).count(1) < 60:
					trous.append([s, morpho, k])
	ok("Les %d patrons se taillent sur les six corps" % Donnees.couture.modeles.size(), trous.is_empty(), str(trous))
	ok("… sans point perdu, et bien attachés au squelette", nuls.is_empty(), str(nuls.slice(0, 3)))
	ok("… en moins d'une seconde chacun (le pire : %d ms)" % pire, pire < 1000)
	ok("… et sans excès de triangles (le plus lourd : %d)" % lourds, lourds < 26000)
	# un personnage complet
	var haut := _modele(1)
	var bas := _modele(6)
	Patrons.connus["501"] = haut
	Patrons.connus["502"] = bas
	var code := Apparence.encoder(Apparence.defaut("f"), {"tenue": {"pieds": "Item_Vet_Bottes"}, "mesure": {"torse": 501, "jambes": 502}})
	ok("Le code d'apparence porte les deux patrons", Apparence.est(code) and Apparence.decoder(code).patrons.size() == 2 and code.ends_with("~501~502"), code)
	for faux in [code + "~3", code.replace("~501", "~x"), "~1~2", code.replace("501", "5".repeat(90))]:
		ok("Code trafiqué refusé : …%s" % str(faux).right(14), not Apparence.est(faux))
	var p := Personnage.creer(code, "Aude")
	add_child(p)
	var sk := p.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	ok("Il se montre, avec les os de sa jupe", sk.get_bone_count() == CorpsUniversel._D.os.size() + 16 and (sk.get_node("corps") as MeshInstance3D).mesh.get_surface_count() >= 4)
	p.changer_skin(Apparence.encoder(Apparence.defaut("f")))
	ok("Déshabillé : plus d'étoffe", (sk.get_node("corps") as MeshInstance3D).mesh.get_surface_count() == 1)
	p.changer_skin(Apparence.encoder(Apparence.defaut("f"), {"mesure": {"torse": 999}}))
	Patrons.recevoir("999", haut)
	ok("Un patron qui arrive après coup habille le personnage", (sk.get_node("corps") as MeshInstance3D).mesh.get_surface_count() > 1)
	p.queue_free()


## Le mannequin doit toujours finir par montrer le dernier réglage, même quand on revient sur ses pas (figé le 2 janvier).
func _mannequin() -> void:
	titre("Mannequin")
	var avant := CorpsAleas.asynchrone
	CorpsAleas.asynchrone = true
	var m := Mannequin.new()
	m.genes = Apparence.defaut("f")
	m.size = Vector2(200, 200)
	add_child(m)
	var vu := []
	for suite in [[2], [3], [2, 3, 2], [2], [2], [4, 4], [3, 3, 3], [5]]:
		for k in suite:
			m.montrer(_modele(k))
			await get_tree().process_frame
		var fin := Time.get_ticks_msec() + 6000
		while Time.get_ticks_msec() < fin and (m._sale or m.calcule() or not m._anciens.is_empty()):
			await get_tree().process_frame
		var q: Dictionary = Apparence.decoder(m._perso.skin).patrons[Patrons.place(_modele(suite[-1]).genre)].duplicate()
		q.erase("_e")
		vu.append(not m._sale and m._anciens.is_empty() and q == _modele(suite[-1]))
	ok("Huit réglages de suite, avec retours en arrière : il montre toujours le dernier", vu.all(func(x): return x), str(vu))
	m.queue_free()
	CorpsAleas.asynchrone = avant


func _teinture_comptee() -> void:
	titre("Teintures comptées")
	var p := Patrons.valider({"genre": "haut", "tissus": [{"m": "laine", "c": {"guede": 5, "m": "alun"}}]})
	var c := Patrons.cout(p)
	ok("Cinq guèdes dans la teinte, cinq guèdes à fournir", int(c.get("Item_Tei_Guede", 0)) == 5, str(c))
	var m: String = str(Donnees.couture.mordants.alun.get("objet", ""))
	ok("… et un seul alun", m == "" or int(c.get(m, 0)) == 1, str(c))
	p.tissus.append({"m": "lin", "c": {"guede": 5, "m": "alun"}})
	p.zones = {"manches": 1}
	ok("La même teinte sur deux étoffes : un seul bain", int(Patrons.cout(Patrons.valider(p)).Item_Tei_Guede) == 5)
	p.tissus[1].c = {"guede": 2, "m": "alun"}
	ok("Deux teintes : on ajoute", int(Patrons.cout(Patrons.valider(p)).Item_Tei_Guede) == 7)
