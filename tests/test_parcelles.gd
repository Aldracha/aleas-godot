extends BaseTest
## Lot 8 : parcelles et propriété (cadastre, prévôt, loyers et impôts, arpentage, usages, clés, comptoirs, registre).
## Lancer : godot --headless res://tests/test_parcelles.tscn

const CHEMIN := "user://test_parcelles.json"
const CHEZ_PREVOT := Vector2(188, 239.5)
var pv: Prevot
var cad: Cadastre


func _ready() -> void:
	preparer()
	nom_test = "PARCELLES"
	parcelles_obligatoires = true
	var t0 := Time.get_ticks_msec()
	for f in [_lots, _bornes_rects, _acheter, _louer, _batir, _saisons, _saisie, _entre_joueurs, _droits, _recolte, _maison_ville, _usages, _cles,
			_etages, _comptoir, _arpentage, _prevot_joueur, _registre, _acquis, _abri, _sauvegarde]:
		neuve()
		await f.call()
	bilan(t0)


func neuve(sauvegarde := "") -> void:
	nouvelle_sim(sauvegarde)
	pv = sim.prevot
	cad = pv.cad
	sim.unix_force = sim.calendrier_debut + 86400.0


func riche(id: int, nom: String, ou := CHEZ_PREVOT) -> Dictionary:
	var j := joueur(id, nom, ou)
	j.bourse = 100000
	return j


func act(j: Dictionary, type: String, args: Array) -> void:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)


func refus(j: Dictionary) -> String:
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


func vide(zone := "faubourg") -> Dictionary:
	for p in cad.parcelles.values():
		if p.zone == zone and p.statut == "a_vendre" and Cadastre.surface(p) >= 250.0:
			return p
	return {}


func saison() -> void:
	sim.unix_force += float(Donnees.saisons.duree_saison_jours_reels) * 86400.0
	pv.chaque_seconde()


func maison_ville() -> Dictionary:
	for p in cad.parcelles.values():
		if p.has("bat") and p.statut == "a_vendre" and str(Donnees.capitale.batiments[int(p.bat)].plan).begins_with("ville_maison"):
			return p
	return {}


# ================================================================ cadastre
func _lots() -> void:
	titre("Lots prédécoupés")
	var n := {"ville": 0, "faubourg": 0, "campagne": 0}
	for p in cad.parcelles.values():
		n[p.zone] += 1
	ok("Un lot par bâtiment de la capitale", n.ville == Donnees.capitale.batiments.size(), str(n))
	ok("Des lots de faubourg et de campagne", n.faubourg >= 30 and n.campagne >= 15)
	var pnj := cad.parcelles.values().filter(func(p): return p.statut == "reservee")
	ok("5 % de la ville réservés aux PNJ (arrondi au-dessus)", pnj.size() == ceili(n.ville * 0.05), str(pnj.map(func(p): return p.id)))
	var publics := cad.parcelles.values().filter(func(p): return p.statut == "publique").size()
	ok("Taverne, chapelle, postes de garde et maison du prévôt ne se vendent pas", publics == 7, str(publics))
	var conflits := []
	for a in cad.parcelles.values():
		for b in cad.parcelles.values():
			if a.id < b.id and Cadastre.rects_se_touchent(a.rects[0], b.rects[0]):
				conflits.append(a.id + "/" + b.id)
	ok("Aucun lot n'en chevauche un autre", conflits.is_empty(), str(conflits))
	var mauvais := []
	for p in cad.parcelles.values():
		if p.zone != "ville":
			var e := cad.refus_trace(m, p.rects, [p.id])
			if e != "":
				mauvais.append(p.id + " : " + e)
	ok("Les lots prédécoupés respectent les règles d'arpentage", mauvais.is_empty(), str(mauvais.slice(0, 3)))
	var chers := cad.parcelles.values().filter(func(p): return p.zone == "faubourg").map(func(p): return Cadastre.loyer(p))
	ok("Le plus petit loyer de faubourg se paie avec le don du Veilleur (15 bronze)", chers.min() <= 15, str(chers.min()))


func _bornes_rects() -> void:
	titre("Recherche et zones")
	var p := vide()
	var c := Cadastre.centre(p)
	ok("La parcelle d'un point", cad.en(c).id == p.id)
	var r: Array = p.rects[0]
	ok("Juste dehors : une autre, ou aucune", cad.en(Vector2(float(r[0]) - 0.5, c.y)).get("id", "") != p.id)
	ok("Zones", Cadastre.zone_de(Capitale.centre()) == "ville" and Cadastre.zone_de(Capitale.centre() + Vector2(50, 0)) == "abords" and Cadastre.zone_de(c) == "faubourg")
	ok("Quatre bornes pour un rectangle", Cadastre.coins(p).size() == 4)
	ok("Le panneau est dans la parcelle", cad.en(Cadastre.panneau(p)).get("id", "") == p.id)


