class_name Crochetage
extends RefCounted
## Crochetage, côté serveur (1er janvier). Le joueur voit et entend sa serrure sans délai ; il envoie ses gestes (Serrures.coder), et
## le serveur refait chaque pas avec le même calcul : c'est lui qui dit si la serrure cède, si le crochet casse, et qui entend.
## Le bruit porte à une certaine distance : les joueurs à portée l'entendent pour de vrai, les gardes viennent voir.
## Données : donnees/p31_serrures.json. Doc : docs/crochetage.md. Tests : tests/test_crochetage.gd

var sim: Simulation
var sessions := {}                  # id du joueur -> {L, E, quoi, id, k, n, uid, pos, credit, t, etude}
var _repos := {}                    # clé du joueur -> moment où il peut recommencer
var _entendu := {}                  # id du joueur qui entend -> prochain message écrit
var _sons := {}                     # id du joueur qui entend -> prochain son


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func R() -> Dictionary:
	return Donnees.serrures.reglages


# ================================================================ ce qu'on a en main
## Le meilleur crochet de son sac : l'exemplaire, ou {}.
static func crochet(inventaire: Dictionary) -> Dictionary:
	var mieux := {}
	for e in Inventaire.exemplaires(inventaire):
		if Serrures.D().crochets.has(e.o) and (mieux.is_empty() or float(Serrures.D().crochets[e.o].solide) > float(Serrures.D().crochets[mieux.o].solide)):
			mieux = e
	return mieux


static func maitrise(j: Dictionary, n: int) -> Dictionary:
	return Serrures.maitrise(n, float(j.niveaux.get("maraudage", 0.0)), Attributs.niveau(j, "dexterite"), Attributs.niveau(j, "perception"))


## La serrure d'un coffre : {n, s}. Sans serrure posée, celle d'origine, en bois.
static func serrure_de(s: Dictionary) -> Dictionary:
	return s.get("serrure", {"n": 1, "s": 700000 + int(s.id)})


static func est_coffre(s: Dictionary) -> bool:
	return s.get("type", "") == "coffre" or Donnees.meubles.types.get(s.get("type", ""), {}).get("usage", "") == "rangement"


## Peut-il l'ouvrir sans crochet ? (propriétaire, droit sur la parcelle, clé, ou serrure qu'il vient de crocheter)
func acces(j: Dictionary, s: Dictionary) -> bool:
	if s.get("proprio", "") == j.cle or Cadastre.droit(sim.prevot.cad.en(Vector2(float(s.x), float(s.z))), j.cle, "coffres"):
		return true
	if s.has("serrure") and Portes.a_la_cle(j.inventaire, int(s.serrure.s)):
		return true
	return float(s.get("crochete", {}).get(j.cle, -1.0)) > sim.temps


## Un joueur est-il là pour défendre son bien ? Réglage : proprietaire_absent.
func _protege(proprio: String) -> bool:
	return not R().get("proprietaire_absent", false) and proprio != "" and proprio != Cadastre.VILLE and sim.joueur_par_cle(proprio).is_empty()


