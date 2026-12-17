class_name Calendrier
extends RefCounted
## PALIER 5 — calendrier en temps réel (GDD : 1 saison = 2 semaines réelles, 1 an = 2 mois réels).
## Deux horloges : le jour et la nuit (20 min réelles) rythment la survie ; le calendrier (saisons, années, âge)
## avance en jours réels depuis la création du monde. Le serveur fait foi ; le client reçoit la date.

const ORDRE := ["printemps", "ete", "automne", "hiver"]


static func donnees() -> Dictionary:
	return Donnees.saisons


static func duree_saison() -> float:
	return float(Donnees.saisons.duree_saison_jours_reels)


static func duree_annee() -> float:
	return duree_saison() * 4.0


## [année (1, 2…), saison (id), avancement dans la saison 0..1, jour de la saison (1…)] pour `jours` écoulés.
static func date(jours: float) -> Array:
	var n := maxf(0.0, jours) / duree_saison()
	var s := int(n) % 4
	var avance := n - floorf(n)
	return [int(n / 4.0) + 1, ORDRE[s], avance, int(avance * duree_saison()) + 1]


static func saison(jours: float) -> Dictionary:
	return Donnees.saisons.saisons[date(jours)[1]]


## Jours à ajouter pour arriver au début de cette saison (dans l'année en cours, ou la suivante).
static func ecart_vers(jours: float, saison_id: String) -> float:
	var d := duree_saison()
	var debut_annee := floorf(maxf(0.0, jours) / duree_annee()) * duree_annee()
	var cible := debut_annee + ORDRE.find(saison_id) * d
	if cible <= jours - d:
		cible += duree_annee()
	return cible - jours + 0.001


static func texte(jours: float) -> String:
	var d := date(jours)
	return "%s, jour %d — an %d" % [Donnees.saisons.saisons[d[1]].nom, d[3], d[0]]


## Lumière du jour 0..1 selon l'heure, le lever et le coucher (courbe en cloche, 0 la nuit).
static func lumiere(heure: float, lever: float, coucher: float) -> float:
	if heure <= lever or heure >= coucher:
		return 0.0
	return sin((heure - lever) / (coucher - lever) * PI)
