extends BaseTest
## Lot 3 du 29/12 : géométrie des terrains, bornage en marchant, architecte, permis du greffier, réponse du prévôt.
## Lancer : godot --headless res://tests/test_bornage.tscn

const CHEMIN := "user://test_bornage.json"
const GUICHET := Vector2(188, 239.5)
var pv: Prevot
var cad: Cadastre
var bor: Bornage
var ou: Vector2                  # un coin de prairie libre


func _ready() -> void:
	preparer()
	nom_test = "BORNAGE"
	parcelles_obligatoires = true
	var t0 := Time.get_ticks_msec()
	for f in [_geometrie, _regles, _accroche, _prevot, _permis, _refus, _architecte, _reponses, _presence, _sauvegarde]:
		_neuve()
		await f.call()
	bilan(t0)


func _neuve(sauvegarde := "") -> void:
	nouvelle_sim(sauvegarde)
	pv = sim.prevot
	cad = pv.cad
	bor = pv.bornage
	sim.unix_force = sim.calendrier_debut + 86400.0
	ou = _prairie()


func act(j: Dictionary, type: String, args := []) -> String:
	sim.temps += 1.0
	res.vider()
	sim._action_ext(j, type, args)
	var r := res.refus(j.id)
	return str(r.back()) if not r.is_empty() else ""


## Un carré libre de 40 m hors des faubourgs.
func _prairie() -> Vector2:
	for x in range(40, 460, 8):
		for z in range(40, 460, 8):
			var r := Cadastre.rect(x, z, x + 40, z + 40)
			if cad.refus_trace(m, r) == "" and Cadastre.zone_des_bornes(r) == "campagne":
				return Vector2(x, z)
	return Vector2.INF


func riche(id: int, nom: String, q := GUICHET) -> Dictionary:
	var j := joueur(id, nom, q)
	j.bourse = 100000
	return j


## Marche d'une borne à l'autre et plante ; rend le premier refus.
func borner(j: Dictionary, points: Array, fermer := true) -> String:
	for q in points + ([points[0]] if fermer else []):
		placer(j, ou + q)
		var e := act(j, "bor_planter")
		if e != "":
			return e
	return ""


const PENTAGONE := [Vector2(2, 4), Vector2(18, 1), Vector2(27, 14), Vector2(15, 26), Vector2(3, 20)]


# ================================================================
func _geometrie() -> void:
	titre("Géométrie")
	var tri := {"bornes": [[0, 0], [10, 0], [0, 10]]}
	ok("Surface d'un triangle", Cadastre.surface(tri) == 50.0)
	ok("Centre d'un triangle", Cadastre.centre(tri).distance_to(Vector2(10, 10) / 3.0) < 0.01)
	var el := {"bornes": [[0, 0], [20, 0], [20, 4], [4, 4], [4, 20], [0, 20]]}
	ok("Un terrain en L : le point d'étiquette est bien dedans", Geometry2D.is_point_in_polygon(Cadastre.dedans(el), Cadastre.contour(el)))
	ok("Distance : 0 dedans, au côté le plus proche dehors", Cadastre.distance(el, Vector2(2, 2)) == 0.0 and absf(Cadastre.distance(el, Vector2(10, 9)) - 5.0) < 0.01)
	var deux := Cadastre.couper(Cadastre.poly(Cadastre.rect(0, 0, 20, 10)), Vector2(5, 0), Vector2(15, 10))
	ok("Couper en biais : deux moitiés", deux.size() == 2 and absf(Cadastre.aire(deux[0]) - 100.0) < 0.1 and absf(Cadastre.aire(deux[1]) - 100.0) < 0.1)
	ok("Une ligne à côté ne coupe rien", Cadastre.couper(Cadastre.poly(Cadastre.rect(0, 0, 20, 10)), Vector2(30, 0), Vector2(30, 5)).is_empty())
	ok("Réunir deux voisins : quatre bornes", Cadastre.reunir(Cadastre.poly(Cadastre.rect(0, 0, 10, 10)), Cadastre.poly(Cadastre.rect(10, 0, 20, 10))).size() == 4)
	ok("Deux terrains éloignés ne se réunissent pas", Cadastre.reunir(Cadastre.poly(Cadastre.rect(0, 0, 10, 10)), Cadastre.poly(Cadastre.rect(12, 0, 20, 10))).is_empty())
	ok("Les anciennes parcelles en rectangles se convertissent", Cadastre.depuis_rects([[0, 0, 10, 10], [10, 0, 20, 4]]).size() == 6)


