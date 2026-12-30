class_name Elevage
extends RefCounted
## Élevage (lot 7). Données : donnees/p13_elevage.json (outils/generer_elevage.py). Doc : docs/elevage.md
## Une bête de ferme est un PNJ (dans sim.joueurs) avec « ferme » : {espece, nom, sexe, maitre (clé), enclos (id de
## structure, −1 : aucun), x, z (là où on l'a laissée), faim (0-100), age (jours), prod (jours depuis le produit),
## gestation, affection, suit (id du joueur ou 0)}. Elles sont sauvegardées. Rien ne meurt de faim : une bête mal
## nourrie ne produit plus et ne se reproduit plus (le serveur tourne jour et nuit, on ne la perd pas en dormant).

var sim: Simulation
var E: Dictionary
var _prochain_id := 0
var _dernier_jour := -1


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	E = Donnees.elevage
	if not E.is_empty():
		_prochain_id = int(E.reglages.id_premier)


func R() -> Dictionary:
	return E.reglages


func def(b: Dictionary) -> Dictionary:
	return E.especes[b.espece]


# ================================================================ naissance, arrivée, départ
func creer(espece: String, maitre: String, ou: Vector2, f := {}) -> Dictionary:
	var id := _prochain_id
	_prochain_id += 1
	var D: Dictionary = E.especes[espece]
	var b := {"espece": espece, "nom": E.noms[randi() % E.noms.size()], "sexe": "f" if randf() < 0.5 else "m", "maitre": maitre, "enclos": -1, "x": ou.x, "z": ou.y,
		"faim": 80.0, "age": float(D.croissance), "prod": 0.0, "gestation": -1.0, "affection": 20.0, "suit": 0}
	if D.get("sterile", false):
		b.sexe = "m"
	var robes: Array = Donnees.animaux.get("robes", {}).get(espece, [])
	if not robes.is_empty():
		b.robe = str(robes.pick_random())                 # gardée toute sa vie
	b.merge(f, true)
	for k in ["enclos", "suit"]:
		b[k] = int(b[k])
	var j := sim.nouveau_personnage(id, b.nom, skin(b), true, "ferme_%d" % id, ou)
	j.ferme = b
	j.pnj = true
	j.vitesse_x = 1.0
	j.angle = randf() * TAU
	sim.joueurs[id] = j
	_annoncer(j)
	return j


## « bete_vache » adulte, « bete_vache~50 » veau : le client met le modèle à l'échelle. « bete_cheval~100~cheval_blanc » : sa robe.
func skin(b: Dictionary) -> String:
	var t: Array = R().jeune_taille
	var u := clampf(float(b.age) / float(def(b).croissance), 0.0, 1.0)
	var k := float(t[2] if u >= 1.0 else (t[1] if u >= 0.5 else t[0]))
	var robe := str(b.get("robe", ""))
	return "bete_%s" % b.espece + ("" if k >= 1.0 and robe == "" else "~%d" % roundi(minf(k, 1.0) * 100.0)) + ("" if robe == "" else "~" + robe)


func adulte(b: Dictionary) -> bool:
	return float(b.age) >= float(def(b).croissance)


func _annoncer(j: Dictionary) -> void:
	for autre in sim.joueurs.values():
		if autre.id != j.id and not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "arrivee", "id": j.id, "nom": j.pseudo, "skin": j.skin, "main": "", "pnj": true}])


func retirer(j: Dictionary) -> void:
	var p := cavalier(j)
	if not p.is_empty():
		descendre(p)
	for q in sim.joueurs.values():
		if int(q.get("attele", 0)) == int(j.id):
			q.erase("attele")
			_lier(q)
	sim.joueurs.erase(int(j.id))
	for autre in sim.joueurs.values():
		if not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(j.id)}])


func betes_de(cle: String) -> Array:
	return sim.joueurs.values().filter(func(j): return j.has("ferme") and j.ferme.maitre == cle)


func cavalier(b: Dictionary) -> Dictionary:
	for p in sim.joueurs.values():
		if int(p.get("monte", 0)) == int(b.id):
			return p
	return {}


