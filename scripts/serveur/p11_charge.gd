class_name Charge
extends RefCounted
## Poids d'inventaire et transport (lot 5). Données : donnees/p11_charges.json. Doc : docs/charge.md
## - Au départ : les mains et les poches (15 kg, plus la force). Une ceinture porte 4 outils et la bourse ; un sac au dos
##   ajoute sa contenance. Au-delà de sa capacité, on ralentit, puis on ne court plus ; à 3 fois, on ne prend plus rien.
## - Brouette et charrette : une structure avec un contenu, qu'on prend par les poignées (j.tire) et qui suit.
## - Poser à terre : un ballot, que n'importe qui ramasse, et qui disparaît au bout de 30 minutes.

var sim: Simulation


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func R() -> Dictionary:
	return Donnees.charges.reglages


# ================================================================ poids et capacité
static func poids_exemplaire(e: Dictionary) -> float:
	return float(e.get("kg", Donnees.objets.get(e.o, {}).get("poids", 0.0))) + float(e.get("eau", 0)) * 1.0


static func poids(d: Dictionary) -> float:
	var t := 0.0
	for o in Inventaire.objets(d):
		t += float(Donnees.objets.get(o, {}).get("poids", 0.0)) * int(d[o])
	for e in Inventaire.exemplaires(d):
		t += float(e.get("eau", 0)) * 1.0
		if e.has("kg"):
			t += float(e.kg) - float(Donnees.objets.get(e.o, {}).get("poids", 0.0))
	return t


## Capacité de portage (kg) avec ce qu'on a au dos et à la ceinture.
static func capacite(equipement: Dictionary, ecart_force: float) -> float:
	var c := float(R().base) + float(R().par_point_force) * ecart_force
	for place in ["ceinture", "dos"]:
		var e: Dictionary = equipement.get(place, {})
		if not e.is_empty():
			c += float(Donnees.objets.get(e.o, {}).get("capacite_bonus", 0)) * (0.85 + 0.15 * Inventaire.effet(e.q, "force"))
	return maxf(5.0, c)


## Charge portée : tout l'inventaire, sauf les outils accrochés à la ceinture (les plus lourds d'abord).
static func portee(inventaire: Dictionary, equipement: Dictionary) -> float:
	var t := poids(inventaire)
	if not equipement.get("ceinture", {}).is_empty():
		var outils := Inventaire.exemplaires(inventaire).filter(func(e): return Donnees.objets.get(e.o, {}).has("outil") or Donnees.objets.get(e.o, {}).get("type", "") == "Arme") \
			.map(func(e): return poids_exemplaire(e))
		outils.sort()
		outils.reverse()
		for p in outils.slice(0, int(R().outils_ceinture)):
			t -= p
	return maxf(0.0, t)


