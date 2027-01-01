class_name CorpsSquelette
extends Node3D
## Un personnage à squelette (corps d'Aléas, ou modèle acheté) animé par les poses du jeu (Poses) : chaque état, chaque geste de travail et
## chaque posture marchent sans animation importée. Les os sont reconnus à leur nom ; l'orientation propre de chaque os, la
## pose de départ (bras en croix ou à 45°), la taille et le sens du modèle sont mesurés, donc aucun réglage par modèle.

const PX := Personnage.PX
## Mots qui désignent chaque os, dans l'ordre d'essai. Le côté est lu à part (Left/Right, _l/_r, .L/.R).
const NOMS := {"bassin": ["pelvis", "hips", "hip"], "cou": ["neck"], "tete": ["head"],
	"bras": ["upperarm", "uparm", "arm"], "avant_bras": ["lowerarm", "forearm", "lowarm"], "main": ["hand", "wrist"],
	"cuisse": ["upleg", "upperleg", "thigh"], "mollet": ["calf", "lowerleg", "lowleg", "shin", "leg"], "pied": ["foot", "ankle"]}
const DOIGTS := ["index", "middle", "ring", "pinky", "little"]
const LARGEUR_BRAS := 0.13          # bras au repos, un peu écartés du corps (rad)

var sq: Skeleton3D
var sexe := ""
var aleas := false                 # corps composé par le jeu (et non modèle acheté)
var _os := {}                       # rôle -> index (dos : liste, du bas vers le haut)
var _ordre := []                    # [index, rôle, os animé au-dessus (-1), C, M] : voir _mesurer
var _S := Transform3D()             # du squelette vers le personnage
var _bassin := Vector3.ZERO         # place du bassin, debout
var _parent_bassin := Transform3D()
var _jambe := 1.0                   # longueur des jambes / celle du corps du jeu
var _longueur_main := 0.09
var _G := {}                        # rôle -> rotation courante, dans le repère du personnage
var _doigts := []                   # [index, repos, axe]
var _serre := -1.0
var _teintes := {}
var _M := {}                        # rôle -> inverse de M (voir _preparer_os)
var _clip := PackedInt32Array()     # os des animations (Clips.os) -> os de ce squelette ; vide si elles ne lui vont pas
var _clip_q: Array[Quaternion] = []
var _droit: Array[Quaternion] = []
var _courant := {}                  # os -> dernière rotation posée
var _depart := {}                   # la même, au début d'un fondu
var _fondu := 1.0
var _lieu_bassin := Vector3.ZERO
var _depart_bassin := Vector3.ZERO
static var _mat := {}
static var _hauteurs := {}          # modèle -> [bas, haut] : mesuré une seule fois


## Le corps d'Aléas (CorpsAleas), composé d'après l'apparence `a`.
static func creer_aleas(a: Dictionary) -> CorpsSquelette:
	var sk := CorpsAleas.scene(a)
	if sk == null:
		return null
	var c := CorpsSquelette.new()
	c.sexe = str(a.sexe)
	c.aleas = true
	var n := Node3D.new()
	n.add_child(sk)
	c.add_child(n)
	c.sq = sk
	c._os = reconnaitre(sk)
	c._mesurer(n)
	if Clips.disponible():
		for nom in Clips.os:
			c._clip.append(sk.find_bone(nom))
		if -1 in c._clip:
			c._clip = PackedInt32Array()                    # le premier corps a un autre squelette
		c._clip_q.resize(c._clip.size())
	return c


## Nouvelles formes sur le même squelette : un vêtement enfilé, un curseur bougé.
func refaire(a: Dictionary) -> void:
	CorpsAleas.habiller(sq, CorpsAleas.composer(a))
	var n := sq.get_parent() as Node3D
	n.transform = Transform3D()
	_serre = -1.0
	_mesurer(n)


static func creer(p_sexe: String) -> CorpsSquelette:
	var scene := ModelesPrives.personnage(p_sexe)
	if scene == null:
		return null
	var c := CorpsSquelette.new()
	c.sexe = p_sexe
	var n := scene.instantiate() as Node3D
	c.add_child(n)
	c.sq = ModelesPrives._squelette(n)
	c._os = reconnaitre(c.sq)
	if not manquants(c._os).is_empty():
		c.free()
		return null
	c._mesurer(n)
	return c


