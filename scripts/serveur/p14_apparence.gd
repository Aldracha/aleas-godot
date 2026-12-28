class_name Allure
extends RefCounted
## Lot 4 — ce que l'apparence doit au serveur : elle est enregistrée à la création (taille fixe), puis évolue :
## vêtements portés, morphologie selon l'alimentation, cheveux qui grisonnent et calvitie avec l'âge, coupe et
## teinture chez la barbière. Seuls les personnages composés sont concernés ; une skin complète reste telle quelle.
## Données : donnees/p14_apparence.json · Code partagé : scripts/commun/apparence.gd · Notes : docs/apparence.md

var sim: Simulation
var D: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.apparence


## À l'arrivée : skin est ce que demande le client. Un code « app_… » ne vaut que la première fois ; ensuite, c'est
## l'apparence enregistrée qui compte (on ne change pas de taille en se reconnectant).
func arriver(j: Dictionary, skin: String, sauve: Dictionary) -> void:
	var connue: Dictionary = sauve.apparence if typeof(sauve.get("apparence")) == TYPE_DICTIONARY else {}
	j.corpulence = clampf(float(sauve.get("corpulence", 0.0)), -100.0, 100.0)
	if not skin.begins_with(Apparence.PREFIXE):
		j.apparence_gardee = connue          # il joue avec une skin complète : on n'oublie pas l'autre pour autant
		return
	if not connue.is_empty():
		j.apparence = Apparence.valider(connue)
	else:
		var a := Apparence.decoder(skin)
		j.apparence = Apparence.valider(Apparence.genes(a)) if not a.is_empty() else Apparence.defaut()
		j.corpulence = (int(j.apparence.morpho) - 1) * float(D.corpulence.depart)
	j.skin = code(j)


## Gris et calvitie : chacun blanchit plus ou moins tôt, et une partie des hommes seulement se dégarnit (tirage fixe,
## tiré du nom du personnage : il ne change pas d'une connexion à l'autre).
func vieillesse(j: Dictionary) -> Array:
	var A: Dictionary = D.age
	var ecart := int(A.ecart_ans)
	var a: float = sim.vie.age(j) + posmod(hash(str(j.cle) + "/gris"), 2 * ecart + 1) - ecart
	var gris := 0
	for g in A.gris:
		if a >= float(g[0]):
			gris += 1
	var calvitie := 0
	if j.apparence.sexe == "m" and posmod(hash(str(j.cle) + "/calvitie"), 100) < float(A.part_chauves) * 100.0:
		for g in A.calvitie:
			if a >= float(g):
				calvitie += 1
	return [gris, calvitie]


func code(j: Dictionary) -> String:
	var tenue := {}
	for p in Apparence.PLACES:
		tenue[p] = str(j.equipement.get(p, {}).get("o", ""))
	var v := vieillesse(j)
	return Apparence.encoder(j.apparence, {"gris": v[0], "calvitie": v[1], "tenue": tenue})


## Recalcule le code ; s'il a changé, tout le monde l'apprend (y compris ceux qui sont loin : ils le verront arriver).
func maj(j: Dictionary) -> void:
	if j.get("apparence", {}).is_empty():
		return
	var c := code(j)
	if c == j.skin:
		return
	j.skin = c
	sim._diffuser_tous({"t": "apparence", "id": j.id, "main": sim.objet_en_main(j), "skin": c})


## Toutes les 10 secondes : la corpulence suit l'alimentation (temps connecté), et l'âge fait son œuvre.
func entretenir(j: Dictionary, secondes: float) -> void:
	if j.get("apparence", {}).is_empty():
		return
	var C: Dictionary = D.corpulence
	var jours := secondes / float(sim.R.duree_jour)
	var avant := float(j.corpulence)
	var faim := float(j.jauges.faim)
	if faim >= float(C.repu):
		j.corpulence = avant + float(C.prise_par_jour) * jours
	elif faim <= float(C.creux):
		j.corpulence = avant - float(C.perte_par_jour) * jours
	else:
		j.corpulence = move_toward(avant, 0.0, float(C.retour_par_jour) * jours)
	j.corpulence = clampf(j.corpulence, -100.0, 100.0)
	var m := int(j.apparence.morpho)
	var x := float(j.corpulence)
	var voulu := m
	if x >= float(C.seuil):
		voulu = 2
	elif x <= -float(C.seuil):
		voulu = 0
	elif absf(x) < float(C.retour):
		voulu = 1
	if voulu != m:
		j.apparence.morpho = voulu
		sim._message(j, {0: "Tes joues se creusent, tes habits flottent sur toi : tu manges trop peu.",
			1: "Tu as retrouvé ta silhouette d'avant." , 2: "Ta ceinture te serre : la bonne chère se voit."}[voulu], "info")
	maj(j)