# ================================================================ enclos
static func est_enclos(s: Dictionary) -> bool:
	return Donnees.elevage.get("enclos", {}).has(s.get("type", ""))


func occupants(id: int) -> Array:
	return sim.joueurs.values().filter(func(j): return j.has("ferme") and int(j.ferme.enclos) == id)


func places_libres(s: Dictionary) -> float:
	var t := float(E.enclos[s.type].places)
	for j in occupants(int(s.id)):
		t -= float(def(j.ferme).place)
	return t


func refus_enclos(s: Dictionary, espece: String) -> String:
	var D: Dictionary = E.especes[espece]
	if E.enclos[s.type].get("petits", false) and float(D.place) > 0.65:
		return "Un poulailler ne loge que les volailles et les lapins."
	if places_libres(s) + 0.01 < float(D.place):
		return "L'enclos est plein."
	return ""


func dialogue_enclos(j: Dictionary, s: Dictionary) -> void:
	var Z: Dictionary = E.enclos[s.type]
	var l := occupants(int(s.id))
	var lignes := ["%s de %s : %s, il reste %s place(s)." % [Z.nom, s.par, "vide" if l.is_empty() else "%d bête(s)" % l.size(), str(snappedf(places_libres(s), 0.1)).replace(".", ",")]]
	var choix := []
	if s.proprio == j.cle:
		var faim: Array = l.filter(func(b): return float(b.ferme.faim) < 40.0).map(func(b): return b.pseudo)
		if not faim.is_empty():
			lignes.append("Ont faim : %s. Remplis la mangeoire." % ", ".join(faim))
		choix.append({"texte": "Mangeoire (%d kg)" % ceili(Charge.poids(s.contenu)), "type": "ouvrir_reserve", "args": [int(s.id)]})
		for b in sim.joueurs.values():
			if b.has("ferme") and int(b.ferme.suit) == int(j.id):
				choix.append({"texte": "Y mettre %s" % b.pseudo, "type": "elv_enclos", "args": [int(b.id), int(s.id)]})
		if l.is_empty() and Inventaire.objets(s.contenu).is_empty():
			choix.append({"texte": "Démonter (matériaux rendus)", "type": "elv_demonter", "args": [int(s.id)]})
	sim._dialogue(j, str(Z.nom), lignes, choix)


# ================================================================ l'éleveuse
func parler(j: Dictionary) -> void:
	var lignes := ["Des bêtes saines, élevées au bon foin ! Il te faut un enclos pour les loger, sauf pour les chiens et les chats."]
	var choix := []
	choix.append({"texte": "Voir les bêtes à vendre", "type": "elv_ouvrir", "args": []})
	for b in betes_de(j.cle):
		if int(b.ferme.suit) == int(j.id):
			choix.append({"texte": "Vendre %s (%s)" % [b.pseudo, Donnees.monnaie(prix_rachat(b.ferme))], "type": "elv_vendre", "args": [int(b.id)]})
	sim._dialogue(j, str(E.eleveuse.nom), lignes, choix)


func chez_l_eleveuse(j: Dictionary) -> bool:
	return Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(E.eleveuse.x), float(E.eleveuse.z))) < 6.0


func prix_rachat(b: Dictionary) -> int:
	var u := clampf(float(b.age) / float(def(b).croissance), 0.4, 1.0)
	return maxi(1, roundi(float(def(b).prix) * float(R().rachat) * u * (0.7 + 0.3 * float(b.faim) / 100.0)))


func ouvrir(j: Dictionary) -> String:
	if not chez_l_eleveuse(j):
		return "Va voir l'éleveuse."
	sim.reseau.vers(j.id, "s_evenement", [{"t": "eleveuse"}])
	return ""