func _regles() -> void:
	titre("Règles")
	var t := func(l: Array) -> Array: return l.map(func(q): return [ou.x + q[0], ou.y + q[1]])
	ok("Un pentagone est permis", cad.refus_trace(m, PENTAGONE.map(func(q): return [ou.x + q.x, ou.y + q.y])) == "")
	ok("Un triangle aussi", cad.refus_trace(m, t.call([[0, 0], [30, 0], [0, 30]])) == "")
	ok("Des côtés qui se croisent : non", cad.refus_trace(m, t.call([[0, 0], [30, 30], [30, 0], [0, 30]])).contains("croisent"))
	ok("Deux bornes : non", cad.refus_trace(m, t.call([[0, 0], [30, 30]])).contains("trois"))
	ok("Trop étroit : non", cad.refus_trace(m, t.call([[0, 0], [40, 0], [40, 2.2], [0, 2.2]])) != "")
	ok("Trop grand : non", cad.refus_trace(m, t.call([[-20, -20], [60, -20], [60, 60], [-20, 60]])) != "")
	var rond := range(13).map(func(k): return [ou.x + 20 + 15 * cos(TAU * k / 13.0), ou.y + 20 + 15 * sin(TAU * k / 13.0)])
	ok("Treize bornes : non", cad.refus_trace(m, rond).contains("Douze"))
	var lot: Dictionary = cad.parcelles.values().filter(func(p): return p.id.begins_with("C"))[0]
	var c := Cadastre.centre(lot)
	ok("Sur le terrain d'un autre : non", cad.refus_trace(m, Cadastre.rect(c.x, c.y, c.x + 16, c.y + 16)).contains("empiète") or cad.refus_trace(m, Cadastre.rect(c.x - 16, c.y - 16, c.x, c.y)).contains("empiète"))
	Donnees.parcelles.voies = [{"nom": "chemin d'essai", "largeur": 4.0, "points": [[ou.x - 10.0, ou.y + 15.0], [ou.x + 60.0, ou.y + 15.0]]}]
	ok("Un passage bouché : non", cad.refus_trace(m, t.call([[0, 0], [30, 0], [30, 30], [0, 30]])).contains("passage"))
	ok("Au bord du chemin : oui", cad.refus_trace(m, t.call([[0, 0], [30, 0], [30, 13], [0, 13]])) == "")
	Donnees.parcelles.erase("voies")


func _accroche() -> void:
	titre("Une borne s'accroche au voisin")
	cad.remplacer({"id": "P90", "zone": "campagne", "bornes": Cadastre.rect(ou.x, ou.y, ou.x + 15, ou.y + 15), "statut": "a_vendre", "proprio": "", "nom": "", "droits": {}, "prix": 1})
	ok("À sa borne", cad.accrocher(ou + Vector2(15.7, 14.6)) == ou + Vector2(15, 15))
	ok("À sa limite", absf(cad.accrocher(ou + Vector2(15.6, 7.2)).x - ou.x - 15.0) < 0.05)
	ok("Loin de tout : au demi-mètre", cad.accrocher(ou + Vector2(30.3, 7.2)) == ou + Vector2(30.5, 7.0))
	ok("Deux voisins collés ne se gênent pas", cad.refus_trace(m, Cadastre.rect(ou.x + 15, ou.y, ou.x + 30, ou.y + 15)) == "")


func _prevot() -> void:
	titre("Le prévôt borne en marchant")
	var a := riche(1, "Aude")
	ok("Sans titre, on ne borne pas", act(a, "bor_commencer").contains("permis"))
	pv.nommer("Aude")
	ok("Le prévôt peut commencer", act(a, "bor_commencer") == "" and res.evenements(1, "bornage").back().titre == "prevot")
	ok("Cinq bornes, puis retour à la première", borner(a, PENTAGONE) == "")
	var p := cad.en(ou + Vector2(14, 12))
	ok("Le terrain est aussitôt à vendre", p.get("statut", "") == "a_vendre" and p.bornes.size() == 5, str(p))
	ok("Il ne reste pas de bornage en cours", not a.has("bornage") and res.evenements(1, "bornage").back().titre == "")
	ok("Son prix suit sa surface", int(p.prix) == roundi(Cadastre.surface(p)))
	act(a, "bor_commencer")
	placer(a, ou + Vector2(10, 12))
	act(a, "bor_planter")
	placer(a, ou + Vector2(35, 12))
	act(a, "bor_planter")
	placer(a, ou + Vector2(35, 30))
	ok("Une borne qui empiète est refusée tout de suite", act(a, "bor_planter").contains("empiète") and a.bornage.pts.size() == 2)
	act(a, "bor_oter")
	ok("On ôte la dernière borne", a.bornage.pts.size() == 1)
	act(a, "bor_abandonner")
	ok("On abandonne", not a.has("bornage"))


