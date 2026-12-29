class_name Oeuvres
extends RefCounted
## Les œuvres dessinées point par point (lot 7 du 29/12) : règles communes au client et au serveur, et forme des données.
## Une œuvre : {g: "tableau" | "tapis" | "relief", w, h, px (texte : octets compressés, base 64), titre, auteur, cle, fini}.
## Un point vaut 255 s'il est nu (toile vierge) ; sinon un numéro de couleur (tableau, tapis) ou une profondeur (relief).
## Doc : docs/art.md

const NU := 255


static func A() -> Dictionary:
	return Donnees.art


static func vide(w: int, h: int) -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(w * h)
	p.fill(NU)
	return p


static func ecrire(px: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(px.compress(FileAccess.COMPRESSION_DEFLATE))


## Les points d'une œuvre (vide si le texte est abîmé ou n'a pas la bonne taille).
static func lire(texte: String, w: int, h: int) -> PackedByteArray:
	if texte.length() > 60000:
		return PackedByteArray()
	var brut := Marshalls.base64_to_raw(texte)
	if brut.is_empty():
		return PackedByteArray()
	var p := brut.decompress(w * h, FileAccess.COMPRESSION_DEFLATE)
	return p if p.size() == w * h else PackedByteArray()


## Dimensions réelles, en mètres.
static func taille(o: Dictionary) -> Vector2:
	var c := float(A().genres[o.g].cm_par_point) / 100.0
	return Vector2(int(o.w), int(o.h)) * c


## La plus grande valeur permise à ce niveau : couleurs connues (liste) ou profondeur.
static func couleurs(niveau: float) -> Array:
	var res := []
	for k in A().palette.size():
		if niveau >= float(A().palette[k].niveau):
			res.append(k)
	return res


static func profondeur_max(niveau: float) -> int:
	var G: Dictionary = A().genres.relief
	var p := 1
	for k in G.profondeurs.size():
		if niveau >= float(G.niveaux_profondeur[k]):
			p = int(G.profondeurs[k])
	return p


## Vérifie un dessin : "" s'il est permis à ce niveau. Ce qui était déjà peint reste permis (`avant`).
static func refus(g: String, px: PackedByteArray, niveau: float, avant: PackedByteArray) -> String:
	var permis := PackedByteArray()
	permis.resize(256)
	permis[NU] = 1
	if g == "relief":
		for k in profondeur_max(niveau) + 1:
			permis[k] = 1
	else:
		for k in couleurs(niveau):
			permis[k] = 1
	for i in px.size():
		if permis[px[i]] == 0 and (avant.size() != px.size() or avant[i] != px[i]):
			return "Tu ne sais pas encore creuser si profond." if g == "relief" else "Tu ne sais pas encore préparer cette couleur."
	return ""


static func changes(px: PackedByteArray, avant: PackedByteArray) -> int:
	var n := 0
	for i in px.size():
		if px[i] != avant[i]:
			n += 1
	return n


static func nom(o: Dictionary) -> String:
	var t := str(o.get("titre", ""))
	return "« %s »" % t if t != "" else "%s (%d × %d)" % [str(A().genres[o.g].nom).to_lower(), int(o.w), int(o.h)]