# ================================================================ commencer, finir
func commencer(j: Dictionary, quoi: String, id: int, k := -1) -> String:
	if sessions.has(int(j.id)):
		arreter(j)
	if int(j.get("monte", 0)) != 0 or j.has("barque") or j.has("chute"):
		return "Pas dans cette position."
	if sim.temps < float(_repos.get(j.cle, 0.0)):
		return "Laisse-toi le temps de souffler."
	var c := crochet(j.inventaire)
	if c.is_empty() and quoi != "essai":
		return "Il te faut un crochet (à l'établi : 1 bois ; à la forge : en fer)."
	var s := {"quoi": quoi, "id": id, "k": k, "uid": int(c.get("u", 0)), "pos": j.pos, "credit": 30.0, "t": sim.temps, "etude": quoi in ["etude", "essai"]}
	var graine := 0
	var titre := ""
	match quoi:
		"porte":
			var x := sim.portes._porte(j, id, k)
			if x.is_empty():
				return "C'est trop loin."
			var e := Portes.etat(x[0], x[1])
			if not e.get("v", false):
				return "Cette porte n'est pas fermée à clé."
			if _protege(Cadastre.maitre_etage(x[0], int(x[1].n))):
				return "Personne n'est là pour défendre cette maison : tu n'y toucheras pas."
			s.n = int(e.get("n", 1))
			graine = int(e.s)
			titre = str(x[0].get("nom", "Porte"))
		"coffre":
			var m: Dictionary = sim.structures.get(id, {})
			if m.is_empty() or not est_coffre(m):
				return "Il n'y a rien à crocheter ici."
			if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(m.x), float(m.z))) > float(R().portee) + 0.5 or int(m.get("etage", 0)) != int(j.get("etage", 0)):
				return "C'est trop loin."
			if acces(j, m):
				return "Tu peux déjà l'ouvrir."
			if _protege(str(m.get("proprio", ""))):
				return "Son propriétaire n'est pas là pour le défendre : tu n'y toucheras pas."
			s.n = int(serrure_de(m).n)
			graine = int(serrure_de(m).s)
			titre = Donnees.nom_objet(str(m.get("ex", {}).get("o", "")))
		"etude":                                       # une serrure de son sac, sur les genoux
			var z := Inventaire.trouver(j.inventaire, id)
			if z.is_empty() or Serrures.de_l_objet(str(z.o)) == 0:
				return "Tu n'as pas cette serrure."
			s.n = Serrures.de_l_objet(str(z.o))
			graine = int(z.get("num", z.u))
			titre = "Pour s'exercer"
		"essai":                                       # /mj crochet 3
			s.n = clampi(k, 0, Serrures.D().niveaux.size() - 1)
			graine = id
			titre = "Essai"
		_:
			return ""
	var outil: Dictionary = (Serrures.D().crochets[c.o] if not c.is_empty() else Serrures.D().crochets.Item_Out_CrochetFer).duplicate()
	outil.solide = float(outil.solide) * (0.75 + 0.25 * Inventaire.effet(str(c.get("q", "correcte")), "force"))
	var m_ := maitrise(j, int(s.n))
	s.L = Serrures.creer(graine, int(s.n), m_, outil)
	s.E = Serrures.depart(s.L)
	sessions[int(j.id)] = s
	sim.montrer_geste(j, "crochete")
	sim.reseau.vers(j.id, "s_evenement", [{"t": "crochetage", "graine": graine, "n": int(s.n), "m": m_, "outil": outil, "objet": str(c.get("o", "Item_Out_CrochetFer")), "titre": titre, "etude": s.etude, "couvre": couvre(j.pos), "sombre": _sombre(j)}])
	return ""


func arreter(j: Dictionary, pourquoi := "") -> void:
	if not sessions.has(int(j.id)):
		return
	sessions.erase(int(j.id))
	if str(j.get("geste", "")) == "crochete":
		j.geste_fin = sim.temps
	sim.reseau.vers(j.id, "s_evenement", [{"t": "crochetage_fin", "ok": false, "texte": pourquoi}])


func oublier(id: int) -> void:
	sessions.erase(id)


## Les gestes du joueur : 4 octets par trentième de seconde, jamais plus vite que le temps.
func gestes(j: Dictionary, b: PackedByteArray) -> void:
	var s: Dictionary = sessions.get(int(j.id), {})
	if s.is_empty():
		return
	for k in mini(b.size() / 4, 90):
		if float(s.credit) < 1.0:
			return arreter(j, "Tes gestes vont plus vite que le temps.")
		s.credit -= 1.0
		var g := Serrures.decoder(b, k)
		for e in Serrures.pas(s.L, s.E, g[0], g[1], g[2]):
			_entendre(j, s, e)
			if not sessions.has(int(j.id)):
				return
		if s.E.fini != "":
			return _finir(j, s)


