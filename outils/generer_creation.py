#!/usr/bin/env python3
"""Catalogue du mode créatif : donnees/p26_creation.json (noms français, rayons, murs à tracer, postures).
Usage : python3 outils/generer_creation.py
Une ligne de pièce : « Pièce = Nom | options » ; options : m (se pose contre un mur), p (se pend au plafond), l (éclaire).
"""
import json, os

RAYONS = [
    ("modeles", "Modèles"), ("batiments", "Bâtiments"), ("maison", "Murs de maison"), ("escaliers", "Escaliers"), ("murs", "Murs et remparts"), ("routes", "Routes et chemins"), ("relief", "Relief"), ("eau", "Eau"), ("mines", "Mines"), ("mobilier", "Mobilier"), ("table", "Table et cuisine"),
    ("menu", "Livres et objets"), ("rue", "Rue et marché"), ("metiers", "Métiers"), ("lumieres", "Lumières"), ("mural", "Au mur"),
    ("arbres", "Arbres et buissons"), ("nature", "Plantes et champs"), ("rochers", "Rochers et dalles"), ("animaux", "Animaux"), ("perso", "Mes modèles 3D"), ("pieces", "Pièces de bâtiment"), ("personnages", "Personnages")]

# ------------------------------------------------------------------ pièces des kits de Quaternius (CC0)
KIT = {
    "mobilier": """
Table_Large = Grande table
Chair_1 = Chaise à dossier
Stool = Tabouret
Bench = Banc de bois
Bed_Twin1 = Lit simple
Bed_Twin2 = Lit simple, couverture
Nightstand_Shelf = Petite étagère sur pied
Cabinet = Buffet
Bookcase_2 = Bibliothèque
Chest_Wood = Coffre de bois
Peg_Rack = Patère | m
Shelf_Simple = Étagère murale | m
Shelf_Arch = Étagère à consoles | m
Shelf_Small_Bottles = Étagère à fioles | m
WeaponStand = Râtelier d'armes
Dummy = Mannequin d'entraînement
Cage_Small = Petite cage""",
    "table": """
Table_Plate = Assiette
Table_Knife = Couteau de table
Table_Fork = Fourchette
Table_Spoon = Cuillère
Mug = Chope
Chalice = Calice
Bottle_1 = Bouteille
Pot_1 = Marmite
Pot_1_Lid = Marmite couverte
Cauldron = Chaudron
Carrot = Carotte
Vase_2 = Jarre
Vase_4 = Petit vase
Vase_Rubble_Medium = Jarre brisée""",
    "menu": """
Book_5 = Livre fermé
Book_7 = Grand livre
Book_Stack_1 = Pile de livres
Book_Stack_2 = Petite pile de livres
BookGroup_Medium_1 = Rangée de livres 1
BookGroup_Medium_2 = Rangée de livres 2
BookGroup_Medium_3 = Rangée de livres 3
BookGroup_Small_1 = Quelques livres 1
BookGroup_Small_2 = Quelques livres 2
BookGroup_Small_3 = Quelques livres 3
BookStand = Lutrin de table
Scroll_1 = Parchemin, ruban vert
Scroll_2 = Parchemin, ruban rouge
Potion_1 = Fiole ronde
Potion_2 = Fiole haute
Potion_4 = Fiole carrée
SmallBottle = Petite bouteille
SmallBottles_1 = Petites bouteilles
Coin = Pièce
Coin_Pile = Tas de pièces
Coin_Pile_2 = Petit tas de pièces
Pouch_Large = Sacoche
Key_Gold = Clé dorée
Key_Metal = Clé de fer
Sword_Bronze = Épée
Axe_Bronze = Hache
Pickaxe_Bronze = Pioche
Chain_Coil = Chaîne enroulée
Rope_1 = Corde enroulée
Rope_2 = Grande corde
Rope_3 = Corde lovée""",
    "rue": """
Barrel = Tonneau
Barrel_Apples = Tonneau de pommes
Barrel_Holder = Tonneaux sur chevalet
Crate_Wooden = Caisse
Crate_Metal = Caisse ferrée
Prop_Crate = Grosse caisse
FarmCrate_Empty = Cagette vide
FarmCrate_Apple = Cagette de pommes
FarmCrate_Carrot = Cagette de carottes
Bag = Sac
Bucket_Wooden_1 = Seau de bois
Bucket_Metal = Seau de fer
Stall_Empty = Étal vide
Stall_Cart_Empty = Étal à roues
Prop_Wagon = Charrette
Prop_WoodenFence_Single = Barrière de bois
Prop_WoodenFence_Extension1 = Barrière, suite 1
Prop_WoodenFence_Extension2 = Barrière, suite 2
Prop_MetalFence_Simple = Grille simple
Prop_MetalFence_Ornament = Grille ouvragée""",
    "metiers": """
Anvil = Enclume
Anvil_Log = Enclume sur billot
Whetstone = Meule à aiguiser
Workbench = Établi
Workbench_Drawers = Tiroirs pour établi""",
    "lumieres": """
Candle_1 = Bougie courte
Candle_2 = Bougie haute
CandleStick = Bougeoir à anse
CandleStick_Stand = Grand chandelier
CandleStick_Triple = Chandelier à trois branches
Chandelier = Lustre | p
Lantern_Wall = Lanterne à potence | m
Torch_Metal = Torche en fer | m""",
    "mural": """
Banner_1 = Bannière à hampe | mt
Banner_1_Cloth = Bannière | m
Banner_2 = Fanion à hampe | mt
Banner_2_Cloth = Fanion | m
Shield_Wooden = Bouclier | m
Prop_Vine1 = Vigne haute | m
Prop_Vine2 = Vigne en rideau | m
Prop_Vine4 = Vigne large | m
Prop_Vine5 = Petite vigne 1 | m
Prop_Vine6 = Petite vigne 2 | m
Prop_Vine9 = Petite vigne 3 | m""",
    "escaliers": """
Stair_Interior_Simple = Grand escalier, sans rampe | e
Stair_Interior_Rails = Rampes du grand escalier
Stair_Interior_Solid = Grand escalier plein | e
Stair_Interior_SolidExtended = Grand escalier plein, à palier | e
Stairs_Exterior_Straight = Perron
Stairs_Exterior_Straight_Center = Perron, milieu
Stairs_Exterior_Straight_L = Perron, gauche
Stairs_Exterior_Straight_R = Perron, droite
Stairs_Exterior_NoFirstStep = Perron sans première marche
Stairs_Exterior_Platform = Palier de perron
Stairs_Exterior_Platform45 = Palier en biais
Stairs_Exterior_Platform45Clean = Palier en biais, lisse
Stairs_Exterior_PlatformU = Palier en U
Stairs_Exterior_SidePlatform = Palier de côté
Stairs_Exterior_Sides = Joues de perron
Stairs_Exterior_Sides45 = Joues de perron en biais
Stairs_Exterior_SidesU = Joues de perron en U
Stairs_Exterior_SingleSide = Joue de perron
Stairs_Exterior_SingleSideThick = Joue de perron épaisse""",
    "pieces": """
# Murs
Wall_Plaster_Straight = Mur enduit
Wall_Plaster_Straight_Base = Mur enduit à soubassement
Wall_Plaster_Straight_L = Mur enduit, bout gauche
Wall_Plaster_Straight_R = Mur enduit, bout droit
Wall_Plaster_WoodGrid = Mur à colombage
Wall_Plaster_Door_Flat = Mur enduit, porte droite
Wall_Plaster_Door_Round = Mur enduit, porte ronde
Wall_Plaster_Door_RoundInset = Mur enduit, porte en retrait
Wall_Plaster_Window_Thin_Round = Mur enduit, fenêtre étroite
Wall_Plaster_Window_Wide_Flat = Mur enduit, fenêtre large
Wall_Plaster_Window_Wide_Flat2 = Mur enduit, fenêtre large 2
Wall_Plaster_Window_Wide_Round = Mur enduit, fenêtre cintrée
Wall_UnevenBrick_Straight = Mur de moellons
Wall_UnevenBrick_Door_Flat = Mur de moellons, porte droite
Wall_UnevenBrick_Door_Round = Mur de moellons, porte ronde
Wall_UnevenBrick_Window_Thin_Round = Mur de moellons, fenêtre étroite
Wall_UnevenBrick_Window_Wide_Flat = Mur de moellons, fenêtre large
Wall_UnevenBrick_Window_Wide_Round = Mur de moellons, fenêtre cintrée
Wall_Arch = Arcade
Wall_BottomCover = Plinthe de mur
# Angles
Corner_Exterior_Brick = Angle de pierre
Corner_Exterior_Wood = Angle de bois
Corner_ExteriorWide_Brick = Angle de pierre large
Corner_ExteriorWide_Wood = Angle de bois large
Corner_Exterior_TopDown = Angle, haut et bas
Corner_Exterior_TopOnly = Angle, haut seul
Corner_Interior_Big = Angle rentrant
Corner_Interior_Small = Petit angle rentrant
# Portes
Door_1_Flat = Porte à claire-voie
Door_1_Round = Porte à claire-voie ronde
Door_2_Flat = Porte ferrée
Door_2_Round = Porte ferrée ronde
Door_4_Flat = Porte à croisillons
Door_4_Round = Porte à croisillons ronde
Door_8_Flat = Porte ajourée
Door_8_Round = Porte ajourée ronde
DoorFrame_Flat_Brick = Encadrement droit, pierre
DoorFrame_Flat_WoodDark = Encadrement droit, bois
DoorFrame_Round_Brick = Encadrement rond, pierre
DoorFrame_Round_WoodDark = Encadrement rond, bois
# Fenêtres et volets
Window_Thin_Flat1 = Fenêtre étroite droite | m
Window_Thin_Round1 = Fenêtre étroite ronde | m
Window_Wide_Flat1 = Fenêtre large droite | m
Window_Wide_Round1 = Fenêtre large ronde | m
Window_Roof_Thin = Auvent de fenêtre étroit | m
Window_Roof_Wide = Auvent de fenêtre large | m
WindowShutters_Thin_Flat_Closed = Volets étroits fermés | m
WindowShutters_Thin_Flat_Open = Volets étroits ouverts | m
WindowShutters_Thin_Round_Closed = Volets étroits ronds fermés | m
WindowShutters_Thin_Round_Open = Volets étroits ronds ouverts | m
WindowShutters_Wide_Flat_Closed = Volets larges fermés | m
WindowShutters_Wide_Flat_Open = Volets larges ouverts | m
WindowShutters_Wide_Round_Closed = Volets larges ronds fermés | m
WindowShutters_Wide_Round_Open = Volets larges ronds ouverts | m
# Balcons et planchers
Balcony_Simple_Straight = Balcon simple
Balcony_Simple_Corner = Balcon simple, angle
Balcony_Cross_Straight = Balcon à croisillons
Balcony_Cross_Corner = Balcon à croisillons, angle
Floor_WoodLight = Plancher clair
Floor_WoodDark = Plancher sombre
Floor_WoodDark_Half1 = Demi-plancher 1
Floor_WoodDark_Half2 = Demi-plancher 2
Floor_WoodDark_Half3 = Demi-plancher 3
Floor_Brick = Sol de briques
Floor_RedBrick = Sol de briques rouges
Floor_UnevenBrick = Sol de moellons
Floor_WoodLight_OverhangCorner = Plancher clair, coin d'encorbellement 1
Floor_WoodLight_OverhangCorner2 = Plancher clair, coin d'encorbellement 2
Floor_WoodDark_OverhangCorner = Plancher sombre, coin d'encorbellement 1
Floor_WoodDark_OverhangCorner2 = Plancher sombre, coin d'encorbellement 2
HoleCover_Straight = Rive de plancher
HoleCover_StraightHalf = Rive de plancher, moitié
HoleCover_90Angle = Rive de plancher, angle
HoleCover_90Half = Rive de plancher, demi-angle
HoleCover_90Stairs = Rive de plancher, escalier
# Toits
Roof_Modular_RoundTiles = Pan de tuiles
Roof_Tower_RoundTiles = Flèche de tour
Roof_RoundTile_2x1 = Toit de tuiles, 2 × 1 m
Roof_RoundTile_2x1_Long = Toit de tuiles, 2 × 1 m, long débord
Roof_2x4_RoundTile = Toit de tuiles, 2 × 4 m
Roof_RoundTiles_4x4 = Toit de tuiles, 4 × 4 m
Roof_RoundTiles_4x6 = Toit de tuiles, 4 × 6 m
Roof_RoundTiles_4x8 = Toit de tuiles, 4 × 8 m
Roof_RoundTiles_6x4 = Toit de tuiles, 6 × 4 m
Roof_RoundTiles_6x6 = Toit de tuiles, 6 × 6 m
Roof_RoundTiles_6x8 = Toit de tuiles, 6 × 8 m
Roof_RoundTiles_6x10 = Toit de tuiles, 6 × 10 m
Roof_RoundTiles_6x12 = Toit de tuiles, 6 × 12 m
Roof_RoundTiles_6x14 = Toit de tuiles, 6 × 14 m
Roof_RoundTiles_8x8 = Toit de tuiles, 8 × 8 m
Roof_RoundTiles_8x10 = Toit de tuiles, 8 × 10 m
Roof_RoundTiles_8x12 = Toit de tuiles, 8 × 12 m
Roof_RoundTiles_8x14 = Toit de tuiles, 8 × 14 m
Roof_Dormer_RoundTile = Lucarne, la pièce seule
Roof_Wooden_2x1 = Pan de bardeaux
Roof_Wooden_2x1_Center = Bardeaux, faîte
Roof_Wooden_2x1_Center_Mirror = Bardeaux, faîte inversé
Roof_Wooden_2x1_Corner = Bardeaux, angle
Roof_Wooden_2x1_L = Bardeaux, gauche
Roof_Wooden_2x1_Middle = Bardeaux, milieu
Roof_Wooden_2x1_R = Bardeaux, droite
Roof_Log = Panne de toit
Roof_FrontSupports = Consoles de pignon
Roof_Support2 = Console de toit
# Pignons
Roof_Front_Brick2 = Pignon de 2 m
Roof_Front_Brick4 = Pignon de 4 m
Roof_Front_Brick4_Half_L = Pignon de 4 m, moitié gauche
Roof_Front_Brick4_Half_R = Pignon de 4 m, moitié droite
Roof_Front_Brick6 = Pignon de 6 m
Roof_Front_Brick6_Half_L = Pignon de 6 m, moitié gauche
Roof_Front_Brick6_Half_R = Pignon de 6 m, moitié droite
Roof_Front_Brick8 = Pignon de 8 m
Roof_Front_Brick8_Half_L = Pignon de 8 m, moitié gauche
Roof_Front_Brick8_Half_R = Pignon de 8 m, moitié droite
# Encorbellements
Overhang_Plaster_Long = Encorbellement enduit
Overhang_Plaster_Short = Encorbellement enduit court
Overhang_Plaster_Corner = Encorbellement enduit, angle
Overhang_Plaster_Corner_Front = Encorbellement enduit, angle avant
Overhang_UnevenBrick_Long = Encorbellement de moellons
Overhang_UnevenBrick_Short = Encorbellement de moellons court
Overhang_UnevenBrick_Corner = Encorbellement de moellons, angle
Overhang_UnevenBrick_Corner_Front = Encorbellement de moellons, angle avant
Overhang_Roof_Plaster = Avancée de toit enduite
Overhang_Roof_UnevenBricks = Avancée de toit en moellons
Overhang_RoofIncline_Plaster = Avancée inclinée enduite
Overhang_RoofIncline_UnevenBricks = Avancée inclinée en moellons
Overhang_Side_Plaster_Long_L = Joue enduite longue, gauche
Overhang_Side_Plaster_Long_R = Joue enduite longue, droite
Overhang_Side_Plaster_Short_L = Joue enduite courte, gauche
Overhang_Side_Plaster_Short_R = Joue enduite courte, droite
Overhang_Side_UnevenBrick_Long_L = Joue de moellons longue, gauche
Overhang_Side_UnevenBrick_Long_R = Joue de moellons longue, droite
Overhang_Side_UnevenBrick_Short_L = Joue de moellons courte, gauche
Overhang_Side_UnevenBrick_Short_R = Joue de moellons courte, droite
# Cheminées et détails
Prop_Support = Console de bois
Prop_Chimney = Cheminée de toit
Prop_Chimney2 = Cheminée de toit haute
Prop_Brick1 = Pierre isolée 1
Prop_Brick2 = Pierre isolée 2
Prop_Brick3 = Pierre isolée 3
Prop_Brick4 = Pierre isolée 4
Prop_ExteriorBorder_Straight1 = Bordure droite 1
Prop_ExteriorBorder_Straight2 = Bordure droite 2
Prop_ExteriorBorder_Corner = Bordure d'angle""",
}