# ================================================================ reconnaître les os
static func _simple(nom: String) -> String:
	var n := nom
	if n.contains(":"):
		n = n.get_slice(":", n.get_slice_count(":") - 1)
	return n.replace("mixamorig", "").trim_prefix("DEF-")          # Mixamo ; Rigify (Blender)


static func cote_de(nom: String) -> String:
	var n := _simple(nom)
	var b := n.to_lower()
	if b.begins_with("left") or b.contains("_left") or b.contains(".left") or b.ends_with("left"):
		return "g"
	if b.begins_with("right") or b.contains("_right") or b.contains(".right") or b.ends_with("right"):
		return "d"
	for s in ["_", ".", "-", " "]:
		if b.ends_with(s + "l") or b.contains(s + "l" + s) or b.begins_with("l" + s):
			return "g"
		if b.ends_with(s + "r") or b.contains(s + "r" + s) or b.begins_with("r" + s):
			return "d"
	return ""


static func _nu(nom: String) -> String:
	var b := _simple(nom).to_lower()
	for m in ["left", "right"]:
		b = b.replace(m, "")
	var r := ""
	for c in b:
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			r += c
	return r


## Os du squelette : {bassin, dos: [..], cou, tete, bras_d, avant_bras_d, main_d, cuisse_d, mollet_d, pied_d, …_g}.
static func reconnaitre(s: Skeleton3D) -> Dictionary:
	var r := {}
	if s == null:
		return r
	var ignorer := ["twist", "ik", "corrective", "end", "nub", "bck", "fwd", "wing", "bulge", "socket", "helper"]
	for role in NOMS:
		var double: bool = role in ["bras", "avant_bras", "main", "cuisse", "mollet", "pied"]
		for mot in NOMS[role]:
			for i in s.get_bone_count():
				var nu := _nu(s.get_bone_name(i))
				var c := cote_de(s.get_bone_name(i)) if double else ""
				if double and c == "":
					continue
				var cle: String = role + ("_" + c if double else "")
				if r.has(cle) or ignorer.any(func(x): return nu.contains(x)):
					continue
				# le nom exact, à une lettre de côté ou un numéro près (upperarm_l, neck_01, bip01 Head)
				var court := nu.trim_suffix("l").trim_suffix("r") if double else nu
				if mot in [nu, court] or nu.trim_suffix("01") == mot or nu.trim_suffix("1") == mot or court.trim_suffix("01") == mot \
						or (mot.length() > 4 and nu.contains(mot)):
					r[cle] = i
	# la colonne : du bassin jusqu'au cou, en remontant depuis le cou
	if r.has("bassin") and r.has("cou"):
		var dos := []
		var i := s.get_bone_parent(r.cou)
		while i >= 0 and i != r.bassin:
			dos.push_front(i)
			i = s.get_bone_parent(i)
		if i == r.bassin and not dos.is_empty():
			r["dos"] = dos
	return r


static func manquants(os: Dictionary) -> PackedStringArray:
	var r := PackedStringArray()
	for k in ["bassin", "dos", "cou", "tete"]:
		if not os.has(k):
			r.append(k)
	for k in ["bras", "avant_bras", "main", "cuisse", "mollet", "pied"]:
		for c in ["_d", "_g"]:
			if not os.has(k + c):
				r.append(k + c)
	return r


# ================================================================ mesurer le modèle
func _rot(i: int) -> Quaternion:
	return (_S * sq.get_bone_global_rest(i)).basis.orthonormalized().get_rotation_quaternion()


func _lieu(i: int) -> Vector3:
	return _S * sq.get_bone_global_rest(i).origin


