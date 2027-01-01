class_name BaseTest
extends Node
## Outils communs aux tests côté serveur (sans réseau ni affichage) : simulation neuve avec un faux réseau,
## joueurs placés où l'on veut, vérifications « ok() » et bilan final. Les tests des paliers en héritent.

class FauxReseau:
	extends Node
	var recus := {}   # id -> [[methode, args]]
	func vers(id: int, methode: StringName, args: Array) -> void:
		if not recus.has(id):
			recus[id] = []
		recus[id].append([methode, args])
	func expulser(_id: int) -> void:
		pass
	func vider() -> void:
		recus.clear()
	func evenements(id: int, t: String) -> Array:
		return recus.get(id, []).filter(func(m): return m[0] == "s_evenement" and m[1][0].t == t).map(func(m): return m[1][0])
	func appels(id: int, methode: String) -> Array:
		return recus.get(id, []).filter(func(m): return m[0] == methode)
	## Le dernier dialogue reçu par ce joueur ({} s'il n'y en a pas).
	func dialogue(id: int) -> Dictionary:
		var d := evenements(id, "dialogue")
		return d.back() if not d.is_empty() else {}
	func messages(id: int) -> Array:
		return evenements(id, "message").map(func(e): return str(e.get("texte", "")))
	func refus(id: int) -> Array:
		return evenements(id, "refus").map(func(e): return e.texte)

var res: FauxReseau
var sim: Simulation
var m: Monde
var R: Dictionary
var resultats := []
var groupe := ""
var nom_test := "TEST"
var parcelles_obligatoires := false


var carte := "vallee"           # la plupart des tests connaissent les lieux de l'ancienne carte


func preparer() -> void:
	if Donnees.carte != carte:
		Donnees.charger_carte(carte)
	m = Donnees.monde
	R = Donnees.regles


func nouvelle_sim(sauvegarde := "") -> void:
	if sim:
		sim.queue_free()
	if res:
		res.queue_free()
	res = FauxReseau.new()
	add_child(res)
	sim = Simulation.new(res, sauvegarde)
	sim.set_process(false)
	sim.prevot.cad.obligatoire = parcelles_obligatoires     # la plupart des tests bâtissent où ils veulent
	add_child(sim)


func titre(t: String) -> void:
	groupe = t
	print("\n== ", t)


func ok(nom: String, condition: bool, detail: Variant = "") -> void:
	resultats.append([groupe + " / " + nom, condition])
	var d := str(detail)
	print(("  OK    " if condition else "  ÉCHEC ") + nom + ("" if d == "" else "  (" + d + ")"))


func bilan(t0: int) -> void:
	var ko := resultats.filter(func(r): return not r[1])
	print("\n%s %d/%d en %.1f s : %s" % [nom_test, resultats.size() - ko.size(), resultats.size(), (Time.get_ticks_msec() - t0) / 1000.0, "OK" if ko.is_empty() else "ÉCHEC"])
	for r in ko:
		print("   échec : ", r[0])
	get_tree().quit(0 if ko.is_empty() else 1)


func joueur(id: int, nom: String, ou: Vector2) -> Dictionary:
	sim.ajouter_joueur(id, nom, "voyageur")
	var j: Dictionary = sim.joueurs[id]
	placer(j, ou)
	return j


func placer(j: Dictionary, ou: Vector2) -> void:
	j.pos = m.position_3d(ou.x, ou.y)
	j.entrees.clear()
	sim.temps += 1.0


## Avance le temps de la simulation (en secondes), ticks compris.
func avancer(secondes: float) -> void:
	for i in int(secondes * 20):
		sim.tick()


func point_plat_sec(pres: Vector2) -> Vector2:
	for r in range(0, 80, 2):
		for k in 12:
			var p := pres + Vector2.from_angle(TAU * k / 12.0) * r
			if p.distance_to(Capitale.centre()) < float(Donnees.capitale.rayon) + 12.0:
				continue          # pas contre les remparts de la capitale
			if m.profondeur_eau(p.x, p.y) < -1.0 and absf(m.hauteur(p.x + 3, p.y) - m.hauteur(p.x, p.y)) < 0.2 \
					and absf(m.hauteur(p.x, p.y + 3) - m.hauteur(p.x, p.y)) < 0.2:
				return p
	return pres


func ressource(type: String, loin_du_village := true) -> Array:
	for r in m.ressources:
		if r[1] == type and sim.ressources[int(r[0])].repousse_a < 0.0:
			if not loin_du_village or Vector2(r[2], r[3]).distance_to(m.point("village")) > 80:
				return r
	return []


## Pose une structure directement (sans passer par la construction), pour préparer un test.
func poser(type: String, ou: Vector2, proprio: Dictionary) -> Dictionary:
	var s := {"id": sim.prochaine_structure, "type": type, "x": ou.x, "z": ou.y, "angle": 0.0, "par": proprio.pseudo, "proprio": proprio.cle}
	if type in ["reserve", "coffre"]:
		s.contenu = {}
	if type == "champ":
		sim.agriculture.preparer(s)
	sim.structures[s.id] = s
	sim.prochaine_structure += 1
	return s


## Point au bord de l'eau (pour boire / remplir un seau).
func point_eau() -> Vector2:
	for p in m.points_eau():
		for k in 16:
			var q: Vector2 = p + Vector2.from_angle(TAU * k / 16.0) * 2.5
			if m.profondeur_eau(q.x, q.y) < -0.1 and m.eau_proche(q.x, q.y, float(R.actions.portee_eau) - 0.5):
				return q
	return Vector2.ZERO


## Fait passer la simulation au matin suivant (6 h) : nouveau jour du village.
func matin_suivant() -> void:
	var D: float = float(R.duree_jour)
	var jour := Regles.jour(sim.temps, D)
	# 6 h du jour suivant : temps tel que heure = 6 (le monde démarre à 8 h)
	sim.temps = (jour * 24.0 - 8.0 + 6.05) / 24.0 * D
	sim.village.chaque_seconde()
