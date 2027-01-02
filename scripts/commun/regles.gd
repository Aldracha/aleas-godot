class_name Regles
extends RefCounted
## Règles de déplacement partagées. Le serveur et le client appliquent EXACTEMENT ce code
## aux mêmes entrées : le client prédit son mouvement, le serveur le valide.

const PAS := 1.0 / 20.0   # un pas de simulation (= un tick serveur)


## Fait avancer un personnage d'un pas. `dir` est la direction voulue dans le plan (x, z), longueur <= 1.
## Retourne la nouvelle position au sol.
## `bat` : murs et planchers bâtis (construction) ; `etage` : 0 au sol, 1 au premier… (null : pas de bâtiments).
static func deplacer(monde: Monde, r: Dictionary, pos: Vector3, dir: Vector2, course: bool, facteur_vitesse := 1.0,
		bat: Batiments = null, etage := 0, mode := 0) -> Vector3:
	# mode : 0 à pied, l'eau profonde arrête ; 1 à pied, on nage ; 2 en barque (lot 6, voir Eau)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	if dir.length_squared() < 0.0001:
		return _poser(monde, pos.x, pos.z, bat, etage, mode)
	var d: Dictionary = r.deplacement
	var prof := monde.profondeur_eau(pos.x, pos.z)
	if prof > 0.0 and mode != 2 and sur_plancher(bat, pos.x, pos.z, etage):
		prof = 0.0                        # sur un pont : l'eau est dessous
	if mode == 1 and etage == 0 and prof > float(Donnees.chasse.nage.profondeur):
		course = false                    # on nage : pas de course
	var vitesse: float = (d.vitesse_course if course and mode != 2 else d.vitesse_marche) * facteur_vitesse
	if mode == 2:
		vitesse *= float(Donnees.chasse.barque.vitesse)
	elif prof > float(d.profondeur_gue):
		vitesse *= float(d.facteur_eau_peu_profonde)
	var cible := Vector2(pos.x, pos.z) + dir * vitesse * PAS
	var marge: float = d.marge_bord
	cible.x = clampf(cible.x, marge, monde.taille * monde.espacement - marge)
	cible.y = clampf(cible.y, marge, monde.taille * monde.espacement - marge)
	if bat and bat.obstacles and mode != 2:
		cible = bat.obstacles.contourner(Vector2(pos.x, pos.z), cible, etage)      # troncs et rochers : on glisse autour
	if _bloque(monde, d, pos, cible, bat, etage, mode):
		# on essaie de glisser le long de l'obstacle, axe par axe
		var cx := Vector2(cible.x, pos.z)
		var cz := Vector2(pos.x, cible.y)
		if not _bloque(monde, d, pos, cx, bat, etage, mode):
			cible = cx
		elif not _bloque(monde, d, pos, cz, bat, etage, mode):
			cible = cz
		else:
			return _poser(monde, pos.x, pos.z, bat, etage, mode)
	var e2 := bat.etage_apres(Vector2(pos.x, pos.z), cible, etage) if bat else etage
	return _poser(monde, cible.x, cible.y, bat, e2, mode)


## Marche-t-on ici sur un pont, une dalle ou un plancher ?
static func sur_plancher(bat: Batiments, x: float, z: float, etage: int) -> bool:
	return bat != null and not is_nan(bat.hauteur(x, z, etage))


## De l'eau à portée de main ? Du haut d'un pont on peut y pêcher, pas y boire.
static func eau_a_boire(monde: Monde, bat: Batiments, pos: Vector3, etage: int, portee: float) -> bool:
	return monde.eau_proche(pos.x, pos.z, portee) and not (sur_plancher(bat, pos.x, pos.z, etage) and pos.y - monde.niveau(pos.x, pos.z) > 1.2)


## Nage-t-on ici ? L'eau est assez profonde, et il n'y a pas de pont entre elle et nous. Le serveur et le client posent la même question.
static func nage(monde: Monde, bat: Batiments, x: float, z: float, etage: int) -> bool:
	return etage == 0 and monde.profondeur_eau(x, z) > float(Donnees.chasse.nage.profondeur) and not sur_plancher(bat, x, z, etage)


## Position 3D en (x, z) : sur un plancher bâti s'il y en a un à cet étage, sinon sur le terrain.
static func _poser(monde: Monde, x: float, z: float, bat: Batiments, etage: int, mode := 0) -> Vector3:
	if mode == 2:
		return Vector3(x, monde.niveau(x, z) - 0.1, z)
	if bat:
		var h := bat.hauteur(x, z, etage)
		if not is_nan(h):
			return Vector3(x, h, z)
	if mode == 1 and etage == 0 and monde.profondeur_eau(x, z) > float(Donnees.chasse.nage.profondeur):
		return Vector3(x, monde.niveau(x, z) - float(Donnees.chasse.nage.immersion), z)      # on flotte
	return monde.position_3d(x, z)


