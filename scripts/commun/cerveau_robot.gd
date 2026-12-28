class_name CerveauRobot
extends RefCounted
## Un « joueur » simulé : il boit, mange, récolte, construit un feu, se présente et parle.
## Sert à peupler le monde local (démo) et à charger le serveur pendant les tests.
## `vue` est soit la Simulation (robots côté serveur), soit l'état d'un client robot en réseau :
## les deux exposent vue_moi, vue_ressources_proches, vue_joueurs_proches, vue_points_eau, vue_structure_proche.

const REPLIQUES := [
	["dire", "Belle journée pour couper du bois."],
	["dire", "Quelqu'un a vu le Veilleur ce matin ?"],
	["emote", "s'essuie le front du revers de la manche."],
	["dire", "La rivière est plus haute qu'hier, non ?"],
	["emote", "fredonne un air ancien."],
	["dire", "Il nous faudra un vrai toit avant l'hiver."],
	["crier", "Ohé ! Il y a des baies par ici !"],
]


static func decider(vue, id: int, c: Dictionary, temps: float) -> Dictionary:
	var moi: Dictionary = vue.vue_moi(id)
	var pos: Vector3 = moi.pos
	var J: Dictionary = moi.jauges
	var inv: Dictionary = moi.inventaire
	var res := {"dir": Vector2.ZERO, "course": false}

	# politesse : répondre à une présentation, se présenter aux inconnus tout proches
	if c.has("repondre_a"):
		res.action = ["se_presenter", c.repondre_a]
		c.erase("repondre_a")
		return res
	if temps > c.get("prochaine_presentation", 0.0):
		for p in vue.vue_joueurs_proches(id, 5.0):
			if not p[2]:
				res.action = ["se_presenter", p[0]]
				c.prochaine_presentation = temps + 20.0
				return res
	if temps > c.get("prochaine_replique", randf_range(15, 60)):
		c.prochaine_replique = temps + randf_range(40, 120)
		res.chat = REPLIQUES[randi() % REPLIQUES.size()]

	# choix de l'objectif
	var faim_obj := _premier_aliment(inv)
	if J.soif < 45:
		c.but = "boire"
	elif J.faim < 45 and faim_obj >= 0:
		res.action = ["manger", faim_obj]
		return res
	elif J.faim < 45:
		c.but = "baies"
	elif J.energie < 12:
		c.but = "repos"
	elif c.get("but", "") in ["", "boire", "baies", "repos"]:
		c.but = ["bois", "pierre", "baies"][randi() % 3]

	if c.but == "repos":
		if not moi.get("assis", false):
			res.action = ["s_asseoir", 0]
		if J.energie > 60:
			c.but = ""
		return res

	# un seul feu par robot (avant le 28/12, ils en posaient un dès qu'il n'y en avait pas à 40 m : la vallée s'en couvrait)
	if c.but in ["bois", "pierre"] and inv.get("Item_Res_Bois", 0) >= 5 and inv.get("Item_Res_Pierre", 0) >= 4 \
			and not c.get("feu_fait", false) and vue.vue_structure_proche(pos, "feu_de_camp", 40.0) < 0:
		res.action = ["fabriquer", Donnees.recettes.keys().find("feu_de_camp")]
		c.feu_fait = true
		c.but = ""
		return res

	# cible
	var cible := Vector2.INF
	var cible_id := -1
	if c.but == "boire":
		var meilleur := 1e9
		for p in vue.vue_points_eau():
			var d: float = p.distance_squared_to(Vector2(pos.x, pos.z))
			if d < meilleur:
				meilleur = d
				cible = p
		if Vector2(pos.x, pos.z).distance_to(cible) < 2.0:
			res.action = ["boire", 0]
			if J.soif > 85:
				c.but = ""
			return res
	else:
		var types: Array = {"bois": ["pin", "chene"], "pierre": ["rocher"], "baies": ["buisson_baies"]}[c.but]
		var ignores: Dictionary = c.get("ignores", {})
		var proches: Array = vue.vue_ressources_proches(pos, types, 120.0).filter(
			func(r): return ignores.get(r[1], -1.0) < temps)
		if proches.is_empty():
			c.but = ""
		else:
			var choix: Array = []
			for r in proches:
				if r[1] == c.get("cible_id", -1):
					choix = r     # on garde la même cible tant qu'elle existe
					break
			if choix.is_empty():
				choix = proches[min(int(c.get("variante", id)) % 3, proches.size() - 1)]
			# cible inaccessible (de l'autre côté de la rivière, en haut d'une falaise) : on l'oublie un moment
			if choix[1] != c.get("cible_id", -1):
				c.cible_id = choix[1]
				c.cible_meilleure = choix[0]
				c.cible_depuis = temps
			elif choix[0] < c.cible_meilleure - 1.0:
				c.cible_meilleure = choix[0]
				c.cible_depuis = temps
			elif temps - c.cible_depuis > 4.0:
				ignores[choix[1]] = temps + 90.0
				c.ignores = ignores
				c.cible_id = -1
				return res
			cible = Vector2(choix[2], choix[3])
			cible_id = choix[1]
			if choix[0] < 2.6:
				res.action = ["recolter", cible_id]
				return res

	if cible == Vector2.INF:
		return res
	var ici := Vector2(pos.x, pos.z)
	var vise := _etape(ici, cible)
	var dir := (vise - ici).normalized()
	# coincé (pente, eau profonde) : on part de biais un moment
	if temps < c.get("contourner_jusqua", 0.0):
		dir = dir.rotated(c.contourner_angle)
	elif Vector2(pos.x, pos.z).distance_to(c.get("derniere_pos", Vector2.ZERO)) < 0.05 and c.get("bloque_depuis", 0.0) > 0.0 \
			and temps - c.bloque_depuis > 1.0:
		c.contourner_jusqua = temps + 2.0
		c.contourner_angle = [-1.2, 1.2][randi() % 2]
		c.variante = randi()
	if Vector2(pos.x, pos.z).distance_to(c.get("derniere_pos", Vector2.ZERO)) < 0.05:
		if c.get("bloque_depuis", 0.0) <= 0.0:
			c.bloque_depuis = temps
	else:
		c.bloque_depuis = 0.0
	c.derniere_pos = Vector2(pos.x, pos.z)
	res.dir = dir
	res.course = Vector2(pos.x, pos.z).distance_to(cible) > 30.0 and J.get("endurance", 100.0) > 40.0
	return res


static func _premier_aliment(inv: Dictionary) -> int:
	var cles := Donnees.objets.keys()
	for o in ["Item_Ali_BaiesGrillees", "Item_Ali_Baies"]:
		if inv.get(o, 0) > 0:
			return cles.find(o)
	return -1


## Si la ligne droite traverse de l'eau trop profonde, on passe par le gué le plus commode.
static func _etape(ici: Vector2, cible: Vector2) -> Vector2:
	cible = Capitale.etape_porte(ici, cible)      # l'enceinte de la capitale : par la porte
	var m := Donnees.monde
	var prof_max: float = Donnees.regles.deplacement.profondeur_max
	var n := int(ici.distance_to(cible) / 1.5)
	var coupe := false
	for k in range(1, n):
		var p := ici.lerp(cible, float(k) / n)
		if m.profondeur_eau(p.x, p.y) > prof_max:
			coupe = true
			break
	if not coupe:
		return cible
	var meilleur := cible
	var cout := INF
	for g in m.meta.get("gues", []):
		var pg := Vector2(g.x, g.z)
		var d := ici.distance_to(pg) + pg.distance_to(cible)
		if d < cout and ici.distance_to(pg) > 2.0:
			cout = d
			meilleur = pg
	return meilleur
