class_name AdminMJ
extends RefCounted
## PALIER 3 — mode MJ : commandes « /mj … » (chat, ou panneau F10), rôles et journal d'audit.
## Deux rôles au-dessus du joueur :
##   - mj : raconter (saison, météo, heure, température, annonces, téléportation). Règle du GDD §8.3 : un MJ ne crée
##     ni monnaie ni objets et ne modifie pas les statistiques des personnages.
##   - test : en plus, régler les personnages pour tester (âge, talents, objets, réputation, jauges, bourse).
##     À réserver aux serveurs de test.
## Qui a quel rôle : en solo, tout le monde est « test » ; sur un serveur, la ligne de commande le dit
## (--mj "Nom1,Nom2", --mj-test, --mj-tous). Avec les comptes Nakama (suite du palier 3), le rôle viendra du compte.

const RANGS := {"joueur": 0, "mj": 1, "test": 2}
const COMMANDES := {
	"aide": ["mj", "/mj aide : cette liste"],
	"qui": ["mj", "/mj qui : les personnages présents et où ils sont"],
	"annonce": ["mj", "/mj annonce <texte> : message à tous les joueurs"],
	"tp": ["mj", "/mj tp <x> <z>  ou  /mj tp <nom> : te déplacer"],
	"couture": ["test", "/mj couture : ouvrir l'atelier de couture ici, sans rien dépenser et avec tous les choix"],
	"crochet": ["test", "/mj crochet <0 à 5> : essayer une serrure (0 loquet, 1 bois, 2 ferrée, 3 fer, 4 maître, 5 trésor)"],
	"carte": ["mj", "/mj carte [nom] : aller sur une autre carte ; sans nom, leur liste"],
	"convoquer": ["mj", "/mj convoquer <nom> : faire venir quelqu'un près de toi"],
	"heure": ["mj", "/mj heure <0-24> : avancer jusqu'à cette heure"],
	"jour": ["mj", "/mj jour [n] : passer au matin suivant (n fois) : cultures, péremption, repas des villageois"],
	"saison": ["mj", "/mj saison <printemps|ete|automne|hiver> : avancer le calendrier jusqu'à cette saison"],
	"meteo": ["mj", "/mj meteo <beau|nuageux|pluie|orage|brouillard|neige|blizzard|auto>"],
	"temperature": ["mj", "/mj temperature <°C|auto> : imposer la température de l'air"],
	"age": ["test", "/mj age <nom|moi> <années> : âge d'un joueur ou d'un villageois"],
	"talent": ["test", "/mj talent <nom|moi> <talent> <niveau> : donne le talent et fixe son niveau"],
	"points": ["test", "/mj points <nom|moi> <n> : points de talent"],
	"attribut": ["test", "/mj attribut <nom|moi> [attribut] [niveau] [progrès %] : sans attribut, affiche les 7 ; ex. /mj attribut moi force 6 50"],
	"reputation": ["test", "/mj reputation <nom|moi> <faction> <valeur> : village_gue, cite_mere, ordre_veilleurs, guilde_marchande, hors_la_loi"],
	"karma": ["test", "/mj karma <nom|moi> <valeur>"],
	"chantier": ["test", "/mj chantier [avancer <heures> | finir | materiaux] : le chantier le plus proche (heures de travail sur l'étape en cours ; finir = tout bâtir ; materiaux = déposer ce qui manque)"],
	"foi": ["mj", "/mj foi <divinité> : les plus dévoués (compte exact) ; /mj foi <divinité> <nom|moi> <score> : fixer (test)"],
	"jauge": ["test", "/mj jauge <nom|moi> <vie|faim|soif|energie> <valeur>"],
	"bourse": ["test", "/mj bourse <nom|moi> <bronze>"],
	"donner": ["test", "/mj donner <nom|moi> <objet> [quantité] [qualité] : ex. /mj donner moi hache de pierre 1 belle"],
	"prevot": ["mj", "/mj prevot <nom|aucun> : confier la charge de prévôt à un joueur (il reçoit la chaîne d'arpenteur et son registre)"],
	"parcelle": ["mj", "/mj parcelle [id] : la parcelle où tu es, ou celle-ci ; /mj parcelle donner <id> <nom> ; /mj parcelle liberer <id>"],
	"impots": ["test", "/mj impots : passer tout de suite les loyers et les impôts de la saison"],
	"miroir": ["test", "/mj miroir [nom] : rouvrir toute l'apparence d'un personnage (sexe, taille, traits…), une fois et gratuitement"],
	"corpulence": ["test", "/mj corpulence <nom|moi> <-100 à 100> : maigre sous -50, fort au-dessus de 50"],
	"attaque": ["mj", "/mj attaque [nombre] : des brigands (5 par défaut, 12 au plus) attaquent la capitale par la porte ; /mj attaque fin : ils s'enfuient"],
}