# Comment une pièce de bâtiment s'emboîte (scripts/client/creatif/aimant.gd) : la première règle qui convient.
AIMANTS = [("Overhang_Roof", "sol"), ("Overhang_Plaster_Corner", "angle"), ("Overhang_UnevenBrick_Corner", "angle"), ("Overhang_", "mur"), ("Wall_", "mur"), ("Corner_", "angle"), ("DoorFrame_", "mur"), ("Door_", "porte"),
           ("Window", "mur"), ("Balcony_", "sol"), ("HoleCover_", "sol"), ("Floor_", "sol"), ("Roof_Front_", "pignon"), ("Roof_Wooden_2x1", "mur"), ("Roof_Support2", "mur"), ("Roof_FrontSupports", "pignon"), ("Roof_Dormer", ""), ("Roof_Modular", ""), ("Roof_Log", ""), ("Roof_", "libre"),
           ("Prop_Support", "mur"), ("Prop_ExteriorBorder", "mur"), ("Stairs_Exterior_", "libre")]
# Ce qui se pose sur un toit : tourne (degrés), bas : points du dessous [x, y] à enfoncer.
SUR_TOIT = {"Prop_Chimney": {"tourne": 90, "bas": [[-0.5, 0.0], [0.45, 1.21]]}, "Prop_Chimney2": {"tourne": 90, "bas": [[-0.5, 0.0], [0.45, 1.2]]}}

