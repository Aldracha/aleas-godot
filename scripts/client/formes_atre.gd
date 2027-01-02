class_name FormesAtre
extends RefCounted
## Le dessin des cheminées (la place vient d'Atres) : conduit d'étage en étage, conduit couché sous les combles, souche de toit. Le foyer
## lui-même est un modèle du jeu, « cheminee » (Formes). Les maisons de la ville l'habillent de pierres (HabitVille) ; celles des joueurs
## gardent leurs couleurs simples.

const PIERRE := Color("8f8b82")
const CLAIRE := Color("a19d93")


## Le pied de la cheminée à la hauteur y, dans le repère du bâtiment : x le long du mur, z vers la pièce.
static func pose(t: Dictionary, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(t.d.x, t.d.y)), Vector3(t.o.x, y, t.o.y))


## Où le conduit quitte le mur, et où il finit ; le rectangle [x0, x1, z0, z1] qu'il occupe à une hauteur donnée.
static func _coude(t: Dictionary) -> float:
	return float(t.ye) - (0.0 if int(t.niveaux) == 1 else 1.3)


static func _rect(t: Dictionary, y: float) -> Array:
	var q: Vector3 = pose(t, 0.0).affine_inverse() * Vector3(t.sortie.x, 0, t.sortie.y)
	var u := clampf((y - _coude(t)) / maxf(0.01, _fin(t) - _coude(t)), 0.0, 1.0)
	var x := lerpf(0.0, q.x, u)
	var z := lerpf(Atres.PROFOND_C * 0.5, q.z, u)
	var l := lerpf(0.40, 0.33, u)                         # il s'amincit en montant, pour rester sous les tuiles
	var p := lerpf(0.21, 0.12, u)
	return [x - l, x + l, z - p, z + p]


static func _fin(t: Dictionary) -> float:
	return maxf(float(t.ye) + 0.1, float(t.yf) - 0.35)


## Le conduit à l'étage n (1 et plus).
static func etage(t: Dictionary, n: int) -> Array:
	var et: float = float(Donnees.construction.reglages.etage)
	var sol := n * et
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Formes._prim(st, Formes._boite(Vector3(0.90, 0.16, 0.47)), Transform3D(Basis(), Vector3(0, sol + 0.08, 0.235)), CLAIRE, 0.02)
	var coude := _coude(t) if n == int(t.niveaux) - 1 else sol + et
	if coude > sol + 0.01:
		Formes._prim(st, Formes._tronc(_rect(t, sol), _rect(t, coude), sol, coude), Transform3D(), PIERRE)
	if coude < sol + et - 0.01:
		Formes._prim(st, Formes._tronc(_rect(t, coude), _rect(t, t.ye), coude, t.ye), Transform3D(), PIERRE)
	return _fini(st)


## Le conduit sous les combles, rangé avec le toit (on le cache avec lui quand on est dans la maison).
static func combles(t: Dictionary) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Formes._prim(st, Formes._tronc(_rect(t, t.ye), _rect(t, _fin(t)), t.ye, _fin(t)), Transform3D(), PIERRE)
	return _fini(st)


## La souche au-dessus du toit, dans le style simple des maisons des joueurs.
static func souche(t: Dictionary) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _rect(t, _fin(t))
	var c := Vector3((r[0] + r[1]) * 0.5, 0, (r[2] + r[3]) * 0.5)
	var bas := float(t.yf) - 1.0
	var haut := haut_souche(t)
	Formes._prim(st, Formes._boite(Vector3(0.86, haut - bas - 0.3, 0.62)), Transform3D(Basis(), c + Vector3(0, (haut - 0.3 + bas) * 0.5, 0)), PIERRE)
	Formes._prim(st, Formes._boite(Vector3(1.0, 0.16, 0.76)), Transform3D(Basis(), c + Vector3(0, haut - 0.24, 0)), CLAIRE, 0.02)
	for x in [-0.2, 0.2]:
		Formes._prim(st, Formes._cyl(0.11, 0.14, 0.26, 8), Transform3D(Basis(), c + Vector3(x, haut - 0.05, 0)), Color("9a5f42"))
		Formes._prim(st, Formes._cyl(0.085, 0.085, 0.02, 8), Transform3D(Basis(), c + Vector3(x, haut + 0.085, 0)), Color("1b1714"))
	return _fini(st)


static func haut_souche(t: Dictionary) -> float:
	return float(t.yf) + 1.05


## Là où sort la fumée, dans le repère du bâtiment.
static func sortie(t: Dictionary) -> Vector3:
	return Vector3(t.sortie.x, haut_souche(t) + 0.1, t.sortie.y)


static func _fini(st: SurfaceTool) -> Array:
	st.generate_normals()
	return st.commit_to_arrays()