## Arguments de chaque commande, pour l'autocomplétion (Tab) : un type par position.
const ARGUMENTS := {
	"tp": ["nom"], "convoquer": ["nom"], "saison": [["printemps", "ete", "automne", "hiver"]],
	"meteo": [["beau", "nuageux", "pluie", "orage", "brouillard", "neige", "blizzard", "auto"]], "temperature": [["auto"]],
	"age": ["nom"], "talent": ["nom", "talent"], "points": ["nom"], "attribut": ["nom", "attribut"],
	"reputation": ["nom", "faction"], "karma": ["nom"], "chantier": [["avancer", "finir", "materiaux"]],
	"foi": ["divinite", "nom"], "jauge": ["nom", ["vie", "faim", "soif", "energie"]], "bourse": ["nom"],
	"donner": ["nom", "objet"], "attaque": [["fin", "3", "5", "8", "12"]],
	"miroir": ["nom"], "corpulence": ["nom", ["-60", "0", "60"]],
	"prevot": ["nom"], "parcelle": [["donner", "liberer"]],
}

var sim: Simulation
var roles := {}          # pseudo en minuscules -> rôle (donné par la ligne de commande du serveur)
var role_pour_tous := "" # "test" en solo, ou avec --mj-tous
var audit: Array = []    # [{temps, auteur, commande, resultat}] -> base de données au palier 3


func _init(p_sim: Simulation) -> void:
	sim = p_sim


## Règle les rôles depuis la ligne de commande du serveur : --mj "Nom1,Nom2" [--mj-test] [--mj-tous]
func configurer(noms: String, avec_test: bool, tous: bool) -> void:
	for n in noms.split(",", false):
		roles[n.strip_edges().to_lower()] = "test" if avec_test else "mj"
	if tous:
		role_pour_tous = "test"


## Rôle d'un personnage (jamais fourni par le client).
func role(j: Dictionary) -> String:
	if j.get("pnj", false) or j.get("robot", false):
		return "joueur"
	var r: String = roles.get(str(j.get("pseudo", "")).to_lower(), "joueur")
	if RANGS[role_pour_tous if role_pour_tous != "" else "joueur"] > RANGS[r]:
		r = role_pour_tous
	return r


static func autorise(role_joueur: String, requis: String) -> bool:
	return int(RANGS.get(role_joueur, 0)) >= int(RANGS.get(requis, 99))


## Exécute « /mj … ». Renvoie le texte de réponse (affiché à l'auteur seulement).
func executer(j: Dictionary, texte: String) -> String:
	var mots := Array(texte.strip_edges().split(" ", false))
	if not mots.is_empty() and mots[0] in ["/mj", "mj"]:
		mots.pop_front()
	var cmd: String = str(mots.pop_front()).to_lower() if not mots.is_empty() else "aide"
	var mon_role := role(j)
	var reponse := ""
	if mon_role == "joueur":
		reponse = "Le mode MJ est réservé aux maîtres du jeu."
	elif not COMMANDES.has(cmd):
		reponse = "Commande inconnue. /mj aide pour la liste."
	elif not autorise(mon_role, COMMANDES[cmd][0]):
		reponse = "Cette commande est réservée aux serveurs de test (rôle « test »)."
	else:
		reponse = _faire(j, cmd, mots)
	audit.append({"temps": sim.temps, "auteur": j.get("pseudo", "?"), "commande": cmd + " " + " ".join(mots), "resultat": reponse})
	sim.journal.emit("[MJ] %s : /mj %s %s -> %s" % [j.get("pseudo", "?"), cmd, " ".join(mots), reponse])
	return reponse


