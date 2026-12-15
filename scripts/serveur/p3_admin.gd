class_name AdminMJ
extends RefCounted
## PALIER 3 — squelette (non branché). Rôles (joueur, mj, admin), commandes /mj, journal d'audit.
## Règle du GDD §8.3 : un MJ ne crée pas de monnaie et ne modifie pas les statistiques en direct.
## Plan : docs/paliers/palier-3.md

const COMMANDES := {
	"annonce": {"role": "mj", "aide": "/mj annonce <texte> : message à tous les joueurs"},
	"teleporter": {"role": "mj", "aide": "/mj teleporter <x> <z> : se déplacer (le MJ seulement, jamais un joueur)"},
	"evenement": {"role": "mj", "aide": "/mj evenement <id> : déclencher un événement préparé"},
	"sanction": {"role": "mj", "aide": "/mj sanction <nom> <muet|expulser> <minutes> <motif>"},
	"journal": {"role": "mj", "aide": "/mj journal <nom> : 20 dernières actions notables du personnage"},
	"meteo": {"role": "admin", "aide": "/mj meteo <type> : forcer la météo (palier 5)"},
}

var sim: Simulation
var audit: Array = []      # [{temps, auteur, commande, args, resultat}] -> PostgreSQL au palier 3


func _init(p_sim: Simulation) -> void:
	sim = p_sim


## Rôle d'un personnage. À FAIRE : lire les métadonnées du compte Nakama (vérifiées côté serveur, jamais fournies par le client).
func role(_j: Dictionary) -> String:
	return "joueur"


## Appelé par Simulation._chat quand le texte commence par « /mj ». Renvoie le message à afficher à l'auteur.
func executer(j: Dictionary, texte: String) -> String:
	var mots := texte.strip_edges().split(" ", false)
	var cmd := mots[1] if mots.size() > 1 else "aide"
	var entree := {"temps": sim.temps, "auteur": j.get("cle", ""), "commande": cmd, "args": mots.slice(2)}
	if not COMMANDES.has(cmd):
		entree.resultat = "inconnue"
		audit.append(entree)
		return "Commandes : " + ", ".join(COMMANDES.keys())
	var requis: String = COMMANDES[cmd].role
	if not _autorise(role(j), requis):
		entree.resultat = "refusée"
		audit.append(entree)
		sim.journal.emit("commande MJ refusée : %s a tenté /mj %s" % [j.get("pseudo", "?"), cmd])
		return "Tu n'as pas le droit d'utiliser cette commande."
	entree.resultat = "à implémenter"
	audit.append(entree)
	return "À implémenter (palier 3)."


static func _autorise(role_joueur: String, requis: String) -> bool:
	var rang := {"joueur": 0, "mj": 1, "admin": 2}
	return int(rang.get(role_joueur, 0)) >= int(rang.get(requis, 2))
