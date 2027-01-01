class_name Portes
extends RefCounted
## Portes, serrures, clés et enseignes (lot 2 du 29/12). Chaque porte d'un bâtiment est ouverte ou fermée ; fermée, elle
## arrête les joueurs et les bêtes. Une serrure se pose sur une porte ; ses clés sont des objets, qui portent le même numéro :
## qui a la clé entre, qui la perd reste dehors. État : s.portes = {"i_j_c_n": {o: ouverte, s: numéro de serrure, v: verrouillée}}.
## Règle de passage : Batiments.bloque. Données : donnees/p18_portes.json. Doc : docs/portes.md. Tests : tests/test_portes.gd

const SERRURE := "Item_Serrure"
const CLE := "Item_Cle"

var sim: Simulation


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.portes_


static func R() -> Dictionary:
	return Donnees.portes_.reglages


static func nom_porte(m: Dictionary) -> String:
	return "%d_%d_%d_%d" % [int(m.i), int(m.j), int(m.get("c", 0)), int(m.n)]


static func est_porte(m: Dictionary) -> bool:
	return str(m.t).ends_with("_porte") and Batiments.bati(m)


static func etat(s: Dictionary, m: Dictionary) -> Dictionary:
	return s.get("portes", {}).get(nom_porte(m), {})


## La clé d'une serrure, si elle est sur lui (sac ou coffre porté).
static func a_la_cle(inventaire: Dictionary, numero: int) -> bool:
	return numero > 0 and Inventaire.exemplaires(inventaire, CLE).any(func(e): return int(e.get("num", 0)) == numero)


## Les serrures du rez-de-chaussée, sans doublon.
static func numeros(s: Dictionary) -> Array:
	var r := []
	for k in s.get("portes", {}):
		var n := int(s.portes[k].get("s", 0))
		if n > 0 and not n in r:
			r.append(n)
	return r


# ================================================================ ouvrir, fermer
func _porte(j: Dictionary, id: int, k: int) -> Array:
	var s: Dictionary = sim.structures.get(id, {})
	if s.is_empty() or not Batiments.est_batiment(s) or k < 0 or k >= s.modules.size() or not est_porte(s.modules[k]):
		return []
	var m: Dictionary = s.modules[k]
	if int(m.n) != int(j.get("etage", 0)) or Batiments.position_module(s, m).distance_to(Vector2(j.pos.x, j.pos.z)) > float(R().portee):
		return []
	return [s, m]


func basculer(j: Dictionary, id: int, k: int) -> String:
	var x := _porte(j, id, k)
	if x.is_empty():
		return "C'est trop loin."
	var e := _ecrire(x[0], x[1])
	if e.get("o", false):
		if _encombree(x[0], x[1]):
			return "Quelqu'un est dans l'embrasure."
		e.erase("o")
	else:
		if e.get("v", false):
			if not a_la_cle(j.inventaire, int(e.s)):
				return "La porte est fermée à clé."
			sim.crochetage.remarquer(j, e)
			e.erase("v")
		e.o = true
		e.t = sim.temps
	_annoncer(x[0], x[1])
	return ""


func _ecrire(s: Dictionary, m: Dictionary) -> Dictionary:
	if not s.has("portes"):
		s.portes = {}
	var c := nom_porte(m)
	if not s.portes.has(c):
		s.portes[c] = {}
	return s.portes[c]


func _encombree(s: Dictionary, m: Dictionary) -> bool:
	var p := Batiments.position_module(s, m)
	return sim.joueurs.values().any(func(q): return int(q.get("etage", 0)) == int(m.n) and Vector2(q.pos.x, q.pos.z).distance_to(p) < 0.55)


## Un petit message suffit : renvoyer tout le bâtiment ferait refaire ses murs à chaque battement de porte.
func _annoncer(s: Dictionary, m: Dictionary) -> void:
	var c := nom_porte(m)
	sim._diffuser_tous({"t": "porte", "id": int(s.id), "c": c, "e": s.portes.get(c, {}).duplicate()})


# ================================================================ serrures et clés
## Numérote les serrures neuves et taille leurs deux clés (appelé dès qu'une serrure est créée).
func graver(d: Dictionary) -> void:
	for e in Inventaire.exemplaires(d).duplicate():
		if Serrures.de_l_objet(str(e.o)) > 0 and not e.has("num"):
			e.num = int(e.u)
			_tailler(d, int(e.num), 2)


func _tailler(d: Dictionary, numero: int, n: int, de := "") -> void:
	for i in n:
		var c := Inventaire.nouvel(sim.prochain_uid, CLE)
		sim.prochain_uid += 1
		c.num = numero
		if de != "":
			c.de = de
		sim.ajouter_exemplaire(d, c)


func _maitre(j: Dictionary, s: Dictionary, m: Dictionary) -> bool:
	return Cadastre.maitre_etage(s, int(m.n)) == j.cle or s.get("proprio", "") == j.cle