func _faire(j: Dictionary, cmd: String, a: Array) -> String:
	match cmd:
		"aide":
			var lignes := []
			for c in COMMANDES:
				if autorise(role(j), COMMANDES[c][0]):
					lignes.append(COMMANDES[c][1])
			return "Rôle : %s.\n%s" % [role(j), "\n".join(lignes)]
		"qui":
			var l := []
			for p in sim.joueurs.values():
				l.append("%s%s (%d, %d), %d ans" % [p.pseudo, " [villageois]" if p.get("pnj", false) else (" [robot]" if p.robot else ""),
					int(p.pos.x), int(p.pos.z), int(sim.vie.age(p))])
			return ", ".join(l)
		"prevot":
			if a.is_empty():
				return "Prévôt : %s." % (sim.prevot.prevot_nom if sim.prevot.prevot_nom != "" else "Maître Anselme (PNJ)")
			return sim.prevot.nommer("" if str(a[0]).to_lower() == "aucun" else (j.pseudo if a[0] == "moi" else " ".join(a)))
		"miroir":
			var c := j if a.is_empty() else cible(j, a)
			return "Je ne vois pas de qui tu parles." if c.is_empty() or c.get("pnj", false) else sim.allure.miroir(c)
		"corpulence":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2 or c.get("apparence", {}).is_empty():
				return COMMANDES.corpulence[1]
			c.corpulence = clampf(float(a[1]), -100.0, 100.0)
			sim.allure.entretenir(c, 0.0)
			return "%s : corpulence %d." % [c.pseudo, int(c.corpulence)]
		"impots":
			sim.prevot.percevoir()
			return "Loyers et impôts perçus. Caisse de la ville : %s." % Donnees.monnaie(sim.prevot.caisse)
		"parcelle":
			var cad: Cadastre = sim.prevot.cad
			if a.size() >= 2 and str(a[0]) in ["donner", "liberer"]:
				var pc: Dictionary = cad.parcelles.get(str(a[1]).to_upper(), {})
				if pc.is_empty():
					return "Parcelle inconnue."
				if a[0] == "liberer":
					if pc.proprio == "":
						return "Elle est déjà à la ville."
					sim.prevot.noter("parcelle %s reprise à %s par décision du maître du jeu." % [pc.id, pc.nom])
					sim.prevot._reprendre(pc, pc.proprio)
					return "La parcelle %s est à la ville." % pc.id
				var nom_p: String = j.pseudo if a.size() < 3 or a[2] == "moi" else " ".join(a.slice(2))
				var cle_p: String = sim.courrier.cle_de(nom_p)
				if cle_p == "":
					return "Aucun personnage de ce nom."
				if pc.proprio != "":
					return "Elle est à %s : libère-la d'abord." % pc.nom
				sim.prevot._attribuer(pc, cle_p, sim.prevot.nom_de(cle_p), "vendue")
				sim.prevot.noter("parcelle %s donnée à %s par décision du maître du jeu." % [pc.id, pc.nom])
				return "La parcelle %s est à %s." % [pc.id, pc.nom]
			var ici: Dictionary = cad.parcelles.get(str(a[0]).to_upper(), {}) if not a.is_empty() else cad.en(Vector2(j.pos.x, j.pos.z))
			if ici.is_empty():
				return "Aucune parcelle ici (zone : %s)." % Cadastre.zone_de(Vector2(j.pos.x, j.pos.z))
			return "Parcelle %s, %s, %d m², %s%s, %s." % [ici.id, ici.zone, int(Cadastre.surface(ici)), Cadastre.STATUTS[ici.statut], "" if ici.nom == "" else " (%s)" % ici.nom, Donnees.monnaie(int(ici.prix))]
		"attaque":
			if a.size() > 0 and str(a[0]) == "fin":
				var n_fuite := sim.faune.fin_attaque()
				return "%d brigand(s) s'enfuient." % n_fuite if n_fuite > 0 else "Aucune attaque en cours."
			var nb := clampi(int(a[0]) if a.size() > 0 and str(a[0]).is_valid_int() else 5, 1, 12)
			sim.faune.lancer_attaque(nb)
			for p in sim.joueurs.values():
				if not p.get("pnj", false):
					sim._message(p, "Des cris montent de la route du gué : des brigands attaquent la capitale !", "alerte")
			return "%d brigands attaquent la capitale par la porte (/mj attaque fin pour les faire fuir)." % nb
		"annonce":
			if a.is_empty():
				return COMMANDES.annonce[1]
			for p in sim.joueurs.values():
				sim._message(p, "Annonce : " + " ".join(a), "voix")
			return "Annonce envoyée."
		"tp":
			if a.size() >= 2 and str(a[0]).is_valid_float() and str(a[1]).is_valid_float():
				return _teleporter(j, Vector2(float(a[0]), float(a[1])))
			var c := cible(j, a)
			return "Personne de ce nom." if c.is_empty() else _teleporter(j, Vector2(c.pos.x + 1.5, c.pos.z), c)
		"couture":
			return sim.couture.ouvrir(j, -1, true)
		"crochet":
			return sim.crochetage.commencer(j, "essai", 1 + randi() % 99999, int(a[0]) if a.size() > 0 and str(a[0]).is_valid_int() else 1)
		"carte":
			var l := Cartes.cles()
			var voulu := Donnees._simplifier(" ".join(a))
			if voulu != "":
				for k in l:
					if k != sim.carte and (k == voulu or Donnees._simplifier(Cartes.titre(k)).contains(voulu)):
						sim.voyage._partants[int(j.id)] = {"vers": k, "arr": "", "x": j.pos.x, "z": j.pos.z, "u": Vector2.ZERO}
						return "En route : %s." % Cartes.titre(k)
			return "%sTu es ici : %s. Les cartes : %s." % ["Pas d'autre carte de ce nom. " if voulu != "" else "", Cartes.titre(sim.carte), ", ".join(l.map(func(k): return Cartes.titre(k)))]
		"convoquer":
			var c := cible(j, a)
			if c.is_empty() or c.get("pnj", false):
				return "Personne de ce nom."
			_teleporter(c, Vector2(j.pos.x + 1.5, j.pos.z), j)
			sim._message(c, "Un maître du jeu t'a fait venir.", "info")
			return "%s est près de toi." % c.pseudo
		"heure":
			if a.is_empty() or not str(a[0]).is_valid_float():
				return COMMANDES.heure[1]
			var h := fposmod(float(a[0]), 24.0)
			var D := float(sim.R.duree_jour)
			var ecart := fposmod(h - Regles.heure(sim.temps, D), 24.0)
			sim.temps += ecart / 24.0 * D
			return "Il est %02d:%02d." % [int(h), int(fmod(h, 1.0) * 60)]
		"jour":
			var n := clampi(int(a[0]) if not a.is_empty() and str(a[0]).is_valid_int() else 1, 1, 30)
			var D := float(sim.R.duree_jour)
			for i in n:
				var jour := Regles.jour(sim.temps, D)
				sim.temps = (jour * 24.0 - 8.0 + 6.05) / 24.0 * D
				sim.village.chaque_seconde()
			return "Matin du jour %d." % Regles.jour(sim.temps, D)
		"saison":
			if a.is_empty() or not str(a[0]) in Calendrier.ORDRE:
				return COMMANDES.saison[1]
			sim.decalage_jours += Calendrier.ecart_vers(sim.jours_calendrier(), str(a[0]))
			return "Nous voici : %s." % Calendrier.texte(sim.jours_calendrier())
		"meteo":
			if a.is_empty():
				return COMMANDES.meteo[1]
			var err := sim.meteo.forcer(str(a[0]).to_lower())
			if err != "":
				return err
			sim.meteo.entretenir()
			return "Météo : %s%s." % [sim.meteo.nom().to_lower(), " (naturelle)" if sim.meteo.forcee == "" else " (imposée)"]
		"temperature":
			if a.is_empty():
				return COMMANDES.temperature[1]
			if str(a[0]) == "auto":
				sim.meteo.temperature_forcee = Meteo.PAS_DE_FORCAGE
				return "Température naturelle."
			if not str(a[0]).is_valid_float():
				return COMMANDES.temperature[1]
			sim.meteo.temperature_forcee = float(a[0])
			return "Température de l'air imposée : %d °C." % int(float(a[0]))
		"age":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2 or not str(a[1]).is_valid_float():
				return COMMANDES.age[1]
			sim.vie.definir_age(c, clampf(float(a[1]), 1.0, 120.0))
			sim.vie.verifier(c)
			return "%s a maintenant %d ans." % [c.pseudo, int(sim.vie.age(c))]
		"talent":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 3 or not Donnees.talents.has(str(a[1])) or not str(a[2]).is_valid_float():
				return COMMANDES.talent[1]
			if not str(a[1]) in c.talents:
				c.talents.append(str(a[1]))
			c.niveaux[str(a[1])] = clampf(float(a[2]), 0.0, 100.0)
			return "%s : %s au niveau %d." % [c.pseudo, Donnees.nom_talent(str(a[1])), int(float(a[2]))]
		"attribut":
			var c := cible(j, a)
			if c.is_empty() or not c.has("attributs"):
				return COMMANDES.attribut[1]
			if a.size() < 2:
				var l := []
				for id in Attributs.ORDRE:
					var at: Dictionary = c.attributs[id]
					l.append("%s %d (%d %%, base %d%s)" % [Donnees.attributs.liste[id].court, int(at.n), roundi(float(at.p) * 100.0), int(at.b),
						"" if Attributs.effectif(c, id) == int(at.n) else ", effectif %d" % Attributs.effectif(c, id)])
				return "%s — %s — total %d/%d." % [c.pseudo, ", ".join(l), Attributs.total(c), int(Donnees.attributs.plafond_total)]
			var id := _attribut(str(a[1]))
			if id == "" or a.size() < 3 or not str(a[2]).is_valid_int():
				return COMMANDES.attribut[1]
			var at: Dictionary = c.attributs[id]
			at.n = clampi(int(a[2]), int(Donnees.attributs.creation.minimum), int(Donnees.attributs.creation.maximum))
			at.b = mini(int(at.b), int(at.n))
			at.p = clampf(float(a[3]) / 100.0, 0.0, 0.999) if a.size() > 3 and str(a[3]).is_valid_float() else 0.0
			return "%s : %s à %d (%d %%). (Le plafond collectif de %d ne s'applique pas aux commandes MJ.)" % [c.pseudo, Donnees.attributs.liste[id].nom,
				int(at.n), roundi(float(at.p) * 100.0), int(Donnees.attributs.plafond_total)]
		"points":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2 or not str(a[1]).is_valid_int():
				return COMMANDES.points[1]
			c.points = maxi(0, int(a[1]))
			return "%s : %d points de talent." % [c.pseudo, c.points]
		"reputation":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 3 or not sim.factions.existe(str(a[1])) or not str(a[2]).is_valid_float():
				return COMMANDES.reputation[1]
			sim.factions.modifier(c, str(a[1]), float(a[2]) - sim.factions.reputation(c, str(a[1])), false)
			return "%s : %s à %d (%s)." % [c.pseudo, sim.factions.nom(str(a[1])), int(sim.factions.reputation(c, str(a[1]))), sim.factions.titre(c, str(a[1]))]
		"foi":
			var div := _divinite(str(a[0]) if a.size() > 0 else "")
			if div == "":
				return COMMANDES.foi[1] + " — divinités : " + ", ".join(Donnees.foi.divinites.keys())
			if a.size() >= 3:
				if role(j) != "test":
					return "Fixer la dévotion demande le rôle test."
				var c := cible(j, [a[1]])
				if c.is_empty() or not str(a[2]).is_valid_int():
					return COMMANDES.foi[1]
				Foi.preparer(c)
				c.foi.devotion[div] = {"p": maxi(0, int(a[2])), "o": 0}
				return "%s : dévotion envers %s à %d (%s)." % [c.pseudo, sim.foi.nom_court(div), int(a[2]), Foi.titre_devotion(int(a[2]))]
			var cl := sim.foi.classement(div)
			if cl.is_empty():
				return "Personne n'a encore prié %s." % sim.foi.nom_court(div)
			return "Dévotion envers %s : %s." % [sim.foi.nom_court(div), ", ".join(cl.map(func(x): return "%s %d" % [x[0], x[1]]))]
		"chantier":
			var s := _chantier_proche(j)
			if s.is_empty():
				return "Aucun chantier à moins de 30 m."
			var quoi: String = str(a[0]) if a.size() > 0 else ""
			match quoi:
				"finir":
					for m in s.modules:
						m.m = true
						m.f = Batiments.requis(m)
					sim.chantiers.terminer(s)
					return "%s : terminé." % s.nom
				"materiaux":
					var man := Chantiers.manquants(s)
					for o in man:
						sim.donner_a(s.contenu, o, int(man[o]))
					return "%s : matériaux de l'étape déposés (%s)." % [s.nom, sim._liste_objets(man)] if not man.is_empty() else "Rien ne manque."
				"avancer":
					var h := float(a[1]) if a.size() > 1 and str(a[1]).is_valid_float() else 8.0
					for k in Chantiers.etape_en_cours(s):
						s.modules[k].m = true
						sim.chantiers.avancer(s, k, h)
						if s.type != "chantier":
							break
					return "%s : %d %% (%s)." % [s.nom, roundi(Chantiers.avancement(s) * 100.0), "terminé" if s.type == "batiment" else "étape suivante : %d modules" % Chantiers.etape_en_cours(s).size()]
			return "%s de %s : %d %%, étape en cours %d modules, manque : %s. %s" % [s.nom, s.par, roundi(Chantiers.avancement(s) * 100.0),
				Chantiers.etape_en_cours(s).size(), sim._liste_objets(Chantiers.manquants(s)), COMMANDES.chantier[1]]
		"karma":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2 or not str(a[1]).is_valid_float():
				return COMMANDES.karma[1]
			c.karma = clampf(float(a[1]), -100.0, 100.0)
			return "%s : karma %d." % [c.pseudo, int(c.karma)]
		"jauge":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 3 or not str(a[1]) in ["vie", "faim", "soif", "energie"] or not str(a[2]).is_valid_float():
				return COMMANDES.jauge[1]
			c.jauges[str(a[1])] = clampf(float(a[2]), 0.0, 100.0)
			return "%s : %s à %d." % [c.pseudo, str(a[1]), int(float(a[2]))]
		"bourse":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2 or not str(a[1]).is_valid_int():
				return COMMANDES.bourse[1]
			c.bourse = maxi(0, int(a[1]))
			return "%s : %s." % [c.pseudo, Donnees.monnaie(c.bourse)]
		"donner":
			var c := cible(j, a)
			if c.is_empty() or a.size() < 2:
				return COMMANDES.donner[1]
			var reste := a.slice(1)
			var qualite := "correcte"
			if str(reste.back()).to_lower() in Donnees.qualite.niveaux:
				qualite = str(reste.pop_back()).to_lower()
			var qte := 1
			# une œuvre peut préciser son format : /mj donner moi tableau 64x96
			var format := []
			if reste.size() > 1 and str(reste.back()).to_lower().count("x") == 1 and str(reste.back()).to_lower().replace("x", "").is_valid_int():
				format = Array(str(reste.pop_back()).to_lower().split("x")).map(func(v): return clampi(int(v), 8, 200))
			if reste.size() > 1 and str(reste.back()).is_valid_int():
				qte = clampi(int(reste.pop_back()), 1, 999)
			var objet := Donnees.objet_par_nom(" ".join(reste))
			if objet == "":
				return "Objet inconnu : « %s »." % " ".join(reste)
			if Donnees.objets[objet].has("art"):
				var g: String = Donnees.objets[objet].art
				if format.is_empty():
					format = [int(Donnees.art.genres[g].formats[0].w), int(Donnees.art.genres[g].formats[0].h)]
				qte = mini(qte, 5)
				for k in qte:
					sim.donner_a(c.inventaire, objet, 1, qualite)
					sim.art.neuve(c, Inventaire.exemplaires(c.inventaire, objet).back(), {"genre": g, "w": format[0], "h": format[1]})
				return "%s reçoit %d %s %d x %d." % [c.pseudo, qte, Donnees.nom_objet(objet).to_lower(), format[0], format[1]]
			sim.donner_a(c.inventaire, objet, qte, qualite)
			return "%s reçoit %d %s%s." % [c.pseudo, qte, Donnees.nom_objet(objet).to_lower(), " (%s)" % Donnees.nom_qualite(qualite).to_lower() if Inventaire.est_unique(objet) else ""]
	return "?"


