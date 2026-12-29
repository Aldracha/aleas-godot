"""Les 16 matières du corps universel, rangées en 4 x 4 : matieres.webp (couleur ; transparence = part qui prend la teinte)
et reliefs.webp (relief en rouge et vert, rugosité en bleu, métal dans la transparence).
Là où la matière prend la teinte, elle est ramenée à un gris moyen : couleur finale = matière x 2 x couleur du sommet."""
import sys
from scipy import ndimage as nd
from empreinte import *

N = 1024
BC = f"{QB}/Base Characters/Textures/"
BG = f"{QB}/Base Characters/Godot - UE/"
MP = f"{QM}/Exports/glTF (Godot-Unreal)/Modular Parts/"
NOMS = ["peau_m", "peau_f", "visage_m", "visage_f", "poil_1", "poil_2", "paysan", "rodeur", "oeil", "etoffe", "meches", "cuir", "mailles", "matelasse", "bois", "uni"]


def etiquettes(n=N):
    """{planche: (n, n) numéro de la zone à teindre, 0 = rien} et la liste des zones."""
    T = {"Peasant": image(MP + "T_Peasant_BaseColor.png", n), "Ranger": image(MP + "T_Ranger_BaseColor.png", n)}
    L = {k: np.zeros((n, n), int) for k in T}
    def zone(t, num, morceaux, regle):
        c = T[t]
        r, g, b = c[..., 0], c[..., 1], c[..., 2]
        m = np.zeros((n, n), bool)
        for s, x in morceaux:
            m |= empreinte(morceau(s, f"{t}_{x}"), n)
        m = nd.binary_dilation(m, iterations=3) & regle(r, g, b) & (L[t] == 0)
        m = nd.binary_opening(nd.binary_closing(m, iterations=1), iterations=1)
        L[t][m] = num
    toile = lambda r, g, b: (b > .6 * r) & (r > .30) & (g > b)
    zone("Peasant", 1, [("m", "Body"), ("f", "Arms"), ("f", "Body")], toile)
    zone("Peasant", 2, [("m", "Arms")], lambda r, g, b: b > .5 * r)
    zone("Peasant", 5, [("f", "Body")], lambda r, g, b: (r > .235) & (b < .5 * r))
    zone("Peasant", 3, [("m", "Legs")], lambda r, g, b: r > -1)
    zone("Peasant", 4, [("f", "Legs")], lambda r, g, b: r > -1)
    vert = lambda r, g, b: (g > r * 1.06) & (g > b * 1.4)
    zone("Ranger", 1, [(s, "Body") for s in "mf"], vert)
    zone("Ranger", 4, [(s, "Head_Hood") for s in "mf"], vert)
    zone("Ranger", 2, [(s, "Arms") for s in "mf"], vert)
    zone("Ranger", 3, [(s, x) for s in "mf" for x in ("Legs", "Feet_Boots", "Arms_Bracer", "Body_Belts")], vert)
    return T, L


def _adoucir(m, s=1.2):
    return nd.gaussian_filter(m.astype(np.float32), s)


def _norme(c, m, par=None):
    """Ramène la zone m à un gris moyen (chaque voie à part) ; rend l'image et la couleur moyenne."""
    moy = c[m > .5].mean(0)
    return np.clip(c / moy * .5, 0, 1), moy


def bruit(n, cel, etire=(1, 1), graine=0, oct=4):
    rng = np.random.default_rng(graine)
    y, x = np.mgrid[0:n, 0:n] / n
    r, am, s = np.zeros((n, n)), 1.0, 0.0
    for o in range(oct):
        cx, cy = max(int(cel * 2 ** o * etire[0]), 1), max(int(cel * 2 ** o * etire[1]), 1)
        g = rng.random((cy, cx))
        fx, fy = x * cx, y * cy
        i, j = fx.astype(int) % cx, fy.astype(int) % cy
        tx, ty = fx % 1, fy % 1
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        i2, j2 = (i + 1) % cx, (j + 1) % cy
        r += am * ((g[j, i] * (1 - tx) + g[j, i2] * tx) * (1 - ty) + (g[j2, i] * (1 - tx) + g[j2, i2] * tx) * ty)
        s += am
        am *= .55
    return r / s