# ================================================================ la barbière
func chez_la_barbiere(j: Dictionary) -> bool:
	return Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(D.barbier.x), float(D.barbier.z))) < float(D.barbier.portee)


func parler(j: Dictionary) -> void:
	var P: Dictionary = D.barbier.prix
	if j.get("apparence", {}).is_empty():
		sim._dialogue(j, str(D.barbier.nom), ["Hmm. Ta tête, je n'y touche pas : elle est faite d'un bloc.",
			"(Tu portes une skin complète. Pour passer chez la barbière, choisis « Composer mon personnage » à l'accueil.)"], [])
		return
	sim._dialogue(j, str(D.barbier.nom), ["Assieds-toi, étranger. Une coupe, %s ; une couleur au brou de noix ou au henné, %s ; la barbe, %s." % [
		Donnees.monnaie(int(P.cheveux)), Donnees.monnaie(int(P.couleur)), Donnees.monnaie(int(P.barbe))],
		"Les cheveux blancs, je peux les teindre… mais ils reviennent, comme les impôts."],
		[{"texte": "S'asseoir devant le miroir", "type": "app_ouvrir", "args": []}])


## Prix des changements demandés (les champs identiques ne coûtent rien).
static func prix(avant: Dictionary, apres: Dictionary) -> int:
	var n := 0
	for g in Donnees.apparence.barbier.prix:
		if int(avant[g]) != int(apres[g]):
			n += int(Donnees.apparence.barbier.prix[g])
	return n


func action(j: Dictionary, type: String, a: Array) -> String:
	if j.get("apparence", {}).is_empty():
		return "Tu portes une skin complète : elle ne se retouche pas."
	match type:
		"app_ouvrir":
			if not chez_la_barbiere(j):
				return "Va voir la barbière."
			sim.reseau.vers(j.id, "s_evenement", [{"t": "barbier", "code": j.skin, "tout": false}])
			return ""
		"app_changer":
			if a.size() != 1 or typeof(a[0]) != TYPE_STRING:
				return "Demande incomprise."
			var d := Apparence.decoder(a[0])
			if d.is_empty():
				return "Demande incomprise."
			var libre: bool = j.get("miroir_libre", false)
			if not libre and not chez_la_barbiere(j):
				return "Va voir la barbière."
			var voulu: Dictionary = j.apparence.duplicate()
			if libre:
				voulu = Apparence.genes(d)
			else:
				for g in D.barbier.prix:
					voulu[g] = d[g]
			voulu = Apparence.valider(voulu)
			var cout := 0 if libre else prix(j.apparence, voulu)
			if voulu == j.apparence:
				return "Rien à changer."
			if int(j.bourse) < cout:
				return "Il te manque %s." % Donnees.monnaie(cout - int(j.bourse))
			j.bourse = int(j.bourse) - cout
			if libre:
				j.corpulence = (int(voulu.morpho) - 1) * float(D.corpulence.depart) if int(voulu.morpho) != int(j.apparence.morpho) else float(j.corpulence)
				j.erase("miroir_libre")
			j.apparence = voulu
			maj(j)
			sim._message(j, "Te voilà changé." if cout == 0 else "Quelques coups de ciseaux plus tard… (%s)" % Donnees.monnaie(cout), "info")
			return ""
	return "Action inconnue."


## /mj miroir : le même écran, mais tout s'y règle (sexe, taille, traits…), gratuitement et une seule fois.
func miroir(j: Dictionary) -> String:
	if j.get("apparence", {}).is_empty():
		j.apparence = Apparence.defaut()
		j.corpulence = 0.0
		maj(j)
	j.miroir_libre = true
	sim.reseau.vers(j.id, "s_evenement", [{"t": "barbier", "code": j.skin, "tout": true}])
	return "%s peut refaire toute son apparence, une fois." % j.pseudo
