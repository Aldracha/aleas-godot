class_name Eau
extends RefCounted
## L'eau et le vide (lot 6) : nager, ramer, pêcher, sauter et tomber. Données : donnees/p12_chasse.json.
## Modes de déplacement (partagés avec le client, voir Regles.deplacer) : 0 à pied, l'eau profonde arrête (PNJ, trop
## chargé) ; 1 à pied, on nage ; 2 en barque.

var sim: Simulation


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.chasse


func mode(j: Dictionary) -> int:
	if j.has("barque"):
		return 2
	if j.get("pnj", false) or j.robot or j.has("tire") or j.has("monte") or int(j.get("etage", 0)) < 0:
		return 0
	return 1 if float(j.get("charge", 0.0)) <= float(j.get("capacite", INF)) * float(D().nage.charge_max) else 0


static func en_lac(p: Vector2) -> bool:
	return p.distance_to(Vector2(float(D().lac.x), float(D().lac.z))) < float(D().lac.r)


func dans_l_eau(j: Dictionary) -> bool:
	return int(j.get("etage", 0)) == 0 and not j.has("barque") and sim.monde.profondeur_eau(j.pos.x, j.pos.z) > float(D().nage.profondeur)


## Après chaque déplacement d'un joueur (20 fois par seconde).
func apres_pas(j: Dictionary) -> void:
	if j.has("chute"):
		_atterrir(j)
	if j.has("peche") and j.emote != "peche":
		j.erase("peche")
		sim.reseau.vers(j.id, "s_evenement", [{"t": "peche", "etat": "fin"}])
	if j.has("barque"):
		j.etat = "peche" if j.has("peche") else "rame"
		return
	if dans_l_eau(j):
		j.etat = "nage"
		j.assis = false
		j.emote = ""
		j.haut = ""
		var N: Dictionary = D().nage
		j.mouille_fin = sim.temps + float(N.mouille_s)
		j.jauges.endurance = maxf(0.0, float(j.jauges.endurance) - float(N.endurance_par_s) * Regles.PAS)
		if j.jauges.endurance <= 0.0:
			j.jauges.vie = maxf(0.0, float(j.jauges.vie) - float(N.noyade_par_s) * Regles.PAS)
			if sim.temps > float(j.get("_cri_eau", 0.0)):
				j._cri_eau = sim.temps + 6.0
				sim._message(j, "Tu n'as plus de souffle : regagne la rive !", "alerte")
	elif j.etat == "nage":
		j.etat = "repos"
	if j.has("saut_fin"):
		if sim.temps < float(j.saut_fin):
			j.etat = "saut"
		else:
			j.erase("saut_fin")
			if j.etat == "saut":
				j.etat = "repos"


# ================================================================ sauter, tomber
func sauter(j: Dictionary, angle: float) -> String:
	var S: Dictionary = D().saut
	if j.has("chute") or j.has("saut_fin"):
		return ""
	if j.has("barque"):
		return debarquer(j, true)
	if j.has("tire"):
		return "Lâche d'abord les poignées."
	if j.has("monte"):
		return sim.elevage.descendre(j)
	if j.assis or j.emote == "allonge" or dans_l_eau(j):
		return ""
	if float(j.jauges.endurance) < float(S.endurance):
		return "Tu es essoufflé."
	j.jauges.endurance = float(j.jauges.endurance) - float(S.endurance)
	j.emote = ""
	var ici := Vector2(j.pos.x, j.pos.z)
	var dir := Vector2(sin(angle), cos(angle))
	var etage := int(j.get("etage", 0))
	if etage > 0:
		var but := _chute_possible(ici, dir, etage)
		if not but.is_empty():
			_tomber(j, but)
			return ""
	j.saut_fin = sim.temps + float(S.duree_s)
	j.etat = "saut"
	return ""


## Du bord d'un étage ou du chemin de ronde : le premier point où l'on tombe, dans cette direction ({} : on reste là).
func _chute_possible(ici: Vector2, dir: Vector2, etage: int) -> Dictionary:
	var S: Dictionary = D().saut
	var d := float(S.portee[0])
	while d <= float(S.portee[1]) + (1.2 if etage >= int(Donnees.capitale.get("etage_ronde", 99)) else 0.0):
		var p := ici + dir * d
		d += 0.15
		if not is_nan(sim.batiments.hauteur(p.x, p.y, etage)) or Capitale.dans_mur(p):
			continue
		if sim.batiments.mur_entre(ici, p, etage):
			return {}
		var y := sim.monde.hauteur(p.x, p.y)
		var e2 := 0
		for e in range(etage - 1, -1, -1):
			var h := sim.batiments.hauteur(p.x, p.y, e)
			if not is_nan(h):
				y = h
				e2 = e
				break
		return {"p": p, "y": y, "etage": e2}
	return {}


