class_name Gardes
extends RefCounted
## Gardes de la capitale (nuit de Noël) : PNJ qui tiennent la porte, font la ronde sur le chemin de ronde et dans
## les rues. Ils chassent les bandits qui s'approchent de la ville (voir p8_faune.gd). Données : donnees/capitale.json

const ID_PREMIER_GARDE := 700

var sim: Simulation
var C: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	C = Donnees.capitale
	if C.is_empty():
		return
	for k in C.gardes.size():
		var g: Dictionary = C.gardes[k]
		var id: int = ID_PREMIER_GARDE + k
		var p := _depart(g)
		var skin := "garde_f" if k % 2 == 1 else "garde"
		sim.joueurs[id] = sim.nouveau_personnage(id, g.nom, skin, true, "garde_%d" % k, p)
		var j: Dictionary = sim.joueurs[id]
		j.pnj = true
		j.garde = {"poste": g.poste, "i": int(g.get("depart", 0)), "pause": 0.0, "replique": 0.0, "cible": -1}
		j.equipement = {}
		if g.poste == "ronde":
			j.etage = int(C.etage_ronde)
			j.pos.y = float(C.sommet)


func _depart(g: Dictionary) -> Vector2:
	match str(g.poste):
		"ronde":
			var r: Array = C.ronde[int(g.get("depart", 0)) % C.ronde.size()]
			return Vector2(float(r[0]), float(r[1]))
		"rues":
			var r2: Array = C.rues[int(g.get("depart", 0)) % C.rues.size()]
			return Vector2(float(r2[0]), float(r2[1]))
	return Vector2(float(g.x), float(g.z))


func gardes() -> Array:
	return sim.joueurs.values().filter(func(j): return j.has("garde"))


## Décision du garde pour ce tick : {dir, course, action?, chat?}.
func penser(v: Dictionary) -> Dictionary:
	var g: Dictionary = v.garde
	var res := {"dir": Vector2.ZERO, "course": false}
	var ici := Vector2(v.pos.x, v.pos.z)
	var t: float = sim.temps
	# un bandit près de la ville : les gardes au sol lui courent après (le combat est géré par la faune)
	if g.poste != "ronde":
		var b := sim.faune.bandit_proche(ici, 22.0)
		if not b.is_empty():
			g.cible = int(b.id)
			var pb := Vector2(b.pos.x, b.pos.z)
			if ici.distance_to(pb) > 1.6:
				res = sim.village._aller(v, res, pb, ici, 1.4)
				res.course = true
			else:
				sim.faune.frapper(v, b)
			if t > float(g.replique):
				g.replique = t + 8.0
				res.chat = ["crier", ["Halte, brigand !", "Au voleur !", "À moi la garde !"][randi() % 3]]
			return res
		g.cible = -1
		# un bruit de serrure : il va voir, et regarde autour de lui un moment (p31_crochetage.gd)
		if g.has("enquete"):
			if t > float(g.enquete.fin):
				g.erase("enquete")
				if randf() < 0.5:
					res.chat = ["dire", ["Rien. J'ai dû rêver.", "Un chat, sans doute.", "Mouais."][randi() % 3]]
			else:
				var la := Vector2(float(g.enquete.x), float(g.enquete.z))
				if ici.distance_to(la) > 2.2:
					return sim.village._aller(v, res, la, ici, 1.0)
				v.angle = float(v.angle) + 0.06
				return res
	match str(g.poste):
		"porte":
			var poste := Vector2(float(C.gardes[v.id - ID_PREMIER_GARDE].x), float(C.gardes[v.id - ID_PREMIER_GARDE].z))
			if ici.distance_to(poste) > 0.7:
				return sim.village._aller(v, res, poste, ici, 0.5)
			v.angle = deg_to_rad(float(C.gardes[v.id - ID_PREMIER_GARDE].get("angle", 0.0)))
			if t > float(g.replique):
				g.replique = t + randf_range(50.0, 120.0)
				res.chat = [["emote", "s'appuie sur sa lance."], ["emote", "scrute la route du gué."], ["dire", "Bienvenue à la capitale, voyageur."],
					["emote", "bâille discrètement."]][randi() % 4]
		"ronde":
			return _suivre(v, res, C.ronde, ici, t, 4.0)
		"rues":
			return _suivre(v, res, C.rues, ici, t, 2.5)
	return res


func _suivre(v: Dictionary, res: Dictionary, pts: Array, ici: Vector2, t: float, pause_max: float) -> Dictionary:
	var g: Dictionary = v.garde
	if t < float(g.pause):
		return res
	var cible := Vector2(float(pts[int(g.i)][0]), float(pts[int(g.i)][1]))
	if ici.distance_to(cible) < 0.7:
		g.i = (int(g.i) + 1) % pts.size()
		g.pause = t + randf_range(0.5, pause_max)
		if randf() < 0.15:
			res.chat = ["emote", ["regarde au loin.", "ajuste son casque.", "salue d'un signe de tête."][randi() % 3]]
		return res
	if int(v.etage) > 0:
		res.dir = (cible - ici).normalized()          # sur le chemin de ronde : en ligne droite, d'une tour à l'autre
		return res
	return sim.village._aller(v, res, cible, ici, 0.5)


func parler(j: Dictionary, v: Dictionary) -> void:
	var presente: bool = not j.connus.has(v.pseudo.to_lower())
	if presente:
		j.connus[v.pseudo.to_lower()] = true
		sim.reseau.vers(j.id, "s_evenement", [{"t": "identite", "id": v.id, "nom": v.pseudo}])
	var lignes := []
	if presente:
		lignes.append("%s, de la garde de la capitale." % v.pseudo)
	match str(v.garde.poste):
		"porte":
			lignes.append("La porte reste ouverte de jour comme de nuit, tant que la paix règne. Les brigands rôdent du côté des bois : ne t'y aventure pas sans arme.")
		"ronde":
			lignes.append("D'ici on voit jusqu'au gué. Les escaliers de pierre montent au chemin de ronde, côté ville.")
		_:
			lignes.append(["La taverne du Sanglier d'Or sert la meilleure bière de la vallée.",
				"Une lettre à envoyer ? Pose une boîte aux lettres devant chez toi, le relais passe chaque jour.",
				"Perdu ? La marchande vend des cartes de la ville et de la région."][randi() % 3])
	sim._dialogue(j, v.pseudo, lignes, [])
