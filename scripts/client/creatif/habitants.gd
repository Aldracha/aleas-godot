class_name Habitants
extends Node3D
## Les habitants d'une carte dessinée, dans une partie. Leur va-et-vient ne dépend que de l'heure du serveur : tous les joueurs les
## voient au même endroit, sans rien demander au réseau. Chacun part de sa place, va quelque part dans son rayon, et revient.

const VITESSE := 1.25

var vue: VueCreation
var bat: Batiments
var _l := {}                           # numéro -> {e, n (nœud), etage, dit}
var vise := 0                          # à qui l'on peut parler


func _init(p_vue: VueCreation, p_bat: Batiments) -> void:
	vue = p_vue
	bat = p_bat


func _ready() -> void:
	for id in vue.creation.elements:
		var e: Dictionary = vue.creation.elements[id]
		if e.g == "pnj":
			var n := vue._pnj(id, e)
			n.visible = false
			_l[id] = {"e": e, "n": n, "etage": Donnees.dessinee.niveau_de(Vector2(float(e.x), float(e.z)), float(e.get("y", 0.0))) if e.get("mine", false) else Donnees.dessinee._etage_dans(e, float(e.get("y", 0.0))), "dit": randf_range(1.0, 8.0), "vu": {}}


## Où il est à cet instant : [x, z, angle, en marche].
static func place(id: int, e: Dictionary, t: float, libre: Callable) -> Array:
	var c := Vector2(float(e.x), float(e.z))
	var a := deg_to_rad(float(e.get("a", 0.0)))
	var r := float(e.get("rayon", 0.0))
	if r < 0.8:
		return [c.x, c.y, a, false]
	var aller := r / VITESSE
	var T := aller * 2.0 + 14.0                          # aller, s'attarder, revenir, s'attarder
	var x := t + float(id % 97) * 3.7
	var tour := floori(x / T)
	var u := x - tour * T
	var al := RandomNumberGenerator.new()
	al.seed = hash([id, tour])
	var but := c + Vector2.from_angle(al.randf() * TAU) * r * sqrt(al.randf_range(0.1, 1.0))
	if not libre.call(c, but):
		return [c.x, c.y, a, false]
	var d := (but - c).normalized()
	var long := c.distance_to(but) / VITESSE
	if u < long:
		var q := c + d * u * VITESSE
		return [q.x, q.y, atan2(d.x, d.y), true]
	if u < aller + 7.0:
		return [but.x, but.y, atan2(d.x, d.y), false]
	if u < aller + 7.0 + long:
		var q := but - d * (u - aller - 7.0) * VITESSE
		return [q.x, q.y, atan2(-d.x, -d.y), true]
	return [c.x, c.y, a, false]


func animer(delta: float, t: float, moi: Vector3, etage: int, regard: Vector3, parle: bool) -> void:
	vise = 0
	var court := 2.6
	for id in _l:
		var H: Dictionary = _l[id]
		var e: Dictionary = H.e
		var n: Node3D = H.n
		var loin := Vector2(float(e.x) - moi.x, float(e.z) - moi.z).length()
		n.visible = loin < 90.0 + float(e.get("rayon", 0.0)) and (int(H.etage) < 0) == (etage < 0)
		if not n.visible or (parle and int(H.get("avec", 0)) != 0):
			continue
		var p: Array = place(id, e, t, func(a: Vector2, b: Vector2) -> bool:
			if H.get("vers") != b:                       # une fois par promenade
				H.vers = b
				H.libre = bat.segment_libre(a, b, int(H.etage))
			return H.libre)
		var y := float(e.get("y", 0.0))
		if float(e.get("rayon", 0.0)) >= 0.8:
			var h := bat.hauteur(p[0], p[1], int(H.etage))
			y = h if not is_nan(h) else vue.monde.hauteur(p[0], p[1])
		n.position = Vector3(p[0], y, p[1])
		n.rotation.y = lerp_angle(n.rotation.y, p[2], 1.0 - exp(-delta * 8.0))
		var perso := n.get_node("perso") as Personnage
		if bool(p[3]) != bool(H.get("marche", false)):
			H.marche = p[3]
			if p[3]:
				perso.etat = Personnage.ETAT_MARCHE
			else:
				VueCreation.posture(perso, str(e.get("posture", "debout")), str(e.get("main", "")))
		var dist := n.position.distance_to(moi)
		if not str(e.skin).begins_with("bete_") and dist < court and (n.position - moi).normalized().dot(regard) > 0.35:
			court = dist
			vise = id
		H.dit = float(H.dit) - delta
		if dist < 4.5 and float(H.dit) <= 0.0 and not e.get("passant", []).is_empty() and not parle:
			perso.dire(str((e.passant as Array).pick_random()), 5.0)
			H.dit = randf_range(16.0, 30.0)


func nom(id: int) -> String:
	var e: Dictionary = _l[id].e
	return str(e.get("nom", "")) if str(e.get("nom", "")) != "" else str(e.get("metier", "")) if str(e.get("metier", "")) != "" else "cette personne"


## L'élément et sa mémoire, pour DialogueCree ; il se tourne vers le joueur.
func ecouter(id: int, moi: Vector3) -> Array:
	var H: Dictionary = _l[id]
	for x in _l.values():
		x.avec = 0
	H.avec = 1
	var v: Vector3 = moi - H.n.position
	if not str(H.e.get("posture", "debout")).begins_with("g:"):
		H.n.rotation.y = atan2(v.x, v.z)
	return [H.e, H.vu]
