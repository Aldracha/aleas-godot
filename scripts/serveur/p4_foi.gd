class_name Foi
extends RefCounted
## PALIER 4 — foi : autel du village, prière (une fois par jour de jeu), offrandes, bénédictions temporaires,
## voie suivie (ferveur) et hérésie. Le CONTENU (divinités, préceptes, rites) viendra du lore d'Arche (Arthy) :
## la seule divinité de donnees/p4_foi.json est provisoire. Les modes d'implication (Sécurisé : pas de foi) viendront
## avec la suite du palier 4. Plan : docs/paliers/palier-4.md

const PORTEE := 3.5

var sim: Simulation
var D: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.foi


static func preparer(j: Dictionary) -> void:
	if not j.has("foi"):
		j.foi = {"voie": "", "ferveur": 0, "derniere_priere": -1}
	if not j.has("benedictions"):
		j.benedictions = {}
	if not j.foi.has("devotion"):
		j.foi.devotion = {}       # divinité -> {"p": prières, "o": offrandes} (compte exact : serveur et MJ seulement)


func position(lieu: String) -> Vector2:
	var l: Dictionary = D.lieux_sacres[lieu]
	return Vector2(float(l.x), float(l.z))


func a_portee(j: Dictionary, lieu: String) -> bool:
	return D.lieux_sacres.has(lieu) and Vector2(j.pos.x, j.pos.z).distance_to(position(lieu)) <= PORTEE


func nom_divinite(d: String) -> String:
	return str(D.divinites.get(d, {}).get("nom", d))


func dialogue(j: Dictionary, lieu: String) -> String:
	if not a_portee(j, lieu):
		return "L'autel est trop loin."
	preparer(j)
	var l: Dictionary = D.lieux_sacres[lieu]
	var lignes := []
	var choix := []
	var div: Array = l.get("divinites", [])
	lignes.append("%s. On y vient prier, laisser une offrande, ou simplement se taire un moment." % l.nom)
	if j.foi.voie != "":
		lignes.append("Tu suis la voie : %s (ferveur %d)." % [nom_divinite(j.foi.voie), int(j.foi.ferveur)])
	if int(j.foi.derniere_priere) != _jour():
		if j.foi.voie != "" and j.foi.voie in div:
			choix.append({"texte": "Prier %s" % nom_court(j.foi.voie), "type": "prier", "args": [lieu, j.foi.voie]})
			choix.append({"texte": "Prier une autre divinité…", "type": "prier_choix", "args": [lieu]})
		else:
			choix.append({"texte": "Prier…", "type": "prier_choix", "args": [lieu]})
	else:
		lignes.append("Tu as déjà prié aujourd'hui.")
	for d in div:
		var aimees: Dictionary = D.divinites[d].get("offrandes_aimees", {})
		for o in aimees:
			if int(j.inventaire.get(o, 0)) > 0:
				var b: Dictionary = D.benedictions[aimees[o]]
				choix.append({"texte": "Offrir : %s (%s)" % [Donnees.nom_objet(o).to_lower(), b.nom.to_lower()], "type": "offrir", "args": [lieu, Donnees.objets.keys().find(o)]})
	if j.foi.voie == "":
		choix.append({"texte": "Suivre une voie…", "type": "voies_choix", "args": [lieu]})
	if j.foi.voie != "":
		choix.append({"texte": "Renoncer à ta voie (hérésie)", "type": "renoncer", "args": []})
	sim._dialogue(j, l.nom, lignes, choix)
	return ""


func _jour() -> int:
	return Regles.jour(sim.temps, float(sim.R.duree_jour))