def relief_de(h, force):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * force
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * force
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def fabriquer(sortie, n=N):
    C = {}
    R = {}
    infos = {}
    plat = np.dstack([np.full((n, n), .5)] * 2 + [np.full((n, n), .85), np.zeros((n, n))]).astype(np.float32)
    # peau et visage
    for s, f, nn, rr in (("m", "T_Superhero_Male_Ligh.png", "T_Superhero_Male_Normal.png", "T_Superhero_Male_Roughness.png"), ("f", "T_Superhero_Female_Light_BaseColor.png", "T_Superhero_Female_Normal.png", "T_Superhero_Female_Roughness.png")):
        c = image(BC + f, 2 * n)
        m = np.clip((c[..., 0] - c[..., 2] - .06) / .06, 0, 1)
        moy = c[m > .9].mean(0)
        t = np.clip(c / moy * .5, 0, 1)
        t = np.dstack([c * (1 - m[..., None]) + t * m[..., None], m])
        nr = image(BG + nn, 2 * n)
        ru = image(BG + rr, 2 * n)[..., 1]
        q = np.dstack([nr[..., 0], nr[..., 1], ru, 0 * ru])
        reduit = lambda a: a.reshape(n, 2, n, 2, -1).mean((1, 3))
        C["peau_" + s], R["peau_" + s] = reduit(t), reduit(q)
        C["visage_" + s], R["visage_" + s] = t[:n, :n], q[:n, :n]
        infos["peau_" + s] = [round(float(x), 4) for x in moy]
    # poils
    for k in (1, 2):
        c = image(BG + f"T_Hair_{k}_BaseColor.png", n).mean(-1)
        nr = image(BG + f"T_Hair_{k}_Normal.png", n)
        c = np.clip(.5 + (c / np.median(c) - 1) * .62, 0, 1)
        C[f"poil_{k}"] = np.dstack([c, c, c, np.ones((n, n))])
        R[f"poil_{k}"] = np.dstack([nr[..., 0], nr[..., 1], np.full((n, n), .62), np.zeros((n, n))])
    # vêtements
    T, L = etiquettes(n)
    for t, nom in (("Peasant", "paysan"), ("Ranger", "rodeur")):
        c, l = T[t], L[t]
        r = c.copy()
        masque = np.zeros((n, n), np.float32)
        for z in range(1, l.max() + 1):
            m = l == z
            if not m.any():
                continue
            moy = c[m].mean(0)
            lum = c @ [.35, .5, .15]                                         # la lumière seule : une étoffe teinte ne garde pas de reflet vert
            g = np.repeat(np.clip(lum / lum[m].mean() * .5, 0, 1)[..., None], 3, 2)
            infos[f"{nom}_{z}"] = [round(float(x), 4) for x in moy]
            g = .5 + (g - .5) * (.8 if moy.max() < .25 else 1.0)            # les tissus sombres du kit ont un grain très marqué
            r[m] = g[m]
            masque[m] = 1
        C[nom] = np.dstack([r, masque])
        nr, orm = image(MP + f"T_{t}_Normal.png", n), image(MP + f"T_{t}_ORM.png", n)
        R[nom] = np.dstack([nr[..., 0], nr[..., 1], orm[..., 1], orm[..., 2]])
    # œil : l'iris prend la teinte
    c = image(BG + "T_Eye_Brown.png", n)
    y, x = np.mgrid[0:n, 0:n] / n
    d = np.hypot(x - .4965, y - .5)
    m = np.clip((.107 - d) / .008, 0, 1) * np.clip((.75 - c.max(-1)) / .2, 0, 1) * np.clip((d - .03) / .01, 0, 1)
    an = m > .9
    moy = c[an].mean(0)
    g = np.clip(c / moy * .5, 0, 1)
    C["oeil"] = np.dstack([c * (1 - m[..., None]) + g * m[..., None], m])
    R["oeil"] = np.dstack([plat[..., :2], np.full((n, n), .12), np.zeros((n, n))])
    # nos tissus : la toile du kit, en carreau qui se répète, avec son fil
    b = np.asarray(Image.open(MP + "T_Peasant_BaseColor.png").convert("RGB").crop((740, 1900, 740 + 820, 1900 + 560)).resize((n, n), Image.LANCZOS)).astype(np.float32).mean(-1) / 255
    b = nd.gaussian_filter(b, 3)
    b = b / b.mean()
    k = np.linspace(0, 1, n)[None, :]
    b = np.block([[b[::2, ::2], b[::2, ::-2]], [b[::-2, ::2], b[::-2, ::-2]]])
    f = 128
    fil = np.where((np.floor(x * f) + np.floor(y * f)) % 2 > 0, np.abs(np.sin(x * f * np.pi)), np.abs(np.sin(y * f * np.pi)))
    h = .5 * b * (.97 + .05 * fil + .26 * (bruit(n, 5, graine=1) - .5))
    gris = lambda h: np.dstack([np.clip(h, 0, 1)] * 3 + [np.ones((n, n))])
    C["etoffe"] = gris(h)
    R["etoffe"] = np.dstack([relief_de(fil * .16 + bruit(n, 6, graine=2) * 14, .9)[..., :2], np.full((n, n), .92), np.zeros((n, n))])
    h = .5 + .55 * (bruit(n, 14, (1.5, .07), 3) - .5) + .30 * (bruit(n, 60, (1.5, .05), 4) - .5)
    C["meches"] = gris(h)
    R["meches"] = np.dstack([relief_de(h * 6, 2.0)[..., :2], np.full((n, n), .6), np.zeros((n, n))])
    h = .5 + .42 * (bruit(n, 9, graine=5) - .5)
    C["cuir"] = gris(h)
    R["cuir"] = np.dstack([relief_de(bruit(n, 60, graine=6, oct=2) * 2 + bruit(n, 7, graine=7) * 8, 1.6)[..., :2], np.full((n, n), .55), np.zeros((n, n))])
    # mailles : des anneaux entrelacés
    e = 32
    h = np.zeros((n, n))
    for dy, dx in ((0, 0), (.5, .5)):
        u, v = ((x * e + dx) % 1 - .5) * 1.0, ((y * e + dy) % 1 - .5) * 1.0
        rr = np.hypot(u * 1.0, v * 1.15)
        h = np.maximum(h, np.clip(1 - np.abs(rr - .40) / .13, 0, 1) * (1 + .3 * np.sign(u) * (1 if dx else -1)))
    C["mailles"] = gris(.16 + .62 * h)
    R["mailles"] = np.dstack([relief_de(h * 2, 1.0)[..., :2], np.full((n, n), .38), np.full((n, n), .75)])
    k = 5
    q = np.abs(((x * k) % 1) - .5) * 2
    h = np.sqrt(np.clip(1 - q ** 4, 0, 1))
    pt = np.clip(1 - np.abs(q - 1) / .05, 0, 1)
    C["matelasse"] = gris((.30 + .24 * h - .10 * pt * (np.sin(y * 90 * np.pi) > 0)) * (b * .5 + .5))
    R["matelasse"] = np.dstack([relief_de(h * 22, 1.0)[..., :2], np.full((n, n), .92), np.zeros((n, n))])
    h = .5 + .40 * (bruit(n, 8, (1.0, .10), 8) - .5) + .18 * (bruit(n, 40, (1.2, .06), 9) - .5)
    C["bois"] = gris(h)
    R["bois"] = np.dstack([relief_de(h * 6, 1.5)[..., :2], np.full((n, n), .72), np.zeros((n, n))])
    C["uni"] = gris(np.full((n, n), .5))
    R["uni"] = np.dstack([plat[..., :2], np.full((n, n), .38), np.full((n, n), .8)])
    for nom, D, qual in (("matieres", C, 90), ("reliefs", R, 88)):
        P = np.zeros((4 * n, 4 * n, 4), np.uint8)
        for i, k in enumerate(NOMS):
            P[(i // 4) * n:(i // 4 + 1) * n, (i % 4) * n:(i % 4 + 1) * n] = np.clip(D[k] * 255 + .5, 0, 255).astype(np.uint8)
        Image.fromarray(P, "RGBA").save(f"{sortie}/{nom}.webp", quality=qual, method=5, exact=True, alpha_quality=90)
    return infos


if __name__ == "__main__":
    i = fabriquer(sys.argv[1])
    print(i)
