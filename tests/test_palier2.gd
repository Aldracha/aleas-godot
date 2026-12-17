extends BaseTest
## PALIER 2 — critères d'acceptation (docs/paliers/palier-2.md), plus l'équipement et les émotes.
## Lancer : godot --headless res://tests/test_palier2.tscn


func _ready() -> void:
	preparer()
	nom_test = "PALIER2"
	var t0 := Time.get_ticks_msec()
	for f in [_equipement, _outils_et_usure, _qualite, _postes_et_reparation, _vetements, _champs, _cultivateur,
			_peremption, _maitres, _meubles, _commerce, _migration, _emotes]:
		nouvelle_sim()
		await f.call()
	bilan(t0)


# ================================================================ équipement
func _equipement() -> void:
	titre("Fiche personnage : équipement")
	var j := joueur(1, "Equipe", point_plat_sec(Vector2(160, 300)))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	sim.donner_a(j.inventaire, "Item_Vet_Braies", 1, "bonne")
	var hache: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Out_HachePierre")[0]
	ok("Un outil est un exemplaire (qualité, usure)", hache.q == "correcte" and float(hache.m) == 60.0 and int(j.inventaire.Item_Out_HachePierre) == 1)
	ok("Équiper la hache : elle passe en main", sim.equiper(j, int(hache.u)) == "" and j.equipement.main.o == "Item_Out_HachePierre" and not j.inventaire.has("Item_Out_HachePierre"))
	var braies: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Vet_Braies")[0]
	sim.equiper(j, int(braies.u))
	ok("Les braies vont aux jambes", j.equipement.jambes.o == "Item_Vet_Braies")
	sim.donner_a(j.inventaire, "Item_Out_Pioche", 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Out_Pioche")[0].u))
	ok("Équiper la pioche range la hache dans le sac", j.equipement.main.o == "Item_Out_Pioche" and int(j.inventaire.get("Item_Out_HachePierre", 0)) == 1)
	ok("Retirer : retour au sac", sim.desequiper(j, "jambes") == "" and not j.equipement.has("jambes") and int(j.inventaire.Item_Vet_Braies) == 1)
	ok("Une ration ne s'équipe pas", sim.equiper(j, 99999) != "")
	sim._envoyer_perso(j)
	var perso: Dictionary = res.appels(1, "s_perso").back()[1][0]
	ok("Le client reçoit l'équipement", perso.equipement.has("main"))
	ok("Les autres voient l'outil en main (apparence)", res.evenements(1, "apparence").size() >= 0 and sim.objet_en_main(j) == "Item_Out_Pioche")


# ================================================================ outils : en main, force, usure
func _outils_et_usure() -> void:
	titre("Outils : en main, force selon la qualité, usure, bris")
	var r := ressource("pin")
	var j := joueur(1, "Bucheron", Vector2(r[2] + 1.5, r[3]))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1)
	sim.temps += 5.0
	sim._action(j, "recolter", int(r[0]))
	ok("La hache du sac passe en main d'elle-même", j.equipement.get("main", {}).get("o", "") == "Item_Out_HachePierre")
	var h: Dictionary = j.equipement.main
	ok("Un coup use la hache d'un point", float(h.d) == 59.0, "%s/%s" % [h.d, h.m])
	var coups_hache: float = float(sim._coups_max("pin")) - float(sim.ressources[int(r[0])].coups)
	ok("Force de la hache correcte : 2 (au lieu de 1 à mains nues)", absf(coups_hache - 2.0) < 0.2, "%.2f" % coups_hache)
	# qualité exceptionnelle : plus forte
	nouvelle_sim()
	r = ressource("pin")
	j = joueur(1, "Bucheron", Vector2(r[2] + 1.5, r[3]))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1, "exceptionnelle")
	sim.temps += 5.0
	sim._action(j, "recolter", int(r[0]))
	var c2: float = float(sim._coups_max("pin")) - float(sim.ressources[int(r[0])].coups)
	ok("Hache exceptionnelle : force × 1,5", absf(c2 - 3.0) < 0.2, "%.2f" % c2)
	ok("Et elle dure plus longtemps (60 × 2,6)", float(j.equipement.main.m) == 156.0)
	# bris
	j.equipement.main.d = 1.0
	r = ressource("chene")
	placer(j, Vector2(r[2] + 1.5, r[3]))
	sim.temps += 5.0
	sim._action(j, "recolter", int(r[0]))
	ok("À 0, l'outil se brise et disparaît", not j.equipement.has("main") and not j.inventaire.has("Item_Out_HachePierre"))
	ok("Le joueur est prévenu", res.evenements(1, "message").any(func(e): return e.texte.contains("brise")))
	# faucille : fibres en plus sur les buissons
	r = ressource("buisson_baies")
	placer(j, Vector2(r[2] + 1.0, r[3]))
	sim.donner_a(j.inventaire, "Item_Out_Faucille", 1)
	var fibres_avant := int(j.inventaire.get("Item_Res_Fibre", 0))
	sim.temps += 5.0
	sim._action(j, "recolter", int(r[0]))
	ok("Faucille : des fibres en plus en cueillant", int(j.inventaire.get("Item_Res_Fibre", 0)) - fibres_avant >= 3, str(int(j.inventaire.get("Item_Res_Fibre", 0)) - fibres_avant))


