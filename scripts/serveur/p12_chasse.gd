class_name Chasse
extends RefCounted
## Arc et pièges (lot 6). Données : donnees/p12_chasse.json. Doc : docs/chasse-et-eau.md
## Le client envoie la direction et la force du tir ; le serveur calcule la trajectoire (pesanteur, relief, arbres, murs),
## tranche ce qui est touché, puis envoie le vol de la flèche à ceux qui sont autour. Pas de tir sur les joueurs.

var sim: Simulation


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.chasse


# ================================================================ arc
func tirer(j: Dictionary, d: Vector3, force: float) -> String:
	var A: Dictionary = D().arc
	var arme: Dictionary = j.equipement.get("main", {})
	var def: Dictionary = Donnees.objets.get(arme.get("o", ""), {})
	if not def.has("tir"):
		return "Il te faut un arc en main."
	if int(j.inventaire.get("Item_Mun_Fleche", 0)) <= 0:
		return "Tu n'as plus de flèches."
	if sim.temps < float(j.get("_tir_suivant", 0.0)) or j.has("chute") or j.assis or j.emote == "allonge" or sim.eau.dans_l_eau(j):
		return ""
	if d.length() < 0.5:
		return ""
	j._tir_suivant = sim.temps + float(A.cadence_s)
	force = clampf(force, 0.15, 1.0)
	d = d.normalized()
	sim.retirer_de(j.inventaire, "Item_Mun_Fleche", 1)
	j.jauges.energie = maxf(0.0, float(j.jauges.energie) - float(A.energie))
	sim.user(j, arme)
	# dispersion : un arc à peine bandé tire n'importe où ; la dextérité et le métier aident
	var disp := float(A.dispersion) * (1.35 - force) * maxf(0.3, 1.0 - 0.08 * Attributs.ecart(j, "dexterite") - float(j.niveaux.get("chasse", 0.0)) / 150.0)
	d = (d + Vector3(randfn(0, disp), randfn(0, disp), randfn(0, disp)) * 0.6).normalized()
	var o: Vector3 = j.pos + Vector3(0, 1.5, 0) + d * 0.4
	var v := d * lerpf(float(A.vitesse_min), float(A.vitesse_max), force)
	var r := trajectoire(o, v, int(j.id))
	j.angle = atan2(d.x, d.z)
	sim.montrer_geste(j, "arc")
	sim._diffuser(j.pos, 90.0, {"t": "tir", "de": j.id, "o": o, "v": v, "duree": r.t})
	sim._gagner(j, "chasse") if r.has("cible") else null
	sim.pratiquer(j, "tirer")
	if r.has("cible"):
		var cible: Dictionary = r.cible
		var deg: float = float(def.tir) * Inventaire.effet(arme.q, "force") * (0.35 + 0.65 * force) * Attributs.facteur(j, "force_recolte", "force") * randf_range(0.9, 1.1)
		var b: Dictionary = cible.bete if cible.has("bete") else cible.bandit
		if sim.temps > float(b.get("fuite_jusqua", 0.0)) and int(b.get("cible", -1)) < 0:
			deg *= 1.5                     # il ne t'a pas vu : un tir posé fait plus mal
		sim.faune.blesser(j, cible, roundf(deg), "Ta flèche touche")
	if randf() > float(A.fleche_perdue):
		_planter(r.p, v)
	return ""