func _acheter() -> void:
	titre("Acheter")
	var a := riche(1, "Aude")
	var p := vide()
	act(a, "cad_ouvrir", ["registre", ""])
	ok("Le registre s'ouvre chez le prévôt", res.evenements(1, "cadastre").size() == 1)
	act(a, "parler", ["prevot"])
	ok("Le prévôt propose ses parcelles", res.dialogue(1).get("choix", []).any(func(c): return c.type == "cad_ouvrir"))
	var avant := int(a.bourse)
	act(a, "cad_acheter", [p.id])
	ok("Achat comptant au comptoir", p.proprio == a.cle and p.statut == "vendue" and int(a.bourse) == avant - int(p.prix), refus(a))
	ok("L'argent va à la caisse de la ville", pv.caisse == int(p.prix))
	ok("La vente est au registre", str(pv.journal.back().texte).contains(p.id))
	ok("Tout le monde voit le changement", res.evenements(1, "parcelle").any(func(e): return e.p.id == p.id))
	act(a, "cad_acheter", [p.id])
	ok("On n'achète pas deux fois", refus(a) != "")
	var b := joueur(2, "Bruno", CHEZ_PREVOT)
	b.bourse = 5
	var q := vide()
	act(b, "cad_acheter", [q.id])
	ok("Sans l'argent, non", q.proprio == "" and refus(b).contains("Il te faut"), refus(b))
	b.bourse = 100000
	placer(b, CHEZ_PREVOT + Vector2(30, 0))
	act(b, "cad_acheter", [q.id])
	ok("Loin du prévôt et du terrain, non", q.proprio == "", refus(b))
	placer(b, Cadastre.panneau(q))
	act(b, "cad_acheter", [q.id])
	ok("Au panneau de la parcelle, oui", q.proprio == b.cle, refus(b))
	var pub: Dictionary = cad.parcelles.values().filter(func(x): return x.statut == "publique")[0]
	placer(a, CHEZ_PREVOT)
	act(a, "cad_acheter", [pub.id])
	ok("Un bâtiment public ne se vend pas", pub.proprio == "")


func _louer() -> void:
	titre("Louer")
	var a := riche(1, "Aude")
	a.bourse = 60
	var p := vide()
	act(a, "cad_louer", [p.id])
	ok("Louer : la première saison est payée d'avance", p.statut == "louee" and int(a.bourse) == 60 - Cadastre.loyer(p), refus(a))
	ok("Le locataire peut bâtir", cad.refus_batir(a.cle, [p.rects[0][0], p.rects[0][1], float(p.rects[0][0]) + 4, float(p.rects[0][1]) + 4]) == "")
	var b := riche(2, "Bruno")
	act(a, "cad_vendre", [p.id, "Bruno", 10])
	ok("Un locataire ne revend pas", res.dialogue(b.id).is_empty() and refus(a).contains("possède"), refus(a))
	a.bourse = 100000
	act(a, "cad_acheter", [p.id])
	ok("Le locataire peut acheter sa parcelle", p.statut == "vendue", refus(a))
	act(a, "cad_rendre", [p.id])
	ok("Revendre à la ville (elle paie la moitié, si elle a de quoi)", p.proprio == "" and p.statut == "a_vendre")


func _batir() -> void:
	titre("Bâtir chez soi")
	var a := riche(1, "Aude")
	var p := vide()
	var c := Cadastre.centre(p)
	c = Vector2(roundf(c.x), roundf(c.y))
	# terrain dégagé pour le test
	for id in sim.ressources:
		if Vector2(sim.ressources[id].x, sim.ressources[id].z).distance_to(c) < 30.0:
			sim.ressources[id].repousse_a = 1e9
	placer(a, c + Vector2(0, 4))
	var e := sim.chantiers.poser(a, "remise", c.x, c.y, 0)
	ok("Terrain à vendre : refusé, avec le prix", e.contains("à vendre"), e)
	pv._attribuer(p, a.cle, a.pseudo, "vendue")
	e = sim.chantiers.poser(a, "remise", c.x, c.y, 0)
	ok("Sur sa parcelle : accepté", e == "", e)
	var r: Array = p.rects[0]
	var bord := Vector2(float(r[0]), c.y)
	placer(a, bord + Vector2(1, 4))
	e = cad.refus_batir(a.cle, Cadastre.emprise({"x": bord.x, "z": bord.y, "w": 2, "d": 2, "r": 0}))
	ok("À cheval sur la limite : refusé", e.contains("dépasse"), e)
	var b := riche(2, "Bruno", c + Vector2(0, 5))
	e = cad.refus_batir(b.cle, [c.x, c.y, c.x + 2, c.y + 2])
	ok("Chez un autre : refusé, avec son nom", e.contains("Aude"), e)
	var dehors := _dehors()
	placer(a, dehors + Vector2(0, 3))
	a.inventaire = {"Item_Res_Bois": 60, "Item_Res_Pierre": 20, "Item_Res_Fibre": 20, "Item_Res_Corde": 5}
	e = Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, a.pos, "etabli", dehors.x, dehors.y, cad, a.cle)
	ok("Un établi hors de toute parcelle : refusé", e.contains("parcelle"), e)
	e = Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, a.pos, "feu_de_camp", dehors.x, dehors.y, cad, a.cle)
	ok("Un feu de camp : permis partout où ce n'est à personne", e == "", e)
	e = Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, b.pos, "feu_de_camp", c.x + 4.5, c.y + 4.5, cad, b.cle)
	ok("…mais pas chez les gens", e != "", e)
	cad.obligatoire = false
	ok("Règle désactivable (serveurs de test)", cad.refus_batir(a.cle, [dehors.x, dehors.y, dehors.x + 2, dehors.y + 2]) == "")