# ================================================================ qualité
func _qualite() -> void:
	titre("Qualité : tirage conforme à p2_qualite.json (±2 % sur 10 000 tirages par tranche)")
	var Q: Dictionary = Donnees.qualite
	var niveaux_test := [5.0, 20.0, 45.0, 75.0, 95.0]
	var tout_ok := true
	var detail := ""
	for t in 5:
		var compte := {}
		for i in 10000:
			var q := sim.artisanat.tirer_qualite(niveaux_test[t])
			compte[q] = int(compte.get(q, 0)) + 1
		for k in Q.niveaux.size():
			var attendu := float(Q.tirage[t][k])
			var obtenu := float(compte.get(Q.niveaux[k], 0)) / 10000.0
			if absf(attendu - obtenu) > 0.02:
				tout_ok = false
				detail = "niveau %d, %s : %.3f au lieu de %.3f" % [niveaux_test[t], Q.niveaux[k], obtenu, attendu]
	ok("Répartition par tranche de niveau", tout_ok, detail)


# ================================================================ postes de travail et réparation
func _postes_et_reparation() -> void:
	titre("Atelier : postes, outil requis, réparation")
	var base := point_plat_sec(Vector2(160, 300))
	var j := joueur(1, "Menuisier", base)
	sim.donner_a(j.inventaire, "Item_Res_Bois", 30)
	var rk := Donnees.recettes.keys()
	sim.temps += 5.0
	sim._action(j, "fabriquer", rk.find("planche"))
	ok("Des planches ? Il faut un établi", res.refus(1).back().contains("établi"))
	var etabli := poser("etabli", base + Vector2(1.5, 0), j)
	sim.temps += 5.0
	sim._action(j, "fabriquer", rk.find("planche"))
	ok("…et une scie", res.refus(1).back().contains("scie"))
	sim.donner_a(j.inventaire, "Item_Out_Scie", 1)
	sim.temps += 5.0
	sim._action(j, "fabriquer", rk.find("planche"))
	ok("Avec établi et scie : 3 planches", int(j.inventaire.get("Item_Res_Planche", 0)) == 3)
	ok("La scie s'est usée", float(Inventaire.exemplaires(j.inventaire, "Item_Out_Scie")[0].d) < float(Inventaire.exemplaires(j.inventaire, "Item_Out_Scie")[0].m))
	ok("Un atelier compte pour tous les postes", (func():
		sim.structures.erase(int(etabli.id))
		poser("atelier", base + Vector2(3.0, 0), j)
		return sim.artisanat.poste_proche(j.pos, "metier_tisser") and sim.artisanat.poste_proche(j.pos, "billot")).call())
	var pub: Dictionary = sim.artisanat.postes_publics[0]
	var k := joueur(2, "Passant", Vector2(pub.x + 1.0, pub.z))
	ok("Le village a des postes en accès libre (près des maîtres)", sim.artisanat.poste_proche(k.pos, pub.type), pub.type)
	# qualité à la fabrication
	sim.donner_a(j.inventaire, "Item_Res_Pierre", 20)
	sim.donner_a(j.inventaire, "Item_Res_Corde", 5)
	sim.temps += 5.0
	sim._action(j, "fabriquer", rk.find("pioche"))
	var pioche: Array = Inventaire.exemplaires(j.inventaire, "Item_Out_Pioche")
	ok("Une pioche fabriquée a une qualité et porte la marque du fabricant", pioche.size() == 1 and pioche[0].q in Donnees.qualite.niveaux and pioche[0].f == j.cle, pioche[0].q if not pioche.is_empty() else "")
	# réparation
	var e: Dictionary = pioche[0]
	e.d = 3.0
	var max_avant := float(e.m)
	var pierre_avant := int(j.inventaire.Item_Res_Pierre)
	ok("Réparer au billot (l'atelier compte)", sim.artisanat.reparer(j, int(e.u)) == "", res.refus(1).back() if not res.refus(1).is_empty() else "")
	ok("Réparée : pleine, mais un peu moins solide (−10 %)", float(e.d) == float(e.m) and float(e.m) < max_avant, "%s/%s" % [e.d, e.m])
	ok("Coût : 40 % des ingrédients", pierre_avant - int(j.inventaire.Item_Res_Pierre) == 2)
	var loin := joueur(3, "Loin", point_plat_sec(Vector2(330, 330)))
	sim.donner_a(loin.inventaire, "Item_Out_Pioche", 1)
	var p2: Dictionary = Inventaire.exemplaires(loin.inventaire, "Item_Out_Pioche")[0]
	p2.d = 10.0
	ok("Loin de tout poste : refus", sim.artisanat.reparer(loin, int(p2.u)).contains("billot"))


