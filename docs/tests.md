# Tests automatiques

Lancer tout : `bash tests/lancer_tests.sh`, ou `bash tests/lancer_tests.sh --rapide` pour sauter le réseau et les comptes.
Sous Windows : `outils\windows\Lancer-tests.bat`, depuis le dossier du projet, avec Godot 4.8 installé.
Dans l'éditeur Godot : ouvrir une scène `tests/test_*.tscn` puis F6. Le résultat s'affiche dans la console.

| Test | Ce qu'il vérifie | Vérifications |
|---|---|---|
| `test_fonctionnalites` | **Chaque règle du serveur, une par une** (voir ci-dessous) | 115 |
| `test_client` | **L'interface en jouant vraiment** : touches, invites, dialogues, panneaux, chat, talents, construction avec aperçu, réserve, commerce, villageois, équipement, poste du village, autel, émotes, panneau MJ, attributs dans la fiche, prière à une divinité, plans et chantier, échelle, toit masqué, vue à la première personne, éditeur de plans (dessin, objet Plan, agrandir), arbre de création (F), personnage en 3D sur la fiche, menu, parcelles (panneau, achat, limites, usages, arpentage), miroir et barbière, inventaire par contenant, arbres à bâtir et des talents, fiche sans ascenseur, changement de vue, sons | 116 |
| `test_palier1` | Un scénario de partie complet : talents, construction, recrutement, une journée de villageois, commerce, vol, pénalités | 26 |
| `test_relief` | Le relief calculé par le serveur colle au relief affiché | 1 |
| `test_reseau.sh` | Serveur dédié et 8 clients WebSocket, dont un tricheur | bilans |
| `test_comptes.sh` | Comptes Nakama : valide, sans compte, jeton falsifié, reconnexion | 5 cas |
| `test_palier2` | Équipement, outils (force, usure, bris), qualité, postes et réparation, vêtements, champs, cultivateur, péremption, maîtres, meubles, commerce, migration des sauvegardes, émotes | 88 |
| `test_palier3` | Mode MJ : rôles, commandes du MJ, commandes de test, passage par le chat | 40 |
| `test_palier4` | Réputation par faction et oppositions, vol, commandes, commerce, arbres du village, prière, offrandes, bénédictions, voie et hérésie, dévotion par divinité, sauvegarde | 53 |
| `test_attributs` | GDD v0.3 : création des 7 attributs, temps de jeu actif, progression par la pratique, anti-farm et plafond de 50, régression, effets, valeur effective, panthéon, prérequis de talents, `/mj attribut` | 73 |
| `test_construction` | Plans et modules, pose (règles partagées), étapes et matériaux, compétences, ouvriers PNJ maître absent, jour et nuit, murs et porte, étages (échelle, escalier), réseau, logement, meubles, abandon, sauvegarde, `/mj chantier`, chemins des villageois, règles des plans dessinés, table d'architecte et objet Plan, agrandissements, escaliers praticables | 126 |
| `test_palier5` | Calendrier, saisons et repousse, météo, température et ses effets, âge (joueurs et villageois), sauvegarde | 50 |
| `test_retours` | Lot 1 des retours du 28/12 : vue imposée, meubles à l'étage, lit, meubles fixés puis abîmés et réparés, feux de camp (combustion, bois, cendres, disperser), un seul feu par robot, attaque de brigands (MJ), autocomplétion, formes simples calculées en mémoire | 45 |
| `test_parcelles` | Lot 8 : lots prédécoupés, achat, location, construction chez soi, loyers et impôts par saison, impayés et saisie, consigne, vente entre joueurs, droits partagés, récolte chez autrui, maisons de la capitale, usages (taille minimale, taxe), clés, étages à louer, comptoirs, arpentage, prévôt joueur, registre, droits acquis, abri temporaire, sauvegarde | 145 |
| `test_charge` | Lot 5 : poids porté, capacité (force, ceinture, sacs), ralentissement, ballots, brouette et charrette | 28 |
| `test_chasse` | Lot 6 : arc et flèches, pièges appâtés, discrétion, pêche, nage et noyade, barque, saut, chutes et blessures | 63 |
| `test_elevage` | Lot 7 : 14 espèces, achat, enclos, nourriture, produits, croissance, naissances, monture, attelage, bêtes de garde, sauvegarde | 72 |
| `test_apparence` | Lot 4 : code d'apparence (écrire, lire, refuser), un calque pour chaque choix, image composée, création, vêtements portés visibles, corpulence, cheveux gris et calvitie, barbière, `/mj miroir`, taille du corps, PNJ composés, teintures, sauvegarde | 69 |
| `test_animations` | Lot 2 : postures enchaînées (debout, assis, allongé et retour), émotes du haut du corps gardées en marchant, gestes de travail et leurs durées, regard, codage réseau, squelette (coudes, genoux, pieds hors du sol) | 35 |
| `test_capitale` | Nuit de Noël : remparts et porte, escaliers et chemin de ronde, bâtiments de ville, gardes, faune (fuite, attaque, territoire), chasse et butin, brigands, lettres et boîtes aux lettres, cartes, nouveaux matériaux, sauvegarde, géométrie côté client | 94 |
| `test_corps` | Lot 1 du 29/12 : dépouilles, dépecer, fouiller, enterrer, cimetière, torches, lumières posées, foyers | 57 |
| `test_rendu` | Graphismes : herbe (où elle pousse, où elle ne pousse pas, saisons, réglage), cheminées qui fument, reflet de l'eau, niveaux, silhouettes lointaines des corps | 21 |
| `test_terrain` | Mode créatif : pinceaux du relief, rivières, lacs et douves, mines (à la souris et à pied, sur deux niveaux, avec un chemin), cartes vierges ; tout s'annule, s'enregistre, et la carte du jeu reste intacte | 72 |
| `test_voyage` | Plusieurs cartes : une carte dessinée devient jouable (rivière, murs, maison, mine à deux niveaux, bêtes), on y va et on en revient avec son sac et sa monture, sauvegarde par carte | 40 |
| `test_reseau_cartes.sh` | Un vrai serveur et un client sans aucune carte : il les reçoit, marche, et passe de l'une à l'autre | 8 |
| `test_portes` | Lot 2 : portes, serrures, clés, enseignes | 44 |
| `test_crochetage` | Serrures à chevilles, bruit, gardes, coffres, rayures | 71 |
| `test_couture` | Patrons, teintures, fournitures, motifs des joueurs, formes sur tous les corps, teintures comptées, aperçu qui suit les réglages | 85 |
| `test_solides` | On contourne arbres et rochers, on traverse les ponts à pied, bois mort et cailloux, cheminées des maisons de la ville | 27 |
| `test_cheminees` | Cheminées des maisons de joueurs : murs possibles, refus, feu, conduit sous le toit, meubles, agrandissement, sauvegarde, affichage | 52 |
| `test_bornage` | Lot 3 : bornage en marchant, demandes au prévôt, greffier, permis, diviser et réunir | 72 |
| `test_architecte` | Lot 4 : ouvertures, demi-cases, terrasses, toits par partie, pentes, raccords | 64 |
| `test_carte` | Lots 5 et 6 : la carte « val », portes des 76 maisons atteintes à pied, remparts, pont, grottes, chaîne des métaux, boîtes de la ville, déménagement d'une sauvegarde, coût du serveur | 88 |
| `test_art` | Lot 7 : formats et couleurs par niveau, peindre, signer, accrocher, chevalet, tapis, bas-reliefs, sauvegarde | 52 |
| `test_meubles` | Lot 8 : recettes, modèles, sièges, rangements, lits, lampes, objets muraux, version légère des murs | 21 |
| `test_modeles` | Modèles 3D à squelette (sans pack acheté : un mannequin) | 50 |
| `test_palier6` à `8` (branches) | Critères d'acceptation des paliers à venir, avec ce qui est déjà vérifiable | — |

