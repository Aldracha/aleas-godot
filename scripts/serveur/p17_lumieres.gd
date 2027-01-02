class_name Lumieres
extends RefCounted
## Lumières (lot 1 du 29/12) : la torche tenue de la main gauche, les lumières posées qui s'allument seules à la tombée du
## jour, les foyers où l'on cuit, et les gardes qui portent une torche la nuit. Données : donnees/p17_lumieres.json.
## L'affichage est dans scripts/client/flammes.gd. Tests : tests/test_lumieres.gd

const TORCHE := "Item_Out_Torche"

var sim: Simulation
var _nuit := false
var _premiere := true


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.lumieres


static func est_lumiere(s: Dictionary) -> bool:
	return D().lumieres.has(s.get("type", ""))


static func est_foyer(s: Dictionary) -> bool:
	return D().foyers.has(s.get("type", ""))


## Fait-il assez sombre pour allumer ? (de la fin du crépuscule au petit matin)
static func il_fait_nuit(heure: float, climat: Dictionary) -> bool:
	return heure > float(climat.get("coucher", 18.0)) - 0.4 or heure < float(climat.get("lever", 6.0)) + 0.3


## Sur quoi cuire : un feu de camp, un four ou un fourneau, s'il brûle ; ou la cheminée de la maison de ville où l'on est.
func feu_proche(pos: Vector3, rayon: float) -> bool:
	for s in sim.structures.values():
		if (s.type == "feu_de_camp" or est_foyer(s)) and not s.get("eteint", false) and absf(float(s.get("y", pos.y)) - pos.y) < 2.5 and Vector2(pos.x, pos.z).distance_to(Vector2(float(s.x), float(s.z))) <= rayon:
			return true
	return Atres.proche(sim.batiments, pos, rayon)


# ================================================================ torche en main
static func torche_allumee(j: Dictionary) -> bool:
	var e: Dictionary = j.get("equipement", {}).get("main_g", {})
	return not e.is_empty() and e.get("allume", false)


## Touche L : allumer ou éteindre. La torche du sac passe d'abord dans la main gauche.
func basculer(j: Dictionary) -> String:
	var e: Dictionary = j.equipement.get("main_g", {})
	if e.is_empty() or e.o != TORCHE:
		var dans_le_sac := Inventaire.exemplaires(j.inventaire, TORCHE)
		if dans_le_sac.is_empty():
			return "Tu n'as pas de torche (F : 1 bois et 3 fibres)."
		var r := sim.equiper(j, int(dans_le_sac[0].u))
		if r != "":
			return r
		e = j.equipement.main_g
	if e.get("allume", false):
		return eteindre(j, "Tu éteins ta torche.")
	if _mouillee(j):
		return "Impossible d'allumer une torche sous la pluie ou dans l'eau."
	e.allume = true
	sim._signaler_apparence(j)
	sim._message(j, "Ta torche brûle : encore %d minutes." % ceili(float(e.d)), "info")
	return ""


func eteindre(j: Dictionary, pourquoi := "") -> String:
	var e: Dictionary = j.equipement.get("main_g", {})
	if e.get("allume", false):
		e.erase("allume")
		sim._signaler_apparence(j)
		if pourquoi != "":
			sim._message(j, pourquoi, "info")
	return ""


func _mouillee(j: Dictionary) -> bool:
	if j.etat == "nage" or sim.monde.profondeur_eau(j.pos.x, j.pos.z) > 0.9 and Regles.nage(sim.monde, sim.batiments, j.pos.x, j.pos.z, int(j.get("etage", 0))):
		return true
	return str(Donnees.meteo.types.get(sim.meteo.actuelle, {}).get("particules", "")) == "pluie" and sim.batiments.dedans(j.pos.x, j.pos.z).is_empty()


# ================================================================ lumières posées
func poser(s: Dictionary) -> void:
	if est_lumiere(s):
		s.nuits = int(D().lumieres[s.type].nuits_depart)
		s.allume = _nuit
	elif est_foyer(s):
		s.eteint = true
		s.fin = 0.0


func dialogue(j: Dictionary, s: Dictionary) -> void:
	if est_foyer(s):
		var F: Dictionary = D().foyers[s.type]
		var elle: bool = s.type == "cheminee"
		var lignes := [("Elle est froide." if elle else "Il est froid.") if s.get("eteint", false) else "%s brûle encore %d minutes : on peut y cuire%s." % ["Elle" if elle else "Il", ceili((float(s.fin) - sim.temps) / 60.0), ", et s'y réchauffer" if elle else ""]]
		var choix := [{"texte": "Mettre du bois (1 bois : +%d min)" % int(float(F.bois_s) / 60.0), "type": "lum_recharger", "args": [int(s.id)]}]
		var n := _place_bois(j, s)
		if n > 1:
			choix.append({"texte": "Bien la garnir (%d bois)" % n if elle else "Bien le garnir (%d bois)" % n, "type": "lum_remplir", "args": [int(s.id)]})
		sim._dialogue(j, F.nom, lignes, choix + _demonter(j, s))
		return
	var L: Dictionary = D().lumieres[s.type]
	sim._dialogue(j, L.nom, ["De quoi éclairer %d nuit%s. Elle s'allume seule à la tombée du jour." % [int(s.nuits), "s" if int(s.nuits) > 1 else ""] if int(s.nuits) > 0 else "Il n'y a plus rien à brûler."],
		[{"texte": "Recharger (%d %s : +%d nuits)" % [int(L.recharge[1]), Donnees.nom_objet(L.recharge[0]).to_lower(), int(L.recharge[2])], "type": "lum_recharger", "args": [int(s.id)]}] + _demonter(j, s))


