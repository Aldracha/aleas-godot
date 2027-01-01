#!/usr/bin/env python3
"""Fabrique les sons d'Aléas qui viennent de vrais enregistrements libres de droits (licence CC0).

  python3 -I outils/sons_libres.py                  refait tous ces sons dans sons/
  python3 -I outils/sons_libres.py hache scie       seulement ceux-là
  python3 -I outils/sons_libres.py --credits        écrit docs/sons-credits.md (auteur et page d'origine de chaque fichier)

Les originaux ne sont pas dans le dépôt : ils sont téléchargés une fois, à une version fixée, dans ~/.cache/aleas-sons
(ou le dossier donné par la variable ALEAS_SONS). Il faut numpy et ffmpeg.
Chaque son est une fonction qui renvoie ses variantes ; les couches se découpent et se mélangent avec les aides du haut.
Les autres sons du jeu sont calculés par outils/generer_sons.py.
"""
import importlib.util, os, pathlib, subprocess, sys, tarfile, time, urllib.error, urllib.parse, urllib.request
import numpy as np

ICI = pathlib.Path(__file__).resolve().parent
_s = importlib.util.spec_from_file_location("generer_sons", ICI / "generer_sons.py")
g = importlib.util.module_from_spec(_s)
_s.loader.exec_module(g)
R = g.R
CACHE = pathlib.Path(os.environ.get("ALEAS_SONS", pathlib.Path.home() / ".cache" / "aleas-sons"))

# ------------------------------------------------------------------ d'où viennent les enregistrements
# Copies GitHub, fichier par fichier, des sons CC0 d'OpenGameArt (github.com/zuujis-cc0), figées à ces versions.
OGA = {3: "3b62423ed6c29b2a5e173209edb3686f8dff6c18", 6: "b76336673acf60555705512a96937609958984ed", 8: "f6a6985c6e6afd51e6219e77f01a789f82cc0c66",
       9: "4c8ca812745b12d1bc4322097e7869a861de629e", 10: "538d3bddc49aa1df623de928267b7c7bcdfad7a6",
       11: "a9b33a0416afc42cff1f4fbbe86b80396819818d", 12: "d599dc24f1c1be92bf43dd92205bcab18a6b9e3d"}
KENNEY = "https://raw.githubusercontent.com/Boyquotes/kenney-rpg-audio-for-godot/22eb79bb843bbcadcaa6ed119353a33265ffad11/addons/kenney%20rpg%20audio/"
NPM = "https://registry.npmjs.org/game-sound-effects/-/game-sound-effects-0.2.6.tgz"
# lot : (numéro du dépôt, début du chemin, auteur, page : opengameart.org/content/…)
LOTS = {
    "cuir": (11, "footsteps-leather-cloth-armor/footsteps/footsteps/", "HaelDB", "footsteps-leather-cloth-armor"),
    "fantozzi": (11, "fantozzis-footsteps-grasssand-stone/Fantozzi-footsteps/Fantozzi-footsteps/ogg/Fantozzi-", "qubodup", "fantozzis-footsteps-grasssand-stone"),
    "sfx2": (9, "100-cc0-sfx-2/sfx_100_v2/sfx100v2_", "rubberduck", "100-cc0-sfx-2"),
    "eau": (10, "40-cc0-water-splash-slime-sfx/water-splash-slime-sfx/", "rubberduck", "40-cc0-water-splash-slime-sfx"),
    "boisfer": (10, "100-cc0-metal-and-wood-sfx/100-CC0-wood-metal-SFX/", "rubberduck", "100-cc0-metal-and-wood-sfx"),
    "casse": (10, "75-cc0-breaking-falling-hit-sfx/sfx_breaking_and_falling/bfh1_", "rubberduck", "75-cc0-breaking-falling-hit-sfx"),
    "rpg": (10, "80-cc0-rpg-sfx/80-CC0-RPG-SFX_0/", "rubberduck", "80-cc0-rpg-sfx"),
    "coffre": (10, "beansjam-mobile-soundpack-by-m1chiboi/sounds beansjam mobile by m1chiboi/", "m1chiboi", "beansjam-mobile-soundpack-by-m1chiboi"),
    "serrure": (10, "door-lock-sounds/DoorLockSounds/DoorLockSounds/", "Cough-E", "door-lock-sounds"),
    "owlish": (10, "sound-effects-pack/Owlish Media Sound Effects/", "OwlishMedia", "sound-effects-pack"),
    "atelier": (11, "68-workshop-sounds/workshop/workshop/workshop - ", "bart", "68-workshop-sounds"),
    "tiny": (11, "fantasy-sound-effects-tinysized-sfx/tinysized/sfx-cc0/", "Vehicle", "fantasy-sound-effects-tinysized-sfx"),
    "feuilles": (12, "20-rustles-dry-leaves/qubodup-rustle/rustle/", "qubodup", "20-rustles-dry-leaves"),
    "souffles": (12, "swishes-sound-pack/swishes/swishes/", "artisticdude", "swishes-sound-pack"),
    "herbes": (6, "various-sound-effects-0/", "Spring Spring", "various-sound-effects-0"),
    "armes1": (8, "medieval-sound-effects-weapon-textures/medieval_sfx_textures_1_of_2/", "MedicineStorm", "medieval-sound-effects-weapon-textures"),
    "armes2": (8, "medieval-sound-effects-weapon-textures/medieval_sfx_textures_2_of_2/", "MedicineStorm", "medieval-sound-effects-weapon-textures"),
    "pages": (9, "10-book-page-flips/book_flips_-_starninjas/", "StarNinjas", "10-book-page-flips"),
    "croque": (9, "7-eating-crunches/crunch_-_tito/", "StarNinjas", "7-eating-crunches"),
    "orage": (9, "rain-long-thunder/", "WuxiaScrub", "rain-long-thunder"),
    "pelle": (9, "shovel-sound/", "themightyglider", "shovel-sound"),
    "arbre": (9, "tree-creaking/", "AntumDeluge", "tree-creaking"),
}
HIBOUX = {"owl-1": ("howebzar", "https://freesound.org/s/415153/"), "owl-3": ("nigelcoop", "https://freesound.org/s/72718/")}

