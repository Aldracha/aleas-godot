class_name Boites
extends RefCounted
## Boîtes aux lettres de la ville (lot 5 du 29/12) : chaque logement a la sienne, fixée au mur près de la porte de la rue.
## La première est celle du propriétaire de la maison ; chaque locataire d'étage a la sienne. Le nom suit les ventes et les
## baux tout seul ; le courrier de celui qui s'en va l'attend en poste restante. Les boîtes elles-mêmes ne sont pas
## sauvegardées (elles se déduisent des maisons), leurs lettres si. Doc : docs/courrier.md

const PREMIER := 2000000

var sim: Simulation
var gardees := {}                 # id -> lettres lues dans la sauvegarde


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func fixe(s: Dictionary) -> bool:
	return int(s.get("id", 0)) >= PREMIER and s.get("type", "") == "boite_aux_lettres"


func installer() -> void:
	if not Donnees.capitale.get("boites", false):
		return
	for s in sim.structures.values():
		if s.type == "batiment" and Capitale.est_ville(s):
			accorder(s, false)
	gardees = {}


## Une boîte par logement : on crée, on renomme ou on retire celles de ce bâtiment.
func accorder(b: Dictionary, prevenir := true) -> void:
	if not Donnees.capitale.get("boites", false) or not Capitale.est_ville(b) or b.type != "batiment" or b.plan in Donnees.parcelles.ville.publics_plans:
		return
	var rang := int(b.id) - int(Donnees.capitale.id_premier_batiment)
	var voulues := {0: [str(b.get("proprio", "")) if b.get("proprio", "") != Cadastre.VILLE else "", str(b.get("par", ""))]}
	for n in b.get("occupants", {}):
		var o: Dictionary = b.occupants[n]
		if str(o.get("cle", "")) != "":
			voulues[int(n) + 1] = [str(o.cle), str(o.nom)]
	var porte := _porte(b)
	if porte.is_empty():
		return
	for k in 6:
		var id := PREMIER + rang * 10 + k
		var s: Dictionary = sim.structures.get(id, {})
		if not voulues.has(k):
			if not s.is_empty():
				_vider(s)
				sim.retirer_structure(s)
			continue
		var cle: String = voulues[k][0]
		if s.is_empty():
			var ou: Vector2 = porte.ou + porte.t * (1.02 + 0.42 * voulues.keys().find(k)) + porte.n * 0.14
			s = {"id": id, "type": "boite_aux_lettres", "x": ou.x, "z": ou.y, "angle": atan2(porte.n.x, porte.n.y), "y": float(b.base_y), "bat_rue": int(b.id), "logis": k, "fixe": true,
				"proprio": cle, "par": voulues[k][1] if cle != "" else "", "courrier": gardees.get(str(id), [])}
			sim.structures[id] = s
			if prevenir:
				sim.maj_structure(s)
		elif s.proprio != cle:
			_vider(s)
			s.proprio = cle
			s.par = voulues[k][1] if cle != "" else ""
			sim.maj_structure(s)


## Les lettres du précédent occupant l'attendent chez l'intendant.
func _vider(s: Dictionary) -> void:
	if str(s.proprio) != "":
		for e in s.get("courrier", []):
			if not sim.courrier.poste_restante.has(s.proprio):
				sim.courrier.poste_restante[s.proprio] = []
			sim.courrier.poste_restante[s.proprio].append(e)
	s.courrier = []


## La porte de la rue : son milieu, la direction du mur (du côté le plus libre) et vers dehors.
func _porte(b: Dictionary) -> Dictionary:
	var c: float = float(Batiments.R().case)
	for m in b.modules:
		if int(m.n) != 0 or Batiments.def(m.t).get("ouverture", "") != "porte":
			continue
		var ou := Batiments.position_module(b, m)
		var n := (ou - Batiments.centre_case(b, int(m.i), int(m.j))).normalized()
		var t := Vector2(-n.y, n.x)
		# du côté où le mur continue sans vitrine ni fenêtre
		var mieux := t
		var note := -1
		for sg in [1.0, -1.0]:
			var q: Vector2 = ou + t * float(sg) * c
			var ici := 0
			for a in b.modules:
				if int(a.n) == 0 and int(a.get("c", -1)) == int(m.c) and Batiments.def(a.t).get("place", "") == "bord" and Batiments.position_module(b, a).distance_to(q) < 0.3:
					ici = 2 if str(Batiments.def(a.t).get("ouverture", "")) == "" and not str(a.t).ends_with("_fenetre") else 1
			if ici > note:
				note = ici
				mieux = t * sg
		return {"ou": ou, "t": mieux, "n": n}
	return {}


func exporter() -> Dictionary:
	var l := {}
	for s in sim.structures.values():
		if fixe(s) and not s.get("courrier", []).is_empty():
			l[str(int(s.id))] = s.courrier
	return l
