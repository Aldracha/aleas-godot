class_name Faune
extends RefCounted
## Faune, créatures et bandits (nuit de Noël). Ce sont des PNJ (dans sim.joueurs, « pnj ») avec :
##   bete : {espece, zone: Vector2, rayon, vie, cible, prochain, dec, fuite_jusqua}   — animaux et créatures
##   bandit : {camp: Vector2, rayon, vie, cible, prochain, dec, replique}
## Comportements : craintif (fuit les joueurs), neutre (riposte), hostile (attaque à portée d'« aggro »). Une bête
## ne quitte pas son territoire de plus de « laisse » m et n'entre jamais dans la capitale. Morte, elle laisse son
## butin à celui qui l'a abattue et réapparaît plus tard dans son territoire. Données : donnees/p8_faune.json

var sim: Simulation
var F: Dictionary
var morts: Array = []           # [{quand, def}] : réapparitions à venir
var _prochain_id := 0


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	F = Donnees.faune
	if F.is_empty():
		return
	_prochain_id = int(F.reglages.id_premier)
	for z in F.zones:
		for k in int(z.n):
			_naitre({"espece": z.espece, "x": float(z.x), "z": float(z.z), "rayon": float(z.rayon)})
	for c in F.camps:
		for k in int(c.n):
			_naitre({"bandit": true, "x": float(c.x), "z": float(c.z), "rayon": float(c.rayon)})


func R() -> Dictionary:
	return F.reglages


func _naitre(def: Dictionary) -> void:
	var id := _prochain_id
	_prochain_id += 1
	var centre := Vector2(float(def.x), float(def.z))
	var p := _point_libre(centre, float(def.rayon) * 0.6)
	var j: Dictionary
	if def.get("bandit", false):
		var B: Dictionary = F.bandit
		j = sim.nouveau_personnage(id, B.nom, B.skins[id % B.skins.size()], true, "bandit_%d" % id, p)
		j.bandit = {"camp": centre, "rayon": float(def.rayon), "vie": float(B.vie), "cible": -1, "prochain": 0.0, "dec": {}, "replique": 0.0,
			"def": def}
		j.vitesse_x = float(B.vitesse)
	else:
		var E: Dictionary = F.especes[def.espece]
		j = sim.nouveau_personnage(id, E.nom, "bete_" + str(def.espece), true, "bete_%d" % id, p)
		j.bete = {"espece": def.espece, "zone": centre, "rayon": float(def.rayon), "vie": float(E.vie), "cible": -1, "prochain": 0.0,
			"dec": {}, "fuite_jusqua": 0.0, "def": def}
		j.vitesse_x = float(E.get("vitesse", 1.0))
	j.pnj = true
	j.angle = randf() * TAU
	sim.joueurs[id] = j
	for autre in sim.joueurs.values():
		if autre.id != id and not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "arrivee", "id": id, "nom": j.pseudo, "skin": j.skin, "main": "", "bandit": def.get("bandit", false)}])


## Un point de terre ferme autour de c (sinon c).
func _point_libre(c: Vector2, r: float) -> Vector2:
	for essai in 12:
		var p := c + Vector2.from_angle(randf() * TAU) * randf() * r
		if sim.monde.profondeur_eau(p.x, p.y) < -0.3:
			return p
	return c


# ================================================================ attaque de brigands sur la capitale (MJ)
## Des brigands apparaissent sur la route du gué, devant la porte, et marchent sur la place. Ils s'en prennent aux
## joueurs et aux gardes (qui ripostent). Ils ne réapparaissent pas une fois abattus.
func lancer_attaque(nb: int) -> void:
	var C: Dictionary = Donnees.capitale
	var pe := Vector2(float(C.porte.exterieur[0]), float(C.porte.exterieur[1]))
	var dehors := (pe - Capitale.centre()).normalized()
	for k in nb:
		# sur la route, entre la porte et la rivière (au-delà, il faudrait passer le gué)
		var p := pe + dehors * randf_range(10.0, 18.0) + Vector2(-dehors.y, dehors.x) * randf_range(-6.0, 6.0)
		for essai in 8:
			if sim.monde.profondeur_eau(p.x, p.y) < -0.3:
				break
			p = p.lerp(pe + dehors * 6.0, 0.35)
		var def := {"bandit": true, "raid": true, "x": p.x, "z": p.y, "rayon": 4.0}
		_naitre(def)
		var b: Dictionary = sim.joueurs[_prochain_id - 1]
		b.bandit.raid = true
		b.bandit.camp = Capitale.centre()
		b.bandit.rayon = 30.0
		b.bandit.vie = float(F.bandit.vie) * 1.5          # une bande d'attaque, mieux armée que les rôdeurs des camps
		b.vitesse_x = 1.0


