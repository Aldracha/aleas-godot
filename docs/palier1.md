# Palier 1 : talents, construction, villageois, économie (15 décembre 2026)

Tout ce qui suit fonctionne en solo (avec des robots) comme en multijoueur. Le serveur décide de tout.
Les règles et les chiffres sont dans `donnees/*.json` et se modifient sans toucher au code.

## Talents et métiers (touche K)

- **Les 74 compétences de votre tableur** « Arbre des talents » sont importées par `outils/importer_talents.py`.
  Si le tableur change : l'exporter en .xlsx et relancer le script.
- Coûts du tableur : primaire 3 points, secondaire 2, tertiaire 1, Éducation 2. Une spécialisation exige
  la compétence précédente, et une synergie exige ses deux compétences.
- 8 points au départ, puis 1 point toutes les 20 minutes de jeu.
- **On progresse en pratiquant**, de 0 à 100, avec les titres du GDD (Apprenti → Grand Maître Artisan).
  **Sans le talent débloqué, on plafonne à Apprenti (9)** : on peut tout essayer, mais pour se spécialiser il faut
  choisir.
- Rythme actuel : niveau 10 après environ 40 actions, niveau 50 après environ 460 actions.
- Effets aujourd'hui :
  - le niveau accélère la récolte (abattage, excavation, botanique) et donne une chance de butin supplémentaire ;
  - certains bâtiments exigent un talent : cabane (assemblage de charpente), réserve (travail du bois),
    atelier (menuiserie).
- Pas encore fait : les synergies s'afficheront « à apprendre auprès d'un maître ». C'est prévu au palier 2,
  avec les PNJ professeurs.

## Construction (Tab > Construire > Placer…)

- Un **aperçu** vert ou rouge suit le personnage. A/R ou la molette font tourner le bâtiment, E ou un clic
  construit, Échap annule. Le message dit pourquoi l'emplacement est refusé.
- La même règle sert à l'aperçu et au serveur : distance, eau, pente, chevauchement, arbres à abattre
  d'abord, pas de construction dans le village.
- Bâtiments : feu de camp, abri, **réserve** (stockage), **cabane** (2 lits, nécessaire pour recruter),
  **atelier** (préparé pour le palier 2).
- **Réserve** : déposer et prendre. Se servir dans la réserve d'un autre est possible, mais c'est un vol :
  le karma et la réputation baissent, et le propriétaire est prévenu.

## Villageois

- **6 candidats** au village (Gaspard, Ysolde, Thibaut, Aliénor, Perceval, Mélisende), chacun avec son caractère,
  son métier préféré et un niveau de départ. On leur parle avec E. Ils se présentent et disent ce qu'il leur faut.
- **Recrutement** : réputation de 10 au moins (« Visage familier ») et une cabane avec un lit libre.
- **Métiers** : bûcheron, carrier, cueilleur, cuisinier (transforme les baies de la réserve en galettes près
  d'un feu). On change de métier en leur parlant.
- **Routine** :
  - de 6 h à 18 h, travail : récolte, puis dépôt dans la réserve quand le sac est plein ;
  - de 18 h à 21 h, veillée près du feu, avec quelques répliques ;
  - la nuit, ils dorment à la cabane.
- **Repas chaque matin** dans tes réserves : galette, pain ou 3 baies. Rassasiés, ils prennent de l'humeur ;
  sinon ils en perdent 20 et finissent par partir, ce qui coûte de la réputation.
- Ils ne coupent jamais dans le village, et ils progressent dans leur métier.
- Rendement mesuré sur une journée (20 minutes réelles) : environ 100 bois pour un bûcheron.
  Les villageois agissent une fois toutes les 8 secondes, réglage `village.cadence_villageois_s`.

## Économie et réputation

- **Bourse** en bronze, affichée en or, argent et bronze (1 argent = 20 bronze, 1 or = 20 argent).
  Le Veilleur donne 15 bronze à l'arrivée.
- **Berthe la marchande** :
  - elle achète bois, pierre, fibres, baies, cordes, galettes et haches ;
  - elle vend corde, pain, outre d'eau, hache de pierre et **hache de fer** (force ×3) ;
  - ses prix dépendent de la réputation ;
  - elle n'a qu'un budget limité par jour, pour éviter la planche à billets.
- **Aldebert l'intendant** : 3 commandes du village à la fois (« 20 bois »…). Chaque livraison rapporte du bronze,
  de la réputation et du karma. La plus ancienne commande change chaque matin.
- **Réputation** : Mal vu, Inconnu, Visage familier (10), Respecté (30), Honoré (60), Pilier du village (90).
  Elle monte avec les commandes. Elle baisse avec le vol, l'abattage dans le village et un villageois qui part
  malheureux.
- **Karma** : il va d'« Âme noire » à « Âme lumineuse ». Il monte avec les dons (« Donner 1 » dans le sac, près
  d'un autre joueur) et les commandes. Il baisse avec le vol et l'abattage dans le village.
  Le Veilleur te dit ce qu'on pense de toi.

## Tests automatiques

- `godot --headless res://tests/test_palier1.tscn` : 26 vérifications. Elles couvrent les talents, la
  construction, les refus, la réserve, les commandes, le recrutement, une journée complète de villageois, les
  repas, la progression, le commerce, le vol, la pénalité dans le village et les paramètres invalides envoyés
  par un client.
- Les tests de la phase 0 passent toujours : relief, réseau (8 clients dont un tricheur), comptes Nakama.

## Points à surveiller en jouant

- Le rythme (progression, prix, faim des villageois) est un premier jet. Tout se règle dans `donnees/regles.json`.
- L'atelier n'a pas encore de recettes. Il attend les outils et la forge du palier 2.