func _dehors() -> Vector2:
	for k in 400:
		var q := Vector2(110 + (k % 20) * 4, 150 + floorf(k / 20.0) * 4)
		if cad.en(q).is_empty() and cad.en(q + Vector2(3, 3)).is_empty() and Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, m.position_3d(q.x, q.y + 3), "feu_de_camp", q.x, q.y) == "" \
				and Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, m.position_3d(q.x, q.y + 3), "abri", q.x, q.y) == "":
			return q
	return Vector2(150, 200)


# ================================================================ saisons
func _saisons() -> void:
	titre("Loyers et impôts par saison")
	var a := riche(1, "Aude")
	var p := vide()
	act(a, "cad_acheter", [p.id])
	var q := vide()
	act(a, "cad_louer", [q.id])
	var avant := int(a.bourse)
	pv.chaque_seconde()
	ok("Rien avant la fin de la saison", int(a.bourse) == avant)
	saison()
	ok("À la saison : l'impôt et le loyer", avant - int(a.bourse) == pv.charge(p) + pv.charge(q), "%d" % (avant - int(a.bourse)))
	ok("L'impôt terrain nu : 1 % du prix", pv.impot(p) == maxi(1, roundi(int(p.prix) * 0.01)))
	sim.retirer_joueur(a.id)
	avant = int(sim._sauvegardes[a.cle].bourse)
	saison()
	ok("Aussi quand on est absent", int(sim._sauvegardes[a.cle].bourse) < avant)


func _saisie() -> void:
	titre("Impayés et saisie")
	var a := riche(1, "Aude")
	var p := vide()
	act(a, "cad_louer", [p.id])
	var c := Cadastre.centre(p)
	sim.structures[5000] = {"id": 5000, "type": "reserve", "x": c.x, "z": c.y, "angle": 0.0, "par": "Aude", "proprio": a.cle, "contenu": {"Item_Res_Bois": 7}}
	a.bourse = 0
	saison()
	ok("Impayé : la dette est notée", int(pv.comptes[p.id].du) > 0 and int(pv.comptes[p.id].retard) == 1)
	ok("…et une lettre du prévôt part", sim.courrier.en_route.size() == 1 and sim.courrier.en_route[0].lettre.lettre.de == "Le prévôt")
	a.bourse = 500
	act(a, "cad_payer", [])
	ok("Payer sa dette chez le prévôt", pv.comptes.is_empty(), refus(a))
	a.bourse = 0
	saison()
	ok("Toujours à lui après une saison impayée", p.proprio == a.cle)
	saison()
	ok("Deux saisons impayées : la ville reprend la parcelle", p.proprio == "" and p.statut == "a_vendre")
	ok("La construction reste, à la ville", sim.structures[5000].proprio == Cadastre.VILLE)
	ok("Le contenu de la réserve est en consigne", int(pv.consignes[a.cle].get("Item_Res_Bois", 0)) == 7)
	a.inventaire = {}
	act(a, "cad_consigne", [])
	ok("On le reprend chez le prévôt", int(a.inventaire.get("Item_Res_Bois", 0)) == 7 and not pv.consignes.has(a.cle), refus(a))
	var b := riche(2, "Bruno")
	act(b, "cad_acheter", [p.id])
	ok("Le suivant achète le terrain et ce qui est dessus", sim.structures[5000].proprio == b.cle, refus(b))


# ================================================================ entre joueurs
func _entre_joueurs() -> void:
	titre("Vente entre joueurs")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno", CHEZ_PREVOT + Vector2(1, 1))
	var p := vide()
	act(a, "cad_acheter", [p.id])
	act(a, "cad_vendre", [p.id, "Bruno", 1000])
	var d := res.dialogue(b.id)
	ok("L'acheteur reçoit la proposition", d.get("choix", []).size() == 2, refus(a))
	var bourse_a := int(a.bourse)
	var caisse := pv.caisse
	act(b, "cad_repondre", d.choix[0].args)
	ok("Il accepte : la parcelle change de main", p.proprio == b.cle, refus(b))
	ok("Le vendeur est payé, la ville prend 5 %", int(a.bourse) == bourse_a + 950 and pv.caisse == caisse + 50)
	act(b, "cad_repondre", d.choix[0].args)
	ok("Une proposition ne sert qu'une fois", refus(b) != "")
	act(b, "cad_vendre", [p.id, "Aude", 0])
	d = res.dialogue(a.id)
	act(a, "cad_repondre", d.choix[1].args)
	ok("On peut refuser", p.proprio == b.cle)
	placer(a, Vector2(220, 250))
	act(b, "cad_vendre", [p.id, "Aude", 0])
	ok("Les deux doivent être chez le prévôt", refus(b).contains("présent"), refus(b))


