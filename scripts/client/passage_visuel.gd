class_name PassageVisuel
extends RefCounted
## Le bout d'un chemin, là où l'on passe sur une autre carte : deux bornes de pierre et un poteau indicateur. Le même dans le mode
## créatif et en jeu. L'élément {g: « passage »} regarde vers dehors : a (degrés), comme une entrée de mine.

static func creer(e: Dictionary, monde: Monde, vers: String) -> Node3D:
	var n := Node3D.new()
	var x := float(e.x)
	var z := float(e.z)
	var mine := bool(e.get("mine", false))                       # au fond d'une galerie, le sol est plat
	n.position = Vector3(x, float(e.get("y", 0.0)) if mine else monde.hauteur(x, z), z)
	n.rotation.y = deg_to_rad(float(e.get("a", 0.0)))
	var larg := float(e.get("larg", 6.0))
	var a := Kits.Assemblage.new()
	var sol := func(lx: float, lz: float) -> float:
		if mine:
			return 0.0
		var v := n.basis * Vector3(lx, 0, lz)
		return monde.hauteur(x + v.x, z + v.z) - n.position.y
	for sg in [-1.0, 1.0]:                                       # les bornes
		var lx: float = sg * (larg * 0.5 + 0.35)
		var y: float = sol.call(lx, 0.0)
		FormesMurs.pilier(a, Vector2(lx, 0), 0.0, 0.52, y - 0.5, y + 1.05, Kits.APPAREIL, FormesMurs.PIERRE, true)
	var px := larg * 0.5 + 1.15                                  # le poteau, à main droite quand on sort
	var py: float = sol.call(px, 0.45)
	a.poutre(Vector3(0.15, 3.0, 0.15), Transform3D(Basis(), Vector3(px, py + 1.1, 0.45)), true)
	a.poutre(Vector3(0.24, 0.08, 0.24), Transform3D(Basis(), Vector3(px, py + 2.62, 0.45)), true)
	var t := titre(e, vers)
	var L := clampf(0.5 + t.length() * 0.105, 1.5, 3.4)
	a.poutre(Vector3(L, 0.42, 0.06), Transform3D(Basis(), Vector3(px - L * 0.28, py + 2.1, 0.56)), true, Color(1.12, 1.06, 0.95))
	for k in 2:                                                  # la pointe, vers le chemin
		a.poutre(Vector3(0.30, 0.14, 0.06), Transform3D(Basis(Vector3.BACK, (0.62 if k == 0 else -0.62)), Vector3(px - L * 0.78 - 0.10, py + 2.1 + (0.10 if k == 0 else -0.10), 0.56)), true, Color(1.12, 1.06, 0.95))
	var mi := MeshInstance3D.new()
	mi.mesh = a.maillage()
	mi.material_override = Kits.materiau()
	n.add_child(mi)
	n.add_child(ParcellesVisuel.ecrire(t, 30, Vector3(px - L * 0.28, py + 2.1, 0.60), L - 0.1, Color("2a1d10")))
	return n


static func titre(e: Dictionary, vers: String) -> String:
	return vers if vers != "" else (str(e.get("nom", "")) if str(e.get("nom", "")) != "" else "Chemin sans but")