func _tomber(j: Dictionary, but: Dictionary) -> void:
	var S: Dictionary = D().saut
	var de: Vector3 = j.pos
	var h := maxf(0.0, de.y - float(but.y))
	var duree := 0.3 + sqrt(2.0 * h / float(S.gravite))
	j.chute = {"fin": sim.temps + duree, "h": h, "eau": sim.monde.profondeur_eau(but.p.x, but.p.y) > 0.8 and int(but.etage) == 0}
	j.pos = Vector3(but.p.x, float(but.y), but.p.y)
	j.etage = int(but.etage)
	j.entrees.clear()
	j.etat = "saut"
	sim._diffuser(de, 120.0, {"t": "chute", "id": j.id, "de": de, "a": j.pos, "duree": duree})
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, j.etage])


static func degats_chute(h: float, eau: bool, ecart_agilite: float) -> float:
	var S: Dictionary = D().saut
	var d := maxf(0.0, h - float(S.sans_mal)) * float(S.degats_par_m) * (1.0 - 0.04 * ecart_agilite)
	return roundf(d * (float(S.eau_facteur) if eau else 1.0))


func _atterrir(j: Dictionary) -> void:
	var c: Dictionary = j.chute
	if sim.temps < float(c.fin):
		j.entrees.clear()
		j.etat = "saut"
		return
	j.erase("chute")
	j.etat = "repos"
	var S: Dictionary = D().saut
	var deg := degats_chute(float(c.h), bool(c.eau), Attributs.ecart(j, "agilite"))
	if deg <= 0.0:
		return
	j.jauges.vie = maxf(0.0, float(j.jauges.vie) - deg)
	if c.eau:
		sim._message(j, "Plouf ! L'eau amortit ta chute. (−%d vie)" % int(deg), "alerte")
	else:
		var boite := float(c.h) > float(S.boite_au_dela)
		if boite:
			j.boite_fin = sim.temps + float(S.boite_s)
		sim._message(j, "Tu tombes de %d m. (−%d vie)%s" % [roundi(float(c.h)), int(deg), " Ta jambe te fait mal : tu boites." if boite else ""], "alerte")
	if float(j.jauges.vie) <= 0.0:
		sim._mort(j)


func facteur_boite(j: Dictionary) -> float:
	return float(D().saut.boite_vitesse) if sim.temps < float(j.get("boite_fin", -1.0)) else 1.0


# ================================================================ barque
func embarquer(j: Dictionary, s: Dictionary) -> String:
	if int(s.get("tireur", 0)) != 0:
		return "Quelqu'un est déjà aux rames."
	if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) > 4.2:
		return "Approche-toi de la barque."
	j.barque = int(s.id)
	j.tire = int(s.id)
	s.tireur = int(j.id)
	j.assis = false
	j.emote = ""
	j.haut = ""
	j.erase("peche")
	j.pos = Regles._poser(sim.monde, float(s.x), float(s.z), sim.batiments, 0, 2)
	j.entrees.clear()
	j.etage = 0
	_envoyer_mode(j)
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, 0])
	sim.maj_structure(s)
	sim.charge.maj(j)
	return ""


func debarquer(j: Dictionary, a_l_eau := false) -> String:
	var s: Dictionary = sim.structures.get(int(j.get("barque", -1)), {})
	var ici := Vector2(j.pos.x, j.pos.z)
	var but := Vector2.INF
	for r in [1.2, 1.8, 2.4, 3.0, float(D().barque.debarquer)]:
		for k in 16:
			var p := ici + Vector2.from_angle(TAU * k / 16.0 + 0.1) * float(r)
			if sim.monde.profondeur_eau(p.x, p.y) < 0.12 and but == Vector2.INF and rad_to_deg(atan(absf(sim.monde.hauteur(p.x, p.y) - sim.monde.niveau(p.x, p.y)) / float(r))) < 50.0:
				but = p
	if but == Vector2.INF:
		if not a_l_eau:
			return "Rapproche-toi de la rive (ou saute à l'eau avec Espace)."
		but = ici + Vector2(sin(j.angle + PI / 2.0), cos(j.angle + PI / 2.0)) * 1.3
	j.erase("barque")
	j.erase("tire")
	j.erase("peche")
	j.emote = ""
	j.etat = "repos"
	if not s.is_empty():
		s.erase("tireur")
		s.x = ici.x
		s.z = ici.y
		s.angle = j.angle
		sim.maj_structure(s)
	j.pos = Regles._poser(sim.monde, but.x, but.y, sim.batiments, 0, 1)
	j.entrees.clear()
	sim.charge.maj(j)
	_envoyer_mode(j)
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, 0])
	return ""