func _droits() -> void:
	titre("Droits partagés")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno")
	var p := vide()
	act(a, "cad_acheter", [p.id])
	var r := [float(p.rects[0][0]), float(p.rects[0][1]), float(p.rects[0][0]) + 2, float(p.rects[0][1]) + 2]
	ok("Au départ, l'ami ne peut rien", cad.refus_batir(b.cle, r) != "")
	act(a, "cad_droits", [p.id, "Bruno", {"batir": true, "coffres": true}])
	ok("Donner le droit de bâtir", cad.refus_batir(b.cle, r) == "", refus(a))
	ok("Récolter reste interdit", not Cadastre.droit(p, b.cle, "recolter"))
	act(b, "cad_droits", [p.id, "Bruno", {"habiter": true}])
	ok("Seul le propriétaire donne des droits", refus(b) != "")
	act(a, "cad_droits", [p.id, "Bruno", {}])
	ok("Tout retirer", not p.droits.has(b.cle))


func _recolte() -> void:
	titre("Récolter chez quelqu'un")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno")
	var cible := -1
	var p := {}
	for id in sim.ressources:
		if sim.ressources[id].type == "buisson_baies":
			var q := cad.en(Vector2(sim.ressources[id].x, sim.ressources[id].z))
			if not q.is_empty() and q.zone != "ville":
				cible = id
				p = q
				break
	if cible < 0:
		for id in sim.ressources:
			var q := cad.en(Vector2(sim.ressources[id].x, sim.ressources[id].z))
			if not q.is_empty() and q.zone != "ville":
				cible = id
				p = q
				break
	pv._attribuer(p, a.cle, "Aude", "vendue")
	var rs: Dictionary = sim.ressources[cible]
	rs.coups = 0.1
	placer(b, Vector2(rs.x + 1.0, rs.z))
	b.jauges.energie = 100.0
	var karma := float(b.karma)
	sim.temps += 5.0
	sim._recolter(b, cible)
	ok("C'est du vol : le karma baisse", float(b.karma) < karma, "%.1f -> %.1f" % [karma, b.karma])
	rs.coups = 0.1
	rs.repousse_a = -1.0
	placer(a, Vector2(rs.x + 1.0, rs.z))
	karma = float(a.karma)
	sim._recolter(a, cible)
	ok("Chez soi, non", float(a.karma) == karma)


# ================================================================ bâtiments
func _maison_ville() -> void:
	titre("Maisons de la capitale")
	var a := riche(1, "Aude")
	var p := maison_ville()
	var s := pv.batiment_ville(p)
	ok("Le prix compte le bâtiment", int(p.prix) > Cadastre.prix_terrain(p) + 500, str(p.prix))
	act(a, "cad_acheter", [p.id])
	ok("La maison est à elle", s.proprio == a.cle and s.par == "Aude" and int(s.lits) > 0, refus(a))
	placer(a, Vector2(float(s.x), float(s.z)))
	sim.donner_a(a.inventaire, "Item_Dec_Lit", 1)
	var e: Dictionary = Inventaire.exemplaires(a.inventaire, "Item_Dec_Lit")[0]
	ok("On y pose un lit", sim._poser_meuble(a, int(e.u), float(s.x), float(s.z), 0.0) == "")
	a.inventaire = {"Item_Res_Bois": 20}
	var etabli := ""
	var ou := Vector2.ZERO
	for d in [Vector2(1.5, 1), Vector2(-1.5, 1), Vector2(1.5, -1), Vector2(-1.5, -1.5), Vector2(1.5, -1.8)]:
		ou = Vector2(float(s.x), float(s.z)) + d
		etabli = Regles.refus_pose(m, sim.structures.values(), sim.ressource_presente, a.pos, "etabli", ou.x, ou.y, cad, a.cle)
		if etabli == "":
			break
	ok("Un établi se pose dans sa maison, en ville", etabli == "", etabli)
	sim._construire(a, "etabli", ou.x, ou.y, 0.0)
	var pose: Array = sim.structures.values().filter(func(x): return x.type == "etabli")
	ok("…sur son plancher", pose.size() == 1 and absf(float(pose[0].y) - float(s.base_y)) < 0.3, "%s / %s" % [pose[0].y, s.base_y])
	act(a, "examiner", [int(s.id)])
	sim._action(a, "examiner", int(s.id))
	ok("Au menu de la porte : usages et clés", res.dialogue(1).get("choix", []).any(func(c): return c.type == "cad_batiment"), str(res.dialogue(1)))
	saison()
	ok("Un étage habité est taxé au m²", pv.impot(p) > roundi(int(p.prix) * 0.01))


