# Aléas : feuille de route (préparée le 15 décembre 2026, mise à jour le 17)

Chaque étape a **sa branche Git**. Elle contient le plan détaillé (`docs/paliers/`), les données proposées (`donnees/pN_*.json`)
et le squelette du code (fichiers nouveaux, qui compilent mais ne font encore rien), **sans l'implémentation**.

Depuis le 17 décembre, les paliers 2, 3 (MJ), 4 (factions, foi) et 5 (saisons, température, âge) sont développés sur
leur branche puis **fusionnés dans `main`** : c'est `main` qu'on teste et qu'on exporte.

Règle des branches (préparation) : une branche n'ajoute que **des fichiers nouveaux**. Ainsi on peut les fusionner dans n'importe quel
ordre sans conflit. Le branchement dans le code existant (Simulation, HUD…) se fait au moment de l'implémentation ;
chaque plan liste les « points d'accroche » à modifier.

| Ordre | Branche | Contenu | Dépend de |
|---|---|---|---|
| fait | `main` | Phase 0 (tests techniques) et palier 1 : talents, construction, villageois, économie | — |
| **fait le 17/12** | `palier-2-artisanat` | Fiche personnage et équipement, maîtres et synergies, postes et outils, qualité et usure, vêtements, meubles, cultures, conservation des aliments | palier 1 |
| 3 (MJ fait le 17/12) | `palier-3-en-ligne` | **Fait : mode MJ (/mj, F10)**. Reste : serveur hébergé (wss://), Nakama et PostgreSQL en production, comptes dans le jeu, sauvegardes | phase 0 |
| 4 (en partie le 17/12) | `palier-4-cite-factions-foi` | **Fait : réputation par faction, foi (autel, prières, offrandes, bénédictions)**. Reste : la lettre et la cité mère, modes d'implication, contenu de la foi (lore) | 2, 3 |
| 5 (en partie le 17/12) | `palier-5-saisons-dynastie` | **Fait : saisons, météo, température, vieillissement**. Reste : mort selon le mode, héritier ou réincarnation, liens (mariage) | 4 |
| 6 | `palier-6-faune-chasse-combat` | Animaux, chasse, pêche, cuir, combat simple selon le mode, brigands | 4, 5 |
| 7 | `palier-7-economie-sociale` | Échange entre joueurs, guildes, courrier RP, cartographie et routes, territoires et vassalité | 3, 4 |
| 8 | `palier-8-application-compagnon` | Application téléphone de gestion à distance (GDD §17.2) | 3, 7 |
| **fait le 21/12** | `attributs-et-skins` | GDD v0.3 : 7 attributs (`docs/attributs.md`), panthéon, 10 points de talent ; skins personnelles (retirées le 28/12) | 5 |
| **fait le 21/12** | `construction` | Phase A : modules (murs, fenêtres, portes, chaume, tuiles, sols, escalier, échelle), plans tout faits, chantiers, ouvriers PNJ hors connexion, murs et étages (`docs/construction.md`). Aussi : dévotion par divinité, vue à la première personne (V) | attributs |
| **fait le 21/12** | `construction-b-c` | B : agrandir ou modifier ses bâtiments ; C : table d'architecte, éditeur de plans, objet Plan ; chemin des villageois autour des murs | construction |
| **fusionnée le 28/12** | `annexe-noel` | Escaliers qu'on monte en marchant, nouveaux murs (colombage, brique, pierre de taille, rondins), toit de bardeaux, sols pavés et dallés ; **capitale fortifiée** (`docs/capitale.md`) et gardes ; **faune, créatures, brigands, chasse et combat simple** (`docs/faune.md`, une grande partie du palier 6) ; **lettres, boîtes aux lettres, cartes** (`docs/courrier.md`, une partie du palier 7). | construction-b-c |
| **fait le 28/12** | `lot-2` à `lot-8` | Les huit lots des retours de test : corrections (`docs/retours-28-12.md`), animations (`docs/animations.md`), interface et arbre de création (`docs/interface.md`), apparence composée (`docs/apparence.md`), poids et sacs (`docs/charge.md`), chasse, pêche et eau (`docs/chasse-et-eau.md`), élevage (`docs/elevage.md`), parcelles et propriété (`docs/parcelles.md`) | annexe-noel |
| **fait le 28/12** | `retours-28-soir` | Corps d'Arthy en 256 px et corps modelés, fin des skins complètes, toise ; inventaire par contenant, Bâtir et talents en arbre, fiche sans ascenseur ; faim et soif ralenties ; sons (`docs/sons.md`) | lots 2 à 8 |
| **fait la nuit du 29/12, à valider** | `lots-29-12` | Les huit lots décidés le 28 au soir : personnages à squelette, dépouilles et lumières (`docs/corps-et-lumieres.md`), portes et clés (`docs/portes.md`), bornage libre (`docs/parcelles.md`), éditeur d'architecte (`docs/construction.md`), carte « val » et ville neuve (`docs/carte-val.md`), grottes et métaux (`docs/mines.md`), tableaux et tapis (`docs/art.md`), mobilier (`docs/meubles.md`) | retours-28-soir |
| fusionnée le 21/12 | `piste-art` | Guide pour Arthy : gabarit de skin annoté, formats Blender et Godot, conventions, liste des besoins | — |

## Pourquoi cet ordre (et ce que je change par rapport au GDD)

- **Je recommande de passer en ligne tôt (palier 3).** Aujourd'hui, on ne peut jouer à plusieurs qu'en réseau local.
  Tant qu'Arthy et des testeurs ne peuvent pas jouer ensemble depuis chez eux, le jeu de rôle (le cœur du projet)
  n'est pas vraiment testé. C'est aussi la partie la plus risquée techniquement : mieux vaut la faire avant d'empiler
  du contenu.
- **L'artisanat (palier 2) passe avant la cité** : il donne un sens aux talents débloqués au palier 1, et les
  villageois en ont besoin (outils, meubles).
- **Les saisons et la dynastie (palier 5) passent après la foi (palier 4)** : la réincarnation dépend du lore des
  Veilleurs et du mode d'implication.
- **Le combat arrive tard (palier 6)**, comme le prévoit le GDD : c'est un système optionnel, limité en mode Sécurisé.
- **L'application compagnon arrive en dernier** : elle n'a de sens qu'avec des comptes, un monde persistant et du
  courrier.

## Ce qu'il faudra trancher (récapitulatif ; détails dans chaque plan)

1. Hébergement : quel VPS, quel budget mensuel, quel nom de domaine (palier 3).
2. Lore d'Arche : nom de la cité mère, factions, divinités, Veilleurs. **À écrire par Arthy** (palier 4).
3. Durée d'une saison en jeu (le GDD dit 2 semaines réelles) et durée de vie d'un personnage (palier 5).
4. Règles de mort par mode : perte d'objets, réincarnation ou héritier (paliers 4 et 5).
5. Monétisation : **rien avant une version publique** (rappel du GDD : jamais d'avantage en jeu).

## Comment travailler une branche

```bash
git fetch
git switch palier-2-artisanat        # lire docs/paliers/palier-2.md
# … implémentation …
git switch main && git merge palier-2-artisanat
```