## Détail de `test_fonctionnalites` (112 vérifications)

- **Déplacement** : vitesses de marche et de course, endurance, eau profonde infranchissable, gué traversable et
  plus lent, falaise, bords du monde, direction trop longue ramenée à 1.
- **Jauges** : faim et soif par minute, repos assis 3 fois plus rapide, perte de vie sans boire, mort puis retour
  par le Veilleur.
- **Boire, manger, le Veilleur** : eau à portée, consommation, refus, dons uniques.
- **Récolte** : nombre de coups, butin, ressource épuisée, repousse, hache, distance, épuisement, délai entre deux
  actions, progression du talent.
- **Fabrication** : corde, ingrédients manquants, station (feu), bâtiments à placer.
- **Construction** : distance, village, eau, arbre à dégager, chevauchement, consommation, diffusion, talent requis.
- **Talents** : points de départ, synergies, prérequis, coûts, point gagné avec le temps, titres, plafond sans
  régression.
- **Chat** : portée de chaque mode (chuchoter 3 m, dire 20 m, crier 55 m, `/me` 20 m, hors jeu partout),
  chuchotement vu sans être entendu, mode inconnu, nettoyage du texte, « Inconnu(e) », vrai pseudo en hors jeu.
- **Identités** : présentation à sens unique, distance, villageois qui se présentent.
- **Arrivée des joueurs** : pseudos invalides ou nettoyés, doublons, état initial, départs, villageois permanents.
- **Anti-triche** : file d'entrées limitée, un pas par tick, entrées rejouées ou mal formées, paramètres
  invalides, actions d'un inconnu.