func acheter(j: Dictionary, espece: String, sexe: String) -> String:
	if not chez_l_eleveuse(j) or not E.especes.has(espece):
		return "Va voir l'éleveuse."
	var D: Dictionary = E.especes[espece]
	if betes_de(j.cle).size() >= int(R().max_par_joueur):
		return "Tu as déjà %d bêtes : c'est bien assez." % int(R().max_par_joueur)
	if suiveurs(j).size() >= int(R().suit_max):
		return "Trois bêtes à la fois : mène d'abord celles-ci à leur enclos."
	if int(j.bourse) < int(D.prix):
		return "Il te faut %s." % Donnees.monnaie(int(D.prix))
	j.bourse -= int(D.prix)
	var b := creer(espece, j.cle, Vector2(j.pos.x + 1.2, j.pos.z), {"sexe": "m" if D.get("sterile", false) else ("f" if sexe == "f" else "m"), "suit": int(j.id)})
	sim._message(j, "%s est à toi. Elle te suit : mène-la à ton enclos (E sur l'enclos)." % b.pseudo if b.ferme.sexe == "f" else "%s est à toi. Il te suit : mène-le à ton enclos (E sur l'enclos)." % b.pseudo, "info")
	sim.pratiquer(j, "commercer")
	return ""


func vendre(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty() or not chez_l_eleveuse(j):
		return "Mène-la à l'éleveuse."
	var p := prix_rachat(b.ferme)
	j.bourse += p
	sim._message(j, "L'éleveuse te reprend %s pour %s." % [b.pseudo, Donnees.monnaie(p)], "info")
	retirer(b)
	return ""


func suiveurs(j: Dictionary) -> Array:
	return sim.joueurs.values().filter(func(b): return b.has("ferme") and int(b.ferme.suit) == int(j.id))


func _mienne(j: Dictionary, id: int) -> Dictionary:
	var b: Dictionary = sim.joueurs.get(id, {})
	if b.is_empty() or not b.has("ferme") or b.ferme.maitre != j.cle or b.pos.distance_to(j.pos) > float(R().portee) + 4.0:
		return {}
	return b


# ================================================================ s'occuper d'une bête
func dialogue(j: Dictionary, b: Dictionary) -> void:
	var f: Dictionary = b.ferme
	var D := def(f)
	var fem: bool = f.sexe == "f"
	var lignes := ["%s, %s%s, %d jour(s)." % [b.pseudo, D.nom.to_lower(), " (%s)" % ("femelle" if fem else "mâle") if not D.get("sterile", false) else "", int(f.age)]]
	var choix := []
	if f.maitre != j.cle:
		lignes[0] += " Bête de %s." % sim.prevot.nom_de(f.maitre)
		return sim._dialogue(j, b.pseudo, lignes, choix)
	var etat := []
	etat.append("bien nourri%s" % ("e" if fem else "") if float(f.faim) > 60.0 else ("a un peu faim" if float(f.faim) > 25.0 else "affamé%s : rien ne vient tant qu'on ne nourrit pas" % ("e" if fem else "")))
	if not adulte(f):
		etat.append("encore jeune (adulte dans %d jours)" % ceili(float(D.croissance) - float(f.age)))
	if float(f.gestation) >= 0.0:
		etat.append("attend des petits (%d jours)" % ceili(float(D.gestation) - float(f.gestation)))
	lignes.append(("Elle : " if fem else "Il : ") + ", ".join(etat) + ".")
	if pret(f):
		choix.append({"texte": "%s" % D.produit.verbe, "type": "elv_produit", "args": [int(b.id)]})
	choix.append({"texte": "Caresser", "type": "elv_caresser", "args": [int(b.id)]})
	for o in D.mange:
		if int(j.inventaire.get(o, 0)) > 0 and float(f.faim) < 90.0:
			choix.append({"texte": "Donner à manger : %s" % Donnees.nom_objet(o).to_lower(), "type": "elv_nourrir", "args": [int(b.id), o]})
			break
	if int(f.suit) == int(j.id):
		choix.append({"texte": "Laisser ici", "type": "elv_mener", "args": [int(b.id)]})
	else:
		choix.append({"texte": "Mener avec moi", "type": "elv_mener", "args": [int(b.id)]})
	if D.has("monture") and adulte(f):
		choix.append({"texte": "Monter en selle", "type": "elv_monter", "args": [int(b.id)]})
	choix.append({"texte": "Changer son nom…", "type": "elv_nommer_ui", "args": [int(b.id)]})
	if not D.get("compagnon", false):
		choix.append({"texte": "Abattre…", "type": "elv_abattre_ui", "args": [int(b.id)]})
	sim._dialogue(j, b.pseudo, lignes, choix)


func pret(f: Dictionary) -> bool:
	var D := def(f)
	return D.has("produit") and adulte(f) and float(f.prod) >= float(D.produit.jours) and (f.sexe == "f" or not D.produit.get("femelle", false))


func produit(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty():
		return "Ce n'est pas ta bête."
	var f: Dictionary = b.ferme
	if not pret(f):
		return "Il n'y a rien à prendre pour l'instant."
	var P: Dictionary = def(f).produit
	if P.has("outil"):
		var o := sim.outil_disponible(j, P.outil)
		if o.is_empty():
			return "Il te faut : %s." % {"seau": "un seau", "couteau": "un couteau"}.get(P.outil, P.outil)
		sim.user(j, o)
	var n := int(P.n) + (1 if float(f.affection) > 60.0 and randf() < 0.5 else 0)
	f.prod = 0.0
	sim.donner_a(j.inventaire, P.objet, n)
	sim.montrer_geste(j, P.geste)
	_face(j, b)
	sim._gagner(j, "elevage")
	sim._message(j, "%s te donne %d %s." % [b.pseudo, n, Donnees.nom_objet(P.objet).to_lower()], "info")
	return ""


func _face(j: Dictionary, b: Dictionary) -> void:
	j.angle = atan2(b.pos.x - j.pos.x, b.pos.z - j.pos.z)


func caresser(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty():
		return "Elle se méfie de toi."
	if sim.temps > float(b.ferme.get("_caresse", -999.0)) + 60.0:
		b.ferme._caresse = sim.temps
		b.ferme.affection = minf(100.0, float(b.ferme.affection) + 6.0)
	sim.montrer_geste(j, "caresse")
	_face(j, b)
	return ""


func nourrir(j: Dictionary, id: int, o: String) -> String:
	var b := _mienne(j, id)
	if b.is_empty() or not o in def(b.ferme).mange or int(j.inventaire.get(o, 0)) < 1:
		return "Cela ne lui dit rien."
	sim.retirer_de(j.inventaire, o, 1)
	b.ferme.faim = minf(100.0, float(b.ferme.faim) + float(R().faim_par_jour))
	b.ferme.affection = minf(100.0, float(b.ferme.affection) + 2.0)
	sim.montrer_geste(j, "seme")
	return ""


func mener(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty():
		return "Ce n'est pas ta bête."
	var f: Dictionary = b.ferme
	if int(f.suit) == int(j.id):
		f.suit = 0
		f.x = b.pos.x
		f.z = b.pos.z
		f.enclos = -1
		for s in sim.structures.values():
			if est_enclos(s) and s.proprio == j.cle and Vector2(b.pos.x, b.pos.z).distance_to(Vector2(float(s.x), float(s.z))) < float(E.enclos[s.type].rayon) + 1.0 and refus_enclos(s, f.espece) == "":
				f.enclos = int(s.id)
		return ""
	if suiveurs(j).size() >= int(R().suit_max):
		return "Tu en mènes déjà trois."
	f.suit = int(j.id)
	f.enclos = -1
	return ""


func mettre_enclos(j: Dictionary, id: int, sid: int) -> String:
	var b := _mienne(j, id)
	var s: Dictionary = sim.structures.get(sid, {})
	if b.is_empty() or not est_enclos(s) or s.proprio != j.cle:
		return "Cet enclos n'est pas à toi."
	var e := refus_enclos(s, b.ferme.espece)
	if e != "":
		return e
	b.ferme.suit = 0
	b.ferme.enclos = sid
	b.ferme.x = float(s.x)
	b.ferme.z = float(s.z)
	b.pos = sim.monde.position_3d(float(s.x) + randf_range(-1, 1), float(s.z) + randf_range(-1, 1))
	sim._message(j, "%s est dans son enclos." % b.pseudo, "info")
	return ""


func nommer(j: Dictionary, id: int, nom: String) -> String:
	var b := _mienne(j, id)
	nom = sim._nettoyer_pseudo(nom)
	if b.is_empty() or nom.length() < 2:
		return "Ce nom ne va pas."
	b.pseudo = nom.left(16)
	b.ferme.nom = b.pseudo
	for autre in sim.joueurs.values():
		if not autre.robot and not autre.get("pnj", false):
			sim.reseau.vers(autre.id, "s_evenement", [{"t": "renomme", "id": int(b.id), "nom": b.pseudo}])
	return ""


func abattre(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty() or def(b.ferme).get("compagnon", false):
		return "Tu ne peux pas faire ça."
	var o := sim.outil_disponible(j, "couteau")
	if o.is_empty():
		return "Il te faut un couteau."
	sim.user(j, o)
	var u := clampf(float(b.ferme.age) / float(def(b.ferme).croissance), 0.3, 1.0) * (0.6 + 0.4 * float(b.ferme.faim) / 100.0)
	var gains := {}
	for k in def(b.ferme).viande:
		var n := maxi(1, roundi(float(def(b.ferme).viande[k]) * u))
		sim.donner_a(j.inventaire, k, n)
		gains[k] = n
	sim._gagner(j, "elevage")
	sim._message(j, "Tu abats %s. Tu récupères : %s." % [b.pseudo, sim._liste_objets(gains)], "info")
	retirer(b)
	return ""


func demonter(j: Dictionary, id: int) -> String:
	var s: Dictionary = sim.structures.get(id, {})
	if not est_enclos(s) or s.proprio != j.cle or not occupants(id).is_empty() or not Inventaire.objets(s.contenu).is_empty():
		return "Vide d'abord l'enclos."
	for o in Donnees.recettes[s.type].ingredients:
		sim.donner_a(j.inventaire, o, int(Donnees.recettes[s.type].ingredients[o]))
	sim.retirer_structure(s)
	return ""


# ================================================================ monter à cheval, atteler
func monter(j: Dictionary, id: int) -> String:
	var b := _mienne(j, id)
	if b.is_empty() or not def(b.ferme).has("monture") or not adulte(b.ferme):
		return "On ne monte pas cette bête."
	if j.has("monte") or j.has("tire") or int(j.get("etage", 0)) != 0 or sim.eau.dans_l_eau(j):
		return "Pas maintenant."
	if not cavalier(b).is_empty() or _attelee(b):
		return "Elle est déjà prise."
	if float(j.get("charge", 0.0)) > 60.0:
		return "Tu es trop chargé pour elle."
	j.monte = id
	j.assis = false
	j.emote = ""
	b.ferme.suit = int(j.id)
	b.ferme.enclos = -1
	j.pos = b.pos
	j.entrees.clear()
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, 0])
	_lier(j)
	return ""


func descendre(j: Dictionary) -> String:
	var b: Dictionary = sim.joueurs.get(int(j.get("monte", 0)), {})
	j.erase("monte")
	j.etat = "repos"
	if not b.is_empty():
		b.pos = j.pos
		b.ferme.suit = int(j.id)
		for a in [PI / 2.0, -PI / 2.0, PI]:
			var p := Vector2(j.pos.x, j.pos.z) + Vector2(sin(j.angle + a), cos(j.angle + a)) * 1.2
			if sim.monde.profondeur_eau(p.x, p.y) < 0.3 and sim.batiments.segment_libre(Vector2(j.pos.x, j.pos.z), p):
				j.pos = sim.monde.position_3d(p.x, p.y)
				break
	j.entrees.clear()
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, 0])
	_lier(j)
	return ""


func _attelee(b: Dictionary) -> bool:
	return sim.joueurs.values().any(func(p): return int(p.get("attele", 0)) == int(b.id))


## Une bête de trait qui te suit, pour la carriole (obligatoire) ou la charrette (elle soulage).
func bete_de_trait(j: Dictionary) -> Dictionary:
	for b in suiveurs(j):
		if def(b.ferme).has("trait") and adulte(b.ferme) and b.pos.distance_to(j.pos) < 7.0 and cavalier(b).is_empty() and not _attelee(b):
			return b
	return {}


func atteler(j: Dictionary, b: Dictionary) -> void:
	j.attele = int(b.id)
	_lier(j)


func deteler(j: Dictionary) -> void:
	if j.has("attele"):
		j.erase("attele")
		_lier(j)


## Qui monte quoi, qui mène quel attelage : les clients placent la bête sous le cavalier ou entre les brancards.
func _lier(j: Dictionary) -> void:
	sim._diffuser_tous({"t": "lien", "id": int(j.id), "monte": int(j.get("monte", 0)), "attele": int(j.get("attele", 0))})
	sim.charge.maj(j)


func liens() -> Array:
	var l := []
	for p in sim.joueurs.values():
		if p.has("monte") or p.has("attele"):
			l.append({"id": int(p.id), "monte": int(p.get("monte", 0)), "attele": int(p.get("attele", 0))})
	return l


func facteur_vitesse(j: Dictionary) -> float:
	var b: Dictionary = sim.joueurs.get(int(j.get("monte", 0)), {})
	if b.is_empty():
		return 1.0
	return float(def(b.ferme).monture.vitesse) * (0.75 if float(b.ferme.faim) < 15.0 else 1.0)


## Après chaque déplacement du joueur : la monture est sous lui.
func apres_pas(j: Dictionary) -> void:
	var b: Dictionary = sim.joueurs.get(int(j.monte), {})
	if b.is_empty():
		j.erase("monte")
		return
	if int(j.get("etage", 0)) != 0:
		descendre(j)
		return
	b.pos = j.pos
	b.angle = j.angle
	b.etat = j.etat if j.etat in ["marche", "course"] else "repos"
	j.etat = "monte"


# ================================================================ comportement
func penser(v: Dictionary) -> Dictionary:
	var f: Dictionary = v.ferme
	var ici := Vector2(v.pos.x, v.pos.z)
	var res := {"dir": Vector2.ZERO, "course": false}
	if not cavalier(v).is_empty() or _attelee_vite(v):
		return res
	var t: float = sim.temps
	if int(f.suit) != 0:
		var m: Dictionary = sim.joueurs.get(int(f.suit), {})
		if m.is_empty():
			f.suit = 0               # son maître est parti : elle attend là
			f.x = ici.x
			f.z = ici.y
			return res
		var d := Vector2(m.pos.x, m.pos.z) - ici
		var ecart := 1.8 + 0.9 * (int(v.id) % 3)
		if d.length() > 45.0 and int(m.get("etage", 0)) == 0:
			v.pos = m.pos            # perdue de vue : elle a retrouvé ta trace
		elif d.length() > ecart:
			var but := Capitale.etape_porte(ici, Vector2(m.pos.x, m.pos.z))
			res.dir = _eviter_eau(ici, (but - ici).normalized())
			res.course = d.length() > ecart + 3.0
			v.vitesse_x = 1.15
		return res
	if t > float(f.get("_flane", 0.0)):
		f._flane = t + randf_range(3.0, 12.0)
		var centre := Vector2(float(f.x), float(f.z))
		var rayon := 5.0
		var s: Dictionary = sim.structures.get(int(f.enclos), {})
		if not s.is_empty():
			centre = Vector2(float(s.x), float(s.z))
			rayon = float(E.enclos[s.type].rayon) * 0.8
		f._but = centre + Vector2.from_angle(randf() * TAU) * randf() * rayon if randf() < 0.45 else ici
	var b: Vector2 = f.get("_but", ici)
	if ici.distance_to(b) > 0.5:
		v.vitesse_x = 0.35
		res.dir = _eviter_eau(ici, (b - ici).normalized())
	return res


func _attelee_vite(v: Dictionary) -> bool:
	var m: Dictionary = sim.joueurs.get(int(v.ferme.suit), {})
	return not m.is_empty() and int(m.get("attele", 0)) == int(v.id)


func _eviter_eau(ici: Vector2, d: Vector2) -> Vector2:
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0]:
		var p := ici + d.rotated(a) * 1.5
		if sim.monde.profondeur_eau(p.x, p.y) < 0.6:
			return d.rotated(a)
	return Vector2.ZERO


