class_name ArbreTombe
extends Node3D
## Un arbre qu'on vient d'abattre (2 janvier, demande de Cédric). Il craque et se met à pencher, casse, tombe de plus en plus vite,
## rebondit un peu, puis reste couché quelques instants avant de s'enfoncer dans le sol. Calé sur le son « arbre_tombe » :
## le tronc casse à 1,64 s et touche terre à 2,95 s. Le sens de la chute vient du serveur : tout le monde voit la même.

const CASSE := 1.64
const SOL := 2.95
const RESTE := 25.0                        # secondes couché
const PART := 4.0                          # secondes pour disparaître
const COUPE := 0.36                        # hauteur de la coupe (m, à la taille du modèle) : la souche garde le dessous

static var _troncs := {}                   # modèle/niveau -> maillage coupé
static var _bois: ArrayMesh

var visuel: MondeVisuel
var _place: Transform3D
var _axe: Vector3                          # on tourne autour de cet axe, à plat
var _vers: Vector3
var _fin := 1.4                            # angle final
var _leve := 0.4                           # le tronc couché repose sur sa largeur
var _t := 0.0
var _touche := false
var _haut := 6.0


func _init(v: MondeVisuel, place: Transform3D, modele: String, angle: float, loin: bool) -> void:
	visuel = v
	_place = place
	_vers = Vector3(cos(angle), 0.0, sin(angle))
	_axe = Vector3.UP.cross(_vers).normalized()
	var mi := MeshInstance3D.new()
	mi.mesh = tronc(modele, 1 if loin else 0)
	mi.material_override = Nature.materiau(modele.get_slice("@", 1) if modele.contains("@") else "")
	add_child(mi)
	var s := place.basis.get_scale().y
	_haut = mi.mesh.get_aabb().end.y * s
	var cercle: Array = Donnees.obstacles.modeles.get(modele.get_slice("@", 0), [[0, 0, 0.4]])[0]
	var r: float = float(cercle[2]) * s
	# la coupe : un disque de bois clair, qui suit le tronc
	var d := MeshInstance3D.new()
	d.mesh = coupe()
	d.transform = Transform3D(Basis().scaled(Vector3(float(cercle[2]) * 0.98, 1.0, float(cercle[2]) * 0.98)), Vector3(0, COUPE - 0.005, 0))
	add_child(d)
	# couché, il suit la pente, un peu relevé par ses branches
	var m := visuel.monde
	var o := place.origin
	var loin_ := o + _vers * _haut * 0.7
	var pente := atan2(m.hauteur(loin_.x, loin_.z) - o.y, _haut * 0.7)
	_fin = PI * 0.5 - pente - (0.10 if modele.begins_with("Pine") else 0.15)
	_leve = r * 0.75
	transform = place


func _process(delta: float) -> void:
	_t += delta
	if _t > SOL + RESTE + PART:
		queue_free()
		return
	var a := 0.0
	var y := 0.0
	if _t < CASSE:
		var u := _t / CASSE
		a = 0.075 * u * u + sin(_t * 31.0) * 0.004 * u          # il gémit, et tremble à chaque fibre qui cède
	elif _t < SOL:
		var u := (_t - CASSE) / (SOL - CASSE)
		a = lerpf(0.075, _fin, (exp(2.9 * u) - 1.0) / (exp(2.9) - 1.0))
		y = _leve * smoothstep(0.45, 1.0, u)
	else:
		if not _touche:
			_touche = true
			_impact()
		var v := _t - SOL
		a = _fin - 0.055 * absf(sin(v * 7.5)) * exp(-v * 4.2)
		y = _leve
		if v > RESTE:
			var q := (v - RESTE) / PART
			y -= q * q * (_leve + 2.6)
	var tourne := Basis(_axe, a)
	transform = Transform3D(tourne * _place.basis, _place.origin + Vector3.UP * y)


## Il touche le sol : poussière le long du tronc, feuilles qui volent.
func _impact() -> void:
	var l := _haut * 0.55
	var o := _place.origin + _vers * l + Vector3.UP * 0.4
	o.y = visuel.monde.hauteur(o.x, o.z) + 0.4
	var tourne := Basis(Vector3.UP.cross(_vers), Vector3.UP, _vers).orthonormalized()
	var p := Ambiance.nuage(26, 1.9, Ambiance.matiere("particule", {"trouble": 1.0}), 1.7, {"one_shot": true, "explosiveness": 0.92, "direction": Vector3.UP, "spread": 75.0, "initial_velocity_min": 0.5, "initial_velocity_max": 2.0,
		"damping_min": 1.2, "damping_max": 2.2, "gravity": Vector3(0.1, -0.15, 0.05), "emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(1.1, 0.1, l * 0.8), "angle_max": 360.0,
		"angular_velocity_min": -20.0, "angular_velocity_max": 20.0, "scale_amount_curve": Ambiance.courbe([[0, 0.4], [1, 1.5]]), "color_ramp": Ambiance.degrade([[0.0, Color(0.62, 0.55, 0.44, 0.0)], [0.08, Color(0.62, 0.55, 0.44, 0.42)], [1.0, Color(0.66, 0.6, 0.5, 0.0)]])})
	var f := Ambiance.nuage(46, 3.4, Ambiance.matiere("particule", {"feuille": 1.0}), 0.13, {"one_shot": true, "explosiveness": 0.95, "direction": Vector3.UP, "spread": 60.0, "initial_velocity_min": 1.5, "initial_velocity_max": 4.6,
		"damping_min": 1.0, "damping_max": 2.0, "gravity": Vector3(0.3, -2.1, 0.15), "emission_shape": CPUParticles3D.EMISSION_SHAPE_BOX, "emission_box_extents": Vector3(1.3, 0.6, l * 0.6), "angle_max": 360.0,
		"angular_velocity_min": -200.0, "angular_velocity_max": 200.0, "scale_amount_min": 0.6, "scale_amount_max": 1.3, "color": visuel.ambiance.feuilles.color, "color_ramp": Ambiance.degrade([[0.0, Color.WHITE], [0.8, Color.WHITE], [1.0, Color(1, 1, 1, 0)]])})
	for n in [p, f]:
		n.transform = Transform3D(tourne, o)
		visuel.add_child(n)
		n.emitting = true
		visuel.get_tree().create_timer(4.5).timeout.connect(n.queue_free)


## Le modèle sans son pied : ce qui est sous la coupe est ramené à la coupe.
static func tronc(modele: String, niveau: int) -> ArrayMesh:
	var cle := "%s/%d" % [modele.get_slice("@", 0), niveau]
	if not _troncs.has(cle):
		var a := Nature.tableaux(modele, niveau)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in V.size():
			if V[i].y < COUPE:
				V[i].y = COUPE
		a[Mesh.ARRAY_VERTEX] = V
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.custom_aabb = m.get_aabb().grow(0.2)
		_troncs[cle] = m
	return _troncs[cle]


static func coupe() -> ArrayMesh:
	if _bois == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 12:
			for z in [[0.0, 0.62, Color("d9b98a"), Color("d3b07e")], [0.62, 1.0, Color("c79e69"), Color("a67c4e")]]:
				var p := []
				for x in [[z[0], k], [z[1], k], [z[1], k + 1], [z[0], k + 1]]:
					p.append(Vector3(cos(TAU * x[1] / 12.0) * x[0], 0.0, sin(TAU * x[1] / 12.0) * x[0]))
				for i in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.DOWN)
					st.set_color(z[2] if i in [0, 3] else z[3])
					st.add_vertex(p[i])
		_bois = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		_bois.surface_set_material(0, m)
	return _bois