func fin_attaque() -> int:
	var n := 0
	for j in sim.joueurs.values().duplicate():
		if j.has("bandit") and j.bandit.get("raid", false):
			sim.joueurs.erase(int(j.id))
			for autre in sim.joueurs.values():
				if not autre.robot and not autre.get("pnj", false):
					sim.reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(j.id)}])
			n += 1
	return n


func bandit_proche(ici: Vector2, rayon: float) -> Dictionary:
	for j in sim.joueurs.values():
		if j.has("bandit") and Vector2(j.pos.x, j.pos.z).distance_to(ici) < rayon:
			return j
	return {}


func chaque_seconde() -> void:
	var t: float = sim.temps
	for k in range(morts.size() - 1, -1, -1):
		if t >= float(morts[k].quand):
			_naitre(morts[k].def)
			morts.remove_at(k)


func _vivant(id: int) -> Dictionary:
	var j: Dictionary = sim.joueurs.get(id, {})
	if j.is_empty() or j.get("fantome", false):
		return {}
	return j


## Cibles possibles : les joueurs (pas les PNJ, pas les robots de test), hors de la capitale.
func _proie(ici: Vector2, rayon: float, discretion := false) -> Dictionary:
	var meilleur := {}
	var dmin := rayon
	for p in sim.joueurs.values():
		if p.get("pnj", false) or p.robot or int(p.get("etage", 0)) > 0:
			continue
		var q := Vector2(p.pos.x, p.pos.z)
		# on se fait repérer de plus loin en courant, de moins loin immobile ou à genoux
		var d := q.distance_to(ici)
		if discretion:
			d /= {"course": 1.3, "fuite": 1.3, "marche": 1.0, "nage": 0.8}.get(str(p.etat), 0.6) as float
		if d < dmin and not _en_ville(q):
			dmin = d
			meilleur = p
	return meilleur


func _en_ville(p: Vector2) -> bool:
	if Donnees.capitale.is_empty():
		return false
	return p.distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 6.0


## Décision d'un tick. On ne réfléchit vraiment que deux fois par seconde ; entre-temps on garde le cap.
func penser(v: Dictionary) -> Dictionary:
	var b: Dictionary = v.bete if v.has("bete") else v.bandit
	var t: float = sim.temps
	if t < float(b.prochain) and not b.dec.is_empty():
		return {"dir": b.dec.dir, "course": b.dec.course}
	b.prochain = t + 0.5
	var res := _decider(v, b, t)
	b.dec = {"dir": res.dir, "course": res.course}
	return res