func _mesurer(n: Node3D) -> void:
	_S = ModelesPrives._vers(sq, self)
	# le tourner pour que sa droite soit du côté -X : il regarde alors vers +Z, comme les autres
	var droite := _lieu(_os.cuisse_d) - _lieu(_os.cuisse_g)
	n.transform = Transform3D(Basis(Vector3.UP, -Vector2(-droite.x, droite.z).angle()), Vector3.ZERO) * n.transform
	_S = ModelesPrives._vers(sq, self)
	# à la taille des autres : du sol au sommet du crâne
	var bas := INF
	var haut := -INF
	var scene: Variant = null if aleas else ModelesPrives.personnage(sexe)
	var connue: bool = aleas or _hauteurs.has(scene)
	if aleas:
		bas = sq.get_meta("formes").bas
		haut = sq.get_meta("formes").haut
	elif connue:
		bas = _hauteurs[scene][0]
		haut = _hauteurs[scene][1]
	for m: MeshInstance3D in ([] if connue else ModelesPrives._maillages(n)):
		var t := _S if m.skin else ModelesPrives._vers(m, self)
		var piece := m.get_parent() != sq and sq.is_ancestor_of(m)
		if piece:
			continue
		for i in m.mesh.get_surface_count():
			for v in _debout(m, i, t):
				bas = minf(bas, v.y)
				haut = maxf(haut, v.y)
	if not aleas:
		_hauteurs[scene] = [bas, haut]
	var k := Personnage.haut_px() * PX / maxf(haut - bas, 0.01)
	n.transform = Transform3D(Basis().scaled(Vector3.ONE * k), Vector3(0, -bas * k, 0)) * n.transform
	_S = ModelesPrives._vers(sq, self)
	var centre := (_lieu(_os.cuisse_d) + _lieu(_os.cuisse_g)) * 0.5
	n.position -= Vector3(centre.x, 0, centre.z)
	_S = ModelesPrives._vers(sq, self)
	_bassin = _lieu(_os.bassin)
	_jambe = (centre.y) / (12.0 * PX)
	var pb := sq.get_bone_parent(_os.bassin)
	_parent_bassin = (_S * (sq.get_bone_global_rest(pb) if pb >= 0 else Transform3D())).affine_inverse()
	_preparer_os()


## Les sommets, dans la pose de départ du squelette (un maillage à peau est rangé dans le repère de ses os).
func _debout(m: MeshInstance3D, i: int, t: Transform3D) -> PackedVector3Array:
	var a := m.mesh.surface_get_arrays(i)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if m.skin == null or a[Mesh.ARRAY_BONES] == null:
		return t * v
	var liens := []
	for b in m.skin.get_bind_count():
		var o := m.skin.get_bind_bone(b)
		if m.skin.get_bind_name(b) != &"":
			o = sq.find_bone(m.skin.get_bind_name(b))
		liens.append(t * sq.get_bone_global_rest(maxi(o, 0)) * m.skin.get_bind_pose(b))
	var os_: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var pas := os_.size() / v.size()
	var r := PackedVector3Array()
	r.resize(v.size())
	for j in v.size():
		r[j] = liens[clampi(os_[j * pas], 0, liens.size() - 1)] * v[j]
	return r


## Pour chaque os animé : M amène l'os de sa pose de départ à « debout, membres pendants » ; C relie l'os animé du dessus à
## son parent direct (os intermédiaires au repos). Ensuite, une rotation du jeu Q donne : os = Q x M.
func _preparer_os() -> void:
	_ordre = []
	_M = {}
	_anime = {}
	_depart = {}
	_droit = []
	_fondu = 1.0
	var suite := {}
	for c in ["d", "g"]:
		suite["bras_" + c] = "avant_bras_" + c
		suite["avant_bras_" + c] = "main_" + c
		suite["cuisse_" + c] = "mollet_" + c
		suite["mollet_" + c] = "pied_" + c
	var A := {}
	for role in suite:
		var dir := (_lieu(_os[suite[role]]) - _lieu(_os[role])).normalized()
		var cible := Vector3.DOWN
		if role.contains("bras"):
			var e := LARGEUR_BRAS if role.begins_with("bras") else LARGEUR_BRAS * 0.4
			cible = Vector3(-sin(e) if role.ends_with("_d") else sin(e), -cos(e), 0.10 if role.begins_with("avant") else 0.0).normalized()
		A[role] = Quaternion(dir, cible)
	for c in ["d", "g"]:
		A["main_" + c] = A["avant_bras_" + c]
		A["pied_" + c] = Quaternion.IDENTITY
	var roles := [["bassin", _os.bassin]]
	for k in _os.dos.size():
		roles.append(["dos%d" % k, _os.dos[k]])
	roles.append_array([["cou", _os.cou], ["tete", _os.tete]])
	for c in ["d", "g"]:
		for r in ["bras_", "avant_bras_", "main_", "cuisse_", "mollet_", "pied_"]:
			roles.append([r + c, _os[r + c]])
	var role_de := {}
	for r in roles:
		role_de[r[1]] = r[0]
	for r in roles:
		var i: int = r[1]
		var parent := sq.get_bone_parent(i)
		var a := parent
		while a >= 0 and not role_de.has(a):
			a = sq.get_bone_parent(a)
		var rp := _rot(parent) if parent >= 0 else _S.basis.orthonormalized().get_rotation_quaternion()
		var C := (_rot(a).inverse() * rp) if a >= 0 else rp
		_ordre.append([i, r[0], role_de.get(a, ""), C.normalized(), (A.get(r[0], Quaternion.IDENTITY) * _rot(i)).normalized()])
		_M[r[0]] = (_ordre[-1][4] as Quaternion).inverse()
		_anime[i] = true
	_longueur_main = _lieu(_os.avant_bras_d).distance_to(_lieu(_os.main_d)) * 0.32
	# les doigts : repliés un peu au repos, davantage quand la main tient quelque chose
	_doigts = []
	for i in sq.get_bone_count():
		var nu := _nu(sq.get_bone_name(i))
		if not DOIGTS.any(func(d): return nu.contains(d)) or nu.contains("metacarpal") or sq.get_bone_parent(i) < 0:
			continue
		var c := cote_de(sq.get_bone_name(i))
		if c == "":
			continue
		var bras := (_lieu(_os["main_" + c]) - _lieu(_os["avant_bras_" + c])).normalized()
		var paume := (Vector3.DOWN - bras * bras.dot(Vector3.DOWN)).normalized()
		var axe := bras.cross(paume).normalized()
		_doigts.append([i, sq.get_bone_rest(i).basis.get_rotation_quaternion(), (_rot(sq.get_bone_parent(i)).inverse() * axe).normalized()])
	serrer(false)