func _permis() -> void:
	titre("Permis de bornage")
	var b := riche(2, "Bruno")
	act(b, "parler", ["prevot"])
	ok("Sans prévôt joueur, le greffier propose un permis", res.dialogue(2).choix.any(func(c): return c.type == "bor_permis"))
	var bourse := int(b.bourse)
	ok("Il se paie", act(b, "bor_permis") == "" and int(b.inventaire.get(Bornage.PERMIS, 0)) == 1 and int(b.bourse) == bourse - int(Bornage.reg("prix_permis")))
	ok("Un seul à la fois", act(b, "bor_permis").contains("seul"))
	act(b, "bor_commencer")
	sim.admin.roles["mestre"] = "mj"
	var mj := riche(3, "Mestre", Vector2(222, 252))
	ok("Il borne son terrain", borner(b, PENTAGONE) == "")
	var p := cad.en(ou + Vector2(14, 12))
	ok("Terrain provisoire, à son nom", p.statut == "provisoire" and p.proprio == b.cle)
	ok("Le permis a servi", int(b.inventaire.get(Bornage.PERMIS, 0)) == 0)
	ok("Le MJ présent est prévenu", res.evenements(3, "message").any(func(e): return str(e.get("texte", "")).contains("Bruno")), str(res.evenements(3, "message")))
	var c := ou + Vector2(14, 12)
	placer(b, c + Vector2(2, 0))
	b.inventaire = {"Item_Res_Bois": 40, "Item_Res_Planche": 40, "Item_Res_Fibre": 20, "Item_Res_Pierre": 10}
	ok("On s'y installe : un coffre", cad.refus_batir(b.cle, [c.x - 1, c.y - 1, c.x + 1, c.y + 1]) == "")
	ok("Mais pas de chantier", cad.refus_batir(b.cle, [c.x - 1, c.y - 1, c.x + 1, c.y + 1], true).contains("provisoire"))
	ok("Un voisin n'y pose rien", cad.refus_batir("autre", [c.x - 1, c.y - 1, c.x + 1, c.y + 1]) != "")
	sim.unix_force += 20.0 * 86400.0
	pv.percevoir()
	ok("Pas d'impôt tant qu'il est provisoire", pv.comptes.is_empty() and p.proprio == b.cle)
	ok("Un joueur ne répond pas à sa propre demande", act(b, "bor_repondre", [1, true, ""]) != "")
	act(mj, "bor_repondre", [1, true, "Bel endroit."])
	p = cad.parcelles[p.id]
	ok("Le MJ accepte : à vendre, promis à Bruno", p.statut == "a_vendre" and p.promis.cle == b.cle and bor.demandes.is_empty())
	ok("Bruno reçoit une lettre", sim.courrier.en_route.any(func(l): return l.cle == b.cle and str(l.lettre.lettre.texte).contains("Bel endroit")))
	var autre := riche(4, "Clovis", c)
	ok("Un autre ne peut pas l'acheter", act(autre, "cad_acheter", [p.id]).contains("promis"))
	ok("Bruno l'achète", act(b, "cad_acheter", [p.id]) == "" and p.statut == "vendue" and p.proprio == b.cle and not p.has("promis"))
	ok("Et peut y bâtir", cad.refus_batir(b.cle, [c.x - 1, c.y - 1, c.x + 1, c.y + 1], true) == "")


func _refus() -> void:
	titre("Le prévôt refuse")
	var b := riche(2, "Bruno")
	act(b, "bor_permis")
	act(b, "bor_commencer")
	borner(b, PENTAGONE)
	var id: String = cad.en(ou + Vector2(14, 12)).id
	placer(b, GUICHET)
	ok("Une seule demande à la fois", act(b, "bor_permis").contains("seul"))
	sim.admin.roles["mestre"] = "mj"
	var mj := riche(3, "Mestre")
	act(mj, "bor_repondre", [1, false, "Trop près du gué."])
	ok("Le terrain redevient libre", not cad.parcelles.has(id) and res.evenements(2, "parcelle_retiree").size() == 1)
	ok("Le permis est rendu", int(b.inventaire.get(Bornage.PERMIS, 0)) == 1)
	act(b, "bor_commencer")
	borner(b, PENTAGONE)
	sim.retirer_joueur(b.id)
	act(mj, "bor_repondre", [2, false, ""])
	ok("Absent : le permis l'attend en consigne", int(pv.consignes.get("bruno", {}).get(Bornage.PERMIS, 0)) == 1, str(pv.consignes))
	b = riche(2, "Bruno")
	act(b, "cad_consigne")
	act(b, "bor_commencer")
	borner(b, PENTAGONE)
	placer(b, GUICHET)
	ok("Il peut renoncer", act(b, "bor_renoncer") == "" and bor.demandes.is_empty() and int(b.inventaire.get(Bornage.PERMIS, 0)) == 1)