func _decider(v: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var res := {"dir": Vector2.ZERO, "course": false}
	var ici := Vector2(v.pos.x, v.pos.z)
	var zone: Vector2 = b.get("zone", b.get("camp", ici))
	var E: Dictionary = F.especes.get(b.get("espece", ""), F.bandit)
	var comp: String = E.get("comportement", "hostile")
	var laisse: float = float(R().laisse) + float(b.rayon)
	# trop loin de chez soi : on rentre (et on oublie sa cible)
	if ici.distance_to(zone) > laisse and not b.get("raid", false):
		b.cible = -1
		return _vers(ici, zone, false)
	# créature nocturne : le jour, elle dort dans son antre
	if E.get("nuit", false):
		var h := Regles.heure(t, sim.R.duree_jour)
		if h > 6.5 and h < 20.0 and int(b.cible) < 0:
			return res
	# une cible ?
	var cible := _vivant(int(b.cible))
	if not cible.is_empty() and not b.get("raid", false) and (Vector2(cible.pos.x, cible.pos.z).distance_to(ici) > 30.0 or _en_ville(Vector2(cible.pos.x, cible.pos.z))):
		b.cible = -1
		cible = {}
	var raid: bool = b.get("raid", false)
	if raid and not cible.is_empty() and Vector2(cible.pos.x, cible.pos.z).distance_to(ici) <= 30.0:
		pass
	elif raid:
		cible = {}
	if cible.is_empty() and raid:
		cible = _proie_raid(ici, 16.0)
		if not cible.is_empty():
			b.cible = int(cible.id)
		else:
			# pas de cible : on marche sur la place, par la porte
			return _vers(ici, Capitale.etape_porte(ici, zone), false, true)
	if cible.is_empty() and (comp == "hostile"):
		cible = _proie(ici, float(E.get("aggro", 12)))
		if not cible.is_empty():
			b.cible = int(cible.id)
			if v.has("bandit") and t > float(b.replique):
				b.replique = t + 12.0
				res.chat = ["crier", F.bandit.repliques[randi() % F.bandit.repliques.size()]]
	b.erase("en_boule")
	if E.get("boule", false) and not _proie(ici, float(E.get("fuite", 4)), true).is_empty():
		b.en_boule = true
		return res
	if comp == "craintif":
		var menace := _proie(ici, float(E.get("fuite", 12)), true)
		if not menace.is_empty() or t < float(b.fuite_jusqua):
			if not menace.is_empty():
				b.fuite_jusqua = t + 3.0
				b.loin = (ici - Vector2(menace.pos.x, menace.pos.z)).normalized()
			var d: Vector2 = b.get("loin", Vector2.RIGHT)
			# on fuit, mais en restant dans son pays (on tourne vers le centre quand on s'en éloigne trop)
			if ici.distance_to(zone) > float(b.rayon):
				d = (d + (zone - ici).normalized() * 0.8).normalized()
			res.dir = _eviter_eau(ici, d)
			res.course = true
			return res
	if not cible.is_empty():
		var pc := Vector2(cible.pos.x, cible.pos.z)
		var d2 := ici.distance_to(pc)
		if d2 > float(R().portee_attaque) - 0.5:
			var chat: Variant = res.get("chat")
			res = _vers(ici, Capitale.etape_porte(ici, pc) if b.get("raid", false) else pc, d2 > 3.0, b.get("raid", false))
			if chat != null:
				res.chat = chat
			return res
		v.angle = atan2(pc.x - ici.x, pc.y - ici.y)
		_mordre(v, b, E, cible, t)
		return res
	# un piège appâté : la bête s'en approche quand elle se croit seule
	if v.has("bete"):
		if t > float(b.get("flair", 0.0)):
			b.flair = t + 4.0
			b.piege = int(sim.chasse.attrait(str(b.espece), ici).get("id", -1))
		var pg: Dictionary = sim.structures.get(int(b.get("piege", -1)), {})
		if not pg.is_empty() and str(pg.get("appat", "")) != "":
			var pp := Vector2(float(pg.x), float(pg.z))
			if ici.distance_to(pp) < 0.9:
				sim.chasse.prendre(pg, v)
				return res
			return _vers(ici, pp, false)
	# flâner dans son territoire
	if t > float(b.get("flane_jusqua", 0.0)):
		b.flane_jusqua = t + randf_range(4.0, 14.0)
		b.flane = Vector2.ZERO if randf() < 0.45 else Vector2.from_angle(randf() * TAU)
		if ici.distance_to(zone) > float(b.rayon) * 0.8:
			b.flane = (zone - ici).normalized()
	var dir: Vector2 = b.get("flane", Vector2.ZERO)
	if dir != Vector2.ZERO:
		res.dir = _eviter_eau(ici, dir)
	return res


func _vers(ici: Vector2, but: Vector2, course: bool, ville := false) -> Dictionary:
	return {"dir": _eviter_eau(ici, (but - ici).normalized(), ville), "course": course}


## En attaque : les joueurs (même dans la ville, au sol) et les gardes au sol.
func _proie_raid(ici: Vector2, rayon: float) -> Dictionary:
	var meilleur := {}
	var dmin := rayon
	for p in sim.joueurs.values():
		if p.robot or int(p.get("etage", 0)) > 0 or p.has("bete") or p.has("bandit") or (p.get("pnj", false) and not p.has("garde")):
			continue
		var d := Vector2(p.pos.x, p.pos.z).distance_to(ici)
		if d < dmin:
			dmin = d
			meilleur = p
	return meilleur


## Une bête ne se jette pas à l'eau : si le cap mène dans l'eau profonde, on cherche un cap voisin.
func _eviter_eau(ici: Vector2, d: Vector2, ville_permise := false) -> Vector2:
	if d == Vector2.ZERO:
		return d
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]:
		var dd := d.rotated(a)
		var p := ici + dd * 2.5
		if sim.monde.profondeur_eau(p.x, p.y) < 0.2 and (ville_permise or not _en_ville(p)):
			return dd
	return Vector2.ZERO