func _usages() -> void:
	titre("Usages : taille minimale et taxe")
	var a := riche(1, "Aude")
	var p := maison_ville()
	act(a, "cad_acheter", [p.id])
	var s := pv.batiment_ville(p)
	placer(a, Vector2(float(s.x), float(s.z)))
	var avant := pv.impot(p)
	act(a, "cad_usage", [int(s.id), 0, "echoppe"])
	ok("Le propriétaire choisit l'usage du rez-de-chaussée", Cadastre.usage(s, 0) == "echoppe", refus(a))
	ok("Une échoppe est taxée plus qu'une habitation", pv.impot(p) > avant, "%d > %d" % [pv.impot(p), avant])
	var b := riche(2, "Bruno", Vector2(float(s.x), float(s.z)))
	act(b, "cad_usage", [int(s.id), 0, "atelier"])
	ok("Un autre ne le change pas", Cadastre.usage(s, 0) == "echoppe")
	var petit := {"w": 1, "d": 2, "etages": 1, "modules": []}
	ok("8 m² : une échoppe ou un entrepôt, oui", Cadastre.refus_usage(petit, 0, "echoppe") == "" and Cadastre.refus_usage(petit, 0, "entrepot") == "")
	ok("8 m² : un logement, non (9 m² au moins)", Cadastre.refus_usage(petit, 0, "habitation").contains("9"), Cadastre.refus_usage(petit, 0, "habitation"))
	ok("Étage inconnu", Cadastre.refus_usage(s, 7, "echoppe") != "")
	act(a, "cad_usage", [int(s.id), 1, "atelier"])
	a.etage = 1
	ok("L'atelier améliore la qualité", pv.logis.bonus_qualite(a) > 0.0)
	a.etage = 0
	ok("…seulement à son étage", pv.logis.bonus_qualite(a) == 0.0)


func _cles() -> void:
	titre("Portes fermées à clé")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno")
	var p := maison_ville()
	act(a, "cad_acheter", [p.id])
	var s := pv.batiment_ville(p)
	placer(a, Vector2(float(s.x), float(s.z)))
	var porte := {}
	for mo in s.modules:
		if int(mo.n) == 0 and str(mo.t).ends_with("_porte"):
			porte = mo
	var pp := Batiments.position_module(s, porte)
	var axe := (pp - Vector2(float(s.x), float(s.z)))
	var t: Array = sim.batiments._liste[int(s.id)].portes[0][0]
	var nrm := Vector2(-(t[1] - t[0]).y, (t[1] - t[0]).x).normalized()
	if nrm.dot(axe) < 0.0:
		nrm = -nrm
	var dehors := pp + nrm * 0.5
	var dedans := pp - nrm * 0.5
	var y := float(s.base_y)
	sim.batiments.passant = b.cle
	ok("Porte ouverte : on entre", not sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0))
	act(a, "cad_fermer", [int(s.id), 0, true])
	ok("Fermée à clé : un autre n'entre pas", sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0), refus(a))
	ok("…mais il peut sortir", not sim.batiments.bloque(Vector3(dedans.x, y, dedans.y), dehors, 0))
	sim.batiments.passant = a.cle
	ok("Le propriétaire entre", not sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0))
	sim.batiments.passant = "*"
	ok("Les PNJ passent", not sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0))
	act(a, "cad_entrant", [int(s.id), "Bruno", true])
	sim.batiments.passant = b.cle
	ok("Avec une clé, l'ami entre", not sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0), refus(a))
	act(a, "cad_entrant", [int(s.id), "Bruno", false])
	ok("On la lui reprend", sim.batiments.bloque(Vector3(dehors.x, y, dehors.y), dedans, 0))
	act(b, "cad_fermer", [int(s.id), 0, false])
	ok("Un autre ne déverrouille pas", bool(s.ferme["0"]))


func _etages() -> void:
	titre("Étages à louer")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno")
	var p := maison_ville()
	act(a, "cad_acheter", [p.id])
	var s := pv.batiment_ville(p)
	for j in [a, b]:
		placer(j, Vector2(float(s.x), float(s.z)))
	act(a, "cad_proposer_etage", [int(s.id), 1, 30])
	ok("Le propriétaire met l'étage à louer", int(s.a_louer["1"]) == 30, refus(a))
	var ba := int(a.bourse)
	act(b, "cad_louer_etage", [int(s.id), 1])
	ok("Bruno le loue : première saison payée au propriétaire", s.occupants["1"].cle == b.cle and int(a.bourse) == ba + 30, refus(b))
	ok("Chacun chez soi : l'occupant décide de sa porte", Cadastre.maitre_etage(s, 1) == b.cle and Cadastre.maitre_etage(s, 0) == a.cle)
	act(b, "cad_fermer", [int(s.id), 1, true])
	ok("Il ferme son étage à clé", not Cadastre.peut_entrer(s, 1, "quelquun") and Cadastre.peut_entrer(s, 1, b.cle))
	act(a, "cad_fermer", [int(s.id), 0, true])
	ok("Rez-de-chaussée fermé : le locataire traverse quand même", Cadastre.peut_entrer(s, 0, b.cle))
	ba = int(a.bourse)
	var bb := int(b.bourse)
	saison()
	ok("À chaque saison, le loyer va au propriétaire", bb - int(b.bourse) == 30, str(bb - int(b.bourse)))
	b.bourse = 0
	saison()
	ok("Un impayé : prévenu", s.occupants.has("1") and int(s.occupants["1"].retard) == 1)
	saison()
	ok("Deux : il doit partir", not s.occupants.has("1"))
	act(a, "cad_proposer_etage", [int(s.id), 1, 10])
	b.bourse = 100
	act(b, "cad_louer_etage", [int(s.id), 1])
	act(a, "cad_liberer_etage", [int(s.id), 1])
	ok("Le propriétaire donne congé : la saison payée est due", s.occupants.has("1") and s.occupants["1"].fin)
	saison()
	ok("…puis l'étage est libre", not s.occupants.has("1"))