## Vol d'une flèche : {t, p, cible?}. Pas de 2 centièmes de seconde.
func trajectoire(o: Vector3, v: Vector3, tireur: int) -> Dictionary:
	var g := float(D().arc.gravite)
	var p := o
	var t := 0.0
	var proies := []
	for x in sim.joueurs.values():
		if (x.has("bete") or x.has("bandit")) and int(x.id) != tireur and x.pos.distance_to(o) < float(D().arc.portee_max) + 5.0:
			var f: Dictionary = Donnees.faune.especes[x.bete.espece].forme if x.has("bete") else {"L": 0.7, "H": 1.8}
			proies.append([x, maxf(0.32, float(f.L) * 0.42), maxf(0.4, float(f.H) * 1.15)])
	var troncs := _troncs(Vector2(o.x, o.z), Vector2(v.x, v.z).normalized())
	while t < 4.0 and p.distance_to(o) < float(D().arc.portee_max):
		var q := p + v * 0.02
		v.y -= g * 0.02
		t += 0.02
		for pr in proies:
			var x: Dictionary = pr[0]
			if q.y >= x.pos.y - 0.1 and q.y <= x.pos.y + pr[2] and Vector2(q.x, q.z).distance_to(Vector2(x.pos.x, x.pos.z)) < pr[1]:
				return {"t": t, "p": q, "cible": x}
		if q.y < sim.monde.hauteur(q.x, q.z):
			return {"t": t, "p": Vector3(q.x, sim.monde.hauteur(q.x, q.z), q.z)}
		for tr in troncs:
			if q.y < float(tr[1]) and Vector2(q.x, q.z).distance_to(tr[0]) < 0.33:
				return {"t": t, "p": q}
		if _mur(Vector2(p.x, p.z), Vector2(q.x, q.z), q.y):
			return {"t": t, "p": p}
		p = q
	return {"t": t, "p": p}


func _troncs(o: Vector2, dir: Vector2) -> Array:
	var res := []
	for id in sim.ressources:
		var r: Dictionary = sim.ressources[id]
		if r.repousse_a >= 0.0 or not r.type in ["pin", "chene", "rocher"]:
			continue
		var e := Vector2(r.x, r.z) - o
		var u := e.dot(dir)
		if u > -1.0 and u < float(D().arc.portee_max) and absf(e.cross(dir)) < 1.5:
			res.append([Vector2(r.x, r.z), sim.monde.hauteur(r.x, r.z) + (4.0 if r.type != "rocher" else 0.8)])
	return res


func _mur(a: Vector2, b: Vector2, y: float) -> bool:
	for bat in sim.batiments._proche(a).b:
		var s: Dictionary = bat.s
		var n := floori((y - float(s.base_y)) / float(Donnees.construction.reglages.etage))
		if n < 0 or n >= int(s.get("etages", 1)):
			continue
		for seg in bat.segments.get(n, []):
			if Geometry2D.segment_intersects_segment(a, b, seg[0], seg[1]) != null:
				return true
	if not Donnees.capitale.is_empty() and y < float(Donnees.capitale.sommet):
		for seg in sim.batiments.murs_fixes.get(0, []):
			if Geometry2D.segment_intersects_segment(a, b, seg[0], seg[1]) != null:
				return true
	return false


## Une flèche plantée se reprend (E) pendant quelques minutes.
func _planter(p: Vector3, v: Vector3) -> void:
	var s := {"id": sim.prochaine_structure, "type": "fleche", "x": p.x, "z": p.z, "y": maxf(p.y, sim.monde.hauteur(p.x, p.z)), "angle": atan2(v.x, v.z),
		"par": "", "proprio": "", "fin": sim.temps + float(D().arc.fleche_reste_s)}
	sim.structures[s.id] = s
	sim.prochaine_structure += 1
	sim.maj_structure(s)


# ================================================================ pièges
static func est_piege(s: Dictionary) -> bool:
	return Donnees.chasse.get("pieges", {}).has(s.get("type", ""))


func dialogue(j: Dictionary, s: Dictionary) -> void:
	var P: Dictionary = D().pieges[s.type]
	var lignes := []
	var choix := []
	if str(s.get("prise", "")) != "":
		lignes.append("%s : il y a une prise ! (%s)" % [P.nom, Donnees.faune.especes[s.prise].nom.to_lower()])
		choix.append({"texte": "Relever le piège", "type": "piege_relever", "args": [int(s.id)]})
	else:
		lignes.append("%s de %s. %s" % [P.nom, s.par, "Appâté : %s." % Donnees.nom_objet(s.appat).to_lower() if str(s.get("appat", "")) != "" else "Sans appât, il ne prendra rien."])
		if s.proprio == j.cle:
			if str(s.get("appat", "")) == "":
				for o in D().appats[s.type]:
					if int(j.inventaire.get(o, 0)) > 0:
						choix.append({"texte": "Appâter : %s" % Donnees.nom_objet(o).to_lower(), "type": "piege_appater", "args": [int(s.id), o]})
				if choix.is_empty():
					lignes.append("(Il faut : %s.)" % ", ".join(D().appats[s.type].map(func(o): return Donnees.nom_objet(o).to_lower())))
			choix.append({"texte": "Démonter (matériaux rendus)", "type": "piege_demonter", "args": [int(s.id)]})
	sim._dialogue(j, str(P.nom), lignes, choix)