# Où brûlent les bougies et les torches des kits : [[x, y, z], …] ; la première éclaire.
FLAMMES = {"Candle_1": [[0, 0.12, 0]], "Candle_2": [[0, 0.24, 0]], "CandleStick": [[-0.0, 0.15, 0]], "CandleStick_Stand": [[0, 1.28, 0]], "CandleStick_Triple": [[0, 0.45, 0], [-0.17, 0.4, 0], [0.17, 0.4, 0]],
           "Chandelier": [[0, -1.0, 0]], "Lantern_Wall": [[0, 0.45, 1.05]], "Torch_Metal": [[0, 0.36, 0.3]]}

# ------------------------------------------------------------------ modèles du jeu (scripts/client/formes*.gd)
FORMES = {
    "mobilier": """
table_longue = Longue table
table = Table
gueridon = Guéridon
chaise = Chaise paillée
fauteuil = Fauteuil
tabouret = Tabouret rond
banc = Banc
lit = Paillasse
lit_bois = Lit de bois
grand_lit = Grand lit
berceau = Berceau
armoire = Armoire
commode = Commode
etagere = Étagère
coffre = Coffre
paravent = Paravent
ratelier = Râtelier
comptoir = Comptoir
portemanteau = Portemanteau | m
etagere_murale = Étagère murale garnie | m
miroir = Miroir d'étain | m""",
    "table": """
tonnelet = Tonnelet sur chevalet
panier = Panier""",
    "menu": """
livres = Livres empilés
ballot = Ballot
fleche = Flèche
outil_pelle = Pelle
outil_faucille = Faucille
outil_scie = Scie
outil_seau = Seau à anse
outil_lance = Lance
outil_arc = Arc
outil_gourdin = Gourdin
outil_canne = Canne à pêche
outil_couteau = Couteau""",
    "rue": """
tonneau = Tonneau cerclé
caisse = Caisse de planches
etal = Étal couvert
panneau = Panneau d'affichage
panneau_vente = Panneau de vente
borne_pierre = Borne de pierre
piquet = Piquet
borne = Borne de bois
brouette = Brouette
charrette = Charrette à bras
carriole = Carriole
barque = Barque
boite_aux_lettres = Boîte aux lettres sur pied
boite_murale = Boîte aux lettres murale | m
enseigne_barbier = Enseigne de barbier
lutrin_registre = Lutrin du registre
autel = Autel
tombe = Tombe
pot_fleurs = Pot de fleurs
jardiniere = Jardinière""",
    "metiers": """
forge = Forge
bas_fourneau = Bas fourneau
charbonniere = Charbonnière
fourneau = Fourneau de cuisine
four_pain = Four à pain
etabli = Établi de menuisier
billot = Billot
metier_tisser = Métier à tisser
chevalet = Chevalet de peintre
table_architecte = Table d'architecte
atelier = Atelier couvert
reserve = Réserve
collet = Collet
cage_piege = Cage-piège""",
    "lumieres": """
lanterne = Lanterne sur pied | l
torche_pied = Torche sur pied | l
brasero = Brasero | l
chandelier = Chandelier sur pied | l
bougeoir = Bougeoir | l
lanterne_murale = Lanterne murale | ml
feu_de_camp = Feu de camp | l
cheminee = Cheminée (foyer et hotte) | l
conduit = Conduit de cheminée, un étage""",
    "mural": """
blason = Écu mural | m
panneau_mural = Panneau mural | m
enseigne = Enseigne de bois | m""",
    "nature": """
pin = Pin | x
chene = Chêne | x
rocher = Rocher | x
buisson_baies = Buisson | x
souche = Souche | x
champ_1_seigle = Seigle en herbe
champ_3_seigle = Seigle mûr
champ_1_lin = Lin jeune
champ_3_lin = Lin en fleur
champ_1_chou = Jeunes choux
champ_3_chou = Choux
enclos = Enclos
poulailler = Poulailler
abri = Appentis de branches
hutte = Hutte ronde
cabane = Cabane de rondins""",
    "mines": """
filon_cuivre = Filon de cuivre
filon_etain = Filon d'étain
filon_charbon = Filon de charbon
filon_fer = Filon de fer
filon_argent = Filon d'argent
filon_or = Filon d'or""",
}