static func _bloque(monde: Monde, d: Dictionary, pos: Vector3, cible: Vector2, bat: Batiments = null, etage := 0, mode := 0) -> bool:
	if mode == 2:
		return monde.profondeur_eau(cible.x, cible.y) < float(Donnees.chasse.barque.profondeur_min)
	if bat:
		if bat.bloque(pos, cible, etage):
			return true
		var e2 := bat.etage_apres(Vector2(pos.x, pos.z), cible, etage)
		if e2 > 0 or not is_nan(bat.hauteur(cible.x, cible.y, e2)):
			return false        # sur un plancher ou une rampe : ni eau ni pente (une marche de seuil passe)
	if mode == 0 and monde.profondeur_eau(cible.x, cible.y) > float(d.profondeur_max):
		return true
	var dist := Vector2(pos.x, pos.z).distance_to(cible)
	if dist < 0.0001:
		return false
	var montee := monde.hauteur(cible.x, cible.y) - pos.y
	return montee > 0.0 and rad_to_deg(atan(montee / dist)) > float(d.pente_max_degres)


## Heure du jour (0-24) : le monde démarre à 8 h.
static func heure(temps: float, duree_jour: float) -> float:
	return fmod(8.0 + temps / duree_jour * 24.0, 24.0)


static func jour(temps: float, duree_jour: float) -> int:
	return int((temps / duree_jour * 24.0 + 8.0) / 24.0) + 1


## Peut-on poser ce bâtiment ici ? Renvoie "" si oui, sinon la raison (affichée au joueur).
## Utilisé par le client (aperçu vert/rouge) ET par le serveur (qui tranche).
## `structures` : liste de dictionnaires {type, x, z} ; `ressource_presente` : Callable(id) -> bool.
static func refus_pose(monde: Monde, structures: Array, ressource_presente: Callable, pos_joueur: Vector3,
		type_recette: String, x: float, z: float, cad: Cadastre = null, cle := "") -> String:
	var rec: Dictionary = Donnees.recettes.get(type_recette, {})
	if not rec.has("place"):
		return "Ceci ne se construit pas."
	var r: float = float(rec.get("emprise", 1.5))
	var V: Dictionary = Donnees.regles.village
	if Vector2(pos_joueur.x, pos_joueur.z).distance_to(Vector2(x, z)) > float(V.distance_pose_max):
		return "Trop loin de toi."
	if rec.place == "cheminee":
		return Atres.refus_pose(structures, cle, Vector2(x, z))
	if Donnees.charges.get("vehicules", {}).has(rec.place):
		if Donnees.charges.vehicules[rec.place].get("eau", false):
			return "" if monde.profondeur_eau(x, z) > 0.45 else "Une barque se met à l'eau : tourne-toi vers une eau assez profonde."
		# une brouette ou une charrette se monte partout où elle tient, en ville aussi
		if monde.profondeur_eau(x, z) > -0.1:
			return "Le sol est trop humide ici."
		for s in structures:
			if (Batiments.distance(s, x, z) if Batiments.est_batiment(s) else Vector2(x, z).distance_to(Vector2(float(s.x), float(s.z))) - 0.8) < r:
				return "Il y a déjà quelque chose ici."
		return ""
	# un poste de travail se pose aussi dans un de ses bâtiments (au rez-de-chaussée), en ville comme ailleurs
	if rec.place in POSTES_INTERIEUR and cle != "":
		for s in structures:
			if s.get("type", "") == "batiment" and Batiments.distance(s, x, z) <= 0.01:
				if Cadastre.maitre_etage(s, 0) != cle:
					return "Ce bâtiment n'est pas à toi."
				if Batiments.sur_passage(s, x, z):
					return "Laisse le passage de l'escalier."
				if Atres.occupe(s, Vector2(x, z), 0, 0.5):
					return "La cheminée est là."
				for o in structures:
					if not Batiments.est_batiment(o) and Vector2(x, z).distance_to(Vector2(float(o.x), float(o.z))) < 1.1 and int(o.get("etage", 0)) == 0:
						return "Il y a déjà quelque chose ici."
				return ""
	if Vector2(x, z).distance_to(monde.point("village")) < float(V.rayon_construction_interdite) + r:
		return "Le village appartient à tous : construis en dehors."
	if not Donnees.capitale.is_empty() and Vector2(x, z).distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 4.0 + r:
		return "Trop près des remparts de la capitale."
	if cad:
		var ici := cad.en(Vector2(x, z))
		var libre: bool = rec.place in ["feu_de_camp", "abri", "collet", "cage_piege", "torche_pied"] and (ici.is_empty() or ici.proprio == "")
		var refus_p := "" if libre else cad.refus_batir(cle, [x - r, z - r, x + r, z + r])
		if refus_p != "":
			return refus_p
	var hmin := INF
	var hmax := -INF
	for i in 9:
		var p := Vector2(x, z) + (Vector2.ZERO if i == 0 else Vector2.from_angle(TAU * i / 8.0) * r)
		var h := monde.hauteur(p.x, p.y)
		hmin = minf(hmin, h)
		hmax = maxf(hmax, h)
		if monde.profondeur_eau(p.x, p.y) > -0.15:
			return "Le sol est trop humide ici."
	if hmax - hmin > 0.6 + r * 0.25:
		return "Le terrain est trop en pente."
	for s in structures:
		if Batiments.est_batiment(s):
			if Batiments.distance(s, x, z) < r + 0.3:
				return "Il y a déjà une construction ici."
			continue
		var rs: float = float(Donnees.recettes.get(s.type, {}).get("emprise", 1.5))
		if Vector2(x, z).distance_to(Vector2(float(s.x), float(s.z))) < r + rs + 0.4:
			return "Il y a déjà une construction ici."
	for res in monde.ressources:
		if absf(float(res[2]) - x) < r + 1.0 and absf(float(res[3]) - z) < r + 1.0:
			if Vector2(x, z).distance_to(Vector2(res[2], res[3])) < r + 0.7 and ressource_presente.call(int(res[0])):
				return "Dégage d'abord le terrain (arbre, rocher ou buisson)."
	return ""