func _finir(j: Dictionary, s: Dictionary) -> void:
	sessions.erase(int(j.id))
	j.geste_fin = sim.temps
	var c := Inventaire.trouver(j.inventaire, int(s.uid))
	var ok: bool = s.E.fini == "ouverte"
	var texte := ""
	_repos[j.cle] = sim.temps + (0.5 if ok else float(R().attente_s))
	if not ok:
		if s.quoi != "essai" and not c.is_empty():
			sim.retirer_exemplaire(j.inventaire, int(c.u))
		texte = "Le crochet a cassé net dans la serrure."
	elif not c.is_empty():
		sim.user(j, c)
	var N := Serrures.niveau(int(s.n))
	if s.quoi != "essai":
		sim.pratiquer(j, "crocheter", 1.0 if ok else 0.4)
		var xp := float(N.xp) * (1.0 if ok else 0.25)
		if s.etude:
			xp *= float(R().xp_etude) if float(j.niveaux.get("maraudage", 0.0)) < float(R().xp_plafond_etude) else 0.05
		if Progression.gagner(j.niveaux, j.talents, "maraudage", 3.0 * xp * sim.facteur_progression(j)):
			sim._message(j, "Tu progresses en maraudage : te voilà %s." % Progression.titre(j.niveaux.maraudage).to_lower(), "info")
	match s.quoi:
		"porte":
			var x := sim.portes._porte(j, int(s.id), int(s.k))
			if not x.is_empty():
				var e := sim.portes._ecrire(x[0], x[1])
				e.r = int(e.get("r", 0)) + 1
				if ok:
					e.erase("v")
					sim.portes._annoncer(x[0], x[1])
					texte = "La serrure cède."
				sim.journal.emit("crochetage : %s, porte de %s, %s" % [j.pseudo, x[0].get("nom", "?"), s.E.fini])
		"coffre":
			var m: Dictionary = sim.structures.get(int(s.id), {})
			if not m.is_empty():
				m.rayures = int(m.get("rayures", 0)) + 1
				if ok:
					if not m.has("crochete"):
						m.crochete = {}
					m.crochete[j.cle] = sim.temps + float(R().coffre_ouvert_s)
					texte = "Le coffre s'ouvre. Fais vite."
				sim.journal.emit("crochetage : %s, coffre de %s, %s" % [j.pseudo, m.get("par", "?"), s.E.fini])
		_:
			if ok:
				texte = "Ouverte en %d secondes." % roundi(int(s.E.pas) / float(Serrures.TPS))
	sim.reseau.vers(j.id, "s_evenement", [{"t": "crochetage_fin", "ok": ok, "casse": not ok, "texte": texte}])
	if ok and s.quoi == "coffre":
		sim._action_ext(j, "ouvrir_reserve", [int(s.id)])


# ================================================================ le bruit
## Ce qui couvre le bruit autour de là : la pluie, l'orage, la cloche ; la nuit, au contraire, tout s'entend mieux.
func couvre(pos: Vector3) -> float:
	var A: Dictionary = Donnees.serrures.ambiance
	var f := float(A.get(sim.meteo.actuelle, 1.0))
	if cloche(pos):
		f *= float(A.cloche)
	if Lumieres.il_fait_nuit(Regles.heure(sim.temps, float(sim.R.duree_jour)), sim.climat_public()):
		f *= float(A.nuit)
	return f


## La cloche sonne trois coups à 6 h, midi et 18 h : le bon moment pour forcer.
func cloche(pos: Vector3) -> bool:
	for m in Donnees.capitale.get("monuments", []):
		if m.type == "clocher" and Vector2(pos.x, pos.z).distance_to(Vector2(float(m.x), float(m.z))) < 260.0:
			var h := Regles.heure(sim.temps, float(sim.R.duree_jour))
			for x in [6.0, 12.0, 18.0]:
				var s: float = (h - float(x)) / 24.0 * float(sim.R.duree_jour)
				if s >= 0.0 and s < 9.0:
					return true
	return false


func _sombre(j: Dictionary) -> float:
	if Lumieres.torche_allumee(j) or sim.lumieres.feu_proche(j.pos, 6.0):
		return 0.0
	return 1.0 if Lumieres.il_fait_nuit(Regles.heure(sim.temps, float(sim.R.duree_jour)), sim.climat_public()) or int(j.get("etage", 0)) < 0 else 0.0


func _entendre(j: Dictionary, s: Dictionary, e: Array) -> void:
	if s.etude:
		return
	bruit(j, str(e[0]), float(e[2]) * couvre(j.pos))


## Un bruit de serrure, entendu à `rayon` mètres.
func bruit(j: Dictionary, nom: String, rayon: float) -> void:
	var ici: Vector3 = j.pos
	for q in sim.joueurs.values():
		if q.id == j.id:
			continue
		var d := ici.distance_to(q.pos) + 4.0 * absi(int(q.get("etage", 0)) - int(j.get("etage", 0)))
		if q.has("garde"):
			if d < rayon * 2.5 and int(q.garde.get("cible", -1)) < 0 and q.garde.poste != "ronde":
				if not q.garde.has("enquete"):
					sim._chat(q, "dire", ["Qui va là ?", "Hein ? C'était quoi, ce bruit ?", "Montre-toi !"][randi() % 3])
				q.garde.enquete = {"x": ici.x, "z": ici.z, "fin": sim.temps + float(R().garde_cherche_s)}
			continue
		if q.get("pnj", false) or d > rayon:
			continue
		if sim.temps >= float(_sons.get(q.id, 0.0)):
			_sons[q.id] = sim.temps + 0.12
			sim.reseau.vers(q.id, "s_evenement", [{"t": "bruit", "son": nom, "p": ici, "f": snappedf(1.0 - d / maxf(rayon, 0.1), 0.01)}])
		if rayon >= 3.0 and sim.temps >= float(_entendu.get(q.id, 0.0)):
			_entendu[q.id] = sim.temps + 20.0
			sim._message(q, "Tu entends quelqu'un travailler une serrure, %s." % _ou(q.pos, ici), "voix")