## Personnage visé : « moi », ou un nom (joueur ou villageois), en entier ou en début de nom s'il n'y a pas d'ambiguïté.
func cible(j: Dictionary, a: Array) -> Dictionary:
	if a.is_empty():
		return {}
	var n := str(a[0]).to_lower()
	if n == "moi":
		return j
	var trouves := []
	for p in sim.joueurs.values():
		var pseudo := str(p.pseudo).to_lower()
		if pseudo == n:
			return p
		if pseudo.begins_with(n):
			trouves.append(p)
	return trouves[0] if trouves.size() == 1 else {}


## `pres_de` : on arrive à côté de quelqu'un ; dans une grotte, juste à sa place (il y a des parois autour).
func _teleporter(p: Dictionary, ou: Vector2, pres_de := {}) -> String:
	if int(pres_de.get("etage", 0)) < 0 and not p.robot:
		p.pos = pres_de.pos
		p.entrees.clear()
		p.etage = int(pres_de.etage)
		sim.reseau.vers(p.id, "s_teleporte", [p.pos, p.dernier_seq, p.etage])
		return "Te voilà sous terre."
	var t := sim.monde.taille * sim.monde.espacement
	ou = Vector2(clampf(ou.x, 6.0, t - 6.0), clampf(ou.y, 6.0, t - 6.0))
	p.pos = sim.monde.position_3d(ou.x, ou.y)
	p.entrees.clear()
	if not p.robot:
		p.etage = 0
		sim.reseau.vers(p.id, "s_teleporte", [p.pos, p.dernier_seq, 0])
	return "Te voilà en (%d, %d)." % [int(ou.x), int(ou.y)]


## Attribut désigné par son identifiant, son nom ou son abréviation (force, Force, FOR…).
func _attribut(t: String) -> String:
	t = t.to_lower()
	for id in Attributs.ORDRE:
		var def: Dictionary = Donnees.attributs.liste[id]
		if t == id or t == str(def.nom).to_lower() or t == str(def.court).to_lower():
			return id
	return ""


func _divinite(t: String) -> String:
	t = t.to_lower()
	for d in Donnees.foi.divinites:
		if t == d or t == str(Donnees.foi.divinites[d].get("court", "")).to_lower():
			return d
	return ""


func _chantier_proche(j: Dictionary) -> Dictionary:
	var meilleur := {}
	var dmin := 30.0
	for s in sim.structures.values():
		if s.get("type", "") == "chantier":
			var d := Batiments.distance(s, j.pos.x, j.pos.z)
			if d < dmin:
				dmin = d
				meilleur = s
	return meilleur