- **Économie** : monnaie, prix selon la réputation, budget quotidien de Berthe, commandes, distance, don et karma
  plafonné.
- **Villageois** : conditions de recrutement, métiers, ordres d'un autre joueur refusés, faim, départ, repas,
  renvoi, retour au lit la nuit.
- **Sauvegarde** : position, inventaire, talents, réputation, connaissances, conversion des anciennes pièces,
  constructions, réserves, ressources, villageois.
- **Robots** : 2 minutes de vie autonome.
- **Client** : prédiction sans correction, recalage, interpolation des autres joueurs.

## Défauts trouvés par ces tests (et corrigés)

Le 16 décembre :
- **Les joueurs ne se voyaient pas en multijoueur** : les numéros de connexion (jusqu'à 32 bits) passaient par un
  nombre à virgule de 32 bits, qui n'en garde que 24 exacts. Corrigé (deux moitiés de 16 bits) ; le test réseau
  compte désormais les joueurs vraiment affichés.

Le 17 décembre :
- Le froid n'avait aucun effet visible : au repos, on récupérait plus vite que le froid ne fatiguait. Désormais,
  quand on a froid, l'énergie ne se recharge plus (sauf au lit).
- En hiver, l'herbe devenait vert pâle au lieu de blanche : une teinte ne fait que multiplier. L'hiver remplace
  maintenant la texture d'herbe par une texture de neige.

Le 15 décembre :

- La sauvegarde des villageois écrivait une valeur infinie, mal relue au chargement.
- La touche E choisissait le PNJ d'une liste fixe au lieu du plus proche (Berthe passait avant un villageois collé
  à toi).
- L'aperçu de construction annonçait un problème d'emplacement avant de signaler qu'il manquait le talent.
- Un mode de chat inventé par un client (`longueur_max`) aurait porté à 220 m. Seuls les 5 modes prévus sont
  maintenant acceptés.

## Quelle carte pour quel test ?
Les tests du serveur chargent l'ancienne carte, « vallee » (`carte` dans `tests/base_test.gd`), dont ils connaissent les lieux.
`test_carte`, `test_client`, `test_palier1`, `test_relief` et le test réseau tournent sur « val », la carte du jeu.
