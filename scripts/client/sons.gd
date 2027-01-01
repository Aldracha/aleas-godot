class_name Sons
extends Node3D
## Tout ce qu'on entend. Les fichiers viennent d'outils/generer_sons.py (synthèse) ; on peut en remplacer un par un vrai
## enregistrement du même nom. Le serveur ne s'en occupe pas : le client déduit les sons de ce qu'il voit (les pas de la
## marche, les coups du geste en cours, la météo, les feux, l'eau), donc rien de plus ne passe sur le réseau.
##
##   Sons.jouer("pieces")                      dans l'interface
##   Sons.jouer("coup", position, -6.0)        dans le monde, 6 dB moins fort

const DOSSIER := "res://sons/"
const REGLAGES := "user://reglages.cfg"
const PORTEE := 34.0                # au-delà, les bruits de pas et de travail ne sont pas joués
## Gestes de travail : [période du geste (s), instant du choc dans la période, son, niveau (dB)]. Mêmes périodes que Poses.
const GESTES := {"hache": [0.9, 0.70, "hache", 0.0], "pioche": [0.9, 0.70, "pioche", -2.0], "taille_pierre": [0.42, 0.33, "burin", -5.0],
	"marteau": [0.55, 0.43, "marteau", -3.0], "creuse": [1.0, 0.78, "creuse", -4.0], "scie": [0.449, -0.1, "scie", -11.0],
	"rabot": [1.745, -0.435, "rabot", -8.0], "recolte": [1.142, 0.25, "faux", -8.0], "tissage": [0.698, 0.2, "navette", -8.0],
	"seme": [0.748, 0.35, "graines", -8.0], "cueille": [0.628, 0.1, "feuilles", -7.0], "manger": [0.449, 0.1, "manger", -8.0],
	"trait": [0.483, 0.05, "lait", -10.0], "frappe": [99.0, 0.12, "lame", -6.0], "arrose": [99.0, 0.2, "arrose", -8.0],
	"boire": [99.0, 0.15, "boire", -8.0], "ramasse": [99.0, 0.3, "ramasse", -8.0], "arc": [99.0, 0.05, "arc", -4.0]}
const HEURES_CLOCHE := [6, 12, 18]

static var ici: Sons                 # celle de la partie en cours ; null sur l'accueil, dans les tests sans image…
static var niveaux := {"Effets": 0.8, "Ambiance": 0.7}
static var _flux := {}               # nom -> [AudioStream]

var etat: EtatClient
var visuel: MondeVisuel
var hud: Hud
var _ouvert := false
var joues := {}                      # nom -> nombre de fois (tests)
var _monde_p: Array[AudioStreamPlayer3D] = []
var _plats: Array[AudioStreamPlayer] = []
var _i3 := 0
var _i2 := 0
var _fonds := {}                     # vent, pluie, grillons -> AudioStreamPlayer
var _feux: Array[AudioStreamPlayer3D] = []
var _eau: AudioStreamPlayer3D
var _acc := 9.0
var _t_oiseau := 3.0
var _t_chouette := 20.0
var _t_tonnerre := 4.0
var _heure := -1.0
var _bourse := -1
var _talents := -1
var _vie := -1.0
var _chute_fin := 0.0                # tant qu'on tombe, la vie perdue ne fait pas un second bruit de coup


func _init(p_etat: EtatClient, p_visuel: MondeVisuel) -> void:
	etat = p_etat
	visuel = p_visuel


func _enter_tree() -> void:
	ici = self


func _exit_tree() -> void:
	if ici == self:
		ici = null


func _ready() -> void:
	lire_reglages()
	for k in 22:
		_monde_p.append(_lecteur_3d("Effets", 3.5, PORTEE + 8.0))
	for k in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Effets"
		add_child(p)
		_plats.append(p)
	for n in ["vent", "pluie", "grillons"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambiance"
		p.stream = _boucle(n)
		p.volume_db = -80.0
		add_child(p)
		_fonds[n] = p
	for k in 3:
		var p3 := _lecteur_3d("Ambiance", 2.4, 26.0)
		p3.stream = _boucle("feu")
		_feux.append(p3)
	_eau = _lecteur_3d("Ambiance", 5.0, 45.0)
	_eau.stream = _boucle("riviere")
	etat.perso_change.connect(_sur_perso)
	get_tree().node_added.connect(_brancher_bouton)


func _lecteur_3d(bus: String, unite: float, portee: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.unit_size = unite
	p.max_distance = portee
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p)
	return p


# ================================================================ réglages (gardés sur ce PC)
static func lire_reglages() -> void:
	var c := ConfigFile.new()
	var lu := c.load(REGLAGES) == OK
	for b in niveaux:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		regler(b, float(c.get_value("son", b.to_lower(), niveaux[b])) if lu else niveaux[b], false)


static func regler(bus: String, v: float, garder := true) -> void:
	niveaux[bus] = clampf(v, 0.0, 1.0)
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(niveaux[bus] * niveaux[bus], 0.0001)))
		AudioServer.set_bus_mute(i, niveaux[bus] < 0.01)
	if garder:
		var c := ConfigFile.new()
		c.load(REGLAGES)
		c.set_value("son", bus.to_lower(), niveaux[bus])
		c.save(REGLAGES)