## Où se range ce qu'on porte (affichage) : outils à la ceinture, puis les poches et le sac au dos ; ce qui n'entre plus
## est tenu à bout de bras. Rend [{nom, capacite, kg, objets: [{o, n, kg, e?}], sans_poids?, places?, trop?}].
static func ranger(inventaire: Dictionary, equipement: Dictionary, cap: float) -> Array:
	var res := []
	var uniques := Inventaire.exemplaires(inventaire).duplicate()
	uniques.sort_custom(func(a, b): return poids_exemplaire(a) > poids_exemplaire(b))
	if not equipement.get("ceinture", {}).is_empty():
		var c := {"nom": Donnees.nom_objet(equipement.ceinture.o), "sans_poids": true, "places": int(R().outils_ceinture), "capacite": 0.0, "kg": 0.0, "objets": []}
		for e in uniques.duplicate():
			var d: Dictionary = Donnees.objets.get(e.o, {})
			if c.objets.size() < c.places and (d.has("outil") or d.get("type", "") == "Arme"):
				c.objets.append({"o": e.o, "n": 1, "kg": poids_exemplaire(e), "e": e})
				uniques.erase(e)
		res.append(c)
	var dos: Dictionary = equipement.get("dos", {})
	var bonus := 0.0
	if not dos.is_empty():
		bonus = float(Donnees.objets.get(dos.o, {}).get("capacite_bonus", 0)) * (0.85 + 0.15 * Inventaire.effet(dos.q, "force"))
	var poches := {"nom": "Mains et poches", "capacite": maxf(0.0, cap - bonus), "kg": 0.0, "objets": []}
	var ordre := [poches]
	if not dos.is_empty():
		ordre.append({"nom": Donnees.nom_objet(dos.o), "capacite": bonus, "kg": 0.0, "objets": []})
	var trop := {"nom": "À bout de bras", "capacite": 0.0, "kg": 0.0, "objets": [], "trop": true}
	var tout := uniques.map(func(e): return {"o": e.o, "n": 1, "u": poids_exemplaire(e), "e": e})
	for o in Inventaire.objets(inventaire):
		if not Inventaire.est_unique(o) and int(inventaire[o]) > 0:
			tout.append({"o": o, "n": int(inventaire[o]), "u": float(Donnees.objets.get(o, {}).get("poids", 0.0))})
	tout.sort_custom(func(a, b): return a.u * a.n > b.u * b.n)
	for x in tout:
		# le gros dans le sac, le petit dans les poches
		var ou: Array = ordre.duplicate()
		if float(x.u) * int(x.n) > 1.0:
			ou.reverse()
		var reste := int(x.n)
		for c in ou:
			var k: int = reste if float(x.u) <= 0.0 else mini(reste, int(floorf((float(c.capacite) - float(c.kg) + 0.001) / float(x.u))))
			if k > 0:
				_mettre(c, x, k)
				reste -= k
		if reste > 0:
			_mettre(trop, x, reste)
	res.append_array(ordre)
	if not trop.objets.is_empty():
		res.append(trop)
	return res


static func _mettre(c: Dictionary, x: Dictionary, n: int) -> void:
	var l := {"o": x.o, "n": n, "kg": float(x.u) * n}
	if x.has("e"):
		l["e"] = x.e
	c.objets.append(l)
	c.kg = float(c.kg) + float(l.kg)


static func facteur_vitesse(charge: float, cap: float) -> float:
	var r := charge / maxf(cap, 0.1)
	if r <= 1.0:
		return 1.0
	if r > float(R().max_fois) + 0.02:
		return 0.0                      # beaucoup trop lourd : on ne bouge plus
	return lerpf(1.0, float(R().vitesse_mini), clampf((r - 1.0) / (float(R().ralenti_a) - 1.0), 0.0, 1.0))


func maj(j: Dictionary) -> void:
	if j.get("pnj", false) or j.robot:
		return
	j.charge = portee(j.inventaire, j.equipement)
	j.capacite = capacite(j.equipement, Attributs.ecart(j, "force"))
	j.vitesse_charge = facteur_vitesse(j.charge, j.capacite)
	var tr := vehicule(j)
	if not tr.is_empty():
		var V: Dictionary = Donnees.charges.vehicules[tr.type]
		var att := j.has("attele")          # une bête de trait soulage
		j.vitesse_charge *= lerpf(maxf(float(V.vitesse_vide), 0.95 if att else 0.0), maxf(float(V.vitesse_pleine), 0.7 if att else 0.0), clampf(poids(tr.contenu) / maxf(1.0, float(V.capacite)), 0.0, 1.0))


func vitesse(j: Dictionary) -> float:
	return Attributs.facteur(j, "agilite_vitesse", "agilite") * float(j.get("vitesse_charge", 1.0)) * sim.eau.facteur_boite(j) * sim.elevage.facteur_vitesse(j)


func peut_courir(j: Dictionary) -> bool:
	return not j.has("tire") and sim.eau.facteur_boite(j) >= 1.0 and float(j.get("charge", 0.0)) <= float(j.get("capacite", INF)) * float(R().course_jusqu_a)


## Tellement chargé qu'on ne peut plus avancer.
func bloque(j: Dictionary) -> bool:
	return float(j.get("charge", 0.0)) > float(j.get("capacite", INF)) * (float(R().max_fois) + 0.02)


## Peut-on prendre tous ces objets d'un coup ? {objet: nombre}
func refus_objets(j: Dictionary, objets: Dictionary) -> String:
	var kg := 0.0
	for o in objets:
		kg += float(Donnees.objets.get(o, {}).get("poids", 0.0)) * int(objets[o])
	return refus_prendre(j, kg)