func _demonter(j: Dictionary, s: Dictionary) -> Array:
	if s.has("ex"):                        # une lampe est un meuble : elle retourne dans le sac
		return [{"texte": "Reprendre (dans le sac)", "type": "ramasser", "args": [int(s.id)]}] if s.get("proprio", "") == j.cle else []
	return [{"texte": "Démonter (rend la moitié)", "type": "lum_demonter", "args": [int(s.id)]}] if s.get("proprio", "") == j.cle else []


func _pres(j: Dictionary, id: int) -> Dictionary:
	var s: Dictionary = sim.structures.get(id, {})
	if not (est_lumiere(s) or est_foyer(s)):
		return {}
	return s if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) < 3.4 else {}


## Combien de bois il peut encore recevoir, avec ce que l'on a sur soi.
func _place_bois(j: Dictionary, s: Dictionary) -> int:
	var F: Dictionary = D().foyers[s.type]
	var reste := maxf(0.0, float(s.get("fin", 0.0)) - sim.temps)
	return mini(int(j.inventaire.get("Item_Res_Bois", 0)), int((float(F.max_s) - reste) / float(F.bois_s)))


func recharger(j: Dictionary, id: int, combien := 1) -> String:
	var s := _pres(j, id)
	if s.is_empty():
		return "Approche-toi."
	if est_foyer(s):
		var F: Dictionary = D().foyers[s.type]
		if int(j.inventaire.get("Item_Res_Bois", 0)) < 1:
			return "Il te faut 1 bois."
		if float(s.get("fin", 0.0)) - sim.temps > float(F.max_s) - float(F.bois_s):
			return "%s a déjà de quoi brûler longtemps." % ("Elle" if s.type == "cheminee" else "Il")
		var n := clampi(combien, 1, maxi(1, _place_bois(j, s)))
		sim.retirer_de(j.inventaire, "Item_Res_Bois", n)
		s.fin = maxf(float(s.get("fin", 0.0)), sim.temps) + float(F.bois_s) * n
		s.erase("eteint")
	else:
		var L: Dictionary = D().lumieres[s.type]
		if int(j.inventaire.get(L.recharge[0], 0)) < int(L.recharge[1]):
			return "Il te faut %d %s." % [int(L.recharge[1]), Donnees.nom_objet(L.recharge[0]).to_lower()]
		if int(s.nuits) + int(L.recharge[2]) > int(L.nuits_max):
			return "C'est plein : %d nuits." % int(s.nuits)
		sim.retirer_de(j.inventaire, L.recharge[0], int(L.recharge[1]))
		s.nuits = int(s.nuits) + int(L.recharge[2])
		s.allume = _nuit
	sim.montrer_geste(j, "ramasse")
	sim.maj_structure(s)
	dialogue(j, s)
	return ""


func demonter(j: Dictionary, id: int) -> String:
	var s := _pres(j, id)
	if s.is_empty() or s.get("proprio", "") != j.cle or s.has("ex"):
		return "Ce n'est pas à toi."
	for o in Donnees.recettes[s.type].ingredients:
		var n := int(Donnees.recettes[s.type].ingredients[o]) / 2
		if n > 0:
			sim.donner_a(j.inventaire, o, n)
	sim.retirer_structure(s)
	return ""


# ================================================================ chaque seconde
func chaque_seconde() -> void:
	var c := sim.climat_public()
	var nuit := il_fait_nuit(Regles.heure(sim.temps, float(sim.R.duree_jour)), c)
	if nuit != _nuit or _premiere:
		_basculer_nuit(nuit)
	for j in sim.joueurs.values():
		if not torche_allumee(j) or j.get("pnj", false):
			continue
		var e: Dictionary = j.equipement.main_g
		if _mouillee(j):
			eteindre(j, "Ta torche s'éteint en grésillant.")
			continue
		e.d = maxf(0.0, float(e.d) - 1.0 / 60.0)
		if e.d <= 0.0:
			j.equipement.erase("main_g")
			sim._signaler_apparence(j)
			sim._message(j, "Ta torche est consumée.", "info")
	for s in sim.structures.values():
		if est_foyer(s) and not s.get("eteint", false) and not (s.type == "cheminee" and s.get("dessine", false)) and sim.temps >= float(s.get("fin", 0.0)):
			s.eteint = true
			sim.maj_structure(s)


func _basculer_nuit(nuit: bool) -> void:
	var debut := _premiere
	_premiere = false
	_nuit = nuit
	for s in sim.structures.values():
		if not est_lumiere(s):
			continue
		var avant: bool = s.get("allume", false)
		if not nuit and avant and not debut:
			s.nuits = maxi(0, int(s.nuits) - 1)          # au matin, une nuit de moins
		s.allume = nuit and int(s.get("nuits", 0)) > 0
		if s.allume != avant:
			sim.maj_structure(s)
	for g in sim.gardes.gardes():
		if nuit:
			g.equipement["main_g"] = {"o": TORCHE, "q": "correcte", "u": 0, "d": 20.0, "m": 20.0, "allume": true}
		else:
			g.equipement.erase("main_g")
		sim._signaler_apparence(g)