const POSTES_INTERIEUR := ["etabli", "billot", "metier_tisser", "torche_pied", "lanterne", "brasero", "four_pain", "fourneau", "charbonniere", "bas_fourneau", "forge"]
const BATIMENTS_HABITES := ["cabane", "abri", "atelier"]


## Peut-on poser un meuble ici ? (palier 2) Il se pose dans (ou tout contre) un de SES bâtiments : cabane, abri, atelier.
## Partagé par le client (aperçu) et le serveur (qui tranche).
static func refus_meuble(_monde: Monde, structures: Array, pos_joueur: Vector3, cle: String, x: float, z: float, type := "", etage := 0, cad: Cadastre = null) -> String:
	if Vector2(pos_joueur.x, pos_joueur.z).distance_to(Vector2(x, z)) > float(Donnees.regles.village.distance_pose_max):
		return "Trop loin de toi."
	if type == "boite_aux_lettres" and etage > 0:
		return "Une boîte aux lettres se pose dehors, devant ta porte."
	if type == "boite_aux_lettres":
		# devant sa maison : dehors, à quelques pas d'un de ses bâtiments
		var pres := false
		for s in structures:
			if s.get("proprio", "") != cle:
				continue
			if s.get("type", "") == "batiment":
				var d_b := Batiments.distance(s, x, z)
				if d_b <= 0.01:
					return "Une boîte aux lettres se pose dehors, devant ta porte."
				if d_b <= float(Donnees.courrier.reglages.distance_boite_max):
					pres = true
			elif s.get("type", "") in BATIMENTS_HABITES and Vector2(x, z).distance_to(Vector2(float(s.x), float(s.z))) <= float(Donnees.courrier.reglages.distance_boite_max) + 2.0:
				pres = true
			if s.get("type", "") == "boite_aux_lettres" and not s.get("fixe", false):
				return "Tu as déjà une boîte aux lettres."
		return "" if pres else "Une boîte aux lettres se pose devant une de tes maisons (à quelques pas)."
	var dedans := false
	for s in structures:
		var d := Vector2(x, z).distance_to(Vector2(float(s.x), float(s.z)))
		if s.type in BATIMENTS_HABITES and s.get("proprio", "") == cle and d <= float(Donnees.recettes[s.type].get("emprise", 2.0)) + 1.0:
			dedans = true
		if s.get("type", "") == "batiment" and Batiments.distance(s, x, z) <= 0.01:
			if Atres.occupe(s, Vector2(x, z), etage, 0.3):
				return "La cheminée est là."
			dedans = Cadastre.maitre_etage(s, etage) == cle or (cad != null and Cadastre.droit(cad.en(Vector2(x, z)), cle, "habiter")) or dedans
		if (s.has("objet") or s.has("ex")) and int(s.get("etage", 0)) == etage:
			if s.get("mur", false) or (type == "tapis") != (s.get("type", "") == "tapis"):
				continue                       # un tapis va sous les meubles ; ce qui est au mur ne gêne pas
			if d < 0.8:
				return "Il y a déjà un meuble ici."
	if not dedans and etage == 0 and Donnees.meubles.types.get(type, {}).get("dehors", false) and cad != null and Cadastre.droit(cad.en(Vector2(x, z)), cle, "habiter"):
		dedans = true                      # un banc, une jardinière : aussi dehors, chez soi
	if not dedans:
		return "Un meuble se pose dans un de tes bâtiments (cabane, abri, atelier, ou un bâtiment terminé)."
	return ""