func _mordre(v: Dictionary, b: Dictionary, E: Dictionary, cible: Dictionary, t: float) -> void:
	if t < float(b.get("coup_suivant", 0.0)):
		return
	b.coup_suivant = t + float(R().cadence_bete_s)
	var deg := float(E.get("degats", 0))
	if deg <= 0.0:
		return
	sim.montrer_geste(v, "frappe")
	cible.peur_t = t + 8.0
	deg /= maxf(0.5, Attributs.facteur(cible, "constitution_endurance", "constitution")) if cible.has("attributs") else 1.0
	if cible.get("pnj", false):
		sim.montrer_geste(cible, "frappe")
		cible.jauges.vie = maxf(40.0, float(cible.jauges.vie) - deg)      # un garde ne tombe pas sous les coups d'un brigand
		return
	cible.jauges.vie = maxf(0.0, float(cible.jauges.vie) - deg)
	var verbe := "te frappe" if v.has("bandit") else ("te charge" if E.get("defenses", false) or E.get("forme", {}).get("corne", "") != "" else "te mord")
	sim._message(cible, "%s %s ! (−%d vie)" % [_nom(v), verbe, roundi(deg)], "alerte")
	if float(cible.jauges.vie) <= 0.0:
		b.cible = -1
		sim._mort(cible)


const ARTICLES := {"cerf": "Le cerf", "biche": "La biche", "lapin": "Le lapin", "renard": "Le renard", "sanglier": "Le sanglier",
	"lievre": "Le lièvre", "belette": "La belette", "blaireau": "Le blaireau", "rat": "Le rat", "raton": "Le raton laveur", "herisson": "Le hérisson", "loup": "Le loup", "ours": "L'ours", "tourbard": "Le Tourbard", "cendrecorne": "Le Cendrecorne", "brumeloup": "Le Brumeloup"}


static func _nom(v: Dictionary) -> String:
	if v.has("bandit"):
		return "Un brigand"
	return ARTICLES.get(str(v.bete.espece), "La bête")


# ================================================================ un garde frappe un brigand
func frapper(garde: Dictionary, v: Dictionary) -> void:
	var t: float = sim.temps
	if t < float(garde.get("_coup_suivant", 0.0)) or not v.has("bandit"):
		return
	garde._coup_suivant = t + 1.1
	sim.montrer_geste(garde, "frappe")
	garde.angle = atan2(v.pos.x - garde.pos.x, v.pos.z - garde.pos.z)
	v.bandit.vie = float(v.bandit.vie) - 14.0
	v.bandit.cible = int(garde.id)
	if float(v.bandit.vie) <= 0.0:
		if not v.bandit.get("raid", false):
			morts.append({"quand": t + float(R().reapparition_bandit_s), "def": v.bandit.def})
		var bourse: Array = F.bandit.bourse
		sim.corps.tomber(v, "humain", "Un brigand", _contenu(F.bandit.get("butin", {})), randi_range(int(bourse[0]), int(bourse[1])))
		sim.joueurs.erase(int(v.id))
		for autre in sim.joueurs.values():
			if not autre.robot and not autre.get("pnj", false):
				sim.reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(v.id)}])
		sim.journal.emit("%s a abattu un brigand" % garde.pseudo)


