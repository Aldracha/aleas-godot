class_name Courrier
extends RefCounted
## Lettres et boîtes aux lettres (nuit de Noël). Données : donnees/p9_courrier.json. Doc : docs/courrier.md
## - Écrire : un parchemin -> une lettre (objet unique « Item_Lettre » : {de, a, texte, jour, scellee}).
## - Poster : on dépose la lettre dans SA boîte aux lettres (meuble posé devant sa maison) ; le relais la porte à la
##   boîte du destinataire après « delai_relais_s » ; sans boîte, elle attend en poste restante chez l'intendant.
## - On peut aussi glisser une lettre directement dans la boîte de quelqu'un, ou la donner en main propre.
## - Lire : depuis le sac. Ouvrir une lettre cachetée brise le cachet (ça se voit).

var sim: Simulation
var en_route: Array = []          # [{arrivee, lettre (exemplaire), cle}]
var poste_restante := {}          # cle -> [exemplaires]


func _init(p_sim: Simulation) -> void:
	sim = p_sim


func R() -> Dictionary:
	return Donnees.courrier.reglages


## Clé (compte) d'un personnage d'après son nom, connecté ou non ; "" si inconnu.
func cle_de(nom: String) -> String:
	var n := nom.strip_edges().to_lower()
	for j in sim.joueurs.values():
		if not j.get("pnj", false) and str(j.pseudo).to_lower() == n:
			return str(j.cle)
	for cle in sim._sauvegardes:
		if str(sim._sauvegardes[cle].get("pseudo", "")).to_lower() == n:
			return str(cle)
	return ""


func boite_de(cle: String) -> Dictionary:
	var au_mur := {}
	for s in sim.structures.values():
		if s.type == "boite_aux_lettres" and s.get("proprio", "") == cle:
			if not Boites.fixe(s):
				return s                      # celle qu'on a posée soi-même d'abord
			au_mur = s
	return au_mur


func ecrire(j: Dictionary, destinataire: String, texte: String, cacheter: bool) -> String:
	texte = texte.strip_edges().left(int(R().longueur_max))
	destinataire = destinataire.strip_edges().left(24)
	if texte == "":
		return "La lettre est vide."
	if destinataire == "":
		return "À qui écris-tu ?"
	if int(j.inventaire.get("Item_Parchemin", 0)) < 1:
		return "Il te faut un parchemin (la marchande en vend, ou se fait avec du cuir)."
	j.inventaire.Item_Parchemin = int(j.inventaire.Item_Parchemin) - 1
	if int(j.inventaire.Item_Parchemin) <= 0:
		j.inventaire.erase("Item_Parchemin")
	var e := Inventaire.nouvel(sim.prochain_uid, "Item_Lettre", "correcte", j.pseudo)
	sim.prochain_uid += 1
	e.lettre = {"de": j.pseudo, "a": destinataire, "texte": texte, "jour": Regles.jour(sim.temps, sim.R.duree_jour), "scellee": cacheter}
	sim.ajouter_exemplaire(j.inventaire, e)
	sim.pratiquer(j, "ecrire")
	sim._message(j, "Lettre pour %s %s. Dépose-la dans ta boîte aux lettres pour l'envoyer, ou donne-la en main propre." % [destinataire, "cachetée" if cacheter else "pliée"], "info")
	return ""


## Lettre d'un officiel (le prévôt) : elle part par le relais, sans parchemin.
func officielle(cle: String, a: String, de: String, texte: String) -> void:
	var e := Inventaire.nouvel(sim.prochain_uid, "Item_Lettre", "correcte", de)
	sim.prochain_uid += 1
	e.lettre = {"de": de, "a": a, "texte": texte, "jour": Regles.jour(sim.temps, sim.R.duree_jour), "scellee": true}
	en_route.append({"arrivee": sim.temps + 5.0, "lettre": e, "cle": cle})


func lire(j: Dictionary, uid: int) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty() or not e.has("lettre"):
		return "Tu n'as pas cette lettre."
	var L: Dictionary = e.lettre
	var lignes := []
	if L.get("scellee", false):
		L.scellee = false
		if str(L.a).to_lower() != str(j.pseudo).to_lower():
			lignes.append("(Tu brises le cachet d'une lettre qui ne t'est pas adressée…)")
		else:
			lignes.append("(Tu brises le cachet.)")
	lignes.append("À %s, le jour %d —" % [L.a, int(L.get("jour", 1))])
	lignes.append(str(L.texte))
	lignes.append("— %s" % L.de)
	sim._dialogue(j, "Lettre de %s" % L.de, lignes, [])
	return ""