## Liste des divinités de l'autel, pour prier (« prier_choix ») ou choisir une voie (« voies_choix »).
func dialogue_choix(j: Dictionary, lieu: String, pour: String) -> String:
	if not a_portee(j, lieu):
		return "L'autel est trop loin."
	preparer(j)
	var choix := []
	for d in D.lieux_sacres[lieu].get("divinites", []):
		var def: Dictionary = D.divinites[d]
		if pour == "prier":
			choix.append({"texte": "%s, %s" % [def.get("court", d), def.get("epithete", "")], "type": "prier", "args": [lieu, d]})
		else:
			choix.append({"texte": "Suivre %s — %s" % [def.get("court", d), def.get("domaine", "")], "type": "suivre_voie", "args": [d]})
	var titre := "Prier qui ?" if pour == "prier" else "Quelle voie suivre ?"
	sim._dialogue(j, D.lieux_sacres[lieu].nom, [titre], choix)
	return ""


func nom_court(d: String) -> String:
	return str(D.divinites.get(d, {}).get("court", nom_divinite(d)))


func prier(j: Dictionary, lieu: String, divinite := "") -> String:
	if not a_portee(j, lieu):
		return "L'autel est trop loin."
	preparer(j)
	if int(j.foi.derniere_priere) == _jour():
		return "Tu as déjà prié aujourd'hui."
	if divinite == "":
		divinite = str(j.foi.voie)
	if divinite == "":
		return dialogue_choix(j, lieu, "prier")
	if not divinite in D.lieux_sacres[lieu].get("divinites", []):
		return "On ne prie pas cette divinité ici."
	j.foi.derniere_priere = _jour()
	sim.modifier_karma(j, float(D.priere.karma))
	sim.factions.action(j, "priere")
	_ferveur(j)
	j.assis = false
	j.emote = "a_genoux"            # à genoux, mains jointes
	j.haut = "mains_jointes"
	j.emote_fin = sim.temps + 4.0
	j.etat = "a_genoux"
	benir(j, str(D.priere.benediction))
	_compter(j, divinite, "p")
	sim._message(j, "Tu t'agenouilles et tu pries %s. Un calme étrange t'envahit." % nom_court(divinite), "voix")
	return ""


func offrir(j: Dictionary, lieu: String, objet: String) -> String:
	if not a_portee(j, lieu):
		return "L'autel est trop loin."
	preparer(j)
	var benediction := ""
	var pour := ""
	for d in D.lieux_sacres[lieu].get("divinites", []):
		if D.divinites[d].get("offrandes_aimees", {}).has(objet):
			benediction = str(D.divinites[d].offrandes_aimees[objet])
			pour = d
	if benediction == "":
		return "Cette offrande ne convient pas ici."
	if int(j.inventaire.get(objet, 0)) <= 0:
		return "Tu n'en as pas."
	sim.retirer_de(j.inventaire, objet, 1)
	sim.factions.action(j, "offrande")
	_ferveur(j)
	_compter(j, pour, "o")
	benir(j, benediction)
	sim._message(j, "Tu déposes %s sur l'autel." % Donnees.nom_objet(objet).to_lower(), "info")
	return ""


func suivre(j: Dictionary, divinite: String) -> String:
	preparer(j)
	if not D.divinites.has(divinite) or divinite.begins_with("_"):
		return "Voie inconnue."
	if j.foi.voie != "":
		return "Tu suis déjà une voie."
	j.foi.voie = divinite
	j.foi.ferveur = 0
	sim._message(j, "Tu choisis de suivre la voie : %s." % nom_divinite(divinite), "voix")
	sim.journal.emit("%s suit la voie %s" % [j.pseudo, divinite])
	return ""


func renoncer(j: Dictionary) -> String:
	preparer(j)
	if j.foi.voie == "":
		return "Tu ne suis aucune voie."
	var ancienne := nom_divinite(j.foi.voie)
	j.foi.voie = ""
	j.foi.ferveur = 0
	j.benedictions.clear()
	sim.modifier_karma(j, float(D.heresie.karma))
	sim.factions.action(j, "heresie")
	sim._message(j, "Tu renies %s. On le saura." % ancienne, "voix")
	sim.journal.emit("hérésie : %s renie %s" % [j.pseudo, ancienne])
	return ""