servis = {}             # (auteur, page) -> {fichier: {sons}}
_en_cours = ""
_lus = {}


def _telecharger(url, but):
    if not but.exists():
        but.parent.mkdir(parents=True, exist_ok=True)
        tmp = but.with_name(but.name + ".part")
        for essai in range(6):
            try:
                with urllib.request.urlopen(url, timeout=120) as r:
                    tmp.write_bytes(r.read())
                break
            except urllib.error.HTTPError as e:      # 429 : GitHub demande de ralentir
                if e.code != 429 or essai == 5:
                    raise
                time.sleep(15 * (essai + 1))
        tmp.rename(but)
    return but


def _original(lot, nom):
    if lot == "kenney":
        qui, f = ("Kenney", "https://kenney.nl/assets/rpg-audio"), _telecharger(KENNEY + nom, CACHE / "kenney" / nom)
    elif lot == "hibou":
        qui, f = HIBOUX[nom], CACHE / "freesound" / (nom + ".mp3")
        if not f.exists():
            with tarfile.open(_telecharger(NPM, CACHE / "game-sound-effects-0.2.6.tgz")) as t:
                f.parent.mkdir(parents=True, exist_ok=True)
                f.write_bytes(t.extractfile(f"package/public/sounds/freesound/{nom}.mp3").read())
    else:
        n, debut, auteur, page = LOTS[lot]
        qui = (auteur, "https://opengameart.org/content/" + page)
        url = f"https://raw.githubusercontent.com/zuujis-cc0/opengameart-sound-effect-{n}/{OGA[n]}/" + urllib.parse.quote(debut + nom)
        f = _telecharger(url, CACHE / f"oga-{n}" / (debut + nom))
    servis.setdefault(qui, {}).setdefault(f.name, set()).add(_en_cours)
    return f