# ================================================================ animer
static func _q(v: Vector3) -> Quaternion:
	return Basis.from_euler(v).get_rotation_quaternion()


## Les angles du jeu (Poses), h : hanches en pixels de skin.
func appliquer(p: Array, h: Vector3) -> void:
	var torse := _q(p[Poses.CORPS])
	var jd := _q(p[Poses.JD])
	var jg := _q(p[Poses.JG])
	var bd := torse * _q(p[Poses.BD])
	var bg := torse * _q(p[Poses.BG])
	var tete_ := torse * _q(p[Poses.TETE])
	var bassin := torse.slerp(jd.slerp(jg, 0.5), 0.25)
	var Q := {"bassin": bassin, "cou": torse.slerp(tete_, 0.4), "tete": tete_, "bras_d": bd, "avant_bras_d": bd * _q(p[Poses.CD]),
		"bras_g": bg, "avant_bras_g": bg * _q(p[Poses.CG]), "cuisse_d": jd, "mollet_d": jd * _q(p[Poses.GD]), "cuisse_g": jg, "mollet_g": jg * _q(p[Poses.GG])}
	Q["main_d"] = Q.avant_bras_d
	Q["main_g"] = Q.avant_bras_g
	Q["pied_d"] = Q.mollet_d
	Q["pied_g"] = Q.mollet_g
	var n: int = _os.dos.size()
	for k in n:
		Q["dos%d" % k] = bassin.slerp(torse, float(k + 1) / n)
	for o in _ordre:
		var g: Quaternion = Q[o[1]] * o[4]
		var au_dessus: Quaternion = (_G[o[2]] * o[3]) if o[2] != "" else o[3]
		_G[o[1]] = g
		_mettre(o[0], (au_dessus.inverse() * g).normalized())
	for i in _clip:                                          # ce que nos poses n'animent pas (épaules, orteils) revient au repos
		if not _anime.has(i):
			_mettre(i, Quaternion.IDENTITY)
	# les hanches montent et descendent ; le bassin tourne autour d'elles
	var hanches := Vector3(0, _jambe * 12.0 * PX, 0)
	var lieu := hanches + Vector3(h.x, (h.y - 12.0) * _jambe, h.z) * PX + bassin * (_bassin - hanches)
	_mettre_bassin(_parent_bassin * lieu)
	_degager_mains()
	_balancer_jupe()


# ================================================================ animations importées, et passage de l'une à l'autre
var _anime := {}                    # os animés par nos poses


func _mettre(i: int, q: Quaternion) -> void:
	if _fondu < 1.0 and _depart.has(i):
		q = (_depart[i] as Quaternion).slerp(q, _fondu)
	_courant[i] = q
	sq.set_bone_pose_rotation(i, q)