# ------------------------------------------------------------------ Stylized Nature MegaKit (scripts/client/nature.gd) ; « @ » : une autre couleur de feuillage
NATURE = {
    "arbres": "\n".join(
        ["CommonTree_%d = Chêne %d" % (k, k) for k in range(1, 6)] + ["Pine_%d = Pin %d" % (k, k) for k in range(1, 6)] +
        ["TwistedTree_%d@vert = Vieil arbre tortueux %d" % (k, k) for k in range(1, 6)] +
        ["CommonTree_1@roux = Chêne roux 1", "CommonTree_3@roux = Chêne roux 2", "CommonTree_2@dore = Chêne doré 1", "CommonTree_5@dore = Chêne doré 2",
         "CommonTree_1@rose = Arbre en fleurs 1", "CommonTree_5@rose = Arbre en fleurs 2", "TwistedTree_1@rouge = Vieil arbre rouge 1", "TwistedTree_2@rouge = Vieil arbre rouge 2",
         "TwistedTree_4@rouge = Vieil arbre rouge 3", "TwistedTree_3@dore = Vieil arbre doré", "TwistedTree_5@rose = Vieil arbre en fleurs"] +
        ["DeadTree_%d = Arbre mort %d" % (k, k) for k in range(1, 6)] + ["souche = Souche", "Bush_Common = Buisson", "Bush_Common_Flowers = Buisson fleuri"]),
    "nature": """
Grass_Common_Short = Herbe courte
Grass_Common_Tall = Herbe haute
Grass_Wispy_Short = Herbe sèche, courte
Grass_Wispy_Tall = Herbe sèche, haute
Fern_1 = Fougère
Flower_3_Single = Fleur rose
Flower_3_Group = Fleurs roses
Flower_4_Single = Fleur jaune
Flower_4_Group = Fleurs jaunes
Clover_1 = Trèfle
Clover_2 = Touffe de trèfles
Plant_1 = Plante à longues feuilles
Plant_1_Big = Grande plante à longues feuilles
Plant_7 = Feuilles violettes
Plant_7_Big = Tapis de feuilles violettes
Mushroom_Common = Champignons
Mushroom_Laetiporus = Champignons d'écorce | m
Petal_1 = Fleur tombée, violette
Petal_2 = Fleur tombée, crème
Petal_3 = Fleur tombée, rouge
Petal_4 = Fleur tombée, jaune
Petal_5 = Fleur tombée, rose""",
    "rochers": "\n".join(
        ["Rock_Medium_%d = Rocher %d" % (k, k) for k in range(1, 4)] + ["Pebble_Round_%d = Galet %d" % (k, k) for k in range(1, 6)] + ["Pebble_Square_%d = Pierre carrée %d" % (k, k) for k in range(1, 7)] +
        ["RockPath_Round_Small_%d = Dalles rondes, petites %d" % (k, k) for k in range(1, 4)] + ["RockPath_Round_Thin = Dalles rondes, en long", "RockPath_Round_Wide = Dalles rondes, larges"] +
        ["RockPath_Square_Small_%d = Dalles carrées, petites %d" % (k, k) for k in range(1, 4)] + ["RockPath_Square_Thin = Dalles carrées, en long", "RockPath_Square_Wide = Dalles carrées, larges"]),
}