func _comptoir() -> void:
	titre("Comptoir d'échoppe")
	var a := riche(1, "Aude")
	var b := riche(2, "Bruno")
	var p := maison_ville()
	act(a, "cad_acheter", [p.id])
	var s := pv.batiment_ville(p)
	placer(a, Vector2(float(s.x), float(s.z)))
	placer(b, Vector2(float(s.x) + 0.8, float(s.z)))
	sim.donner_a(a.inventaire, "Item_Dec_Comptoir", 1)
	var e: Dictionary = Inventaire.exemplaires(a.inventaire, "Item_Dec_Comptoir")[0]
	var r := sim._poser_meuble(a, int(e.u), float(s.x), float(s.z), 0.0)
	ok("Pas de comptoir dans une habitation", r.contains("échoppe"), r)
	act(a, "cad_usage", [int(s.id), 0, "echoppe"])
	ok("Dans une échoppe, oui", sim._poser_meuble(a, int(e.u), float(s.x), float(s.z), 0.0) == "")
	var c: Dictionary = sim.structures.values().filter(func(x): return x.type == "comptoir")[0]
	a.inventaire = {"Item_Res_Corde": 5}
	sim.donner_a(a.inventaire, "Item_Out_HachePierre", 1, "belle", a.cle)
	act(a, "cpt_vendre", [int(c.id), "Item_Res_Corde", -1, 4, 6])
	var h: Dictionary = Inventaire.exemplaires(a.inventaire, "Item_Out_HachePierre")[0]
	act(a, "cpt_vendre", [int(c.id), "", int(h.u), 1, 40])
	ok("Mettre en vente : une pile et une belle hache", c.vente.size() == 2 and int(a.inventaire.get("Item_Res_Corde", 0)) == 1, refus(a))
	sim.retirer_joueur(a.id)
	b.inventaire = {}
	b.bourse = 100
	act(b, "examiner", [int(c.id)])
	ok("Le client voit la marchandise", res.evenements(b.id, "comptoir").back().vente.size() == 2)
	act(b, "cpt_acheter", [int(c.id), 0, 3, 6])
	ok("Il achète, même si la marchande est absente", int(b.inventaire.get("Item_Res_Corde", 0)) == 3 and int(b.bourse) == 82, refus(b))
	act(b, "cpt_acheter", [int(c.id), 1, 1, 39])
	ok("Le prix affiché doit être le bon", refus(b).contains("prix"))
	act(b, "cpt_acheter", [int(c.id), 1, 1, 40])
	ok("La hache garde sa qualité", Inventaire.exemplaires(b.inventaire, "Item_Out_HachePierre")[0].q == "belle", refus(b))
	act(b, "cpt_relever", [int(c.id)])
	ok("Le client ne vide pas la caisse", int(c.caisse) == 58, refus(b))
	ok("La caisse et la marchandise ne sont pas publiques", not Simulation._structure_publique(c).has("caisse") and not Simulation._structure_publique(c).has("vente"))