func _mettre_bassin(p: Vector3) -> void:
	if _fondu < 1.0:
		p = _depart_bassin.lerp(p, _fondu)
	_lieu_bassin = p
	sq.set_bone_pose_position(_os.bassin, p)


## Le prochain mouvement part de la pose où il est, et s'installe peu à peu.
func fondre() -> void:
	_depart = _courant.duplicate()
	_depart_bassin = _lieu_bassin
	_fondu = 0.0


func avancer(delta: float, duree := 0.22) -> void:
	if _fondu < 1.0:
		_fondu = minf(_fondu + delta / duree, 1.0)


## Rotations des os « debout, membres pendants », dans l'ordre des animations.
func _apprendre_debout() -> void:
	var g := {}
	var l := {}
	for o in _ordre:
		g[o[1]] = o[4]
		l[o[0]] = ((((g[o[2]] as Quaternion) * (o[3] as Quaternion)) if o[2] != "" else (o[3] as Quaternion)).inverse() * (o[4] as Quaternion)).normalized()
	_droit.resize(_clip.size())
	for i in _clip.size():
		_droit[i] = l.get(_clip[i], Quaternion.IDENTITY)


func sait_mimer() -> bool:
	return not _clip.is_empty()


## Joue un mélange d'animations (Clips.plan). hauteur : place des hanches au-dessus du sol, en m (NAN : celle de l'animation).
## calme : de 0 à 1, vers « debout, jambes droites » (le repos du kit a les jambes d'un lutteur).
func mimer(plan: Array, regard: float, hauteur := NAN, calme := 0.0) -> void:
	var h := Clips.lire(plan, _clip_q)
	if calme > 0.0:
		if _droit.is_empty():
			_apprendre_debout()
		for i in _clip.size():
			_clip_q[i] = _clip_q[i].slerp(_droit[i], calme)
		h *= 1.0 - calme
	var k := smoothstep(0.0, 1.0, _fondu)
	var t := _fondu
	_fondu = k if t < 1.0 else 1.0
	for i in _clip.size():
		_mettre(_clip[i], _clip_q[i])
	if regard != 0.0:
		_mettre(_os.tete, _clip_q[Clips.os.find("Head")] * Quaternion(Vector3.UP, regard))
	# sq est à l'échelle du modèle : le bassin se déplace dans son repère
	var repos := sq.get_bone_rest(_os.bassin).origin
	var lieu := repos + h * repos.y
	if is_finite(hauteur):
		lieu.y = (_S.affine_inverse() * Vector3(0, hauteur, 0)).y + (h.y - (Clips.L[plan[0][0]].h[0] as Vector3).y) * repos.y
	_mettre_bassin(lieu)
	_fondu = t
	_degager_mains()
	_balancer_jupe()
	# où sont les mains, pour ce qu'elles tiennent
	for c in ["d", "g"]:
		_G["avant_bras_" + c] = (_S * sq.get_bone_global_pose(_os["main_" + c])).basis.orthonormalized().get_rotation_quaternion()


## Une jupe large : le bras s'écarte juste assez pour que la main tombe à côté du tissu, et non dedans.
func _degager_mains() -> void:
	var f: Dictionary = sq.get_meta("formes", {})
	if not f.has("cotes"):
		return
	var R: PackedFloat32Array = f.cotes
	for c in ["d", "g"]:
		var m := sq.get_bone_global_pose(_os["main_" + c]).origin
		var k := int((m.y - 0.07) / 0.05)
		if k < 0 or k >= R.size() or R[k] <= 0.0 or absf(m.z) > 0.24:
			continue
		var ep := sq.get_bone_global_pose(_os["bras_" + c])
		var s := signf(ep.origin.x)
		var voulu := R[k] + 0.055 - m.x * s
		var l := ep.origin.distance_to(m)
		if voulu <= 0.0 or l < 0.05:
			continue
		var q := Quaternion(Vector3.BACK, s * asin(minf(voulu / l, 0.62)))
		var i: int = _os["bras_" + c]
		var haut := sq.get_bone_global_pose(sq.get_bone_parent(i)).basis.get_rotation_quaternion()
		sq.set_bone_pose_rotation(i, (haut.inverse() * q * ep.basis.get_rotation_quaternion()).normalized())