# ------------------------------------------------------------------ aides
def lire(lot, nom, a=0.0, b=None, v=1.0):
    """Un enregistrement en mono, coupé de a à b secondes, joué à la vitesse v (0,8 = plus grave et plus long). Crête à 1."""
    f = _original(lot, nom)
    if f not in _lus:
        o = subprocess.run(["ffmpeg", "-v", "error", "-i", str(f), "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        _lus[f] = np.frombuffer(o, np.float32).astype(float)
    x = _lus[f][int(a * R):None if b is None else int(b * R)]
    if v != 1.0:
        x = np.interp(np.arange(int(len(x) / v)) * v, np.arange(len(x)), x)
    return un(bords(x))


def un(x):
    return x / max(np.abs(x).max(), 1e-9)


def bords(x, entree=0.001, sortie=0.015):
    x = x.copy()
    n, m = max(int(entree * R), 1), min(max(int(sortie * R), 1), len(x))
    x[:n] *= np.linspace(0, 1, n)[:len(x)]
    x[-m:] *= np.linspace(1, 0, m)
    return x


def filtrer(x, gain):
    """gain(f) : amplitude pour chaque fréquence."""
    n = len(x) + R // 20
    return np.fft.irfft(np.fft.rfft(x, n) * gain(np.maximum(np.fft.rfftfreq(n, 1 / R), 1.0)), n)[:len(x)]


def grave(x, f):                    # ne garde que ce qui est sous f
    return filtrer(x, lambda q: 1 / np.sqrt(1 + (q / f) ** 6))


def aigu(x, f):                     # ne garde que ce qui est au-dessus de f
    return filtrer(x, lambda q: 1 / np.sqrt(1 + (f / q) ** 6))


def doux(x, f, db):                 # relève (ou baisse, db < 0) tout ce qui dépasse f
    return filtrer(x, lambda q: 10 ** (db / 20 / (1 + (f / q) ** 2)))


def bosse(x, f, db, largeur=0.5):   # une couleur : seau de bois, coffre…
    return filtrer(x, lambda q: 10 ** (db / 20 * np.exp(-(np.log2(q / f) / largeur) ** 2)))


def cale(x, seuil=0.12):
    """Coupe ce qui précède le choc : dans le jeu, le son part à l'instant du geste."""
    k = int(np.argmax(np.abs(x) > seuil * np.abs(x).max()))
    return bords(x[max(0, k - int(0.002 * R)):])


def sec(x, tenue, chute):
    """Étouffe la résonance : après « tenue » s, le son s'éteint en « chute » s."""
    t = np.arange(len(x)) / R
    return x * np.exp(-np.maximum(t - tenue, 0) / chute)


def debruit(x, fond, force=1.6, reste=0.08):
    """Retire un bruit de fond régulier (pluie, souffle) d'après un passage où l'on n'entend que lui."""
    n, p, h = 2048, 512, np.hanning(2048)
    P = np.mean([np.abs(np.fft.rfft(fond[i:i + n] * h)) for i in range(0, len(fond) - n, p)], 0) * force
    y, w = np.zeros(len(x) + 2 * n), np.zeros(len(x) + 2 * n)
    z = np.concatenate([np.zeros(n), x, np.zeros(n)])
    for i in range(0, len(z) - n, p):
        X = np.fft.rfft(z[i:i + n] * h)
        y[i:i + n] += np.fft.irfft(X * np.maximum(1 - (P / (np.abs(X) + 1e-12)) ** 2, reste ** 2) ** 0.5) * h
        w[i:i + n] += h * h
    return (y / np.maximum(w, 1e-3))[n:n + len(x)]


def mix(duree, *couches):
    """couches : (son, départ en s, force). Chacune est d'abord ramenée à une crête de 1."""
    x = np.zeros(int(duree * R))
    for son, t, force in couches:
        i = int(t * R)
        s = un(son)[:max(len(x) - i, 0)]
        x[i:i + len(s)] += s * force
    return bords(x, 0.0005, min(0.06, duree * 0.2))


def fort(x):
    """Force ressentie (dB) : les 50 ms les plus fortes, avec la sensibilité de l'oreille selon la fréquence."""
    y = filtrer(x, lambda q: 1.26 * 12194 ** 2 * q ** 4 / ((q ** 2 + 20.6 ** 2) * np.sqrt((q ** 2 + 107.7 ** 2) * (q ** 2 + 737.9 ** 2)) * (q ** 2 + 12194 ** 2)))
    n = int(0.05 * R)
    c = np.cumsum(np.concatenate([np.zeros(n), y ** 2, np.zeros(n)]))
    return 10 * np.log10((c[n:] - c[:-n]).max() / n + 1e-12)


# ------------------------------------------------------------------ les pas
def pas_terre():
    botte = ["step_lth1.ogg", "step_lth2.ogg", "step_lth33.ogg", "step_lth4.ogg"]
    sable = ["SandL1.ogg", "SandR1.ogg", "SandL2.ogg", "SandR2.ogg"]
    for k in range(4):
        sol = cale(lire("tiny", "soil-steps-01.wav", *[(0.14, 0.5), (0.78, 1.15)][k % 2], v=[1.0, 1.0, 0.92, 1.08][k]))
        yield mix(0.36, (sol, 0, 0.8), (grave(lire("cuir", botte[k]), 1800), 0, 0.7), (grave(aigu(lire("fantozzi", sable[k]), 500), 4500), 0.008, 0.16))


def pas_pierre():
    botte = ["step_lth1.ogg", "step_lth2.ogg", "step_lth33.ogg", "step_lth4.ogg"]
    for k, n in enumerate(["StoneL1.ogg", "StoneR1.ogg", "StoneL2.ogg", "StoneR2.ogg", "StoneL3.ogg", "StoneR3.ogg"]):
        yield mix(0.34, (sec(cale(lire("fantozzi", n)), 0.09, 0.09), 0, 1.0), (grave(lire("cuir", botte[k % 4]), 420), 0, 0.55))


def pas_eau():
    for pied, eau, v in [("footstep_wet_02.ogg", "splash_15.ogg", 0.95), ("footstep_wet_03.ogg", "splash_14.ogg", 0.9), ("footstep_wet_01.ogg", "splash_06.ogg", 0.85)]:
        yield mix(0.5, (cale(lire("sfx2", pied)), 0, 0.8), (doux(lire("eau", eau, v=v), 5000, -5), 0.02, 0.7))


# ------------------------------------------------------------------ les outils
def hache():
    for corps, eclat, v in [("wood_hit_01.ogg", "wood_cracking_03.ogg", 0.92), ("wood_hit_04.ogg", "wood_cracking_02.ogg", 0.95), ("wood_hit_06.ogg", "wood_cracking_04.ogg", 0.85), ("wood_hit_01.ogg", "wood_cracking_01.ogg", 0.82)]:
        yield mix(0.26, (sec(cale(lire("boisfer", corps, v=v)), 0.028, 0.035), 0, 1.0), (sec(cale(lire("boisfer", eclat)), 0.02, 0.03), 0.002, 0.3),
                  (sec(grave(cale(lire("casse", "hit_07.ogg")), 260), 0.03, 0.03), 0, 0.55))


def pioche():
    for corps, lot, v in [("rock_hit_01.ogg", "casse", 0.8), ("rock_breaking_03.ogg", "casse", 0.85), ("stones_01.ogg", "sfx2", 0.7)]:
        yield mix(0.5, (sec(doux(cale(lire(lot, corps, v=v)), 5000, -4), 0.05, 0.05), 0, 1.0), (sec(grave(cale(lire("casse", "hit_07.ogg", v=1.15)), 500), 0.02, 0.025), 0, 0.4),
                  (sec(grave(cale(lire("boisfer", "hammer_04.ogg", v=0.8)), 3000), 0.015, 0.02), 0, 0.35), (doux(lire("rpg", "stones_03.ogg", 0.1, 0.5, 0.9), 4000, -6), 0.09, 0.13))


def burin():
    for coup, v, eclat in [("hammer_02.ogg", 0.8, 0.10), ("hammer_04.ogg", 0.85, 0.13), ("hammer_03.ogg", 0.75, 0.08)]:
        yield mix(0.34, (sec(grave(cale(lire("boisfer", coup, v=v)), 4200), 0.02, 0.028), 0, 0.8), (sec(doux(cale(lire("casse", "rock_hit_01.ogg")), 5000, -4), 0.03, 0.03), 0.001, 0.7),
                  (doux(lire("rpg", "stones_04.ogg", 0.0, 0.2, 0.9), 4000, -6), eclat, 0.12))


def marteau():
    for t, clou, v in [(0.095, "wood_hammer_01.ogg", 1.0), (0.675, "wood_hammer_02.ogg", 1.12), (1.205, "wood_hammer_01.ogg", 0.93), (2.2, "wood_hammer_02.ogg", 1.06)]:
        yield mix(0.42, (sec(cale(lire("atelier", "metal hammering 3.wav", t - 0.03, t + 0.42)), 0.06, 0.12), 0, 1.0), (sec(cale(lire("tiny", "metal-hammer-hit-01.wav", 0, 0.4, v)), 0.05, 0.09), 0, 0.55), (sec(cale(lire("boisfer", clou)), 0.04, 0.05), 0, 0.45))


def scie():
    for a, b in [(2.09, 2.45), (3.12, 3.46), (4.55, 4.88), (5.21, 5.53)]:
        x = doux(aigu(lire("tiny", "handsaw-sawing-wood-01.wav", a, b, 0.9), 170), 6500, -4)
        yield mix(len(x) / R, (bords(x, 0.04, 0.07), 0, 1.0))


def creuse():
    for v in (1.0, 0.92, 1.07):
        x = doux(aigu(cale(lire("pelle", "shovel_0.ogg", v=v)), 45), 4500, -7)
        yield mix(0.92, (x, 0, 1.0), (sec(grave(cale(lire("casse", "hit_07.ogg", v=0.9)), 240), 0.05, 0.05), 0.0, 0.45), (grave(lire("fantozzi", "SandL1.ogg", v=0.8), 2600), 0.56, 0.22))


def arrose():
    d = 1.9
    g.rnd = np.random.default_rng(3)
    pluie = g.arrose()
    jet = aigu(lire("eau", "loop_water_03.ogg", 0.3, 0.3 + d), 260)
    yield bords(mix(d, (jet, 0, 1.0), (grave(pluie, 3200), 0, 0.4), (lire("tiny", "water-pour-01.wav", 0.1, 1.6), 0.1, 0.3)), 0.18, 0.45)


def navette():
    for lance, v in [("wood_misc_08.ogg", 1.0), ("wood_misc_07.ogg", 1.1)]:
        bat = sec(cale(lire("atelier", "wood clap.wav", 0.26, 0.6, 0.8 * v)), 0.03, 0.045)
        yield mix(0.62, (sec(cale(lire("boisfer", lance, v=1.2)), 0.03, 0.04), 0, 0.4), (aigu(lire("kenney", "cloth_1.ogg", 0.0, 0.3, 1.3), 500), 0.03, 0.16),
                  (bat, 0.27, 1.0), (sec(grave(cale(lire("casse", "hit_07.ogg", v=1.2)), 350), 0.03, 0.04), 0.27, 0.5), (bat, 0.43, 0.45))


def feuilles():
    for lot, n, a, b, brin in [("feuilles", "rustle09.flac", 0.0, 0.55, "wood-twigs-break-01.wav"), ("feuilles", "rustle02.flac", 0.0, 0.58, "wood-twigs-break-02.wav"), ("herbes", "rustling_of_the_weeds.wav", 0.02, 0.6, "wood-twigs-break-01.wav")]:
        tige = cale(lire("tiny", brin, 0.18 if "01" in brin else 0.45, None, 0.75))
        yield bords(mix(0.58, (doux(aigu(lire(lot, n, a, b), 160), 5500, -6), 0, 1.0), (doux(sec(tige, 0.02, 0.03), 5000, -5), 0.2, 0.55)), 0.01, 0.15)


def lait():
    """Le jet dans le seau de bois : une gerbe très courte, colorée par le seau."""
    for n, a, v in [("splash_06.ogg", 0.01, 0.9), ("splash_15.ogg", 0.04, 0.85), ("splash_08.ogg", 0.02, 0.9)]:
        x = lire("eau", n, a, a + 0.32, v)
        t = np.arange(len(x)) / R
        x = x * np.minimum(t / 0.025, 1) * np.exp(-np.maximum(t - 0.07, 0) / 0.07)
        yield mix(0.36, (bosse(bosse(doux(aigu(x, 220), 6000, -5), 480, 9), 1150, 5, 0.35), 0, 1.0))


def ramasse():
    yield mix(0.34, (lire("kenney", "handle_small_leather.ogg"), 0, 0.8), (grave(lire("kenney", "drop_leather.ogg"), 1500), 0.05, 0.35), (lire("kenney", "cloth_4.ogg"), 0.0, 0.35))
    yield mix(0.34, (lire("kenney", "handle_small_leather_2.ogg"), 0, 0.7), (lire("tiny", "cloth-pouch-shake-01.wav", 0.08, 0.42), 0.02, 0.6), (grave(lire("kenney", "drop_leather.ogg", v=1.12), 1500), 0.08, 0.3))
    yield mix(0.34, (lire("kenney", "handle_small_leather.ogg", v=0.9), 0, 0.6), (lire("tiny", "cloth-pouch-shake-02.wav", 0.02, 0.4), 0.02, 0.6), (lire("kenney", "cloth_4.ogg", v=1.1), 0.0, 0.4))


# ------------------------------------------------------------------ manger, chasser, tomber
def manger():
    for n, a, b in [("crunch.4.ogg", 0.115, 0.5), ("crunch.6.ogg", 0.15, 0.55), ("crunch.5.ogg", 0.28, 0.6), ("crunch.2.ogg", 0.39, 0.78)]:
        yield mix(0.42, (doux(aigu(lire("croque", n, a, b), 90), 5000, -5), 0, 1.0))


def boire():
    s = "Human/drink-sip-and-swallow.wav"
    yield mix(1.55, (aigu(lire("owlish", s, 0.05, 0.6), 90), 0, 0.75), (aigu(lire("owlish", s, 1.1, 1.62), 80), 0.62, 1.0), (aigu(lire("owlish", s, 1.68, 2.2), 200), 1.13, 0.3))


def arc():
    for t in (0.10, 0.46, 1.27, 2.10):
        x = aigu(cale(lire("armes1", "English Longbow Shoot.wav", t - 0.03, t + 0.33)), 75)
        yield mix(0.34, (sec(x, 0.05, 0.06), 0, 1.0), (doux(lire("souffles", "swish-3.wav", v=1.1), 700, 6), 0.0, 0.3))


def lame():
    for n, v in [("swish-9.wav", 0.7), ("swish-7.wav", 0.72), ("swish-3.wav", 0.6)]:
        yield bords(mix(0.28, (doux(aigu(lire("souffles", n, v=v), 160), 900, 17), 0, 1.0)), 0.01, 0.06)


def chute():
    """Le corps qui touche le sol : un choc sourd, l'étoffe et le cuir, un peu de terre, puis le second appui."""
    for v, habit, sable in [(0.85, "cloth_2.ogg", "SandL1.ogg"), (0.78, "cloth_4.ogg", "SandR1.ogg"), (0.92, "cloth_1.ogg", "SandL2.ogg")]:
        choc = cale(lire("casse", "hit_02.ogg", v=v))
        yield mix(0.62, (sec(grave(choc, 700), 0.09, 0.08), 0, 1.0), (cale(lire("tiny", "boots-leather-jump-01.wav", v=v)), 0.0, 0.7), (lire("kenney", "drop_leather.ogg", v=0.85), 0.0, 0.5),
                  (doux(lire("kenney", habit, v=0.9), 700, 5), 0.03, 0.35), (grave(lire("fantozzi", sable, v=0.8), 3500), 0.02, 0.28), (sec(grave(choc, 400), 0.04, 0.05), 0.17, 0.4), (grave(lire("fantozzi", "SandR2.ogg", v=0.8), 3000), 0.19, 0.16))


def plouf():
    yield mix(1.3, (lire("eau", "splash_04.ogg", v=0.9), 0, 0.8), (doux(cale(lire("eau", "splash_05.ogg", v=0.75)), 5000, -4), 0.0, 1.0), (doux(lire("eau", "splash_08.ogg", v=0.75), 5000, -5), 0.12, 0.5))


# ------------------------------------------------------------------ arbres, maisons, objets
def arbre_tombe():
    rnd = np.random.default_rng(7)
    c = [(lire("arbre", "tree_creak.flac", 0.1, 1.75, 0.95), 0.0, 0.7)]
    fibres = [("boisfer", f"wood_cracking_0{k}.ogg") for k in (4, 2, 3, 1)] + [("casse", f"wood_breaking_0{k}.ogg") for k in (2, 4, 1, 3)]
    for k, t in enumerate([0.0, 0.42, 0.72, 0.95, 1.12, 1.25, 1.36, 1.45, 1.52, 1.58]):       # les fibres cèdent de plus en plus vite
        c.append((doux(cale(lire(*fibres[k % 8], v=rnd.uniform(0.55, 0.8))), 5000, -4), t, 0.45 + 0.06 * k))
    c += [(cale(lire("boisfer", "wood_breaking_01.ogg", v=0.6)), 1.64, 1.25), (cale(lire("casse", "wood_breaking_03.ogg", v=0.55)), 1.66, 1.0), (grave(cale(lire("casse", "hit_02.ogg", v=0.9)), 400), 1.64, 0.6)]      # le tronc casse
    houppier = lire("feuilles", "rustle07.flac", 0.0, 1.35, 0.95)
    c.append((doux(aigu(houppier * np.linspace(0.1, 1, len(houppier)) ** 1.5, 250), 5000, -6), 1.6, 0.5))
    s = 2.95                                                                                   # il touche le sol
    c += [(grave(cale(lire("casse", "hit_02.ogg", v=0.6)), 500), s, 1.7), (cale(lire("casse", "wood_falling_01.ogg", v=0.65)), s, 0.7), (cale(lire("boisfer", "wood_falling_01.ogg", v=0.6)), s + 0.03, 0.5),
          (cale(lire("boisfer", "wood_breaking_01.ogg", v=0.75)), s + 0.02, 0.6), (doux(lire("feuilles", "rustle02.flac", v=0.7), 5000, -6), s, 0.7), (doux(cale(lire("casse", "wood_breaking_04.ogg", v=0.7)), 5000, -4), s + 0.34, 0.3),
          (doux(cale(lire("boisfer", "wood_cracking_02.ogg", v=0.7)), 5000, -4), s + 0.62, 0.2)]
    yield bords(g.reverb(mix(4.4, *c), 1.0, 0.1, 3000)[:int(4.4 * R)], 0.0005, 0.5)


def porte_ouvre():
    for n, b, cri, v, t in [("door_open_1.ogg", 0.92, "creak_1.ogg", 0.62, 0.3), ("door_open_2.ogg", 1.2, "creak_3.ogg", 0.5, 0.36)]:
        yield bords(mix(1.25, (cale(lire("kenney", n, 0, b), 0.05), 0.02, 1.0), (cale(lire("kenney", "metal_latch.ogg", v=0.85)), 0, 0.35), (doux(lire("kenney", cri, v=v), 2500, -6), t, 0.4)), 0.0005, 0.2)


def coffre():
    yield mix(1.25, (cale(lire("kenney", "metal_latch.ogg", v=0.75)), 0, 0.55), (bords(lire("coffre", "chestopen.wav", 0.0, 0.85), 0.08, 0.15), 0.12, 0.8), (sec(cale(lire("boisfer", "wood_hit_08.ogg", v=0.8)), 0.05, 0.07), 0.93, 0.8))


# ------------------------------------------------------------------ crochetage (1er janvier)
def serr_touche():                                     # une cheville libre : petit tic clair
    for v, f in [(1.25, 900), (1.4, 1100), (1.15, 800)]:
        yield mix(0.16, (sec(aigu(cale(lire("kenney", "metal_click.ogg", 0.09, 0.26, v)), f), 0.006, 0.02), 0, 1.0), (sec(grave(cale(lire("boisfer", "metal_hit_03.ogg", v=1.3)), 2500), 0.004, 0.012), 0, 0.3))


def serr_dure():                                       # celle que le pêne coince : plus sourd, avec du corps
    for v in (0.95, 1.05):
        yield mix(0.24, (sec(grave(cale(lire("serrure", "LockedDoorHandleJiggle.ogg", 0.07, 0.24, v)), 2600), 0.02, 0.04), 0, 1.0), (sec(grave(cale(lire("boisfer", "wood_close_01.ogg", v=1.5)), 900), 0.01, 0.03), 0, 0.6))


def serr_declic():                                     # net et clair
    for v in (1.0, 1.1):
        yield mix(0.34, (sec(cale(lire("serrure", "UnlockDoor.ogg", 0.19, 0.45, v)), 0.03, 0.05), 0, 1.0), (sec(aigu(cale(lire("kenney", "metal_latch.ogg", v=1.1)), 1500), 0.01, 0.03), 0.004, 0.45))


def serr_faux():                                       # le même, mat : il manque l'aigu
    for v in (0.82, 0.9):
        yield mix(0.3, (sec(grave(cale(lire("serrure", "UnlockDoor.ogg", 0.19, 0.45, v)), 1500), 0.02, 0.04), 0, 1.0), (sec(grave(cale(lire("boisfer", "wood_close_02.ogg", v=1.4)), 700), 0.01, 0.04), 0, 0.5))


def serr_haut():                                       # trop haut : la cheville se coince, claquement sec
    yield mix(0.5, (sec(cale(lire("boisfer", "metal_hit_01.ogg", v=0.8)), 0.03, 0.06), 0, 0.9), (sec(grave(cale(lire("casse", "metal_hit_02.ogg", v=0.7)), 2500), 0.03, 0.08), 0.01, 0.7))


def serr_relache():                                    # tout retombe
    c = [(sec(cale(lire("serrure", "LockedDoorHandleJiggle.ogg", a, b, v)), 0.03, 0.05), t, f) for a, b, v, t, f in [(0.07, 0.24, 1.0, 0.0, 1.0), (0.24, 0.4, 1.1, 0.07, 0.8), (0.4, 0.6, 0.95, 0.13, 0.7), (0.07, 0.24, 1.2, 0.18, 0.5)]]
    yield mix(0.5, *c)


def serr_bute():                                       # le crochet racle une cheville
    for v in (1.2, 1.35):
        yield mix(0.2, (sec(aigu(cale(lire("kenney", "metal_click.ogg", 0.25, 0.45, v)), 1200), 0.02, 0.03), 0, 1.0), (sec(cale(lire("boisfer", "metal_hit_05.ogg", v=1.4)), 0.008, 0.015), 0.01, 0.3))


def serr_plie():                                       # le crochet plie
    yield bords(mix(0.5, (aigu(lire("kenney", "creak_2.ogg", 0.1, 0.5, 1.5), 900), 0, 1.0)), 0.02, 0.15)


def serr_casse():                                      # … et casse
    yield mix(0.7, (cale(lire("boisfer", "wood_cracking_03.ogg", v=1.35)), 0, 0.5), (sec(cale(lire("boisfer", "metal_hit_04.ogg", v=1.35)), 0.05, 0.09), 0.005, 1.0), (sec(aigu(cale(lire("boisfer", "metal_falling_01.ogg", v=1.3)), 1500), 0.2, 0.1), 0.22, 0.3))


def serr_ouvre():                                      # le pêne recule
    yield mix(0.75, (cale(lire("serrure", "UnlockDoor.ogg", 0.15)), 0, 1.0), (sec(cale(lire("kenney", "metal_latch.ogg", v=0.7)), 0.05, 0.06), 0.16, 0.7), (sec(grave(cale(lire("boisfer", "wood_close_01.ogg")), 1200), 0.04, 0.08), 0.17, 0.5))


def pieces():
    for n, b, v in [("item_coins_01.ogg", 0.4, 0.92), ("item_coins_02.ogg", 0.6, 1.0), ("item_coins_03.ogg", 0.46, 0.9)]:
        yield mix(0.6, (sec(doux(lire("rpg", n, 0, b, v), 3500, -8), 0.22, 0.09), 0, 1.0), (lire("kenney", "handle_small_leather.ogg"), 0.0, 0.3))


def papier():
    for n, a, b in [("book_flip.5.ogg", 0.2, 0.74), ("book_flip.4.ogg", 0.12, 0.6), ("book_flip.8.ogg", 0.07, 0.55)]:
        x = aigu(lire("pages", n, a, b), 110)
        yield bords(mix(len(x) / R, (x, 0, 1.0)), 0.01, 0.08)


# ------------------------------------------------------------------ le ciel et la nuit
def tonnerre():
    """D'abord le claquement, franc ; puis le roulement qui s'éloigne."""
    def claque(noms, v):
        c = [(sec(doux(cale(lire("casse", n, v=v * (1 + 0.13 * k))), 2200, -5), 0.09, 0.16), 0.045 * k, 1.0 - 0.18 * k) for k, n in enumerate(noms)]
        return mix(1.2, *c)
    t = np.arange(int(6.5 * R)) / R
    tout = lire("orage", "rain-thunder.ogg")
    vrai = debruit(tout[int(22.45 * R):int(28.95 * R)], tout[int(4 * R):int(16 * R)])[:len(t)]
    yield bords(mix(6.5, (vrai * np.exp(-t * 0.36), 0, 1.0), (claque(["hit_12.ogg", "falling_06.ogg", "hit_01.ogg"], 0.38), 0, 0.62), (grave(cale(lire("casse", "hit_02.ogg", v=0.45)), 300), 0, 0.8)), 0.0005, 1.5)
    loin = lire("sfx2", "thunder_01.ogg", 0.55, 5.2, 0.85)
    t = np.arange(len(loin)) / R
    yield bords(mix(5.4, (loin * np.exp(-t * 0.35), 0.05, 1.0), (claque(["falling_06.ogg", "hit_01.ogg", "hit_12.ogg"], 0.33), 0, 0.62), (grave(cale(lire("casse", "hit_02.ogg", v=0.4)), 300), 0, 0.8)), 0.0005, 1.4)


def chouette():
    a, b = lire("hibou", "owl-3"), lire("hibou", "owl-1")
    yield bords(aigu(a, 250)[int(0.3 * R):int(4.75 * R)], 0.05, 0.3)
    yield bords(aigu(debruit(b, b[int(1.45 * R):int(2.7 * R)]), 300)[int(0.3 * R):], 0.05, 0.12)


# nom : (fonction, force ressentie visée en dB, crête maximale). Les forces reprennent celles des sons d'avant.
SONS = {
    "pas_terre": (pas_terre, -22, 0.6), "pas_pierre": (pas_pierre, -21, 0.6), "pas_eau": (pas_eau, -19, 0.6),
    "hache": (hache, -18, 0.95), "pioche": (pioche, -18, 0.85), "burin": (burin, -20, 0.7), "marteau": (marteau, -18, 0.8), "scie": (scie, -17, 0.6),
    "creuse": (creuse, -18, 0.75), "arrose": (arrose, -19, 0.5), "navette": (navette, -20, 0.7), "feuilles": (feuilles, -21, 0.55), "lait": (lait, -21, 0.5),
    "ramasse": (ramasse, -21, 0.5), "manger": (manger, -21, 0.6), "boire": (boire, -20, 0.6), "arc": (arc, -19, 0.8), "lame": (lame, -19, 0.6),
    "chute": (chute, -19, 0.95), "plouf": (plouf, -17, 0.8),
    "arbre_tombe": (arbre_tombe, -14, 0.95), "porte_ouvre": (porte_ouvre, -20, 0.7), "coffre": (coffre, -21, 0.6), "tonnerre": (tonnerre, -13, 0.97),
    "chouette": (chouette, -17, 0.5), "pieces": (pieces, -20, 0.5), "papier": (papier, -19, 0.5),
    "serr_touche": (serr_touche, -24, 0.4), "serr_dure": (serr_dure, -22, 0.55), "serr_declic": (serr_declic, -19, 0.7), "serr_faux": (serr_faux, -20, 0.6),
    "serr_haut": (serr_haut, -17, 0.85), "serr_relache": (serr_relache, -19, 0.7), "serr_bute": (serr_bute, -22, 0.5), "serr_plie": (serr_plie, -23, 0.4),
    "serr_casse": (serr_casse, -16, 0.9), "serr_ouvre": (serr_ouvre, -18, 0.8),
}


def finir(x, force, crete):
    x = x - np.mean(x)
    x = un(x) * crete
    x *= 10 ** ((force - fort(x)) / 20)
    haut = np.abs(x).max()
    if haut > crete:                 # une pointe dépasse : on l'arrondit, de 5 dB au plus
        x *= min(1.0, crete * 10 ** (5 / 20) / haut)
        x = np.where(np.abs(x) > crete * 0.6, np.sign(x) * crete * (0.6 + 0.4 * np.tanh((np.abs(x) / crete - 0.6) / 0.4)), x)
    return x


def credits():
    L = ["# Origine des sons enregistrés", "", "Tous ces enregistrements sont sous licence **CC0** (domaine public) : libres d'usage, même dans un jeu vendu, et sans",
         "obligation de citer. On les cite quand même. Ils sont découpés, mélangés et filtrés par `outils/sons_libres.py`, qui écrit cette page.", "",
         "| Auteur | Page d'origine | Fichiers | Sert à |", "|---|---|---|---|"]
    for (auteur, page), fics in sorted(servis.items(), key=lambda q: q[0][0].lower()):
        L.append(f"| {auteur} | <{page}> | {', '.join(sorted(fics))} | {', '.join(sorted(set().union(*fics.values())))} |")
    (ICI.parent / "docs" / "sons-credits.md").write_text("\n".join(L) + "\n", encoding="utf-8")


def main():
    global _en_cours
    noms = [a for a in sys.argv[1:] if a in SONS] or list(SONS)
    for nom in noms:
        fn, force, crete = SONS[nom]
        _en_cours = nom
        xs = [finir(x, force, crete) for x in fn()]
        for v in g.DOSSIER.glob(nom + "*.ogg"):        # l'ancien nombre de variantes peut être différent
            if v.stem == nom or v.stem[len(nom) + 1:].isdigit():
                v.unlink()
        for k, x in enumerate(xs):
            fic = g.DOSSIER / (f"{nom}_{k + 1}.ogg" if len(xs) > 1 else f"{nom}.ogg")
            g.ecrire(x, fic)
            print(f"{fic.name:20s} {len(x) / R:5.2f} s  {fic.stat().st_size // 1024:4d} ko  crête {np.abs(x).max():.2f}  force {fort(x):6.1f} dB")
    if "--credits" in sys.argv and len(noms) == len(SONS):
        credits()


if __name__ == "__main__":
    main()