# ================================================================ jours : nourriture, croissance, produits, naissances
func chaque_seconde() -> void:
	if E.is_empty():
		return
	var jour := Regles.jour(sim.temps, sim.R.duree_jour)
	if _dernier_jour < 0:
		_dernier_jour = jour
	while _dernier_jour < jour:
		_dernier_jour += 1
		nouveau_jour()
	# attelage : la bête marche entre les brancards ; chien et oie de garde
	for j in sim.joueurs.values():
		if j.has("attele") and sim.joueurs.has(int(j.attele)):
			var b: Dictionary = sim.joueurs[int(j.attele)]
			b.pos = sim.monde.position_3d(j.pos.x - sin(j.angle) * 1.9, j.pos.z - cos(j.angle) * 1.9)
			b.angle = j.angle
		if j.has("ferme") and def(j.ferme).get("garde", false):
			_garder(j)


func nouveau_jour() -> void:
	var hiver := sim.saison_actuelle() == "hiver"
	for v in sim.joueurs.values().duplicate():
		if not v.has("ferme"):
			continue
		var f: Dictionary = v.ferme
		var D := def(f)
		var s: Dictionary = sim.structures.get(int(f.enclos), {})
		var par := float(R().faim_par_jour)
		f.faim = maxf(0.0, float(f.faim) - par)
		if float(f.faim) <= 80.0 and not s.is_empty():
			for o in D.mange:
				if int(s.contenu.get(o, 0)) > 0:
					sim.retirer_de(s.contenu, o, 1)
					f.faim = minf(100.0, float(f.faim) + par * 1.6)
					break
		if D.get("pature", false) and not hiver:
			f.faim = minf(100.0, maxf(float(f.faim), 45.0) + par * 0.4)       # l'herbe suffit à la belle saison, sans plus
		if D.get("compagnon", false):
			f.faim = maxf(float(f.faim), 40.0)          # chiens et chats se débrouillent
		if float(f.faim) < 20.0:
			continue
		var avant := skin(f)
		f.age = float(f.age) + 1.0
		if skin(f) != avant:
			v.skin = skin(f)
			sim._diffuser_tous({"t": "depart", "id": int(v.id)})
			_annoncer(v)
		if adulte(f):
			f.prod = float(f.prod) + 1.0
		if float(f.gestation) >= 0.0:
			f.gestation = float(f.gestation) + 1.0
			if float(f.gestation) >= float(D.gestation):
				_mise_bas(v, D, s)
		elif f.sexe == "f" and adulte(f) and not D.get("sterile", false) and float(f.faim) > 50.0 and int(f.suit) == 0:
			var pere := sim.joueurs.values().any(func(p): return p.has("ferme") and p.ferme.espece == f.espece and p.ferme.sexe == "m" and adulte(p.ferme) \
				and p.ferme.maitre == f.maitre and p.pos.distance_to(v.pos) < 12.0)
			if pere and randf() < float(R().chance_naissance):
				f.gestation = 0.0