func _architecte() -> void:
	titre("Un architecte borne pour quelqu'un")
	var a := riche(1, "Aude", ou)
	sim.donner_a(a.inventaire, Bornage.CHAINE, 1)
	ok("La chaîne ne suffit pas", act(a, "bor_commencer") != "")
	a.talents.append("architecture")
	ok("Avec le talent, oui", act(a, "bor_commencer") == "" and a.bornage.titre == "architecte")
	var b := riche(2, "Bruno", ou + Vector2(6, 6))
	borner(a, PENTAGONE)
	var d := res.dialogue(1)
	ok("On lui demande pour qui", d.get("choix", []).size() == 2, str(d))
	act(a, "bor_fermer", [str(b.pseudo)])
	ok("La demande est au nom de Bruno", bor.demandes.size() == 1 and bor.demandes[1].cle == b.cle and bor.demandes[1].par == "Aude" and cad.en(ou + Vector2(14, 12)).proprio == b.cle)
	ok("La chaîne se fabrique", Donnees.recettes.has("chaine_arpenteur"))


func _reponses() -> void:
	titre("Registre du prévôt")
	var a := riche(1, "Aude")
	pv.nommer("Aude")
	sim.retirer_joueur(1)
	sim.unix_force += 4.0 * 86400.0
	var b := riche(2, "Bruno")
	act(b, "parler", ["prevot"])
	ok("Prévôt absent depuis 4 jours : le greffier vend des permis", res.dialogue(2).choix.any(func(c): return c.type == "bor_permis"))
	act(b, "bor_permis")
	act(b, "bor_commencer")
	borner(b, PENTAGONE)
	ok("Une lettre part au prévôt absent", sim.courrier.en_route.any(func(l): return l.cle == "aude"))
	res.vider()
	a = riche(1, "Aude")
	ok("À son retour, on le prévient", res.evenements(1, "message").any(func(e): return str(e.texte).contains("demande")))
	act(a, "cad_ouvrir", ["prevot", ""])
	ok("La demande est dans son registre", res.evenements(1, "cadastre").back().demandes.size() == 1)
	var p := cad.en(ou + Vector2(14, 12))
	var plus: Array = p.bornes.duplicate(true)
	plus[2] = [ou.x + 24.0, ou.y + 13.0]
	ok("Il peut retoucher les bornes avant de répondre", act(a, "cad_tracer", [p.id, plus]) == "" and p.statut == "provisoire", str(res.refus(1)))
	ok("Il accepte", act(a, "bor_repondre", [1, true, ""]) == "" and p.statut == "a_vendre")
	sim.unix_force += 8.0 * 86400.0
	sim._tick = 1200
	bor.chaque_seconde()
	ok("Après sept jours, la promesse tombe", not p.has("promis"))


func _presence() -> void:
	titre("Quand le prévôt est là")
	var a := riche(1, "Aude")
	pv.nommer("Aude")
	var b := riche(2, "Bruno")
	pv.chaque_seconde()
	act(b, "parler", ["prevot"])
	var types: Array = res.dialogue(2).choix.map(func(c): return c.type)
	ok("Pas de permis : on demande au prévôt", not "bor_permis" in types and "bor_demander" in types)
	ok("Acheter un permis est refusé", act(b, "bor_permis").contains("prévôt"))
	ok("La demande est transmise", act(b, "bor_demander") == "" and res.evenements(1, "message").any(func(e): return str(e.texte).contains("Bruno")))
	ok("Une fois par demi-journée", act(b, "bor_demander").contains("déjà"))


func _sauvegarde() -> void:
	titre("Sauvegarde")
	var b := riche(2, "Bruno")
	act(b, "bor_permis")
	act(b, "bor_commencer")
	borner(b, PENTAGONE)
	var id: String = bor.demandes[1].id
	sim.chemin_sauvegarde = CHEMIN
	sim.sauvegarder()
	_neuve(CHEMIN)
	ok("La demande et le terrain provisoire sont gardés", bor.demandes.size() == 1 and cad.parcelles[id].statut == "provisoire" and cad.parcelles[id].bornes.size() == 5, str(bor.demandes))
	# une partie d'avant le bornage libre
	var d := pv.exporter()
	d.parcelles = {"P01": {"id": "P01", "zone": "campagne", "rects": [[ou.x, ou.y, ou.x + 20, ou.y + 20]], "prix": 400, "statut": "vendue", "proprio": "x", "nom": "X", "droits": {}}}
	d.erase("bornage")
	var la := ou
	_neuve()
	pv.importer(d)
	ok("Une ancienne parcelle rectangulaire se relit", cad.parcelles.P01.bornes.size() == 4 and not cad.parcelles.P01.has("rects") and cad.en(la + Vector2(5, 5)).get("id", "") == "P01")
	DirAccess.remove_absolute(CHEMIN)