## Une jupe pend droit, et s'ouvre devant les jambes : chacune de ses huit « baleines » est repoussée par les cuisses, les genoux, les
## mollets et les pieds qui viennent de son côté, puis retombe sans hâte. Elle traîne un peu quand on avance.
var _jupe_h := PackedFloat32Array()          # angle de chaque baleine, du haut puis du bas
var _jupe_t := 0
var _jupe_ou := Vector3.INF
const ETOFFE_JAMBE := [["cuisse_", "mollet_", 0.22, 0.115], ["cuisse_", "mollet_", 0.45, 0.115], ["cuisse_", "mollet_", 0.75, 0.110], ["mollet_", "", 0.0, 0.105], ["mollet_", "pied_", 0.45, 0.095], ["pied_", "", 0.0, 0.095], ["pied_", "bout", 1.0, 0.065]]

func _balancer_jupe() -> void:
	var f: Dictionary = sq.get_meta("formes", {})
	if not f.has("baleines") or not is_inside_tree():
		return
	var W: Dictionary = f.baleines
	var n0: int = CorpsUniversel._D.os.size()
	if _jupe_h.size() != 16:
		_jupe_h.resize(16)
	var t := Time.get_ticks_msec()
	var delta := clampf((t - _jupe_t) / 1000.0, 0.0, 0.1)
	_jupe_t = t
	# l'élan : vers où l'on va, dans le repère du squelette
	var ici := global_position
	var elan := Vector3.ZERO
	if _jupe_ou.is_finite() and delta > 0.0 and ici.distance_to(_jupe_ou) < 2.0:
		elan = (global_basis.orthonormalized().inverse() * (ici - _jupe_ou) / delta).limit_length(7.0)
	_jupe_ou = ici
	var bp := sq.get_bone_global_pose(_os.bassin)
	var lacet := Quaternion(Vector3.UP, atan2(bp.basis.z.x, bp.basis.z.z))
	var pts := []
	for c in ["d", "g"]:
		for e in ETOFFE_JAMBE:
			var a := sq.get_bone_global_pose(_os[e[0] + c])
			var p := a.origin
			if e[1] == "bout":
				p += a.basis * Vector3(0, -0.05, 0.15)
			elif e[1] != "":
				p = p.lerp(sq.get_bone_global_pose(_os[e[1] + c]).origin, e[2])
			pts.append([p, maxf(e[3], float(W.get("cuisse", 0.0))) if e[0] == "cuisse_" else e[3]])
	var inv := bp.basis.get_rotation_quaternion().inverse()
	var voulu := PackedFloat32Array()
	voulu.resize(16)
	var haut := []
	for d in 8:
		var s: Vector3 = lacet * Vector3(sin(TAU * d / 8.0), 0, cos(TAU * d / 8.0))
		var w := bp * ((W.w[d] as Vector3) - (f.joints[_os.bassin] as Vector3))
		var r: Vector3 = W.k[d] - W.w[d]
		var repos := atan2(Vector2(W.k[d].x - W.w[d].x, W.k[d].z - W.w[d].z).dot(Vector2(sin(TAU * d / 8.0), cos(TAU * d / 8.0))), maxf(-r.y, 0.01))
		var long := r.length()
		voulu[d] = clampf(_repousse(pts, w, s, long + 0.10) - repos, 0.0, 2.3)
		voulu[d] += maxf(0.0, -elan.dot(s)) * 0.030 - maxf(0.0, elan.dot(s)) * 0.0
		haut.append([w, s, r, repos])
	for d in 8:                                            # l'étoffe est d'une pièce : une baleine entraîne ses voisines
		voulu[d] = maxf(voulu[d], 0.45 * maxf(voulu[(d + 7) % 8], voulu[(d + 1) % 8]))
	for d in 8:
		_jupe_h[d] = lerpf(_jupe_h[d], voulu[d], 1.0 - exp(-delta * (30.0 if voulu[d] > _jupe_h[d] else 9.0)))
		if absf(_jupe_h[d]) < 0.0005:
			_jupe_h[d] = 0.0
		var axe: Vector3 = Vector3.UP.cross(haut[d][1])      # tourner autour de cet axe mène du bas vers le dehors
		var q := Quaternion(axe.normalized(), -_jupe_h[d]) * lacet
		sq.set_bone_pose_rotation(n0 + d, (inv * q).normalized())
		haut[d].append(q)
	if not W.long:
		return
	for d in 8:
		var k: Vector3 = haut[d][0] + (haut[d][4] as Quaternion) * (haut[d][2] as Vector3)
		var r: Vector3 = W.b[d] - W.k[d]
		var repos := atan2(Vector2(r.x, r.z).dot(Vector2(sin(TAU * d / 8.0), cos(TAU * d / 8.0))), maxf(-r.y, 0.01))
		voulu[8 + d] = clampf(_repousse(pts, k, haut[d][1], r.length() + 0.05) - repos, -0.35 * clampf(_jupe_h[d], 0.0, 1.0), 1.6) + maxf(0.0, -elan.dot(haut[d][1])) * 0.05
	for d in 8:
		voulu[8 + d] = maxf(voulu[8 + d], 0.45 * maxf(voulu[8 + (d + 7) % 8], voulu[8 + (d + 1) % 8]))
	for d in 8:
		_jupe_h[8 + d] = lerpf(_jupe_h[8 + d], voulu[8 + d], 1.0 - exp(-delta * (30.0 if voulu[8 + d] > _jupe_h[8 + d] else 7.0)))
		var axe: Vector3 = Vector3.UP.cross(haut[d][1])
		var q := Quaternion(axe.normalized(), -_jupe_h[8 + d]) * lacet
		sq.set_bone_pose_rotation(n0 + 8 + d, ((haut[d][4] as Quaternion).inverse() * q).normalized())


