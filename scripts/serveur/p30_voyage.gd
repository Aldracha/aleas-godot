class_name Voyage
extends RefCounted
## Passer d'une carte à l'autre. Chaque carte est une Simulation ; au bout d'un chemin (un « passage » posé dans le mode créatif), le
## voyageur quitte la sienne avec son sac, son état, les bêtes qui le suivent, sa monture, sa charrette, et entre dans la suivante.
## Reseau fait le lien entre les deux, et envoie la carte au joueur s'il ne l'a pas. Doc : docs/cartes.md

var sim: Simulation
var _partants := {}                    # joueur -> passage franchi


func _init(p_sim: Simulation) -> void:
	sim = p_sim


## Après chaque pas d'un joueur : a-t-il passé la ligne ?
func apres_pas(j: Dictionary, avant: Vector2) -> void:
	if Donnees.dessinee == null:
		return
	var p: Dictionary = Donnees.dessinee.franchi(avant, Vector2(j.pos.x, j.pos.z), int(j.get("etage", 0)))
	if not p.is_empty():
		_partants[int(j.id)] = p


## La touche E devant le panneau.
func prendre(j: Dictionary) -> String:
	var p: Dictionary = Donnees.dessinee.passage_pres(Vector2(j.pos.x, j.pos.z), 9.0, int(j.get("etage", 0))) if Donnees.dessinee else {}
	if p.is_empty():
		return "Aucun chemin ne part d'ici."
	_partants[int(j.id)] = p
	return ""


## À la fin du pas de simulation : les voyageurs s'en vont.
func partir() -> void:
	if _partants.is_empty():
		return
	var l := _partants
	_partants = {}
	for id in l:
		if sim.joueurs.has(id):
			_envoyer(sim.joueurs[id], l[id])


func _envoyer(j: Dictionary, p: Dictionary) -> void:
	var pourquoi := ""
	if str(p.vers) == "" or str(p.vers) == sim.carte or not Cartes.existe(str(p.vers)) or not sim.reseau.has_method("envoyer"):
		pourquoi = "Le chemin est coupé : il ne mène nulle part pour l'instant."
	elif sim.charge.bloque(j):
		pourquoi = "Tu es bien trop chargé pour prendre la route."
	elif j.has("barque"):
		pourquoi = "Il faut débarquer pour prendre ce chemin."
	if pourquoi != "":
		var o := Vector2(p.x, p.z)                       # deux pas en arrière, pour ne pas repasser la ligne sans cesse
		var q: Vector2 = Vector2(j.pos.x, j.pos.z) - p.u * ((Vector2(j.pos.x, j.pos.z) - o).dot(p.u) + 1.2)
		j.pos = Regles._poser(sim.monde, q.x, q.y, sim.batiments, int(j.get("etage", 0)))
		j.entrees.clear()
		sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, int(j.get("etage", 0))])
		if sim.temps - float(j.get("_chemin_t", -60.0)) > 6.0:
			j._chemin_t = sim.temps
			sim._message(j, pourquoi, "info")
		return
	var b := bagages(j)
	sim._memoriser(j)
	var sauve: Dictionary = sim._sauvegardes[j.cle]
	sauve.carte = str(p.vers)
	sauve.passage = [str(p.arr), sim.carte]                 # où arriver : ce passage-là, sinon celui qui mène d'où l'on vient
	sauve.etage = 0
	sim.journal.emit("voyage : %s part de %s vers %s" % [j.pseudo, sim.carte, p.vers])
	var compte := str(j.cle) if str(j.cle) != str(j.pseudo).to_lower() else ""
	sim.oublier_joueur(j)
	sim.reseau.envoyer(int(j.id), str(p.vers), [j.pseudo, j.skin, false, compte, {}], b)


# ================================================================ ce qui voyage avec lui
## Les bêtes qui le suivent et le véhicule qu'il pousse quittent cette carte.
func bagages(j: Dictionary) -> Dictionary:
	var B := {"betes": [], "monte": -1, "vehicule": {}}
	var V: Dictionary = sim.charge.vehicule(j)
	var monte := int(j.get("monte", 0))
	var suite: Array = sim.elevage.suiveurs(j) if not Donnees.elevage.is_empty() else []
	for b in suite:
		if int(b.id) == monte or b.pos.distance_to(j.pos) < 16.0:
			var f := {}
			for k in b.ferme:
				if not str(k).begins_with("_"):
					f[k] = b.ferme[k]
			if int(b.id) == monte:
				B.monte = B.betes.size()
			B.betes.append(f)
	j.erase("monte")
	sim.elevage.deteler(j)
	for b in suite:
		if int(b.id) == monte or b.pos.distance_to(j.pos) < 16.0:
			sim.elevage.retirer(b)
	j.erase("tire")
	if not V.is_empty():
		V.erase("tireur")
		sim.retirer_structure(V)
		B.vehicule = V
	return B


## Et le retrouvent de l'autre côté.
func deballer(j: Dictionary, B: Dictionary) -> void:
	if B.is_empty():
		return
	var ici := Vector2(j.pos.x, j.pos.z)
	var monture := {}
	for k in (B.betes as Array).size():
		var f: Dictionary = B.betes[k]
		f.enclos = -1
		var b: Dictionary = sim.elevage.creer(str(f.espece), str(f.maitre), ici + (Vector2.ZERO if k == int(B.monte) else Vector2.from_angle(k * 2.1) * 1.8), f)
		b.pseudo = str(f.nom)
		b.ferme.suit = int(j.id)
		if k == int(B.monte):
			monture = b
	if not (B.vehicule as Dictionary).is_empty():
		var s: Dictionary = B.vehicule
		s.id = sim.prochaine_structure
		sim.prochaine_structure += 1
		s.x = ici.x
		s.z = ici.y
		sim.structures[int(s.id)] = s
		sim.maj_structure(s)
		sim.charge.prendre(j, s)
	if not monture.is_empty():
		sim.elevage.monter(j, int(monture.id))
