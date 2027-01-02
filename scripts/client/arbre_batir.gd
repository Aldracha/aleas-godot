class_name ArbreBatir
extends ArbreCreation
## Bâtir (touche B) : même présentation que l'artisanat. À gauche les matériaux, à droite ce qu'on en construit, rangé par
## onglets ; la fiche montre la construction en 3D. Une construction ajoutée dans les données (recette avec « place »,
## ou plan de bâtiment) apparaît d'elle-même ; son onglet se règle dans RANGER.

signal placer(recette: String)

const ONGLETS := [["survie", "Survie"], ["atelier", "Atelier"], ["habitation", "Habitation"], ["elevage", "Champs et bêtes"],
	["chasse", "Chasse et pêche"], ["vehicules", "Véhicules"], ["tout", "Tout"]]
const RANGER := {"feu_de_camp": "survie", "abri": "survie", "etabli": "atelier", "billot": "atelier", "metier_tisser": "atelier", "atelier": "atelier",
	"reserve": "habitation", "cabane": "habitation", "brouette": "vehicules", "charrette": "vehicules", "carriole": "vehicules", "barque": "vehicules",
	"collet": "chasse", "cage_piege": "chasse", "enclos": "elevage", "poulailler": "elevage", "champ": "elevage", "torche_pied": "survie", "brasero": "survie", "lanterne": "habitation", "four_pain": "atelier", "fourneau": "atelier", "cheminee": "habitation",
	"charbonniere": "atelier", "bas_fourneau": "atelier", "forge": "atelier"}

var _plans := {}                   # id -> recette équivalente
var _vue: SubViewportContainer
var _pivot: Node3D
var _cam: Camera3D


func _init(p_etat: EtatClient) -> void:
	super(p_etat)
	famille = "survie"


func _nom_ecran() -> String:
	return "Bâtir"


func _liste_familles() -> Array:
	return ONGLETS


func _famille(o: String) -> String:
	var r := o.trim_prefix("st:")
	return "habitation" if r.begins_with("plan:") else str(RANGER.get(r, "atelier"))


func _nom(o: String) -> String:
	return str(rec_de(o.trim_prefix("st:")).nom) if o.begins_with("st:") else Donnees.nom_objet(o)


func rec_de(r: String) -> Dictionary:
	return _plans[r] if _plans.has(r) else Donnees.recettes[r]


func _recettes() -> Dictionary:
	_plans.clear()
	var res := {}
	for r in Donnees.recettes:
		if typeof(Donnees.recettes[r]) == TYPE_DICTIONARY and Donnees.recettes[r].has("place"):
			_plans[r] = Donnees.recettes[r].duplicate()
			_plans[r]["produit"] = {"st:" + r: 1}
			res[r] = _plans[r]
	var C: Dictionary = Donnees.construction
	for id in C.plans:
		if not C.plans[id].get("ville", false):
			_plan("plan:" + id, C.plans[id].nom, C.plans[id], C.plans[id].materiaux, float(C.plans[id].travail), str(C.plans[id].get("description", "")))
	for e in Inventaire.exemplaires(etat.inventaire, "Item_Plan"):
		var b := Batiments.bilan(e.plan)
		_plan("plan:u:%d" % int(e.u), Inventaire.decrire(e), e.plan, b.materiaux, float(b.travail), "Plan dessiné à la table d'architecte, dans ton sac.")
	for r in _plans:
		res[r] = _plans[r]
	return res


func _plan(id: String, nom: String, plan: Dictionary, materiaux: Dictionary, travail: float, description: String) -> void:
	_plans[id] = {"nom": nom, "ingredients": materiaux, "produit": {"st:" + id: 1}, "plan": plan, "description": description,
		"heures": travail * float(Donnees.construction.reglages.facteur_duree)}


func ouvrir(_p := "") -> void:
	_recette_de.clear()                # un plan a pu être dessiné ou donné depuis la dernière fois
	_prof.clear()
	_indexer()
	super("")


## Un plan se pose les mains vides : les matériaux s'apportent ensuite au chantier.
func _faisable(rec: Dictionary) -> bool:
	return true if rec.has("plan") else super(rec)


func _presenter(o: String) -> void:
	if not o.begins_with("st:"):
		super(o)
		return
	var r := o.trim_prefix("st:")
	var rec := rec_de(r)
	_montrer(r, rec)
	if str(rec.get("description", "")) != "":
		_ajouter(str(rec.description), 13, Color(1, 1, 1, 0.7))
	if rec.has("plan"):
		_ajouter("%d × %d m · environ %d h de travail" % [int(rec.plan.w) * 2, int(rec.plan.d) * 2, roundi(float(rec.heures))], 13, Color(1, 1, 1, 0.7))
		_ajouter("Un chantier : on le pose, on apporte les matériaux, puis on bâtit avec ses ouvriers.", 12, Color(1, 1, 1, 0.55))


func _agir(id: String, rec: Dictionary) -> void:
	var b := Button.new()
	b.text = "Poser le chantier…" if rec.has("plan") else "Placer…"
	b.disabled = not _faisable(rec)
	b.pressed.connect(func():
		fermer()
		placer.emit(id))
	_fiche.add_child(b)


## La construction en 3D, qui tourne doucement.
func _montrer(r: String, rec: Dictionary) -> void:
	_vue = SubViewportContainer.new()
	_vue.custom_minimum_size = Vector2(266, 170)
	_vue.stretch = true
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	_vue.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cfd6e6")
	env.environment.ambient_light_energy = 0.5
	vp.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.8, 0.6, 0)
	sol.light_energy = 0.9
	vp.add_child(sol)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	var mi := MeshInstance3D.new()
	if rec.has("plan"):
		var P: Dictionary = rec.plan
		mi.mesh = FormesBatiments.assembler({"x": 0.0, "z": 0.0, "base_y": 0.0, "r": 0, "w": int(P.w), "d": int(P.d)}, P.modules)
	else:
		mi.mesh = Formes.mesh(str(Donnees.recettes[r].place))
	mi.material_override = Formes.materiau()
	_pivot.add_child(mi)
	_cam = Camera3D.new()
	_cam.fov = 35
	vp.add_child(_cam)
	var boite := mi.mesh.get_aabb() if mi.mesh else AABB(Vector3.ZERO, Vector3.ONE)
	mi.position = -Vector3(boite.get_center().x, 0, boite.get_center().z)
	var rayon := maxf(0.4, boite.size.length() * 0.5)
	var haut := boite.position.y + boite.size.y * 0.5
	_cam.look_at_from_position(Vector3(0, haut + rayon * 1.1, rayon * 3.0), Vector3(0, haut, 0))
	_fiche.add_child(_vue)


func _process(delta: float) -> void:
	super(delta)
	if visible and is_instance_valid(_pivot):
		_pivot.rotation.y += delta * 0.5
