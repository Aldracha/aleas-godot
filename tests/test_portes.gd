extends BaseTest
## Lot 2 du 29/12 : portes ouvertes ou fermées, serrures et clés, doubles, bêtes et PNJ, conversion des anciennes parties, enseignes.
## Lancer : godot --headless res://tests/test_portes.tscn

var s: Dictionary
var k := 0
var dehors: Vector2
var dedans: Vector2


func _ready() -> void:
	preparer()
	nom_test = "PORTES"
	var t0 := Time.get_ticks_msec()
	for f in [_ouvrir, _serrures, _cles, _passants, _conversion, _ville, _enseignes, _affichage]:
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


func _ouvrir() -> void:
	titre("Ouvrir et fermer")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	var b := joueur(2, "Bruno", Vector2(150, 200))
	ok("Fermée : on ne passe pas", not passe(a.cle, dehors, dedans))
	placer(a, dehors + (dehors - dedans) * 5.0)
	ok("De loin : refusé", act(a, "porte", [s.id, k]).contains("loin"))
	placer(b, dehors)
	ok("Un clic, n'importe qui l'ouvre", act(b, "porte", [s.id, k]) == "" and Portes.etat(s, s.modules[k]).o, refus_de(b))
	ok("On passe, dans les deux sens", passe(b.cle, dehors, dedans) and passe(b.cle, dedans, dehors))
	ok("Un petit message, pas tout le bâtiment", res.evenements(1, "porte").size() == 1 and res.evenements(1, "structure").is_empty())
	placer(b, (dehors + dedans) * 0.5)
	ok("Pas sur le nez de quelqu'un", act(b, "porte", [s.id, k]).contains("embrasure"))
	placer(b, dedans)
	ok("Un autre clic la ferme : on est dedans, porte close", act(b, "porte", [s.id, k]) == "" and not passe(b.cle, dedans, dehors))


func refus_de(j: Dictionary) -> String:
	return str(res.refus(j.id))


func _serrures() -> void:
	titre("Serrures")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	placer(a, dehors)
	var b := joueur(2, "Bruno", dehors + Vector2(0.7, 0))
	ok("Sans serrure, pas de verrou", act(a, "porte_verrou", [s.id, k, true]).contains("serrure"))
	sim.donner_a(a.inventaire, "Item_Res_Planche", 4)
	sim.donner_a(a.inventaire, "Item_Res_Corde", 2)
	sim.structures[80001] = {"id": 80001, "type": "etabli", "x": dehors.x + 1.0, "z": dehors.y + 1.0}
	sim.temps += 2.0
	sim._fabriquer(a, "serrure")
	var l := Inventaire.exemplaires(a.inventaire, "Item_Serrure")
	var c := Inventaire.exemplaires(a.inventaire, "Item_Cle")
	ok("Fabriquée avec ses deux clés, au même numéro", l.size() == 1 and c.size() == 2 and int(c[0].num) == int(l[0].num) and int(c[1].num) == int(l[0].num), str([l.size(), c.size(), refus_de(a)]))
	var num := int(l[0].num)
	ok("Un autre ne la pose pas chez moi", act(b, "porte_serrure", [s.id, k]).contains("chez toi"))
	ok("Je la pose", act(a, "porte_serrure", [s.id, k]) == "" and Portes.numeros(s) == [num] and Inventaire.exemplaires(a.inventaire, "Item_Serrure").is_empty())
	ok("La clé dit d'où elle est", Inventaire.decrire(Inventaire.exemplaires(a.inventaire, "Item_Cle")[0]).contains(str(s.nom)))
	ok("Fermée à clé", act(a, "porte_verrou", [s.id, k, true]) == "" and act(b, "porte", [s.id, k]).contains("clé"))
	ok("Sans la clé, on ne verrouille pas non plus", act(b, "porte_verrou", [s.id, k, false]).contains("pas la clé"))
	ok("Avec la clé, un clic déverrouille et ouvre", act(a, "porte", [s.id, k]) == "" and Portes.etat(s, s.modules[k]).get("o", false))
	act(a, "porte", [s.id, k])
	act(a, "porte_verrou", [s.id, k, true])
	sim.donner_a(a.inventaire, "Item_Serrure", 1)
	ok("Changer la serrure : l'ancien numéro n'ouvre plus", act(a, "porte_serrure", [s.id, k]) == "" and Portes.numeros(s) != [num])
	act(a, "examiner", [s.id])
	ok("E, à la porte, propose le verrou et la serrure", res.dialogue(1).get("choix", []).filter(func(x): return str(x.type).begins_with("porte_")).size() == 2)


func _cles() -> void:
	titre("Clés")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	placer(a, dehors)
	var b := joueur(2, "Bruno", dehors + Vector2(0.8, 0))
	sim.donner_a(a.inventaire, "Item_Serrure", 1)
	act(a, "porte_serrure", [s.id, k])
	act(a, "porte_verrou", [s.id, k, true])
	var c: Dictionary = Inventaire.exemplaires(a.inventaire, "Item_Cle")[0]
	ok("Donner cette clé-là", act(a, "donner_ex", [2, int(c.u)]) == "" and Portes.a_la_cle(b.inventaire, int(c.num)))
	ok("Bruno entre", act(b, "porte", [s.id, k]) == "")
	act(b, "porte", [s.id, k])
	sim.donner_a(b.inventaire, "Item_Res_Bois", 2)
	ok("Un double demande un établi", act(b, "cle_double", [int(c.u)]).contains("établi"))
	sim.structures[80001] = {"id": 80001, "type": "etabli", "x": b.pos.x + 1.0, "z": b.pos.z}
	ok("À l'établi, il en taille un", act(b, "cle_double", [int(c.u)]) == "" and Inventaire.exemplaires(b.inventaire, "Item_Cle").size() == 2)
	for e in Inventaire.exemplaires(b.inventaire, "Item_Cle").duplicate():
		sim.retirer_exemplaire(b.inventaire, int(e.u))
	act(a, "porte_verrou", [s.id, k, true])
	ok("Clé perdue, porte close", act(b, "porte", [s.id, k]).contains("clé"))
	ok("Une clé ne pèse presque rien et se range", Charge.poids_exemplaire(c) < 0.1 and Inventaire.est_unique("Item_Cle"))