## Les sortes de serrures qu'il a dans son sac (1 : bois, 2 : ferrée…).
static func serrures_du_sac(inventaire: Dictionary) -> Array:
	var r := []
	for e in Inventaire.exemplaires(inventaire):
		var n := Serrures.de_l_objet(str(e.o))
		if n > 0 and not n in r:
			r.append(n)
	r.sort()
	return r


func poser_serrure(j: Dictionary, id: int, k: int, sorte := 1) -> String:
	var x := _porte(j, id, k)
	if x.is_empty():
		return "Approche-toi de la porte."
	if not _maitre(j, x[0], x[1]):
		return "Ce n'est pas chez toi."
	var l := Inventaire.exemplaires(j.inventaire).filter(func(e): return sorte > 0 and Serrures.de_l_objet(str(e.o)) == sorte)
	if l.is_empty():
		return "Il te faut une serrure (à l'établi : 2 planches et 1 corde)."
	var neuve: Dictionary = l[0]
	sim.retirer_exemplaire(j.inventaire, int(neuve.u))
	var e := _ecrire(x[0], x[1])
	e.s = int(neuve.num)
	e.n = sorte
	e.erase("v")
	e.erase("r")
	for c in Inventaire.exemplaires(j.inventaire, CLE):
		if int(c.get("num", 0)) == int(e.s):
			c.de = str(x[0].nom)
	sim.montrer_geste(j, "marteau")
	_annoncer(x[0], x[1])
	sim._message(j, Serrures.niveau(sorte).nom + " n° %d posée. Les anciennes clés de cette porte n'ouvrent plus." % int(e.s), "info")
	return ""


func verrouiller(j: Dictionary, id: int, k: int, oui: bool) -> String:
	var x := _porte(j, id, k)
	if x.is_empty():
		return "Approche-toi de la porte."
	var e := _ecrire(x[0], x[1])
	if int(e.get("s", 0)) == 0:
		return "Cette porte n'a pas de serrure."
	if not a_la_cle(j.inventaire, int(e.s)):
		return "Tu n'as pas la clé n° %d." % int(e.s)
	if oui and _encombree(x[0], x[1]):
		return "Quelqu'un est dans l'embrasure."
	if oui:
		sim.crochetage.remarquer(j, e)
		e.v = true
		e.erase("o")
	else:
		sim.crochetage.remarquer(j, e)
		e.erase("v")
	_annoncer(x[0], x[1])
	sim._message(j, "Tu %s la porte à clé." % ("fermes" if oui else "déverrouilles"), "info")
	return ""


## Un double, taillé à l'établi, à partir d'une clé qu'on a.
func doubler(j: Dictionary, uid: int) -> String:
	var c := Inventaire.trouver(j.inventaire, uid)
	if c.is_empty() or c.o != CLE:
		return "Tu n'as pas cette clé."
	if not sim.artisanat.poste_proche(j.pos, "etabli"):
		return "Il te faut un établi."
	if int(j.inventaire.get("Item_Res_Bois", 0)) < 1:
		return "Il te faut 1 bois."
	sim.retirer_de(j.inventaire, "Item_Res_Bois", 1)
	_tailler(j.inventaire, int(c.num), 1, str(c.get("de", "")))
	sim.montrer_geste(j, "taille_pierre")
	sim._message(j, "Un double de la clé n° %d." % int(c.num), "info")
	return ""


## Maison achetée, louée ou reprise : une serrure neuve sur chaque porte de la rue, la même clé pour toutes.
func neuves(s: Dictionary, cle: String) -> void:
	var numero := sim.prochain_uid
	sim.prochain_uid += 1
	var n := 0
	for m in s.modules:
		if est_porte(m) and int(m.n) == 0:
			var e := _ecrire(s, m)
			e.s = numero
			e.erase("n")
			e.erase("v")
			n += 1
			_annoncer(s, m)
	if n > 0:
		donner_cles(s, cle, 2, [numero])


## Des clés pour quelqu'un, présent ou non (absent : en consigne, chez le prévôt).
func donner_cles(s: Dictionary, cle: String, combien: int, lesquelles := []) -> void:
	var j := sim.joueur_par_cle(cle)
	var d: Dictionary
	if j.is_empty():
		if not sim.prevot.consignes.has(cle):
			sim.prevot.consignes[cle] = {}
		d = sim.prevot.consignes[cle]
	else:
		d = j.inventaire
	for numero in (lesquelles if not lesquelles.is_empty() else numeros(s)):
		_tailler(d, int(numero), combien, str(s.nom))
		if not j.is_empty():
			sim._message(j, "On te remet %d clé%s de « %s » (n° %d)." % [combien, "s" if combien > 1 else "", s.nom, int(numero)], "info")