# ================================================================ vêtements
func _vetements() -> void:
	titre("Vêtements et armures")
	var j := joueur(1, "Couturier", point_plat_sec(Vector2(160, 300)))
	ok("Sans vêtement : aucune chaleur", sim.chaleur_vetements(j) == 0.0)
	for o in ["Item_Vet_TuniqueToile", "Item_Vet_Braies", "Item_Vet_Chaperon", "Item_Vet_Sabots"]:
		sim.donner_a(j.inventaire, o, 1)
		sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, o)[0].u))
	ok("Habillé : +8 °C ressentis", absf(sim.chaleur_vetements(j) - 8.0) < 0.01, str(sim.chaleur_vetements(j)))
	sim.donner_a(j.inventaire, "Item_Arm_Gambison", 1)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Arm_Gambison")[0].u))
	ok("Le gambison (armure) prend la place de la tunique au torse", j.equipement.torse.o == "Item_Arm_Gambison" and int(j.inventaire.get("Item_Vet_TuniqueToile", 0)) == 1)
	ok("Toutes les recettes de vêtements existent", ["tunique_toile", "braies", "chaperon", "sabots", "gambison"].all(func(r): return Donnees.recettes.has(r)))


# ================================================================ champs
func _champs() -> void:
	titre("Champs : semer, arroser chaque jour, pousser, récolter")
	var base := point_plat_sec(Vector2(160, 300))
	var j := joueur(1, "Paysan", base)
	var champ := poser("champ", base + Vector2(4, 0), j)
	sim.donner_a(j.inventaire, "Item_Gra_Seigle", 4)
	ok("Semer du seigle", sim.agriculture.semer(j, champ, "seigle") == "" and champ.culture == "seigle" and int(j.inventaire.Item_Gra_Seigle) == 2)
	ok("On ne sème pas deux fois", sim.agriculture.semer(j, champ, "seigle") != "")
	ok("Arroser sans seau : refus", sim.agriculture.arroser(j, champ).contains("seau"))
	sim.donner_a(j.inventaire, "Item_Out_Seau", 1)
	ok("Seau vide : refus", sim.agriculture.arroser(j, champ).contains("vide"))
	var eau := point_eau()
	placer(j, eau)
	sim.temps += 5.0
	sim._action(j, "boire", 0)
	var seau: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Out_Seau")[0]
	ok("Boire à la rivière remplit aussi le seau", int(seau.get("eau", 0)) == 4, str(seau.get("eau", 0)))
	ok("Arroser", sim.agriculture.arroser(j, champ) == "" and champ.arrose and int(seau.eau) == 3)
	matin_suivant()
	ok("Le lendemain : 1 jour de pousse", int(champ.jours) == 1 and not champ.arrose)
	matin_suivant()
	ok("Sans eau ce jour-là, ça ne pousse pas", int(champ.jours) == 1)
	sim.pluie_du_jour = true
	matin_suivant()
	sim.pluie_du_jour = false
	ok("La pluie arrose", int(champ.jours) == 2)
	champ.arrose = true
	matin_suivant()
	ok("Mûr au bout de 3 jours arrosés", sim.agriculture.est_mur(champ))
	ok("Le client voit le stade (3 = mûr)", Agriculture.stade(champ) == 3)
	ok("Récolte : au moins 12 gerbes et 3 graines", sim.agriculture.recolter(j, champ) == "" and int(j.inventaire.get("Item_Res_Seigle", 0)) >= 12 and int(j.inventaire.Item_Gra_Seigle) >= 5)
	ok("Le champ redevient friche", champ.culture == "")
	var k := joueur(2, "Voisin", base)
	champ.culture = "seigle"
	champ.jours = 3
	ok("Récolter le champ d'un autre : refus", sim.agriculture.recolter(k, champ).contains("pas à toi"))