static func _ou(de: Vector3, vers: Vector3) -> String:
	var d := Vector2(vers.x - de.x, vers.z - de.z)
	if d.length() < 2.5:
		return "tout contre toi"
	return "vers " + ["l'est", "le sud-est", "le sud", "le sud-ouest", "l'ouest", "le nord-ouest", "le nord", "le nord-est"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]


# ================================================================ chaque seconde
func chaque_seconde() -> void:
	for id in sessions.keys():
		var j: Dictionary = sim.joueurs.get(id, {})
		if j.is_empty():
			sessions.erase(id)
			continue
		var s: Dictionary = sessions[id]
		s.credit = minf(45.0, float(s.credit) + (sim.temps - float(s.t)) * Serrures.TPS * 1.08)
		s.t = sim.temps
		if j.pos.distance_to(s.pos) > 0.7:
			arreter(j, "Tu t'es éloigné de la serrure.")
			continue
		sim.montrer_geste(j, "crochete")
		if s.etude:
			continue
		for g in sim.gardes.gardes():
			if _voit(g, j):
				prendre(j, g)
				break


func _voit(g: Dictionary, j: Dictionary) -> bool:
	if int(g.get("etage", 0)) != int(j.get("etage", 0)):
		return false
	var d := Vector2(j.pos.x - g.pos.x, j.pos.z - g.pos.z)
	if d.length() > float(R().garde_voit):
		return false
	return d.length() < 2.0 or Vector2(sin(float(g.angle)), cos(float(g.angle))).dot(d.normalized()) > 0.2


## Pris sur le fait : les crochets confisqués, une amende, et la réputation qui va avec.
func prendre(j: Dictionary, g: Dictionary) -> void:
	arreter(j, "Un garde t'a vu !")
	sim._chat(g, "crier", "Au voleur ! Lâche cette serrure !")
	var n := 0
	for e in Inventaire.exemplaires(j.inventaire).duplicate():
		if Serrures.D().crochets.has(e.o):
			sim.retirer_exemplaire(j.inventaire, int(e.u))
			n += 1
	var prix := mini(int(j.bourse), int(R().amende))
	j.bourse -= prix
	sim.modifier_karma(j, float(sim.R.karma.vol))
	sim.factions.action(j, "vol")
	_repos[j.cle] = sim.temps + 30.0
	sim._message(j, "%s te prend sur le fait : %s confisqué%s%s." % [g.pseudo, "tes crochets" if n > 1 else "ton crochet", "s" if n > 1 else "", ", et %d bronze d'amende" % prix if prix > 0 else ""], "voix")
	sim.journal.emit("crochetage : %s pris par %s (amende %d)" % [j.pseudo, g.pseudo, prix])


# ================================================================ les traces, les serrures de coffre
## Le maître des lieux remarque les rayures en mettant sa clé.
func remarquer(j: Dictionary, e: Dictionary, cle := "r") -> void:
	var n := int(e.get(cle, 0))
	if n == 0:
		return
	e.erase(cle)
	sim._message(j, "Des rayures fraîches autour de la serrure : quelqu'un l'a travaillée%s." % (", et plus d'une fois" if n > 1 else ""), "voix")


func poser_sur_coffre(j: Dictionary, id: int, n: int) -> String:
	var m: Dictionary = sim.structures.get(id, {})
	if m.is_empty() or not est_coffre(m) or Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(m.x), float(m.z))) > 3.0:
		return "Approche-toi du coffre."
	if m.get("proprio", "") != j.cle:
		return "Ce n'est pas à toi."
	var l := Inventaire.exemplaires(j.inventaire).filter(func(e): return Serrures.de_l_objet(str(e.o)) == n and n > 0)
	if l.is_empty():
		return "Tu n'as pas cette serrure."
	m.serrure = {"n": n, "s": int(l[0].num)}
	m.erase("crochete")
	sim.retirer_exemplaire(j.inventaire, int(l[0].u))
	for c in Inventaire.exemplaires(j.inventaire, Portes.CLE):
		if int(c.get("num", 0)) == int(m.serrure.s):
			c.de = Donnees.nom_objet(str(m.get("ex", {}).get("o", "")))
	sim.montrer_geste(j, "marteau")
	sim._message(j, "%s posée (n° %d). Qui a la clé ouvre ce coffre." % [Serrures.niveau(n).nom, int(m.serrure.s)], "info")
	return ""