## Anciennes parties : une porte « fermée à clé » par droit devient une vraie serrure, et chacun reçoit sa clé.
func convertir(s: Dictionary) -> void:
	if not s.get("ferme", {}).has("0"):
		return
	var etait: bool = s.ferme["0"]
	s.ferme.erase("0")
	if not etait or s.get("proprio", "") in ["", Cadastre.VILLE]:
		return
	neuves(s, s.proprio)
	for m in s.modules:
		if est_porte(m) and int(m.n) == 0:
			s.portes[nom_porte(m)].v = true
	for cle in s.get("entrants", []) + s.get("occupants", {}).values().map(func(o): return o.get("cle", "")):
		if str(cle) != "":
			donner_cles(s, str(cle), 1)


## Ce qu'on peut faire à la porte la plus proche : ajouté au menu du bâtiment (E).
func choix(j: Dictionary, s: Dictionary) -> Array:
	var mieux := -1
	var dmin := float(R().portee)
	for k in s.modules.size():
		if est_porte(s.modules[k]) and int(s.modules[k].n) == int(j.get("etage", 0)):
			var d := Batiments.position_module(s, s.modules[k]).distance_to(Vector2(j.pos.x, j.pos.z))
			if d < dmin:
				dmin = d
				mieux = k
	if mieux < 0:
		return []
	var m: Dictionary = s.modules[mieux]
	var e := etat(s, m)
	var r := []
	if int(e.get("s", 0)) > 0 and a_la_cle(j.inventaire, int(e.s)):
		r.append({"texte": "Déverrouiller la porte" if e.get("v", false) else "Fermer la porte à clé (n° %d)" % int(e.s), "type": "porte_verrou", "args": [int(s.id), mieux, not e.get("v", false)]})
	elif e.get("v", false) and not Crochetage.crochet(j.inventaire).is_empty():
		r.append({"texte": "Crocheter : %s" % Serrures.niveau(int(e.get("n", 1))).nom.to_lower(), "type": "crocheter", "args": ["porte", int(s.id), mieux]})
	if _maitre(j, s, m):
		var quoi := "Poser une serrure" if int(e.get("s", 0)) == 0 else "Changer la serrure (n° %d)" % int(e.s)
		var l := serrures_du_sac(j.inventaire)
		if l.is_empty():
			r.append({"texte": quoi, "type": "porte_serrure", "args": [int(s.id), mieux]})
		for n in l:
			r.append({"texte": "%s : %s" % [quoi, Serrures.niveau(n).nom.to_lower()], "type": "porte_serrure", "args": [int(s.id), mieux, n]})
	return r


# ================================================================ enseignes
func enseigne(j: Dictionary, id: int, texte: String, style: String, motif: String, couleur: String) -> String:
	var s: Dictionary = sim.structures.get(id, {})
	if s.is_empty() or s.get("type", "") != "batiment" or Batiments.distance(s, j.pos.x, j.pos.z) > 4.0:
		return "Approche-toi du bâtiment."
	if Cadastre.maitre_etage(s, 0) != j.cle and s.get("proprio", "") != j.cle:
		return "Ce n'est pas chez toi."
	var E: Dictionary = D().enseignes
	if not E.styles.has(style) or not E.motifs.has(motif) or not E.couleurs.has(couleur):
		return "Ce modèle d'enseigne n'existe pas."
	texte = texte.strip_edges().replace("\n", " ").left(int(R().enseigne_max))
	if texte == "" and motif == "":
		if s.has("enseigne"):
			s.erase("enseigne")
			sim.maj_structure(s)
			sim._message(j, "Tu décroches l'enseigne.", "info")
		return ""
	if not s.has("enseigne"):
		var c: Array = R().enseigne_cout
		if int(j.inventaire.get(c[0], 0)) < int(c[1]):
			return "Il te faut %d %s." % [int(c[1]), Donnees.nom_objet(c[0]).to_lower()]
		sim.retirer_de(j.inventaire, c[0], int(c[1]))
	s.enseigne = {"texte": texte, "style": style, "motif": motif, "couleur": couleur}
	sim.montrer_geste(j, "marteau")
	sim.maj_structure(s)
	sim._message(j, "L'enseigne est accrochée.", "info")
	return ""


# ================================================================ chaque seconde
## Les portes des bâtiments de la ville que personne ne referme.
func chaque_seconde() -> void:
	for s in sim.structures.values():
		if not s.has("portes") or not Capitale.est_ville(s) or not s.get("proprio", "") in ["", Cadastre.VILLE]:
			continue
		for m in s.modules:
			if est_porte(m) and etat(s, m).get("o", false) and sim.temps - float(etat(s, m).get("t", 0.0)) > float(R().ville_referme_s) and not _encombree(s, m):
				s.portes[nom_porte(m)].erase("o")
				_annoncer(s, m)