# ================================================================ arpentage, prévôt, registre
func _arpentage() -> void:
	titre("Arpentage")
	var a := riche(1, "Aude")
	var libre := _terrain_libre()
	act(a, "cad_tracer", ["", [libre]])
	ok("Un joueur ordinaire ne trace pas", refus(a).contains("prévôt"), refus(a))
	sim.admin.roles["aude"] = "mj"
	act(a, "cad_tracer", ["", [libre]])
	var p := cad.en(Vector2(libre[0] + 1.0, libre[1] + 1.0))
	ok("Le MJ trace une parcelle", not p.is_empty() and p.id.begins_with("P"), refus(a))
	act(a, "cad_tracer", ["", [libre]])
	ok("Pas deux au même endroit", refus(a).contains("empiète"), refus(a))
	ok("Hors grille : refusé", cad.refus_trace(m, [[101.0, 100, 121, 120]]).contains("grille"))
	ok("Trop petit : refusé", cad.refus_trace(m, [[libre[0], libre[1], libre[0] + 4, libre[1] + 4]], [p.id]).contains("au moins"))
	ok("Dans la ville : refusé", cad.refus_trace(m, [[200, 246, 212, 258]]) != "")
	ok("Au gué : lieu réservé", cad.refus_trace(m, [[272, 254, 290, 270]]) != "")
	var milieu := float(libre[0]) + 12.0
	act(a, "cad_diviser", [p.id, "x", milieu])
	var q := cad.en(Vector2(milieu + 1.0, libre[1] + 1.0))
	ok("Diviser en deux", q.id != p.id and Cadastre.surface(p) + Cadastre.surface(q) == Cadastre.surface({"rects": [libre]}), refus(a))
	act(a, "cad_fusionner", [p.id, q.id])
	ok("Réunir : un seul rectangle", p.rects.size() == 1 and not cad.parcelles.has(q.id), refus(a))
	var b := riche(2, "Bruno")
	pv._attribuer(p, b.cle, "Bruno", "vendue")
	sim.admin.roles.clear()
	pv.nommer("Aude")
	res.vider()
	var plus_petit := [libre[0], libre[1], float(libre[2]) - 2.0, libre[3]]
	act(a, "cad_tracer", [p.id, [plus_petit]])
	var d := res.dialogue(b.id)
	ok("Parcelle vendue : le propriétaire doit accepter", p.rects[0] == libre and d.get("choix", []).size() == 2, refus(a))
	act(b, "cad_repondre", d.choix[0].args)
	ok("Il accepte : elle est redessinée", float(p.rects[0][2]) == plus_petit[2], refus(b))
	act(a, "cad_supprimer", [p.id])
	ok("On n'efface pas la parcelle de quelqu'un", cad.parcelles.has(p.id))
	var lot := vide()
	act(a, "cad_supprimer", [lot.id])
	ok("Un lot libre s'efface", not cad.parcelles.has(lot.id) and lot.id in pv.effaces, refus(a))


func _terrain_libre() -> Array:
	for x in range(100, 400, 6):
		for z in range(100, 400, 6):
			var r := [float(x), float(z), float(x + 24), float(z + 20)]
			if cad.refus_trace(m, [r]) == "" and Cadastre.zone_des_rects([r]) == "faubourg" and cad.refus_trace(m, [[r[0], r[1], r[0] + 12, r[3]]]) == "" and cad.refus_trace(m, [[r[0] + 12, r[1], r[2], r[3]]]) == "":
				return r
	return []


func _prevot_joueur() -> void:
	titre("Un joueur prévôt")
	var a := riche(1, "Aude")
	sim.admin.roles["mestre"] = "mj"
	var mj := riche(3, "Mestre")
	ok("Au départ, le PNJ", sim.admin.executer(mj, "/mj prevot").contains("Anselme"))
	sim.admin.executer(mj, "/mj prevot Aude")
	ok("Le MJ nomme un joueur", pv.prevot_cle == a.cle and pv.est_prevot(a))
	ok("Il reçoit la chaîne et son registre", int(a.inventaire.get("Item_Out_Chaine", 0)) == 1 and int(a.inventaire.get("Item_Registre_Prevot", 0)) == 1, str(a.inventaire))
	var p := vide()
	var base := int(p.prix)
	act(a, "cad_modifier", [p.id, "a_vendre", base * 10, "voisin bruyant"])
	ok("Il fixe un prix dans la fourchette (+50 % au plus)", int(p.prix) <= roundi(Cadastre.prix_terrain(p) * 1.5) + 1 and int(p.prix) >= base, "%d -> %d" % [base, p.prix])
	act(a, "cad_modifier", [p.id, "reservee", int(p.prix), "voisin bruyant"])
	ok("Il réserve un terrain pour la ville", p.statut == "reservee")
	act(a, "cad_ouvrir", ["prevot", ""])
	var ev: Dictionary = res.evenements(1, "cadastre").back()
	ok("Son registre personnel : ses notes et la caisse", ev.notes.get(p.id, "") == "voisin bruyant" and ev.has("caisse"))
	var b := riche(2, "Bruno")
	act(b, "cad_ouvrir", ["prevot", ""])
	ok("Un autre n'y a pas droit", res.evenements(2, "cadastre").is_empty() and refus(b) != "")
	act(b, "cad_ouvrir", ["registre", ""])
	ok("Le registre public ne montre pas ses notes", res.evenements(2, "cadastre").back().notes.is_empty())
	ok("Ailleurs qu'à la porte du prévôt, on achète auprès du joueur prévôt", _aupres(a, b))
	sim.admin.executer(mj, "/mj prevot aucun")
	ok("Le MJ lui retire la charge", not pv.est_prevot(a))


func _aupres(a: Dictionary, b: Dictionary) -> bool:
	placer(a, Vector2(222, 252))
	placer(b, Vector2(223, 253))
	return pv.au_comptoir(b)