func _mise_bas(v: Dictionary, D: Dictionary, s: Dictionary) -> void:
	var f: Dictionary = v.ferme
	f.gestation = -1.0
	var n := 0
	for k in randi_range(1, int(D.portee)):
		if betes_de(f.maitre).size() >= int(R().max_par_joueur) or (not s.is_empty() and refus_enclos(s, f.espece) != ""):
			break
		creer(f.espece, f.maitre, Vector2(v.pos.x + randf_range(-0.8, 0.8), v.pos.z + randf_range(-0.8, 0.8)), {"age": 0.0, "enclos": f.enclos, "x": f.x, "z": f.z}.merged({"robe": f.robe} if f.has("robe") and randf() < 0.6 else {}))
		n += 1
	if n > 0:
		sim.prevot.prevenir(f.maitre, "%s a mis bas : %d petit(s) !" % [v.pseudo, n])


## Un chien ou une oie donne l'alerte : brigands, loups et inconnus la nuit.
func _garder(v: Dictionary) -> void:
	if sim.temps < float(v.ferme.get("_garde", 0.0)):
		return
	var ici: Vector3 = v.pos
	for p in sim.joueurs.values():
		var danger: bool = p.has("bandit") or (p.has("bete") and Donnees.faune.especes[p.bete.espece].get("comportement", "") == "hostile")
		if danger and p.pos.distance_to(ici) < float(R().rayon_garde):
			v.ferme._garde = sim.temps + float(R().repos_garde_s)
			sim._diffuser(ici, 25.0, {"t": "chat", "mode": "crier", "de": int(v.id), "nom": v.pseudo, "texte": "Ouaf ! Ouaf ouaf !" if v.ferme.espece == "chien" else "Honk ! Honk !"})
			sim.prevot.prevenir(v.ferme.maitre, "%s donne l'alerte : quelque chose rôde !" % v.pseudo)
			return