func _pres(j: Dictionary, id: int) -> Dictionary:
	var s: Dictionary = sim.structures.get(id, {})
	return s if not s.is_empty() and Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) < 3.2 else {}


func appater(j: Dictionary, id: int, o: String) -> String:
	var s := _pres(j, id)
	if s.is_empty() or not est_piege(s) or s.proprio != j.cle or not o in D().appats[s.type]:
		return "Ce piège n'est pas à toi."
	if int(j.inventaire.get(o, 0)) < 1:
		return "Tu n'en as pas."
	sim.retirer_de(j.inventaire, o, 1)
	s.appat = o
	sim.montrer_geste(j, "ramasse")
	sim.maj_structure(s)
	sim._message(j, "Le piège est appâté. Éloigne-toi : les bêtes se méfient.", "info")
	return ""


func relever(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or not est_piege(s) or str(s.get("prise", "")) == "":
		return "Il n'y a rien dans ce piège."
	var lourd := sim.charge.refus_objets(j, Donnees.faune.especes[s.prise].butin)
	if lourd != "":
		return lourd
	if s.proprio != j.cle:
		sim.modifier_karma(j, float(sim.R.karma.vol))
		sim._message(j, "Tu relèves le piège de %s. Cela pourrait se savoir." % s.par, "voix")
		sim.prevot.prevenir(s.proprio, "Quelqu'un a relevé ton piège !")
	var E: Dictionary = Donnees.faune.especes[s.prise]
	var gains := {}
	for o in E.butin:
		sim.donner_a(j.inventaire, o, int(E.butin[o]))
		gains[o] = int(E.butin[o])
	s.prise = ""
	s.appat = ""
	sim.montrer_geste(j, "ramasse")
	sim._gagner(j, "chasse")
	sim.maj_structure(s)
	sim._message(j, "%s ! Tu récupères : %s." % [E.nom, sim._liste_objets(gains) if not gains.is_empty() else "rien d'utile"], "info")
	return ""


func demonter(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or not est_piege(s) or s.proprio != j.cle:
		return "Ce piège n'est pas à toi."
	var rec: Dictionary = Donnees.recettes[s.type]
	for o in rec.ingredients:
		sim.donner_a(j.inventaire, o, int(rec.ingredients[o]))
	sim.retirer_structure(s)
	return ""


## Un piège appâté qui attire cette bête ({} : aucun). Les bêtes n'approchent pas si quelqu'un est à moins de 12 m.
func attrait(espece: String, ici: Vector2) -> Dictionary:
	var res := {}
	var dmin := INF
	for s in sim.structures.values():
		if not est_piege(s) or str(s.get("appat", "")) == "" or str(s.get("prise", "")) != "":
			continue
		var P: Dictionary = D().pieges[s.type]
		var d := ici.distance_to(Vector2(float(s.x), float(s.z)))
		if not espece in P.prises or d > float(P.attrait) or d > dmin:
			continue
		dmin = d
		res = s
	return res


func prendre(s: Dictionary, bete: Dictionary) -> void:
	s.prise = bete.bete.espece
	s.appat = ""
	sim.maj_structure(s)
	sim.faune.retirer(bete)
	sim.journal.emit("piège #%d : %s" % [int(s.id), s.prise])


func chaque_seconde() -> void:
	for s in sim.structures.values():
		if s.type == "fleche" and sim.temps > float(s.fin):
			sim.retirer_structure(s)