## Dialogue de la boîte aux lettres (E dessus).
func dialogue(j: Dictionary, s: Dictionary) -> void:
	var a_moi: bool = s.get("proprio", "") == j.cle
	var lettres: Array = s.get("courrier", [])
	var lignes := []
	var choix := []
	var mes_lettres := Inventaire.exemplaires(j.inventaire, "Item_Lettre")
	if a_moi:
		lignes.append("Ta boîte aux lettres. %s" % ("%d lettre(s) t'attendent." % lettres.size() if not lettres.is_empty() else "Elle est vide."))
		if not lettres.is_empty():
			choix.append({"texte": "Relever le courrier (%d)" % lettres.size(), "type": "relever_courrier", "args": [int(s.id)]})
		for e in mes_lettres:
			choix.append({"texte": "Envoyer : lettre pour %s" % e.lettre.a, "type": "poster_lettre", "args": [int(s.id), int(e.u)]})
		if not Boites.fixe(s):
			choix.append({"texte": "Reprendre la boîte (dans le sac)", "type": "ramasser", "args": [int(s.id)]})
	elif str(s.get("proprio", "")) == "":
		lignes.append("Aucun nom sur cette boîte : le logement est à la ville. Le nom s'écrira tout seul quand quelqu'un l'achètera ou le louera.")
	else:
		lignes.append("La boîte aux lettres de %s." % s.get("par", "?"))
		for e in mes_lettres:
			choix.append({"texte": "Y glisser : lettre pour %s" % e.lettre.a, "type": "poster_lettre", "args": [int(s.id), int(e.u)]})
	if mes_lettres.is_empty() and a_moi:
		lignes.append("(Pour écrire : un parchemin, puis « Écrire » dans le sac.)")
	sim._dialogue(j, "Boîte aux lettres", lignes, choix)


func poster(j: Dictionary, s: Dictionary, uid: int) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty() or not e.has("lettre"):
		return "Tu n'as pas cette lettre."
	if str(s.get("proprio", "")) == "":
		return "Personne n'habite ici."
	if s.get("proprio", "") != j.cle:
		# glissée directement dans la boîte de quelqu'un
		if s.get("courrier", []).size() >= int(R().lettres_par_boite):
			return "Cette boîte déborde déjà de lettres."
		sim.retirer_exemplaire(j.inventaire, uid)
		if not s.has("courrier"):
			s.courrier = []
		s.courrier.append(e)
		_prevenir(str(s.proprio), "Quelqu'un a glissé une lettre dans ta boîte aux lettres.")
		sim._message(j, "Tu glisses la lettre dans la boîte de %s." % s.get("par", "?"), "info")
		return ""
	var cle := cle_de(str(e.lettre.a))
	if cle == "":
		return "Le relais ne connaît personne du nom de « %s »." % e.lettre.a
	sim.retirer_exemplaire(j.inventaire, uid)
	en_route.append({"arrivee": sim.temps + float(R().delai_relais_s), "lettre": e, "cle": cle})
	sim._message(j, "Le relais emportera ta lettre pour %s à sa prochaine tournée." % e.lettre.a, "info")
	sim.journal.emit("lettre postée : %s -> %s" % [j.pseudo, e.lettre.a])
	return ""


func relever(j: Dictionary, s: Dictionary) -> String:
	if s.get("proprio", "") != j.cle:
		return "Ce n'est pas ta boîte."
	var lettres: Array = s.get("courrier", [])
	if lettres.is_empty():
		return "Ta boîte est vide."
	for e in lettres:
		sim.ajouter_exemplaire(j.inventaire, e)
	s.courrier = []
	sim._message(j, "Tu relèves %d lettre(s). Lis-les depuis ton sac." % lettres.size(), "info")
	return ""


## Poste restante (chez l'intendant) : les lettres de ceux qui n'ont pas de boîte.
func retirer_poste_restante(j: Dictionary) -> int:
	var l: Array = poste_restante.get(j.cle, [])
	for e in l:
		sim.ajouter_exemplaire(j.inventaire, e)
	poste_restante.erase(j.cle)
	return l.size()


func chaque_seconde() -> void:
	for k in range(en_route.size() - 1, -1, -1):
		var r: Dictionary = en_route[k]
		if sim.temps < float(r.arrivee):
			continue
		en_route.remove_at(k)
		var b := boite_de(str(r.cle))
		if not b.is_empty() and b.get("courrier", []).size() < int(R().lettres_par_boite):
			if not b.has("courrier"):
				b.courrier = []
			b.courrier.append(r.lettre)
			_prevenir(str(r.cle), "Le relais a déposé une lettre dans ta boîte aux lettres.")
		else:
			if not poste_restante.has(r.cle):
				poste_restante[r.cle] = []
			poste_restante[r.cle].append(r.lettre)
			_prevenir(str(r.cle), "Une lettre t'attend en poste restante, chez l'intendant.")


func _prevenir(cle: String, texte: String) -> void:
	var p := sim.joueur_par_cle(cle)
	if not p.is_empty():
		sim._message(p, texte, "voix")


func exporter() -> Dictionary:
	return {"en_route": en_route, "poste_restante": poste_restante, "boites": sim.boites.exporter()}


func importer(d: Dictionary) -> void:
	en_route = d.get("en_route", [])
	poste_restante = d.get("poste_restante", {})
	sim.boites.gardees = d.get("boites", {})
	for id in sim.boites.gardees:
		for e in sim.boites.gardees[id]:
			e.u = int(e.u)
			sim.prochain_uid = maxi(sim.prochain_uid, int(e.u) + 1)
	for r in en_route:
		r.lettre.u = int(r.lettre.u)
	for cle in poste_restante:
		for e in poste_restante[cle]:
			e.u = int(e.u)
