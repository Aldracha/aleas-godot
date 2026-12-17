#!/usr/bin/env python3
"""Génère la vallée de test de la phase 0 (relief, textures du sol, ressources).

Sorties dans monde/ :
  vallee_hauteurs.bin   float32, TAILLE x TAILLE, 1 m entre deux points (lu par le serveur ET le client)
  vallee_controle.bin   uint32 au format « control map » de Terrain3D (textures, autoshader)
  vallee_couleur.bin    RGBA8, teinte de variation du sol
  vallee.json           paramètres + liste des ressources récoltables (arbres, rochers, buissons)
  textures/*.png        textures du sol 512 x 512, raccordables (originales, générées ici)

Usage : python3 outils/generer_vallee.py [graine]
"""
import json
import math
import pathlib
import sys

import numpy as np
from PIL import Image

RACINE = pathlib.Path(__file__).resolve().parent.parent
SORTIE = RACINE / "monde"
TAILLE = 512
NIVEAU_EAU = 2.0
GRAINE = int(sys.argv[1]) if len(sys.argv) > 1 else 1789
rng = np.random.default_rng(GRAINE)


# ---------------------------------------------------------------- bruit
def bruit_valeur(taille, cellules, periodique=False, graine=None):
    """Bruit de valeur lissé (interpolation cubique douce) ; périodique pour les textures."""
    r = np.random.default_rng(graine)
    n = cellules + (0 if periodique else 1)
    grille = r.random((n, n))
    t = np.arange(taille) * cellules / taille
    i0 = np.floor(t).astype(int)
    f = t - i0
    f = f * f * (3 - 2 * f)
    i1 = (i0 + 1) % n if periodique else np.minimum(i0 + 1, n - 1)
    a = grille[np.ix_(i0, i0)]
    b = grille[np.ix_(i0, i1)]
    c = grille[np.ix_(i1, i0)]
    d = grille[np.ix_(i1, i1)]
    fx = f[None, :]
    fy = f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(taille, base, octaves, periodique=False, graine=0):
    total = np.zeros((taille, taille))
    amp, somme = 1.0, 0.0
    for o in range(octaves):
        total += amp * bruit_valeur(taille, base * 2 ** o, periodique, graine + o * 101)
        somme += amp
        amp *= 0.5
    return total / somme


# ---------------------------------------------------------------- relief
z, x = np.mgrid[0:TAILLE, 0:TAILLE].astype(float)


def centre_riviere(zz):
    return 300 + 38 * np.sin(zz / 70.0) + 14 * np.sin(zz / 23.0 + 1.3)


d = np.abs(x - centre_riviere(z))          # distance (approchée) à l'axe de la rivière
cote_est = x > centre_riviere(z)

relief = fbm(TAILLE, 4, 6, graine=GRAINE)
detail = fbm(TAILLE, 32, 3, graine=GRAINE + 7)

fond = 3.6 + 1.2 * (relief - 0.5) + 0.4 * (detail - 0.5)
pente = np.clip(d - 85, 0, None)
collines_ouest = (pente / 160.0) ** 1.35 * 46 * (0.75 + 0.5 * relief)
# rive est : falaise en gradins (montre les pentes rocheuses)
marche = np.clip((d - 105) / 9.0, 0, 1) ** 2 * 16 + np.clip((d - 150) / 7.0, 0, 1) ** 2 * 14
collines_est = (pente / 170.0) ** 1.25 * 34 * (0.8 + 0.4 * relief) + marche
h = fond + np.where(cote_est, collines_est, collines_ouest)
h += (detail - 0.5) * 2.0 * np.clip(pente / 60, 0, 1)

# lit de la rivière
largeur = 5.0 + 2.0 * np.sin(z / 41.0)
lit = np.clip(1 - d / largeur, 0, 1)
h = h * (1 - lit) + (0.4 + 0.6 * (1 - lit)) * lit
berge = np.clip(1 - (d - largeur) / 6.0, 0, 1) * (d >= largeur)
h = np.minimum(h, np.where(berge > 0, 2.1 + (1 - berge) * 1.8, 1e9))

# gués : le lit remonte (on traverse avec de l'eau aux genoux)
for zg in (262.0, 118.0):
    g = np.clip(1 - np.hypot(x - centre_riviere(z), (z - zg) * 1.0) / 9.0, 0, 1)
    h = np.where(g > 0, np.maximum(h, 1.35 * np.clip(g * 2, 0, 1) + h * (1 - np.clip(g * 2, 0, 1))), h)
GUES = [{"x": float(centre_riviere(zg)), "z": zg} for zg in (262.0, 118.0)]

# lac au sud
dl = np.hypot((x - centre_riviere(z) + 10) * 0.8, (z - 440) * 1.3)
lac = np.clip(1 - dl / 60.0, 0, 1)
lac = np.clip(lac * 2.2, 0, 1)
lac = lac * lac * (3 - 2 * lac)
h = h * (1 - lac) + 0.5 * lac