## L'angle, depuis la verticale, que doit prendre une étoffe accrochée en w pour passer devant ces points, du côté s.
static func _repousse(pts: Array, w: Vector3, s: Vector3, long: float) -> float:
	var r := -1.0
	var cote := Vector3.UP.cross(s)
	for e in pts:
		var v: Vector3 = e[0] - w
		var l := absf(v.dot(cote))
		if l > 0.24:
			continue
		var ray := float(e[1])
		var x := v.dot(s) + ray
		var y := -v.y
		if (y < 0.02 and x < 0.12) or x < -0.25 or Vector2(x, y).length() > long + 0.12:
			continue
		# l'étoffe tendue est tangente à la jambe : un peu plus haut que son point le plus avancé
		var centre := Vector2(x - ray, y)
		var angle := maxf(atan2(x, y), atan2(centre.x, centre.y) + asin(clampf(ray / maxf(centre.length(), ray), 0.0, 1.0))) if y > 0.05 else atan2(x, y)
		r = maxf(r, angle * (1.0 if l < 0.11 else 1.0 - (l - 0.11) / 0.13))
	return r


## Où est le creux de la main (repère du personnage), et comment l'avant-bras est tourné.
func main_(cote: String) -> Transform3D:
	var t := _S * sq.get_bone_global_pose(_os["main_" + cote])
	var q: Quaternion = _G.get("avant_bras_" + cote, Quaternion.IDENTITY) * (_M["avant_bras_" + cote] as Quaternion)
	return Transform3D(Basis(q), t.origin + q * Vector3(0, -_longueur_main, 0))


func montrer_tete(oui: bool) -> void:
	if aleas:
		# cheveux, yeux et capuche ne font plus que leur ombre
		(sq.get_node("tete") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sq.set_bone_pose_scale(_os.tete, Vector3.ONE if oui else Vector3.ONE * 0.001)


func serrer(oui: bool) -> void:
	var v := 1.15 if oui else 0.3
	if v == _serre:
		return
	_serre = v
	for d in _doigts:
		sq.set_bone_pose_rotation(d[0], Quaternion(d[2], v) * d[1])


## Montre ou cache une pièce détachée (« cape », « sacoche »…) ; rend vrai si le modèle l'a.
func piece(nom: String, visible_: bool) -> bool:
	var n := sq.get_node_or_null(nom) as Node3D
	if n:
		n.visible = visible_
	return n != null


## Teinte les tissus (jamais la peau) : assez pour que deux passants ne se ressemblent pas.
func teindre(c: Color) -> void:
	for m: MeshInstance3D in ModelesPrives._maillages(self):
		for i in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null or not ["cloth", "armor", "outfit", "tissu", "vet"].any(func(x): return base.resource_name.to_lower().contains(x)):
				continue
			var cle := "%s|%s|%s" % [base.get_instance_id(), c.to_html(false), 0]
			if not _mat.has(cle):
				var d := base.duplicate() as StandardMaterial3D
				d.albedo_color = c
				_mat[cle] = d
			m.set_surface_override_material(i, _mat[cle])