# ------------------------------------------------------------------ ensembles composés par le code (scripts/client/creatif/formes_creation.gd)
# p : réglages [clé, nom, défaut, minimum, maximum, pas]
NB_TOITS = 4                         # HabitVille.TOITS
COMPOS = [
    ("escalier_kit", "Grand escalier à rampe", "escaliers", "e", [["long", "Longueur", 4.35, 4.35, 4.35, 0.01], ["haut", "Hauteur", 3, 3, 3, 0.1]]),
    ("escalier_court", "Escalier court, 3 m", "escaliers", "e", [["long", "Longueur", 3, 1.2, 8, 0.1], ["haut", "Hauteur", 3, 0.4, 6, 0.1], ["larg", "Largeur", 1.6, 0.7, 4, 0.1], ["rampe", "Rampe", 1, 0, 1, 1]]),
    ("escalier_meunier", "Escalier de meunier, 2 m", "escaliers", "e", [["long", "Longueur", 2, 1.2, 8, 0.1], ["haut", "Hauteur", 3, 0.4, 6, 0.1], ["larg", "Largeur", 1.1, 0.7, 4, 0.1], ["rampe", "Rampe", 1, 0, 1, 1]]),
    ("echelle", "Échelle", "escaliers", "", [["haut", "Hauteur", 3.3, 1, 9, 0.1]]),
    ("tour", "Tour de rempart", "murs", "", [["r", "Rayon", 2.8, 1.5, 6, 0.1], ["haut", "Hauteur", 9, 3, 24, 0.25], ["cotes", "Côtés", 8, 4, 16, 4], ["toit", "Toit", 0, 0, 1, 1], ["creneaux", "Créneaux", 1, 0, 1, 1]]),
    ("escalier_rempart", "Escalier de rempart", "escaliers", "", [["long", "Longueur", 9.6, 2, 24, 0.5], ["larg", "Largeur", 1.8, 1, 5, 0.1], ["haut", "Hauteur", 5, 0.5, 16, 0.25], ["palier", "Palier en haut", 1, 0, 1, 1], ["cote", "Palier décalé", 0, -1, 1, 1]]),
    ("escalier_pierre", "Escalier de pierre", "escaliers", "", [["long", "Longueur", 3, 0.6, 14, 0.2], ["larg", "Largeur", 2, 0.8, 8, 0.1], ["haut", "Hauteur", 1.5, 0.3, 10, 0.1]]),
    ("pilier", "Pilier de pierre", "murs", "", [["l", "Largeur", 0.7, 0.3, 2.5, 0.05], ["haut", "Hauteur", 2.6, 0.5, 12, 0.1], ["boule", "Boule", 1, 0, 1, 1]]),
    ("dalle", "Dallage", "murs", "", [["long", "Longueur", 4, 0.5, 30, 0.5], ["larg", "Largeur", 4, 0.5, 30, 0.5], ["haut", "Épaisseur", 0.12, 0.05, 6, 0.05], ["matiere", "Matière", 0, 0, 5, 1]]),
    ("clocher", "Clocher", "murs", "", [["cote", "Côté", 4.6, 3, 8, 0.1], ["haut", "Hauteur", 15, 8, 30, 0.5]]),
    ("pont", "Pont de pierre", "routes", "", [["long", "Longueur", 27, 8, 60, 1], ["larg", "Largeur", 5.4, 2, 10, 0.2], ["fleche", "Bombé", 1.1, 0, 4, 0.1]]),
    ("pont_bois", "Pont de bois", "routes", "", [["long", "Longueur", 12, 3, 40, 0.5], ["larg", "Largeur", 2.6, 1, 6, 0.2], ["fleche", "Bombé", 0.4, 0, 3, 0.1], ["rampe", "Garde-corps", 1, 0, 1, 1], ["pieux", "Pieux", 4, 0.5, 14, 0.5]]),
    ("lucarne", "Lucarne à poser sur un toit", "pieces", "Toits", [["pente", "Pente du toit", 40, 15, 60, 1], ["teinte", "Couleur des tuiles", 0, 0, NB_TOITS, 1]]),
    ("puits", "Puits", "rue", "", []),
    ("etal_marchande", "Étal de la marchande", "rue", "", []),
    ("etal_1", "Étal de fruits", "rue", "", []),
    ("etal_2", "Étal de poterie", "rue", "", []),
    ("etal_3", "Étal de grains", "rue", "", []),
    ("etal_4", "Étal de quincaillerie", "rue", "", []),
    ("cour_1", "Charrette chargée", "rue", "", []),
    ("cour_3", "Caisses empilées", "rue", "", []),
    ("cour_4", "Établi garni", "metiers", "", []),
]