# village-base : terrasse aplanie sur la rive ouest
VILLAGE = {"x": 205.0, "z": 250.0, "r": 38.0}
dv = np.hypot(x - VILLAGE["x"], z - VILLAGE["z"])
aplat = np.clip(1 - (dv - VILLAGE["r"]) / 25.0, 0, 1)
aplat = aplat * aplat * (3 - 2 * aplat)
h = h * (1 - aplat) + 5.0 * aplat

# bords de carte : montagnes pour fermer la vallée
bord = np.minimum.reduce([x, z, TAILLE - 1 - x, TAILLE - 1 - z])
h += np.clip(1 - bord / 30.0, 0, 1) ** 2 * 35
h = np.maximum(h, 0.2)
# léger lissage : évite les mailles « vrillées » où le triangle affiché s'écarte de l'interpolation du serveur
from scipy.ndimage import gaussian_filter
h = gaussian_filter(h, 0.8).astype(np.float32)

# ---------------------------------------------------------------- pentes
gz, gx = np.gradient(h)
pente_deg = np.degrees(np.arctan(np.hypot(gx, gz)))

# ---------------------------------------------------------------- textures du sol (ids Terrain3D)
HERBE, ROCHE, TERRE, SABLE = 0, 1, 2, 3


def enc(base, overlay=0, blend=0, auto=False):
    return (np.uint32(base & 0x1F) << 27) | (np.uint32(overlay & 0x1F) << 22) | \
        (np.uint32(blend & 0xFF) << 14) | np.uint32(1 if auto else 0)


# herbe, avec la roche en surcouche qui apparaît avec la pente (pas d'autoshader : mal rendu en mode Compatibility)
melange = (np.clip((pente_deg - 20.0) / 16.0, 0, 1) * 255).astype(np.uint32)
controle = enc(HERBE, ROCHE, 0) | (melange << np.uint32(14))
controle = controle.astype(np.uint32)
sable = (h < NIVEAU_EAU + 1.0) & (d < largeur + 9) | (lac > 0.02) & (h < NIVEAU_EAU + 0.9)
controle[sable] = enc(SABLE)
# chemins : du village au gué et vers le nord
chemin = np.zeros_like(h, dtype=bool)
for (x0, z0, x1, z1) in [(205, 250, 290, 262), (205, 250, 190, 120), (205, 250, 150, 330)]:
    t = np.clip(((x - x0) * (x1 - x0) + (z - z0) * (z1 - z0)) / ((x1 - x0) ** 2 + (z1 - z0) ** 2), 0, 1)
    dist = np.hypot(x - (x0 + t * (x1 - x0)), z - (z0 + t * (z1 - z0)))
    chemin |= dist < 1.6 + 0.6 * detail
village_sol = dv < VILLAGE["r"] * (0.55 + 0.3 * detail)
controle[(chemin | village_sol) & ~sable] = enc(TERRE)
# texture « roche » en base sur les pentes très fortes (l'autoshader gère le reste)
controle[pente_deg > 42] = enc(ROCHE)

# teinte : herbe plus sombre en altitude et sous la forêt, un peu jaunie dans le fond de vallée
v = 0.86 + 0.14 * fbm(TAILLE, 16, 3, graine=GRAINE + 3)
foret = (x < 220) & (d > 70) | (z < 110)
teinte = np.stack([v * np.where(foret, 0.85, 1.0), v * np.where(foret, 0.93, 1.0), v * np.where(foret, 0.85, 0.94),
                   np.ones_like(v)], axis=-1)
couleur = (np.clip(teinte, 0, 1) * 255).astype(np.uint8)

# ---------------------------------------------------------------- ressources
ressources = []
pas_eau = h > NIVEAU_EAU + 0.6


def placer(type_, n, poids, distance_min):
    """Tire n positions selon une carte de poids, avec une distance minimale entre objets."""
    p = (poids / poids.sum()).ravel()
    tirage = rng.choice(p.size, size=n * 4, p=p)
    gardes = []
    for idx in tirage:
        zz, xx = divmod(int(idx), TAILLE)
        px, pz = xx + rng.random(), zz + rng.random()
        if any((px - a) ** 2 + (pz - b) ** 2 < distance_min ** 2 for a, b in gardes[-60:]):
            continue
        gardes.append((px, pz))
        ressources.append([len(ressources), type_, round(px, 2), round(pz, 2),
                           round(float(rng.random() * math.tau), 2), round(float(0.8 + rng.random() * 0.45), 2)])
        if len(gardes) >= n:
            break


hors_village = dv > VILLAGE["r"] + 8
base = pas_eau & hors_village & ~chemin & (pente_deg < 34) & (bord > 12)
foret_poids = np.where(foret, 1.0, 0.12) * (0.5 + fbm(TAILLE, 8, 3, graine=GRAINE + 11))
placer("pin", 420, base * foret_poids * (h > 14), 3.2)
placer("chene", 380, base * foret_poids * (h <= 22), 3.6)
placer("rocher", 110, pas_eau * (bord > 8) * (0.15 + np.clip(pente_deg - 18, 0, 30) / 30) * hors_village, 4.0)
placer("buisson_baies", 90, base * (0.3 + foret_poids) * (h < 30), 4.0)