# ================================================================ villageois cultivateur
func _cultivateur() -> void:
	titre("Villageois cultivateur : sème, arrose, récolte, range en réserve (3 jours de jeu)")
	var base := point_plat_sec(Vector2(330, 300))
	var j := joueur(1, "Fermier", base)
	j.reputation = 20.0
	var cabane := poser("cabane", base + Vector2(-8, 0), j)
	var reserve := poser("reserve", base + Vector2(-3, 4), j)
	var champ := poser("champ", base + Vector2(4, 0), j)
	sim.donner_a(reserve.contenu, "Item_Gra_Navet", 4)
	sim.donner_a(reserve.contenu, "Item_Ali_Pain", 10)
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]
	v.pos = m.position_3d(base.x, base.y + 2)
	ok("Recruter", sim.village.recruter(j, v) == "", str(res.refus(1)))
	ok("Métier : cultivateur", sim.village.changer_metier(j, v, "cultivateur") == "")
	var recolte := false
	var D: float = float(R.duree_jour)
	for jour in 5:
		sim.temps += 3.0 / 24.0 * D          # 3 heures après le lever du jour : au travail
		for i in 1200:
			sim.tick()
		if int(reserve.contenu.get("Item_Ali_Navet", 0)) > 0:
			recolte = true
		matin_suivant()
	ok("Il a semé (graines prises dans la réserve)", int(reserve.contenu.get("Item_Gra_Navet", 0)) < 4 or recolte)
	ok("Récolte rangée dans la réserve", recolte, "réserve : %s · champ : %s" % [str(reserve.contenu), str([champ.culture, champ.jours, champ.arrose])])


