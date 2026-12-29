extends Node
## Kits de Quaternius : pièces, matières, habit des maisons de la ville, objets de la rue.
## Lancer : godot --headless res://tests/test_kits.tscn
var bons := 0
var total := 0


func ok(nom: String, cond: bool, detail := "") -> void:
	total += 1
	bons += 1 if cond else 0
	print("  %s    %s%s" % ["OK" if cond else "ÉCHEC", nom, "" if detail == "" else "  (%s)" % detail])


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	print("== Pièces et matières")
	ok("Les kits sont là", Kits.disponible())
	var p := Kits.piece("Wall_Plaster_Straight")
	ok("Une pièce : sommets, normales, dépliage, triangles", p.v.size() == p.n.size() and p.v.size() == p.u.size() and p.i.size() % 3 == 0 and p.i.size() > 0)
	var h := -INF
	var l := 0.0
	for q in p.v:
		h = maxf(h, q.y)
		l = maxf(l, absf(q.x))
	ok("Un mur du kit tombe sur la grille : 2 m de large, un étage de haut", is_equal_approx(l, 1.0) and h > 2.99 and h < 3.2, "%.2f x %.2f" % [l * 2.0, h])
	var bois := Kits.matiere_de(FormesBatiments.COULEURS.poteau)
	var pierre := Kits.matiere_de(FormesBatiments.COULEURS.pierre)
	ok("Une couleur de bois prend du bois, une pierre de la pierre", bois[0] == Kits.BOIS and pierre[0] == Kits.APPAREIL, "%s %s" % [bois[0], pierre[0]])
	var a := Kits.Assemblage.new()
	a.boite(Vector3.ONE, Transform3D(), Kits.APPAREIL, Color.WHITE, true)
	var dehors := true
	for k in range(0, a.i.size(), 3):
		var A := a.v[a.i[k]]
		var N := (a.v[a.i[k + 2]] - A).cross(a.v[a.i[k + 1]] - A)
		dehors = dehors and N.dot(A) > 0.0 and a.n[a.i[k]].dot(A) > 0.0
	ok("Les faces d'une boîte regardent dehors", dehors and a.i.size() == 36)

	print("== Habit des maisons")
	var monde: Monde = Donnees.monde
	var bats := Capitale.batiments_ville(monde)
	ok("La ville a ses maisons", bats.size() > 50, str(bats.size()))
	var plans := {}
	for s in bats:
		plans[s.plan] = s
	var manque := []
	var lourds := []
	var tri := 0
	for nom in plans:
		var s: Dictionary = plans[nom]
		var m := HabitVille.assembler(s, s.modules)
		var loin := HabitVille.assembler(s, s.modules, true)
		if m.get_surface_count() != 1 or loin.get_surface_count() != 1:
			manque.append(nom)
			continue
		var n := m.surface_get_array_index_len(0) / 3
		tri += n
		if n > 26000 or loin.surface_get_array_index_len(0) / 3 > n / 5:
			lourds.append([nom, n, loin.surface_get_array_index_len(0) / 3])
	ok("Chaque plan de la ville s'habille, de près et de loin, en une seule surface", manque.is_empty(), "%s ; %d plans, %d triangles en moyenne" % [manque, plans.size(), tri / maxi(plans.size(), 1)])
	ok("Aucun n'est trop lourd", lourds.is_empty(), str(lourds))
	var e: Dictionary = plans["rue_etroite"]
	var cases := HabitVille.cases_de(e)
	var mal := 0
	for m in e.modules:
		if str(m.t).begins_with("mur_"):
			var d := HabitVille._dehors(m, cases)
			var pose := HabitVille._pose_mur(e, m, d)
			var devant := pose * Vector3(0, 0, 0.5)
			mal += 1 if absf(devant.x) < float(e.w) - 0.01 and absf(devant.z) < float(e.d) - 0.01 else 0
	ok("Les façades sont tournées vers la rue", mal == 0, str(mal))
	var halle: Dictionary = plans["rue_halle"]
	var portiques: Array = halle.modules.filter(func(m): return str(m.t) == "portique")
	var murees: Array = portiques.map(func(m):
		var q: Dictionary = m.duplicate()
		q.t = "mur_planches"
		return q)
	var ouverte := _aire_verticale(HabitVille.assembler(halle, portiques))
	var fermee := _aire_verticale(HabitVille.assembler(halle, murees))
	ok("La halle du marché reste ouverte", portiques.size() > 8 and ouverte < fermee * 0.4, "%.0f m² de poteaux, %.0f si elle était murée" % [ouverte, fermee])
	ok("Hors de la ville, rien ne change", not HabitVille.pour({"id": 12, "x": 700.0, "z": 700.0, "modules": []}))

	print("== Objets de la rue")
	var L := DecorVille.liste(monde)
	ok("Des objets le long des rues, des étals sous la halle, des réserves dans les cours", L.filter(func(r): return not r.has("b")).size() > 12 and L.filter(func(r): return r.has("b")).size() > 6, "%d groupes" % L.size())
	var pieces := true
	var dedans := []
	for r in L:
		for q in r.l:
			pieces = pieces and Kits.existe(q[0])
			var o := Vector2(r.x, r.z) + Vector2(q[1], q[3]).rotated(-float(r.a))
			if str(q[0]).begins_with("FarmCrate") or is_finite(r.sol):
				continue
			for s in bats:
				if Batiments.distance(s, o.x, o.y) <= 0.02:
					dedans.append([q[0], s.nom])
	ok("Toutes les pièces existent", pieces)
	ok("Aucun objet dans un mur", dedans.is_empty(), str(dedans))
	var bat := Batiments.new()
	Capitale.installer(bat)
	var avant: int = bat.murs_fixes[0].size()
	Capitale.installer(bat, monde)
	ok("Étals et charrettes arrêtent le pas", bat.murs_fixes[0].size() == avant + 4 * L.filter(func(r): return r.has("b")).size())
	print("\nKITS %d/%d en %.1f s : %s" % [bons, total, (Time.get_ticks_msec() - t0) / 1000.0, "OK" if bons == total else "ÉCHEC"])
	get_tree().quit(0 if bons == total else 1)


## Surface des faces verticales, pour savoir si un côté est fermé.
func _aire_verticale(m: Mesh) -> float:
	var t := m.surface_get_arrays(0)
	var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	var i: PackedInt32Array = t[Mesh.ARRAY_INDEX]
	var s := 0.0
	for k in range(0, i.size(), 3):
		var n := (v[i[k + 1]] - v[i[k]]).cross(v[i[k + 2]] - v[i[k]])
		if absf(n.normalized().y) < 0.2:
			s += n.length() * 0.5
	return s