# ================================================================ jouer un son
static func flux(nom: String) -> Array:
	if not _flux.has(nom):
		var l := []
		if ResourceLoader.exists(DOSSIER + nom + ".ogg"):
			l.append(load(DOSSIER + nom + ".ogg"))
		var k := 1
		while ResourceLoader.exists("%s%s_%d.ogg" % [DOSSIER, nom, k]):
			l.append(load("%s%s_%d.ogg" % [DOSSIER, nom, k]))
			k += 1
		_flux[nom] = l
	return _flux[nom]


static func _boucle(nom: String) -> AudioStream:
	var s: AudioStreamOggVorbis = flux(nom)[0]
	s.loop = true
	return s


static func jouer(nom: String, ou: Variant = null, db := 0.0, varie := 0.06) -> void:
	if ici:
		ici._jouer(nom, ou, db, varie)


func _jouer(nom: String, ou: Variant, db: float, varie: float) -> void:
	var l := flux(nom)
	if l.is_empty():
		return
	joues[nom] = int(joues.get(nom, 0)) + 1
	var s: AudioStream = l[randi() % l.size()]
	if ou is Vector3:
		if _oreille().distance_to(ou) > PORTEE and nom != "cloche" and nom != "arbre_tombe":
			return
		var p := _monde_p[_i3]
		_i3 = (_i3 + 1) % _monde_p.size()
		p.unit_size = 55.0 if nom == "cloche" else (14.0 if nom == "arbre_tombe" else 3.5)
		p.max_distance = 420.0 if nom == "cloche" else (120.0 if nom == "arbre_tombe" else PORTEE + 8.0)
		p.stream = s
		p.global_position = ou
		p.volume_db = db
		p.pitch_scale = 1.0 + randf_range(-varie, varie)
		p.play()
		return
	var q := _plats[_i2]
	_i2 = (_i2 + 1) % _plats.size()
	q.stream = s
	q.volume_db = db
	q.pitch_scale = 1.0 + randf_range(-varie, varie)
	q.play()


func _oreille() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else etat.pos


# ================================================================ personnages : pas et gestes (appelés par Personnage)
## Un pied touche le sol.
static func pas(p: Node3D, course: bool, soi: bool) -> void:
	if ici == null or ici._oreille().distance_to(p.global_position) > PORTEE * 0.75:
		return
	var db := (-13.0 if soi else -9.0) + (4.0 if course else 0.0)
	ici._jouer("pas_" + ici.surface(p.global_position), p.global_position, db, 0.09)


## Le geste de travail avance : rend le nouveau nombre de coups déjà entendus.
static func geste(p: Node3D, nom: String, t: float, faits: int) -> int:
	if ici == null or not GESTES.has(nom):
		return faits
	var g: Array = GESTES[nom]
	var n := floori((t - float(g[1])) / float(g[0]))
	if n > faits and n >= 0:
		ici._jouer(g[2], p.global_position + Vector3(0, 0.9, 0), g[3], 0.07)
	return maxi(n, faits)