# ================================================================ le joueur attaque
func attaquer(j: Dictionary, id: int) -> String:
	var v := _vivant(id)
	if v.is_empty() or not (v.has("bete") or v.has("bandit")):
		return "Il n'y a rien à attaquer ici."
	if j.pos.distance_to(v.pos) > float(R().portee_attaque):
		return "Approche-toi."
	var t: float = sim.temps
	if t < float(j.get("_coup_suivant", 0.0)):
		return ""
	j._coup_suivant = t + float(R().cadence_joueur_s)
	var arme: Dictionary = j.get("equipement", {}).get("main", {})
	var def_arme: Dictionary = Donnees.objets.get(arme.get("o", ""), {}) if not arme.is_empty() else {}
	var deg := float(def_arme.get("degats", 0))
	if deg <= 0.0:
		deg = float(R().degats_mains_nues) + (4.0 if def_arme.get("outil", "") in ["hache", "pioche"] else (2.0 if def_arme.get("outil", "") == "couteau" else 0.0))
	if j.has("attributs"):
		deg *= Attributs.facteur(j, "force_recolte", "force")
	deg = roundf(deg * randf_range(0.85, 1.15))
	if not arme.is_empty():
		sim.user(j, arme)
	sim.montrer_geste(j, "frappe")
	j.angle = atan2(v.pos.x - j.pos.x, v.pos.z - j.pos.z)
	blesser(j, v, deg, "Tu frappes")
	return ""


## Dégâts d'un joueur à une bête ou un brigand (au corps à corps, à l'arc) : elle fuit ou riposte, ou tombe.
func blesser(j: Dictionary, v: Dictionary, deg: float, verbe: String) -> void:
	var t: float = sim.temps
	var b: Dictionary = v.bete if v.has("bete") else v.bandit
	b.vie = float(b.vie) - deg
	var E: Dictionary = F.especes.get(b.get("espece", ""), F.bandit)
	if E.get("comportement", "hostile") != "craintif":
		b.cible = int(j.id)          # il riposte
	else:
		b.fuite_jusqua = t + 5.0
		b.loin = (Vector2(v.pos.x, v.pos.z) - Vector2(j.pos.x, j.pos.z)).normalized()
	b.prochain = 0.0
	sim.pratiquer(j, "combat")
	if float(b.vie) <= 0.0:
		_abattu(j, v, b, E)
	else:
		sim._message(j, "%s %s (−%d)." % [verbe, _nom(v).to_lower(), int(deg)], "info")


## Enlève une bête du monde (prise au piège) ; elle réapparaîtra plus tard dans son territoire.
func retirer(v: Dictionary) -> void:
	morts.append({"quand": sim.temps + float(R().reapparition_s), "def": v.bete.def})
	sim.joueurs.erase(int(v.id))
	for autre in sim.joueurs.values():
		if not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(v.id)}])


## Butin d'un brigand, prêt à être fouillé.
static func _contenu(butin: Dictionary) -> Dictionary:
	var c := {}
	for o in butin:
		if int(butin[o]) > 0:
			c[o] = int(butin[o])
	return c


## La bête ou le brigand tombe : son corps reste, à dépecer ou à fouiller (p16_corps.gd).
func _abattu(j: Dictionary, v: Dictionary, b: Dictionary, E: Dictionary) -> void:
	if v.has("bandit"):
		var bourse: Array = F.bandit.bourse
		sim.corps.tomber(v, "humain", "Un brigand", _contenu(E.get("butin", {})), randi_range(int(bourse[0]), int(bourse[1])))
		sim.journal.emit("%s a mis un brigand hors d'état de nuire" % j.pseudo)
		sim._message(j, "Le brigand s'effondre. E : le fouiller, ou l'enterrer.", "info")
	else:
		sim.corps.tomber(v, "bete", _nom(v))
		sim._message(j, "%s est abattu%s. E : dépecer, avec un couteau de préférence." % [_nom(v), "e" if str(v.bete.espece) in ["biche", "belette"] else ""], "info")
	var attente: float = float(R().reapparition_bandit_s) if v.has("bandit") else (float(R().reapparition_monstre_s) if E.get("monstre", false) else float(R().reapparition_s))
	if not b.get("raid", false):
		morts.append({"quand": sim.temps + attente, "def": b.def})
	sim.joueurs.erase(int(v.id))
	for autre in sim.joueurs.values():
		if not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(v.id)}])