func _passants() -> void:
	titre("Qui passe")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	ok("Les gens du pays poussent la porte", passe("*", dehors, dedans))
	ok("Les bêtes et les brigands, non", not passe("!", dehors, dedans))
	s.portes = {Portes.nom_porte(s.modules[k]): {"o": true}}
	ok("…sauf si on l'a laissée ouverte", passe("!", dehors, dedans))


func _conversion() -> void:
	titre("Anciennes parties")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	s.ferme = {"0": true}
	s.entrants = ["bruno"]
	sim.portes.convertir(s)
	ok("La porte fermée par droit devient une serrure verrouillée", Portes.numeros(s).size() == 1 and Portes.etat(s, s.modules[k]).v and not s.ferme.has("0"))
	ok("Le propriétaire présent reçoit deux clés", Inventaire.exemplaires(a.inventaire, "Item_Cle").size() == 2)
	ok("L'absent retrouve la sienne en consigne", Portes.a_la_cle(sim.prevot.consignes.get("bruno", {}), Portes.numeros(s)[0]))


func _ville() -> void:
	titre("En ville")
	var a := joueur(1, "Aude", Vector2(150, 200))
	s = sim.structures.values().filter(func(x): return Capitale.est_ville(x) and x.get("proprio", "") == "")[0]
	reperer()
	placer(a, dehors)
	ok("On ouvre une porte de la ville", act(a, "porte", [s.id, k]) == "")
	sim.temps += 200.0
	placer(a, dehors + (dehors - dedans) * 3.0)
	sim.portes.chaque_seconde()
	ok("Elle se referme seule", not Portes.etat(s, s.modules[k]).get("o", false))


func _enseignes() -> void:
	titre("Enseignes")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	placer(a, dehors)
	var b := joueur(2, "Bruno", dehors)
	ok("Il faut une planche", act(a, "enseigne", [s.id, "Chez Aude", "ecu", "pain", "guede"]).contains("planche"))
	sim.donner_a(a.inventaire, "Item_Res_Planche", 1)
	ok("Le nom qu'on veut, sur n'importe quel bâtiment", act(a, "enseigne", [s.id, "Chez Aude", "ecu", "pain", "guede"]) == "" and s.enseigne.texte == "Chez Aude")
	ok("La retoucher ne coûte rien", act(a, "enseigne", [s.id, "La Miche Dorée", "fronton", "pain", "sapin"]) == "" and s.enseigne.style == "fronton")
	ok("Un autre n'y touche pas", act(b, "enseigne", [s.id, "Voleuse !", "ecu", "", "brou"]) != "" and s.enseigne.texte == "La Miche Dorée")
	ok("Un modèle inconnu est refusé", act(a, "enseigne", [s.id, "x", "neon", "", "brou"]) != "")
	act(a, "enseigne", [s.id, "Un nom vraiment beaucoup trop long pour une planche", "planche", "", "brou"])
	ok("Le texte est coupé", str(s.enseigne.texte).length() <= int(Donnees.portes_.reglages.enseigne_max))
	act(a, "enseigne", [s.id, "", "planche", "", "brou"])
	ok("Vide : décrochée", not s.has("enseigne"))
	for style in Donnees.portes_.enseignes.styles:
		for mo in Donnees.portes_.enseignes.motifs:
			var n := Enseignes.creer({"texte": "Essai", "style": style, "motif": mo, "couleur": "brou"})
			if n.get_child_count() < 2 or (mo != "" and not Enseignes.MOTIFS.has(mo)):
				ok("Enseigne %s / %s" % [style, mo], false)
			n.free()
	ok("Quatre styles, onze motifs : tous se dessinent", Donnees.portes_.enseignes.styles.size() == 4 and Donnees.portes_.enseignes.motifs.size() == 12)


func _affichage() -> void:
	titre("À l'écran")
	var a := joueur(1, "Aude", Vector2(150, 200))
	maison(a)
	var v := MondeVisuel.new(m)
	var hote := Node3D.new()
	add_child(hote)
	hote.add_child(v)
	v.ajouter_structure(s)
	var cam := Camera3D.new()
	hote.add_child(cam)
	cam.global_position = Vector3(dehors.x, float(s.base_y) + 1.6, dehors.y)
	cam.current = true
	ok("Un battant par porte", v._portes.size() == s.modules.filter(func(x): return Portes.est_porte(x)).size())
	var gond: Node3D = v._portes[0].gond
	var ferme := gond.basis
	s.portes = {Portes.nom_porte(s.modules[k]): {"o": true, "s": 12}}
	for i in 30:
		v.animer_portes(0.1, [])
	ok("Ouverte, elle a tourné", absf(gond.basis.get_euler().y - ferme.get_euler().y) > 1.2)
	ok("Sa serrure se voit", gond.has_node("serrure"))
	s.portes = {}
	for i in 30:
		v.animer_portes(0.1, [])
	ok("Refermée", gond.basis.is_equal_approx(ferme))
	for i in 30:
		v.animer_portes(0.1, [Vector3(dehors.x, float(s.base_y), dehors.y)])
	ok("Un habitant qui passe la pousse", absf(gond.basis.get_euler().y - ferme.get_euler().y) > 1.2)
	hote.queue_free()
	await get_tree().process_frame