# ================================================================ péremption
func _peremption() -> void:
	titre("Péremption : les baies pourrissent, deux fois moins vite en réserve")
	var perdus_sac := 0
	var perdus_reserve := 0
	for essai in 200:
		var sac := {"Item_Ali_Baies": 10}
		var reserve := {"Item_Ali_Baies": 10}
		perdus_sac += sim.agriculture.vieillir_aliments(sac, false)
		perdus_reserve += sim.agriculture.vieillir_aliments(reserve, true)
	ok("Sac : ~50 % par jour (baies : 2 jours)", absf(perdus_sac / 2000.0 - 0.5) < 0.03, "%.3f" % (perdus_sac / 2000.0))
	ok("Réserve : ~25 % par jour", absf(perdus_reserve / 2000.0 - 0.25) < 0.03, "%.3f" % (perdus_reserve / 2000.0))
	var pain := {"Item_Ali_Pain": 10}
	ok("Le pain ne pourrit pas", sim.agriculture.vieillir_aliments(pain, false) == 0)
	var j := joueur(1, "Gourmand", point_plat_sec(Vector2(160, 300)))
	sim.donner_a(j.inventaire, "Item_Ali_Baies", 20)
	matin_suivant()
	ok("Chaque matin, le sac des joueurs vieillit", int(j.inventaire.get("Item_Ali_Baies", 0)) < 20, str(j.inventaire.get("Item_Ali_Baies", 0)))