## Peut-on encore prendre ce poids ? (une fois et demie sa capacité, au plus)
func refus_prendre(j: Dictionary, kg: float) -> String:
	if j.get("pnj", false) or j.robot:
		return ""
	maj(j)
	return "" if float(j.charge) + kg <= float(j.capacite) * float(R().max_fois) else "C'est trop lourd : pose d'abord quelque chose, ou prends une brouette."


## Contenance d'une réserve, d'un coffre ou d'un véhicule (kg ; 0 = sans limite).
func contenance(s: Dictionary) -> float:
	if Donnees.charges.vehicules.has(s.type):
		return float(Donnees.charges.vehicules[s.type].capacite)
	var c := float(Donnees.charges.contenants.get(s.type, 0))
	if s.type == "coffre" or Donnees.meubles.types.has(s.type):
		var b: Dictionary = sim.structures.get(int(s.get("bat", -1)), {})
		if not b.is_empty() and Cadastre.usage(b, int(s.get("etage", 0))) == "entrepot":
			c *= float(Donnees.parcelles.usages.entrepot.facteur_coffre)
	return c


func refus_deposer(s: Dictionary, objet: String, n: int) -> String:
	if s.type == "corps":
		return "On ne dépose rien sur un mort."
	var c := contenance(s)
	if c <= 0.0:
		return ""
	var kg := float(Donnees.objets.get(objet, {}).get("poids", 0.0)) * n
	return "" if poids(s.contenu) + kg <= c + 0.01 else "C'est plein : %d kg au plus." % int(c)


# ================================================================ poser à terre
func lacher(j: Dictionary, objet: String, uid: int, n: int) -> String:
	var pris := {}
	if uid >= 0:
		var e := sim.retirer_exemplaire(j.inventaire, uid)
		if e.is_empty():
			return "Tu n'as pas cet objet."
		sim.ajouter_exemplaire(pris, e)
	else:
		n = mini(n, int(j.inventaire.get(objet, 0)))
		if n <= 0 or objet == Inventaire.CLE:
			return "Tu n'en as pas."
		sim.transferer(j.inventaire, pris, objet, n)
	var ici := Vector2(j.pos.x, j.pos.z)
	var b := {}
	for s in sim.structures.values():
		if s.type == "ballot" and int(s.get("etage", 0)) == int(j.get("etage", 0)) and Vector2(float(s.x), float(s.z)).distance_to(ici) < 1.6:
			b = s
	if b.is_empty():
		var p := ici + Vector2(sin(j.angle), cos(j.angle)) * 0.8
		var y := sim.batiments.hauteur(p.x, p.y, int(j.get("etage", 0)))
		b = {"id": sim.prochaine_structure, "type": "ballot", "x": p.x, "z": p.y, "y": sim.monde.hauteur(p.x, p.y) if is_nan(y) else y, "angle": j.angle, "par": j.pseudo, "proprio": "",
			"etage": int(j.get("etage", 0)), "contenu": {}}
		sim.structures[b.id] = b
		sim.prochaine_structure += 1
		sim.maj_structure(b)
	for o in Inventaire.objets(pris):
		sim.transferer(pris, b.contenu, o, int(pris[o]))
	b.fin = sim.temps + float(R().ballot_minutes) * 60.0
	sim.montrer_geste(j, "ramasse")
	maj(j)
	return ""


# ================================================================ brouettes et charrettes
static func est_vehicule(s: Dictionary) -> bool:
	return Donnees.charges.vehicules.has(s.get("type", ""))


func vehicule(j: Dictionary) -> Dictionary:
	if not j.has("tire"):
		return {}
	var s: Dictionary = sim.structures.get(int(j.tire), {})
	if s.is_empty():
		j.erase("tire")
	return s