func _registre() -> void:
	titre("Registre : un objet du monde")
	var a := riche(1, "Aude", Vector2(float(Donnees.parcelles.registre.x) + 1.0, float(Donnees.parcelles.registre.z)))
	act(a, "cad_ouvrir", ["registre", ""])
	ok("On le consulte sur son lutrin", res.evenements(1, "cadastre").size() == 1)
	placer(a, Vector2(222, 258))
	act(a, "cad_ouvrir", ["registre", ""])
	ok("De loin, non", res.evenements(1, "cadastre").is_empty() and refus(a).contains("lutrin"))
	ok("Il ne se prend pas : ce n'est ni une structure ni un objet", not Donnees.objets.has("Item_Registre") and not sim.structures.values().any(func(s): return s.type == "registre"))
	for q in [Vector2(float(Donnees.parcelles.registre.x), float(Donnees.parcelles.registre.z)), Vector2(float(Donnees.parcelles.prevot.x), float(Donnees.parcelles.prevot.z))]:
		ok("Le prévôt et le lutrin sont dehors, accessibles", sim.batiments.dedans(q.x, q.y).is_empty() and sim.batiments.segment_libre(Vector2(188.1, 240.25), q))


# ================================================================ existant et sauvegarde
func _acquis() -> void:
	titre("Droits acquis")
	var c := Cadastre.centre(vide())
	var lot := cad.en(c)
	for k in 2:
		sim.structures[7000 + k] = {"id": 7000 + k, "type": "etabli", "x": c.x + k * 5.0, "z": c.y, "angle": 0.0, "par": "Ancien", "proprio": "ancien"}
	sim.structures[7010] = {"id": 7010, "type": "feu_de_camp", "x": 120.0, "z": 180.0, "angle": 0.0, "par": "Ancien", "proprio": "ancien"}
	pv.droits_acquis()
	var p := cad.en(c)
	ok("L'existant reçoit une parcelle gratuite à son nom", p.proprio == "ancien" and p.acquis and p.id.begins_with("A"), str(p))
	ok("Deux constructions voisines : une seule parcelle", cad.en(c + Vector2(5, 0)).id == p.id)
	ok("Le lot libre s'efface", not cad.parcelles.has(lot.id))
	ok("Un feu n'en donne pas", cad.en(Vector2(120, 180)).is_empty())
	var n := cad.parcelles.size()
	pv.droits_acquis()
	ok("Une seule fois", cad.parcelles.size() == n)


func _abri() -> void:
	titre("Abri de fortune")
	var a := riche(1, "Aude")
	var q := _dehors()
	placer(a, q + Vector2(0, 3))
	a.inventaire = {"Item_Res_Bois": 20, "Item_Res_Fibre": 10}
	sim._construire(a, "abri", q.x, q.y, 0.0)
	var l: Array = sim.structures.values().filter(func(s): return s.type == "abri")
	ok("Hors parcelle, l'abri est temporaire", l.size() == 1 and l[0].has("fin_reelle"), str(res.refus(1)))
	sim.unix_force += 2.0 * 86400.0
	act(a, "cad_consolider", [int(l[0].id)])
	sim.unix_force += 2.0 * 86400.0
	pv._abris()
	ok("Consolidé, il tient", sim.structures.has(int(l[0].id)), refus(a))
	sim.unix_force += 2.0 * 86400.0
	pv._abris()
	ok("Sinon il s'effondre au bout de 3 jours réels", not sim.structures.has(int(l[0].id)))


func _sauvegarde() -> void:
	titre("Sauvegarde")
	if FileAccess.file_exists(CHEMIN):
		DirAccess.remove_absolute(CHEMIN)
	neuve(CHEMIN)
	var a := riche(1, "Aude")
	var p := vide()
	var mv := maison_ville()
	act(a, "cad_acheter", [p.id])
	act(a, "cad_acheter", [mv.id])
	var s := pv.batiment_ville(mv)
	placer(a, Vector2(float(s.x), float(s.z)))
	act(a, "cad_usage", [int(s.id), 0, "echoppe"])
	act(a, "cad_fermer", [int(s.id), 0, true])
	pv.nommer("Aude")
	pv.effaces = []
	pv._effacer(vide().id)
	var lot_efface: String = pv.effaces[0]
	pv.comptes[p.id] = {"du": 12, "retard": 1}
	var caisse := pv.caisse
	sim.sauvegarder()
	neuve(CHEMIN)
	ok("Les parcelles", cad.parcelles[p.id].proprio == a.cle and cad.parcelles[p.id].statut == "vendue")
	var s2 := pv.batiment_ville(cad.parcelles[mv.id])
	ok("Les maisons de la ville : propriétaire, usage, serrure", s2.proprio == a.cle and Cadastre.usage(s2, 0) == "echoppe" and bool(s2.ferme["0"]), str(s2.get("usages")))
	ok("Le prévôt, la caisse, les dettes, le registre", pv.prevot_cle == a.cle and pv.caisse == caisse and int(pv.comptes[p.id].du) == 12 and pv.journal.size() > 2)
	ok("Un lot effacé ne revient pas", not cad.parcelles.has(lot_efface))
	ok("Les autres lots suivent les données", cad.parcelles.size() == Donnees.capitale.batiments.size() + Donnees.parcelles.lots.size() - 1)
	DirAccess.remove_absolute(CHEMIN)