# ------------------------------------------------------------------ murs qui se tracent
# matières : voir Kits (3 pierre appareillée, 4 brique, 5 moellons, 6 enduit, 10 planches)
MURS = {
    "muret": {"nom": "Muret de pierre", "genre": "plein", "haut": 0.9, "ep": 0.42, "matiere": 5, "chaperon": "dalle"},
    "mur_moellons": {"nom": "Mur de moellons", "genre": "plein", "haut": 2.4, "ep": 0.36, "matiere": 5, "chaperon": "tuiles"},
    "mur_pierre": {"nom": "Mur de pierre taillée", "genre": "plein", "haut": 2.8, "ep": 0.5, "matiere": 3, "chaperon": "dalle"},
    "mur_brique": {"nom": "Mur de briques", "genre": "plein", "haut": 2.2, "ep": 0.32, "matiere": 4, "chaperon": "dalle"},
    "mur_enduit": {"nom": "Mur enduit", "genre": "plein", "haut": 2.4, "ep": 0.34, "matiere": 6, "chaperon": "tuiles"},
    "enceinte": {"nom": "Mur d'enceinte", "genre": "plein", "haut": 4.5, "ep": 1.0, "matiere": 3, "chaperon": "", "creneaux": True},
    "rempart": {"nom": "Rempart", "genre": "rempart", "haut": 7.0, "ep": 2.4, "matiere": 3, "chaperon": "", "creneaux": True, "tours": True},
    "palissade": {"nom": "Palissade de rondins", "genre": "palissade", "haut": 2.8, "ep": 0.22},
    "cloture": {"nom": "Clôture de bois", "genre": "lisses", "haut": 1.1, "ep": 0.12},
    "claie": {"nom": "Claie tressée", "genre": "claie", "haut": 1.2, "ep": 0.1},
    "grille": {"nom": "Grille de fer sur muret", "genre": "grille", "haut": 2.0, "ep": 0.34, "matiere": 3},
    # murs de maison : panneaux de 2 m du kit, coupés à la longueur (scripts/client/creatif/formes_maison.gd)
    "maison_pierre": {"nom": "Mur de moellons", "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": "pierre"},
    "maison_colombage": {"nom": "Mur à colombage", "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": "colombage"},
    "maison_brique": {"nom": "Mur de briques", "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": "brique"},
    "maison_taille": {"nom": "Mur de pierre taillée", "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": "pierre_taille"},
    "maison_bois": {"nom": "Mur de planches", "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": "bois"},
    "maison_rondins": {"nom": "Mur de rondins", "genre": "maison", "haut": 3.0, "ep": 0.32, "mat": "rondins"},
    "maison_clayonnage": {"nom": "Mur de clayonnage", "genre": "maison", "haut": 3.0, "ep": 0.16, "mat": "clayonnage"},
    "maison_cloison": {"nom": "Cloison de planches", "genre": "maison", "haut": 3.0, "ep": 0.1, "mat": "cloison"},
    "haie": {"nom": "Haie taillée", "genre": "haie", "haut": 1.4, "ep": 0.7},
}
OUVERTURES = {
    "passage": {"nom": "Passage libre", "larg": 2.0, "haut": 3.0},
    "portillon": {"nom": "Portillon", "larg": 1.1, "haut": 1.2, "battants": 1},
    "porte": {"nom": "Porte de bois", "larg": 1.2, "haut": 2.1, "battants": 1},
    "cochere": {"nom": "Porte cochère", "larg": 3.0, "haut": 2.8, "battants": 2},
    "arche": {"nom": "Arche", "larg": 2.6, "haut": 3.2, "arc": True},
    "fortifiee": {"nom": "Porte fortifiée", "larg": 3.6, "haut": 4.2, "arc": True, "battants": 2, "herse": True, "bannieres": True, "tours": True},
}
# Ce que peut devenir un panneau de 2 m, dans une maison tracée ou dans un bâtiment.
PANNEAUX = [["plein", "Panneau plein"], ["fenetre", "Fenêtre"], ["vitrine", "Vitrine"], ["comptoir", "Comptoir sur la rue"], ["baie", "Grande ouverture"], ["porte", "Porte de maison"],
             ["vide", "Sans mur"], ["garde", "Garde-corps"], ["avance", "Étage qui avance"], ["pignon", "Pignon ou pan de toit"]]