## Sur quoi l'on marche ici : herbe, terre, pierre, bois, neige ou eau.
func surface(p: Vector3) -> String:
	if etat.etage < 0:
		return "pierre"
	var b: Dictionary = etat.batiments.dedans(p.x, p.z)
	if not b.is_empty():
		var c := Batiments.case_de(b, p.x, p.z)
		var n := clampi(roundi((p.y - float(b.get("y", p.y))) / 3.0), 0, 3)
		for m in b.get("modules", []):
			if int(m.i) == c.x and int(m.j) == c.y and int(m.n) == n and Batiments.def(m.t).get("famille", "") == "sol" and Batiments.bati(m):
				return "terre" if m.t == "sol_terre" else ("pierre" if m.t in ["sol_dalles", "sol_paves"] else "bois")
		return "bois" if n > 0 else "terre"
	if etat.monde.profondeur_eau(p.x, p.z) > 0.05 and p.y < etat.monde.niveau(p.x, p.z):
		return "eau"
	var C: Dictionary = Donnees.capitale
	if not C.is_empty():
		for pt in C.get("ponts", []):
			if absf(p.x - float(pt.x)) < float(pt.long) * 0.5 and absf(p.z - float(pt.z)) < float(pt.larg) * 0.5:
				return "pierre"
		var d := Vector2(p.x - float(C.centre[0]), p.z - float(C.centre[1])).length()
		if d < float(C.rayon) + 6.0 and (p.y > etat.monde.hauteur(p.x, p.z) + 1.2 or FormesCapitale.pave(Vector2(p.x, p.z))):
			return "pierre"
		if d < float(C.rayon):
			return "terre"
	if bool(Donnees.saisons.saisons.get(str(etat.climat.get("saison", "")), {}).get("neige_sol", false)):
		return "neige"
	var id: Vector3 = visuel.terrain.get_data().get_texture_id(p) if visuel.terrain else Vector3.ZERO
	return ["herbe", "pierre", "terre", "terre", "pierre"][clampi(int(id.x), 0, 4)] if is_finite(id.x) else "herbe"


# ================================================================ interface et vie du personnage
func _brancher_bouton(n: Node) -> void:
	if n is BaseButton and not n.has_meta("clic"):
		n.set_meta("clic", true)
		n.button_down.connect(func(): _jouer("clic", null, -8.0, 0.04))


func _sur_perso() -> void:
	if _bourse >= 0 and etat.bourse != _bourse:
		_jouer("pieces", null, -8.0, 0.05)
	_bourse = etat.bourse
	if _talents >= 0 and etat.talents.size() > _talents:
		_jouer("talent", null, -6.0, 0.0)
	_talents = etat.talents.size()
	var vie := float(etat.jauges.get("vie", 100.0))
	if _vie >= 0.0 and vie < _vie - 2.5 and Time.get_ticks_msec() * 0.001 > _chute_fin:
		_jouer("coup", null, -3.0, 0.08)
	_vie = vie


## Ce que le serveur raconte (appelé par Jeu pour chaque événement).
func evenement(ev: Dictionary) -> void:
	match str(ev.t):
		"ressource":
			var r: Array = etat.monde.ressource(int(ev.id))
			if ev.epuisee and not r.is_empty() and r[1] in ["pin", "chene"]:
				_jouer("arbre_tombe", visuel.position_ressource(int(ev.id)), 0.0, 0.05)
		"tir":
			var bout: Vector3 = ev.o + ev.v * float(ev.duree)
			bout.y = etat.monde.hauteur(bout.x, bout.z) + 0.5
			get_tree().create_timer(float(ev.duree)).timeout.connect(func(): _jouer("fleche", bout, -4.0, 0.06))
		"chute":
			if int(ev.id) == etat.id:
				_chute_fin = Time.get_ticks_msec() * 0.001 + float(ev.duree) + 0.8
			var bas: Vector3 = ev.a
			var nom := "plouf" if surface(bas) == "eau" else "chute"
			var db := remap(clampf((ev.de as Vector3).y - bas.y, 1.0, 7.0), 1.0, 7.0, -12.0, -2.0)
			get_tree().create_timer(float(ev.duree)).timeout.connect(func(): _jouer(nom, bas, db, 0.06))
		"bruit":                       # quelqu'un travaille une serrure, pas loin
			_jouer(str(EcranCrochetage.SONS.get(str(ev.son), "serr_dure")), ev.p + Vector3.UP, lerpf(-14.0, 2.0, float(ev.f)), 0.05)
		"reserve":
			_jouer("coffre", null, -8.0, 0.04)
		"cadastre":
			_jouer("papier", null, -10.0, 0.04)
		"refus":
			_jouer("refus", null, -10.0, 0.02)
		"message":
			if str(ev.texte).begins_with("Tu as fabriqué"):
				_jouer("fabrique", null, -9.0, 0.0)