# ---------------------------------------------------------------- textures (512 x 512, raccordables)
def texture(nom, couleur_a, couleur_b, cellules, octaves, contraste, graine, grain=0.0):
    n = fbm(512, cellules, octaves, periodique=True, graine=graine)
    n = np.clip((n - 0.5) * contraste + 0.5, 0, 1)
    if grain:
        n = np.clip(n + (bruit_valeur(512, 128, True, graine + 5) - 0.5) * grain, 0, 1)
    a, b = np.array(couleur_a, float), np.array(couleur_b, float)
    rgb = a[None, None, :] * (1 - n[..., None]) + b[None, None, :] * n[..., None]
    hauteur = (n * 255).astype(np.uint8)          # alpha = hauteur, utilisée pour le mélange
    img = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), hauteur])
    Image.fromarray(img, "RGBA").save(SORTIE / "textures" / f"{nom}.png")


(SORTIE / "textures").mkdir(parents=True, exist_ok=True)
texture("herbe", (46, 70, 28), (84, 108, 42), 8, 5, 1.6, 21, grain=0.35)
texture("roche", (70, 67, 62), (118, 112, 102), 6, 6, 2.0, 22, grain=0.25)
texture("terre", (98, 74, 50), (140, 110, 78), 10, 5, 1.5, 23, grain=0.4)
texture("sable", (170, 152, 112), (206, 190, 150), 12, 4, 1.2, 24, grain=0.5)
texture("neige", (214, 222, 232), (248, 250, 255), 8, 5, 1.4, 25, grain=0.2)   # palier 5 : remplace l'herbe en hiver

# ---------------------------------------------------------------- écriture
SORTIE.mkdir(exist_ok=True)
h.astype("<f4").tofile(SORTIE / "vallee_hauteurs.bin")
controle.astype("<u4").tofile(SORTIE / "vallee_controle.bin")
couleur.tofile(SORTIE / "vallee_couleur.bin")
apparition = {"x": VILLAGE["x"] + 6, "z": VILLAGE["z"] + 10}
meta = {
    "taille": TAILLE,
    "espacement": 1.0,
    "niveau_eau": NIVEAU_EAU,
    "hauteur_min": float(h.min()),
    "hauteur_max": float(h.max()),
    "graine": GRAINE,
    "village": VILLAGE,
    "gues": GUES,
    "veilleur": {"x": VILLAGE["x"] - 4, "z": VILLAGE["z"] + 4},
    "marchande": {"x": VILLAGE["x"] + 9, "z": VILLAGE["z"] - 6},
    "intendant": {"x": VILLAGE["x"] - 8, "z": VILLAGE["z"] - 7},
    "feu_village": {"x": VILLAGE["x"] - 1, "z": VILLAGE["z"] + 1},
    "apparition": apparition,
    "ressources_colonnes": ["id", "type", "x", "z", "rotation", "echelle"],
    "ressources": ressources,
}
(SORTIE / "vallee.json").write_text(json.dumps(meta, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
compte = {}
for r in ressources:
    compte[r[1]] = compte.get(r[1], 0) + 1
print(f"vallée {TAILLE} m, hauteurs {h.min():.1f} → {h.max():.1f} m, ressources : {compte}")

# aperçu (pour vérification humaine)
ombre = np.clip(0.55 + 0.45 * (-gx * 0.7 - gz * 0.7) / np.maximum(np.hypot(gx, gz), 0.3) * np.clip(np.hypot(gx, gz), 0, 1), 0, 1)
apercu = np.zeros((TAILLE, TAILLE, 3))
cols = {HERBE: (90, 125, 50), ROCHE: (130, 125, 118), TERRE: (125, 95, 64), SABLE: (195, 178, 135)}
base_id = (controle >> 27) & 0x1F
for k, c in cols.items():
    apercu[base_id == k] = c
apercu[(base_id == HERBE) & (pente_deg > 30)] = cols[ROCHE]
apercu *= ombre[..., None]
apercu[h < NIVEAU_EAU] = (50, 95, 140)
img = Image.fromarray(np.clip(apercu, 0, 255).astype(np.uint8))
from PIL import ImageDraw
dr = ImageDraw.Draw(img)
for r in ressources:
    c = {"pin": (20, 60, 25), "chene": (40, 90, 30), "rocher": (90, 90, 90), "buisson_baies": (150, 30, 60)}[r[1]]
    dr.ellipse([r[2] - 1.5, r[3] - 1.5, r[2] + 1.5, r[3] + 1.5], fill=c)
img.save(RACINE / "outils" / "apercu_vallee.png")