# Toutes les formes de mur du kit, à mettre à la place d'un panneau (scripts/client/creatif/panneaux_kit.gd).
# e : la pièce enduite ; m : la même en moellons (sinon la matière du mur prend la place de l'enduit) ; o : ouverture ;
# cadre : la fenêtre du kit (ou « pierre » pour une porte) ; trou : [demi-largeur, bas, haut] à percer dans un mur plein.
FORMES_MUR = {
    "uni": {"nom": "Mur uni", "groupe": "Murs du kit", "e": "Wall_Plaster_Straight_Base", "m": "Wall_UnevenBrick_Straight"},
    "soubassement": {"nom": "Mur à soubassement", "groupe": "Murs du kit", "e": "Wall_Plaster_Straight_Base"},
    "poutres": {"nom": "Pans de bois en V", "groupe": "Murs du kit", "e": "Wall_Plaster_Straight"},
    "echarpe_g": {"nom": "Écharpe vers la droite", "groupe": "Murs du kit", "e": "Wall_Plaster_Straight_L"},
    "echarpe_d": {"nom": "Écharpe vers la gauche", "groupe": "Murs du kit", "e": "Wall_Plaster_Straight_R"},
    "claire_voie": {"nom": "Claire-voie", "groupe": "Murs du kit", "e": "Wall_Plaster_WoodGrid", "o": "fenetre"},
    "arcade": {"nom": "Arcade de bois", "groupe": "Murs du kit", "e": "Wall_Arch", "o": "baie"},
    "arche": {"nom": "Arche ouverte", "groupe": "Murs du kit", "e": "Wall_Plaster_Door_Round", "m": "Wall_UnevenBrick_Door_Round", "o": "baie", "rond": True, "cadre": "pierre"},
    "porte_droite": {"nom": "Porte droite", "groupe": "Portes du kit", "e": "Wall_Plaster_Door_Flat", "m": "Wall_UnevenBrick_Door_Flat", "o": "porte"},
    "porte_ronde": {"nom": "Porte ronde", "groupe": "Portes du kit", "e": "Wall_Plaster_Door_Round", "m": "Wall_UnevenBrick_Door_Round", "o": "porte", "rond": True},
    "porte_retrait": {"nom": "Porte en retrait", "groupe": "Portes du kit", "e": "Wall_Plaster_Door_RoundInset", "o": "porte", "rond": True},
    "balcon": {"nom": "Porte et balcon", "groupe": "Portes du kit", "e": "Wall_Plaster_Door_Flat", "m": "Wall_UnevenBrick_Door_Flat", "o": "porte"},
    "fenetre_large": {"nom": "Fenêtre large", "groupe": "Fenêtres du kit", "e": "Wall_Plaster_Window_Wide_Flat", "m": "Wall_UnevenBrick_Window_Wide_Flat", "o": "fenetre", "cadre": "Window_Wide_Flat1", "large": True},
    "fenetre_poutres": {"nom": "Fenêtre à pans de bois", "groupe": "Fenêtres du kit", "e": "Wall_Plaster_Window_Wide_Flat2", "o": "fenetre", "cadre": "Window_Wide_Flat1", "large": True},
    "fenetre_cintree": {"nom": "Fenêtre cintrée", "groupe": "Fenêtres du kit", "e": "Wall_Plaster_Window_Wide_Round", "m": "Wall_UnevenBrick_Window_Wide_Round", "o": "fenetre", "cadre": "Window_Wide_Round1", "large": True, "rond": True},
    "fenetre_etroite": {"nom": "Fenêtre étroite", "groupe": "Fenêtres du kit", "e": "Wall_Plaster_Straight_Base", "m": "Wall_UnevenBrick_Straight", "o": "fenetre", "cadre": "Window_Thin_Flat1", "trou": [0.33, 1.07, 2.43]},
    "fenetre_etroite_ronde": {"nom": "Fenêtre étroite ronde", "groupe": "Fenêtres du kit", "e": "Wall_Plaster_Window_Thin_Round", "m": "Wall_UnevenBrick_Window_Thin_Round", "o": "fenetre", "cadre": "Window_Thin_Round1", "rond": True},
}
MATIERES_MUR = [[5, "Moellons"], [3, "Pierre taillée"], [4, "Briques"], [6, "Enduit"], [10, "Planches"]]

# ------------------------------------------------------------------ routes : peintes sur le terrain (scripts/client/creatif/sol_creation.gd)
# sol : texture (0 herbe, 1 roche, 2 terre, 3 sable, 4 pavés, 5 dalles, 6 gravier, 7 boue) ; use : bord irrégulier, en mètres ;
# force : ce qu'on voit encore du sol d'avant (1 = rien) ; milieu : pareil, au milieu, entre les roues
ROUTES = {
    "pave": {"nom": "Rue pavée", "sol": 4, "larg": 4.6},
    "dalles": {"nom": "Allée de dalles", "sol": 5, "larg": 2.6},
    "gravier": {"nom": "Allée de gravier", "sol": 6, "larg": 2.6, "use": 0.12},
    "terre": {"nom": "Chemin de terre", "sol": 2, "larg": 3.0, "use": 0.35},
    "ornieres": {"nom": "Chemin de charrettes", "sol": 2, "larg": 3.6, "use": 0.25, "milieu": 0.35},
    "sentier": {"nom": "Sentier", "sol": 2, "larg": 1.4, "use": 0.3, "force": 0.8},
    "boue": {"nom": "Chemin boueux", "sol": 7, "larg": 3.0, "use": 0.45},
    "sable": {"nom": "Piste de sable", "sol": 3, "larg": 2.6, "use": 0.35},
    "herbe": {"nom": "Effacer : remettre l'herbe", "sol": 0, "larg": 5.0, "use": 0.3},
}

# ------------------------------------------------------------------ relief : pinceaux (scripts/client/creatif/relief_creation.gd)
# force : mètres par seconde au centre du pinceau, ou part du chemin fait chaque seconde
PINCEAUX = {
    "monter": {"nom": "Monter le sol", "force": 4.0},
    "creuser": {"nom": "Creuser le sol", "force": 4.0},
    "aplanir": {"nom": "Aplanir", "force": 4.0},
    "adoucir": {"nom": "Adoucir", "force": 5.0},
    "rampe": {"nom": "Pente d'un point à l'autre"},
    "bosseler": {"nom": "Bosseler", "force": 5.0},
    "retablir": {"nom": "Comme avant", "force": 3.0},
}
# peindre le sol : numéro de la matière (255 : le sol naturel)
SOLS = [["0", "Peindre : herbe"], ["1", "Peindre : roche"], ["2", "Peindre : terre"], ["3", "Peindre : sable"], ["6", "Peindre : gravier"], ["7", "Peindre : boue"], ["255", "Peindre : sol naturel"]]

# ------------------------------------------------------------------ eau (scripts/client/creatif/eaux.gd)
# berge : 0 douce, 1 normale, 2 raide ; plein : un lac, toujours refermé ; boucle : refermée aussi, mais creuse au milieu (douves)
EAUX = {
    "ruisseau": {"nom": "Ruisseau", "larg": 1.8, "prof": 0.5, "berge": 0},
    "riviere": {"nom": "Rivière", "larg": 6.0, "prof": 1.5, "berge": 1},
    "fleuve": {"nom": "Fleuve", "larg": 18.0, "prof": 3.0, "berge": 1},
    "etang": {"nom": "Étang", "larg": 1.0, "prof": 1.3, "berge": 0, "plein": True},
    "lac": {"nom": "Lac", "larg": 1.0, "prof": 5.0, "berge": 1, "plein": True},
    "douves": {"nom": "Douves", "larg": 7.0, "prof": 2.6, "berge": 2, "boucle": True},
}

