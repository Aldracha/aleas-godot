extends Node
## Test de scénario du palier 1, côté serveur (sans réseau ni affichage) :
## talents, construction, réserve, commandes, réputation, recrutement, journée de travail d'un villageois,
## repas, commerce, vol, pénalité dans le village, paramètres invalides.

class FauxReseau:
	extends Node
	var recus := {}   # id -> [[methode, args]]
	func vers(id: int, methode: StringName, args: Array) -> void:
		if not recus.has(id):
			recus[id] = []
		recus[id].append([methode, args])
	func expulser(_id: int) -> void:
		pass
	func evenements(id: int, t: String) -> Array:
		return recus.get(id, []).filter(func(m): return m[0] == "s_evenement" and m[1][0].t == t).map(func(m): return m[1][0])

var res := FauxReseau.new()
var sim: Simulation
var resultats := []


func verifier(nom: String, ok: bool, detail := "") -> void:
	resultats.append([nom, ok])
	print(("  OK    " if ok else "  ÉCHEC ") + nom + ("" if detail == "" else "  (" + detail + ")"))


func _ready() -> void:
	add_child(res)
	sim = Simulation.new(res, "")
	sim.prevot.cad.obligatoire = false        # on bâtit où l'on veut (les parcelles : test_parcelles)
	add_child(sim)
	sim.set_process(false)
	var m: Monde = Donnees.monde
	sim.ajouter_joueur(1, "Testeur", "voyageur")
	var j: Dictionary = sim.joueurs[1]
	var t0 := Time.get_ticks_msec()

	# --- Veilleur, bourse
	_teleporter(j, m.point("veilleur") + Vector2(1.5, 0))
	sim._action(j, "veilleur", 0)
	verifier("Le Veilleur donne la bourse de départ", j.bourse == int(Donnees.regles.monnaie.don_veilleur), Donnees.monnaie(j.bourse))

	# --- talents
	var ids := Donnees.recettes.keys()
	sim._action_ext(j, "debloquer", ["chirurgie"])
	verifier("Prérequis respecté (chirurgie sans médecine refusée)", not "chirurgie" in j.talents)
	sim._action_ext(j, "debloquer", ["assemblage_de_charpente"])
	sim._action_ext(j, "debloquer", ["travail_du_bois"])
	verifier("Talents débloqués avec les points", "assemblage_de_charpente" in j.talents and "travail_du_bois" in j.talents and j.points == int(Donnees.regles.talents.points_depart) - 5, "points restants %d" % j.points)
	sim._action_ext(j, "debloquer", ["menuiserie"])
	j.points = mini(j.points, 2)       # GDD v0.3 : 10 points au départ ; on ramène à 2 pour vérifier le refus
	sim._action_ext(j, "debloquer", ["forge"])
	verifier("Pas de déblocage sans assez de points", not "forge" in j.talents, "points %d" % j.points)

	# --- construction
	for o in {"Item_Res_Bois": 200, "Item_Res_Pierre": 60, "Item_Res_Corde": 20, "Item_Res_Fibre": 20}.keys():
		sim.donner_a(j.inventaire, o, {"Item_Res_Bois": 200, "Item_Res_Pierre": 60, "Item_Res_Corde": 20, "Item_Res_Fibre": 20}[o])
	var site := _trouver_site(Vector2(160, 300) if Donnees.carte == "vallee" else Vector2(560, 610), "cabane")
	verifier("Un emplacement constructible existe hors du village", site != Vector2.INF, str(site))
	_teleporter(j, site + Vector2(0, 5))
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("cabane"), site.x, site.y, 0.0])
	var cabane := _structure("cabane")
	verifier("Cabane construite (talent charpente)", not cabane.is_empty())
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("cabane"), site.x + 1.0, site.y, 0.0])
	verifier("Chevauchement refusé", sim.structures.values().filter(func(s): return s.type == "cabane").size() == 1)
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("cabane"), m.point("village").x + 5.0, m.point("village").y, 0.0])
	verifier("Construction interdite dans le village", sim.structures.values().filter(func(s): return s.type == "cabane").size() == 1)
	var site_r := _trouver_site(site + Vector2(7, 0), "reserve")
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("reserve"), site_r.x, site_r.y, 0.0])
	var site_f := _trouver_site(site + Vector2(-6, 4), "feu_de_camp")
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("feu_de_camp"), site_f.x, site_f.y, 0.0])
	var reserve := _structure("reserve")
	verifier("Réserve et feu construits", not reserve.is_empty() and not _structure("feu_de_camp").is_empty())
	sim.temps += 2.0
	sim._action_ext(j, "construire", [ids.find("atelier"), site.x + 20, site.y, 0.0])
	verifier("Atelier refusé sans le talent menuiserie", _structure("atelier").is_empty())

	# --- réserve
	_teleporter(j, Vector2(reserve.x, reserve.z) + Vector2(1.5, 0))
	sim._action_ext(j, "deposer", [reserve.id, Donnees.objets.keys().find("Item_Ali_BaiesGrillees"), 1])
	sim.donner_a(j.inventaire, "Item_Ali_BaiesGrillees", 4)
	sim._action_ext(j, "deposer", [reserve.id, Donnees.objets.keys().find("Item_Ali_BaiesGrillees"), 4])
	verifier("Dépôt dans la réserve", int(reserve.contenu.get("Item_Ali_BaiesGrillees", 0)) == 4)

	# --- commandes de l'intendant -> réputation et bronze
	_teleporter(j, m.point("intendant") + Vector2(1.5, 0))
	var bourse_avant: int = j.bourse
	var n := 0
	while j.reputation < 10.0 and n < 10:
		var c: Dictionary = sim.village.commandes[0]
		sim.donner_a(j.inventaire, c.objet, int(c.qte))
		sim._action_ext(j, "livrer", [0])
		n += 1
	verifier("Commandes livrées : réputation et bronze", j.reputation >= 10.0 and j.bourse > bourse_avant,
		"réputation %.0f (%s), bourse %s, karma %.0f" % [j.reputation, Donnees.titre_seuil(Donnees.regles.reputation.titres, j.reputation), Donnees.monnaie(j.bourse), j.karma])

	# --- recrutement
	var gaspard: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS]
	_teleporter(j, Vector2(gaspard.pos.x + 1.5, gaspard.pos.z))
	sim._action(j, "se_presenter", gaspard.id)
	var dial := res.evenements(1, "dialogue")
	var propose: bool = dial[-1].get("choix", []).any(func(c): return c.type == "recruter")
	verifier("Gaspard propose de rejoindre le foyer", propose, str(dial[-1].lignes.back()))
	sim._action_ext(j, "recruter", [gaspard.id])
	verifier("Gaspard recruté comme bûcheron", gaspard.vill.recrute and gaspard.vill.metier == "bucheron" and gaspard.vill.maison == cabane.id)
	# un second puis un troisième : la cabane n'a que 2 lits
	var ysolde: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS + 1]
	var thibaut: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS + 2]
	_teleporter(j, Vector2(ysolde.pos.x + 1.0, ysolde.pos.z))
	sim._action_ext(j, "recruter", [ysolde.id])
	_teleporter(j, Vector2(thibaut.pos.x + 1.0, thibaut.pos.z))
	sim._action_ext(j, "recruter", [thibaut.id])
	verifier("Deux lits par cabane", ysolde.vill.recrute and not thibaut.vill.recrute)

	# --- une journée complète de simulation
	_teleporter(j, Vector2(reserve.x, reserve.z) + Vector2(2, 2))
	j.jauges.faim = 100.0
	j.jauges.soif = 100.0
	var ticks := int(Donnees.regles.duree_jour * 1.1 / Regles.PAS)
	for k in ticks:
		j.jauges.faim = 100.0
		j.jauges.soif = 100.0
		sim.tick()
	var bois := int(reserve.contenu.get("Item_Res_Bois", 0))
	var baies := int(reserve.contenu.get("Item_Ali_Baies", 0))
	verifier("Après une journée, la réserve contient le travail des villageois", bois > 0 and baies > 0, "bois %d, baies %d, galettes %d" % [bois, baies, int(reserve.contenu.get("Item_Ali_BaiesGrillees", 0))])
	verifier("Les villageois ont mangé dans la réserve (humeur en hausse)", gaspard.vill.humeur > float(Donnees.regles.village.humeur_depart),
		"humeur Gaspard %.0f, Ysolde %.0f" % [gaspard.vill.humeur, ysolde.vill.humeur])
	verifier("Les villageois progressent dans leur métier", float(gaspard.niveaux.get("abattage", 0)) > 22.0, "abattage %.2f" % float(gaspard.niveaux.get("abattage", 0)))

	# --- progression du joueur, plafond sans talent
	for k in 400:
		Progression.gagner(j.niveaux, j.talents, "abattage")
	verifier("Sans le talent, plafond à Apprenti (< 10)", float(j.niveaux.abattage) < 10.0, "%.2f" % float(j.niveaux.abattage))
	var actions := 0
	while float(j.niveaux.get("travail_du_bois", 0)) < 10.0 and actions < 5000:
		Progression.gagner(j.niveaux, j.talents, "travail_du_bois")
		actions += 1
	var a50 := actions
	while float(j.niveaux.get("travail_du_bois", 0)) < 50.0 and a50 < 20000:
		Progression.gagner(j.niveaux, j.talents, "travail_du_bois")
		a50 += 1
	verifier("Avec le talent, on dépasse Apprenti", float(j.niveaux.travail_du_bois) >= 50.0, "niveau 10 après %d actions, niveau 50 (%s) après %d" % [actions, Progression.titre(50), a50])

	# --- commerce
	_teleporter(j, m.point("marchande") + Vector2(1.5, 0))
	j.inventaire = {}                          # sinon trop chargé pour acheter
	var b0: int = j.bourse
	sim.donner_a(j.inventaire, "Item_Res_Bois", 10)
	sim._action_ext(j, "vendre", [Donnees.objets.keys().find("Item_Res_Bois"), 10])
	verifier("Vendre du bois à Berthe", j.bourse > b0, "%s → %s" % [Donnees.monnaie(b0), Donnees.monnaie(j.bourse)])
	sim._action_ext(j, "acheter", [Donnees.objets.keys().find("Item_Ali_Pain"), 1])
	verifier("Acheter du pain", int(j.inventaire.get("Item_Ali_Pain", 0)) == 1)
	sim._action_ext(j, "acheter", [Donnees.objets.keys().find("Item_Res_Bois"), 1])
	verifier("Berthe ne vend pas ce qu'elle ne vend pas", res.evenements(1, "refus").back().texte.contains("ne vend pas"))

	# --- vol dans une réserve
	sim.ajouter_joueur(2, "Renard", "robot_2")
	var v2: Dictionary = sim.joueurs[2]
	_teleporter(v2, Vector2(reserve.x, reserve.z) + Vector2(1.0, 0))
	sim.donner_a(reserve.contenu, "Item_Res_Pierre", 5)
	sim._action_ext(v2, "retirer", [reserve.id, Donnees.objets.keys().find("Item_Res_Pierre"), 5])
	verifier("Voler dans la réserve d'un autre : karma et réputation baissent, le propriétaire est prévenu",
		v2.karma < 0 and v2.reputation < 0 and res.evenements(1, "message").any(func(e): return e.texte.contains("dans ta réserve")),
		"karma %.0f, réputation %.0f" % [v2.karma, v2.reputation])

	# --- abattre dans le village
	var arbre := -1
	for r in m.ressources:
		if r[1] in ["pin", "chene"] and Vector2(r[2], r[3]).distance_to(m.point("village")) < float(Donnees.regles.village.rayon_protege) and sim.ressources[int(r[0])].repousse_a < 0:
			arbre = int(r[0])
			break
	if arbre >= 0:
		var r: Array = m.ressource(arbre)
		_teleporter(v2, Vector2(r[2] + 1.5, r[3]))
		var rep0: float = v2.reputation
		v2.inventaire = {}
		sim.donner_a(v2.inventaire, "Item_Out_HachePierre", 1)
		v2.avertissements.abattage = true     # palier 4 : déjà averti une fois (l'avertissement est testé dans test_palier4)
		for k in 12:
			sim.temps += 1.0
			v2.jauges.energie = 100.0
			sim._action(v2, "recolter", arbre)
		verifier("Abattre un arbre du village est mal vu", v2.reputation < rep0, "%.0f → %.0f" % [rep0, v2.reputation])

	# --- paramètres invalides venant du réseau
	sim._action_ext(j, "construire", ["x", null, 3])
	sim._action_ext(j, "acheter", [999999, -5])
	sim._action_ext(j, "deposer", [123456, 0, 1])
	sim._action_ext(j, "construire", [ids.find("cabane"), NAN, 0.0, 0.0])
	verifier("Paramètres invalides ignorés sans plantage", true)

	var ok := resultats.all(func(r): return r[1])
	print("PALIER1 %d/%d en %.1f s : %s" % [resultats.filter(func(r): return r[1]).size(), resultats.size(), (Time.get_ticks_msec() - t0) / 1000.0, "OK" if ok else "ÉCHEC"])
	get_tree().quit(0 if ok else 1)


func _teleporter(j: Dictionary, p: Vector2) -> void:
	j.pos = Donnees.monde.position_3d(p.x, p.y)
	sim.temps += 1.0     # laisse passer le délai entre deux actions


func _structure(type: String) -> Dictionary:
	for s in sim.structures.values():
		if s.type == type:
			return s
	return {}


func _trouver_site(pres: Vector2, recette: String) -> Vector2:
	for r in range(0, 60, 2):
		for k in 16:
			var p := pres + Vector2.from_angle(TAU * k / 16.0) * r
			var pj := Donnees.monde.position_3d(p.x + 3, p.y + 3)
			if Regles.refus_pose(Donnees.monde, sim.structures.values(), func(id): return sim.ressources[id].repousse_a < 0.0, pj, recette, p.x, p.y) == "":
				return p
	return Vector2.INF