# ================================================================ actions venues du client
func action(j: Dictionary, type: String, a: Array) -> String:
	var I := TYPE_INT
	match type:
		"elv_ouvrir":
			return ouvrir(j)
		"elv_acheter":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING]):
				return acheter(j, a[0], a[1])
		"elv_examiner":
			if Simulation._args(a, [I]):
				var b: Dictionary = sim.joueurs.get(a[0], {})
				if b.is_empty() or not b.has("ferme") or b.pos.distance_to(j.pos) > float(R().portee) + 2.0:
					return "C'est trop loin."
				dialogue(j, b)
		"elv_descendre":
			return descendre(j) if j.has("monte") else ""
		"elv_nourrir":
			if Simulation._args(a, [I, TYPE_STRING]):
				return nourrir(j, a[0], a[1])
		"elv_nommer":
			if Simulation._args(a, [I, TYPE_STRING]):
				return nommer(j, a[0], a[1])
		"elv_enclos":
			if Simulation._args(a, [I, I]):
				return mettre_enclos(j, a[0], a[1])
		"elv_nommer_ui", "elv_abattre_ui":
			if Simulation._args(a, [I]):
				var b := _mienne(j, a[0])
				if not b.is_empty():
					sim.reseau.vers(j.id, "s_evenement", [{"t": "bete_ui", "quoi": type.substr(4).trim_suffix("_ui"), "id": a[0], "nom": b.pseudo}])
		"elv_vendre", "elv_produit", "elv_caresser", "elv_mener", "elv_monter", "elv_abattre", "elv_demonter":
			if Simulation._args(a, [I]):
				return call(type.substr(4), j, a[0])
	return ""


# ================================================================ sauvegarde
func exporter() -> Array:
	var l := []
	for v in sim.joueurs.values():
		if v.has("ferme"):
			var f := {}
			for k in v.ferme:
				if not str(k).begins_with("_"):
					f[k] = v.ferme[k]
			if int(f.suit) != 0:
				f.x = v.pos.x
				f.z = v.pos.z
			f.suit = 0
			l.append(f)
	return l


func importer(l: Array) -> void:
	for f in l:
		if E.especes.has(f.get("espece", "")):
			var s: Dictionary = sim.structures.get(int(f.get("enclos", -1)), {})
			var ou := Vector2(float(s.x), float(s.z)) if not s.is_empty() else Vector2(float(f.x), float(f.z))
			var j := creer(f.espece, f.maitre, ou + Vector2(randf_range(-1, 1), randf_range(-1, 1)), f)
			j.pseudo = str(f.nom)