# ------------------------------------------------------------------ mines (scripts/client/creatif/mines.gd)
# brut : parois irrégulières, en mètres ; etais, lanternes, rails : d'origine ; plein : une salle, toujours refermée
GALERIES = {
    "galerie": {"nom": "Galerie de mine", "larg": 2.8, "haut": 2.8, "brut": 0.18, "etais": True, "lanternes": True},
    "rails": {"nom": "Galerie à rails", "larg": 3.2, "haut": 3.0, "brut": 0.18, "etais": True, "lanternes": True, "rails": True},
    "boyau": {"nom": "Boyau naturel", "larg": 1.8, "haut": 2.2, "brut": 0.45},
    "salle": {"nom": "Salle", "larg": 1.0, "haut": 4.2, "brut": 0.25, "plein": True},
    "caverne": {"nom": "Caverne", "larg": 1.0, "haut": 8.0, "brut": 0.9, "plein": True},
}
ROCHES = [["fer", "Brune (fer)"], ["cuivre", "Verdâtre (cuivre)"], ["etain", "Grise (étain)"], ["argent", "Bleutée (argent)"], ["sombre", "Sombre"], ["claire", "Claire (calcaire)"]]

BORDURES = [["", "Aucune"], ["pierres", "Pierres taillées"], ["cailloux", "Cailloux"], ["rondins", "Rondins"]]

# ------------------------------------------------------------------ personnages
POSTURES = [
    ["debout", "Debout"], ["bras_croises", "Debout, bras croisés"], ["mains_jointes", "Debout, mains jointes"], ["assis_siege", "Assis sur un siège"], ["assis", "Assis par terre"],
    ["agenouille", "Un genou à terre"], ["a_genoux", "À genoux"], ["allonge", "Allongé"], ["salue", "Salue"], ["montre", "Montre du doigt"], ["danse", "Danse"],
    ["g:marteau", "Martèle"], ["g:cuisine", "Cuisine"], ["g:tissage", "Tisse"], ["g:scie", "Scie"], ["g:rabot", "Rabote"], ["g:taille_pierre", "Taille la pierre"],
    ["g:hache", "Fend du bois"], ["g:creuse", "Creuse"], ["g:recolte", "Moissonne"], ["g:seme", "Sème"], ["g:arrose", "Arrose"], ["g:cueille", "Cueille"], ["g:manger", "Mange"], ["g:boire", "Boit"]]
METIERS = ["Aubergiste", "Serveuse", "Forgeron", "Boulanger", "Boucher", "Marchand", "Tisserand", "Menuisier", "Tailleur de pierre", "Paysan", "Garde", "Capitaine", "Prêtre", "Scribe",
           "Herboriste", "Barbier", "Musicien", "Voyageur", "Mendiant", "Noble", "Enfant"]
MAINS = [["", "Rien"], ["Item_Out_HachePierre", "Hache"], ["Item_Out_Pioche", "Pioche"], ["Item_Out_Faucille", "Faucille"], ["Item_Out_Pelle", "Pelle"], ["Item_Arm_Lance", "Lance"],
         ["Item_Arm_Epee", "Épée"], ["/Item_Out_Torche", "Torche allumée"]]


def lignes(texte):
    """Les pièces d'un rayon ; une ligne « # Titre » ouvre une famille, lue dans lignes.famille."""
    lignes.famille = ""
    for l in texte.strip().splitlines():
        if l.startswith("#"):
            lignes.famille = l[1:].strip()
            continue
        cle, reste = [x.strip() for x in l.split("=", 1)]
        nom, _, opt = [x.strip() for x in reste.partition("|")]
        yield cle, nom, opt


def main():
    ici = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    objets = {}
    for rayon, texte in NATURE.items():
        for cle, nom, opt in lignes(texte):
            o = {"nom": nom, "rayon": rayon}
            if "m" in opt:
                o["mur"] = True
            objets["nature:" + cle] = o
    for genre, table in (("kit", KIT), ("forme", FORMES)):
        for rayon, texte in table.items():
            for cle, nom, opt in lignes(texte):
                o = {"nom": nom, "rayon": rayon}
                if "m" in opt:
                    o["mur"] = True
                if "e" in opt.split():
                    o["escalier"] = [4.35, 3.0]
                if "t" in opt:
                    o["tourne"] = -90
                if cle in FLAMMES:
                    o["flammes"] = FLAMMES[cle]
                if "p" in opt:
                    o["plafond"] = True
                if "l" in opt:
                    o["lumiere"] = True
                if lignes.famille:
                    o["famille"] = lignes.famille
                if genre == "kit":
                    aim = next((g for debut, g in AIMANTS if cle.startswith(debut)), "")
                    if aim:
                        o["aimant"] = aim
                    if cle in SUR_TOIT:
                        o["toit"] = SUR_TOIT[cle]
                if "x" in opt.split():                # remplacé : on ne le propose plus, les projets qui l'ont le gardent
                    o["cache"] = True
                objets["%s:%s" % (genre, cle)] = o
    for cle, nom, rayon, opt, p in COMPOS:
        o = {"nom": nom, "rayon": rayon}
        if p:
            o["p"] = p
        if opt == "e":
            o["escalier"] = [4.35, 3.0]
        elif opt:
            o["famille"] = opt
        if cle == "lucarne":
            o["toit"] = {"pente": True}
        objets["compo:" + cle] = o
    d = {"_note": "Fichier généré par outils/generer_creation.py : modifier le script, pas ce fichier. Catalogue du mode créatif.",
         "rayons": RAYONS, "catalogue": objets, "murs": MURS, "ouvertures": OUVERTURES, "panneaux": PANNEAUX, "formes_mur": FORMES_MUR, "routes": ROUTES, "pinceaux": PINCEAUX, "sols": SOLS, "eaux": EAUX, "galeries": GALERIES, "roches": ROCHES, "bordures": BORDURES, "matieres_mur": MATIERES_MUR, "postures": POSTURES, "metiers": METIERS, "mains": MAINS}
    with open(os.path.join(ici, "donnees", "p26_creation.json"), "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    print(len(objets), "objets")


main()