func prendre(j: Dictionary, s: Dictionary) -> String:
	if not est_vehicule(s):
		return "Cela ne se pousse pas."
	if j.has("tire"):
		return lacher_vehicule(j)
	if Donnees.charges.vehicules[s.type].get("eau", false):
		return sim.eau.embarquer(j, s)
	if int(j.get("etage", 0)) != 0 or j.has("monte"):
		return "Redescends d'abord."
	if int(s.get("tireur", 0)) != 0:
		return "Quelqu'un la pousse déjà."
	if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) > float(R().portee_poignees) + 1.0:
		return "C'est trop loin."
	if s.proprio != j.cle and s.proprio != "" and not Cadastre.droit(sim.prevot.cad.en(Vector2(float(s.x), float(s.z))), j.cle, "coffres"):
		sim.modifier_karma(j, float(sim.R.karma.vol))
		sim._message(j, "Tu emmènes %s de %s. Cela pourrait se savoir." % [Donnees.charges.vehicules[s.type].nom.to_lower(), s.par], "voix")
		sim.prevot.prevenir(s.proprio, "On emmène ta %s !" % Donnees.charges.vehicules[s.type].nom.to_lower())
	var trait_ := sim.elevage.bete_de_trait(j) if s.type in ["charrette", "carriole"] else {}
	if Donnees.charges.vehicules[s.type].get("attelage", false) and trait_.is_empty():
		return "Il faut une bête de trait (cheval, bœuf ou âne) qui te suive."
	if not trait_.is_empty():
		sim.elevage.atteler(j, trait_)
	j.tire = int(s.id)
	s.tireur = int(j.id)
	sim.se_lever(j) if j.assis else null
	sim.maj_structure(s)
	maj(j)
	return ""


func lacher_vehicule(j: Dictionary, pourquoi := "") -> String:
	if j.has("barque"):
		return sim.eau.debarquer(j)
	var s := vehicule(j)
	sim.elevage.deteler(j)
	j.erase("tire")
	if s.is_empty():
		return ""
	_placer(j, s)
	s.erase("tireur")
	sim.maj_structure(s)
	maj(j)
	if pourquoi != "":
		sim._message(j, pourquoi, "info")
	return ""


func _placer(j: Dictionary, s: Dictionary) -> void:
	var V: Dictionary = Donnees.charges.vehicules[s.type]
	var sens := 1.0 if V.ou == "devant" else -1.0
	s.x = float(j.pos.x) + sin(j.angle) * float(V.distance) * sens
	s.z = float(j.pos.z) + cos(j.angle) * float(V.distance) * sens
	s.angle = j.angle


## Une fois par seconde : le véhicule suit ; il reste au bord de l'eau et au pied des escaliers.
func chaque_seconde() -> void:
	for j in sim.joueurs.values():
		if j.get("pnj", false) or j.robot:
			continue
		maj(j)
		var s := vehicule(j)
		if s.is_empty():
			continue
		if j.has("barque"):
			s.x = float(j.pos.x)
			s.z = float(j.pos.z)
			s.angle = j.angle
			continue
		if int(j.get("etage", 0)) != 0:
			lacher_vehicule(j, "Le corps ne passe pas les marches." if s.type == "corps" else "Elle ne monte pas les marches : tu la laisses en bas.")
		elif sim.monde.profondeur_eau(j.pos.x, j.pos.z) > 0.7 and not Regles.sur_plancher(sim.batiments, j.pos.x, j.pos.z, 0):
			lacher_vehicule(j, "L'eau est trop profonde : tu lâches les poignées.")
		elif j.assis or j.emote == "allonge":
			lacher_vehicule(j)
		else:
			_placer(j, s)
	for s in sim.structures.values():
		if s.type == "ballot" and (Inventaire.objets(s.contenu).is_empty() or sim.temps > float(s.get("fin", 0.0))):
			sim.retirer_structure(s)


func dialogue(j: Dictionary, s: Dictionary) -> void:
	var V: Dictionary = Donnees.charges.vehicules[s.type]
	sim._dialogue(j, str(V.nom), ["%s de %s : %d kg sur %d." % [V.nom, s.par, ceili(poids(s.contenu)), int(V.capacite)]], [
		{"texte": "Monter dans la barque" if V.get("eau", false) else "Prendre les poignées", "type": "vehicule", "args": [int(s.id)]},
		{"texte": "Charger ou décharger", "type": "ouvrir_reserve", "args": [int(s.id)]}])