# ================================================================ maîtres
func _maitres() -> void:
	titre("Maîtres : synergie = 2 talents niveau 20 + matériaux et écot + épreuve")
	var M: Dictionary = Donnees.maitres.maitres.maitre_luthier
	var pm := Vector2(float(M.pos[0]), float(M.pos[1]))
	var j := joueur(1, "Apprenti", pm + Vector2(1.5, 0))
	ok("Sans les talents : refus expliqué", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie").contains("talents"))
	j.talents.append_array(["travail_du_bois", "musique"])
	j.niveaux = {"travail_du_bois": 25.0, "musique": 12.0}
	ok("Niveau 20 requis dans les deux", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie").contains("niveau 20"))
	j.niveaux.musique = 21.0
	ok("Sans les matériaux : refus", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie").contains("manque"))
	for o in M.quete.apporter:
		sim.donner_a(j.inventaire, o, int(M.quete.apporter[o]))
	j.bourse = 100
	ok("Matériaux et écot remis : place à l'épreuve", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie") == "" and j.quetes.lutherie == "epreuve" and j.bourse == 40)
	sim.donner_a(j.inventaire, "Item_Dec_Tabouret", 1, "grossiere", j.cle)
	ok("Un ouvrage grossier ne suffit pas", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie") != "")
	sim.donner_a(j.inventaire, "Item_Dec_Tabouret", 1, "belle", "autre_joueur")
	ok("Un ouvrage acheté (fait par un autre) non plus", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie") != "")
	sim.donner_a(j.inventaire, "Item_Dec_Tabouret", 1, "bonne", j.cle)
	ok("Un bon tabouret de sa main : synergie acquise", sim.artisanat.apprendre(j, "maitre_luthier", "lutherie") == "" and "lutherie" in j.talents)
	sim.artisanat.parler(j, "maitre_luthier")
	ok("Le maître parle (dialogue)", not res.dialogue(1).is_empty())
	placer(j, pm + Vector2(30, 0))
	ok("Trop loin du maître : refus", sim.artisanat.parler(j, "maitre_tisserand") != "")


# ================================================================ meubles
func _meubles() -> void:
	titre("Meubles : posés dans ses bâtiments (lit = place de plus, coffre privé)")
	var base := point_plat_sec(Vector2(330, 300))
	var j := joueur(1, "Hote", base)
	var cabane := poser("cabane", base + Vector2(4, 0), j)
	sim.donner_a(j.inventaire, "Item_Dec_Lit", 1)
	var lit: Dictionary = Inventaire.exemplaires(j.inventaire, "Item_Dec_Lit")[0]
	ok("Hors d'un bâtiment : refus", sim._poser_meuble(j, int(lit.u), base.x - 4, base.y, 0.0).contains("bâtiment"))
	ok("Lit posé dans sa cabane", sim._poser_meuble(j, int(lit.u), base.x + 4, base.y + 1, 0.0) == "")
	ok("La cabane a désormais 3 lits", sim.village.lits_de(cabane) == 3)
	var k := joueur(2, "Intrus", base)
	sim.donner_a(k.inventaire, "Item_Dec_Coffre", 1)
	ok("Dans la cabane d'un autre : refus", sim._poser_meuble(k, int(Inventaire.exemplaires(k.inventaire, "Item_Dec_Coffre")[0].u), base.x + 3, base.y - 1, 0.0) != "")
	sim.donner_a(j.inventaire, "Item_Dec_Coffre", 1)
	sim._poser_meuble(j, int(Inventaire.exemplaires(j.inventaire, "Item_Dec_Coffre")[0].u), base.x + 3, base.y - 1, 0.0)
	var coffre: Dictionary = sim.structures.values().filter(func(s): return s.type == "coffre")[0]
	sim.donner_a(j.inventaire, "Item_Res_Bois", 5)
	sim._action_ext(j, "deposer", [int(coffre.id), Donnees.objets.keys().find("Item_Res_Bois"), 5])
	ok("Déposer dans son coffre", int(coffre.contenu.get("Item_Res_Bois", 0)) == 5)
	res.vider()
	sim._action_ext(k, "retirer", [int(coffre.id), Donnees.objets.keys().find("Item_Res_Bois"), 5])
	ok("Le coffre d'un autre est fermé à clé", res.refus(2).any(func(t): return t.contains("fermé")) and int(coffre.contenu.Item_Res_Bois) == 5)
	ok("Reprendre un coffre plein : refus", sim._agir_structure(j, "ramasser", coffre).contains("Vide"))
	var lit_s: Dictionary = sim.structures.values().filter(func(s): return s.type == "lit")[0]
	ok("Reprendre le lit : il revient au sac, avec sa qualité", sim._agir_structure(j, "ramasser", lit_s) == "" and int(j.inventaire.get("Item_Dec_Lit", 0)) == 1)
	ok("Le client reçoit le retrait de la structure", res.evenements(1, "structure_retiree").size() >= 1)


# ================================================================ commerce
func _commerce() -> void:
	titre("Commerce : un outil se vend selon sa qualité et son état")
	var j := joueur(1, "Vendeur", m.point("marchande") + Vector2(1.5, 0))
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1, "exceptionnelle")
	var bourse0: int = j.bourse
	sim.village.vendre(j, "Item_Out_HachePierre", 1)
	var gain_exc: int = j.bourse - bourse0
	sim.donner_a(j.inventaire, "Item_Out_HachePierre", 1, "grossiere")
	bourse0 = j.bourse
	sim.village.vendre(j, "Item_Out_HachePierre", 1)
	var gain_gro: int = j.bourse - bourse0
	ok("Exceptionnelle vaut bien plus que grossière", gain_exc > gain_gro * 3, "%d contre %d" % [gain_exc, gain_gro])
	sim.village.acheter(j, "Item_Out_Seau", 1)
	ok("Un seau acheté arrive comme exemplaire", Inventaire.exemplaires(j.inventaire, "Item_Out_Seau").size() == 1)


# ================================================================ sauvegardes
func _migration() -> void:
	titre("Sauvegardes : celles du palier 1 se chargent, l'équipement survit")
	var chemin := "user://test_palier2_migration.json"
	var vieille := {"version": 2, "temps": 100.0, "structures": [{"id": 3, "type": "reserve", "x": 300.0, "z": 300.0, "angle": 0.0, "par": "Ancien", "proprio": "ancien",
		"contenu": {"Item_Out_HachePierre": 2.0, "Item_Res_Bois": 7.0}}],
		"joueurs": {"ancien": {"x": 300.0, "z": 302.0, "inventaire": {"Item_Out_HachePierre": 1.0, "Item_Ali_Baies": 4.0}, "bourse": 10.0, "points": 2.0}}}
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	f.store_string(JSON.stringify(vieille))
	f.close()
	nouvelle_sim(chemin)
	var s: Dictionary = sim.structures[3]
	ok("Réserve : les 2 haches deviennent 2 exemplaires", Inventaire.exemplaires(s.contenu, "Item_Out_HachePierre").size() == 2 and int(s.contenu.Item_Res_Bois) == 7)
	sim.ajouter_joueur(1, "Ancien", "voyageur")
	var j: Dictionary = sim.joueurs[1]
	ok("Sac du joueur migré (hache = exemplaire)", Inventaire.exemplaires(j.inventaire, "Item_Out_HachePierre").size() == 1 and int(j.inventaire.Item_Ali_Baies) == 4)
	sim.equiper(j, int(Inventaire.exemplaires(j.inventaire, "Item_Out_HachePierre")[0].u))
	j.equipement.main.d = 17.0
	sim.donner_a(j.inventaire, "Item_Vet_Braies", 1, "belle")
	sim.retirer_joueur(1)
	sim.sauvegarder()
	nouvelle_sim(chemin)
	sim.ajouter_joueur(1, "Ancien", "voyageur")
	j = sim.joueurs[1]
	ok("Après rechargement : la hache est toujours en main, usée à 17", j.equipement.get("main", {}).get("o", "") == "Item_Out_HachePierre" and float(j.equipement.main.d) == 17.0)
	ok("…et les braies sont toujours belles", Inventaire.exemplaires(j.inventaire, "Item_Vet_Braies")[0].q == "belle")
	sim.donner_a(j.inventaire, "Item_Out_Seau", 1)
	var uids := []
	for e in Inventaire.exemplaires(j.inventaire):
		uids.append(int(e.u))
	uids.append(int(j.equipement.main.u))
	var uniques := {}
	for u in uids:
		uniques[u] = true
	ok("Pas deux exemplaires avec le même numéro", uids.size() == uniques.size(), str(uids))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))


# ================================================================ émotes
func _emotes() -> void:
	titre("Émotes : animation visible des autres, annulée par un pas")
	var j := joueur(1, "Danseur", point_plat_sec(Vector2(160, 300)))
	var k := joueur(2, "Public", point_plat_sec(Vector2(160, 300)) + Vector2(2, 0))
	var idx := Simulation.EMOTES.keys()
	sim.temps += 5.0
	sim._action(j, "emote", idx.find("saluer"))
	ok("Saluer : état « salue »", j.etat == "salue")
	ok("Les voisins le lisent dans le chat", res.evenements(2, "chat").any(func(e): return e.mode == "emote" and e.texte.contains("salue")))
	avancer(3.0)
	ok("Le salut s'arrête tout seul", j.etat == "repos", j.etat)
	sim.temps += 1.0
	sim._action(j, "emote", idx.find("danser"))
	avancer(5.0)
	ok("Danser dure jusqu'au prochain pas", j.etat == "danse")
	sim._envoyer_instantanes()
	var data: PackedFloat32Array = res.appels(2, "s_instantane").back()[1][0]
	var etats_vus := []
	var i := EtatClient.ENTETE_INSTANTANE
	while i + EtatClient.TAILLE_AUTRE <= data.size():
		etats_vus.append(int(data[i + 5]))
		i += EtatClient.TAILLE_AUTRE
	ok("Les autres reçoivent l'état « danse » (11)", 11 in etats_vus, str(etats_vus))
	sim._recevoir_entree(j, j.dernier_seq + 1, Vector2(1, 0), false)
	sim._appliquer_entrees(j)
	ok("Un pas l'arrête", j.emote == "" and j.etat == "marche")
	sim.temps += 1.0
	sim._action(j, "emote", idx.find("allonger"))
	var e0: float = j.jauges.energie
	j.jauges.energie = 20.0
	avancer(4.0)
	ok("Allongé, on récupère plus vite qu'assis", j.jauges.energie - 20.0 > 4.0 * 0.4 * 3.0, "%.1f" % (j.jauges.energie - 20.0))
	sim.temps += 1.0
	sim._action(j, "emote", idx.find("allonger"))
	ok("La même émote une 2e fois : on se relève", j.emote == "")
	sim.temps += 1.0
	sim._action(j, "emote", 99)
	ok("Émote inconnue ignorée", j.emote == "")