func _envoyer_mode(j: Dictionary) -> void:
	sim.reseau.vers(j.id, "s_evenement", [{"t": "mode", "m": mode(j)}])


# ================================================================ pêche
func pecher(j: Dictionary) -> String:
	if j.has("peche"):
		return ferrer(j)
	var canne := sim.outil_en_main(j, "canne")
	if canne.is_empty():
		return "Il te faut une canne à pêche."
	var ici := Vector2(j.pos.x, j.pos.z)
	var devant := Vector2(sin(j.angle), cos(j.angle))
	var ou := Vector2.INF
	for d in [2.0, 3.0, 4.0, 5.0]:
		for a in [0.0, 0.5, -0.5]:
			var p := ici + devant.rotated(a) * float(d)
			if ou == Vector2.INF and sim.monde.profondeur_eau(p.x, p.y) > 0.45:
				ou = p
	if ou == Vector2.INF:
		return "Tourne-toi vers une eau assez profonde."
	if float(j.jauges.energie) < float(D().peche.energie):
		return "Tu es épuisé."
	var A: Array = D().peche.attente
	var attente := randf_range(float(A[0]), float(A[1]))
	var h := Regles.heure(sim.temps, sim.R.duree_jour)
	if h < 8.0 or h > 18.0:
		attente *= 0.7           # à l'aube et au crépuscule, ça mord mieux
	j.peche = {"mord": sim.temps + attente, "x": ou.x, "z": ou.y, "prevenu": false}
	j.emote = "peche"
	j.emote_fin = 0.0
	j.assis = false
	j.etat = "peche"
	sim.reseau.vers(j.id, "s_evenement", [{"t": "peche", "etat": "lance", "x": ou.x, "z": ou.y}])
	return ""


func ferrer(j: Dictionary) -> String:
	var p: Dictionary = j.get("peche", {})
	if p.is_empty():
		return ""
	j.erase("peche")
	j.emote = ""
	j.etat = "repos"
	sim.reseau.vers(j.id, "s_evenement", [{"t": "peche", "etat": "fin"}])
	var P: Dictionary = D().peche
	if sim.temps < float(p.mord):
		return "Trop tôt : rien n'a mordu."
	if sim.temps > float(p.mord) + float(P.touche_s) + 0.3:
		return "Trop tard : il s'est décroché."
	j.jauges.energie = maxf(0.0, float(j.jauges.energie) - float(P.energie))
	var canne := sim.outil_en_main(j, "canne")
	if not canne.is_empty():
		sim.user(j, canne)
	var niveau := float(j.niveaux.get("peche", 0.0))
	if randf() < float(P.rate) * (1.0 - niveau / 120.0):
		return "Le fil se détend : raté !"
	var ici := "lac" if en_lac(Vector2(float(p.x), float(p.z))) else "riviere"
	var choix: Array = P.prises.filter(func(e): return e.ou in [ici, "tout"] and niveau >= float(e.get("niveau", 0)))
	var total := 0.0
	for e in choix:
		total += float(e.poids)
	var t := randf() * total
	var pris: Dictionary = choix[-1]
	for e in choix:
		t -= float(e.poids)
		if t <= 0.0:
			pris = e
			break
	sim.donner_a(j.inventaire, pris.o, 1)
	sim._gagner(j, "peche")
	sim.pratiquer(j, "pecher")
	sim.montrer_geste(j, "ramasse")
	sim._message(j, "Tu remontes : %s !" % Donnees.nom_objet(pris.o).to_lower() if pris.o != "Item_Res_Bois" else "Tu remontes… une branche.", "info")
	return ""


func chaque_tick() -> void:
	for j in sim.joueurs.values():
		if not j.has("peche"):
			continue
		var p: Dictionary = j.peche
		if not p.prevenu and sim.temps >= float(p.mord):
			p.prevenu = true
			sim.reseau.vers(j.id, "s_evenement", [{"t": "peche", "etat": "touche", "duree": float(D().peche.touche_s)}])
		elif sim.temps > float(p.mord) + float(D().peche.touche_s) + 0.4:
			j.erase("peche")
			j.emote = ""
			sim._message(j, "Le poisson s'est décroché.", "info")
			sim.reseau.vers(j.id, "s_evenement", [{"t": "peche", "etat": "fin"}])