# ================================================================ ambiance : temps qu'il fait, heure, feux, eau, cloche
func _process(delta: float) -> void:
	if hud and hud.panneau_ouvert() != _ouvert:
		_ouvert = not _ouvert
		_jouer("ouvrir", null, -10.0 if _ouvert else -16.0, 0.05)
	var c := etat.climat
	var heure := fmod(8.0 + etat.temps_estime() / etat.duree_jour * 24.0, 24.0)
	var jour: bool = heure > float(c.get("lever", 6.0)) - 0.5 and heure < float(c.get("coucher", 18.0)) + 0.3
	var meteo := str(c.get("meteo", "beau"))
	var hiver := str(c.get("saison", "")) == "hiver"
	var pleut: bool = meteo in ["pluie", "orage"]
	_acc += delta
	if _acc > 0.5:
		_acc = 0.0
		_placer_sources()
	var abri := 0.0 if etat.batiments.dedans(etat.pos.x, etat.pos.z).is_empty() else -9.0
	_vers("vent", {"beau": -27.0, "nuageux": -23.0, "pluie": -22.0, "orage": -13.0, "brouillard": -34.0, "neige": -21.0, "blizzard": -7.0}.get(meteo, -26.0) + abri, delta)
	_vers("pluie", (-10.0 if meteo == "orage" else -14.0) + abri if pleut else -80.0, delta)
	_vers("grillons", -25.0 + abri if not jour and not pleut and not hiver and meteo != "blizzard" else -80.0, delta)
	_t_oiseau -= delta
	if _t_oiseau <= 0.0:
		_t_oiseau = randf_range(4.0, 13.0) * (3.0 if hiver else 1.0)
		if jour and not pleut and meteo != "blizzard":
			_jouer("oiseau", etat.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(8.0, 22.0) + Vector3(0, 6, 0), -9.0 + abri, 0.05)
	_t_chouette -= delta
	if _t_chouette <= 0.0:
		_t_chouette = randf_range(35.0, 90.0)
		if not jour and not pleut:
			_jouer("chouette", etat.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 24.0 + Vector3(0, 7, 0), -5.0 + abri, 0.05)
	if meteo == "orage":
		_t_tonnerre -= delta
		if _t_tonnerre <= 0.0:
			_t_tonnerre = randf_range(9.0, 28.0)
			_jouer("tonnerre", null, randf_range(-16.0, -4.0) + abri * 0.5, 0.12)
	# la cloche de la ville : trois coups au matin, à midi et au soir
	if _heure >= 0.0 and heure - _heure < 1.0:
		for h in HEURES_CLOCHE:
			if _heure < h and heure >= h:
				_sonner(3)
	_heure = heure


func _sonner(coups: int) -> void:
	if Donnees.capitale.is_empty():
		return
	# la cloche est celle du clocher : sans clocher, pas de cloche
	var clochers: Array = Donnees.capitale.get("monuments", []).filter(func(m): return m.type == "clocher")
	if clochers.is_empty():
		return
	var x := float(clochers[0].x)
	var z := float(clochers[0].z)
	var ou := Vector3(x, etat.monde.hauteur(x, z) + float(clochers[0].haut) - 1.0, z)
	for k in coups:
		get_tree().create_timer(k * 2.6 + 0.01).timeout.connect(func(): _jouer("cloche", ou, -4.0, 0.0))


func _vers(nom: String, cible: float, delta: float) -> void:
	var p: AudioStreamPlayer = _fonds[nom]
	p.volume_db = lerpf(p.volume_db, cible, 1.0 - exp(-delta * 1.2)) if cible > -60.0 or p.volume_db > -58.0 else -80.0
	if p.volume_db < -58.0:
		if cible > -60.0:
			p.volume_db = -57.0
		elif p.playing:
			p.stop()
		return
	if not p.playing:
		p.play(randf_range(0.0, 8.0))


## Les trois feux et l'eau les plus proches : leurs sources sonores se déplacent avec eux.
func _placer_sources() -> void:
	var o := etat.pos
	var feux := visuel.lieux_feux()
	feux.sort_custom(func(a, b): return a.distance_squared_to(o) < b.distance_squared_to(o))
	for k in _feux.size():
		_source(_feux[k], feux[k] if k < feux.size() else Vector3.INF, -6.0, 24.0)
	var eau := Vector3.INF
	var mieux := 46.0 * 46.0
	for q in etat.monde.points_eau():
		var d := Vector2(o.x, o.z).distance_squared_to(q)
		if d < mieux:
			mieux = d
			eau = Vector3(q.x, o.y - 0.5, q.y)
	_source(_eau, eau, -9.0, 44.0)


func _source(p: AudioStreamPlayer3D, ou: Vector3, db: float, portee: float) -> void:
	if ou == Vector3.INF or ou.distance_to(etat.pos) > portee:
		if p.playing:
			p.stop()
		return
	p.global_position = ou
	p.volume_db = db
	if not p.playing:
		p.play(randf_range(0.0, 6.0))