# ================================================================ dévotion (compteur par divinité, 21/12)
func _compter(j: Dictionary, divinite: String, quoi: String) -> void:
	if divinite == "":
		return
	var dv: Dictionary = j.foi.devotion.get(divinite, {"p": 0, "o": 0})
	dv[quoi] = int(dv.get(quoi, 0)) + 1
	j.foi.devotion[divinite] = dv


## Score exact de dévotion envers une divinité : prières + offrandes × offrande_vaut. Pour les événements et les MJ.
func devotion(j: Dictionary, divinite: String) -> int:
	var dv: Dictionary = j.get("foi", {}).get("devotion", {}).get(divinite, {})
	return int(dv.get("p", 0)) + int(dv.get("o", 0)) * int(D.devotion.offrande_vaut)


static func titre_devotion(score: int) -> String:
	var t := ""
	for s in Donnees.foi.devotion.titres:
		if score >= int(s[0]):
			t = str(s[1])
	return t


## Ce que le joueur voit de sa foi : la voie, la ferveur, et sa dévotion EN MOTS (pas le compte exact).
func publique(j: Dictionary) -> Dictionary:
	preparer(j)
	var dev := {}
	for d in j.foi.devotion:
		var t := titre_devotion(devotion(j, d))
		if t != "":
			dev[d] = t
	return {"voie": j.foi.voie, "ferveur": j.foi.ferveur, "derniere_priere": j.foi.derniere_priere, "devotion": dev}


## Classement des plus dévoués à une divinité (connectés et absents) : [[pseudo, score], …], du plus fervent au moins.
func classement(divinite: String, n := 10) -> Array:
	var vus := {}
	var liste := []
	for j in sim.joueurs.values():
		if not j.get("pnj", false) and not j.robot:
			vus[j.cle] = true
			liste.append([j.pseudo, devotion(j, divinite)])
	for cle in sim._sauvegardes:
		if not vus.has(cle):
			liste.append([str(sim._sauvegardes[cle].get("pseudo", cle)), devotion(sim._sauvegardes[cle], divinite)])
	liste = liste.filter(func(x): return x[1] > 0)
	liste.sort_custom(func(a, b): return a[1] > b[1])
	return liste.slice(0, n)


func _ferveur(j: Dictionary) -> void:
	if j.foi.voie != "":
		j.foi.ferveur = mini(int(j.foi.ferveur) + 1, int(D.ferveur.max))


func benir(j: Dictionary, id: String) -> void:
	var b: Dictionary = D.benedictions.get(id, {})
	if b.is_empty():
		return
	preparer(j)
	var duree := float(b.duree_min) * 60.0 * (1.0 + float(j.foi.ferveur) / 50.0)
	j.benedictions[id] = maxf(float(j.benedictions.get(id, 0.0)), sim.temps + duree)
	sim._message(j, "Bénédiction : %s (%s, %d min)." % [b.nom, b.effet, roundi(duree / 60.0)], "info")


func active(j: Dictionary, id: String) -> bool:
	return float(j.get("benedictions", {}).get(id, 0.0)) > sim.temps


## Chaque seconde : les bénédictions expirées s'éteignent.
func entretenir(j: Dictionary) -> void:
	var b: Dictionary = j.get("benedictions", {})
	for id in b.keys():
		if float(b[id]) <= sim.temps:
			b.erase(id)
			sim._message(j, "La bénédiction « %s » s'estompe." % str(D.benedictions.get(id, {}).get("nom", id)), "info")


func restantes(j: Dictionary) -> Dictionary:
	var res := {}
	for id in j.get("benedictions", {}):
		res[id] = maxi(0, int(float(j.benedictions[id]) - sim.temps))
	return res


func bonus_chaleur(j: Dictionary) -> float:
	return float(D.benedictions.chaleur.get("chaleur", 0)) if active(j, "chaleur") else 0.0


func facteur_force(j: Dictionary) -> float:
	return float(D.benedictions.main_sure.get("force", 1.0)) if active(j, "main_sure") else 1.0


func facteur_repos(j: Dictionary) -> float:
	return 1.5 if active(j, "vigueur") else (1.25 if active(j, "serenite") else 1.0)
